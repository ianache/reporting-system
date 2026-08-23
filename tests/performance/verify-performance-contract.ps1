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
try {
    foreach ($state in @('false', 'true')) {
        $env:PRE_AGGREGATIONS_ENABLED = $state
        $configuration = (& docker compose config) -join "`n"
        if ($LASTEXITCODE -ne 0) { throw 'docker compose config failed.' }
        $pattern = "PRE_AGGREGATIONS_ENABLED:\s*`"?$state`"?"
        if ([regex]::Matches($configuration, $pattern).Count -lt 3) {
            throw "Compose did not propagate PRE_AGGREGATIONS_ENABLED=$state to every Cube service."
        }
    }
}
finally {
    if ($hadPreviousState) { $env:PRE_AGGREGATIONS_ENABLED = $previousState }
    else { Remove-Item Env:PRE_AGGREGATIONS_ENABLED -ErrorAction SilentlyContinue }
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
foreach ($profile in @('P2', 'P4')) {
    $profileQuery = [regex]::Match($semanticLoad, "(?s)${profile}:\s*\{(.*?)(?=\n\s*P[0-9]:|\n\};)")
    if (-not $profileQuery.Success -or $profileQuery.Groups[1].Value -notmatch 'alert_daily_summary\.alert_count') {
        throw "$profile does not query the alert_daily_summary measure covered by its expected rollup."
    }
}
Write-Output 'PASS: performance mode configuration contract'
