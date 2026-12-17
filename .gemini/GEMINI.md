# ECHOBOUND Workspace Instructions

## Godot 4.6 Architecture & Parkour Rules
- Project root: `EchoBoundGame/` (Godot 4.6.3 Forward Plus, GDScript-first).
- Always follow `.agents/skills/parkour-physics-guard/SKILL.md.md` when touching player movement, physics, parkour states, abilities, or rigid-body interactions (all physics/velocity/queries in `_physics_process(delta)`, exponential decay damping, isolated `StateMachine` state nodes, sweep/ray queries over `Area3D`, strict static typing, headless verification).

## GodotPrompter
- Invoke the matching `godot-prompter:*` skill before building a new Godot system; to change or extend an existing one, follow the project's code.
- Installed project addons in `EchoBoundGame/addons/`:
  - `csg_blockout` (`Godot-CSG-Blockout`) for level greyboxing & mesh freezing
  - `limboai` (`LimboAI` v1.8.1 GDExtension for Godot 4.6) for Behavior Trees & HSM (`res://ai/tasks/`, `res://ai/trees/`)
  - `OSIK` (`ISOK`) for SkeletonModifier3D FABRIK IK
  - `character-controller` (`ExpressoBits`) modular movement ability reference/addon
- Reference controller projects live outside the Godot project in `_references/` (with `.gdignore`).
