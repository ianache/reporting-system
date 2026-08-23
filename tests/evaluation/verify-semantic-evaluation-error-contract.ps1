param(
    [string]$RunnerPath = (Join-Path $PSScriptRoot 'run-semantic-evaluation.ps1'),
    [string]$FixturePath = (Join-Path $PSScriptRoot 'semantic-evaluation.json')
)

$ErrorActionPreference = 'Stop'
$runner = Get-Content -Raw -LiteralPath $RunnerPath
$fixture = Get-Content -Raw -LiteralPath $FixturePath | ConvertFrom-Json
$invalidMember = @($fixture.cases | Where-Object { $_.name -eq 'invalid-member' })

if ($invalidMember.Count -ne 1 -or $invalidMember[0].expectedError -ne 'INVALID_SEMANTIC_QUERY') {
    throw 'Fixture must declare exactly one invalid-member case expecting INVALID_SEMANTIC_QUERY.'
}
if ($runner -notmatch 'Content\.ReadAsStringAsync\(\)\.GetAwaiter\(\)\.GetResult\(\)') {
    throw 'PowerShell 7 HttpResponseMessage error-body handling is missing.'
}
if ($runner -notmatch 'GetResponseStream\(\)') {
    throw 'Windows PowerShell WebResponse error-body fallback is missing.'
}
if ($runner -notmatch '\$errorCode -eq \$case\.expectedError') {
    throw 'INVALID_SEMANTIC_QUERY is not recognized by the expected-error contract.'
}
if ($runner -notmatch 'Write-Output "PASS: \$\(\$case\.name\)"') {
    throw 'Recognized expected errors must produce a PASS result.'
}

Write-Output 'PASS: INVALID_SEMANTIC_QUERY error contract is recognized for PowerShell 7 and Windows PowerShell response APIs.'
