extends Node3D

const GRAVITY: float = 24.0
const JUMP_V: float = 12.2
const SLAM_GRAVITY_MULT: float = 9.8
const SLAM_DOWN_V: float = -88.0
const SLAM_INITIAL_KICK: float = -34.0
const DASH_BOOST: float = 9.78
const DASH_COOLDOWN: float = 2.5
const STEER_MAX_LAT: float = 33.0
const GROUND_FRICTION: float = 0.036
const AIR_DRAG: float = 0.005
const MIN_SPEED: float = 11.9
const PERFECT_BOOST: float = 12.32
const PERFECT_ANGLE_DEG: float = 20.0
const GOOD_ANGLE_DEG: float = 36.0
const MAX_CREST_LAUNCH_VY: float = 24.5
const BASE__max_hp: int = 1
const SETTINGS_PATH: String = "user://falldash_settings.cfg"
const SKIM_MIN_SPEED_KMH: float = 102.0

var course: TerrainCourse
var finale: CavernFinale
const SanctuaryHubScript = preload("res://scripts/sanctuary_hub.gd")
var sanctuary: SanctuaryHub
var _sanctuary_yaw: float = 0.0
var _sanctuary_pitch: float = 0.0
var _sanctuary_bank: float = 0.0
var _sanctuary_speed: float = 0.0
var _sanctuary_vy: float = 0.0
var _sanctuary_airborne: bool = false
var _sanctuary_breach_cd: float = 0.0
var _sanctuary_mood: int = 0
var _sanctuary_cam_yaw: float = 0.0
var _loading_timer: float = 0.0
var _loading_built: bool = false
var _spiral_u: float = 0.0
var _cam_roll: float = 0.0
var _finale_victory_t: float = 0.0
var _finale_ramp_cd: float = 0.0
var skyline: EcoSkyline
var droplet: PlayerDroplet
var audio: AudioManager
var hud: GameHUD
var cam: Camera3D
var _env: Environment
var _sky_mat: ShaderMaterial
var _sun: DirectionalLight3D
var _next_gate_d: float = TerrainCourse.ZONE_LEN
var _last_biome_idx: int = -1

const BIOME_TRANS_HALF: float = 130.0
const BIOMES: Array[Dictionary] = [
	{
		"name": "AERO MEADOW",
		"cliff_light": Color(0.76, 0.72, 0.60),
		"cliff_dark": Color(0.38, 0.40, 0.37),
		"grass_crest": Color(0.28, 0.52, 0.17),
		"grass_mid": Color(0.16, 0.42, 0.15),
		"grass_deep": Color(0.09, 0.29, 0.14),
		"blade_root": Color(0.24, 0.54, 0.20),
		"blade_mid": Color(0.36, 0.64, 0.23),
		"blade_tip": Color(0.42, 0.66, 0.22),
		"wind_band": Color(0.74, 0.92, 0.46),
		"frozen_rivers": false,
		"sand_dry": Color(0.76, 0.66, 0.46),
		"sand_wet": Color(0.56, 0.46, 0.30),
		"water_shallow": Color(0.12, 0.88, 0.84),
		"water_mid": Color(0.04, 0.60, 0.86),
		"water_deep": Color(0.02, 0.25, 0.60),
		"sky_zenith": Color(0.08, 0.42, 0.92),
		"sky_mid": Color(0.26, 0.68, 0.98),
		"sky_horizon": Color(0.68, 0.93, 1.0),
		"sky_ground": Color(0.24, 0.72, 0.86),
		"fog": Color(0.62, 0.90, 1.0),
		"sun": Color(1.0, 0.98, 0.92),
	},
	{
		"name": "TROPICAL ATOLL",
		"cliff_light": Color(0.78, 0.74, 0.62),
		"cliff_dark": Color(0.36, 0.44, 0.42),
		"grass_crest": Color(0.32, 0.70, 0.24),
		"grass_mid": Color(0.12, 0.54, 0.28),
		"grass_deep": Color(0.05, 0.34, 0.24),
		"blade_root": Color(0.10, 0.46, 0.26),
		"blade_mid": Color(0.18, 0.62, 0.30),
		"blade_tip": Color(0.42, 0.82, 0.32),
		"wind_band": Color(0.76, 0.99, 0.94),
		"frozen_rivers": false,
		"sand_dry": Color(0.80, 0.73, 0.56),
		"sand_wet": Color(0.56, 0.49, 0.34),
		"water_shallow": Color(0.14, 0.96, 0.86),
		"water_mid": Color(0.04, 0.74, 0.90),
		"water_deep": Color(0.02, 0.34, 0.62),
		"sky_zenith": Color(0.04, 0.54, 0.92),
		"sky_mid": Color(0.22, 0.80, 0.98),
		"sky_horizon": Color(0.74, 0.98, 0.98),
		"sky_ground": Color(0.28, 0.84, 0.88),
		"fog": Color(0.68, 0.96, 0.98),
		"sun": Color(1.0, 0.99, 0.92),
	},
	{
		"name": "GOLDEN DESERT",
		"cliff_light": Color(0.88, 0.56, 0.28),
		"cliff_dark": Color(0.46, 0.22, 0.16),
		"is_desert": true,
		"grass_crest": Color(0.99, 0.78, 0.40),
		"grass_mid": Color(0.90, 0.56, 0.25),
		"grass_deep": Color(0.56, 0.30, 0.28),
		"blade_root": Color(0.90, 0.56, 0.25),
		"blade_mid": Color(0.95, 0.68, 0.32),
		"blade_tip": Color(1.0, 0.88, 0.54),
		"wind_band": Color(1.0, 0.92, 0.66),
		"frozen_rivers": false,
		"sand_dry": Color(0.96, 0.74, 0.38),
		"sand_wet": Color(0.74, 0.46, 0.24),
		"water_shallow": Color(0.20, 0.86, 0.80),
		"water_mid": Color(0.08, 0.62, 0.78),
		"water_deep": Color(0.04, 0.32, 0.54),
		"sky_zenith": Color(0.14, 0.52, 0.76),
		"sky_mid": Color(0.90, 0.66, 0.48),
		"sky_horizon": Color(1.0, 0.86, 0.60),
		"sky_ground": Color(0.84, 0.54, 0.32),
		"fog": Color(0.98, 0.82, 0.58),
		"sun": Color(1.0, 0.92, 0.74),
	},
	{
		"name": "CRYSTAL ALPINE",
		"cliff_light": Color(0.66, 0.78, 0.90),
		"cliff_dark": Color(0.26, 0.36, 0.52),
		"grass_crest": Color(0.68, 0.80, 0.91),
		"grass_mid": Color(0.48, 0.66, 0.83),
		"grass_deep": Color(0.30, 0.50, 0.72),
		"blade_root": Color(0.56, 0.76, 0.82),
		"blade_mid": Color(0.62, 0.82, 0.85),
		"blade_tip": Color(0.56, 0.78, 0.78),
		"wind_band": Color(0.78, 0.88, 0.96),
		"frozen_rivers": true,
		"sand_dry": Color(0.88, 0.94, 0.99),
		"sand_wet": Color(0.64, 0.78, 0.90),
		"water_shallow": Color(0.68, 0.94, 1.0),
		"water_mid": Color(0.36, 0.76, 0.96),
		"water_deep": Color(0.18, 0.48, 0.84),
		"sky_zenith": Color(0.08, 0.34, 0.84),
		"sky_mid": Color(0.36, 0.74, 0.98),
		"sky_horizon": Color(0.84, 0.96, 1.0),
		"sky_ground": Color(0.56, 0.82, 0.96),
		"fog": Color(0.80, 0.95, 1.0),
		"sun": Color(0.95, 0.98, 1.0),
	},
	{
		"name": "SUNLIT CORAL LAGOON",
		"cliff_light": Color(0.78, 0.88, 0.84),
		"cliff_dark": Color(0.28, 0.52, 0.58),
		"is_coral": true,
		"grass_crest": Color(0.44, 0.84, 0.86),
		"grass_mid": Color(0.18, 0.64, 0.76),
		"grass_deep": Color(0.06, 0.38, 0.60),
		"blade_root": Color(0.36, 0.82, 0.86),
		"blade_mid": Color(0.56, 0.92, 0.94),
		"blade_tip": Color(0.82, 0.99, 0.98),
		"wind_band": Color(0.88, 1.0, 0.99),
		"frozen_rivers": false,
		"sand_dry": Color(0.86, 0.96, 0.96),
		"sand_wet": Color(0.54, 0.84, 0.88),
		"water_shallow": Color(0.24, 1.0, 0.94),
		"water_mid": Color(0.08, 0.80, 0.94),
		"water_deep": Color(0.02, 0.44, 0.74),
		"sky_zenith": Color(0.02, 0.48, 0.82),
		"sky_mid": Color(0.16, 0.82, 0.92),
		"sky_horizon": Color(0.66, 0.98, 0.98),
		"sky_ground": Color(0.24, 0.82, 0.88),
		"fog": Color(0.38, 0.84, 0.92),
		"sun": Color(0.92, 1.0, 0.98),
	},
	{
		"name": "SAKURA SUNSET SPRINGS",
		"cliff_light": Color(0.70, 0.58, 0.54),
		"cliff_dark": Color(0.34, 0.26, 0.30),
		"is_sakura": true,
		"grass_crest": Color(0.66, 0.74, 0.44),
		"grass_mid": Color(0.38, 0.56, 0.34),
		"grass_deep": Color(0.22, 0.40, 0.30),
		"blade_root": Color(0.38, 0.56, 0.34),
		"blade_mid": Color(0.54, 0.68, 0.40),
		"blade_tip": Color(0.96, 0.76, 0.78),
		"wind_band": Color(1.0, 0.86, 0.88),
		"frozen_rivers": false,
		"sand_dry": Color(0.92, 0.78, 0.68),
		"sand_wet": Color(0.66, 0.52, 0.48),
		"water_shallow": Color(0.24, 0.94, 0.92),
		"water_mid": Color(0.10, 0.72, 0.88),
		"water_deep": Color(0.06, 0.36, 0.66),
		"sky_zenith": Color(0.32, 0.28, 0.66),
		"sky_mid": Color(0.98, 0.60, 0.62),
		"sky_horizon": Color(1.0, 0.86, 0.70),
		"sky_ground": Color(0.92, 0.64, 0.62),
		"fog": Color(1.0, 0.84, 0.72),
		"sun": Color(1.0, 0.90, 0.76),
	},
	{
		"name": "AQUA GLASS METROPOLIS",
		"cliff_light": Color(0.88, 0.96, 1.0),
		"cliff_dark": Color(0.14, 0.52, 0.76),
		"is_metro": true,
		"grass_crest": Color(0.64, 0.90, 0.98),
		"grass_mid": Color(0.18, 0.66, 0.86),
		"grass_deep": Color(0.06, 0.38, 0.66),
		"blade_root": Color(0.44, 0.86, 0.95),
		"blade_mid": Color(0.66, 0.94, 0.98),
		"blade_tip": Color(0.92, 0.99, 1.0),
		"wind_band": Color(0.92, 1.0, 1.0),
		"frozen_rivers": false,
		"sand_dry": Color(0.88, 0.96, 1.0),
		"sand_wet": Color(0.56, 0.84, 0.96),
		"water_shallow": Color(0.30, 0.98, 1.0),
		"water_mid": Color(0.10, 0.76, 0.98),
		"water_deep": Color(0.04, 0.38, 0.78),
		"sky_zenith": Color(0.06, 0.44, 0.96),
		"sky_mid": Color(0.28, 0.78, 1.0),
		"sky_horizon": Color(0.80, 0.97, 1.0),
		"sky_ground": Color(0.44, 0.86, 0.98),
		"fog": Color(0.48, 0.86, 0.98),
		"sun": Color(0.98, 1.0, 1.0),
	},
]

var _state: String = "title"
var _stage_num: int = 1
var _stats: Dictionary = {}
var _owned_perks: Dictionary = {}
var _coins: int = 0
var _max_hp: int = BASE__max_hp
var _hp: int = BASE__max_hp
var _selected_fish: String = "gary"
var _prism_shields: int = 0
var _tutorial_seen: bool = false
var _pre_tutorial_state: String = ""
var _fov_kick: float = 0.0
var _cam_shake: float = 0.0
var _boost_flash_t: float = 0.0
var _speed_lines_cur: float = 0.0
var _start_biome_idx: int = 0
var _crash_timer: float = 0.0
var _grass_squash: float = 0.0
var _grass_trail: Array[Vector4] = []
var _trail_acc: float = 0.0
var _invuln_timer: float = 0.0

