$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($env:CUBE_TOKEN)) { throw 'Set CUBE_TOKEN before running this test.' }
$env:PROFILE = 'P1'
$env:TENANT_ID = 'TENANT-A'
$env:RENEW_QUERY = 'false'
$log = 'tests/performance/results/restart-under-load.log'
$process = Start-Process -WindowStyle Hidden -FilePath k6 -ArgumentList 'run','--no-thresholds','--vus','10','--duration','15s','tests/performance/k6/semantic-load.js' -RedirectStandardOutput $log -RedirectStandardError ($log + '.err') -PassThru
try {
    Start-Sleep -Seconds 3
    docker compose restart cube-a | Out-Null
    $process.WaitForExit()
    Write-Output "OBSERVED: k6 completed while Cube restarted with exit code $($process.ExitCode); inspect $log for transient errors and recovery."
} finally {
    Remove-Item Env:PROFILE,Env:TENANT_ID,Env:RENEW_QUERY -ErrorAction SilentlyContinue
}
