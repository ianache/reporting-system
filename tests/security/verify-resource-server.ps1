$ErrorActionPreference = 'Stop'

$issuer = if ($env:KEYCLOAK_ISSUER_URI) { $env:KEYCLOAK_ISSUER_URI } else { 'https://oauth2.qa.comsatel.com.pe/realms/microservicios' }
$base = $issuer -replace '/realms/microservicios$', ''
$adminUser = if ($env:KEYCLOAK_ADMIN_USER) { $env:KEYCLOAK_ADMIN_USER } else { 'user' }
$clientId = if ($env:KEYCLOAK_CLIENT_ID) { $env:KEYCLOAK_CLIENT_ID } else { 'tenants-reporting-service' }
$adminPassword = $env:KEYCLOAK_ADMIN_PASSWORD
if ([string]::IsNullOrWhiteSpace($adminPassword)) { throw 'Set KEYCLOAK_ADMIN_PASSWORD before running this verification.' }

$admin = (Invoke-RestMethod -Method Post -Uri "$base/realms/master/protocol/openid-connect/token" `
    -Body @{ client_id = 'admin-cli'; grant_type = 'password'; username = $adminUser; password = $adminPassword } `
    -ContentType 'application/x-www-form-urlencoded').access_token
$headers = @{ Authorization = "Bearer $admin" }
$client = (Invoke-RestMethod -Headers $headers -Uri "$base/admin/realms/microservicios/clients?clientId=$clientId")[0]
$secret = (Invoke-RestMethod -Headers $headers -Uri "$base/admin/realms/microservicios/clients/$($client.id)/client-secret").value
$token = (Invoke-RestMethod -Method Post -Uri "$issuer/protocol/openid-connect/token" `
    -Body @{ client_id = $clientId; client_secret = $secret; grant_type = 'password'; username = $adminUser; password = $adminPassword; scope = 'openid' } `
    -ContentType 'application/x-www-form-urlencoded').access_token

$logDirectory = Join-Path (Get-Location) 'reporting-service\target'
$stdout = Join-Path $logDirectory 'security-runtime.stdout.log'
$stderr = Join-Path $logDirectory 'security-runtime.stderr.log'
$process = Start-Process -WindowStyle Hidden -FilePath 'java' `
    -ArgumentList '-jar', 'reporting-service\target\reporting-service-0.1.0-SNAPSHOT.jar', '--server.port=8090' `
    -WorkingDirectory (Get-Location) -RedirectStandardOutput $stdout -RedirectStandardError $stderr -PassThru
try {
    $ready = $false
    for ($i = 0; $i -lt 30; $i++) {
        Start-Sleep -Seconds 1
        try {
            if ((Invoke-WebRequest -Uri 'http://localhost:8090/actuator/health' -UseBasicParsing).StatusCode -eq 200) {
                $ready = $true
                break
            }
        } catch {}
    }
    if (-not $ready) { throw 'Reporting service did not start on port 8090.' }

    $withoutToken = 0
    try { Invoke-WebRequest -Uri 'http://localhost:8090/protected-check' -UseBasicParsing | Out-Null }
    catch { $withoutToken = $_.Exception.Response.StatusCode.value__ }
    $withToken = 0
    try { Invoke-WebRequest -Uri 'http://localhost:8090/protected-check' -Headers @{ Authorization = "Bearer $token" } -UseBasicParsing | Out-Null }
    catch { $withToken = $_.Exception.Response.StatusCode.value__ }
    if ($withoutToken -ne 401 -or $withToken -ne 404) {
        throw "Unexpected resource-server statuses: unauthenticated=$withoutToken authenticated=$withToken"
    }
    Write-Output 'PASS: resource server rejects unauthenticated requests and validates the Keycloak JWT before routing.'
}
finally {
    Stop-Process -Id $process.Id -Force -ErrorAction SilentlyContinue
}
