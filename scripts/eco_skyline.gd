class_name EcoSkyline
extends Node3D

var _horizon_rig: Node3D
var _turbines: Array[Node3D] = []
var _bubbles: Array[Dictionary] = []
var _bubble_root: Node3D
var _airbus: Node3D
var _airbus_t: float = 0.0
var _airbus_interval: float = 30.0
var _airbus_active: bool = false
var _airbus_dir: float = 1.0
var _butterflies: Array[Dictionary] = []
var _time: float = 0.0

func _ready() -> void:
	_build_horizon_landmarks()
	_build_ambient_bubbles()
	_build_airbus_jet()
	_build_butterflies()

func _build_horizon_landmarks() -> void:
	_horizon_rig = Node3D.new()
	add_child(_horizon_rig)

	# Softly mist-tinted Frutiger Aero architectural white & glossy aqua glass
	var white_mat := StandardMaterial3D.new()
	white_mat.albedo_color = Color(0.92, 0.98, 1.0)
	white_mat.roughness = 0.22
	white_mat.metallic = 0.08
	white_mat.disable_fog = true

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.28, 0.76, 0.96, 0.86)
	glass_mat.emission_enabled = true
	glass_mat.disable_fog = true
	glass_mat.emission = Color(0.32, 0.78, 0.96)
	glass_mat.emission_energy_multiplier = 0.18
	glass_mat.roughness = 0.08
	glass_mat.metallic = 0.22
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	# 1. Shimmering distant turquoise bay on the far horizon (~780m ahead) with soft feathered alpha edges (ZERO hard cutoff!)
	var ocean := MeshInstance3D.new()
	var o_plane := PlaneMesh.new()
	o_plane.size = Vector2(3200.0, 620.0)
	ocean.mesh = o_plane
	var o_shader := Shader.new()
	o_shader.code = "shader_type spatial;\nrender_mode unshaded, fog_disabled, depth_draw_never, cull_disabled;\nvoid fragment() {\n\tfloat edge_z = smoothstep(0.0, 0.30, UV.y) * smoothstep(1.0, 0.68, UV.y);\n\tfloat edge_x = smoothstep(0.0, 0.15, UV.x) * smoothstep(1.0, 0.85, UV.x);\n\tfloat shimmer = 0.92 + 0.08 * sin(UV.x * 48.0 + TIME * 0.9) * cos(UV.y * 22.0 - TIME * 0.7);\n\tvec3 col = mix(vec3(0.46, 0.88, 0.98), vec3(0.22, 0.80, 0.96), smoothstep(0.15, 0.65, UV.y)) * shimmer;\n\tALBEDO = col;\n\tALPHA = edge_z * edge_x * 0.78;\n}\n"
	var o_mat := ShaderMaterial.new()
	o_mat.shader = o_shader
	ocean.material_override = o_mat
	ocean.position = Vector3(0.0, -104.0, -830.0)
	ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_horizon_rig.add_child(ocean)

	# 2. Sleek Tapered Frutiger Aero Glass-and-White Spires on the far horizon (~740-860m ahead)
	var spire_specs: Array[Dictionary] = [
		{"x": -115.0, "z": -790.0, "r_bot": 12.0, "r_top": 6.5,  "h": 115.0, "ribs": 4},
		{"x": -52.0,  "z": -825.0, "r_bot": 15.0, "r_top": 7.5,  "h": 155.0, "ribs": 5},
		{"x": 12.0,   "z": -850.0, "r_bot": 18.0, "r_top": 8.0,  "h": 195.0, "ribs": 6},
		{"x": 74.0,   "z": -815.0, "r_bot": 14.0, "r_top": 7.0,  "h": 142.0, "ribs": 5},
		{"x": 136.0,  "z": -785.0, "r_bot": 11.5, "r_top": 6.0,  "h": 108.0, "ribs": 4},
	]

	for sp in spire_specs:
		var sx: float = float(sp["x"])
		var sz: float = float(sp["z"])
		var rb: float = float(sp["r_bot"])
		var rt: float = float(sp["r_top"])
		var sh: float = float(sp["h"])
		var base_y: float = -96.0

		# Tapered curved glass tower core
		var cyl := CylinderMesh.new()
		cyl.bottom_radius = rb
		cyl.top_radius = rt
		cyl.height = sh
		cyl.radial_segments = 16
		var tower := MeshInstance3D.new()
		tower.mesh = cyl
		tower.material_override = glass_mat
		tower.position = Vector3(sx, base_y + sh * 0.5, sz)
		tower.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_horizon_rig.add_child(tower)

		# Crisp white curved architectural floor ribs along the spire
		var n_ribs: int = int(sp["ribs"])
		for ri in range(1, n_ribs + 1):
			var frac: float = float(ri) / float(n_ribs + 1)
			var ry: float = base_y + sh * frac
			var rr: float = lerpf(rb, rt, frac) + 1.2
			var ring := TorusMesh.new()
			ring.inner_radius = maxf(2.0, rr - 1.1)
			ring.outer_radius = rr + 0.8
			ring.rings = 18
			ring.ring_segments = 6
			var rmi := MeshInstance3D.new()
			rmi.mesh = ring
			rmi.material_override = white_mat
			rmi.position = Vector3(sx, ry, sz)
			rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_horizon_rig.add_child(rmi)

		# Slender white rooftop spire needle
		var needle_m := CylinderMesh.new()
		needle_m.bottom_radius = rt * 0.35
		needle_m.top_radius = 0.4
		needle_m.height = 36.0
		needle_m.radial_segments = 8
		var needle := MeshInstance3D.new()
		needle.mesh = needle_m
		needle.material_override = white_mat
		needle.position = Vector3(sx, base_y + sh + 18.0, sz)
		needle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_horizon_rig.add_child(needle)

	# 3. Delicate Distant White Wind Turbines framing the far coastal hills
	var turbine_positions: Array[Vector3] = [
		Vector3(-230.0, -76.0, -740.0),
		Vector3(215.0,  -72.0, -750.0),
		Vector3(275.0,  -78.0, -790.0),
	]
	var mast_mesh := CylinderMesh.new()
	mast_mesh.top_radius = 1.2
	mast_mesh.bottom_radius = 2.6
	mast_mesh.height = 95.0
	mast_mesh.radial_segments = 10

	var blade_mesh := BoxMesh.new()
	blade_mesh.size = Vector3(2.2, 36.0, 0.9)

	for tp in turbine_positions:
		var mast := MeshInstance3D.new()
		mast.mesh = mast_mesh
		mast.material_override = white_mat
		mast.position = tp + Vector3(0.0, 47.5, 0.0)
		mast.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_horizon_rig.add_child(mast)

		var hub := Node3D.new()
		hub.position = tp + Vector3(0.0, 94.0, 3.0)
		_horizon_rig.add_child(hub)

		for b_idx in range(3):
			var pivot := Node3D.new()
			pivot.rotation_degrees = Vector3(0.0, 0.0, float(b_idx) * 120.0)
			var blade := MeshInstance3D.new()
			blade.mesh = blade_mesh
			blade.material_override = white_mat
			blade.position = Vector3(0.0, 18.0, 0.0)
			blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pivot.add_child(blade)
			hub.add_child(pivot)

		_turbines.append(hub)

	# 2b. Bright sunlit Frutiger Aero cumulus clouds & floating translucent crystal eco-globes on the horizon!
	var cloud_mat := StandardMaterial3D.new()
	cloud_mat.albedo_color = Color(0.98, 0.99, 1.0, 0.92)
	cloud_mat.emission_enabled = true
	cloud_mat.disable_fog = true
	cloud_mat.emission = Color(0.92, 0.97, 1.0)
	cloud_mat.emission_energy_multiplier = 0.32
	cloud_mat.roughness = 0.95
	var cloud_sp := SphereMesh.new()
	cloud_sp.radial_segments = 10
	cloud_sp.rings = 6
	var cloud_clusters: Array = [
		Vector3(-190.0, 72.0, -760.0),
		Vector3(-75.0, 96.0, -820.0),
		Vector3(85.0, 88.0, -800.0),
		Vector3(210.0, 68.0, -740.0),
	]
	for cc in cloud_clusters:
		for pf in range(4):
			var cm := MeshInstance3D.new()
			cm.mesh = cloud_sp
			cm.material_override = cloud_mat
			cm.position = cc + Vector3((float(pf) - 1.5) * 26.0, sin(float(pf) * 1.4) * 9.0, cos(float(pf)) * 8.0)
			cm.scale = Vector3(36.0 + float(pf % 2) * 12.0, 18.0 + float(pf % 3) * 5.0, 22.0)
			cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_horizon_rig.add_child(cm)

	# Subtle translucent floating crystal eco-globes beside the skyline
	var globe_sp := SphereMesh.new()
	globe_sp.radius = 18.0
	globe_sp.height = 36.0
	globe_sp.radial_segments = 14
	globe_sp.rings = 10
	var globe_mat := ShaderMaterial.new()
	globe_mat.shader = load("res://shaders/soap_bubble.gdshader")
	globe_mat.set_shader_parameter("tint_shift", 0.6)
	for gx in [-165.0, 175.0]:
		var gl := MeshInstance3D.new()
		gl.mesh = globe_sp
		gl.material_override = globe_mat
		gl.position = Vector3(gx, 42.0, -770.0)
		gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_horizon_rig.add_child(gl)


