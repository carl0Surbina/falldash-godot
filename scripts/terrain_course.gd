class_name TerrainCourse
extends Node3D

const CHUNK_LEN: float = 48.0
const STEP_X: float = 3.0
const STEP_Z: float = 3.0
const CELLS_X: int = 70
const CELLS_Z: int = 16
const POOL_CHUNKS: int = 12
const GRASS_TUFTS_PER_CHUNK: int = 650

var course_length: float = 1200.0
var finish_z: float = -1200.0
var stage_seed: int = 3918

var _grass_mat: ShaderMaterial
var _blade_mat: ShaderMaterial
var _blade_mesh: ArrayMesh
var _water_mat: ShaderMaterial
var _ring_mat: ShaderMaterial
var _pickup_mat: ShaderMaterial
var _pole_mat: StandardMaterial3D
var _chunks: Array[Dictionary] = []

var _knolls: Array[Dictionary] = []
var water_pools: Array[Dictionary] = []
var rideables: Array[Dictionary] = []
var tree_trunks: Array[Dictionary] = []
var _used_pickup_zones: Array[Dictionary] = []
var boost_rings: Array[Dictionary] = []
var coins: Array[Dictionary] = []

var _props_root: Node3D
var _water_root: Node3D
var _rings_root: Node3D
var _coins_root: Node3D
var _finish_root: Node3D

var _tree_scenes: Array[PackedScene] = []
var _rock_scenes: Array[PackedScene] = []
var _pickup_mesh: Mesh

func _ready() -> void:
	_init_materials_and_assets()
	_init_containers()
	_init_chunk_pool()

func _build_grass_cluster_mesh() -> ArrayMesh:
	# v0.4.1 mobile optimization: 3 wider, gently curved, tapered blades x 2 segments per tuft
	# = 4 triangles per blade = 12 triangles per tuft (was 7 blades x 3 segments = 35 triangles).
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	var blade_count: int = 3
	var vi: int = 0
	for b in range(blade_count):
		var ang: float = (float(b) / float(blade_count)) * TAU + float(b) * 0.21
		var ca: float = cos(ang)
		var sa: float = sin(ang)
		var ox: float = ca * 0.07
		var oz: float = sa * 0.07
		var tx: float = -sa
		var tz: float = ca

		var w: float = 0.078 + float(b % 2) * 0.012
		var h: float = 0.86 + float(b) * 0.13
		var lean: float = 0.30 + float(b % 2) * 0.10
		var n := Vector3(ca * 0.35, 0.92, sa * 0.35).normalized()

		var y1: float = h * 0.55
		var l1: float = lean * 0.34

		# base pair, mid pair, tip
		verts.append(Vector3(ox - tx * w, 0.0, oz - tz * w))
		verts.append(Vector3(ox + tx * w, 0.0, oz + tz * w))
		verts.append(Vector3(ox + ca * l1 - tx * w * 0.66, y1, oz + sa * l1 - tz * w * 0.66))
		verts.append(Vector3(ox + ca * l1 + tx * w * 0.66, y1, oz + sa * l1 + tz * w * 0.66))
		verts.append(Vector3(ox + ca * lean, h, oz + sa * lean))

		for _k in range(5):
			norms.append(n)
		uvs.append(Vector2(0.0, 0.0))
		uvs.append(Vector2(1.0, 0.0))
		uvs.append(Vector2(0.0, 0.55))
		uvs.append(Vector2(1.0, 0.55))
		uvs.append(Vector2(0.5, 1.0))

		indices.append_array([
			vi, vi + 1, vi + 2, vi + 1, vi + 3, vi + 2,
			vi + 2, vi + 3, vi + 4
		])
		vi += 5

	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh

