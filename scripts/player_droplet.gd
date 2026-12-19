class_name PlayerDroplet
extends Node3D

signal fish_leaped
signal fish_reentered

var center_pivot: Node3D
var shell_pivot: Node3D
var droplet_mesh: MeshInstance3D
var droplet_mat: ShaderMaterial
var shadow_mesh: MeshInstance3D

# Cute animated 3D goldfish inside the clear droplet!
var fish_root: Node3D
var fish_body_pivot: Node3D
var fish_tail_pivot: Node3D
var fin_left: MeshInstance3D
var fin_right: MeshInstance3D

var wake_particles: CPUParticles3D
var burst_particles: CPUParticles3D
var tree_splash_particles: CPUParticles3D
var fish_splash_particles: CPUParticles3D
var landing_splash_particles: CPUParticles3D
var side_spray_l: CPUParticles3D
var side_spray_r: CPUParticles3D
var dissolve_particles: CPUParticles3D
var wake_fin_l: MeshInstance3D
var wake_fin_r: MeshInstance3D
var _skim_wake_cur: float = 0.0

var _scale_cur: Vector3 = Vector3.ONE
var _scale_vel: Vector3 = Vector3.ZERO
var _boost_glow: float = 0.0
var _wobble_pulse: float = 0.0
var _ground_flat_cur: float = 0.0
var _slosh_cur: float = 0.0
var _tail_dir_cur: Vector3 = Vector3(0.0, 0.25, 0.96).normalized()
var _swim_time: float = 0.0
var _air_osc_time: float = 0.0

# High-air goldfish leap state (ONLY on genuine big air: air_time >= 0.45s AND height_above >= 8.5m!)
var _hop_active: bool = false
var _hop_t: float = 0.0
var _hop_cooldown: float = 0.0
var _leaped_this_jump: bool = false
const HOP_DURATION: float = 0.62
var _preview_hop_t: float = -1.0

func _ready() -> void:
	center_pivot = Node3D.new()
	center_pivot.position = Vector3(0.0, 1.05, 0.0)
	add_child(center_pivot)

	# 1. Build opaque animated 3D goldfish FIRST (render_priority 0)
	_build_goldfish()

	# 2. Build transparent wobbly velocity-aligned teardrop shell (render_priority 1)
	shell_pivot = Node3D.new()
	center_pivot.add_child(shell_pivot)

	droplet_mesh = MeshInstance3D.new()
	droplet_mesh.mesh = _build_centered_teardrop_mesh(36, 28)
	droplet_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	droplet_mat = ShaderMaterial.new()
	droplet_mat.shader = load("res://shaders/water_droplet.gdshader")
	droplet_mat.render_priority = 1
	droplet_mesh.material_override = droplet_mat
	shell_pivot.add_child(droplet_mesh)

	# 3. Soft radial contact shadow on ground below droplet
	shadow_mesh = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2.6, 2.6)
	quad.orientation = PlaneMesh.FACE_Y
	shadow_mesh.mesh = quad
	shadow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sh_mat := ShaderMaterial.new()
	sh_mat.shader = load("res://shaders/contact_shadow.gdshader")
	shadow_mesh.material_override = sh_mat
	add_child(shadow_mesh)

	_build_skim_wakes()
	_build_particles()

func _build_wake_fin_mesh(side: float) -> ArrayMesh:
	# Sleek curved translucent aqua-white hydroplane wake crest curving outward & back!
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var segs: int = 8
	for i in range(segs + 1):
		var t: float = float(i) / float(segs)
		var z_p: float = lerpf(-0.35, 2.35, t)
		var x_base: float = side * (0.42 + t * 0.95)
		var arch_h: float = sin(t * PI) * 0.92 * (1.0 - t * 0.25)
		var curl_x: float = side * (0.28 + sin(t * PI) * 0.42)
		verts.append(Vector3(x_base, 0.02, z_p))
		verts.append(Vector3(x_base + curl_x, 0.05 + arch_h, z_p + 0.14))
		norms.append(Vector3(side * 0.5, 0.85, 0.1).normalized())
		norms.append(Vector3(side * 0.7, 0.68, 0.15).normalized())
		uvs.append(Vector2(t, 0.0))
		uvs.append(Vector2(t, 1.0))
	for i in range(segs):
		var a: int = i * 2
		var b: int = a + 1
		var c: int = a + 2
		var d: int = a + 3
		indices.append_array([a, b, c, b, d, c])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m

