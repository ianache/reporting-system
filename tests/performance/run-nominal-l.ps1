[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateSet('M', 'L')]
    [string]$Dataset = 'L',
    [ValidateSet('P1', 'P2', 'P3', 'P4', 'P5')]
    [string]$Profile = 'P5',
    [int]$Vus = 10,
    [string]$Duration = '20s',
    [string]$TenantId = 'TENANT-001',
    [string]$Schema,
    [string]$OutputDirectory = 'tests/performance/results'
)

$ErrorActionPreference = 'Stop'

function Get-RequiredFreeBytes([string]$Scale) {
    switch ($Scale) {
        'M' { return [long](8GB) }
        'L' { return [long](64GB) }
    }
}

function Get-FreeBytes([string]$Path) {
    $absolutePath = [IO.Path]::GetFullPath($Path)
    $root = [IO.Path]::GetPathRoot($absolutePath)
    $driveName = $root.TrimEnd('\', ':')
    $drive = Get-PSDrive -Name $driveName -PSProvider FileSystem
    return [long]$drive.Free
}

$requiredBytes = Get-RequiredFreeBytes $Dataset
$availableBytes = Get-FreeBytes $OutputDirectory
if ($availableBytes -lt $requiredBytes) {
    $requiredGiB = [math]::Round($requiredBytes / 1GB, 0)
    throw "Insufficient free disk for dataset ${Dataset}: requires $requiredBytes bytes ($requiredGiB GiB), available $availableBytes bytes. Free the required capacity or use a larger benchmark host; no $Dataset dataset was generated or loaded."
}

if ($WhatIfPreference) {
    Write-Output "WhatIf: dataset $Dataset passed the $requiredBytes-byte disk preflight; generation, loading, and raw/preaggregation measurements were not run."
    return
}

if ([string]::IsNullOrWhiteSpace($env:CUBE_TOKEN)) {
    throw 'Set CUBE_TOKEN to a short-lived Cube JWT before running the nominal benchmark.'
}

$schema = if ([string]::IsNullOrWhiteSpace($Schema)) { "benchmark_$($Dataset.ToLowerInvariant())" } else { $Schema }
if ($env:CUBEJS_DB_SCHEMA -ne $schema) {
    throw "Cube must be restarted with CUBEJS_DB_SCHEMA=$schema before measuring dataset $Dataset; refusing to benchmark a different schema."
}

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$datasetDirectory = Join-Path $OutputDirectory "dataset-$Dataset-$stamp"
$resultDirectory = Join-Path $OutputDirectory "$Dataset-$Profile-$stamp"
if (-not $PSCmdlet.ShouldProcess($datasetDirectory, "generate and load dataset $Dataset")) { return }

New-Item -ItemType Directory -Force -Path $datasetDirectory, $resultDirectory | Out-Null
& python lakehouse/generator/generate.py --seed 20260822 --scale $Dataset --output-dir $datasetDirectory
if ($LASTEXITCODE -ne 0) { throw "Dataset generation failed with exit code $LASTEXITCODE." }
& python lakehouse/generator/load_trino.py --dataset-dir $datasetDirectory --schema $schema
if ($LASTEXITCODE -ne 0) { throw "Dataset loading failed with exit code $LASTEXITCODE." }

$comparison = Join-Path $PSScriptRoot 'compare-raw-preaggregation.ps1'
& $comparison -QueryMode raw -Dataset $Dataset -Profile $Profile -Vus $Vus -Duration $Duration `
    -TenantId $TenantId -OutputDirectory $resultDirectory
& $comparison -QueryMode preaggregation -Dataset $Dataset -Profile $Profile -Vus $Vus -Duration $Duration `
    -TenantId $TenantId -OutputDirectory $resultDirectory

Write-Output "Nominal benchmark recorded: dataset=$Dataset schema=$schema directory=$resultDirectory"
