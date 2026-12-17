# ECHOBOUND Autonomous AI Studio - Security & Dependency Hygiene Audit
[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"
$ProjectRoot = Split-Path -Parent $PSScriptRoot
$VenvPython = Join-Path $ProjectRoot ".venv\Scripts\python.exe"
$Failures = 0

Write-Host "=== ECHOBOUND Security & Dependency Audit ===" -ForegroundColor Cyan

# 1. Secret & dangerous remote-execution pattern scan
$auditPy = @'
import json
import pathlib
import re
import sys

root = pathlib.Path(r"S:\ECHO BOUND")
secret_patterns = [
    ("AWS_ACCESS_KEY", re.compile(r"AKIA[0-9A-Z]{16}")),
    ("GITHUB_TOKEN", re.compile(r"gh[pousr]_[A-Za-z0-9]{20,}")),
    ("OPENAI_OR_SK_KEY", re.compile(r"\bsk-[A-Za-z0-9_-]{24,}\b")),
    ("GOOGLE_API_KEY", re.compile(r"AIza[0-9A-Za-z\-_]{35}")),
    ("PRIVATE_KEY_HEADER", re.compile(r"-----BEGIN (RSA|EC|OPENSSH|PRIVATE) KEY-----")),
]
unsafe_exec_patterns = [
    ("PIPE_SHELL_EXEC", re.compile(r"(curl|wget|irm|Invoke-RestMethod)\b[^\n|]*\|\s*(sh|bash|iex|Invoke-Expression)\b", re.IGNORECASE)),
]

scan_dirs = [".agents", "Tools", "Documentation"]
skip_parts = {"node_modules", ".venv", ".godot", "Backups", "__pycache__"}
text_exts = {".json", ".md", ".ps1", ".py", ".gd", ".txt", ".yaml", ".yml", ".gdshader"}

findings = []
for sub in scan_dirs:
    base = root / sub
    if not base.exists():
        continue
    for f in base.rglob("*"):
        if not f.is_file() or f.suffix.lower() not in text_exts:
            continue
        if any(p in skip_parts for p in f.parts):
            continue
        if f.name == "post_write_guard.py" or f.name == "security_audit.ps1":
            continue
        content = f.read_text(encoding="utf-8", errors="ignore")
        for label, pat in secret_patterns:
            if pat.search(content):
                findings.append(f"{label} in {f}")
        if f.suffix.lower() in {".ps1", ".py", ".gd", ".sh", ".bat", ".cmd", ".js", ".ts"}:
            for label, pat in unsafe_exec_patterns:
                if pat.search(content):
                    findings.append(f"{label} in {f}")

if findings:
    for item in findings:
        print(f"[FAIL] {item}", file=sys.stderr)
    sys.exit(1)
print("[PASS] Zero secrets or remote pipe-to-shell patterns found across studio configs/tools/docs.")
'@
$prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
$auditPy | & $VenvPython -
$aExit = $LASTEXITCODE
$ErrorActionPreference = $prev
if ($aExit -ne 0) { $Failures++ }

# 2. Verify pinned dependency manifests
$ReqFile = Join-Path $PSScriptRoot "requirements-studio.txt"
$unpinned = Get-Content $ReqFile | Where-Object { $_ -and -not $_.StartsWith("#") -and ($_ -notmatch "^[A-Za-z0-9_\-\.]+==[0-9]+\.[0-9]+") }
if ($unpinned) {
    Write-Host "[FAIL] Unpinned Python dependency entries in requirements-studio.txt:" -ForegroundColor Red
    $unpinned | Write-Host
    $Failures++
} else {
    Write-Host "[PASS] All requirements-studio.txt entries are strictly == pinned." -ForegroundColor Green
}

$McpPkg = Get-Content -Raw (Join-Path $PSScriptRoot "mcp\package.json") | ConvertFrom-Json
foreach ($prop in $McpPkg.dependencies.PSObject.Properties) {
    if ($prop.Value -match "[\^~*]|latest") {
        Write-Host "[FAIL] Unpinned npm dependency: $($prop.Name) = $($prop.Value)" -ForegroundColor Red
        $Failures++
    } else {
        Write-Host "[PASS] Strictly pinned npm dependency: $($prop.Name) == $($prop.Value)" -ForegroundColor Green
    }
}

# 3. Verify Godot MCP path containment
foreach ($cfgPath in @(
    (Join-Path $ProjectRoot ".agents\mcp_config.json"),
    (Join-Path $ProjectRoot ".agents\plugins\echobound-studio\mcp_config.json")
)) {
    $cfg = Get-Content -Raw $cfgPath | ConvertFrom-Json
    $allowed = $cfg.mcpServers.godot.env.GODOT_MCP_ALLOWED_DIRS
    if ($allowed -ne "S:\ECHO BOUND\EchoBoundGame") {
        Write-Host "[FAIL] GODOT_MCP_ALLOWED_DIRS unexpectedly widened or missing in ${cfgPath}: '$allowed'" -ForegroundColor Red
        $Failures++
    } else {
        Write-Host "[PASS] GODOT_MCP_ALLOWED_DIRS contained to EchoBoundGame in $cfgPath" -ForegroundColor Green
    }
}

if ($Failures -gt 0) {
    Write-Host "Security audit finished with $Failures failure(s)." -ForegroundColor Red
    exit 1
}
Write-Host "Security audit passed cleanly (0 failures)." -ForegroundColor Green
exit 0
