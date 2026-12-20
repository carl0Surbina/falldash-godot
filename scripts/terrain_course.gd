class_name TerrainCourse
extends Node3D

# v0.6.0: Silky-smooth rolling hills, zero jagged lagoon rims, truly endless streaming (240m bands + 1800m Biome Gates),
# and zero-stutter WorkerThreadPool async chunk streaming (< 1.5ms main-thread update_chunks)!
const COURSE_HALF_WIDTH: float = 36.0
const CHUNK_LEN: float = 48.0
const STEP_X: float = 4.5
const STEP_Z: float = 3.0
const CELLS_X: int = 80
const CELLS_Z: int = 16
const POOL_CHUNKS: int = 12
const GRASS_TUFTS_PER_CHUNK: int = 2700
const GRASS_HEIGHT_MULT: float = 1.5

const FAR_CHUNK_LEN: float = 80.0
const FAR_STEP_X: float = 14.0
const FAR_STEP_Z: float = 10.0
const FAR_CELLS_X: int = 48
const FAR_CELLS_Z: int = 8
const FAR_POOL_CHUNKS: int = 14

const BAND_LEN: float = 240.0
const ZONE_LEN: float = 3800.0
const RIVER_SPACING: float = 680.0
const RIVER_FIRST_D: float = 340.0
const RIVER_HALF_SPAN_X: float = 62.0
const BIOME_COUNT: int = 7
const DESERT_BIOME_IDX: int = 2
const ALPINE_BIOME_IDX: int = 3
const CORAL_BIOME_IDX: int = 4
const SAKURA_BIOME_IDX: int = 5
const METRO_BIOME_IDX: int = 6
var start_biome_idx: int = 0

var course_length: float = ZONE_LEN
var finish_z: float = -ZONE_LEN
var stage_seed: int = 3918

