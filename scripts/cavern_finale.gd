class_name CavernFinale
extends Node3D

## Grand Finale at the end of Biome 6 (Aqua Glass Metropolis):
## Phase A (fd 0..180m):   Long downward dark cave tunnel entrance
## Phase B/C (fd 180..520m): Dark cave middle with glowing CC0 mushrooms, hanging crystals/stalactites,
##                           animated CC0 flying bats, thin S-curve/zig-zag pathway (fall = Game Over),
##                           and 3 jump ramps right before a chasm drop onto a lower continuation floor
## Phase D (fd 520..760m): High-speed upward-banking corkscrew/spiral track curving nearly onto the ceiling
## Phase E (fd 760..960m): Sunlit Sanctuary Pond / Lake where ALL 10 distinct CC0 3D fish swim together!

const TOTAL_LEN: float = 960.0
const SPIRAL_START_FD: float = 520.0
const SPIRAL_END_FD: float = 760.0
const CHASM_START_FD: float = 420.0
const CHASM_END_FD: float = 468.0
const LAKE_ENTRY_FD: float = 815.0
const LAKE_CENTER_FD: float = 870.0
const LAKE_RADIUS: float = 48.0

var start_d: float = 2600.0
var base_x: float = 0.0
var base_y: float = 0.0
var built: bool = false

var _root: Node3D
var _bats: Array[Dictionary] = []
var _lake_fish: Array[Dictionary] = []
var _ramps: Array[Dictionary] = []
var _lake_center: Vector3 = Vector3.ZERO
var _exit_y: float = 0.0
var _time: float = 0.0

func is_in_finale(d: float) -> bool:
	return built and d >= start_d

func get_phase_at(d: float) -> String:
	var fd: float = d - start_d
	if fd < 0.0:
		return "none"
	if fd < 180.0:
		return "tunnel"
	if fd < SPIRAL_START_FD:
		return "zigzag_ramps"
	if fd < SPIRAL_END_FD:
		return "spiral"
	return "sanctuary"

func get_darkness_factor(d: float) -> float:
	# 0.0 = bright outside, 1.0 = deep dark cavern
	var fd: float = d - start_d
	if fd < -20.0:
		return 0.0
	if fd < 85.0:
		var t: float = clampf((fd + 20.0) / 105.0, 0.0, 1.0)
		return t * t * (3.0 - 2.0 * t)
	if fd < SPIRAL_END_FD - 30.0:
		return 1.0
	if fd < SPIRAL_END_FD + 35.0:
		var t2: float = clampf((fd - (SPIRAL_END_FD - 30.0)) / 65.0, 0.0, 1.0)
		return 1.0 - t2 * t2 * (3.0 - 2.0 * t2)
	return 0.0

func get_lake_center() -> Vector3:
	return _lake_center

func _path_center_x(fd: float) -> float:
	if fd <= 160.0:
		return base_x
	if fd < SPIRAL_START_FD:
		# Pronounced S-curve / zig-zag pathway!
		var ramp_in: float = clampf((fd - 160.0) / 55.0, 0.0, 1.0)
		var ramp_out: float = clampf((SPIRAL_START_FD - fd) / 50.0, 0.0, 1.0)
		var env: float = ramp_in * ramp_out
		var s1: float = sin((fd - 160.0) * 0.044) * 14.0
		var s2: float = sin((fd - 160.0) * 0.092) * 4.8
		return base_x + (s1 + s2) * env
	return base_x

func _path_base_y(fd: float) -> float:
	if fd <= 180.0:
		# Long downward tunnel descent (~38m drop)
		var t: float = clampf(fd / 180.0, 0.0, 1.0)
		return base_y - 38.0 * (t * (1.15 - 0.15 * t))
	if fd < CHASM_START_FD:
		# Gentle downward grade through S-curve cavern
		return base_y - 38.0 - (fd - 180.0) * 0.075
	if fd < CHASM_END_FD:
		# Chasm drop zone (no floor, reference line drops smoothly)
		var tc: float = (fd - CHASM_START_FD) / (CHASM_END_FD - CHASM_START_FD)
		var y_top: float = base_y - 38.0 - (CHASM_START_FD - 180.0) * 0.075
		return y_top - 13.5 * tc
	if fd < SPIRAL_START_FD:
		var y_land: float = base_y - 38.0 - (CHASM_START_FD - 180.0) * 0.075 - 13.5
		return y_land - (fd - CHASM_END_FD) * 0.08
	if fd < SPIRAL_END_FD:
		var y_sp0: float = _path_base_y(SPIRAL_START_FD - 0.01)
		return y_sp0 - (fd - SPIRAL_START_FD) * 0.03
	var y_ex: float = _path_base_y(SPIRAL_END_FD - 0.01)
	var t_ex: float = clampf((fd - SPIRAL_END_FD) / 55.0, 0.0, 1.0)
	return y_ex - t_ex * 4.0

