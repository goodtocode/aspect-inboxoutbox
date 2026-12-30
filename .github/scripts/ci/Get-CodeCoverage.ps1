[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string]$TestProject,
    [string]$Configuration = 'Release',
    [string]$Framework = 'net11.0',
    [ValidateRange(0, 100)] [double]$MinimumLineCoverage = 60
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$project = (Resolve-Path $TestProject).Path
$root = Split-Path (Split-Path (Split-Path $project -Parent) -Parent) -Parent
$output = Join-Path $root "artifacts/coverage/$Framework.cobertura.xml"
New-Item (Split-Path $output -Parent) -ItemType Directory -Force | Out-Null
Remove-Item $output -Force -ErrorAction SilentlyContinue
& dotnet run --project $project --framework $Framework --configuration $Configuration --no-build -- `
    --coverage `
    --coverage-output-format cobertura `
    --coverage-output $output `
    --results-directory (Split-Path $output -Parent)
if ($LASTEXITCODE -ne 0) { throw "Coverage test execution failed for $Framework." }
if (-not (Test-Path $output -PathType Leaf)) { throw "Coverage output was not generated at '$output'." }
[xml]$coverage = Get-Content $output -Raw
$lineCoverage = [Math]::Round(([double]$coverage.coverage.'line-rate') * 100, 2)
if ($lineCoverage -lt $MinimumLineCoverage) { throw "Line coverage $lineCoverage% is below the required $MinimumLineCoverage%." }
Write-Host "Line coverage: $lineCoverage% (minimum $MinimumLineCoverage%)."