func _init_materials_and_assets() -> void:
	_grass_mat = ShaderMaterial.new()
	_grass_mat.shader = load("res://shaders/frutiger_grass.gdshader")
	_grass_mat.set_shader_parameter("grass_albedo", load("res://assets/textures/grass_color.jpg"))
	_grass_mat.set_shader_parameter("grass_normal", load("res://assets/textures/grass_normal.jpg"))
	_grass_mat.set_shader_parameter("rock_albedo", load("res://assets/textures/rock_color.jpg"))
	_grass_mat.set_shader_parameter("rock_normal", load("res://assets/textures/rock_normal.jpg"))

	_blade_mat = ShaderMaterial.new()
	_blade_mat.shader = load("res://shaders/grass_blade.gdshader")
	_blade_mesh = _build_grass_cluster_mesh()

	_water_mat = ShaderMaterial.new()
	_water_mat.shader = load("res://shaders/water_pool.gdshader")

	_ring_mat = ShaderMaterial.new()
	_ring_mat.shader = load("res://shaders/boost_ring.gdshader")

	_pickup_mat = ShaderMaterial.new()
	_pickup_mat.shader = load("res://shaders/pickup_orb.gdshader")

	_pole_mat = StandardMaterial3D.new()
	_pole_mat.albedo_color = Color(0.94, 0.99, 1.0)
	_pole_mat.emission_enabled = true
	_pole_mat.emission = Color(0.28, 0.88, 1.0)
	_pole_mat.emission_energy_multiplier = 0.42
	_pole_mat.roughness = 0.14
	_pole_mat.metallic = 0.18

	var orb := SphereMesh.new()
	orb.radius = 0.68
	orb.height = 1.36
	orb.radial_segments = 18
	orb.rings = 12
	_pickup_mesh = orb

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

		var g_mmi := MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _blade_mesh
		mm.instance_count = GRASS_TUFTS_PER_CHUNK
		g_mmi.multimesh = mm
		g_mmi.material_override = _blade_mat
		g_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(g_mmi)

		_chunks.append({"node": mi, "grass": g_mmi, "index": -999999})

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
	tree_trunks.clear()
	_used_pickup_zones.clear()
	boost_rings.clear()
	coins.clear()

	for c in _chunks:
		c["index"] = -999999

	var rng := RandomNumberGenerator.new()
	rng.seed = stage_seed

	_build_knolls(rng)
	# 1. Define carved lagoon basins FIRST so terrain heightfield, flat water, props & grass all agree!
	_define_water_lagoons(rng)
	_spawn_all_flat_lagoons()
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
		var amp: float = rng.randf_range(3.2, 7.2) * (1.0 if rng.randf() > 0.25 else -0.6)
		_knolls.append({"x": cx, "z": -d, "rx": rx, "rz": rz, "amp": amp})
		d += rng.randf_range(38.0, 68.0)

func _base_height_at(x: float, z: float) -> float:
	var d: float = -z
	var base_drop: float = -d * 0.115
	var wave1: float = sin(d * 0.048 + 0.6) * 5.6 + sin(d * 0.096 + 1.2) * 1.5
	var wave2: float = cos(d * 0.023 - 0.4) * 4.2
	var lateral_dx: float = x - center_x(d)
	var bowl: float = minf(18.0, (lateral_dx * lateral_dx) * 0.0028)
	var cross_roll: float = sin(x * 0.055 + d * 0.018) * 2.0 + cos(x * 0.032 - d * 0.026) * 1.5

	var h: float = base_drop + wave1 + wave2 + bowl + cross_roll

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

	if d < 28.0:
		var blend: float = clampf(d / 28.0, 0.0, 1.0)
		var smooth_b: float = blend * blend * (3.0 - 2.0 * blend)
		h = lerpf(-d * 0.08, h, smooth_b)
	return h

func _define_water_lagoons(rng: RandomNumberGenerator) -> void:
	var d: float = 96.0
	var idx: int = 0
	while d < course_length - 120.0:
		var cx: float = center_x(d) + (2.5 if idx == 0 else rng.randf_range(-7.0, 7.0))
		var wz: float = -d
		var rx: float = 17.5 if idx == 0 else rng.randf_range(15.0, 20.0)
		var rz: float = 24.0 if idx == 0 else rng.randf_range(21.0, 28.0)
		var base_h: float = _base_height_at(cx, wz)
		var water_level: float = base_h - 1.35
		# First lagoon has sandy beach on left/front and sculpted rocky cliff bank on right/back (matches mockup!)
		var cliff_side: float = 1.0 if (idx % 2 == 0) else -1.0
		water_pools.append({
			"x": cx, "z": wz, "rx": rx, "rz": rz,
			"water_level": water_level, "cliff_side": cliff_side
		})
		idx += 1
		d += rng.randf_range(160.0, 220.0)