var _pos: Vector3 = Vector3.ZERO
var _vel: Vector3 = Vector3(0.0, 0.0, -18.0)
var _speed: float = 18.0
var _lat_vel: float = 0.0
var _grounded: bool = true
var _slamming: bool = false
var _prev_slam: bool = false
var _was_slamming_air: bool = false
var _alignment_score: float = 0.0
var _land_sfx_cd: float = 0.0
var _last_trail_pos: Vector3 = Vector3(0.0, -999.0, 0.0)
var _sakura_petals: CPUParticles3D
var _lagoon_bubbles: CPUParticles3D
var _in_water: bool = false
var _water_skim_timer: float = 0.0
var _dissolve_pct: float = 0.0
var _fast_skimming: bool = false
var _river_toast_shown: bool = false
var _dissolve_warn_shown: bool = false
var _was_in_water: bool = false
var _on_frozen_ice: bool = false
var _ice_toast_shown: bool = false
var _water_ripple_t: float = 0.0
var _water_ripple_amp: float = 0.0
var _skim_intensity: float = 0.0
var _water_ripple_pos: Vector3 = Vector3(0.0, -999.0, 0.0)
var _cam_dist: float = 12.2
var _air_time: float = 0.0
var _coyote_timer: float = 0.0
var _dash_cd: float = 0.0
var _dash_items: int = 0
var _lip_boost_window: float = 0.0
var _on_rail: bool = false
var _active_rail: Dictionary = {}
var _rail_t: float = 0.0
var _rail_cd: float = 0.0
var _rail_spark_acc: float = 0.0
var _air_dashes_left: int = 0
var _attract_d: float = 0.0

var _cam_pos: Vector3 = Vector3(0.0, 10.0, 16.0)
var _cam_look: Vector3 = Vector3(0.0, 2.0, -24.0)
var _screenshot_path: String = ""
var _shot_mode: String = "gameplay"
var _screenshot_frames: int = 0

func _safe_look(target: Vector3) -> void:
	# Guard look_at against coincident positions / collinear up vectors (Godot errors otherwise).
	var d: Vector3 = target - cam.global_position
	if not d.is_finite() or d.length_squared() < 0.0004:
		return
	var up := Vector3.UP
	if absf(d.normalized().dot(up)) > 0.999:
		up = Vector3.BACK
	cam.look_at(target, up)

func _ready() -> void:
	_setup_environment()
	_setup_nodes()
	_check_screenshot_cli()
	_start_attract()

func _check_screenshot_cli() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshot="):
			_screenshot_path = arg.substr(13)
		elif arg.begins_with("--shot="):
			_shot_mode = arg.substr(7)

func _setup_environment() -> void:
	_env = Environment.new()
	var env := _env
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	_sky_mat = ShaderMaterial.new()
	var sky_mat := _sky_mat
	sky_mat.shader = load("res://shaders/frutiger_sky.gdshader")
	if ResourceLoader.exists("res://assets/sky/kloofendal_1k.hdr"):
		sky_mat.set_shader_parameter("panorama_tex", load("res://assets/sky/kloofendal_1k.hdr"))
	sky.sky_material = sky_mat
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.80
	env.ambient_light_energy = 0.44
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.94
	# gl_compatibility (GLES3) does not support Environment glow; keep colors bright via exposure instead.
	env.glow_enabled = false
	env.glow_intensity = 0.40
	env.glow_strength = 0.68
	env.glow_bloom = 0.07
	env.glow_hdr_threshold = 1.24
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.58, 0.88, 1.0)
	env.fog_light_energy = 1.0
	env.fog_depth_begin = 185.0
	env.fog_depth_end = 560.0
	env.fog_sky_affect = 0.0

	# Lightweight player-following biome ambiance emitters (CPUParticles3D for 60 FPS mobile!)
	_sakura_petals = CPUParticles3D.new()
	_sakura_petals.amount = 34
	_sakura_petals.lifetime = 3.8
	_sakura_petals.emitting = false
	_sakura_petals.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_sakura_petals.emission_box_extents = Vector3(28.0, 12.0, 32.0)
	_sakura_petals.direction = Vector3(0.45, -0.55, 0.25)
	_sakura_petals.spread = 35.0
	_sakura_petals.gravity = Vector3(0.8, -1.6, 0.0)
	_sakura_petals.initial_velocity_min = 2.0
	_sakura_petals.initial_velocity_max = 5.5
	var p_mesh := QuadMesh.new()
	p_mesh.size = Vector2(0.46, 0.28)
	var p_mat := StandardMaterial3D.new()
	p_mat.albedo_color = Color(1.0, 0.78, 0.86)
	p_mat.emission_enabled = true
	p_mat.emission = Color(1.0, 0.72, 0.84)
	p_mat.emission_energy_multiplier = 0.55
	p_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	p_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	p_mesh.material = p_mat
	_sakura_petals.mesh = p_mesh
	add_child(_sakura_petals)

	_lagoon_bubbles = CPUParticles3D.new()
	_lagoon_bubbles.amount = 24
	_lagoon_bubbles.lifetime = 4.6
	_lagoon_bubbles.emitting = false
	_lagoon_bubbles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_lagoon_bubbles.emission_box_extents = Vector3(32.0, 14.0, 36.0)
	_lagoon_bubbles.direction = Vector3(0.0, 1.0, 0.0)
	_lagoon_bubbles.spread = 22.0
	_lagoon_bubbles.gravity = Vector3(0.0, 0.85, 0.0)
	_lagoon_bubbles.initial_velocity_min = 1.4
	_lagoon_bubbles.initial_velocity_max = 3.2
	var b_mesh := SphereMesh.new()
	b_mesh.radius = 0.65
	b_mesh.height = 1.30
	b_mesh.radial_segments = 10
	b_mesh.rings = 6
	var b_mat := ShaderMaterial.new()
	b_mat.shader = load("res://shaders/soap_bubble.gdshader")
	b_mat.set_shader_parameter("tint_shift", 1.8)
	b_mesh.material = b_mat
	_lagoon_bubbles.mesh = b_mesh
	add_child(_lagoon_bubbles)

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	_sun = DirectionalLight3D.new()
	var sun := _sun
	sun.light_color = Color(1.0, 0.99, 0.93)
	sun.light_energy = 0.94
	# v0.11.1 Mario Sunshine 60 FPS optimization: disable expensive real-time shadow maps (rely on crisp ground blob shadow!)
	sun.shadow_enabled = false
	sun.shadow_blur = 1.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 90.0
	sun.rotation_degrees = Vector3(-38.0, -24.0, 0.0)
	add_child(sun)

func _setup_nodes() -> void:
	course = TerrainCourse.new()
	add_child(course)
	finale = CavernFinale.new()
	add_child(finale)
	sanctuary = SanctuaryHubScript.new()
	sanctuary.visible = false
	add_child(sanctuary)
	sanctuary.fish_bumped.connect(_on_sanctuary_fish_bumped)
	sanctuary.portal_entered.connect(_on_sanctuary_portal_entered)
	sanctuary.geyser_triggered.connect(_on_sanctuary_geyser)
	sanctuary.chime_triggered.connect(_on_sanctuary_chime)
	sanctuary.beachball_booped.connect(func() -> void: audio.play_beachball_boop())

	skyline = EcoSkyline.new()
	add_child(skyline)

	droplet = PlayerDroplet.new()
	add_child(droplet)

	audio = AudioManager.new()
	add_child(audio)

	cam = Camera3D.new()
	cam.fov = 76.0
	cam.near = 0.35
	cam.far = 1200.0
	cam.current = true
	add_child(cam)

	hud = GameHUD.new()
	hud.play_pressed.connect(_start_new_run)
	hud.pause_pressed.connect(_on_pause)
	hud.bubble_pop_sfx.connect(func() -> void: audio.play_bubble_pop())
	hud.resume_pressed.connect(_on_resume)
	hud.restart_pressed.connect(_start_new_run)
	hud.perk_selected.connect(_on_perk_selected)
	hud.music_toggled.connect(func(on: bool) -> void: audio.set_music_enabled(on))
	hud.tilt_sensitivity_changed.connect(func(_v: float) -> void: _save_settings())
	hud.control_settings_changed.connect(func() -> void: _save_settings())
	hud.tutorial_dismissed.connect(func() -> void:
		_tutorial_seen = true
		_save_settings()
		if _state == "tutorial":
			var resume_to: String = _pre_tutorial_state if _pre_tutorial_state != "" else "play"
			_pre_tutorial_state = ""
			_state = resume_to
			if _state == "play":
				hud.show_gameplay()
				audio.set_bgm_ducked(false)
	)
	hud.fish_selected.connect(_on_fish_selected)
	hud.switch_fish_pressed.connect(_on_switch_fish_pressed)
	hud.level_selected.connect(_on_level_selected)
	hud.sanctuary_pressed.connect(func() -> void: _enter_sanctuary(false))
	hud.sanctuary_menu_pressed.connect(_on_switch_fish_pressed)
	hud.sanctuary_mood_pressed.connect(_on_sanctuary_mood_cycle)
	hud.sanctuary_fish_switch.connect(_on_sanctuary_fish_switch)
	hud.sanctuary_fish_dismiss.connect(_on_sanctuary_fish_dismiss)
	_load_fish_pref()
	droplet.set_fish_type(_selected_fish)
	hud.set_selected_fish(_selected_fish)
	add_child(hud)

	droplet.fish_leaped.connect(func() -> void: audio.play_fish_leap())
	droplet.fish_reentered.connect(func() -> void: audio.play_fish_reentry())

func _update_biome_atmosphere(player_d: float, allow_music_change: bool = true) -> String:
	var zlen: float = TerrainCourse.ZONE_LEN
	var d_clamped: float = maxf(0.0, player_d)
	var zone_idx: int = int(floor(d_clamped / zlen))
	var local_d: float = d_clamped - float(zone_idx) * zlen

	var idx_a: int = (_start_biome_idx + zone_idx) % BIOMES.size()
	var idx_b: int = (_start_biome_idx + zone_idx + 1) % BIOMES.size()

	# Smooth 260m cross-fade centered on each 1,800m milestone gate (trans_d_start..trans_d_end)!
	var boundary_d: float = float(zone_idx + 1) * zlen
	var trans_start: float = boundary_d - BIOME_TRANS_HALF
	var trans_end: float = boundary_d + BIOME_TRANS_HALF

	var sky_t: float = 0.0
	var b_a: Dictionary = BIOMES[idx_a]
	var b_b: Dictionary = BIOMES[idx_b]

	if local_d < BIOME_TRANS_HALF and zone_idx > 0:
		# Still finishing the second half of the transition from previous biome -> current biome!
		var prev_idx: int = (_start_biome_idx + zone_idx - 1) % BIOMES.size()
		b_a = BIOMES[prev_idx]
		b_b = BIOMES[idx_a]
		trans_start = float(zone_idx) * zlen - BIOME_TRANS_HALF
		trans_end = float(zone_idx) * zlen + BIOME_TRANS_HALF
		sky_t = clampf((d_clamped - trans_start) / (2.0 * BIOME_TRANS_HALF), 0.0, 1.0)
	elif d_clamped >= trans_start:
		sky_t = clampf((d_clamped - trans_start) / (2.0 * BIOME_TRANS_HALF), 0.0, 1.0)

	# Smoothstep ease on sky/fog/sun/water
	var st: float = sky_t * sky_t * (3.0 - 2.0 * sky_t)
	course.apply_biome_blend(b_a, b_b, trans_start, trans_end, st)

	if _sky_mat:
		_sky_mat.set_shader_parameter("zenith_color", (b_a["sky_zenith"] as Color).lerp(b_b["sky_zenith"], st))
		_sky_mat.set_shader_parameter("mid_sky_color", (b_a["sky_mid"] as Color).lerp(b_b["sky_mid"], st))
		_sky_mat.set_shader_parameter("horizon_color", (b_a["sky_horizon"] as Color).lerp(b_b["sky_horizon"], st))
		_sky_mat.set_shader_parameter("ground_bounce", (b_a["sky_ground"] as Color).lerp(b_b["sky_ground"], st))
	if _env:
		_env.fog_light_color = (b_a["sky_horizon"] as Color).lerp(b_b["sky_horizon"], st)
	if _sun:
		_sun.light_color = (b_a["sun"] as Color).lerp(b_b["sun"], st)

	if audio != null and allow_music_change:
		audio.set_biome_music(idx_a)
	if _sakura_petals != null:
		_sakura_petals.emitting = bool(BIOMES[idx_a].get("is_sakura", false))
		_sakura_petals.global_position = Vector3(_pos.x, _pos.y + 10.0, _pos.z - 20.0)
	if _lagoon_bubbles != null:
		_lagoon_bubbles.emitting = bool(BIOMES[idx_a].get("is_coral", false))
		_lagoon_bubbles.global_position = Vector3(_pos.x, _pos.y + 4.0, _pos.z - 22.0)
	return str(BIOMES[idx_a]["name"])

