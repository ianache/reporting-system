$ErrorActionPreference = 'Stop'

function Invoke-Trino([string]$Sql) {
    $headers = @{ 'X-Trino-User' = 'foundation-test' }
    $response = Invoke-RestMethod -Method Post -Uri 'http://localhost:8080/v1/statement' `
        -Headers $headers -ContentType 'text/plain' -Body $Sql
    $last = $response
    while ($response.nextUri) {
        Start-Sleep -Milliseconds 250
        $response = Invoke-RestMethod -Method Get -Uri $response.nextUri -Headers $headers
        $last = $response
    }
    if ($last.error) { throw $last.error.message }
    return $last
}

$rows = Invoke-Trino 'SELECT tenant_id, unit_id, distance_km FROM iceberg.poc.unit_daily_activity'
if ($rows.stats.state -ne 'FINISHED') { throw 'Trino query did not finish' }
if ($rows.stats.processedRows -ne 4) { throw "Expected 4 rows, got $($rows.stats.processedRows)" }
Write-Output 'PASS: Trino reads the Iceberg table with 4 seeded rows.'