func _build_skim_wakes() -> void:
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.84, 0.98, 1.0, 0.78)
	wmat.emission_enabled = true
	wmat.emission = Color(0.55, 0.95, 1.0)
	wmat.emission_energy_multiplier = 0.42
	wmat.roughness = 0.12
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wmat.cull_mode = BaseMaterial3D.CULL_DISABLED

	wake_fin_l = MeshInstance3D.new()
	wake_fin_l.mesh = _build_wake_fin_mesh(-1.0)
	wake_fin_l.material_override = wmat
	wake_fin_l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wake_fin_l.visible = false
	add_child(wake_fin_l)

	wake_fin_r = MeshInstance3D.new()
	wake_fin_r.mesh = _build_wake_fin_mesh(1.0)
	wake_fin_r.material_override = wmat
	wake_fin_r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wake_fin_r.visible = false
	add_child(wake_fin_r)

func _build_goldfish() -> void:
	# Vivid, cute stylized 3D tangerine-orange goldfish swimming inside the clear droplet (opaque, render_priority = 0)
	fish_root = Node3D.new()
	fish_root.position = Vector3.ZERO
	center_pivot.add_child(fish_root)
	fish_body_pivot = Node3D.new()
	fish_root.add_child(fish_body_pivot)

	# Rich tangerine-orange body (vivid even under bright sun + bloom + aqua glass!)
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(1.0, 0.34, 0.02)
	body_mat.roughness = 0.24
	body_mat.metallic = 0.04
	body_mat.emission_enabled = true
	body_mat.emission = Color(1.0, 0.36, 0.02)
	body_mat.emission_energy_multiplier = 0.32

	# Warm cream-gold belly
	var belly_mat := StandardMaterial3D.new()
	belly_mat.albedo_color = Color(1.0, 0.86, 0.56)
	belly_mat.roughness = 0.30
	belly_mat.emission_enabled = true
	belly_mat.emission = Color(1.0, 0.78, 0.42)
	belly_mat.emission_energy_multiplier = 0.14

	# Bright golden-amber flowing fins
	var fin_mat := StandardMaterial3D.new()
	fin_mat.albedo_color = Color(1.0, 0.54, 0.06)
	fin_mat.roughness = 0.22
	fin_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	fin_mat.emission_enabled = true
	fin_mat.emission = Color(1.0, 0.56, 0.08)
	fin_mat.emission_energy_multiplier = 0.26

	var eye_white_mat := StandardMaterial3D.new()
	eye_white_mat.albedo_color = Color(1.0, 1.0, 1.0)
	eye_white_mat.roughness = 0.08
	eye_white_mat.emission_enabled = true
	eye_white_mat.emission = Color(0.96, 0.99, 1.0)
	eye_white_mat.emission_energy_multiplier = 0.14

	var eye_black_mat := StandardMaterial3D.new()
	eye_black_mat.albedo_color = Color(0.03, 0.04, 0.06)
	eye_black_mat.roughness = 0.05

	# Sleek plump goldfish torso (facing -Z, slightly tapered toward +Z tail)
	var body_sphere := SphereMesh.new()
	body_sphere.radius = 0.33
	body_sphere.height = 0.66
	body_sphere.radial_segments = 24
	body_sphere.rings = 14

	var body := MeshInstance3D.new()
	body.mesh = body_sphere
	body.material_override = body_mat
	body.scale = Vector3(0.74, 0.92, 1.40)
	body.position = Vector3(0.0, 0.02, -0.05)
	fish_body_pivot.add_child(body)

	var belly := MeshInstance3D.new()
	belly.mesh = body_sphere
	belly.material_override = belly_mat
	belly.scale = Vector3(0.58, 0.52, 1.06)
	belly.position = Vector3(0.0, -0.12, -0.07)
	fish_body_pivot.add_child(belly)

	# Cute rounded snout/mouth
	var snout_mesh := SphereMesh.new()
	snout_mesh.radius = 0.115
	snout_mesh.height = 0.23
	var snout := MeshInstance3D.new()
	snout.mesh = snout_mesh
	snout.material_override = body_mat
	snout.scale = Vector3(0.90, 0.78, 0.95)
	snout.position = Vector3(0.0, -0.02, -0.45)
	fish_body_pivot.add_child(snout)

	# Expressive cartoon eyes with glossy jet-black pupils + crisp white catchlight
	var ew_mesh := SphereMesh.new()
	ew_mesh.radius = 0.092
	ew_mesh.height = 0.184
	var ep_mesh := SphereMesh.new()
	ep_mesh.radius = 0.060
	ep_mesh.height = 0.120
	var eg_mesh := SphereMesh.new()
	eg_mesh.radius = 0.024
	eg_mesh.height = 0.048

	for side in [-1.0, 1.0]:
		var ew := MeshInstance3D.new()
		ew.mesh = ew_mesh
		ew.material_override = eye_white_mat
		ew.position = Vector3(side * 0.195, 0.085, -0.30)
		fish_body_pivot.add_child(ew)

		var ep := MeshInstance3D.new()
		ep.mesh = ep_mesh
		ep.material_override = eye_black_mat
		ep.position = Vector3(side * 0.242, 0.090, -0.335)
		fish_body_pivot.add_child(ep)

		var eg := MeshInstance3D.new()
		eg.mesh = eg_mesh
		eg.material_override = eye_white_mat
		eg.position = Vector3(side * 0.270, 0.118, -0.355)
		fish_body_pivot.add_child(eg)

	# Smooth curved ovoid fins (no chunky triangular prisms!)
	var fin_oval := SphereMesh.new()
	fin_oval.radius = 0.21
	fin_oval.height = 0.42
	fin_oval.radial_segments = 18
	fin_oval.rings = 10

	var dorsal := MeshInstance3D.new()
	dorsal.mesh = fin_oval
	dorsal.material_override = fin_mat
	dorsal.scale = Vector3(0.14, 0.72, 1.18)
	dorsal.position = Vector3(0.0, 0.30, 0.04)
	dorsal.rotation_degrees = Vector3(-22.0, 0.0, 0.0)
	fish_body_pivot.add_child(dorsal)

	fin_left = MeshInstance3D.new()
	fin_left.mesh = fin_oval
	fin_left.material_override = fin_mat
	fin_left.scale = Vector3(0.13, 0.46, 0.88)
	fin_left.position = Vector3(-0.23, -0.07, -0.10)
	fin_left.rotation_degrees = Vector3(12.0, -34.0, 26.0)
	fish_body_pivot.add_child(fin_left)

	fin_right = MeshInstance3D.new()
	fin_right.mesh = fin_oval
	fin_right.material_override = fin_mat
	fin_right.scale = Vector3(0.13, 0.46, 0.88)
	fin_right.position = Vector3(0.23, -0.07, -0.10)
	fin_right.rotation_degrees = Vector3(12.0, 34.0, -26.0)
	fish_body_pivot.add_child(fin_right)

	# Flowing forked tail fin pivot at rear of body (+Z)
	fish_tail_pivot = Node3D.new()
	fish_tail_pivot.position = Vector3(0.0, 0.0, 0.34)
	fish_body_pivot.add_child(fish_tail_pivot)

	var tail_top := MeshInstance3D.new()
	tail_top.mesh = fin_oval
	tail_top.material_override = fin_mat
	tail_top.scale = Vector3(0.13, 0.62, 1.34)
	tail_top.position = Vector3(0.0, 0.145, 0.22)
	tail_top.rotation_degrees = Vector3(32.0, 0.0, 0.0)
	fish_tail_pivot.add_child(tail_top)

	var tail_bot := MeshInstance3D.new()
	tail_bot.mesh = fin_oval
	tail_bot.material_override = fin_mat
	tail_bot.scale = Vector3(0.13, 0.56, 1.24)
	tail_bot.position = Vector3(0.0, -0.135, 0.21)
	tail_bot.rotation_degrees = Vector3(-30.0, 0.0, 0.0)
	fish_tail_pivot.add_child(tail_bot)