func _build_ambient_bubbles() -> void:
	_bubble_root = Node3D.new()
	add_child(_bubble_root)

	var b_mesh := SphereMesh.new()
	b_mesh.radius = 1.0
	b_mesh.height = 2.0
	b_mesh.radial_segments = 14
	b_mesh.rings = 10

	var rng := RandomNumberGenerator.new()
	rng.seed = 200707
	# Rarer magical sky-fish bubbles (~2 rare fish-globes + 8 subtle clear soap bubbles, never cluttered!)
	for i in range(10):
		var mi := MeshInstance3D.new()
		mi.mesh = b_mesh
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/soap_bubble.gdshader")
		mat.set_shader_parameter("tint_shift", rng.randf_range(0.0, TAU))
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var is_fish: bool = (i == 0 or i == 5)
		var rad: float = rng.randf_range(0.95, 1.38) if is_fish else rng.randf_range(0.38, 0.85)
		mi.scale = Vector3.ONE * rad
		if is_fish:
			var fish_cols: Array = [
				[Color(1.0, 0.44, 0.06), Color(1.0, 0.96, 0.92)],
				[Color(0.12, 0.56, 0.98), Color(1.0, 0.86, 0.14)],
			]
			var fc: Array = fish_cols[0 if i == 0 else 1]
			var tf := _make_mini_tropical_fish(fc[0], fc[1])
			tf.rotation.y = rng.randf_range(-0.9, 0.9)
			mi.add_child(tf)
		_bubble_root.add_child(mi)

		_bubbles.append({
			"node": mi,
			"ox": rng.randf_range(-38.0, 38.0),
			"oy": rng.randf_range(6.5, 19.0),
			"oz": rng.randf_range(-115.0, -32.0),
			"phase": rng.randf_range(0.0, TAU),
			"speed": rng.randf_range(0.55, 1.15),
			"radius": rad,
			"is_fish": is_fish,
			"chunk_gate": i * 3,
		})

