param(
    [string]$CubeUrl = 'http://localhost:4000',
    [string]$ApiSecret = 'phase0-secret'
)

$ErrorActionPreference = 'Stop'
$CubeUrl = $CubeUrl.TrimEnd('/')

function ConvertTo-B64Url([byte[]]$Bytes) {
    return [Convert]::ToBase64String($Bytes).TrimEnd('=') -replace '\+', '-' -replace '/', '_'
}

function New-Token([string]$Tenant) {
    $utf8 = [Text.Encoding]::UTF8
    $header = ConvertTo-B64Url ($utf8.GetBytes('{"alg":"HS256","typ":"JWT"}'))
    $now = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    $payload = ConvertTo-B64Url ($utf8.GetBytes(("{" + '"iat":' + $now + ',"exp":' + ($now + 3600) + ',"tenant_id":"' + $Tenant + '"}')))
    $unsigned = "$header.$payload"
    $mac = [Security.Cryptography.HMACSHA256]::new($utf8.GetBytes($ApiSecret))
    return "$unsigned.$(ConvertTo-B64Url ($mac.ComputeHash($utf8.GetBytes($unsigned))))"
}

function Invoke-CubeQuery([hashtable]$Query, [string]$Tenant) {
    $encoded = [uri]::EscapeDataString(($Query | ConvertTo-Json -Depth 8 -Compress))
    return Invoke-RestMethod -Headers @{ Authorization = (New-Token $Tenant) } `
        "$CubeUrl/cubejs-api/v1/load?query=$encoded"
}

try {
    $health = Invoke-WebRequest -UseBasicParsing -TimeoutSec 5 "$CubeUrl/readyz"
    if ($health.StatusCode -lt 200 -or $health.StatusCode -ge 300) {
        [Console]::Error.WriteLine("UNAVAILABLE: Cube readiness endpoint returned HTTP $($health.StatusCode).")
        exit 2
    }
} catch {
    [Console]::Error.WriteLine("UNAVAILABLE: Cube readiness endpoint could not be reached: $($_.Exception.Message)")
    exit 2
}

try {
    $metadata = Invoke-RestMethod -Headers @{ Authorization = (New-Token 'TENANT-A') } `
        "$CubeUrl/cubejs-api/v1/meta"
} catch {
    [Console]::Error.WriteLine("UNAVAILABLE: Cube metadata could not be loaded: $($_.Exception.Message)")
    exit 2
}
if (@($metadata.cubes | Where-Object { $_.name -eq 'vehicle_activity_view' }).Count -ne 1) {
    [Console]::Error.WriteLine('UNAVAILABLE: reachable Cube instance does not expose vehicle_activity_view; deploy the current model before verification.')
    exit 2
}

$members = @(
    'vehicle_activity_view.total_distance',
    'vehicle_activity_view.trip_count',
    'vehicle_activity_view.alert_count'
)
$dimensions = @('vehicle_activity_view.unit_id')
$tenantAQuery = @{
    measures = $members
    dimensions = $dimensions
    filters = @(@{
        member = 'vehicle_activity_view.tenant_id'
        operator = 'equals'
        values = @('TENANT-A')
    })
}
$result = Invoke-CubeQuery $tenantAQuery 'TENANT-A'
$rows = @($result.data)
if ($rows.Count -ne 3) { throw "Expected three Tenant A unit rows from vehicle_activity_view, got $($rows.Count)." }
$a11 = @($rows | Where-Object { $_.'vehicle_activity_view.unit_id' -eq 'A11' })
if ($a11.Count -ne 1) { throw "Expected exactly one A11 row from vehicle_activity_view, got $($a11.Count)." }
foreach ($member in $members) {
    if ($null -eq $a11[0].PSObject.Properties[$member]) { throw "Expected view member $member is absent." }
}
if ([decimal]$a11[0].'vehicle_activity_view.total_distance' -ne 10.0) { throw 'A11 distance was duplicated by alert rows.' }
if ([decimal]$a11[0].'vehicle_activity_view.trip_count' -ne 3) { throw 'A11 trip count was duplicated by alert rows.' }
if ([decimal]$a11[0].'vehicle_activity_view.alert_count' -ne 7) { throw 'A11 daily alert count did not aggregate two alert types.' }

$conflictingQuery = @{
    measures = $members
    dimensions = $dimensions
    filters = @(@{
        member = 'vehicle_activity_view.tenant_id'
        operator = 'equals'
        values = @('TENANT-B')
    })
}
$protected = Invoke-CubeQuery $conflictingQuery 'TENANT-A'
if (@($protected.data).Count -ne 0) { throw 'Conflicting Tenant B view query returned rows under a Tenant A token.' }

Write-Output 'PASS: vehicle_activity_view preserves daily activity/trip aggregates across alert types and denies a conflicting tenant query.'
