extends Node3D
## Lightweight GPU particle presets for Kai's tier aura and landing impacts.

@export var enabled: bool = true
@export_range(0.25, 8.0) var frame_budget_ms: float = 2.0
@export_range(0, 256) var particle_cap: int = 64
@export var tier_enabled: Array[bool] = [true, true, true]

var _aura: GPUParticles3D
var _trail: GPUParticles3D
var _tier: int = 0
var _ambient: bool = false
var _refresh_time: float = 0.0

func setup() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_aura = _particles(false)
	_aura.position.y = 0.85
	add_child(_aura)
	_aura.emitting = false
	_trail = _particles(false)
	_trail.name = "TierTrail"
	_trail.position.y = 0.8
	_trail.local_coords = false
	_trail.lifetime = 0.35
	add_child(_trail)
	_trail.emitting = false
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)

func _exit_tree() -> void:
	# Keep the viewport measure flag clean on exit without crashing in headless mode.
	if _aura and is_inside_tree() and get_viewport():
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), false)

func _process(delta: float) -> void:
	_refresh_time += delta
	if _refresh_time >= 0.5:
		_refresh_time = 0.0
		_refresh_aura()

func set_tier(tier: int, ambient: bool) -> void:
	_tier = clampi(tier, 0, 2)
	_ambient = ambient
	_refresh_aura()

func set_motion(active: bool) -> void:
	if _trail:
		var count := maxi(1, mini(particle_cap, 6 if _tier == 1 else 16))
		if _trail.amount != count:
			_trail.amount = count
		var emit_trail := _allowed() and _tier > 0 and active and particle_cap > 0
		if _trail.emitting != emit_trail:
			_trail.emitting = emit_trail

func _allowed() -> bool:
	return enabled and _tier < tier_enabled.size() and tier_enabled[_tier]

func _refresh_aura() -> void:
	if not _aura:
		return
	var allowed := _allowed() and _tier > 0 and _ambient
	var count := mini(particle_cap, 12 if _tier == 1 else 40)
	# The budget is a viewport GPU time threshold, including the rest of the scene.
	var gpu_ms := RenderingServer.viewport_get_measured_render_time_gpu(
		get_viewport().get_viewport_rid()
	)
	if gpu_ms > frame_budget_ms:
		count = maxi(1, roundi(float(count) * 0.5))
	if _aura.amount != maxi(1, count):
		_aura.amount = maxi(1, count)
	_aura.emitting = allowed and count > 0

func spawn_impact(strength: float) -> void:
	if not _allowed() or particle_cap == 0 or DisplayServer.get_name() == "headless":
		return
	var burst := _particles(true)
	burst.amount = mini(particle_cap, clampi(roundi(strength * 1.5), 8, 36))
	add_child(burst)
	burst.top_level = true
	burst.global_position = global_position + Vector3.UP * 0.05
	burst.finished.connect(burst.queue_free)
	burst.emitting = true

func _particles(one_shot: bool) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.emitting = false
	particles.one_shot = one_shot
	particles.lifetime = 0.65 if one_shot else 1.3
	particles.explosiveness = 0.95 if one_shot else 0.0
	particles.visibility_aabb = AABB(Vector3(-3, -3, -3), Vector3(6, 6, 6))
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = 0.2 if one_shot else 0.48
	process.direction = Vector3.UP
	process.spread = 65.0 if one_shot else 25.0
	process.initial_velocity_min = 0.7 if one_shot else 0.15
	process.initial_velocity_max = 2.5 if one_shot else 0.7
	process.gravity = Vector3(0, -3, 0) if one_shot else Vector3.ZERO
	particles.process_material = process
	var mesh := SphereMesh.new()
	mesh.radius = 0.055 if one_shot else 0.025
	mesh.height = mesh.radius * 2.0
	mesh.radial_segments = 6
	mesh.rings = 3
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.55, 0.49, 0.42) if one_shot else Color(0.2, 1, 0.9)
	mesh.material = material
	particles.draw_pass_1 = mesh
	return particles
