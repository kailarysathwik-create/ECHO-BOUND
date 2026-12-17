---
name: godot-engineering
description: Use when writing or refactoring GDScript 4.6 code, LimboAI behavior trees, scene trees, input actions, or Godot MCP queries in ECHOBOUND.
---

# Godot Engineering — ECHOBOUND

## Engine & Tooling Context
- **Godot Version:** `4.6.3.stable` (`Forward+`).
- **Installed Addons (`EchoBoundGame/addons/`):** `limboai` (GDExtension), `OSIK`, `csg_blockout`, `character-controller`.
- **MCP Integration:** Use `# godot` (`godot_catalog` + `godot_call`, sandboxed to `S:\ECHO BOUND\EchoBoundGame`).

## Engineering Workflow
1. Inspect structure first using `godot_call` (`get_project_info`, `list_project_files`, `read_scene`, `search_project_text`) or `read_file`.
2. Write statically typed GDScript 4.6:
   - Explicit types on vars, params, and returns (`func move_step(delta: float) -> void:`).
   - Prefer `@onready var` with `%UniqueNames` or `@export` over brittle relative paths.
   - Use `is_instance_valid(...)` after `await` before accessing freed nodes.
   - Connect/disconnect signals cleanly; clean up tweens on state exit.
3. For AI (`entities/npc/`), keep tactical decisions inside `LimboAI` (`BTState` / behavior tree tasks) and delegate smooth movement to physics states or `NavigationAgent3D`.
4. **Mandatory Verification Commands:**
   ```powershell
   & "S:\ECHO BOUND\.venv\Scripts\gdlint.exe" "S:\ECHO BOUND\EchoBoundGame\<modified_script.gd>"
   & "C:\Users\GOPI GUNDLAPLLI\Desktop\Godot_v4.6.3-stable_win64.exe" --headless --path "S:\ECHO BOUND\EchoBoundGame" --quit
   & "C:\Users\GOPI GUNDLAPLLI\Desktop\Godot_v4.6.3-stable_win64.exe" --headless --path "S:\ECHO BOUND\EchoBoundGame" --script res://test/test_parkour_and_ai.gd
   ```