var _grass_mat: ShaderMaterial
var _blade_mat: ShaderMaterial
var _blade_mesh: ArrayMesh
var _boulder_mat: ShaderMaterial
var _boulder_mesh: ArrayMesh
var _palm_trunk_mesh: ArrayMesh
var _palm_trunk_mat: StandardMaterial3D
var _palm_crown_mesh: ArrayMesh
var _palm_frond_mat: ShaderMaterial
var _ramp_rock_mesh: ArrayMesh
var _ramp_rock_mat: StandardMaterial3D
var _root_ramp_mesh: ArrayMesh
var _root_ramp_mat: StandardMaterial3D
var _flower_mesh: ArrayMesh
var _flower_mat: StandardMaterial3D
var _fern_mesh: ArrayMesh
var _fern_mat: StandardMaterial3D
var _sunflower_mesh: ArrayMesh
var _sunflower_mat: StandardMaterial3D
# Real CC0 / credited GLB prop meshes (see assets/models/CREDITS.md). Never procedural props.
var _glb_palm_meshes: Array[Mesh] = []
var _glb_flower_meshes: Array[Mesh] = []
var _glb_sunflower_mesh: Mesh
var _glb_ramp_rock_mesh: Mesh
var _glb_rock_meshes: Array[Mesh] = []
var _glb_desert_rock_meshes: Array[Mesh] = []
# v0.11.0: Glossy Frutiger Aero curved glass ramps, bouncy aero domes & giant 2000s set-pieces
var _glass_ramp_mesh: ArrayMesh
var _glass_ramp_mat: ShaderMaterial
var _bounce_dome_mesh: ArrayMesh
var _bounce_dome_mat: ShaderMaterial
var _bounce_rim_mesh: TorusMesh
var _bounce_rim_mat: StandardMaterial3D
var _dome_ripple_mat: ShaderMaterial
var _setpiece_meshes: Dictionary = {}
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
var dash_pickups: Array[Dictionary] = []
var _dash_item_mesh: Mesh
var _dash_item_mat: StandardMaterial3D
var _glb_cactus_meshes: Array[Mesh] = []
var _glb_ice_crystal_mesh: Mesh
var _glb_umbrella_scene: PackedScene
var _glb_coral_reef_scene: PackedScene
var _glb_coral_meshes: Array[Mesh] = []
var _glb_palm_canopy_meshes: Array[Mesh] = []
var _glb_sakura_canopy_mesh: Mesh
var _last_coral_scales: Array[float] = []
var _glb_seashell_mesh: Mesh
var _glb_nautilus_mesh: Mesh
var _glb_sakura_mesh: Mesh
var _glb_torii_mesh: Mesh
var _glb_stone_lamp_mesh: Mesh
var _glb_fountain_scene: PackedScene
var _glb_planter_scene: PackedScene
var _glb_floating_city_scene: PackedScene
var _rail_coral_mat: StandardMaterial3D
var _rail_sakura_mat: StandardMaterial3D
var _rail_metro_mat: StandardMaterial3D
var _chrome_sphere_mat: StandardMaterial3D
var _chrome_sphere_mesh: SphereMesh
var _wet_droplet_normal_tex: ImageTexture
var _flying_beachballs: Array[Dictionary] = []
var sky_rails: Array[Dictionary] = []
var _rail_bark_mat: StandardMaterial3D
var _rail_ice_mat: StandardMaterial3D
var _rail_spine_mat: StandardMaterial3D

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
	# v0.11.2: 110% longer lush sweeping meadow grass blades (2.1x height!)
	var blades: Array = [
		[Vector3(-0.36, 0.0, -0.18), 0.30, 1.34, 0.35, 0.56],
		[Vector3( 0.30, 0.0, -0.24), 0.29, 1.52, 1.62, 0.64],
		[Vector3( 0.02, 0.0,  0.04), 0.32, 1.60, 2.85, 0.52],
		[Vector3(-0.26, 0.0,  0.32), 0.29, 1.26, 4.10, 0.58],
		[Vector3( 0.34, 0.0,  0.22), 0.29, 1.44, 5.38, 0.60],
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

	_load_glb_props()

	_water_mat = ShaderMaterial.new()
	_water_mat.shader = load("res://shaders/water_pool.gdshader")

	_ring_mat = ShaderMaterial.new()
	_ring_mat.shader = load("res://shaders/boost_ring.gdshader")

	_pickup_mat = ShaderMaterial.new()
	_pickup_mat.shader = load("res://shaders/soap_bubble.gdshader")

	_glass_ramp_mat = ShaderMaterial.new()
	_glass_ramp_mat.shader = load("res://shaders/aqua_glass_ramp.gdshader")
	_glass_ramp_mesh = _build_curved_glass_ramp_mesh()

	_bounce_dome_mat = ShaderMaterial.new()
	_bounce_dome_mat.shader = load("res://shaders/aero_bounce_dome.gdshader")
	_bounce_dome_mesh = _build_aero_bounce_dome_mesh()

	_bounce_rim_mesh = TorusMesh.new()
	_bounce_rim_mesh.inner_radius = 4.45
	_bounce_rim_mesh.outer_radius = 5.05
	_bounce_rim_mesh.rings = 32
	_bounce_rim_mesh.ring_segments = 14
	_bounce_rim_mat = StandardMaterial3D.new()
	_bounce_rim_mat.albedo_color = Color(0.72, 0.98, 1.0)
	_bounce_rim_mat.emission_enabled = true
	_bounce_rim_mat.emission = Color(0.32, 0.94, 1.0)
	_bounce_rim_mat.emission_energy_multiplier = 0.85
	_bounce_rim_mat.roughness = 0.12
	_bounce_rim_mat.metallic = 0.18

	_dome_ripple_mat = ShaderMaterial.new()
	_dome_ripple_mat.shader = load("res://shaders/bubble_pop_ring.gdshader")

	_pickup_mesh = SphereMesh.new()
	_pickup_mesh.radius = 0.62
	_pickup_mesh.height = 1.24
	_pickup_mesh.radial_segments = 16
	_pickup_mesh.rings = 10

	_dash_item_mesh = SphereMesh.new()
	(_dash_item_mesh as SphereMesh).radius = 0.95
	(_dash_item_mesh as SphereMesh).height = 1.90
	(_dash_item_mesh as SphereMesh).radial_segments = 16
	(_dash_item_mesh as SphereMesh).rings = 10
	_dash_item_mat = StandardMaterial3D.new()
	_dash_item_mat.albedo_color = Color(1.0, 0.88, 0.28, 0.96)
	_dash_item_mat.emission_enabled = true
	_dash_item_mat.emission = Color(0.24, 0.96, 1.0)
	_dash_item_mat.emission_energy_multiplier = 1.35
	_dash_item_mat.metallic = 0.35
	_dash_item_mat.roughness = 0.08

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


func _find_mesh_instance(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		return n as MeshInstance3D
	for c in n.get_children():
		var f := _find_mesh_instance(c)
		if f != null:
			return f
	return null


func _brighten_glb_material(src: Material, lift: float) -> Material:
	# Keep the model's own texture/colors, but make it sunlit in GL Compatibility:
	# no metallic darkening, soft roughness, gentle emission lift from its own albedo.
	if src is BaseMaterial3D:
		var m := (src as BaseMaterial3D).duplicate() as BaseMaterial3D
		m.metallic = 0.06
		m.metallic_specular = 0.82
		m.roughness = clampf(m.roughness * 0.42, 0.14, 0.26)
		m.clearcoat_enabled = true
		m.clearcoat = 0.88
		m.clearcoat_roughness = 0.09
		m.rim_enabled = true
		m.rim = 0.30
		if lift > 0.0:
			m.emission_enabled = true
			if src.resource_name.begins_with("Rocks"):
				m.albedo_color = Color(0.66, 0.64, 0.58)
			if m.albedo_texture != null:
				m.emission_texture = m.albedo_texture
				m.emission = Color(1, 1, 1)
			else:
				m.emission = m.albedo_color
			m.emission_energy_multiplier = lift
		return m
	return src


func _load_glb_mesh(path: String, lift: float) -> Mesh:
	if not ResourceLoader.exists(path):
		push_warning("Missing GLB prop: %s" % path)
		return null
	var ps := load(path) as PackedScene
	if ps == null:
		return null
	var inst := ps.instantiate()
	var mi := _find_mesh_instance(inst)
	var mesh: Mesh = null
	if mi != null:
		mesh = mi.mesh.duplicate() as Mesh
		for s in range(mesh.get_surface_count()):
			var src: Material = mi.get_active_material(s)
			mesh.surface_set_material(s, _brighten_glb_material(src, lift))
	inst.free()
	return mesh


func _load_glb_mesh_tinted(path: String, tint: Color, lift: float) -> Mesh:
	var m := _load_glb_mesh(path, lift)
	if m == null:
		return null
	for s in range(m.get_surface_count()):
		var mat := m.surface_get_material(s)
		if mat is BaseMaterial3D:
			var bm := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
			bm.albedo_color = Color(0.82, 0.44, 0.20)
			bm.emission_texture = null
			bm.emission = Color(0.62, 0.30, 0.12)
			bm.emission_energy_multiplier = 0.22
			m.surface_set_material(s, bm)
	return m

func _get_wet_droplet_normal_tex() -> ImageTexture:
	if _wet_droplet_normal_tex != null:
		return _wet_droplet_normal_tex
	# Procedural 128x128 tileable cold-drink-commercial water condensation droplet normal map (zero shader cost!)
	var sz: int = 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	img.fill(Color(0.5, 0.5, 1.0))
	var drng := RandomNumberGenerator.new()
	drng.seed = 200707
	var beads: Array = []
	for _b in range(38):
		beads.append(Vector3(drng.randf_range(0.0, float(sz)), drng.randf_range(0.0, float(sz)), drng.randf_range(3.0, 7.5)))
	for y in range(sz):
		for x in range(sz):
			var nx: float = 0.0
			var ny: float = 0.0
			for bd in beads:
				var dx: float = fmod(float(x) - bd.x + float(sz) * 1.5, float(sz)) - float(sz) * 0.5
				var dy: float = fmod(float(y) - bd.y + float(sz) * 1.5, float(sz)) - float(sz) * 0.5
				var r: float = bd.z
				var d2: float = dx * dx + dy * dy
				if d2 < r * r:
					var f: float = 1.0 - sqrt(d2) / r
					nx += (dx / r) * f * 1.65
					ny += (dy / r) * f * 1.65
			var nv := Vector3(nx, ny, 1.0).normalized()
			img.set_pixel(x, y, Color(nv.x * 0.5 + 0.5, nv.y * 0.5 + 0.5, nv.z * 0.5 + 0.5))
	_wet_droplet_normal_tex = ImageTexture.create_from_image(img)
	return _wet_droplet_normal_tex

func _smooth_mesh_normals(src_mesh: Mesh) -> ArrayMesh:
	# Average vertex normals across shared quantized positions to eliminate harsh low-poly faceting!
	var out := ArrayMesh.new()
	for s in range(src_mesh.get_surface_count()):
		var arr: Array = src_mesh.surface_get_arrays(s)
		if arr.is_empty() or arr[Mesh.ARRAY_VERTEX] == null:
			continue
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		if norms.size() == verts.size() and verts.size() > 0:
			var acc: Dictionary = {}
			for i in range(verts.size()):
				var v: Vector3 = verts[i]
				var key := Vector3i(int(round(v.x * 100.0)), int(round(v.y * 100.0)), int(round(v.z * 100.0)))
				if acc.has(key):
					acc[key] = (acc[key] as Vector3) + norms[i]
				else:
					acc[key] = norms[i]
			var smooth_n := PackedVector3Array()
			smooth_n.resize(verts.size())
			for i in range(verts.size()):
				var v: Vector3 = verts[i]
				var key := Vector3i(int(round(v.x * 100.0)), int(round(v.y * 100.0)), int(round(v.z * 100.0)))
				var sn: Vector3 = (acc[key] as Vector3)
				smooth_n[i] = sn.normalized() if sn.length_squared() > 0.0001 else norms[i]
			arr[Mesh.ARRAY_NORMAL] = smooth_n
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mat := src_mesh.surface_get_material(s)
		if mat != null:
			out.surface_set_material(out.get_surface_count() - 1, mat)
	return out

func _apply_wet_gloss_material(bm: BaseMaterial3D, add_beads: bool = true) -> void:
	# High-gloss wet "cold drink commercial" Frutiger Aero sheen + sparkling condensation beads!
	bm.metallic = minf(bm.metallic, 0.16)
	bm.metallic_specular = 0.92
	bm.roughness = clampf(bm.roughness * 0.35, 0.09, 0.18)
	bm.clearcoat_enabled = true
	bm.clearcoat = 1.0
	bm.clearcoat_roughness = 0.06
	bm.rim_enabled = true
	bm.rim = 0.42
	bm.rim_tint = 0.32
	bm.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	bm.distance_fade_min_distance = 620.0
	bm.distance_fade_max_distance = 420.0
	if add_beads and not bm.normal_enabled:
		bm.normal_enabled = true
		bm.normal_texture = _get_wet_droplet_normal_tex()
		bm.normal_scale = 0.38
		if bm.albedo_texture == null:
			bm.uv1_scale = Vector3(3.5, 3.5, 3.5)

func _extract_canopy_only_mesh(src_mesh: Mesh, min_y_frac: float) -> ArrayMesh:
	if src_mesh == null:
		return null
	var full_aabb: AABB = src_mesh.get_aabb()
	var cut_y: float = full_aabb.position.y + full_aabb.size.y * min_y_frac
	var out := ArrayMesh.new()
	var kept_aabb := AABB()
	var first_v: bool = true
	var surf_data: Array = []
	for s in range(src_mesh.get_surface_count()):
		var arr: Array = src_mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var idxs: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var n_verts := PackedVector3Array()
		var n_norms := PackedVector3Array()
		var n_uvs := PackedVector2Array()
		var tri_count: int = (idxs.size() / 3) if idxs.size() > 0 else (verts.size() / 3)
		for t in range(tri_count):
			var i0: int = idxs[t * 3] if idxs.size() > 0 else t * 3
			var i1: int = idxs[t * 3 + 1] if idxs.size() > 0 else t * 3 + 1
			var i2: int = idxs[t * 3 + 2] if idxs.size() > 0 else t * 3 + 2
			var v0: Vector3 = verts[i0]
			var v1: Vector3 = verts[i1]
			var v2: Vector3 = verts[i2]
			if (v0.y + v1.y + v2.y) / 3.0 < cut_y:
				continue
			for vi in [i0, i1, i2]:
				var vp: Vector3 = verts[vi]
				n_verts.append(vp)
				n_norms.append(norms[vi] if norms.size() > vi else Vector3.UP)
				if uvs.size() > vi:
					n_uvs.append(uvs[vi])
				if first_v:
					kept_aabb = AABB(vp, Vector3.ZERO)
					first_v = false
				else:
					kept_aabb = kept_aabb.expand(vp)
		if n_verts.size() >= 3:
			surf_data.append({"v": n_verts, "n": n_norms, "u": n_uvs, "mat": src_mesh.surface_get_material(s)})
	if surf_data.is_empty():
		return null
	var pivot := Vector3(kept_aabb.position.x + kept_aabb.size.x * 0.5, kept_aabb.position.y, kept_aabb.position.z + kept_aabb.size.z * 0.5)
	for sd in surf_data:
		var vs: PackedVector3Array = sd["v"]
		for k in range(vs.size()):
			vs[k] = vs[k] - pivot
		var na: Array = []
		na.resize(Mesh.ARRAY_MAX)
		na[Mesh.ARRAY_VERTEX] = vs
		na[Mesh.ARRAY_NORMAL] = sd["n"]
		if (sd["u"] as PackedVector2Array).size() == vs.size():
			na[Mesh.ARRAY_TEX_UV] = sd["u"]
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, na)
		if sd["mat"] != null:
			out.surface_set_material(out.get_surface_count() - 1, sd["mat"])
	return out

func _extract_individual_scene_meshes(path: String) -> Array[Mesh]:
	var result: Array[Mesh] = []
	if not ResourceLoader.exists(path):
		return result
	var ps := load(path) as PackedScene
	if ps == null:
		return result
	var inst := ps.instantiate()
	var stack: Array[Node] = [inst]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			var mi := n as MeshInstance3D
			var sm: Mesh = _smooth_mesh_normals(mi.mesh)
			var aabb: AABB = sm.get_aabb()
			var offset := Vector3(aabb.position.x + aabb.size.x * 0.5, aabb.position.y, aabb.position.z + aabb.size.z * 0.5)
			var centered := ArrayMesh.new()
			for s in range(sm.get_surface_count()):
				var arr: Array = sm.surface_get_arrays(s)
				var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				for k in range(vs.size()):
					vs[k] = vs[k] - offset
				arr[Mesh.ARRAY_VERTEX] = vs
				centered.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
				var src_m: Material = mi.get_active_material(s)
				if src_m is BaseMaterial3D:
					var bm := (src_m as BaseMaterial3D).duplicate() as BaseMaterial3D
					_apply_wet_gloss_material(bm, true)
					centered.surface_set_material(centered.get_surface_count() - 1, bm)
			result.append(centered)
		for ch in n.get_children():
			stack.append(ch)
	inst.free()
	return result

func _load_glb_setpiece_mesh(path: String) -> Mesh:
	if not ResourceLoader.exists(path):
		push_warning("Missing setpiece GLB: %s" % path)
		return null
	var ps := load(path) as PackedScene
	if ps == null:
		return null
	var inst := ps.instantiate()
	var mi := _find_mesh_instance(inst)
	var mesh: Mesh = null
	if mi != null:
		mesh = _smooth_mesh_normals(mi.mesh)
		for s in range(mesh.get_surface_count()):
			var src_m: Material = mi.get_active_material(s)
			if src_m is BaseMaterial3D:
				var bm := (src_m as BaseMaterial3D).duplicate() as BaseMaterial3D
				_apply_wet_gloss_material(bm, true)
				bm.emission_enabled = true
				if bm.albedo_texture != null:
					bm.emission_texture = bm.albedo_texture
					bm.emission = Color(1.0, 1.0, 1.0)
				else:
					bm.emission = bm.albedo_color
				bm.emission_energy_multiplier = 0.24
				mesh.surface_set_material(s, bm)
	inst.free()
	return mesh

func _biome_idx_at_d(d: float) -> int:
	return (start_biome_idx + int(floor(maxf(0.0, d) / ZONE_LEN))) % BIOME_COUNT

func is_desert_at_d(d: float) -> bool:
	return _biome_idx_at_d(d) == DESERT_BIOME_IDX

func _load_glb_props() -> void:
	for p in ["palm_tree", "palm_tree_b", "palm_tree_c"]:
		var m := _load_glb_mesh("res://assets/models/%s.glb" % p, 0.16)
		if m != null:
			_glb_palm_meshes.append(m)
	for f in ["wildflowers_pink", "wildflowers_purple", "wildflowers_white", "wildflowers_yellow"]:
		var fm := _load_glb_mesh("res://assets/models/%s.glb" % f, 0.22)
		if fm != null:
			_glb_flower_meshes.append(fm)
	_glb_sunflower_mesh = _load_glb_mesh("res://assets/models/sunflower.glb", 0.20)
	_glb_ramp_rock_mesh = _load_glb_mesh("res://assets/models/ramp_rock.glb", 0.30)
	for r in ["stylized_rock_b", "stylized_rock_c", "ramp_rock"]:
		var rm := _load_glb_mesh("res://assets/models/%s.glb" % r, 0.30)
		if rm != null:
			_glb_rock_meshes.append(rm)
	# Warm sunlit terracotta-sandstone rock variants for the Golden Desert level
	for r in ["stylized_rock_b", "stylized_rock_c", "ramp_rock"]:
		var drm := _load_glb_mesh_tinted("res://assets/models/%s.glb" % r, Color(0.88, 0.60, 0.36), 0.24)
		if drm != null:
			_glb_desert_rock_meshes.append(drm)

	# Real CC0/CC-BY biome props (v0.11.2): Golden Desert Cacti, Crystal Alpine Ice Crystals & Beach Umbrellas!
	for ck in ["cactus", "cactus_b"]:
		var cm := _load_glb_setpiece_mesh("res://assets/models/%s.glb" % ck)
		if cm != null:
			_glb_cactus_meshes.append(cm)
	_glb_ice_crystal_mesh = _load_glb_setpiece_mesh("res://assets/models/ice_crystal.glb")
	if ResourceLoader.exists("res://assets/models/beach_umbrella.glb"):
		_glb_umbrella_scene = load("res://assets/models/beach_umbrella.glb") as PackedScene

	# v0.12.0 New Biome Real CC0/CC-BY GLB Props (Sunlit Coral Lagoon, Sakura Sunset Springs, Aqua Glass Metropolis)
	if ResourceLoader.exists("res://assets/models/coral_reef.glb"):
		_glb_coral_reef_scene = load("res://assets/models/coral_reef.glb") as PackedScene
		_glb_coral_meshes = _extract_individual_scene_meshes("res://assets/models/coral_reef.glb")
	_glb_seashell_mesh = _load_glb_setpiece_mesh("res://assets/models/seashell.glb")
	_glb_nautilus_mesh = _load_glb_setpiece_mesh("res://assets/models/nautilus.glb")
	_glb_sakura_mesh = _load_glb_setpiece_mesh("res://assets/models/sakura_tree.glb")
	if _glb_sakura_mesh != null:
		_glb_sakura_canopy_mesh = _extract_canopy_only_mesh(_glb_sakura_mesh, 0.48)
	for pm in _glb_palm_meshes:
		var cm: ArrayMesh = _extract_canopy_only_mesh(pm, 0.72)
		if cm != null:
			_glb_palm_canopy_meshes.append(cm)
	_glb_torii_mesh = _load_glb_setpiece_mesh("res://assets/models/torii_gate.glb")
	_glb_stone_lamp_mesh = _load_glb_setpiece_mesh("res://assets/models/stone_lamp.glb")
	if ResourceLoader.exists("res://assets/models/water_fountain.glb"):
		_glb_fountain_scene = load("res://assets/models/water_fountain.glb") as PackedScene
	if ResourceLoader.exists("res://assets/models/potted_plant.glb"):
		_glb_planter_scene = load("res://assets/models/potted_plant.glb") as PackedScene
	if ResourceLoader.exists("res://assets/models/floating_city.glb"):
		_glb_floating_city_scene = load("res://assets/models/floating_city.glb") as PackedScene

	# Giant 2000s / Frutiger Aero interactive set-pieces (real CC-BY GLB models, see CREDITS.md)
	for sp_key in ["duck", "beachball", "surfboard", "crt", "boombox"]:
		var sm := _load_glb_setpiece_mesh("res://assets/models/setpiece_%s.glb" % sp_key)
		if sm != null:
			_setpiece_meshes[sp_key] = sm
	print("GLB_PROPS_LOADED palms=%d flowers=%d sunflower=%s ramp=%s rocks=%d setpieces=%d" % [_glb_palm_meshes.size(), _glb_flower_meshes.size(), str(_glb_sunflower_mesh != null), str(_glb_ramp_rock_mesh != null), _glb_rock_meshes.size(), _setpiece_meshes.size()])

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
		g_mmi.visibility_range_end = 112.0
		g_mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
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
	var t_arr: Array[Vector4] = []
	t_arr.resize(20)
	for i in range(20):
		t_arr[i] = trail[i] if i < trail.size() else Vector4(0.0, -999.0, 0.0, 0.0)
	_blade_mat.set_shader_parameter("trail_pts", t_arr)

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
		_grass_mat.set_shader_parameter("cliff_light", b_a.get("cliff_light", Color(0.76, 0.72, 0.60)))
		_grass_mat.set_shader_parameter("cliff_dark", b_a.get("cliff_dark", Color(0.38, 0.40, 0.37)))
		_grass_mat.set_shader_parameter("next_cliff_light", b_b.get("cliff_light", Color(0.76, 0.72, 0.60)))
		_grass_mat.set_shader_parameter("next_cliff_dark", b_b.get("cliff_dark", Color(0.38, 0.40, 0.37)))
		_grass_mat.set_shader_parameter("trans_d_start", trans_d_start)
		_grass_mat.set_shader_parameter("trans_d_end", trans_d_end)
		var da: float = 1.0 if bool(b_a.get("is_desert", false)) else 0.0
		var db: float = 1.0 if bool(b_b.get("is_desert", false)) else 0.0
		_grass_mat.set_shader_parameter("desert_a", da)
		_grass_mat.set_shader_parameter("desert_b", db)
		var ca: float = 1.0 if bool(b_a.get("is_coral", false)) else 0.0
		var cb: float = 1.0 if bool(b_b.get("is_coral", false)) else 0.0
		_grass_mat.set_shader_parameter("coral_a", ca)
		_grass_mat.set_shader_parameter("coral_b", cb)
		var ma: float = 1.0 if bool(b_a.get("is_metro", false)) else 0.0
		var mb: float = 1.0 if bool(b_b.get("is_metro", false)) else 0.0
		_grass_mat.set_shader_parameter("metro_a", ma)
		_grass_mat.set_shader_parameter("metro_b", mb)
		var dt_blend: float = lerpf(da, db, water_t)
		if _glass_ramp_mat:
			_glass_ramp_mat.set_shader_parameter("desert_tint", dt_blend)
		if _bounce_dome_mat:
			_bounce_dome_mat.set_shader_parameter("desert_tint", dt_blend)
		if _bounce_rim_mat:
			_bounce_rim_mat.albedo_color = Color(0.72, 0.98, 1.0).lerp(Color(1.0, 0.92, 0.65), dt_blend)
			_bounce_rim_mat.emission = Color(0.32, 0.94, 1.0).lerp(Color(1.0, 0.78, 0.34), dt_blend)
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
		var fidx: int = cur_far + 3 + i
		var fdata: Dictionary = _compute_far_chunk_data(fidx, gen)
		_commit_far_chunk(_far_chunks[i], fdata)

func center_x(d: float) -> float:
	return sin(d * 0.0085 + float(stage_seed % 37) * 0.17) * 14.0 + cos(d * 0.0038) * 9.0

func _ramp_boost_at(x: float, d: float) -> float:
	# v0.11.0 Haste-style sweeping speed-dip -> tall rounded crest launch ramp (~195m spacing, strictly clear of rivers!)
	if d < 80.0:
		return 0.0
	var spacing: float = 195.0
	var slot: int = int(floor((d - 110.0) / spacing))
	if slot < 0:
		return 0.0
	var ramp_d: float = 110.0 + float(slot) * spacing + 46.0
	var dd: float = d - ramp_d
	if absf(dd) > 58.0:
		return 0.0
	if not is_desert_at_d(ramp_d):
		var approx_r: int = maxi(0, int(floor((ramp_d - RIVER_FIRST_D) / RIVER_SPACING)))
		for rs in range(maxi(0, approx_r - 1), approx_r + 2):
			var rd: float = RIVER_FIRST_D + float(rs) * RIVER_SPACING
			if absf(ramp_d - rd) < 80.0:
				return 0.0
	var dx: float = x - center_x(ramp_d)
	var lat_w: float = exp(-(dx * dx) / (30.0 * 30.0))
	if lat_w < 0.02:
		return 0.0
	# Sweeping mega-crest every 3rd kicker for giant panoramic air & deep dive valleys!
	var is_mega: bool = (slot > 0 and (slot % 3) == 1)
	var dip_amp: float = -5.4 if is_mega else -3.6
	var kick_amp: float = 10.6 if is_mega else 5.8
	var dip: float = dip_amp * exp(-((dd + 24.0) * (dd + 24.0)) / (20.5 * 20.5))
	var kicker: float = kick_amp * exp(-((dd - 14.0) * (dd - 14.0)) / (15.5 * 15.5))
	return (dip + kicker) * lat_w

func _base_height_at(x: float, z: float) -> float:
	# v0.13.0: Monumental Haste / Sonic Frontiers (Kronos Island) / Final Fantasy (Calm Lands) terrain!
	# Broad sweeping windy meadow plains & grassy highland plateaus -> grand Haste downslope plunges ->
	# dramatic asymmetric terraced cliff walls & highland mesas flanking both sides (ZERO narrow floating ribbon!).
	var d: float = -z
	var base_drop: float = -d * 0.195

	# Macro plateau-topped wave (~420m cycle): broad flat-ish sweeping highland plains & wide sunlit valleys
	# connected by long, steep, super-readable Haste downhill plunges!
	var p1: float = sin(d * 0.015 + 0.40)
	var plateau_macro: float = (p1 / sqrt(0.28 + p1 * p1)) * 21.5
	var grand_swell: float = sin(d * 0.0072 - 0.65) * 14.5
	var plain_breath: float = cos(d * 0.023 + 0.85) * 2.6
	var long_h: float = base_drop + plateau_macro + grand_swell + plain_breath

	var lateral_dx: float = x - center_x(d)
	var abs_lat: float = absf(lateral_dx)
	var side: float = 1.0 if lateral_dx >= 0.0 else -1.0

	# Extra-wide, silky-smooth playable meadow floor (zero jarring micro-bumps!)
	var valley_dish: float = minf(3.2, (lateral_dx * lateral_dx) * 0.00055)
	var cross_tilt: float = sin(d * 0.0085 + 0.6) * clampf(lateral_dx * 0.040, -2.2, 2.2)
	var plain_undul: float = sin(x * 0.015 + d * 0.0085) * 1.15 + cos(x * 0.011 - d * 0.0095) * 0.85

	# Asymmetric organic highland cliff setback (ranges ~38m..70m per side so plains breathe wide & open!)
	var setback: float = 54.0 + sin(d * 0.0105 + side * 2.1 + 0.3) * 10.0 + cos(d * 0.0048 - side * 1.3) * 6.0
	var ed1: float = abs_lat - setback
	var cliff_h: float = 0.0
	if ed1 > 0.0:
		# Terrace 1: crisp sunlit cliff face (~15.5-20m rise over 12.5m) topped by a lush grassy plateau shelf
		var t1: float = _quintic(clampf(ed1 / 12.5, 0.0, 1.0))
		var h1: float = 15.5 + 4.5 * sin(d * 0.0095 + side * 2.4)
		cliff_h += t1 * h1
		# Terrace 2: upper highland mesa rising beyond a ~22m wide grassy shelf
		var ed2: float = ed1 - 34.0
		if ed2 > 0.0:
			var t2: float = _quintic(clampf(ed2 / 15.0, 0.0, 1.0))
			var h2: float = 21.0 + 7.5 * cos(d * 0.0072 - side * 1.5)
			cliff_h += t2 * h2
		# Endless rolling outer highland hills extending smoothly to the horizon (no cutoff walls!)
		if ed1 > 54.0:
			var outer_blend: float = _quintic(clampf((ed1 - 54.0) / 42.0, 0.0, 1.0))
			cliff_h += (sin(x * 0.013 + d * 0.0075) * 6.5 + cos(x * 0.009 - d * 0.006) * 4.5) * outer_blend

	if d < 28.0:
		var smooth_b: float = _quintic(maxf(0.0, d) / 28.0)
		long_h = lerpf(-d * 0.12, long_h, smooth_b)

	return long_h + valley_dish + cross_tilt + plain_undul + cliff_h + _ramp_boost_at(x, d)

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

		var lat_fade: float = 1.0 - _quintic(clampf((absf(x - float(r["cx"])) - 46.0) / 28.0, 0.0, 1.0))
		if lat_fade <= 0.001:
			continue
		var wl: float = float(r["water_level"])
		if rn < 1.0:
			var bowl_depth: float = 3.10 * (1.0 - rn * rn)
			var floor_y: float = wl - bowl_depth
			var rim_t: float = _quintic((rn - 0.62) / 0.38)
			var carved_y: float = lerpf(floor_y, wl + 0.06, rim_t)
			h = lerpf(h, minf(h, carved_y), lat_fade)
		else:
			var t_out: float = (rn - 1.0) / 1.35
			var blend_out: float = (1.0 - _quintic(t_out)) * lat_fade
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
		var fidx: int = cur_far + 3 + i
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
		if dist_chunks >= -1 and dist_chunks <= 1:
			mm.visible_instance_count = full_cnt
		elif dist_chunks == 2:
			mm.visible_instance_count = int(float(full_cnt) * 0.50)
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
	var half_span_x: float = float(CELLS_X) * STEP_X * 0.5

	var vx_count: int = CELLS_X + 1
	var vz_count: int = CELLS_Z + 1
	var grid_total: int = vx_count * vz_count

	var heights := PackedFloat32Array()
	heights.resize(grid_total)
	var l_rel := PackedFloat32Array()
	l_rel.resize(grid_total)
	var l_mask := PackedFloat32Array()
	l_mask.resize(grid_total)

	# Bit-exact row-wise center_x(-wz) alignment guarantees 100% seamless stitching across chunk boundaries (ZERO floating lips!)
	for iz in range(vz_count):
		var wz: float = z_start - float(iz) * STEP_Z
		var row_x0: float = center_x(-wz) - half_span_x
		for ix in range(vx_count):
			var wx: float = row_x0 + float(ix) * STEP_X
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
		var row_x0: float = center_x(-wz) - half_span_x
		for ix in range(vx_count):
			var wx: float = row_x0 + float(ix) * STEP_X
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
	var first_tuft := Vector3.ZERO
	var count: int = 0
	# v0.10.1: grass now spans the FULL near-terrain width (72 cells x 3 m = 216 m) so drifting far
	# sideways never reveals bare flat grass. Same ~1.36 m jittered grid spacing as before.
	# Lean 60 FPS grass grid spanning +/-68m across playable valley & flanking hills (2700 tufts/chunk even coverage!)
	var span_x: float = 156.0
	var gx_n: int = 90
	var gz_n: int = 30
	var dx_cell: float = span_x / float(gx_n)
	var dz_cell: float = CHUNK_LEN / float(gz_n)
	for iz_g in range(gz_n):
		for ix_g in range(gx_n):
			if count >= GRASS_TUFTS_PER_CHUNK:
				break
			var cell_id: int = iz_g * gx_n + ix_g
			var wz: float = z_start - (float(iz_g) + rng.randf_range(0.12, 0.88)) * dz_cell
			var d_pt: float = maxf(0.0, -wz)
			var zone_i: int = _biome_idx_at_d(d_pt)
			# Golden Desert (Biome 4): ZERO grass on sweeping Journey dunes!
			if zone_i == DESERT_BIOME_IDX or zone_i == CORAL_BIOME_IDX or zone_i == METRO_BIOME_IDX:
				continue
			# Crystal Alpine (Biome 3, snowy) has way less grass (~12% sparse frosty tufts peeking through snow)!
			if zone_i == 3 and _hash_f(cell_id, chunk_idx + 313) > 0.12:
				continue
			var row_cx: float = center_x(d_pt)
			var wx: float = row_cx - span_x * 0.5 + (float(ix_g) + rng.randf_range(0.12, 0.88)) * dx_cell
			var fx: float = (wx - (row_cx - half_span_x)) / STEP_X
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
			# v0.10.1: exclude tufts only where the ground actually LOOKS like sand (same sand_zone
			# formula as frutiger_grass.gdshader), so grass tufts grow right up to the sandy beach edge
			# and everywhere the ground texture is grass.
			var sand_vis: float = 0.0
			for vi_c: int in [v00, v10, v01, v11]:
				var sv: float = l_mask[vi_c] * (1.0 - smoothstep(0.85, 2.55, l_rel[vi_c]))
				sand_vis = maxf(sand_vis, sv)
			if sand_vis > 0.10:
				continue
			var n0: Vector3 = norms[v00].lerp(norms[v10], tx)
			var n1: Vector3 = norms[v01].lerp(norms[v11], tx)
			var sn: Vector3 = n0.lerp(n1, tz).normalized()
			if sn.y < 0.72:
				continue
			var wy: float = lerpf(lerpf(heights[v00], heights[v10], tx), lerpf(heights[v01], heights[v11], tx), tz) - 0.02
			var yaw: float = rng.randf_range(0.0, TAU)
			var patch_wave: float = sin(wx * 0.085 + wz * 0.062) * cos(wx * 0.051 - wz * 0.093)
			var patch_01: float = clampf(patch_wave * 0.5 + 0.5, 0.0, 1.0)
			var sc_xz: float = rng.randf_range(0.95, 1.42)
			# v0.10.1: ~1.5x taller overall, keeping organic height-patch variation.
			var sc_y: float = lerpf(0.74, 1.58, patch_01) * rng.randf_range(0.90, 1.10) * GRASS_HEIGHT_MULT
			# Align tuft +Y to EXACT terrain surface normal so roots match terrain lighting 100% invisibly!
			var ref_v := Vector3(cos(yaw), 0.0, sin(yaw))
			var bx: Vector3 = ref_v.cross(sn).normalized() * sc_xz
			var bz: Vector3 = sn.cross(bx).normalized() * sc_xz
			var by: Vector3 = sn * sc_y
			var bi: int = count * 12
			grass_buf[bi + 0] = bx.x; grass_buf[bi + 1] = by.x; grass_buf[bi + 2] = bz.x; grass_buf[bi + 3] = wx
			grass_buf[bi + 4] = bx.y; grass_buf[bi + 5] = by.y; grass_buf[bi + 6] = bz.y; grass_buf[bi + 7] = wy
			grass_buf[bi + 8] = bx.z; grass_buf[bi + 9] = by.z; grass_buf[bi + 10] = bz.z; grass_buf[bi + 11] = wz
			if count == 0:
				first_tuft = Vector3(wx, wy, wz)
			count += 1

	# v0.10.1: park unused slots (zero-scale, invisible) at the first real tuft instead of the
	# world origin, so the MultiMesh AABB stays tight to this chunk. Otherwise partial chunks
	# (riverbanks / beaches) got an AABB stretched to z=0 and the 138 m visibility range culled
	# all their grass, leaving bare banks.
	if count > 0 and count < GRASS_TUFTS_PER_CHUNK:
		for ui: int in range(count, GRASS_TUFTS_PER_CHUNK):
			var ub: int = ui * 12
			grass_buf[ub + 3] = first_tuft.x
			grass_buf[ub + 7] = first_tuft.y
			grass_buf[ub + 11] = first_tuft.z

	return {
		"index": chunk_idx,
		"gen": gen,
		"arrays": arrays,
		"grass_buf": grass_buf,
		"grass_count": count,
	}

func _compute_far_chunk_data(far_idx: int, gen: int) -> Dictionary:
	var z_start: float = -float(far_idx) * FAR_CHUNK_LEN
	var half_span_x: float = float(FAR_CELLS_X) * FAR_STEP_X * 0.5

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

	# Bit-exact row-wise center_x(-wz) alignment across far chunks (480m wide, 1,120m look-ahead!)
	for iz in range(vz_count):
		var wz: float = z_start - float(iz) * FAR_STEP_Z
		var row_x0: float = center_x(-wz) - half_span_x
		for ix in range(vx_count):
			var wx: float = row_x0 + float(ix) * FAR_STEP_X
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
	# v0.10.1: unused buffer slots are identity/zero transforms at the world origin, which
	# stretched the MultiMesh AABB toward z=0 on partial chunks (riverbanks!). The
	# visibility_range_end (138 m) then culled ALL grass on those chunks far from the origin,
	# leaving bare riverbank/beach edges. Pin the AABB to this chunk's terrain bounds instead.
	var cab: AABB = mesh.get_aabb()
	cab = cab.grow(4.0)
	cab.size.y += 6.0
	g_mmi.custom_aabb = cab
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
	for bi in range(maxi(0, cur_band - 1), cur_band + 5):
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
	dash_pickups.clear()
	sky_rails.clear()
	for k in _bands.keys():
		var b: Dictionary = _bands[k]
		water_pools.append_array(b["lagoons"])
		rideables.append_array(b["rideables"])
		tree_trunks.append_array(b["trunks"])
		boost_rings.append_array(b["rings"])
		coins.append_array(b["coins"])
		if b.has("dash_pickups"):
			dash_pickups.append_array(b["dash_pickups"])
		if b.has("sky_rails"):
			sky_rails.append_array(b["sky_rails"])

func _try_reserve_spot(occupied: Array[Dictionary], adj_occupied: Array[Dictionary], x: float, z: float, radius: float, extra_gap: float = 12.0, kind: String = "prop") -> bool:
	# Strict unified anti-overlap & anti-clumping spatial check across current + adjacent bands!
	for e in occupied:
		var min_d: float = float(e["r"]) + radius + extra_gap
		var dx: float = x - float(e["x"])
		var dz: float = z - float(e["z"])
		if dx * dx + dz * dz < min_d * min_d:
			return false
	for e in adj_occupied:
		var min_d: float = float(e["r"]) + radius + extra_gap
		var dx: float = x - float(e["x"])
		var dz: float = z - float(e["z"])
		if dx * dx + dz * dz < min_d * min_d:
			return false
	occupied.append({"x": x, "z": z, "r": radius, "kind": kind})
	return true

func verify_no_overlaps() -> Dictionary:
	# Automated audit across all active bands: counts any pairs closer than (rA + rB + 8.0m)
	var all_pts: Array[Dictionary] = []
	for k in _bands.keys():
		var b: Dictionary = _bands[k]
		if b.has("occupied"):
			all_pts.append_array(b["occupied"])
	var overlaps: int = 0
	var min_clearance: float = 999.0
	for i in range(all_pts.size()):
		var a: Dictionary = all_pts[i]
		for j in range(i + 1, all_pts.size()):
			var b: Dictionary = all_pts[j]
			var dx: float = float(a["x"]) - float(b["x"])
			var dz: float = float(a["z"]) - float(b["z"])
			var dist: float = sqrt(dx * dx + dz * dz)
			var clearance: float = dist - (float(a["r"]) + float(b["r"]))
			if clearance < min_clearance:
				min_clearance = clearance
			if clearance < 8.0:
				overlaps += 1
	return {"total_props": all_pts.size(), "overlaps": overlaps, "min_clearance_m": snappedf(min_clearance, 0.01)}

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
	var b_dash_pickups: Array[Dictionary] = []
	var b_sky_rails: Array[Dictionary] = []
	var b_occupied: Array[Dictionary] = []
	var adj_occupied: Array[Dictionary] = []
	for adj_bi in [band_idx - 1, band_idx + 1]:
		if _bands.has(adj_bi) and _bands[adj_bi].has("occupied"):
			adj_occupied.append_array(_bands[adj_bi]["occupied"])
	var clear_zones: Array[Vector2] = [] # [d_min, d_max] reserved strictly for intentional Flow Sequences!

	var rng := RandomNumberGenerator.new()
	rng.seed = stage_seed + band_idx * 4999 + 131

	var zone_b: int = _biome_idx_at_d(d_start + BAND_LEN * 0.5)
	var is_desert_band: bool = (zone_b == DESERT_BIOME_IDX)

	# 1. Organic meandering sideways rivers whose center falls in [d_start, d_end) (skipped in Golden Desert!)
	if not is_desert_band:
		var s_min: int = maxi(0, int(floor((d_start - RIVER_FIRST_D) / RIVER_SPACING)) - 1)
		var s_max: int = int(ceil((d_end - RIVER_FIRST_D) / RIVER_SPACING)) + 1
		for s in range(s_min, s_max + 1):
			var r: Dictionary = _river_for_slot(s)
			var rd_c: float = -float(r["z0"])
			if rd_c >= d_start and rd_c < d_end and not is_desert_at_d(rd_c):
				b_lagoons.append(r)
				_spawn_river_mesh(root, r)

	# 2a-v11.3: Colossal, Grand, Sky-High Long Traversal Rail (175-225m long, 18-38m high Haste sky-rail!)
	if band_idx >= 3 and (band_idx % 5) == 3:
		_spawn_colossal_sky_rail(root, band_idx, d_start, zone_b, b_sky_rails, b_occupied, adj_occupied, clear_zones, rng)

	# 2b-v11.3: Hand-Authored Intentional Flow Sequence Director (with strict anti-overlap registry!)
	_spawn_flow_sequence(root, band_idx, d_start, d_end, is_desert_band, b_rideables, b_dash_pickups, b_occupied, adj_occupied, clear_zones, rng)

	# 2. Trees & sculpted mossy river-boulders
	var d: float = maxf(42.0, d_start + 8.0)
	while d < d_end - 8.0:
		var cx: float = center_x(d)
		for side in [-1.0, 1.0]:
			var offset: float = side * rng.randf_range(26.0, 48.0)
			var px: float = cx + offset
			var pz: float = -d + rng.randf_range(-10.0, 10.0)
			if is_near_water(px, pz, 8.0):
				continue
			if normal_at(px, pz).y < 0.80:
				continue
			if zone_b != DESERT_BIOME_IDX and zone_b != CORAL_BIOME_IDX and zone_b != SAKURA_BIOME_IDX and zone_b != METRO_BIOME_IDX and not _tree_scenes.is_empty():
				if not _try_reserve_spot(b_occupied, adj_occupied, px, pz, 4.5, 12.0, "tree"):
					continue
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

		var in_seq_corridor: bool = false
		for cz in clear_zones:
			if d >= cz.x and d <= cz.y:
				in_seq_corridor = true
				break
		if not in_seq_corridor and rng.randf() < 0.34:
			var rside: float = -1.0 if rng.randf() < 0.5 else 1.0
			var rx: float = cx + rside * rng.randf_range(18.0, 32.0)
			var rz: float = -d - rng.randf_range(6.0, 18.0)
			if not is_near_water(rx, rz, 6.5) and normal_at(rx, rz).y >= 0.82 and _try_reserve_spot(b_occupied, adj_occupied, rx, rz, 4.5, 12.0, "rock"):
				var rsc: float = rng.randf_range(0.62, 0.98)
				var rgy: float = height_at(rx, rz)
				var rmi := MeshInstance3D.new()
				var rock_pool: Array[Mesh] = _glb_desert_rock_meshes if (is_desert_band and not _glb_desert_rock_meshes.is_empty()) else _glb_rock_meshes
				if not rock_pool.is_empty():
					rmi.mesh = rock_pool[rng.randi() % rock_pool.size()]
				rmi.position = Vector3(rx, rgy - 0.28, rz)
				rmi.rotation = Vector3(rng.randf_range(-0.06, 0.06), rng.randf_range(0.0, TAU), rng.randf_range(-0.06, 0.06))
				rmi.scale = Vector3(rsc * 1.12, rsc * 0.92, rsc * 1.05)
				rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(rmi)
				# Honest full-height solid collision matching stylized_rock AABB (3.78 x 2.48 x 3.60)!
				b_rideables.append({
					"x": rx, "z": rz,
					"top_y": rgy + rsc * 2.25,
					"radius": rsc * 1.90,
					"launch_vy": 13.0,
					"launch_boost": 4.0,
					"kind": "rock",
				})
		d += rng.randf_range(28.0, 44.0)

	# 2b. Rideable Natural Mossy Ramp Rocks & Curved Fallen Root-Ramp Trees (launch Gary into downhill slopes!)
	# (Random rock/root ramps replaced by intentional Flow Sequence Director below for clean Haste readability!)



	# 2c. HUGE Frutiger Aero Palm Trees + Biome-Specific Real .glb Props (Desert Cacti, Alpine Ice Crystals, Beach Umbrellas!)
	if zone_b == 0 or zone_b == 1:
		_spawn_palms_band(root, d_start, d_end, zone_b, b_lagoons, b_trunks, b_occupied, adj_occupied, rng)
		_spawn_beach_umbrellas_band(root, d_start, d_end, b_lagoons, b_occupied, adj_occupied, rng)
	elif is_desert_band:
		_spawn_desert_cacti_band(root, d_start, d_end, b_trunks, b_occupied, adj_occupied, clear_zones, rng)
	elif zone_b == ALPINE_BIOME_IDX:
		_spawn_alpine_crystals_band(root, d_start, d_end, b_trunks, b_occupied, adj_occupied, clear_zones, rng)
	elif zone_b == CORAL_BIOME_IDX:
		_spawn_coral_lagoon_band(root, d_start, d_end, b_trunks, b_occupied, adj_occupied, clear_zones, rng)
	elif zone_b == SAKURA_BIOME_IDX:
		_spawn_sakura_springs_band(root, d_start, d_end, b_trunks, b_occupied, adj_occupied, clear_zones, rng)
	elif zone_b == METRO_BIOME_IDX:
		_spawn_metro_city_band(root, d_start, d_end, b_trunks, b_occupied, adj_occupied, clear_zones, rng)

	# 2d. Multi-Petal Wildflowers, Coastal Ferns & Rare Sunlit Sunflowers (Meadow, Atoll & Sakura only!)
	if zone_b == 0 or zone_b == 1 or zone_b == SAKURA_BIOME_IDX:
		_spawn_wildflowers_band(root, d_start, d_end, rng)
		_spawn_coastal_ferns_band(root, d_start, d_end, zone_b, b_lagoons, rng)
	if zone_b == 0:
		_spawn_sunflowers_band(root, d_start, d_end, rng)

	# 3. Boost rings (OCCASIONAL rare highlight: only 1 every ~960m!)
	var rd: float = maxf(110.0, d_start + 120.0) if (band_idx % 4 == 1) else (d_end + 10.0)
	while rd < d_end - 40.0:
		var rcx: float = center_x(rd) + rng.randf_range(-9.0, 9.0)
		var rcz: float = -rd
		if not _try_reserve_spot(b_occupied, adj_occupied, rcx, rcz, 5.0, 10.0, "ring"):
			rd += rng.randf_range(130.0, 175.0)
			continue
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
		"dash_pickups": b_dash_pickups,
		"sky_rails": b_sky_rails,
		"occupied": b_occupied,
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
			var end_t: float = clampf((absf(u * 2.0 - 1.0) - 0.72) / 0.28, 0.0, 1.0)
			verts[vi] = Vector3(wx, wl - end_t * end_t * 3.8, wz)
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
	# Honest full-height solid collisions on EVERY rock, Duck, Boombox & CRT!
	# Only landing cleanly from above onto the top deck bounces/glides; side/front/low hits ALWAYS pop!
	for r in rideables:
		if bool(r.get("is_ramp", false)) or bool(r.get("is_dome", false)) or bool(r.get("is_beachball", false)):
			continue
		var dz: float = pos.z - float(r["z"])
		var rad: float = float(r["radius"]) * 0.90
		if absf(dz) > rad + 1.2:
			continue
		var dx: float = pos.x - float(r["x"])
		if dx * dx + dz * dz < (rad + 0.80) * (rad + 0.80):
			var ty: float = float(r["top_y"])
			# Only pass over if genuinely above top deck (or descending onto the upper top rim)
			if pos.y >= ty - 0.35:
				continue
			if vel_y <= -2.0 and pos.y >= ty - 0.85:
				continue
			return {"hit": true, "x": float(r["x"]), "z": float(r["z"]), "radius": rad, "kind": str(r.get("kind", "rock"))}
	return {"hit": false}

func check_and_punt_beachball(pos: Vector3, player_vel: Vector3) -> Dictionary:
	# Colliding with a Giant Inflatable Beach Ball from ANY angle launches it flying & spinning across the sky!
	for r in rideables:
		if not bool(r.get("is_beachball", false)) or bool(r.get("punted", false)):
			continue
		var node := r.get("node", null) as Node3D
		if not is_instance_valid(node):
			continue
		var bcenter: Vector3 = node.global_position
		var brad: float = float(r["radius"])
		var delta: Vector3 = pos + Vector3(0.0, 0.9, 0.0) - bcenter
		if delta.length() < brad + 1.6:
			r["punted"] = true
			var p_spd: float = maxf(28.0, Vector2(player_vel.x, player_vel.z).length())
			var side_kick: float = clampf((bcenter.x - pos.x) * 2.8 + randf_range(-6.0, 6.0), -22.0, 22.0)
			var launch_v := Vector3(side_kick, 26.0 + p_spd * 0.36, -maxf(52.0, p_spd * 1.65))
			var spin_v := Vector3(randf_range(3.5, 6.5), randf_range(-5.5, 5.5), randf_range(-6.0, 6.0))
			_flying_beachballs.append({
				"node": node,
				"vel": launch_v,
				"spin": spin_v,
				"radius": brad,
				"age": 0.0,
			})
			return {"hit": true, "pos": bcenter, "vel": launch_v}
	return {"hit": false}

func update_flying_beachballs(dt: float) -> void:
	if _flying_beachballs.is_empty():
		return
	var kept: Array[Dictionary] = []
	for fb in _flying_beachballs:
		var node := fb["node"] as Node3D
		if not is_instance_valid(node):
			continue
		var age: float = float(fb["age"]) + dt
		if age > 7.5:
			continue
		fb["age"] = age
		var v: Vector3 = fb["vel"] as Vector3
		var sp: Vector3 = fb["spin"] as Vector3
		v.y -= 26.0 * dt
		var np: Vector3 = node.global_position + v * dt
		var gy: float = height_at(np.x, np.z) + float(fb["radius"]) * 0.72
		if np.y < gy:
			np.y = gy
			v.y = absf(v.y) * 0.76
			v.z *= 0.92
			sp *= 0.94
		node.global_position = np
		node.rotation += sp * dt
		fb["vel"] = v
		fb["spin"] = sp
		kept.append(fb)
	_flying_beachballs = kept

func get_rideable_surface(x: float, y: float, z: float) -> Dictionary:
	for r in rideables:
		var kind: String = str(r.get("kind", ""))
		if kind == "glass_ramp" or kind == "setpiece_surfboard":
			# Oriented rectangular curved launch ramp check!
			var rz: float = float(r["z"])
			var half_len: float = float(r.get("half_len", 8.0))
			var dz: float = z - rz
			if absf(dz) > half_len + 1.0:
				continue
			var rx: float = float(r["x"])
			var half_w: float = float(r.get("half_w", 5.0))
			var dx: float = x - rx
			if absf(dx) > half_w + 0.8:
				continue
			# Local progression t: 0 at entry (+half_len), 1 at launch lip (-half_len)
			var t: float = clampf((half_len - dz) / maxf(1.0, 2.0 * half_len), 0.0, 1.0)
			var surf_y: float = float(r["base_y"]) + float(r["rise_h"]) * (t * t * 0.72 + t * 0.28)
			# Generous Bubble-Glide tolerance so mid-air skims catch ramps smoothly!
			if y >= surf_y - 1.8 and y <= surf_y + 2.6:
				var out: Dictionary = r.duplicate()
				out["top_y"] = surf_y
				return out
			continue

		var dz2: float = z - float(r["z"])
		var rad: float = float(r["radius"])
		if absf(dz2) > rad + 1.6:
			continue
		var dx2: float = x - float(r["x"])
		if dx2 * dx2 + dz2 * dz2 <= (rad + 0.5) * (rad + 0.5):
			var ty: float = float(r["top_y"])
			var tol: float = 2.8 if (bool(r.get("is_ramp", false)) or bool(r.get("is_dome", false)) or bool(r.get("is_bouncy", false))) else 1.85
			if absf(y - ty) < tol:
				return r
	return {}

func trigger_dome_bounce_fx(dome_entry: Dictionary) -> void:
	var n := dome_entry.get("node", null) as Node3D
	if n != null and is_instance_valid(n):
		var tw := n.create_tween()
		tw.tween_property(n, "scale", Vector3(1.24, 0.64, 1.24), 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(n, "scale", Vector3(0.94, 1.16, 0.94), 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(n, "scale", Vector3.ONE, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	# Expanding iridescent aqua ripple shockwave ring!
	if n != null and is_instance_valid(n) and _dome_ripple_mat != null:
		var rip := MeshInstance3D.new()
		var rq := QuadMesh.new()
		rq.size = Vector2(14.5, 14.5)
		rq.orientation = PlaneMesh.FACE_Y
		rip.mesh = rq
		var rmat := _dome_ripple_mat.duplicate() as ShaderMaterial
		rmat.set_shader_parameter("pop_progress", 0.02)
		rip.material_override = rmat
		rip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rip.position = Vector3(0.0, 2.2, 0.0)
		n.add_child(rip)
		var rtw := rip.create_tween()
		rtw.tween_method(func(v: float) -> void: rmat.set_shader_parameter("pop_progress", v), 0.02, 1.0, 0.45)
		rtw.tween_callback(rip.queue_free)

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

	var dash_gained: int = 0
	for dp in dash_pickups:
		if bool(dp["collected"]):
			continue
		var dnode := dp["node"] as Node3D
		if not is_instance_valid(dnode):
			continue
		var dpos: Vector3 = dnode.position
		if absf(dpos.z - player_pos.z) > 140.0:
			continue
		dnode.position.y = float(dp["base_y"]) + sin(t_now * 1.3 + dpos.z * 0.2) * 0.42
		dnode.rotate_y(dt * 2.2)
		if (player_pos + Vector3(0.0, 1.0, 0.0) - dnode.position).length() < 3.4:
			dp["collected"] = true
			dnode.visible = false
			dash_gained += 1

	return {"coins": coins_gained, "ring": ring_hit, "dash_items": dash_gained}


func _course_yaw_at(d: float) -> float:
	var dx: float = center_x(d + 8.0) - center_x(d - 8.0)
	return atan2(dx, -16.0)


func _spawn_ramp_rock(parent: Node3D, pos: Vector3, b_rideables: Array[Dictionary]) -> void:
	# Real CC0 Quaternius mossy stylized rock, sunlit, aligned with the downhill racing line (-Z forward).
	var mi := MeshInstance3D.new()
	var is_des: bool = is_desert_at_d(-pos.z)
	mi.mesh = _glb_desert_rock_meshes[2] if (is_des and _glb_desert_rock_meshes.size() > 2) else _glb_ramp_rock_mesh
	mi.position = Vector3(pos.x, pos.y - 0.55, pos.z)
	mi.rotation = Vector3(deg_to_rad(-14.0), _course_yaw_at(-pos.z), 0.0)
	mi.scale = Vector3(1.05, 0.78, 1.35)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.visibility_range_end = 250.0
	parent.add_child(mi)

	b_rideables.append({
		"x": pos.x, "z": pos.z,
		"top_y": pos.y + 1.65,
		"radius": 3.8,
		"launch_vy": 15.2,
		"launch_boost": 8.0,
		"kind": "ramp_rock",
		"is_ramp": true,
	})


func _spawn_root_ramp_tree(parent: Node3D, pos: Vector3, b_rideables: Array[Dictionary]) -> void:
	# Real CC0 stylized mossy rock slab replacing the old procedural root-ramp, aligned downhill.
	var mi := MeshInstance3D.new()
	var is_des_r: bool = is_desert_at_d(-pos.z)
	if is_des_r and _glb_desert_rock_meshes.size() > 1:
		mi.mesh = _glb_desert_rock_meshes[1]
	elif _glb_rock_meshes.size() > 1:
		mi.mesh = _glb_rock_meshes[1]
	else:
		mi.mesh = _glb_ramp_rock_mesh
	mi.position = Vector3(pos.x, pos.y - 0.62, pos.z)
	mi.rotation = Vector3(deg_to_rad(-16.0), _course_yaw_at(-pos.z) + 0.35, 0.0)
	mi.scale = Vector3(1.15, 0.72, 1.55)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.visibility_range_end = 250.0
	parent.add_child(mi)

	b_rideables.append({
		"x": pos.x, "z": pos.z,
		"top_y": pos.y + 1.90,
		"radius": 3.5,
		"launch_vy": 16.0,
		"launch_boost": 8.8,
		"kind": "root_ramp",
		"is_ramp": true,
	})


func _spawn_palms_band(parent: Node3D, d_start: float, d_end: float, zone_b: int, b_lagoons: Array[Dictionary], b_trunks: Array[Dictionary], occupied: Array[Dictionary], adj_occupied: Array[Dictionary], rng: RandomNumberGenerator) -> void:
	# Smart spawning via MultiMeshInstance3D:
	# - Aero Meadow (zone 0): ONLY on sandy riverbanks right beside rivers (NEVER on dry hillcrests!)
	# - Tropical Atoll (zone 1): riverbanks + sunlit coastal flanks clear of the main downhill racing line!
	var xforms: Array[Transform3D] = []

	# 1. Riverbank palms directly along sandy shorelines of rivers in this band!
	for r in b_lagoons:
		var cx_r: float = float(r["cx"])
		for side_z in [-1.0, 1.0]:
			for k in range(6):
				var ox: float = rng.randf_range(-42.0, 42.0)
				var px: float = cx_r + ox
				var rcz: float = _river_center_z(r, px)
				var hw: float = _river_half_width(r, px)
				var pz: float = rcz + side_z * (hw + rng.randf_range(3.2, 8.8))
				var pd: float = -pz
				if absf(px - center_x(pd)) < 11.5:
					continue
				var py: float = height_at(px, pz)
				if is_in_water(px, py, pz) or normal_at(px, pz).y < 0.72:
					continue
				var sc: float = rng.randf_range(1.45, 2.05)
				var yaw: float = rng.randf_range(0.0, TAU)
				xforms.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), Vector3(px, py - 0.18, pz)))
				b_trunks.append({
					"x": px, "z": pz,
					"base_y": py - 0.5,
					"top_y": py + sc * 5.2,
					"radius": maxf(1.15, sc * 0.58),
					"kind": "small_palm",
				})

	# 2. Tropical Atoll coastal corridor palms (zone 1 only!)
	if zone_b == 1:
		var pd0: float = maxf(44.0, d_start + 14.0)
		while pd0 < d_end - 12.0:
			for pside in [-1.0, 1.0]:
				var px2: float = center_x(pd0) + pside * rng.randf_range(15.5, 32.0)
				var pz2: float = -pd0 + rng.randf_range(-8.0, 8.0)
				var py2: float = height_at(px2, pz2)
				if not is_in_water(px2, py2, pz2) and normal_at(px2, pz2).y >= 0.74 and _try_reserve_spot(occupied, adj_occupied, px2, pz2, 5.0, 12.0, "palm"):
					var sc2: float = rng.randf_range(3.40, 4.60)
					var yaw2: float = rng.randf_range(0.0, TAU)
					xforms.append(Transform3D(Basis(Vector3.UP, yaw2).scaled(Vector3.ONE * sc2), Vector3(px2, py2 - 0.18, pz2)))
					b_trunks.append({
						"x": px2, "z": pz2,
						"base_y": py2 - 0.5,
						"top_y": py2 + sc2 * 5.5,
						"radius": maxf(1.50, sc2 * 0.42),
						"kind": "palm",
					})
			pd0 += 30.0

	if xforms.is_empty():
		return

	if _glb_palm_meshes.is_empty():
		return
	var buckets: Array[Array] = []
	for _v in range(_glb_palm_meshes.size()):
		buckets.append([])
	for i in range(xforms.size()):
		buckets[i % _glb_palm_meshes.size()].append(xforms[i])
	for v in range(_glb_palm_meshes.size()):
		var items: Array = buckets[v]
		if items.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _glb_palm_meshes[v]
		mm.instance_count = items.size()
		for i in range(items.size()):
			mm.set_instance_transform(i, items[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = 620.0
		parent.add_child(mmi)


func _spawn_wildflowers_band(parent: Node3D, d_start: float, d_end: float, rng: RandomNumberGenerator) -> void:
	# Real CC0 Quaternius wildflower clusters, one MultiMeshInstance3D per variant per band (clear of sand/water/snow!)
	if _glb_flower_meshes.is_empty():
		return
	var count_max: int = 64
	var buckets: Array[Array] = []
	for _v in range(_glb_flower_meshes.size()):
		buckets.append([])
	var placed: int = 0
	for _i in range(count_max * 2):
		if placed >= count_max:
			break
		var fd: float = rng.randf_range(d_start + 6.0, d_end - 6.0)
		var fx: float = center_x(fd) + rng.randf_range(-28.0, 28.0)
		var fz: float = -fd
		if is_near_water(fx, fz, 9.5):
			continue
		var sn: Vector3 = normal_at(fx, fz)
		if sn.y < 0.78:
			continue
		var fy: float = height_at(fx, fz) - 0.03
		var sc: float = rng.randf_range(0.62, 0.98)
		var yaw: float = rng.randf_range(0.0, TAU)
		buckets[placed % _glb_flower_meshes.size()].append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), Vector3(fx, fy, fz)))
		placed += 1
	for v in range(_glb_flower_meshes.size()):
		var items: Array = buckets[v]
		if items.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _glb_flower_meshes[v]
		mm.instance_count = items.size()
		for i in range(items.size()):
			mm.set_instance_transform(i, items[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = 135.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		parent.add_child(mmi)


func _spawn_coastal_ferns_band(parent: Node3D, d_start: float, d_end: float, zone_b: int, b_lagoons: Array[Dictionary], rng: RandomNumberGenerator) -> void:
	# Procedural fern props retired (standing rule: real sourced models only).
	if _fern_mesh == null:
		return
	# Arched coastal fern tufts tucked near riverbanks & Tropical Atoll palms/rocks!
	var xforms: Array[Transform3D] = []
	for r in b_lagoons:
		var cx_r: float = float(r["cx"])
		for side_z in [-1.0, 1.0]:
			for _k in range(10):
				var px: float = cx_r + rng.randf_range(-38.0, 38.0)
				var rcz: float = _river_center_z(r, px)
				var hw: float = _river_half_width(r, px)
				var pz: float = rcz + side_z * (hw + rng.randf_range(2.6, 9.5))
				var py: float = height_at(px, pz)
				if is_in_water(px, py, pz) or normal_at(px, pz).y < 0.74:
					continue
				var sc: float = rng.randf_range(0.75, 1.35)
				xforms.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * sc), Vector3(px, py - 0.04, pz)))

	if zone_b == 1:
		for _j in range(28):
			var fd: float = rng.randf_range(d_start + 8.0, d_end - 8.0)
			var side: float = -1.0 if rng.randf() < 0.5 else 1.0
			var fx: float = center_x(fd) + side * rng.randf_range(12.0, 30.0)
			var fz: float = -fd
			var fy: float = height_at(fx, fz)
			if is_in_water(fx, fy, fz) or normal_at(fx, fz).y < 0.76:
				continue
			var sc2: float = rng.randf_range(0.85, 1.45)
			xforms.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * sc2), Vector3(fx, fy - 0.04, fz)))

	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _fern_mesh
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _fern_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 140.0
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	parent.add_child(mmi)