func _spiral_bank_rad(fd: float) -> float:
	if fd < SPIRAL_START_FD or fd > SPIRAL_END_FD:
		return 0.0
	var u: float = (fd - SPIRAL_START_FD) / (SPIRAL_END_FD - SPIRAL_START_FD)
	# Sweeps smoothly up the right wall and nearly onto the cavern ceiling (~152 deg = 2.65 rad) then back to 0!
	var bell: float = sin(u * PI)
	var shaped: float = pow(bell, 0.72)
	return shaped * deg_to_rad(152.0)

func sample_track_frame(d: float) -> Dictionary:
	var fd: float = d - start_d
	if not built or fd < 0.0:
		return {"active": false}

	var z: float = -d
	var bank: float = _spiral_bank_rad(fd)
	var phase: String = get_phase_at(d)
	var has_floor: bool = true
	var half_w: float = 16.0

	if fd < 180.0:
		half_w = lerpf(16.0, 5.2, clampf(fd / 160.0, 0.0, 1.0))
	elif fd < CHASM_START_FD:
		half_w = 4.9
	elif fd < CHASM_END_FD:
		half_w = 4.9
		has_floor = false
	elif fd < SPIRAL_START_FD:
		half_w = 5.8
	elif fd < SPIRAL_END_FD:
		half_w = 5.6
	else:
		half_w = 24.0 if fd < LAKE_ENTRY_FD else LAKE_RADIUS

	var cx: float = _path_center_x(fd)
	var cy: float = _path_base_y(fd)
	var right := Vector3(1.0, 0.0, 0.0)
	var up := Vector3(0.0, 1.0, 0.0)
	var center := Vector3(cx, cy, z)

	if fd >= SPIRAL_START_FD and fd <= SPIRAL_END_FD:
		# Track wraps smoothly inside a grand 21m-radius cavern spiral tube!
		# At bank=0: bottom of tube (cx, cy). As bank increases toward PI, track climbs right wall -> nearly ceiling!
		var tube_r: float = 21.0
		var tube_axis_y: float = cy + tube_r
		var sx: float = cx + sin(bank) * tube_r
		var sy: float = tube_axis_y - cos(bank) * tube_r
		center = Vector3(sx, sy, z)
		up = Vector3(-sin(bank), cos(bank), 0.0).normalized()
		right = Vector3(cos(bank), sin(bank), 0.0).normalized()

	# Check if riding over one of the 3 jump ramps before the chasm!
	var ramp_hit: Dictionary = {}
	for rm in _ramps:
		var rfd: float = float(rm["fd"])
		var half_l: float = float(rm["half_len"])
		if absf(fd - rfd) <= half_l:
			var t_r: float = clampf((fd - (rfd - half_l)) / (2.0 * half_l), 0.0, 1.0)
			var rise: float = t_r * t_r * float(rm["height"])
			center.y += rise
			if t_r >= 0.68:
				ramp_hit = rm
			break

	return {
		"active": true,
		"fd": fd,
		"phase": phase,
		"center": center,
		"right": right,
		"up": up,
		"half_w": half_w,
		"bank_rad": bank,
		"has_floor": has_floor,
		"ramp_hit": ramp_hit,
	}

