---
description: Architectural conventions and preservation rules for ECHOBOUND Godot 4.6 workspace
---

# ECHOBOUND Architecture Rules

1. **Dual-Root Separation:**
   - Keep raw `.blend` workfiles in `S:\ECHO BOUND\Models/` and source concept media in `CHARACTERS/`, `AI_IMG/`, `VIDs/`.
   - Keep runtime-ready Godot assets (`.glb`, `.tscn`, `.tres`, `.gd`, `.gdshader`) strictly inside `S:\ECHO BOUND\EchoBoundGame/`.
   - Never drop temporary scripts or scratch artifacts inside `EchoBoundGame/` (use `Tools/` or the conversation artifact scratch folder).
2. **Engine Target:** Godot `4.6.3` (`Forward+` renderer). Maintain backward/forward compatibility with `EchoBoundGame/project.godot` autoloads and addons (`limboai`, `OSIK`, `csg_blockout`, `character-controller`). Do not modify `_references/` (kept `.gdignore`d).
3. **Composition Over Inheritance:** Prefer modular component scenes and typed signals over deep inheritance chains or circular autoload references.
4. **Asset Non-Destruction:** Do not overwrite existing player meshes (`CHARACTERS/`, `entities/player/`), baked `kai_animations.res`, `VerticalSliceLevel.tscn`, or `city_generator.gd` during tooling tests or prop additions.
5. **Typed GDScript:** Use explicit parameter, return, and variable types (`-> void`, `: float`, `: Vector3`) on all new and modified GDScript files.
