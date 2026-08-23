$ErrorActionPreference = 'Stop'
$query = 'SELECT tenant_id, unit_id, avg(speed) AS avg_speed FROM hot.recent_location_events WHERE tenant_id = ''TENANT-A'' GROUP BY tenant_id, unit_id FORMAT JSON'
$encoded = [uri]::EscapeDataString($query)
$result = Invoke-RestMethod "http://localhost:8123/?query=$encoded" -Headers @{ 'X-ClickHouse-User' = 'poc'; 'X-ClickHouse-Key' = 'phase0-secret' }
if (@($result.data).Count -ne 2) { throw 'Expected two Tenant-A HOT units' }
if (@($result.data | Where-Object { $_.tenant_id -ne 'TENANT-A' }).Count -ne 0) { throw 'HOT query leaked another tenant' }
Write-Output 'PASS: ClickHouse HOT query returned only Tenant-A recent events.'