func _spawn_sunflowers_band(parent: Node3D, d_start: float, d_end: float, rng: RandomNumberGenerator) -> void:
	# Rare, tall, cheerful sunlit 3D sunflowers popping up occasionally in Aero Meadow patches!
	var xforms: Array[Transform3D] = []
	for _i in range(7):
		var fd: float = rng.randf_range(d_start + 14.0, d_end - 14.0)
		var side: float = -1.0 if rng.randf() < 0.5 else 1.0
		var fx: float = center_x(fd) + side * rng.randf_range(10.5, 24.0)
		var fz: float = -fd
		if is_near_water(fx, fz, 11.0) or normal_at(fx, fz).y < 0.80:
			continue
		var fy: float = height_at(fx, fz) - 0.04
		var sc: float = rng.randf_range(1.45, 1.95)
		# Face flower head generally toward camera (+Z) with charming slight random tilt!
		var yaw: float = rng.randf_range(-0.55, 0.55)
		xforms.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), Vector3(fx, fy, fz)))

	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	if _glb_sunflower_mesh == null:
		return
	mm.mesh = _glb_sunflower_mesh
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 185.0
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	parent.add_child(mmi)


# === SCULPTED ORGANIC 3D PROP MESH BUILDERS (SurfaceTool, built once at init) ===

