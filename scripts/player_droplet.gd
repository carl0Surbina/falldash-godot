class_name PlayerDroplet
extends Node3D

var mesh_pivot: Node3D
var droplet_mesh: MeshInstance3D
var shadow_mesh: MeshInstance3D
var droplet_mat: ShaderMaterial
var wake_particles: GPUParticles3D
var burst_particles: GPUParticles3D

var _scale_cur: Vector3 = Vector3.ONE
var _scale_vel: Vector3 = Vector3.ZERO
var _boost_glow: float = 0.0
var _roll_angle: float = 0.0

func _ready() -> void:
	mesh_pivot = Node3D.new()
	add_child(mesh_pivot)

	droplet_mesh = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.95
	sphere.height = 1.9
	sphere.radial_segments = 32
	sphere.rings = 24
	droplet_mesh.mesh = sphere
	droplet_mesh.position = Vector3(0.0, 0.95, 0.0)
	droplet_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	droplet_mat = ShaderMaterial.new()
	droplet_mat.shader = load("res://shaders/water_droplet.gdshader")
	droplet_mesh.material_override = droplet_mat
	mesh_pivot.add_child(droplet_mesh)

	# Crisp specular inner bubble core for extra Frutiger Aero depth
	var core := MeshInstance3D.new()
	var core_sphere := SphereMesh.new()
	core_sphere.radius = 0.34
	core_sphere.height = 0.68
	core_sphere.radial_segments = 16
	core_sphere.rings = 12
	core.mesh = core_sphere
	core.position = Vector3(-0.18, 0.24, -0.15)
	var core_mat := StandardMaterial3D.new()
	core_mat.albedo_color = Color(0.85, 0.99, 1.0, 0.55)
	core_mat.emission_enabled = true
	core_mat.emission = Color(0.6, 0.95, 1.0)
	core_mat.emission_energy_multiplier = 0.9
	core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	core_mat.roughness = 0.05
	core.material_override = core_mat
	droplet_mesh.add_child(core)

	# Ground contact shadow quad (stays on terrain directly beneath droplet)
	shadow_mesh = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2.8, 2.8)
	quad.orientation = PlaneMesh.FACE_Y
	shadow_mesh.mesh = quad
	shadow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sh_mat := ShaderMaterial.new()
	sh_mat.shader = load("res://shaders/contact_shadow.gdshader")
	shadow_mesh.material_override = sh_mat
	add_child(shadow_mesh)

	_build_particles()

func _build_particles() -> void:
	var bead_mesh := SphereMesh.new()
	bead_mesh.radius = 0.14
	bead_mesh.height = 0.28
	bead_mesh.radial_segments = 8
	bead_mesh.rings = 6

	var bead_mat := StandardMaterial3D.new()
	bead_mat.albedo_color = Color(0.68, 0.95, 1.0, 0.72)
	bead_mat.emission_enabled = true
	bead_mat.emission = Color(0.45, 0.92, 1.0)
	bead_mat.emission_energy_multiplier = 0.28
	bead_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bead_mat.roughness = 0.08
	bead_mesh.material = bead_mat

	# Continuous wake spray trail
	wake_particles = GPUParticles3D.new()
	wake_particles.amount = 36
	wake_particles.lifetime = 0.45
	wake_particles.local_coords = false
	wake_particles.position = Vector3(0.0, 0.55, 0.7)
	wake_particles.draw_pass_1 = bead_mesh
	var wake_pm := ParticleProcessMaterial.new()
	wake_pm.direction = Vector3(0.0, 0.65, 1.0)
	wake_pm.spread = 36.0
	wake_pm.initial_velocity_min = 3.0
	wake_pm.initial_velocity_max = 7.5
	wake_pm.gravity = Vector3(0.0, -14.0, 0.0)
	wake_pm.scale_min = 0.55
	wake_pm.scale_max = 1.25
	wake_pm.color = Color(0.78, 0.97, 1.0, 0.85)
	wake_particles.process_material = wake_pm
	add_child(wake_particles)

	# One-shot splash burst emitter
	burst_particles = GPUParticles3D.new()
	burst_particles.amount = 28
	burst_particles.lifetime = 0.55
	burst_particles.one_shot = true
	burst_particles.explosiveness = 0.92
	burst_particles.local_coords = false
	burst_particles.emitting = false
	burst_particles.position = Vector3(0.0, 0.5, 0.0)
	burst_particles.draw_pass_1 = bead_mesh
	var burst_pm := ParticleProcessMaterial.new()
	burst_pm.direction = Vector3(0.0, 1.0, 0.2)
	burst_pm.spread = 78.0
	burst_pm.initial_velocity_min = 6.0
	burst_pm.initial_velocity_max = 15.0
	burst_pm.gravity = Vector3(0.0, -20.0, 0.0)
	burst_pm.scale_min = 0.7
	burst_pm.scale_max = 1.65
	burst_pm.color = Color(0.84, 0.99, 1.0, 0.95)
	burst_particles.process_material = burst_pm
	add_child(burst_particles)

