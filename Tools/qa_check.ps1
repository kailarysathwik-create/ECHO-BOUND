# ECHOBOUND Autonomous AI Studio - Master QA Verification Suite
# Usage: powershell -ExecutionPolicy Bypass -File Tools\qa_check.ps1 [-StrictLegacyLint]
[CmdletBinding()]
param(
    [switch]$StrictLegacyLint
)

$ErrorActionPreference = "Stop"
$ProjectRoot = Split-Path -Parent $PSScriptRoot
$VenvPython = Join-Path $ProjectRoot ".venv\Scripts\python.exe"
$GdlintExe = Join-Path $ProjectRoot ".venv\Scripts\gdlint.exe"
$GdparseExe = Join-Path $ProjectRoot ".venv\Scripts\gdparse.exe"
$GodotExe = "C:\Users\GOPI GUNDLAPLLI\Desktop\Godot_v4.6.3-stable_win64.exe"
$GodotProject = Join-Path $ProjectRoot "EchoBoundGame"

$Failures = 0

function Invoke-GodotSync {
    param([string[]]$GodotArgs)
    $stdout = [System.IO.Path]::GetTempFileName()
    $stderr = [System.IO.Path]::GetTempFileName()
    try {
        $proc = Start-Process -FilePath $GodotExe -ArgumentList $GodotArgs -Wait -PassThru -RedirectStandardOutput $stdout -RedirectStandardError $stderr
        $lines = Get-Content $stdout, $stderr -ErrorAction SilentlyContinue
        return @{
            ExitCode = $proc.ExitCode
            Output   = ($lines -join "`n")
        }
    } finally {
        Remove-Item $stdout, $stderr -Force -ErrorAction SilentlyContinue
    }
}

Write-Host "=== 1. Environment Check ===" -ForegroundColor Cyan
& (Join-Path $PSScriptRoot "verify_environment.ps1")
if ($LASTEXITCODE -ne 0) { $Failures++ }

Write-Host "`n=== 2. Studio JSON & YAML Discovery Validation ===" -ForegroundColor Cyan
$schemaCheck = @'
import json
import pathlib
import sys
import yaml

root = pathlib.Path(r"S:\ECHO BOUND")
json_files = [
    root / ".agents" / "mcp_config.json",
    root / ".agents" / "hooks.json",
    root / ".agents" / "plugins" / "echobound-studio" / "plugin.json",
    root / ".agents" / "plugins" / "echobound-studio" / "mcp_config.json",
    root / "Tools" / "mcp" / "package.json",
]
for jf in json_files:
    json.loads(jf.read_text(encoding="utf-8"))
    print(f"[PASS] JSON valid: {jf}")

skills = sorted((root / ".agents" / "skills").glob("*/SKILL.md"))
if len(skills) < 16:
    print(f"[FAIL] Expected >=16 SKILL.md files, found {len(skills)}", file=sys.stderr)
    sys.exit(1)
for sf in skills:
    text = sf.read_text(encoding="utf-8")
    assert text.startswith("---"), f"Missing YAML frontmatter in {sf}"
    fm = yaml.safe_load(text.split("---", 2)[1])
    assert fm.get("name") and fm.get("description"), f"Missing name/description in {sf}"
print(f"[PASS] Skills valid: {len(skills)} SKILL.md files")

agents = sorted((root / ".agents" / "agents").glob("*.md"))
for af in agents:
    text = af.read_text(encoding="utf-8")
    assert text.startswith("---"), f"Missing YAML frontmatter in {af}"
    fm = yaml.safe_load(text.split("---", 2)[1])
    assert fm.get("name") and fm.get("description") and isinstance(fm.get("tools"), list), f"Invalid agent {af}"
print(f"[PASS] Agents valid: {len(agents)} agent definitions")
'@
$prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
$schemaCheck | & $VenvPython -
$scExit = $LASTEXITCODE
$ErrorActionPreference = $prev
if ($scExit -ne 0) {
    Write-Host "[FAIL] Studio config/frontmatter validation failed." -ForegroundColor Red
    $Failures++
}

Write-Host "`n=== 3. GDScript Syntax Parse (gdparse) & Studio Lint (gdlint) ===" -ForegroundColor Cyan
$ProjectGd = Get-ChildItem -Recurse $GodotProject -Filter "*.gd" | Where-Object { $_.FullName -notlike "*\addons\*" }
$StudioGd = Get-ChildItem -Recurse (Join-Path $ProjectRoot "Tools") -Filter "*.gd" | Where-Object { $_.FullName -notlike "*\node_modules\*" }

$prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
$parseOut = & $GdparseExe @($ProjectGd.FullName + $StudioGd.FullName) 2>&1
$parseExit = $LASTEXITCODE
$ErrorActionPreference = $prev
if ($parseExit -eq 0) {
    Write-Host ("[PASS] gdparse clean across {0} GDScript files." -f ($ProjectGd.Count + $StudioGd.Count)) -ForegroundColor Green
} else {
    Write-Host "[FAIL] gdparse errors detected:" -ForegroundColor Red
    $parseOut | Write-Host
    $Failures++
}

$prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
$studioLintOut = & $GdlintExe @($StudioGd.FullName) 2>&1
$studioLintExit = $LASTEXITCODE
$ErrorActionPreference = $prev
if ($studioLintExit -eq 0) {
    Write-Host ("[PASS] gdlint clean across {0} studio automation script(s)." -f $StudioGd.Count) -ForegroundColor Green
} else {
    Write-Host "[FAIL] gdlint issues in studio scripts:" -ForegroundColor Red
    $studioLintOut | Write-Host
    $Failures++
}

$prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
$legacyOut = & $GdlintExe @($ProjectGd.FullName) 2>&1
$legacyExit = $LASTEXITCODE
$ErrorActionPreference = $prev
if ($legacyExit -eq 0) {
    Write-Host "[PASS] gdlint clean across all project scripts." -ForegroundColor Green
} else {
    $summaryLine = ($legacyOut | Select-Object -Last 1)
    if ($StrictLegacyLint) {
        Write-Host "[FAIL] Legacy project gdlint issues: $summaryLine" -ForegroundColor Red
        $Failures++
    } else {
        Write-Host "[INFO] Pre-existing game script gdlint baseline (preserved intact): $summaryLine" -ForegroundColor Yellow
    }
}

Write-Host "`n=== 4. Factory GLB Asset Validation ===" -ForegroundColor Cyan
$crateGlb = Join-Path $GodotProject "assets\props\scifi_crate\scifi_crate.glb"
$prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
& $VenvPython (Join-Path $PSScriptRoot "asset_factory\validate_glb.py") $crateGlb | Out-Null
$glbExit = $LASTEXITCODE
$ErrorActionPreference = $prev
if ($glbExit -eq 0) {
    Write-Host "[PASS] validate_glb.py passed for scifi_crate.glb" -ForegroundColor Green
} else {
    Write-Host "[FAIL] validate_glb.py failed for scifi_crate.glb" -ForegroundColor Red
    $Failures++
}

Write-Host "`n=== 5. Scene/Resource Reference Integrity ===" -ForegroundColor Cyan
$refCheck = @'
import pathlib, re, sys
root = pathlib.Path(r"S:\ECHO BOUND\EchoBoundGame")
pattern = re.compile(r'"(res://[^"]+)"')
broken = []
for ext in ("*.tscn", "*.tres"):
    for path in root.rglob(ext):
        if any(part in ("addons", ".godot") for part in path.parts):
            continue
        text = path.read_text(encoding="utf-8", errors="ignore")
        for match in pattern.findall(text):
            rel = match.removeprefix("res://").split("::")[0]
            if not rel:
                continue
            target = root / rel
            if not target.exists():
                broken.append(f"{path.relative_to(root)} -> {match}")
if broken:
    for item in broken:
        print(f"[FAIL] Broken res:// ref: {item}", file=sys.stderr)
    sys.exit(1)
print("[PASS] Zero broken res:// references in non-addon .tscn/.tres files.")
'@
$prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
$refCheck | & $VenvPython -
$refExit = $LASTEXITCODE
$ErrorActionPreference = $prev
if ($refExit -ne 0) { $Failures++ }

Write-Host "`n=== 6. Godot Headless Runtime & Parkour/AI Suite ===" -ForegroundColor Cyan
$hq = Invoke-GodotSync @("--headless", "--path", "`"$GodotProject`"", "--quit")
if ($hq.ExitCode -eq 0) {
    Write-Host "[PASS] Godot --headless --quit exited cleanly (0)." -ForegroundColor Green
} else {
    Write-Host "[FAIL] Godot --headless --quit exited $($hq.ExitCode)" -ForegroundColor Red
    Write-Host $hq.Output
    $Failures++
}

$pt = Invoke-GodotSync @("--headless", "--path", "`"$GodotProject`"", "--script", "res://test/test_parkour_and_ai.gd")
if ($pt.ExitCode -eq 0 -and ($pt.Output -match "TEST_SUMMARY:\s*ALL PASSED")) {
    Write-Host "[PASS] test_parkour_and_ai.gd: TEST_SUMMARY: ALL PASSED" -ForegroundColor Green
} else {
    Write-Host "[FAIL] test_parkour_and_ai.gd failed (exit=$($pt.ExitCode)):" -ForegroundColor Red
    Write-Host $pt.Output
    $Failures++
}

Write-Host ("`n=== QA Suite Completed with {0} failure(s) ===" -f $Failures) -ForegroundColor $(if ($Failures -eq 0) { "Green" } else { "Red" })
if ($Failures -gt 0) { exit 1 }
exit 0
