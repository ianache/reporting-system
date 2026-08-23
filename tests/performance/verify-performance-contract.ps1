$ErrorActionPreference = 'Stop'

$files = @(
    'tests/performance/performance-common.ps1',
    'tests/performance/measure-docker.ps1',
    'tests/performance/compare-raw-preaggregation.ps1',
    'tests/performance/run-nominal-l.ps1'
)
foreach ($file in $files) {
    $tokens = $null
    $errors = $null
    [System.Management.Automation.Language.Parser]::ParseFile((Resolve-Path $file), [ref]$tokens, [ref]$errors) | Out-Null
    if ($errors.Count -gt 0) { throw "$file has PowerShell parse errors: $($errors.Message -join '; ')" }
}

$hadPreviousState = Test-Path Env:PRE_AGGREGATIONS_ENABLED
$previousState = $env:PRE_AGGREGATIONS_ENABLED
$hadPreviousTenantIds = Test-Path Env:REPORTING_TENANT_IDS
$previousTenantIds = $env:REPORTING_TENANT_IDS
try {
    $env:REPORTING_TENANT_IDS = 'TENANT-A,TENANT-B'
    foreach ($state in @('false', 'true')) {
        $env:PRE_AGGREGATIONS_ENABLED = $state
        $configuration = (& docker compose config) -join "`n"
        if ($LASTEXITCODE -ne 0) { throw 'docker compose config failed.' }
        $pattern = "PRE_AGGREGATIONS_ENABLED:\s*`"?$state`"?"
        if ([regex]::Matches($configuration, $pattern).Count -lt 3) {
            throw "Compose did not propagate PRE_AGGREGATIONS_ENABLED=$state to every Cube service."
        }
        if ([regex]::Matches($configuration, 'CUBE_TENANT_IDS:\s*TENANT-A,TENANT-B').Count -ne 3) {
            throw 'Compose did not wire REPORTING_TENANT_IDS into every Cube service.'
        }
    }
}
finally {
    if ($hadPreviousState) { $env:PRE_AGGREGATIONS_ENABLED = $previousState }
    else { Remove-Item Env:PRE_AGGREGATIONS_ENABLED -ErrorAction SilentlyContinue }
    if ($hadPreviousTenantIds) { $env:REPORTING_TENANT_IDS = $previousTenantIds }
    else { Remove-Item Env:REPORTING_TENANT_IDS -ErrorAction SilentlyContinue }
}

$prometheusConfiguration = Get-Content -Raw observability/prometheus.yml
if ($prometheusConfiguration -match '\$\{') {
    throw 'Prometheus static scrape targets cannot contain shell interpolation.'
}
if ($prometheusConfiguration -notmatch "targets:\s*\['host\.docker\.internal:8090'\]") {
    throw 'Prometheus must use the concrete Compose host-gateway reporting target.'
}

& node --check tests/performance/k6/semantic-load.js
if ($LASTEXITCODE -ne 0) { throw 'k6 script syntax check failed.' }

$cubeModel = Get-Content -Raw cube/model/cubes/unit_daily_activity.yml
$joinedRollup = [regex]::Match($cubeModel, '(?s)name:\s+daily_activity_with_trip_alert_rollup\s+measures:(.*?)\s+dimensions:')
if (-not $joinedRollup.Success) { throw 'The joined daily-activity rollup is missing.' }
foreach ($measure in @('total_distance', 'max_speed', 'avg_speed', 'idle_seconds', 'trip_summary.trip_count', 'alert_daily_summary.alert_count')) {
    if ($joinedRollup.Groups[1].Value -notmatch [regex]::Escape($measure)) {
        throw "The joined daily-activity rollup does not cover required P2 measure $measure."
    }
}
$semanticLoad = Get-Content -Raw tests/performance/k6/semantic-load.js
if ($semanticLoad -notmatch "checks:\s*\['rate==1'\]") {
    throw 'k6 must fail the run when any functional check fails.'
}
if ($semanticLoad -notmatch 'hasExpectedMembers') {
    throw 'k6 must validate the functional shape of returned semantic rows.'
}
$performanceScripts = (Get-Content -Raw tests/performance/measure-docker.ps1) + (Get-Content -Raw tests/performance/compare-raw-preaggregation.ps1) + (Get-Content -Raw tests/performance/performance-common.ps1)
if ($performanceScripts -match 'cold-build') {
    throw 'Serving measurements must not be labeled as cold-build evidence.'
}
foreach ($profile in @('P2', 'P4')) {
    $profileQuery = [regex]::Match($semanticLoad, "(?s)${profile}:\s*\{(.*?)(?=\n\s*P[0-9]:|\n\};)")
    if (-not $profileQuery.Success -or $profileQuery.Groups[1].Value -notmatch 'alert_daily_summary\.alert_count') {
        throw "$profile does not query the alert_daily_summary measure covered by its expected rollup."
    }
}
Write-Output 'PASS: performance mode configuration contract'