func _organic_lagoon_r(dx: float, dz: float, rx: float, rz: float) -> float:
	var nx: float = dx / rx
	var nz: float = dz / rz
	var r: float = sqrt(nx * nx + nz * nz)
	var ang: float = atan2(nz, nx)
	var wobble: float = 1.0 + 0.11 * sin(ang * 2.0 + 0.65) + 0.06 * cos(ang * 3.0 - 0.5)
	return r / wobble

func height_at(x: float, z: float) -> float:
	var h: float = _base_height_at(x, z)
	for p in water_pools:
		var dz: float = z - float(p["z"])
		var rz: float = float(p["rz"])
		if absf(dz) > rz * 2.2:
			continue
		var dx: float = x - float(p["x"])
		var rx: float = float(p["rx"])
		if absf(dx) > rx * 2.2:
			continue

		var r: float = _organic_lagoon_r(dx, dz, rx, rz)
		if r >= 1.95:
			continue

		var wl: float = float(p["water_level"])
		var cs: float = float(p["cliff_side"])
		# Direction weight toward the cliff bank (right/back arc of the lagoon)
		var dir_x: float = (dx / maxf(1.0, rx)) * cs
		var dir_z: float = -(dz / maxf(1.0, rz)) # +1 toward back (-Z)
		var cliff_sector: float = smoothstep(0.05, 0.72, dir_x * 0.82 + dir_z * 0.45)

		if r < 1.0:
			# Carved concave underwater sandy basin floor
			var bowl_depth: float = 3.7 * (1.0 - r * r)
			var floor_y: float = wl - bowl_depth
			# Blend cleanly near rim so beach side slopes gently into water while cliff side drops sharply
			var rim_t: float = smoothstep(0.68, 1.0, r)
			var rim_target: float = lerpf(wl + 0.08, wl + 0.85, cliff_sector)
			var carved_y: float = lerpf(floor_y, rim_target, rim_t)
			h = minf(h, carved_y)
		else:
			# Outside lagoon rim (r in 1.0..1.95)
			var blend_out: float = 1.0 - smoothstep(1.0, 1.92, r)
			# Beach side: gentle golden sand shore rising smoothly from waterline
			var beach_y: float = wl + smoothstep(1.0, 1.55, r) * 1.95
			# Cliff side: steep sculpted rocky bluff rising +6.2m right off the water edge!
			var cliff_wall: float = wl + 0.65 + smoothstep(1.0, 1.24, r) * 5.8
			var bank_y: float = lerpf(beach_y, cliff_wall, cliff_sector)
			# Add subtle craggy rocky variation along the cliff wall
			if cliff_sector > 0.25 and r < 1.45:
				bank_y += (sin(x * 0.75 + z * 0.65) * 0.42 + cos(x * 1.3 - z * 0.9) * 0.25) * cliff_sector
			h = lerpf(h, bank_y, blend_out * blend_out * (3.0 - 2.0 * blend_out))

	return h

func _lagoon_info_at(x: float, z: float) -> Vector2:
	# Returns Vector2(rel_height_to_water, lagoon_mask) for tri-zone terrain vertex colors
	var best_mask: float = 0.0
	var best_rel: float = 5.0
	for p in water_pools:
		var dz: float = z - float(p["z"])
		var rz: float = float(p["rz"])
		if absf(dz) > rz * 1.9:
			continue
		var dx: float = x - float(p["x"])
		var rx: float = float(p["rx"])
		if absf(dx) > rx * 1.9:
			continue
		var r: float = _organic_lagoon_r(dx, dz, rx, rz)
		if r < 1.65:
			var mask: float = 1.0 - smoothstep(1.18, 1.60, r)
			if mask > best_mask:
				best_mask = mask
				best_rel = height_at(x, z) - float(p["water_level"])
	return Vector2(best_rel, best_mask)

func water_level_at(x: float, z: float) -> float:
	for p in water_pools:
		var dx: float = x - float(p["x"])
		var dz: float = z - float(p["z"])
		var r: float = _organic_lagoon_r(dx, dz, float(p["rx"]), float(p["rz"]))
		if r < 1.15:
			var wl: float = float(p["water_level"])
			if height_at(x, z) < wl:
				return wl
	return -99999.0

func surface_height_at(x: float, z: float) -> float:
	var gy: float = height_at(x, z)
	var wl: float = water_level_at(x, z)
	return maxf(gy, wl)

