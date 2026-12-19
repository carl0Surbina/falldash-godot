class_name PlayerDroplet
extends Node3D

signal fish_leaped
signal fish_reentered

const FISH_CATALOG: Array[Dictionary] = [
	{"id": "gary", "name": "Gary", "sub": "Classic Goldfish", "col": Color(1.0, 0.42, 0.04)},
	{"id": "calico", "name": "Calico", "sub": "Spotted Fancy", "col": Color(0.96, 0.94, 0.90)},
	{"id": "lemon", "name": "Lemon", "sub": "Sunny Yellow", "col": Color(1.0, 0.88, 0.14)},
	{"id": "redcap", "name": "Red-Cap", "sub": "Pearl Oranda", "col": Color(0.95, 0.14, 0.18)},
	{"id": "black_moor", "name": "Black Moor", "sub": "Telescope Eye", "col": Color(0.14, 0.12, 0.16)},
	{"id": "puffy_eye", "name": "Bubble-Eye", "sub": "Puffy Cheeks", "col": Color(1.0, 0.62, 0.24)},
	{"id": "cherry_shrimp", "name": "Cherry", "sub": "Coral Shrimp", "col": Color(0.98, 0.24, 0.22)},
	{"id": "betta", "name": "Betta", "sub": "Royal Veil", "col": Color(0.62, 0.18, 0.86)},
	{"id": "clownfish", "name": "Clownfish", "sub": "Reef Striper", "col": Color(1.0, 0.46, 0.08)},
	{"id": "blue_tang", "name": "Blue Tang", "sub": "Ocean Dory", "col": Color(0.12, 0.44, 0.96)},
]

var current_fish_id: String = "gary"
var _crashed: bool = false
var _flop_t: float = 0.0
var _pop_ring_t: float = 1.0
var _pop_origin: Vector3 = Vector3.ZERO
var _eject_pos: Vector3 = Vector3.ZERO
var _eject_vel: Vector3 = Vector3.ZERO
var _eject_rot: Vector3 = Vector3.ZERO
var _eject_rot_vel: Vector3 = Vector3.ZERO
var _eject_bounced: bool = false
var _dive_aura_cur: float = 0.0

var dive_aura_mesh: MeshInstance3D
var dive_aura_mat: ShaderMaterial
var dive_stream_particles: CPUParticles3D
var pop_ring_mesh: MeshInstance3D
var pop_ring_mesh_b: MeshInstance3D
var pop_ring_mat: ShaderMaterial
var pop_droplets_particles: CPUParticles3D

var center_pivot: Node3D
var shell_pivot: Node3D
var droplet_mesh: MeshInstance3D
var droplet_mat: ShaderMaterial
var shadow_mesh: MeshInstance3D
var shadow_mat: ShaderMaterial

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
var desert_sand_spray: CPUParticles3D
var _sand_trail_mi: MeshInstance3D
var _sand_trail_mesh: ImmediateMesh
var _sand_trail_pts: Array[Dictionary] = []
var _sand_trail_was_down: bool = false
var _skim_wake_cur: float = 0.0
var _flip_kind: int = 0

var _scale_cur: Vector3 = Vector3.ONE
var _scale_vel: Vector3 = Vector3.ZERO
var _boost_glow: float = 0.0
var _wobble_pulse: float = 0.0
var _ground_flat_cur: float = 0.0
var _slosh_cur: float = 0.0
var _slosh_vel: float = 0.0
var _fish_lag_x: float = 0.0
var _fish_lag_vx: float = 0.0
var _fish_lag_y: float = 0.0
var _fish_lag_vy: float = 0.0
var _prev_vel: Vector3 = Vector3.ZERO
var _prev_steer: float = 0.0
var _tail_dir_cur: Vector3 = Vector3(0.0, 0.25, 0.96).normalized()
var _swim_time: float = 0.0
var _air_osc_time: float = 0.0

# High-air goldfish leap state (ONLY on truly huge air: air_time >= 0.75s AND height_above >= 11.0m!)
var _hop_active: bool = false
var _hop_t: float = 0.0
var _hop_cooldown: float = 0.0
var _leaped_this_jump: bool = false
const HOP_DURATION: float = 0.86
var _preview_hop_t: float = -1.0

func _ready() -> void:
	center_pivot = Node3D.new()
	center_pivot.position = Vector3(0.0, 1.05, 0.0)
	add_child(center_pivot)

	# 1. Build opaque animated 3D goldfish FIRST (render_priority 0)
	_build_goldfish()

	# 2. Build transparent wobbly round crystal water bubble shell (ZERO pointy tip, render_priority 1)
	shell_pivot = Node3D.new()
	center_pivot.add_child(shell_pivot)

	droplet_mesh = MeshInstance3D.new()
	var bubble_sp := SphereMesh.new()
	bubble_sp.radius = 0.98
	bubble_sp.height = 1.96
	bubble_sp.radial_segments = 36
	bubble_sp.rings = 24
	droplet_mesh.mesh = bubble_sp
	droplet_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	droplet_mat = ShaderMaterial.new()
	droplet_mat.shader = load("res://shaders/water_droplet.gdshader")
	droplet_mat.render_priority = 1
	droplet_mesh.material_override = droplet_mat
	shell_pivot.add_child(droplet_mesh)

	# 3. Ground-projected landing indicator pinned directly to terrain/water surface (top_level = true so it NEVER floats!)
	shadow_mesh = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2.75, 2.75)
	quad.orientation = PlaneMesh.FACE_Y
	shadow_mesh.mesh = quad
	shadow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow_mesh.top_level = true
	shadow_mat = ShaderMaterial.new()
	shadow_mat.shader = load("res://shaders/contact_shadow.gdshader")
	shadow_mesh.material_override = shadow_mat
	add_child(shadow_mesh)

	# 4. Sleek translucent glowing water/air cone aura for aggressive Haste-style dives!
	dive_aura_mesh = MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.14
	cone.bottom_radius = 1.62
	cone.height = 3.85
	cone.radial_segments = 32
	cone.rings = 8
	cone.cap_top = false
	cone.cap_bottom = false
	dive_aura_mesh.mesh = cone
	dive_aura_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dive_aura_mat = ShaderMaterial.new()
	dive_aura_mat.shader = load("res://shaders/dive_aura.gdshader")
	dive_aura_mat.render_priority = 2
	dive_aura_mesh.material_override = dive_aura_mat
	dive_aura_mesh.visible = false
	center_pivot.add_child(dive_aura_mesh)

	# 5. Crisp expanding iridescent soap-bubble POP shockwave rings (replaces water splatter!)
	pop_ring_mat = ShaderMaterial.new()
	pop_ring_mat.shader = load("res://shaders/bubble_pop_ring.gdshader")
	pop_ring_mat.render_priority = 3
	var pquad := QuadMesh.new()
	pquad.size = Vector2(6.4, 6.4)

	pop_ring_mesh = MeshInstance3D.new()
	pop_ring_mesh.mesh = pquad
	pop_ring_mesh.material_override = pop_ring_mat
	pop_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pop_ring_mesh.top_level = true
	pop_ring_mesh.visible = false
	add_child(pop_ring_mesh)

	pop_ring_mesh_b = MeshInstance3D.new()
	pop_ring_mesh_b.mesh = pquad
	pop_ring_mesh_b.material_override = pop_ring_mat
	pop_ring_mesh_b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pop_ring_mesh_b.top_level = true
	pop_ring_mesh_b.visible = false
	add_child(pop_ring_mesh_b)

	_build_particles()

