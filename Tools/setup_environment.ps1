# ECHOBOUND Autonomous AI Studio - Project-Local Environment Setup
# Usage: powershell -ExecutionPolicy Bypass -File Tools\setup_environment.ps1 [-ForceReinstall]
[CmdletBinding()]
param(
    [switch]$ForceReinstall
)

$ErrorActionPreference = "Stop"
$env:UV_LINK_MODE = "copy"

$ProjectRoot = Split-Path -Parent $PSScriptRoot
$VenvDir = Join-Path $ProjectRoot ".venv"
$VenvPython = Join-Path $VenvDir "Scripts\python.exe"
$ReqFile = Join-Path $PSScriptRoot "requirements-studio.txt"
$LockFile = Join-Path $PSScriptRoot "requirements-studio.lock.txt"
$McpDir = Join-Path $PSScriptRoot "mcp"

function Resolve-Executable {
    param([string[]]$Candidates)
    foreach ($c in $Candidates) {
        if ([string]::IsNullOrWhiteSpace($c)) { continue }
        $cmd = Get-Command $c -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($cmd -and $cmd.Source -and ($cmd.Source -notlike "*\WindowsApps\*")) {
            return $cmd.Source
        }
        if (Test-Path $c) {
            return (Resolve-Path $c).Path
        }
    }
    return $null
}

Write-Host "=== ECHOBOUND Studio Environment Setup ===" -ForegroundColor Cyan
Write-Host "Project Root: $ProjectRoot"

# 1. Discover pre-installed core tools (avoiding duplicate installs)
$UvExe = Resolve-Executable @("uv", "$env:USERPROFILE\.local\bin\uv.exe")
$Py312Exe = Resolve-Executable @(
    "$env:LOCALAPPDATA\Python\pythoncore-3.12-64\python.exe",
    "$env:LOCALAPPDATA\Python\bin\python3.12.exe",
    "$env:LOCALAPPDATA\Programs\Python\Python312\python.exe"
)
if (-not $Py312Exe) {
    $PyLauncher = Get-Command "py" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($PyLauncher) {
        $detected = (& $PyLauncher.Source -3.12 -c "import sys; print(sys.executable)" 2>$null | Select-Object -First 1)
        if ($detected -and (Test-Path $detected.Trim())) { $Py312Exe = $detected.Trim() }
    }
}
$NodeExe = Resolve-Executable @("node", "C:\Program Files\nodejs\node.exe")
$NpmCmd = Resolve-Executable @("npm.cmd", "C:\Program Files\nodejs\npm.cmd")
$GitExe = Resolve-Executable @("git", "C:\Program Files\Git\cmd\git.exe")
$BlenderExe = Resolve-Executable @("blender", "C:\Program Files\Blender Foundation\Blender 5.1\blender.exe")
$GodotExe = Resolve-Executable @(
    $env:GODOT_PATH,
    "C:\Users\$env:USERNAME\Desktop\Godot_v4.6.3-stable_win64.exe",
    "C:\Users\GOPI GUNDLAPLLI\Desktop\Godot_v4.6.3-stable_win64.exe"
)

if (-not $Py312Exe -and -not $UvExe) { throw "Neither Python 3.12 nor uv found. Please install official Python 3.12+ or uv." }
if (-not $NodeExe -or -not $NpmCmd) { throw "Node.js / npm.cmd not found. Please install official Node.js LTS+." }
if (-not $BlenderExe) { throw "Blender executable not found." }
if (-not $GodotExe) { throw "Godot 4.6.3 executable not found." }

Write-Host "[OK] Python 3.12: $Py312Exe"
Write-Host "[OK] uv: $(if ($UvExe) { $UvExe } else { 'not found (will use python -m venv/pip)' })"
Write-Host "[OK] Node.js: $NodeExe | npm: $NpmCmd"
Write-Host "[OK] Git: $GitExe"
Write-Host "[OK] Blender: $BlenderExe"
Write-Host "[OK] Godot: $GodotExe"

