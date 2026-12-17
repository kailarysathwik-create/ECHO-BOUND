# ECHOBOUND — Autonomous AI Game Production Studio (`AGENTS.md`)

You are operating inside **ECHOBOUND**, a Godot 4.6.3 (Forward+) + Blender 5.1.2 third-person cel-shaded low-poly parkour action game project.

- **Workspace Root:** `S:\ECHO BOUND`
- **Godot Project Root:** `S:\ECHO BOUND\EchoBoundGame` (`res://`)
- **Blender Source Library:** `S:\ECHO BOUND\Models`
- **Studio Automation & Asset Factory:** `S:\ECHO BOUND\Tools`
- **Python Environment:** `S:\ECHO BOUND\.venv\Scripts\python.exe` (never bare `python` or `python3` on Windows due to Microsoft Store stubs)

---

## 1. Master Orchestrator Directives

1. **Preserve Existing Game Content:** Never delete or overwrite player controllers, characters (`CHARACTERS/`, `EchoBoundGame/entities/player/`), levels (`VerticalSliceLevel.tscn`), core singletons, shaders, or docs unless explicitly tasked with editing them.
2. **Automatic Skill Selection:** Select and read matching skills in `.agents/skills/<skill>/SKILL.md` (and installed `GodotPrompter` skills when relevant) before implementing tasks in those domains.
3. **Subagent Delegation Policy:** Delegate only genuinely independent tasks (parallel asset audits, multi-file research, isolated QA checks) using specialized subagents defined in `.agents/agents/`. Keep sequential tightly coupled edits in the main loop.
4. **Live Tooling & MCP Usage:**
   - **Godot 4.6.3 (`# godot` MCP):** Configured project-locally in `.agents/mcp_config.json` and `.agents/plugins/echobound-studio/mcp_config.json` in `compact` mode (`godot_catalog`, `godot_call`) sandboxed to `S:\ECHO BOUND\EchoBoundGame`.
   - **Blender 5.1 (`# blender` MCP):** Global `mcp-for-blender` (`127.0.0.1:9876`) when Blender GUI addon server is running; for unattended batch generation or CI, always use headless Blender CLI (`blender.exe -b --python ...`) via `Tools/asset_factory/`.
5. **Mandatory Verification Gate:** Every GDScript, scene, shader, or 3D asset change must be verified via `gdlint` + Godot headless check (`--headless --quit`) + `res://test/test_parkour_and_ai.gd` (or the Asset Factory GLB + Godot validator for 3D props). Never claim success without observed test output.

---

## 2. Studio Skill Routing Matrix

| Domain / Task | Local Studio Skill (`.agents/skills/`) | Companion Tools / MCPs |
|---|---|---|
| Core systems, scene ownership, autoloads | `game-architecture` | `godot_call` (`get_project_info`, `manage_autoloads`) |
| GDScript gameplay, LimboAI, signals, nodes | `godot-engineering` | `GodotPrompter`, `gdlint`, `godot_call` (`validate_script`) |
| Parkour physics, state machines, no-lag tuning | `parkour-physics-guard` | `godot --headless --script res://test/test_parkour_and_ai.gd` |
| Procedural hard-surface & prop modeling | `blender-procedural-modeling` | Blender 5.1 CLI (`-b --python`), `blender` MCP |
| Stylized characters, topology, proportions | `character-creation` | Blender 5.1, `CHARACTERS/` |
| Armatures, weight painting, IK constraints | `rigging-pipeline` | Blender 5.1, `OSIK` |
| Action tracks, NLA baking, AnimationTree | `animation-pipeline` | `AnimationLibrary` `.res`, `GodotPrompter` |
| Urban blockouts, modular kits, city layout | `environment-generation` | `csg_blockout`, `city_generator.gd` |
| Silhouette, texel budget, color palette rules | `low-poly-art-direction` | Blender CLI, Godot viewport |
| Toon ramps, outlines, crisp stylized lighting | `cel-shading` | `EchoBoundGame/shaders/cel_shaded.gdshader` |
| Surface materials, PBR-to-toon tuning, shaders | `materials-and-shaders` | `EchoBoundGame/shaders/`, `manage_shader` |
| Trails, impacts, speed lines, particles | `vfx-pipeline` | `GPUParticles3D`, `GodotPrompter` |
| Traversal flow, stamina, combat & AI feel | `gameplay-design` | `VerticalSliceLevel.tscn`, LimboAI BTs |
| SFX pools, footsteps, wind/music stems | `audio-pipeline` | `AudioStreamPlayer3D`, Audio buses |
| GLB export -> collision -> `.tscn` wrapping | `asset-integration` | `Tools/asset_factory/`, `validate_glb.py` |
| Static lint, schema checks, headless tests | `automated-qa` | `Tools/qa_check.ps1`, `Tools/run_bootstrap_tests.ps1` |
| Frame pacing, LODs, shader compile, draw calls | `performance-optimization` | Forward+ profiler, `MultiMeshInstance3D` |

---

## 3. Specialized Studio Agents (`.agents/agents/`)

- `godot-engineer`: Implements and refactors GDScript 4.6 gameplay, LimboAI behaviors, UI, and scene bindings while strictly respecting `parkour-physics-guard`.
- `blender-asset-artist`: Authors parametric Blender 5.1 Python scripts, clean UVs, materials, and GLB exports via `Tools/asset_factory/`.
- `technical-artist`: Tunes cel-shading, outlines, water/environment shaders, VFX, lighting, and draw-call optimization.
- `qa-verifier`: Runs `verify_environment.ps1`, `gdlint`, GLB validation, security audits, and Godot headless runtime tests (read-only/test-runner role).

---

## 4. Non-Negotiable Ground Rules

- Never place API keys, tokens, or passwords into workspace files or `.agents/` configs.
- Always invoke Python from `S:\ECHO BOUND\.venv\Scripts\python.exe` and npm from `C:\Program Files\nodejs\npm.cmd`.
- Check `Documentation/AI_STUDIO/` for environment, MCP, licensing, and bootstrap status before reinstalling or reconfiguring studio tooling.
