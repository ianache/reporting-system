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
Write-Output 'PASS: performance mode configuration contract'
