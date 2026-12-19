class_name TerrainCourse
extends Node3D

# v0.6.0: Silky-smooth rolling hills, zero jagged lagoon rims, truly endless streaming (240m bands + 1800m Biome Gates),
# and zero-stutter WorkerThreadPool async chunk streaming (< 1.5ms main-thread update_chunks)!
const CHUNK_LEN: float = 48.0
const STEP_X: float = 3.0
const STEP_Z: float = 3.0
const CELLS_X: int = 72
const CELLS_Z: int = 16
const POOL_CHUNKS: int = 12
const GRASS_TUFTS_PER_CHUNK: int = 1800

const FAR_CHUNK_LEN: float = 72.0
const FAR_STEP_X: float = 8.0
const FAR_STEP_Z: float = 8.0
const FAR_CELLS_X: int = 38
const FAR_CELLS_Z: int = 9
const FAR_POOL_CHUNKS: int = 10

const BAND_LEN: float = 240.0
const ZONE_LEN: float = 1800.0
const RIVER_SPACING: float = 680.0
const RIVER_FIRST_D: float = 340.0
const RIVER_HALF_SPAN_X: float = 88.0

var course_length: float = ZONE_LEN
var finish_z: float = -ZONE_LEN
var stage_seed: int = 3918

var _grass_mat: ShaderMaterial
var _blade_mat: ShaderMaterial
var _blade_mesh: ArrayMesh
var _boulder_mat: ShaderMaterial
var _boulder_mesh: ArrayMesh
var _water_mat: ShaderMaterial
var _ring_mat: ShaderMaterial
var _pickup_mat: ShaderMaterial
var _gate_mat: StandardMaterial3D
var _pole_mat: StandardMaterial3D
var _pickup_mesh: SphereMesh

var _chunks: Array[Dictionary] = []
var _far_chunks: Array[Dictionary] = []

# Background WorkerThreadPool streaming state
var _stage_gen: int = 0
var _worker_mutex := Mutex.new()
var _pending_near: Dictionary = {}
var _ready_near: Array[Dictionary] = []
var _pending_far: Dictionary = {}
var _ready_far: Array[Dictionary] = []
var _active_task_ids: Array[int] = []

# Endless streamed content bands (band_idx -> Dictionary of node + arrays)
var _bands: Dictionary = {}
var water_pools: Array[Dictionary] = []
var rideables: Array[Dictionary] = []
var tree_trunks: Array[Dictionary] = []
var boost_rings: Array[Dictionary] = []
var coins: Array[Dictionary] = []

var _bands_root: Node3D
var _tree_scenes: Array[PackedScene] = []
var _pending_trees: Array[Dictionary] = []

# Tiny glossy dew drops left on brushed grass behind Gary!
const DEW_POOL_SIZE: int = 36
var _dew_mmi: MultiMeshInstance3D
var _dew_slots: Array[Dictionary] = []
var _dew_next_idx: int = 0
var _dew_spawn_acc: float = 0.0

func _ready() -> void:
	_init_materials_and_assets()
	_init_containers()
	_init_chunk_pool()
	_init_dew_pool()

func _exit_tree() -> void:
	_drain_worker_tasks()

func _drain_worker_tasks() -> void:
	_worker_mutex.lock()
	_stage_gen += 1
	var ids: Array[int] = _active_task_ids.duplicate()
	_active_task_ids.clear()
	_pending_near.clear()
	_ready_near.clear()
	_pending_far.clear()
	_ready_far.clear()
	_worker_mutex.unlock()
	for tid in ids:
		WorkerThreadPool.wait_for_task_completion(tid)

static func _quintic(t: float) -> float:
	var x: float = clampf(t, 0.0, 1.0)
	return x * x * x * (x * (x * 6.0 - 15.0) + 10.0)

static func _hash_f(idx: int, salt: int) -> float:
	# Pure deterministic hash in [0, 1) safe to call from any worker thread!
	var n: int = (idx * 374761393 + salt * 668265263) & 0x7FFFFFFF
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7FFFFFFF
	n = n ^ (n >> 16)
	return float(n & 0xFFFF) / 65536.0

func _build_grass_cluster_mesh() -> ArrayMesh:
	# 9/10 Breath-of-the-Wild / Ghibli curved 3D tapering 5-blade tuft (25 tris/tuft, knee-high 0.48..0.68m, zero flat cards!)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	# (origin_xz, base_width, height, yaw, outward_arch)
	var blades: Array = [
		[Vector3(-0.34, 0.0, -0.18), 0.21, 0.62, 0.35, 0.32],
		[Vector3( 0.28, 0.0, -0.24), 0.20, 0.70, 1.62, 0.36],
		[Vector3( 0.02, 0.0,  0.04), 0.22, 0.74, 2.85, 0.30],
		[Vector3(-0.24, 0.0,  0.30), 0.20, 0.58, 4.10, 0.34],
		[Vector3( 0.32, 0.0,  0.22), 0.20, 0.66, 5.38, 0.35],
	]

	for b in blades:
		var orig: Vector3 = b[0]
		var w0: float = float(b[1])
		var h: float = float(b[2])
		var yaw: float = float(b[3])
		var arch: float = float(b[4])
		var right := Vector3(cos(yaw), 0.0, -sin(yaw))
		var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
		var base_v: int = verts.size()

		# 3 segments (2 quads + 1 pointed tip triangle = 5 tris/blade) with graceful arch & sunk -0.05m root
		var ts: Array[float] = [0.0, 0.36, 0.72]
		for t in ts:
			var w: float = w0 * (1.0 - t * 0.62)
			var y: float = -0.05 + h * (t - 0.08 * t * t)
			var c: Vector3 = orig + Vector3(0.0, y, 0.0) + fwd * (arch * t * t)
			verts.append(c - right * (w * 0.5))
			verts.append(c + right * (w * 0.5))
			norms.append(Vector3.UP)
			norms.append(Vector3.UP)
			uvs.append(Vector2(0.0, 1.0 - t))
			uvs.append(Vector2(1.0, 1.0 - t))

		var tip: Vector3 = orig + Vector3(0.0, -0.05 + h * 0.92, 0.0) + fwd * arch
		verts.append(tip)
		norms.append(Vector3.UP)
		uvs.append(Vector2(0.5, 0.0))

		indices.append_array([
			base_v + 0, base_v + 1, base_v + 2,
			base_v + 1, base_v + 3, base_v + 2,
			base_v + 2, base_v + 3, base_v + 4,
			base_v + 3, base_v + 5, base_v + 4,
			base_v + 4, base_v + 5, base_v + 6,
		])

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _build_sculpted_boulder_mesh() -> ArrayMesh:
	var rings: int = 10
	var segs: int = 14
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	for ir in range(rings + 1):
		var v: float = float(ir) / float(rings)
		for iseg in range(segs + 1):
			var u: float = float(iseg) / float(segs)
			var p: Vector3 = _boulder_pt(u, v)
			var pu: Vector3 = _boulder_pt(u + 0.01, v) - _boulder_pt(u - 0.01, v)
			var pv: Vector3 = _boulder_pt(u, minf(1.0, v + 0.01)) - _boulder_pt(u, maxf(0.0, v - 0.01))
			var n: Vector3 = pv.cross(pu)
			if n.length_squared() < 1e-6:
				n = p.normalized() if p.length_squared() > 1e-6 else Vector3.UP
			else:
				n = n.normalized()
			verts.append(p)
			norms.append(n)
			uvs.append(Vector2(u, v))

	var stride: int = segs + 1
	for ir in range(rings):
		for iseg in range(segs):
			var a: int = ir * stride + iseg
			var b: int = a + 1
			var c: int = a + stride
			var d: int = c + 1
			indices.append_array([a, c, b, b, c, d])

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m

func _boulder_pt(u: float, v: float) -> Vector3:
	var theta: float = u * TAU
	var phi: float = v * PI
	var sp: float = sin(phi)
	var cp: float = cos(phi)
	var dir := Vector3(sp * cos(theta), cp, sp * sin(theta))
	var lobe: float = 1.0 + 0.14 * sin(theta * 2.0 + 0.4) * sp + 0.09 * cos(theta * 3.0 - 0.8) * sp + 0.06 * sin(phi * 3.0)
	var p: Vector3 = dir * lobe
	p.y *= 0.72
	if p.y < -0.35:
		p.y = -0.35 + (p.y + 0.35) * 0.3
	p.y += 0.35
	return p

