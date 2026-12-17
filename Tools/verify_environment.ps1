# ECHOBOUND Autonomous AI Studio - Environment Verification
# Usage: powershell -ExecutionPolicy Bypass -File Tools\verify_environment.ps1 [-Json]
[CmdletBinding()]
param(
    [switch]$Json
)

$ErrorActionPreference = "Stop"
$ProjectRoot = Split-Path -Parent $PSScriptRoot
$VenvPython = Join-Path $ProjectRoot ".venv\Scripts\python.exe"
$GdlintExe = Join-Path $ProjectRoot ".venv\Scripts\gdlint.exe"
$GodotMcpEntry = Join-Path $ProjectRoot "Tools\mcp\node_modules\@tugcantopaloglu\godot-mcp\build\index.js"
$GodotMcpPkg = Join-Path $ProjectRoot "Tools\mcp\node_modules\@tugcantopaloglu\godot-mcp\package.json"
$BlenderMcpExe = "C:\MCP\Blender MCP\.venv\Scripts\mcp-for-blender.exe"
$BlenderAddon = Join-Path $env:APPDATA "Blender Foundation\Blender\5.1\scripts\addons\blender_mcp.py"

$Checks = New-Object System.Collections.Generic.List[object]
$Failures = 0

function Add-Check {
    param([string]$Name, [string]$Status, [string]$Version, [string]$Path, [string]$Detail)
    $Checks.Add([PSCustomObject]@{
        name    = $Name
        status  = $Status
        version = $Version
        path    = $Path
        detail  = $Detail
    })
    if ($Status -eq "FAIL") { $script:Failures++ }
    if (-not $Json) {
        $color = switch ($Status) { "PASS" { "Green" } "WARN" { "Yellow" } default { "Red" } }
        Write-Host ("[{0}] {1} ({2}) -> {3} {4}" -f $Status, $Name, $Version, $Path, $Detail) -ForegroundColor $color
    }
}

function Resolve-Exec {
    param([string[]]$Candidates)
    foreach ($c in $Candidates) {
        if ([string]::IsNullOrWhiteSpace($c)) { continue }
        $cmd = Get-Command $c -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($cmd -and $cmd.Source -and ($cmd.Source -notlike "*\WindowsApps\*")) { return $cmd.Source }
        if (Test-Path $c) { return (Resolve-Path $c).Path }
    }
    return $null
}

# 1. Project & Godot
$GodotProject = Join-Path $ProjectRoot "EchoBoundGame\project.godot"
if (Test-Path $GodotProject) {
    Add-Check "Godot Project" "PASS" "4.6" $GodotProject ""
} else {
    Add-Check "Godot Project" "FAIL" "-" $GodotProject "Missing project.godot"
}

$GodotExe = Resolve-Exec @(
    $env:GODOT_PATH,
    "C:\Users\$env:USERNAME\Desktop\Godot_v4.6.3-stable_win64.exe",
    "C:\Users\GOPI GUNDLAPLLI\Desktop\Godot_v4.6.3-stable_win64.exe"
)
if ($GodotExe) {
    $ver = (& $GodotExe --version 2>&1 | Select-Object -First 1).ToString().Trim()
    Add-Check "Godot Engine" "PASS" $ver $GodotExe ""
} else {
    Add-Check "Godot Engine" "FAIL" "-" "" "Executable not found"
}

# 2. Blender
$BlenderExe = Resolve-Exec @("blender", "C:\Program Files\Blender Foundation\Blender 5.1\blender.exe")
if ($BlenderExe) {
    $bver = (& $BlenderExe --version 2>&1 | Select-Object -First 1).ToString().Trim()
    Add-Check "Blender" "PASS" $bver $BlenderExe ""
} else {
    Add-Check "Blender" "FAIL" "-" "" "Executable not found"
}

# 3. Core CLI tools
$UvExe = Resolve-Exec @("uv", "$env:USERPROFILE\.local\bin\uv.exe")
if ($UvExe) {
    $uver = (& $UvExe --version 2>&1 | Select-Object -First 1).ToString().Trim()
    Add-Check "uv" "PASS" $uver $UvExe ""
} else {
    Add-Check "uv" "WARN" "-" "" "Not found (pip fallback active)"
}

