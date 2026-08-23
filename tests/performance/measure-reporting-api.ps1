param(
    [int]$Requests = 20,
    [int]$Port = 8091
)

$ErrorActionPreference = 'Stop'
$issuer = if ($env:KEYCLOAK_ISSUER_URI) { $env:KEYCLOAK_ISSUER_URI } else { 'https://oauth2.qa.comsatel.com.pe/realms/microservicios' }
$clientId = if ($env:KEYCLOAK_CLIENT_ID) { $env:KEYCLOAK_CLIENT_ID } else { 'tenants-reporting-service' }
$username = if ($env:KEYCLOAK_USERNAME) { $env:KEYCLOAK_USERNAME } else { 'user' }
$password = $env:KEYCLOAK_PASSWORD
if ([string]::IsNullOrWhiteSpace($password)) { throw 'Set KEYCLOAK_PASSWORD before running this measurement.' }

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

$jar = Join-Path (Get-Location) 'reporting-service\target\benchmark-api'
$stdout = "$jar.stdout.log"
$stderr = "$jar.stderr.log"
$process = Start-Process -WindowStyle Hidden -FilePath 'java' `
    -ArgumentList '-jar', 'reporting-service\target\reporting-service-0.1.0-SNAPSHOT.jar', "--server.port=$Port" `
    -WorkingDirectory (Get-Location) -RedirectStandardOutput $stdout -RedirectStandardError $stderr -PassThru
try {
    $ready = $false
    for ($i = 0; $i -lt 30; $i++) {
        Start-Sleep -Seconds 1
        try {
            if ((Invoke-WebRequest -Uri "http://localhost:$Port/actuator/health" -UseBasicParsing).StatusCode -eq 200) {
                $ready = $true
                break
            }
        } catch {}
    }
    if (-not $ready) { throw "Reporting service did not start on port $Port." }

    $body = '{"dataset":"vehicleActivity","dimensions":[{"id":"unit.id"}],"metrics":[{"id":"distance.total"}],"filters":[],"sorts":[]}'
    $times = @()
    $statuses = @()
    for ($i = 0; $i -lt $Requests; $i++) {
        $watch = [Diagnostics.Stopwatch]::StartNew()
        try {
            $response = Invoke-WebRequest -Method Post -Uri "http://localhost:$Port/api/v1/semantic/query" `
                -Headers @{ Authorization = "Bearer $token" } -ContentType 'application/json' -Body $body -UseBasicParsing
            $statuses += $response.StatusCode
        } catch {
            $statuses += $_.Exception.Response.StatusCode.value__
        }
        $watch.Stop()
        $times += $watch.Elapsed.TotalMilliseconds
    }
    $sorted = $times | Sort-Object
    $p95 = $sorted[[Math]::Ceiling($sorted.Count * 0.95) - 1]
    [pscustomobject]@{
        requests = $Requests
        success = @($statuses | Where-Object { $_ -eq 200 }).Count
        errors = @($statuses | Where-Object { $_ -ne 200 }).Count
        avg_ms = [math]::Round(($times | Measure-Object -Average).Average, 2)
        p95_ms = [math]::Round($p95, 2)
        min_ms = [math]::Round(($times | Measure-Object -Minimum).Minimum, 2)
        max_ms = [math]::Round(($times | Measure-Object -Maximum).Maximum, 2)
    } | Format-List
}
finally {
    Stop-Process -Id $process.Id -Force -ErrorAction SilentlyContinue
}
