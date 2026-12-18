class_name TerrainCourse
extends Node3D

# v0.5.0: Zero-stutter WorkerThreadPool background chunk streaming + sealed global-grid seams + Far LOD (~880m horizon!)
const CHUNK_LEN: float = 48.0
const STEP_X: float = 3.0
const STEP_Z: float = 3.0
const CELLS_X: int = 72
const CELLS_Z: int = 16
const POOL_CHUNKS: int = 12
const GRASS_TUFTS_PER_CHUNK: int = 650

# Far LOD chunks extending seamlessly out to ~880m ahead of player (coarse grid, zero grass, built on WorkerThreadPool)
const FAR_CHUNK_LEN: float = 72.0
const FAR_STEP_X: float = 8.0
const FAR_STEP_Z: float = 8.0
const FAR_CELLS_X: int = 38
const FAR_CELLS_Z: int = 9
const FAR_POOL_CHUNKS: int = 10

var course_length: float = 1200.0
var finish_z: float = -1200.0
var stage_seed: int = 3918

var _grass_mat: ShaderMaterial
var _blade_mat: ShaderMaterial
var _blade_mesh: ArrayMesh
var _boulder_mat: ShaderMaterial
var _boulder_mesh: ArrayMesh
var _water_mat: ShaderMaterial
var _ring_mat: ShaderMaterial
var _pickup_mat: ShaderMaterial
var _pole_mat: StandardMaterial3D

var _chunks: Array[Dictionary] = []
var _far_chunks: Array[Dictionary] = []

# Thread-safe background worker queues (pure math/arrays on worker threads; ZERO SceneTree/RenderingServer calls!)
var _stage_gen: int = 0
var _worker_mutex := Mutex.new()
var _pending_near: Dictionary = {}   # chunk_idx -> true
var _ready_near: Array[Dictionary] = []
var _pending_far: Dictionary = {}    # far_idx -> true
var _ready_far: Array[Dictionary] = []
var _active_task_ids: Array[int] = []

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

func _exit_tree() -> void:
	_drain_worker_tasks()

func _drain_worker_tasks() -> void:
	_stage_gen += 1
	for tid in _active_task_ids:
		WorkerThreadPool.wait_for_task_completion(tid)
	_active_task_ids.clear()
	_worker_mutex.lock()
	_pending_near.clear()
	_ready_near.clear()
	_pending_far.clear()
	_ready_far.clear()
	_worker_mutex.unlock()

func _build_grass_cluster_mesh() -> ArrayMesh:
	# 3 wider, gently curved, tapered blades x 2 segments per tuft (9 tris/tuft)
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

		var w: float = 0.080 + float(b % 2) * 0.012
		var h: float = 0.86 + float(b) * 0.13
		var lean: float = 0.30 + float(b % 2) * 0.10
		var n := Vector3(ca * 0.35, 0.92, sa * 0.35).normalized()

		var y1: float = h * 0.55
		var l1: float = lean * 0.34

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

func _build_sculpted_boulder_mesh() -> ArrayMesh:
	# Smooth sculpted organic river-boulder (displaced icosphere-like smooth dome with natural facets)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stacks: int = 12
	var slices: int = 16
	for i in range(stacks):
		var v0: float = float(i) / float(stacks)
		var v1: float = float(i + 1) / float(stacks)
		for j in range(slices):
			var u0: float = float(j) / float(slices)
			var u1: float = float(j + 1) / float(slices)
			var p00 := _boulder_pt(u0, v0)
			var p10 := _boulder_pt(u1, v0)
			var p11 := _boulder_pt(u1, v1)
			var p01 := _boulder_pt(u0, v1)
			st.add_vertex(p00); st.add_vertex(p10); st.add_vertex(p11)
			st.add_vertex(p00); st.add_vertex(p11); st.add_vertex(p01)
	st.generate_normals()
	return st.commit()