func _palm_trunk_point(t: float) -> Vector3:
	# Graceful leaning curved tropical palm trunk (height ~9.2m, gentle S-lean)
	var h: float = t * 9.2
	var lean_x: float = sin(t * PI * 0.65) * 1.95
	var lean_z: float = pow(t, 1.6) * 0.45
	return Vector3(lean_x, h, lean_z)


func _build_sculpted_palm_trunk_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: int = 12
	var segs: int = 10
	var ring_verts: Array = []

	for ir in range(rings + 1):
		var t: float = float(ir) / float(rings)
		var c: Vector3 = _palm_trunk_point(t)
		var c_next: Vector3 = _palm_trunk_point(minf(1.0, t + 0.02))
		var c_prev: Vector3 = _palm_trunk_point(maxf(0.0, t - 0.02))
		var tangent: Vector3 = (c_next - c_prev).normalized()
		var side_v: Vector3 = tangent.cross(Vector3.BACK).normalized()
		var fwd_v: Vector3 = side_v.cross(tangent).normalized()
		# Flared root base tapering smoothly to slender crown neck + subtle ring-scar ridges
		var flare: float = exp(-t * 9.0) * 0.16
		var ridge: float = sin(t * TAU * 11.0) * 0.015
		var rad: float = lerpf(0.36, 0.15, pow(t, 0.78)) + flare + ridge
		var pts: Array = []
		for ic in range(segs + 1):
			var u: float = float(ic) / float(segs)
			var ang: float = u * TAU
			var nrm: Vector3 = (side_v * cos(ang) + fwd_v * sin(ang)).normalized()
			pts.append([c + nrm * rad, nrm, Vector2(u * 2.0, t * 5.0)])
		ring_verts.append(pts)

	for ir in range(rings):
		for ic in range(segs):
			var a = ring_verts[ir][ic]
			var b = ring_verts[ir][ic + 1]
			var c = ring_verts[ir + 1][ic + 1]
			var d = ring_verts[ir + 1][ic]
			st.set_normal(a[1]); st.set_uv(a[2]); st.add_vertex(a[0])
			st.set_normal(b[1]); st.set_uv(b[2]); st.add_vertex(b[0])
			st.set_normal(c[1]); st.set_uv(c[2]); st.add_vertex(c[0])
			st.set_normal(a[1]); st.set_uv(a[2]); st.add_vertex(a[0])
			st.set_normal(c[1]); st.set_uv(c[2]); st.add_vertex(c[0])
			st.set_normal(d[1]); st.set_uv(d[2]); st.add_vertex(d[0])

	# Cluster of 3 sculpted coconuts tucked beneath the crown!
	var crown: Vector3 = _palm_trunk_point(1.0)
	for k in range(3):
		var ang: float = float(k) / 3.0 * TAU + 0.4
		var cc: Vector3 = crown + Vector3(cos(ang) * 0.28, -0.26, sin(ang) * 0.28)
		_append_sphere_to_st(st, cc, Vector3(0.22, 0.26, 0.22), 7, 5, Vector2(0.5, 0.5))

	return st.commit()