func _make_fish_mat(col: Color, em_strength: float = 0.26, rough: float = 0.24, alpha: float = 1.0, double_sided: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.roughness = rough
	m.metallic = 0.04
	if em_strength > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = em_strength
	if double_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if alpha < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

func _build_goldfish() -> void:
	fish_root = Node3D.new()
	fish_root.position = Vector3.ZERO
	center_pivot.add_child(fish_root)
	_rebuild_fish_mesh(current_fish_id)


func set_fish_type(fish_id: String) -> void:
	current_fish_id = fish_id
	if fish_root != null:
		_rebuild_fish_mesh(fish_id)

func _rebuild_fish_mesh(fish_id: String) -> void:
	for ch in fish_root.get_children():
		ch.queue_free()
	fish_body_pivot = Node3D.new()
	fish_root.add_child(fish_body_pivot)

	if fish_id == "cherry_shrimp":
		_build_cherry_shrimp()
		return

	# Configure palette & proportions for the 9 fish species!
	var body_col := Color(1.0, 0.34, 0.02)
	var belly_col := Color(1.0, 0.86, 0.56)
	var fin_col := Color(1.0, 0.54, 0.06)
	var tail_col := fin_col
	var body_scale := Vector3(0.74, 0.92, 1.40)
	var tail_scale := Vector3(0.13, 0.62, 1.34)
	var dorsal_scale := Vector3(0.14, 0.72, 1.18)
	var eye_scale: float = 1.0

	match fish_id:
		"calico":
			body_col = Color(0.97, 0.95, 0.90)
			belly_col = Color(1.0, 0.98, 0.94)
			fin_col = Color(1.0, 0.44, 0.08)
			tail_col = Color(0.98, 0.88, 0.76)
		"lemon":
			body_col = Color(1.0, 0.86, 0.08)
			belly_col = Color(1.0, 0.96, 0.68)
			fin_col = Color(1.0, 0.92, 0.34)
			tail_col = fin_col
		"redcap":
			body_col = Color(0.98, 0.98, 1.0)
			belly_col = Color(0.92, 0.95, 0.98)
			fin_col = Color(0.95, 0.97, 1.0)
			tail_col = fin_col
		"black_moor":
			body_col = Color(0.10, 0.09, 0.13)
			belly_col = Color(0.26, 0.20, 0.14)
			fin_col = Color(0.14, 0.12, 0.18)
			tail_col = Color(0.22, 0.18, 0.24)
			body_scale = Vector3(0.84, 0.98, 1.32)
			tail_scale = Vector3(0.13, 0.82, 1.65)
			eye_scale = 1.48
		"puffy_eye":
			body_col = Color(1.0, 0.56, 0.14)
			belly_col = Color(1.0, 0.90, 0.68)
			fin_col = Color(1.0, 0.72, 0.32)
			tail_col = Color(1.0, 0.80, 0.48)
			body_scale = Vector3(0.88, 0.98, 1.28)
			tail_scale = Vector3(0.13, 0.88, 1.72)
		"betta":
			body_col = Color(0.56, 0.10, 0.72)
			belly_col = Color(0.22, 0.32, 0.88)
			fin_col = Color(0.96, 0.16, 0.48)
			tail_col = Color(0.84, 0.18, 0.82)
			body_scale = Vector3(0.56, 0.78, 1.52)
			tail_scale = Vector3(0.12, 1.15, 2.05)
			dorsal_scale = Vector3(0.13, 1.08, 1.55)
		"clownfish":
			body_col = Color(1.0, 0.38, 0.04)
			belly_col = Color(1.0, 0.52, 0.14)
			fin_col = Color(1.0, 0.46, 0.06)
			tail_col = fin_col
			body_scale = Vector3(0.68, 0.86, 1.36)
		"blue_tang":
			body_col = Color(0.08, 0.38, 0.96)
			belly_col = Color(0.18, 0.56, 1.0)
			fin_col = Color(0.10, 0.42, 0.95)
			tail_col = Color(1.0, 0.90, 0.08)
			body_scale = Vector3(0.52, 1.04, 1.36)

	var body_mat := _make_fish_mat(body_col, 0.28, 0.24)
	var belly_mat := _make_fish_mat(belly_col, 0.16, 0.28)
	var fin_mat := _make_fish_mat(fin_col, 0.24, 0.22, 1.0, true)
	var tail_mat := _make_fish_mat(tail_col, 0.26, 0.22, 1.0, true)
	var eye_white_mat := _make_fish_mat(Color(1.0, 1.0, 1.0), 0.14, 0.08)
	var eye_black_mat := _make_fish_mat(Color(0.03, 0.04, 0.06), 0.0, 0.05)

	var sp := SphereMesh.new()
	sp.radius = 0.33
	sp.height = 0.66
	sp.radial_segments = 20
	sp.rings = 12

	var body := MeshInstance3D.new()
	body.mesh = sp
	body.material_override = body_mat
	body.scale = body_scale
	body.position = Vector3(0.0, 0.02, -0.05)
	fish_body_pivot.add_child(body)

	var belly := MeshInstance3D.new()
	belly.mesh = sp
	belly.material_override = belly_mat
	belly.scale = Vector3(body_scale.x * 0.78, body_scale.y * 0.56, body_scale.z * 0.76)
	belly.position = Vector3(0.0, -0.12, -0.07)
	fish_body_pivot.add_child(belly)

	var snout := MeshInstance3D.new()
	snout.mesh = sp
	snout.material_override = body_mat
	snout.scale = Vector3(0.32, 0.28, 0.34)
	snout.position = Vector3(0.0, -0.02, -0.46)
	fish_body_pivot.add_child(snout)

	# Species-specific signature markings & features!
	if fish_id == "calico":
		var spot_o := _make_fish_mat(Color(1.0, 0.36, 0.04), 0.24)
		var spot_b := _make_fish_mat(Color(0.08, 0.08, 0.10), 0.04)
		for sd in [
			[Vector3(-0.14, 0.12, -0.12), Vector3(0.45, 0.42, 0.58), spot_o],
			[Vector3(0.15, 0.08, 0.08), Vector3(0.42, 0.38, 0.55), spot_o],
			[Vector3(-0.13, 0.02, 0.14), Vector3(0.36, 0.34, 0.42), spot_b],
			[Vector3(0.14, 0.14, -0.16), Vector3(0.34, 0.32, 0.40), spot_b],
		]:
			var sm := MeshInstance3D.new()
			sm.mesh = sp
			sm.material_override = sd[2]
			sm.position = sd[0]
			sm.scale = sd[1]
			fish_body_pivot.add_child(sm)
	elif fish_id == "redcap":
		# Iconic bright crimson crown wen cap on head!
		var cap_mat := _make_fish_mat(Color(0.96, 0.08, 0.12), 0.32, 0.20)
		var cap := MeshInstance3D.new()
		cap.mesh = sp
		cap.material_override = cap_mat
		cap.position = Vector3(0.0, 0.24, -0.25)
		cap.scale = Vector3(0.56, 0.42, 0.56)
		fish_body_pivot.add_child(cap)
	elif fish_id == "puffy_eye":
		# Iconic translucent pale-gold/aqua cheek sacs tucked cleanly BENEATH normal-sized sleek eyes!
		var puff_mat := _make_fish_mat(Color(0.92, 0.94, 0.82), 0.24, 0.06, 0.70)
		for side in [-1.0, 1.0]:
			var puff := MeshInstance3D.new()
			puff.mesh = sp
			puff.material_override = puff_mat
			puff.position = Vector3(side * 0.27, -0.085, -0.31)
			puff.scale = Vector3(0.38, 0.34, 0.42)
			fish_body_pivot.add_child(puff)
	elif fish_id == "clownfish":
		# Crisp white & black vertical clownfish bands!
		var w_band := _make_fish_mat(Color(0.99, 0.99, 1.0), 0.22, 0.22)
		var b_band := _make_fish_mat(Color(0.05, 0.05, 0.07), 0.0, 0.25)
		for z_b in [-0.22, 0.04, 0.26]:
			var bm := MeshInstance3D.new()
			bm.mesh = sp
			bm.material_override = b_band
			bm.position = Vector3(0.0, 0.02, z_b)
			bm.scale = Vector3(body_scale.x * 1.03, body_scale.y * 1.01, 0.28)
			fish_body_pivot.add_child(bm)
			var wm := MeshInstance3D.new()
			wm.mesh = sp
			wm.material_override = w_band
			wm.position = Vector3(0.0, 0.02, z_b)
			wm.scale = Vector3(body_scale.x * 1.05, body_scale.y * 1.03, 0.20)
			fish_body_pivot.add_child(wm)
	elif fish_id == "blue_tang":
		# Classic black palette marking along upper flanks!
		var pal_mat := _make_fish_mat(Color(0.04, 0.05, 0.08), 0.0, 0.22)
		var pal := MeshInstance3D.new()
		pal.mesh = sp
		pal.material_override = pal_mat
		pal.position = Vector3(0.0, 0.14, 0.02)
		pal.scale = Vector3(body_scale.x * 1.06, 0.44, 0.88)
		fish_body_pivot.add_child(pal)

	# Sleek, naturally proportioned fish eyes (with species-authentic Black Moor telescope sockets & Bubble-Eye cheek sacs!)
	var ex_off: float = body_scale.x * 0.285
	var iris_gold_mat := _make_fish_mat(Color(0.98, 0.88, 0.62), 0.14, 0.12)
	var catchlight_mat := _make_fish_mat(Color(1.0, 1.0, 1.0), 0.45, 0.04)
	if fish_id == "black_moor":
		# Velvety jet-black protruding telescope eye-sockets with inset golden-amber iris ring & glossy dark pupil!
		var sock_mat := _make_fish_mat(Color(0.06, 0.055, 0.08), 0.02, 0.36)
		var amber_mat := _make_fish_mat(Color(0.94, 0.68, 0.20), 0.22, 0.12)
		var sock_sp := SphereMesh.new()
		sock_sp.radius = 0.082
		sock_sp.height = 0.164
		var iris_sp := SphereMesh.new()
		iris_sp.radius = 0.054
		iris_sp.height = 0.108
		var pup_bm := SphereMesh.new()
		pup_bm.radius = 0.040
		pup_bm.height = 0.080
		var glint_sp := SphereMesh.new()
		glint_sp.radius = 0.015
		glint_sp.height = 0.030
		for side in [-1.0, 1.0]:
			var sk := MeshInstance3D.new()
			sk.mesh = sock_sp
			sk.material_override = sock_mat
			sk.scale = Vector3(1.18, 0.96, 1.06)
			sk.position = Vector3(side * (ex_off + 0.042), 0.08, -0.29)
			fish_body_pivot.add_child(sk)
			var ir := MeshInstance3D.new()
			ir.mesh = iris_sp
			ir.material_override = amber_mat
			ir.position = Vector3(side * (ex_off + 0.086), 0.08, -0.31)
			fish_body_pivot.add_child(ir)
			var ep := MeshInstance3D.new()
			ep.mesh = pup_bm
			ep.material_override = eye_black_mat
			ep.position = Vector3(side * (ex_off + 0.104), 0.08, -0.322)
			fish_body_pivot.add_child(ep)
			var gl := MeshInstance3D.new()
			gl.mesh = glint_sp
			gl.material_override = catchlight_mat
			gl.position = Vector3(side * (ex_off + 0.118), 0.098, -0.338)
			fish_body_pivot.add_child(gl)
	else:
		# Sleek, smaller, naturally proportioned eyes seated cleanly into the head
		var iris_sp := SphereMesh.new()
		iris_sp.radius = 0.052
		iris_sp.height = 0.104
		var pup_sp := SphereMesh.new()
		pup_sp.radius = 0.036
		pup_sp.height = 0.072
		var glint_sp := SphereMesh.new()
		glint_sp.radius = 0.014
		glint_sp.height = 0.028
		for side in [-1.0, 1.0]:
			var ew := MeshInstance3D.new()
			ew.mesh = iris_sp
			ew.material_override = iris_gold_mat
			ew.position = Vector3(side * (ex_off - 0.012), 0.085, -0.305)
			fish_body_pivot.add_child(ew)
			var ep := MeshInstance3D.new()
			ep.mesh = pup_sp
			ep.material_override = eye_black_mat
			ep.position = Vector3(side * (ex_off + 0.016), 0.085, -0.328)
			fish_body_pivot.add_child(ep)
			var gl := MeshInstance3D.new()
			gl.mesh = glint_sp
			gl.material_override = catchlight_mat
			gl.position = Vector3(side * (ex_off + 0.028), 0.100, -0.344)
			fish_body_pivot.add_child(gl)

	# Sleek curved dorsal & pectoral fins
	var fin_oval := SphereMesh.new()
	fin_oval.radius = 0.21
	fin_oval.height = 0.42
	fin_oval.radial_segments = 16
	fin_oval.rings = 8

	var dorsal := MeshInstance3D.new()
	dorsal.mesh = fin_oval
	dorsal.material_override = fin_mat
	dorsal.scale = Vector3(0.06, dorsal_scale.y * 0.85, dorsal_scale.z * 0.92)
	dorsal.position = Vector3(0.0, 0.29, 0.04)
	dorsal.rotation_degrees = Vector3(-22.0, 0.0, 0.0)
	fish_body_pivot.add_child(dorsal)

	if fish_id == "betta":
		# Flowing ventral veil fin!
		var ventral := MeshInstance3D.new()
		ventral.mesh = fin_oval
		ventral.material_override = tail_mat
		ventral.scale = Vector3(0.055, 0.92, 1.42)
		ventral.position = Vector3(0.0, -0.29, 0.08)
		ventral.rotation_degrees = Vector3(20.0, 0.0, 0.0)
		fish_body_pivot.add_child(ventral)

	fin_left = MeshInstance3D.new()
	fin_left.mesh = fin_oval
	fin_left.material_override = fin_mat
	fin_left.scale = Vector3(0.065, 0.42, 0.84)
	fin_left.position = Vector3(-ex_off - 0.02, -0.07, -0.10)
	fin_left.rotation_degrees = Vector3(12.0, -34.0, 26.0)
	fish_body_pivot.add_child(fin_left)

	fin_right = MeshInstance3D.new()
	fin_right.mesh = fin_oval
	fin_right.material_override = fin_mat
	fin_right.scale = Vector3(0.065, 0.42, 0.84)
	fin_right.position = Vector3(ex_off + 0.02, -0.07, -0.10)
	fin_right.rotation_degrees = Vector3(12.0, 34.0, -26.0)
	fish_body_pivot.add_child(fin_right)

	# Sleek, paper-thin, properly oriented forked/flowing caudal tail fin (narrow at peduncle, flaring cleanly toward +Z rear!)
	fish_tail_pivot = Node3D.new()
	fish_tail_pivot.position = Vector3(0.0, 0.0, 0.36)
	fish_body_pivot.add_child(fish_tail_pivot)

	var tail_len: float = 0.50 * (tail_scale.z / 1.34)
	var tail_h: float = 0.38 * (tail_scale.y / 0.62)
	var fork_d: float = 0.28 if fish_id == "betta" else 0.40
	var tail_fin_mat := _make_fish_mat(tail_col, 0.28, 0.18, 0.88, true)
	var caudal := MeshInstance3D.new()
	caudal.mesh = _build_caudal_fin_mesh(tail_len, tail_h, fork_d)
	caudal.material_override = tail_fin_mat
	fish_tail_pivot.add_child(caudal)

	# Ensure ZERO fish sub-meshes cast harsh shadows onto the terrain!
	_disable_shadows_recursive(fish_root)

func _build_cherry_shrimp() -> void:
	# Cute translucent coral-orange curved segmented cherry shrimp with whiskers & fan tail!
	var sh_mat := _make_fish_mat(Color(1.0, 0.24, 0.16), 0.30, 0.16, 0.86)
	var sh_deep := _make_fish_mat(Color(0.88, 0.12, 0.12), 0.26, 0.18, 0.92)
	var whisk_mat := _make_fish_mat(Color(1.0, 0.72, 0.64), 0.18, 0.22)
	var eye_mat := _make_fish_mat(Color(0.03, 0.03, 0.05), 0.0, 0.05)

	var seg_sp := SphereMesh.new()
	seg_sp.radius = 0.22
	seg_sp.height = 0.44
	seg_sp.radial_segments = 16
	seg_sp.rings = 10

	# Curved segmented shrimp carapace & abdomen
	var segs: Array = [
		[Vector3(0.0, 0.06, -0.30), Vector3(0.76, 0.80, 1.15), sh_deep],
		[Vector3(0.0, 0.09, -0.06), Vector3(0.70, 0.76, 0.92), sh_mat],
		[Vector3(0.0, 0.06, 0.14),  Vector3(0.60, 0.66, 0.85), sh_deep],
		[Vector3(0.0, -0.01, 0.31), Vector3(0.46, 0.52, 0.78), sh_mat],
	]
	for sd in segs:
		var m := MeshInstance3D.new()
		m.mesh = seg_sp
		m.material_override = sd[2]
		m.position = sd[0]
		m.scale = sd[1]
		fish_body_pivot.add_child(m)

	# Tiny glossy bead eyes on stalks + long curved whiskers/antennae!
	var ey := SphereMesh.new()
	ey.radius = 0.048
	ey.height = 0.096
	var wh := CylinderMesh.new()
	wh.top_radius = 0.010
	wh.bottom_radius = 0.016
	wh.height = 0.62
	for side in [-1.0, 1.0]:
		var e := MeshInstance3D.new()
		e.mesh = ey
		e.material_override = eye_mat
		e.position = Vector3(side * 0.14, 0.10, -0.50)
		fish_body_pivot.add_child(e)
		var ant := MeshInstance3D.new()
		ant.mesh = wh
		ant.material_override = sh_mat
		ant.position = Vector3(side * 0.18, 0.14, -0.74)
		ant.rotation = Vector3(1.18, side * 0.34, side * 0.25)
		fish_body_pivot.add_child(ant)

	# Flicking fan tail!
	fish_tail_pivot = Node3D.new()
	fish_tail_pivot.position = Vector3(0.0, -0.02, 0.44)
	fish_body_pivot.add_child(fish_tail_pivot)
	var fan_m := MeshInstance3D.new()
	fan_m.mesh = _build_caudal_fin_mesh(0.34, 0.24, 0.22)
	fan_m.material_override = sh_mat
	fan_m.rotation = Vector3(0.0, 0.0, PI * 0.5)
	fish_tail_pivot.add_child(fan_m)
	_disable_shadows_recursive(fish_root)

func _disable_shadows_recursive(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ch in n.get_children():
		_disable_shadows_recursive(ch)

func _build_caudal_fin_mesh(fin_len: float, fin_half_h: float, fork_depth: float) -> ArrayMesh:
	# Sleek, paper-thin, properly oriented forked caudal fin:
	# Narrow at z=0.0 peduncle, flaring smoothly outward vertically toward +Z rear with a crisp V-notch!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols: int = 8
	var rows: int = 6
	var grid: Array = []
	for ir in range(rows + 1):
		var v: float = float(ir) / float(rows) # 0.0 = peduncle front, 1.0 = trailing edge
		var row_pts: Array = []
		for ic in range(cols + 1):
			var u: float = float(ic) / float(cols) * 2.0 - 1.0 # -1.0 bottom lobe .. +1.0 top lobe
			# Smooth flare envelope from narrow peduncle (0.14) to full vertical lobe height (1.0)
			var flare: float = lerpf(0.14, 1.0, pow(v, 0.72))
			var y: float = u * fin_half_h * flare
			# Graceful V-notch indentation in center at rear (+Z)
			var notch: float = (1.0 - pow(absf(u), 1.35)) * fork_depth * fin_len * pow(v, 1.4)
			# Slight graceful rear sweep at lobe tips
			var tip_curve: float = pow(absf(u), 2.2) * 0.08 * fin_len * v
			var z: float = v * fin_len - notch + tip_curve
			# Paper-thin organic gentle S-camber (wafer-thin, never puffy!)
			var x: float = sin(v * PI * 0.85) * 0.012 * (1.0 - absf(u) * 0.4)
			row_pts.append(Vector3(x, y, z))
		grid.append(row_pts)

	for ir in range(rows):
		for ic in range(cols):
			var a: Vector3 = grid[ir][ic]
			var b: Vector3 = grid[ir + 1][ic]
			var c: Vector3 = grid[ir + 1][ic + 1]
			var d: Vector3 = grid[ir][ic + 1]
			var ua := Vector2(float(ir) / float(rows), float(ic) / float(cols))
			var ub := Vector2(float(ir + 1) / float(rows), float(ic) / float(cols))
			var uc := Vector2(float(ir + 1) / float(rows), float(ic + 1) / float(cols))
			var ud := Vector2(float(ir) / float(rows), float(ic + 1) / float(cols))
			st.set_normal(Vector3.RIGHT)
			st.set_uv(ua); st.add_vertex(a)
			st.set_uv(ub); st.add_vertex(b)
			st.set_uv(uc); st.add_vertex(c)
			st.set_uv(ua); st.add_vertex(a)
			st.set_uv(uc); st.add_vertex(c)
			st.set_uv(ud); st.add_vertex(d)
	st.generate_normals()
	return st.commit()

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
	wake_particles.amount = 42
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

	# 2b. Lively curved water-droplet & foam-bead hydroplane spray arcs (replaces paper wake wings!)
	var mist_mesh := SphereMesh.new()
	mist_mesh.radius = 0.055
	mist_mesh.height = 0.11
	mist_mesh.radial_segments = 8
	mist_mesh.rings = 5
	var mist_mat := StandardMaterial3D.new()
	mist_mat.albedo_color = Color(0.76, 0.96, 1.0, 0.70)
	mist_mat.emission_enabled = true
	mist_mat.emission = Color(0.62, 0.94, 1.0)
	mist_mat.emission_energy_multiplier = 0.26
	mist_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist_mat.roughness = 0.05
	mist_mesh.material = mist_mat

	for side_i in [-1.0, 1.0]:
		var sp := CPUParticles3D.new()
		sp.amount = 28
		sp.lifetime = 0.52
		sp.local_coords = false
		sp.emitting = false
		sp.position = Vector3(side_i * 0.62, 0.18, 0.25)
		sp.mesh = mist_mesh
		sp.direction = Vector3(side_i * 0.82, 0.62, 0.45).normalized()
		sp.spread = 24.0
		sp.initial_velocity_min = 4.8
		sp.initial_velocity_max = 10.2
		sp.gravity = Vector3(0.0, -21.0, 0.0)
		sp.scale_amount_min = 0.45
		sp.scale_amount_max = 1.20
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(sp)
		if side_i < 0.0:
			side_spray_l = sp
		else:
			side_spray_r = sp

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

	# 4. Crisp dive wind-stream micro-beads trailing upward/backward during fast-fall dives
	dive_stream_particles = CPUParticles3D.new()
	dive_stream_particles.amount = 36
	dive_stream_particles.lifetime = 0.28
	dive_stream_particles.local_coords = false
	dive_stream_particles.emitting = false
	dive_stream_particles.position = Vector3(0.0, 1.05, 0.0)
	dive_stream_particles.mesh = mist_mesh
	dive_stream_particles.direction = Vector3(0.0, 1.0, 0.35).normalized()
	dive_stream_particles.spread = 22.0
	dive_stream_particles.initial_velocity_min = 9.0
	dive_stream_particles.initial_velocity_max = 17.0
	dive_stream_particles.gravity = Vector3.ZERO
	dive_stream_particles.scale_amount_min = 0.55
	dive_stream_particles.scale_amount_max = 1.25
	dive_stream_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dive_stream_particles)

	# 5. Crisp soap-bubble POP micro-droplets burst (360-deg sparkling iridescent spray, ZERO water splatter!)
	var pop_bead := SphereMesh.new()
	pop_bead.radius = 0.095
	pop_bead.height = 0.19
	pop_bead.radial_segments = 10
	pop_bead.rings = 6
	pop_bead.material = bead_mat

	pop_droplets_particles = CPUParticles3D.new()
	pop_droplets_particles.amount = 64
	pop_droplets_particles.lifetime = 0.62
	pop_droplets_particles.one_shot = true
	pop_droplets_particles.explosiveness = 0.98
	pop_droplets_particles.local_coords = false
	pop_droplets_particles.emitting = false
	pop_droplets_particles.position = Vector3(0.0, 1.05, 0.0)
	pop_droplets_particles.mesh = pop_bead
	pop_droplets_particles.direction = Vector3(0.0, 0.35, 0.0)
	pop_droplets_particles.spread = 180.0
	pop_droplets_particles.initial_velocity_min = 6.5
	pop_droplets_particles.initial_velocity_max = 16.5
	pop_droplets_particles.gravity = Vector3(0.0, -14.0, 0.0)
	pop_droplets_particles.scale_amount_min = 0.55
	pop_droplets_particles.scale_amount_max = 1.45
	pop_droplets_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pop_droplets_particles)

	# 7. Warm golden Journey desert sand spray CPUParticles3D (only active when skimming Golden Desert!)
	var sand_m := SphereMesh.new()
	sand_m.radius = 0.065
	sand_m.height = 0.13
	sand_m.radial_segments = 6
	sand_m.rings = 4
	var sand_mat := StandardMaterial3D.new()
	sand_mat.albedo_color = Color(0.95, 0.72, 0.34, 0.85)
	sand_mat.emission_enabled = true
	sand_mat.emission = Color(0.88, 0.58, 0.20)
	sand_mat.emission_energy_multiplier = 0.18
	sand_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sand_mat.roughness = 0.65
	sand_m.material = sand_mat

	desert_sand_spray = CPUParticles3D.new()
	desert_sand_spray.amount = 24
	desert_sand_spray.lifetime = 0.48
	desert_sand_spray.local_coords = false
	desert_sand_spray.emitting = false
	desert_sand_spray.position = Vector3(0.0, 0.20, 0.55)
	desert_sand_spray.mesh = sand_m
	desert_sand_spray.direction = Vector3(0.0, 0.52, 0.85).normalized()
	desert_sand_spray.spread = 36.0
	desert_sand_spray.initial_velocity_min = 3.8
	desert_sand_spray.initial_velocity_max = 8.6
	desert_sand_spray.gravity = Vector3(0.0, -18.0, 0.0)
	desert_sand_spray.scale_amount_min = 0.55
	desert_sand_spray.scale_amount_max = 1.35
	desert_sand_spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(desert_sand_spray)

	# 8. Carved Journey recessed sand groove ribbon (world-space ImmediateMesh conforming to dune surface!)
	_sand_trail_mesh = ImmediateMesh.new()
	_sand_trail_mi = MeshInstance3D.new()
	_sand_trail_mi.mesh = _sand_trail_mesh
	_sand_trail_mi.top_level = true
	_sand_trail_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var st_mat := StandardMaterial3D.new()
	st_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	st_mat.vertex_color_use_as_albedo = true
	st_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	st_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	st_mat.render_priority = 2
	st_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	st_mat.no_depth_test = false
	_sand_trail_mi.material_override = st_mat
	add_child(_sand_trail_mi)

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

