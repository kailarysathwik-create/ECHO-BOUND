---
name: audio-pipeline
description: Use when configuring Godot 4.6 audio buses, SFX voice pooling, spatial 3D sound emitters, or dynamic wind/parkour audio.
---

# Audio Pipeline — ECHOBOUND

## Bus Architecture & Mixing
- **Standard Bus Hierarchy (`default_bus_layout.tres`):**
  - `Master` -> `Music`, `SFX` (`Limiter` + subtle `Compressor`), `UI`, `Ambience`
  - Normalize transient SFX cleanly so footstep/slide layers never clip during rapid chains.
- **Voice Pooling & Randomization:**
  - Use small reusable `AudioStreamPlayer` / `AudioStreamPlayer3D` pools with pitch variance (`randf_range(0.92, 1.08)`) and `AudioStreamRandomizer` to eliminate robotic repetition without spawning/freeing nodes every footstep.
- **Velocity-Driven Wind & Slide Loops:**
  - Smooth volume & low-pass filter cutoff via `1.0 - exp(-rate * delta)` against player horizontal speed.
- **Headless Audio Guard:** Ensure audio manager code handles `--headless` (`Dummy` audio driver) cleanly without runtime errors in CI tests.
