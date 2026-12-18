class_name TerrainCourse
extends Node3D

const CHUNK_LEN: float = 48.0
const STEP_X: float = 3.5
const STEP_Z: float = 3.0
const CELLS_X: int = 64
const CELLS_Z: int = 16
const POOL_CHUNKS: int = 13

var course_length: float = 1200.0
var finish_z: float = -1200.0
var stage_seed: int = 3918

var _grass_mat: ShaderMaterial
var _water_mat: ShaderMaterial
var _ring_mat: ShaderMaterial
var _coin_mat: StandardMaterial3D
var _pole_mat: StandardMaterial3D
var _chunks: Array[Dictionary] = []

var _knolls: Array[Dictionary] = []
var water_pools: Array[Dictionary] = []
var rideables: Array[Dictionary] = []
var boost_rings: Array[Dictionary] = []
var coins: Array[Dictionary] = []

var _props_root: Node3D
var _water_root: Node3D
var _rings_root: Node3D
var _coins_root: Node3D
var _finish_root: Node3D

var _tree_scenes: Array[PackedScene] = []
var _rock_scenes: Array[PackedScene] = []
var _coin_mesh: Mesh

func _ready() -> void:
	_init_materials_and_assets()
	_init_containers()
	_init_chunk_pool()

func _init_materials_and_assets() -> void:
	_grass_mat = ShaderMaterial.new()
	_grass_mat.shader = load("res://shaders/frutiger_grass.gdshader")
	_grass_mat.set_shader_parameter("grass_albedo", load("res://assets/textures/grass_color.jpg"))
	_grass_mat.set_shader_parameter("grass_normal", load("res://assets/textures/grass_normal.jpg"))

	_water_mat = ShaderMaterial.new()
	_water_mat.shader = load("res://shaders/water_pool.gdshader")

	_ring_mat = ShaderMaterial.new()
	_ring_mat.shader = load("res://shaders/boost_ring.gdshader")

	_coin_mat = StandardMaterial3D.new()
	_coin_mat.albedo_color = Color(1.0, 0.78, 0.12)
	_coin_mat.emission_enabled = true
	_coin_mat.emission = Color(1.0, 0.80, 0.22)
	_coin_mat.emission_energy_multiplier = 0.35
	_coin_mat.metallic = 0.65
	_coin_mat.roughness = 0.14
	_coin_mat.clearcoat_enabled = true

	_pole_mat = StandardMaterial3D.new()
	_pole_mat.albedo_color = Color(0.92, 0.99, 1.0)
	_pole_mat.emission_enabled = true
	_pole_mat.emission = Color(0.35, 0.90, 1.0)
	_pole_mat.emission_energy_multiplier = 0.45
	_pole_mat.roughness = 0.15
	_pole_mat.metallic = 0.2

	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.62
	cyl.bottom_radius = 0.62
	cyl.height = 0.22
	cyl.radial_segments = 16
	_coin_mesh = cyl

	for p in [
		"res://assets/models/CommonTree_1.gltf",
		"res://assets/models/CommonTree_3.gltf",
		"res://assets/models/Pine_1.gltf",
	]:
		if ResourceLoader.exists(p):
			var s := load(p) as PackedScene
			if s:
				_tree_scenes.append(s)

	for p in [
		"res://assets/models/Rock_Medium_1.gltf",
		"res://assets/models/Rock_Medium_2.gltf",
		"res://assets/models/Rock_Medium_3.gltf",
	]:
		if ResourceLoader.exists(p):
			var s := load(p) as PackedScene
			if s:
				_rock_scenes.append(s)

func _init_containers() -> void:
	_water_root = Node3D.new()
	add_child(_water_root)
	_props_root = Node3D.new()
	add_child(_props_root)
	_rings_root = Node3D.new()
	add_child(_rings_root)
	_coins_root = Node3D.new()
	add_child(_coins_root)
	_finish_root = Node3D.new()
	add_child(_finish_root)

func _init_chunk_pool() -> void:
	for i in range(POOL_CHUNKS):
		var mi := MeshInstance3D.new()
		mi.material_override = _grass_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_chunks.append({"node": mi, "index": -999999})

func build_stage(stage_num: int) -> void:
	stage_seed = (stage_num * 1664525 + 1013904223) & 0x7fffffff
	course_length = 1150.0 + 160.0 * float(mini(stage_num - 1, 8))
	finish_z = -course_length

	_clear_children(_water_root)
	_clear_children(_props_root)
	_clear_children(_rings_root)
	_clear_children(_coins_root)
	_clear_children(_finish_root)

	_knolls.clear()
	water_pools.clear()
	rideables.clear()
	boost_rings.clear()
	coins.clear()

	for c in _chunks:
		c["index"] = -999999

	var rng := RandomNumberGenerator.new()
	rng.seed = stage_seed

	_build_knolls(rng)
	# Order matters: water pools BEFORE props so zero trees/rocks ever overlap water!
	_build_water_pools(rng)
	_build_boost_rings(rng)
	_build_props(rng)
	_build_coin_formations(rng)
	_build_finish_gate()
	update_chunks(0.0)