func update_visual(dt: float, vel: Vector3, steer: float, grounded: bool, slamming: bool, in_water: bool, ground_y: float, invuln_blink: bool = false, air_time: float = 0.0, fast_skimming: bool = false, dissolve_pct: float = 0.0, ground_normal: Vector3 = Vector3.UP) -> void:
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
	# 2nd-order damped spring lateral slosh + acceleration & ramp-crest inertia physics!
	var steer_acc: float = (steer - _prev_steer) / maxf(0.008, dt)
	_prev_steer = steer
	var accel_vec: Vector3 = (vel - _prev_vel) / maxf(0.008, dt)
	_prev_vel = vel
	var target_slosh: float = clampf(steer * 1.15 + clampf(steer_acc * 0.08, -0.55, 0.55), -1.45, 1.45)
	var slosh_force: float = (target_slosh - _slosh_cur) * 145.0 - _slosh_vel * 8.4
	_slosh_vel += slosh_force * dt
	_slosh_cur = clampf(_slosh_cur + _slosh_vel * dt, -1.5, 1.5)

	# Clean upright round water bubble with lively steer turn-bank & vertical velocity pitch lean (zero pointy tip!)
	var vel_pitch: float = clampf(vel.y * 0.012, -0.22, 0.22)
	shell_pivot.basis = (Basis(Vector3.RIGHT, vel_pitch) * Basis(Vector3.FORWARD, -_slosh_cur * 0.26)).orthonormalized()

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

	# Add subtle acceleration & ramp-crest vertical stretch impulse!
	var crest_stretch: float = clampf(accel_vec.y * 0.0065, -0.14, 0.22)
	target.y += crest_stretch
	target.x -= crest_stretch * 0.45
	target.z -= crest_stretch * 0.45
	if fast_skimming:
		var skip_jiggle: float = sin(float(Time.get_ticks_msec()) * 0.028) * 0.055
		target.y += skip_jiggle
		target.x -= skip_jiggle * 0.5

	# Underdamped harmonic spring (k=195, c=6.4) -> juicy visible liquid jelly rebound on every impact!
	var force: Vector3 = (target - _scale_cur) * 195.0 - _scale_vel * 6.4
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
	var base_y: float = 0.84 if in_water else (0.88 if grounded else 0.96)
	center_pivot.position.y = lerpf(base_y, 0.46, d_cl)
	if droplet_mesh:
		droplet_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if shadow_mesh != null:
		var nrm: Vector3 = Vector3.UP if in_water else ground_normal.normalized()
		shadow_mesh.global_position = Vector3(global_position.x, ground_y + (0.04 if in_water else 0.05), global_position.z)
		var sh_basis: Basis = _align_y_to(nrm)
		var air_01: float = clampf((height_above - 0.55) / 10.0, 0.0, 1.0)
		var sh_scale: float = lerpf(1.0, 1.38, air_01) * lerpf(1.0, 0.55, d_cl)
		shadow_mesh.global_transform = Transform3D(sh_basis.scaled(Vector3(sh_scale, 1.0, sh_scale)), shadow_mesh.global_position)
		if shadow_mat:
			shadow_mat.set_shader_parameter("in_water", 1.0 if in_water else 0.0)
			shadow_mat.set_shader_parameter("airborne_01", air_01)
	center_pivot.visible = (not invuln_blink) or ((int(Time.get_ticks_msec() / 70) % 2) == 0)

	# Twin V-shaped side wake waves & outward side spray when fast-skimming a river!
	_skim_wake_cur = lerpf(_skim_wake_cur, 1.0 if fast_skimming else 0.0, minf(1.0, dt * 14.0))
	if side_spray_l and side_spray_r:
		side_spray_l.emitting = fast_skimming
		side_spray_r.emitting = fast_skimming
	if dissolve_particles:
		dissolve_particles.emitting = d_cl > 0.04

	# Glowing translucent water/air dive cone aura & dive wind-stream particles!
	var dive_target: float = 1.0 if (slamming and not grounded) else 0.0
	_dive_aura_cur = lerpf(_dive_aura_cur, dive_target, minf(1.0, dt * 16.0))
	if dive_aura_mesh and dive_aura_mat:
		dive_aura_mesh.visible = _dive_aura_cur > 0.02
		if dive_aura_mesh.visible:
			dive_aura_mat.set_shader_parameter("aura_alpha", _dive_aura_cur * 0.92)
			# Point narrow nose of cone along downward velocity vector (-Y of cone is wide trailing rim, +Y is tip)
			var dive_dir: Vector3 = eff_vel.normalized()
			dive_aura_mesh.basis = _align_y_to(dive_dir)
			dive_aura_mesh.position = -dive_dir * 0.55
	if dive_stream_particles:
		dive_stream_particles.emitting = slamming and not grounded
	if wake_particles:
		wake_particles.emitting = not _crashed
		wake_particles.scale_amount_max = lerpf(1.05, 1.65, speed_frac)

	# 3. Juicy multi-frequency 3D liquid surface ripples + grounded belly flatten + turn slosh
	_boost_glow = maxf(0.0, _boost_glow - dt * 1.9)
	_wobble_pulse = maxf(0.0, _wobble_pulse - dt * 0.18)
	_ground_flat_cur = lerpf(_ground_flat_cur, 1.0 if grounded else 0.0, minf(1.0, dt * 12.0))

	var wobble: float = 0.056 + speed_frac * 0.022 + (0.028 if in_water else 0.0) + (0.032 if slamming else 0.0) + absf(steer) * 0.024 + d_cl * 0.055 + _wobble_pulse
	droplet_mat.set_shader_parameter("wobble_amp", clampf(wobble, 0.050, 0.145))
	droplet_mat.set_shader_parameter("ground_flat", _ground_flat_cur)
	droplet_mat.set_shader_parameter("slosh_x", _slosh_cur)

	# 4. Crisp physics-driven goldfish swimming + 50% IN-BUBBLE 360-deg flip on high air (Gary ALWAYS stays inside!)
	_swim_time += dt * (7.5 + speed_frac * 9.5)
	if _hop_cooldown > 0.0:
		_hop_cooldown = maxf(0.0, _hop_cooldown - dt)
	if grounded:
		_leaped_this_jump = false
		if _preview_hop_t < 0.0:
			_hop_active = false
			_hop_t = 0.0

	if _preview_hop_t >= 0.0:
		_hop_active = true
		_hop_t = _preview_hop_t
		_flip_kind = 0
	elif not _hop_active and not grounded and not slamming and not _leaped_this_jump and air_time >= 0.65 and height_above >= 10.5 and vel.y > -7.0 and _hop_cooldown <= 0.0:
		# Roll once per airtime: 50% chance for a snappy, joyful 360-deg flip INSIDE the crystal bubble!
		_leaped_this_jump = true
		if randf() < 0.5:
			_hop_active = true
			_hop_t = 0.0
			_hop_cooldown = 2.2
			_flip_kind = randi() % 2
			_wobble_pulse = maxf(_wobble_pulse, 0.055)
			fish_leaped.emit()

	# Internal fluid inertia: 3D fish lags & banks gently inside the water shell during carves, landings & water ripples!
	var target_fx: float = clampf(-_slosh_cur * 0.22, -0.28, 0.28)
	var target_fy: float = clampf(-accel_vec.y * 0.0045, -0.16, 0.16)
	_fish_lag_vx += ((target_fx - _fish_lag_x) * 85.0 - _fish_lag_vx * 6.2) * dt
	_fish_lag_x = clampf(_fish_lag_x + _fish_lag_vx * dt, -0.32, 0.32)
	_fish_lag_vy += ((target_fy - _fish_lag_y) * 90.0 - _fish_lag_vy * 6.5) * dt
	_fish_lag_y = clampf(_fish_lag_y + _fish_lag_vy * dt, -0.22, 0.22)
	var fish_x: float = _fish_lag_x
	var fish_y: float = sin(_swim_time * 0.65) * 0.045 + _fish_lag_y
	var fish_z: float = 0.0
	var fish_pitch: float = clampf(vel.y * 0.020, -0.35, 0.35) if not grounded else 0.0
	var fish_yaw: float = -steer * 0.30
	var fish_roll: float = -steer * 0.36
	var tail_freq: float = 1.0
	if _hop_active:
		if _preview_hop_t < 0.0:
			_hop_t += dt / 0.72
		if _hop_t >= 1.0:
			_hop_active = false
			_hop_t = 0.0
		else:
			# Smooth eased 360-deg front-flip or barrel-roll STRICTLY INSIDE the intact crystal bubble!
			var p: float = clampf(_hop_t, 0.0, 1.0)
			var eased: float = p * p * (3.0 - 2.0 * p)
			fish_y = _fish_lag_y + sin(p * PI) * 0.09
			if _flip_kind == 0:
				fish_pitch = -eased * TAU
				fish_roll = -steer * 0.24 + sin(p * TAU) * 0.22
			else:
				fish_roll = -eased * TAU
				fish_pitch = sin(p * PI) * 0.32
			tail_freq = 2.4

	fish_root.position = Vector3(fish_x, fish_y, fish_z)
	fish_root.rotation = Vector3(fish_pitch, fish_yaw, fish_roll)
	var wag: float = sin(_swim_time * tail_freq)
	fish_body_pivot.rotation.y = wag * 0.16
	fish_tail_pivot.rotation.y = -wag * 0.56
	fin_left.rotation.z = deg_to_rad(-24.0 + wag * 18.0)
	fin_right.rotation.z = deg_to_rad(24.0 - wag * 18.0)