func build_finale(p_start_d: float, p_base_x: float, p_base_y: float) -> void:
	clear_finale()
	start_d = p_start_d
	base_x = p_base_x
	base_y = p_base_y
	built = true
	_root = Node3D.new()
	_root.name = "CavernFinaleRoot"
	add_child(_root)

	_ramps.clear()
	_bats.clear()
	_lake_fish.clear()

	# Define the 3 jump ramps right before the chasm drop!
	_ramps = [
		{"fd": 356.0, "half_len": 8.0, "height": 3.8, "launch_vy": 19.5, "launch_boost": 7.5, "idx": 1},
		{"fd": 382.0, "half_len": 8.0, "height": 4.2, "launch_vy": 21.0, "launch_boost": 8.5, "idx": 2},
		{"fd": 408.0, "half_len": 9.0, "height": 5.2, "launch_vy": 24.5, "launch_boost": 10.5, "idx": 3},
	]

	_build_cavern_shell()
	_build_pathway_and_spiral_mesh()
	_build_three_jump_ramps()
	_build_cave_decorations()
	_build_sanctuary_lake()

func clear_finale() -> void:
	built = false
	_bats.clear()
	_lake_fish.clear()
	_ramps.clear()
	if _root != null and is_instance_valid(_root):
		_root.queue_free()
	_root = null

func _make_cavern_rock_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.13, 0.15, 0.23)
	m.emission_enabled = true
	m.emission = Color(0.03, 0.04, 0.09)
	m.emission_energy_multiplier = 0.55
	m.roughness = 0.90
	m.metallic = 0.05
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _make_pathway_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.18, 0.24, 0.34)
	m.roughness = 0.42
	m.metallic = 0.18
	m.emission_enabled = true
	m.emission = Color(0.06, 0.22, 0.32)
	m.emission_energy_multiplier = 0.55
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _make_glow_rail_mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 1.45
	m.roughness = 0.2
	return m

func _build_cavern_shell() -> void:
	# Enclosed vaulted dark rock cavern tunnel from fd = 0 to fd = 762m!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: int = 96
	var segs: int = 16
	var grid: Array = []

	for i in range(rings + 1):
		var fd: float = lerpf(0.0, SPIRAL_END_FD + 2.0, float(i) / float(rings))
		var z: float = -(start_d + fd)
		var cx: float = _path_center_x(fd)
		var cy: float = _path_base_y(fd)
		var rad_x: float = 24.0 if fd < 180.0 else (34.0 if fd < SPIRAL_START_FD else 25.5)
		var rad_y: float = 20.0 if fd < 180.0 else (28.0 if fd < SPIRAL_START_FD else 24.5)
		var center_y: float = cy + (12.0 if fd < 180.0 else (8.0 if fd < SPIRAL_START_FD else 21.0))
		var ring_pts: Array[Vector3] = []
		for j in range(segs + 1):
			var ang: float = (float(j) / float(segs)) * TAU
			var rough: float = 1.0 + 0.08 * sin(fd * 0.13 + ang * 3.0) + 0.05 * cos(fd * 0.29 - ang * 5.0)
			var px: float = cx + cos(ang) * rad_x * rough
			var py: float = center_y + sin(ang) * rad_y * rough
			ring_pts.append(Vector3(px, py, z))
		grid.append(ring_pts)

	for i in range(rings):
		for j in range(segs):
			var a: Vector3 = grid[i][j]
			var b: Vector3 = grid[i][j + 1]
			var c: Vector3 = grid[i + 1][j + 1]
			var d_pt: Vector3 = grid[i + 1][j]
			st.add_vertex(a)
			st.add_vertex(c)
			st.add_vertex(b)
			st.add_vertex(a)
			st.add_vertex(d_pt)
			st.add_vertex(c)

	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _make_cavern_rock_mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(mi)

