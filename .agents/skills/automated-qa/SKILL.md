---
name: automated-qa
description: Use when running static GDScript lint, JSON/YAML validation, GLB audits, security checks, and Godot 4.6 headless test suites.
---

# Automated QA — ECHOBOUND

## Studio Verification Stack
Run the layered checks inside `S:\ECHO BOUND\Tools\` after non-trivial edits:
1. **Environment & Tooling (`Tools/verify_environment.ps1`):** Confirms `.venv` (`gdtoolkit`, `trimesh`, `pygltflib`, `mcp`), Godot 4.6.3, Blender 5.1.2, Node.js, and MCP entrypoints exist cleanly.
2. **Security & License Audit (`Tools/security_audit.ps1`):** Scans configs and scripts for committed secrets, verifies pinned requirements/package versions, and checks MCP containment settings.
3. **Full QA Suite (`Tools/qa_check.ps1`):**
   - Runs `gdlint` on project GDScript files (`EchoBoundGame/`, excluding `addons/`).
   - Validates JSON/YAML schemas in `.agents/`.
   - Re-validates factory GLB assets via `Tools/asset_factory/validate_glb.py`.
   - Scans `.tscn`/`.tres` files for broken `res://` references.
   - Executes Godot headless parser check (`--headless --quit`) and `res://test/test_parkour_and_ai.gd`.
4. **Rule:** Never silence, relax, or skip failing test assertions to force a green build; fix the underlying regression or report the genuine blocker.