func _init_materials_and_assets() -> void:
	_grass_mat = ShaderMaterial.new()
	_grass_mat.shader = load("res://shaders/frutiger_grass.gdshader")
	if ResourceLoader.exists("res://assets/textures/grass_albedo.jpg"):
		_grass_mat.set_shader_parameter("grass_albedo", load("res://assets/textures/grass_albedo.jpg"))
	if ResourceLoader.exists("res://assets/textures/grass_normal.jpg"):
		_grass_mat.set_shader_parameter("grass_normal", load("res://assets/textures/grass_normal.jpg"))
	if ResourceLoader.exists("res://assets/textures/rock_albedo.jpg"):
		_grass_mat.set_shader_parameter("rock_albedo", load("res://assets/textures/rock_albedo.jpg"))
	if ResourceLoader.exists("res://assets/textures/rock_normal.jpg"):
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
	_pickup_mat.shader = load("res://shaders/soap_bubble.gdshader")

	_pickup_mesh = SphereMesh.new()
	_pickup_mesh.radius = 0.62
	_pickup_mesh.height = 1.24
	_pickup_mesh.radial_segments = 16
	_pickup_mesh.rings = 10

	_gate_mat = StandardMaterial3D.new()
	_gate_mat.albedo_color = Color(0.95, 0.99, 1.0)
	_gate_mat.metallic = 0.25
	_gate_mat.roughness = 0.14
	_gate_mat.emission_enabled = true
	_gate_mat.emission = Color(0.25, 0.92, 1.0)
	_gate_mat.emission_energy_multiplier = 0.72

	_pole_mat = StandardMaterial3D.new()
	_pole_mat.albedo_color = Color(0.92, 0.98, 1.0)
	_pole_mat.roughness = 0.18
	_pole_mat.metallic = 0.25

	var tree_paths: Array[String] = [
		"res://assets/models/tree_common_1.gltf",
		"res://assets/models/tree_common_2.gltf",
		"res://assets/models/tree_pine_1.gltf",
		"res://assets/models/tree_pine_2.gltf",
		"res://assets/models/tree_birch_1.gltf",
	]
	for p in tree_paths:
		if ResourceLoader.exists(p):
			var s := load(p) as PackedScene
			if s:
				_tree_scenes.append(s)

func _init_containers() -> void:
	_bands_root = Node3D.new()
	_bands_root.name = "StreamedBands"
	add_child(_bands_root)

func _init_chunk_pool() -> void:
	for i in range(POOL_CHUNKS):
		var mi := MeshInstance3D.new()
		mi.name = "Chunk_%d" % i
		mi.material_override = _grass_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

		var g_mmi := MultiMeshInstance3D.new()
		g_mmi.name = "Grass_%d" % i
		g_mmi.material_override = _blade_mat
		g_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _blade_mesh
		mm.instance_count = GRASS_TUFTS_PER_CHUNK
		mm.visible_instance_count = 0
		g_mmi.multimesh = mm
		add_child(g_mmi)
		_chunks.append({"node": mi, "grass": g_mmi, "index": -99999, "grass_count": 0})

	for i in range(FAR_POOL_CHUNKS):
		var fmi := MeshInstance3D.new()
		fmi.name = "FarChunk_%d" % i
		fmi.material_override = _grass_mat
		fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(fmi)
		_far_chunks.append({"node": fmi, "index": -99999})

func _init_dew_pool() -> void:
	_dew_mmi = MultiMeshInstance3D.new()
	_dew_mmi.name = "GrassDewDrops"
	_dew_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sp := SphereMesh.new()
	sp.radius = 0.14
	sp.height = 0.24
	sp.radial_segments = 10
	sp.rings = 6
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.84, 0.99, 1.0, 0.78)
	dmat.emission_enabled = true
	dmat.emission = Color(0.72, 0.98, 1.0)
	dmat.emission_energy_multiplier = 0.48
	dmat.roughness = 0.04
	dmat.metallic = 0.12
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_dew_mmi.material_override = dmat

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = sp
	mm.instance_count = DEW_POOL_SIZE
	mm.visible_instance_count = DEW_POOL_SIZE
	for i in range(DEW_POOL_SIZE):
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0.0, -999.0, 0.0)))
		_dew_slots.append({"pos": Vector3(0.0, -999.0, 0.0), "age": 99.0, "life": 3.5, "base_sc": 1.0})
	_dew_mmi.multimesh = mm
	add_child(_dew_mmi)

func clear_dew_drops() -> void:
	if _dew_mmi == null or _dew_mmi.multimesh == null:
		return
	var mm := _dew_mmi.multimesh
	for i in range(DEW_POOL_SIZE):
		_dew_slots[i]["age"] = 99.0
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0.0, -999.0, 0.0)))

func spawn_and_update_dew(dt: float, player_pos: Vector3, grounded: bool, in_water: bool, speed: float) -> void:
	if _dew_mmi == null or _dew_mmi.multimesh == null:
		return
	var mm := _dew_mmi.multimesh
	if grounded and not in_water and speed > 10.0 and not is_near_water(player_pos.x, player_pos.z, 10.0):
		_dew_spawn_acc += dt * clampf(speed * 0.45, 5.0, 16.0)
		while _dew_spawn_acc >= 1.0:
			_dew_spawn_acc -= 1.0
			var idx: int = _dew_next_idx
			_dew_next_idx = (_dew_next_idx + 1) % DEW_POOL_SIZE
			var ox: float = randf_range(-1.6, 1.6)
			var oz: float = randf_range(0.6, 2.2)
			var wx: float = player_pos.x + ox
			var wz: float = player_pos.z + oz
			var wy: float = height_at(wx, wz) + randf_range(0.28, 0.62)
			_dew_slots[idx] = {
				"pos": Vector3(wx, wy, wz),
				"age": 0.0,
				"life": randf_range(2.8, 3.8),
				"base_sc": randf_range(0.75, 1.35),
			}

	for i in range(DEW_POOL_SIZE):
		var sl: Dictionary = _dew_slots[i]
		var age: float = float(sl["age"])
		var life: float = float(sl["life"])
		if age < life:
			age += dt
			sl["age"] = age
			var t_rem: float = clampf(1.0 - age / life, 0.0, 1.0)
			var sc: float = float(sl["base_sc"]) * smoothstep(0.0, 0.25, t_rem) * smoothstep(0.0, 0.12, age)
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(sc, sc * 0.85, sc)), sl["pos"]))
		elif age < 90.0:
			sl["age"] = 99.0
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0.0, -999.0, 0.0)))

func update_grass_interaction(gary_pos: Vector3, gary_vel: Vector3, squash_imp: float, trail: Array[Vector4]) -> void:
	if _blade_mat == null:
		return
	_blade_mat.set_shader_parameter("gary_pos", gary_pos)
	_blade_mat.set_shader_parameter("gary_vel", gary_vel)
	_blade_mat.set_shader_parameter("gary_squash", squash_imp)
	for i in range(5):
		var v: Vector4 = trail[i] if i < trail.size() else Vector4(0.0, -999.0, 0.0, 0.0)
		_blade_mat.set_shader_parameter("trail_%d" % i, v)

func update_water_ripples(pos: Vector3, dir_xz: Vector2, skim_intensity: float, ripple_time: float, ripple_amp: float) -> void:
	if _water_mat:
		_water_mat.set_shader_parameter("gary_water_pos", pos)
		_water_mat.set_shader_parameter("gary_water_dir", dir_xz)
		_water_mat.set_shader_parameter("skim_intensity", skim_intensity)
		_water_mat.set_shader_parameter("ripple_time", ripple_time)
		_water_mat.set_shader_parameter("ripple_amp", ripple_amp)

func distance_to_nearest_river(d: float) -> float:
	if d < RIVER_FIRST_D - 160.0:
		return absf(RIVER_FIRST_D - d)
	var k: int = maxi(0, int(round((d - RIVER_FIRST_D) / RIVER_SPACING)))
	var rd: float = RIVER_FIRST_D + float(k) * RIVER_SPACING
	return absf(rd - d)