func trigger_crash_splatter() -> void:
	trigger_bubble_pop_crash(Vector3(0.0, 4.0, -24.0))

func trigger_bubble_pop_crash(impact_vel: Vector3 = Vector3(0.0, 4.0, -24.0)) -> void:
	_crashed = true
	_flop_t = 0.0
	_pop_ring_t = 0.0
	_eject_bounced = false
	_dive_aura_cur = 0.0
	if shell_pivot != null:
		shell_pivot.visible = false
	if shadow_mesh != null:
		shadow_mesh.visible = false
	if dive_aura_mesh != null:
		dive_aura_mesh.visible = false
	if dive_stream_particles != null:
		dive_stream_particles.emitting = false
	if wake_particles != null:
		wake_particles.emitting = false
	if side_spray_l != null:
		side_spray_l.emitting = false
	if side_spray_r != null:
		side_spray_r.emitting = false

	_pop_origin = center_pivot.global_position if center_pivot != null else global_position + Vector3(0.0, 1.0, 0.0)
	if pop_ring_mesh != null and pop_ring_mat != null:
		pop_ring_mat.set_shader_parameter("pop_progress", 0.02)
		pop_ring_mesh.global_position = _pop_origin
		pop_ring_mesh.rotation = Vector3.ZERO
		pop_ring_mesh.visible = true
	if pop_ring_mesh_b != null:
		pop_ring_mesh_b.visible = false
	if pop_droplets_particles != null:
		pop_droplets_particles.global_position = _pop_origin
		pop_droplets_particles.restart()
		pop_droplets_particles.emitting = true

	# Eject the fish forward & upward out of the popped bubble with lively tumbling spin!
	_eject_pos = _pop_origin
	var vx: float = clampf(impact_vel.x * 0.45 + randf_range(-2.2, 2.2), -6.0, 6.0)
	var vz: float = clampf(impact_vel.z * 0.34, -14.0, -5.5)
	_eject_vel = Vector3(vx, 10.8, vz)
	_eject_rot = Vector3(0.35, 0.0, 0.25)
	_eject_rot_vel = Vector3(9.2, 5.4, 11.8)

