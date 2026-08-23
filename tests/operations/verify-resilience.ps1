$ErrorActionPreference = 'Stop'

function ConvertTo-B64Url([byte[]]$Bytes) {
    [Convert]::ToBase64String($Bytes).TrimEnd('=') -replace '\+', '-' -replace '/', '_'
}

function New-Token([string]$Tenant) {
    $utf8 = [Text.Encoding]::UTF8
    $header = ConvertTo-B64Url ($utf8.GetBytes('{"alg":"HS256","typ":"JWT"}'))
    $now = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    $payload = ConvertTo-B64Url ($utf8.GetBytes(('{' + '"iat":' + $now + ',"exp":' + ($now + 3600) + ',"tenant_id":"' + $Tenant + '"}')))
    $unsigned = "$header.$payload"
    $mac = [Security.Cryptography.HMACSHA256]::new($utf8.GetBytes('phase0-secret'))
    "$unsigned.$(ConvertTo-B64Url ($mac.ComputeHash($utf8.GetBytes($unsigned))))"
}

function Invoke-CubeSmoke {
    $query = '{"measures":["unit_daily_activity.total_distance"],"dimensions":["unit_daily_activity.unit_id","unit_daily_activity.activity_date"],"filters":[{"member":"unit_daily_activity.tenant_id","operator":"equals","values":["TENANT-A"]}],"limit":1}'
    $encoded = [uri]::EscapeDataString($query)
    Invoke-RestMethod -Headers @{ Authorization = (New-Token 'TENANT-A') } `
        "http://localhost:4000/cubejs-api/v1/load?query=$encoded" -TimeoutSec 10
}

function Assert-Unavailable([string]$Name, [scriptblock]$Action) {
    try {
        & $Action | Out-Null
        throw "$Name remained available while its dependency was stopped"
    } catch {
        if ($_.Exception.Message -like "$Name remained available*") { throw }
        Write-Output "PASS: $Name returned an observable unavailable/error response."
    }
}

try {
    docker compose stop cube | Out-Null
    Assert-Unavailable 'Cube' { Invoke-CubeSmoke }
    docker compose start cube | Out-Null
    Start-Sleep -Seconds 12
    Invoke-CubeSmoke | Out-Null
    Write-Output 'PASS: Cube recovered after restart.'

    docker compose stop trino | Out-Null
    try {
        Invoke-CubeSmoke | Out-Null
        Write-Output 'OBSERVED: Cube served the smoke query while Trino was stopped, indicating cache/pre-aggregation shielding.'
    } catch {
        Write-Output 'PASS: Cube returned an observable error while Trino was stopped.'
    }
    docker compose start trino | Out-Null
    Start-Sleep -Seconds 12
    Invoke-CubeSmoke | Out-Null
    Write-Output 'PASS: Trino recovered after restart.'
} finally {
    docker compose start trino cube | Out-Null
}
