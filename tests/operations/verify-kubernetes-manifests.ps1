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
    # Without a configured cluster, kubectl cannot download OpenAPI schemas. Client dry-run
    # still parses every object and catches invalid Kubernetes object encoding.
    & $kubectl.Source 'apply' '--dry-run=client' '--validate=false' '-f' $manifestDirectory
    if ($LASTEXITCODE -ne 0) { throw 'kubectl client-side validation failed.' }
} else {
    throw 'Install kubectl or kubeconform, then rerun this manifest validation.'
}

Write-Host "PASS: validated $($manifests.Count) Kubernetes manifests."
