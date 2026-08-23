$ErrorActionPreference = 'Stop'
$headers = @{ 'X-Trino-User' = 'resilience-test' }
$nextUri = $null

try {
    docker compose stop minio | Out-Null
    $page = Invoke-RestMethod -Method Post -Uri 'http://localhost:8080/v1/statement' `
        -Headers $headers -Body 'SELECT count(*) FROM iceberg.poc.unit_daily_activity' -ContentType 'text/plain'
    $nextUri = $page.nextUri
    Start-Sleep -Seconds 5
    if ($nextUri) {
        $page = Invoke-RestMethod -Uri $nextUri -Headers $headers
    }
    $state = $page.stats.state
    if ($state -eq 'FINISHED') { throw 'Storage outage unexpectedly completed the Iceberg query' }
    Write-Output "OBSERVED: MinIO outage left the Trino Iceberg query in controlled state '$state'."
} finally {
    docker compose start minio | Out-Null
    Start-Sleep -Seconds 12
}
