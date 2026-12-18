extends Node3D

# Haste-faithful v0.5.1 balanced tuning (less floaty, crisp carving, instant-bite Drop/Dive)
const GRAVITY: float = 24.5
const JUMP_V: float = 11.0
const SLAM_GRAVITY_MULT: float = 8.6
const SLAM_DOWN_V: float = -78.0
const SLAM_INITIAL_KICK: float = -28.0
const DASH_BOOST: float = 10.0
const DASH_COOLDOWN: float = 2.5
const STEER_MAX_LAT: float = 17.5
const GROUND_FRICTION: float = 0.044
const AIR_DRAG: float = 0.012
const MIN_SPEED: float = 14.0
const PERFECT_BOOST: float = 11.5
const PERFECT_ANGLE_DEG: float = 30.0
const MAX_CREST_LAUNCH_VY: float = 12.8

var course: TerrainCourse
var droplet: PlayerDroplet
var audio: AudioManager
var hud: GameHUD
var cam: Camera3D

var _state: String = "title" # title, play, perk, pause
var _stage_num: int = 1
var _stats: Dictionary = {}
var _owned_perks: Dictionary = {}
var _coins: int = 0

# Physics state
var _pos: Vector3 = Vector3.ZERO
var _vel: Vector3 = Vector3(0.0, 0.0, -18.0)
var _speed: float = 18.0
var _lat_vel: float = 0.0
var _grounded: bool = true
var _slamming: bool = false
var _prev_slam: bool = false
var _was_slamming_air: bool = false
var _in_water: bool = false
var _water_skim_timer: float = 0.0
var _air_time: float = 0.0
var _coyote_timer: float = 0.0
var _dash_cd: float = 0.0
var _air_dashes_left: int = 0
var _attract_d: float = 0.0

# Tightly locked camera tracking state
var _cam_pos: Vector3 = Vector3(0.0, 8.0, 12.0)
var _cam_look: Vector3 = Vector3(0.0, 2.0, -12.0)
var _screenshot_path: String = ""
var _screenshot_frames: int = 0

func _ready() -> void:
	_setup_environment()
	_setup_nodes()
	_check_screenshot_cli()
	_start_attract()

func _check_screenshot_cli() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshot="):
			_screenshot_path = arg.substr(13)

func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/frutiger_sky.gdshader")
	if ResourceLoader.exists("res://assets/sky/kloofendal_1k.hdr"):
		sky_mat.set_shader_parameter("panorama_tex", load("res://assets/sky/kloofendal_1k.hdr"))
	sky.sky_material = sky_mat
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.85
	env.ambient_light_energy = 0.45
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	# ACES Filmic tonemapping + crisp Frutiger Aero Glow/Bloom
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.92
	env.glow_enabled = true
	env.glow_intensity = 0.42
	env.glow_strength = 0.72
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.25
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	# Sky-blue Frutiger Aero atmospheric distance fog (#9be2ff)
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.46, 0.79, 0.98)
	env.fog_light_energy = 1.0
	env.fog_depth_begin = 140.0
	env.fog_depth_end = 420.0
	env.fog_sky_affect = 0.25

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Warm sunlit DirectionalLight3D with real-time soft shadows
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.98, 0.92)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.shadow_blur = 1.8
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 140.0
	sun.rotation_degrees = Vector3(-42.0, -24.0, 0.0)
	add_child(sun)

func _setup_nodes() -> void:
	course = TerrainCourse.new()
	add_child(course)

	droplet = PlayerDroplet.new()
	add_child(droplet)

	audio = AudioManager.new()
	add_child(audio)

	cam = Camera3D.new()
	cam.fov = 68.0
	cam.near = 0.3
	cam.far = 480.0
	cam.current = true
	add_child(cam)

	hud = GameHUD.new()
	hud.play_pressed.connect(_start_new_run)
	hud.pause_pressed.connect(_on_pause)
	hud.resume_pressed.connect(_on_resume)
	hud.restart_pressed.connect(_start_new_run)
	hud.perk_selected.connect(_on_perk_selected)
	add_child(hud)

func _start_attract() -> void:
	_state = "title"
	_attract_d = 25.0
	course.build_stage(1)
	droplet.visible = true
	hud.show_title()
	if _screenshot_path != "":
		# Jump directly into live gameplay framing for screenshot verification
		_start_new_run()
		_pos.z = -88.0
		_pos.x = course.center_x(88.0)
		_pos.y = course.height_at(_pos.x, _pos.z) + 1.2
		_speed = 36.0
		course.update_chunks(_pos.z)

