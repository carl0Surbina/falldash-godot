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

	# Sleek Frutiger Aero white gloss material & aqua-blue architectural glass
	var white_mat := StandardMaterial3D.new()
	white_mat.albedo_color = Color(0.96, 0.99, 1.0)
	white_mat.roughness = 0.16
	white_mat.metallic = 0.08
	white_mat.clearcoat_enabled = true

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.05, 0.44, 0.88, 0.92)
	glass_mat.emission_enabled = true
	glass_mat.emission = Color(0.10, 0.56, 0.90)
	glass_mat.emission_energy_multiplier = 0.08
	glass_mat.roughness = 0.06
	glass_mat.metallic = 0.25
	glass_mat.clearcoat_enabled = true
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	# 1. Gleaming turquoise ocean / bay horizon strip (Refs 1 & 4)
	var ocean := MeshInstance3D.new()
	var o_plane := PlaneMesh.new()
	o_plane.size = Vector2(900.0, 260.0)
	ocean.mesh = o_plane
	var o_mat := StandardMaterial3D.new()
	o_mat.albedo_color = Color(0.02, 0.72, 0.94)
	o_mat.emission_enabled = true
	o_mat.emission = Color(0.02, 0.54, 0.84)
	o_mat.emission_energy_multiplier = 0.12
	o_mat.roughness = 0.08
	o_mat.metallic = 0.18
	ocean.material_override = o_mat
	ocean.position = Vector3(0.0, -34.0, -245.0)
	ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_horizon_rig.add_child(ocean)

	# 2. White Glass Geodesic Dome on left coastal hill (Ref 3)
	var dome_base := Node3D.new()
	dome_base.position = Vector3(-62.0, -14.0, -215.0)
	_horizon_rig.add_child(dome_base)

	var dome_glass := MeshInstance3D.new()
	var d_sphere := SphereMesh.new()
	d_sphere.radius = 22.0
	d_sphere.height = 44.0
	d_sphere.radial_segments = 16
	d_sphere.rings = 10
	dome_glass.mesh = d_sphere
	dome_glass.material_override = glass_mat
	dome_glass.scale = Vector3(1.1, 0.82, 1.1)
	dome_base.add_child(dome_glass)

	# Crisp white geodesic ribs framing the glass dome
	var rib_torus := TorusMesh.new()
	rib_torus.inner_radius = 21.7
	rib_torus.outer_radius = 22.5
	rib_torus.rings = 24
	rib_torus.ring_segments = 8
	for ang in [0.0, 45.0, 90.0, 135.0]:
		var rib := MeshInstance3D.new()
		rib.mesh = rib_torus
		rib.material_override = white_mat
		rib.rotation_degrees = Vector3(90.0, ang, 0.0)
		rib.scale = Vector3(1.1, 1.1, 0.82)
		dome_base.add_child(rib)

	# 3. Sleek White-and-Blue-Glass Eco-Towers with sky-rings (Ref 3)
	var tower_specs: Array[Dictionary] = [
		{"x": -12.0, "z": -235.0, "w": 11.0, "h": 54.0, "ring": true},
		{"x": 4.0,   "z": -248.0, "w": 13.0, "h": 68.0, "ring": true},
		{"x": 22.0,  "z": -230.0, "w": 10.0, "h": 44.0, "ring": false},
		{"x": 40.0,  "z": -242.0, "w": 12.0, "h": 58.0, "ring": true},
	]
	for ts in tower_specs:
		var tx: float = float(ts["x"])
		var tz: float = float(ts["z"])
		var tw: float = float(ts["w"])
		var th: float = float(ts["h"])

		var tower := MeshInstance3D.new()
		var t_box := BoxMesh.new()
		t_box.size = Vector3(tw, th, tw)
		tower.mesh = t_box
		tower.material_override = glass_mat
		tower.position = Vector3(tx, -28.0 + th * 0.5, tz)
		_horizon_rig.add_child(tower)

		# Crisp white vertical corner columns + roof cap
		var cap := MeshInstance3D.new()
		var c_box := BoxMesh.new()
		c_box.size = Vector3(tw + 1.6, 2.2, tw + 1.6)
		cap.mesh = c_box
		cap.material_override = white_mat
		cap.position = Vector3(tx, -28.0 + th + 1.1, tz)
		_horizon_rig.add_child(cap)

		if bool(ts["ring"]):
			var sky_ring := MeshInstance3D.new()
			var sr := TorusMesh.new()
			sr.inner_radius = tw * 0.85
			sr.outer_radius = tw * 1.02
			sr.rings = 20
			sr.ring_segments = 8
			sky_ring.mesh = sr
			sky_ring.material_override = white_mat
			sky_ring.position = Vector3(tx, -28.0 + th - 6.0, tz)
			_horizon_rig.add_child(sky_ring)

	# 4. Elevated White Eco-Monorail Bridge curving along the bay (Ref 1)
	var bridge := MeshInstance3D.new()
	var b_box := BoxMesh.new()
	b_box.size = Vector2(1.0, 1.0).x * Vector3(240.0, 2.6, 4.5)
	bridge.mesh = b_box
	bridge.material_override = white_mat
	bridge.position = Vector3(10.0, -18.0, -210.0)
	_horizon_rig.add_child(bridge)

	# 5. Slowly Spinning White Wind Turbines (Ref 1)
	var turbine_positions: Array[Vector3] = [
		Vector3(-92.0, -14.0, -200.0),
		Vector3(78.0,  -12.0, -205.0),
		Vector3(108.0, -16.0, -220.0),
	]
	var mast_mesh := CylinderMesh.new()
	mast_mesh.top_radius = 0.7
	mast_mesh.bottom_radius = 1.4
	mast_mesh.height = 46.0

	var blade_mesh := BoxMesh.new()
	blade_mesh.size = Vector3(1.1, 18.0, 0.45)

	for tp in turbine_positions:
		var mast := MeshInstance3D.new()
		mast.mesh = mast_mesh
		mast.material_override = white_mat
		mast.position = tp + Vector3(0.0, 23.0, 0.0)
		_horizon_rig.add_child(mast)

		var hub := Node3D.new()
		hub.position = tp + Vector3(0.0, 45.0, 1.6)
		_horizon_rig.add_child(hub)

		var nose := MeshInstance3D.new()
		var ns := SphereMesh.new()
		ns.radius = 1.6
		ns.height = 3.2
		nose.mesh = ns
		nose.material_override = white_mat
		hub.add_child(nose)

		for b_idx in range(3):
			var pivot := Node3D.new()
			pivot.rotation_degrees = Vector3(0.0, 0.0, float(b_idx) * 120.0)
			var blade := MeshInstance3D.new()
			blade.mesh = blade_mesh
			blade.material_override = white_mat
			blade.position = Vector3(0.0, 9.0, 0.0)
			pivot.add_child(blade)
			hub.add_child(pivot)

		_turbines.append(hub)

