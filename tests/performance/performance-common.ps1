function ConvertTo-Bytes([string]$Value) {
    if ([string]::IsNullOrWhiteSpace($Value)) { return [long]0 }
    if ($Value -notmatch '^\s*([0-9]+(?:\.[0-9]+)?)\s*([KMGT]?i?B)\s*$') { return [long]0 }
    $multiplier = switch ($Matches[2]) {
        'B' { 1 }
        'kB' { 1000 }
        'KB' { 1000 }
        'KiB' { 1KB }
        'MB' { 1MB }
        'MiB' { 1MB }
        'GB' { 1GB }
        'GiB' { 1GB }
        'TB' { 1TB }
        'TiB' { 1TB }
        default { 1 }
    }
    return [long]([double]$Matches[1] * $multiplier)
}

function Get-MeasurementEnvironment([string]$ComparisonId, [string]$QueryMode, [string]$ExpectedRollup) {
    [pscustomobject]@{
        COMPARISON_ID = $ComparisonId
        QUERY_MODE = $QueryMode
        EXPECTED_ROLLUP = $ExpectedRollup
    }
}

function Get-ExpectedRollupForProfile([string]$Profile) {
    switch ($Profile) {
        'P1' { return 'unit_daily_activity.daily_activity_rollup' }
        'P2' { return 'unit_daily_activity.daily_activity_with_trip_alert_rollup' }
        'P3' { return 'unit_daily_activity.daily_activity_rollup' }
        'P4' { return 'unit_daily_activity.daily_activity_with_trip_alert_rollup' }
        'P5' { return 'unit_daily_activity.daily_activity_rollup' }
        default { throw "UNSUPPORTED: profile $Profile has no compatible pre-aggregation." }
    }
}

function ConvertTo-NormalizedRollupIdentifier([string]$Value) {
    if ([string]::IsNullOrWhiteSpace($Value)) { return '' }
    return (($Value -replace '[^A-Za-z0-9]+', '_').Trim('_').ToLowerInvariant())
}

function Get-ObservedRollupEvidence([string[]]$LogPaths, [string]$ComparisonId) {
    $comparisonPattern = [regex]::Escape($ComparisonId)
    $pattern = ('CUBE_ROLLUP_OBSERVED\s+comparison_id={0}\s+request_id=([^\s"]+)\s+observed_rollup=([^\s"]+)' -f $comparisonPattern)
    foreach ($path in $LogPaths) {
        if (-not (Test-Path $path)) { continue }
        foreach ($line in Get-Content -Path $path) {
            $match = [regex]::Match($line, $pattern)
            if (-not $match.Success) { continue }
            [pscustomobject]@{
                request_id = [uri]::UnescapeDataString($match.Groups[1].Value)
                observed_rollup = [uri]::UnescapeDataString($match.Groups[2].Value)
                source_log = $path
            }
        }
    }
}

function Get-ContainerNetworkDelta([object[]]$Samples) {
    if ($Samples.Count -eq 0) { throw 'UNAVAILABLE: no Docker network samples were captured.' }
    $firstParts = $Samples[0].network -split '/'
    $lastParts = $Samples[$Samples.Count - 1].network -split '/'
    if ($firstParts.Count -ne 2 -or $lastParts.Count -ne 2) {
        throw 'UNAVAILABLE: Docker network samples do not contain RX/TX pairs.'
    }
    $rxFirst = ConvertTo-Bytes $firstParts[0].Trim()
    $txFirst = ConvertTo-Bytes $firstParts[1].Trim()
    $rxLast = ConvertTo-Bytes $lastParts[0].Trim()
    $txLast = ConvertTo-Bytes $lastParts[1].Trim()
    if ($rxLast -lt $rxFirst -or $txLast -lt $txFirst) {
        throw 'UNAVAILABLE: Docker network counters reset during the measurement.'
    }
    [pscustomobject]@{
        network_rx_first_bytes = $rxFirst
        network_rx_last_bytes = $rxLast
        network_rx_delta_bytes = $rxLast - $rxFirst
        network_tx_first_bytes = $txFirst
        network_tx_last_bytes = $txLast
        network_tx_delta_bytes = $txLast - $txFirst
        network_total_delta_bytes = ($rxLast - $rxFirst) + ($txLast - $txFirst)
    }
}

function Get-ResourceSummary([string]$StatsPath) {
    $samples = Import-Csv -Path $StatsPath -Delimiter ';'
    foreach ($group in @($samples | Group-Object container)) {
        $cpu = @($group.Group | ForEach-Object { [double](($_.cpu -replace '%', '').Trim()) })
        $memory = @($group.Group | ForEach-Object { ConvertTo-Bytes (($_.memory -split '/')[0].Trim()) })
        $network = Get-ContainerNetworkDelta $group.Group
        [pscustomobject]@{
            container = $group.Name
            samples = $group.Count
            cpu_average_percent = [math]::Round(($cpu | Measure-Object -Average).Average, 2)
            cpu_max_percent = [math]::Round(($cpu | Measure-Object -Maximum).Maximum, 2)
            memory_max_bytes = [long](($memory | Measure-Object -Maximum).Maximum)
            network_rx_first_bytes = $network.network_rx_first_bytes
            network_rx_last_bytes = $network.network_rx_last_bytes
            network_rx_delta_bytes = $network.network_rx_delta_bytes
            network_tx_first_bytes = $network.network_tx_first_bytes
            network_tx_last_bytes = $network.network_tx_last_bytes
            network_tx_delta_bytes = $network.network_tx_delta_bytes
            network_total_delta_bytes = $network.network_total_delta_bytes
        }
    }
}

