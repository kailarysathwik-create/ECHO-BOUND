---
description: Audit ECHOBOUND gameplay scene, shader performance, parkour physics, and LimboAI NPC stability.
---

# Vertical Slice Review Workflow

1. Inspect project structure via `# godot` MCP (`godot_call` -> `get_project_info`, `get_project_diagnostics`) or `read_file`.
2. Verify all scripts touched in `EchoBoundGame/` adhere to `parkour-physics-guard` (`_physics_process`, exponential damping, typed GDScript).
3. Run `gdlint` against modified scripts (`S:\ECHO BOUND\.venv\Scripts\gdlint.exe`).
4. Run headless functional checks:
   ```powershell
   & "C:\Users\GOPI GUNDLAPLLI\Desktop\Godot_v4.6.3-stable_win64.exe" --headless --path "S:\ECHO BOUND\EchoBoundGame" --script res://test/test_parkour_and_ai.gd
   ```
5. Optionally smoke-test windowed Forward+ rendering (`--scene res://levels/vertical_slice/VerticalSliceLevel.tscn --quit-after 5`) when verifying shaders, lighting, or particle warmup.