func _build_sculpted_palm_crown_mesh() -> ArrayMesh:
	# 9 arching, curved, V-folded feathered tropical palm fronds radiating from crown!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var crown: Vector3 = _palm_trunk_point(1.0) + Vector3(0.0, 0.08, 0.0)
	var frond_count: int = 9
	var segs: int = 7

	for fi in range(frond_count):
		var ang: float = float(fi) / float(frond_count) * TAU + (0.18 if fi % 2 == 0 else -0.14)
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var right := Vector3(-sin(ang), 0.0, cos(ang))
		var flen: float = 4.5 if (fi % 2 == 0) else 3.9
		var arch_up: float = 1.45 if (fi % 2 == 0) else 1.85
		var droop: float = 2.65 if (fi % 2 == 0) else 1.95

		# Build 3-column V-folded curved frond strip (left edge, center midrib, right edge)
		var spine: Array = []
		for s in range(segs + 1):
			var v: float = float(s) / float(segs)
			var dist: float = v * flen
			var y_arc: float = sin(v * PI * 0.78) * arch_up - pow(v, 2.2) * droop
			var width: float = sin(pow(v, 0.7) * PI) * 0.92
			var center_p: Vector3 = crown + dir * dist + Vector3(0.0, y_arc, 0.0)
			# Graceful V-fold droop along left & right frond leaflets!
			var left_p: Vector3 = center_p - right * width + Vector3(0.0, -width * 0.30, 0.0)
			var right_p: Vector3 = center_p + right * width + Vector3(0.0, -width * 0.30, 0.0)
			spine.append([left_p, center_p, right_p, v])

		for s in range(segs):
			var r0 = spine[s]
			var r1 = spine[s + 1]
			# Left half quad
			st.set_uv(Vector2(0.0, r0[3])); st.add_vertex(r0[0])
			st.set_uv(Vector2(0.5, r0[3])); st.add_vertex(r0[1])
			st.set_uv(Vector2(0.5, r1[3])); st.add_vertex(r1[1])
			st.set_uv(Vector2(0.0, r0[3])); st.add_vertex(r0[0])
			st.set_uv(Vector2(0.5, r1[3])); st.add_vertex(r1[1])
			st.set_uv(Vector2(0.0, r1[3])); st.add_vertex(r1[0])
			# Right half quad
			st.set_uv(Vector2(0.5, r0[3])); st.add_vertex(r0[1])
			st.set_uv(Vector2(1.0, r0[3])); st.add_vertex(r0[2])
			st.set_uv(Vector2(1.0, r1[3])); st.add_vertex(r1[2])
			st.set_uv(Vector2(0.5, r0[3])); st.add_vertex(r0[1])
			st.set_uv(Vector2(1.0, r1[3])); st.add_vertex(r1[2])
			st.set_uv(Vector2(0.5, r1[3])); st.add_vertex(r1[1])

	st.generate_normals()
	return st.commit()


func _build_sculpted_ramp_rock_mesh() -> ArrayMesh:
	# Sculpted beveled granite ramp wedge with smooth angled launch face (+Z approach -> -Z crest) + mossy top UV!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx: int = 8
	var nz: int = 10
	var half_w: float = 2.85
	var half_l: float = 3.60
	var grid: Array = []

	for iz in range(nz + 1):
		var vz: float = float(iz) / float(nz) # 0 = +Z approach lip .. 1 = -Z drop-off back
		var row: Array = []
		for ix in range(nx + 1):
			var ux: float = float(ix) / float(nx) * 2.0 - 1.0 # -1..+1 across width
			# Smooth rounded boulder width profile (tapers naturally at ends)
			var w_env: float = 0.78 + 0.22 * sin(vz * PI)
			var x: float = ux * half_w * w_env
			var z: float = lerpf(half_l, -half_l, vz)
			# Smooth concave-to-launch ramp slope rising from 0.12m at +Z up to 1.85m near -Z, then beveled cliff drop!
			var ramp_h: float
			if vz < 0.80:
				var u_r: float = vz / 0.80
				ramp_h = 0.10 + pow(u_r, 1.35) * 1.82
			else:
				var u_b: float = (vz - 0.80) / 0.20
				ramp_h = lerpf(1.92, -0.15, u_b * u_b)
			# Beveled organic rock shoulders along left/right edges
			var edge_drop: float = pow(absf(ux), 2.6) * 0.72
			var facet: float = sin(ux * 5.2 + vz * 7.4) * 0.08 + cos(vz * 11.0 - ux * 3.6) * 0.05
			var y: float = maxf(-0.22, ramp_h * (1.0 - edge_drop) + facet)
			# UV.y < 0.40 maps to lush emerald moss cap on top launch deck; UV.y > 0.45 maps to granite rock sides!
			var uv_y: float = clampf(0.18 + pow(absf(ux), 2.2) * 0.62 + (0.48 if vz > 0.82 else 0.0), 0.05, 0.96)
			row.append([Vector3(x, y, z), Vector2((ux + 1.0) * 0.5, uv_y)])
		grid.append(row)

	for iz in range(nz):
		for ix in range(nx):
			var a = grid[iz][ix]
			var b = grid[iz][ix + 1]
			var c = grid[iz + 1][ix + 1]
			var d = grid[iz + 1][ix]
			st.set_uv(a[1]); st.add_vertex(a[0])
			st.set_uv(b[1]); st.add_vertex(b[0])
			st.set_uv(c[1]); st.add_vertex(c[0])
			st.set_uv(a[1]); st.add_vertex(a[0])
			st.set_uv(c[1]); st.add_vertex(c[0])
			st.set_uv(d[1]); st.add_vertex(d[0])

	st.generate_normals()
	return st.commit()


func _build_sculpted_root_ramp_mesh() -> ArrayMesh:
	# Sculpted arched mossy fallen log / curved tree root aligned along -Z downhill!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: int = 12
	var segs: int = 10
	var ring_verts: Array = []

	for ir in range(rings + 1):
		var t: float = float(ir) / float(rings) # 0 = +Z base root .. 1 = -Z raised launch tip
		var z: float = lerpf(3.8, -3.6, t)
		var y: float = 0.25 + pow(t, 1.15) * 1.95 + sin(t * PI) * 0.35
		var x_sway: float = sin(t * PI) * 0.32
		var c := Vector3(x_sway, y, z)
		var flare: float = exp(-t * 6.5) * 0.38
		var rad: float = lerpf(0.95, 0.46, t) + flare
		var pts: Array = []
		for ic in range(segs + 1):
			var u: float = float(ic) / float(segs)
			var ang: float = u * TAU
			# Slight organic bark fluting & wider flat-ish launch top!
			var flute: float = sin(ang * 5.0 + t * 4.0) * 0.05
			var rx: float = cos(ang) * (rad * 1.25 + flute)
			var ry: float = sin(ang) * (rad * 0.82 + flute)
			var p := c + Vector3(rx, ry, 0.0)
			# Put u=0.5 along top of log so mossy top strip in root_bark.png hugs the riding surface!
			var uv_u: float = fmod(u + 0.25, 1.0)
			pts.append([p, Vector2(uv_u, t * 2.5)])
		ring_verts.append(pts)

	for ir in range(rings):
		for ic in range(segs):
			var a = ring_verts[ir][ic]
			var b = ring_verts[ir][ic + 1]
			var c = ring_verts[ir + 1][ic + 1]
			var d = ring_verts[ir + 1][ic]
			st.set_uv(a[1]); st.add_vertex(a[0])
			st.set_uv(b[1]); st.add_vertex(b[0])
			st.set_uv(c[1]); st.add_vertex(c[0])
			st.set_uv(a[1]); st.add_vertex(a[0])
			st.set_uv(c[1]); st.add_vertex(c[0])
			st.set_uv(d[1]); st.add_vertex(d[0])

	st.generate_normals()
	return st.commit()


func _build_multipetal_flower_mesh() -> ArrayMesh:
	# Low-poly 3D multi-petal wildflower cluster (3 blooms per tuft, 5 angled petals + sunny yellow center!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var offsets := [
		[Vector3(0.0, 0.34, 0.0), 1.0],
		[Vector3(0.24, 0.26, 0.18), 0.78],
		[Vector3(-0.22, 0.24, -0.16), 0.74],
	]
	for od in offsets:
		var base_p: Vector3 = od[0]
		var sc: float = float(od[1])
		# Tiny green stem
		st.set_color(Color(0.22, 0.72, 0.24))
		st.add_vertex(Vector3(base_p.x - 0.025, 0.0, base_p.z))
		st.add_vertex(Vector3(base_p.x + 0.025, 0.0, base_p.z))
		st.add_vertex(base_p)
		# 5 crisp angled petals (white vertex color so MultiMesh instance color tints each bloom!)
		for p in range(5):
			var a0: float = float(p) / 5.0 * TAU
			var a1: float = a0 + 0.52
			var a2: float = a0 - 0.52
			var tip := base_p + Vector3(cos(a0) * 0.24 * sc, 0.06 * sc, sin(a0) * 0.24 * sc)
			var lft := base_p + Vector3(cos(a2) * 0.11 * sc, 0.03 * sc, sin(a2) * 0.11 * sc)
			var rgt := base_p + Vector3(cos(a1) * 0.11 * sc, 0.03 * sc, sin(a1) * 0.11 * sc)
			st.set_color(Color(1.0, 1.0, 1.0))
			st.add_vertex(base_p); st.add_vertex(lft); st.add_vertex(tip)
			st.add_vertex(base_p); st.add_vertex(tip); st.add_vertex(rgt)
		# Sunny golden pollen center
		for p in range(5):
			var a0: float = float(p) / 5.0 * TAU
			var a1: float = float(p + 1) / 5.0 * TAU
			st.set_color(Color(1.0, 0.86, 0.14))
			st.add_vertex(base_p + Vector3(0.0, 0.055 * sc, 0.0))
			st.add_vertex(base_p + Vector3(cos(a0) * 0.065 * sc, 0.03 * sc, sin(a0) * 0.065 * sc))
			st.add_vertex(base_p + Vector3(cos(a1) * 0.065 * sc, 0.03 * sc, sin(a1) * 0.065 * sc))
	st.generate_normals()
	return st.commit()


func _build_coastal_fern_mesh() -> ArrayMesh:
	# 5 arching tropical coastal fern fronds radiating from center!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(5):
		var ang: float = float(i) / 5.0 * TAU + 0.2
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var rgt := Vector3(-sin(ang), 0.0, cos(ang))
		var p0 := Vector3(0.0, 0.04, 0.0)
		var p1 := dir * 0.55 + Vector3(0.0, 0.42, 0.0)
		var p2 := dir * 1.15 + Vector3(0.0, 0.22, 0.0)
		st.add_vertex(p0 - rgt * 0.08); st.add_vertex(p0 + rgt * 0.08); st.add_vertex(p1 + rgt * 0.24)
		st.add_vertex(p0 - rgt * 0.08); st.add_vertex(p1 + rgt * 0.24); st.add_vertex(p1 - rgt * 0.24)
		st.add_vertex(p1 - rgt * 0.24); st.add_vertex(p1 + rgt * 0.24); st.add_vertex(p2)
	st.generate_normals()
	return st.commit()


func _build_sunflower_mesh() -> ArrayMesh:
	# Tall, cheerful sunlit 3D Frutiger Aero sunflower (green stem + 2 leaves + warm brown seed disk + golden 10-petal ring!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stem_h: float = 2.15
	# Crossed green stem + 2 broad leaves
	var stem_c := Color(0.20, 0.72, 0.24)
	for a_deg in [0.0, 90.0]:
		var a: float = deg_to_rad(a_deg)
		var r := Vector3(cos(a) * 0.07, 0.0, sin(a) * 0.07)
		st.set_color(stem_c)
		st.add_vertex(-r); st.add_vertex(r); st.add_vertex(Vector3(0.0, stem_h, 0.0) + r * 0.65)
		st.add_vertex(-r); st.add_vertex(Vector3(0.0, stem_h, 0.0) + r * 0.65); st.add_vertex(Vector3(0.0, stem_h, 0.0) - r * 0.65)
	for side in [-1.0, 1.0]:
		var ly: float = 0.85 + (0.28 if side > 0.0 else 0.0)
		st.set_color(Color(0.24, 0.78, 0.28))
		st.add_vertex(Vector3(0.0, ly, 0.0))
		st.add_vertex(Vector3(side * 0.56, ly + 0.16, 0.14))
		st.add_vertex(Vector3(side * 0.28, ly - 0.12, -0.10))

	# Flower head centered at (0, stem_h, 0.08) tilted slightly skyward toward +Z
	var hc := Vector3(0.0, stem_h, 0.08)
	var disk_c := Color(0.32, 0.18, 0.08)
	var petal_c := Color(1.0, 0.86, 0.12)
	var petal_hi := Color(1.0, 0.94, 0.34)
	var segs: int = 10
	for i in range(segs):
		var a0: float = float(i) / float(segs) * TAU
		var a1: float = float(i + 1) / float(segs) * TAU
		var am: float = (a0 + a1) * 0.5
		var d0 := hc + Vector3(cos(a0) * 0.30, sin(a0) * 0.30, 0.04)
		var d1 := hc + Vector3(cos(a1) * 0.30, sin(a1) * 0.30, 0.04)
		st.set_color(disk_c)
		st.add_vertex(hc + Vector3(0.0, 0.0, 0.08)); st.add_vertex(d0); st.add_vertex(d1)
		# Golden outer petal
		var tip := hc + Vector3(cos(am) * 0.68, sin(am) * 0.68, -0.02)
		st.set_color(petal_c); st.add_vertex(d0)
		st.set_color(petal_c); st.add_vertex(d1)
		st.set_color(petal_hi); st.add_vertex(tip)

	st.generate_normals()
	return st.commit()


func _append_sphere_to_st(st: SurfaceTool, center: Vector3, radii: Vector3, segs: int, rings: int, uv_c: Vector2) -> void:
	for ir in range(rings):
		var p0: float = float(ir) / float(rings) * PI
		var p1: float = float(ir + 1) / float(rings) * PI
		for ic in range(segs):
			var t0: float = float(ic) / float(segs) * TAU
			var t1: float = float(ic + 1) / float(segs) * TAU
			var n00 := Vector3(sin(p0) * cos(t0), cos(p0), sin(p0) * sin(t0))
			var n01 := Vector3(sin(p0) * cos(t1), cos(p0), sin(p0) * sin(t1))
			var n10 := Vector3(sin(p1) * cos(t0), cos(p1), sin(p1) * sin(t0))
			var n11 := Vector3(sin(p1) * cos(t1), cos(p1), sin(p1) * sin(t1))
			var v00 := center + n00 * radii
			var v01 := center + n01 * radii
			var v10 := center + n10 * radii
			var v11 := center + n11 * radii
			st.set_normal(n00); st.set_uv(uv_c); st.add_vertex(v00)
			st.set_normal(n01); st.set_uv(uv_c); st.add_vertex(v01)
			st.set_normal(n11); st.set_uv(uv_c); st.add_vertex(v11)
			st.set_normal(n00); st.set_uv(uv_c); st.add_vertex(v00)
			st.set_normal(n11); st.set_uv(uv_c); st.add_vertex(v11)
			st.set_normal(n10); st.set_uv(uv_c); st.add_vertex(v10)

# ==============================================================================
# v0.11.0: Curved Aqua-Glass Ramps, Bouncy Frutiger Aero Domes & Giant 2000s Set-Pieces
# ==============================================================================

