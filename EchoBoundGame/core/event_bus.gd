extends Node

# --- ECHOBOUND Event Bus ---
# Global signal manager to decouple systems.

# Gameplay Signals
signal echo_memory_found(memory_id: String)
signal player_health_changed(current_health: int, max_health: int)
signal player_died

# UI Signals
signal show_subtitle(text: String, duration: float)
signal hide_subtitle

# Level Signals
signal level_completed
