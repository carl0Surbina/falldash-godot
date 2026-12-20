class_name SanctuaryHub
extends Node3D

## v0.14.1: Full Interactive Frutiger Aero Sanctuary Lake Hub (Chao Garden / Abzu vibe)
## Features:
## - Free-swim crystal lake with animated caustic & splash-ripple shader
## - All 10 distinct CC0 3D fish species swimming + bump-to-discover + Follow-Me school
## - 7 glowing playable Biome Portals around the shore
## - 4 underwater Bubble Geysers that launch you over the lilypads
## - Shimmering Waterfall Alcove on the north bank you can swim underneath
## - Floating 3D Beach Ball you can nose-boop across the pond
## - 7 Musical Glass Water-Chimes playing harmonic Frutiger Aero chords
## - Sunken Aqua-Glass Arch + coral nook + underwater sunbeams
## - Smooth Day (Noon) / Golden Sunset / Bioluminescent Starlight mood toggle

signal fish_bumped(fish_entry: Dictionary)
signal portal_entered(biome_idx: int)
signal geyser_triggered(pos: Vector3)
signal chime_triggered(note_idx: int)
signal beachball_booped

const LAKE_RADIUS: float = 56.0
const SHORE_SWIM_LIMIT: float = 50.5

const MOOD_NAMES: Array[String] = ["NOON", "SUNSET", "STARLIGHT"]

const PORTAL_DEFS: Array[Dictionary] = [
	{"idx": 0, "name": "AERO MEADOW", "col": Color(0.24, 0.92, 0.56), "ang": 2.35},
	{"idx": 1, "name": "TROPICAL ATOLL", "col": Color(0.14, 0.90, 0.98), "ang": 1.68},
	{"idx": 2, "name": "GOLDEN DESERT", "col": Color(1.00, 0.76, 0.24), "ang": 1.02},
	{"idx": 3, "name": "CRYSTAL ALPINE", "col": Color(0.58, 0.92, 1.00), "ang": 0.36},
	{"idx": 4, "name": "CORAL LAGOON", "col": Color(1.00, 0.42, 0.78), "ang": -0.36},
	{"idx": 5, "name": "SAKURA SPRINGS", "col": Color(1.00, 0.62, 0.84), "ang": -1.02},
	{"idx": 6, "name": "AQUA METROPOLIS", "col": Color(0.36, 0.74, 1.00), "ang": -1.68},
]

var built: bool = false
var mood_idx: int = 0 # 0=Noon, 1=Sunset, 2=Starlight
var _time: float = 0.0
var _starlight_blend: float = 0.0
var _sunset_blend: float = 0.0
var _scene_cache: Dictionary = {}

var _root: Node3D
var _water_mat: ShaderMaterial
var _waterfall_mat: ShaderMaterial
var _ripple_pos: Vector3 = Vector3.ZERO
var _ripple_t: float = 5.0

var _npc_fish: Array[Dictionary] = []
var _portals: Array[Dictionary] = []
var _geysers: Array[Dictionary] = []
var _chimes: Array[Dictionary] = []
var _lotus_mats: Array[StandardMaterial3D] = []
var _lamp_mats: Array[StandardMaterial3D] = []
var _coral_mats: Array[StandardMaterial3D] = []
var _sunbeam_mats: Array[ShaderMaterial] = []
var _lilypads: Array[Dictionary] = []
var _starlight_lights: Array[OmniLight3D] = []

var _beachball: Node3D
var _beachball_pos: Vector3 = Vector3(11.0, 0.85, 7.0)
var _beachball_vel: Vector3 = Vector3.ZERO
var _beachball_cd: float = 0.0
var _portal_cd: float = 1.5
var _geyser_cd: float = 0.0
var _current_player_fish: String = "gary"

func _load_scene(path: String) -> PackedScene:
	if not _scene_cache.has(path):
		if ResourceLoader.exists(path):
			_scene_cache[path] = load(path)
		else:
			_scene_cache[path] = null
	return _scene_cache[path] as PackedScene

func clear_hub() -> void:
	if _root != null and is_instance_valid(_root):
		_root.queue_free()
	_root = null
	_npc_fish.clear()
	_portals.clear()
	_geysers.clear()
	_chimes.clear()
	_lotus_mats.clear()
	_lamp_mats.clear()
	_coral_mats.clear()
	_sunbeam_mats.clear()
	_lilypads.clear()
	_starlight_lights.clear()
	_beachball = null
	built = false

func build_hub(player_fish_id: String = "gary") -> void:
	clear_hub()
	_current_player_fish = PlayerDroplet.normalize_fish_id(player_fish_id)
	_time = 0.0
	_portal_cd = 1.6
	_geyser_cd = 0.0
	_beachball_cd = 0.0
	_ripple_t = 5.0

	_root = Node3D.new()
	_root.name = "SanctuaryRoot"
	add_child(_root)

	_build_basin_and_water()
	_build_shoreline_nature()
	_build_waterfall_alcove()
	_build_sunken_glass_arch()
	_build_bubble_geysers()
	_build_biome_portals()
	_build_musical_chimes()
	_build_beachball()
	_build_npc_fish_school()
	_build_starlight_lights()

	built = true

func set_mood(new_mood: int) -> void:
	mood_idx = posmod(new_mood, 3)

func trigger_water_ripple(world_pos: Vector3) -> void:
	_ripple_pos = world_pos - global_position
	_ripple_t = 0.0

func greet_and_follow(fish_id: String) -> void:
	var fid: String = PlayerDroplet.normalize_fish_id(fish_id)
	for f in _npc_fish:
		if str(f["id"]) == fid:
			f["following"] = true
			f["cooldown"] = 5.0
			break

func set_fish_cooldown(fish_id: String, sec: float = 4.5) -> void:
	var fid: String = PlayerDroplet.normalize_fish_id(fish_id)
	for f in _npc_fish:
		if str(f["id"]) == fid:
			f["cooldown"] = maxf(float(f["cooldown"]), sec)
			break

func on_player_switched_fish(new_fish_id: String) -> void:
	var new_id: String = PlayerDroplet.normalize_fish_id(new_fish_id)
	if new_id == _current_player_fish:
		return
	var old_id: String = _current_player_fish
	_current_player_fish = new_id
	# Swap the NPC that had new_id to become old_id so ALL 10 species remain in the lake!
	for f in _npc_fish:
		if str(f["id"]) == new_id:
			var old_node := f["node"] as Node3D
			var old_pos: Vector3 = old_node.position if is_instance_valid(old_node) else Vector3(8.0, -0.4, 0.0)
			if is_instance_valid(old_node):
				old_node.queue_free()
			var entry: Dictionary = _find_fish_entry(old_id)
			var built_fish: Dictionary = PlayerDroplet.instantiate_fish_model(old_id, 2.55)
			var nnode := built_fish["node"] as Node3D
			if nnode != null:
				nnode.position = old_pos
				_root.add_child(nnode)
			f["id"] = old_id
			f["entry"] = entry
			f["node"] = nnode
			f["following"] = true
			f["cooldown"] = 5.5
			break

