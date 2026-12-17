# ECHOBOUND Autonomous AI Studio - Dependency Update & Clean Helper
# Usage:
#   Tools\update_environment.ps1           (DryRun status check)
#   Tools\update_environment.ps1 -Apply    (Re-sync .venv & Tools\mcp to pinned manifests)
#   Tools\update_environment.ps1 -CleanLocal (Uninstall project-local .venv & node_modules safely)
[CmdletBinding()]
param(
    [switch]$Apply,
    [switch]$CleanLocal
)

$ErrorActionPreference = "Stop"
$ProjectRoot = Split-Path -Parent $PSScriptRoot
$VenvDir = Join-Path $ProjectRoot ".venv"
$NodeModules = Join-Path $ProjectRoot "Tools\mcp\node_modules"

if ($CleanLocal) {
    Write-Host "Cleaning project-local studio dependencies (game assets untouched)..." -ForegroundColor Yellow
    if (Test-Path $VenvDir) {
        Remove-Item -Recurse -Force $VenvDir
        Write-Host "[REMOVED] $VenvDir"
    }
    if (Test-Path $NodeModules) {
        Remove-Item -Recurse -Force $NodeModules
        Write-Host "[REMOVED] $NodeModules"
    }
    Write-Host "CleanLocal completed. Run Tools\setup_environment.ps1 to reinstall." -ForegroundColor Green
    exit 0
}

if (-not $Apply) {
    Write-Host "=== Dry Run Update Check (pass -Apply to sync pinned dependencies) ===" -ForegroundColor Cyan
    $VenvPython = Join-Path $VenvDir "Scripts\python.exe"
    $NpmCmd = "C:\Program Files\nodejs\npm.cmd"
    if (Test-Path $VenvPython) {
        Write-Host "Outdated Python packages in .venv (advisory only; manifests remain pinned):"
        & $VenvPython -m pip list --outdated 2>&1
    } else {
        Write-Host "[WARN] .venv not present yet."
    }
    if ((Test-Path $NpmCmd) -and (Test-Path $NodeModules)) {
        Push-Location (Join-Path $ProjectRoot "Tools\mcp")
        try {
            Write-Host "Outdated npm packages in Tools\mcp (advisory only):"
            & $NpmCmd outdated 2>&1
        } finally {
            Pop-Location
        }
    }
    exit 0
}

Write-Host "Syncing project-local dependencies to pinned manifests..." -ForegroundColor Cyan
& (Join-Path $PSScriptRoot "setup_environment.ps1")
exit $LASTEXITCODE