func _start_new_run() -> void:
	_stage_num = 1
	_coins = 0
	_owned_perks.clear()
	_stats = Perks.make_base_stats()
	_begin_stage(_stage_num)

func _begin_stage(stage_num: int) -> void:
	_stage_num = stage_num
	course.build_stage(stage_num)
	var start_x: float = course.center_x(0.0)
	var start_y: float = course.height_at(start_x, 0.0)
	_pos = Vector3(start_x, start_y, 0.0)
	_vel = Vector3(0.0, 0.0, -18.0)
	_speed = 18.0
	_lat_vel = 0.0
	_grounded = true
	_slamming = false
	_prev_slam = false
	_was_slamming_air = false
	_in_water = false
	_air_time = 0.0
	_dash_cd = 0.0
	_air_dashes_left = int(_stats["air_dashes"])

	droplet.visible = true
	droplet.global_position = _pos
	_cam_pos = _pos + Vector3(0.0, 6.2, 11.5)
	_cam_look = _pos + Vector3(0.0, 1.5, -16.0)
	cam.global_position = _cam_pos
	cam.look_at(_cam_look, Vector3.UP)

	hud.set_abilities(bool(_stats["has_jump"]), bool(_stats["has_dash"]))
	hud.show_gameplay()
	_state = "play"

func _on_pause() -> void:
	if _state == "play":
		_state = "pause"
		hud.show_pause()

func _on_resume() -> void:
	if _state == "pause":
		_state = "play"
		hud.show_gameplay()

func _on_perk_selected(perk_id: String) -> void:
	Perks.apply_perk(_stats, _owned_perks, perk_id)
	audio.play_ring()
	_begin_stage(_stage_num + 1)

func _process(delta: float) -> void:
	var dt: float = minf(delta, 0.05)

	if _state == "title":
		_update_attract(dt)
	elif _state == "play":
		_update_gameplay(dt)

	if _screenshot_path != "":
		_screenshot_frames += 1
		if _screenshot_frames >= 6:
			var img: Image = get_viewport().get_texture().get_image()
			img.save_png(_screenshot_path)
			get_tree().quit(0)

func _update_attract(dt: float) -> void:
	_attract_d += dt * 26.0
	if _attract_d > course.course_length - 180.0:
		_attract_d = 25.0
	var ax: float = course.center_x(_attract_d)
	var az: float = -_attract_d
	var ay: float = course.height_at(ax, az)
	course.update_chunks(az)

	droplet.global_position = Vector3(ax, ay, az)
	droplet.update_visual(dt, 32.0, 0.0, sin(_attract_d * 0.04) * 0.35, true, false, false, ay)

	var target_cam := Vector3(ax + sin(_attract_d * 0.02) * 3.0, ay + 6.4, az + 11.8)
	var target_look := Vector3(course.center_x(_attract_d + 24.0), course.height_at(ax, az - 24.0) + 1.8, az - 24.0)
	_cam_pos = _cam_pos.lerp(target_cam, minf(1.0, dt * 6.0))
	_cam_look = _cam_look.lerp(target_look, minf(1.0, dt * 6.0))
	cam.global_position = _cam_pos
	cam.look_at(_cam_look, Vector3.UP)

func _update_gameplay(dt: float) -> void:
	var sub_dt: float = 1.0 / 120.0
	var rem: float = dt
	var steer: float = hud.steer_value
	var slam_held: bool = hud.drop_held
	var jump_p: bool = hud.jump_pressed
	var dash_p: bool = hud.dash_pressed
	hud.consume_one_shot_inputs()

	while rem > 0.0:
		var step: float = minf(rem, sub_dt)
		_physics_step(step, steer, slam_held, jump_p, dash_p)
		jump_p = false
		dash_p = false
		rem -= step

	course.update_chunks(_pos.z)
	var gy: float = course.height_at(_pos.x, _pos.z)
	droplet.global_position = _pos
	droplet.update_visual(dt, _speed, _vel.y, steer, _grounded, _slamming, _in_water, gy)

	# Coins & boost rings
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
		hud.show_toast("BOOST RING!")

	# Tightly locked camera framing so droplet stays cleanly in lower-center third
	_update_camera(dt, steer)

	# HUD refresh
	var progress: float = clampf(-_pos.z / course.course_length, 0.0, 1.0)
	hud.update_stats(_stage_num, progress, int(round(_speed * 3.6)), _coins, _dash_cd / DASH_COOLDOWN)

	# Finish gate check
	if _pos.z <= course.finish_z:
		_state = "perk"
		audio.play_ring()
		var choices: Array[Dictionary] = Perks.pick_choices(_owned_perks, 3)
		hud.show_perks(_stage_num, choices, _coins)