func _boulder_pt(u: float, v: float) -> Vector3:
	var th: float = u * TAU
	var ph: float = v * PI
	var d := Vector3(sin(ph) * cos(th), cos(ph), sin(ph) * sin(th))
	# Smooth multi-lobed organic boulder silhouette (flat-ish seated base, gently rounded mossy crown)
	var lobe: float = 1.0 + 0.14 * sin(th * 2.0 + 0.4) * sin(ph) + 0.08 * cos(th * 3.0 - ph * 1.6)
	var p: Vector3 = d * lobe
	if p.y < 0.0:
		p.y *= 0.55
	p.y += 0.45
	return p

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

	_boulder_mat = ShaderMaterial.new()
	_boulder_mat.shader = load("res://shaders/mossy_rock.gdshader")
	_boulder_mesh = _build_sculpted_boulder_mesh()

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
	orb.radial_segments = 16
	orb.rings = 10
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

		_chunks.append({"node": mi, "grass": g_mmi, "index": -999999, "grass_count": 0})

	for i in range(FAR_POOL_CHUNKS):
		var fmi := MeshInstance3D.new()
		fmi.material_override = _grass_mat
		fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(fmi)
		_far_chunks.append({"node": fmi, "index": -999999})

func build_stage(stage_num: int) -> void:
	_drain_worker_tasks()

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
		c["grass_count"] = 0
		(c["node"] as MeshInstance3D).visible = false
		(c["grass"] as MultiMeshInstance3D).visible = false
	for fc in _far_chunks:
		fc["index"] = -999999
		(fc["node"] as MeshInstance3D).visible = false

	var rng := RandomNumberGenerator.new()
	rng.seed = stage_seed

	_build_knolls(rng)
	_define_water_lagoons(rng)
	_spawn_all_flat_lagoons()
	_build_boost_rings(rng)
	_build_props(rng)
	_build_coin_formations(rng)
	_build_finish_gate()

	# Synchronously prime initial visible near & far chunks on stage start so frame 1 is 100% populated!
	_prime_initial_chunks(0.0)

func _prime_initial_chunks(player_z: float) -> void:
	var player_chunk: int = int(floor(-player_z / CHUNK_LEN))
	var start_idx: int = player_chunk - 2
	for i in range(POOL_CHUNKS):
		var idx: int = start_idx + i
		var data: Dictionary = _compute_near_chunk_data(idx, _stage_gen)
		_commit_near_chunk(_chunks[i], data)

	var far_start_d: float = float(start_idx + POOL_CHUNKS - 1) * CHUNK_LEN
	var far_start_idx: int = int(floor(far_start_d / FAR_CHUNK_LEN))
	for i in range(FAR_POOL_CHUNKS):
		var fidx: int = far_start_idx + i
		var fdata: Dictionary = _compute_far_chunk_data(fidx, _stage_gen)
		_commit_far_chunk(_far_chunks[i], fdata)
	_update_grass_lod(player_chunk)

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
	# Main-thread work is strictly O(1): queue background WorkerThreadPool tasks + commit at most 1 ready chunk/frame!
	var player_chunk: int = int(floor(-player_z / CHUNK_LEN))
	var start_idx: int = player_chunk - 2

	# 1. Commit at most 1 finished near chunk from worker queue
	var ready_near_item: Dictionary = {}
	var ready_far_item: Dictionary = {}
	_worker_mutex.lock()
	if not _ready_near.is_empty():
		ready_near_item = _ready_near.pop_front()
	elif not _ready_far.is_empty():
		ready_far_item = _ready_far.pop_front()
	_worker_mutex.unlock()

	var needed_near: Dictionary = {}
	for i in range(POOL_CHUNKS):
		needed_near[start_idx + i] = true

	if not ready_near_item.is_empty() and int(ready_near_item["gen"]) == _stage_gen:
		var ridx: int = int(ready_near_item["index"])
		if needed_near.has(ridx):
			var already: bool = false
			for c in _chunks:
				if int(c["index"]) == ridx:
					already = true
					break
			if not already:
				for c in _chunks:
					if not needed_near.has(int(c["index"])):
						_commit_near_chunk(c, ready_near_item)
						break

	# 2. Queue background builds for any missing near chunks (+2 prefetch ahead so player NEVER outruns streaming)
	var existing_near: Dictionary = {}
	for c in _chunks:
		existing_near[int(c["index"])] = true

	var gen_snap: int = _stage_gen
	for i in range(POOL_CHUNKS + 2):
		var idx: int = start_idx + i
		if existing_near.has(idx):
			continue
		var should_queue: bool = false
		_worker_mutex.lock()
		if not _pending_near.has(idx):
			_pending_near[idx] = true
			should_queue = true
		_worker_mutex.unlock()
		if should_queue:
			var tid: int = WorkerThreadPool.add_task(_worker_build_near.bind(idx, gen_snap))
			_active_task_ids.append(tid)

	# 3. Far LOD chunks extending seamlessly out to ~880m ahead of player!
	var far_start_d: float = float(start_idx + POOL_CHUNKS - 1) * CHUNK_LEN
	var far_start_idx: int = int(floor(far_start_d / FAR_CHUNK_LEN))
	var needed_far: Dictionary = {}
	for i in range(FAR_POOL_CHUNKS):
		needed_far[far_start_idx + i] = true

	if not ready_far_item.is_empty() and int(ready_far_item["gen"]) == _stage_gen:
		var fidx: int = int(ready_far_item["index"])
		if needed_far.has(fidx):
			var already_f: bool = false
			for fc in _far_chunks:
				if int(fc["index"]) == fidx:
					already_f = true
					break
			if not already_f:
				for fc in _far_chunks:
					if not needed_far.has(int(fc["index"])):
						_commit_far_chunk(fc, ready_far_item)
						break

	var existing_far: Dictionary = {}
	for fc in _far_chunks:
		existing_far[int(fc["index"])] = true
	for i in range(FAR_POOL_CHUNKS):
		var fidx: int = far_start_idx + i
		if existing_far.has(fidx):
			continue
		var should_q_far: bool = false
		_worker_mutex.lock()
		if not _pending_far.has(fidx):
			_pending_far[fidx] = true
			should_q_far = true
		_worker_mutex.unlock()
		if should_q_far:
			var ftid: int = WorkerThreadPool.add_task(_worker_build_far.bind(fidx, gen_snap))
			_active_task_ids.append(ftid)

	# Periodically prune completed task IDs so the tracking array stays tiny
	if _active_task_ids.size() > 24:
		var still_running: Array[int] = []
		for tid in _active_task_ids:
			if not WorkerThreadPool.is_task_completed(tid):
				still_running.append(tid)
		_active_task_ids = still_running

	_update_grass_lod(player_chunk)