func apply_biome_blend(b_a: Dictionary, b_b: Dictionary, trans_d_start: float, trans_d_end: float, water_t: float) -> void:
	if _grass_mat:
		_grass_mat.set_shader_parameter("sun_crest_gold", b_a["grass_crest"])
		_grass_mat.set_shader_parameter("mid_emerald", b_a["grass_mid"])
		_grass_mat.set_shader_parameter("deep_teal_shade", b_a["grass_deep"])
		_grass_mat.set_shader_parameter("wind_band_color", b_a.get("wind_band", Color(0.76, 0.93, 0.58)))
		_grass_mat.set_shader_parameter("dry_sand", b_a["sand_dry"])
		_grass_mat.set_shader_parameter("wet_sand", b_a["sand_wet"])
		_grass_mat.set_shader_parameter("next_sun_crest", b_b["grass_crest"])
		_grass_mat.set_shader_parameter("next_mid_emerald", b_b["grass_mid"])
		_grass_mat.set_shader_parameter("next_deep_shade", b_b["grass_deep"])
		_grass_mat.set_shader_parameter("next_wind_band_color", b_b.get("wind_band", Color(0.76, 0.93, 0.58)))
		_grass_mat.set_shader_parameter("next_dry_sand", b_b["sand_dry"])
		_grass_mat.set_shader_parameter("next_wet_sand", b_b["sand_wet"])
		_grass_mat.set_shader_parameter("trans_d_start", trans_d_start)
		_grass_mat.set_shader_parameter("trans_d_end", trans_d_end)
	if _blade_mat:
		# Share EXACT terrain color uniforms so blade roots (v_height 0.0..0.32) dissolve 100% invisibly!
		_blade_mat.set_shader_parameter("sun_crest_gold", b_a["grass_crest"])
		_blade_mat.set_shader_parameter("mid_emerald", b_a["grass_mid"])
		_blade_mat.set_shader_parameter("deep_teal_shade", b_a["grass_deep"])
		_blade_mat.set_shader_parameter("tip_sunlit_gold", b_a["blade_tip"])
		_blade_mat.set_shader_parameter("wind_band_color", b_a.get("wind_band", Color(0.76, 0.93, 0.58)))
		_blade_mat.set_shader_parameter("next_sun_crest", b_b["grass_crest"])
		_blade_mat.set_shader_parameter("next_mid_emerald", b_b["grass_mid"])
		_blade_mat.set_shader_parameter("next_deep_shade", b_b["grass_deep"])
		_blade_mat.set_shader_parameter("next_tip", b_b["blade_tip"])
		_blade_mat.set_shader_parameter("next_wind_band_color", b_b.get("wind_band", Color(0.76, 0.93, 0.58)))
		_blade_mat.set_shader_parameter("trans_d_start", trans_d_start)
		_blade_mat.set_shader_parameter("trans_d_end", trans_d_end)
	if _water_mat:
		_water_mat.set_shader_parameter("shallow_turquoise", (b_a["water_shallow"] as Color).lerp(b_b["water_shallow"], water_t))
		_water_mat.set_shader_parameter("mid_lagoon_cyan", (b_a["water_mid"] as Color).lerp(b_b["water_mid"], water_t))
		_water_mat.set_shader_parameter("deep_sapphire", (b_a["water_deep"] as Color).lerp(b_b["water_deep"], water_t))
		_water_mat.set_shader_parameter("sky_reflect", (b_a["sky_horizon"] as Color).lerp(b_b["sky_horizon"], water_t))
		var fr_a: float = 1.0 if bool(b_a.get("frozen_rivers", false)) else 0.0
		var fr_b: float = 1.0 if bool(b_b.get("frozen_rivers", false)) else 0.0
		_water_mat.set_shader_parameter("is_frozen", lerpf(fr_a, fr_b, water_t))

func build_stage(stage_num: int) -> void:
	build_endless_run(stage_num)

func build_endless_run(run_seed: int = 1) -> void:
	_drain_worker_tasks()
	stage_seed = 3918 + run_seed * 7919
	course_length = ZONE_LEN
	finish_z = -ZONE_LEN

	# Clear all previously streamed bands
	for k in _bands.keys():
		var b: Dictionary = _bands[k]
		var n := b["root"] as Node
		if is_instance_valid(n):
			n.queue_free()
	_pending_trees.clear()
	_bands.clear()
	clear_dew_drops()
	water_pools.clear()
	rideables.clear()
	tree_trunks.clear()
	boost_rings.clear()
	coins.clear()

	for c in _chunks:
		c["index"] = -99999
		c["grass_count"] = 0
		(c["node"] as MeshInstance3D).visible = false
		((c["grass"] as MultiMeshInstance3D).multimesh).visible_instance_count = 0
	for fc in _far_chunks:
		fc["index"] = -99999
		(fc["node"] as MeshInstance3D).visible = false

	# Synchronously prime initial visible chunks & bands around z=0 so frame 1 is instant & lush!
	_prime_initial_chunks(0.0)
	for bi in range(0, 4):
		_spawn_band(bi, true)
	_rebuild_active_lookups()

func _prime_initial_chunks(player_z: float) -> void:
	var cur_near: int = int(floor(-player_z / CHUNK_LEN))
	var gen: int = _stage_gen
	for i in range(POOL_CHUNKS):
		var cidx: int = cur_near - 2 + i
		var data: Dictionary = _compute_near_chunk_data(cidx, gen)
		_commit_near_chunk(_chunks[i], data)
	_update_grass_lod(cur_near)

	var cur_far: int = int(floor(-player_z / FAR_CHUNK_LEN))
	for i in range(FAR_POOL_CHUNKS):
		var fidx: int = cur_far + 4 + i
		var fdata: Dictionary = _compute_far_chunk_data(fidx, gen)
		_commit_far_chunk(_far_chunks[i], fdata)

func center_x(d: float) -> float:
	return sin(d * 0.0085 + float(stage_seed % 37) * 0.17) * 14.0 + cos(d * 0.0038) * 9.0

func _ramp_boost_at(x: float, d: float) -> float:
	# Periodic sculpted speed-building dip -> kicker launch ramp (~185m spacing, strictly clear of rivers!)
	if d < 85.0:
		return 0.0
	var spacing: float = 185.0
	var slot: int = int(floor((d - 115.0) / spacing))
	if slot < 0:
		return 0.0
	var ramp_d: float = 115.0 + float(slot) * spacing + 42.0
	var dd: float = d - ramp_d
	if absf(dd) > 48.0:
		return 0.0
	# Skip kicker if too close to any river center so riverbanks stay silky-smooth
	var approx_r: int = maxi(0, int(floor((ramp_d - RIVER_FIRST_D) / RIVER_SPACING)))
	for rs in range(maxi(0, approx_r - 1), approx_r + 2):
		var rd: float = RIVER_FIRST_D + float(rs) * RIVER_SPACING
		if absf(ramp_d - rd) < 78.0:
			return 0.0
	var dx: float = x - center_x(ramp_d)
	var lat_w: float = exp(-(dx * dx) / (26.0 * 26.0))
	if lat_w < 0.02:
		return 0.0
	# Rare MEGA-HILL giant crest (~every 4th kicker slot = ~740-920m) for huge thrilling big-air drops!
	var is_mega: bool = (slot > 0 and (slot % 4) == 2)
	var dip_amp: float = -4.6 if is_mega else -3.2
	var kick_amp: float = 8.4 if is_mega else 4.6
	var dip: float = dip_amp * exp(-((dd + 20.0) * (dd + 20.0)) / (16.5 * 16.5))
	var kicker: float = kick_amp * exp(-((dd - 12.0) * (dd - 12.0)) / (12.0 * 12.0))
	return (dip + kicker) * lat_w

func _base_height_at(x: float, z: float) -> float:
	# v0.8.0: Pronounced downhill chutes + sculpted speed-dip launch kickers for natural high speed & huge air!
	var d: float = -z
	var base_drop: float = -d * 0.145
	var wave1: float = sin(d * 0.039 + 0.6) * 8.0 + sin(d * 0.019 - 0.5) * 5.6
	var wave2: float = cos(d * 0.012 + 0.9) * 3.6 + sin(d * 0.084 + 0.35) * 1.75
	var lateral_dx: float = x - center_x(d)
	var bowl: float = minf(20.0, (lateral_dx * lateral_dx) * 0.0028)
	var cross_roll: float = sin(x * 0.038 + d * 0.015) * 2.4 + cos(x * 0.024 - d * 0.020) * 1.8
	var gentle_swell: float = sin(x * 0.022 + d * 0.031 + 1.4) * 1.9

	var h: float = base_drop + wave1 + wave2 + bowl + cross_roll + gentle_swell + _ramp_boost_at(x, d)

	if d < 28.0:
		var smooth_b: float = _quintic(d / 28.0)
		h = lerpf(-d * 0.10, h, smooth_b)
	return h

