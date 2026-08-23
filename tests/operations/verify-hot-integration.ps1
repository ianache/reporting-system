$ErrorActionPreference = 'Stop'

$issuer = if ($env:KEYCLOAK_ISSUER_URI) { $env:KEYCLOAK_ISSUER_URI } else { 'https://oauth2.qa.comsatel.com.pe/realms/microservicios' }
$clientId = if ($env:KEYCLOAK_CLIENT_ID) { $env:KEYCLOAK_CLIENT_ID } else { 'tenants-reporting-service' }
$username = if ($env:KEYCLOAK_USERNAME) { $env:KEYCLOAK_USERNAME } else { 'user' }
$password = $env:KEYCLOAK_PASSWORD
if ([string]::IsNullOrWhiteSpace($password)) { throw 'Set KEYCLOAK_PASSWORD before running this verification.' }

$base = $issuer -replace '/realms/microservicios$', ''
$adminToken = (Invoke-RestMethod -Method Post -Uri "$base/realms/master/protocol/openid-connect/token" `
    -Body @{ client_id = 'admin-cli'; grant_type = 'password'; username = $username; password = $password } `
    -ContentType 'application/x-www-form-urlencoded').access_token
$adminHeaders = @{ Authorization = "Bearer $adminToken" }
$client = (Invoke-RestMethod -Headers $adminHeaders -Uri "$base/admin/realms/microservicios/clients?clientId=$clientId")[0]
$clientSecret = (Invoke-RestMethod -Headers $adminHeaders -Uri "$base/admin/realms/microservicios/clients/$($client.id)/client-secret").value
$token = (Invoke-RestMethod -Method Post -Uri "$issuer/protocol/openid-connect/token" `
    -Body @{ client_id = $clientId; client_secret = $clientSecret; grant_type = 'password'; username = $username; password = $password; scope = 'openid' } `
    -ContentType 'application/x-www-form-urlencoded').access_token

$stdout = 'reporting-service/target/hot-integration.stdout.log'
$stderr = 'reporting-service/target/hot-integration.stderr.log'
$process = Start-Process -WindowStyle Hidden -FilePath 'java' `
    -ArgumentList '-jar', 'reporting-service/target/reporting-service-0.1.0-SNAPSHOT.jar', '--server.port=8092' `
    -WorkingDirectory (Get-Location) -RedirectStandardOutput $stdout -RedirectStandardError $stderr -PassThru
try {
    $ready = $false
    for ($i = 0; $i -lt 30; $i++) {
        Start-Sleep -Seconds 1
        try { if ((Invoke-WebRequest 'http://localhost:8092/actuator/health' -UseBasicParsing).StatusCode -eq 200) { $ready = $true; break } } catch {}
    }
    if (-not $ready) { throw 'Reporting service did not start on port 8092.' }

    $body = '{"dataset":"vehicleActivity","dimensions":[{"id":"unit.id"}],"metrics":[{"id":"distance.total"}],"filters":[],"sorts":[]}'
    $response = Invoke-RestMethod -Method Post -Uri 'http://localhost:8092/api/v1/semantic/query-with-hot' `
        -Headers @{ Authorization = "Bearer $token" } -ContentType 'application/json' -Body $body
    $historical = @($response.historical.rows)
    $hot = @($response.hot)
    if ($historical.Count -ne 3) { throw "Expected 3 historical rows, got $($historical.Count)." }
    if ($hot.Count -ne 2) { throw "Expected 2 HOT rows, got $($hot.Count)." }
    if (@($hot | Where-Object { $_.'tenant.id' -ne 'TENANT-A' }).Count -ne 0) { throw 'HOT response leaked another tenant.' }
    if ([string]::IsNullOrWhiteSpace([string]$response.hotObservedAt)) { throw 'HOT response omitted hotObservedAt.' }
    if ([string]::IsNullOrWhiteSpace([string]$response.hotLatestEventAt)) { throw 'HOT response omitted hotLatestEventAt.' }
    if (@('CURRENT', 'STALE') -notcontains [string]$response.consistency) { throw "Expected CURRENT or STALE HOT consistency, got $($response.consistency)." }
    Write-Output "PASS: combined historical=$($historical.Count) HOT=$($hot.Count) rows with tenant isolation and $($response.consistency) freshness."

    docker compose stop clickhouse | Out-Null
    try {
        $failureStatus = 0
        try {
            Invoke-RestMethod -Method Post -Uri 'http://localhost:8092/api/v1/semantic/query-with-hot' `
                -Headers @{ Authorization = "Bearer $token" } -ContentType 'application/json' -Body $body | Out-Null
        } catch { $failureStatus = $_.Exception.Response.StatusCode.value__ }
        if ($failureStatus -ne 503) { throw "Expected HTTP 503 while HOT is unavailable, got $failureStatus." }
        Write-Output 'PASS: HOT outage returned no partial combined result and mapped to HTTP 503 STORAGE_UNAVAILABLE.'
    } finally {
        docker compose start clickhouse | Out-Null
    }
}
finally {
    Stop-Process -Id $process.Id -Force -ErrorAction SilentlyContinue
}
