---
description: Run the complete ECHOBOUND verification, linting, security audit, and Godot headless regression suite.
---

# Studio QA Suite Workflow

1. Verify environment tools & local packages:
   ```powershell
   powershell -ExecutionPolicy Bypass -File "S:\ECHO BOUND\Tools\verify_environment.ps1"
   ```
2. Audit configuration security, secret hygiene, pinned dependencies, and licenses:
   ```powershell
   powershell -ExecutionPolicy Bypass -File "S:\ECHO BOUND\Tools\security_audit.ps1"
   ```
3. Run static GDScript lint, schema checks, GLB audits, and Godot headless tests:
   ```powershell
   powershell -ExecutionPolicy Bypass -File "S:\ECHO BOUND\Tools\qa_check.ps1"
   ```
4. If touching dependencies or MCP setup, run the full 8-test bootstrap harness:
   ```powershell
   powershell -ExecutionPolicy Bypass -File "S:\ECHO BOUND\Tools\run_bootstrap_tests.ps1"
   ```