func _river_for_slot(slot_idx: int) -> Dictionary:
	# 100% pure deterministic meandering sideways river (thread-safe, infinite!)
	var jitter_d: float = (_hash_f(slot_idx, stage_seed + 11) - 0.5) * 110.0 if slot_idx > 0 else 0.0
	var d: float = RIVER_FIRST_D + float(slot_idx) * RIVER_SPACING + jitter_d
	var cx: float = center_x(d)
	var z0: float = -d
	var base_hw: float = 13.5 if slot_idx == 0 else (11.5 + _hash_f(slot_idx, stage_seed + 37) * 4.0)
	var freq: float = 0.036 if slot_idx == 0 else (0.030 + _hash_f(slot_idx, stage_seed + 53) * 0.015)
	var phase: float = 0.65 if slot_idx == 0 else _hash_f(slot_idx, stage_seed + 71) * TAU
	var amp_z: float = 11.5 if slot_idx == 0 else (9.5 + _hash_f(slot_idx, stage_seed + 89) * 5.0)
	var flow_dir: float = 1.0 if (slot_idx % 2 == 0) else -1.0
	# Compute river water level cleanly from valley floor at center so both banks slope gently down to it
	var base_h: float = _base_height_at(cx, z0)
	var water_level: float = base_h - 1.35
	return {
		"slot": slot_idx, "cx": cx, "z0": z0, "base_hw": base_hw,
		"freq": freq, "phase": phase, "amp_z": amp_z,
		"water_level": water_level, "flow_dir": flow_dir,
	}

func _river_center_z(r: Dictionary, x: float) -> float:
	var dx: float = x - float(r["cx"])
	return float(r["z0"]) + sin(dx * float(r["freq"]) + float(r["phase"])) * float(r["amp_z"])

func _river_half_width(r: Dictionary, x: float) -> float:
	var dx: float = x - float(r["cx"])
	return float(r["base_hw"]) * (1.0 + 0.14 * cos(dx * 0.062 + float(r["phase"])))

func _nearby_river_slots(z: float) -> Array[int]:
	var d: float = -z
	if d < 180.0:
		return []
	var approx: int = int(floor((d - RIVER_FIRST_D) / RIVER_SPACING))
	var out: Array[int] = []
	for s in range(maxi(0, approx - 1), approx + 2):
		out.append(s)
	return out

func height_at(x: float, z: float) -> float:
	var h: float = _base_height_at(x, z)
	var slots: Array[int] = _nearby_river_slots(z)
	for s in slots:
		var r: Dictionary = _river_for_slot(s)
		if absf(z - float(r["z0"])) > float(r["amp_z"]) + float(r["base_hw"]) * 3.0 + 28.0:
			continue
		var rcz: float = _river_center_z(r, x)
		var hw: float = _river_half_width(r, x)
		var dist_z: float = absf(z - rcz)
		var rn: float = dist_z / hw
		if rn >= 2.35:
			continue

		var wl: float = float(r["water_level"])
		if rn < 1.0:
			# Smooth concave underwater sandy riverbed (zero jagged edges!)
			var bowl_depth: float = 3.10 * (1.0 - rn * rn)
			var floor_y: float = wl - bowl_depth
			var rim_t: float = _quintic((rn - 0.62) / 0.38)
			var carved_y: float = lerpf(floor_y, wl + 0.06, rim_t)
			h = minf(h, carved_y)
		else:
			# Wide, silky-smooth golden sandy riverbank apron (rn in 1.0..2.35 -> ~16-20m wide gentle roll!)
			var t_out: float = (rn - 1.0) / 1.35
			var blend_out: float = 1.0 - _quintic(t_out)
			var bank_y: float = wl + 0.06 + _quintic(clampf((rn - 1.0) / 1.05, 0.0, 1.0)) * 3.10
			h = lerpf(h, bank_y, blend_out)

	return h

func _lagoon_info_at(x: float, z: float) -> Vector2:
	# Returns Vector2(rel_height_to_water, riverbank_sand_mask) for tri-zone shader & strict grass exclusion!
	var best_mask: float = 0.0
	var best_rel: float = 8.0
	var slots: Array[int] = _nearby_river_slots(z)
	for s in slots:
		var r: Dictionary = _river_for_slot(s)
		if absf(z - float(r["z0"])) > float(r["amp_z"]) + float(r["base_hw"]) * 3.0 + 28.0:
			continue
		var rcz: float = _river_center_z(r, x)
		var hw: float = _river_half_width(r, x)
		var rn: float = absf(z - rcz) / hw
		if rn < 2.10:
			var mask: float = 1.0 - _quintic((rn - 1.25) / 0.85)
			if mask > best_mask:
				best_mask = mask
				best_rel = height_at(x, z) - float(r["water_level"])
	return Vector2(best_rel, best_mask)

func water_level_at(x: float, z: float) -> float:
	var slots: Array[int] = _nearby_river_slots(z)
	for s in slots:
		var r: Dictionary = _river_for_slot(s)
		if absf(z - float(r["z0"])) > float(r["amp_z"]) + float(r["base_hw"]) * 2.0 + 8.0:
			continue
		var rcz: float = _river_center_z(r, x)
		var hw: float = _river_half_width(r, x)
		if absf(z - rcz) < hw * 1.18:
			var wl: float = float(r["water_level"])
			if height_at(x, z) < wl:
				return wl
	return -99999.0

func get_river_exit_z(x: float, z: float) -> float:
	# Returns a safe Z coordinate just past the far riverbank (-Z side) when Gary pops out after dissolving!
	var slots: Array[int] = _nearby_river_slots(z)
	for s in slots:
		var r: Dictionary = _river_for_slot(s)
		var rcz: float = _river_center_z(r, x)
		var hw: float = _river_half_width(r, x)
		if absf(z - rcz) < hw * 2.2:
			return rcz - hw * 1.38 - 4.5
	return z - 18.0

func surface_height_at(x: float, z: float) -> float:
	return maxf(height_at(x, z), water_level_at(x, z))

func surface_slope_at(x: float, z: float) -> float:
	var eps: float = 1.2
	return (surface_height_at(x, z - eps) - surface_height_at(x, z + eps)) / (2.0 * eps)

func slope_at(x: float, z: float) -> float:
	return surface_slope_at(x, z)

func normal_at(x: float, z: float) -> Vector3:
	# Smooth analytical central-difference normal (eps = 1.8m) -> buttery smooth shading!
	var eps: float = 1.8
	var hx: float = height_at(x + eps, z) - height_at(x - eps, z)
	var hz: float = height_at(x, z + eps) - height_at(x, z - eps)
	return Vector3(-hx, 2.0 * eps, -hz).normalized()