# 2. Ensure studio folders exist (non-destructive)
$RequiredDirs = @(
    (Join-Path $ProjectRoot "Documentation\AI_STUDIO"),
    (Join-Path $ProjectRoot "Models\props"),
    (Join-Path $ProjectRoot "Backups"),
    (Join-Path $ProjectRoot "EchoBoundGame\assets\props\scifi_crate"),
    (Join-Path $ProjectRoot "Tools\asset_factory")
)
foreach ($d in $RequiredDirs) {
    if (-not (Test-Path $d)) {
        New-Item -ItemType Directory -Path $d -Force | Out-Null
    }
}

# 3. Create or update project-local Python .venv
if ($ForceReinstall -and (Test-Path $VenvDir)) {
    Write-Host "Removing existing .venv due to -ForceReinstall..." -ForegroundColor Yellow
    Remove-Item -Recurse -Force $VenvDir
}

if (-not (Test-Path $VenvPython)) {
    Write-Host "Creating project-local virtual environment at $VenvDir..." -ForegroundColor Cyan
    if ($UvExe) {
        $uvPyArg = if ($Py312Exe) { $Py312Exe } else { "3.12" }
        & $UvExe venv $VenvDir --python $uvPyArg --seed
        if ($LASTEXITCODE -ne 0) { throw "uv venv creation failed with exit code $LASTEXITCODE" }
    } else {
        & $Py312Exe -m venv $VenvDir
        if ($LASTEXITCODE -ne 0) { throw "python -m venv failed with exit code $LASTEXITCODE" }
    }
} else {
    Write-Host "[OK] Reusing existing .venv at $VenvDir"
}

Write-Host "Installing pinned Python packages from Tools\requirements-studio.txt..." -ForegroundColor Cyan
if ($UvExe) {
    & $UvExe pip install --python $VenvPython -r $ReqFile
    if ($LASTEXITCODE -ne 0) { throw "uv pip install failed with exit code $LASTEXITCODE" }
    & $UvExe pip freeze --python $VenvPython | Set-Content -Encoding UTF8 $LockFile
} else {
    & $VenvPython -m pip install --disable-pip-version-check -r $ReqFile
    if ($LASTEXITCODE -ne 0) { throw "pip install failed with exit code $LASTEXITCODE" }
    & $VenvPython -m pip freeze | Set-Content -Encoding UTF8 $LockFile
}
Write-Host "[OK] Python packages installed and lock written to Tools\requirements-studio.lock.txt"

# 4. Install pinned project-local Node.js MCP servers
Push-Location $McpDir
try {
    $PkgLock = Join-Path $McpDir "package-lock.json"
    if ($ForceReinstall -and (Test-Path (Join-Path $McpDir "node_modules"))) {
        Remove-Item -Recurse -Force (Join-Path $McpDir "node_modules")
    }
    if (Test-Path $PkgLock) {
        Write-Host "Installing Node.js MCP tools cleanly via npm ci..." -ForegroundColor Cyan
        & $NpmCmd ci --no-audit --no-fund
    } else {
        Write-Host "Installing Node.js MCP tools cleanly via npm install..." -ForegroundColor Cyan
        & $NpmCmd install --no-audit --no-fund
    }
    if ($LASTEXITCODE -ne 0) { throw "npm install failed with exit code $LASTEXITCODE" }
    Write-Host "[OK] Node.js MCP dependencies installed in Tools\mcp"
} finally {
    Pop-Location
}

# 5. Run verification script
Write-Host "Running environment verification..." -ForegroundColor Cyan
& (Join-Path $PSScriptRoot "verify_environment.ps1")
if ($LASTEXITCODE -ne 0) { throw "verify_environment.ps1 reported failures." }

Write-Host "=== Setup Completed Successfully ===" -ForegroundColor Green