func _start_attract() -> void:
	_state = "title"
	_attract_d = 25.0
	course.build_stage(1)
	droplet.visible = true
	hud.show_title()
	if _screenshot_path != "":
		_setup_preview_shot(_shot_mode)

func _setup_preview_shot(mode: String) -> void:
	_start_new_run()
	_coins = 24
	_hp = 3
	hud.update_hearts(_hp, _max_hp)
	var pool: Dictionary = course.get_first_water_pool()
	var px: float = float(pool["x"]) if not pool.is_empty() else course.center_x(96.0)
	var pz: float = float(pool["z"]) if not pool.is_empty() else -96.0
	var prz: float = float(pool["rz"]) if not pool.is_empty() else 24.0

	if mode == "closeup":
		# Hero 3/4 side close-up over the turquoise lagoon showing BOTH
		# the graceful velocity-aligned teardrop tail streaming behind (+Z) AND the vivid tangerine goldfish inside!
		_pos.x = px - 1.5
		_pos.z = pz + prz * 0.35
		var surf_y: float = course.surface_height_at(_pos.x, _pos.z)
		if _in_water and not _on_frozen_ice:
			if _fast_skimming:
				surf_y += 0.02 + sin(_water_ripple_t * 14.0) * 0.03
			else:
				surf_y += -0.18 + sin(_water_ripple_t * 5.2) * 0.06
		_pos.y = surf_y + 0.85
		_vel = Vector3(0.0, -3.0, -34.0)
		_speed = 34.0
		_grounded = false
		hud.set_hud_visible(false)
		course.update_chunks(_pos.z)
		droplet.global_position = _pos
		for _i in range(12):
			droplet.update_visual(0.05, _vel, 0.0, false, false, false, _pos.y - 0.85, false)
		skyline.update_skyline(0.016, _pos, course.center_x(-_pos.z))
		_cam_pos = _pos + Vector3(4.55, 1.55, 2.75)
		_cam_look = _pos + Vector3(0.0, 0.95, 0.45)
		cam.global_position = _cam_pos
		_safe_look(_cam_look)
	elif mode == "airhop":
		# High-air action shot: vibrant tangerine goldfish mid-hop playfully arching OUT of the top
		# of the crystal-clear velocity-aligned teardrop (tail tilted down-back opposite launch velocity)!
		_pos.x = course.center_x(58.0)
		_pos.z = -58.0
		var gy: float = course.surface_height_at(_pos.x, _pos.z)
		_pos.y = gy + 6.8
		_vel = Vector3(0.0, 10.5, -30.0)
		_speed = 30.0
		_grounded = false
		droplet.set_preview_fish_hop(0.45)
		hud.set_hud_visible(false)
		course.update_chunks(_pos.z)
		droplet.global_position = _pos
		for _i in range(12):
			droplet.update_visual(0.05, _vel, 0.0, false, false, false, gy, false)
		skyline.update_skyline(0.016, _pos, course.center_x(-_pos.z))
		_cam_pos = _pos + Vector3(5.4, 1.8, 3.9)
		_cam_look = _pos + Vector3(-0.3, 1.35, -1.2)
		cam.global_position = _cam_pos
		_safe_look(_cam_look)
	else:
		# Live gameplay lifted framing: gliding cleanly ~1.4m above the lush BotW meadow crest
		# approaching the turquoise lagoon—droplet & orange goldfish 100% unobstructed above bottom HUD!
		_pos.x = px - 2.0
		_pos.z = pz + prz + 16.0
		var gy2: float = course.surface_height_at(_pos.x, _pos.z)
		_pos.y = gy2 + 1.35
		_vel = Vector3(3.0, -2.5, -38.0)
		_speed = 38.0
		_grounded = false
		hud.set_hud_visible(true)
		course.update_chunks(_pos.z)
		droplet.global_position = _pos
		for _i in range(12):
			droplet.update_visual(0.05, _vel, 0.12, false, false, false, gy2, false)
		skyline.update_skyline(0.016, _pos, course.center_x(-_pos.z))
		_snap_camera_to_player()

func _snap_camera_to_player() -> void:
	# Lifted framing: places the droplet cleanly ~30-34% up from bottom edge, well above bottom HUD!
	var cam_x: float = _pos.x
	var cam_z: float = _pos.z + 11.4
	var cam_gy: float = course.surface_height_at(cam_x, cam_z)
	_cam_pos = Vector3(cam_x, maxf(_pos.y + 5.2, cam_gy + 2.8), cam_z)
	_cam_look = Vector3(_pos.x, _pos.y + 2.4, _pos.z - 22.0)
	cam.global_position = _cam_pos
	_safe_look(_cam_look)

func _load_fish_pref() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		_selected_fish = str(cfg.get_value("player", "fish_id", "gary"))
		_tutorial_seen = bool(cfg.get_value("player", "tutorial_seen", false))
		if hud:
			hud.set_tilt_sensitivity(float(cfg.get_value("player", "tilt_sensitivity", 1.25)))
			var legacy_mode: String = str(cfg.get_value("player", "control_mode", "tilt"))
			var tilt_on: bool = bool(cfg.get_value("player", "tilt_enabled", legacy_mode == "tilt"))
			var scfg := ConfigFile.new()
			if scfg.load("user://settings.cfg") == OK:
				tilt_on = bool(scfg.get_value("controls", "tilt_enabled", tilt_on))
			hud.set_tilt_enabled(tilt_on)
			hud.set_control_settings("tilt" if tilt_on else "joystick", bool(cfg.get_value("player", "invert_tilt", false)))

func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("player", "fish_id", _selected_fish)
	cfg.set_value("player", "tutorial_seen", _tutorial_seen)
	if hud:
		cfg.set_value("player", "tilt_sensitivity", hud.tilt_sensitivity)
		cfg.set_value("player", "control_mode", hud.control_mode)
		cfg.set_value("player", "tilt_enabled", hud.tilt_enabled)
		var scfg := ConfigFile.new()
		scfg.load("user://settings.cfg")
		scfg.set_value("controls", "tilt_enabled", hud.tilt_enabled)
		scfg.save("user://settings.cfg")
		cfg.set_value("player", "invert_tilt", hud.invert_tilt)
	cfg.save(SETTINGS_PATH)

func _on_fish_selected(fish_id: String) -> void:
	_selected_fish = fish_id
	droplet.set_fish_type(fish_id)
	_save_settings()

func _on_level_selected(biome_idx: int) -> void:
	# v0.14.0: Do NOT switch music or rebuild/load chunks in the menu!
	# Loading + music switch happens smoothly on the Slope-Guide Loading Screen when START is pressed.
	_start_biome_idx = clampi(biome_idx, 0, BIOMES.size() - 1)

func _on_switch_fish_pressed() -> void:
	_exit_sanctuary()
	droplet.reset_from_crash()
	audio.set_bgm_ducked(false)
	_state = "title"
	hud.set_selected_fish(_selected_fish)
	hud.show_title()

func _start_new_run(instant: bool = false) -> void:
	_exit_sanctuary()
	_stage_num = 1
	_coins = 0
	_max_hp = BASE__max_hp
	_hp = BASE__max_hp
	_prism_shields = 0
	_fov_kick = 0.0
	_spiral_u = 0.0
	_cam_roll = 0.0
	_finale_victory_t = 0.0
	_finale_ramp_cd = 0.0
	hud.calibrate_tilt(false)
	_invuln_timer = 0.0
	_crash_timer = 0.0
	_grass_squash = 0.0
	_grass_trail.clear()
	_owned_perks.clear()
	_stats = Perks.make_base_stats()
	droplet.reset_from_crash()
	droplet.set_fish_type(_selected_fish)
	if instant or _screenshot_path != "":
		_begin_stage(_stage_num)
	else:
		_state = "loading"
		_loading_timer = 0.0
		_loading_built = false
		hud.show_loading_screen(str(BIOMES[_start_biome_idx]["name"]))

func _begin_stage(stage_num: int) -> void:
	_stage_num = stage_num
	_next_gate_d = TerrainCourse.ZONE_LEN
	_last_biome_idx = 0
	course.start_biome_idx = _start_biome_idx
	var zones_to_metro: int = (TerrainCourse.METRO_BIOME_IDX - _start_biome_idx + BIOMES.size()) % BIOMES.size()
	var fin_d: float = float(zones_to_metro) * TerrainCourse.ZONE_LEN + 2600.0
	course.finale_start_d = fin_d
	course.visible = true
	skyline.visible = true
	course.build_endless_run(stage_num)
	if finale != null:
		finale.build_finale(fin_d, course.center_x(fin_d), course.height_at(course.center_x(fin_d), -fin_d))
	var bname: String = _update_biome_atmosphere(0.0)
	hud.show_biome_banner(bname)
	audio.set_bgm_ducked(false)
	var start_x: float = course.center_x(0.0)
	var start_y: float = course.surface_height_at(start_x, 0.0)
	_pos = Vector3(start_x, start_y, 0.0)
	_vel = Vector3(0.0, 0.0, -15.3)
	_speed = 15.3
	_lat_vel = 0.0
	_grounded = true
	_slamming = false
	_prev_slam = false
	_was_slamming_air = false
	_in_water = false
	_fast_skimming = false
	_dissolve_pct = 0.0
	_river_toast_shown = false
	_dissolve_warn_shown = false
	_cam_dist = 12.2
	_air_time = 0.0
	_dash_cd = 0.0
	_dash_items = 0
	_lip_boost_window = 0.0
	_on_rail = false
	_active_rail = {}
	_rail_t = 0.0
	_rail_cd = 0.0
	_rail_spark_acc = 0.0
	hud.set_dash_item_count(0)
	droplet.clear_desert_trail()
	_invuln_timer = 0.0
	_air_dashes_left = int(_stats["air_dashes"])

	droplet.visible = true
	droplet.set_preview_fish_hop(-1.0)
	droplet.global_position = _pos
	skyline.update_skyline(0.016, _pos, start_x)
	_snap_camera_to_player()

	hud.set_abilities(bool(_stats["has_jump"]), bool(_stats["has_dash"]))
	hud.update_hearts(_hp, _max_hp)
	if not _tutorial_seen and _screenshot_path == "":
		_pre_tutorial_state = "play"
		_state = "tutorial"
		hud.set_hud_visible(true)
		hud.show_tutorial()
		audio.set_bgm_ducked(true)
		audio.update_continuous_loops(0.1, 0.0, false, false, false)
	else:
		hud.show_gameplay()
		_state = "play"

func _on_pause() -> void:
	if _state == "play":
		_state = "pause"
		audio.set_bgm_ducked(true)
		audio.update_continuous_loops(0.1, 0.0, false, false, false)
		hud.show_pause()

func _on_resume() -> void:
	if _state == "pause":
		_state = "play"
		audio.set_bgm_ducked(false)
		hud.show_gameplay()

