param(
    [string]$TenantIds = $env:REPORTING_TENANT_IDS,
    [int]$TimeoutSeconds = 180,
    [switch]$IncludeJoinedRollup,
    [string]$PushgatewayUrl = $env:REFRESH_METRICS_PUSHGATEWAY_URL,
    [string]$CubeBaseUrl = $env:CUBE_BASE_URL,
    [string]$ApiSecret = $env:CUBE_API_SECRET
)

$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($PushgatewayUrl)) { $PushgatewayUrl = 'http://localhost:9091' }
if ([string]::IsNullOrWhiteSpace($CubeBaseUrl)) { $CubeBaseUrl = 'http://localhost:4000' }
if ([string]::IsNullOrWhiteSpace($ApiSecret)) { throw 'CUBE_API_SECRET is required; load it from the approved secret source before refreshing.' }

function ConvertTo-B64Url([byte[]]$Bytes) {
    [Convert]::ToBase64String($Bytes).TrimEnd('=') -replace '\+', '-' -replace '/', '_'
}

function New-CubeToken([string]$Tenant) {
    $utf8 = [Text.Encoding]::UTF8
    $header = ConvertTo-B64Url ($utf8.GetBytes('{"alg":"HS256","typ":"JWT"}'))
    $now = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    $payload = ConvertTo-B64Url ($utf8.GetBytes(('{' + '"iat":' + $now + ',"exp":' + ($now + 3600) + ',"tenant_id":"' + $Tenant + '"}')))
    $unsigned = "$header.$payload"
    $mac = [Security.Cryptography.HMACSHA256]::new($utf8.GetBytes($ApiSecret))
    "$unsigned.$(ConvertTo-B64Url ($mac.ComputeHash($utf8.GetBytes($unsigned))))"
}

function Publish-PreAggregationRefreshMetric([string]$TenantId, [bool]$Succeeded) {
    if ([string]::IsNullOrWhiteSpace($PushgatewayUrl)) { return }
    $value = if ($Succeeded) { '1' } else { '0' }
    $escapedTenant = $TenantId.Replace('\\', '\\\\').Replace('"', '\"').Replace("`n", '\\n')
    $metric = @"
# TYPE reporting_preaggregation_refresh_last_success gauge
reporting_preaggregation_refresh_last_success{tenant_id="$escapedTenant"} $value
"@
    $metric += "`n"
    $target = "$($PushgatewayUrl.TrimEnd('/'))/metrics/job/reporting_preaggregation_refresh/tenant/$([uri]::EscapeDataString($TenantId))"
    Invoke-WebRequest -UseBasicParsing -Method Put -Uri $target -ContentType 'text/plain; version=0.0.4' -Body $metric | Out-Null
}

function Invoke-PreAggregationRefresh([string]$TenantId) {
    $headers = @{ Authorization = (New-CubeToken $TenantId) }
    $endpoint = "$($CubeBaseUrl.TrimEnd('/'))/cubejs-api/v1/pre-aggregations/jobs"
    $preAggregations = @('unit_daily_activity.daily_activity_rollup')
    if ($IncludeJoinedRollup) { $preAggregations += 'unit_daily_activity.daily_activity_with_trip_alert_rollup' }
    $selector = @{
        contexts = @(@{ securityContext = @{ tenant_id = $TenantId } })
        timezones = @('UTC')
        cubes = @('unit_daily_activity')
        preAggregations = $preAggregations
    }
    $postBody = @{ action = 'post'; selector = $selector } | ConvertTo-Json -Depth 10
    $tokens = @(Invoke-RestMethod -Method Post -Uri $endpoint -Headers $headers -ContentType 'application/json' -Body $postBody |
        ForEach-Object { [string]$_ })
    if ($tokens.Count -eq 0) { throw "Cube returned no pre-aggregation job tokens for $TenantId" }

    $started = Get-Date
    do {
        Start-Sleep -Seconds 5
        $getBody = @{ action = 'get'; resType = 'object'; tokens = $tokens } | ConvertTo-Json -Depth 10
        $statuses = Invoke-RestMethod -Method Post -Uri $endpoint -Headers $headers -ContentType 'application/json' -Body $getBody
        $values = @($statuses.PSObject.Properties | ForEach-Object { $_.Value })
        $bad = @($values | Where-Object { $_.status -in @('failure', 'missing_partition', 'not_found', 'pre_agg_not_found') })
        if ($bad.Count -gt 0) { throw "Pre-aggregation refresh failed for ${TenantId}: $($bad.status -join ', ')" }
        $pending = @($values | Where-Object { $_.status -ne 'done' })
        Write-Output "tenant=$TenantId statuses=$(@($values.status) -join ',')"
    } while ($pending.Count -gt 0 -and ((Get-Date) - $started).TotalSeconds -lt $TimeoutSeconds)

    if ($pending.Count -gt 0) { throw "Pre-aggregation refresh timed out for $TenantId" }
    try { Publish-PreAggregationRefreshMetric $TenantId $true } catch { Write-Warning "Could not publish refresh metric: $($_.Exception.Message)" }
    Write-Output "PASS: pre-aggregations refreshed for $TenantId."
}

if ([string]::IsNullOrWhiteSpace($TenantIds)) { $TenantIds = 'TENANT-A' }
$configuredTenantIds = @($TenantIds -split ',' | ForEach-Object { $_.Trim() })
if ($configuredTenantIds -contains '') { throw 'Tenant IDs must not be blank.' }
$configuredTenantIds = @($configuredTenantIds | Select-Object -Unique)

$failures = @()
foreach ($TenantId in $configuredTenantIds) {
    try {
        Invoke-PreAggregationRefresh $TenantId
    } catch {
        try { Publish-PreAggregationRefreshMetric $TenantId $false } catch { Write-Warning "Could not publish refresh metric: $($_.Exception.Message)" }
        $message = $_.Exception.Message
        $failures += [pscustomobject]@{ tenant_id = $TenantId; error = $message }
        [Console]::Error.WriteLine("FAIL: pre-aggregation refresh for ${TenantId}: $message")
    }
}
if ($failures.Count -gt 0) {
    foreach ($failure in $failures) {
        [Console]::Error.WriteLine("tenant=$($failure.tenant_id) result=FAIL error=$($failure.error)")
    }
    [Console]::Error.WriteLine("$($failures.Count) tenant refresh failure(s) out of $($configuredTenantIds.Count); every configured tenant was attempted.")
    exit 1
}
