[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateSet('raw', 'preaggregation')]
    [string]$QueryMode,
    [ValidateSet('M', 'L')]
    [string]$Dataset = 'M',
    [ValidateSet('P1', 'P2', 'P3', 'P4', 'P5')]
    [string]$Profile = 'P1',
    [int]$Vus = 10,
    [string]$Duration = '20s',
    [string]$TenantId = 'TENANT-001',
    [string]$ComparisonId,
    [string]$CubeBaseUrl = $env:CUBE_BASE_URL,
    [string]$OutputDirectory = 'tests/performance/results'
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'performance-common.ps1')
if ([string]::IsNullOrWhiteSpace($CubeBaseUrl)) { $CubeBaseUrl = 'http://localhost:4000' }

function Get-ExpectedRollup([string]$SelectedProfile) {
    switch ($SelectedProfile) {
        'P1' { return 'unit_daily_activity.daily_activity_rollup' }
        'P3' { return 'unit_daily_activity.daily_activity_rollup' }
        'P4' { return 'unit_daily_activity.daily_activity_with_trip_alert_rollup' }
        'P5' { return 'unit_daily_activity.daily_activity_rollup' }
        default { throw "UNAVAILABLE: profile $SelectedProfile has no defined matching pre-aggregation." }
    }
}

function Set-CubePreAggregationState([bool]$Enabled) {
    $repositoryRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
    $env:PRE_AGGREGATIONS_ENABLED = if ($Enabled) { 'true' } else { 'false' }
    Push-Location $repositoryRoot
    try {
        & docker compose up -d --force-recreate cube cube-a cube-b cube-refresh-worker
        if ($LASTEXITCODE -ne 0) { throw "UNAVAILABLE: could not restart Cube with PRE_AGGREGATIONS_ENABLED=$env:PRE_AGGREGATIONS_ENABLED." }
    }
    finally {
        Pop-Location
    }
    for ($attempt = 0; $attempt -lt 30; $attempt++) {
        try {
            $health = Invoke-WebRequest -UseBasicParsing -Uri "$($CubeBaseUrl.TrimEnd('/'))/healthz" -TimeoutSec 3
            if ($health.StatusCode -eq 200) { return }
        }
        catch { Start-Sleep -Seconds 2 }
    }
    throw "UNAVAILABLE: Cube did not become healthy after setting PRE_AGGREGATIONS_ENABLED=$env:PRE_AGGREGATIONS_ENABLED."
}

function Write-ResourceDeltaSummary([string]$ResultDirectory, [object]$Identity) {
    $summaryFiles = @(Get-ChildItem -Path $ResultDirectory -Filter '*-resource-summary.json' -Recurse -ErrorAction SilentlyContinue)
    $summaries = @($summaryFiles | ForEach-Object { Get-Content -Raw $_ | ConvertFrom-Json })
    $path = Join-Path $ResultDirectory 'resource-delta.md'
    $hasRaw = @($summaries | Where-Object { $_.query_mode -eq 'raw' }).Count -gt 0
    $hasPreAggregation = @($summaries | Where-Object { $_.query_mode -eq 'preaggregation' }).Count -gt 0
    if (-not $hasRaw -or -not $hasPreAggregation) {
        Set-Content -Path $path -Value @(
            '# Raw versus pre-aggregation resource delta',
            '',
            "Comparison ID: ``$($Identity.comparison_id)``.",
            '',
            'Awaiting compatible raw/warm and preaggregation/cold-build/warm summaries in this result directory.'
        )
        return
    }

    Assert-ComparisonSummaries -Expected $Identity -Summaries $summaries
    $raw = @($summaries | Where-Object { $_.query_mode -eq 'raw' -and $_.run_label -eq 'warm-serving' })[0]
    $preaggregation = @($summaries | Where-Object { $_.query_mode -eq 'preaggregation' -and $_.run_label -eq 'warm-serving' })[0]
    $rawByContainer = @{}
    foreach ($entry in @($raw.containers)) { $rawByContainer[$entry.container] = $entry }
    $preByContainer = @{}
    foreach ($entry in @($preaggregation.containers)) { $preByContainer[$entry.container] = $entry }
    $containers = @($rawByContainer.Keys + $preByContainer.Keys | Sort-Object -Unique)
    $refreshDelta = [long]$preaggregation.refresh_duration_milliseconds - [long]$raw.refresh_duration_milliseconds
    $lines = @(
        '# Raw versus pre-aggregation resource delta',
        '',
        "Comparison ID: ``$($Identity.comparison_id)``; dataset: ``$($Identity.dataset)``; profile: ``$($Identity.profile)``; tenant: ``$($Identity.tenant_id)``; query: ``$($Identity.query_identity)``.",
        '',
        '| Container | Raw CPU avg | Pre-aggregation CPU avg | CPU delta | Raw memory max | Pre-aggregation memory max | Memory delta | Raw network delta | Pre-aggregation network delta | Network delta | Refresh delta |',
        '| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |'
    )
    foreach ($container in $containers) {
        $rawEntry = $rawByContainer[$container]
        $preEntry = $preByContainer[$container]
        $rawCpu = if ($null -eq $rawEntry) { 0 } else { [double]$rawEntry.cpu_average_percent }
        $preCpu = if ($null -eq $preEntry) { 0 } else { [double]$preEntry.cpu_average_percent }
        $rawMemory = if ($null -eq $rawEntry) { [long]0 } else { [long]$rawEntry.memory_max_bytes }
        $preMemory = if ($null -eq $preEntry) { [long]0 } else { [long]$preEntry.memory_max_bytes }
        $rawNetwork = if ($null -eq $rawEntry) { [long]0 } else { [long]$rawEntry.network_total_delta_bytes }
        $preNetwork = if ($null -eq $preEntry) { [long]0 } else { [long]$preEntry.network_total_delta_bytes }
        $lines += "| $container | $rawCpu% | $preCpu% | $([math]::Round($preCpu - $rawCpu, 2))% | $rawMemory bytes | $preMemory bytes | $($preMemory - $rawMemory) bytes | $rawNetwork bytes | $preNetwork bytes | $($preNetwork - $rawNetwork) bytes | $refreshDelta ms |"
    }
    Set-Content -Path $path -Value $lines
}