func _clear_children(parent: Node) -> void:
	for child in parent.get_children():
		child.queue_free()

func center_x(d: float) -> float:
	return sin(d * 0.0085 + float(stage_seed % 37) * 0.17) * 14.0 + cos(d * 0.0038) * 9.0

func _build_knolls(rng: RandomNumberGenerator) -> void:
	var d: float = 45.0
	while d < course_length + 140.0:
		var cx: float = center_x(d) + rng.randf_range(-26.0, 26.0)
		var rx: float = rng.randf_range(16.0, 34.0)
		var rz: float = rng.randf_range(18.0, 38.0)
		var amp: float = rng.randf_range(3.2, 7.6) * (1.0 if rng.randf() > 0.25 else -0.65)
		_knolls.append({"x": cx, "z": -d, "rx": rx, "rz": rz, "amp": amp})
		d += rng.randf_range(38.0, 68.0)

func height_at(x: float, z: float) -> float:
	var d: float = -z
	# Smooth downhill macro slope + Haste-style asymmetric rolling swells
	var base_drop: float = -d * 0.115
	var wave1: float = sin(d * 0.048 + 0.6) * 5.8 + sin(d * 0.096 + 1.2) * 1.65
	var wave2: float = cos(d * 0.023 - 0.4) * 4.4
	var lateral_dx: float = x - center_x(d)
	# Gentle valley bowl keeping player centered naturally + side rolling hills
	var bowl: float = minf(18.0, (lateral_dx * lateral_dx) * 0.0028)
	var cross_roll: float = sin(x * 0.055 + d * 0.018) * 2.1 + cos(x * 0.032 - d * 0.026) * 1.6

	var h: float = base_drop + wave1 + wave2 + bowl + cross_roll

	# Add nearby deterministic domes/knolls
	for k in _knolls:
		var dz: float = z - float(k["z"])
		if absf(dz) > float(k["rz"]) * 1.6:
			continue
		var dx: float = x - float(k["x"])
		if absf(dx) > float(k["rx"]) * 1.6:
			continue
		var nx: float = dx / float(k["rx"])
		var nz: float = dz / float(k["rz"])
		var r2: float = nx * nx + nz * nz
		if r2 < 2.2:
			h += float(k["amp"]) * exp(-r2 * 1.65)

	# Keep spawn runway smooth for first 28m
	if d < 28.0:
		var blend: float = clampf(d / 28.0, 0.0, 1.0)
		var smooth_b: float = blend * blend * (3.0 - 2.0 * blend)
		h = lerpf(-d * 0.08, h, smooth_b)
	return h

func slope_at(x: float, z: float) -> float:
	# Slope along forward direction (-Z): positive = uphill, negative = downhill
	var eps: float = 0.75
	var h_ahead: float = height_at(x, z - eps)
	var h_behind: float = height_at(x, z + eps)
	return (h_ahead - h_behind) / (2.0 * eps)

func normal_at(x: float, z: float) -> Vector3:
	var eps: float = 0.85
	var hx: float = height_at(x + eps, z) - height_at(x - eps, z)
	var hz: float = height_at(x, z + eps) - height_at(x, z - eps)
	return Vector3(-hx, 2.0 * eps, -hz).normalized()

func update_chunks(player_z: float) -> void:
	var player_chunk: int = int(floor(-player_z / CHUNK_LEN))
	var start_idx: int = player_chunk - 2
	var needed: Array[int] = []
	for i in range(POOL_CHUNKS):
		needed.append(start_idx + i)

	var reused: Dictionary = {}
	for c in _chunks:
		var idx: int = int(c["index"])
		if idx in needed:
			reused[idx] = true

	for idx in needed:
		if reused.has(idx):
			continue
		# Find a free/out-of-range chunk to recycle
		for c in _chunks:
			var cur_idx: int = int(c["index"])
			if not (cur_idx in needed):
				_rebuild_chunk_mesh(c["node"] as MeshInstance3D, idx)
				c["index"] = idx
				break