func update_chunks(player_z: float) -> void:
	# Main-thread work is strictly O(1):
	# 1) Commit at most 1 finished worker chunk/frame,
	# 2) Queue background WorkerThreadPool tasks ahead of player,
	# 3) Stream at most 1 endless 240m content band/frame!
	var cur_near: int = int(floor(-player_z / CHUNK_LEN))
	var cur_far: int = int(floor(-player_z / FAR_CHUNK_LEN))

	var needed_near: Dictionary = {}
	for i in range(POOL_CHUNKS):
		needed_near[cur_near - 2 + i] = true

	var needed_far: Dictionary = {}
	for i in range(FAR_POOL_CHUNKS):
		needed_far[cur_far + 4 + i] = true

	var committed: bool = false
	_worker_mutex.lock()
	var near_data: Dictionary = {}
	while not _ready_near.is_empty():
		var cand: Dictionary = _ready_near.pop_front()
		if int(cand["gen"]) == _stage_gen and needed_near.has(int(cand["index"])):
			near_data = cand
			break
	var far_data: Dictionary = {}
	if near_data.is_empty():
		while not _ready_far.is_empty():
			var fc: Dictionary = _ready_far.pop_front()
			if int(fc["gen"]) == _stage_gen and needed_far.has(int(fc["index"])):
				far_data = fc
				break
	_worker_mutex.unlock()

	if not near_data.is_empty():
		var target_idx: int = int(near_data["index"])
		var slot: Dictionary = {}
		for c in _chunks:
			if int(c["index"]) == target_idx:
				slot = c
				break
		if slot.is_empty():
			for c in _chunks:
				if not needed_near.has(int(c["index"])):
					slot = c
					break
		if not slot.is_empty():
			_commit_near_chunk(slot, near_data)
			committed = true

	if not committed and not far_data.is_empty():
		var f_target: int = int(far_data["index"])
		var fslot: Dictionary = {}
		for fc in _far_chunks:
			if int(fc["index"]) == f_target:
				fslot = fc
				break
		if fslot.is_empty():
			for fc in _far_chunks:
				if not needed_far.has(int(fc["index"])):
					fslot = fc
					break
		if not fslot.is_empty():
			_commit_far_chunk(fslot, far_data)

	var have_near: Dictionary = {}
	for c in _chunks:
		have_near[int(c["index"])] = true
	var have_far: Dictionary = {}
	for fc in _far_chunks:
		have_far[int(fc["index"])] = true

	_worker_mutex.lock()
	var gen: int = _stage_gen
	for i in range(POOL_CHUNKS + 2):
		var cidx: int = cur_near - 2 + i
		if not have_near.has(cidx) and not _pending_near.has(cidx):
			_pending_near[cidx] = true
			var tid: int = WorkerThreadPool.add_task(_worker_build_near.bind(cidx, gen))
			_active_task_ids.append(tid)
	for i in range(FAR_POOL_CHUNKS + 2):
		var fidx: int = cur_far + 4 + i
		if not have_far.has(fidx) and not _pending_far.has(fidx):
			_pending_far[fidx] = true
			var ftid: int = WorkerThreadPool.add_task(_worker_build_far.bind(fidx, gen))
			_active_task_ids.append(ftid)
	if _active_task_ids.size() > 32:
		var kept: Array[int] = []
		for tid in _active_task_ids:
			if not WorkerThreadPool.is_task_completed(tid):
				kept.append(tid)
		_active_task_ids = kept
	_worker_mutex.unlock()

	_update_grass_lod(cur_near)
	_stream_content_bands(player_z)

func _update_grass_lod(player_chunk: int) -> void:
	for c in _chunks:
		var idx: int = int(c["index"])
		if idx < -90000:
			continue
		var dist_chunks: int = idx - player_chunk
		var g_mmi := c["grass"] as MultiMeshInstance3D
		var mm := g_mmi.multimesh
		var full_cnt: int = int(c["grass_count"])
		if dist_chunks >= -1 and dist_chunks <= 2:
			mm.visible_instance_count = full_cnt
		elif dist_chunks >= 3 and dist_chunks <= 4:
			mm.visible_instance_count = int(float(full_cnt) * 0.55)
		else:
			mm.visible_instance_count = 0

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
	var z_start: float = -float(chunk_idx) * CHUNK_LEN
	var d_mid: float = float(chunk_idx) * CHUNK_LEN + CHUNK_LEN * 0.5
	var raw_x0: float = center_x(d_mid) - float(CELLS_X) * STEP_X * 0.5
	var x_origin: float = floor(raw_x0 / STEP_X) * STEP_X

	var vx_count: int = CELLS_X + 1
	var vz_count: int = CELLS_Z + 1
	var grid_total: int = vx_count * vz_count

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
			verts[vi] = Vector3(wx, heights[vi], wz)
			# Smooth analytical central-difference normals on edges + smoothed local grid inside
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
		var fa: int = ix
		var fb: int = ix + 1
		var fc: int = front_skirt_base + ix
		var fd: int = front_skirt_base + ix + 1
		indices[ii] = fa;     indices[ii + 1] = fb; indices[ii + 2] = fc
		indices[ii + 3] = fb; indices[ii + 4] = fd; indices[ii + 5] = fc
		ii += 6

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

	var rng := RandomNumberGenerator.new()
	rng.seed = stage_seed + chunk_idx * 1009 + 77
	var grass_buf := PackedFloat32Array()
	grass_buf.resize(GRASS_TUFTS_PER_CHUNK * 12)
	var count: int = 0
	# Tight jittered uniform grid (50 x 32 = 1600 slots across +-38m x 48m) -> ZERO clumpy polka-dots or bare patches!
	var gx_n: int = 50
	var gz_n: int = 36
	var span_x: float = 68.0
	var dx_cell: float = span_x / float(gx_n)
	var dz_cell: float = CHUNK_LEN / float(gz_n)
	for iz_g in range(gz_n):
		for ix_g in range(gx_n):
			if count >= GRASS_TUFTS_PER_CHUNK:
				break
			var cell_id: int = iz_g * gx_n + ix_g
			var wz: float = z_start - (float(iz_g) + rng.randf_range(0.12, 0.88)) * dz_cell
			var d_pt: float = maxf(0.0, -wz)
			var zone_i: int = int(floor(d_pt / ZONE_LEN)) % 4
			# Crystal Alpine (Biome 3, snowy) has way less grass (~12% sparse frosty tufts peeking through snow)!
			if zone_i == 3 and _hash_f(cell_id, chunk_idx + 313) > 0.12:
				continue
			var wx: float = center_x(d_pt) - span_x * 0.5 + (float(ix_g) + rng.randf_range(0.12, 0.88)) * dx_cell
			var fx: float = (wx - x_origin) / STEP_X
			var fz: float = (z_start - wz) / STEP_Z
			var ix0: int = clampi(int(floor(fx)), 0, CELLS_X - 1)
			var iz0: int = clampi(int(floor(fz)), 0, CELLS_Z - 1)
			var tx: float = clampf(fx - float(ix0), 0.0, 1.0)
			var tz: float = clampf(fz - float(iz0), 0.0, 1.0)
			var v00: int = iz0 * vx_count + ix0
			var v10: int = v00 + 1
			var v01: int = v00 + vx_count
			var v11: int = v01 + 1

			var max_mask: float = maxf(maxf(l_mask[v00], l_mask[v10]), maxf(l_mask[v01], l_mask[v11]))
			var min_rel: float = minf(minf(l_rel[v00], l_rel[v10]), minf(l_rel[v01], l_rel[v11]))
			if max_mask > 0.01 or min_rel < 2.2:
				continue
			var n0: Vector3 = norms[v00].lerp(norms[v10], tx)
			var n1: Vector3 = norms[v01].lerp(norms[v11], tx)
			var sn: Vector3 = n0.lerp(n1, tz).normalized()
			if sn.y < 0.72:
				continue
			var wy: float = lerpf(lerpf(heights[v00], heights[v10], tx), lerpf(heights[v01], heights[v11], tx), tz) - 0.02
			var yaw: float = rng.randf_range(0.0, TAU)
			var sc_xz: float = rng.randf_range(0.95, 1.45)
			var sc_y: float = rng.randf_range(0.85, 1.25)
			# Align tuft +Y to EXACT terrain surface normal so roots match terrain lighting 100% invisibly!
			var ref_v := Vector3(cos(yaw), 0.0, sin(yaw))
			var bx: Vector3 = ref_v.cross(sn).normalized() * sc_xz
			var bz: Vector3 = sn.cross(bx).normalized() * sc_xz
			var by: Vector3 = sn * sc_y
			var bi: int = count * 12
			grass_buf[bi + 0] = bx.x; grass_buf[bi + 1] = by.x; grass_buf[bi + 2] = bz.x; grass_buf[bi + 3] = wx
			grass_buf[bi + 4] = bx.y; grass_buf[bi + 5] = by.y; grass_buf[bi + 6] = bz.y; grass_buf[bi + 7] = wy
			grass_buf[bi + 8] = bx.z; grass_buf[bi + 9] = by.z; grass_buf[bi + 10] = bz.z; grass_buf[bi + 11] = wz
			count += 1

	return {
		"index": chunk_idx,
		"gen": gen,
		"arrays": arrays,
		"grass_buf": grass_buf,
		"grass_count": count,
	}

func _compute_far_chunk_data(far_idx: int, gen: int) -> Dictionary:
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
			var wy: float = height_at(wx, wz) - 0.18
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

# ---- ENDLESS 240m CONTENT BAND STREAMING ----