func _teardrop_radius(t: float) -> float:
	# Rounded-nose water teardrop profile (hemispherical front, tapered tail).
	# Real water-drop profile: smooth hemispherical leading nose (t -> 0),
	# widest near the front third, then ONLY the trailing tail (t -> 1) tapers
	# smoothly into a softly rounded point.
	var tc: float = clampf(t, 0.0, 1.0)
	var radius: float = 0.96
	var t_eq: float = 0.30
	if tc <= t_eq:
		var s: float = tc / t_eq
		return radius * sqrt(maxf(0.0, s * (2.0 - s)))
	var u: float = (tc - t_eq) / (1.0 - t_eq)
	var body: float = pow(1.0 - u, 1.25)
	var tip: float = sqrt(maxf(0.0, 1.0 - u * u))
	return radius * body * (0.55 + 0.45 * tip)

func _build_centered_teardrop_mesh(radial_segs: int, rings: int) -> ArrayMesh:
	# Bulb centered around (0, 0, 0) where the goldfish swims, graceful tapered teardrop tail extending to local +Y!
	var height: float = 3.25
	var y_offset: float = -0.92
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	var cols: int = radial_segs + 1
	var rows: int = rings + 1
	verts.resize(rows * cols)
	norms.resize(rows * cols)
	uvs.resize(rows * cols)

	for ir in range(rows):
		var t: float = float(ir) / float(rings)
		var y: float = t * height + y_offset
		var r: float = _teardrop_radius(t)
		var eps: float = 0.002
		var r_prev: float = _teardrop_radius(maxf(0.0, t - eps))
		var r_next: float = _teardrop_radius(minf(1.0, t + eps))
		var dr_dy: float = (r_next - r_prev) / maxf(0.0001, (minf(1.0, t + eps) - maxf(0.0, t - eps)) * height)

		for ic in range(cols):
			var u: float = float(ic) / float(radial_segs)
			var ang: float = u * TAU
			var ca: float = cos(ang)
			var sa: float = sin(ang)
			var vi: int = ir * cols + ic
			verts[vi] = Vector3(ca * r, y, sa * r)

			var n: Vector3
			if ir == 0:
				n = Vector3(0.0, -1.0, 0.0)
			elif ir == rings:
				n = Vector3(0.0, 1.0, 0.0)
			else:
				n = Vector3(ca, -dr_dy, sa).normalized()
			norms[vi] = n
			uvs[vi] = Vector2(u, t)

	indices.resize(rings * radial_segs * 6)
	var ii: int = 0
	for ir in range(rings):
		for ic in range(radial_segs):
			var a: int = ir * cols + ic
			var b: int = a + 1
			var c: int = a + cols
			var d: int = c + 1
			indices[ii] = a
			indices[ii + 1] = b
			indices[ii + 2] = c
			indices[ii + 3] = b
			indices[ii + 4] = d
			indices[ii + 5] = c
			ii += 6

	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh

func _build_particles() -> void:
	# v0.5.0: All CPUParticles3D (rock-solid on GLES3/Adreno) with dedicated crisp splash bursts!
	var bead_mesh := SphereMesh.new()
	bead_mesh.radius = 0.08
	bead_mesh.height = 0.16
	bead_mesh.radial_segments = 8
	bead_mesh.rings = 6
	var bead_mat := ShaderMaterial.new()
	bead_mat.shader = load("res://shaders/soap_bubble.gdshader")
	bead_mat.set_shader_parameter("tint_shift", 1.2)
	bead_mesh.material = bead_mat

	wake_particles = CPUParticles3D.new()
	wake_particles.amount = 28
	wake_particles.lifetime = 0.42
	wake_particles.local_coords = false
	wake_particles.position = Vector3(0.0, 0.55, 0.95)
	wake_particles.mesh = bead_mesh
	wake_particles.direction = Vector3(0.0, 0.65, 1.0)
	wake_particles.spread = 30.0
	wake_particles.initial_velocity_min = 2.6
	wake_particles.initial_velocity_max = 6.0
	wake_particles.gravity = Vector3(0.0, -9.0, 0.0)
	wake_particles.scale_amount_min = 0.5
	wake_particles.scale_amount_max = 1.15
	wake_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wake_particles)

	burst_particles = CPUParticles3D.new()
	burst_particles.amount = 22
	burst_particles.lifetime = 0.48
	burst_particles.one_shot = true
	burst_particles.explosiveness = 0.92
	burst_particles.local_coords = false
	burst_particles.emitting = false
	burst_particles.position = Vector3(0.0, 0.95, 0.0)
	burst_particles.mesh = bead_mesh
	burst_particles.direction = Vector3(0.0, 1.0, 0.2)
	burst_particles.spread = 76.0
	burst_particles.initial_velocity_min = 5.0
	burst_particles.initial_velocity_max = 12.0
	burst_particles.gravity = Vector3(0.0, -16.0, 0.0)
	burst_particles.scale_amount_min = 0.65
	burst_particles.scale_amount_max = 1.45
	burst_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(burst_particles)

	# Crisp glossy aqua-white water droplets for tree hits, goldfish leap splashes, and heavy landings
	var splash_mesh := SphereMesh.new()
	splash_mesh.radius = 0.13
	splash_mesh.height = 0.26
	splash_mesh.radial_segments = 8
	splash_mesh.rings = 6
	var splash_mat := StandardMaterial3D.new()
	splash_mat.albedo_color = Color(0.55, 0.94, 1.0, 0.90)
	splash_mat.emission_enabled = true
	splash_mat.emission = Color(0.32, 0.88, 1.0)
	splash_mat.emission_energy_multiplier = 0.55
	splash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	splash_mat.roughness = 0.04
	splash_mesh.material = splash_mat

	# 1. Tree trunk collision splash burst
	tree_splash_particles = CPUParticles3D.new()
	tree_splash_particles.amount = 20
	tree_splash_particles.lifetime = 0.68
	tree_splash_particles.one_shot = true
	tree_splash_particles.explosiveness = 0.96
	tree_splash_particles.local_coords = false
	tree_splash_particles.emitting = false
	tree_splash_particles.position = Vector3(0.0, 1.05, 0.0)
	tree_splash_particles.mesh = splash_mesh
	tree_splash_particles.direction = Vector3(0.0, 0.85, 0.35)
	tree_splash_particles.spread = 115.0
	tree_splash_particles.initial_velocity_min = 7.5
	tree_splash_particles.initial_velocity_max = 17.0
	tree_splash_particles.gravity = Vector3(0.0, -22.0, 0.0)
	tree_splash_particles.scale_amount_min = 0.6
	tree_splash_particles.scale_amount_max = 1.65
	tree_splash_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tree_splash_particles)

	# 2. Goldfish exit & re-entry radial crown splash burst (top of droplet!)
	fish_splash_particles = CPUParticles3D.new()
	fish_splash_particles.amount = 18
	fish_splash_particles.lifetime = 0.58
	fish_splash_particles.one_shot = true
	fish_splash_particles.explosiveness = 0.95
	fish_splash_particles.local_coords = true
	fish_splash_particles.emitting = false
	fish_splash_particles.position = Vector3(0.0, 1.65, 0.0)
	fish_splash_particles.mesh = splash_mesh
	fish_splash_particles.direction = Vector3(0.0, 1.0, 0.0)
	fish_splash_particles.spread = 68.0
	fish_splash_particles.initial_velocity_min = 3.2
	fish_splash_particles.initial_velocity_max = 7.2
	fish_splash_particles.gravity = Vector3(0.0, -18.0, 0.0)
	fish_splash_particles.scale_amount_min = 0.55
	fish_splash_particles.scale_amount_max = 1.35
	fish_splash_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fish_splash_particles)

	# 3. Heavy landing outward ground spray splash burst
	landing_splash_particles = CPUParticles3D.new()
	landing_splash_particles.amount = 22
	landing_splash_particles.lifetime = 0.55
	landing_splash_particles.one_shot = true
	landing_splash_particles.explosiveness = 0.96
	landing_splash_particles.local_coords = false
	landing_splash_particles.emitting = false
	landing_splash_particles.position = Vector3(0.0, 0.28, 0.0)
	landing_splash_particles.mesh = splash_mesh
	landing_splash_particles.direction = Vector3(0.0, 0.45, 0.25)
	landing_splash_particles.spread = 135.0
	landing_splash_particles.initial_velocity_min = 5.5
	landing_splash_particles.initial_velocity_max = 12.5
	landing_splash_particles.gravity = Vector3(0.0, -21.0, 0.0)
	landing_splash_particles.scale_amount_min = 0.50
	landing_splash_particles.scale_amount_max = 1.25
	landing_splash_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(landing_splash_particles)

