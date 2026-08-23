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
    [string]$OutputDirectory = 'tests/performance/results'
)

$ErrorActionPreference = 'Stop'

function Format-Bytes([long]$Bytes) {
    return ('{0:N2} GiB' -f ($Bytes / 1GB))
}

function Write-ResourceDeltaSummary([string]$ResultDirectory) {
    $summaryFiles = @(Get-ChildItem -Path $ResultDirectory -Filter '*-resource-summary.json' -Recurse -ErrorAction SilentlyContinue)
    $summaries = @($summaryFiles | ForEach-Object { Get-Content -Raw $_ | ConvertFrom-Json })
    $warm = @($summaries | Where-Object { $_.run_label -eq 'warm-serving' })
    $raw = @($warm | Where-Object { $_.query_mode -eq 'raw' } | Select-Object -First 1)
    $preaggregation = @($warm | Where-Object { $_.query_mode -eq 'preaggregation' } | Select-Object -First 1)
    $path = Join-Path $ResultDirectory 'resource-delta.md'

    if ($raw.Count -eq 0 -or $preaggregation.Count -eq 0) {
        Set-Content -Path $path -Value @(
            '# Raw versus pre-aggregation resource delta',
            '',
            'Awaiting both `raw` and `preaggregation` warm-serving measurements in this result directory.'
        )
        return
    }

    $rawByContainer = @{}
    foreach ($entry in @($raw[0].containers)) { $rawByContainer[$entry.container] = $entry }
    $preByContainer = @{}
    foreach ($entry in @($preaggregation[0].containers)) { $preByContainer[$entry.container] = $entry }
    $containers = @($rawByContainer.Keys + $preByContainer.Keys | Sort-Object -Unique)
    $refreshDelta = [long]$preaggregation[0].refresh_duration_milliseconds - [long]$raw[0].refresh_duration_milliseconds
    $lines = @(
        '# Raw versus pre-aggregation resource delta',
        '',
        "Dataset: ``$($preaggregation[0].dataset)``; profile: ``$($preaggregation[0].profile)``; compared runs: ``warm-serving``.",
        '',
        '| Container | Raw CPU avg | Pre-aggregation CPU avg | CPU delta | Raw memory max | Pre-aggregation memory max | Memory delta | Raw network | Pre-aggregation network | Network delta | Refresh delta |',
        '| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |'
    )
    foreach ($container in $containers) {
        $rawEntry = $rawByContainer[$container]
        $preEntry = $preByContainer[$container]
        $rawCpu = if ($null -eq $rawEntry) { 0 } else { [double]$rawEntry.cpu_average_percent }
        $preCpu = if ($null -eq $preEntry) { 0 } else { [double]$preEntry.cpu_average_percent }
        $rawMemory = if ($null -eq $rawEntry) { [long]0 } else { [long]$rawEntry.memory_max_bytes }
        $preMemory = if ($null -eq $preEntry) { [long]0 } else { [long]$preEntry.memory_max_bytes }
        $rawNetwork = if ($null -eq $rawEntry) { [long]0 } else { [long]$rawEntry.network_total_bytes }
        $preNetwork = if ($null -eq $preEntry) { [long]0 } else { [long]$preEntry.network_total_bytes }
        $lines += "| $container | $rawCpu% | $preCpu% | $([math]::Round($preCpu - $rawCpu, 2))% | $(Format-Bytes $rawMemory) | $(Format-Bytes $preMemory) | $(Format-Bytes ($preMemory - $rawMemory)) | $(Format-Bytes $rawNetwork) | $(Format-Bytes $preNetwork) | $(Format-Bytes ($preNetwork - $rawNetwork)) | $refreshDelta ms |"
    }
    Set-Content -Path $path -Value $lines
}

if ([string]::IsNullOrWhiteSpace($env:CUBE_TOKEN)) {
    throw 'Set CUBE_TOKEN to a short-lived Cube JWT before running a raw/pre-aggregation comparison.'
}

New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null
$modeDirectory = Join-Path $OutputDirectory $QueryMode
New-Item -ItemType Directory -Force -Path $modeDirectory | Out-Null
$measurementScript = Join-Path $PSScriptRoot 'measure-docker.ps1'
$refreshDuration = [long]0
$runRecords = @()

if ($QueryMode -eq 'preaggregation') {
    $coldDirectory = Join-Path $modeDirectory 'cold-build'
    New-Item -ItemType Directory -Force -Path $coldDirectory | Out-Null
    $runRecords += & $measurementScript -Dataset $Dataset -Profile $Profile -Vus $Vus -Duration $Duration `
        -TenantId $TenantId -QueryMode $QueryMode -RunLabel 'cold-build' -OutputDirectory $coldDirectory `
        -RenewQuery -AllowK6Failure

    $stopwatch = [Diagnostics.Stopwatch]::StartNew()
    & (Join-Path $PSScriptRoot '..\operations\refresh-preaggregations.ps1') -TenantIds $TenantId | Out-Null
    $stopwatch.Stop()
    $refreshDuration = [long]$stopwatch.ElapsedMilliseconds
    [pscustomobject]@{
        dataset = $Dataset
        profile = $Profile
        query_mode = $QueryMode
        tenant_id = $TenantId
        run_label = 'cold-build'
        refresh_duration_milliseconds = $refreshDuration
    } | ConvertTo-Json | Set-Content -Path (Join-Path $coldDirectory 'refresh-duration.json')
}

$warmDirectory = Join-Path $modeDirectory 'warm-serving'
New-Item -ItemType Directory -Force -Path $warmDirectory | Out-Null
$runRecords += & $measurementScript -Dataset $Dataset -Profile $Profile -Vus $Vus -Duration $Duration `
    -TenantId $TenantId -QueryMode $QueryMode -RunLabel 'warm-serving' -OutputDirectory $warmDirectory `
    -RefreshDurationMilliseconds $refreshDuration

$metadataPath = Join-Path $OutputDirectory 'benchmark-metadata.json'
$metadata = if (Test-Path $metadataPath) { Get-Content -Raw $metadataPath | ConvertFrom-Json } else {
    [pscustomobject]@{ dataset = $Dataset; profile = $Profile; tenant_id = $TenantId; runs = @() }
}
$metadata.runs += [pscustomobject]@{
    query_mode = $QueryMode
    cold_build_refresh_duration_milliseconds = $refreshDuration
    directory = $modeDirectory
    k6_command = "k6 run --vus $Vus --duration $Duration tests/performance/k6/semantic-load.js"
}
$metadata | ConvertTo-Json -Depth 5 | Set-Content -Path $metadataPath
Write-ResourceDeltaSummary $OutputDirectory
Write-Output "Comparison recorded: mode=$QueryMode directory=$modeDirectory refresh_ms=$refreshDuration"
