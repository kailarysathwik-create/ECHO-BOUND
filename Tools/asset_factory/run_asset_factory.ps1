# ECHOBOUND Asset Factory Runner (Blender -> GLB QA -> Godot Import & Prefab Wrap)
[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"
$ProjectRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$BlenderExe = "C:\Program Files\Blender Foundation\Blender 5.1\blender.exe"
$GodotExe = "C:\Users\GOPI GUNDLAPLLI\Desktop\Godot_v4.6.3-stable_win64.exe"
$VenvPython = Join-Path $ProjectRoot ".venv\Scripts\python.exe"
$GodotProject = Join-Path $ProjectRoot "EchoBoundGame"

$GenScript = Join-Path $PSScriptRoot "generate_scifi_crate.py"
$ValScript = Join-Path $PSScriptRoot "validate_glb.py"
$GdScript = Join-Path $PSScriptRoot "import_and_wrap_crate.gd"
$GlbOut = Join-Path $GodotProject "assets\props\scifi_crate\scifi_crate.glb"
$TscnOut = Join-Path $GodotProject "assets\props\scifi_crate\SciFiCrate.tscn"

function Invoke-GodotSync {
    param([string[]]$GodotArgs)
    $stdout = [System.IO.Path]::GetTempFileName()
    $stderr = [System.IO.Path]::GetTempFileName()
    try {
        $proc = Start-Process -FilePath $GodotExe -ArgumentList $GodotArgs -Wait -PassThru -RedirectStandardOutput $stdout -RedirectStandardError $stderr
        $outLines = Get-Content $stdout, $stderr -ErrorAction SilentlyContinue
        foreach ($line in $outLines) { Write-Host $line }
        return @{
            ExitCode = $proc.ExitCode
            Output   = ($outLines -join "`n")
        }
    } finally {
        Remove-Item $stdout, $stderr -Force -ErrorAction SilentlyContinue
    }
}

Write-Host "=== 1. Blender Procedural Generation & Export ===" -ForegroundColor Cyan
$prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
& $BlenderExe -b --python $GenScript
$bExit = $LASTEXITCODE
$ErrorActionPreference = $prev
if ($bExit -ne 0) { throw "Blender generation failed with exit code $bExit" }

Write-Host "=== 2. GLB Geometry, UV & Scale Validation ===" -ForegroundColor Cyan
& $VenvPython $ValScript $GlbOut
if ($LASTEXITCODE -ne 0) { throw "GLB validation failed with exit code $LASTEXITCODE" }

Write-Host "=== 3. Godot 4.6 Headless Asset Import ===" -ForegroundColor Cyan
$imp = Invoke-GodotSync @("--headless", "--editor", "--path", "`"$GodotProject`"", "--quit")
if ($imp.ExitCode -ne 0) { throw "Godot headless import failed with exit code $($imp.ExitCode)" }

Write-Host "=== 4. Godot Reusable Prefab Wrap & Scene Validation ===" -ForegroundColor Cyan
$wrap = Invoke-GodotSync @("--headless", "--path", "`"$GodotProject`"", "--script", "`"$GdScript`"")
if ($wrap.ExitCode -ne 0) { throw "Godot asset wrap/validation failed with exit code $($wrap.ExitCode)" }
if (-not (Test-Path $TscnOut)) { throw "Expected wrapped scene missing: $TscnOut" }

Write-Host "=== Asset Factory Completed Successfully ===" -ForegroundColor Green
