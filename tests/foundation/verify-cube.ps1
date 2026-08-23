$ErrorActionPreference = 'Stop'

function ConvertTo-B64Url([byte[]]$Bytes) {
    return [Convert]::ToBase64String($Bytes).TrimEnd('=') -replace '\+', '-' -replace '/', '_'
}

function New-Token([string]$Tenant) {
    $utf8 = [Text.Encoding]::UTF8
    $header = ConvertTo-B64Url ($utf8.GetBytes('{"alg":"HS256","typ":"JWT"}'))
    $now = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    $payload = ConvertTo-B64Url ($utf8.GetBytes(("{" + '"iat":' + $now + ',"exp":' + ($now + 3600) + ',"tenant_id":"' + $Tenant + '"}')))
    $unsigned = "$header.$payload"
    $mac = [Security.Cryptography.HMACSHA256]::new($utf8.GetBytes('phase0-secret'))
    return "$unsigned.$(ConvertTo-B64Url ($mac.ComputeHash($utf8.GetBytes($unsigned))))"
}

$query = '{"measures":["unit_daily_activity.total_distance"],"dimensions":["unit_daily_activity.unit_id"],"filters":[{"member":"unit_daily_activity.tenant_id","operator":"equals","values":["TENANT-A"]}]}'
$encoded = [uri]::EscapeDataString($query)
$token = New-Token 'TENANT-A'
$response = Invoke-RestMethod -Headers @{ Authorization = $token } `
    "http://localhost:4000/cubejs-api/v1/load?query=$encoded"
$units = @($response.data | ForEach-Object { $_.'unit_daily_activity.unit_id' })
if (@($units | Where-Object { $_ -notin @('A11', 'A12', 'A21') }).Count -ne 0) { throw 'Unexpected unit returned by Cube' }
if ($units.Count -ne 3) { throw "Expected 3 units, got $($units.Count)" }
Write-Output 'PASS: Cube executes the semantic query through Trino and returns Tenant A units.'

$maliciousQuery = '{"measures":["unit_daily_activity.total_distance"],"dimensions":["unit_daily_activity.unit_id"],"filters":[{"member":"unit_daily_activity.tenant_id","operator":"equals","values":["TENANT-B"]}]}'
$maliciousEncoded = [uri]::EscapeDataString($maliciousQuery)
$protected = Invoke-RestMethod -Headers @{ Authorization = $token } `
    "http://localhost:4000/cubejs-api/v1/load?query=$maliciousEncoded"
$protectedUnits = @($protected.data | ForEach-Object { $_.'unit_daily_activity.unit_id' })
if (@($protectedUnits | Where-Object { $_ -notin @('A11', 'A12', 'A21') }).Count -ne 0) { throw 'Cube query rewrite allowed a cross-tenant row' }
if ($protectedUnits.Count -ne 0) { throw 'Conflicting tenant filter was not denied by Cube query rewrite' }
Write-Output 'PASS: Cube query rewrite neutralizes a conflicting Tenant B filter under Tenant A JWT.'