func get_following_count() -> int:
	var cnt: int = 0
	for f in _npc_fish:
		if bool(f.get("following", false)):
			cnt += 1
	return cnt

func get_npc_fish_entries() -> Array[Dictionary]:
	return _npc_fish

func get_portal_positions() -> Array[Dictionary]:
	return _portals

func _find_fish_entry(fid: String) -> Dictionary:
	for entry in PlayerDroplet.FISH_CATALOG:
		if str(entry["id"]) == fid:
			return entry
	return PlayerDroplet.FISH_CATALOG[0]

# ==============================================================================
# 1. LUSH BASIN, SANDY SHELF & ANIMATED CAUSTIC / RIPPLE WATER SHADER
# ==============================================================================
func _build_basin_and_water() -> void:
	# Outer emerald Frutiger Aero meadow ring surrounding the lake
	var meadow := MeshInstance3D.new()
	var m_cyl := CylinderMesh.new()
	m_cyl.top_radius = LAKE_RADIUS + 46.0
	m_cyl.bottom_radius = LAKE_RADIUS + 58.0
	m_cyl.height = 5.0
	m_cyl.radial_segments = 48
	meadow.mesh = m_cyl
	var m_mat := StandardMaterial3D.new()
	m_mat.albedo_color = Color(0.24, 0.72, 0.34)
	m_mat.roughness = 0.82
	meadow.material_override = m_mat
	meadow.position = Vector3(0.0, -3.2, 0.0)
	meadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(meadow)

	# Warm sunlit sandy shoreline terrace ring
	var sand := MeshInstance3D.new()
	var s_torus := TorusMesh.new()
	s_torus.inner_radius = LAKE_RADIUS - 4.0
	s_torus.outer_radius = LAKE_RADIUS + 8.0
	s_torus.rings = 48
	s_torus.ring_segments = 16
	sand.mesh = s_torus
	var s_mat := StandardMaterial3D.new()
	s_mat.albedo_color = Color(0.92, 0.86, 0.66)
	s_mat.roughness = 0.76
	sand.material_override = s_mat
	sand.scale = Vector3(1.0, 0.32, 1.0)
	sand.position = Vector3(0.0, -0.55, 0.0)
	sand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(sand)

	# Luminous turquoise lakebed
	var floor_mi := MeshInstance3D.new()
	var f_cyl := CylinderMesh.new()
	f_cyl.top_radius = LAKE_RADIUS - 1.5
	f_cyl.bottom_radius = LAKE_RADIUS - 5.0
	f_cyl.height = 0.8
	f_cyl.radial_segments = 48
	floor_mi.mesh = f_cyl
	var f_mat := StandardMaterial3D.new()
	f_mat.albedo_color = Color(0.14, 0.68, 0.78)
	f_mat.emission_enabled = true
	f_mat.emission = Color(0.06, 0.38, 0.52)
	f_mat.emission_energy_multiplier = 0.42
	f_mat.roughness = 0.65
	floor_mi.material_override = f_mat
	floor_mi.position = Vector3(0.0, -3.8, 0.0)
	floor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(floor_mi)

	# Crystal turquoise water surface with animated caustics + concentric breach splash ripples!
	var water_mi := MeshInstance3D.new()
	var w_cyl := CylinderMesh.new()
	w_cyl.top_radius = LAKE_RADIUS + 0.5
	w_cyl.bottom_radius = LAKE_RADIUS + 0.5
	w_cyl.height = 0.08
	w_cyl.radial_segments = 48
	water_mi.mesh = w_cyl
	var w_sh := Shader.new()
	w_sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