func trigger_squash(strength: float = 1.0) -> void:
	# Juicy underdamped liquid compression on landing / bounce!
	var s: float = clampf(strength, 0.35, 1.45)
	_scale_cur = Vector3(1.0 + 0.34 * s, maxf(0.56, 1.0 - 0.38 * s), 1.0 + 0.30 * s)
	_scale_vel = Vector3(-2.4 * s, 5.2 * s, -2.0 * s)
	_boost_glow = minf(1.2, _boost_glow + 0.65 * s)
	_wobble_pulse = minf(0.11, _wobble_pulse + 0.065 * s)
	if s >= 0.72:
		landing_splash_particles.restart()
		landing_splash_particles.emitting = true
	else:
		burst_particles.restart()
		burst_particles.emitting = true

func trigger_boost_flash() -> void:
	_boost_glow = 1.15
	_scale_cur = Vector3(0.84, 1.28, 0.84)
	_scale_vel = Vector3(1.4, -2.2, 1.4)
	_wobble_pulse = 0.085
	burst_particles.restart()
	burst_particles.emitting = true

func trigger_tree_splash() -> void:
	_scale_cur = Vector3(1.42, 0.58, 1.38)
	_scale_vel = Vector3(-2.8, 5.4, -2.4)
	_wobble_pulse = 0.13
	tree_splash_particles.restart()
	tree_splash_particles.emitting = true