func _build_pathway_and_spiral_mesh() -> void:
	# Build continuous road ribbon (splitting cleanly across the chasm gap CHASM_START_FD..CHASM_END_FD!)
	var ranges := [
		Vector2(0.0, CHASM_START_FD),
		Vector2(CHASM_END_FD, LAKE_ENTRY_FD + 10.0),
	]
	var road_mat := _make_pathway_mat()
	var rail_l_mat := _make_glow_rail_mat(Color(0.18, 0.94, 1.0))
	var rail_r_mat := _make_glow_rail_mat(Color(0.45, 1.0, 0.78))

	for rng_v in ranges:
		var fd0: float = rng_v.x
		var fd1: float = rng_v.y
		var steps: int = maxi(24, int((fd1 - fd0) / 3.5))
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var st_rl := SurfaceTool.new()
		st_rl.begin(Mesh.PRIMITIVE_TRIANGLES)
		var st_rr := SurfaceTool.new()
		st_rr.begin(Mesh.PRIMITIVE_TRIANGLES)

		var prev_l := Vector3.ZERO
		var prev_r := Vector3.ZERO
		var prev_up := Vector3.UP
		var has_prev := false

		for i in range(steps + 1):
			var fd: float = lerpf(fd0, fd1, float(i) / float(steps))
			var fr: Dictionary = sample_track_frame(start_d + fd)
			var c: Vector3 = fr["center"]
			var rt: Vector3 = fr["right"]
			var up: Vector3 = fr["up"]
			var hw: float = float(fr["half_w"])
			var pl: Vector3 = c - rt * hw
			var pr: Vector3 = c + rt * hw

			if has_prev:
				# Top road deck
				st.add_vertex(prev_l)
				st.add_vertex(pr)
				st.add_vertex(prev_r)
				st.add_vertex(prev_l)
				st.add_vertex(pl)
				st.add_vertex(pr)
				# Glowing left edge trim ribbon
				var l_in_p: Vector3 = prev_l + (prev_r - prev_l).normalized() * 0.55 + prev_up * 0.14
				var l_in_c: Vector3 = pl + (pr - pl).normalized() * 0.55 + up * 0.14
				var l_out_p: Vector3 = prev_l + prev_up * 0.22
				var l_out_c: Vector3 = pl + up * 0.22
				st_rl.add_vertex(l_out_p)
				st_rl.add_vertex(l_in_c)
				st_rl.add_vertex(l_in_p)
				st_rl.add_vertex(l_out_p)
				st_rl.add_vertex(l_out_c)
				st_rl.add_vertex(l_in_c)
				# Glowing right edge trim ribbon
				var r_in_p: Vector3 = prev_r - (prev_r - prev_l).normalized() * 0.55 + prev_up * 0.14
				var r_in_c: Vector3 = pr - (pr - pl).normalized() * 0.55 + up * 0.14
				var r_out_p: Vector3 = prev_r + prev_up * 0.22
				var r_out_c: Vector3 = pr + up * 0.22
				st_rr.add_vertex(r_in_p)
				st_rr.add_vertex(r_out_c)
				st_rr.add_vertex(r_out_p)
				st_rr.add_vertex(r_in_p)
				st_rr.add_vertex(r_in_c)
				st_rr.add_vertex(r_out_c)

			prev_l = pl
			prev_r = pr
			prev_up = up
			has_prev = true

		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = road_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root.add_child(mi)

		st_rl.generate_normals()
		var mi_l := MeshInstance3D.new()
		mi_l.mesh = st_rl.commit()
		mi_l.material_override = rail_l_mat
		mi_l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root.add_child(mi_l)

		st_rr.generate_normals()
		var mi_r := MeshInstance3D.new()
		mi_r.mesh = st_rr.commit()
		mi_r.material_override = rail_r_mat
		mi_r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root.add_child(mi_r)

func _build_three_jump_ramps() -> void:
	# 3 sculpted glowing cavern jump ramps placed right before the chasm drop!
	var ramp_mat := StandardMaterial3D.new()
	ramp_mat.albedo_color = Color(0.24, 0.88, 0.84)
	ramp_mat.emission_enabled = true
	ramp_mat.emission = Color(0.18, 0.86, 0.96)
	ramp_mat.emission_energy_multiplier = 0.92
	ramp_mat.roughness = 0.22

	for rm in _ramps:
		var rfd: float = float(rm["fd"])
		var hl: float = float(rm["half_len"])
		var rh: float = float(rm["height"])
		var hw: float = 4.4
		var cx: float = _path_center_x(rfd)
		var cy: float = _path_base_y(rfd)
		var z_front: float = -(start_d + rfd - hl)
		var z_lip: float = -(start_d + rfd + hl)

		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var segs: int = 8
		for i in range(segs):
			var t0: float = float(i) / float(segs)
			var t1: float = float(i + 1) / float(segs)
			var z0: float = lerpf(z_front, z_lip, t0)
			var z1: float = lerpf(z_front, z_lip, t1)
			var y0: float = cy + t0 * t0 * rh + 0.08
			var y1: float = cy + t1 * t1 * rh + 0.08
			var l0 := Vector3(cx - hw, y0, z0)
			var r0 := Vector3(cx + hw, y0, z0)
			var l1 := Vector3(cx - hw, y1, z1)
			var r1 := Vector3(cx + hw, y1, z1)
			st.add_vertex(l0); st.add_vertex(r1); st.add_vertex(r0)
			st.add_vertex(l0); st.add_vertex(l1); st.add_vertex(r1)
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = ramp_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root.add_child(mi)

