param(
    [int]$Vus = 10,
    [string]$Duration = '20s',
    [string]$Profile = 'P1',
    [string]$TenantId = 'TENANT-001',
    [string]$OutputDirectory = 'tests/performance/results'
)

$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($env:CUBE_TOKEN)) {
    throw 'Set CUBE_TOKEN to a short-lived Cube JWT before running this measurement.'
}

New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$statsPath = Join-Path $OutputDirectory "docker-stats-$stamp.csv"
$k6Out = Join-Path $OutputDirectory "k6-$stamp.log"
$k6Err = Join-Path $OutputDirectory "k6-$stamp.err.log"
Set-Content -Path $statsPath -Value 'timestamp;container;cpu;memory;memory_percent;network'

$env:PROFILE = $Profile
$env:TENANT_ID = $TenantId
$env:RENEW_QUERY = 'false'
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
    if ($null -ne $process.ExitCode -and $process.ExitCode -ne 0) { throw "k6 exited with code $($process.ExitCode). See $k6Out" }
    Write-Output "Measurement complete: stats=$statsPath k6=$k6Out"
}
finally {
    Remove-Item Env:PROFILE,Env:TENANT_ID,Env:RENEW_QUERY -ErrorAction SilentlyContinue
}
