---
name: vfx-pipeline
description: Use when implementing stylized GPU particles, speed lines, dust bursts, trails, or impact hits in ECHOBOUND.
---

# VFX Pipeline — ECHOBOUND

## Stylized VFX Principles
- **Cel-Cohesive Shapes:** Use crisp alpha-cutout billboards, faceted low-poly burst meshes, or stepped-alpha shader strips rather than blurry realistic smoke sprites.
- **Zero-Hitch Execution (`no lag`):**
  - Pre-warm or pool `GPUParticles3D` / trail emitters during level initialization so the first dash, slide, or landing never triggers a Vulkan pipeline compile hitch.
  - Cap `amount` conservatively (`12 - 48` particles per burst, `lifetime <= 0.6s`, `one_shot = true` for impacts).
- **Gameplay Clarity:**
  - Footstep/slide dust kicks (`emit_particle` aligned opposite horizontal velocity).
  - Sprint/wall-run speed streaks fade smoothly via velocity threshold (`lerp` with `1.0 - exp(-speed * delta)`).
  - Keep camera center readable during combat/parkour transitions.