func _on_perk_selected(perk_id: String) -> void:
	# ZERO-RESET endless continuation: apply perk and resume at EXACT _pos, _vel, and _speed!
	Perks.apply_perk(_stats, _owned_perks, perk_id)
	_prism_shields = maxi(_prism_shields, int(_stats.get("prism_shield_max", 0)))
	var new_max: int = int(_stats.get("max_hearts", BASE__max_hp))
	if new_max > _max_hp:
		_max_hp = new_max
		_hp = mini(_max_hp, _hp + 1)
		hud.update_hearts(_hp, _max_hp)
	audio.play_bubble_pop()
	audio.set_bgm_ducked(false)
	hud.set_abilities(bool(_stats["has_jump"]), bool(_stats["has_dash"]))
	hud.show_gameplay()
	var bname: String = _update_biome_atmosphere(-_pos.z)
	hud.show_biome_banner(bname)
	_state = "play"

func _process(delta: float) -> void:
	var dt: float = minf(delta, 0.05)

	if _state == "title":
		_update_attract(dt)
	elif _state == "loading":
		_update_loading(dt)
	elif _state == "finale_victory":
		_update_finale_victory(dt)
	elif _state == "sanctuary":
		_update_sanctuary(dt)
	elif _state == "crashing":
		_update_crashing(dt)
	elif _state == "tutorial":
		audio.update_continuous_loops(dt, 0.0, false, false, false)
	elif _state == "play":
		if hud._tutorial_panel and hud._tutorial_panel.visible:
			return
		if _screenshot_path != "":
			droplet.global_position = _pos
			droplet.update_visual(dt, _vel, 0.0, _grounded, false, course.is_in_water(_pos.x, _pos.y, _pos.z), course.surface_height_at(_pos.x, _pos.z), false)
			skyline.update_skyline(dt, _pos, course.center_x(-_pos.z))
			course.animate_items(dt, _pos, 0.0)
			var progress: float = clampf(-_pos.z / course.course_length, 0.0, 1.0)
			hud.update_stats(_stage_num, progress, int(round(_speed * 3.6)), _coins, 0.0)
		else:
			_update_gameplay(dt)

	if _screenshot_path != "":
		_screenshot_frames += 1
		if _screenshot_frames >= 8:
			var img: Image = get_viewport().get_texture().get_image()
			img.save_png(_screenshot_path)
			get_tree().quit(0)

func _update_attract(dt: float) -> void:
	_attract_d += dt * 26.0
	if _attract_d > course.course_length - 180.0:
		_attract_d = 25.0
	var ax: float = course.center_x(_attract_d)
	var az: float = -_attract_d
	var ay: float = course.surface_height_at(ax, az)
	course.update_chunks(az)
	_update_biome_atmosphere(_attract_d)
	skyline.update_skyline(dt, Vector3(ax, ay, az), ax)
	audio.update_continuous_loops(dt, 0.0, false, false, false)

	droplet.global_position = Vector3(ax, ay, az)
	droplet.update_visual(dt, Vector3(0.0, 0.0, -32.0), sin(_attract_d * 0.04) * 0.35, true, false, false, ay, false, 0.0, false, 0.0, course.normal_at(ax, az))

	var target_cam := Vector3(ax + sin(_attract_d * 0.02) * 3.0, ay + 6.4, az + 12.8)
	var target_look := Vector3(course.center_x(_attract_d + 28.0), course.surface_height_at(ax, az - 28.0) + 2.4, az - 28.0)
	_cam_pos = _cam_pos.lerp(target_cam, minf(1.0, dt * 6.0))
	_cam_look = _cam_look.lerp(target_look, minf(1.0, dt * 6.0))
	cam.global_position = _cam_pos
	_safe_look(_cam_look)

func _trigger_fatal_crash() -> void:
	_state = "crashing"
	_crash_timer = 0.0
	_fast_skimming = false
	_in_water = false
	_cam_shake = 0.55
	audio.play_crash_bubble_pop()
	audio.update_continuous_loops(0.1, 0.0, false, false, false)
	droplet.trigger_bubble_pop_crash(_vel)
	hud.update_speed_lines(0.0, 0.0, 0.0)
	hud.set_hud_visible(false)

func _update_crashing(dt: float) -> void:
	_crash_timer += dt
	_cam_shake = maxf(0.0, _cam_shake - dt * 3.2)
	var fpos: Vector3 = droplet.get_ejected_fish_pos()
	var gy: float = course.surface_height_at(fpos.x, fpos.z)
	droplet.update_flop(dt, gy)
	fpos = droplet.get_ejected_fish_pos()

	# Smoothly frame the expanding iridescent bubble-POP ring & ejected tumbling fish!
	var ang: float = _crash_timer * 0.55
	var shake_y: float = sin(_crash_timer * 58.0) * _cam_shake * 0.55
	var target_cam := Vector3(fpos.x + sin(ang) * 3.2, maxf(gy + 3.6, fpos.y + 2.4) + shake_y, fpos.z + 8.2)
	_cam_pos = _cam_pos.lerp(target_cam, minf(1.0, dt * 6.5))
	cam.global_position = _cam_pos
	_safe_look(Vector3(fpos.x, maxf(gy + 0.65, fpos.y), fpos.z))

	if _crash_timer >= 1.65:
		_state = "gameover"
		audio.set_bgm_ducked(true)
		hud.show_gameover(_stage_num, _coins, int(round(maxf(0.0, -_pos.z))))

func _update_gameplay(dt: float) -> void:
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - dt)
	if _finale_ramp_cd > 0.0:
		_finale_ramp_cd = maxf(0.0, _finale_ramp_cd - dt)
	if finale != null and finale.built:
		finale.animate(dt)
		var cur_d_fin: float = maxf(0.0, -_pos.z)
		_apply_finale_atmosphere(cur_d_fin)
		if finale.is_in_finale(cur_d_fin):
			_update_finale_gameplay(dt)
			return

	var sub_dt: float = 1.0 / 120.0
	var rem: float = dt
	var steer: float = hud.steer_value
	var slam_held: bool = hud.drop_held
	var jump_p: bool = hud.jump_pressed
	var dash_p: bool = hud.dash_pressed
	var lip_p: bool = hud.lip_boost_pressed
	hud.consume_one_shot_inputs()

	while rem > 0.0:
		var step: float = minf(rem, sub_dt)
		_physics_step(step, steer, slam_held, jump_p, dash_p, lip_p)
		jump_p = false
		dash_p = false
		lip_p = false
		rem -= step

	# Simulate any punted Giant Inflatable Beach Balls flying & bouncing across the sky!
	course.update_flying_beachballs(dt)
	var bb_hit: Dictionary = course.check_and_punt_beachball(_pos, _vel)
	if bool(bb_hit.get("hit", false)):
		_grounded = false
		_vel.y = maxf(_vel.y, 14.5)
		_cam_shake = 0.28
		droplet.trigger_squash(0.85)
		audio.play_aero_bounce()
		hud.show_toast("BEACH BALL PUNT!")

	# Obstacle collision check (trees, cacti, ice crystals + solid rock/duck/boombox/CRT crashes): costs 1 heart!
	if _invuln_timer <= 0.0 and not _on_rail:
		var obs_hit: Dictionary = course.check_tree_trunk_hit(_pos)
		if not bool(obs_hit.get("hit", false)):
			obs_hit = course.check_boulder_crash(_pos, _vel.y)
		if bool(obs_hit.get("hit", false)):
			_handle_tree_collision(obs_hit)
			if _state != "play":
				return

	course.update_chunks(_pos.z)
	# Interactive swaying grass wake + landing squash + glossy grass dew drops!
	_grass_squash = maxf(0.0, _grass_squash - dt * 2.8)
	if _grounded and not _in_water:
		if _grass_trail.is_empty() or _last_trail_pos.distance_squared_to(_pos) >= 1.35 * 1.35:
			_last_trail_pos = _pos
			_grass_trail.push_front(Vector4(_pos.x, _pos.y, _pos.z, 1.0))
			if _grass_trail.size() > 20:
				_grass_trail.resize(20)
	for ti in range(_grass_trail.size()):
		var tv: Vector4 = _grass_trail[ti]
		# Stay flattened down for ~4.5 seconds behind Gary before slowly recovering!
		tv.w = maxf(0.0, tv.w - dt * 0.14)
		_grass_trail[ti] = tv
	course.update_grass_interaction(_pos, _vel, _grass_squash, _grass_trail)
	if not _in_water or _on_frozen_ice:
		_water_ripple_t += dt
		_water_ripple_amp = maxf(0.0, _water_ripple_amp - dt * 0.85)
		_skim_intensity = maxf(0.0, _skim_intensity - dt * 3.2)
	var w_dir := Vector2(_vel.x, _vel.z)
	w_dir = Vector2(0.0, -1.0) if w_dir.length_squared() < 0.01 else w_dir.normalized()
	course.update_water_ripples(_water_ripple_pos, w_dir, _skim_intensity, _water_ripple_t, _water_ripple_amp)
	var on_des_now: bool = course.is_desert_at_d(maxf(0.0, -_pos.z))
	course.spawn_and_update_dew(dt, _pos, _grounded and not on_des_now, _in_water, _speed)
	skyline.update_skyline(dt, _pos, course.center_x(-_pos.z))
	var gy: float = course.surface_height_at(_pos.x, _pos.z)
	var surf_nrm: Vector3 = Vector3.UP if _in_water else course.normal_at(_pos.x, _pos.z)
	droplet.global_position = _pos
	_alignment_score = _compute_alignment_score()
	droplet.update_visual(dt, _vel, steer, _grounded, _slamming, _in_water, gy, _invuln_timer > 0.0, _air_time, _fast_skimming, _dissolve_pct, surf_nrm, _alignment_score)
	droplet.update_desert_trail(dt, _grounded and not _in_water and course.is_desert_at_d(maxf(0.0, -_pos.z)), _pos, surf_nrm, _vel, _speed * 3.6)

	var items: Dictionary = course.animate_items(dt, _pos, float(_stats["magnet"]))
	var c_gain: int = int(items["coins"])
	if c_gain > 0:
		_coins += int(round(float(c_gain) * float(_stats["coin_mult"])))
		audio.play_coin()
	if bool(items["ring"]):
		_speed = minf(float(_stats["top_speed"]) * 1.25, _speed + 12.0)
		_coins += int(round(5.0 * float(_stats["coin_mult"])))
		droplet.trigger_boost_flash()
		audio.play_ring()
		hud.show_toast("BOOST RING")
	var d_gain: int = int(items.get("dash_items", 0))
	if d_gain > 0:
		_dash_items = mini(3, _dash_items + d_gain)
		hud.set_dash_item_count(_dash_items)
		droplet.trigger_boost_flash()
		audio.play_ring()
		hud.show_toast("HYDRO DASH ITEM!")

	_update_camera(dt, steer)

	var d_now: float = maxf(0.0, -_pos.z)
	var biome_name: String = _update_biome_atmosphere(d_now)
	var speed_kmh: float = _speed * 3.6
	audio.update_continuous_loops(dt, speed_kmh, _slamming, _in_water, true)

	var zone_start_d: float = _next_gate_d - TerrainCourse.ZONE_LEN
	var progress: float = clampf((d_now - zone_start_d) / TerrainCourse.ZONE_LEN, 0.0, 1.0)
	hud.update_stats(_stage_num, progress, int(round(speed_kmh)), _coins, _dash_cd / DASH_COOLDOWN, biome_name, int(round(d_now)))

	if d_now >= _next_gate_d:
		_next_gate_d += TerrainCourse.ZONE_LEN
		_stage_num += 1
		# Zone Milestone Heal: restore +1 heart if below max_hearts!
		_prism_shields = int(_stats.get("prism_shield_max", 0))
		if _hp < _max_hp:
			_hp = mini(_max_hp, _hp + 1)
			hud.update_hearts(_hp, _max_hp)
			hud.show_toast("+1 ♥ ZONE HEAL")
		_state = "perk"
		audio.play_biome_gate()
		audio.set_bgm_ducked(true)
		audio.update_continuous_loops(0.1, 0.0, false, false, false)
		var choices: Array[Dictionary] = Perks.pick_choices(_owned_perks, 3)
		hud.show_perks(_stage_num - 1, choices, _coins)