$NodeExe = Resolve-Exec @("node", "C:\Program Files\nodejs\node.exe")
$NpmCmd = Resolve-Exec @("npm.cmd", "C:\Program Files\nodejs\npm.cmd")
if ($NodeExe -and $NpmCmd) {
    $nver = (& $NodeExe --version 2>&1 | Select-Object -First 1).ToString().Trim()
    Add-Check "Node.js" "PASS" $nver $NodeExe "npm: $NpmCmd"
} else {
    Add-Check "Node.js" "FAIL" "-" "" "node.exe or npm.cmd missing"
}

$GitExe = Resolve-Exec @("git", "C:\Program Files\Git\cmd\git.exe")
if ($GitExe) {
    $gver = (& $GitExe --version 2>&1 | Select-Object -First 1).ToString().Trim()
    Add-Check "Git" "PASS" $gver $GitExe ""
} else {
    Add-Check "Git" "FAIL" "-" "" "git not found"
}

# 4. Studio Python .venv + pinned modules
if (Test-Path $VenvPython) {
    $pyVer = (& $VenvPython --version 2>&1 | Select-Object -First 1).ToString().Trim()
    Add-Check "Studio Python (.venv)" "PASS" $pyVer $VenvPython ""

$pyTest = @'
import importlib.metadata as m
mods = [
    ("gdtoolkit", "gdtoolkit"),
    ("trimesh", "trimesh"),
    ("pygltflib", "pygltflib"),
    ("PIL", "pillow"),
    ("numpy", "numpy"),
    ("jsonschema", "jsonschema"),
    ("yaml", "pyyaml"),
    ("mcp", "mcp"),
]
for mod_name, dist_name in mods:
    __import__(mod_name)
    lic = m.metadata(dist_name).get("License-Expression") or m.metadata(dist_name).get("License") or "UNKNOWN"
    lic = str(lic).splitlines()[0][:40]
    print(f"{dist_name}={m.version(dist_name)} ({lic})")
'@
    $prevPref = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    $pkgOut = ($pyTest | & $VenvPython - 2>&1)
    $pyExit = $LASTEXITCODE
    $ErrorActionPreference = $prevPref
    if ($pyExit -eq 0) {
        Add-Check "Studio Python Packages" "PASS" "8/8 loaded" $VenvPython (($pkgOut -join "; "))
    } else {
        Add-Check "Studio Python Packages" "FAIL" "-" $VenvPython ($pkgOut -join " | ")
    }

    if (Test-Path $GdlintExe) {
        $gdv = (& $GdlintExe --version 2>&1 | Select-Object -First 1).ToString().Trim()
        Add-Check "gdlint CLI" "PASS" $gdv $GdlintExe ""
    } else {
        Add-Check "gdlint CLI" "FAIL" "-" $GdlintExe "Missing gdlint.exe"
    }
} else {
    Add-Check "Studio Python (.venv)" "FAIL" "-" $VenvPython "Virtual environment missing; run Tools\setup_environment.ps1"
}

# 5. Local MCPs
if ((Test-Path $GodotMcpEntry) -and (Test-Path $GodotMcpPkg)) {
    $pkgJson = Get-Content -Raw $GodotMcpPkg | ConvertFrom-Json
    Add-Check "Godot MCP (@tugcantopaloglu/godot-mcp)" "PASS" $pkgJson.version $GodotMcpEntry "license=$($pkgJson.license)"
} else {
    Add-Check "Godot MCP (@tugcantopaloglu/godot-mcp)" "FAIL" "-" $GodotMcpEntry "Missing local npm package"
}

if (Test-Path $BlenderMcpExe) {
    Add-Check "Blender MCP Server" "PASS" "2.1.9" $BlenderMcpExe "Global MCP-for-Antigravity server"
} else {
    Add-Check "Blender MCP Server" "WARN" "-" $BlenderMcpExe "Not installed at expected path"
}

if (Test-Path $BlenderAddon) {
    Add-Check "Blender 5.1 MCP Addon" "PASS" "5.1" $BlenderAddon ""
} else {
    Add-Check "Blender 5.1 MCP Addon" "WARN" "-" $BlenderAddon "Addon not installed in Blender 5.1 profile"
}

if ($Json) {
    [PSCustomObject]@{
        projectRoot = $ProjectRoot
        failures    = $Failures
        checks      = $Checks
    } | ConvertTo-Json -Depth 5
} else {
    Write-Host ("Verification finished with {0} failure(s)." -f $Failures) -ForegroundColor $(if ($Failures -eq 0) { "Green" } else { "Red" })
}

if ($Failures -gt 0) { exit 1 }
exit 0