func _load_scene(path: String) -> PackedScene:
	if ResourceLoader.exists(path):
		return load(path) as PackedScene
	return null

func _build_cave_decorations() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 90140

	var mush_ps: PackedScene = _load_scene("res://assets/models/cave/mushroom.glb")
	var cryst_ps: PackedScene = _load_scene("res://assets/models/ice_crystal.glb")
	var rock_ps: PackedScene = _load_scene("res://assets/models/cave/cave_rock.glb")
	var bat_ps: PackedScene = _load_scene("res://assets/models/cave/bat.glb")

	var mush_colors := [
		Color(0.18, 0.96, 0.88), # bioluminescent cyan
		Color(0.42, 1.00, 0.56), # glowing emerald
		Color(0.84, 0.34, 1.00), # mystical violet-magenta
		Color(0.26, 0.72, 1.00), # electric aqua
	]

	# 1. Glowing Bioluminescent Mushrooms lining the dark cave middle & spiral walls (44 clusters!)
	if mush_ps != null:
		for i in range(44):
			var fd: float = lerpf(135.0, 710.0, float(i) / 43.0) + rng.randf_range(-4.0, 4.0)
			var cx: float = _path_center_x(fd)
			var cy: float = _path_base_y(fd)
			var side: float = -1.0 if (i % 2 == 0) else 1.0
			var dist_out: float = rng.randf_range(8.5, 19.5) if fd < SPIRAL_START_FD else rng.randf_range(16.0, 21.0)
			var m_inst := mush_ps.instantiate() as Node3D
			var sc: float = rng.randf_range(3.8, 7.6)
			m_inst.scale = Vector3.ONE * sc
			m_inst.position = Vector3(cx + side * dist_out, cy + rng.randf_range(-1.5, 6.5), -(start_d + fd))
			m_inst.rotation = Vector3(rng.randf_range(-0.22, 0.22), rng.randf_range(0.0, TAU), -side * rng.randf_range(0.15, 0.55))
			var col: Color = mush_colors[i % mush_colors.size()]
			var em_mat := StandardMaterial3D.new()
			em_mat.albedo_color = col
			em_mat.emission_enabled = true
			em_mat.emission = col
			em_mat.emission_energy_multiplier = 1.15
			em_mat.roughness = 0.28
			_apply_mat_recursive(m_inst, em_mat)
			_root.add_child(m_inst)

	# 2. Hanging Pointy Stalactites / Icicle-Crystals on the dark cavern ceiling & walls (46 clusters!)
	if cryst_ps != null:
		var stal_mat := StandardMaterial3D.new()
		stal_mat.albedo_color = Color(0.28, 0.42, 0.62)
		stal_mat.emission_enabled = true
		stal_mat.emission = Color(0.14, 0.48, 0.78)
		stal_mat.emission_energy_multiplier = 0.85
		stal_mat.roughness = 0.24
		for i in range(46):
			var fd: float = lerpf(90.0, 730.0, float(i) / 45.0)
			var cx: float = _path_center_x(fd)
			var cy: float = _path_base_y(fd)
			var c_inst := cryst_ps.instantiate() as Node3D
			var is_ceiling: bool = (i % 3 != 0)
			var sc: float = rng.randf_range(0.65, 1.45)
			c_inst.scale = Vector3(sc * 0.75, sc * 1.55, sc * 0.75)
			if is_ceiling:
				# Hanging inverted stalactite / icicle cluster from dark cavern ceiling!
				c_inst.position = Vector3(cx + rng.randf_range(-18.0, 18.0), cy + rng.randf_range(22.0, 32.0), -(start_d + fd))
				c_inst.rotation = Vector3(PI + rng.randf_range(-0.18, 0.18), rng.randf_range(0.0, TAU), rng.randf_range(-0.18, 0.18))
			else:
				# Pointy cave crystal spire jutting from dark cavern wall!
				var side: float = -1.0 if (i % 2 == 0) else 1.0
				c_inst.position = Vector3(cx + side * rng.randf_range(16.0, 26.0), cy + rng.randf_range(-2.0, 12.0), -(start_d + fd))
				c_inst.rotation = Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(0.0, TAU), side * 0.65)
			_apply_mat_recursive(c_inst, stal_mat)
			_root.add_child(c_inst)

	# 3. Jagged Cave Rocks along chasm ledges (26 outcrops!)
	if rock_ps != null:
		var rk_mat := StandardMaterial3D.new()
		rk_mat.albedo_color = Color(0.14, 0.17, 0.24)
		rk_mat.roughness = 0.88
		for i in range(26):
			var fd: float = lerpf(150.0, 520.0, float(i) / 25.0)
			var cx: float = _path_center_x(fd)
			var cy: float = _path_base_y(fd)
			var side: float = -1.0 if (i % 2 == 0) else 1.0
			var r_inst := rock_ps.instantiate() as Node3D
			var sc: float = rng.randf_range(5.5, 11.0)
			r_inst.scale = Vector3(sc, sc * 1.4, sc)
			r_inst.position = Vector3(cx + side * rng.randf_range(11.0, 22.0), cy - rng.randf_range(2.0, 6.0), -(start_d + fd))
			r_inst.rotation = Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)
			_apply_mat_recursive(r_inst, rk_mat)
			_root.add_child(r_inst)

	# 4. Animated Flying CC0 Bats swooping through the dark cavern overhead (12 bats!)
	if bat_ps != null:
		for i in range(12):
			var fd: float = lerpf(185.0, 660.0, float(i) / 11.0)
			var cx: float = _path_center_x(fd)
			var cy: float = _path_base_y(fd)
			var b_inst := bat_ps.instantiate() as Node3D
			b_inst.scale = Vector3.ONE * rng.randf_range(1.25, 1.75)
			var base_p := Vector3(cx + rng.randf_range(-6.0, 6.0), cy + rng.randf_range(6.5, 13.0), -(start_d + fd))
			b_inst.position = base_p
			_disable_shadows_recursive(b_inst)
			# Start Bat_Flying skeletal animation!
			var ap := _find_anim_player(b_inst)
			if ap != null:
				for aname in ap.get_animation_list():
					if "Flying" in aname:
						var anim: Animation = ap.get_animation(aname)
						if anim != null:
							anim.loop_mode = Animation.LOOP_LINEAR
						ap.play(aname)
						ap.speed_scale = rng.randf_range(1.1, 1.5)
						break
			_root.add_child(b_inst)
			_bats.append({
				"node": b_inst,
				"base": base_p,
				"amp_x": rng.randf_range(7.0, 14.0),
				"amp_y": rng.randf_range(1.6, 3.6),
				"freq": rng.randf_range(1.2, 2.0),
				"phase": rng.randf_range(0.0, TAU),
			})

	# 5. Budgeted bioluminescent accent OmniLight3Ds (5 shadowless lights for moody cave glow!)
	var light_fds := [170.0, 285.0, 395.0, 560.0, 670.0]
	var light_cols := [
		Color(0.20, 0.90, 1.00),
		Color(0.75, 0.36, 1.00),
		Color(0.25, 1.00, 0.72),
		Color(0.22, 0.84, 1.00),
		Color(0.60, 0.96, 0.84),
	]
	for k in range(light_fds.size()):
		var lfd: float = light_fds[k]
		var ol := OmniLight3D.new()
		ol.shadow_enabled = false
		ol.light_color = light_cols[k]
		ol.light_energy = 4.2
		ol.omni_range = 62.0
		ol.omni_attenuation = 1.15
		ol.position = Vector3(_path_center_x(lfd), _path_base_y(lfd) + 12.0, -(start_d + lfd))
		_root.add_child(ol)