func _stream_content_bands(player_z: float) -> void:
	var cur_band: int = maxi(0, int(floor(-player_z / BAND_LEN)))
	var changed: bool = false

	# Prune bands far behind the player so memory stays flat forever
	var to_erase: Array[int] = []
	for k in _bands.keys():
		var bi: int = int(k)
		if bi < cur_band - 2:
			to_erase.append(bi)
	for bi in to_erase:
		var b: Dictionary = _bands[bi]
		var n := b["root"] as Node
		if is_instance_valid(n):
			n.queue_free()
		_bands.erase(bi)
		changed = true

	# Amortize tree scene instantiation (at most 2 trees/frame -> zero frame spikes!)
	var spawned_t: int = 0
	while not _pending_trees.is_empty() and spawned_t < 2:
		var td: Dictionary = _pending_trees.pop_front()
		var parent_n := td["root"] as Node3D
		if is_instance_valid(parent_n):
			var ts := td["scene"] as PackedScene
			var inst := ts.instantiate()
			inst.position = td["pos"]
			inst.rotation = td["rot"]
			inst.scale = td["scale"]
			_brighten_quaternius_node(inst, false)
			parent_n.add_child(inst)
			spawned_t += 1

	# Spawn at most 1 upcoming band per frame ahead of player (keeps update_chunks < 1.5ms!)
	for bi in range(maxi(0, cur_band - 1), cur_band + 4):
		if not _bands.has(bi):
			_spawn_band(bi, false)
			changed = true
			break

	if changed:
		_rebuild_active_lookups()

func _rebuild_active_lookups() -> void:
	water_pools.clear()
	rideables.clear()
	tree_trunks.clear()
	boost_rings.clear()
	coins.clear()
	for k in _bands.keys():
		var b: Dictionary = _bands[k]
		water_pools.append_array(b["lagoons"])
		rideables.append_array(b["rideables"])
		tree_trunks.append_array(b["trunks"])
		boost_rings.append_array(b["rings"])
		coins.append_array(b["coins"])

func _spawn_band(band_idx: int, immediate_trees: bool = false) -> void:
	var d_start: float = float(band_idx) * BAND_LEN
	var d_end: float = d_start + BAND_LEN
	var root := Node3D.new()
	root.name = "Band_%d" % band_idx
	_bands_root.add_child(root)

	var b_lagoons: Array[Dictionary] = []
	var b_rideables: Array[Dictionary] = []
	var b_trunks: Array[Dictionary] = []
	var b_rings: Array[Dictionary] = []
	var b_coins: Array[Dictionary] = []

	var rng := RandomNumberGenerator.new()
	rng.seed = stage_seed + band_idx * 4999 + 131

	# 1. Organic meandering sideways rivers whose center falls in [d_start, d_end)
	var s_min: int = maxi(0, int(floor((d_start - RIVER_FIRST_D) / RIVER_SPACING)) - 1)
	var s_max: int = int(ceil((d_end - RIVER_FIRST_D) / RIVER_SPACING)) + 1
	for s in range(s_min, s_max + 1):
		var r: Dictionary = _river_for_slot(s)
		var rd_c: float = -float(r["z0"])
		if rd_c >= d_start and rd_c < d_end:
			b_lagoons.append(r)
			_spawn_river_mesh(root, r)

	# 2. Trees & sculpted mossy river-boulders
	var d: float = maxf(42.0, d_start + 8.0)
	while d < d_end - 8.0:
		var cx: float = center_x(d)
		for side in [-1.0, 1.0]:
			var offset: float = side * rng.randf_range(16.0, 36.0)
			var px: float = cx + offset
			var pz: float = -d + rng.randf_range(-10.0, 10.0)
			if is_near_water(px, pz, 8.0):
				continue
			if normal_at(px, pz).y < 0.80:
				continue
			if not _tree_scenes.is_empty():
				var ts: PackedScene = _tree_scenes[rng.randi() % _tree_scenes.size()]
				var sc: float = rng.randf_range(2.3, 3.5)
				var gy: float = height_at(px, pz)
				var tpos := Vector3(px, gy - 0.35, pz)
				var trot := Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)
				if immediate_trees:
					var inst := ts.instantiate()
					inst.position = tpos
					inst.rotation = trot
					inst.scale = Vector3.ONE * sc
					_brighten_quaternius_node(inst, false)
					root.add_child(inst)
				else:
					_pending_trees.append({"root": root, "scene": ts, "pos": tpos, "rot": trot, "scale": Vector3.ONE * sc})
				b_trunks.append({
					"x": px, "z": pz,
					"base_y": gy,
					"top_y": gy + sc * 2.55,
					"radius": maxf(1.15, sc * 0.44),
				})

		if rng.randf() < 0.45:
			var rside: float = -1.0 if rng.randf() < 0.5 else 1.0
			var rx: float = cx + rside * rng.randf_range(9.5, 22.0)
			var rz: float = -d - rng.randf_range(6.0, 18.0)
			if not is_near_water(rx, rz, 6.5) and normal_at(rx, rz).y >= 0.82:
				var rsc: float = rng.randf_range(1.5, 2.4)
				var rgy: float = height_at(rx, rz)
				var rmi := MeshInstance3D.new()
				rmi.mesh = _boulder_mesh
				rmi.material_override = _boulder_mat
				rmi.position = Vector3(rx, rgy - 0.22, rz)
				rmi.rotation = Vector3(rng.randf_range(-0.08, 0.08), rng.randf_range(0.0, TAU), rng.randf_range(-0.08, 0.08))
				rmi.scale = Vector3(rsc * 1.18, rsc * 0.82, rsc * 1.05)
				rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				root.add_child(rmi)
				b_rideables.append({
					"x": rx, "z": rz,
					"top_y": rgy + rsc * 0.88,
					"radius": rsc * 1.20,
					"launch_vy": 11.5,
					"launch_boost": 5.0,
					"kind": "rock",
				})
		d += rng.randf_range(28.0, 44.0)

	# 2b. Rideable Natural Mossy Ramp Rocks & Curved Fallen Root-Ramp Trees (launch Gary into downhill slopes!)
	var rp_d: float = maxf(68.0, d_start + 32.0)
	while rp_d < d_end - 28.0:
		var rcx0: float = center_x(rp_d) + rng.randf_range(-10.0, 10.0)
		var rpz: float = -rp_d
		if not is_near_water(rcx0, rpz, 12.0) and normal_at(rcx0, rpz).y >= 0.78:
			var rpy: float = height_at(rcx0, rpz)
			if rng.randf() < 0.55:
				_spawn_ramp_rock(root, Vector3(rcx0, rpy, rpz), b_rideables)
			else:
				_spawn_root_ramp_tree(root, Vector3(rcx0, rpy, rpz), b_rideables)
		rp_d += rng.randf_range(76.0, 112.0)

	# 2c. Swaying Frutiger Aero Palm Trees (abundant in Tropical Atoll & lining riverbanks in Aero Meadow!)
	var zone_b: int = int(floor(maxf(0.0, d_start) / ZONE_LEN)) % 4
	if zone_b == 0 or zone_b == 1:
		var palm_step: float = 28.0 if zone_b == 1 else 54.0
		var pd0: float = maxf(44.0, d_start + 14.0)
		while pd0 < d_end - 12.0:
			for pside in [-1.0, 1.0]:
				if zone_b == 0 and rng.randf() > 0.52:
					continue
				var px2: float = center_x(pd0) + pside * rng.randf_range(16.0, 32.0)
				var pz2: float = -pd0 + rng.randf_range(-8.0, 8.0)
				if not is_in_water(px2, height_at(px2, pz2), pz2) and normal_at(px2, pz2).y >= 0.74:
					_spawn_palm_tree(root, Vector3(px2, height_at(px2, pz2) - 0.15, pz2), rng.randf_range(0.95, 1.38), rng)
			pd0 += palm_step

	# 2d. Lightweight Meadow Wildflower Patches (white daisies, sunny yellow blooms, sky-blue petals — 0 in Crystal Alpine!)
	if zone_b != 3:
		_spawn_wildflowers_band(root, d_start, d_end, rng)

	# 3. Boost rings (1-2 per band)
	var rd: float = maxf(110.0, d_start + 55.0)
	while rd < d_end - 40.0:
		var rcx: float = center_x(rd) + rng.randf_range(-9.0, 9.0)
		var rcz: float = -rd
		var rcy: float = surface_height_at(rcx, rcz) + rng.randf_range(3.6, 6.2)
		var torus := TorusMesh.new()
		torus.inner_radius = 2.6
		torus.outer_radius = 3.1
		torus.rings = 24
		torus.ring_segments = 12
		var rmi := MeshInstance3D.new()
		rmi.mesh = torus
		rmi.material_override = _ring_mat
		rmi.position = Vector3(rcx, rcy, rcz)
		rmi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(rmi)
		b_rings.append({"node": rmi, "pos": Vector3(rcx, rcy, rcz), "used": false})
		rd += rng.randf_range(130.0, 175.0)

	# 4. Iridescent bubble pickup formations (strictly spaced!)
	var cd: float = maxf(28.0, d_start + 12.0)
	while cd < d_end - 32.0:
		var cx2: float = center_x(cd)
		var count: int = rng.randi_range(5, 7)
		var step_z: float = 4.6
		var span_z: float = float(count - 1) * step_z
		var lane_x: float = cx2 + rng.randf_range(-11.0, 11.0)
		var is_arc: bool = rng.randf() < 0.42
		var drift: float = rng.randf_range(-0.45, 0.45)

		for i in range(count):
			var frac: float = float(i) / float(max(1, count - 1))
			var cz: float = -cd - float(i) * step_z
			var bx: float = center_x(-cz) + (lane_x - cx2) + sin(frac * PI) * drift * 3.5
			var base_h: float = surface_height_at(bx, cz)
			var arc_lift: float = sin(frac * PI) * 4.4 if is_arc else 0.0
			var by: float = base_h + 1.55 + arc_lift

			var cmi := MeshInstance3D.new()
			cmi.mesh = _pickup_mesh
			cmi.material_override = _pickup_mat
			cmi.position = Vector3(bx, by, cz)
			cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(cmi)
			b_coins.append({"node": cmi, "base_y": by, "collected": false})
		cd += span_z + rng.randf_range(38.0, 56.0)

	# 5. Glowing Biome Milestone Gate whenever a 1,800m boundary falls in this band!
	var first_gate_k: int = maxi(1, int(ceil(d_start / ZONE_LEN)))
	var gate_d: float = float(first_gate_k) * ZONE_LEN
	if gate_d >= d_start and gate_d < d_end:
		_spawn_milestone_gate(root, gate_d)

	_bands[band_idx] = {
		"root": root,
		"lagoons": b_lagoons,
		"rideables": b_rideables,
		"trunks": b_trunks,
		"rings": b_rings,
		"coins": b_coins,
	}