uniform vec3 u_water_col = vec3(0.12, 0.84, 0.94);
uniform vec3 u_deep_col = vec3(0.04, 0.46, 0.68);
uniform vec3 u_ripple_pos = vec3(0.0);
uniform float u_ripple_t = 5.0;
uniform float u_glow_amp = 0.32;

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = v_world.xz;
	float t = TIME;
	float w1 = sin(p.x * 0.38 + t * 1.45) * cos(p.y * 0.34 - t * 1.15);
	float w2 = sin((p.x + p.y) * 0.24 - t * 1.85) * cos((p.x - p.y) * 0.28 + t * 1.35);
	float caustic = smoothstep(0.28, 0.95, 0.5 + 0.32 * w1 + 0.26 * w2);

	float r_center = length(p) / 56.0;
	vec3 col = mix(u_deep_col, u_water_col, clamp(0.35 + 0.55 * caustic + 0.25 * r_center, 0.0, 1.0));
	col += vec3(0.32, 0.96, 1.0) * caustic * 0.26;

	// Expanding concentric splash ripple ring when breaching/splashing!
	float d_rip = length(p - u_ripple_pos.xz);
	float rip_front = u_ripple_t * 14.0;
	float ring1 = exp(-pow(d_rip - rip_front, 2.0) * 0.55) * exp(-u_ripple_t * 1.35);
	float ring2 = exp(-pow(d_rip - max(0.0, rip_front - 3.6), 2.0) * 0.65) * exp(-u_ripple_t * 1.55) * 0.65;
	float rip = clamp(ring1 + ring2, 0.0, 1.0);
	col = mix(col, vec3(0.92, 1.0, 1.0), rip * 0.78);

	// Soft shoreline foam halo
	float foam = smoothstep(0.88, 0.99, r_center) * (0.55 + 0.45 * sin(atan(p.y, p.x) * 14.0 + t * 2.2));
	col = mix(col, vec3(0.94, 0.99, 1.0), foam * 0.55);

	ALBEDO = col;
	ROUGHNESS = 0.08;
	METALLIC = 0.14;
	EMISSION = col * u_glow_amp + vec3(0.45, 0.98, 1.0) * rip * 0.65;
	ALPHA = clamp(0.36 + foam * 0.35 + rip * 0.42 + caustic * 0.10, 0.28, 0.86);
}
"""
	_water_mat = ShaderMaterial.new()
	_water_mat.shader = w_sh
	water_mi.material_override = _water_mat
	water_mi.position = Vector3(0.0, 0.0, 0.0)
	water_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(water_mi)

# ==============================================================================
# 2. SHORELINE TREES, ROCKS, FLOWERS, STONE LAMPS & GLOWING LOTUS LILYPADS
# ==============================================================================
func _build_shoreline_nature() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 88141
	var sakura_ps := _load_scene("res://assets/models/sakura_tree.glb")
	var palm_ps := _load_scene("res://assets/models/palm_tree.glb")
	var palm_b_ps := _load_scene("res://assets/models/palm_tree_b.glb")
	var rock_ps := _load_scene("res://assets/models/stylized_rock_b.glb")
	var lamp_ps := _load_scene("res://assets/models/stone_lamp.glb")
	var flw_paths := [
		"res://assets/models/wildflowers_pink.glb",
		"res://assets/models/wildflowers_purple.glb",
		"res://assets/models/wildflowers_white.glb",
		"res://assets/models/wildflowers_yellow.glb",
	]
	var flw_scenes: Array[PackedScene] = []
	for fp in flw_paths:
		var ps := _load_scene(fp)
		if ps != null:
			flw_scenes.append(ps)

	# 26 lush trees + shoreline rocks + wildflower clusters around the rim (clear of waterfall & portals)
	for i in range(26):
		var ang: float = (float(i) / 26.0) * TAU
		# Keep north waterfall gap (-PI/2 +- 0.24) open for the cliff alcove
		var diff_n: float = absf(wrapf(ang - (-PI * 0.5), -PI, PI))
		if diff_n < 0.24:
			continue
		var rad: float = LAKE_RADIUS + rng.randf_range(5.5, 13.5)
		var pos := Vector3(cos(ang) * rad, -0.5, sin(ang) * rad)
		if sakura_ps != null and i % 2 == 0:
			var st := sakura_ps.instantiate() as Node3D
			st.position = pos
			st.scale = Vector3.ONE * rng.randf_range(1.15, 1.65)
			st.rotation = Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)
			_disable_shadows_recursive(st)
			_root.add_child(st)
		elif palm_ps != null:
			var chosen_p := palm_ps if (i % 4 == 1 or palm_b_ps == null) else palm_b_ps
			var pt := chosen_p.instantiate() as Node3D
			pt.position = pos
			pt.scale = Vector3.ONE * rng.randf_range(4.4, 6.2)
			pt.rotation = Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)
			_disable_shadows_recursive(pt)
			_root.add_child(pt)

		if rock_ps != null and i % 2 == 0:
			var rk := rock_ps.instantiate() as Node3D
			rk.position = Vector3(cos(ang + 0.09) * (LAKE_RADIUS + 2.0), -0.8, sin(ang + 0.09) * (LAKE_RADIUS + 2.0))
			rk.scale = Vector3.ONE * rng.randf_range(3.0, 5.2)
			rk.rotation = Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)
			_disable_shadows_recursive(rk)
			_root.add_child(rk)

		if not flw_scenes.is_empty():
			var fl := flw_scenes[i % flw_scenes.size()].instantiate() as Node3D
			fl.position = Vector3(cos(ang - 0.08) * (LAKE_RADIUS + 3.2), -0.45, sin(ang - 0.08) * (LAKE_RADIUS + 3.2))
			fl.scale = Vector3.ONE * rng.randf_range(3.4, 5.0)
			_disable_shadows_recursive(fl)
			_root.add_child(fl)

		# Glowing Japanese garden stone lamps around the shore (light up warmly in Sunset & Starlight!)
		if lamp_ps != null and i % 4 == 0:
			var lp := lamp_ps.instantiate() as Node3D
			var lpos := Vector3(cos(ang + 0.04) * (LAKE_RADIUS + 2.8), -0.4, sin(ang + 0.04) * (LAKE_RADIUS + 2.8))
			lp.position = lpos
			lp.scale = Vector3.ONE * 2.2
			lp.rotation = Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)
			_disable_shadows_recursive(lp)
			_root.add_child(lp)

			var orb := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 0.42
			sp.height = 0.84
			orb.mesh = sp
			var lmat := StandardMaterial3D.new()
			lmat.albedo_color = Color(1.0, 0.92, 0.65)
			lmat.emission_enabled = true
			lmat.emission = Color(1.0, 0.84, 0.42)
			lmat.emission_energy_multiplier = 0.5
			orb.material_override = lmat
			orb.position = lpos + Vector3(0.0, 2.35, 0.0)
			orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_root.add_child(orb)
			_lamp_mats.append(lmat)

	# 20 Floating Lilypads + Glowing Bioluminescent Lotus Flowers!
	var lily_ps := _load_scene("res://assets/models/cave/lilypad.glb")
	if lily_ps != null:
		var lotus_cols: Array[Color] = [
			Color(1.00, 0.56, 0.82),
			Color(0.56, 0.96, 1.00),
			Color(1.00, 0.86, 0.46),
			Color(0.76, 0.58, 1.00),
		]
		for i in range(20):
			var ang: float = (float(i) / 20.0) * TAU + rng.randf_range(-0.18, 0.18)
			var rad: float = rng.randf_range(16.0, 38.0)
			var holder := Node3D.new()
			holder.position = Vector3(cos(ang) * rad, 0.02, sin(ang) * rad)
			holder.rotation = Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)
			_root.add_child(holder)

			var pad := lily_ps.instantiate() as Node3D
			pad.scale = Vector3.ONE * rng.randf_range(2.8, 4.4)
			_disable_shadows_recursive(pad)
			holder.add_child(pad)

			# Add glowing lotus blossom on every 2nd lilypad (lights up brightly in Starlight mode!)
			if i % 2 == 0:
				var lcol: Color = lotus_cols[(i / 2) % lotus_cols.size()]
				var lmat := StandardMaterial3D.new()
				lmat.albedo_color = lcol
				lmat.emission_enabled = true
				lmat.emission = lcol
				lmat.emission_energy_multiplier = 0.55
				lmat.roughness = 0.35
				_lotus_mats.append(lmat)
				for p_idx in range(6):
					var petal := MeshInstance3D.new()
					var pm := SphereMesh.new()
					pm.radius = 0.34
					pm.height = 0.72
					petal.mesh = pm
					petal.material_override = lmat
					var pa: float = (float(p_idx) / 6.0) * TAU
					petal.position = Vector3(cos(pa) * 0.42, 0.32, sin(pa) * 0.42)
					petal.scale = Vector3(0.75, 0.42, 1.35)
					petal.rotation = Vector3(0.45, -pa + PI * 0.5, 0.0)
					petal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					holder.add_child(petal)
				var core := MeshInstance3D.new()
				var cm := SphereMesh.new()
				cm.radius = 0.24
				cm.height = 0.48
				core.mesh = cm
				core.material_override = lmat
				core.position = Vector3(0.0, 0.40, 0.0)
				core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				holder.add_child(core)

			_lilypads.append({
				"node": holder,
				"base_y": 0.02,
				"phase": rng.randf_range(0.0, TAU),
			})

# ==============================================================================
# 3. SHIMMERING WATERFALL ALCOVE (North Shore, z ≈ -52, swim right underneath!)
# ==============================================================================
func _build_waterfall_alcove() -> void:
	var alcove := Node3D.new()
	alcove.position = Vector3(0.0, 0.0, -52.5)
	_root.add_child(alcove)

	var rock_ps := _load_scene("res://assets/models/stylized_rock.glb")
	var cave_rk := _load_scene("res://assets/models/cave/cave_rock.glb")
	var use_rk := rock_ps if rock_ps != null else cave_rk

	# Sculpted cliff walls flanking left & right + overhanging top ledge (leaving wide open alcove underneath!)
	if use_rk != null:
		var placements: Array[Dictionary] = [
			{"p": Vector3(-13.5, 4.0, 0.5), "s": Vector3(7.5, 11.5, 7.0), "r": 0.4},
			{"p": Vector3(13.5, 4.0, 0.5), "s": Vector3(7.5, 11.5, 7.0), "r": -0.6},
			{"p": Vector3(-18.5, 1.5, 4.0), "s": Vector3(6.2, 7.5, 6.2), "r": 1.1},
			{"p": Vector3(18.5, 1.5, 4.0), "s": Vector3(6.2, 7.5, 6.2), "r": -1.2},
			{"p": Vector3(0.0, 14.5, -2.0), "s": Vector3(14.5, 4.8, 7.5), "r": 0.0},
			{"p": Vector3(0.0, 7.5, -8.5), "s": Vector3(14.0, 11.0, 5.5), "r": 0.2},
		]
		for pl in placements:
			var r := use_rk.instantiate() as Node3D
			r.position = pl["p"]
			r.scale = pl["s"]
			r.rotation = Vector3(0.0, float(pl["r"]), 0.0)
			_disable_shadows_recursive(r)
			alcove.add_child(r)

	# Shimmering animated waterfall curtain (plane curved cleanly forward so you can swim behind/under it!)
	var wf_mi := MeshInstance3D.new()
	var wf_plane := PlaneMesh.new()
	wf_plane.size = Vector2(15.5, 15.5)
	wf_plane.subdivide_width = 8
	wf_plane.subdivide_depth = 8
	wf_mi.mesh = wf_plane
	wf_mi.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	wf_mi.position = Vector3(0.0, 7.2, 2.2)

	var wf_sh := Shader.new()
	wf_sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;

uniform float u_glow = 0.45;

void fragment() {
	vec2 uv = UV;
	float t = TIME * 1.45;
	float s1 = sin(uv.x * 26.0 + sin(uv.y * 8.0 - t * 2.4)) * 0.5 + 0.5;
	float s2 = sin(uv.x * 48.0 - uv.y * 12.0 + t * 3.8) * 0.5 + 0.5;
	float foam_top = smoothstep(0.18, 0.0, uv.y);
	float foam_bot = smoothstep(0.76, 1.0, uv.y);
	float edge_fade = smoothstep(0.0, 0.14, uv.x) * smoothstep(1.0, 0.86, uv.x);
	float streak = clamp(s1 * 0.6 + s2 * 0.4 + foam_top * 0.7 + foam_bot * 0.8, 0.0, 1.0);
	vec3 col = mix(vec3(0.16, 0.82, 0.98), vec3(0.92, 0.99, 1.0), streak * 0.75);
	ALBEDO = col;
	EMISSION = col * u_glow;
	ROUGHNESS = 0.12;
	ALPHA = clamp((0.44 + streak * 0.42) * edge_fade, 0.0, 0.88);
}
"""
	_waterfall_mat = ShaderMaterial.new()
	_waterfall_mat.shader = wf_sh
	wf_mi.material_override = _waterfall_mat
	wf_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	alcove.add_child(wf_mi)

	# Continuous shimmering waterfall plunge mist (CPUParticles3D, mobile-friendly!)
	var mist := CPUParticles3D.new()
	mist.amount = 28
	mist.lifetime = 1.6
	mist.emitting = true
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	mist.emission_box_extents = Vector3(7.2, 0.4, 1.2)
	mist.direction = Vector3(0.0, 1.0, 0.45)
	mist.spread = 38.0
	mist.initial_velocity_min = 1.8
	mist.initial_velocity_max = 4.2
	mist.gravity = Vector3(0.0, -1.6, 0.0)
	mist.scale_amount_min = 0.55
	mist.scale_amount_max = 1.35
	var m_sp := SphereMesh.new()
	m_sp.radius = 0.45
	m_sp.height = 0.9
	m_sp.radial_segments = 8
	m_sp.rings = 4
	var mist_mat := StandardMaterial3D.new()
	mist_mat.albedo_color = Color(0.86, 0.99, 1.0, 0.42)
	mist_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist_mat.emission_enabled = true
	mist_mat.emission = Color(0.55, 0.95, 1.0)
	mist_mat.emission_energy_multiplier = 0.45
	m_sp.material = mist_mat
	mist.mesh = m_sp
	mist.position = Vector3(0.0, 0.35, 2.8)
	alcove.add_child(mist)

