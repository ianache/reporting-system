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
    [ValidateSet('cold-build', 'warm-serving')]
    [string]$RunLabel = 'warm-serving',
    [string]$OutputDirectory = 'tests/performance/results',
    [long]$RefreshDurationMilliseconds = 0,
    [switch]$RenewQuery,
    [switch]$AllowK6Failure
)

$ErrorActionPreference = 'Stop'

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

function Get-ResourceSummary([string]$StatsPath) {
    $samples = Import-Csv -Path $StatsPath -Delimiter ';'
    foreach ($group in @($samples | Group-Object container)) {
        $cpu = @($group.Group | ForEach-Object { [double](($_.cpu -replace '%', '').Trim()) })
        $memory = @($group.Group | ForEach-Object { ConvertTo-Bytes (($_.memory -split '/')[0].Trim()) })
        $network = @($group.Group | ForEach-Object {
            $parts = $_.network -split '/'
            (ConvertTo-Bytes $parts[0].Trim()) + (ConvertTo-Bytes $parts[1].Trim())
        })
        [pscustomobject]@{
            container = $group.Name
            samples = $group.Count
            cpu_average_percent = [math]::Round(($cpu | Measure-Object -Average).Average, 2)
            cpu_max_percent = [math]::Round(($cpu | Measure-Object -Maximum).Maximum, 2)
            memory_max_bytes = [long](($memory | Measure-Object -Maximum).Maximum)
            network_total_bytes = [long](($network | Measure-Object -Maximum).Maximum)
        }
    }
}

if ([string]::IsNullOrWhiteSpace($env:CUBE_TOKEN)) {
    throw 'Set CUBE_TOKEN to a short-lived Cube JWT before running this measurement.'
}

New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null
$prefix = "$Dataset-$Profile-$QueryMode-$RunLabel"
$statsPath = Join-Path $OutputDirectory "$prefix-docker-stats.csv"
$k6Out = Join-Path $OutputDirectory "$prefix-k6.log"
$k6Err = Join-Path $OutputDirectory "$prefix-k6.err.log"
$summaryPath = Join-Path $OutputDirectory "$prefix-resource-summary.json"
Set-Content -Path $statsPath -Value 'timestamp;container;cpu;memory;memory_percent;network'

$env:PROFILE = $Profile
$env:TENANT_ID = $TenantId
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
    if ($null -ne $process.ExitCode -and $process.ExitCode -ne 0 -and -not $AllowK6Failure) {
        throw "k6 exited with code $($process.ExitCode). See $k6Out"
    }

    $summary = [pscustomobject]@{
        dataset = $Dataset
        profile = $Profile
        query_mode = $QueryMode
        run_label = $RunLabel
        renew_query = [bool]$RenewQuery
        refresh_duration_milliseconds = $RefreshDurationMilliseconds
        k6_exit_code = $process.ExitCode
        k6_output = $k6Out
        docker_samples = $statsPath
        containers = @(Get-ResourceSummary $statsPath)
    }
    $summary | ConvertTo-Json -Depth 5 | Set-Content -Path $summaryPath
    Write-Output $summary
}
finally {
    Remove-Item Env:PROFILE,Env:TENANT_ID,Env:RENEW_QUERY -ErrorAction SilentlyContinue
}