func _build_curved_glass_ramp_mesh() -> ArrayMesh:
	# Smooth, high-segment curved Frutiger Aero aqua-glass ramp with beveled side rails & glass arch underside
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_w: float = 4.6
	var half_len: float = 8.0
	var rise_h: float = 4.2
	var thick: float = 0.42
	var segs_z: int = 20
	var segs_x: int = 8

	# Top & bottom curved glass deck
	for iz in range(segs_z):
		var t0: float = float(iz) / float(segs_z)
		var t1: float = float(iz + 1) / float(segs_z)
		var z0: float = lerpf(half_len, -half_len, t0)
		var z1: float = lerpf(half_len, -half_len, t1)
		var y0: float = rise_h * (t0 * t0 * 0.72 + t0 * 0.28)
		var y1: float = rise_h * (t1 * t1 * 0.72 + t1 * 0.28)
		for ix in range(segs_x):
			var u0: float = float(ix) / float(segs_x)
			var u1: float = float(ix + 1) / float(segs_x)
			var x0: float = lerpf(-half_w, half_w, u0)
			var x1: float = lerpf(-half_w, half_w, u1)
			# Subtle concave side-rail lip along edges for sleek architectural glass profile
			var lip0: float = 0.32 * pow(absf(u0 * 2.0 - 1.0), 4.0)
			var lip1: float = 0.32 * pow(absf(u1 * 2.0 - 1.0), 4.0)
			var p00 := Vector3(x0, y0 + lip0, z0)
			var p10 := Vector3(x1, y0 + lip1, z0)
			var p01 := Vector3(x0, y1 + lip0, z1)
			var p11 := Vector3(x1, y1 + lip1, z1)
			# Top surface
			st.set_uv(Vector2(u0, t0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, t0)); st.add_vertex(p10)
			st.set_uv(Vector2(u1, t1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, t0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, t1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, t1)); st.add_vertex(p01)
			# Underside deck thickness
			var b00 := Vector3(x0, y0 - thick, z0)
			var b10 := Vector3(x1, y0 - thick, z0)
			var b01 := Vector3(x0, y1 - thick, z1)
			var b11 := Vector3(x1, y1 - thick, z1)
			st.set_uv(Vector2(u0, t0)); st.add_vertex(b00)
			st.set_uv(Vector2(u1, t1)); st.add_vertex(b11)
			st.set_uv(Vector2(u1, t0)); st.add_vertex(b10)
			st.set_uv(Vector2(u0, t0)); st.add_vertex(b00)
			st.set_uv(Vector2(u0, t1)); st.add_vertex(b01)
			st.set_uv(Vector2(u1, t1)); st.add_vertex(b11)

	# Smooth glass side skirts
	for side_s in [-1.0, 1.0]:
		var sx: float = side_s * half_w
		var su: float = 0.0 if side_s < 0.0 else 1.0
		for iz in range(segs_z):
			var t0: float = float(iz) / float(segs_z)
			var t1: float = float(iz + 1) / float(segs_z)
			var z0: float = lerpf(half_len, -half_len, t0)
			var z1: float = lerpf(half_len, -half_len, t1)
			var y0: float = rise_h * (t0 * t0 * 0.72 + t0 * 0.28)
			var y1: float = rise_h * (t1 * t1 * 0.72 + t1 * 0.28)
			var t_0 := Vector3(sx, y0 + 0.32, z0)
			var t_1 := Vector3(sx, y1 + 0.32, z1)
			var b_0 := Vector3(sx, y0 - thick, z0)
			var b_1 := Vector3(sx, y1 - thick, z1)
			st.set_uv(Vector2(su, t0)); st.add_vertex(t_0)
			st.set_uv(Vector2(su, t1)); st.add_vertex(t_1)
			st.set_uv(Vector2(su, t1)); st.add_vertex(b_1)
			st.set_uv(Vector2(su, t0)); st.add_vertex(t_0)
			st.set_uv(Vector2(su, t1)); st.add_vertex(b_1)
			st.set_uv(Vector2(su, t0)); st.add_vertex(b_0)

	st.generate_normals()
	return st.commit()

func _build_aero_bounce_dome_mesh() -> ArrayMesh:
	# Smooth, high-segment Frutiger Aero iridescent glass bounce dome hemisphere
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rad: float = 4.65
	var h: float = 2.65
	var segs: int = 32
	var rings: int = 14
	for ir in range(rings):
		var v0: float = float(ir) / float(rings)
		var v1: float = float(ir + 1) / float(rings)
		var phi0: float = v0 * (PI * 0.5)
		var phi1: float = v1 * (PI * 0.5)
		var r0: float = cos(phi0) * rad
		var y0: float = sin(phi0) * h
		var r1: float = cos(phi1) * rad
		var y1: float = sin(phi1) * h
		for iseg in range(segs):
			var u0: float = float(iseg) / float(segs)
			var u1: float = float(iseg + 1) / float(segs)
			var a0: float = u0 * TAU
			var a1: float = u1 * TAU
			var p00 := Vector3(cos(a0) * r0, y0, sin(a0) * r0)
			var p10 := Vector3(cos(a1) * r0, y0, sin(a1) * r0)
			var p01 := Vector3(cos(a0) * r1, y1, sin(a0) * r1)
			var p11 := Vector3(cos(a1) * r1, y1, sin(a1) * r1)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
	st.generate_normals()
	return st.commit()

func _spawn_glass_ramp_at(parent: Node3D, gx: float, gz: float, elev: float, b_rideables: Array[Dictionary]) -> void:
	var gy: float = height_at(gx, gz)
	var rmi := MeshInstance3D.new()
	rmi.mesh = _glass_ramp_mesh
	rmi.material_override = _glass_ramp_mat
	rmi.position = Vector3(gx, gy + elev, gz)
	rmi.scale = Vector3(1.22, 1.18, 1.25)
	rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rmi.visibility_range_end = 480.0
	parent.add_child(rmi)
	b_rideables.append({
		"x": gx, "z": gz,
		"base_y": gy + elev,
		"rise_h": 5.0,
		"top_y": gy + elev + 5.0,
		"half_w": 5.8,
		"half_len": 10.0,
		"radius": 10.5,
		"launch_vy": 26.5,
		"launch_boost": 14.0,
		"kind": "glass_ramp",
		"is_ramp": true,
	})

func _spawn_aero_dome_at(parent: Node3D, dx: float, dz: float, scale_mult: float, b_rideables: Array[Dictionary]) -> void:
	var dy: float = height_at(dx, dz)
	var dome_root := Node3D.new()
	dome_root.position = Vector3(dx, dy - 0.15, dz)
	dome_root.scale = Vector3.ONE * scale_mult
	parent.add_child(dome_root)

	var dmi := MeshInstance3D.new()
	dmi.mesh = _bounce_dome_mesh
	dmi.material_override = _bounce_dome_mat
	dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dmi.visibility_range_end = 480.0
	dome_root.add_child(dmi)

	var rim_mi := MeshInstance3D.new()
	rim_mi.mesh = _bounce_rim_mesh
	rim_mi.material_override = _bounce_rim_mat
	rim_mi.position = Vector3(0.0, 0.25, 0.0)
	rim_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rim_mi.visibility_range_end = 480.0
	dome_root.add_child(rim_mi)

	b_rideables.append({
		"x": dx, "z": dz,
		"top_y": dy + 2.65 * scale_mult,
		"radius": 5.4 * scale_mult,
		"launch_vy": 28.0,
		"launch_boost": 13.0,
		"kind": "aero_dome",
		"is_dome": true,
		"node": dome_root,
	})

func _spawn_giant_arching_palm_at(parent: Node3D, px: float, pz: float, lean_yaw: float, sc: float, b_rideables: Array[Dictionary], rng: RandomNumberGenerator) -> void:
	if _glb_palm_meshes.is_empty():
		return
	var py: float = height_at(px, pz)
	var pmi := MeshInstance3D.new()
	pmi.mesh = _glb_palm_meshes[rng.randi() % _glb_palm_meshes.size()]
	pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pmi.visibility_range_end = 520.0
	# Lean gracefully forward (-Z) into a sweeping 26-34m rideable Haste sky-arch!
	pmi.position = Vector3(px, py - 0.8, pz + 10.0)
	pmi.rotation = Vector3(deg_to_rad(-48.0), lean_yaw, deg_to_rad(rng.randf_range(-6.0, 6.0)))
	pmi.scale = Vector3.ONE * sc
	parent.add_child(pmi)
	b_rideables.append({
		"x": px, "z": pz,
		"base_y": py + 0.4,
		"rise_h": 9.2,
		"top_y": py + 9.6,
		"half_w": 5.2,
		"half_len": 13.0,
		"radius": 13.5,
		"launch_vy": 26.8,
		"launch_boost": 13.5,
		"kind": "giant_palm",
		"is_ramp": true,
	})

func _spawn_colossal_setpiece_at(parent: Node3D, sp_key: String, sx: float, sz: float, b_rideables: Array[Dictionary], rng: RandomNumberGenerator) -> void:
	if not _setpiece_meshes.has(sp_key):
		return
	var sy: float = height_at(sx, sz)
	var smi := MeshInstance3D.new()
	smi.mesh = _setpiece_meshes[sp_key] as Mesh
	smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smi.visibility_range_end = 540.0
	parent.add_child(smi)

	match sp_key:
		"surfboard":
			# Colossal ~36m glossy surfboard sky-ramp!
			smi.position = Vector3(sx, sy + 2.4, sz)
			smi.rotation = Vector3(deg_to_rad(19.0), deg_to_rad(90.0), deg_to_rad(3.0))
			smi.scale = Vector3.ONE * 0.105
			b_rideables.append({
				"x": sx, "z": sz,
				"base_y": sy + 0.6,
				"rise_h": 9.4,
				"top_y": sy + 10.0,
				"half_w": 5.8,
				"half_len": 16.5,
				"radius": 17.0,
				"launch_vy": 28.5,
				"launch_boost": 15.0,
				"kind": "setpiece_surfboard",
				"is_ramp": true,
			})
		"beachball":
			# Colossal ~15m glossy inflatable beach ball (punts flying into the sky on ANY hit!)
			smi.position = Vector3(sx, sy + 6.4, sz)
			smi.rotation = Vector3(deg_to_rad(14.0), rng.randf_range(0.0, TAU), deg_to_rad(-10.0))
			smi.scale = Vector3.ONE * 30.0
			b_rideables.append({
				"x": sx, "z": sz,
				"top_y": sy + 14.0,
				"radius": 7.6,
				"launch_vy": 18.0,
				"launch_boost": 6.0,
				"kind": "setpiece_beachball",
				"is_beachball": true,
				"punted": false,
				"node": smi,
			})
		"duck":
			# Colossal ~26m glossy yellow rubber ducky (HONEST SOLID collision on front/sides, rideable top!)
			smi.position = Vector3(sx, sy - 4.6, sz)
			smi.rotation = Vector3(deg_to_rad(-10.0), rng.randf_range(-0.35, 0.35) + PI * 0.35, deg_to_rad(10.0))
			smi.scale = Vector3.ONE * 5.0
			b_rideables.append({
				"x": sx, "z": sz,
				"top_y": sy + 14.5,
				"radius": 9.8,
				"launch_vy": 24.0,
				"launch_boost": 9.0,
				"kind": "setpiece_duck",
				"is_bouncy": false,
				"node": smi,
			})
		"crt":
			# Colossal ~20m early-2000s CRT Monolith half-buried in grass/sand!
			smi.position = Vector3(sx, sy + 3.2, sz)
			smi.rotation = Vector3(deg_to_rad(-20.0), rng.randf_range(-0.35, 0.35), deg_to_rad(12.0))
			smi.scale = Vector3.ONE * 26.5
			b_rideables.append({
				"x": sx, "z": sz,
				"top_y": sy + 11.6,
				"radius": 9.6,
				"launch_vy": 25.0,
				"launch_boost": 12.0,
				"kind": "setpiece_crt",
				"is_bouncy": false,
				"node": smi,
			})
		"boombox":
			# Colossal ~22m retro boombox landmark!
			smi.position = Vector3(sx, sy - 3.2, sz)
			smi.rotation = Vector3(deg_to_rad(-14.0), rng.randf_range(-0.3, 0.3), deg_to_rad(-8.0))
			smi.scale = Vector3.ONE * 11.0
			b_rideables.append({
				"x": sx, "z": sz,
				"top_y": sy + 11.4,
				"radius": 10.2,
				"launch_vy": 25.5,
				"launch_boost": 12.2,
				"kind": "setpiece_boombox",
				"is_bouncy": false,
				"node": smi,
			})

func _spawn_rare_dash_pickup(parent: Node3D, bx: float, by: float, bz: float, b_dash_pickups: Array[Dictionary]) -> void:
	var holder := Node3D.new()
	holder.position = Vector3(bx, by, bz)
	parent.add_child(holder)

	var orb := MeshInstance3D.new()
	orb.mesh = _dash_item_mesh
	orb.material_override = _dash_item_mat
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	orb.visibility_range_end = 360.0
	holder.add_child(orb)

	# Glowing halo ring around the rare Hydro-Dash pickup so it reads unmistakably from 120m away!
	var halo := MeshInstance3D.new()
	var htorus := TorusMesh.new()
	htorus.inner_radius = 1.25
	htorus.outer_radius = 1.48
	htorus.rings = 20
	htorus.ring_segments = 10
	halo.mesh = htorus
	halo.material_override = _bounce_rim_mat
	halo.rotation_degrees = Vector3(65.0, 0.0, 22.0)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.visibility_range_end = 360.0
	holder.add_child(halo)

	b_dash_pickups.append({"node": holder, "base_y": by, "collected": false})

func _spawn_flow_sequence(parent: Node3D, band_idx: int, d_start: float, d_end: float, is_desert_band: bool, b_rideables: Array[Dictionary], b_dash_pickups: Array[Dictionary], occupied: Array[Dictionary], adj_occupied: Array[Dictionary], clear_zones: Array[Vector2], rng: RandomNumberGenerator) -> void:
	# Clean Hand-Authored Flow Sequence Director: 1 intentional monumental sequence per 240m band with generous breathing room!
	var seq_type: int = band_idx % 4
	var lane_shift: float = rng.randf_range(-8.0, 8.0)

	if seq_type == 0:
		# SEQUENCE 1: Curved Aqua-Glass Ramp -> Aligned Bouncy Aero Dome Sky-Chain (~84m arc!)
		var d1: float = maxf(64.0, d_start + 54.0)
		var d2: float = d1 + 84.0
		if d2 < d_end - 22.0:
			var x1: float = center_x(d1) + lane_shift
			var x2: float = center_x(d2) + lane_shift * 0.85
			# Occasional blue aqua-glass ramp highlight (rare, ~75% fewer!)
			if (band_idx % 8 == 0) and not is_near_water(x1, -d1, 14.0) and _try_reserve_spot(occupied, adj_occupied, x1, -d1, 7.0, 14.0, "glass_ramp"):
				_spawn_glass_ramp_at(parent, x1, -d1, 0.6, b_rideables)
			if not is_near_water(x2, -d2, 14.0) and _try_reserve_spot(occupied, adj_occupied, x2, -d2, 6.5, 14.0, "aero_dome"):
				_spawn_aero_dome_at(parent, x2, -d2, 1.35, b_rideables)
			clear_zones.append(Vector2(d1 - 36.0, d2 + 42.0))
			# Rare Hydro-Dash collectible floating cleanly at the apex between ramp & dome!
			var dm: float = (d1 + d2) * 0.5
			var xm: float = lerpf(x1, x2, 0.5)
			_spawn_rare_dash_pickup(parent, xm, height_at(xm, -dm) + 9.5, -dm, b_dash_pickups)
			# Monumental Haste-scale framing landmark & giant arching palm on the flanking ridge so vista reads immediately!
			var d_lm: float = d2 + 48.0
			if d_lm < d_end - 12.0:
				var x_lm: float = center_x(d_lm) + 20.0
				if not is_near_water(x_lm, -d_lm, 16.0) and _try_reserve_spot(occupied, adj_occupied, x_lm, -d_lm, 10.0, 16.0, "setpiece"):
					_spawn_colossal_setpiece_at(parent, "duck" if not is_desert_band else "boombox", x_lm, -d_lm, b_rideables, rng)
				if not is_desert_band and not _glb_palm_meshes.is_empty():
					var x_pl: float = center_x(d2 + 24.0) - 18.0
					if not is_near_water(x_pl, -(d2 + 24.0), 14.0) and _try_reserve_spot(occupied, adj_occupied, x_pl, -(d2 + 24.0), 6.5, 14.0, "giant_palm"):
						_spawn_giant_arching_palm_at(parent, x_pl, -(d2 + 24.0), deg_to_rad(-10.0), 8.2, b_rideables, rng)
	elif seq_type == 1:
		# SEQUENCE 2: Colossal 36m Surfboard Sky-Vault!
		var d1: float = maxf(76.0, d_start + 82.0)
		var x1: float = center_x(d1) + lane_shift * 0.6
		if not is_near_water(x1, -d1, 16.0) and _try_reserve_spot(occupied, adj_occupied, x1, -d1, 10.5, 16.0, "surfboard"):
			_spawn_colossal_setpiece_at(parent, "surfboard", x1, -d1, b_rideables, rng)
		clear_zones.append(Vector2(d1 - 40.0, d1 + 96.0))
		# Optional scenic colossal landmark framing the outer vista (~26m off-center)
		var d_bg: float = d_start + 178.0
		var side_bg: float = 1.0 if (band_idx % 2 == 0) else -1.0
		var x_bg: float = center_x(d_bg) + side_bg * 24.0
		if not is_near_water(x_bg, -d_bg, 18.0) and _try_reserve_spot(occupied, adj_occupied, x_bg, -d_bg, 9.5, 16.0, "setpiece"):
			_spawn_colossal_setpiece_at(parent, "beachball" if not is_desert_band else "crt", x_bg, -d_bg, b_rideables, rng)
	elif seq_type == 2:
		# SEQUENCE 3: Giant Arching Rideable Palm Glide Line (2-3 sweeping 28m palms -> Bounce Dome!)
		var d1: float = maxf(68.0, d_start + 52.0)
		var d2: float = d1 + 68.0
		var d3: float = d2 + 72.0
		var x1: float = center_x(d1) - 6.0
		var x2: float = center_x(d2) + 5.0
		var x3: float = center_x(d3) + 2.0
		if not is_desert_band and not _glb_palm_meshes.is_empty():
			if not is_near_water(x1, -d1, 14.0):
				_spawn_giant_arching_palm_at(parent, x1, -d1, deg_to_rad(8.0), 7.8, b_rideables, rng)
			if not is_near_water(x2, -d2, 14.0):
				_spawn_giant_arching_palm_at(parent, x2, -d2, deg_to_rad(-6.0), 8.6, b_rideables, rng)
		else:
			# In Golden Desert, use colossal tilted surfboard!
			_spawn_colossal_setpiece_at(parent, "surfboard", x2, -d2, b_rideables, rng)
		if d3 < d_end - 18.0 and not is_near_water(x3, -d3, 14.0):
			_spawn_aero_dome_at(parent, x3, -d3, 1.35, b_rideables)
		clear_zones.append(Vector2(d1 - 36.0, d3 + 40.0))
		# Rare Hydro-Dash collectible every 2nd cycle
		if (band_idx % 8) == 2:
			var xm: float = lerpf(x1, x2, 0.5)
			var dm: float = (d1 + d2) * 0.5
			_spawn_rare_dash_pickup(parent, xm, height_at(xm, -dm) + 8.5, -dm, b_dash_pickups)
	else:
		# SEQUENCE 4: Approach Glass Ramp -> Colossal Half-Buried 2000s Landmark Pass (~82m arc!)
		var d1: float = maxf(68.0, d_start + 54.0)
		var d2: float = d1 + 82.0
		var x1: float = center_x(d1) + lane_shift * 0.7
		var x2: float = center_x(d2) + lane_shift * 0.7
		# Natural hill crest launch into the colossal landmark (no extra blue ramp spam!)
		var sp_pool: Array[String] = ["beachball", "duck", "boombox", "crt"]
		var sp_key: String = sp_pool[(band_idx / 4) % sp_pool.size()]
		if not is_near_water(x2, -d2, 16.0) and _try_reserve_spot(occupied, adj_occupied, x2, -d2, 10.0, 16.0, "setpiece"):
			_spawn_colossal_setpiece_at(parent, sp_key, x2, -d2, b_rideables, rng)
		clear_zones.append(Vector2(d1 - 36.0, d2 + 44.0))