if ([string]::IsNullOrWhiteSpace($env:CUBE_TOKEN)) {
    throw 'Set CUBE_TOKEN to a short-lived Cube JWT before running a raw/pre-aggregation comparison.'
}

New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null
$metadataPath = Join-Path $OutputDirectory 'benchmark-metadata.json'
$queryIdentity = "${Profile}:${TenantId}"
$preAggregationRollup = if ($Profile -eq 'P2') { '' } else { Get-ExpectedRollup $Profile }
$metadata = if (Test-Path $metadataPath) { Get-Content -Raw $metadataPath | ConvertFrom-Json } else { $null }
if ($null -ne $metadata) {
    if ([string]::IsNullOrWhiteSpace($metadata.comparison_id)) { throw 'UNAVAILABLE: existing result directory has no comparison ID.' }
    if (-not [string]::IsNullOrWhiteSpace($ComparisonId) -and $ComparisonId -ne $metadata.comparison_id) {
        throw 'UNAVAILABLE: supplied comparison ID does not match the result directory.'
    }
    $ComparisonId = $metadata.comparison_id
    foreach ($property in @('dataset', 'profile', 'tenant_id', 'query_identity')) {
        $actual = switch ($property) { 'dataset' { $Dataset } 'profile' { $Profile } 'tenant_id' { $TenantId } 'query_identity' { $queryIdentity } }
        if ([string]$metadata.$property -ne [string]$actual) { throw "UNAVAILABLE: result directory $property does not match this run." }
    }
}
elseif ([string]::IsNullOrWhiteSpace($ComparisonId)) {
    $ComparisonId = "comparison-$([guid]::NewGuid().ToString('N'))"
}

$identity = [pscustomobject]@{
    comparison_id = $ComparisonId
    dataset = $Dataset
    profile = $Profile
    tenant_id = $TenantId
    query_identity = $queryIdentity
    expected_rollup = $preAggregationRollup
}
$modeDirectory = Join-Path $OutputDirectory $QueryMode
New-Item -ItemType Directory -Force -Path $modeDirectory | Out-Null
$measurementScript = Join-Path $PSScriptRoot 'measure-docker.ps1'
$refreshDuration = [long]0

if ($QueryMode -eq 'raw') {
    Set-CubePreAggregationState $false
    $warmDirectory = Join-Path $modeDirectory 'warm-serving'
    New-Item -ItemType Directory -Force -Path $warmDirectory | Out-Null
    & $measurementScript -Dataset $Dataset -Profile $Profile -Vus $Vus -Duration $Duration -TenantId $TenantId `
        -QueryMode raw -RunLabel 'warm-serving' -ComparisonId $ComparisonId -QueryIdentity $queryIdentity `
        -ExpectedRollup '' -OutputDirectory $warmDirectory | Out-Null
}
else {
    if ([string]::IsNullOrWhiteSpace($preAggregationRollup)) {
        throw "UNAVAILABLE: profile $Profile has no expected pre-aggregation to verify."
    }
    Set-CubePreAggregationState $true
    $stopwatch = [Diagnostics.Stopwatch]::StartNew()
    $refreshArgs = @{ TenantIds = $TenantId; CubeBaseUrl = $CubeBaseUrl }
    if ($Profile -eq 'P4') { $refreshArgs.IncludeJoinedRollup = $true }
    & (Join-Path $PSScriptRoot '..\operations\refresh-preaggregations.ps1') @refreshArgs | Out-Null
    $stopwatch.Stop()
    $refreshDuration = [long]$stopwatch.ElapsedMilliseconds

    foreach ($runLabel in @('cold-build', 'warm-serving')) {
        $runDirectory = Join-Path $modeDirectory $runLabel
        New-Item -ItemType Directory -Force -Path $runDirectory | Out-Null
        & $measurementScript -Dataset $Dataset -Profile $Profile -Vus $Vus -Duration $Duration -TenantId $TenantId `
            -QueryMode preaggregation -RunLabel $runLabel -ComparisonId $ComparisonId -QueryIdentity $queryIdentity `
            -ExpectedRollup $preAggregationRollup -RefreshDurationMilliseconds $refreshDuration -OutputDirectory $runDirectory | Out-Null
    }
}

if ($null -eq $metadata) {
    $metadata = [pscustomobject]@{
        comparison_id = $ComparisonId
        dataset = $Dataset
        profile = $Profile
        tenant_id = $TenantId
        query_identity = $queryIdentity
        preaggregation_rollup = $preAggregationRollup
        runs = @()
    }
}
$metadata.runs += [pscustomobject]@{
    query_mode = $QueryMode
    verified_mode = $QueryMode
    expected_rollup = if ($QueryMode -eq 'preaggregation') { $preAggregationRollup } else { '' }
    cold_build_refresh_duration_milliseconds = $refreshDuration
    directory = $modeDirectory
    k6_command = "k6 run --vus $Vus --duration $Duration tests/performance/k6/semantic-load.js"
}
$metadata | ConvertTo-Json -Depth 6 | Set-Content -Path $metadataPath
Write-ResourceDeltaSummary -ResultDirectory $OutputDirectory -Identity $identity
Write-Output "Comparison recorded: id=$ComparisonId mode=$QueryMode directory=$modeDirectory refresh_ms=$refreshDuration"