function Assert-ModeMetadata([object]$Expected, [object]$Actual) {
    foreach ($property in @('comparison_id', 'dataset', 'profile', 'tenant_id', 'query_identity', 'query_mode', 'run_label', 'expected_rollup')) {
        if ([string]$Expected.$property -ne [string]$Actual.$property) {
            throw "UNAVAILABLE: mode metadata $property does not match the comparison identity."
        }
    }
    if ($Actual.metadata_signal -ne 'external') {
        throw 'UNAVAILABLE: Cube did not expose the required external response marker.'
    }
    if ($Actual.metadata_verified -ne $true) {
        throw 'UNAVAILABLE: Cube response metadata did not verify the requested query mode.'
    }
    $expectedExternal = $Expected.query_mode -eq 'preaggregation'
    if ($Actual.external -ne $expectedExternal) {
        throw 'UNAVAILABLE: Cube external response marker does not match the requested query mode.'
    }
    $observedExpectedResponses = if ($expectedExternal) { [long]$Actual.external_true_responses } else { [long]$Actual.external_false_responses }
    if ($observedExpectedResponses -lt 1) {
        throw 'UNAVAILABLE: Cube did not record an observed external response marker for the requested mode.'
    }
    if ([string]$Actual.query_plan_signal -ne 'usedPreAggregations') {
        throw 'UNAVAILABLE: Cube did not expose a usedPreAggregations query-plan signal for the measured request.'
    }
    if ($expectedExternal) {
        if ([string]::IsNullOrWhiteSpace([string]$Actual.observed_rollup)) {
            throw 'UNAVAILABLE: expected rollup is self-reported but Cube did not expose an observed rollup.'
        }
        if ([string]::IsNullOrWhiteSpace([string]$Actual.query_plan_request_id)) {
            throw 'UNAVAILABLE: Cube did not expose an identifier for the measured request with the observed rollup.'
        }
        $expectedRollupToken = ConvertTo-NormalizedRollupIdentifier ([string]$Expected.expected_rollup)
        $observedRollupToken = ConvertTo-NormalizedRollupIdentifier ([string]$Actual.observed_rollup)
        if ([string]::IsNullOrWhiteSpace($expectedRollupToken) -or -not $observedRollupToken.Contains($expectedRollupToken)) {
            throw 'UNAVAILABLE: Cube observed a different pre-aggregation than the expected rollup.'
        }
    }
    elseif (-not [string]::IsNullOrWhiteSpace([string]$Actual.observed_rollup)) {
        throw 'UNAVAILABLE: raw mode observed a pre-aggregation in the Cube query plan.'
    }
}

function Assert-ComparisonSummaries([object]$Expected, [object[]]$Summaries) {
    foreach ($summary in $Summaries) {
        foreach ($property in @('comparison_id', 'dataset', 'profile', 'tenant_id', 'query_identity')) {
            if ([string]$Expected.$property -ne [string]$summary.$property) {
                throw "UNAVAILABLE: summary $property does not match the comparison identity."
            }
        }
        $expectedRollup = if ($summary.query_mode -eq 'preaggregation') { $Expected.expected_rollup } else { '' }
        $expectedMode = [pscustomobject]@{
            comparison_id = $Expected.comparison_id
            dataset = $Expected.dataset
            profile = $Expected.profile
            tenant_id = $Expected.tenant_id
            query_identity = $Expected.query_identity
            query_mode = $summary.query_mode
            run_label = $summary.run_label
            expected_rollup = $expectedRollup
        }
        Assert-ModeMetadata -Expected $expectedMode -Actual $summary
    }
    $rawWarm = @($Summaries | Where-Object { $_.query_mode -eq 'raw' -and $_.run_label -eq 'warm-serving' })
    $prePostRefresh = @($Summaries | Where-Object { $_.query_mode -eq 'preaggregation' -and $_.run_label -eq 'post-refresh-serving' })
    $preWarm = @($Summaries | Where-Object { $_.query_mode -eq 'preaggregation' -and $_.run_label -eq 'warm-serving' })
    if ($rawWarm.Count -ne 1 -or $prePostRefresh.Count -ne 1 -or $preWarm.Count -ne 1) {
        throw 'UNAVAILABLE: comparison requires exactly raw/warm, preaggregation/post-refresh-serving, and preaggregation/warm summaries.'
    }
}
