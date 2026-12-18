# ECHOBOUND — Production Log

**Updated:** 2026-12-17
**Active Engine / Pipeline:** Godot 4.6.3 (Forward+, Jolt Physics) + Blender 5.1.2

## Completed Work
- **Bug Fixes & Player Feel Upgrades:**
  - **Vulkan Shader / Glow Patch Fix:** Guarded `pow()` (`max(..., 0.0001)`) and `normalize()` (`length > 0.0001`) + HDR clamping across `cel_shaded.gdshader`, `cel_outline.gdshader`, and `cel_water.gdshader`; tightened bloom threshold (`1.65`, `glow_bloom = 0.03`), sun shadow distance (`120.0`), and solar panel pedestal mounts (`+0.9m`).
  - **Sprint Double-Jump Fix:** Fixed `_step_air` `elif climb_cd` branch swallowing `jump`/`dodge` while holding `WASD + Shift`, added `0.16s` Coyote Time + `0.12s` Jump Buffer, and reset `flips = 0` on vault/mantle/wall transitions.
  - **Health Impact System:** Wired `HealthComponent` fall damage above `17.0 m/s` impact (mitigated 50% when rolling/sliding), `HealthBar` sync, `DamageVignette` edge pulse, controller rumble, passive regen, and full-HP auto-respawn.
  - **PS4 / Xbox Controller Support:** Bound full Xbox/DualShock/DualSense button + trigger layouts in `project.godot` & `ParkourVfx.ensure_inputs()`, implemented deadzone-curved Right Stick look in `player.gd`, added haptic rumble, and exposed live `AUTO / XBOX / PS4` prompt style + Stick Sens / Deadzone / Invert Y / Vibration settings in `GameManager`, `PauseMenu`, and `ControlsSheet`.
  - **Echo Trails Disabled:** `echo_trails_enabled = false` in `player.gd` per direction.
- **PHASE A — Cel-Shading Material Pipeline:** Completed shared `.tres` presets + `CelMaterialLibrary`.
- **PHASE B — Helios City Environment & Boundaries:**
  - Built physical & visual perimeter seawalls (`WestWall`, `EastWall`, `NorthWall`, `SouthHarborQuay`) + sky boundary colliders containing `[X: -77..157, Z: -137..194]`.
  - Added perimeter beacons, North & Harbor sector boundary gates (`SectorGate_North`, `SectorGate_Harbor`), Elevated Maglev Monorail deck + glowing rail + moving `MaglevTrain`, coastal horizon islands/hills, and bay cargo ships.
- **Day Cycle, Sky Clouds, Custom HUD & Interactive Kai's Den:**
  - Extended `DayNightCycle` full 24h cycle from `140s` to `900s` (15 minutes) and added `22` drifting 3-puff stylized sky clouds (`SkyClouds`) dynamically tinted across Sunrise/Morning/Evening/Night.
  - Redesigned `PlayerHUD` (`VitalCard`, skewed Health/Stamina gauges with `HpTextLabel`/`GaitLabel`, top-right button separation above `ClockPill` and cyan `MinimapFrame`, `BeaconPill`, contextual `InteractPrompt`, and `LoreCard`).
  - Converted `Safehouse` (`kai_den.gd`) into a furnished interior & patio (`DenRug`, 3-monitor `HackerDesk`, `CorkboardFrame` + clues, sleeper `BedFrame`/`Mattress`, `GearBench` + `VisorDisplay`, `ServerRack`, `SciFiCrate`) with 4 interactive stations (`G / X`).
- **PHASE C — Rooftop Level Composition:**
  - Built connected multi-district rooftop routes (`rooftop_course.gd`): Courier West mantle/ramp/parallel wall-run alley -> Block3 hurdles, Courier East `Block4ClimbWall` (16 rungs) -> Beam & Vaults -> `SkyWallPanelL/R` billboard wall-run crossing -> `Office4AscentRamp` -> `MonorailPlatform` -> `SkyBridgeToPlaza` drop onto `PlazaRollLanding`, plus `6` spinning collectible `FlowBeacon_0..5` checkpoints synced with HUD progress and combo popups.
- **Stylized Main Menu Redesign & Save System:**
  - Built live 3D sunset rooftop backdrop (`levels/main_menu/main_menu_backdrop.gd`) with Kai Vance Hero (`parkour_moves.glb`), crates/rail lights, banner, sunset clouds, and iconic Twin-Pylon Orbital Halo Spire (also crowning `HeliosPrime` in `city_furniture.gd`).
  - Added stylized `ECHOBOUND` Orbital Ring logo (`assets/ui/echobound_logo.png` via `Tools/ui_factory/generate_logo.py`), slanted diagonal frost sidebar (`menu_slant_bg.gd`), vector menu glyphs (`menu_glyph.gd`), `[Enter] Select / [Esc] Back` keycaps, `v0.4.0 | Vertical Slice` badge, save-aware `Continue`, `New Game`, `Load Game`, `Settings`, `Extras`, and `Quit` (`GameManager` `user://save.cfg` persistence).
- **PHASE D — Opening Cinematic (`levels/cinematics/OpeningCinematic.tscn`):**
  - Implemented multi-beat dawn opening sequence (`opening_cinematic.gd`) over Helios City & Halo Spire -> tracking Kai stepping out of Kai's Den -> visor Echo signal pulse ring -> `EventBus` letterbox subtitles -> seamless transition into `VerticalSliceLevel.tscn` (skippable cleanly with `Space / Esc / Enter / A`).

## Current Work
- **Completed PHASE A, PHASE B, PHASE C, Menu Overhaul, & PHASE D**, validating visually and via automated checks.
- **Ready Next:** **PHASE E — Research Facility and Incident Cinematic** (next narrative milestone when approved).

## Blockers
- None.