func _rebuild_chunk_mesh(mi: MeshInstance3D, chunk_idx: int) -> void:
	var z_start: float = -float(chunk_idx) * CHUNK_LEN
	var d_mid: float = float(chunk_idx) * CHUNK_LEN + CHUNK_LEN * 0.5
	var x_origin: float = center_x(d_mid) - float(CELLS_X) * STEP_X * 0.5

	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	var vx_count: int = CELLS_X + 1
	var vz_count: int = CELLS_Z + 1
	verts.resize(vx_count * vz_count)
	norms.resize(vx_count * vz_count)
	uvs.resize(vx_count * vz_count)

	for iz in range(vz_count):
		var wz: float = z_start - float(iz) * STEP_Z
		for ix in range(vx_count):
			var wx: float = x_origin + float(ix) * STEP_X
			var wy: float = height_at(wx, wz)
			var vi: int = iz * vx_count + ix
			verts[vi] = Vector3(wx, wy, wz)
			norms[vi] = normal_at(wx, wz)
			uvs[vi] = Vector2(wx * 0.08, wz * 0.08)

	indices.resize(CELLS_X * CELLS_Z * 6)
	var ii: int = 0
	for iz in range(CELLS_Z):
		for ix in range(CELLS_X):
			var a: int = iz * vx_count + ix
			var b: int = a + 1
			var c: int = a + vx_count
			var d: int = c + 1
			# Godot CW winding for +Y up front-facing triangles
			indices[ii] = a
			indices[ii + 1] = c
			indices[ii + 2] = b
			indices[ii + 3] = b
			indices[ii + 4] = c
			indices[ii + 5] = d
			ii += 6

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mi.mesh = mesh

func _build_water_pools(rng: RandomNumberGenerator) -> void:
	var d: float = 110.0
	while d < course_length - 120.0:
		# Place water pools in gentle valleys / downhill basins
		var cx: float = center_x(d) + rng.randf_range(-10.0, 10.0)
		var wz: float = -d
		var rx: float = rng.randf_range(9.5, 14.5)
		var rz: float = rng.randf_range(16.0, 26.0)
		water_pools.append({"x": cx, "z": wz, "rx": rx, "rz": rz})
		_spawn_conforming_water_mesh(cx, wz, rx, rz)
		d += rng.randf_range(155.0, 225.0)

func _spawn_conforming_water_mesh(cx: float, cz: float, rx: float, rz: float) -> void:
	# Subdivided terrain-conforming grid so water hugs the hills cleanly (no bowtie clipping!)
	var seg_x: int = 16
	var seg_z: int = 20
	var vx_count: int = seg_x + 1
	var vz_count: int = seg_z + 1

	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	verts.resize(vx_count * vz_count)
	norms.resize(vx_count * vz_count)
	uvs.resize(vx_count * vz_count)

	for iz in range(vz_count):
		var v: float = float(iz) / float(seg_z)
		var wz: float = cz + (v * 2.0 - 1.0) * rz
		for ix in range(vx_count):
			var u: float = float(ix) / float(seg_x)
			var wx: float = cx + (u * 2.0 - 1.0) * rx
			var wy: float = height_at(wx, wz) + 0.26
			var vi: int = iz * vx_count + ix
			verts[vi] = Vector3(wx, wy, wz)
			norms[vi] = normal_at(wx, wz)
			uvs[vi] = Vector2(u, v)

	indices.resize(seg_x * seg_z * 6)
	var ii: int = 0
	for iz in range(seg_z):
		for ix in range(seg_x):
			var a: int = iz * vx_count + ix
			var b: int = a + 1
			var c: int = a + vx_count
			var d: int = c + 1
			# Here wz increases (+Z) as iz increases, so (a, b, c) is CW from +Y
			indices[ii] = a
			indices[ii + 1] = b
			indices[ii + 2] = c
			indices[ii + 3] = b
			indices[ii + 4] = d
			indices[ii + 5] = c
			ii += 6

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _water_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_water_root.add_child(mi)

func is_in_water(x: float, y: float, z: float) -> bool:
	for p in water_pools:
		var dx: float = (x - float(p["x"])) / float(p["rx"])
		var dz: float = (z - float(p["z"])) / float(p["rz"])
		if dx * dx + dz * dz <= 0.88:
			var gy: float = height_at(x, z)
			if y <= gy + 0.85:
				return true
	return false

func is_near_water(x: float, z: float, margin: float = 6.5) -> bool:
	for p in water_pools:
		var rx: float = float(p["rx"]) + margin
		var rz: float = float(p["rz"]) + margin
		var dx: float = (x - float(p["x"])) / rx
		var dz: float = (z - float(p["z"])) / rz
		if dx * dx + dz * dz <= 1.0:
			return true
	return false

