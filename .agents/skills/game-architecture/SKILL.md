---
name: game-architecture
description: Use when designing system boundaries, scene ownership, autoload contracts, or state architectures in ECHOBOUND (Godot 4.6).
---

# Game Architecture — ECHOBOUND

## Workspace Boundaries
- **Godot Runtime (`EchoBoundGame/`):**
  - `core/` — singletons (`game_manager.gd`), global event coordination, state persistence.
  - `entities/` — self-contained gameplay actors (`player/`, `npc/`). Each actor owns its physics body, state machine, collision shapes, and typed signals.
  - `levels/` — spatial arenas (`vertical_slice/VerticalSliceLevel.tscn`, `city_generator.gd`), environment/lighting, spawn markers.
  - `ui/` — decoupled HUD (`PlayerHUD.tscn`) and menus (`pause_menu.gd`) reading state via signals or lightweight getters without mutating physics directly.
  - `assets/` — imported `.glb`, `.tres`, textures, reusable prop scenes (`assets/props/`).
  - `shaders/` — shared stylized cel-shading & water shaders.
  - `utils/` — reusable primitives (`state_machine.gd`, `state.gd`).

## Design Rules
1. **Call Down, Signal Up:** Parent scenes configure children; child nodes emit typed `signal` events upward instead of traversing parent paths via `get_node("../../...")`.
2. **Resource-Driven Data:** Store tuning profiles (parkour speeds, AI thresholds, item/prop metadata) in custom `Resource` classes so designers tweak `.tres` assets instead of editing scripts.
3. **Minimal Autoload Footprint:** Only true cross-scene coordination belongs in `project.godot` `[autoload]`. Use scene-local managers elsewhere.
4. **Checklist Before Adding a System:**
   - Does `godot_call { op: "get_project_info" }` or `manage_autoloads` confirm no overlapping system exists?
   - Are dependencies injected via `@export` rather than hardcoded absolute node paths?
   - Does `Tools/qa_check.ps1` stay green?