func _handle_tree_collision(tree: Dictionary) -> void:
	if _prism_shields > 0:
		_prism_shields -= 1
		_invuln_timer = 1.6
		droplet.trigger_boost_flash()
		audio.play_bounce()
		hud.show_toast("PRISM SHIELD!")
		return
	_hp = maxi(0, _hp - 1)
	_invuln_timer = 1.5
	hud.update_hearts(_hp, _max_hp)

	if _hp <= 0:
		_trigger_fatal_crash()
		return

	audio.play_tree_bloop()
	droplet.trigger_tree_splash()
	var push_dir: float = 1.0 if _pos.x >= float(tree["x"]) else -1.0
	_pos.x += push_dir * 2.2
	_lat_vel = push_dir * 12.0
	_speed = maxf(MIN_SPEED, _speed * 0.76)
	_vel = Vector3(_lat_vel, maxf(_vel.y, 4.0), -_speed)
	hud.show_toast("BLOOP! -1 ♥")

func _handle_river_dissolve() -> void:
	_dissolve_pct = 0.0
	_fast_skimming = false
	_in_water = false
	_river_toast_shown = false
	_dissolve_warn_shown = false
	_hp = maxi(0, _hp - 1)
	_invuln_timer = 1.5
	audio.play_tree_bloop()
	audio.play_fish_reentry()
	droplet.trigger_tree_splash()
	hud.update_hearts(_hp, _max_hp)
	hud.show_toast("DISSOLVED! -1 ♥")

	if _hp <= 0:
		_trigger_fatal_crash()
		return

	# Pop Gary cleanly forward & up onto the far riverbank with restored droplet & safe momentum!
	var exit_z: float = course.get_river_exit_z(_pos.x, _pos.z)
	var exit_y: float = course.surface_height_at(_pos.x, exit_z)
	_pos = Vector3(_pos.x, exit_y + 1.4, exit_z)
	_grounded = false
	_air_time = 0.05
	_speed = maxf(_speed, 26.0)
	_vel = Vector3(_lat_vel * 0.4, 7.5, -_speed)

func _physics_step(dt: float, steer: float, slam_held: bool, jump_pressed: bool, dash_pressed: bool, lip_boost_pressed: bool = false) -> void:
	if _dash_cd > 0.0:
		_dash_cd = maxf(0.0, _dash_cd - dt)
	if _land_sfx_cd > 0.0:
		_land_sfx_cd = maxf(0.0, _land_sfx_cd - dt)
	if _lip_boost_window > 0.0:
		_lip_boost_window = maxf(0.0, _lip_boost_window - dt)

	# Rare Collectible Hydro-Dash Item (triggered ONLY by bottom-left Item Bubble Button when holding >= 1!)
	if dash_pressed and _dash_items > 0 and _dash_cd <= 0.0:
		_dash_items -= 1
		hud.set_dash_item_count(_dash_items)
		_dash_cd = 0.6
		_fov_kick = minf(12.0, _fov_kick + 6.0)
		_speed += DASH_BOOST * 1.15 * float(_stats["dash_power"])
		_vel.z = -_speed
		if not _grounded:
			_vel.y = maxf(_vel.y, 4.5)
		droplet.trigger_boost_flash()
		audio.play_ring()
		hud.show_toast("HYDRO DASH!")

	# Timed Ramp-Lip Mini-Boost (joystick up-slide ONLY rewards timing right at a ramp/palm/crest lip!)
	if lip_boost_pressed and _lip_boost_window > 0.0:
		_lip_boost_window = 0.0
		_fov_kick = minf(11.0, _fov_kick + 4.2)
		_speed = minf(float(_stats["top_speed"]) * 1.32, _speed + 10.5)
		_vel.z = -_speed
		_vel.y = minf(33.0, _vel.y + 4.0)
		droplet.trigger_boost_flash()
		audio.play_glass_ramp()
		hud.show_toast("LIP BOOST!")

	if _rail_cd > 0.0:
		_rail_cd = maxf(0.0, _rail_cd - dt)

	# v0.11.3 Haste-style Colossal Sky-Rail grinding!
	if _on_rail:
		if slam_held:
			# Cleanly dismount & dive off the sky-rail into a downslope for a massive PERFECT landing!
			_on_rail = false
			_active_rail = {}
			_rail_cd = 0.45
			_grounded = false
			_slamming = true
			_was_slamming_air = true
			_prev_slam = true
			_vel.y = SLAM_INITIAL_KICK
			audio.play_dive()
		else:
			_speed = minf(74.0, _speed + 14.5 * dt)
			var rlen: float = maxf(40.0, float(_active_rail.get("length_m", 190.0)))
			_rail_t += (_speed * dt) / rlen
			var pts: PackedVector3Array = _active_rail["points"]
			var tangs: PackedVector3Array = _active_rail["tangents"]
			if _rail_t >= 1.0 or pts.size() < 2:
				# Soaring sky-high launch off the colossal palm crown!
				_on_rail = false
				_active_rail = {}
				_rail_cd = 0.65
				_grounded = false
				_speed = minf(80.0, _speed + 10.0)
				_vel = Vector3(_lat_vel * 0.35, 26.5, -_speed)
				_fov_kick = minf(14.0, _fov_kick + 8.0)
				_boost_flash_t = 1.0
				droplet.trigger_boost_flash()
				audio.play_aero_bounce()
				hud.show_toast("SKY LAUNCH!")
				return
			var fidx: float = clampf(_rail_t * float(pts.size() - 1), 0.0, float(pts.size() - 1) - 0.001)
			var i0: int = int(floor(fidx))
			var frac: float = fidx - float(i0)
			var rpt: Vector3 = pts[i0].lerp(pts[i0 + 1], frac)
			var rtg: Vector3 = tangs[i0].lerp(tangs[i0 + 1], frac).normalized()
			_pos = _pos.lerp(rpt + Vector3(0.0, 1.35, 0.0), minf(1.0, dt * 28.0))
			_vel = rtg * _speed
			_lat_vel = _vel.x
			_grounded = false
			_air_time = 0.0
			_slamming = false
			_rail_spark_acc += dt
			if _rail_spark_acc >= 0.14:
				_rail_spark_acc = 0.0
				droplet.trigger_boost_flash()
			return
	elif _rail_cd <= 0.0 and not slam_held:
		var rh: Dictionary = course.query_sky_rail(_pos)
		if bool(rh.get("hit", false)):
			_on_rail = true
			_active_rail = rh["rail"]
			_rail_t = float(rh["t_frac"])
			_speed = maxf(_speed, 36.0)
			_fov_kick = minf(12.0, _fov_kick + 5.5)
			_boost_flash_t = 0.85
			droplet.trigger_boost_flash()
			audio.play_glass_ramp()
			var rk: String = str(_active_rail.get("kind", "palm_rail"))
			match rk:
				"aurora_rail": hud.show_toast("AURORA SKY RAIL!")
				"oasis_rail": hud.show_toast("OASIS SKY RAIL!")
				"coral_rail": hud.show_toast("CORAL ARCH RAIL!")
				"sakura_rail": hud.show_toast("SAKURA SKY RAIL!")
				"metro_rail": hud.show_toast("GLASS SKYWALK RAIL!")
				_: hud.show_toast("PALM SKY RAIL!")
			return

	var target_lat: float = steer * STEER_MAX_LAT
	var lat_rate: float = 12.5 if _grounded else 8.8
	_lat_vel = lerpf(_lat_vel, target_lat, minf(1.0, dt * lat_rate))
	_vel.x = _lat_vel

	if _grounded:
		_coyote_timer = 0.11
		_air_time = 0.0
		_slamming = false
		_prev_slam = false
		_was_slamming_air = false
		_air_dashes_left = int(_stats["air_dashes"])

		if not slam_held and jump_pressed and bool(_stats["has_jump"]):
			_grounded = false
			_in_water = false
			_vel.y = JUMP_V * float(_stats["jump_power"])
			audio.play_bounce()
			return

		var cur_zone_i: int = (_start_biome_idx + int(floor(maxf(0.0, -_pos.z) / TerrainCourse.ZONE_LEN))) % BIOMES.size()
		var is_frozen_biome: bool = bool(BIOMES[cur_zone_i].get("frozen_rivers", false))
		_in_water = course.is_in_water(_pos.x, _pos.y, _pos.z)
		_on_frozen_ice = _in_water and is_frozen_biome

		if _on_frozen_ice:
			# Crystal Alpine frozen river: NEVER dissolves Gary! Super low-friction crystalline ice glide!
			_fast_skimming = false
			_dissolve_warn_shown = false
			_dissolve_pct = maxf(0.0, _dissolve_pct - dt * 3.0)
			if not _ice_toast_shown:
				_ice_toast_shown = true
				droplet.trigger_ice_sparkle()
				audio.play_ice_sparkle()
				hud.show_toast("ICE GLIDE!")
		elif _in_water:
			_ice_toast_shown = false
			# Live dynamic 3D water ripples radiating around Gary!
			_water_ripple_pos = _pos
			_water_ripple_t += dt
			_water_ripple_amp = lerpf(_water_ripple_amp, 1.0, minf(1.0, dt * 10.0))
			if not _was_in_water:
				droplet.trigger_water_splash(clampf(_speed / 36.0, 0.65, 1.35))
				audio.play_water_splash(clampf(_speed / 36.0, 0.65, 1.35))
			var kmh_now: float = _speed * 3.6
			if kmh_now >= SKIM_MIN_SPEED_KMH:
				# Fast crossing (>= 120 km/h): hydrodynamic hydroplane lift, twin side wakes & rhythmic wave micro-skip!
				_fast_skimming = true
				_skim_intensity = lerpf(_skim_intensity, 1.0, minf(1.0, dt * 18.0))
				_dissolve_warn_shown = false
				_dissolve_pct = maxf(0.0, _dissolve_pct - dt * 2.4)
				if not _river_toast_shown:
					_river_toast_shown = true
					audio.play_skim()
					hud.show_toast("HYDRO SKIM!")
			else:
				# Slow crossing (< 120 km/h): buoyant wading sink & bob while dissolving!
				_fast_skimming = false
				if not _dissolve_warn_shown:
					_dissolve_warn_shown = true
					hud.show_toast("TOO SLOW! SPEED UP!")
				var slow_frac: float = clampf(1.0 - kmh_now / SKIM_MIN_SPEED_KMH, 0.0, 1.0)
				var dissolve_rate: float = lerpf(0.46, 0.88, slow_frac)
				_dissolve_pct += dissolve_rate * dt
				if _dissolve_pct >= 1.0:
					_handle_river_dissolve()
					return
		else:
			if _was_in_water and not is_frozen_biome:
				droplet.trigger_water_splash(0.75)
				audio.play_water_splash(0.75)
			_fast_skimming = false
			_river_toast_shown = false
			_ice_toast_shown = false
			_dissolve_warn_shown = false
			_water_skim_timer = 0.0
			_dissolve_pct = maxf(0.0, _dissolve_pct - dt * 2.6)
		_was_in_water = _in_water

		var slope: float = course.surface_slope_at(_pos.x, _pos.z)
		var accel_down: float = -GRAVITY * slope * 1.12
		var skim_mult: float = float(_stats.get("skim_speed", 1.0))
		var base_push: float = (5.95 * skim_mult if _on_frozen_ice else (3.57 * float(_stats["accel"]) * (skim_mult if _fast_skimming else 1.0))) if (_speed < 20.4 or _on_frozen_ice or _fast_skimming) else 0.0
		var fric_rate: float = GROUND_FRICTION * (0.08 if _on_frozen_ice else (0.18 if _fast_skimming else (0.75 if _in_water else 1.0)))
		_speed += (accel_down + base_push - _speed * fric_rate) * dt

		var max_spd: float = float(_stats["top_speed"])
		# v0.11.2 True Earned-Speed Haste physics: gentle natural decay so Perfect dive surges sustain across hills!
		if _speed > max_spd:
			_speed -= (_speed - max_spd) * minf(1.0, dt * 0.16)
		_speed = maxf(MIN_SPEED, _speed)

		_vel.z = -_speed
		_pos.z += _vel.z * dt
		_pos.x += _lat_vel * dt
		_clamp_lateral()

		var d_now: float = -_pos.z
		var k_s: float = (course.surface_slope_at(_pos.x, -(d_now + 1.5)) - course.surface_slope_at(_pos.x, -(d_now - 1.5))) / 3.0
		if not slam_held and not _in_water and _speed > 15.0 and -k_s * _speed * _speed > GRAVITY * 0.60:
			_grounded = false
			var ramp_lift: float = minf(slope * 4.8, 5.6) if slope > 0.08 else 0.0
			_vel.y = clampf(slope * _speed * 1.12 + ramp_lift, -3.0, MAX_CREST_LAUNCH_VY)
			_lip_boost_window = 0.32
			return

		var g_surf_y: float = course.surface_height_at(_pos.x, _pos.z)
		var r_hit: Dictionary = {} if slam_held else course.get_rideable_surface(_pos.x, g_surf_y + 0.5, _pos.z)
		if not r_hit.is_empty() and (bool(r_hit.get("is_ramp", false)) or bool(r_hit.get("is_bouncy", false))):
			_apply_rideable_launch(r_hit)
			return
		_pos.y = g_surf_y
		_vel.y = clampf(slope * _speed, -12.0, MAX_CREST_LAUNCH_VY)
	else:
		_air_time += dt
		_in_water = false
		_fast_skimming = false
		_river_toast_shown = false
		_dissolve_warn_shown = false
		_water_skim_timer = 0.0
		_dissolve_pct = maxf(0.0, _dissolve_pct - dt * 2.6)

		if jump_pressed and bool(_stats["has_jump"]) and _coyote_timer > 0.0:
			_coyote_timer = 0.0
			_vel.y = JUMP_V * float(_stats["jump_power"])
			audio.play_bounce()
		elif _coyote_timer > 0.0:
			_coyote_timer = maxf(0.0, _coyote_timer - dt)

		var pre_gy: float = course.surface_height_at(_pos.x, _pos.z)
		if slam_held:
			if (_pos.y - pre_gy) <= 1.6 and _vel.y <= 2.0 and _air_time < 0.14:
				# Already right on the slope while holding DROP -> stay cleanly glued without sound glitch!
				_pos.y = pre_gy
				_grounded = true
				_slamming = false
				_prev_slam = true
				_vel.y = clampf(course.surface_slope_at(_pos.x, _pos.z) * _speed, -12.0, 0.0)
				return
			if not _prev_slam and _air_time >= 0.10 and (_pos.y - pre_gy) > 1.8:
				_vel.y = minf(_vel.y - 26.0, SLAM_INITIAL_KICK)
				audio.play_dive()
			_slamming = true
			_was_slamming_air = true
			_prev_slam = true
			_vel.y = maxf(SLAM_DOWN_V, _vel.y - GRAVITY * SLAM_GRAVITY_MULT * dt)
			_speed = minf(float(_stats["top_speed"]) * 1.28, _speed + 4.5 * dt)
		else:
			_slamming = false
			_prev_slam = false
			# Haste-style airy apex hangtime: gentler gravity near apex for panoramic slope reading!
			var grav_mult: float = 0.66 if absf(_vel.y) < 7.5 else (0.80 if _vel.y > 0.0 else 0.94)
			_vel.y -= GRAVITY * grav_mult * dt

		_speed = maxf(MIN_SPEED * 0.85, _speed - _speed * AIR_DRAG * dt)
		_vel.z = -_speed
		_pos.z += _vel.z * dt
		_pos.x += _lat_vel * dt
		_pos.y += _vel.y * dt
		_clamp_lateral()

		if _vel.y <= 6.0:
			var hit: Dictionary = course.get_rideable_surface(_pos.x, _pos.y, _pos.z)
			if not hit.is_empty():
				_apply_rideable_launch(hit)
				return

		var ground_y: float = course.surface_height_at(_pos.x, _pos.z)
		if _pos.y <= ground_y:
			_pos.y = ground_y
			_grounded = true
			var slope: float = course.surface_slope_at(_pos.x, _pos.z)
			var impact: float = absf(_vel.y)
			_grass_squash = clampf(impact / 22.0, 0.35, 1.0)
			var lz: int = (_start_biome_idx + int(floor(maxf(0.0, -_pos.z) / TerrainCourse.ZONE_LEN))) % BIOMES.size()
			if course.is_in_water(_pos.x, _pos.y, _pos.z) and not bool(BIOMES[lz].get("frozen_rivers", false)):
				_water_ripple_pos = _pos
				_water_ripple_amp = 1.0
				droplet.trigger_water_splash(clampf(impact / 18.0, 0.75, 1.35))
				audio.play_water_splash(clampf(impact / 18.0, 0.75, 1.35))

			var v_dir := Vector2(-_vel.z, _vel.y).normalized()
			var g_dir := Vector2(1.0, slope).normalized()
			var angle_deg: float = rad_to_deg(acos(clampf(v_dir.dot(g_dir), -1.0, 1.0)))

			if _air_time >= 0.18 and impact >= 8.0 and _land_sfx_cd <= 0.0 and slope < -0.04 and (angle_deg < PERFECT_ANGLE_DEG or (_was_slamming_air and slope < -0.07)):
				_land_sfx_cd = 0.22
				# PERFECT: convert downward dive velocity directly into a sustained forward speed surge!
				var raw_boost: float = (12.5 + impact * 0.62) * float(_stats["landing_boost"])
				var eff_boost: float = raw_boost / (1.0 + maxf(0.0, _speed - 62.0) * 0.045)
				_speed = minf(84.0, _speed + eff_boost)
				_fov_kick = minf(14.0, _fov_kick + 8.5)
				_boost_flash_t = 1.0
				_cam_shake = clampf(0.24 + impact * 0.010, 0.22, 0.58)
				droplet.trigger_boost_flash()
				droplet.trigger_squash(clampf(0.90 + impact * 0.025, 0.90, 1.42))
				audio.play_land(true, clampf(impact / 26.0, 0.45, 1.0))
				if bool(_stats.get("double_drop_nova", false)):
					_dash_cd = 0.0
					_air_dashes_left = int(_stats["air_dashes"])
					hud.show_toast("NOVA HYDRO BOOST!")
				else:
					hud.show_toast("PERFECT!")
			elif _air_time >= 0.18 and impact >= 8.0 and _land_sfx_cd <= 0.0:
				_land_sfx_cd = 0.22
				if angle_deg < GOOD_ANGLE_DEG and slope <= 0.04:
					# GOOD: preserves current speed cleanly
					_cam_shake = clampf(0.10 + impact * 0.005, 0.08, 0.26)
					droplet.trigger_squash(clampf(0.45 + impact * 0.020, 0.45, 1.05))
					audio.play_land(false, clampf(impact / 30.0, 0.25, 0.85))
					hud.show_toast("GOOD")
				else:
					# BAD (flat slam or upslope impact): visibly bleeds 35% of speed so Dive timing genuinely matters!
					_speed = maxf(MIN_SPEED, _speed * 0.65)
					_cam_shake = clampf(0.28 + impact * 0.012, 0.26, 0.60)
					droplet.trigger_squash(1.38)
					audio.play_land(false, 1.0)
					hud.show_toast("BAD LANDING")

			_slamming = false
			_prev_slam = false
			_was_slamming_air = false
			_vel.y = clampf(slope * _speed, -12.0, MAX_CREST_LAUNCH_VY)