func _physics_step(dt: float, steer: float, slam_held: bool, jump_pressed: bool, dash_pressed: bool) -> void:
	if _dash_cd > 0.0:
		_dash_cd = maxf(0.0, _dash_cd - dt)

	# Optional unlocked Dash (+10 m/s, 2.5s cooldown)
	if dash_pressed and bool(_stats["has_dash"]) and _dash_cd <= 0.0:
		if _grounded or _air_dashes_left > 0:
			if not _grounded:
				_air_dashes_left -= 1
			_dash_cd = DASH_COOLDOWN
			_speed += DASH_BOOST * float(_stats["dash_power"])
			_vel.z = -_speed
			if not _grounded:
				_vel.y = maxf(_vel.y, 2.5)
			droplet.trigger_boost_flash()
			audio.play_ring()
			hud.show_toast("HYDRO DASH!")

	# Lateral carving steering
	var target_lat: float = steer * STEER_MAX_LAT
	_lat_vel = lerpf(_lat_vel, target_lat, minf(1.0, dt * 11.0))

	if _grounded:
		_coyote_timer = 0.11
		_air_time = 0.0
		_slamming = false
		_prev_slam = false
		_was_slamming_air = false
		_air_dashes_left = int(_stats["air_dashes"])

		if jump_pressed and bool(_stats["has_jump"]):
			_grounded = false
			_in_water = false
			_vel.y = JUMP_V * float(_stats["jump_power"])
			audio.play_bounce()
			return

		_in_water = course.is_in_water(_pos.x, _pos.y, _pos.z)
		if _in_water:
			_water_skim_timer += dt
			if _water_skim_timer >= 0.24:
				_water_skim_timer = 0.0
				audio.play_skim()
				hud.show_toast("HYDRO SKIM!")
			var water_top: float = float(_stats["top_speed"]) * 1.10
			if _speed < water_top:
				_speed = minf(water_top, _speed + 16.0 * dt)
		else:
			_water_skim_timer = 0.0

		var slope: float = course.slope_at(_pos.x, _pos.z)
		var accel_down: float = -GRAVITY * slope * 1.12
		var base_push: float = 4.2 * float(_stats["accel"]) if _speed < 24.0 else 0.0
		var fric_rate: float = GROUND_FRICTION * (0.35 if _in_water else 1.0)
		_speed += (accel_down + base_push - _speed * fric_rate) * dt

		var max_spd: float = float(_stats["top_speed"])
		if _speed > max_spd:
			_speed -= (_speed - max_spd) * minf(1.0, dt * 2.8)
		_speed = maxf(MIN_SPEED, _speed)

		_vel.z = -_speed
		_pos.z += _vel.z * dt
		_pos.x += _lat_vel * dt
		_clamp_lateral()

		# Crest launch detection (capped so you carve hills instead of floating to orbit)
		var d_now: float = -_pos.z
		var k_s: float = (course.slope_at(_pos.x, -(d_now + 1.5)) - course.slope_at(_pos.x, -(d_now - 1.5))) / 3.0
		if _speed > 16.0 and -k_s * _speed * _speed > GRAVITY * 0.78:
			_grounded = false
			var ramp_lift: float = minf(slope * 3.2, 3.6) if slope > 0.12 else 0.0
			_vel.y = clampf(slope * _speed + ramp_lift, -4.0, MAX_CREST_LAUNCH_VY)
			return

		_pos.y = course.height_at(_pos.x, _pos.z)
		_vel.y = clampf(slope * _speed, -12.0, MAX_CREST_LAUNCH_VY)
	else:
		_air_time += dt
		_in_water = false
		_water_skim_timer = 0.0

		if jump_pressed and bool(_stats["has_jump"]) and _coyote_timer > 0.0:
			_coyote_timer = 0.0
			_vel.y = JUMP_V * float(_stats["jump_power"])
			audio.play_bounce()
		elif _coyote_timer > 0.0:
			_coyote_timer = maxf(0.0, _coyote_timer - dt)

		# Fast instant-bite DROP/DIVE
		if slam_held:
			if not _prev_slam:
				_vel.y = minf(_vel.y - 24.0, SLAM_INITIAL_KICK)
				audio.play_dive()
			_slamming = true
			_was_slamming_air = true
			_prev_slam = true
			_vel.y = maxf(SLAM_DOWN_V, _vel.y - GRAVITY * SLAM_GRAVITY_MULT * dt)
		else:
			_slamming = false
			_prev_slam = false
			_vel.y -= GRAVITY * dt

		_speed = maxf(MIN_SPEED * 0.85, _speed - _speed * AIR_DRAG * dt)
		_vel.z = -_speed
		_pos.z += _vel.z * dt
		_pos.x += _lat_vel * dt
		_pos.y += _vel.y * dt
		_clamp_lateral()

		# Rideable / launchable Quaternius boulders & tree canopies
		if _vel.y <= 3.5:
			var hit: Dictionary = course.get_rideable_surface(_pos.x, _pos.y, _pos.z)
			if not hit.is_empty():
				_pos.y = float(hit["top_y"]) + 0.18
				_vel.y = minf(12.0, float(hit["launch_vy"]))
				_speed = minf(float(_stats["top_speed"]) * 1.15, _speed + float(hit["launch_boost"]))
				_air_time = 0.05
				_slamming = false
				_was_slamming_air = false
				_prev_slam = false
				droplet.trigger_squash(0.85)
				audio.play_bounce()
				hud.show_toast("BOUNCE BOOST!")
				return

		var ground_y: float = course.height_at(_pos.x, _pos.z)
		if _pos.y <= ground_y:
			_pos.y = ground_y
			_grounded = true
			var slope: float = course.slope_at(_pos.x, _pos.z)
			var impact: float = absf(_vel.y)

			var v_dir := Vector2(-_vel.z, _vel.y).normalized()
			var g_dir := Vector2(1.0, slope).normalized()
			var angle_deg: float = rad_to_deg(acos(clampf(v_dir.dot(g_dir), -1.0, 1.0)))

			if _air_time >= 0.22 and slope < -0.04 and (angle_deg < PERFECT_ANGLE_DEG or _was_slamming_air):
				_speed += PERFECT_BOOST * float(_stats["landing_boost"]) + impact * 0.42
				droplet.trigger_squash(1.2)
				audio.play_land(true)
				hud.show_toast("PERFECT LANDING!")
			elif _air_time >= 0.18:
				if slope < -0.02:
					_speed += impact * 0.28
				elif slope > 0.06:
					_speed = maxf(MIN_SPEED, _speed * 0.88)
				droplet.trigger_squash(clampf(impact / 26.0, 0.45, 1.0))
				audio.play_land(false)

			_slamming = false
			_prev_slam = false
			_was_slamming_air = false
			_vel.y = clampf(slope * _speed, -12.0, MAX_CREST_LAUNCH_VY)

