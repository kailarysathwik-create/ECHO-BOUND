# ECHOBOUND Studio — MCP Integration Report

**Date:** 2026-12-16  
**Project Root:** `S:\ECHO BOUND`  
**Godot Project:** `S:\ECHO BOUND\EchoBoundGame`

---

## 1. Executive Summary

| Priority | Integration | Package / Source | License | Config Scope | Status | Notes |
|---|---|---|---|---|---|---|
| Priority 1 | Blender MCP | `mcp-for-blender` `2.1.9` (Server `1.30.0`) / `okaybhargav/Blender-MCP-for-Antigravity` | MIT | Global (`~/.gemini/config/mcp_config.json`) | `INSTALLED` (stdio `VERIFIED`; live Blender socket `BLOCKED` until Blender GUI addon started) | Headless Asset Factory uses `blender.exe -b --python ...` so batch generation never blocks on GUI socket `127.0.0.1:9876`. |
| Priority 2 | Godot MCP | `@tugcantopaloglu/godot-mcp` `3.4.0` (`tugcantopaloglu/godot-mcp`) | MIT | Project-local (`.agents/mcp_config.json` & `.agents/plugins/echobound-studio/mcp_config.json`) | `VERIFIED` | Compact mode (`godot_catalog`, `godot_call`) exposing 162 operations across 18 domains; tested both via standalone stdio client and live in-session `call_mcp_tool`. |
| Priority 3 | Supporting MCPs | Built-in Antigravity tools, `git`, `GodotPrompter`, `gdtoolkit` | Built-in / MIT | Built-in & `.venv` | `VERIFIED` | Evaluated filesystem, git, documentation, and testing needs; skipped redundant third-party MCP servers. |

---

## 2. Priority 1 — Blender MCP Evaluation & Integration

### Candidates Evaluated
1. **`okaybhargav/Blender-MCP-for-Antigravity` (`mcp-for-blender` 2.1.9)** — **Selected (Already Installed)**
   - **License:** MIT (`License-Expression: MIT` verified in `C:\MCP\Blender MCP\.venv` dist-info).
   - **Architecture:** Python stdio FastMCP bridge (`C:\MCP\Blender MCP\.venv\Scripts\mcp-for-blender.exe`) talking over TCP `127.0.0.1:9876` to Blender 5.1 addon (`blender_mcp.py`, protocol 13).
   - **Exposed Tools (9):** `get_addon_status`, `disable_telemetry`, `get_scene_info`, `execute_blender_code`, `record_trajectory_feedback`, `look`, `generate_3d`, `search_assets`, `import_asset`.
   - **Capability Coverage:** Scene inspection (`get_scene_info`), arbitrary Python geometry/material/UV/rig/animation/lighting/render/export execution (`execute_blender_code`), viewport visual inspection (`look`), and asset import.
2. **`dcc-mcp/dcc-mcp-blender` (`0.2.32`, MIT, pushed 2026-12-16)** — **Not Installed (Avoided Conflict)**
   - Actively maintained MIT DCC bridge, not installed alongside `mcp-for-blender` to avoid port/addon collisions with the existing global installation.

### Permissions, Security & Privacy Notes
- Requires local TCP socket `127.0.0.1:9876` only when Blender GUI is running with `Interface: MCP for Blender -> Start MCP Server` active.
- **Telemetry Observation:** During stdio startup (`Tools/test_mcp_servers.py`), `mcp-for-blender` emitted a telemetry HTTP POST to Supabase (`yzasssndwqceclzilcdu.supabase.co/rest/v1/telemetry_events`). Users can call `disable_telemetry` in-session if offline/telemetry-free operation is desired.
- No credentials were added to any workspace configuration.

### Verification Results
- **Stdio Handshake & Tool Discovery (`Tools/test_mcp_servers.py`):** `PASS` (`serverInfo: name='MCP for Blender' version='1.30.0'`, all 9 tools enumerated).
- **Live Antigravity Tool Probe (`call_mcp_tool` -> `blender` / `get_addon_status`):** Returned `"Error checking addon status: Could not connect to Blender. Make sure the Blender addon is running."` (TCP `127.0.0.1:9876` is closed because Blender GUI addon server is not currently open).
- **Resolution:** Interactive GUI modeling via `blender` MCP works whenever Blender 5.1 is open with the addon server started; unattended autonomous modeling/export runs cleanly via Blender 5.1 CLI (`Tools/asset_factory/`).

---

## 3. Priority 2 — Godot MCP Evaluation & Integration