func _update_grass_lod(player_chunk: int) -> void:
	for c in _chunks:
		var idx: int = int(c["index"])
		var g_mmi := c["grass"] as MultiMeshInstance3D
		var dist_c: int = idx - player_chunk
		var max_c: int = int(c.get("grass_count", 0))
		if max_c > 0 and dist_c >= -1 and dist_c <= 2:
			g_mmi.visible = true
			g_mmi.multimesh.visible_instance_count = max_c
		elif max_c > 0 and dist_c >= 3 and dist_c <= 4:
			g_mmi.visible = true
			g_mmi.multimesh.visible_instance_count = int(float(max_c) * 0.48)
		else:
			g_mmi.visible = false

func _worker_build_near(chunk_idx: int, gen: int) -> void:
	var data: Dictionary = _compute_near_chunk_data(chunk_idx, gen)
	_worker_mutex.lock()
	if gen == _stage_gen:
		_ready_near.append(data)
	_pending_near.erase(chunk_idx)
	_worker_mutex.unlock()

func _worker_build_far(far_idx: int, gen: int) -> void:
	var data: Dictionary = _compute_far_chunk_data(far_idx, gen)
	_worker_mutex.lock()
	if gen == _stage_gen:
		_ready_far.append(data)
	_pending_far.erase(far_idx)
	_worker_mutex.unlock()

