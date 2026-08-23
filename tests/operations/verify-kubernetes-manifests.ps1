[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

$repositoryRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$manifestDirectory = Join-Path $repositoryRoot 'k8s'

if (-not (Test-Path -LiteralPath $manifestDirectory -PathType Container)) {
    throw "Kubernetes manifest directory is missing: $manifestDirectory"
}

$manifests = Get-ChildItem -LiteralPath $manifestDirectory -Filter '*.yaml' -File | Sort-Object Name
if ($manifests.Count -eq 0) {
    throw "No Kubernetes YAML manifests found in $manifestDirectory"
}

$composeDefaultPattern = '(?i)(minio123|phase0-secret|phase0-grafana)'
foreach ($manifest in $manifests) {
    $content = Get-Content -LiteralPath $manifest.FullName -Raw
    if ($content -match $composeDefaultPattern) {
        throw "Manifest contains a plaintext Compose default: $($manifest.Name)"
    }
}

$deployments = Select-String -LiteralPath $manifests.FullName -Pattern '^kind:\s*Deployment\s*$' -CaseSensitive:$false
foreach ($deployment in $deployments) {
    $manifestContent = Get-Content -LiteralPath $deployment.Path -Raw
    if ($manifestContent -notmatch '(?ms)readinessProbe:' -or $manifestContent -notmatch '(?ms)livenessProbe:') {
        throw "Deployment manifest must define readinessProbe and livenessProbe: $([System.IO.Path]::GetFileName($deployment.Path))"
    }
}

$kubeconform = Get-Command kubeconform -ErrorAction SilentlyContinue
$kubectl = Get-Command kubectl -ErrorAction SilentlyContinue
if ($kubeconform) {
    & $kubeconform.Source '-strict' '-summary' $manifests.FullName
    if ($LASTEXITCODE -ne 0) { throw 'kubeconform validation failed.' }
} elseif ($kubectl) {
    # Native-command stderr is promoted to an error under $ErrorActionPreference = Stop.
    # Capture the exit code so an unreachable cluster produces our remediation instead.
    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    & $kubectl.Source 'cluster-info' '--request-timeout=5s' 2>$null | Out-Null
    $clusterInfoExitCode = $LASTEXITCODE
    $ErrorActionPreference = $previousErrorActionPreference
    if ($clusterInfoExitCode -ne 0) {
        throw 'VALIDATION UNAVAILABLE: kubectl is installed but its cluster is unreachable. Configure a reachable kubectl context, or install kubeconform for offline validation.'
    }
    & $kubectl.Source 'apply' '--dry-run=server' '--validate=true' '-f' $manifestDirectory
    if ($LASTEXITCODE -ne 0) { throw 'kubectl server-side manifest validation failed.' }
} else {
    throw 'VALIDATION UNAVAILABLE: install kubeconform for offline validation, or install kubectl and configure a reachable cluster context.'
}

Write-Host "PASS: validated $($manifests.Count) Kubernetes manifests."
