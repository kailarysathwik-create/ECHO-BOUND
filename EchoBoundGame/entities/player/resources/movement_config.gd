class_name MovementConfig
extends Resource

## Reusable parkour locomotion, traversal, and camera tuning Resource for Kai Vance.

@export_group("Ground Locomotion")
@export var walk_speed: float = 3.8
@export var sprint_speed: float = 8.2
@export var crouch_speed: float = 2.6
@export var max_momentum_speed: float = 14.0
@export var ground_acceleration: float = 16.0
@export var ground_deceleration: float = 20.0
@export var turn_speed: float = 16.0
@export var ground_snap_length: float = 0.30
@export var max_step_height: float = 0.48
@export var min_step_height: float = 0.06
@export var respawn_fall_y: float = -25.0

@export_group("Jump and Air")
@export var jump_velocity: float = 7.6
@export var jump_cut_multiplier: float = 0.50
@export var gravity_multiplier: float = 1.85
@export var apex_gravity_multiplier: float = 0.72
@export var apex_velocity_threshold: float = 1.8
@export var air_acceleration: float = 6.8
@export var air_deceleration: float = 0.9
@export var apex_air_accel_boost: float = 1.35
@export var coyote_time: float = 0.14
@export var jump_buffer_time: float = 0.14
@export var hard_landing_speed: float = 4.5

@export_group("Momentum Slide")
@export var slide_base_speed: float = 10.6
@export var slide_boost_factor: float = 1.18
@export var slide_max_speed: float = 14.0
@export var slide_min_exit_speed: float = 3.4
@export var slide_duration: float = 0.95
@export var slide_slope_accel: float = 11.5
@export var slide_uphill_decel: float = 9.0
@export var slide_flat_friction: float = 4.8
@export var slide_steer_rate: float = 2.4
@export var slide_jump_boost: float = 1.8

@export_group("Vault and Ledge")
@export var vault_min_height: float = 0.40
@export var vault_max_height: float = 1.35
@export var vault_probe_distance: float = 1.20
@export var vault_max_hurdle_depth: float = 0.85
@export var vault_exit_speed: float = 6.8
@export var ledge_min_height: float = 1.25
@export var ledge_max_height: float = 2.65
@export var ledge_probe_distance: float = 0.95
@export var ledge_hang_offset: float = 0.44
@export var ledge_hang_vertical_offset: float = 1.62
@export var ledge_climb_duration: float = 0.34
@export var ledge_shimmy_speed: float = 2.1
@export var ledge_regrab_cooldown: float = 0.35

@export_group("Wall Run")
@export var wall_run_speed: float = 9.0
@export var wall_run_duration: float = 1.75
@export var wall_run_gravity_start: float = 0.08
@export var wall_run_gravity_end: float = 0.50
@export var wall_jump_up_force: float = 7.1
@export var wall_jump_away_force: float = 7.6
@export var wall_jump_forward_force: float = 4.0
@export var wall_regrab_cooldown: float = 0.28
@export var vertical_wall_run_height: float = 3.8
@export var vertical_wall_run_duration: float = 0.85
@export var max_parkour_stamina: float = 100.0
@export var wall_stamina_drain: float = 24.0
@export var stamina_regen_rate: float = 44.0
@export var require_designated_wall_surface: bool = true
@export_flags_3d_physics var world_collision_mask: int = 1
@export_flags_3d_physics var wall_run_collision_mask: int = 2

@export_group("Camera")
@export var mouse_sensitivity: float = 0.0026
@export var controller_look_sensitivity: float = 2.4
@export var min_pitch: float = -48.0
@export var max_pitch: float = 64.0
@export var base_fov: float = 75.0
@export var sprint_fov: float = 90.0
@export var parkour_fov: float = 96.0
@export var fov_damp_speed: float = 9.0
@export var follow_horiz_damp: float = 26.0
@export var follow_height_damp: float = 15.0
@export var air_height_damp: float = 24.0
@export var look_ahead_distance: float = 0.45
@export var look_ahead_damp: float = 6.0
@export var camera_tilt_damp: float = 12.0
@export var shoulder_offset_x: float = 0.38
@export var shoulder_damp: float = 10.0
@export var base_spring_length: float = 2.9
@export var sprint_spring_length: float = 3.25
@export var spring_length_damp: float = 8.0
@export var landing_dip_strength: float = 0.22
@export var landing_dip_damp: float = 14.0