func update_skyline(dt: float, player_pos: Vector3, course_center_x: float) -> void:
	_time += dt
	# Keep eco-skyline gracefully anchored on the far misty horizon ahead of player
	_horizon_rig.position = Vector3(course_center_x, player_pos.y + 6.0, player_pos.z)

	for i in range(_turbines.size()):
		_turbines[i].rotate_z(dt * (0.55 + float(i) * 0.10))

	var cam := get_viewport().get_camera_3d()
	var cam_pos: Vector3 = cam.global_position if cam != null else player_pos + Vector3(0.0, 5.2, 11.4)

	for b in _bubbles:
		var node := b["node"] as MeshInstance3D
		var ph: float = float(b["phase"])
		var sp: float = float(b["speed"])
		var bx: float = course_center_x + float(b["ox"]) + sin(_time * sp + ph) * 1.4
		var by: float = player_pos.y + float(b["oy"]) + cos(_time * sp * 0.8 + ph) * 0.9
		var bz: float = player_pos.z + float(b["oz"])
		var base_r: float = float(b["radius"])

		var bp := Vector3(bx, by, bz)
		var d_cam: float = bp.distance_to(cam_pos)
		var d_player: float = bp.distance_to(player_pos)
		var vis: float = smoothstep(12.0, 17.0, d_cam)
		if d_player < 13.0:
			vis = minf(vis, smoothstep(7.0, 13.0, d_player))
		if bool(b.get("is_fish", false)):
			var chunk_num: int = int(floor(maxf(0.0, -player_pos.z) / 56.0))
			var gate: int = int(b.get("chunk_gate", 0))
			if ((chunk_num + gate) % 6) != 0:
				vis = 0.0
		node.global_position = bp
		node.visible = vis > 0.03
		node.scale = Vector3.ONE * base_r * maxf(vis, 0.001)



	# Update high-altitude Frutiger Aero Airbus jet (glides across the high blue sky every ~25-38s!)
	if _airbus != null:
		_airbus_t += dt
		if not _airbus_active:
			if _airbus_t >= _airbus_interval:
				_airbus_active = true
				_airbus_t = 0.0
				_airbus_dir = 1.0 if (randi() % 2 == 0) else -1.0
				_airbus.visible = true
		else:
			var dur: float = 22.0
			var u: float = _airbus_t / dur
			if u >= 1.0:
				_airbus_active = false
				_airbus_t = 0.0
				_airbus_interval = randf_range(26.0, 38.0)
				_airbus.visible = false
			else:
				var ax: float = course_center_x + lerpf(-260.0, 260.0, u) * _airbus_dir
				var ay: float = player_pos.y + 88.0 + sin(u * PI) * 8.0
				var az: float = player_pos.z - 285.0
				_airbus.global_position = Vector3(ax, ay, az)
				_airbus.rotation = Vector3(0.04, PI * 0.5 if _airbus_dir > 0.0 else -PI * 0.5, -0.05 * _airbus_dir)

	# Update recycled pool of 4 pastel/aqua butterflies fluttering rarely over sunlit meadow patches!
	for bf in _butterflies:
		var bnode := bf["node"] as Node3D
		var wl := bf["wl"] as Node3D
		var wr := bf["wr"] as Node3D
		var ph: float = float(bf["phase"])
		var flap: float = sin(_time * 16.0 + ph) * 0.92
		wl.rotation.z = flap
		wr.rotation.z = -flap
		var chunk_num: int = int(floor(maxf(0.0, -player_pos.z) / 56.0))
		var show_bf: bool = ((chunk_num + int(bf["gate"])) % 4) == 0
		bnode.visible = show_bf
		if show_bf:
			var fx: float = course_center_x + float(bf["ox"]) + sin(_time * 1.3 + ph) * 3.8
			var fy: float = player_pos.y + float(bf["oy"]) + sin(_time * 2.8 + ph) * 0.65
			var fz: float = player_pos.z + float(bf["oz"]) + cos(_time * 0.9 + ph) * 2.5
			bnode.global_position = Vector3(fx, fy, fz)
			bnode.rotation.y = sin(_time * 1.1 + ph) * 0.8