func _spawn_desert_cacti_band(parent: Node3D, d_start: float, d_end: float, b_trunks: Array[Dictionary], occupied: Array[Dictionary], adj_occupied: Array[Dictionary], clear_zones: Array[Vector2], rng: RandomNumberGenerator) -> void:
	if _glb_cactus_meshes.is_empty():
		return
	var cd: float = maxf(54.0, d_start + 16.0)
	while cd < d_end - 14.0:
		var in_corr: bool = false
		for cz in clear_zones:
			if cd >= cz.x and cd <= cz.y:
				in_corr = true
				break
		var cx: float = center_x(cd)
		for side in [-1.0, 1.0]:
			var off: float = side * (rng.randf_range(24.0, 44.0) if in_corr else rng.randf_range(10.0, 38.0))
			var px: float = cx + off
			var pz: float = -cd + rng.randf_range(-8.0, 8.0)
			if normal_at(px, pz).y < 0.72:
				continue
			if not _try_reserve_spot(occupied, adj_occupied, px, pz, 4.5, 12.0, "cactus"):
				continue
			var py: float = height_at(px, pz)
			var ci: int = rng.randi() % _glb_cactus_meshes.size()
			var cmi := MeshInstance3D.new()
			cmi.mesh = _glb_cactus_meshes[ci]
			cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cmi.visibility_range_end = 400.0
			# cactus.glb size ~1.6m -> scale 4.8..6.4; cactus_b.glb size ~20.4m -> scale 0.45..0.62
			var sc: float = rng.randf_range(4.8, 6.4) if ci == 0 else rng.randf_range(0.46, 0.64)
			var y_off: float = 3.2 if ci == 0 else -0.25
			cmi.position = Vector3(px, py + y_off, pz)
			cmi.rotation = Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)
			cmi.scale = Vector3.ONE * sc
			parent.add_child(cmi)
			# Honest solid collision so hitting a desert cactus pops the bubble!
			b_trunks.append({
				"x": px, "z": pz,
				"base_y": py - 0.5,
				"top_y": py + (sc * 1.45 if ci == 0 else sc * 18.0),
				"radius": 2.35,
				"kind": "cactus",
			})
		cd += rng.randf_range(28.0, 42.0)

func _spawn_alpine_crystals_band(parent: Node3D, d_start: float, d_end: float, b_trunks: Array[Dictionary], occupied: Array[Dictionary], adj_occupied: Array[Dictionary], clear_zones: Array[Vector2], rng: RandomNumberGenerator) -> void:
	if _glb_ice_crystal_mesh == null:
		return
	var cd: float = maxf(54.0, d_start + 18.0)
	while cd < d_end - 16.0:
		var cx: float = center_x(cd)
		var side: float = -1.0 if rng.randf() < 0.5 else 1.0
		var px: float = cx + side * rng.randf_range(16.0, 38.0)
		var pz: float = -cd + rng.randf_range(-8.0, 8.0)
		if not is_near_water(px, pz, 10.0) and normal_at(px, pz).y >= 0.72 and _try_reserve_spot(occupied, adj_occupied, px, pz, 5.0, 12.0, "ice_crystal"):
			var py: float = height_at(px, pz)
			var sc: float = rng.randf_range(95.0, 145.0)
			var cmi := MeshInstance3D.new()
			cmi.mesh = _glb_ice_crystal_mesh
			cmi.position = Vector3(px, py - 0.3, pz)
			cmi.rotation = Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(0.0, TAU), rng.randf_range(-0.12, 0.12))
			cmi.scale = Vector3.ONE * sc
			cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cmi.visibility_range_end = 420.0
			parent.add_child(cmi)
			b_trunks.append({
				"x": px, "z": pz,
				"base_y": py - 0.5,
				"top_y": py + sc * 0.082,
				"radius": 2.9,
				"kind": "ice_crystal",
			})
		cd += rng.randf_range(34.0, 52.0)

func _spawn_beach_umbrellas_band(parent: Node3D, d_start: float, d_end: float, lagoons: Array[Dictionary], occupied: Array[Dictionary], adj_occupied: Array[Dictionary], rng: RandomNumberGenerator) -> void:
	if _glb_umbrella_scene == null:
		return
	for r in lagoons:
		var z0: float = float(r["z0"])
		var rcx: float = float(r["cx"])
		var hw: float = float(r.get("base_hw", 13.5))
		for side in [-1.0, 1.0]:
			var ux: float = rcx + side * rng.randf_range(16.0, 32.0)
			var uz: float = z0 + hw + rng.randf_range(4.0, 8.5)
			var uy: float = height_at(ux, uz)
			if not is_in_water(ux, uy, uz) and _try_reserve_spot(occupied, adj_occupied, ux, uz, 4.5, 10.0, "umbrella"):
				var inst := _glb_umbrella_scene.instantiate()
				inst.position = Vector3(ux, uy + 1.8, uz)
				inst.rotation = Vector3(deg_to_rad(rng.randf_range(-8.0, 8.0)), rng.randf_range(0.0, TAU), deg_to_rad(rng.randf_range(-8.0, 8.0)))
				inst.scale = Vector3.ONE * 6.5
				parent.add_child(inst)

# ==============================================================================
# v0.11.3: COLOSSAL HASTE-STYLE SKY-HIGH LONG TRAVERSAL RAILS (175-225m long, 18-38m high!)
# ==============================================================================

func _ensure_sky_rail_materials() -> void:
	if _rail_bark_mat == null:
		_rail_bark_mat = StandardMaterial3D.new()
		_rail_bark_mat.albedo_color = Color(0.54, 0.34, 0.20)
		_rail_bark_mat.roughness = 0.20
		_rail_bark_mat.metallic_specular = 0.85
		_rail_bark_mat.clearcoat_enabled = true
		_rail_bark_mat.clearcoat = 0.95
		_rail_bark_mat.clearcoat_roughness = 0.08
		_rail_bark_mat.rim_enabled = true
		_rail_bark_mat.rim = 0.38
		_rail_bark_mat.normal_enabled = true
		_rail_bark_mat.normal_texture = _get_wet_droplet_normal_tex()
		_rail_bark_mat.normal_scale = 0.35
		_rail_bark_mat.uv1_scale = Vector3(2.0, 18.0, 1.0)
	if _rail_ice_mat == null:
		_rail_ice_mat = StandardMaterial3D.new()
		_rail_ice_mat.albedo_color = Color(0.42, 0.92, 1.0, 0.86)
		_rail_ice_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_rail_ice_mat.roughness = 0.08
		_rail_ice_mat.metallic_specular = 0.96
		_rail_ice_mat.clearcoat_enabled = true
		_rail_ice_mat.clearcoat = 1.0
		_rail_ice_mat.clearcoat_roughness = 0.05
		_rail_ice_mat.emission_enabled = true
		_rail_ice_mat.emission = Color(0.24, 0.86, 1.0)
		_rail_ice_mat.emission_energy_multiplier = 0.55
	if _rail_spine_mat == null:
		_rail_spine_mat = StandardMaterial3D.new()
		_rail_spine_mat.albedo_color = Color(0.84, 1.0, 1.0)
		_rail_spine_mat.emission_enabled = true
		_rail_spine_mat.emission = Color(0.32, 0.98, 1.0)
		_rail_spine_mat.emission_energy_multiplier = 1.25
		_rail_spine_mat.roughness = 0.08

func _ensure_v12_biome_materials() -> void:
	if _rail_coral_mat == null:
		_rail_coral_mat = StandardMaterial3D.new()
		_rail_coral_mat.albedo_color = Color(0.98, 0.56, 0.72)
		_rail_coral_mat.emission_enabled = true
		_rail_coral_mat.emission = Color(0.32, 0.94, 0.96)
		_rail_coral_mat.emission_energy_multiplier = 0.28
		_apply_wet_gloss_material(_rail_coral_mat, true)
	if _rail_sakura_mat == null:
		_rail_sakura_mat = StandardMaterial3D.new()
		_rail_sakura_mat.albedo_color = Color(0.42, 0.24, 0.26)
		_apply_wet_gloss_material(_rail_sakura_mat, true)
	if _rail_metro_mat == null:
		_rail_metro_mat = StandardMaterial3D.new()
		_rail_metro_mat.albedo_color = Color(0.28, 0.90, 1.0, 0.84)
		_rail_metro_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_rail_metro_mat.emission_enabled = true
		_rail_metro_mat.emission = Color(0.22, 0.86, 1.0)
		_rail_metro_mat.emission_energy_multiplier = 0.42
		_apply_wet_gloss_material(_rail_metro_mat, false)
	if _chrome_sphere_mat == null:
		_chrome_sphere_mat = StandardMaterial3D.new()
		_chrome_sphere_mat.albedo_color = Color(0.84, 0.96, 1.0)
		_chrome_sphere_mat.metallic = 0.88
		_chrome_sphere_mat.roughness = 0.06
		_chrome_sphere_mat.clearcoat_enabled = true
		_chrome_sphere_mat.clearcoat = 1.0
		_chrome_sphere_mat.rim_enabled = true
		_chrome_sphere_mat.rim = 0.60
		_chrome_sphere_mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
		_chrome_sphere_mat.distance_fade_min_distance = 620.0
		_chrome_sphere_mat.distance_fade_max_distance = 420.0
	if _chrome_sphere_mesh == null:
		_chrome_sphere_mesh = SphereMesh.new()
		_chrome_sphere_mesh.radius = 2.6
		_chrome_sphere_mesh.height = 5.2
		_chrome_sphere_mesh.radial_segments = 18
		_chrome_sphere_mesh.rings = 12

func _glossify_scene_recursive(node: Node, vis_end: float = 620.0) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = vis_end
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var mat: Material = mi.get_active_material(s)
				if mat is BaseMaterial3D:
					var bm := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
					_apply_wet_gloss_material(bm, true)
					mi.set_surface_override_material(s, bm)
	for ch in node.get_children():
		_glossify_scene_recursive(ch, vis_end)

func _spawn_coral_lagoon_band(parent: Node3D, d_start: float, d_end: float, b_trunks: Array[Dictionary], occupied: Array[Dictionary], adj_occupied: Array[Dictionary], clear_zones: Array[Vector2], rng: RandomNumberGenerator) -> void:
	var cd: float = maxf(54.0, d_start + 16.0)
	while cd < d_end - 14.0:
		var in_corr: bool = false
		for cz in clear_zones:
			if cd >= cz.x and cd <= cz.y:
				in_corr = true
				break
		var cx: float = center_x(cd)
		for side in [-1.0, 1.0]:
			var off: float = side * (rng.randf_range(24.0, 44.0) if in_corr else rng.randf_range(12.0, 40.0))
			var px: float = cx + off
			var pz: float = -cd + rng.randf_range(-8.0, 8.0)
			if normal_at(px, pz).y < 0.72:
				continue
			if not _try_reserve_spot(occupied, adj_occupied, px, pz, 5.8, 13.0, "coral_prop"):
				continue
			var py: float = height_at(px, pz)
			var pick: int = rng.randi() % 3
			if pick == 0 and not _glb_coral_meshes.is_empty():
				var cmi := MeshInstance3D.new()
				cmi.mesh = _glb_coral_meshes[rng.randi() % _glb_coral_meshes.size()]
				# Dramatically varied individual coral sizes: small accent clusters (2.2x) up to colossal Frutiger Aero hero corals (12.5x)!
				var size_roll: float = rng.randf()
				var sc: float = rng.randf_range(2.2, 3.6) if size_roll < 0.35 else (rng.randf_range(4.8, 7.6) if size_roll < 0.72 else rng.randf_range(9.0, 12.8))
				_last_coral_scales.append(sc)
				cmi.position = Vector3(px, py - 0.18, pz)
				cmi.rotation = Vector3(rng.randf_range(-0.14, 0.14), rng.randf_range(0.0, TAU), rng.randf_range(-0.14, 0.14))
				cmi.scale = Vector3.ONE * sc
				cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				cmi.visibility_range_end = 620.0
				parent.add_child(cmi)
				b_trunks.append({"x": px, "z": pz, "base_y": py - 0.5, "top_y": py + sc * 0.65, "radius": clampf(sc * 0.32, 1.4, 4.2), "kind": "coral"})
			elif pick == 1 and _glb_seashell_mesh != null:
				var sc: float = rng.randf_range(1.25, 1.95)
				var smi := MeshInstance3D.new()
				smi.mesh = _glb_seashell_mesh
				smi.position = Vector3(px, py + 2.53 * sc - 0.25, pz)
				smi.rotation = Vector3(rng.randf_range(-0.1, 0.1), rng.randf_range(0.0, TAU), 0.0)
				smi.scale = Vector3.ONE * sc
				smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				smi.visibility_range_end = 620.0
				parent.add_child(smi)
				b_trunks.append({"x": px, "z": pz, "base_y": py - 0.5, "top_y": py + 4.2 * sc, "radius": 2.9 * sc * 0.7, "kind": "seashell"})
			elif _glb_nautilus_mesh != null:
				var sc: float = rng.randf_range(3.2, 4.8)
				var nmi := MeshInstance3D.new()
				nmi.mesh = _glb_nautilus_mesh
				nmi.position = Vector3(px, py + 0.82 * sc - 0.18, pz)
				nmi.rotation = Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)
				nmi.scale = Vector3.ONE * sc
				nmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				nmi.visibility_range_end = 620.0
				parent.add_child(nmi)
				b_trunks.append({"x": px, "z": pz, "base_y": py - 0.5, "top_y": py + 1.45 * sc, "radius": 2.4, "kind": "nautilus"})
		cd += rng.randf_range(30.0, 44.0)

func _spawn_sakura_springs_band(parent: Node3D, d_start: float, d_end: float, b_trunks: Array[Dictionary], occupied: Array[Dictionary], adj_occupied: Array[Dictionary], clear_zones: Array[Vector2], rng: RandomNumberGenerator) -> void:
	var cd: float = maxf(54.0, d_start + 16.0)
	var gate_spawned: bool = false
	while cd < d_end - 14.0:
		var in_corr: bool = false
		for cz in clear_zones:
			if cd >= cz.x and cd <= cz.y:
				in_corr = true
				break
		var cx: float = center_x(cd)
		if not gate_spawned and not in_corr and _glb_torii_mesh != null and cd > d_start + 95.0:
			var tx: float = cx + rng.randf_range(-10.0, 10.0)
			var tz: float = -cd
			if not is_near_water(tx, tz, 12.0) and _try_reserve_spot(occupied, adj_occupied, tx, tz, 8.0, 14.0, "torii"):
				var ty: float = height_at(tx, tz)
				var sc_t: float = rng.randf_range(2.6, 3.2)
				var tmi := MeshInstance3D.new()
				tmi.mesh = _glb_torii_mesh
				tmi.position = Vector3(tx, ty - 0.3, tz)
				tmi.scale = Vector3.ONE * sc_t
				tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				tmi.visibility_range_end = 640.0
				parent.add_child(tmi)
				gate_spawned = true
		for side in [-1.0, 1.0]:
			var off: float = side * (rng.randf_range(26.0, 46.0) if in_corr else rng.randf_range(16.0, 44.0))
			var px: float = cx + off
			var pz: float = -cd + rng.randf_range(-8.0, 8.0)
			if is_near_water(px, pz, 9.0) or normal_at(px, pz).y < 0.72:
				continue
			if not _try_reserve_spot(occupied, adj_occupied, px, pz, 6.0, 13.0, "sakura_prop"):
				continue
			var py: float = height_at(px, pz)
			if rng.randf() < 0.68 and _glb_sakura_mesh != null:
				var sc: float = rng.randf_range(1.15, 1.75)
				var smi := MeshInstance3D.new()
				smi.mesh = _glb_sakura_mesh
				smi.position = Vector3(px, py - 0.35, pz)
				smi.rotation = Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)
				smi.scale = Vector3.ONE * sc
				smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				smi.visibility_range_end = 640.0
				parent.add_child(smi)
				b_trunks.append({"x": px, "z": pz, "base_y": py - 0.5, "top_y": py + 11.0 * sc, "radius": 2.2 * sc, "kind": "sakura"})
			elif _glb_stone_lamp_mesh != null:
				var sc: float = rng.randf_range(1.9, 2.6)
				var lmi := MeshInstance3D.new()
				lmi.mesh = _glb_stone_lamp_mesh
				lmi.position = Vector3(px, py + 2.19 * sc - 0.20, pz)
				lmi.rotation = Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)
				lmi.scale = Vector3.ONE * sc
				lmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				lmi.visibility_range_end = 620.0
				parent.add_child(lmi)
				b_trunks.append({"x": px, "z": pz, "base_y": py - 0.5, "top_y": py + 3.0 * sc, "radius": 1.65, "kind": "stone_lamp"})
		cd += rng.randf_range(32.0, 46.0)

