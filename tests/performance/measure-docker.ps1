param(
    [int]$Vus = 10,
    [string]$Duration = '20s',
    [ValidateSet('P1', 'P2', 'P3', 'P4', 'P5')]
    [string]$Profile = 'P1',
    [string]$TenantId = 'TENANT-001',
    [ValidateSet('M', 'L')]
    [string]$Dataset = 'M',
    [ValidateSet('raw', 'preaggregation')]
    [string]$QueryMode = 'raw',
    [ValidateSet('post-refresh-serving', 'warm-serving')]
    [string]$RunLabel = 'warm-serving',
    [Parameter(Mandatory)]
    [string]$ComparisonId,
    [Parameter(Mandatory)]
    [string]$QueryIdentity,
    [string]$ExpectedRollup = '',
    [string]$OutputDirectory = 'tests/performance/results',
    [long]$RefreshDurationMilliseconds = 0,
    [switch]$RenewQuery
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'performance-common.ps1')

if ([string]::IsNullOrWhiteSpace($env:CUBE_TOKEN)) {
    throw 'Set CUBE_TOKEN to a short-lived Cube JWT before running this measurement.'
}

New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null
$prefix = "$Dataset-$Profile-$QueryMode-$RunLabel-$ComparisonId"
$statsPath = Join-Path $OutputDirectory "$prefix-docker-stats.csv"
$k6Out = Join-Path $OutputDirectory "$prefix-k6.log"
$k6Err = Join-Path $OutputDirectory "$prefix-k6.err.log"
$modeMetadataPath = Join-Path $OutputDirectory "$prefix-cube-mode.json"
$summaryPath = Join-Path $OutputDirectory "$prefix-resource-summary.json"
Set-Content -Path $statsPath -Value 'timestamp;container;cpu;memory;memory_percent;network'

$modeEnvironment = Get-MeasurementEnvironment -ComparisonId $ComparisonId -QueryMode $QueryMode -ExpectedRollup $ExpectedRollup
$env:PROFILE = $Profile
$env:TENANT_ID = $TenantId
$env:DATASET = $Dataset
$env:COMPARISON_ID = $modeEnvironment.COMPARISON_ID
$env:QUERY_MODE = $modeEnvironment.QUERY_MODE
$env:QUERY_IDENTITY = $QueryIdentity
$env:EXPECTED_ROLLUP = $modeEnvironment.EXPECTED_ROLLUP
$env:RUN_LABEL = $RunLabel
$env:MODE_METADATA_PATH = $modeMetadataPath
$env:RENEW_QUERY = if ($RenewQuery) { 'true' } else { 'false' }
$process = Start-Process -WindowStyle Hidden -FilePath 'k6' `
    -ArgumentList 'run', '--vus', $Vus, '--duration', $Duration, 'tests/performance/k6/semantic-load.js' `
    -RedirectStandardOutput $k6Out -RedirectStandardError $k6Err -PassThru