func reset_from_crash() -> void:
	_crashed = false
	_flop_t = 0.0
	_pop_ring_t = 1.0
	_dive_aura_cur = 0.0
	if shell_pivot != null:
		shell_pivot.visible = true
	if shadow_mesh != null:
		shadow_mesh.visible = true
	if dive_aura_mesh != null:
		dive_aura_mesh.visible = false
	if pop_ring_mesh != null:
		pop_ring_mesh.visible = false
	if pop_ring_mesh_b != null:
		pop_ring_mesh_b.visible = false
	if fish_root != null:
		fish_root.position = Vector3.ZERO
		fish_root.rotation = Vector3.ZERO
	if fish_body_pivot != null:
		fish_body_pivot.rotation = Vector3.ZERO

func update_flop(dt: float, ground_y: float) -> void:
	_flop_t += dt

	# Animate crisp expanding iridescent soap-bubble POP rings
	if _pop_ring_t < 1.0:
		_pop_ring_t = minf(1.0, _pop_ring_t + dt / 0.44)
		if pop_ring_mat != null:
			pop_ring_mat.set_shader_parameter("pop_progress", _pop_ring_t)
		var cam := get_viewport().get_camera_3d()
		if pop_ring_mesh != null:
			pop_ring_mesh.global_position = _pop_origin
			if cam != null:
				pop_ring_mesh.look_at(cam.global_position, Vector3.UP)
			pop_ring_mesh.visible = _pop_ring_t < 1.0
		if pop_ring_mesh_b != null:
			pop_ring_mesh_b.visible = false

	# Simulate ejected fish arc -> soft bounce -> lively flop on terrain!
	if fish_root != null:
		var floor_y: float = ground_y + 0.34
		if _eject_pos.y > floor_y or _eject_vel.y > 0.0:
			_eject_vel.y -= 28.0 * dt
			_eject_pos += _eject_vel * dt
			_eject_rot += _eject_rot_vel * dt
			if _eject_pos.y <= floor_y:
				_eject_pos.y = floor_y
				if not _eject_bounced:
					_eject_bounced = true
					_eject_vel.y = absf(_eject_vel.y) * 0.36
					_eject_vel.x *= 0.45
					_eject_vel.z *= 0.45
					_eject_rot_vel *= 0.45
				else:
					_eject_vel = Vector3.ZERO
			fish_root.global_position = _eject_pos
			fish_root.rotation = _eject_rot
		else:
			var hop: float = absf(sin(_flop_t * 11.5)) * 0.42 * exp(-maxf(0.0, _flop_t - 0.5) * 0.85)
			fish_root.global_position = Vector3(_eject_pos.x, floor_y + hop, _eject_pos.z)
			fish_root.rotation = Vector3(
				sin(_flop_t * 14.0) * 0.36,
				_eject_rot.y + _flop_t * 1.1,
				PI * 0.46 + sin(_flop_t * 19.0) * 0.34
			)
	if fish_tail_pivot != null:
		fish_tail_pivot.rotation.y = sin(_flop_t * 36.0) * 0.78

