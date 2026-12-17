---
description: Physics, movement, frame-rate independence, and parkour controller invariants
---

# Parkour & Physics Rules

Follow `.agents/skills/parkour-physics-guard/` whenever touching player/NPC locomotion or collision:

1. **Physics Step Discipline:** All `CharacterBody3D` velocity integration, gravity, slide/vault/wall-run impulses, and `move_and_slide()` calls stay strictly inside `_physics_process(delta)`.
2. **Framerate Independence:** Use exponential damping `lerp(a, b, 1.0 - exp(-speed * delta))` instead of linear `speed * delta` for acceleration, rotation, and camera smoothing.
3. **Explicit State Machine:** Avoid boolean flag spaghetti (`is_dashing`, `is_wallrunning`, `is_vaulting` competing in the main script). Route locomotion states cleanly through `utils/state_machine.gd` / `utils/state.gd`.
4. **Targeted Spatial Queries:** Prefer `RayCast3D`, `ShapeCast3D`, and narrow collision layers/masks over broad continuous `Area3D` overlap polling.
5. **Zero-Regression Gate:** After any controller or level physics edit, execute:
   - `gdlint` via `.venv\Scripts\gdlint.exe`
   - `Godot --headless --path "S:\ECHO BOUND\EchoBoundGame" --quit`
   - `Godot --headless --path "S:\ECHO BOUND\EchoBoundGame" --script res://test/test_parkour_and_ai.gd`
