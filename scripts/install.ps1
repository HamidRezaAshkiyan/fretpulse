#Requires -Version 7.0
[CmdletBinding()]
param(
    [ValidateSet('x64', 'ARM64')]
    [string]$Platform = 'x64'
)

$ErrorActionPreference = 'Stop'
$RepoRoot = Split-Path -Parent $PSScriptRoot
$BuildOut = Join-Path $RepoRoot "windows\dist\FretPulse-v1.0.0-Windows-$Platform"

if (-not (Test-Path (Join-Path $BuildOut 'FretPulse.App.exe'))) {
    & (Join-Path $PSScriptRoot 'build.ps1') -Configuration Release -Platform $Platform
}

$InstallDir = Join-Path $env:LOCALAPPDATA 'Programs\FretPulse'
Write-Host "==> Installing FretPulse to $InstallDir..." -ForegroundColor Cyan
New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
Copy-Item -Path "$BuildOut\*" -Destination $InstallDir -Recurse -Force

$StartMenuDir = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs'
$ShortcutPath = Join-Path $StartMenuDir 'FretPulse.lnk'
$WshShell = New-Object -ComObject WScript.Shell
$Shortcut = $WshShell.CreateShortcut($ShortcutPath)
$Shortcut.TargetPath = Join-Path $InstallDir 'FretPulse.App.exe'
$Shortcut.WorkingDirectory = $InstallDir
$Shortcut.IconLocation = Join-Path $InstallDir 'Assets\AppIcon.ico'
$Shortcut.Save()

Write-Host "==> FretPulse installed and added to Start Menu!" -ForegroundColor Green