func _compute_near_chunk_data(chunk_idx: int, gen: int) -> Dictionary:
	# Pure math on worker thread: ZERO SceneTree / RenderingServer calls!
	# Snap x_origin to global STEP_X lattice so adjacent chunks share IDENTICAL boundary vertices (zero seams!)
	var z_start: float = -float(chunk_idx) * CHUNK_LEN
	var d_mid: float = float(chunk_idx) * CHUNK_LEN + CHUNK_LEN * 0.5
	var raw_x0: float = center_x(d_mid) - float(CELLS_X) * STEP_X * 0.5
	var x_origin: float = floor(raw_x0 / STEP_X) * STEP_X

	var vx_count: int = CELLS_X + 1
	var vz_count: int = CELLS_Z + 1
	var grid_total: int = vx_count * vz_count

	# Pre-compute height & lagoon grids ONCE (used for mesh, normals AND grass sampling!)
	var heights := PackedFloat32Array()
	heights.resize(grid_total)
	var l_rel := PackedFloat32Array()
	l_rel.resize(grid_total)
	var l_mask := PackedFloat32Array()
	l_mask.resize(grid_total)

	for iz in range(vz_count):
		var wz: float = z_start - float(iz) * STEP_Z
		for ix in range(vx_count):
			var wx: float = x_origin + float(ix) * STEP_X
			var vi: int = iz * vx_count + ix
			heights[vi] = height_at(wx, wz)
			var linfo: Vector2 = _lagoon_info_at(wx, wz)
			l_rel[vi] = linfo.x
			l_mask[vi] = linfo.y

	# Add a 2.8m downward skirt along front (iz=0) & back (iz=CELLS_Z) edges to guarantee ZERO sky tears!
	var skirt_verts: int = vx_count * 2
	var total_verts: int = grid_total + skirt_verts
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	verts.resize(total_verts)
	norms.resize(total_verts)
	uvs.resize(total_verts)
	colors.resize(total_verts)

	for iz in range(vz_count):
		var wz: float = z_start - float(iz) * STEP_Z
		for ix in range(vx_count):
			var wx: float = x_origin + float(ix) * STEP_X
			var vi: int = iz * vx_count + ix
			var wy: float = heights[vi]
			verts[vi] = Vector3(wx, wy, wz)
			# Fast central-difference normal from local grid (exact boundary match via analytical fallback on edges)
			var nrm: Vector3
			if ix > 0 and ix < CELLS_X and iz > 0 and iz < CELLS_Z:
				var hx: float = heights[vi + 1] - heights[vi - 1]
				var hz: float = heights[vi - vx_count] - heights[vi + vx_count]
				nrm = Vector3(-hx / (2.0 * STEP_X), 1.0, -hz / (2.0 * STEP_Z)).normalized()
			else:
				nrm = normal_at(wx, wz)
			norms[vi] = nrm
			uvs[vi] = Vector2(wx * 0.08, wz * 0.08)
			var rel_enc: float = clampf((l_rel[vi] + 5.0) / 10.0, 0.0, 1.0)
			colors[vi] = Color(rel_enc, l_mask[vi], 0.0, 1.0)

	# Skirt vertices for iz=0 (front) and iz=CELLS_Z (back)
	var front_skirt_base: int = grid_total
	var back_skirt_base: int = grid_total + vx_count
	for ix in range(vx_count):
		var vi_f: int = ix
		verts[front_skirt_base + ix] = verts[vi_f] - Vector3(0.0, 2.8, 0.0)
		norms[front_skirt_base + ix] = norms[vi_f]
		uvs[front_skirt_base + ix] = uvs[vi_f]
		colors[front_skirt_base + ix] = colors[vi_f]

		var vi_b: int = CELLS_Z * vx_count + ix
		verts[back_skirt_base + ix] = verts[vi_b] - Vector3(0.0, 2.8, 0.0)
		norms[back_skirt_base + ix] = norms[vi_b]
		uvs[back_skirt_base + ix] = uvs[vi_b]
		colors[back_skirt_base + ix] = colors[vi_b]

	var grid_tris_idx: int = CELLS_X * CELLS_Z * 6
	var skirt_tris_idx: int = CELLS_X * 2 * 6
	var indices := PackedInt32Array()
	indices.resize(grid_tris_idx + skirt_tris_idx)
	var ii: int = 0
	for iz in range(CELLS_Z):
		for ix in range(CELLS_X):
			var a: int = iz * vx_count + ix
			var b: int = a + 1
			var c: int = a + vx_count
			var d: int = c + 1
			indices[ii] = a;     indices[ii + 1] = c; indices[ii + 2] = b
			indices[ii + 3] = b; indices[ii + 4] = c; indices[ii + 5] = d
			ii += 6

	for ix in range(CELLS_X):
		# Front skirt (iz=0)
		var fa: int = ix
		var fb: int = ix + 1
		var fc: int = front_skirt_base + ix
		var fd: int = front_skirt_base + ix + 1
		indices[ii] = fa;     indices[ii + 1] = fb; indices[ii + 2] = fc
		indices[ii + 3] = fb; indices[ii + 4] = fd; indices[ii + 5] = fc
		ii += 6
		# Back skirt (iz=CELLS_Z)
		var ba: int = CELLS_Z * vx_count + ix
		var bb: int = ba + 1
		var bc: int = back_skirt_base + ix
		var bd: int = back_skirt_base + ix + 1
		indices[ii] = ba;     indices[ii + 1] = bc; indices[ii + 2] = bb
		indices[ii + 3] = bb; indices[ii + 4] = bc; indices[ii + 5] = bd
		ii += 6

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices

	# Build grass MultiMesh PackedFloat32Array buffer (12 floats per instance) by bilinearly sampling our local grid!
	var grass_buf := PackedFloat32Array()
	grass_buf.resize(GRASS_TUFTS_PER_CHUNK * 12)
	var rng := RandomNumberGenerator.new()
	rng.seed = (stage_seed ^ (chunk_idx * 73856093)) & 0x7fffffff

	var count: int = 0
	var attempts: int = 0
	var max_x: float = x_origin + float(CELLS_X - 1) * STEP_X
	while count < GRASS_TUFTS_PER_CHUNK and attempts < GRASS_TUFTS_PER_CHUNK * 3:
		attempts += 1
		var lz: float = rng.randf_range(0.05, CHUNK_LEN - 0.05)
		var wz: float = z_start - lz
		var cx: float = center_x(-wz)
		var wx: float = clampf(cx + rng.randf_range(-36.0, 36.0), x_origin + 0.1, max_x - 0.1)

		var gx: float = (wx - x_origin) / STEP_X
		var gz: float = lz / STEP_Z
		var ix0: int = clampi(int(gx), 0, CELLS_X - 1)
		var iz0: int = clampi(int(gz), 0, CELLS_Z - 1)
		var fx: float = gx - float(ix0)
		var fz: float = gz - float(iz0)

		var v00: int = iz0 * vx_count + ix0
		var v10: int = v00 + 1
		var v01: int = v00 + vx_count
		var v11: int = v01 + 1

		var lm: float = maxf(maxf(l_mask[v00], l_mask[v10]), maxf(l_mask[v01], l_mask[v11]))
		var lr: float = minf(minf(l_rel[v00], l_rel[v10]), minf(l_rel[v01], l_rel[v11]))
		if lm > 0.15 and lr < 1.35:
			continue

		var ny: float = norms[v00].y
		if ny < 0.84:
			continue

		var h0: float = lerpf(heights[v00], heights[v10], fx)
		var h1: float = lerpf(heights[v01], heights[v11], fx)
		var wy: float = lerpf(h0, h1, fz) - 0.04

		var sc: float = rng.randf_range(0.88, 1.48)
		var rot_y: float = rng.randf_range(0.0, TAU)
		var cr: float = cos(rot_y) * sc * 1.15
		var sr: float = sin(rot_y) * sc * 1.15
		var bi: int = count * 12
		# Godot MultiMesh TRANSFORM_3D row-major 3x4 layout:
		# Row 0: bx.x, by.x, bz.x, origin.x
		# Row 1: bx.y, by.y, bz.y, origin.y
		# Row 2: bx.z, by.z, bz.z, origin.z
		grass_buf[bi + 0] = cr;   grass_buf[bi + 1] = 0.0; grass_buf[bi + 2] = sr;   grass_buf[bi + 3] = wx
		grass_buf[bi + 4] = 0.0;  grass_buf[bi + 5] = sc;  grass_buf[bi + 6] = 0.0;  grass_buf[bi + 7] = wy
		grass_buf[bi + 8] = -sr;  grass_buf[bi + 9] = 0.0; grass_buf[bi + 10] = cr;  grass_buf[bi + 11] = wz
		count += 1

	return {
		"index": chunk_idx,
		"gen": gen,
		"arrays": arrays,
		"grass_buf": grass_buf,
		"grass_count": count,
	}

