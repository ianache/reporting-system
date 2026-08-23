param(
    [switch]$ValidateFixture,
    [string]$FixturePath = (Join-Path $PSScriptRoot 'semantic-evaluation.json')
)

$ErrorActionPreference = 'Stop'

function Fail([string]$Message) {
    [Console]::Error.WriteLine($Message)
    exit 1
}

function Validate-Fixture($Fixture) {
    if ($null -eq $Fixture -or $Fixture.version -ne 1) { throw 'Fixture must declare version 1.' }
    if ($null -eq $Fixture.cases -or @($Fixture.cases).Count -eq 0) { throw 'Fixture must contain at least one case.' }
    foreach ($case in @($Fixture.cases)) {
        foreach ($field in @('name', 'query', 'expectedDataset', 'expectedMembers')) {
            if ($null -eq $case.PSObject.Properties[$field] -or $null -eq $case.$field) { throw "Case is missing required field '$field'." }
        }
        if ([string]::IsNullOrWhiteSpace([string]$case.name)) { throw 'Case name must not be blank.' }
        if ([string]::IsNullOrWhiteSpace([string]$case.expectedDataset)) { throw "Case '$($case.name)' has a blank expectedDataset." }
        if ($case.expectedMembers -is [string]) { throw "Case '$($case.name)' expectedMembers must be an array." }
        if ($null -eq $case.PSObject.Properties['expectedTenant'] -and $null -eq $case.PSObject.Properties['expectedError']) { throw "Case '$($case.name)' must declare expectedTenant and/or expectedError." }
        foreach ($field in @('dataset', 'dimensions', 'metrics', 'filters', 'sorts')) {
            if ($null -eq $case.query.PSObject.Properties[$field] -or $null -eq $case.query.$field) { throw "Case '$($case.name)' query is missing '$field'." }
        }
        if ($case.query.dataset -ne $case.expectedDataset) { throw "Case '$($case.name)' expectedDataset must equal query.dataset." }
    }
}

function Get-ErrorCode($Exception) {
    $response = $Exception.Exception.Response
    if ($null -eq $response) { return $null }
    try {
        if ($null -ne $response.Content) {
            $body = $response.Content.ReadAsStringAsync().GetAwaiter().GetResult()
        } else {
            $reader = New-Object IO.StreamReader($response.GetResponseStream())
            $body = $reader.ReadToEnd()
        }
        if (-not [string]::IsNullOrWhiteSpace($body)) { return ($body | ConvertFrom-Json).code }
    } catch { return $null }
    return $null
}

if (-not (Test-Path -LiteralPath $FixturePath)) { Fail "Fixture not found: $FixturePath" }
try {
    $fixture = Get-Content -Raw -LiteralPath $FixturePath | ConvertFrom-Json
    Validate-Fixture $fixture
} catch { Fail "Fixture validation failed: $($_.Exception.Message)" }

if ($ValidateFixture) {
    Write-Output "PASS: fixture validation ($(@($fixture.cases).Count) cases)"
    exit 0
}

$token = $env:REPORTING_TOKEN
if ([string]::IsNullOrWhiteSpace($token)) {
    [Console]::Error.WriteLine('UNAVAILABLE: REPORTING_TOKEN is required for live semantic evaluation.')
    exit 2
}
$baseUrl = if ([string]::IsNullOrWhiteSpace($env:REPORTING_BASE_URL)) { 'http://localhost:8090' } else { $env:REPORTING_BASE_URL.TrimEnd('/') }
$uri = "$baseUrl/api/v1/semantic/query"
$headers = @{ Authorization = "Bearer $token" }
$failed = $false

foreach ($case in @($fixture.cases)) {
    $response = $null
    try {
        $body = $case.query | ConvertTo-Json -Depth 10 -Compress
        $response = Invoke-RestMethod -Method Post -Uri $uri -Headers $headers -ContentType 'application/json' -Body $body
    } catch {
        $errorCode = Get-ErrorCode $_
        if ($null -ne $case.expectedError -and $errorCode -eq $case.expectedError) {
            Write-Output "PASS: $($case.name)"
            continue
        }
        if ($null -eq $_.Exception.Response) {
            [Console]::Error.WriteLine("UNAVAILABLE: $($case.name): semantic endpoint '$baseUrl' could not be reached. $($_.Exception.Message)")
            exit 2
        }
        [Console]::Error.WriteLine("FAIL: $($case.name): semantic endpoint returned an unexpected error. $($_.Exception.Message)")
        $failed = $true
        continue
    }

    try {
        if ($null -ne $case.expectedError) { throw "Expected error '$($case.expectedError)' but received a successful response." }
        $actualMembers = @($response.columns)
        $missingMembers = @($case.expectedMembers | Where-Object { $_ -notin $actualMembers })
        if ($missingMembers.Count -gt 0) { throw "Missing expected members: $($missingMembers -join ', ')." }
        if ($null -ne $case.expectedTenant) {
            $tenantRows = @($response.rows | Where-Object { $null -ne $_.'tenant.id' })
            if ($tenantRows.Count -eq 0) { throw "Expected tenant '$($case.expectedTenant)', but the response has no tenant.id rows." }
            if (@($tenantRows | Where-Object { $_.'tenant.id' -ne $case.expectedTenant }).Count -gt 0) { throw "Response contains a tenant other than '$($case.expectedTenant)'." }
        }
        Write-Output "PASS: $($case.name)"
    } catch {
        [Console]::Error.WriteLine("FAIL: $($case.name): $($_.Exception.Message)")
        $failed = $true
    }
}
if ($failed) { exit 1 }
