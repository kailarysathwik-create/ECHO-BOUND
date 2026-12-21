# ECHOBOUND — Production Log

**Updated:** 2026-12-21
**Active Engine / Pipeline:** Godot 4.6.3 (Forward+, Jolt Physics) + Blender 5.1.2 + Sculta 0.4.7

## Completed Work
- **Sculta Studio Integration & Cel-Shaded Low-Poly Overhaul:**
  - Configured pinned `sculta-3d@0.4.7` MCP server (`Tools/mcp/node_modules/sculta-3d`) across `.agents/mcp_config.json` & `echobound-studio/mcp_config.json` (`eval`, `inspect`, `tx`, `export`) and validated deterministic asset pipeline (`Tools/sculta_factory/build_assets.py`).
  - Exported 9 strict-watertight (`WT=ok NM=0`) Sculta `.glb` assets (`cyber_sedan.glb`, `maglev_train.glb`, `street_lamp.glb`, `cyber_kiosk.glb`, `rooftop_turbine.glb`, `perimeter_pylon.glb`, `courier_pack.glb`, `facility_bot.glb`, `echo_core.glb`) + Blender-sculpted `npc_citizen.glb` (replacing blocky NPCs across `NPC.tscn` & `helios_core_city.gd`).
  - Applied `D:\fonts\` specialized typography (`Chillax-Bold.otf`, `Satoshi-Medium.otf`, `CabinetGrotesk-Extrabold.otf`) across `echobound_theme.tres`, Main Menu logo (`echobound_logo.png`), HUD (`PlayerHUD`), and cinematics.
  - Upgraded `player.gd` camera sweep obstruction (`_trace_camera` SphereShape3D + raycast + `near = 0.08`), city containment (`HeliosCitySim`), smart car braking / light impact (`-9/-10 HP`), Maglev Express dodge banner & `-55 HP` impact, and `1.6s` `ReloadOverlay` death screen.
- **PHASE E — Research Facility and Incident Cinematic:**
  - Created `IncidentCinematic.tscn` (`incident_cinematic.gd`) featuring Sculta `echo_core.glb` containment breach & `facility_bot.glb` sentinels chaining cleanly into playable `ResearchFacility.tscn` (`research_facility.gd`) with wall-run panels, laser hazards, 3 encrypted logs, core shard pickup, and city return lift.
- **Ultimate Spider-Man Comic Style + PHASE F & PHASE G Completed:**
  - **Comic-Book Ink & Ben-Day Halftone Style:** Upgraded `cel_shaded.gdshader`, `cel_outline_pass.tres`, `player.gd`, and `helios_core_city.gd` with thick dark ink silhouettes (`0.0055..0.016`), screen-space Ben-Day halftone dots inside shadows, comic-ink HUD drop shadows, and dynamic angled onomatopoeia popups (`"THWIP!"`, `"VAULT!"`, `"ZIP!"`, `"SWOOSH!"`, `"BAM!"`, `"ECHO!"`, `"BOOM!"`).
  - **PHASE F — Kai's Apartment, Echo Powers & Dialogue:** Created playable `KaiApartment.tscn` (`kai_apartment.gd`), branching comic `DialogueBox.tscn` (`dialogue_box.gd`) for Mira Chen & Plaza Ally Jin, and `[B] / [D-Pad Left]` Echo Pulse radar wave (`trigger_echo_pulse()`).
  - **PHASE G — Procedural Audio, Lighting & Optimization:** Added `default_bus_layout.tres` + zero-external-asset `SoundManager` autoload (`core/sound_manager.gd`) synthesizing pooled WAV footsteps, jumps, slides, grapple thwip, Echo sonar, alerts, UI blips, cyber synth loop, and speed-reactive wind bed; tightened bloom and verified split `test_phases_efg.gd` + full QA suite.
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
- **ALL PHASES COMPLETE (PHASES A, B, C, D, E, F, G)** styled in cohesive *Ultimate Spider-Man* cel-shaded comic aesthetic and validated via automated QA & Vulkan GPU inspection.
- **Ready Next:** Optional content expansion or release packaging export preset.

## Blockers
- None.
