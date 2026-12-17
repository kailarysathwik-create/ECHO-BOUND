# ECHOBOUND Autonomous AI Studio - Recovery & Snapshot Helper
# Usage:
#   Tools\recover_studio.ps1 -Mode Backup
#   Tools\recover_studio.ps1 -Mode RepairEnv
#   Tools\recover_studio.ps1 -Mode ReimportGodot
[CmdletBinding()]
param(
    [ValidateSet("Backup", "RepairEnv", "ReimportGodot")]
    [string]$Mode = "Backup"
)

$ErrorActionPreference = "Stop"
$ProjectRoot = Split-Path -Parent $PSScriptRoot
$BackupsDir = Join-Path $ProjectRoot "Backups"
$GodotExe = "C:\Users\GOPI GUNDLAPLLI\Desktop\Godot_v4.6.3-stable_win64.exe"
$GodotProject = Join-Path $ProjectRoot "EchoBoundGame"

if (-not (Test-Path $BackupsDir)) {
    New-Item -ItemType Directory -Path $BackupsDir -Force | Out-Null
}

switch ($Mode) {
    "Backup" {
        $stamp = Get-Date -Format "yyyyMMdd-HHmmss"
        $zipPath = Join-Path $BackupsDir "studio-snapshot-$stamp.zip"
        $stage = Join-Path $env:TEMP "echobound-backup-$stamp"
        New-Item -ItemType Directory -Path $stage -Force | Out-Null
        try {
            Copy-Item (Join-Path $ProjectRoot "AGENTS.md") -Destination $stage -ErrorAction SilentlyContinue
            Copy-Item -Recurse (Join-Path $ProjectRoot ".agents") -Destination (Join-Path $stage ".agents")
            Copy-Item -Recurse (Join-Path $ProjectRoot "Documentation") -Destination (Join-Path $stage "Documentation")
            $toolsStage = Join-Path $stage "Tools"
            New-Item -ItemType Directory -Path $toolsStage -Force | Out-Null
            Get-ChildItem (Join-Path $ProjectRoot "Tools") | Where-Object { $_.Name -ne "mcp" } | Copy-Item -Destination $toolsStage -Recurse
            New-Item -ItemType Directory -Path (Join-Path $toolsStage "mcp") -Force | Out-Null
            Copy-Item (Join-Path $ProjectRoot "Tools\mcp\package.json") -Destination (Join-Path $toolsStage "mcp\package.json") -ErrorAction SilentlyContinue
            Copy-Item (Join-Path $ProjectRoot "Tools\mcp\package-lock.json") -Destination (Join-Path $toolsStage "mcp\package-lock.json") -ErrorAction SilentlyContinue
            Compress-Archive -Path "$stage\*" -DestinationPath $zipPath -Force
            Write-Host "[OK] Studio configuration & tools backed up to: $zipPath" -ForegroundColor Green
        } finally {
            Remove-Item -Recurse -Force $stage -ErrorAction SilentlyContinue
        }
    }
    "RepairEnv" {
        Write-Host "Rebuilding project-local .venv and node_modules safely from pinned manifests..." -ForegroundColor Cyan
        & (Join-Path $PSScriptRoot "setup_environment.ps1") -ForceReinstall
        exit $LASTEXITCODE
    }
    "ReimportGodot" {
        Write-Host "Refreshing Godot 4.6 headless import metadata..." -ForegroundColor Cyan
        $out = [System.IO.Path]::GetTempFileName()
        $err = [System.IO.Path]::GetTempFileName()
        try {
            $p = Start-Process -FilePath $GodotExe -ArgumentList @("--headless", "--editor", "--path", "`"$GodotProject`"", "--quit") -Wait -PassThru -RedirectStandardOutput $out -RedirectStandardError $err
            Get-Content $out, $err -ErrorAction SilentlyContinue
            exit $p.ExitCode
        } finally {
            Remove-Item $out, $err -Force -ErrorAction SilentlyContinue
        }
    }
}