func _build_ambient_bubbles() -> void:
	_bubble_root = Node3D.new()
	add_child(_bubble_root)

	var b_mesh := SphereMesh.new()
	b_mesh.radius = 1.0
	b_mesh.height = 2.0
	b_mesh.radial_segments = 16
	b_mesh.rings = 12

	var rng := RandomNumberGenerator.new()
	rng.seed = 200707
	for i in range(44):
		var mi := MeshInstance3D.new()
		mi.mesh = b_mesh
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/soap_bubble.gdshader")
		mat.set_shader_parameter("tint_shift", rng.randf_range(0.0, TAU))
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var rad: float = rng.randf_range(0.45, 1.45)
		mi.scale = Vector3.ONE * rad
		_bubble_root.add_child(mi)

		_bubbles.append({
			"node": mi,
			"ox": rng.randf_range(-28.0, 28.0),
			"oy": rng.randf_range(2.8, 13.5),
			"oz": rng.randf_range(-78.0, -8.0),
			"phase": rng.randf_range(0.0, TAU),
			"speed": rng.randf_range(0.8, 1.7),
			"radius": rad,
		})

func update_skyline(dt: float, player_pos: Vector3, course_center_x: float) -> void:
	_time += dt
	# Keep eco-skyline gracefully anchored on the far horizon ahead of player
	_horizon_rig.position = Vector3(course_center_x, player_pos.y + 4.0, player_pos.z)

	for i in range(_turbines.size()):
		_turbines[i].rotate_z(dt * (0.65 + float(i) * 0.12))

	# Gently drift ambient iridescent soap bubbles around the player's corridor
	for b in _bubbles:
		var node := b["node"] as MeshInstance3D
		var ph: float = float(b["phase"])
		var sp: float = float(b["speed"])
		var bx: float = course_center_x + float(b["ox"]) + sin(_time * sp + ph) * 1.4
		var by: float = player_pos.y + float(b["oy"]) + cos(_time * sp * 0.8 + ph) * 0.9
		var bz: float = player_pos.z + float(b["oz"])
		var base_r: float = float(b["radius"])

		# Camera clearance: an ambient bubble must never photobomb right in front of the lens.
		# Keep bubbles >= ~15 m from the camera; fade + shrink them out between 15 m and 11 m,
		# and push any bubble still inside that zone sideways out of the sightline.
		var cam := get_viewport().get_camera_3d()
		var cam_pos: Vector3 = cam.global_position if cam != null else player_pos + Vector3(0.0, 5.2, 11.4)
		var bp := Vector3(bx, by, bz)
		var d_cam: float = bp.distance_to(cam_pos)
		var d_player: float = bp.distance_to(player_pos)
		var vis: float = smoothstep(11.0, 15.5, d_cam)
		if d_player < 12.0:
			vis = minf(vis, smoothstep(6.0, 12.0, d_player))
		# Behind or beside the camera (not ahead in view) also gets cleared if close
		if cam != null:
			var fwd: Vector3 = -cam.global_transform.basis.z
			var to_b: Vector3 = bp - cam_pos
			if to_b.dot(fwd) < 0.0 and d_cam < 18.0:
				vis = 0.0
		if d_cam < 15.5:
			# Push sideways away from the camera's forward sightline
			var side: Vector3 = (bp - cam_pos)
			side.y = 0.0
			if cam != null:
				var f2: Vector3 = -cam.global_transform.basis.z
				f2.y = 0.0
				side = side - f2.normalized() * side.dot(f2.normalized())
			if side.length() < 0.01:
				side = Vector3(1.0, 0.0, 0.0)
			bp += side.normalized() * (15.5 - d_cam) * 0.6
		node.global_position = bp
		node.visible = vis > 0.02
		node.scale = Vector3.ONE * base_r * maxf(vis, 0.001)