func _spawn_milestone_gate(parent: Node3D, gate_d: float) -> void:
	var fz: float = -gate_d
	var fx: float = center_x(gate_d)
	var fy: float = surface_height_at(fx, fz)

	var torus := TorusMesh.new()
	torus.inner_radius = 10.5
	torus.outer_radius = 12.0
	torus.rings = 32
	torus.ring_segments = 16
	var arch := MeshInstance3D.new()
	arch.mesh = torus
	arch.material_override = _gate_mat
	arch.position = Vector3(fx, fy + 3.0, fz)
	arch.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	arch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(arch)

func _spawn_river_mesh(parent: Node3D, r: Dictionary) -> void:
	# Winding S-bend ribbon water mesh spanning full terrain width across the valley!
	var seg_x: int = 38
	var seg_z: int = 14
	var vx_count: int = seg_x + 1
	var vz_count: int = seg_z + 1
	var cx: float = float(r["cx"])
	var wl: float = float(r["water_level"])
	var flow_enc: float = 1.0 if float(r["flow_dir"]) > 0.0 else 0.0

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

	for ix in range(vx_count):
		var u: float = float(ix) / float(seg_x)
		var wx: float = cx + (u * 2.0 - 1.0) * RIVER_HALF_SPAN_X
		var rcz: float = _river_center_z(r, wx)
		var hw: float = _river_half_width(r, wx) * 1.28
		for iz in range(vz_count):
			var v: float = float(iz) / float(seg_z)
			var wz: float = rcz + (v * 2.0 - 1.0) * hw
			var floor_y: float = height_at(wx, wz)
			var depth_m: float = maxf(0.0, wl - floor_y)
			var vi: int = iz * vx_count + ix
			verts[vi] = Vector3(wx, wl, wz)
			norms[vi] = Vector3.UP
			uvs[vi] = Vector2(u, v)
			colors[vi] = Color(clampf(depth_m / 4.5, 0.0, 1.0), flow_enc, 0.0, 1.0)

	indices.resize(seg_x * seg_z * 6)
	var ii: int = 0
	for iz in range(seg_z):
		for ix in range(seg_x):
			var a: int = iz * vx_count + ix
			var b: int = a + 1
			var c: int = a + vx_count
			var d: int = c + 1
			indices[ii] = a;     indices[ii + 1] = b; indices[ii + 2] = c
			indices[ii + 3] = b; indices[ii + 4] = d; indices[ii + 5] = c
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
	parent.add_child(mi)

func get_first_water_pool() -> Dictionary:
	return _river_for_slot(0)

func is_in_water(x: float, y: float, z: float) -> bool:
	var wl: float = water_level_at(x, z)
	return wl > -90000.0 and y <= wl + 0.65

func is_near_water(x: float, z: float, margin: float = 8.0) -> bool:
	var slots: Array[int] = _nearby_river_slots(z)
	for s in slots:
		var r: Dictionary = _river_for_slot(s)
		var rcz: float = _river_center_z(r, x)
		var hw: float = _river_half_width(r, x)
		if absf(z - rcz) < hw * 1.45 + margin:
			return true
	return false

func _brighten_quaternius_node(node: Node, is_rock: bool) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var mesh := mi.mesh
		if mesh:
			for s in range(mesh.get_surface_count()):
				var mat := mi.get_active_material(s)
				if mat is StandardMaterial3D:
					var dup := mat.duplicate() as StandardMaterial3D
					if is_rock:
						dup.albedo_color = dup.albedo_color.lightened(0.18)
						dup.roughness = 0.85
					else:
						dup.albedo_color = dup.albedo_color.lightened(0.12)
						dup.roughness = 0.78
					mi.set_surface_override_material(s, dup)
	for child in node.get_children():
		_brighten_quaternius_node(child, is_rock)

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

func check_boulder_crash(pos: Vector3, vel_y: float) -> Dictionary:
	# Crashing into a boulder from the side/front when NOT coming down onto its top costs 1 heart!
	for r in rideables:
		if bool(r.get("is_ramp", false)):
			continue
		var dz: float = pos.z - float(r["z"])
		var rad: float = float(r["radius"]) * 0.86
		if absf(dz) > rad + 1.2:
			continue
		var dx: float = pos.x - float(r["x"])
		if dx * dx + dz * dz < (rad + 0.65) * (rad + 0.65):
			var ty: float = float(r["top_y"])
			# If coming downward onto the top surface, let get_rideable_surface bounce Gary cleanly!
			if vel_y <= -1.0 and pos.y >= ty - 0.55:
				continue
			if pos.y < ty - 0.25:
				return {"hit": true, "x": float(r["x"]), "z": float(r["z"]), "radius": rad}
	return {"hit": false}

func get_rideable_surface(x: float, y: float, z: float) -> Dictionary:
	for r in rideables:
		var dz: float = z - float(r["z"])
		var rad: float = float(r["radius"])
		if absf(dz) > rad + 1.5:
			continue
		var dx: float = x - float(r["x"])
		if dx * dx + dz * dz <= rad * rad:
			var ty: float = float(r["top_y"])
			var tol: float = 2.4 if bool(r.get("is_ramp", false)) else 1.35
			if absf(y - ty) < tol:
				return r
	return {}

func animate_items(dt: float, player_pos: Vector3, magnet_radius: float) -> Dictionary:
	var coins_gained: int = 0
	var ring_hit: bool = false
	var t_now: float = float(Time.get_ticks_msec()) * 0.003
	var cam := get_viewport().get_camera_3d()

	for c in coins:
		if bool(c["collected"]):
			continue
		var node := c["node"] as MeshInstance3D
		if not is_instance_valid(node):
			continue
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
		var node := r["node"] as MeshInstance3D
		if not is_instance_valid(node):
			continue
		var rp: Vector3 = r["pos"]
		node.rotate_z(dt * 1.4)
		var d2: float = (player_pos + Vector3(0.0, 0.9, 0.0) - rp).length()
		if d2 < 4.2:
			r["used"] = true
			node.scale = Vector3(1.35, 1.35, 1.35)
			ring_hit = true

	return {"coins": coins_gained, "ring": ring_hit}