func _build_sanctuary_lake() -> void:
	# Beautiful sunlit Sanctuary Pond / Lake at the end of the cavern spiral!
	_exit_y = _path_base_y(SPIRAL_END_FD) - 4.0
	_lake_center = Vector3(base_x, _exit_y, -(start_d + LAKE_CENTER_FD))

	var basin := MeshInstance3D.new()
	var basin_cyl := CylinderMesh.new()
	basin_cyl.top_radius = LAKE_RADIUS + 28.0
	basin_cyl.bottom_radius = LAKE_RADIUS + 34.0
	basin_cyl.height = 6.0
	basin_cyl.radial_segments = 48
	basin.mesh = basin_cyl
	var basin_mat := StandardMaterial3D.new()
	basin_mat.albedo_color = Color(0.22, 0.68, 0.34)
	basin_mat.roughness = 0.78
	basin.material_override = basin_mat
	basin.position = _lake_center + Vector3(0.0, -3.6, 0.0)
	basin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(basin)

	var floor_mi := MeshInstance3D.new()
	var floor_cyl := CylinderMesh.new()
	floor_cyl.top_radius = LAKE_RADIUS - 1.0
	floor_cyl.bottom_radius = LAKE_RADIUS - 4.0
	floor_cyl.height = 0.6
	floor_cyl.radial_segments = 48
	floor_mi.mesh = floor_cyl
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.18, 0.76, 0.84)
	floor_mat.emission_enabled = true
	floor_mat.emission = Color(0.08, 0.44, 0.56)
	floor_mat.emission_energy_multiplier = 0.45
	floor_mi.material_override = floor_mat
	floor_mi.position = _lake_center + Vector3(0.0, -2.6, 0.0)
	floor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(floor_mi)

	var water_mi := MeshInstance3D.new()
	var water_cyl := CylinderMesh.new()
	water_cyl.top_radius = LAKE_RADIUS
	water_cyl.bottom_radius = LAKE_RADIUS
	water_cyl.height = 0.16
	water_cyl.radial_segments = 48
	water_mi.mesh = water_cyl
	var water_mat := StandardMaterial3D.new()
	water_mat.albedo_color = Color(0.14, 0.88, 0.94, 0.28)
	water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water_mat.roughness = 0.08
	water_mat.metallic = 0.12
	water_mat.emission_enabled = true
	water_mat.emission = Color(0.10, 0.66, 0.76)
	water_mat.emission_energy_multiplier = 0.35
	water_mi.material_override = water_mat
	water_mi.position = _lake_center + Vector3(0.0, -0.15, 0.0)
	water_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(water_mi)

	var rng := RandomNumberGenerator.new()
	rng.seed = 77140
	var sakura_ps: PackedScene = _load_scene("res://assets/models/sakura_tree.glb")
	var palm_ps: PackedScene = _load_scene("res://assets/models/palm_tree.glb")
	var rock_ps: PackedScene = _load_scene("res://assets/models/stylized_rock_b.glb")
	var lily_ps: PackedScene = _load_scene("res://assets/models/cave/lilypad.glb")
	var flw_ps: PackedScene = _load_scene("res://assets/models/wildflowers_pink.glb")

	for i in range(18):
		var ang: float = lerpf(0.28, TAU - 0.28, float(i) / 17.0) + PI * 0.5
		var rad: float = LAKE_RADIUS + rng.randf_range(3.5, 11.0)
		var pos := _lake_center + Vector3(cos(ang) * rad, -0.4, sin(ang) * rad)
		if sakura_ps != null and i % 2 == 0:
			var t := sakura_ps.instantiate() as Node3D
			t.position = pos
			t.scale = Vector3.ONE * rng.randf_range(2.6, 3.8)
			t.rotation = Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)
			_disable_shadows_recursive(t)
			_root.add_child(t)
		elif palm_ps != null:
			var p := palm_ps.instantiate() as Node3D
			p.position = pos
			p.scale = Vector3.ONE * rng.randf_range(4.0, 5.8)
			p.rotation = Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)
			_disable_shadows_recursive(p)
			_root.add_child(p)
		if rock_ps != null:
			var rk := rock_ps.instantiate() as Node3D
			rk.position = _lake_center + Vector3(cos(ang + 0.14) * (LAKE_RADIUS + 1.5), -0.6, sin(ang + 0.14) * (LAKE_RADIUS + 1.5))
			rk.scale = Vector3.ONE * rng.randf_range(3.0, 5.5)
			rk.rotation = Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)
			_disable_shadows_recursive(rk)
			_root.add_child(rk)
		if flw_ps != null:
			var fl := flw_ps.instantiate() as Node3D
			fl.position = _lake_center + Vector3(cos(ang - 0.10) * (LAKE_RADIUS + 3.0), -0.4, sin(ang - 0.10) * (LAKE_RADIUS + 3.0))
			fl.scale = Vector3.ONE * rng.randf_range(3.2, 4.8)
			_disable_shadows_recursive(fl)
			_root.add_child(fl)

	if lily_ps != null:
		for i in range(22):
			var ang: float = rng.randf_range(0.0, TAU)
			var rad: float = rng.randf_range(12.0, LAKE_RADIUS - 5.0)
			var lp := lily_ps.instantiate() as Node3D
			lp.position = _lake_center + Vector3(cos(ang) * rad, -0.04, sin(ang) * rad)
			lp.scale = Vector3.ONE * rng.randf_range(2.6, 4.4)
			lp.rotation = Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)
			_disable_shadows_recursive(lp)
			_root.add_child(lp)

	# ALL 10 distinct 3D fish species swimming together in the Sanctuary Lake! (20 fish total!)
	var species_count: int = PlayerDroplet.FISH_CATALOG.size()
	for i in range(species_count * 2):
		var entry: Dictionary = PlayerDroplet.FISH_CATALOG[i % species_count]
		var fid: String = str(entry["id"])
		var built_fish: Dictionary = PlayerDroplet.instantiate_fish_model(fid, rng.randf_range(3.4, 4.6))
		var fnode := built_fish["node"] as Node3D
		if fnode == null:
			continue
		var orbit_r: float = rng.randf_range(7.0, 26.0)
		var orbit_ang: float = (float(i) / float(species_count * 2)) * TAU
		var orbit_spd: float = rng.randf_range(0.28, 0.56) * (1.0 if i % 2 == 0 else -1.0)
		var depth_y: float = rng.randf_range(0.18, 0.85)
		_root.add_child(fnode)
		_lake_fish.append({
			"node": fnode,
			"radius": orbit_r,
			"angle": orbit_ang,
			"speed": orbit_spd,
			"y": depth_y,
			"bob_phase": rng.randf_range(0.0, TAU),
		})