func get_ejected_fish_pos() -> Vector3:
	return _eject_pos if _crashed else global_position

func trigger_water_splash(intensity: float = 1.0) -> void:
	var s: float = clampf(intensity, 0.45, 1.4)
	_scale_vel += Vector3(2.2 * s, -3.4 * s, 2.0 * s)
	_wobble_pulse = minf(0.13, _wobble_pulse + 0.075 * s)
	if landing_splash_particles:
		landing_splash_particles.restart()
		landing_splash_particles.emitting = true
	if burst_particles:
		burst_particles.restart()
		burst_particles.emitting = true

func trigger_ice_sparkle() -> void:
	_boost_glow = 1.0
	_wobble_pulse = 0.06
	if burst_particles:
		burst_particles.restart()
		burst_particles.emitting = true

func clear_desert_trail() -> void:
	_sand_trail_pts.clear()
	_sand_trail_was_down = false
	if _sand_trail_mesh != null:
		_sand_trail_mesh.clear_surfaces()
	if desert_sand_spray != null:
		desert_sand_spray.emitting = false

func update_desert_trail(dt: float, on_desert_ground: bool, world_pos: Vector3, surf_norm: Vector3, vel: Vector3, speed_kmh: float) -> void:
	if desert_sand_spray != null:
		desert_sand_spray.emitting = on_desert_ground and not _crashed and speed_kmh > 32.0

	# Age existing samples & prune anything > 32m behind or older than 2.2s
	var kept: Array[Dictionary] = []
	for pt in _sand_trail_pts:
		var age: float = float(pt["age"]) + dt
		var ppos: Vector3 = pt["pos"] as Vector3
		if age < 2.2 and ppos.distance_squared_to(world_pos) < 1100.0:
			pt["age"] = age
			kept.append(pt)
	_sand_trail_pts = kept

	if on_desert_ground and not _crashed:
		var nrm: Vector3 = surf_norm.normalized() if surf_norm.length_squared() > 0.01 else Vector3.UP
		# Lift cleanly +0.16m along normal so ribbon NEVER clips into the 3m terrain mesh chord!
		var sample_pos: Vector3 = world_pos + nrm * 0.16
		var need_add: bool = _sand_trail_pts.is_empty() or not _sand_trail_was_down
		if not need_add:
			var prev_p: Vector3 = _sand_trail_pts[_sand_trail_pts.size() - 1]["pos"] as Vector3
			if prev_p.distance_squared_to(sample_pos) >= 0.45:
				need_add = true
		if need_add:
			_sand_trail_pts.append({
				"pos": sample_pos,
				"normal": nrm,
				"age": 0.0,
				"break": not _sand_trail_was_down,
			})
			if _sand_trail_pts.size() > 76:
				_sand_trail_pts.pop_front()
		_sand_trail_was_down = true
	else:
		_sand_trail_was_down = false

	# Rebuild silky-smooth continuous carved Journey sand groove (shared mitered vertices -> ZERO stair-steps!)
	if _sand_trail_mesh == null:
		return
	_sand_trail_mesh.clear_surfaces()
	var npts: int = _sand_trail_pts.size()
	if npts < 2:
		return

	# Precompute smooth averaged lateral right vectors at every vertex so adjacent quads share exact edge positions!
	var rights: Array[Vector3] = []
	rights.resize(npts)
	for i in range(npts):
		var pi: Vector3 = _sand_trail_pts[i]["pos"] as Vector3
		var ni: Vector3 = _sand_trail_pts[i]["normal"] as Vector3
		var tang := Vector3(0.0, 0.0, -1.0)
		var has_prev: bool = i > 0 and not bool(_sand_trail_pts[i]["break"])
		var has_next: bool = i + 1 < npts and not bool(_sand_trail_pts[i + 1]["break"])
		if has_prev and has_next:
			tang = ((_sand_trail_pts[i + 1]["pos"] as Vector3) - (_sand_trail_pts[i - 1]["pos"] as Vector3))
		elif has_next:
			tang = ((_sand_trail_pts[i + 1]["pos"] as Vector3) - pi)
		elif has_prev:
			tang = (pi - (_sand_trail_pts[i - 1]["pos"] as Vector3))
		if tang.length_squared() < 0.0001:
			tang = Vector3(0.0, 0.0, -1.0)
		else:
			tang = tang.normalized()
		var rv: Vector3 = tang.cross(ni)
		rights[i] = rv.normalized() if rv.length_squared() > 0.0001 else Vector3.RIGHT

	var begun: bool = false
	for i in range(npts - 1):
		var a: Dictionary = _sand_trail_pts[i]
		var b: Dictionary = _sand_trail_pts[i + 1]
		if bool(b["break"]):
			continue
		# Smooth taper at both head (newest) and tail (oldest)
		var t_tail_a: float = clampf(1.0 - float(a["age"]) / 2.0, 0.0, 1.0)
		var t_tail_b: float = clampf(1.0 - float(b["age"]) / 2.0, 0.0, 1.0)
		var fa: float = t_tail_a * t_tail_a * (3.0 - 2.0 * t_tail_a)
		var fb: float = t_tail_b * t_tail_b * (3.0 - 2.0 * t_tail_b)
		if fa <= 0.01 and fb <= 0.01:
			continue
		if not begun:
			_sand_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
			begun = true
		var pa: Vector3 = a["pos"] as Vector3
		var pb: Vector3 = b["pos"] as Vector3
		var ra: Vector3 = rights[i]
		var rb: Vector3 = rights[i + 1]

		var wa_in: float = 0.44 * (0.45 + 0.55 * fa)
		var wb_in: float = 0.44 * (0.45 + 0.55 * fb)
		var wa_out: float = 0.98 * (0.45 + 0.55 * fa)
		var wb_out: float = 0.98 * (0.45 + 0.55 * fb)

		# Velvety Journey burnt-terracotta recessed groove fading smoothly into warm sunlit sand
		var col_c_a := Color(0.32, 0.14, 0.06, 0.72 * fa)
		var col_c_b := Color(0.32, 0.14, 0.06, 0.72 * fb)
		var col_m_a := Color(0.56, 0.27, 0.10, 0.30 * fa)
		var col_m_b := Color(0.56, 0.27, 0.10, 0.30 * fb)
		var col_o_a := Color(0.86, 0.56, 0.22, 0.0)
		var col_o_b := Color(0.86, 0.56, 0.22, 0.0)

		var a_lo: Vector3 = pa - ra * wa_out
		var a_li: Vector3 = pa - ra * wa_in
		var a_c: Vector3 = pa
		var a_ri: Vector3 = pa + ra * wa_in
		var a_ro: Vector3 = pa + ra * wa_out

		var b_lo: Vector3 = pb - rb * wb_out
		var b_li: Vector3 = pb - rb * wb_in
		var b_c: Vector3 = pb
		var b_ri: Vector3 = pb + rb * wb_in
		var b_ro: Vector3 = pb + rb * wb_out

		var strips: Array = [
			[a_lo, col_o_a, a_li, col_m_a, b_lo, col_o_b, b_li, col_m_b],
			[a_li, col_m_a, a_c, col_c_a, b_li, col_m_b, b_c, col_c_b],
			[a_c, col_c_a, a_ri, col_m_a, b_c, col_c_b, b_ri, col_m_b],
			[a_ri, col_m_a, a_ro, col_o_a, b_ri, col_m_b, b_ro, col_o_b],
		]
		for st in strips:
			_sand_trail_mesh.surface_set_color(st[1]); _sand_trail_mesh.surface_add_vertex(st[0])
			_sand_trail_mesh.surface_set_color(st[5]); _sand_trail_mesh.surface_add_vertex(st[4])
			_sand_trail_mesh.surface_set_color(st[3]); _sand_trail_mesh.surface_add_vertex(st[2])
			_sand_trail_mesh.surface_set_color(st[3]); _sand_trail_mesh.surface_add_vertex(st[2])
			_sand_trail_mesh.surface_set_color(st[5]); _sand_trail_mesh.surface_add_vertex(st[4])
			_sand_trail_mesh.surface_set_color(st[7]); _sand_trail_mesh.surface_add_vertex(st[6])
	if begun:
		_sand_trail_mesh.surface_end()