func _clamp_lateral() -> void:
	var cx: float = course.center_x(-_pos.z)
	var max_offset: float = 48.0
	if _pos.x < cx - max_offset:
		_pos.x = cx - max_offset
		_lat_vel = maxf(0.0, _lat_vel)
	elif _pos.x > cx + max_offset:
		_pos.x = cx + max_offset
		_lat_vel = minf(0.0, _lat_vel)

func _apply_rideable_launch(hit: Dictionary) -> void:
	var kind: String = str(hit.get("kind", "rock"))
	var r_mult: float = float(_stats.get("ramp_boost", 1.0))
	_grounded = false
	_pos.y = float(hit["top_y"]) + 0.32
	_vel.y = clampf(float(hit.get("launch_vy", 18.0)) * r_mult, 12.0, 32.0)
	_speed = minf(float(_stats["top_speed"]) * 1.32, _speed + float(hit.get("launch_boost", 8.0)) * r_mult)
	if bool(hit.get("is_ramp", false)):
		_lip_boost_window = 0.34
	_air_time = 0.06
	_slamming = false
	_was_slamming_air = false
	_prev_slam = false
	_fov_kick = minf(14.0, _fov_kick + 7.5)
	_boost_flash_t = 0.90
	_cam_shake = 0.36
	droplet.trigger_boost_flash()
	droplet.trigger_squash(0.95)

	if kind == "aero_dome" or kind == "setpiece_beachball" or kind == "setpiece_duck":
		course.trigger_dome_bounce_fx(hit)
		audio.play_aero_bounce()
	elif kind == "giant_palm":
		audio.play_glass_ramp()
	else:
		audio.play_bounce()

	match kind:
		"glass_ramp":
			hud.show_toast("GLASS RAMP!")
		"aero_dome":
			hud.show_toast("AERO BOUNCE!")
		"setpiece_surfboard":
			hud.show_toast("SURF LAUNCH!")
		"setpiece_beachball":
			hud.show_toast("BEACH BOUNCE!")
		"setpiece_duck":
			hud.show_toast("DUCKY BOUNCE!")
		"setpiece_crt":
			hud.show_toast("RETRO SKIM!")
		"setpiece_boombox":
			hud.show_toast("BOOM BOUNCE!")
		"giant_palm":
			hud.show_toast("PALM GLIDE!")
		"root_ramp":
			hud.show_toast("ROOT LAUNCH!")
		_:
			hud.show_toast("RAMP LAUNCH!")

func _update_camera(dt: float, steer: float) -> void:
	var slope: float = course.surface_slope_at(_pos.x, _pos.z)
	var gy: float = course.surface_height_at(_pos.x, _pos.z)
	var air_h: float = maxf(0.0, _pos.y - gy)
	var air_01: float = clampf(air_h / 24.0, 0.0, 1.0)
	var dive_01: float = 1.0 if (_slamming and not _grounded) else 0.0

	# v0.11.0 Haste-style wide-angle panoramic camera:
	# Pulls back & higher during big air so upcoming rolling waves, glass ramps, domes & set-pieces read clearly!
	var speed_pullback: float = clampf((_speed - 18.0) * 0.085, 0.0, 3.6)
	var air_pullback: float = air_01 * 5.6
	var target_dist: float = clampf(11.4 + speed_pullback + air_pullback - dive_01 * 1.4, 10.6, 20.0)
	_cam_dist = lerpf(_cam_dist, target_dist, minf(1.0, dt * (8.5 if _grounded else 4.8)))

	var cam_z: float = _pos.z + _cam_dist
	var target_x: float = _pos.x + steer * 1.55
	var uphill_drop: float = clampf(slope * 2.8, 0.0, 1.4)
	var air_lift: float = air_01 * 6.8
	var target_y: float = _pos.y + 5.6 + air_lift + dive_01 * 1.6 - uphill_drop

	if not _cam_pos.is_finite():
		_cam_pos = Vector3(target_x, target_y, cam_z)

	_cam_pos.x = lerpf(_cam_pos.x, target_x, minf(1.0, dt * 10.5))
	_cam_pos.y = lerpf(_cam_pos.y, target_y, minf(1.0, dt * (9.0 if _grounded else 5.8)))
	_cam_pos.z = cam_z

	# Hard safety clamps relative to Gary & terrain height
	_cam_pos.x = clampf(_cam_pos.x, _pos.x - 5.5, _pos.x + 5.5)
	var cam_gy: float = course.surface_height_at(_cam_pos.x, _cam_pos.z)
	_cam_pos.y = maxf(_cam_pos.y, cam_gy + 2.8)

	# Subtle damped landing / bounce shake
	_cam_shake = maxf(0.0, _cam_shake - dt * 3.8)
	var shake_t: float = float(Time.get_ticks_msec()) * 0.055
	var shake_vec := Vector3(cos(shake_t * 1.3) * 0.28, sin(shake_t * 1.9) * 0.55, 0.0) * _cam_shake

	# Dynamic downward look-ahead pitch during high launches & steep dives
	var look_ahead: float = lerpf(24.0, 44.0, air_01) - dive_01 * 6.0
	var look_z: float = _pos.z - look_ahead
	var steep_drop: float = clampf(-slope * 9.5, 0.0, 5.2)
	var look_drop: float = air_01 * 6.8 + dive_01 * 6.4 + steep_drop
	var target_look := Vector3(_pos.x + steer * 2.4, _pos.y + 1.4 - uphill_drop * 0.3 - look_drop, look_z)
	if not _cam_look.is_finite():
		_cam_look = target_look
	_cam_look.x = lerpf(_cam_look.x, target_look.x, minf(1.0, dt * 12.0))
	_cam_look.y = lerpf(_cam_look.y, target_look.y, minf(1.0, dt * 9.5))
	_cam_look.z = look_z

	cam.global_position = _cam_pos + shake_vec
	_safe_look(_cam_look)

	# Dynamic wide-angle / fisheye-feel FOV (76 deg base -> up to 98+ deg at high speed/boost/dive!)
	var speed_fov: float = clampf((_speed - 18.0) * 0.52, 0.0, 22.0)
	var target_fov: float = clampf(76.0 + speed_fov + dive_01 * 6.5 + air_01 * 4.0, 76.0, 102.0)
	_fov_kick = maxf(0.0, _fov_kick - dt * 13.5)
	cam.fov = lerpf(cam.fov, clampf(target_fov + _fov_kick, 74.0, 108.0), minf(1.0, dt * 6.5))

	# Crisp screen-edge radial speed lines + boost edge flash!
	_boost_flash_t = maxf(0.0, _boost_flash_t - dt * 2.4)
	var spd_kmh: float = _speed * 3.6
	var target_sl: float = clampf((spd_kmh - 88.0) / 110.0, 0.0, 0.90) + dive_01 * 0.42 + _boost_flash_t * 0.35
	_speed_lines_cur = lerpf(_speed_lines_cur, clampf(target_sl, 0.0, 1.0), minf(1.0, dt * 9.0))
	hud.update_speed_lines(_speed_lines_cur, dive_01, _boost_flash_t)