func _clamp_lateral() -> void:
	var cx: float = course.center_x(-_pos.z)
	var max_offset: float = 42.0
	if _pos.x < cx - max_offset:
		_pos.x = cx - max_offset
		_lat_vel = maxf(0.0, _lat_vel)
	elif _pos.x > cx + max_offset:
		_pos.x = cx + max_offset
		_lat_vel = minf(0.0, _lat_vel)

func _update_camera(dt: float, steer: float) -> void:
	var slope: float = course.slope_at(_pos.x, _pos.z)
	var gy: float = course.height_at(_pos.x, _pos.z)
	var air_h: float = maxf(0.0, _pos.y - gy)

	# Uphill camera pitches slightly lower so crests and upcoming slopes stay readable
	var uphill_drop: float = clampf(slope * 4.2, 0.0, 1.8)
	var speed_pullback: float = clampf((_speed - 18.0) * 0.075, 0.0, 2.8)
	var desired_pos := Vector3(
		_pos.x + steer * 0.65,
		_pos.y + 5.2 - uphill_drop + minf(air_h * 0.18, 2.2),
		_pos.z + 10.6 + speed_pullback
	)
	var desired_look := Vector3(
		_pos.x + steer * 1.4,
		_pos.y + 1.9 + clampf(slope * 3.8, -1.6, 2.6),
		_pos.z - 16.0
	)

	# Tight responsive tracking + hard clamp so droplet NEVER leaves lower-center third
	var follow_t: float = minf(1.0, dt * 13.5)
	_cam_pos = _cam_pos.lerp(desired_pos, follow_t)
	_cam_pos.x = clampf(_cam_pos.x, _pos.x - 1.6, _pos.x + 1.6)
	_cam_pos.y = clampf(_cam_pos.y, _pos.y + 3.0, _pos.y + 8.8)
	_cam_pos.z = clampf(_cam_pos.z, _pos.z + 9.2, _pos.z + 14.5)

	_cam_look = _cam_look.lerp(desired_look, minf(1.0, dt * 15.0))
	cam.global_position = _cam_pos
	cam.look_at(_cam_look, Vector3.UP)

	var target_fov: float = clampf(66.0 + (_speed - 18.0) * 0.34, 66.0, 82.0)
	cam.fov = lerpf(cam.fov, target_fov, minf(1.0, dt * 6.0))