func trigger_squash(strength: float = 1.0) -> void:
	_scale_cur = Vector3(1.0 + 0.42 * strength, maxf(0.48, 1.0 - 0.38 * strength), 1.0 + 0.34 * strength)
	_scale_vel = Vector3(-1.8 * strength, 3.2 * strength, -1.4 * strength)
	_boost_glow = minf(1.3, _boost_glow + 0.7 * strength)
	burst_particles.restart()
	burst_particles.emitting = true

func trigger_boost_flash() -> void:
	_boost_glow = 1.25
	burst_particles.restart()
	burst_particles.emitting = true

func update_visual(dt: float, speed: float, vel_y: float, steer: float, grounded: bool, slamming: bool, in_water: bool, ground_y: float) -> void:
	# Target fluid squash-and-stretch shape
	var target := Vector3.ONE
	var speed_frac: float = clampf((speed - 14.0) / 42.0, 0.0, 1.0)
	if slamming and not grounded:
		# Sleek vertical needle slicing downward
		target = Vector3(0.70, 1.48, 0.78)
	elif not grounded:
		# Teardrop stretching along vertical/forward arc
		var stretch: float = clampf(absf(vel_y) * 0.018, 0.0, 0.28)
		target = Vector3(0.88, 1.0 + stretch, 1.12 + speed_frac * 0.14)
	else:
		# Gliding low & forward-stretched on hills
		target = Vector3(1.08 + speed_frac * 0.12, 0.84 - speed_frac * 0.08, 1.14 + speed_frac * 0.24)

	# Damped spring for juicy liquid jiggle
	var stiffness: float = 140.0
	var damping: float = 13.0
	var force: Vector3 = (target - _scale_cur) * stiffness - _scale_vel * damping
	_scale_vel += force * dt
	_scale_cur += _scale_vel * dt
	_scale_cur.x = clampf(_scale_cur.x, 0.55, 1.65)
	_scale_cur.y = clampf(_scale_cur.y, 0.45, 1.65)
	_scale_cur.z = clampf(_scale_cur.z, 0.60, 1.65)

	mesh_pivot.scale = _scale_cur

	# Lean fluidly into steering turns and pitch slightly with vertical velocity
	var target_roll: float = -steer * 0.34
	_roll_angle = lerpf(_roll_angle, target_roll, minf(1.0, dt * 10.0))
	var target_pitch: float = clampf(vel_y * 0.018, -0.45, 0.35) if not grounded else 0.0
	mesh_pivot.rotation = Vector3(target_pitch, -steer * 0.18, _roll_angle)

	# Shader wobble & boost glow
	_boost_glow = maxf(0.0, _boost_glow - dt * 1.9)
	var wobble: float = 0.016 + (0.025 if in_water else 0.0) + _scale_vel.length() * 0.006
	droplet_mat.set_shader_parameter("wobble_amp", clampf(wobble, 0.012, 0.075))
	droplet_mat.set_shader_parameter("boost_glow", _boost_glow)

	# Wake spray activity
	wake_particles.emitting = grounded or in_water or speed > 28.0
	wake_particles.amount_ratio = 1.0 if in_water else (0.75 if grounded else 0.35)

	# Keep ground contact shadow locked to terrain surface below droplet
	var height_above: float = maxf(0.0, global_position.y - ground_y)
	shadow_mesh.global_position = Vector3(global_position.x, ground_y + 0.08, global_position.z)
	var sh_scale: float = clampf(1.0 - height_above * 0.032, 0.35, 1.15)
	shadow_mesh.scale = Vector3(sh_scale, 1.0, sh_scale)
	shadow_mesh.visible = height_above < 26.0