func surface_slope_at(x: float, z: float) -> float:
	var eps: float = 0.75
	return (surface_height_at(x, z - eps) - surface_height_at(x, z + eps)) / (2.0 * eps)

func slope_at(x: float, z: float) -> float:
	return surface_slope_at(x, z)

func normal_at(x: float, z: float) -> Vector3:
	var eps: float = 0.75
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
		for c in _chunks:
			var cur_idx: int = int(c["index"])
			if not (cur_idx in needed):
				_rebuild_chunk_mesh(c["node"] as MeshInstance3D, idx)
				_rebuild_chunk_grass(c["grass"] as MultiMeshInstance3D, idx)
				c["index"] = idx
				break

	for c in _chunks:
		var idx: int = int(c["index"])
		var g_mmi := c["grass"] as MultiMeshInstance3D
		var dist_c: int = idx - player_chunk
		var max_c: int = int(c.get("grass_count", GRASS_TUFTS_PER_CHUNK))
		# v0.4.1 distance LOD: chunks 0-2 ahead (and the one just behind) = 100%,
		# chunks 3-4 ahead = ~45%, beyond 4 ahead = no 3D grass (the color-matched meadow shader carries the hills).
		if dist_c >= -1 and dist_c <= 2:
			g_mmi.visible = true
			g_mmi.multimesh.visible_instance_count = max_c
		elif dist_c >= 3 and dist_c <= 4:
			g_mmi.visible = true
			g_mmi.multimesh.visible_instance_count = int(float(max_c) * 0.45)
		else:
			g_mmi.visible = false

func _rebuild_chunk_mesh(mi: MeshInstance3D, chunk_idx: int) -> void:
	var z_start: float = -float(chunk_idx) * CHUNK_LEN
	var d_mid: float = float(chunk_idx) * CHUNK_LEN + CHUNK_LEN * 0.5
	var x_origin: float = center_x(d_mid) - float(CELLS_X) * STEP_X * 0.5

	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	var vx_count: int = CELLS_X + 1
	var vz_count: int = CELLS_Z + 1
	var total: int = vx_count * vz_count
	verts.resize(total)
	norms.resize(total)
	uvs.resize(total)
	colors.resize(total)

	for iz in range(vz_count):
		var wz: float = z_start - float(iz) * STEP_Z
		for ix in range(vx_count):
			var wx: float = x_origin + float(ix) * STEP_X
			var wy: float = height_at(wx, wz)
			var vi: int = iz * vx_count + ix
			verts[vi] = Vector3(wx, wy, wz)
			norms[vi] = normal_at(wx, wz)
			uvs[vi] = Vector2(wx * 0.08, wz * 0.08)
			var linfo: Vector2 = _lagoon_info_at(wx, wz)
			var rel_enc: float = clampf((linfo.x + 5.0) / 10.0, 0.0, 1.0)
			colors[vi] = Color(rel_enc, linfo.y, 0.0, 1.0)

	indices.resize(CELLS_X * CELLS_Z * 6)
	var ii: int = 0
	for iz in range(CELLS_Z):
		for ix in range(CELLS_X):
			var a: int = iz * vx_count + ix
			var b: int = a + 1
			var c: int = a + vx_count
			var d: int = c + 1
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
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mi.mesh = mesh

func _rebuild_chunk_grass(g_mmi: MultiMeshInstance3D, chunk_idx: int) -> void:
	var mm := g_mmi.multimesh
	var rng := RandomNumberGenerator.new()
	rng.seed = (stage_seed ^ (chunk_idx * 73856093)) & 0x7fffffff

	var z_start: float = -float(chunk_idx) * CHUNK_LEN
	var count: int = 0
	var attempts: int = 0
	while count < GRASS_TUFTS_PER_CHUNK and attempts < GRASS_TUFTS_PER_CHUNK * 3:
		attempts += 1
		var wz: float = z_start - rng.randf_range(0.0, CHUNK_LEN)
		var cx: float = center_x(-wz)
		var wx: float = cx + rng.randf_range(-34.0, 34.0)

		# Strictly exclude underwater basins, sandy beach rims, and steep rocky cliffs!
		var linfo: Vector2 = _lagoon_info_at(wx, wz)
		if linfo.y > 0.15 and linfo.x < 1.35:
			continue
		var nrm: Vector3 = normal_at(wx, wz)
		if nrm.y < 0.84:
			continue

		var wy: float = height_at(wx, wz)
		var sc: float = rng.randf_range(0.85, 1.45)
		var rot_y: float = rng.randf_range(0.0, TAU)
		var basis := Basis(Vector3.UP, rot_y).scaled(Vector3(sc * 1.15, sc, sc * 1.15))
		mm.set_instance_transform(count, Transform3D(basis, Vector3(wx, wy - 0.04, wz)))
		count += 1
	mm.visible_instance_count = count
	for ch in _chunks:
		if ch["grass"] == g_mmi:
			ch["grass_count"] = count
			break