func trigger_fish_splash() -> void:
	fish_splash_particles.restart()
	fish_splash_particles.emitting = true

func set_preview_fish_hop(t_frac: float) -> void:
	_preview_hop_t = t_frac

func _align_y_to(dir: Vector3) -> Basis:
	if not dir.is_finite() or dir.length_squared() < 0.000001:
		dir = Vector3(0.0, 0.25, 0.96)
	var up_v: Vector3 = dir.normalized()
	var ref: Vector3 = Vector3.UP if absf(up_v.y) < 0.96 else Vector3.BACK
	var right_v: Vector3 = ref.cross(up_v).normalized()
	var fwd_v: Vector3 = up_v.cross(right_v).normalized()
	return Basis(right_v, up_v, fwd_v).orthonormalized()

func update_visual(dt: float, vel: Vector3, steer: float, grounded: bool, slamming: bool, in_water: bool, ground_y: float, invuln_blink: bool = false, air_time: float = 0.0, fast_skimming: bool = false, dissolve_pct: float = 0.0) -> void:
	var speed: float = maxf(8.0, Vector2(vel.x, vel.z).length())
	var height_above: float = maxf(0.0, global_position.y - ground_y)

	# 1. Velocity-aligned teardrop tail + turn banking lean
	var eff_vel: Vector3 = vel
	if eff_vel.length_squared() < 1.0:
		eff_vel = Vector3(0.0, 0.0, -18.0)
	var target_tail: Vector3 = (-eff_vel).normalized()
	if grounded:
		target_tail = (target_tail + Vector3(0.0, 0.22, 0.0)).normalized()
	var lerped_tail: Vector3 = _tail_dir_cur.lerp(target_tail, minf(1.0, dt * 16.0))
	if not lerped_tail.is_finite() or lerped_tail.length_squared() < 0.000001:
		lerped_tail = target_tail
	_tail_dir_cur = lerped_tail.normalized()

	var aligned: Basis = _align_y_to(_tail_dir_cur)
	# Visible liquid turn bank when steering left/right
	var bank_basis := Basis(Vector3.FORWARD, -steer * 0.26)
	shell_pivot.basis = (aligned * bank_basis).orthonormalized()

	# 2. Truly fluid, bouncy underdamped harmonic spring squash & stretch!
	var speed_frac: float = clampf((speed - 14.0) / 42.0, 0.0, 1.0)
	var target := Vector3.ONE
	if slamming and not grounded:
		# Sleek elongated diving teardrop during DROP!
		target = Vector3(0.74, 1.44, 0.74)
	elif not grounded:
		# Airborne suspended-water globule oscillation (alive, never a rigid marble!)
		_air_osc_time += dt * 7.2
		var osc: float = sin(_air_osc_time) * 0.09
		target = Vector3(0.90 + osc, 1.18 + speed_frac * 0.16 - osc * 1.3, 0.90 + osc)
	else:
		# Grounded gliding: subtle belly compression + speed elongation along travel axis
		target = Vector3(1.10 + speed_frac * 0.08, 1.06 + speed_frac * 0.22, 0.92)

	# Underdamped harmonic spring (k=190, c=6.8) -> juicy visible liquid jiggle on every impact!
	var force: Vector3 = (target - _scale_cur) * 190.0 - _scale_vel * 6.8
	_scale_vel += force * dt
	_scale_cur += _scale_vel * dt
	_scale_cur.x = clampf(_scale_cur.x, 0.62, 1.50)
	_scale_cur.y = clampf(_scale_cur.y, 0.54, 1.62)
	_scale_cur.z = clampf(_scale_cur.z, 0.62, 1.50)
	# Apply visible droplet dissolve shrink/flatten when Gary is too slow in a river!
	var d_cl: float = clampf(dissolve_pct, 0.0, 1.0)
	var d_xz: float = lerpf(1.0, 0.36, d_cl)
	var d_y: float = lerpf(1.0, 0.30, d_cl)
	shell_pivot.scale = Vector3(_scale_cur.x * d_xz, _scale_cur.y * d_y, _scale_cur.z * d_xz)
	center_pivot.position.y = lerpf(1.05, 0.48, d_cl)
	center_pivot.visible = (not invuln_blink) or ((int(Time.get_ticks_msec() / 70) % 2) == 0)

	# Twin V-shaped side wake waves & outward side spray when fast-skimming a river!
	_skim_wake_cur = lerpf(_skim_wake_cur, 1.0 if fast_skimming else 0.0, minf(1.0, dt * 14.0))
	var wake_vis: bool = _skim_wake_cur > 0.04
	if wake_fin_l and wake_fin_r:
		wake_fin_l.visible = wake_vis
		wake_fin_r.visible = wake_vis
		if wake_vis:
			var pulse: float = 0.92 + 0.14 * sin(float(Time.get_ticks_msec()) * 0.025)
			var ws := Vector3(_skim_wake_cur * 1.15, _skim_wake_cur * pulse * 1.15, _skim_wake_cur * 1.25)
			wake_fin_l.scale = ws
			wake_fin_r.scale = ws
	if side_spray_l and side_spray_r:
		side_spray_l.emitting = fast_skimming
		side_spray_r.emitting = fast_skimming
	if dissolve_particles:
		dissolve_particles.emitting = d_cl > 0.04

	# 3. Juicy multi-frequency 3D liquid surface ripples + grounded belly flatten + turn slosh
	_boost_glow = maxf(0.0, _boost_glow - dt * 1.9)
	_wobble_pulse = maxf(0.0, _wobble_pulse - dt * 0.18)
	_ground_flat_cur = lerpf(_ground_flat_cur, 1.0 if grounded else 0.0, minf(1.0, dt * 12.0))
	_slosh_cur = lerpf(_slosh_cur, steer, minf(1.0, dt * 10.0))

	var wobble: float = 0.056 + speed_frac * 0.022 + (0.028 if in_water else 0.0) + (0.032 if slamming else 0.0) + absf(steer) * 0.024 + d_cl * 0.055 + _wobble_pulse
	droplet_mat.set_shader_parameter("wobble_amp", clampf(wobble, 0.050, 0.145))
	droplet_mat.set_shader_parameter("ground_flat", _ground_flat_cur)
	droplet_mat.set_shader_parameter("slosh_x", _slosh_cur)

	# 4. Crisp physics-driven goldfish swimming + GENUINE BIG-AIR LEAP ONLY (with exit & re-entry splash bursts!)
	_swim_time += dt * (7.5 + speed_frac * 9.5)
	if _hop_cooldown > 0.0:
		_hop_cooldown = maxf(0.0, _hop_cooldown - dt)
	if grounded:
		_leaped_this_jump = false

	if _preview_hop_t >= 0.0:
		_hop_active = true
		_hop_t = _preview_hop_t
	elif not _hop_active and not grounded and not slamming and not _leaped_this_jump and air_time >= 0.45 and height_above >= 8.5 and _hop_cooldown <= 0.0:
		_hop_active = true
		_leaped_this_jump = true
		_hop_t = 0.0
		_hop_cooldown = 2.4
		# Exit impulse + radial crown splash burst!
		_scale_vel += Vector3(-1.4, 2.6, -1.4)
		_wobble_pulse = 0.09
		fish_splash_particles.restart()
		fish_splash_particles.emitting = true
		fish_leaped.emit()

	var fish_y: float = sin(_swim_time * 0.65) * 0.045
	var fish_pitch: float = clampf(vel.y * 0.020, -0.35, 0.35) if not grounded else 0.0
	var tail_freq: float = 1.0
	if _hop_active:
		if _preview_hop_t < 0.0:
			_hop_t += dt / HOP_DURATION
		if _hop_t >= 1.0:
			_hop_active = false
			_hop_t = 0.0
			# Re-entry splash burst + juicy liquid jiggle impulse!
			_scale_cur = Vector3(1.26, 0.76, 1.24)
			_scale_vel = Vector3(-2.0, 4.2, -1.8)
			_wobble_pulse = 0.11
			fish_splash_particles.restart()
			fish_splash_particles.emitting = true
			fish_reentered.emit()
		else:
			# Energetic dolphin-style leap (~2.0m above droplet!) with snappy launch & nose-first dive back in!
			var arc: float = sin(_hop_t * PI)
			fish_y = 2.05 * pow(arc, 0.85)
			fish_pitch = cos(_hop_t * PI) * 1.15
			tail_freq = 2.1

	fish_root.position = Vector3(0.0, fish_y, 0.0)
	fish_root.rotation = Vector3(fish_pitch, -steer * 0.30, -steer * 0.36)
	var wag: float = sin(_swim_time * tail_freq)
	fish_body_pivot.rotation.y = wag * 0.16
	fish_tail_pivot.rotation.y = -wag * 0.56
	fin_left.rotation.z = deg_to_rad(-24.0 + wag * 18.0)
	fin_right.rotation.z = deg_to_rad(24.0 - wag * 18.0)
