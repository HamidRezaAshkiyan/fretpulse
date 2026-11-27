#Requires -Version 7.0
[CmdletBinding()]
param(
    [ValidateSet('Debug', 'Release')]
    [string]$Configuration = 'Release',

    [ValidateSet('x64', 'ARM64')]
    [string]$Platform = 'x64',

    [string]$Version = '1.0.0'
)

$ErrorActionPreference = 'Stop'
$RepoRoot = Split-Path -Parent $PSScriptRoot
$WinDir = Join-Path $RepoRoot 'windows'
$DistDir = Join-Path $WinDir 'dist'
$Tag = $Version.StartsWith('v') ? $Version : "v$Version"
$Rid = $Platform -eq 'ARM64' ? 'win-arm64' : 'win-x64'

Write-Host "==> Running FretPulse.Core xUnit tests..." -ForegroundColor Cyan
dotnet test (Join-Path $WinDir 'tests\FretPulse.Core.Tests\FretPulse.Core.Tests.csproj') -c $Configuration

Write-Host "==> Publishing FretPulse.App ($Configuration | $Platform)..." -ForegroundColor Cyan
$OutDir = Join-Path $DistDir "FretPulse-$Tag-Windows-$Platform"
if (Test-Path $OutDir) { Remove-Item -Recurse -Force $OutDir }

dotnet publish (Join-Path $WinDir 'src\FretPulse.App\FretPulse.App.csproj') `
    -c $Configuration `
    -r $Rid `
    -p:Platform=$Platform `
    -o $OutDir

$ZipPath = Join-Path $DistDir "FretPulse-$Tag-Windows-$Platform.zip"
Compress-Archive -Path "$OutDir\*" -DestinationPath $ZipPath -Force

Write-Host "==> Windows package ready: $ZipPath" -ForegroundColor Green