func _compute_alignment_score() -> float:
	if _grounded or _on_rail:
		return 0.0
	var look_z: float = _pos.z - clampf(_speed * 0.12, 1.5, 6.0)
	var slope: float = course.surface_slope_at(_pos.x, look_z)
	var v_dir := Vector2(maxf(4.0, -_vel.z), _vel.y).normalized()
	var g_dir := Vector2(1.0, slope).normalized()
	var angle_deg: float = rad_to_deg(acos(clampf(v_dir.dot(g_dir), -1.0, 1.0)))
	# Upslope or harsh steep angle mismatch -> BAD (-1.0) even if holding DROP!
	if slope > 0.04 or angle_deg > GOOD_ANGLE_DEG:
		var bad_mag: float = clampf((angle_deg - GOOD_ANGLE_DEG) / 20.0 + maxf(0.0, slope) * 3.2, 0.45, 1.0)
		return -bad_mag
	# Clean downslope trajectory match -> PERFECT (+0.65..+1.0)!
	var perf_thresh: float = PERFECT_ANGLE_DEG * (1.25 if _slamming else 1.0)
	if slope < -0.05 and angle_deg < perf_thresh:
		return clampf(1.0 - (angle_deg / maxf(1.0, perf_thresh)) * 0.30, 0.68, 1.0)
	return clampf((GOOD_ANGLE_DEG - angle_deg) / maxf(1.0, GOOD_ANGLE_DEG) * 0.40 - 0.12, -0.35, 0.35)


func _update_loading(dt: float) -> void:
	_loading_timer += dt
	if not _loading_built and _loading_timer >= 0.06:
		_loading_built = true
		_begin_stage(_stage_num)
		_state = "loading"
		hud.show_loading_screen(str(BIOMES[_start_biome_idx]["name"]))
		if audio != null:
			audio.set_biome_music(_start_biome_idx)
	var pct: float = clampf(_loading_timer / 1.35, 0.12, 1.0)
	hud.set_loading_progress(pct)
	if _loading_built and _loading_timer >= 1.35:
		hud.hide_loading_screen()
		hud.show_gameplay()
		_state = "play"

func _apply_finale_atmosphere(d: float) -> void:
	if finale == null or not finale.built:
		return
	var dark: float = finale.get_darkness_factor(d)
	var in_deep: bool = (d >= finale.start_d + 16.0)
	if course != null:
		course.visible = not in_deep
	if skyline != null:
		skyline.visible = not in_deep
	if dark <= 0.001:
		if _sun:
			_sun.light_energy = 1.45
		if _env:
			_env.ambient_light_energy = 0.65
		return
	var cave_dark := Color(0.02, 0.03, 0.07)
	var cave_fog := Color(0.03, 0.06, 0.12)
	if _sky_mat:
		_sky_mat.set_shader_parameter("zenith_color", (_sky_mat.get_shader_parameter("zenith_color") as Color).lerp(cave_dark, dark))
		_sky_mat.set_shader_parameter("mid_sky_color", (_sky_mat.get_shader_parameter("mid_sky_color") as Color).lerp(cave_dark, dark))
		_sky_mat.set_shader_parameter("horizon_color", (_sky_mat.get_shader_parameter("horizon_color") as Color).lerp(cave_fog, dark))
		_sky_mat.set_shader_parameter("ground_bounce", (_sky_mat.get_shader_parameter("ground_bounce") as Color).lerp(cave_dark, dark))
	if _env:
		_env.fog_light_color = _env.fog_light_color.lerp(cave_fog, dark)
		_env.ambient_light_energy = lerpf(0.65, 0.24, dark)
	if _sun:
		_sun.light_energy = lerpf(1.45, 0.22, dark)

func _trigger_finale_fall_gameover() -> void:
	_state = "gameover"
	_fast_skimming = false
	_in_water = false
	audio.play_crash_bubble_pop()
	audio.set_bgm_ducked(true)
	audio.update_continuous_loops(0.1, 0.0, false, false, false)
	hud.update_speed_lines(0.0, 0.0, 0.0)
	hud.show_gameover(_stage_num, _coins, int(round(maxf(0.0, -_pos.z))))

func _update_finale_gameplay(dt: float) -> void:
	var steer: float = hud.steer_value
	var slam_held: bool = hud.drop_held
	var cur_d: float = maxf(0.0, -_pos.z)
	var fr: Dictionary = finale.sample_track_frame(cur_d)
	if not bool(fr.get("active", false)):
		return

	var fd: float = float(fr["fd"])
	var phase: String = str(fr["phase"])
	var center: Vector3 = fr["center"]
	var right: Vector3 = fr["right"]
	var up: Vector3 = fr["up"]
	var hw: float = float(fr["half_w"])
	var bank: float = float(fr["bank_rad"])
	var has_floor: bool = bool(fr["has_floor"])

	if fd >= CavernFinale.LAKE_ENTRY_FD:
		_cam_roll = 0.0
		_enter_sanctuary(true)
		return

	if phase == "spiral":
		if fd < CavernFinale.SPIRAL_START_FD + 26.0:
			_speed = maxf(_speed, 30.0)
		else:
			_speed = clampf(_speed + (2.4 if not slam_held else 4.2) * dt - _speed * 0.018 * dt, 12.0, float(_stats["top_speed"]))
		_pos.z -= _speed * dt
		_spiral_u += steer * STEER_MAX_LAT * 0.55 * dt
		if absf(_spiral_u) > hw + 0.65 or (bank > deg_to_rad(105.0) and _speed < 15.0):
			_trigger_finale_fall_gameover()
			return
		var fr_next: Dictionary = finale.sample_track_frame(-_pos.z)
		var c2: Vector3 = fr_next["center"]
		var rt2: Vector3 = fr_next["right"]
		var up2: Vector3 = fr_next["up"]
		var bank2: float = float(fr_next["bank_rad"])
		_pos = c2 + rt2 * _spiral_u + up2 * 0.85
		_vel = Vector3(0.0, 0.0, -_speed)
		_grounded = true
		droplet.global_position = _pos
		droplet.update_visual(dt, _vel, steer, true, false, false, _pos.y, false, 0.0, false, 0.0, up2)
		_cam_roll = lerpf(_cam_roll, bank2 * 0.72, minf(1.0, dt * 6.5))
		var cam_target: Vector3 = _pos + up2 * 5.2 + Vector3(0.0, 0.0, 12.2)
		var look_target: Vector3 = c2 + up2 * 1.4 + Vector3(0.0, 0.0, -24.0)
		_cam_pos = _cam_pos.lerp(cam_target, minf(1.0, dt * 8.0))
		_cam_look = _cam_look.lerp(look_target, minf(1.0, dt * 10.0))
		cam.global_position = _cam_pos
		var cam_up: Vector3 = Vector3(-sin(_cam_roll), cos(_cam_roll), 0.0).normalized()
		if _cam_pos.distance_squared_to(_cam_look) > 0.01:
			cam.look_at(_cam_look, cam_up)
		hud.update_stats(_stage_num, clampf(fd / CavernFinale.TOTAL_LEN, 0.0, 1.0), int(round(_speed * 3.6)), _coins, 0.0)
		return

	_cam_roll = lerpf(_cam_roll, 0.0, minf(1.0, dt * 6.0))
	var target_lat: float = steer * STEER_MAX_LAT * 0.72
	_lat_vel = lerpf(_lat_vel, target_lat, minf(1.0, dt * 11.0))
	_speed = clampf(_speed + (3.2 if _grounded else -0.4) * dt, MIN_SPEED, float(_stats["top_speed"]))
	_pos.z -= _speed * dt
	_pos.x += _lat_vel * dt

	var fr2: Dictionary = finale.sample_track_frame(-_pos.z)
	var c_now: Vector3 = fr2["center"]
	var hw_now: float = float(fr2["half_w"])
	var has_fl: bool = bool(fr2["has_floor"])
	var on_path: bool = has_fl and absf(_pos.x - c_now.x) <= hw_now + 0.55

	if _grounded:
		if not on_path:
			_grounded = false
			_vel.y = -2.0
		else:
			_pos.y = c_now.y
			_vel.y = 0.0
			_spiral_u = clampf(_pos.x - c_now.x, -hw_now, hw_now)
			var rhit: Dictionary = fr2["ramp_hit"]
			if not rhit.is_empty() and _finale_ramp_cd <= 0.0:
				_finale_ramp_cd = 0.42
				_grounded = false
				_vel.y = float(rhit["launch_vy"])
				_speed = minf(float(_stats["top_speed"]) * 1.18, _speed + float(rhit["launch_boost"]))
				_fov_kick = minf(10.0, _fov_kick + 5.0)
				droplet.trigger_boost_flash()
				audio.play_glass_ramp()
				hud.show_toast("RAMP %d/3!" % int(rhit["idx"]))
	else:
		var g_mult: float = 2.6 if slam_held else 0.92
		_vel.y -= GRAVITY * g_mult * dt
		_pos.y += _vel.y * dt
		if on_path and _pos.y <= c_now.y + 0.35 and _vel.y <= 2.0:
			_pos.y = c_now.y
			_vel.y = 0.0
			_grounded = true
			_spiral_u = clampf(_pos.x - c_now.x, -hw_now, hw_now)
			if slam_held:
				_speed = minf(float(_stats["top_speed"]) * 1.15, _speed + 5.5)
				hud.show_toast("CLEAN LANDING!")
		elif _pos.y < c_now.y - 7.5:
			_trigger_finale_fall_gameover()
			return

	_vel.x = _lat_vel
	_vel.z = -_speed
	droplet.global_position = _pos
	droplet.update_visual(dt, _vel, steer, _grounded, slam_held, false, c_now.y, false, 0.0, false, 0.0, Vector3.UP)
	_update_camera(dt, steer)
	hud.update_stats(_stage_num, clampf(fd / CavernFinale.TOTAL_LEN, 0.0, 1.0), int(round(_speed * 3.6)), _coins, 0.0)

func _update_finale_victory(dt: float) -> void:
	_finale_victory_t += dt
	if finale != null and finale.built:
		finale.animate(dt)
		_apply_finale_atmosphere(finale.start_d + CavernFinale.LAKE_CENTER_FD)
		var lc: Vector3 = finale.get_lake_center()
		var ang: float = _finale_victory_t * 0.24 + 0.55
		var cam_p := lc + Vector3(sin(ang) * 32.0, 14.5, cos(ang) * 32.0)
		cam.global_position = cam_p
		_safe_look(lc + Vector3(0.0, 0.5, 0.0))
		droplet.global_position = lc + Vector3(cos(_finale_victory_t * 0.6) * 5.0, 0.35 + sin(_finale_victory_t * 2.2) * 0.12, sin(_finale_victory_t * 0.6) * 5.0)
		droplet.update_visual(dt, Vector3(0.0, 0.0, -10.0), 0.0, true, false, true, lc.y, false)