func _spawn_all_flat_lagoons() -> void:
	for p in water_pools:
		_spawn_flat_lagoon_mesh(
			float(p["x"]), float(p["z"]),
			float(p["rx"]), float(p["rz"]),
			float(p["water_level"])
		)

func _spawn_flat_lagoon_mesh(cx: float, cz: float, rx: float, rz: float, wl: float) -> void:
	# Completely FLAT horizontal water plane tucking naturally into carved sandy beach & rocky cliff walls!
	var seg_x: int = 34
	var seg_z: int = 38
	var vx_count: int = seg_x + 1
	var vz_count: int = seg_z + 1
	var span_x: float = rx * 1.32
	var span_z: float = rz * 1.32

	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var total: int = vx_count * vz_count
	verts.resize(total)
	norms.resize(total)
	uvs.resize(total)
	colors.resize(total)

	for iz in range(vz_count):
		var v: float = float(iz) / float(seg_z)
		var wz: float = cz + (v * 2.0 - 1.0) * span_z
		for ix in range(vx_count):
			var u: float = float(ix) / float(seg_x)
			var wx: float = cx + (u * 2.0 - 1.0) * span_x
			var floor_y: float = height_at(wx, wz)
			var depth_m: float = maxf(0.0, wl - floor_y)
			var vi: int = iz * vx_count + ix
			verts[vi] = Vector3(wx, wl, wz)
			norms[vi] = Vector3.UP
			uvs[vi] = Vector2(u, v)
			colors[vi] = Color(clampf(depth_m / 4.5, 0.0, 1.0), 0.0, 0.0, 1.0)

	indices.resize(seg_x * seg_z * 6)
	var ii: int = 0
	for iz in range(seg_z):
		for ix in range(seg_x):
			var a: int = iz * vx_count + ix
			var b: int = a + 1
			var c: int = a + vx_count
			var d: int = c + 1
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
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _water_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_water_root.add_child(mi)

func get_first_water_pool() -> Dictionary:
	if water_pools.is_empty():
		return {}
	return water_pools[0]

func is_in_water(x: float, y: float, z: float) -> bool:
	var wl: float = water_level_at(x, z)
	return wl > -90000.0 and y <= wl + 0.85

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

	# Place one scenic boost ring hovering cleanly over the first lagoon (just like the mockup!)
	if not water_pools.is_empty():
		var p0: Dictionary = water_pools[0]
		var r0_pos := Vector3(float(p0["x"]) + 3.5, float(p0["water_level"]) + 3.6, float(p0["z"]) - 4.0)
		var mi0 := MeshInstance3D.new()
		mi0.mesh = torus
		mi0.material_override = _ring_mat
		mi0.position = r0_pos
		mi0.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		mi0.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_rings_root.add_child(mi0)
		boost_rings.append({"pos": r0_pos, "node": mi0, "used": false})

	var d: float = 215.0
	while d < course_length - 95.0:
		var rx: float = center_x(d) + rng.randf_range(-10.0, 10.0)
		var rz: float = -d
		var gy: float = surface_height_at(rx, rz)
		var ry: float = gy + rng.randf_range(3.6, 5.2)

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
						dup.albedo_color = Color(0.86, 0.90, 0.94)
						dup.roughness = 0.56
					else:
						var mname: String = dup.resource_name.to_lower()
						if "leaf" in mname or "leaves" in mname or "pine" in mname or "foliage" in mname:
							dup.albedo_color = Color(0.56, 0.98, 0.30)
							dup.roughness = 0.56
						else:
							dup.albedo_color = dup.albedo_color.lightened(0.20)
							dup.roughness = 0.65
					mi.set_surface_override_material(s, dup)
	for child in node.get_children():
		_brighten_quaternius_node(child, is_rock)

