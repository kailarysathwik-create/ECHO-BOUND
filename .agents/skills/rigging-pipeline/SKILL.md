---
name: rigging-pipeline
description: Use when building armatures, Humanoid bone naming, weight painting, constraints, or IK setups between Blender 5.1 and Godot 4.6.
---

# Rigging Pipeline — ECHOBOUND

## Skeleton & BoneMap Standards
- **Godot `SkeletonProfileHumanoid` Compatibility:** Name deform bones consistently (`Hips`, `Spine`, `Chest`, `UpperChest`, `Neck`, `Head`, `LeftShoulder`..`LeftHand`, `RightShoulder`..`RightHand`, `LeftUpperLeg`..`LeftFoot`..`LeftToes`, `RightUpperLeg`..`RightFoot`..`RightToes`).
- **Clean Bone Rolls:** Align local bone axes uniformly (`+Y` along bone, `+Z` forward/bend plane consistent per limb chain) so retargeting and `OSIK` IK constraints behave predictably.
- **Root Motion Discipline:** Keep an unscaled root bone at `(0, 0, 0)` on the floor or drive capsule velocity cleanly from GDScript (`parkour-physics-guard`), avoiding drifting pivot offsets between idle and sprint clips.
- **Skinning QA Checklist:**
  - Normalize weights (`max <= 4` bone influences per vertex for clean GLB/GPU skinning).
  - Test extreme parkour poses (deep crouch slide, overhead mantle reach, wall-run bank) inside Blender before exporting GLB.
  - Apply armature/mesh `Scale = 1.0` cleanly before GLTF export (`export_def_bones=True` when using helper control rigs).
