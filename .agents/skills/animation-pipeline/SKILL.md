---
name: animation-pipeline
description: Use when authoring, baking, importing, blending, or state-wiring parkour and combat animations in Blender and Godot 4.6.
---

# Animation Pipeline — ECHOBOUND

## Approved Production Stack
- **Blender 5.1.2 Authoring & Validation (Primary):**
  - Interactive scene review via `# blender` (`mcp-for-blender` v2.1.9 on `127.0.0.1:9876`) when GUI server is responsive, and unattended deterministic execution via Blender `5.1.2` CLI (`Tools/asset_factory/`).
  - Blender `5.0+` Actions use layered `channelbags` (`action.layers -> strip.channelbags -> bag.fcurves`), never legacy `action.fcurves` alone.
- **Godot 4.6.3 Editor Integration (`# godot`):**
  - `@tugcantopaloglu/godot-mcp@3.4.0` exposes `game_play_animation`, `game_animation_tree`, `game_animation_control`, `game_create_animation`, `game_bone_pose`, and `game_skeleton_ik` alongside runtime debug/screenshot/test tools.

## 10-Step Enforced Workflow
1. **Inspect Rig (Read-Only):** Run `Tools/asset_factory/anim_validator.py` (`inspect_rig`) to confirm Kai's `41`-bone hierarchy, `(1, 1, 1)` scale, and `1.7781m` rest height (`<= 1%` tolerance). Abort if unapproved skeleton changes appear.
2. **Define Clip Spec:** Register clip metadata in `Tools/asset_factory/anim_manifest.json` (`snake_case`, `60.0` FPS, cyclic vs one-shot, `in_place`, expected speed, and Godot blend slot).
3. **Author / Retarget:** Retarget source FBX via `Tools/asset_factory/animate_kai_blender.py` (virtual A/T-pose solver) or key procedural multi-phase Hermite arcs in Blender `5.1`.
4. **Versioned Asset Hygiene:** Never overwrite `EchoBoundGame/assets/models/KAI.fbx` or files in `CHARACTERS/`. Save snapshots in `Models/characters/versions/kai_anim_<tag>_vNNN.blend` before promoting validated actions to `Models/characters/kai_animated.blend`.
5. **Visual Multi-Angle Contact Sheets:** Render `6`-frame Workbench strips (`anim_validator.py --contact-sheets <dir>`) and inspect images directly (`read_file`) for clipping, snapping, or reversed elbows/knees.
6. **Automated Motion Quality Gate:** Run `anim_validator.py --manifest Tools/asset_factory/anim_manifest.json --strict` to verify zero non-unit bone scaling, angular velocity limits (`deg/frame`), cyclic seam closure, horizontal `Hips` drift, floor penetration, and stance foot speed.
7. **Export & Validate GLB:** Export `60 FPS` NLA tracks (`export_def_bones=True`, `export_optimize_animation_size=False`) to `EchoBoundGame/entities/player/kai_refined.glb` and run `Tools/asset_factory/validate_glb.py`.
8. **Import & Bake `.res`:** Re-import in Godot (`--headless --editor --quit`) and run `Tools/asset_factory/bake_kai_animations.gd` to rebuild `res://entities/player/kai_animations.res` with `LOOP_LINEAR` / `LOOP_NONE` flags and zero horizontal `Hips` XZ drift.
9. **Wire `AnimationTree` & FSM:** Bind clips inside `EchoBoundGame/entities/player/player.gd` (`BlendSpace1D`, `LocoScale`, dual `ActionA`/`ActionB` transitions) respecting `KaiFlowAnimator` secondary motion and `100`-char / `20`-method `gdlint` discipline.
10. **Runtime In-Game Verification:** Run `Tools/qa_check.ps1` (`test_parkour_and_ai.gd`) plus live Forward+ verification in `VerticalSliceLevel.tscn` / `MovementTestCourse.tscn`.