func _build_airbus_jet() -> void:
	# Real CC0 passenger airliner (OpenGameArt "Jet airplane" by weirdybeardyman) with a
	# Frutiger Aero white + sky-blue + emerald livery, plus soft twin contrail ribbons.
	_airbus = Node3D.new()
	_airbus.name = "FrutigerAirbusJet"
	_airbus.visible = false
	add_child(_airbus)

	var jet_path := "res://assets/models/airliner_jet.glb"
	if ResourceLoader.exists(jet_path):
		var ps := load(jet_path) as PackedScene
		if ps != null:
			var jet := ps.instantiate() as Node3D
			jet.name = "AirlinerModel"
			# Model length ~19.9 along Z, nose toward +Z. Scale for high-altitude readability.
			jet.scale = Vector3.ONE * 1.55
			_airbus.add_child(jet)
			_brighten_jet(jet)

	# Soft translucent twin white contrail ribbons trailing cleanly behind the wings (-Z)!
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(1.0, 1.0, 1.0, 0.46)
	cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var trail_m := QuadMesh.new()
	trail_m.size = Vector2(1.3, 78.0)
	trail_m.orientation = PlaneMesh.FACE_Y
	for side in [-1.0, 1.0]:
		var tr := MeshInstance3D.new()
		tr.mesh = trail_m
		tr.position = Vector3(side * 4.6, -0.6, -52.0)
		tr.material_override = cmat
		tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_airbus.add_child(tr)

	# Start first pass after ~12s so players enjoy seeing it early!
	_airbus_interval = 12.0