func _build_props(rng: RandomNumberGenerator) -> void:
	var d: float = 42.0
	while d < course_length - 55.0:
		var cx: float = center_x(d)
		for side in [-1.0, 1.0]:
			var offset: float = side * rng.randf_range(16.0, 36.0)
			var px: float = cx + offset
			var pz: float = -d + rng.randf_range(-10.0, 10.0)
			if is_near_water(px, pz, 7.5):
				continue
			if normal_at(px, pz).y < 0.80:
				continue
			if not _tree_scenes.is_empty():
				var ts: PackedScene = _tree_scenes[rng.randi() % _tree_scenes.size()]
				var inst := ts.instantiate()
				var sc: float = rng.randf_range(2.3, 3.5)
				var gy: float = height_at(px, pz)
				inst.position = Vector3(px, gy - 0.35, pz)
				inst.rotation = Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)
				inst.scale = Vector3.ONE * sc
				_brighten_quaternius_node(inst, false)
				_props_root.add_child(inst)
				# v0.4: Solid tree trunk collision -> bloop + water splash + lose 1 heart
				tree_trunks.append({
					"x": px, "z": pz,
					"base_y": gy,
					"top_y": gy + sc * 2.55,
					"radius": maxf(1.15, sc * 0.44),
				})

		# Occasional smooth launchable rock near path edges (still rideable!)
		if not _rock_scenes.is_empty() and rng.randf() < 0.45:
			var rside: float = -1.0 if rng.randf() < 0.5 else 1.0
			var rx: float = cx + rside * rng.randf_range(9.5, 22.0)
			var rz: float = -d - rng.randf_range(6.0, 18.0)
			if not is_near_water(rx, rz, 6.0) and normal_at(rx, rz).y >= 0.82:
				var rs: PackedScene = _rock_scenes[rng.randi() % _rock_scenes.size()]
				var rinst := rs.instantiate()
				var rsc: float = rng.randf_range(1.7, 2.7)
				var rgy: float = height_at(rx, rz)
				rinst.position = Vector3(rx, rgy - 0.25, rz)
				rinst.rotation = Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)
				rinst.scale = Vector3.ONE * rsc
				_brighten_quaternius_node(rinst, true)
				_props_root.add_child(rinst)
				rideables.append({
					"x": rx, "z": rz,
					"top_y": rgy + rsc * 0.95,
					"radius": rsc * 1.15,
					"launch_vy": 11.5,
					"launch_boost": 5.0,
					"kind": "rock",
				})
		d += rng.randf_range(26.0, 42.0)

func check_tree_trunk_hit(pos: Vector3) -> Dictionary:
	for tr in tree_trunks:
		var dz: float = pos.z - float(tr["z"])
		if absf(dz) > 4.0:
			continue
		var dx: float = pos.x - float(tr["x"])
		var rad: float = float(tr["radius"]) + 0.95
		if dx * dx + dz * dz < rad * rad:
			if pos.y >= float(tr["base_y"]) - 0.5 and pos.y <= float(tr["top_y"]):
				return {"hit": true, "x": float(tr["x"]), "z": float(tr["z"]), "radius": rad}
	return {"hit": false}


func get_rideable_surface(x: float, y: float, z: float) -> Dictionary:
	# Smooth rocks stay rideable/launchable. (Restored in v0.4.1: this lookup was lost in the v0.4 rewrite,
	# which aborted the airborne physics step and made the droplet fall through the world.)
	for r in rideables:
		var dz: float = z - float(r["z"])
		var rad: float = float(r["radius"])
		if absf(dz) > rad + 1.5:
			continue
		var dx: float = x - float(r["x"])
		if dx * dx + dz * dz <= rad * rad:
			var ty: float = float(r["top_y"])
			if absf(y - ty) < 1.35:
				return r
	return {}