try {
    while (-not $process.HasExited) {
        $timestamp = (Get-Date).ToString('o')
        $lines = docker stats --no-stream --format '{{.Name}};{{.CPUPerc}};{{.MemUsage}};{{.MemPerc}};{{.NetIO}}'
        foreach ($line in $lines) { Add-Content -Path $statsPath -Value "$timestamp;$line" }
        Start-Sleep -Seconds 1
        $process.Refresh()
    }
    $process.WaitForExit()
    $process.Refresh()
    if (-not (Test-Path $modeMetadataPath)) {
        throw "UNAVAILABLE: k6 did not record Cube response metadata. See $k6Out"
    }

    $modeMetadata = Get-Content -Raw $modeMetadataPath | ConvertFrom-Json
    $observedRollupEvidence = @(Get-ObservedRollupEvidence -LogPaths @($k6Out, $k6Err) -ComparisonId $ComparisonId)
    if ($QueryMode -eq 'preaggregation') {
        $expectedRollupToken = ConvertTo-NormalizedRollupIdentifier $ExpectedRollup
        $matchingEvidence = @($observedRollupEvidence | Where-Object {
            (ConvertTo-NormalizedRollupIdentifier $_.observed_rollup).Contains($expectedRollupToken)
        })
        if ($matchingEvidence.Count -eq 0) {
            throw "UNAVAILABLE: k6 did not capture a Cube usedPreAggregations rollup name for $ExpectedRollup. See $k6Out"
        }
        $modeMetadata | Add-Member -Force -NotePropertyName observed_rollup -NotePropertyValue $matchingEvidence[0].observed_rollup
        $modeMetadata | Add-Member -Force -NotePropertyName query_plan_request_id -NotePropertyValue $matchingEvidence[0].request_id
        $modeMetadata | Add-Member -Force -NotePropertyName query_plan_evidence_log -NotePropertyValue $matchingEvidence[0].source_log
    }
    else {
        if ($observedRollupEvidence.Count -ne 0) {
            throw 'UNAVAILABLE: raw measurement logged an observed Cube pre-aggregation rollup.'
        }
        $modeMetadata | Add-Member -Force -NotePropertyName observed_rollup -NotePropertyValue ''
        $modeMetadata | Add-Member -Force -NotePropertyName query_plan_request_id -NotePropertyValue ''
    }
    $modeMetadata | ConvertTo-Json -Depth 6 | Set-Content -Path $modeMetadataPath
    $expectedMetadata = [pscustomobject]@{
        comparison_id = $ComparisonId
        dataset = $Dataset
        profile = $Profile
        tenant_id = $TenantId
        query_identity = $QueryIdentity
        query_mode = $QueryMode
        run_label = $RunLabel
        expected_rollup = $ExpectedRollup
    }
    Assert-ModeMetadata -Expected $expectedMetadata -Actual $modeMetadata
    if ($null -ne $process.ExitCode -and $process.ExitCode -ne 0) {
        throw "UNAVAILABLE: k6 exited with code $($process.ExitCode) after mode validation. See $k6Out"
    }

    $containers = @(Get-ResourceSummary $statsPath)
    if ($containers.Count -eq 0) { throw 'UNAVAILABLE: no Docker container samples were captured.' }
    $summary = [pscustomobject]@{
        comparison_id = $ComparisonId
        dataset = $Dataset
        profile = $Profile
        tenant_id = $TenantId
        query_identity = $QueryIdentity
        query_mode = $QueryMode
        run_label = $RunLabel
        expected_rollup = $ExpectedRollup
        query_plan_signal = $modeMetadata.query_plan_signal
        query_plan_observations = [long]$modeMetadata.query_plan_observations
        observed_rollup = $modeMetadata.observed_rollup
        observed_rollup_responses = [long]$modeMetadata.observed_rollup_responses
        query_plan_request_id = $modeMetadata.query_plan_request_id
        query_plan_evidence_log = $modeMetadata.query_plan_evidence_log
        metadata_signal = $modeMetadata.metadata_signal
        external = [bool]$modeMetadata.external
        metadata_verified = [bool]$modeMetadata.metadata_verified
        external_true_responses = [long]$modeMetadata.external_true_responses
        external_false_responses = [long]$modeMetadata.external_false_responses
        verified_mode = $QueryMode
        refresh_duration_milliseconds = $RefreshDurationMilliseconds
        k6_exit_code = $process.ExitCode
        k6_output = $k6Out
        docker_samples = $statsPath
        cube_mode_metadata = $modeMetadataPath
        containers = $containers
    }
    $summary | ConvertTo-Json -Depth 6 | Set-Content -Path $summaryPath
    Write-Output $summary
}
finally {
    Remove-Item Env:PROFILE,Env:TENANT_ID,Env:DATASET,Env:COMPARISON_ID,Env:QUERY_MODE,Env:QUERY_IDENTITY,Env:EXPECTED_ROLLUP,Env:RUN_LABEL,Env:MODE_METADATA_PATH,Env:RENEW_QUERY -ErrorAction SilentlyContinue
}
