extends Node3D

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
const MAX_HEARTS: int = 3

var course: TerrainCourse
var skyline: EcoSkyline
var droplet: PlayerDroplet
var audio: AudioManager
var hud: GameHUD
var cam: Camera3D

var _state: String = "title"
var _stage_num: int = 1
var _stats: Dictionary = {}
var _owned_perks: Dictionary = {}
var _coins: int = 0
var _hp: int = MAX_HEARTS
var _invuln_timer: float = 0.0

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
	env.ambient_light_sky_contribution = 0.80
	env.ambient_light_energy = 0.36
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.96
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
	env.fog_depth_begin = 260.0
	env.fog_depth_end = 790.0
	env.fog_sky_affect = 0.0

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.99, 0.93)
	sun.light_energy = 0.96
	sun.shadow_enabled = true
	sun.shadow_blur = 1.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 90.0
	sun.rotation_degrees = Vector3(-38.0, -24.0, 0.0)
	add_child(sun)

func _setup_nodes() -> void:
	course = TerrainCourse.new()
	add_child(course)

	skyline = EcoSkyline.new()
	add_child(skyline)

	droplet = PlayerDroplet.new()
	add_child(droplet)

	audio = AudioManager.new()
	add_child(audio)

	cam = Camera3D.new()
	cam.fov = 66.0
	cam.near = 0.35
	cam.far = 1200.0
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
		_setup_preview_shot(_shot_mode)

func _setup_preview_shot(mode: String) -> void:
	_start_new_run()
	_coins = 24
	_hp = 3
	hud.update_hearts(_hp, MAX_HEARTS)
	var pool: Dictionary = course.get_first_water_pool()
	var px: float = float(pool["x"]) if not pool.is_empty() else course.center_x(96.0)
	var pz: float = float(pool["z"]) if not pool.is_empty() else -96.0
	var prz: float = float(pool["rz"]) if not pool.is_empty() else 24.0

	if mode == "closeup":
		# Hero 3/4 side close-up over the turquoise lagoon showing BOTH
		# the graceful velocity-aligned teardrop tail streaming behind (+Z) AND the vivid tangerine goldfish inside!
		_pos.x = px - 1.5
		_pos.z = pz + prz * 0.35
		_pos.y = course.surface_height_at(_pos.x, _pos.z) + 0.85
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

func _start_new_run() -> void:
	_stage_num = 1
	_coins = 0
	_hp = MAX_HEARTS
	_invuln_timer = 0.0
	_owned_perks.clear()
	_stats = Perks.make_base_stats()
	_begin_stage(_stage_num)

func _begin_stage(stage_num: int) -> void:
	_stage_num = stage_num
	course.build_stage(stage_num)
	var start_x: float = course.center_x(0.0)
	var start_y: float = course.surface_height_at(start_x, 0.0)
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
	_invuln_timer = 0.0
	_air_dashes_left = int(_stats["air_dashes"])

	droplet.visible = true
	droplet.set_preview_fish_hop(-1.0)
	droplet.global_position = _pos
	skyline.update_skyline(0.016, _pos, start_x)
	_snap_camera_to_player()

	hud.set_abilities(bool(_stats["has_jump"]), bool(_stats["has_dash"]))
	hud.update_hearts(_hp, MAX_HEARTS)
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
	skyline.update_skyline(dt, Vector3(ax, ay, az), ax)

	droplet.global_position = Vector3(ax, ay, az)
	droplet.update_visual(dt, Vector3(0.0, 0.0, -32.0), sin(_attract_d * 0.04) * 0.35, true, false, false, ay, false)

	var target_cam := Vector3(ax + sin(_attract_d * 0.02) * 3.0, ay + 6.4, az + 12.8)
	var target_look := Vector3(course.center_x(_attract_d + 28.0), course.surface_height_at(ax, az - 28.0) + 2.4, az - 28.0)
	_cam_pos = _cam_pos.lerp(target_cam, minf(1.0, dt * 6.0))
	_cam_look = _cam_look.lerp(target_look, minf(1.0, dt * 6.0))
	cam.global_position = _cam_pos
	_safe_look(_cam_look)

func _update_gameplay(dt: float) -> void:
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - dt)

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

	# Tree trunk collision check: "bloop" + outward water droplets + knockback + -1 heart!
	if _invuln_timer <= 0.0:
		var tree_hit: Dictionary = course.check_tree_trunk_hit(_pos)
		if bool(tree_hit.get("hit", false)):
			_handle_tree_collision(tree_hit)
			if _state != "play":
				return

	course.update_chunks(_pos.z)
	skyline.update_skyline(dt, _pos, course.center_x(-_pos.z))
	var gy: float = course.surface_height_at(_pos.x, _pos.z)
	droplet.global_position = _pos
	droplet.update_visual(dt, _vel, steer, _grounded, _slamming, _in_water, gy, _invuln_timer > 0.0, _air_time)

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

	_update_camera(dt, steer)

	var progress: float = clampf(-_pos.z / course.course_length, 0.0, 1.0)
	hud.update_stats(_stage_num, progress, int(round(_speed * 3.6)), _coins, _dash_cd / DASH_COOLDOWN)

	if _pos.z <= course.finish_z:
		_state = "perk"
		audio.play_ring()
		var choices: Array[Dictionary] = Perks.pick_choices(_owned_perks, 3)
		hud.show_perks(_stage_num, choices, _coins)