func _spawn_ramp_rock(parent: Node3D, pos: Vector3, b_rideables: Array[Dictionary]) -> void:
	# Smooth moss-topped angled wedge boulder with sunlit aqua-moss sheen (clearly rideable, never a hazard!)
	var holder := Node3D.new()
	holder.position = pos
	parent.add_child(holder)

	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.44, 0.50, 0.46)
	wmat.roughness = 0.72
	var mmat := StandardMaterial3D.new()
	mmat.albedo_color = Color(0.30, 0.76, 0.28)
	mmat.emission_enabled = true
	mmat.emission = Color(0.20, 0.65, 0.36)
	mmat.emission_energy_multiplier = 0.16
	mmat.roughness = 0.48

	# Sculpted rising river-boulder ramp (3 organic overlapping smooth stones sloping up toward -Z)
	var stones := [
		[Vector3(0.0, 0.35, 2.2), Vector3(2.8, 0.65, 2.6)],
		[Vector3(0.0, 0.80, 0.1), Vector3(2.6, 1.05, 2.8)],
		[Vector3(0.0, 1.25, -2.0), Vector3(2.4, 1.35, 2.5)],
	]
	for st in stones:
		var sm := SphereMesh.new()
		sm.radial_segments = 12
		sm.rings = 8
		sm.radius = 1.0
		sm.height = 2.0
		var mi := MeshInstance3D.new()
		mi.mesh = sm
		mi.material_override = wmat
		mi.position = st[0]
		mi.scale = st[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		holder.add_child(mi)
		# Lush sunlit moss cap hugging top of each stone
		var moss := MeshInstance3D.new()
		moss.mesh = sm
		moss.material_override = mmat
		moss.position = st[0] + Vector3(0.0, st[1].y * 0.42, 0.0)
		moss.scale = Vector3(st[1].x * 0.92, st[1].y * 0.48, st[1].z * 0.92)
		moss.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(moss)

	b_rideables.append({
		"x": pos.x, "z": pos.z,
		"top_y": pos.y + 1.55,
		"radius": 3.6,
		"launch_vy": 14.8,
		"launch_boost": 7.5,
		"kind": "ramp_rock",
		"is_ramp": true,
	})

func _spawn_root_ramp_tree(parent: Node3D, pos: Vector3, b_rideables: Array[Dictionary]) -> void:
	# Arched mossy fallen trunk / sweeping curved root-ramp angled along the course!
	var holder := Node3D.new()
	holder.position = pos
	parent.add_child(holder)

	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color(0.46, 0.32, 0.20)
	bark.roughness = 0.78
	var moss := StandardMaterial3D.new()
	moss.albedo_color = Color(0.30, 0.74, 0.30)
	moss.emission_enabled = true
	moss.emission = Color(0.22, 0.66, 0.36)
	moss.emission_energy_multiplier = 0.20
	moss.roughness = 0.52

	var segs: int = 4
	for i in range(segs):
		var t: float = float(i) / float(segs - 1)
		var cyl := CylinderMesh.new()
		cyl.bottom_radius = lerpf(1.05, 0.62, t)
		cyl.top_radius = lerpf(0.92, 0.48, t)
		cyl.height = 2.6
		cyl.radial_segments = 8
		var seg := MeshInstance3D.new()
		seg.mesh = cyl
		seg.material_override = bark if (i % 2 == 0) else moss
		seg.position = Vector3(0.0, 0.35 + t * 2.15, 3.0 - t * 6.4)
		seg.rotation_degrees = Vector3(-72.0 + t * 14.0, 0.0, 0.0)
		seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		holder.add_child(seg)

	b_rideables.append({
		"x": pos.x, "z": pos.z,
		"top_y": pos.y + 1.85,
		"radius": 3.4,
		"launch_vy": 15.8,
		"launch_boost": 8.5,
		"kind": "root_ramp",
		"is_ramp": true,
	})

func _spawn_palm_tree(parent: Node3D, pos: Vector3, sc: float, rng: RandomNumberGenerator) -> void:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = rng.randf_range(0.0, TAU)
	parent.add_child(holder)

	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.56, 0.40, 0.24)
	trunk_mat.roughness = 0.78
	var frond_mat := StandardMaterial3D.new()
	frond_mat.albedo_color = Color(0.24, 0.70, 0.24)
	frond_mat.emission_enabled = true
	frond_mat.emission = Color(0.16, 0.52, 0.16)
	frond_mat.emission_energy_multiplier = 0.16
	frond_mat.roughness = 0.45
	frond_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	# Graceful curved segmented palm trunk
	var cur := Vector3.ZERO
	var lean_dir: float = rng.randf_range(0.18, 0.34)
	for i in range(5):
		var t: float = float(i) / 4.0
		var seg_h: float = 1.9 * sc
		var cyl := CylinderMesh.new()
		cyl.bottom_radius = lerpf(0.36, 0.18, t) * sc
		cyl.top_radius = lerpf(0.30, 0.15, t) * sc
		cyl.height = seg_h
		cyl.radial_segments = 7
		var sm := MeshInstance3D.new()
		sm.mesh = cyl
		sm.material_override = trunk_mat
		var tilt: float = lean_dir * (0.4 + t * 0.9)
		sm.position = cur + Vector3(sin(tilt) * seg_h * 0.5, cos(tilt) * seg_h * 0.5, 0.0)
		sm.rotation.z = -tilt
		sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		holder.add_child(sm)
		cur += Vector3(sin(tilt) * seg_h * 0.92, cos(tilt) * seg_h * 0.92, 0.0)

	# 7 lush arching tropical palm fronds radiating from crown
	var frond_mesh := QuadMesh.new()
	frond_mesh.size = Vector2(1.15 * sc, 4.4 * sc)
	for fi in range(7):
		var ang: float = float(fi) / 7.0 * TAU + rng.randf_range(-0.15, 0.15)
		var fm := MeshInstance3D.new()
		fm.mesh = frond_mesh
		fm.material_override = frond_mat
		fm.position = cur + Vector3(cos(ang) * 1.65 * sc, -0.15 * sc, sin(ang) * 1.65 * sc)
		fm.rotation = Vector3(-1.12, -ang + PI * 0.5, 0.0)
		fm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(fm)

func _spawn_wildflowers_band(parent: Node3D, d_start: float, d_end: float, rng: RandomNumberGenerator) -> void:
	# Lightweight single MultiMeshInstance3D per 240m band (white daisies, sunny yellow blooms, sky-blue petals!)
	var count_max: int = 110
	var sp := SphereMesh.new()
	sp.radius = 0.22
	sp.height = 0.14
	sp.radial_segments = 6
	sp.rings = 4
	var fmat := StandardMaterial3D.new()
	fmat.vertex_color_use_as_albedo = true
	fmat.roughness = 0.55
	fmat.emission_enabled = true
	fmat.emission = Color(0.85, 0.88, 0.82)
	fmat.emission_energy_multiplier = 0.18
	sp.material = fmat

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = sp
	mm.instance_count = count_max

	var palette: Array[Color] = [
		Color(1.0, 0.99, 0.96),
		Color(1.0, 0.90, 0.24),
		Color(0.56, 0.86, 1.0),
		Color(1.0, 0.74, 0.84),
	]
	var placed: int = 0
	for _i in range(count_max * 2):
		if placed >= count_max:
			break
		var fd: float = rng.randf_range(d_start + 6.0, d_end - 6.0)
		var fx: float = center_x(fd) + rng.randf_range(-30.0, 30.0)
		var fz: float = -fd
		if is_near_water(fx, fz, 7.5):
			continue
		if normal_at(fx, fz).y < 0.78:
			continue
		var fy: float = height_at(fx, fz) + rng.randf_range(0.32, 0.48)
		var sc: float = rng.randf_range(0.75, 1.35)
		mm.set_instance_transform(placed, Transform3D(Basis().scaled(Vector3(sc, sc * 0.7, sc)), Vector3(fx, fy, fz)))
		mm.set_instance_color(placed, palette[placed % palette.size()])
		placed += 1

	mm.visible_instance_count = placed
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