func animate(dt: float) -> void:
	if not built:
		return
	_time += dt
	for b in _bats:
		var n := b["node"] as Node3D
		if not is_instance_valid(n):
			continue
		var bp: Vector3 = b["base"]
		var ph: float = _time * float(b["freq"]) + float(b["phase"])
		var nx: float = bp.x + sin(ph) * float(b["amp_x"])
		var ny: float = bp.y + sin(ph * 2.0) * float(b["amp_y"])
		var nz: float = bp.z + cos(ph * 0.7) * 5.0
		var next_p := Vector3(nx, ny, nz)
		var dir: Vector3 = next_p - n.position
		n.position = next_p
		if dir.length_squared() > 0.0001:
			n.rotation.y = atan2(dir.x, dir.z)

	for f in _lake_fish:
		var fn := f["node"] as Node3D
		if not is_instance_valid(fn):
			continue
		f["angle"] = float(f["angle"]) + float(f["speed"]) * dt
		var ang: float = float(f["angle"])
		var r: float = float(f["radius"])
		var px: float = _lake_center.x + cos(ang) * r
		var pz: float = _lake_center.z + sin(ang) * r
		var py: float = _lake_center.y + float(f["y"]) + sin(_time * 2.2 + float(f["bob_phase"])) * 0.25
		fn.position = Vector3(px, py, pz)
		var tx: float = -sin(ang) * signf(float(f["speed"]))
		var tz: float = cos(ang) * signf(float(f["speed"]))
		fn.rotation.y = atan2(-tx, -tz)

func _apply_mat_recursive(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in node.get_children():
		_apply_mat_recursive(c, mat)

func _disable_shadows_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in node.get_children():
		_disable_shadows_recursive(c)

func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var found := _find_anim_player(c)
		if found != null:
			return found
	return null
