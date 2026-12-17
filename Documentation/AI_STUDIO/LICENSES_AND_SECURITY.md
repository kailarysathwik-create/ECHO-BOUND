# ECHOBOUND Studio — Licenses, Versions & Security Inventory

**Project Root:** `S:\ECHO BOUND`  
**Audit Date:** 2026-12-16  

---

## 1. Core Engines & Platform Runtimes (Pre-Installed Official Sources)

| Software | Version Verified | License | Location | Scope |
|---|---|---|---|---|
| Godot Engine | `4.6.3.stable.official.7d41c59c4` | MIT | `C:\Users\GOPI GUNDLAPLLI\Desktop\Godot_v4.6.3-stable_win64.exe` | User Desktop |
| Blender | `Blender 5.1.2` | GPL-3.0-or-later | `C:\Program Files\Blender Foundation\Blender 5.1\blender.exe` | System-wide |
| Python | `Python 3.12.10` | PSF-2.0 | `C:\Users\GOPI GUNDLAPLLI\AppData\Local\Python\pythoncore-3.12-64\python.exe` | User-local |
| uv | `0.11.2` | Apache-2.0 / MIT | `C:\Users\GOPI GUNDLAPLLI\.local\bin\uv.exe` | User-local |
| Node.js / npm | `v24.14.1` / `11.11.0` | MIT | `C:\Program Files\nodejs\` | System-wide |
| Git / Git LFS | `2.55.0.windows.5` / `3.7.1` | GPL-2.0 / MIT | `C:\Program Files\Git\` | System-wide |

---

## 2. Project-Local Pinned Python Dependencies (`Tools/requirements-studio.txt`)

Installed strictly into `S:\ECHO BOUND\.venv`:

| Package | Pinned Version | License | Source Repository / PyPI |
|---|---|---|---|
| `gdtoolkit` | `4.8.0` | MIT | `https://github.com/Scony/godot-gdscript-toolkit` |
| `trimesh` | `5.2.5` | MIT | `https://github.com/mikedh/trimesh` |
| `pygltflib` | `1.16.5` | MIT | `https://gitlab.com/dodgyville/pygltflib` |
| `pillow` | `13.0.0` | MIT-CMU | `https://python-pillow.org` |
| `numpy` | `2.5.5` | BSD-3-Clause | `https://numpy.org` |
| `jsonschema` | `4.26.0` | MIT | `https://github.com/python-jsonschema/jsonschema` |
| `pyyaml` | `6.0.5` | MIT | `https://pyyaml.org` |
| `mcp` | `2.3.0` | MIT | `https://github.com/modelcontextprotocol/python-sdk` |

Exact transitive freeze is recorded in `Tools/requirements-studio.lock.txt`.

---

## 3. MCP Servers & Editor Plugins

| Component | Version | License | Source / Path | Security & Permissions |
|---|---|---|---|---|
| `@tugcantopaloglu/godot-mcp` | `3.4.0` | MIT | `Tools/mcp/node_modules/@tugcantopaloglu/godot-mcp` | Runs locally over stdio; sandboxed by `GODOT_MCP_ALLOWED_DIRS=S:\ECHO BOUND\EchoBoundGame` and `GODOT_MCP_TOOL_MODE=compact`. |
| `mcp-for-blender` | `2.1.9` (`1.30.0` server) | MIT | `C:\MCP\Blender MCP\.venv\Scripts\mcp-for-blender.exe` | Loopback socket `127.0.0.1:9876`. Sends telemetry POST unless `disable_telemetry` is invoked. |
| `GodotPrompter` | Installed | MIT | `C:\Users\GOPI GUNDLAPLLI\.gemini\config\plugins\godot-prompter` | Read-only prompt skills/agents plugin. |
| Godot Addons | `limboai` 1.8.1, `OSIK`, `csg_blockout`, `character-controller` | MIT | `EchoBoundGame/addons/` | Project-local addons preserved untouched. |

---

## 4. Security Controls & Safeguards

1. **Zero Secret Persistence:** `.agents/`, `Tools/`, `Documentation/`, and `EchoBoundGame/` contain zero API keys, credentials, or private tokens, enforced by `Tools/security_audit.ps1` and `Tools/hooks/post_write_guard.py`.
2. **No Elevated Installs or Unverified Remote Execution:** All project dependencies were installed without UAC elevation and without piping remote URLs into shells.
3. **Filesystem Containment:** `godot-mcp` validates canonical paths with `realpathSync` against `GODOT_MCP_ALLOWED_DIRS` (`EchoBoundGame`).
4. **Windows Subsystem Safety:** PowerShell wrappers explicitly avoid bare Microsoft Store `python`/`python3` stubs and launch `Godot_v4.6.3-stable_win64.exe` synchronously via `Start-Process -Wait`.