# ==============================================================================
# 4. SUNKEN AQUA-GLASS ARCH, GLOWING CORAL NOOK & UNDERWATER SUNBEAMS
# ==============================================================================
func _build_sunken_glass_arch() -> void:
	var arch_root := Node3D.new()
	arch_root.position = Vector3(0.0, 0.0, -15.0)
	_root.add_child(arch_root)

	# Crystal-clear Frutiger Aero aqua-glass archway rising out of the water and curving down to the lakebed!
	var arch_mi := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 6.6
	torus.outer_radius = 8.0
	torus.rings = 40
	torus.ring_segments = 16
	arch_mi.mesh = torus
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.32, 0.94, 1.0, 0.42)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.roughness = 0.06
	glass_mat.metallic = 0.18
	glass_mat.emission_enabled = true
	glass_mat.emission = Color(0.18, 0.84, 1.0)
	glass_mat.emission_energy_multiplier = 0.65
	glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	arch_mi.material_override = glass_mat
	arch_mi.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	arch_mi.position = Vector3(0.0, -0.6, 0.0)
	arch_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arch_root.add_child(arch_mi)
	_coral_mats.append(glass_mat)

	# Real 3D Coral Reef + Seashell + Nautilus nook nestled right beneath the glass arch!
	var coral_ps := _load_scene("res://assets/models/coral_reef.glb")
	var shell_ps := _load_scene("res://assets/models/seashell.glb")
	var naut_ps := _load_scene("res://assets/models/nautilus.glb")
	var coral_offsets: Array[Vector3] = [
		Vector3(-6.8, -3.5, 1.2),
		Vector3(6.8, -3.5, -1.0),
		Vector3(-4.2, -3.5, -3.8),
		Vector3(4.5, -3.5, 3.6),
	]
	var coral_tints: Array[Color] = [
		Color(1.00, 0.42, 0.76),
		Color(0.24, 0.96, 0.88),
		Color(1.00, 0.74, 0.32),
		Color(0.68, 0.48, 1.00),
	]
	if coral_ps != null:
		for i in range(coral_offsets.size()):
			var cr := coral_ps.instantiate() as Node3D
			cr.position = coral_offsets[i]
			cr.scale = Vector3.ONE * (2.6 + float(i % 2) * 0.8)
			cr.rotation = Vector3(0.0, float(i) * 1.4, 0.0)
			_disable_shadows_recursive(cr)
			var cmat := StandardMaterial3D.new()
			cmat.albedo_color = coral_tints[i]
			cmat.emission_enabled = true
			cmat.emission = coral_tints[i]
			cmat.emission_energy_multiplier = 0.32
			cmat.roughness = 0.45
			_apply_mat_recursive(cr, cmat)
			_coral_mats.append(cmat)
			arch_root.add_child(cr)

	if shell_ps != null:
		var sh := shell_ps.instantiate() as Node3D
		sh.position = Vector3(-2.4, -3.4, 2.2)
		sh.scale = Vector3.ONE * 2.2
		_disable_shadows_recursive(sh)
		arch_root.add_child(sh)
	if naut_ps != null:
		var na := naut_ps.instantiate() as Node3D
		na.position = Vector3(2.8, -3.4, -2.0)
		na.scale = Vector3.ONE * 2.0
		_disable_shadows_recursive(na)
		arch_root.add_child(na)

	# 5 Soft Slanted Volumetric-Style Underwater Sunbeams (god-rays streaming through the glass arch!)
	var ray_positions: Array[Vector3] = [
		Vector3(-4.2, 3.5, -1.0),
		Vector3(-1.4, 4.2, 0.8),
		Vector3(1.6, 4.0, -0.6),
		Vector3(4.2, 3.6, 1.2),
		Vector3(0.0, 4.8, -2.4),
	]
	for rp in ray_positions:
		var ray := MeshInstance3D.new()
		var rcyl := CylinderMesh.new()
		rcyl.top_radius = 0.65
		rcyl.bottom_radius = 2.45
		rcyl.height = 16.5
		rcyl.radial_segments = 14
		ray.mesh = rcyl
		var rsh := Shader.new()
		rsh.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;
