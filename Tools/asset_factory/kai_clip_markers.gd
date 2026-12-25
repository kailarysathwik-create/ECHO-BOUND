extends RefCounted
## Timing annotations for the kit. Fractions can be refined against the contact sheets.

const LOCOMOTION := [
	"walk", "run", "run_back", "sprint", "surge_sprint", "strafe_left", "strafe_right",
	"crouch_walk", "balance_walk",
]
const CONTACT := [
	"vault", "side_vault_left", "side_vault_right", "front_handspring", "mantle",
	"ledge_pullup", "wall_kick", "wall_kick_left", "tic_tac", "tic_tac_left",
]
const LANDINGS := [
	"land_soft", "hard_land", "heavy_land", "roll_land", "roll_land_left",
	"slam_land", "grapple_land", "hurt_light", "hurt_light_left", "hurt_light_right",
]

static func annotate(clip: Animation, name: String) -> void:
	if name in LOCOMOTION:
		clip.add_marker(&"foot_left", clip.length * 0.18)
		clip.add_marker(&"foot_right", clip.length * 0.68)
	elif name in CONTACT:
		clip.add_marker(&"contact", clip.length * 0.5)
	elif name in LANDINGS:
		clip.add_marker(&"impact", clip.length * 0.12)
	elif name == "grapple_release":
		clip.add_marker(&"release", clip.length * 0.2)
	elif name == "transform":
		clip.add_marker(&"pulse", clip.length * 0.35)