func _brighten_jet(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.mesh:
			for s in range(mi.mesh.get_surface_count()):
				var mat := mi.get_active_material(s)
				if mat is BaseMaterial3D:
					var dup := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
					dup.metallic = 0.0
					dup.roughness = 0.55
					dup.emission_enabled = true
					if dup.albedo_texture != null:
						dup.emission_texture = dup.albedo_texture
						dup.emission = Color(1, 1, 1)
					else:
						dup.emission = dup.albedo_color
					dup.emission_energy_multiplier = 0.28
					mi.set_surface_override_material(s, dup)
	for c in node.get_children():
		_brighten_jet(c)


func _build_butterflies() -> void:
	# Recycled pool of 4 lightweight pastel/aqua fluttering butterflies!
	var cols := [
		Color(0.50, 0.92, 1.0),
		Color(0.32, 0.96, 0.86),
		Color(1.0, 0.92, 0.42),
		Color(0.76, 0.86, 1.0),
	]
	var wing_q := QuadMesh.new()
	wing_q.size = Vector2(0.36, 0.28)
	wing_q.orientation = PlaneMesh.FACE_Y
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in range(4):
		var root := Node3D.new()
		root.visible = false
		add_child(root)
		var wmat := StandardMaterial3D.new()
		wmat.albedo_color = cols[i % cols.size()]
		wmat.emission_enabled = true
		wmat.emission = cols[i % cols.size()]
		wmat.emission_energy_multiplier = 0.45
		wmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		wmat.roughness = 0.35

		var wl := Node3D.new()
		var ml := MeshInstance3D.new()
		ml.mesh = wing_q
		ml.position = Vector3(-0.18, 0.0, 0.0)
		ml.material_override = wmat
		ml.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wl.add_child(ml)
		root.add_child(wl)

		var wr := Node3D.new()
		var mr := MeshInstance3D.new()
		mr.mesh = wing_q
		mr.position = Vector3(0.18, 0.0, 0.0)
		mr.material_override = wmat
		mr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wr.add_child(mr)
		root.add_child(wr)

		_butterflies.append({
			"node": root,
			"wl": wl,
			"wr": wr,
			"ox": rng.randf_range(-16.0, 16.0),
			"oy": rng.randf_range(1.6, 4.2),
			"oz": rng.randf_range(-38.0, -14.0),
			"phase": rng.randf_range(0.0, TAU),
			"gate": i,
		})


func _make_mini_tropical_fish(col_body: Color, col_fin: Color) -> Node3D:
	var root := Node3D.new()
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = col_body
	bmat.emission_enabled = true
	bmat.emission = col_body
	bmat.emission_energy_multiplier = 0.35
	bmat.roughness = 0.25

	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = col_fin
	fmat.emission_enabled = true
	fmat.emission = col_fin
	fmat.emission_energy_multiplier = 0.30
	fmat.roughness = 0.3

	var body := MeshInstance3D.new()
	var bsp := SphereMesh.new()
	bsp.radius = 0.24
	bsp.height = 0.36
	bsp.radial_segments = 8
	bsp.rings = 5
	body.mesh = bsp
	body.scale = Vector3(0.55, 0.85, 1.45)
	body.material_override = bmat
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(body)

	var tail := MeshInstance3D.new()
	var tp := PrismMesh.new()
	tp.size = Vector3(0.08, 0.30, 0.26)
	tail.mesh = tp
	tail.material_override = fmat
	tail.position = Vector3(0.0, 0.0, 0.36)
	tail.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(tail)
	return root