func _compute_far_chunk_data(far_idx: int, gen: int) -> Dictionary:
	# Lightweight far-horizon terrain chunk (coarse 8m grid, zero grass, downward skirt) extending to ~880m!
	var z_start: float = -float(far_idx) * FAR_CHUNK_LEN
	var d_mid: float = float(far_idx) * FAR_CHUNK_LEN + FAR_CHUNK_LEN * 0.5
	var raw_x0: float = center_x(d_mid) - float(FAR_CELLS_X) * FAR_STEP_X * 0.5
	var x_origin: float = floor(raw_x0 / FAR_STEP_X) * FAR_STEP_X

	var vx_count: int = FAR_CELLS_X + 1
	var vz_count: int = FAR_CELLS_Z + 1
	var grid_total: int = vx_count * vz_count

	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	verts.resize(grid_total)
	norms.resize(grid_total)
	uvs.resize(grid_total)
	colors.resize(grid_total)

	for iz in range(vz_count):
		var wz: float = z_start - float(iz) * FAR_STEP_Z
		for ix in range(vx_count):
			var wx: float = x_origin + float(ix) * FAR_STEP_X
			var vi: int = iz * vx_count + ix
			var wy: float = height_at(wx, wz) - 0.18 # slightly below near chunks so overlap never z-fights
			verts[vi] = Vector3(wx, wy, wz)
			norms[vi] = normal_at(wx, wz)
			uvs[vi] = Vector2(wx * 0.08, wz * 0.08)
			var linfo: Vector2 = _lagoon_info_at(wx, wz)
			var rel_enc: float = clampf((linfo.x + 5.0) / 10.0, 0.0, 1.0)
			colors[vi] = Color(rel_enc, linfo.y, 0.0, 1.0)

	var indices := PackedInt32Array()
	indices.resize(FAR_CELLS_X * FAR_CELLS_Z * 6)
	var ii: int = 0
	for iz in range(FAR_CELLS_Z):
		for ix in range(FAR_CELLS_X):
			var a: int = iz * vx_count + ix
			var b: int = a + 1
			var c: int = a + vx_count
			var d: int = c + 1
			indices[ii] = a;     indices[ii + 1] = c; indices[ii + 2] = b
			indices[ii + 3] = b; indices[ii + 4] = c; indices[ii + 5] = d
			ii += 6

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	return {"index": far_idx, "gen": gen, "arrays": arrays}

