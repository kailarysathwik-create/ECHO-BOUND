---
name: gameplay-design
description: Use when tuning movement feel, parkour flow chaining, AI encounters, stamina/feedback loops, or HUD readability in ECHOBOUND.
---

# Gameplay Design — ECHOBOUND

## Core Loop Pillars
1. **Momentum Preservation:** Vaulting, sliding under ducts, and chaining wall-runs should preserve or reward horizontal momentum instead of halting the player.
2. **Input Buffering & Coyote Time:**
   - Jump buffer window: `0.12s - 0.16s` before landing.
   - Coyote grace window: `0.10s - 0.14s` after leaving a ledge.
   - Forgiving mantle/vault snap zones so high-speed routes feel heroic without magnetic teleportation.
3. **Readable Enemy & NPC Feedback (`LimboAI`):**
   - Telegraph patrols, alerts, and engagement states cleanly in HUD/audio/posture before dealing damage.
4. **Telemetry & Playtesting:** Expose crisp debug telemetry (`state`, `horizontal_speed`, `fps`) via `PlayerHUD.tscn` toggleable debug views and test edge transitions in `res://test/test_parkour_and_ai.gd`.
