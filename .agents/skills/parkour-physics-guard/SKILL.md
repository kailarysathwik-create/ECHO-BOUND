---
name: parkour-physics-guard
description: Mandatory physics, locomotion state machine, raycast discipline, and regression check rules whenever editing player or NPC movement in ECHOBOUND.
---

# Parkour Physics Guard — ECHOBOUND

## Mandatory Invariants
1. Keep all velocity updates, gravity, vault/wall-run impulses, and `move_and_slide()` inside `_physics_process(delta)`.
2. Always use frame-rate-independent exponential smoothing (`1.0 - exp(-speed * delta)`) instead of linear `speed * delta` lerps.
3. Route traversal states explicitly via `utils/state_machine.gd` and `utils/state.gd`; avoid competing boolean flags in the main controller.
4. Use dedicated `RayCast3D` / `ShapeCast3D` nodes with strict collision masks for ground, ledge, wall, and ceiling probes.
5. Keep static typing everywhere (`: float`, `: Vector3`, `-> void`).
6. Validate every physics change with:
   - `.venv\Scripts\gdlint.exe`
   - `Godot --headless --path "S:\ECHO BOUND\EchoBoundGame" --quit`
   - `Godot --headless --path "S:\ECHO BOUND\EchoBoundGame" --script res://test/test_parkour_and_ai.gd`
