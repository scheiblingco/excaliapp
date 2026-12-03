<#
.SYNOPSIS
    Builds the excaliapp MSI installer with WiX v6.

.DESCRIPTION
    Wraps `dotnet build installer.wixproj`. The WiX SDK and extensions are restored
    from NuGet, so only the .NET SDK is required (no global `wix` tool).

.PARAMETER Version
    Product version. A leading "v" is stripped; the rest must be numeric x.y.z
    (Windows Installer ignores a fourth field for upgrades). Default: 0.0.0

.PARAMETER BinaryPath
    Path to the Wails-built excaliapp.exe. Default: <repo>\build\bin\excaliapp.exe

.PARAMETER OutputDir
    Where excaliapp-<Version>-x64.msi is written. Default: <repo>\build\bin

.EXAMPLE
    wails build -platform windows/amd64
    .\installer\build-msi.ps1 -Version 0.4.0

.NOTES
    Install for current user:   msiexec /i excaliapp-<Version>-x64.msi
    Install for all users:      msiexec /i excaliapp-<Version>-x64.msi ALLUSERS=1   (elevated)
    Silent:                     add /qn; DESKTOPSHORTCUT=0 skips the desktop shortcut
#>
[CmdletBinding()]
param(
    [string]$Version    = "0.0.0",
    [string]$BinaryPath = "",
    [string]$OutputDir  = ""
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$scriptDir = $PSScriptRoot
$repoRoot  = (Resolve-Path (Join-Path $scriptDir "..")).Path

$Version = $Version -replace '^v', ''
if ($Version -notmatch '^\d+\.\d+\.\d+(\.\d+)?$') {
    throw "Version '$Version' is not a valid MSI version (expected numeric x.y.z)."
}

if (-not $BinaryPath) { $BinaryPath = Join-Path $repoRoot "build\bin\excaliapp.exe" }
if (-not (Test-Path $BinaryPath)) {
    throw "excaliapp.exe not found at '$BinaryPath'. Run 'wails build -platform windows/amd64' first or pass -BinaryPath."
}
$BinaryPath = (Resolve-Path $BinaryPath).Path

$iconPath = Join-Path $repoRoot "build\windows\icon.ico"
if (-not (Test-Path $iconPath)) { throw "Icon not found at '$iconPath'." }

if (-not $OutputDir) { $OutputDir = Join-Path $repoRoot "build\bin" }
New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
$OutputDir = (Resolve-Path $OutputDir).Path

if (-not (Get-Command dotnet -ErrorAction SilentlyContinue)) {
    throw "'dotnet' not found. Install the .NET SDK: https://dotnet.microsoft.com/download"
}

$objDir = Join-Path $OutputDir "_msi_obj"
$dotnetArgs = @(
    "build", (Join-Path $scriptDir "installer.wixproj"),
    "-c", "Release",
    "-p:ExcaliappVersion=$Version",
    "-p:ExcaliappBinaryPath=$BinaryPath",
    "-p:ExcaliappIconPath=$iconPath",
    "-p:OutputPath=$objDir\",
    "-p:BaseIntermediateOutputPath=$objDir\obj\",
    "-nologo"
)

Write-Host "==> dotnet $($dotnetArgs -join ' ')" -ForegroundColor Cyan
& dotnet @dotnetArgs
if ($LASTEXITCODE -ne 0) { throw "MSI build failed (exit $LASTEXITCODE)" }

$msiFile = Join-Path $OutputDir "excaliapp-$Version-x64.msi"
Move-Item -Force (Join-Path $objDir "excaliapp.msi") $msiFile
Remove-Item -Recurse -Force $objDir

Write-Host ""
Write-Host "MSI built: $msiFile" -ForegroundColor Green