func _build_coin_formations(rng: RandomNumberGenerator) -> void:
	# v0.4: Iridescent glossy soap-bubble pickups with strict lateral & Z formation spacing
	# so two lines of bubbles NEVER spawn right next to each other or overlap.
	var bubble_mesh := SphereMesh.new()
	bubble_mesh.radius = 0.62
	bubble_mesh.height = 1.24
	bubble_mesh.radial_segments = 18
	bubble_mesh.rings = 10

	var occupied: Array = [] # Array of {"z_min": float, "z_max": float, "x": float}

	var d: float = 28.0
	while d < course_length - 65.0:
		var cx: float = center_x(d)
		var count: int = rng.randi_range(5, 7)
		var step_z: float = 4.6
		var span_z: float = float(count - 1) * step_z
		var z_start: float = -d
		var z_end: float = -d - span_z

		# Pick a lane that is well-separated laterally AND in Z from any existing formation
		var lane_x: float = cx + rng.randf_range(-11.0, 11.0)
		var valid: bool = true
		for occ in occupied:
			var overlap_z: bool = (z_end - 18.0) <= float(occ["z_max"]) and (z_start + 18.0) >= float(occ["z_min"])
			if overlap_z:
				if absf(lane_x - float(occ["x"])) < 14.0:
					valid = false
					break
		if not valid:
			d += rng.randf_range(26.0, 36.0)
			continue

		occupied.append({"z_min": z_end, "z_max": z_start, "x": lane_x})

		# Choose between gentle ground-hugging line or airborne hill-crest arc
		var is_arc: bool = rng.randf() < 0.42
		var drift: float = rng.randf_range(-0.45, 0.45)

		for i in range(count):
			var frac: float = float(i) / float(max(1, count - 1))
			var cz: float = z_start - float(i) * step_z
			var bx: float = center_x(-cz) + (lane_x - cx) + sin(frac * PI) * drift * 3.5
			var gy: float = height_at(bx, cz)
			var wy: float = water_level_at(bx, cz)
			var base_h: float = maxf(gy, wy)
			var arc_lift: float = sin(frac * PI) * 4.4 if is_arc else 0.0
			var by: float = base_h + 1.55 + arc_lift

			var mi := MeshInstance3D.new()
			mi.mesh = bubble_mesh
			mi.material_override = _pickup_mat
			mi.position = Vector3(bx, by, cz)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_coins_root.add_child(mi)
			coins.append({"node": mi, "base_y": by, "collected": false})

		# Generous Z gap between formations so no two bubble lines ever crowd each other
		d += span_z + rng.randf_range(34.0, 52.0)

func _build_finish_gate() -> void:
	var fz: float = -course_length
	var fx: float = center_x(course_length)
	var fy: float = height_at(fx, fz)

	var arch_mat := StandardMaterial3D.new()
	arch_mat.albedo_color = Color(0.95, 0.99, 1.0)
	arch_mat.metallic = 0.25
	arch_mat.roughness = 0.16
	arch_mat.emission_enabled = true
	arch_mat.emission = Color(0.25, 0.92, 1.0)
	arch_mat.emission_energy_multiplier = 0.65

	var torus := TorusMesh.new()
	torus.inner_radius = 9.2
	torus.outer_radius = 10.6
	torus.rings = 32
	torus.ring_segments = 16
	var arch := MeshInstance3D.new()
	arch.mesh = torus
	arch.material_override = arch_mat
	arch.position = Vector3(fx, fy + 2.0, fz)
	arch.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	arch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_props_root.add_child(arch)

func animate_items(dt: float, player_pos: Vector3, magnet_radius: float) -> Dictionary:
	var coins_gained: int = 0
	var ring_hit: bool = false
	var t_now: float = float(Time.get_ticks_msec()) * 0.003

	for c in coins:
		if bool(c["collected"]):
			continue
		var node := c["node"] as MeshInstance3D
		# Camera clearance: hide pickup bubbles that drift within ~9 m of the camera
		# (e.g. an arc bubble the player just flew past, sitting beside the lens) so a
		# giant bubble rim never photobombs the screen edge. They reappear once clear.
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			var d_cam: float = node.global_position.distance_to(cam.global_position)
			node.visible = d_cam > 9.0 or node.global_position.z < cam.global_position.z - 9.0
		var cp: Vector3 = node.position
		var dz: float = absf(cp.z - player_pos.z)
		if dz > 95.0:
			continue
		node.position.y = float(c["base_y"]) + sin(t_now + cp.z * 0.25) * 0.20
		var to_p: Vector3 = (player_pos + Vector3(0.0, 0.9, 0.0)) - node.position
		var dist: float = to_p.length()
		if dist < 2.25:
			c["collected"] = true
			node.visible = false
			coins_gained += 1
		elif dist < magnet_radius:
			node.position = node.position.lerp(player_pos + Vector3(0.0, 0.9, 0.0), minf(1.0, dt * 11.0))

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