func jump_to_finale_phase(phase: String) -> void:
	_start_biome_idx = TerrainCourse.METRO_BIOME_IDX
	_start_new_run(true)
	if finale == null or not finale.built:
		return
	var target_fd: float = 40.0
	match phase:
		"tunnel":
			target_fd = 60.0
		"zigzag_ramps":
			target_fd = 330.0
		"spiral":
			target_fd = 615.0
		"sanctuary":
			target_fd = CavernFinale.LAKE_ENTRY_FD + 10.0
	var d_abs: float = finale.start_d + target_fd
	var fr: Dictionary = finale.sample_track_frame(d_abs)
	var c: Vector3 = fr["center"]
	var up: Vector3 = fr["up"]
	_pos = c + up * 0.9
	_speed = 32.0
	_vel = Vector3(0.0, 0.0, -_speed)
	_spiral_u = 0.0
	_grounded = true
	_state = "play"
	_apply_finale_atmosphere(d_abs)
	droplet.global_position = _pos
	if phase == "spiral":
		var bank: float = float(fr["bank_rad"])
		_cam_roll = bank * 0.72
		_cam_pos = _pos + up * 6.5 + Vector3(0.0, 0.0, 15.0)
		_cam_look = c + up * 1.0 + Vector3(0.0, 0.0, -28.0)
		cam.global_position = _cam_pos
		var cam_up := Vector3(-sin(_cam_roll), cos(_cam_roll), 0.0).normalized()
		cam.look_at(_cam_look, cam_up)
	elif phase == "sanctuary":
		_state = "finale_victory"
		_finale_victory_t = 0.0
		hud.show_finale_victory(_coins, int(round(d_abs)))
		_update_finale_victory(0.1)
	else:
		_cam_pos = _pos + Vector3(0.0, 9.5, 19.0)
		_cam_look = c + Vector3(0.0, 0.5, -38.0)
		cam.global_position = _cam_pos
		_safe_look(_cam_look)


# ==============================================================================
# v0.14.1: INTERACTIVE FREE-SWIM SANCTUARY LAKE HUB CONTROLLER
# ==============================================================================
func _enter_sanctuary(from_finale: bool = false) -> void:
	_state = "sanctuary"
	_cam_roll = 0.0
	if course != null:
		course.visible = false
	if finale != null:
		finale.visible = false
	if skyline != null:
		skyline.visible = false
	if _sakura_petals != null:
		_sakura_petals.emitting = true
	if _lagoon_bubbles != null:
		_lagoon_bubbles.emitting = false

	sanctuary.global_position = Vector3.ZERO
	sanctuary.visible = true
	sanctuary.build_hub(_selected_fish)
	sanctuary.set_mood(_sanctuary_mood)

	_pos = Vector3(0.0, 0.22, 22.0)
	_vel = Vector3.ZERO
	_sanctuary_yaw = 0.0
	_sanctuary_cam_yaw = 0.0
	_sanctuary_pitch = 0.0
	_sanctuary_bank = 0.0
	_sanctuary_speed = 0.0
	_sanctuary_vy = 0.0
	_sanctuary_airborne = false
	_sanctuary_breach_cd = 0.0

	droplet.reset_from_crash()
	droplet.set_fish_type(_selected_fish)
	droplet.set_sanctuary_mode(true)
	droplet.global_position = _pos
	droplet.trigger_water_splash(1.1)
	sanctuary.trigger_water_ripple(_pos)

	audio.set_biome_music(0)
	audio.set_bgm_ducked(false)
	audio.play_water_splash(1.0)
	if from_finale:
		audio.play_fish_unlock()

	hud.show_sanctuary(_sanctuary_mood)
	hud.update_sanctuary_school(0)
	hud.show_toast("SANCTUARY LAKE REACHED!" if from_finale else "WELCOME TO SANCTUARY LAKE!")

	# Snap camera cleanly behind fish looking across the sunken glass arch & waterfall!
	_cam_pos = _pos + Vector3(0.0, 6.2, 14.5)
	_cam_look = _pos + Vector3(0.0, 1.2, -16.0)
	cam.global_position = _cam_pos
	cam.fov = 68.0
	_safe_look(_cam_look)

func _exit_sanctuary() -> void:
	if sanctuary != null:
		sanctuary.visible = false
		sanctuary.clear_hub()
	if course != null:
		course.visible = true
	if finale != null:
		finale.visible = true
	if skyline != null:
		skyline.visible = true
	if droplet != null:
		droplet.set_sanctuary_mode(false)

func _on_sanctuary_mood_cycle() -> void:
	_sanctuary_mood = (_sanctuary_mood + 1) % 3
	if sanctuary != null:
		sanctuary.set_mood(_sanctuary_mood)
	hud.set_sanctuary_mood(_sanctuary_mood)
	audio.play_bubble_pop()
	var m_names := ["FRUTIGER NOON", "SAKURA SUNSET", "BIOLUMINESCENT STARLIGHT"]
	hud.show_toast(m_names[_sanctuary_mood])

func _on_sanctuary_fish_bumped(fish_entry: Dictionary) -> void:
	if _state != "sanctuary":
		return
	audio.play_bubble_pop()
	hud.show_fish_discover_popup(fish_entry)

func _on_sanctuary_fish_switch(fish_id: String) -> void:
	var fid: String = PlayerDroplet.normalize_fish_id(fish_id)
	_selected_fish = fid
	_save_settings()
	droplet.set_fish_type(fid)
	droplet.set_sanctuary_mode(true)
	hud.set_selected_fish(fid)
	if sanctuary != null:
		sanctuary.on_player_switched_fish(fid)
		hud.update_sanctuary_school(sanctuary.get_following_count())
	audio.play_fish_unlock()
	var fname: String = fid.to_upper()
	for f in PlayerDroplet.FISH_CATALOG:
		if str(f["id"]) == fid:
			fname = str(f["name"]).to_upper()
			break
	hud.show_toast("SWIMMING AS %s!" % fname)

func _on_sanctuary_fish_dismiss(fish_id: String) -> void:
	if sanctuary != null:
		sanctuary.greet_and_follow(fish_id)
		hud.update_sanctuary_school(sanctuary.get_following_count())
	audio.play_bubble_pop()
	hud.show_toast("JOINED YOUR FISH SCHOOL!")

func _on_sanctuary_portal_entered(biome_idx: int) -> void:
	if _state != "sanctuary":
		return
	_start_biome_idx = clampi(biome_idx, 0, BIOMES.size() - 1)
	hud.set_selected_level(_start_biome_idx, false)
	audio.play_biome_gate()
	_start_new_run(false)

func _on_sanctuary_geyser(_gpos: Vector3) -> void:
	if _state != "sanctuary":
		return
	_sanctuary_airborne = true
	_sanctuary_vy = 19.5
	_sanctuary_speed = maxf(_sanctuary_speed, 13.0)
	droplet.trigger_water_splash(1.2)
	audio.play_geyser_launch()
	hud.show_toast("BUBBLE GEYSER!")

func _on_sanctuary_chime(note_idx: int) -> void:
	audio.play_water_chime(note_idx)

func trigger_sanctuary_breach() -> void:
	if _state != "sanctuary" or _sanctuary_airborne or _sanctuary_breach_cd > 0.0:
		return
	_sanctuary_airborne = true
	_sanctuary_breach_cd = 0.85
	_sanctuary_vy = 13.8
	_sanctuary_speed = maxf(_sanctuary_speed, 19.5)
	droplet.trigger_water_splash(1.15)
	sanctuary.trigger_water_ripple(_pos)
	audio.play_fish_leap()
	audio.play_water_splash(0.95)
	hud.show_toast("BREACH JUMP!")

func _update_sanctuary(dt: float) -> void:
	if sanctuary == null or not sanctuary.built:
		return
	var popup_open: bool = hud.is_fish_discover_open()
	var steer: float = 0.0 if popup_open else hud.steer_value
	var swim_held: bool = false if popup_open else hud.drop_held
	var breach_p: bool = false if popup_open else hud.dash_pressed
	hud.consume_one_shot_inputs()

	if _sanctuary_breach_cd > 0.0:
		_sanctuary_breach_cd = maxf(0.0, _sanctuary_breach_cd - dt)
	if breach_p:
		trigger_sanctuary_breach()

	# Smooth 360-degree joystick turning + SWIM thrust!
	var turn_rate: float = 2.45 if not _sanctuary_airborne else 1.15
	_sanctuary_yaw -= steer * turn_rate * dt
	var target_spd: float = 17.5 if swim_held else (12.0 if _sanctuary_airborne else 0.0)
	var accel_rate: float = 5.8 if swim_held else (0.55 if _sanctuary_airborne else 3.2)
	_sanctuary_speed = lerpf(_sanctuary_speed, target_spd, minf(1.0, dt * accel_rate))

	var fwd := Vector3(-sin(_sanctuary_yaw), 0.0, -cos(_sanctuary_yaw))
	_vel = fwd * _sanctuary_speed

	if _sanctuary_airborne:
		_sanctuary_vy -= 26.5 * dt
		_pos.y += _sanctuary_vy * dt
		if _pos.y <= 0.22 and _sanctuary_vy < 0.0:
			_pos.y = 0.22
			_sanctuary_vy = 0.0
			_sanctuary_airborne = false
			droplet.trigger_water_splash(1.25)
			sanctuary.trigger_water_ripple(_pos)
			audio.play_water_splash(1.15)
	else:
		_pos.y = lerpf(_pos.y, 0.22, minf(1.0, dt * 8.0))
		_sanctuary_vy = 0.0

	_pos.x += _vel.x * dt
	_pos.z += _vel.z * dt

	# Keep fish gently inside the Sanctuary Lake shoreline
	var rad_xz: float = Vector2(_pos.x, _pos.z).length()
	if rad_xz > SanctuaryHubScript.SHORE_SWIM_LIMIT:
		var clamped: Vector2 = Vector2(_pos.x, _pos.z).normalized() * SanctuaryHubScript.SHORE_SWIM_LIMIT
		_pos.x = clamped.x
		_pos.z = clamped.y

	_vel.y = _sanctuary_vy
	var target_pitch: float = clampf(_sanctuary_vy * 0.055, -0.78, 0.78) if _sanctuary_airborne else 0.0
	var target_bank: float = clampf(-steer * 0.42, -0.45, 0.45)
	_sanctuary_pitch = lerpf(_sanctuary_pitch, target_pitch, minf(1.0, dt * 8.0))
	_sanctuary_bank = lerpf(_sanctuary_bank, target_bank, minf(1.0, dt * 7.5))

	droplet.global_position = _pos
	droplet.update_sanctuary_swim(dt, _vel, _sanctuary_yaw, _sanctuary_pitch, _sanctuary_bank, _sanctuary_airborne, _sanctuary_mood == 2)

	sanctuary.update_hub(dt, _pos, _vel, _sanctuary_yaw, popup_open, _env, _sky_mat, _sun)
	audio.update_continuous_loops(dt, 0.0, false, false, false)

	# Smooth trailing follow camera behind the swimming fish
	_sanctuary_cam_yaw = lerp_angle(_sanctuary_cam_yaw, _sanctuary_yaw, minf(1.0, dt * 3.6))
	var cam_back := Vector3(sin(_sanctuary_cam_yaw), 0.0, cos(_sanctuary_cam_yaw))
	var air_lift: float = maxf(0.0, _pos.y) * 0.65
	var target_cam: Vector3 = _pos + cam_back * (14.2 + air_lift * 0.45) + Vector3(0.0, 6.2 + air_lift * 0.55, 0.0)
	var target_look: Vector3 = _pos - cam_back * 14.0 + Vector3(0.0, 1.4, 0.0)
	_cam_pos = _cam_pos.lerp(target_cam, minf(1.0, dt * 6.5))
	_cam_look = _cam_look.lerp(target_look, minf(1.0, dt * 8.0))
	cam.global_position = _cam_pos
	cam.fov = lerpf(cam.fov, 68.0 + (5.0 if _sanctuary_airborne else 0.0), minf(1.0, dt * 5.0))
	_safe_look(_cam_look)
