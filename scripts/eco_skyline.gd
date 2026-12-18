class_name EcoSkyline
extends Node3D

var _horizon_rig: Node3D
var _turbines: Array[Node3D] = []
var _bubbles: Array[Dictionary] = []
var _bubble_root: Node3D
var _time: float = 0.0

func _ready() -> void:
	_build_horizon_landmarks()
	_build_ambient_bubbles()

func _build_horizon_landmarks() -> void:
	_horizon_rig = Node3D.new()
	add_child(_horizon_rig)

	# Softly mist-tinted Frutiger Aero architectural white & glossy aqua glass
	var white_mat := StandardMaterial3D.new()
	white_mat.albedo_color = Color(0.92, 0.98, 1.0)
	white_mat.roughness = 0.22
	white_mat.metallic = 0.08

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.28, 0.76, 0.96, 0.86)
	glass_mat.emission_enabled = true
	glass_mat.emission = Color(0.32, 0.78, 0.96)
	glass_mat.emission_energy_multiplier = 0.18
	glass_mat.roughness = 0.08
	glass_mat.metallic = 0.22
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	# 1. Shimmering distant turquoise bay on the far horizon (~780m ahead)
	var ocean := MeshInstance3D.new()
	var o_plane := PlaneMesh.new()
	o_plane.size = Vector2(2200.0, 520.0)
	ocean.mesh = o_plane
	var o_mat := StandardMaterial3D.new()
	o_mat.albedo_color = Color(0.22, 0.82, 0.96)
	o_mat.emission_enabled = true
	o_mat.emission = Color(0.24, 0.76, 0.92)
	o_mat.emission_energy_multiplier = 0.16
	o_mat.roughness = 0.10
	o_mat.metallic = 0.16
	ocean.material_override = o_mat
	ocean.position = Vector3(0.0, -96.0, -820.0)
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
	for i in range(32):
		var mi := MeshInstance3D.new()
		mi.mesh = b_mesh
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/soap_bubble.gdshader")
		mat.set_shader_parameter("tint_shift", rng.randf_range(0.0, TAU))
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var rad: float = rng.randf_range(0.42, 1.25)
		mi.scale = Vector3.ONE * rad
		_bubble_root.add_child(mi)

		_bubbles.append({
			"node": mi,
			"ox": rng.randf_range(-32.0, 32.0),
			"oy": rng.randf_range(4.2, 16.0),
			"oz": rng.randf_range(-92.0, -18.0),
			"phase": rng.randf_range(0.0, TAU),
			"speed": rng.randf_range(0.7, 1.5),
			"radius": rad,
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
		node.global_position = bp
		node.visible = vis > 0.03
		node.scale = Vector3.ONE * base_r * maxf(vis, 0.001)
