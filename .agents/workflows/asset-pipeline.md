---
description: End-to-end Blender 5.1 procedural asset generation, GLB QA validation, and Godot 4.6 scene import workflow.
---

# Asset Pipeline Workflow

1. **Author Blender Script (`Tools/asset_factory/`):** Build geometry in meters with `bpy` / `bmesh`, center X/Y at `0`, set bottom at `Z=0`, apply rotation & scale, unwrap UVs (`TEXCOORD_0`), assign semantic material slots, save `.blend` to `S:\ECHO BOUND\Models\`, and export `.glb` (`export_yup=True`, `export_apply=True`) to `S:\ECHO BOUND\EchoBoundGame\assets\`.
2. **Execute Blender Headlessly:**
   ```powershell
   & "C:\Program Files\Blender Foundation\Blender 5.1\blender.exe" -b --python "S:\ECHO BOUND\Tools\asset_factory\generate_scifi_crate.py"
   ```
3. **Validate GLB Geometry & Contract:**
   ```powershell
   & "S:\ECHO BOUND\.venv\Scripts\python.exe" "S:\ECHO BOUND\Tools\asset_factory\validate_glb.py" "S:\ECHO BOUND\EchoBoundGame\assets\props\scifi_crate\scifi_crate.glb"
   ```
4. **Import & Wrap in Godot 4.6:**
   ```powershell
   & "C:\Users\GOPI GUNDLAPLLI\Desktop\Godot_v4.6.3-stable_win64.exe" --headless --path "S:\ECHO BOUND\EchoBoundGame" --import --quit
   & "C:\Users\GOPI GUNDLAPLLI\Desktop\Godot_v4.6.3-stable_win64.exe" --headless --path "S:\ECHO BOUND\EchoBoundGame" --script "res://../Tools/asset_factory/import_and_wrap_crate.gd"
   ```
   *(Or run unified `powershell -ExecutionPolicy Bypass -File Tools\asset_factory\run_asset_factory.ps1`.)*
