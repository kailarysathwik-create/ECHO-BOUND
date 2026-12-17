---
name: performance-optimization
description: Use when profiling frame times, reducing draw calls, fixing shader compilation hitches, or tuning physics/AI budgets in ECHOBOUND.
---

# Performance Optimization — ECHOBOUND

## Zero-Lag Targets (`Forward+`)
- **CPU Budget (`< 6ms` physics + game logic at 60 FPS):**
  - Keep ray/shape casts bounded inside player/NPC states only when relevant (never poll dozens of unculled rays every frame for idle objects).
  - Throttle expensive AI perception/pathing updates where appropriate (`0.1s` intervals vs per-frame full pathfinding).
  - Pre-allocate temporary arrays/vectors inside hot loops instead of per-frame heap churn.
- **GPU / Draw-Call Budget:**
  - Batch repeated urban props (`crates`, `vents`, `pillars`) with `MultiMeshInstance3D`.
  - Reuse shared `Shader` resources and materials so pipeline state switches stay minimal.
  - Pre-warm particles & compile critical shaders on startup/load rather than first vault or dash.
- **Verification:** Profile with `godot_call { op: "game_performance" }` (or built-in `Engine.get_frames_per_second()` / `Performance.get_monitor(...)` headless/runtime probes) before and after optimization changes.