uniform vec4 u_col = vec4(0.55, 0.96, 1.0, 0.055);
void fragment() {
	float v_fade = smoothstep(0.0, 0.28, UV.y) * smoothstep(1.0, 0.68, UV.y);
	float edge = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.4);
	ALBEDO = u_col.rgb;
	ALPHA = u_col.a * v_fade * edge;
}
"""
		var rmat := ShaderMaterial.new()
		rmat.shader = rsh
		ray.material_override = rmat
		ray.position = rp
		ray.rotation = Vector3(0.18, 0.0, -0.24)
		ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arch_root.add_child(ray)
		_sunbeam_mats.append(rmat)

# ==============================================================================
# 5. UNDERWATER BUBBLE GEYSERS (4 launching streams across the lake!)
# ==============================================================================
func _build_bubble_geysers() -> void:
	var g_positions: Array[Vector3] = [
		Vector3(-21.0, 0.0, -6.0),
		Vector3(21.0, 0.0, -6.0),
		Vector3(-17.0, 0.0, 20.0),
		Vector3(17.0, 0.0, 20.0),
	]
	for gp in g_positions:
		var gnode := Node3D.new()
		gnode.position = gp
		_root.add_child(gnode)

		# Glowing vent ring on the lakebed
		var vent := MeshInstance3D.new()
		var vt := TorusMesh.new()
		vt.inner_radius = 1.6
		vt.outer_radius = 2.5
		vt.rings = 20
		vt.ring_segments = 10
		vent.mesh = vt
		var vmat := StandardMaterial3D.new()
		vmat.albedo_color = Color(0.28, 0.96, 1.0)
		vmat.emission_enabled = true
		vmat.emission = Color(0.20, 0.92, 1.0)
		vmat.emission_energy_multiplier = 0.85
		vent.material_override = vmat
		vent.position = Vector3(0.0, -3.4, 0.0)
		vent.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gnode.add_child(vent)
		_coral_mats.append(vmat)

		# Rising translucent bubble-column glow
		var col_mi := MeshInstance3D.new()
		var cc := CylinderMesh.new()
		cc.top_radius = 2.4
		cc.bottom_radius = 1.4
		cc.height = 4.2
		cc.radial_segments = 16
		col_mi.mesh = cc
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = Color(0.45, 0.98, 1.0, 0.18)
		cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		col_mi.material_override = cmat
		col_mi.position = Vector3(0.0, -1.6, 0.0)
		col_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gnode.add_child(col_mi)

		# Rising glowing bubbles CPUParticles3D
		var bp := CPUParticles3D.new()
		bp.amount = 22
		bp.lifetime = 1.4
		bp.emitting = true
		bp.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		bp.emission_sphere_radius = 1.4
		bp.direction = Vector3(0.0, 1.0, 0.0)
		bp.spread = 16.0
		bp.initial_velocity_min = 4.5
		bp.initial_velocity_max = 8.2
		bp.gravity = Vector3(0.0, 1.2, 0.0)
		bp.scale_amount_min = 0.28
		bp.scale_amount_max = 0.65
		var bsp := SphereMesh.new()
		bsp.radius = 0.36
		bsp.height = 0.72
		bsp.radial_segments = 8
		bsp.rings = 4
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(0.84, 0.99, 1.0, 0.72)
		bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bmat.emission_enabled = true
		bmat.emission = Color(0.42, 0.98, 1.0)
		bmat.emission_energy_multiplier = 0.9
		bsp.material = bmat
		bp.mesh = bsp
		bp.position = Vector3(0.0, -3.2, 0.0)
		gnode.add_child(bp)

		_geysers.append({"pos": gp, "node": gnode})

# ==============================================================================
# 6. 7 GLOWING PLAYABLE BIOME PORTALS AROUND THE SHORE
# ==============================================================================
func _build_biome_portals() -> void:
	var rad: float = 45.5
	for pd in PORTAL_DEFS:
		var ang: float = float(pd["ang"]) + PI * 0.5
		var b_idx: int = int(pd["idx"])
		var b_name: String = str(pd["name"])
		var col: Color = pd["col"] as Color

		var pnode := Node3D.new()
		var ppos := Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
		pnode.position = ppos
		# Face inward toward lake center!
		pnode.look_at_from_position(ppos, Vector3(0.0, 0.0, 0.0), Vector3.UP)
		_root.add_child(pnode)

		# Glowing glossy aqua-glass portal ring arch
		var ring_mi := MeshInstance3D.new()
		var rt := TorusMesh.new()
		rt.inner_radius = 3.8
		rt.outer_radius = 4.65
		rt.rings = 32
		rt.ring_segments = 14
		ring_mi.mesh = rt
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = col.lightened(0.25)
		rmat.roughness = 0.08
		rmat.metallic = 0.25
		rmat.emission_enabled = true
		rmat.emission = col
		rmat.emission_energy_multiplier = 1.15
		ring_mi.material_override = rmat
		ring_mi.rotation = Vector3(PI * 0.5, 0.0, 0.0)
		ring_mi.position = Vector3(0.0, 3.6, 0.0)
		ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pnode.add_child(ring_mi)

		# Swirling translucent water-curtain portal interior disc
		var disc_mi := MeshInstance3D.new()
		var dc := CylinderMesh.new()
		dc.top_radius = 3.85
		dc.bottom_radius = 3.85
		dc.height = 0.14
		dc.radial_segments = 28
		disc_mi.mesh = dc
		var dmat := StandardMaterial3D.new()
		dmat.albedo_color = Color(col.r, col.g, col.b, 0.34)
		dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		dmat.emission_enabled = true
		dmat.emission = col
		dmat.emission_energy_multiplier = 0.95
		dmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		disc_mi.material_override = dmat
		disc_mi.rotation = Vector3(PI * 0.5, 0.0, 0.0)
		disc_mi.position = Vector3(0.0, 3.6, 0.0)
		disc_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pnode.add_child(disc_mi)

		# Crisp floating 3D Biome Name Label above the portal arch!
		var lbl := Label3D.new()
		lbl.text = b_name
		lbl.font_size = 54
		lbl.outline_size = 14
		lbl.modulate = Color(1.0, 1.0, 1.0)
		lbl.outline_modulate = Color(0.02, 0.16, 0.32, 0.95)
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.position = Vector3(0.0, 9.2, 0.0)
		pnode.add_child(lbl)

		# Gentle rising sparkle motes
		var sp := CPUParticles3D.new()
		sp.amount = 12
		sp.lifetime = 1.6
		sp.emitting = true
		sp.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		sp.emission_ring_radius = 3.9
		sp.emission_ring_inner_radius = 3.4
		sp.emission_ring_height = 0.5
		sp.direction = Vector3(0.0, 1.0, 0.0)
		sp.spread = 22.0
		sp.initial_velocity_min = 1.2
		sp.initial_velocity_max = 2.6
		sp.gravity = Vector3(0.0, 0.4, 0.0)
		var sm := SphereMesh.new()
		sm.radius = 0.22
		sm.height = 0.44
		sm.radial_segments = 6
		sm.rings = 4
		sm.material = rmat
		sp.mesh = sm
		sp.position = Vector3(0.0, 2.2, 0.0)
		pnode.add_child(sp)

		_portals.append({
			"idx": b_idx,
			"name": b_name,
			"pos": ppos,
			"node": pnode,
			"ring_mat": rmat,
			"disc_mat": dmat,
		})

# ==============================================================================
# 7. MUSICAL GLASS WATER-CHIMES (7 floating pentatonic chime orbs!)
# ==============================================================================
func _build_musical_chimes() -> void:
	var chime_cols: Array[Color] = [
		Color(0.32, 0.96, 1.00),
		Color(0.42, 1.00, 0.78),
		Color(0.62, 0.92, 1.00),
		Color(0.96, 0.88, 0.42),
		Color(1.00, 0.62, 0.86),
		Color(0.74, 0.64, 1.00),
		Color(0.38, 0.98, 0.96),
	]
	for i in range(7):
		var ang: float = lerpf(-1.25, 1.25, float(i) / 6.0) + PI * 0.5
		var rad: float = 28.0 + sin(float(i) * 1.1) * 4.5
		var base_p := Vector3(cos(ang) * rad, 1.35, sin(ang) * rad)

		var holder := Node3D.new()
		holder.position = base_p
		_root.add_child(holder)

		var col: Color = chime_cols[i]
		# Translucent outer glass sphere
		var orb := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 1.05
		sp.height = 2.10
		orb.mesh = sp
		var omat := StandardMaterial3D.new()
		omat.albedo_color = Color(col.r, col.g, col.b, 0.48)
		omat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		omat.roughness = 0.06
		omat.metallic = 0.16
		omat.emission_enabled = true
		omat.emission = col
		omat.emission_energy_multiplier = 0.85
		orb.material_override = omat
		orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(orb)

		# Luminous inner crystalline core
		var core := MeshInstance3D.new()
		var csp := SphereMesh.new()
		csp.radius = 0.44
		csp.height = 0.88
		core.mesh = csp
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = Color(1.0, 1.0, 1.0)
		cmat.emission_enabled = true
		cmat.emission = col.lightened(0.35)
		cmat.emission_energy_multiplier = 1.4
		core.material_override = cmat
		core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(core)

		# Horizontal halo ring
		var halo := MeshInstance3D.new()
		var ht := TorusMesh.new()
		ht.inner_radius = 1.25
		ht.outer_radius = 1.42
		ht.rings = 24
		ht.ring_segments = 8
		halo.mesh = ht
		halo.material_override = cmat
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(halo)

		_chimes.append({
			"idx": i,
			"node": holder,
			"halo": halo,
			"base": base_p,
			"mat": omat,
			"core_mat": cmat,
			"pulse": 0.0,
			"cd": 0.0,
		})

# ==============================================================================
# 8. FLOATING POND BEACH BALL (Real 3D .glb toy you can nose-boop!)
# ==============================================================================
func _build_beachball() -> void:
	_beachball_pos = Vector3(11.0, 0.85, 7.0)
	_beachball_vel = Vector3.ZERO
	var bb_ps := _load_scene("res://assets/models/setpiece_beachball.glb")
	_beachball = Node3D.new()
	_beachball.position = _beachball_pos
	_root.add_child(_beachball)
	if bb_ps != null:
		var inst := bb_ps.instantiate() as Node3D
		inst.scale = Vector3.ONE * 2.2
		_disable_shadows_recursive(inst)
		_beachball.add_child(inst)
	else:
		var sp_mi := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 1.4
		sp.height = 2.8
		sp_mi.mesh = sp
		_beachball.add_child(sp_mi)

# ==============================================================================
# 9. ALL 10 DISTINCT 3D FISH SPECIES SWIMMING + FOLLOW-ME SCHOOL
# ==============================================================================
func _build_npc_fish_school() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99141
	var idx: int = 0
	for entry in PlayerDroplet.FISH_CATALOG:
		var fid: String = str(entry["id"])
		if fid == _current_player_fish:
			continue
		var built_fish: Dictionary = PlayerDroplet.instantiate_fish_model(fid, 2.65)
		var fnode := built_fish["node"] as Node3D
		if fnode == null:
			continue
		var orbit_r: float = rng.randf_range(11.0, 32.0)
		var orbit_ang: float = (float(idx) / 9.0) * TAU
		var orbit_spd: float = rng.randf_range(0.18, 0.34) * (1.0 if idx % 2 == 0 else -1.0)
		var depth_y: float = rng.randf_range(-0.35, -0.05)
		fnode.position = Vector3(cos(orbit_ang) * orbit_r, depth_y, sin(orbit_ang) * orbit_r)
		_root.add_child(fnode)
		_npc_fish.append({
			"id": fid,
			"entry": entry,
			"node": fnode,
			"radius": orbit_r,
			"angle": orbit_ang,
			"speed": orbit_spd,
			"y": depth_y,
			"bob_phase": rng.randf_range(0.0, TAU),
			"following": false,
			"cooldown": 2.5,
		})
		idx += 1

func _build_starlight_lights() -> void:
	var l_specs: Array[Dictionary] = [
		{"p": Vector3(0.0, 4.0, -15.0), "c": Color(0.28, 0.96, 1.0), "r": 36.0},
		{"p": Vector3(0.0, 6.0, -48.0), "c": Color(0.38, 0.92, 1.0), "r": 32.0},
		{"p": Vector3(-22.0, 3.0, 14.0), "c": Color(0.95, 0.56, 0.90), "r": 30.0},
		{"p": Vector3(22.0, 3.0, 14.0), "c": Color(0.45, 0.96, 0.84), "r": 30.0},
	]
	for ls in l_specs:
		var ol := OmniLight3D.new()
		ol.shadow_enabled = false
		ol.light_color = ls["c"] as Color
		ol.omni_range = float(ls["r"])
		ol.light_energy = 0.0
		ol.position = ls["p"] as Vector3
		_root.add_child(ol)
		_starlight_lights.append(ol)

# ==============================================================================
# PER-FRAME SIMULATION, MOOD LIGHTING & INTERACTIONS
# ==============================================================================
func update_hub(dt: float, player_pos: Vector3, player_vel: Vector3, player_yaw: float, popup_open: bool, env: Environment, sky_mat: ShaderMaterial, sun: DirectionalLight3D) -> void:
	if not built:
		return
	_time += dt
	_ripple_t = minf(6.0, _ripple_t + dt)
	if _portal_cd > 0.0:
		_portal_cd = maxf(0.0, _portal_cd - dt)
	if _geyser_cd > 0.0:
		_geyser_cd = maxf(0.0, _geyser_cd - dt)
	if _beachball_cd > 0.0:
		_beachball_cd = maxf(0.0, _beachball_cd - dt)

	var local_p: Vector3 = player_pos - global_position
	_update_mood_visuals(dt, env, sky_mat, sun)

	if _water_mat != null:
		_water_mat.set_shader_parameter("u_ripple_pos", _ripple_pos)
		_water_mat.set_shader_parameter("u_ripple_t", _ripple_t)

	# Gentle lilypad bobbing
	for lp in _lilypads:
		var n := lp["node"] as Node3D
		if is_instance_valid(n):
			n.position.y = float(lp["base_y"]) + sin(_time * 1.6 + float(lp["phase"])) * 0.06

	# 1. NPC Fish wandering + Follow-Me School + Bump-to-Discover!
	var follow_rank: int = 0
	var fwd := Vector3(-sin(player_yaw), 0.0, -cos(player_yaw)).normalized()
	var right_v := Vector3(cos(player_yaw), 0.0, -sin(player_yaw)).normalized()
	for f in _npc_fish:
		var fn := f["node"] as Node3D
		if not is_instance_valid(fn):
			continue
		var cd: float = maxf(0.0, float(f["cooldown"]) - dt)
		f["cooldown"] = cd

		if bool(f["following"]):
			follow_rank += 1
			var row: int = (follow_rank + 1) / 2
			var side: float = -1.0 if (follow_rank % 2 == 1) else 1.0
			var target_p: Vector3 = (
				local_p
				- fwd * (4.2 + float(row) * 3.1)
				+ right_v * (side * (2.2 + float(row) * 1.35))
			)
			target_p.y = clampf(local_p.y - 0.15, -1.2, -0.05) + sin(_time * 2.6 + float(f["bob_phase"])) * 0.16
			var prev_p: Vector3 = fn.position
			fn.position = fn.position.lerp(target_p, minf(1.0, dt * 3.8))
			var move_d: Vector3 = fn.position - prev_p
			if move_d.length_squared() > 0.0001:
				var tyaw: float = atan2(-move_d.x, -move_d.z)
				fn.rotation.y = lerp_angle(fn.rotation.y, tyaw, minf(1.0, dt * 7.5))
		else:
			f["angle"] = float(f["angle"]) + float(f["speed"]) * dt
			var ang: float = float(f["angle"])
			var r: float = float(f["radius"])
			var px: float = cos(ang) * r
			var pz: float = sin(ang) * r
			var py: float = float(f["y"]) + sin(_time * 2.2 + float(f["bob_phase"])) * 0.18
			fn.position = Vector3(px, py, pz)
			var tx: float = -sin(ang) * signf(float(f["speed"]))
			var tz: float = cos(ang) * signf(float(f["speed"]))
			fn.rotation.y = atan2(-tx, -tz)

		# Bump-to-discover check!
		if not popup_open and cd <= 0.0:
			var dist_sq: float = Vector2(local_p.x - fn.position.x, local_p.z - fn.position.z).length_squared()
			if dist_sq <= 3.8 * 3.8 and absf(local_p.y - fn.position.y) < 3.2:
				f["cooldown"] = 4.5
				fish_bumped.emit(f["entry"] as Dictionary)

	# 2. 7 Biome Portals proximity check
	if not popup_open and _portal_cd <= 0.0:
		for pt in _portals:
			var ppos: Vector3 = pt["pos"] as Vector3
			var d_xz: float = Vector2(local_p.x - ppos.x, local_p.z - ppos.z).length()
			if d_xz < 4.9 and local_p.y < 7.5:
				_portal_cd = 2.0
				portal_entered.emit(int(pt["idx"]))
				break

	# 3. 4 Underwater Bubble Geysers launch check
	if not popup_open and _geyser_cd <= 0.0 and local_p.y < 1.8:
		for g in _geysers:
			var gp: Vector3 = g["pos"] as Vector3
			var d_xz: float = Vector2(local_p.x - gp.x, local_p.z - gp.z).length()
			if d_xz < 4.2:
				_geyser_cd = 1.6
				trigger_water_ripple(global_position + gp)
				geyser_triggered.emit(global_position + gp)
				break

	# 4. 7 Musical Glass Water-Chimes
	for ch in _chimes:
		var cn := ch["node"] as Node3D
		if not is_instance_valid(cn):
			continue
		var c_cd: float = maxf(0.0, float(ch["cd"]) - dt)
		ch["cd"] = c_cd
		var pulse: float = maxf(0.0, float(ch["pulse"]) - dt * 2.2)
		ch["pulse"] = pulse
		var bp: Vector3 = ch["base"] as Vector3
		cn.position = bp + Vector3(0.0, sin(_time * 2.1 + float(ch["idx"]) * 0.9) * 0.24, 0.0)
		cn.rotation.y += dt * (0.8 + pulse * 3.5)
		var halo := ch["halo"] as MeshInstance3D
		if is_instance_valid(halo):
			var hs: float = 1.0 + pulse * 0.65
			halo.scale = Vector3(hs, hs, hs)
		var cmat := ch["core_mat"] as StandardMaterial3D
		if cmat != null:
			cmat.emission_energy_multiplier = 1.3 + _starlight_blend * 1.4 + pulse * 3.2
		if not popup_open and c_cd <= 0.0:
			var d_ch: float = local_p.distance_to(cn.position)
			if d_ch < 3.6:
				ch["cd"] = 1.25
				ch["pulse"] = 1.0
				chime_triggered.emit(int(ch["idx"]))

	# 5. Floating Pond Beach Ball nose-boop physics!
	if _beachball != null and is_instance_valid(_beachball):
		var d_bb: Vector2 = Vector2(_beachball_pos.x - local_p.x, _beachball_pos.z - local_p.z)
		if not popup_open and _beachball_cd <= 0.0 and d_bb.length() < 3.3 and absf(local_p.y - _beachball_pos.y) < 3.0:
			var push_dir: Vector2 = d_bb.normalized() if d_bb.length() > 0.05 else Vector2(fwd.x, fwd.z)
			var boost: float = maxf(10.5, Vector2(player_vel.x, player_vel.z).length() * 1.35)
			_beachball_vel = Vector3(push_dir.x * boost, 6.2, push_dir.y * boost)
			_beachball_cd = 0.45
			trigger_water_ripple(global_position + _beachball_pos)
			beachball_booped.emit()

		_beachball_vel.y -= 16.0 * dt
		_beachball_pos += _beachball_vel * dt
		if _beachball_pos.y <= 0.85:
			_beachball_pos.y = 0.85
			if _beachball_vel.y < -2.2:
				_beachball_vel.y = -_beachball_vel.y * 0.48
			else:
				_beachball_vel.y = 0.0
			_beachball_vel.x *= maxf(0.0, 1.0 - dt * 1.35)
			_beachball_vel.z *= maxf(0.0, 1.0 - dt * 1.35)
		var bb_rad: float = Vector2(_beachball_pos.x, _beachball_pos.z).length()
		if bb_rad > SHORE_SWIM_LIMIT - 2.0:
			var inward: Vector2 = -Vector2(_beachball_pos.x, _beachball_pos.z).normalized()
			_beachball_pos.x = -inward.x * (SHORE_SWIM_LIMIT - 2.0)
			_beachball_pos.z = -inward.y * (SHORE_SWIM_LIMIT - 2.0)
			_beachball_vel.x = inward.x * absf(_beachball_vel.x) * 0.75
			_beachball_vel.z = inward.y * absf(_beachball_vel.z) * 0.75
		_beachball.position = _beachball_pos + Vector3(0.0, sin(_time * 2.4) * 0.14, 0.0)
		_beachball.rotation.x += _beachball_vel.z * dt * 0.42
		_beachball.rotation.z -= _beachball_vel.x * dt * 0.42

func _update_mood_visuals(dt: float, env: Environment, sky_mat: ShaderMaterial, sun: DirectionalLight3D) -> void:
	var target_sunset: float = 1.0 if mood_idx == 1 else 0.0
	var target_star: float = 1.0 if mood_idx == 2 else 0.0
	var rate: float = minf(1.0, dt * 8.0)
	_sunset_blend = lerpf(_sunset_blend, target_sunset, rate)
	_starlight_blend = lerpf(_starlight_blend, target_star, rate)

	# 3 lush Frutiger Aero mood palettes: Noon, Golden Sakura Sunset, Bioluminescent Starlight!
	var sky_top := Color(0.06, 0.56, 0.98).lerp(Color(0.32, 0.24, 0.62), _sunset_blend).lerp(Color(0.02, 0.04, 0.16), _starlight_blend)
	var sky_hor := Color(0.68, 0.96, 1.00).lerp(Color(1.00, 0.64, 0.42), _sunset_blend).lerp(Color(0.08, 0.22, 0.42), _starlight_blend)
	var gnd_hor := Color(0.28, 0.78, 0.90).lerp(Color(0.92, 0.54, 0.46), _sunset_blend).lerp(Color(0.04, 0.14, 0.26), _starlight_blend)
	var fog_col := Color(0.72, 0.96, 1.00).lerp(Color(1.00, 0.72, 0.54), _sunset_blend).lerp(Color(0.06, 0.16, 0.32), _starlight_blend)
	var amb_col := Color(0.76, 0.94, 1.00).lerp(Color(1.00, 0.78, 0.68), _sunset_blend).lerp(Color(0.24, 0.42, 0.72), _starlight_blend)
	var amb_e: float = lerpf(lerpf(0.66, 0.62, _sunset_blend), 0.45, _starlight_blend)

	if sky_mat != null:
		var mid_sky: Color = sky_top.lerp(sky_hor, 0.55)
		sky_mat.set_shader_parameter("zenith_color", sky_top)
		sky_mat.set_shader_parameter("mid_sky_color", mid_sky)
		sky_mat.set_shader_parameter("horizon_color", sky_hor)
		sky_mat.set_shader_parameter("ground_bounce", gnd_hor)
	if env != null:
		env.ambient_light_color = amb_col
		env.ambient_light_energy = amb_e
		env.fog_light_color = fog_col
		env.fog_depth_begin = 95.0
		env.fog_depth_end = 260.0
	if sun != null:
		sun.light_color = Color(1.0, 0.98, 0.92).lerp(Color(1.0, 0.74, 0.46), _sunset_blend).lerp(Color(0.56, 0.76, 1.0), _starlight_blend)
		sun.light_energy = lerpf(lerpf(1.12, 1.05, _sunset_blend), 0.55, _starlight_blend)

	if _water_mat != null:
		var wc := Color(0.06, 0.72, 0.88).lerp(Color(0.24, 0.62, 0.80), _sunset_blend).lerp(Color(0.06, 0.46, 0.72), _starlight_blend)
		var dc := Color(0.02, 0.36, 0.62).lerp(Color(0.14, 0.28, 0.52), _sunset_blend).lerp(Color(0.02, 0.14, 0.34), _starlight_blend)
		_water_mat.set_shader_parameter("u_water_col", Vector3(wc.r, wc.g, wc.b))
		_water_mat.set_shader_parameter("u_deep_col", Vector3(dc.r, dc.g, dc.b))
		_water_mat.set_shader_parameter("u_glow_amp", lerpf(0.14, 0.68, _starlight_blend))
	if _waterfall_mat != null:
		_waterfall_mat.set_shader_parameter("u_glow", lerpf(0.22, 0.85, _starlight_blend))

	# Ramp up bioluminescent glow in Starlight mode on lotus flowers, stone lamps, coral, portals & sunbeams!
	var lotus_e: float = lerpf(lerpf(0.55, 0.95, _sunset_blend), 2.45, _starlight_blend)
	for lm in _lotus_mats:
		lm.emission_energy_multiplier = lotus_e
	var lamp_e: float = lerpf(lerpf(0.50, 1.65, _sunset_blend), 2.85, _starlight_blend)
	for lmp in _lamp_mats:
		lmp.emission_energy_multiplier = lamp_e
	var coral_e: float = lerpf(lerpf(0.42, 0.72, _sunset_blend), 1.95, _starlight_blend)
	for cm in _coral_mats:
		cm.emission_energy_multiplier = coral_e
	for pt in _portals:
		var rmat := pt["ring_mat"] as StandardMaterial3D
		var dmat := pt["disc_mat"] as StandardMaterial3D
		if rmat != null:
			rmat.emission_energy_multiplier = lerpf(1.15, 2.55, _starlight_blend)
		if dmat != null:
			dmat.emission_energy_multiplier = lerpf(0.95, 2.05, _starlight_blend)
	for rm in _sunbeam_mats:
		var base_c := Color(0.62, 0.96, 1.0, 0.065).lerp(Color(1.0, 0.80, 0.52, 0.085), _sunset_blend).lerp(Color(0.36, 0.90, 1.0, 0.11), _starlight_blend)
		rm.set_shader_parameter("u_col", base_c)
	for ol in _starlight_lights:
		ol.light_energy = _starlight_blend * 3.8 + _sunset_blend * 0.9

func _apply_mat_recursive(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in node.get_children():
		_apply_mat_recursive(c, mat)

func _disable_shadows_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.mesh != null and mi.material_override == null:
			for si in range(mi.mesh.get_surface_count()):
				if mi.get_active_material(si) == null:
					var fm := StandardMaterial3D.new()
					fm.albedo_color = Color(0.75, 0.85, 0.90)
					mi.set_surface_override_material(si, fm)
	for c in node.get_children():
		_disable_shadows_recursive(c)