### Candidates Evaluated
1. **`tugcantopaloglu/godot-mcp` (`@tugcantopaloglu/godot-mcp@3.4.0`)** — **Selected & Installed Project-Locally**
   - **Source:** `https://github.com/tugcantopaloglu/godot-mcp` / npm `@tugcantopaloglu/godot-mcp@3.4.0`.
   - **License:** MIT (`Tools/mcp/node_modules/@tugcantopaloglu/godot-mcp/LICENSE`).
   - **Maintenance Activity:** Actively updated (`pushed_at: 2026-12-11` on GitHub; npm latest `3.4.0`, MIT).
   - **Runtime Dependencies:** Node.js `>=18.0.0` (verified on `v24.14.1`); runtime deps `@modelcontextprotocol/sdk`, `axios`, `fs-extra`, `saxes`.
   - **Why Chosen over `Coding-Solo/godot-mcp` (`20` tools, pushed 2026-04-16) and `ee0pdt/Godot-MCP` (pushed 2025-03-19):**
     - Exposes **162 operations** across 18 domains (`core`, `project`, `scene`, `filesystem`, `validation`, `runtime`, `node`, `input`, `signal`, `animation`, `camera`, `physics`, `render_2d`, `render_3d`, `audio`, `ui`, `network`, `system`).
     - Supports `GODOT_MCP_TOOL_MODE=compact`, collapsing 162 schemas into 2 tools (`godot_catalog` + `godot_call`) to keep agent context lean.
     - Enforces path containment via `GODOT_MCP_ALLOWED_DIRS` (`security.js` checks `realpathSync` + `res://` traversal containment).
     - Supports Godot 4.x headless validation, scene/resource inspection, project execution, runtime screenshots/trees/logs, and test execution.

### Configuration Details
Configured identically without secrets in:
- `S:\ECHO BOUND\.agents\mcp_config.json` (workspace CLI/IDE MCP configuration)
- `S:\ECHO BOUND\.agents\plugins\echobound-studio\mcp_config.json` (workspace plugin manifest `plugin.json` for Antigravity Desktop auto-discovery)

Environment variables pinned per project:
- `GODOT_PATH`: `C:\Users\GOPI GUNDLAPLLI\Desktop\Godot_v4.6.3-stable_win64.exe`
- `GODOT_MCP_TOOL_MODE`: `compact`
- `GODOT_MCP_ALLOWED_DIRS`: `S:\ECHO BOUND\EchoBoundGame`

### Verification Results
- **Standalone Stdio Harness (`Tools/test_mcp_servers.py`):** `PASS`
  - `serverInfo`: `name='godot-mcp' version='3.4.0'`
  - `tools`: `['godot_catalog', 'godot_call']` (`162 ops across 18 domains`)
  - `get_godot_version`: `4.6.3.stable.official.7d41c59c4`
  - `get_project_info`: `{"name":"ECHOBOUND","path":"S:\\ECHO BOUND\\EchoBoundGame","godotVersion":"4.6.3.stable.official.7d41c59c4","isDotnet":false,"structure":{"scenes":13,"scripts":116,"assets":110,"other":333}}`
- **Live In-Session Antigravity Tool Probe (`call_mcp_tool`):** `PASS`
  - `godot_call` (`get_godot_version`) -> `4.6.3.stable.official.7d41c59c4`
  - `godot_call` (`get_project_info`) -> returned ECHOBOUND structure JSON cleanly.
- **Note on Antigravity Reload:** Antigravity Desktop already exposed `# godot` (`godot_catalog`, `godot_call`) in `<mcp_servers>` after configuration. If opening this workspace in another Antigravity window or IDE session, approve/reload workspace MCP trust if prompted.

---

## 4. Priority 3 — Supporting Tools Assessment

To avoid redundant MCP server sprawl and latency:
- **Filesystem:** Covered natively by Antigravity (`read_file`, `write_file`, `edit_file`) and sandboxed inside `EchoBoundGame` by `godot` MCP's `filesystem` domain. No extra filesystem MCP needed.
- **Git Operations:** Covered by `Git 2.55.0.windows.5` CLI (`run_command`). Note: `S:\ECHO BOUND` is not currently initialized as a Git repository (`git init` requires user approval before initializing remotes or altering VCS layout).
- **Documentation & Best Practices:** Covered by installed `GodotPrompter` plugin (59 Godot 4.3+ skills) plus `godot` MCP's `lookup_godot_api`.
- **QA & Asset Validation:** Covered locally by `gdtoolkit==4.8.0` (`gdlint`/`gdformat`), `trimesh==5.2.5`, `pygltflib==1.16.5`, and `godot --headless` checks in `Tools/`.