func _handle_tree_collision(tree: Dictionary) -> void:
	_hp = maxi(0, _hp - 1)
	_invuln_timer = 1.5
	audio.play_tree_bloop()
	droplet.trigger_tree_splash()
	hud.update_hearts(_hp, MAX_HEARTS)

	# Deflect cleanly away from tree trunk
	var push_dir: float = 1.0 if _pos.x >= float(tree["x"]) else -1.0
	_pos.x += push_dir * 2.2
	_lat_vel = push_dir * 12.0
	_speed = maxf(MIN_SPEED, _speed * 0.76)
	_vel = Vector3(_lat_vel, maxf(_vel.y, 4.0), -_speed)
	hud.show_toast("BLOOP! -1 ♥")

	if _hp <= 0:
		_state = "gameover"
		hud.show_gameover(_stage_num, _coins)

func _physics_step(dt: float, steer: float, slam_held: bool, jump_pressed: bool, dash_pressed: bool) -> void:
	if _dash_cd > 0.0:
		_dash_cd = maxf(0.0, _dash_cd - dt)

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
			hud.show_toast("HYDRO DASH")

	var target_lat: float = steer * STEER_MAX_LAT
	_lat_vel = lerpf(_lat_vel, target_lat, minf(1.0, dt * 11.0))
	_vel.x = _lat_vel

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
				hud.show_toast("HYDRO SKIM")
			var water_top: float = float(_stats["top_speed"]) * 1.10
			if _speed < water_top:
				_speed = minf(water_top, _speed + 16.0 * dt)
		else:
			_water_skim_timer = 0.0

		var slope: float = course.surface_slope_at(_pos.x, _pos.z)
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

		var d_now: float = -_pos.z
		var k_s: float = (course.surface_slope_at(_pos.x, -(d_now + 1.5)) - course.surface_slope_at(_pos.x, -(d_now - 1.5))) / 3.0
		if not _in_water and _speed > 16.0 and -k_s * _speed * _speed > GRAVITY * 0.78:
			_grounded = false
			var ramp_lift: float = minf(slope * 3.2, 3.6) if slope > 0.12 else 0.0
			_vel.y = clampf(slope * _speed + ramp_lift, -4.0, MAX_CREST_LAUNCH_VY)
			return

		_pos.y = course.surface_height_at(_pos.x, _pos.z)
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
				hud.show_toast("BOUNCE BOOST")
				return

		var ground_y: float = course.surface_height_at(_pos.x, _pos.z)
		if _pos.y <= ground_y:
			_pos.y = ground_y
			_grounded = true
			var slope: float = course.surface_slope_at(_pos.x, _pos.z)
			var impact: float = absf(_vel.y)

			var v_dir := Vector2(-_vel.z, _vel.y).normalized()
			var g_dir := Vector2(1.0, slope).normalized()
			var angle_deg: float = rad_to_deg(acos(clampf(v_dir.dot(g_dir), -1.0, 1.0)))

			if _air_time >= 0.22 and slope < -0.04 and (angle_deg < PERFECT_ANGLE_DEG or _was_slamming_air):
				_speed += PERFECT_BOOST * float(_stats["landing_boost"]) + impact * 0.42
				droplet.trigger_squash(clampf(0.85 + impact * 0.025, 0.85, 1.40))
				audio.play_land(true)
				hud.show_toast("PERFECT LANDING")
			elif _air_time >= 0.18:
				droplet.trigger_squash(clampf(0.45 + impact * 0.028, 0.45, 1.25))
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
	var slope: float = course.surface_slope_at(_pos.x, _pos.z)
	var gy: float = course.surface_height_at(_pos.x, _pos.z)
	var air_h: float = maxf(0.0, _pos.y - gy)

	# Lifted framing keeping droplet cleanly ~30-34% up from bottom edge (comfortably above bottom HUD!)
	var uphill_drop: float = clampf(slope * 3.4, 0.0, 1.5)
	var speed_pullback: float = clampf((_speed - 18.0) * 0.075, 0.0, 2.8)
	var desired_pos := Vector3(
		_pos.x + steer * 0.70,
		_pos.y + 5.2 - uphill_drop + minf(air_h * 0.18, 2.2),
		_pos.z + 11.4 + speed_pullback
	)
	var desired_look := Vector3(
		_pos.x + steer * 1.4,
		_pos.y + 2.4 + clampf(slope * 3.0, -1.4, 2.0),
		_pos.z - 22.0
	)

	var follow_t: float = minf(1.0, dt * 13.0)
	_cam_pos = _cam_pos.lerp(desired_pos, follow_t)
	_cam_pos.x = clampf(_cam_pos.x, _pos.x - 1.8, _pos.x + 1.8)
	var cam_floor: float = course.surface_height_at(_cam_pos.x, _cam_pos.z) + 2.6
	_cam_pos.y = maxf(cam_floor, clampf(_cam_pos.y, _pos.y + 3.6, _pos.y + 9.2))
	_cam_pos.z = clampf(_cam_pos.z, _pos.z + 10.0, _pos.z + 15.8)

	_cam_look = _cam_look.lerp(desired_look, minf(1.0, dt * 14.5))
	cam.global_position = _cam_pos
	_safe_look(_cam_look)

	var target_fov: float = clampf(66.0 + (_speed - 18.0) * 0.30, 66.0, 79.0)
	cam.fov = lerpf(cam.fov, target_fov, minf(1.0, dt * 6.0))