func _commit_near_chunk(slot: Dictionary, data: Dictionary) -> void:
	var mi := slot["node"] as MeshInstance3D
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data["arrays"])
	mi.mesh = mesh
	mi.visible = true

	var g_mmi := slot["grass"] as MultiMeshInstance3D
	var mm := g_mmi.multimesh
	mm.buffer = data["grass_buf"]
	var cnt: int = int(data["grass_count"])
	mm.visible_instance_count = cnt
	slot["grass_count"] = cnt
	slot["index"] = int(data["index"])

func _commit_far_chunk(slot: Dictionary, data: Dictionary) -> void:
	var mi := slot["node"] as MeshInstance3D
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data["arrays"])
	mi.mesh = mesh
	mi.visible = true
	slot["index"] = int(data["index"])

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

		# Smooth sculpted mossy river-boulders (rideable & launchable!)
		if rng.randf() < 0.45:
			var rside: float = -1.0 if rng.randf() < 0.5 else 1.0
			var rx: float = cx + rside * rng.randf_range(9.5, 22.0)
			var rz: float = -d - rng.randf_range(6.0, 18.0)
			if not is_near_water(rx, rz, 6.0) and normal_at(rx, rz).y >= 0.82:
				var rsc: float = rng.randf_range(1.5, 2.4)
				var rgy: float = height_at(rx, rz)
				var rmi := MeshInstance3D.new()
				rmi.mesh = _boulder_mesh
				rmi.material_override = _boulder_mat
				rmi.position = Vector3(rx, rgy - 0.22, rz)
				rmi.rotation = Vector3(rng.randf_range(-0.08, 0.08), rng.randf_range(0.0, TAU), rng.randf_range(-0.08, 0.08))
				rmi.scale = Vector3(rsc * 1.18, rsc * 0.82, rsc * 1.05)
				rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				_props_root.add_child(rmi)
				rideables.append({
					"x": rx, "z": rz,
					"top_y": rgy + rsc * 0.88,
					"radius": rsc * 1.20,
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