func _spawn_metro_city_band(parent: Node3D, d_start: float, d_end: float, b_trunks: Array[Dictionary], occupied: Array[Dictionary], adj_occupied: Array[Dictionary], clear_zones: Array[Vector2], rng: RandomNumberGenerator) -> void:
	_ensure_v12_biome_materials()
	# Floating Y2K Sky-Garden City Islands high overhead on flanking sides!
	if _glb_floating_city_scene != null:
		for fi in range(2):
			var fd: float = d_start + 70.0 + float(fi) * 110.0
			var fside: float = -1.0 if fi == 0 else 1.0
			var fx: float = center_x(fd) + fside * rng.randf_range(54.0, 82.0)
			var fz: float = -fd
			var fy: float = height_at(fx, fz) + rng.randf_range(28.0, 46.0)
			var fc := _glb_floating_city_scene.instantiate() as Node3D
			fc.position = Vector3(fx, fy, fz)
			fc.rotation = Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)
			fc.scale = Vector3.ONE * rng.randf_range(10.0, 14.5)
			_glossify_scene_recursive(fc, 640.0)
			parent.add_child(fc)

	var cd: float = maxf(54.0, d_start + 16.0)
	while cd < d_end - 14.0:
		var in_corr: bool = false
		for cz in clear_zones:
			if cd >= cz.x and cd <= cz.y:
				in_corr = true
				break
		var cx: float = center_x(cd)
		for side in [-1.0, 1.0]:
			var off: float = side * (rng.randf_range(24.0, 44.0) if in_corr else rng.randf_range(14.0, 42.0))
			var px: float = cx + off
			var pz: float = -cd + rng.randf_range(-8.0, 8.0)
			if is_near_water(px, pz, 9.0) or normal_at(px, pz).y < 0.72:
				continue
			if not _try_reserve_spot(occupied, adj_occupied, px, pz, 5.5, 13.0, "metro_prop"):
				continue
			var py: float = height_at(px, pz)
			var pick: int = rng.randi() % 3
			if pick == 0 and _glb_fountain_scene != null:
				var inst := _glb_fountain_scene.instantiate() as Node3D
				var sc: float = rng.randf_range(9.5, 13.5)
				inst.position = Vector3(px, py + 0.26 * sc - 0.12, pz)
				inst.rotation = Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)
				inst.scale = Vector3.ONE * sc
				_glossify_scene_recursive(inst, 620.0)
				parent.add_child(inst)
				b_trunks.append({"x": px, "z": pz, "base_y": py - 0.5, "top_y": py + 0.46 * sc, "radius": 2.9, "kind": "fountain"})
			elif pick == 1 and _glb_planter_scene != null:
				var inst := _glb_planter_scene.instantiate() as Node3D
				var sc: float = rng.randf_range(2.4, 3.5)
				inst.position = Vector3(px, py + 2.42 * sc - 0.22, pz)
				inst.rotation = Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)
				inst.scale = Vector3.ONE * sc
				_glossify_scene_recursive(inst, 620.0)
				parent.add_child(inst)
				b_trunks.append({"x": px, "z": pz, "base_y": py - 0.5, "top_y": py + 3.35 * sc, "radius": 2.1, "kind": "planter"})
			else:
				var cmi := MeshInstance3D.new()
				cmi.mesh = _chrome_sphere_mesh
				cmi.material_override = _chrome_sphere_mat
				var sc: float = rng.randf_range(0.95, 1.55)
				cmi.position = Vector3(px, py + 2.4 * sc, pz)
				cmi.scale = Vector3.ONE * sc
				cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				cmi.visibility_range_end = 620.0
				parent.add_child(cmi)
				b_trunks.append({"x": px, "z": pz, "base_y": py - 0.5, "top_y": py + 5.0 * sc, "radius": 2.5 * sc, "kind": "chrome_sphere"})
		cd += rng.randf_range(30.0, 44.0)

func _spawn_colossal_sky_rail(parent: Node3D, band_idx: int, d_start: float, zone_b: int, b_sky_rails: Array[Dictionary], occupied: Array[Dictionary], adj_occupied: Array[Dictionary], clear_zones: Array[Vector2], rng: RandomNumberGenerator) -> void:
	_ensure_sky_rail_materials()
	_ensure_v12_biome_materials()
	var is_alpine: bool = (zone_b == ALPINE_BIOME_IDX)
	var is_desert: bool = (zone_b == DESERT_BIOME_IDX)
	var is_coral: bool = (zone_b == CORAL_BIOME_IDX)
	var is_sakura: bool = (zone_b == SAKURA_BIOME_IDX)
	var is_metro: bool = (zone_b == METRO_BIOME_IDX)

	# 4 varied, memorable colossal Haste-style spline shapes!
	# 0 = Wide S-Bend Slalom, 1 = Double-Hump Rollercoaster, 2 = Steep Sky-Launch Arch, 3 = Wide Banked Canyon Sweep
	var shape_idx: int = (band_idx / 2) % 4
	var rail_len: float = rng.randf_range(200.0, 238.0) if shape_idx == 3 else rng.randf_range(180.0, 218.0)
	var d_entry: float = maxf(68.0, d_start + 34.0)
	var d_exit: float = d_entry + rail_len
	var side_dir: float = -1.0 if ((band_idx / 5) % 2 == 0) else 1.0
	var entry_lat: float = side_dir * rng.randf_range(10.0, 24.0)
	var peak_lift: float = rng.randf_range(26.0, 36.0)

	var segs: int = 48
	var pts := PackedVector3Array()
	var tangs := PackedVector3Array()
	pts.resize(segs + 1)
	tangs.resize(segs + 1)
	var max_above_ground: float = 0.0

	for i in range(segs + 1):
		var t: float = float(i) / float(segs)
		var di: float = lerpf(d_entry, d_exit, t)
		var lat_arc: float = 0.0
		var arch: float = 0.0
		match shape_idx:
			0:
				# 0: Wide S-Bend Slalom — sweeps left then right across the valley in a graceful soaring wave!
				lat_arc = side_dir * sin(t * TAU) * 18.0
				arch = pow(sin(t * PI * 0.78), 0.90) * peak_lift + t * 9.0
			1:
				# 1: Double-Hump Rollercoaster — rises to ~32m crest, dips to ~16m, climbs to ~40m soaring second peak!
				lat_arc = side_dir * sin(t * PI * 1.5) * 13.5
				var hump1: float = exp(-pow((t - 0.30) / 0.19, 2.0)) * 31.0
				var hump2: float = exp(-pow((t - 0.80) / 0.23, 2.0)) * 40.0
				var bridge: float = sin(t * PI) * 14.0
				arch = maxf(bridge, hump1 + hump2) * smoothstep(0.0, 0.10, t) + t * 4.5
			2:
				# 2: Steep Sky-Launch Arch — smooth sweeping climb ramping steeper to 38-48m ski-jump launch tip!
				lat_arc = side_dir * (sin(t * PI) * 11.0 - 3.0)
				var steep_peak: float = rng.randf_range(38.0, 46.0) if i == 0 else peak_lift + 12.0
				arch = pow(t, 1.38) * (peak_lift + 13.0) + sin(t * PI) * 10.0
			_:
				# 3: Wide Banked Canyon Sweep — long 200-240m single-side grand arc curving 24m around the hillside!
				lat_arc = side_dir * sin(t * PI) * 25.0
				arch = pow(sin(t * PI * 0.76), 0.88) * (peak_lift + 4.0) + t * 8.5

		var wx: float = center_x(di) + entry_lat * (1.0 - t * 0.45) + lat_arc
		var wz: float = -di
		var gy: float = height_at(wx, wz)
		# Anchor start deep inside hillside (gy - 3.2m) and sweep smoothly UP out of the ground!
		var root_embed: float = lerpf(-3.2, 1.6, smoothstep(0.0, 0.08, t))
		var wy: float = gy + root_embed + arch * smoothstep(0.0, 0.06, t)
		if (wy - gy) > max_above_ground:
			max_above_ground = wy - gy
		pts[i] = Vector3(wx, wy, wz)

	for i in range(segs + 1):
		var prev_i: int = maxi(0, i - 1)
		var next_i: int = mini(segs, i + 1)
		var tg: Vector3 = (pts[next_i] - pts[prev_i]).normalized()
		tangs[i] = tg

	_try_reserve_spot(occupied, adj_occupied, pts[0].x, pts[0].z, 8.0, 12.0, "sky_rail_entry")
	_try_reserve_spot(occupied, adj_occupied, pts[segs].x, pts[segs].z, 9.0, 12.0, "sky_rail_exit")
	clear_zones.append(Vector2(d_entry - 20.0, d_entry + 28.0))

	var st_body := SurfaceTool.new()
	st_body.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_spine := SurfaceTool.new()
	st_spine.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides: int = 10
	var ring_v: Array = []

	for i in range(segs + 1):
		var t: float = float(i) / float(segs)
		var p: Vector3 = pts[i]
		var fwd: Vector3 = tangs[i]
		var right_v: Vector3 = fwd.cross(Vector3.UP)
		if right_v.length_squared() < 0.001:
			right_v = Vector3.RIGHT
		else:
			right_v = right_v.normalized()
		var up_v: Vector3 = right_v.cross(fwd).normalized()
		var organic_bark: bool = not (is_alpine or is_metro or is_coral)
		var bark_ring: float = 1.0 + (0.06 * sin(t * TAU * 28.0) if organic_bark else 0.0)
		var rad: float = lerpf(1.42, 0.94, t) * bark_ring
		var row: Array[Vector3] = []
		for k in range(sides + 1):
			var ang: float = float(k) / float(sides) * TAU
			var offset: Vector3 = (right_v * cos(ang) + up_v * sin(ang)) * rad
			row.append(p + offset)
		ring_v.append({"row": row, "p": p, "r": right_v, "u": up_v, "rad": rad, "t": t})

	for i in range(segs):
		var r0: Array = ring_v[i]["row"]
		var r1: Array = ring_v[i + 1]["row"]
		var t0: float = float(ring_v[i]["t"])
		var t1: float = float(ring_v[i + 1]["t"])
		for k in range(sides):
			var u0: float = float(k) / float(sides)
			var u1: float = float(k + 1) / float(sides)
			var a: Vector3 = r0[k]
			var b: Vector3 = r0[k + 1]
			var c: Vector3 = r1[k + 1]
			var d: Vector3 = r1[k]
			st_body.set_uv(Vector2(u0, t0)); st_body.add_vertex(a)
			st_body.set_uv(Vector2(u1, t0)); st_body.add_vertex(b)
			st_body.set_uv(Vector2(u1, t1)); st_body.add_vertex(c)
			st_body.set_uv(Vector2(u0, t0)); st_body.add_vertex(a)
			st_body.set_uv(Vector2(u1, t1)); st_body.add_vertex(c)
			st_body.set_uv(Vector2(u0, t1)); st_body.add_vertex(d)

		var p0: Vector3 = ring_v[i]["p"] + (ring_v[i]["u"] as Vector3) * (float(ring_v[i]["rad"]) + 0.08)
		var p1: Vector3 = ring_v[i + 1]["p"] + (ring_v[i + 1]["u"] as Vector3) * (float(ring_v[i + 1]["rad"]) + 0.08)
		var rv0: Vector3 = (ring_v[i]["r"] as Vector3) * 0.42
		var rv1: Vector3 = (ring_v[i + 1]["r"] as Vector3) * 0.42
		st_spine.set_uv(Vector2(0.0, t0)); st_spine.add_vertex(p0 - rv0)
		st_spine.set_uv(Vector2(1.0, t0)); st_spine.add_vertex(p0 + rv0)
		st_spine.set_uv(Vector2(1.0, t1)); st_spine.add_vertex(p1 + rv1)
		st_spine.set_uv(Vector2(0.0, t0)); st_spine.add_vertex(p0 - rv0)
		st_spine.set_uv(Vector2(1.0, t1)); st_spine.add_vertex(p1 + rv1)
		st_spine.set_uv(Vector2(0.0, t1)); st_spine.add_vertex(p1 - rv1)

	st_body.generate_normals()
	var body_mi := MeshInstance3D.new()
	body_mi.mesh = st_body.commit()
	if is_alpine:
		body_mi.material_override = _rail_ice_mat
	elif is_coral:
		body_mi.material_override = _rail_coral_mat
	elif is_sakura:
		body_mi.material_override = _rail_sakura_mat
	elif is_metro:
		body_mi.material_override = _rail_metro_mat
	else:
		body_mi.material_override = _rail_bark_mat
	body_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body_mi.visibility_range_end = 680.0
	parent.add_child(body_mi)

	st_spine.generate_normals()
	var spine_mi := MeshInstance3D.new()
	spine_mi.mesh = st_spine.commit()
	spine_mi.material_override = _rail_spine_mat
	spine_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spine_mi.visibility_range_end = 680.0
	parent.add_child(spine_mi)

	# Crown the soaring far tip with a biome-matched real .glb centerpiece!
	var tip_pos: Vector3 = pts[segs]
	if is_alpine and _glb_ice_crystal_mesh != null:
		var cmi := MeshInstance3D.new()
		cmi.mesh = _glb_ice_crystal_mesh
		cmi.position = tip_pos + Vector3(0.0, -1.5, 0.0)
		cmi.scale = Vector3.ONE * 160.0
		cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cmi.visibility_range_end = 680.0
		parent.add_child(cmi)
	elif is_sakura and _glb_sakura_canopy_mesh != null:
		var smi := MeshInstance3D.new()
		smi.mesh = _glb_sakura_canopy_mesh
		smi.position = tip_pos + Vector3(0.0, -1.2, 0.0)
		smi.scale = Vector3.ONE * 1.55
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		smi.visibility_range_end = 680.0
		parent.add_child(smi)
	elif is_coral and _glb_seashell_mesh != null:
		var shmi := MeshInstance3D.new()
		shmi.mesh = _glb_seashell_mesh
		shmi.position = tip_pos + Vector3(0.0, 2.5, 0.0)
		shmi.scale = Vector3.ONE * 1.8
		shmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shmi.visibility_range_end = 680.0
		parent.add_child(shmi)
	elif is_metro:
		var orb := MeshInstance3D.new()
		orb.mesh = _chrome_sphere_mesh
		orb.material_override = _chrome_sphere_mat
		orb.position = tip_pos + Vector3(0.0, 1.8, 0.0)
		orb.scale = Vector3.ONE * 1.9
		orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		orb.visibility_range_end = 680.0
		parent.add_child(orb)
	elif not _glb_palm_canopy_meshes.is_empty():
		var crown_mi := MeshInstance3D.new()
		crown_mi.mesh = _glb_palm_canopy_meshes[band_idx % _glb_palm_canopy_meshes.size()]
		crown_mi.position = tip_pos + Vector3(0.0, -0.6, 0.0)
		crown_mi.rotation = Vector3(deg_to_rad(-12.0), rng.randf_range(0.0, TAU), 0.0)
		crown_mi.scale = Vector3.ONE * 5.8
		crown_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		crown_mi.visibility_range_end = 680.0
		parent.add_child(crown_mi)

	var kind_str: String = "palm_rail"
	if is_alpine: kind_str = "aurora_rail"
	elif is_desert: kind_str = "oasis_rail"
	elif is_coral: kind_str = "coral_rail"
	elif is_sakura: kind_str = "sakura_rail"
	elif is_metro: kind_str = "metro_rail"

	b_sky_rails.append({
		"points": pts,
		"tangents": tangs,
		"z_start": pts[0].z,
		"z_end": pts[segs].z,
		"length_m": rail_len,
		"max_height_m": max_above_ground,
		"kind": kind_str,
		"shape_idx": shape_idx,
	})

func query_sky_rail(pos: Vector3) -> Dictionary:
	# Generous magnetic catch-zone (~4.8m horizontal, ~4.6m vertical) onto ANY segment of a colossal sky-rail!
	for rail in sky_rails:
		var zs: float = float(rail["z_start"])
		var ze: float = float(rail["z_end"])
		if pos.z > zs + 5.0 or pos.z < ze - 5.0:
			continue
		var pts: PackedVector3Array = rail["points"]
		var tangs: PackedVector3Array = rail["tangents"]
		var n: int = pts.size()
		var best_d2: float = 999999.0
		var best_i: int = -1
		for i in range(n):
			var p: Vector3 = pts[i]
			var dz: float = pos.z - p.z
			if absf(dz) > 10.0:
				continue
			var dx: float = pos.x - p.x
			var dy: float = pos.y - p.y
			if absf(dx) <= 4.8 and dy >= -3.6 and dy <= 5.2:
				var d2: float = dx * dx + dy * dy + dz * dz
				if d2 < best_d2:
					best_d2 = d2
					best_i = i
		if best_i >= 0:
			return {
				"hit": true,
				"rail": rail,
				"seg_idx": best_i,
				"pt": pts[best_i],
				"tangent": tangs[best_i],
				"t_frac": float(best_i) / float(maxi(1, n - 1)),
			}
	return {"hit": false}
