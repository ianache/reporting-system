[CmdletBinding()]
param(
    [switch]$StaticOnly
)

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

$allManifestContent = ($manifests | ForEach-Object { Get-Content -LiteralPath $_.FullName -Raw }) -join "`n"
$imageReferences = [regex]::Matches($allManifestContent, '(?m)^\s*image:\s*([^\s#]+)')
foreach ($match in $imageReferences) {
    $image = $match.Groups[1].Value
    if ($image -match '(?i):latest$|REPLACE_WITH|<tag>|<version>') {
        throw "Kubernetes image reference must be immutable or explicitly versioned: $image"
    }
}

$cubeManifest = Get-Content -LiteralPath (Join-Path $manifestDirectory 'cube.yaml') -Raw
$workerManifest = Get-Content -LiteralPath (Join-Path $manifestDirectory 'cube-refresh-worker.yaml') -Raw
$configManifest = Get-Content -LiteralPath (Join-Path $manifestDirectory 'configmap.yaml') -Raw
$observabilityManifest = Get-Content -LiteralPath (Join-Path $manifestDirectory 'observability.yaml') -Raw
$cubeModels = Get-ChildItem -LiteralPath (Join-Path $repositoryRoot 'cube\model\cubes') -Filter '*.yml' -File
foreach ($model in $cubeModels) {
    if ($cubeManifest -notmatch "(?m)^\s{2}$([regex]::Escape($model.Name)):\s*\|") {
        throw "cube-schema ConfigMap does not project model content for $($model.Name)."
    }
    if ($cubeManifest -notmatch "(?m)path:\s*model/cubes/$([regex]::Escape($model.Name))") {
        throw "cube-schema volume does not project $($model.Name) to model/cubes."
    }
    if ($workerManifest -notmatch "(?m)path:\s*model/cubes/$([regex]::Escape($model.Name))") {
        throw "Refresh-worker volume does not project $($model.Name) to model/cubes."
    }
}
foreach ($requiredFile in @('cube.js', 'readiness.js')) {
    if ($cubeManifest -notmatch "(?m)^\s{2}$([regex]::Escape($requiredFile)):\s*\|") {
        throw "cube-schema ConfigMap does not contain $requiredFile."
    }
}
$readinessStart = $cubeManifest.IndexOf('  readiness.js: |')
$firstModelStart = $cubeManifest.IndexOf('  unit_daily_activity.yml: |')
if ($readinessStart -lt 0 -or $firstModelStart -le $readinessStart) {
    throw 'Cube readiness script block cannot be isolated from the schema ConfigMap.'
}
$readinessScript = $cubeManifest.Substring($readinessStart, $firstModelStart - $readinessStart)
foreach ($requiredModel in @('unit_daily_activity', 'trip_summary', 'alert_summary', 'alert_daily_summary', 'vehicle_activity_view')) {
    if ($readinessScript -notmatch [regex]::Escape($requiredModel)) {
        throw "Cube metadata readiness does not require model $requiredModel."
    }
}
$node = Get-Command node -ErrorAction SilentlyContinue
if (-not $node) { throw 'Node is required to syntax-check the projected Cube readiness script.' }
$readinessPath = Join-Path ([System.IO.Path]::GetTempPath()) "cl2-cube-readiness-$PID.js"
try {
    $readinessLines = @($readinessScript -split "`r?`n" | Select-Object -Skip 1 | ForEach-Object {
        if ($_.StartsWith('    ')) { $_.Substring(4) } else { $_ }
    })
    Set-Content -LiteralPath $readinessPath -Value $readinessLines -Encoding UTF8
    & $node.Source '--check' $readinessPath
    if ($LASTEXITCODE -ne 0) { throw 'Projected Cube readiness script has invalid JavaScript syntax.' }
}
finally {
    Remove-Item -LiteralPath $readinessPath -Force -ErrorAction SilentlyContinue
}
if ($cubeManifest -notmatch '(?s)readinessProbe:.*node.*?/cube/conf/readiness\.js') {
    throw 'Cube readiness must execute the authenticated metadata/model readiness check.'
}
if ($workerManifest -notmatch '(?m)mountPath:\s*/cube/conf' -or $workerManifest -notmatch 'name:\s*cube-schema') {
    throw 'Refresh worker must mount the complete cube-schema projection.'
}
if ($configManifest -match '(?m)^\s{2}CUBE_TENANT_IDS:') {
    throw 'Kubernetes tenant registry must have one source of truth: REPORTING_TENANT_IDS.'
}
foreach ($manifestContent in @($cubeManifest, $workerManifest)) {
    if ($manifestContent -notmatch '(?s)name:\s*CUBE_TENANT_IDS\s+valueFrom:\s*\{\s*configMapKeyRef:\s*\{\s*name:\s*reporting-config,\s*key:\s*REPORTING_TENANT_IDS') {
        throw 'Cube containers must source CUBE_TENANT_IDS from REPORTING_TENANT_IDS.'
    }
}
foreach ($grafanaContract in @('name: grafana', '/etc/grafana/provisioning/datasources', '/etc/grafana/provisioning/dashboards', 'cl2-reporting.json')) {
    if ($observabilityManifest -notmatch [regex]::Escape($grafanaContract)) {
        throw "Kubernetes observability package is missing Grafana contract: $grafanaContract"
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
if ($StaticOnly) {
    Write-Host "PASS: statically validated $($manifests.Count) Kubernetes manifests."
    exit 0
} elseif ($kubeconform) {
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
