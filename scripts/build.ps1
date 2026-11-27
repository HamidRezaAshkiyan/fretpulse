#Requires -Version 7.0
[CmdletBinding()]
param(
    [ValidateSet('Debug', 'Release')]
    [string]$Configuration = 'Release',

    [ValidateSet('x64', 'ARM64')]
    [string]$Platform = 'x64',

    [string]$Version = '1.0.0',

    [switch]$SkipInstaller,

    [switch]$RequireInstaller
)

$ErrorActionPreference = 'Stop'
$RepoRoot = Split-Path -Parent $PSScriptRoot
$WinDir = Join-Path $RepoRoot 'windows'
$DistDir = Join-Path $WinDir 'dist'
$CleanVersion = $Version.StartsWith('v') ? $Version.Substring(1) : $Version
$Tag = "v$CleanVersion"
$Rid = $Platform -eq 'ARM64' ? 'win-arm64' : 'win-x64'

Write-Host "==> Running FretPulse.Core xUnit tests..." -ForegroundColor Cyan
dotnet test (Join-Path $WinDir 'tests\FretPulse.Core.Tests\FretPulse.Core.Tests.csproj') -c $Configuration
if ($LASTEXITCODE -ne 0) { throw "dotnet test failed with exit code $LASTEXITCODE" }

Write-Host "==> Publishing FretPulse.App ($Configuration | $Platform)..." -ForegroundColor Cyan
$OutDir = Join-Path $DistDir "FretPulse-$Tag-Windows-$Platform"
if (Test-Path $OutDir) { Remove-Item -Recurse -Force $OutDir }

dotnet publish (Join-Path $WinDir 'src\FretPulse.App\FretPulse.App.csproj') `
    -c $Configuration `
    -r $Rid `
    -p:Platform=$Platform `
    -o $OutDir
if ($LASTEXITCODE -ne 0) { throw "dotnet publish failed with exit code $LASTEXITCODE" }

$ZipPath = Join-Path $DistDir "FretPulse-$Tag-Windows-$Platform.zip"
Compress-Archive -Path "$OutDir\*" -DestinationPath $ZipPath -Force
Write-Host "==> Windows ZIP package ready: $ZipPath" -ForegroundColor Green

if (-not $SkipInstaller) {
    $IssPath = Join-Path $WinDir 'installer\FretPulse.iss'
    $IsccCmd = Get-Command iscc -ErrorAction SilentlyContinue
    $IsccPath = if ($IsccCmd) {
        $IsccCmd.Source
    } else {
        @(
            'C:\Program Files (x86)\Inno Setup 6\ISCC.exe',
            'C:\Program Files\Inno Setup 6\ISCC.exe'
        ) | Where-Object { Test-Path $_ } | Select-Object -First 1
    }

    if ($IsccPath) {
        Write-Host "==> Building Windows Setup installer (.exe) with Inno Setup..." -ForegroundColor Cyan
        & $IsccPath `
            "/DAppVersion=$CleanVersion" `
            "/DAppTag=$Tag" `
            "/DAppPlatform=$Platform" `
            "/DSourceDir=$OutDir" `
            "/DOutputDir=$DistDir" `
            $IssPath
        if ($LASTEXITCODE -ne 0) { throw "ISCC.exe failed with exit code $LASTEXITCODE" }

        $SetupExe = Join-Path $DistDir "FretPulse-$Tag-Windows-$Platform-Setup.exe"
        Write-Host "==> Windows Setup installer ready: $SetupExe" -ForegroundColor Green
    } elseif ($RequireInstaller) {
        throw "Inno Setup 6 (ISCC.exe) was not found. Install it via 'choco install innosetup -y' or 'winget install JRSoftware.InnoSetup'."
    } else {
        Write-Warning "Inno Setup 6 (ISCC.exe) not found — skipping .exe installer creation. Install Inno Setup 6 to build FretPulse-$Tag-Windows-$Platform-Setup.exe."
    }
}
