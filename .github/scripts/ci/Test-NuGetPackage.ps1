[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string]$PackagePath,
    [Parameter(Mandatory)] [string]$PackageVersion,
    [Parameter(Mandatory)] [string]$PackageId,
    [string[]]$ExpectedFrameworks = @('net8.0', 'net10.0', 'net11.0')
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$packageRoot = (Resolve-Path $PackagePath).Path
$packageFile = Join-Path $packageRoot "$PackageId.$PackageVersion.nupkg"
$symbolsFile = Join-Path $packageRoot "$PackageId.$PackageVersion.snupkg"
foreach ($file in @($packageFile, $symbolsFile)) {
    if (-not (Test-Path $file -PathType Leaf)) { throw "Required package '$file' was not found." }
}
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
function Get-ArchiveEntries([string]$Path) {
    $archive = [System.IO.Compression.ZipFile]::OpenRead($Path)
    try { return @($archive.Entries.FullName) }
    finally { $archive.Dispose() }
}
$packageEntries = Get-ArchiveEntries $packageFile
$symbolEntries = Get-ArchiveEntries $symbolsFile
foreach ($framework in $ExpectedFrameworks) {
    if (-not ($packageEntries -match "^lib/$framework/$([Regex]::Escape($PackageId))\.dll$")) { throw "Package does not contain the assembly for $framework." }
    if (-not ($packageEntries -match "^lib/$framework/$([Regex]::Escape($PackageId))\.xml$")) { throw "Package does not contain XML API documentation for $framework." }
    if (-not ($symbolEntries -match "^lib/$framework/$([Regex]::Escape($PackageId))\.pdb$")) { throw "Symbol package does not contain a PDB for $framework." }
}
if ($packageEntries -match '^lib/netstandard') { throw 'Package unexpectedly contains a .NET Standard asset.' }
foreach ($required in @('README.md')) { if ($packageEntries -notcontains $required) { throw "Package is missing $required." } }
$archive = [System.IO.Compression.ZipFile]::OpenRead($packageFile)
try {
    $nuspecEntry = $archive.Entries | Where-Object FullName -Like '*.nuspec' | Select-Object -First 1
    if ($null -eq $nuspecEntry) { throw 'Package does not contain a .nuspec.' }
    $reader = [System.IO.StreamReader]::new($nuspecEntry.Open())
    try { [xml]$nuspec = $reader.ReadToEnd() } finally { $reader.Dispose() }
    $repository = $nuspec.package.metadata.repository
    if ($null -eq $repository -or $repository.type -ne 'git' -or [string]::IsNullOrWhiteSpace([string]$repository.url)) { throw 'Package metadata is missing repository type and URL.' }
    foreach ($framework in $ExpectedFrameworks) {
        $group = @($nuspec.package.metadata.dependencies.group) | Where-Object targetFramework -eq $framework | Select-Object -First 1
        if ($null -eq $group) { throw "Package dependencies do not contain a $framework group." }
    }
}
finally { $archive.Dispose() }
$consumerRoot = Join-Path $packageRoot 'consumer-validation'
Remove-Item $consumerRoot -Recurse -Force -ErrorAction SilentlyContinue
try {
    foreach ($framework in $ExpectedFrameworks) {
        $projectRoot = Join-Path $consumerRoot $framework
        New-Item $projectRoot -ItemType Directory -Force | Out-Null
        @"
<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup>
    <TargetFramework>$framework</TargetFramework>
    <ImplicitUsings>enable</ImplicitUsings>
    <Nullable>enable</Nullable>
  </PropertyGroup>
  <ItemGroup>
    <PackageReference Include="$PackageId" Version="$PackageVersion" />
  </ItemGroup>
</Project>
"@ | Set-Content (Join-Path $projectRoot 'Consumer.csproj') -Encoding utf8
        @"
using $PackageId;

public static class Consumer
{
    public static string AssemblyName => typeof(Consumer).Assembly.GetName().Name!;
}
"@ | Set-Content (Join-Path $projectRoot 'Consumer.cs') -Encoding utf8
        $escapedSource = [System.Security.SecurityElement]::Escape($packageRoot)
        @"
<configuration>
  <packageSources>
    <clear />
    <add key="package-output" value="$escapedSource" />
    <add key="nuget.org" value="https://api.nuget.org/v3/index.json" />
  </packageSources>
</configuration>
"@ | Set-Content (Join-Path $projectRoot 'NuGet.Config') -Encoding utf8
        & dotnet restore (Join-Path $projectRoot 'Consumer.csproj') --configfile (Join-Path $projectRoot 'NuGet.Config')
        if ($LASTEXITCODE -ne 0) { throw "Consumer restore failed for $framework." }
        & dotnet build (Join-Path $projectRoot 'Consumer.csproj') --configuration Release --no-restore -warnaserror
        if ($LASTEXITCODE -ne 0) { throw "Consumer build failed for $framework." }
    }
}
finally { Remove-Item $consumerRoot -Recurse -Force -ErrorAction SilentlyContinue }
Write-Host "Validated '$PackageId' $PackageVersion, symbols, metadata, docs, and consumers for $($ExpectedFrameworks -join ', ')."
