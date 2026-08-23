$ErrorActionPreference = 'Stop'

$issuer = if ($env:KEYCLOAK_ISSUER_URI) { $env:KEYCLOAK_ISSUER_URI } else { 'https://oauth2.qa.comsatel.com.pe/realms/microservicios' }
$base = $issuer -replace '/realms/microservicios$', ''
$adminUser = if ($env:KEYCLOAK_ADMIN_USER) { $env:KEYCLOAK_ADMIN_USER } else { 'user' }
$clientId = if ($env:KEYCLOAK_CLIENT_ID) { $env:KEYCLOAK_CLIENT_ID } else { 'tenants-reporting-service' }
$adminPassword = $env:KEYCLOAK_ADMIN_PASSWORD
if ([string]::IsNullOrWhiteSpace($adminPassword)) { throw 'Set KEYCLOAK_ADMIN_PASSWORD before running this verification.' }
$tenantClaimName = if ($env:REPORTING_TENANT_CLAIM) { $env:REPORTING_TENANT_CLAIM } else { 'tenant_id' }

$admin = (Invoke-RestMethod -Method Post -Uri "$base/realms/master/protocol/openid-connect/token" `
    -Body @{ client_id = 'admin-cli'; grant_type = 'password'; username = $adminUser; password = $adminPassword } `
    -ContentType 'application/x-www-form-urlencoded').access_token
$headers = @{ Authorization = "Bearer $admin" }
$client = (Invoke-RestMethod -Headers $headers -Uri "$base/admin/realms/microservicios/clients?clientId=$clientId")[0]
$secret = (Invoke-RestMethod -Headers $headers -Uri "$base/admin/realms/microservicios/clients/$($client.id)/client-secret").value
$token = (Invoke-RestMethod -Method Post -Uri "$issuer/protocol/openid-connect/token" `
    -Body @{ client_id = $clientId; client_secret = $secret; grant_type = 'password'; username = $adminUser; password = $adminPassword; scope = 'openid' } `
    -ContentType 'application/x-www-form-urlencoded').access_token

$parts = $token.Split('.')
$payload = $parts[1].Replace('-', '+').Replace('_', '/')
while ($payload.Length % 4) { $payload += '=' }
$claims = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($payload)) | ConvertFrom-Json
if ($claims.iss -ne $issuer) { throw "Unexpected issuer: $($claims.iss)" }
$tenantProperty = $claims.PSObject.Properties[$tenantClaimName]
$tenantClaim = if ($null -eq $tenantProperty) { $null } else { $tenantProperty.Value }
if ([string]::IsNullOrWhiteSpace([string]$tenantClaim)) { throw "$tenantClaimName claim is absent." }
Write-Output "PASS: Keycloak token issuer=$($claims.iss), client=$($claims.azp), $tenantClaimName claim present."