func _build_boost_rings(rng: RandomNumberGenerator) -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 2.6
	torus.outer_radius = 3.25
	torus.rings = 28
	torus.ring_segments = 16

	var d: float = 85.0
	while d < course_length - 95.0:
		var rx: float = center_x(d) + rng.randf_range(-11.0, 11.0)
		var rz: float = -d
		var gy: float = height_at(rx, rz)
		var ry: float = gy + rng.randf_range(3.6, 5.4)

		var mi := MeshInstance3D.new()
		mi.mesh = torus
		mi.material_override = _ring_mat
		mi.position = Vector3(rx, ry, rz)
		mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_rings_root.add_child(mi)

		boost_rings.append({"pos": Vector3(rx, ry, rz), "node": mi, "used": false})
		d += rng.randf_range(125.0, 175.0)

func _brighten_quaternius_node(node: Node, is_rock: bool) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for s in range(mi.mesh.get_surface_count()):
				var base_mat := mi.get_active_material(s)
				if base_mat is StandardMaterial3D:
					var dup := base_mat.duplicate() as StandardMaterial3D
					if is_rock:
						dup.albedo_color = Color(0.86, 0.90, 0.93)
						dup.roughness = 0.58
					else:
						dup.albedo_color = dup.albedo_color.lightened(0.18)
						dup.roughness = 0.65
					mi.set_surface_override_material(s, dup)
	for child in node.get_children():
		_brighten_quaternius_node(child, is_rock)

func _build_props(rng: RandomNumberGenerator) -> void:
	var d: float = 42.0
	while d < course_length - 55.0:
		var cx: float = center_x(d)
		# Place 2-3 lush framing trees + occasional rideable center-edge boulders/trees
		for side in [-1.0, 1.0]:
			var offset: float = side * rng.randf_range(15.0, 38.0)
			var px: float = cx + offset
			var pz: float = -d + rng.randf_range(-12.0, 12.0)
			if is_near_water(px, pz, 6.5):
				continue
			if not _tree_scenes.is_empty():
				var ts: PackedScene = _tree_scenes[rng.randi() % _tree_scenes.size()]
				var inst := ts.instantiate()
				var sc: float = rng.randf_range(2.2, 3.4)
				var gy: float = height_at(px, pz)
				inst.position = Vector3(px, gy - 0.35, pz)
				inst.rotation = Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)
				inst.scale = Vector3.ONE * sc
				_brighten_quaternius_node(inst, false)
				_props_root.add_child(inst)
				rideables.append({
					"x": px, "z": pz, "top_y": gy + sc * 2.45,
					"radius": sc * 1.15, "launch_vy": 12.0, "launch_boost": 5.5, "kind": "tree"
				})

		# Rideable smooth boulders near the gliding line
		if rng.randf() < 0.58 and not _rock_scenes.is_empty():
			var rx: float = cx + rng.randf_range(-16.0, 16.0)
			var rz: float = -d + rng.randf_range(-8.0, 8.0)
			if not is_near_water(rx, rz, 6.5):
				var rs: PackedScene = _rock_scenes[rng.randi() % _rock_scenes.size()]
				var rinst := rs.instantiate()
				var rsc: float = rng.randf_range(2.0, 3.2)
				var rgy: float = height_at(rx, rz)
				rinst.position = Vector3(rx, rgy - 0.4, rz)
				rinst.rotation = Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)
				rinst.scale = Vector3.ONE * rsc
				_brighten_quaternius_node(rinst, true)
				_props_root.add_child(rinst)
				rideables.append({
					"x": rx, "z": rz, "top_y": rgy + rsc * 0.95,
					"radius": rsc * 1.25, "launch_vy": 11.2, "launch_boost": 6.5, "kind": "rock"
				})

		d += rng.randf_range(22.0, 34.0)

func get_rideable_surface(x: float, y: float, z: float) -> Dictionary:
	for r in rideables:
		var dz: float = z - float(r["z"])
		if absf(dz) > float(r["radius"]) + 1.5:
			continue
		var dx: float = x - float(r["x"])
		var rad: float = float(r["radius"])
		if dx * dx + dz * dz <= rad * rad:
			var ty: float = float(r["top_y"])
			if absf(y - ty) < 1.35:
				return r
	return {}

