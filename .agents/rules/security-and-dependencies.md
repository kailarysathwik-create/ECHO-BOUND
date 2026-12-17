---
description: Security, secret hygiene, pinned dependencies, and license compliance rules
---

# Studio Security & Dependency Rules

1. **Zero Committed Secrets:** Never write API keys, OAuth tokens, passwords, or private endpoints into `.agents/`, `Tools/`, `EchoBoundGame/`, or `Documentation/`.
2. **Pinned Project-Local Tooling:**
   - Python packages belong in `Tools/requirements-studio.txt` (exact `==` pins) and install into `S:\ECHO BOUND\.venv`.
   - Node MCP tools belong in `Tools/mcp/package.json` (exact pins) and install into `Tools/mcp/node_modules`.
3. **MCP Containment:** Keep `GODOT_MCP_ALLOWED_DIRS` scoped to `S:\ECHO BOUND\EchoBoundGame` so runtime/file operations cannot escape the game directory.
4. **Safe Script Execution:** Never pipe remote URLs into shells (`curl | sh`, `irm | iex`). Verify source repository, license (prefer MIT / Apache-2.0 / BSD), and dependencies before adding external packages.
5. **Audit Gate:** Run `Tools/security_audit.ps1` after dependency or MCP config changes.