func _spawn_coin(pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _coin_mesh
	mi.material_override = _coin_mat
	mi.position = pos
	mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_coins_root.add_child(mi)
	coins.append({"pos": pos, "node": mi, "collected": false})

func _build_coin_formations(rng: RandomNumberGenerator) -> void:
	# 1) Ring-through coin trails for every boost ring
	for ring in boost_rings:
		var rp: Vector3 = ring["pos"]
		for i in range(-4, 5):
			var cz: float = rp.z - float(i) * 4.2
			var cy: float = maxf(height_at(rp.x, cz) + 1.35, rp.y - absf(float(i)) * 0.25)
			_spawn_coin(Vector3(rp.x, cy, cz))

	# 2) Mix 4 additional varied longer shapes: sweeping line, S-curve, double rows, vertical crest arc
	var d: float = 50.0
	var shape_idx: int = 0
	while d < course_length - 75.0:
		var kind: int = shape_idx % 4
		shape_idx += 1
		var cx: float = center_x(d) + rng.randf_range(-8.0, 8.0)

		if kind == 0:
			# Long sweeping line (12 coins)
			var drift: float = rng.randf_range(-1.1, 1.1)
			for i in range(12):
				var dd: float = d + float(i) * 4.5
				var x: float = cx + float(i) * drift
				_spawn_coin(Vector3(x, height_at(x, -dd) + 1.3, -dd))
		elif kind == 1:
			# Smooth S-curve (12 coins)
			for i in range(12):
				var dd: float = d + float(i) * 4.4
				var x: float = cx + sin(float(i) * 0.58) * 6.5
				_spawn_coin(Vector3(x, height_at(x, -dd) + 1.3, -dd))
		elif kind == 2:
			# Double parallel rows (2 x 7 coins)
			for i in range(7):
				var dd: float = d + float(i) * 4.8
				for side in [-2.6, 2.6]:
					var x: float = cx + side
					_spawn_coin(Vector3(x, height_at(x, -dd) + 1.3, -dd))
		else:
			# Vertical crest arc (9 coins soaring cleanly above terrain)
			for i in range(9):
				var dd: float = d + float(i) * 4.5
				var t: float = float(i) / 8.0
				var arc_h: float = sin(t * PI) * 4.6 + 1.3
				_spawn_coin(Vector3(cx, height_at(cx, -dd) + arc_h, -dd))

		d += rng.randf_range(78.0, 108.0)

func _build_finish_gate() -> void:
	var fz: float = finish_z
	var fx: float = center_x(course_length)
	var gy: float = height_at(fx, fz)

	# Finish poles extend 45m deeper underground so concave hills NEVER expose pole bottoms!
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.75
	pole_mesh.bottom_radius = 0.95
	pole_mesh.height = 68.0 # 45m underground + 23m above ground

	for side in [-14.0, 14.0]:
		var pole := MeshInstance3D.new()
		pole.mesh = pole_mesh
		pole.material_override = _pole_mat
		var px: float = fx + side
		var pgy: float = height_at(px, fz)
		# Center of 68m cylinder placed at pgy - 11.0 => spans [pgy - 45.0, pgy + 23.0]
		pole.position = Vector3(px, pgy - 11.0, fz)
		_finish_root.add_child(pole)

	# Glossy sky-aqua finish arch banner
	var bar_mesh := BoxMesh.new()
	bar_mesh.size = Vector3(30.0, 3.2, 1.8)
	var bar := MeshInstance3D.new()
	bar.mesh = bar_mesh
	bar.material_override = _ring_mat
	bar.position = Vector3(fx, gy + 19.0, fz)
	_finish_root.add_child(bar)

func animate_items(dt: float, player_pos: Vector3, magnet_radius: float) -> Dictionary:
	var coins_gained: int = 0
	var ring_hit: bool = false

	# Rotate nearby coins & apply magnet pull
	for c in coins:
		if bool(c["collected"]):
			continue
		var node := c["node"] as MeshInstance3D
		var cp: Vector3 = node.position
		var dz: float = absf(cp.z - player_pos.z)
		if dz > 90.0:
			continue
		node.rotate_y(dt * 3.2)
		var to_p: Vector3 = (player_pos + Vector3(0.0, 0.9, 0.0)) - cp
		var dist: float = to_p.length()
		if dist < 2.25:
			c["collected"] = true
			node.visible = false
			coins_gained += 1
		elif dist < magnet_radius:
			node.position = cp.lerp(player_pos + Vector3(0.0, 0.9, 0.0), minf(1.0, dt * 11.0))

	# Check boost rings
	for r in boost_rings:
		if bool(r["used"]):
			continue
		var rp: Vector3 = r["pos"]
		var node := r["node"] as MeshInstance3D
		node.rotate_z(dt * 1.4)
		var d2: float = (player_pos + Vector3(0.0, 0.9, 0.0) - rp).length()
		if d2 < 4.2:
			r["used"] = true
			node.scale = Vector3(1.35, 1.35, 1.35)
			ring_hit = true

	return {"coins": coins_gained, "ring": ring_hit}
