class_name GameHUD
extends CanvasLayer

## AA Frutiger Aero HUD & Menus (Pass 1)
## - Uses supersampled 9-patch glossy glass StyleBoxTexture assets & 128px glossy icons
## - Clean 540px logical portrait phone typography (17px-36px, zero microscopic text)
## - Safe-area top margin for tall 20:9 phones (Nothing Phone 3a punch-hole safe)
## - Dedicated Fish Aquarium modal (never crammed onto Title screen!)
## - Buttonless mobile controls: Android Gravity/Accelerometer Tilt (or Touch Drag toggle)
##   + Tap & Hold anywhere to DROP + Swipe Up anywhere to DASH.

signal play_pressed
signal pause_pressed
signal resume_pressed
signal restart_pressed
signal perk_selected(perk_id: String)
signal music_toggled(enabled: bool)
signal fish_selected(fish_id: String)
signal switch_fish_pressed
signal tilt_sensitivity_changed(val: float)
signal bubble_pop_sfx
signal control_settings_changed
signal tutorial_dismissed
signal level_selected(biome_idx: int)
signal sanctuary_pressed
signal sanctuary_menu_pressed
signal sanctuary_mood_pressed
signal sanctuary_fish_switch(fish_id: String)
signal sanctuary_fish_dismiss(fish_id: String)

var steer_value: float = 0.0
var drop_held: bool = false
var jump_held: bool = false
var jump_pressed: bool = false
var dash_pressed: bool = false
var lip_boost_pressed: bool = false
var tilt_sensitivity: float = 1.25
var control_mode: String = "tilt" # "tilt" or "drag"
var invert_tilt: bool = false
var tilt_enabled: bool = true # v0.10.1: persisted; OFF -> Bubble-Fish virtual joystick

var _tilt_neutral_x: float = 0.0
var _tilt_smooth_x: float = 0.0
var _live_sensor_x: float = 0.0
var _live_sensor_ok: bool = false
var _keyboard_steer_active: bool = false
var _is_playing: bool = false

var _touch_active_idx: int = -1
var _touch_start_pos: Vector2 = Vector2.ZERO
var _touch_last_pos: Vector2 = Vector2.ZERO
var _touch_start_ms: int = 0
var _touch_swiped_dash: bool = false

# Loaded AA Frutiger Aero textures
var _tex_hud_capsule: Texture2D
var _tex_panel_glass: Texture2D
var _tex_btn_emerald: Texture2D
var _tex_btn_emerald_p: Texture2D
var _tex_btn_aqua: Texture2D
var _tex_btn_aqua_p: Texture2D
var _tex_pill_toast: Texture2D
var _tex_card_common: Texture2D
var _tex_card_rare: Texture2D
var _tex_card_epic: Texture2D
var _tex_card_legendary: Texture2D
var _tex_heart: Texture2D
var _tex_coin: Texture2D
var _tex_speedo: Texture2D
var _tex_pause: Texture2D
var _tex_play: Texture2D
var _tex_fish: Texture2D
var _tex_help: Texture2D
var _tex_settings: Texture2D
var _speed_lines_overlay: SpeedLinesOverlay
var _pause_title_lbl: Label
var _pause_resume_btn: Button
var _pause_how_btn: Button
var _pause_row3: HBoxContainer
var _settings_done_btn: Button
var _settings_from_menu: bool = false
var _selected_level_idx: int = 0
var _title_level_lbl: Label
const LEVEL_NAMES: Array[String] = [
	"AERO MEADOW",
	"TROPICAL ATOLL",
	"GOLDEN DESERT",
	"CRYSTAL ALPINE",
	"SUNLIT CORAL LAGOON",
	"SAKURA SUNSET SPRINGS",
	"AQUA GLASS METROPOLIS",
]
var _tex_logo: Texture2D
var _tex_bubble_orb: Texture2D
var _tex_bubble_orb_p: Texture2D
var _tex_pop_ring: Texture2D
var _fx_layer: Control

# UI nodes
var _hud_root: Control
var _top_margin_box: MarginContainer
var _hearts_box: HBoxContainer
var _zone_lbl: Label
var _dist_lbl: Label
var _coin_lbl: Label
var _speed_lbl: Label
var _prog_fill: ColorRect
var _prog_glow_orb: ColorRect
var _pause_btn: TextureButton
var _toast_wrap: PanelContainer
var _toast_lbl: Label
var _toast_timer: float = 0.0
var _biome_banner: Label
var _biome_banner_timer: float = 0.0

var _title_overlay: Control
var _title_fish_pill_lbl: Label
var _fish_modal: Control
var _fish_btn_map: Dictionary = {}
var _selected_fish: String = "gary"

var _perk_overlay: Control
var _perk_sub_lbl: Label
var _perk_cards_box: VBoxContainer

var _pause_overlay: Control
var _music_btn: Button
var _mode_btn: Button
var _invert_btn: Button
var _tilt_val_lbl: Label
var _tilt_slider: HSlider
var _tilt_bar: TiltSensorBar
var _music_enabled: bool = true

var _gameover_overlay: Control
var _gameover_sub_lbl: Label
var _loading_overlay: Control
var _loading_title_lbl: Label
var _loading_bar: ProgressBar
var _loading_anim: TutorialPanel.SlopeDropAnim
var _victory_overlay: Control
var _victory_sub_lbl: Label
var _sanctuary_mode: bool = false
var _photo_mode: bool = false
var _sanctuary_overlay: Control
var _sanctuary_mood_btn: Button
var _sanctuary_school_lbl: Label
var _photo_exit_btn: Button
var _fish_discover_overlay: Control
var _discover_title_lbl: Label
var _discover_name_lbl: Label
var _discover_sub_lbl: Label
var _discover_badge: ColorRect
var _discover_fish_id: String = "gary"

var _tutorial_panel: TutorialPanel
var _joystick: BubbleFishJoystick
var _dash_item_btn: DashItemBubbleButton
var _drop_btn: DropOrbButton
var _tilt_panel: PanelContainer

const FISH_LIST := [
	{"id": "gary", "name": "Gary", "sub": "Classic Goldfish", "col": Color(1.00, 0.45, 0.06)},
	{"id": "koi", "name": "Koi", "sub": "Calico Koi", "col": Color(0.98, 0.94, 0.86)},
	{"id": "clownfish", "name": "Clownfish", "sub": "Reef Striper", "col": Color(1.00, 0.42, 0.08)},
	{"id": "blue_tang", "name": "Blue Tang", "sub": "Ocean Dory", "col": Color(0.12, 0.46, 0.98)},
	{"id": "betta", "name": "Betta", "sub": "Royal Veil", "col": Color(0.62, 0.18, 0.88)},
	{"id": "puffer", "name": "Puffer", "sub": "Spiky Pufferfish", "col": Color(0.96, 0.78, 0.28)},
	{"id": "moorish_idol", "name": "Moorish Idol", "sub": "Banner Fin", "col": Color(0.98, 0.86, 0.16)},
	{"id": "lionfish", "name": "Lionfish", "sub": "Spiny Fan", "col": Color(0.88, 0.26, 0.18)},
	{"id": "shark", "name": "Shark", "sub": "Mini Great White", "col": Color(0.46, 0.58, 0.70)},
	{"id": "anglerfish", "name": "Anglerfish", "sub": "Deep Lantern", "col": Color(0.32, 0.24, 0.54)},
]


## Static helper so Android portrait tilt math can be verified cleanly in automated tests!
static func compute_tilt_steer(sensor_vec: Vector3, neutral_x: float, sensitivity: float, invert: bool = false) -> float:
	if sensor_vec.length_squared() < 0.05:
		return 0.0
	# v0.10.1: Carlos tested v0.10.0 on his Nothing Phone 3a — tilting RIGHT steered LEFT.
	# Default sign flipped: tilting the phone RIGHT now steers RIGHT (+), LEFT steers LEFT (-).
	# "Invert Tilt" still flips on top of this new default.
	var norm_x: float = (sensor_vec.x / 9.81) - neutral_x
	if invert:
		norm_x = -norm_x
	var deadzone: float = 0.045
	if absf(norm_x) < deadzone:
		return 0.0
	var adj: float = signf(norm_x) * (absf(norm_x) - deadzone)
	return clampf(adj * 2.85 * sensitivity, -1.0, 1.0)


class TiltSensorBar extends Control:
	var steer_01: float = 0.0
	var sensor_ok: bool = false

	func _ready() -> void:
		custom_minimum_size = Vector2(0.0, 28.0)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 10.0:
			return
		draw_rect(Rect2(0.0, 4.0, w, h - 8.0), Color(0.04, 0.22, 0.42, 0.55), true)
		draw_rect(Rect2(0.0, 4.0, w, h - 8.0), Color(0.84, 0.98, 1.0, 0.85), false, 2.0)
		var cx: float = w * 0.5
		draw_line(Vector2(cx, 2.0), Vector2(cx, h - 2.0), Color(1.0, 1.0, 1.0, 0.75), 2.0)
		var px: float = cx + clampf(steer_01, -1.0, 1.0) * (w * 0.44)
		var bar_col := Color(0.28, 0.98, 0.82, 0.95) if sensor_ok else Color(0.65, 0.82, 0.94, 0.75)
		draw_rect(Rect2(minf(cx, px), 7.0, absf(px - cx), h - 14.0), bar_col, true)
		draw_circle(Vector2(px, h * 0.5), 9.0, Color(1.0, 1.0, 1.0, 0.98))
		draw_circle(Vector2(px, h * 0.5), 5.5, bar_col)


class PerkOrbIcon extends Control:
	var icon_kind: String = "max_heart"
	var icon_color: Color = Color(0.22, 0.84, 1.0)

	func _init(kind: String, col: Color) -> void:
		icon_kind = kind
		icon_color = col
		custom_minimum_size = Vector2(64.0, 64.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.45
		# Glossy crystal bubble orb backdrop
		draw_circle(c + Vector2(0.0, 2.0), r, Color(0.04, 0.22, 0.42, 0.22))
		draw_circle(c, r, Color(1.0, 1.0, 1.0, 0.34))
		draw_arc(c, r, 0.0, TAU, 28, Color(1.0, 1.0, 1.0, 0.95), 2.6, true)
		draw_circle(c + Vector2(-r * 0.32, -r * 0.36), r * 0.24, Color(1.0, 1.0, 1.0, 0.72))
		var ir: float = r * 0.56
		match icon_kind:
			"max_heart", "poseidon_core":
				var pts := PackedVector2Array()
				for i in range(28):
					var t: float = float(i) / 28.0 * TAU
					var hx: float = 16.0 * pow(sin(t), 3.0)
					var hy: float = -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
					pts.append(c + Vector2(hx, hy) * (ir / 16.5))
				draw_colored_polygon(pts, icon_color)
			"landing_boost", "tidal_surge", "double_drop_nova":
				var drop := PackedVector2Array([
					c + Vector2(0.0, -ir * 1.05),
					c + Vector2(ir * 0.74, ir * 0.22),
					c + Vector2(0.0, ir * 0.95),
					c + Vector2(-ir * 0.74, ir * 0.22),
				])
				draw_colored_polygon(drop, icon_color)
				draw_circle(c + Vector2(-ir * 0.18, -ir * 0.06), ir * 0.22, Color(1.0, 1.0, 1.0, 0.85))
			"turbo_dash", "extra_dash", "drop_charge":
				var bolt := PackedVector2Array([
					c + Vector2(ir * 0.18, -ir * 1.0),
					c + Vector2(-ir * 0.54, ir * 0.08),
					c + Vector2(-ir * 0.02, ir * 0.08),
					c + Vector2(-ir * 0.22, ir * 1.0),
					c + Vector2(ir * 0.58, -ir * 0.10),
					c + Vector2(ir * 0.04, -ir * 0.10),
				])
				draw_colored_polygon(bolt, icon_color)
			"prism_shield":
				var sh := PackedVector2Array([
					c + Vector2(0.0, -ir * 0.96),
					c + Vector2(ir * 0.82, -ir * 0.48),
					c + Vector2(ir * 0.64, ir * 0.42),
					c + Vector2(0.0, ir * 0.98),
					c + Vector2(-ir * 0.64, ir * 0.42),
					c + Vector2(-ir * 0.82, -ir * 0.48),
				])
				draw_colored_polygon(sh, icon_color)
				draw_polyline(sh, Color(1.0, 1.0, 1.0, 0.92), 2.2, true)
			"coin_mult", "golden_current":
				draw_circle(c, ir * 0.84, icon_color)
				draw_arc(c, ir * 0.84, 0.0, TAU, 24, Color(1.0, 1.0, 1.0, 0.95), 2.4, true)
				draw_circle(c + Vector2(-ir * 0.26, -ir * 0.26), ir * 0.24, Color(1.0, 1.0, 1.0, 0.88))
			_:
				draw_arc(c + Vector2(0.0, ir * 0.22), ir * 0.85, PI, TAU, 22, icon_color, 4.2, true)
				draw_line(c + Vector2(0.0, ir * 0.22), c + Vector2(ir * 0.60, -ir * 0.42), Color(0.04, 0.24, 0.48), 3.6, true)
				draw_circle(c + Vector2(0.0, ir * 0.22), ir * 0.20, icon_color)


class SpeedLinesOverlay extends Control:
	var intensity: float = 0.0
	var dive_tint: float = 0.0
	var boost_flash: float = 0.0
	var _t: float = 0.0

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		if visible:
			_t += delta
			queue_redraw()

	func _draw() -> void:
		if intensity < 0.01 and boost_flash < 0.01:
			return
		var vp: Vector2 = size if size.x > 10.0 else get_viewport_rect().size
		var center := Vector2(vp.x * 0.5, vp.y * 0.52)
		var max_r: float = vp.length() * 0.62
		var count: int = 44
		for i in range(count):
			var fi: float = float(i)
			var h1: float = fmod(sin(fi * 12.9898 + 4.1414) * 43758.5453, 1.0)
			if h1 < 0.0:
				h1 += 1.0
			var h2: float = fmod(sin(fi * 78.233 + 1.732) * 28461.23, 1.0)
			if h2 < 0.0:
				h2 += 1.0
			if h1 < (0.34 - intensity * 0.28):
				continue
			var ang: float = (fi / float(count)) * TAU + (h2 - 0.5) * 0.09
			var dir := Vector2(cos(ang), sin(ang))
			var perp := Vector2(-dir.y, dir.x)
			var pulse: float = fmod(_t * (3.2 + h2 * 2.4) + h1 * 6.0, 1.0)
			# Exact ray distance to viewport border so streaks frame all 4 edges cleanly on portrait 540x960!
			var rx_lim: float = (vp.x * 0.5) / maxf(0.05, absf(dir.x))
			var ry_lim: float = (vp.y * 0.52) / maxf(0.05, absf(dir.y))
			var r_edge: float = minf(rx_lim, ry_lim)
			var inner_frac: float = lerpf(0.88, 0.62, intensity) + h2 * 0.14 - pulse * 0.07
			var r_in: float = r_edge * inner_frac
			var r_out: float = r_edge * 1.08
			var half_w: float = lerpf(1.8, 5.4, intensity * (0.45 + 0.55 * h1))
			var p_tip: Vector2 = center + dir * r_in
			var p_l: Vector2 = center + dir * r_out + perp * half_w
			var p_r: Vector2 = center + dir * r_out - perp * half_w

			var base_col: Color = Color(0.96, 0.99, 1.0).lerp(Color(0.56, 0.96, 1.0), dive_tint * 0.65)
			if boost_flash > 0.05:
				base_col = base_col.lerp(Color(1.0, 0.95, 0.66), boost_flash * 0.45)
			var a: float = clampf(intensity * (0.42 + 0.46 * h1) + boost_flash * 0.25, 0.0, 0.88)
			var c_tip := Color(base_col.r, base_col.g, base_col.b, 0.0)
			var c_edge := Color(base_col.r, base_col.g, base_col.b, a)
			draw_polygon(PackedVector2Array([p_tip, p_l, p_r]), PackedColorArray([c_tip, c_edge, c_edge]))


class TitleBackdrop extends Control:
	var _t: float = 0.0
	var _bubbles: Array[Dictionary] = []
	var _orb_tex: Texture2D

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_orb_tex = load("res://assets/ui/bubble_pop_ring.png")

		# Silky continuous Frutiger Aero water shader backdrop (ZERO horizontal banding!)
		var rect := ColorRect.new()
		rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.show_behind_parent = true
		var smat := ShaderMaterial.new()
		smat.shader = load("res://shaders/ui_water_bg.gdshader")
		rect.material = smat
		add_child(rect)

		for j in range(26):
			_bubbles.append({
				"x": fmod(float(j) * 69.0 + 28.0, 512.0) + 14.0,
				"y": fmod(float(j) * 113.0 + 35.0, 1180.0),
				"r": 7.0 + float(j % 6) * 5.2,
				"spd": 18.0 + float(j % 4) * 10.5,
				"ph": float(j) * 0.9,
			})

	func _process(delta: float) -> void:
		_t += delta
		var h: float = maxf(size.y, 960.0)
		for b in _bubbles:
			b["y"] = float(b["y"]) - float(b["spd"]) * delta
			if float(b["y"]) < -36.0:
				b["y"] = h + 36.0
		queue_redraw()

	func _draw() -> void:
		# Rising glossy translucent soap bubbles!
		for b in _bubbles:
			var bp := Vector2(float(b["x"]) + sin(_t * 1.4 + float(b["ph"])) * 8.0, float(b["y"]))
			var br: float = float(b["r"])
			if _orb_tex:
				draw_texture_rect(_orb_tex, Rect2(bp - Vector2(br, br), Vector2(br * 2.0, br * 2.0)), false, Color(1.0, 1.0, 1.0, 0.86))
			else:
				draw_circle(bp, br, Color(0.84, 0.98, 1.0, 0.18))
				draw_arc(bp, br, 0.0, TAU, 20, Color(1.0, 1.0, 1.0, 0.68), 1.8, true)


func _ready() -> void:
	layer = 10
	_load_textures()
	_build_ui()
	_apply_safe_area()


func _load_textures() -> void:
	_tex_hud_capsule = load("res://assets/ui/hud_capsule_9p.png")
	_tex_panel_glass = load("res://assets/ui/panel_glass_9p.png")
	_tex_btn_emerald = load("res://assets/ui/btn_emerald_9p.png")
	_tex_btn_emerald_p = load("res://assets/ui/btn_emerald_pressed_9p.png")
	_tex_btn_aqua = load("res://assets/ui/btn_aqua_9p.png")
	_tex_btn_aqua_p = load("res://assets/ui/btn_aqua_pressed_9p.png")
	_tex_pill_toast = load("res://assets/ui/pill_toast_9p.png")
	_tex_card_common = load("res://assets/ui/card_common_9p.png")
	_tex_card_rare = load("res://assets/ui/card_rare_9p.png")
	_tex_card_epic = load("res://assets/ui/card_epic_9p.png")
	_tex_card_legendary = load("res://assets/ui/card_legendary_9p.png")
	_tex_heart = load("res://assets/ui/icon_heart_ruby.png")
	_tex_coin = load("res://assets/ui/icon_coin_orb.png")
	_tex_speedo = load("res://assets/ui/icon_speedometer.png")
	_tex_pause = load("res://assets/ui/icon_pause_orb.png")
	_tex_play = load("res://assets/ui/icon_play_orb.png")
	_tex_fish = load("res://assets/ui/icon_fish_orb.png")
	_tex_help = load("res://assets/ui/icon_help_orb.png")
	if ResourceLoader.exists("res://assets/ui/icon_settings_orb.png"):
		_tex_settings = load("res://assets/ui/icon_settings_orb.png")
	_tex_logo = load("res://assets/ui/logo_falldash.png")
	_tex_bubble_orb = load("res://assets/ui/btn_bubble_orb.png")
	_tex_bubble_orb_p = load("res://assets/ui/btn_bubble_orb_pressed.png")
	_tex_pop_ring = load("res://assets/ui/bubble_pop_ring.png")


func _make_9p(tex: Texture2D, mh: float, mv: float, ph: float, pv: float) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = mh
	sb.texture_margin_right = mh
	sb.texture_margin_top = mv
	sb.texture_margin_bottom = mv
	sb.content_margin_left = ph
	sb.content_margin_right = ph
	sb.content_margin_top = pv
	sb.content_margin_bottom = pv
	return sb


func _style_label(lbl: Label, sz: int, col: Color, outline_col: Color = Color(0.02, 0.22, 0.42, 0.85), outline_px: int = 4) -> void:
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)
	if outline_px > 0:
		lbl.add_theme_color_override("font_outline_color", outline_col)
		lbl.add_theme_constant_override("outline_size", outline_px)


func _make_gloss_button(text: String, emerald: bool, min_h: float = 72.0, font_sz: int = 26, icon_tex: Texture2D = null) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0.0, min_h)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var st_n := _make_9p(_tex_btn_emerald if emerald else _tex_btn_aqua, 38.0, 18.0, 22.0, 10.0)
	var st_p := _make_9p(_tex_btn_emerald_p if emerald else _tex_btn_aqua_p, 38.0, 18.0, 22.0, 10.0)
	b.add_theme_stylebox_override("normal", st_n)
	b.add_theme_stylebox_override("hover", st_n)
	b.add_theme_stylebox_override("pressed", st_p)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_font_size_override("font_size", font_sz)
	b.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	b.add_theme_color_override("font_outline_color", Color(0.02, 0.26, 0.22, 0.88) if emerald else Color(0.02, 0.22, 0.46, 0.88))
	b.add_theme_constant_override("outline_size", 5)
	if icon_tex:
		b.icon = icon_tex
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 40)
		b.add_theme_constant_override("h_separation", 10)
	b.pressed.connect(func() -> void: play_bubble_pop_fx(b))
	return b

func play_bubble_pop_fx(ctrl: Control) -> void:
	bubble_pop_sfx.emit()
	if ctrl == null or not is_instance_valid(ctrl):
		return
	# Snappy elastic bubble squish/pop bounce!
	ctrl.pivot_offset = ctrl.size * 0.5
	var tw := create_tween()
	tw.tween_property(ctrl, "scale", Vector2(1.12, 0.90), 0.055).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(ctrl, "scale", Vector2(0.95, 1.06), 0.055).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(ctrl, "scale", Vector2(1.0, 1.0), 0.055).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	# 2D glossy mini soap-bubble droplet burst radiating outward and self-freeing cleanly!
	if _fx_layer == null or not is_instance_valid(_fx_layer):
		return
	var center: Vector2 = ctrl.get_global_rect().get_center()
	var count: int = 9
	for i in range(count):
		var ang: float = (float(i) / float(count)) * TAU + randf_range(-0.22, 0.22)
		var dist: float = randf_range(34.0, 68.0)
		var sz: float = randf_range(12.0, 22.0)
		var drop := TextureRect.new()
		drop.texture = _tex_pop_ring
		drop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		drop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		drop.size = Vector2(sz, sz)
		drop.position = center - Vector2(sz * 0.5, sz * 0.5)
		drop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fx_layer.add_child(drop)
		var target_pos: Vector2 = drop.position + Vector2(cos(ang), sin(ang)) * dist
		var ptw := create_tween().set_parallel(true)
		ptw.tween_property(drop, "position", target_pos, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		ptw.tween_property(drop, "scale", Vector2(0.35, 0.35), 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		ptw.tween_property(drop, "modulate:a", 0.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		ptw.chain().tween_callback(drop.queue_free)


func _make_close_bubble_orb(on_close: Callable) -> Button:
	var b := Button.new()
	b.text = "×"
	b.custom_minimum_size = Vector2(52.0, 52.0)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var st_n := StyleBoxTexture.new()
	st_n.texture = _tex_bubble_orb
	var st_p := StyleBoxTexture.new()
	st_p.texture = _tex_bubble_orb_p
	b.add_theme_stylebox_override("normal", st_n)
	b.add_theme_stylebox_override("hover", st_n)
	b.add_theme_stylebox_override("pressed", st_p)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_font_size_override("font_size", 28)
	b.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	b.add_theme_color_override("font_outline_color", Color(0.03, 0.30, 0.56, 0.85))
	b.add_theme_constant_override("outline_size", 4)
	b.pressed.connect(func() -> void:
		play_bubble_pop_fx(b)
		on_close.call()
	)
	return b



func _apply_safe_area() -> void:
	if not _top_margin_box:
		return
	var top_pad: int = 44
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var win_sz: Vector2i = DisplayServer.window_get_size()
	if win_sz.y > 0 and safe.position.y > 0:
		var vp_h: float = get_viewport().get_visible_rect().size.y
		var safe_logical: int = int(ceil(float(safe.position.y) * (vp_h / float(win_sz.y)))) + 10
		top_pad = maxi(44, safe_logical)
	_top_margin_box.add_theme_constant_override("margin_top", top_pad)


func _build_ui() -> void:
	# 1. Gameplay Top HUD Capsule (ZERO bottom buttons or sliders!)
	_hud_root = Control.new()
	_hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.visible = false
	add_child(_hud_root)

	_speed_lines_overlay = SpeedLinesOverlay.new()
	_speed_lines_overlay.visible = false
	_hud_root.add_child(_speed_lines_overlay)

	_top_margin_box = MarginContainer.new()
	_top_margin_box.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_margin_box.add_theme_constant_override("margin_left", 18)
	_top_margin_box.add_theme_constant_override("margin_right", 18)
	_top_margin_box.add_theme_constant_override("margin_top", 44)
	_top_margin_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_top_margin_box)

	var capsule := PanelContainer.new()
	capsule.add_theme_stylebox_override("panel", _make_9p(_tex_hud_capsule, 44.0, 26.0, 24.0, 14.0))
	capsule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_margin_box.add_child(capsule)

	var cap_v := VBoxContainer.new()
	cap_v.add_theme_constant_override("separation", 8)
	cap_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capsule.add_child(cap_v)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap_v.add_child(row)

	# Faceted Ruby Crystal Hearts
	_hearts_box = HBoxContainer.new()
	_hearts_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_hearts_box.add_theme_constant_override("separation", 2)
	_hearts_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_hearts_box)

	# Center telemetry stack (Zone title + Coins / Distance / Speed)
	var mid_v := VBoxContainer.new()
	mid_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_v.add_theme_constant_override("separation", 2)
	mid_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(mid_v)

	_zone_lbl = Label.new()
	_zone_lbl.text = "ZONE 01 · AERO MEADOW"
	_style_label(_zone_lbl, 18, Color(1.0, 1.0, 1.0), Color(0.02, 0.24, 0.46, 0.90), 4)
	mid_v.add_child(_zone_lbl)

	var stats_h := HBoxContainer.new()
	stats_h.add_theme_constant_override("separation", 10)
	stats_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid_v.add_child(stats_h)

	var coin_ic := TextureRect.new()
	coin_ic.texture = _tex_coin
	coin_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin_ic.custom_minimum_size = Vector2(24.0, 24.0)
	stats_h.add_child(coin_ic)

	_coin_lbl = Label.new()
	_coin_lbl.text = "0"
	_style_label(_coin_lbl, 19, Color(1.0, 0.96, 0.72), Color(0.04, 0.22, 0.42, 0.92), 4)
	stats_h.add_child(_coin_lbl)

	_dist_lbl = Label.new()
	_dist_lbl.text = "0 m"
	_style_label(_dist_lbl, 19, Color(1.0, 1.0, 1.0), Color(0.02, 0.22, 0.44, 0.92), 4)
	stats_h.add_child(_dist_lbl)

	var sep_lbl := Label.new()
	sep_lbl.text = "|"
	_style_label(sep_lbl, 18, Color(0.84, 0.98, 1.0, 0.78), Color(0.02, 0.24, 0.46, 0.55), 2)
	stats_h.add_child(sep_lbl)

	var spd_ic := TextureRect.new()
	spd_ic.texture = _tex_speedo
	spd_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spd_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	spd_ic.custom_minimum_size = Vector2(26.0, 24.0)
	stats_h.add_child(spd_ic)

	_speed_lbl = Label.new()
	_speed_lbl.text = "0 KM/H"
	_style_label(_speed_lbl, 19, Color(0.84, 1.0, 1.0), Color(0.02, 0.24, 0.46, 0.92), 4)
	stats_h.add_child(_speed_lbl)

	# Shimmering crystal soap-bubble Pause orb (matching attached HUD mockup!)
	_pause_btn = TextureButton.new()
	_pause_btn.texture_normal = _tex_bubble_orb
	_pause_btn.texture_pressed = _tex_bubble_orb_p
	_pause_btn.ignore_texture_size = true
	_pause_btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	_pause_btn.custom_minimum_size = Vector2(60.0, 60.0)
	var p_lbl := Label.new()
	p_lbl.text = "||"
	p_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label(p_lbl, 24, Color(1.0, 1.0, 1.0), Color(0.03, 0.30, 0.56, 0.75), 3)
	_pause_btn.add_child(p_lbl)
	_pause_btn.pressed.connect(func() -> void:
		play_bubble_pop_fx(_pause_btn)
		pause_pressed.emit()
	)
	row.add_child(_pause_btn)

	# Liquid-cyan progress tube inset cleanly inside the straight span of the top rounded capsule!
	var prog_pad := MarginContainer.new()
	prog_pad.add_theme_constant_override("margin_left", 32)
	prog_pad.add_theme_constant_override("margin_right", 32)
	prog_pad.add_theme_constant_override("margin_top", 0)
	prog_pad.add_theme_constant_override("margin_bottom", 0)
	prog_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap_v.add_child(prog_pad)

	var prog_bg := Panel.new()
	prog_bg.custom_minimum_size = Vector2(0.0, 11.0)
	prog_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pbg_st := StyleBoxFlat.new()
	pbg_st.bg_color = Color(0.03, 0.24, 0.46, 0.56)
	pbg_st.border_color = Color(0.86, 0.99, 1.0, 0.85)
	pbg_st.set_border_width_all(1)
	pbg_st.set_corner_radius_all(6)
	prog_bg.add_theme_stylebox_override("panel", pbg_st)
	prog_pad.add_child(prog_bg)

	_prog_fill = ColorRect.new()
	_prog_fill.color = Color(0.24, 0.96, 1.0, 0.95)
	_prog_fill.anchor_left = 0.0
	_prog_fill.anchor_top = 0.0
	_prog_fill.anchor_bottom = 1.0
	_prog_fill.anchor_right = 0.02
	_prog_fill.offset_left = 2.0
	_prog_fill.offset_top = 2.0
	_prog_fill.offset_bottom = -2.0
	_prog_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prog_bg.add_child(_prog_fill)

	# Radiant liquid-aqua callout pill (HYDRO SKIM! / SLOPE BOOST! / RAMP LAUNCH!)
	var toast_center := CenterContainer.new()
	toast_center.set_anchors_preset(Control.PRESET_TOP_WIDE)
	toast_center.offset_top = 178.0
	toast_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(toast_center)

	_toast_wrap = PanelContainer.new()
	_toast_wrap.custom_minimum_size = Vector2(280.0, 96.0)
	_toast_wrap.add_theme_stylebox_override("panel", _make_9p(_tex_pill_toast, 56.0, 28.0, 44.0, 22.0))
	_toast_wrap.visible = false
	_toast_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_center.add_child(_toast_wrap)

	_toast_lbl = Label.new()
	_toast_lbl.text = "HYDRO SKIM!"
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_toast_lbl, 28, Color(1.0, 1.0, 1.0), Color(0.02, 0.28, 0.56, 0.92), 6)
	_toast_wrap.add_child(_toast_lbl)

	# Clean biome banner
	_biome_banner = Label.new()
	_biome_banner.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_biome_banner.offset_top = 258.0
	_biome_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_biome_banner, 22, Color(1.0, 1.0, 1.0), Color(0.03, 0.26, 0.48, 0.88), 5)
	_biome_banner.visible = false
	_biome_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_biome_banner)

	update_hearts(1, 1)

	_build_title_overlay()
	_build_fish_modal()
	_build_perk_overlay()
	_build_pause_overlay()
	_build_gameover_overlay()
	_build_joystick()

	_tutorial_panel = TutorialPanel.new()
	_tutorial_panel.visible = false
	_tutorial_panel.dismissed.connect(func() -> void: tutorial_dismissed.emit())
	_tutorial_panel.bubble_pop_requested.connect(func(ctrl: Control) -> void: play_bubble_pop_fx(ctrl))
	add_child(_tutorial_panel)
	_build_loading_overlay()
	_build_victory_overlay()
	_build_sanctuary_overlay()
	_build_fish_discover_overlay()

	_fx_layer = Control.new()
	_fx_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fx_layer)


func _build_title_overlay() -> void:
	_title_overlay = Control.new()
	_title_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_title_overlay)
	_title_overlay.add_child(TitleBackdrop.new())

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 92)
	margin.add_theme_constant_override("margin_bottom", 64)
	_title_overlay.add_child(margin)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 24)
	margin.add_child(vb)

	# Gleaming 3D Crystal-Water FALLDASH Logo!
	var logo := TextureRect.new()
	logo.texture = _tex_logo
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(468.0, 134.0)
	vb.add_child(logo)

	# Clean Selected Fish Pill (no crammed 10-row list on Title!)
	var pill_center := CenterContainer.new()
	vb.add_child(pill_center)

	var fish_pill := PanelContainer.new()
	fish_pill.custom_minimum_size = Vector2(0.0, 58.0)
	# Smooth rounded crystal bubble pill (same toast bubble as HYDRO SKIM!, no tapered side tips!)
	fish_pill.add_theme_stylebox_override("panel", _make_9p(_tex_pill_toast, 56.0, 16.0, 40.0, 12.0))
	pill_center.add_child(fish_pill)

	_title_fish_pill_lbl = Label.new()
	_title_fish_pill_lbl.text = "GARY · Classic Goldfish"
	_title_fish_pill_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_title_fish_pill_lbl, 20, Color(1.0, 1.0, 1.0), Color(0.02, 0.24, 0.46, 0.90), 4)
	fish_pill.add_child(_title_fish_pill_lbl)

	# Sleek Frutiger Aero Level Selector Pill (lets player jump straight into Golden Desert or any biome!)
	var lvl_row := HBoxContainer.new()
	lvl_row.alignment = BoxContainer.ALIGNMENT_CENTER
	lvl_row.add_theme_constant_override("separation", 10)
	vb.add_child(lvl_row)

	var prev_lvl := _make_gloss_button("◀", false, 54.0, 22)
	prev_lvl.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	prev_lvl.custom_minimum_size = Vector2(64.0, 54.0)
	prev_lvl.pressed.connect(func() -> void:
		set_selected_level((_selected_level_idx - 1 + LEVEL_NAMES.size()) % LEVEL_NAMES.size(), true)
	)
	lvl_row.add_child(prev_lvl)

	var lvl_pill := PanelContainer.new()
	lvl_pill.custom_minimum_size = Vector2(310.0, 54.0)
	lvl_pill.add_theme_stylebox_override("panel", _make_9p(_tex_pill_toast, 56.0, 16.0, 26.0, 10.0))
	lvl_row.add_child(lvl_pill)

	_title_level_lbl = Label.new()
	_title_level_lbl.text = "COURSE · AERO MEADOW"
	_title_level_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_title_level_lbl, 18, Color(1.0, 1.0, 1.0), Color(0.02, 0.24, 0.46, 0.90), 4)
	lvl_pill.add_child(_title_level_lbl)

	var next_lvl := _make_gloss_button("▶", false, 54.0, 22)
	next_lvl.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	next_lvl.custom_minimum_size = Vector2(64.0, 54.0)
	next_lvl.pressed.connect(func() -> void:
		set_selected_level((_selected_level_idx + 1) % LEVEL_NAMES.size(), true)
	)
	lvl_row.add_child(next_lvl)

	# Two big thumb-friendly glossy pill buttons side-by-side: PLAY + FISH!
	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 16)
	vb.add_child(btn_row)

	var play_btn := _make_gloss_button("PLAY", true, 82.0, 28, _tex_play)
	play_btn.pressed.connect(func() -> void: play_pressed.emit())
	btn_row.add_child(play_btn)

	var fish_btn := _make_gloss_button("FISH", false, 82.0, 28, _tex_fish)
	fish_btn.pressed.connect(func() -> void: show_fish_modal())
	btn_row.add_child(fish_btn)

	# Direct SANCTUARY LAKE hub button right on Main Menu!
	var sanc_btn := _make_gloss_button("SANCTUARY LAKE", false, 68.0, 22, _tex_fish)
	sanc_btn.pressed.connect(func() -> void: sanctuary_pressed.emit())
	vb.add_child(sanc_btn)

	# Crisp Frutiger Aero SETTINGS + HOW TO PLAY row directly on Main Menu!
	var sub_row := HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 14)
	vb.add_child(sub_row)

	var settings_btn := _make_gloss_button("SETTINGS", false, 68.0, 21, _tex_settings)
	settings_btn.pressed.connect(func() -> void: show_settings_from_menu())
	sub_row.add_child(settings_btn)

	var how_btn := _make_gloss_button("HOW TO PLAY", false, 68.0, 20, _tex_help)
	how_btn.pressed.connect(func() -> void: show_tutorial())
	sub_row.add_child(how_btn)


func _build_fish_modal() -> void:
	_fish_modal = Control.new()
	_fish_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fish_modal.visible = false
	add_child(_fish_modal)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.16, 0.34, 0.64)
	_fish_modal.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fish_modal.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(496.0, 0.0)
	card.add_theme_stylebox_override("panel", _make_9p(_tex_panel_glass, 44.0, 44.0, 22.0, 22.0))
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	card.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(hdr)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(52.0, 52.0)
	hdr.add_child(spacer)

	var title := Label.new()
	title.text = "CHOOSE YOUR FISH"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(title, 26, Color(0.04, 0.22, 0.44), Color(1.0, 1.0, 1.0, 0.80), 2)
	hdr.add_child(title)

	hdr.add_child(_make_close_bubble_orb(func() -> void: _fish_modal.visible = false))

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	vb.add_child(grid)

	_fish_btn_map.clear()
	for f in FISH_LIST:
		var fid: String = str(f["id"])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(214.0, 74.0)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		btn.pressed.connect(func() -> void:
			play_bubble_pop_fx(btn)
			set_selected_fish(fid)
			fish_selected.emit(fid)
		)
		grid.add_child(btn)

		var hb := HBoxContainer.new()
		hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hb.offset_left = 14.0
		hb.offset_right = -10.0
		hb.alignment = BoxContainer.ALIGNMENT_BEGIN
		hb.add_theme_constant_override("separation", 10)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(hb)

		var sw := Panel.new()
		sw.custom_minimum_size = Vector2(28.0, 28.0)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sw_st := StyleBoxFlat.new()
		sw_st.bg_color = f["col"]
		sw_st.border_color = Color(1.0, 1.0, 1.0, 0.96)
		sw_st.set_border_width_all(3)
		sw_st.set_corner_radius_all(14)
		sw.add_theme_stylebox_override("panel", sw_st)
		hb.add_child(sw)

		var tv := VBoxContainer.new()
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.add_theme_constant_override("separation", 1)
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(tv)

		var nl := Label.new()
		nl.text = str(f["name"])
		_style_label(nl, 20, Color(1.0, 1.0, 1.0), Color(0.02, 0.22, 0.44, 0.92), 4)
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(nl)

		var sl := Label.new()
		sl.text = str(f["sub"])
		_style_label(sl, 14, Color(0.90, 0.98, 1.0), Color(0.02, 0.20, 0.40, 0.72), 2)
		sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(sl)

		_fish_btn_map[fid] = btn

	var done_btn := _make_gloss_button("DONE", true, 68.0, 25)
	done_btn.pressed.connect(func() -> void: _fish_modal.visible = false)
	vb.add_child(done_btn)

	set_selected_fish(_selected_fish)


func set_selected_fish(fid: String) -> void:
	_selected_fish = fid
	_refresh_joystick_fish()
	for f in FISH_LIST:
		if str(f["id"]) == fid and _title_fish_pill_lbl:
			_title_fish_pill_lbl.text = "%s · %s" % [str(f["name"]).to_upper(), str(f["sub"])]
	for k in _fish_btn_map.keys():
		var b: Button = _fish_btn_map[k]
		var sel: bool = (k == fid)
		var st := _make_9p(_tex_btn_emerald if sel else _tex_btn_aqua, 36.0, 18.0, 12.0, 8.0)
		b.add_theme_stylebox_override("normal", st)
		b.add_theme_stylebox_override("hover", st)
		b.add_theme_stylebox_override("pressed", st)


func _build_perk_overlay() -> void:
	_perk_overlay = Control.new()
	_perk_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_perk_overlay.visible = false
	add_child(_perk_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.20, 0.38, 0.58)
	_perk_overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_perk_overlay.add_child(center)

	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(492.0, 0.0)
	vb.add_theme_constant_override("separation", 16)
	center.add_child(vb)

	# Glossy CHOOSE A PERK Header Pill (matches mockup!)
	var hdr_pill := PanelContainer.new()
	hdr_pill.add_theme_stylebox_override("panel", _make_9p(_tex_hud_capsule, 48.0, 32.0, 24.0, 14.0))
	vb.add_child(hdr_pill)

	var hdr_v := VBoxContainer.new()
	hdr_v.add_theme_constant_override("separation", 2)
	hdr_pill.add_child(hdr_v)

	var title := Label.new()
	title.text = "CHOOSE A PERK"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(title, 32, Color(0.04, 0.20, 0.44), Color(1.0, 1.0, 1.0, 0.85), 3)
	hdr_v.add_child(title)

	_perk_sub_lbl = Label.new()
	_perk_sub_lbl.text = "Zone 01 Clear"
	_perk_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_perk_sub_lbl, 17, Color(1.0, 1.0, 1.0), Color(0.02, 0.22, 0.44, 0.85), 3)
	hdr_v.add_child(_perk_sub_lbl)

	_perk_cards_box = VBoxContainer.new()
	_perk_cards_box.add_theme_constant_override("separation", 14)
	vb.add_child(_perk_cards_box)


func _build_pause_overlay() -> void:
	_pause_overlay = Control.new()
	_pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.visible = false
	add_child(_pause_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.18, 0.36, 0.62)
	_pause_overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(492.0, 0.0)
	card.add_theme_stylebox_override("panel", _make_9p(_tex_panel_glass, 44.0, 44.0, 24.0, 22.0))
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(title, 34, Color(0.04, 0.22, 0.44), Color(1.0, 1.0, 1.0, 0.78), 3)
	_pause_title_lbl = title
	vb.add_child(title)

	var res_btn := _make_gloss_button("RESUME", true, 66.0, 24)
	res_btn.pressed.connect(func() -> void: resume_pressed.emit())
	_pause_resume_btn = res_btn
	vb.add_child(res_btn)

	# Control Mode toggle (TILT / TOUCH DRAG)
	_mode_btn = _make_gloss_button("TILT CONTROLS: ON", true, 58.0, 20)
	_mode_btn.pressed.connect(func() -> void:
		set_tilt_enabled(not tilt_enabled)
		control_settings_changed.emit()
	)
	vb.add_child(_mode_btn)

	# Tilt Sensitivity + Live Tilt Sensor Bar!
	var tilt_panel := PanelContainer.new()
	var tp_st := StyleBoxFlat.new()
	tp_st.bg_color = Color(0.04, 0.30, 0.56, 0.44)
	tp_st.border_color = Color(0.88, 0.99, 1.0, 0.80)
	tp_st.set_border_width_all(2)
	tp_st.set_corner_radius_all(18)
	tp_st.set_content_margin_all(12)
	tilt_panel.add_theme_stylebox_override("panel", tp_st)
	_tilt_panel = tilt_panel
	vb.add_child(tilt_panel)

	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 8)
	tilt_panel.add_child(tv)

	_tilt_val_lbl = Label.new()
	_tilt_val_lbl.text = "Tilt Sensitivity: 1.25x"
	_style_label(_tilt_val_lbl, 18, Color(1.0, 1.0, 1.0), Color(0.02, 0.20, 0.40, 0.85), 3)
	tv.add_child(_tilt_val_lbl)

	_tilt_slider = HSlider.new()
	_tilt_slider.min_value = 0.50
	_tilt_slider.max_value = 2.50
	_tilt_slider.step = 0.05
	_tilt_slider.value = tilt_sensitivity
	_tilt_slider.custom_minimum_size = Vector2(0.0, 32.0)
	_tilt_slider.value_changed.connect(func(v: float) -> void:
		tilt_sensitivity = v
		_tilt_val_lbl.text = "Tilt Sensitivity: %.2fx" % v
		tilt_sensitivity_changed.emit(v)
	)
	tv.add_child(_tilt_slider)

	_tilt_bar = TiltSensorBar.new()
	tv.add_child(_tilt_bar)

	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 10)
	tv.add_child(trow)

	var recenter_btn := _make_gloss_button("RECENTER", false, 52.0, 18)
	recenter_btn.pressed.connect(func() -> void:
		calibrate_tilt(true)
		show_toast("TILT CENTERED!")
	)
	trow.add_child(recenter_btn)

	_invert_btn = _make_gloss_button("INVERT: OFF", false, 52.0, 18)
	_invert_btn.pressed.connect(func() -> void:
		invert_tilt = not invert_tilt
		_refresh_control_labels()
		control_settings_changed.emit()
	)
	trow.add_child(_invert_btn)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 10)
	vb.add_child(row2)

	_music_btn = _make_gloss_button("MUSIC: ON", false, 56.0, 19)
	_music_btn.pressed.connect(func() -> void:
		_music_enabled = not _music_enabled
		_music_btn.text = "MUSIC: ON" if _music_enabled else "MUSIC: OFF"
		music_toggled.emit(_music_enabled)
	)
	row2.add_child(_music_btn)

	var how_btn := _make_gloss_button("HOW TO PLAY", false, 56.0, 19)
	how_btn.pressed.connect(func() -> void: show_tutorial())
	_pause_how_btn = how_btn
	row2.add_child(how_btn)

	var row3 := HBoxContainer.new()
	row3.add_theme_constant_override("separation", 10)
	_pause_row3 = row3
	vb.add_child(row3)

	var rst_btn := _make_gloss_button("RESTART", false, 56.0, 19)
	rst_btn.pressed.connect(func() -> void: restart_pressed.emit())
	row3.add_child(rst_btn)

	var sw_btn := _make_gloss_button("TITLE", false, 56.0, 19)
	sw_btn.pressed.connect(func() -> void: switch_fish_pressed.emit())
	row3.add_child(sw_btn)

	_settings_done_btn = _make_gloss_button("DONE", true, 64.0, 24)
	_settings_done_btn.visible = false
	_settings_done_btn.pressed.connect(func() -> void: close_settings_to_menu())
	vb.add_child(_settings_done_btn)


func _build_gameover_overlay() -> void:
	_gameover_overlay = Control.new()
	_gameover_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_gameover_overlay.visible = false
	add_child(_gameover_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.16, 0.34, 0.62)
	_gameover_overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_gameover_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(480.0, 0.0)
	card.add_theme_stylebox_override("panel", _make_9p(_tex_panel_glass, 44.0, 44.0, 26.0, 26.0))
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 18)
	card.add_child(vb)

	var title := Label.new()
	title.text = "SPLASHED OUT!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(title, 34, Color(0.04, 0.22, 0.44), Color(1.0, 1.0, 1.0, 0.80), 3)
	vb.add_child(title)

	_gameover_sub_lbl = Label.new()
	_gameover_sub_lbl.text = "Zone 01 · 0 m · 0 Bubbles"
	_gameover_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_gameover_sub_lbl, 21, Color(1.0, 1.0, 1.0), Color(0.02, 0.22, 0.44, 0.90), 4)
	vb.add_child(_gameover_sub_lbl)

	var retry := _make_gloss_button("PLAY AGAIN", true, 72.0, 26)
	retry.pressed.connect(func() -> void: restart_pressed.emit())
	vb.add_child(retry)

	var sw := _make_gloss_button("TITLE & FISH", false, 64.0, 22)
	sw.pressed.connect(func() -> void: switch_fish_pressed.emit())
	vb.add_child(sw)


func _refresh_control_labels() -> void:
	if _mode_btn:
		_mode_btn.text = "TILT CONTROLS: ON" if tilt_enabled else "TILT CONTROLS: OFF"
	if _invert_btn:
		_invert_btn.text = "INVERT: ON" if invert_tilt else "INVERT: OFF"
	# Dim tilt-only controls while tilt is OFF (joystick mode)
	if _tilt_panel:
		_tilt_panel.modulate = Color(1, 1, 1, 1) if tilt_enabled else Color(1, 1, 1, 0.38)
	if _invert_btn:
		_invert_btn.disabled = not tilt_enabled
	_update_joystick_visibility()


func set_tilt_enabled(on: bool) -> void:
	tilt_enabled = on
	control_mode = "tilt" if on else "joystick"
	if _joystick:
		_joystick.reset_stick()
	steer_value = 0.0
	drop_held = false
	_refresh_control_labels()


func set_control_settings(mode: String, inv: bool) -> void:
	invert_tilt = inv
	set_tilt_enabled(mode == "tilt")


func _update_joystick_visibility() -> void:
	var sanc_controls: bool = _sanctuary_mode and (not _photo_mode) and (_fish_discover_overlay == null or not _fish_discover_overlay.visible)
	var hud_on: bool = (_is_playing and _hud_root != null and _hud_root.visible) or sanc_controls
	if _joystick:
		var show: bool = ((not tilt_enabled) and _is_playing and _hud_root != null and _hud_root.visible) or sanc_controls
		_joystick.visible = show
		if not show:
			_joystick.reset_stick()
	if _drop_btn:
		_drop_btn.sanctuary_mode = _sanctuary_mode
		_drop_btn.visible = hud_on
		if not hud_on:
			_drop_btn.reset_hold()
		_drop_btn.queue_redraw()
	if _dash_item_btn:
		_dash_item_btn.sanctuary_mode = _sanctuary_mode
		_dash_item_btn.visible = hud_on
		_dash_item_btn.queue_redraw()

func set_dash_item_count(cnt: int) -> void:
	if _dash_item_btn:
		_dash_item_btn.set_count(cnt)


func _build_joystick() -> void:
	# Raised right-side SIDEWAYS-ONLY frosted aqua-glass capsule slider (natural right-thumb ergonomics!)
	_joystick = BubbleFishJoystick.new()
	_joystick.name = "BubbleFishJoystick"
	_joystick.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_joystick.anchor_left = 1.0
	_joystick.anchor_right = 1.0
	_joystick.anchor_top = 1.0
	_joystick.anchor_bottom = 1.0
	_joystick.offset_left = -228.0
	_joystick.offset_right = -14.0
	_joystick.offset_top = -276.0
	_joystick.offset_bottom = -164.0
	_joystick.visible = false
	add_child(_joystick)
	_refresh_joystick_fish()

	# Bottom-left bespoke glossy Frutiger Aero aqua-glass DROP orb button (always visible in gameplay!)
	_drop_btn = DropOrbButton.new()
	_drop_btn.name = "DropOrbButton"
	_drop_btn.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_drop_btn.anchor_left = 0.0
	_drop_btn.anchor_right = 0.0
	_drop_btn.anchor_top = 1.0
	_drop_btn.anchor_bottom = 1.0
	_drop_btn.offset_left = 20.0
	_drop_btn.offset_right = 144.0
	_drop_btn.offset_top = -170.0
	_drop_btn.offset_bottom = -46.0
	_drop_btn.visible = false
	add_child(_drop_btn)

	# Stacked cleanly ABOVE Drop: bespoke glossy Frutiger Aero Rare-Item Hydro-DASH orb button!
	_dash_item_btn = DashItemBubbleButton.new()
	_dash_item_btn.name = "DashItemBubbleButton"
	_dash_item_btn.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_dash_item_btn.anchor_left = 0.0
	_dash_item_btn.anchor_right = 0.0
	_dash_item_btn.anchor_top = 1.0
	_dash_item_btn.anchor_bottom = 1.0
	_dash_item_btn.offset_left = 28.0
	_dash_item_btn.offset_right = 136.0
	_dash_item_btn.offset_top = -296.0
	_dash_item_btn.offset_bottom = -188.0
	_dash_item_btn.visible = false
	_dash_item_btn.item_triggered.connect(func() -> void:
		dash_pressed = true
		play_bubble_pop_fx(_dash_item_btn)
	)
	add_child(_dash_item_btn)


func _refresh_joystick_fish() -> void:
	if _joystick == null:
		return
	for f in FISH_LIST:
		if str(f["id"]) == _selected_fish:
			_joystick.set_fish(f["col"], str(f["id"]) == "black_moor")
			return
	_joystick.set_fish(Color(1.0, 0.48, 0.10), false)


func _read_tilt_sensor() -> Vector3:
	var g: Vector3 = Input.get_gravity()
	if g.length_squared() > 0.05:
		return g
	return Input.get_accelerometer()


func calibrate_tilt(manual: bool = false) -> void:
	# Never lock onto (0,0,0) on frame 0 — default upright neutral is 0.0 unless user taps RECENTER!
	_tilt_smooth_x = 0.0
	if manual:
		var s: Vector3 = _read_tilt_sensor()
		if s.length_squared() > 0.05:
			_tilt_neutral_x = (s.x / 9.81)
		else:
			_tilt_neutral_x = 0.0
	else:
		_tilt_neutral_x = 0.0


func set_tilt_sensitivity(v: float) -> void:
	tilt_sensitivity = clampf(v, 0.50, 2.50)
	if _tilt_slider:
		_tilt_slider.value = tilt_sensitivity
	if _tilt_val_lbl:
		_tilt_val_lbl.text = "Tilt Sensitivity: %.2fx" % tilt_sensitivity


func show_tutorial() -> void:
	_is_playing = false
	_reset_touches()
	_update_joystick_visibility()
	if _tutorial_panel:
		_tutorial_panel.visible = true


func show_fish_modal() -> void:
	if _fish_modal:
		_fish_modal.visible = true


func show_title() -> void:
	_is_playing = false
	if _speed_lines_overlay:
		_speed_lines_overlay.visible = false
	_reset_touches()
	_update_joystick_visibility()
	_hud_root.visible = false
	_title_overlay.visible = true
	_fish_modal.visible = false
	_perk_overlay.visible = false
	_pause_overlay.visible = false
	_gameover_overlay.visible = false
	if _loading_overlay: _loading_overlay.visible = false
	if _victory_overlay: _victory_overlay.visible = false
	_sanctuary_mode = false
	_photo_mode = false
	if _sanctuary_overlay: _sanctuary_overlay.visible = false
	if _photo_exit_btn: _photo_exit_btn.visible = false
	if _fish_discover_overlay: _fish_discover_overlay.visible = false


func show_gameplay() -> void:
	_is_playing = true
	_hud_root.visible = true
	_title_overlay.visible = false
	_fish_modal.visible = false
	_perk_overlay.visible = false
	_pause_overlay.visible = false
	_gameover_overlay.visible = false
	if _loading_overlay: _loading_overlay.visible = false
	if _victory_overlay: _victory_overlay.visible = false
	_sanctuary_mode = false
	_photo_mode = false
	if _sanctuary_overlay: _sanctuary_overlay.visible = false
	if _photo_exit_btn: _photo_exit_btn.visible = false
	if _fish_discover_overlay: _fish_discover_overlay.visible = false
	_apply_safe_area()
	_update_joystick_visibility()


func show_pause() -> void:
	_settings_from_menu = false
	_is_playing = false
	_reset_touches()
	_update_joystick_visibility()
	if _pause_title_lbl:
		_pause_title_lbl.text = "PAUSED"
	if _pause_resume_btn:
		_pause_resume_btn.visible = true
	if _pause_how_btn:
		_pause_how_btn.visible = true
	if _pause_row3:
		_pause_row3.visible = true
	if _settings_done_btn:
		_settings_done_btn.visible = false
	_pause_overlay.visible = true


func show_settings_from_menu() -> void:
	_settings_from_menu = true
	_is_playing = false
	_reset_touches()
	_update_joystick_visibility()
	if _pause_title_lbl:
		_pause_title_lbl.text = "SETTINGS"
	if _pause_resume_btn:
		_pause_resume_btn.visible = false
	if _pause_how_btn:
		_pause_how_btn.visible = false
	if _pause_row3:
		_pause_row3.visible = false
	if _settings_done_btn:
		_settings_done_btn.visible = true
	_pause_overlay.visible = true


func close_settings_to_menu() -> void:
	_settings_from_menu = false
	_pause_overlay.visible = false
	_title_overlay.visible = true


func set_selected_level(idx: int, emit_sig: bool = false) -> void:
	_selected_level_idx = clampi(idx, 0, LEVEL_NAMES.size() - 1)
	if _title_level_lbl:
		_title_level_lbl.text = "COURSE · %s" % LEVEL_NAMES[_selected_level_idx]
	if emit_sig:
		level_selected.emit(_selected_level_idx)


func update_speed_lines(intensity: float, dive_tint: float, boost_flash: float = 0.0) -> void:
	if _speed_lines_overlay == null:
		return
	var vis: bool = _is_playing and (intensity > 0.01 or boost_flash > 0.01)
	_speed_lines_overlay.visible = vis
	if vis:
		_speed_lines_overlay.intensity = clampf(intensity, 0.0, 1.0)
		_speed_lines_overlay.dive_tint = clampf(dive_tint, 0.0, 1.0)
		_speed_lines_overlay.boost_flash = clampf(boost_flash, 0.0, 1.0)
		_speed_lines_overlay.queue_redraw()


func show_gameover(stage_num: int, coins: int, dist_m: int) -> void:
	_is_playing = false
	_reset_touches()
	_update_joystick_visibility()
	_hud_root.visible = false
	_gameover_sub_lbl.text = "Zone %02d · %d m · %d Bubbles" % [stage_num, dist_m, coins]
	_gameover_overlay.visible = true

func _build_loading_overlay() -> void:
	_loading_overlay = Control.new()
	_loading_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_loading_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_loading_overlay.visible = false
	add_child(_loading_overlay)

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.24, 0.46, 0.90)
	_loading_overlay.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_loading_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(496.0, 0.0)
	card.add_theme_stylebox_override("panel", _make_9p(_tex_panel_glass, 44.0, 44.0, 24.0, 22.0))
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	card.add_child(vb)

	_loading_title_lbl = Label.new()
	_loading_title_lbl.text = "LOADING · AERO MEADOW"
	_loading_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading_title_lbl.add_theme_font_size_override("font_size", 24)
	_loading_title_lbl.add_theme_color_override("font_color", Color(0.04, 0.30, 0.54))
	vb.add_child(_loading_title_lbl)

	_loading_anim = TutorialPanel.SlopeDropAnim.new()
	_loading_anim.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(_loading_anim)

	var tip := Label.new()
	tip.text = "TIP: Hold DROP over downhill slopes to align parallel and trigger a PERFECT! speed surge."
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.add_theme_font_size_override("font_size", 16)
	tip.add_theme_color_override("font_color", Color(0.05, 0.24, 0.42))
	vb.add_child(tip)

	_loading_bar = ProgressBar.new()
	_loading_bar.custom_minimum_size = Vector2(420.0, 22.0)
	_loading_bar.min_value = 0.0
	_loading_bar.max_value = 100.0
	_loading_bar.value = 15.0
	_loading_bar.show_percentage = false
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.06, 0.28, 0.48, 0.35)
	bar_bg.set_corner_radius_all(11)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = Color(0.16, 0.88, 0.94, 0.96)
	bar_fill.set_corner_radius_all(11)
	_loading_bar.add_theme_stylebox_override("background", bar_bg)
	_loading_bar.add_theme_stylebox_override("fill", bar_fill)
	vb.add_child(_loading_bar)


func show_loading_screen(biome_name: String) -> void:
	_is_playing = false
	_reset_touches()
	_update_joystick_visibility()
	_title_overlay.visible = false
	_hud_root.visible = false
	_gameover_overlay.visible = false
	if _victory_overlay:
		_victory_overlay.visible = false
	if _loading_title_lbl:
		_loading_title_lbl.text = "LOADING · %s" % biome_name
	if _loading_bar:
		_loading_bar.value = 12.0
	if _loading_overlay:
		_loading_overlay.visible = true


func set_loading_progress(pct01: float) -> void:
	if _loading_bar:
		_loading_bar.value = clampf(pct01 * 100.0, 0.0, 100.0)


func hide_loading_screen() -> void:
	if _loading_overlay:
		_loading_overlay.visible = false


func show_sanctuary(mood_i: int = 0) -> void:
	_is_playing = false
	_sanctuary_mode = true
	_photo_mode = false
	if _speed_lines_overlay:
		_speed_lines_overlay.visible = false
	_hud_root.visible = false
	_title_overlay.visible = false
	_fish_modal.visible = false
	_perk_overlay.visible = false
	_pause_overlay.visible = false
	_gameover_overlay.visible = false
	if _loading_overlay: _loading_overlay.visible = false
	if _victory_overlay: _victory_overlay.visible = false
	if _fish_discover_overlay: _fish_discover_overlay.visible = false
	if _sanctuary_overlay: _sanctuary_overlay.visible = true
	if _photo_exit_btn: _photo_exit_btn.visible = false
	set_sanctuary_mood(mood_i)
	if _dash_item_btn:
		_dash_item_btn.set_count(1)
	_reset_touches()
	_update_joystick_visibility()

func set_sanctuary_mood(mood_i: int) -> void:
	if _sanctuary_mood_btn == null:
		return
	var labels := ["NOON", "SUNSET", "STARLIGHT"]
	_sanctuary_mood_btn.text = labels[posmod(mood_i, 3)]

func update_sanctuary_school(following_cnt: int) -> void:
	if _sanctuary_school_lbl != null:
		_sanctuary_school_lbl.text = "SCHOOL: %d/9" % following_cnt

func set_photo_mode(active: bool) -> void:
	_photo_mode = active
	if _sanctuary_overlay:
		_sanctuary_overlay.visible = _sanctuary_mode and (not active)
	if _photo_exit_btn:
		_photo_exit_btn.visible = _sanctuary_mode and active
	_update_joystick_visibility()

func is_fish_discover_open() -> bool:
	return _fish_discover_overlay != null and _fish_discover_overlay.visible

func show_fish_discover_popup(entry: Dictionary) -> void:
	if _fish_discover_overlay == null:
		return
	_discover_fish_id = str(entry.get("id", "gary"))
	_discover_title_lbl.text = "NEW FISH FRIEND!"
	_discover_name_lbl.text = str(entry.get("name", "Fish")).to_upper()
	_discover_sub_lbl.text = str(entry.get("sub", "Sanctuary Swimmer"))
	var col: Color = entry.get("col", Color(0.2, 0.8, 1.0)) as Color
	_discover_badge.color = col
	_fish_discover_overlay.visible = true
	_reset_touches()
	_update_joystick_visibility()

func hide_fish_discover_popup() -> void:
	if _fish_discover_overlay != null:
		_fish_discover_overlay.visible = false
	_update_joystick_visibility()

func _build_sanctuary_overlay() -> void:
	_sanctuary_overlay = Control.new()
	_sanctuary_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sanctuary_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sanctuary_overlay.visible = false
	add_child(_sanctuary_overlay)

	var top_bar := HBoxContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 16.0
	top_bar.offset_right = -16.0
	top_bar.offset_top = 42.0
	top_bar.offset_bottom = 96.0
	top_bar.add_theme_constant_override("separation", 10)
	_sanctuary_overlay.add_child(top_bar)

	var menu_btn := _make_gloss_button("MENU", false, 52.0, 17)
	menu_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	menu_btn.custom_minimum_size = Vector2(104.0, 52.0)
	menu_btn.pressed.connect(func() -> void: sanctuary_menu_pressed.emit())
	top_bar.add_child(menu_btn)

	_sanctuary_mood_btn = _make_gloss_button("NOON", false, 52.0, 17)
	_sanctuary_mood_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sanctuary_mood_btn.pressed.connect(func() -> void: sanctuary_mood_pressed.emit())
	top_bar.add_child(_sanctuary_mood_btn)

	var photo_btn := _make_gloss_button("PHOTO", false, 52.0, 17)
	photo_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	photo_btn.custom_minimum_size = Vector2(114.0, 52.0)
	photo_btn.pressed.connect(func() -> void: set_photo_mode(true))
	top_bar.add_child(photo_btn)

	# Subtle Sanctuary Lake header pill showing Fish School count
	var sub_pill := PanelContainer.new()
	sub_pill.set_anchors_preset(Control.PRESET_TOP_WIDE)
	sub_pill.offset_left = 110.0
	sub_pill.offset_right = -110.0
	sub_pill.offset_top = 104.0
	sub_pill.offset_bottom = 152.0
	sub_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_pill.add_theme_stylebox_override("panel", _make_9p(_tex_pill_toast, 48.0, 12.0, 20.0, 6.0))
	_sanctuary_overlay.add_child(sub_pill)

	_sanctuary_school_lbl = Label.new()
	_sanctuary_school_lbl.text = "SCHOOL: 0/9"
	_sanctuary_school_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_sanctuary_school_lbl, 16, Color(1.0, 1.0, 1.0), Color(0.02, 0.24, 0.44, 0.90), 3)
	sub_pill.add_child(_sanctuary_school_lbl)

	# Clean minimal Photo Mode exit button (only visible while in Photo Mode)
	_photo_exit_btn = _make_gloss_button("EXIT PHOTO", false, 44.0, 15)
	_photo_exit_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_photo_exit_btn.offset_left = -148.0
	_photo_exit_btn.offset_right = -16.0
	_photo_exit_btn.offset_top = 42.0
	_photo_exit_btn.offset_bottom = 86.0
	_photo_exit_btn.modulate = Color(1.0, 1.0, 1.0, 0.65)
	_photo_exit_btn.visible = false
	_photo_exit_btn.pressed.connect(func() -> void: set_photo_mode(false))
	add_child(_photo_exit_btn)

func _build_fish_discover_overlay() -> void:
	_fish_discover_overlay = Control.new()
	_fish_discover_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fish_discover_overlay.visible = false
	add_child(_fish_discover_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.16, 0.34, 0.50)
	_fish_discover_overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fish_discover_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(448.0, 0.0)
	card.add_theme_stylebox_override("panel", _make_9p(_tex_panel_glass, 44.0, 44.0, 26.0, 26.0))
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 16)
	card.add_child(vb)

	_discover_title_lbl = Label.new()
	_discover_title_lbl.text = "NEW FISH FRIEND!"
	_discover_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_discover_title_lbl, 22, Color(0.04, 0.38, 0.58), Color(1.0, 1.0, 1.0, 0.85), 2)
	vb.add_child(_discover_title_lbl)

	var badge_row := HBoxContainer.new()
	badge_row.alignment = BoxContainer.ALIGNMENT_CENTER
	badge_row.add_theme_constant_override("separation", 14)
	vb.add_child(badge_row)

	_discover_badge = ColorRect.new()
	_discover_badge.custom_minimum_size = Vector2(36.0, 36.0)
	_discover_badge.color = Color(1.0, 0.48, 0.10)
	_discover_badge.visible = false
	badge_row.add_child(_discover_badge)

	_discover_name_lbl = Label.new()
	_discover_name_lbl.text = "CLOWNFISH"
	_discover_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_discover_name_lbl, 32, Color(0.02, 0.20, 0.42), Color(1.0, 1.0, 1.0, 0.90), 3)
	badge_row.add_child(_discover_name_lbl)

	_discover_sub_lbl = Label.new()
	_discover_sub_lbl.text = "Reef Striper · Joins your Follow-Me school!"
	_discover_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_discover_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_discover_sub_lbl, 19, Color(0.06, 0.28, 0.48), Color(1.0, 1.0, 1.0, 0.80), 2)
	vb.add_child(_discover_sub_lbl)

	var switch_btn := _make_gloss_button("UNLOCK & SWITCH", true, 70.0, 22, _tex_fish)
	switch_btn.pressed.connect(func() -> void:
		var fid: String = _discover_fish_id
		hide_fish_discover_popup()
		sanctuary_fish_switch.emit(fid)
	)
	vb.add_child(switch_btn)

	var keep_btn := _make_gloss_button("KEEP SWIMMING", false, 58.0, 20)
	keep_btn.pressed.connect(func() -> void:
		var fid: String = _discover_fish_id
		hide_fish_discover_popup()
		sanctuary_fish_dismiss.emit(fid)
	)
	vb.add_child(keep_btn)


func _build_victory_overlay() -> void:
	_victory_overlay = Control.new()
	_victory_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_victory_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_victory_overlay.visible = false
	add_child(_victory_overlay)

	# Keep top & center open so Carlos can admire the gorgeous Sanctuary Lake full of all 10 fish!
	var vb_wrap := VBoxContainer.new()
	vb_wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb_wrap.alignment = BoxContainer.ALIGNMENT_END
	vb_wrap.add_theme_constant_override("separation", 12)
	_victory_overlay.add_child(vb_wrap)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_bottom", 44)
	vb_wrap.add_child(margin)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_9p(_tex_panel_glass, 44.0, 44.0, 22.0, 18.0))
	margin.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	var title := Label.new()
	title.text = "SANCTUARY LAKE REACHED!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(0.04, 0.34, 0.56))
	vb.add_child(title)

	_victory_sub_lbl = Label.new()
	_victory_sub_lbl.text = "All 10 fish reunited in the Sanctuary Pond!"
	_victory_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_victory_sub_lbl.add_theme_font_size_override("font_size", 17)
	_victory_sub_lbl.add_theme_color_override("font_color", Color(0.05, 0.28, 0.44))
	vb.add_child(_victory_sub_lbl)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	vb.add_child(row)

	var again_btn := Button.new()
	again_btn.text = "PLAY AGAIN"
	again_btn.custom_minimum_size = Vector2(185.0, 54.0)
	again_btn.add_theme_font_size_override("font_size", 20)
	again_btn.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	again_btn.add_theme_stylebox_override("normal", _make_9p(_tex_btn_emerald, 38.0, 18.0, 22.0, 10.0))
	again_btn.add_theme_stylebox_override("hover", _make_9p(_tex_btn_emerald, 38.0, 18.0, 22.0, 10.0))
	again_btn.add_theme_stylebox_override("pressed", _make_9p(_tex_btn_emerald_p, 38.0, 18.0, 22.0, 10.0))
	again_btn.pressed.connect(func() -> void:
		play_bubble_pop_fx(again_btn)
		restart_pressed.emit()
	)
	row.add_child(again_btn)

	var menu_btn := Button.new()
	menu_btn.text = "MAIN MENU"
	menu_btn.custom_minimum_size = Vector2(185.0, 54.0)
	menu_btn.add_theme_font_size_override("font_size", 20)
	menu_btn.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	menu_btn.add_theme_stylebox_override("normal", _make_9p(_tex_btn_aqua, 38.0, 18.0, 22.0, 10.0))
	menu_btn.add_theme_stylebox_override("hover", _make_9p(_tex_btn_aqua, 38.0, 18.0, 22.0, 10.0))
	menu_btn.add_theme_stylebox_override("pressed", _make_9p(_tex_btn_aqua_p, 38.0, 18.0, 22.0, 10.0))
	menu_btn.pressed.connect(func() -> void:
		play_bubble_pop_fx(menu_btn)
		switch_fish_pressed.emit()
	)
	row.add_child(menu_btn)


func show_finale_victory(coins: int, dist_m: int) -> void:
	_is_playing = false
	_reset_touches()
	_update_joystick_visibility()
	_hud_root.visible = false
	if _gameover_overlay:
		_gameover_overlay.visible = false
	if _loading_overlay:
		_loading_overlay.visible = false
	if _victory_sub_lbl:
		_victory_sub_lbl.text = "%d m · %d Bubbles · All 10 Fish Reunited!" % [dist_m, coins]
	if _victory_overlay:
		_victory_overlay.visible = true


func _rarity_style(rar: String) -> Dictionary:
	match rar:
		"legendary":
			return {
				"tex": _tex_card_legendary,
				"badge_bg": Color(0.82, 0.56, 0.04, 0.96),
				"badge_txt": "LEGENDARY ★",
				"title_col": Color(0.28, 0.18, 0.02),
				"desc_col": Color(0.22, 0.14, 0.03),
				"icon_col": Color(0.92, 0.64, 0.06),
			}
		"epic":
			return {
				"tex": _tex_card_epic,
				"badge_bg": Color(0.50, 0.22, 0.86, 0.96),
				"badge_txt": "EPIC",
				"title_col": Color(0.08, 0.14, 0.42),
				"desc_col": Color(0.10, 0.16, 0.40),
				"icon_col": Color(0.46, 0.24, 0.90),
			}
		"rare":
			return {
				"tex": _tex_card_rare,
				"badge_bg": Color(0.06, 0.44, 0.94, 0.96),
				"badge_txt": "RARE",
				"title_col": Color(0.04, 0.18, 0.44),
				"desc_col": Color(0.06, 0.22, 0.46),
				"icon_col": Color(0.06, 0.50, 0.96),
			}
		_:
			return {
				"tex": _tex_card_common,
				"badge_bg": Color(0.04, 0.60, 0.80, 0.96),
				"badge_txt": "COMMON",
				"title_col": Color(0.04, 0.20, 0.40),
				"desc_col": Color(0.06, 0.24, 0.42),
				"icon_col": Color(0.06, 0.66, 0.88),
			}


func show_perks(stage_num: int, choices: Array[Dictionary], coins: int) -> void:
	_is_playing = false
	_reset_touches()
	_update_joystick_visibility()
	_toast_timer = 0.0
	_biome_banner_timer = 0.0
	if _toast_wrap:
		_toast_wrap.visible = false
	if _biome_banner:
		_biome_banner.visible = false
	_perk_sub_lbl.text = "Zone %02d Clear · %d Bubbles" % [stage_num, coins]
	for ch in _perk_cards_box.get_children():
		ch.queue_free()

	for pk in choices:
		var pid: String = str(pk["id"])
		var rar: String = str(pk.get("rarity", "common"))
		var rs: Dictionary = _rarity_style(rar)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0.0, 154.0)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var st := _make_9p(rs["tex"], 38.0, 34.0, 18.0, 14.0)
		btn.add_theme_stylebox_override("normal", st)
		btn.add_theme_stylebox_override("hover", st)
		btn.add_theme_stylebox_override("pressed", st)
		btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		btn.pressed.connect(func() -> void:
			play_bubble_pop_fx(btn)
			perk_selected.emit(pid)
		)
		_perk_cards_box.add_child(btn)

		var row := HBoxContainer.new()
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 22.0
		row.offset_right = -20.0
		row.offset_top = 16.0
		row.offset_bottom = -18.0
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 16)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(row)

		var orb := PerkOrbIcon.new(pid, rs["icon_col"])
		orb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(orb)

		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.add_theme_constant_override("separation", 5)
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(tv)

		var badge_wrap := HBoxContainer.new()
		badge_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(badge_wrap)

		var badge := PanelContainer.new()
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bst := StyleBoxFlat.new()
		bst.bg_color = rs["badge_bg"]
		bst.border_color = Color(1.0, 1.0, 1.0, 0.90)
		bst.set_border_width_all(2)
		bst.set_corner_radius_all(12)
		bst.content_margin_left = 12
		bst.content_margin_right = 12
		bst.content_margin_top = 2
		bst.content_margin_bottom = 2
		badge.add_theme_stylebox_override("panel", bst)
		badge_wrap.add_child(badge)

		var bl := Label.new()
		bl.text = rs["badge_txt"]
		_style_label(bl, 14, Color(1.0, 1.0, 1.0), Color(0.0, 0.0, 0.0, 0.0), 0)
		bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_child(bl)

		var nl := Label.new()
		nl.text = str(pk.get("title", pk.get("name", "")))
		_style_label(nl, 24, rs["title_col"], Color(1.0, 1.0, 1.0, 0.65), 2)
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(nl)

		var dl := Label.new()
		dl.text = str(pk["desc"])
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_label(dl, 17, rs["desc_col"], Color(0.0, 0.0, 0.0, 0.0), 0)
		dl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(dl)

	_perk_overlay.visible = true


func update_hearts(hp: int, max_hp: int) -> void:
	for ch in _hearts_box.get_children():
		ch.queue_free()
	for i in range(max_hp):
		var h := TextureRect.new()
		h.texture = _tex_heart
		h.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		h.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		h.custom_minimum_size = Vector2(38.0, 38.0)
		h.modulate = Color(1.0, 1.0, 1.0, 1.0) if i < hp else Color(0.35, 0.45, 0.55, 0.45)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hearts_box.add_child(h)


func update_hud(stage_num: int, dist_m: int, speed_kmh: int, coins: int, progress_01: float, _has_jump: bool, _has_dash: bool, _dash_cd_01: float, biome_name: String = "AERO MEADOW") -> void:
	_zone_lbl.text = "ZONE %02d · %s" % [stage_num, biome_name.to_upper()]
	_dist_lbl.text = "%d m" % dist_m
	_coin_lbl.text = "%d" % coins
	_speed_lbl.text = "%d KM/H" % speed_kmh
	_prog_fill.anchor_right = clampf(progress_01, 0.02, 1.0)


func show_toast(msg: String) -> void:
	_toast_lbl.text = msg
	_toast_wrap.visible = true
	_toast_wrap.modulate.a = 1.0
	_toast_timer = 1.35


func show_biome_banner(biome_name: String) -> void:
	_biome_banner.text = biome_name.to_upper()
	_biome_banner.visible = true
	_biome_banner.modulate.a = 1.0
	_biome_banner_timer = 2.0


func set_abilities(_has_jump: bool, _has_dash: bool) -> void:
	pass


func consume_one_shot_inputs() -> void:
	jump_pressed = false
	dash_pressed = false
	lip_boost_pressed = false


func set_hud_visible(vis: bool) -> void:
	if _hud_root:
		_hud_root.visible = vis


func update_stats(stage_num: int, progress_01: float, speed_kmh: int, coins: int, dash_cd_01: float, biome_name: String = "AERO MEADOW", dist_m: int = 0) -> void:
	update_hud(stage_num, dist_m, speed_kmh, coins, progress_01, true, true, dash_cd_01, biome_name)


func _reset_touches() -> void:
	if _joystick:
		_joystick.reset_stick()
	_touch_active_idx = -1
	_touch_swiped_dash = false
	steer_value = 0.0
	drop_held = false
	jump_held = false
	jump_pressed = false
	dash_pressed = false
	lip_boost_pressed = false


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_wrap.visible = false
		elif _toast_timer < 0.35:
			_toast_wrap.modulate.a = _toast_timer / 0.35

	if _biome_banner_timer > 0.0:
		_biome_banner_timer -= delta
		if _biome_banner_timer <= 0.0:
			_biome_banner.visible = false
		elif _biome_banner_timer < 0.45:
			_biome_banner.modulate.a = _biome_banner_timer / 0.45

	# Always sample tilt sensor so the live Tilt Sensor Bar in Pause responds in real time!
	var sensor: Vector3 = _read_tilt_sensor()
	_live_sensor_ok = sensor.length_squared() > 0.05
	var raw_tilt: float = compute_tilt_steer(sensor, _tilt_neutral_x, tilt_sensitivity, invert_tilt)
	_tilt_smooth_x = lerpf(_tilt_smooth_x, raw_tilt, minf(1.0, delta * 14.0))
	_live_sensor_x = _tilt_smooth_x

	if _pause_overlay.visible and _tilt_bar:
		_tilt_bar.sensor_ok = _live_sensor_ok
		_tilt_bar.steer_01 = _live_sensor_x
		_tilt_bar.queue_redraw()

	if _sanctuary_mode:
		var skb: float = 0.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			skb -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			skb += 1.0
		if absf(skb) > 0.01:
			steer_value = skb
		elif _joystick != null:
			steer_value = lerpf(steer_value, _joystick.steer, minf(1.0, delta * 16.0))
		var skb_swim: bool = Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_SPACE)
		drop_held = (_drop_btn != null and _drop_btn.is_held) or skb_swim
		return

	if not _is_playing:
		return

	var kb_drop_pre: bool = Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S)
	var kb: float = 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		kb -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		kb += 1.0

	if absf(kb) > 0.01:
		_keyboard_steer_active = true
		steer_value = kb
	elif tilt_enabled:
		if _live_sensor_ok:
			_keyboard_steer_active = false
			steer_value = _tilt_smooth_x
		elif _keyboard_steer_active:
			_keyboard_steer_active = false
			steer_value = 0.0
	elif _joystick != null:
		# Bubble-Fish joystick is the single control when tilt is OFF
		_keyboard_steer_active = false
		steer_value = lerpf(steer_value, _joystick.steer, minf(1.0, delta * 16.0))
		drop_held = (_drop_btn != null and _drop_btn.is_held) or kb_drop_pre
	else:
		# Touch Drag mode decays gently to 0 when finger isn't dragging
		if _touch_active_idx == -1:
			steer_value = lerpf(steer_value, 0.0, minf(1.0, delta * 10.0))

	var kb_drop: bool = Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S)
	if _touch_active_idx == -1 and tilt_enabled:
		drop_held = (_drop_btn != null and _drop_btn.is_held) or kb_drop


func _input(event: InputEvent) -> void:
	if _sanctuary_mode:
		if event is InputEventKey and event.pressed and not event.echo:
			var skc: int = (event as InputEventKey).keycode
			if skc == KEY_SHIFT or skc == KEY_E:
				dash_pressed = true
		return
	if not _is_playing:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kc: int = (event as InputEventKey).keycode
		if kc == KEY_SHIFT or kc == KEY_W or kc == KEY_UP:
			dash_pressed = true
		elif kc == KEY_ESCAPE:
			pause_pressed.emit()
		return

	if not tilt_enabled:
		# Joystick mode: old hold-to-drop / swipe-up / drag handlers are disabled entirely.
		return

	if event is InputEventScreenTouch:
		var te := event as InputEventScreenTouch
		var p: Vector2 = te.position
		if te.pressed:
			if _pause_btn and _pause_btn.get_global_rect().grow(16.0).has_point(p):
				return
			if _touch_active_idx == -1:
				_touch_active_idx = te.index
				_touch_start_pos = p
				_touch_last_pos = p
				_touch_start_ms = Time.get_ticks_msec()
				_touch_swiped_dash = false
				drop_held = true
		else:
			if te.index == _touch_active_idx:
				_touch_active_idx = -1
				_touch_swiped_dash = false
				drop_held = false
	elif event is InputEventScreenDrag:
		var de := event as InputEventScreenDrag
		if de.index == _touch_active_idx:
			if control_mode == "drag":
				var dx: float = de.position.x - _touch_start_pos.x
				steer_value = clampf(dx / 130.0, -1.0, 1.0)
			_touch_last_pos = de.position
			if not _touch_swiped_dash:
				var dy: float = de.position.y - _touch_start_pos.y
				var elapsed_ms: int = Time.get_ticks_msec() - _touch_start_ms
				if dy < -65.0 and elapsed_ms <= 300:
					_touch_swiped_dash = true
					drop_held = false
					lip_boost_pressed = true


## v0.11.2 Raised Right-Side SIDEWAYS-ONLY Frosted Aqua-Glass Capsule Slider
## - Strictly horizontal left/right strafing only (zero vertical input, zero jump/dive/up-flick!)
## - Authentic 2000s Wii / Frutiger Aero translucent gel-glass capsule with condensation droplets
class BubbleFishJoystick extends Control:
	signal dash_flicked # kept for compatibility, never emitted (strictly sideways-only!)

	const TRACK_HALF_X: float = 64.0
	const KNOB_R: float = 38.0
	const FISH_SCALE: float = 1.18
	const STEER_DEADZONE: float = 0.04

	var steer: float = 0.0
	var dive_held: bool = false
	var knob: Vector2 = Vector2.ZERO
	var target: Vector2 = Vector2.ZERO
	var fish_col: Color = Color(1.0, 0.48, 0.10)
	var fish_dark: bool = false
	var active_idx: int = -1
	var mouse_down: bool = false
	var _facing: float = 1.0
	var _t: float = 0.0

	func _ready() -> void:
		custom_minimum_size = Vector2(214.0, 112.0)
		size = Vector2(214.0, 112.0)
		mouse_filter = Control.MOUSE_FILTER_STOP
		set_process(true)

	func set_fish(col: Color, dark: bool) -> void:
		fish_col = col
		fish_dark = dark
		queue_redraw()

	func reset_stick() -> void:
		active_idx = -1
		mouse_down = false
		target = Vector2.ZERO
		steer = 0.0
		dive_held = false

	func _center() -> Vector2:
		return size * 0.5

	func _apply_point(p: Vector2) -> void:
		# STRICTLY HORIZONTAL AXIS LOCK (sideways strafing ONLY!)
		var dx: float = clampf(p.x - _center().x, -TRACK_HALF_X, TRACK_HALF_X)
		target = Vector2(dx, 0.0)
		var nx: float = clampf(dx / (TRACK_HALF_X * 0.90), -1.0, 1.0)
		if absf(nx) < STEER_DEADZONE:
			steer = 0.0
		else:
			steer = signf(nx) * (absf(nx) - STEER_DEADZONE) / (1.0 - STEER_DEADZONE)
		dive_held = false

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			var te := event as InputEventScreenTouch
			if te.pressed and active_idx == -1:
				active_idx = te.index
				_apply_point(te.position)
			elif not te.pressed and te.index == active_idx:
				reset_stick()
			accept_event()
		elif event is InputEventScreenDrag:
			var de := event as InputEventScreenDrag
			if de.index == active_idx:
				_apply_point(de.position)
			accept_event()
		elif event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					mouse_down = true
					_apply_point(mb.position)
				else:
					reset_stick()
				accept_event()
		elif event is InputEventMouseMotion and mouse_down:
			_apply_point((event as InputEventMouseMotion).position)
			accept_event()

	func _process(delta: float) -> void:
		_t += delta
		var rate: float = 24.0 if (active_idx != -1 or mouse_down) else 14.0
		knob = knob.lerp(target, clampf(delta * rate, 0.0, 1.0))
		if absf(knob.x) > 4.0:
			_facing = 1.0 if knob.x > 0.0 else -1.0
		queue_redraw()

	func _draw_capsule(c: Vector2, half_w: float, r: float, col: Color) -> void:
		draw_circle(c - Vector2(half_w, 0.0), r, col)
		draw_circle(c + Vector2(half_w, 0.0), r, col)
		draw_rect(Rect2(c.x - half_w, c.y - r, half_w * 2.0, r * 2.0), col, true)

	func _draw_capsule_outline(c: Vector2, half_w: float, r: float, col: Color, width: float) -> void:
		draw_arc(c - Vector2(half_w, 0.0), r, PI * 0.5, PI * 1.5, 22, col, width, true)
		draw_arc(c + Vector2(half_w, 0.0), r, -PI * 0.5, PI * 0.5, 22, col, width, true)
		draw_line(Vector2(c.x - half_w, c.y - r), Vector2(c.x + half_w, c.y - r), col, width, true)
		draw_line(Vector2(c.x - half_w, c.y + r), Vector2(c.x + half_w, c.y + r), col, width, true)

	func _draw_water_bead(p: Vector2, r: float) -> void:
		draw_circle(p + Vector2(0.0, r * 0.28), r * 0.95, Color(0.02, 0.24, 0.42, 0.34))
		draw_circle(p, r, Color(0.76, 0.97, 1.0, 0.55))
		draw_circle(p + Vector2(-r * 0.32, -r * 0.32), r * 0.34, Color(1.0, 1.0, 1.0, 0.92))

	func _draw() -> void:
		var c: Vector2 = _center()
		var hw: float = 56.0
		var tr: float = 42.0
		var held: bool = (active_idx != -1 or mouse_down)

		# 1. Soft drop shadow + frosted aqua-glass capsule body
		_draw_capsule(c + Vector2(0.0, 4.0), hw, tr + 2.0, Color(0.01, 0.14, 0.28, 0.28))
		_draw_capsule(c, hw, tr, Color(0.04, 0.34, 0.58, 0.42 if not held else 0.56))
		_draw_capsule(c + Vector2(0.0, 4.0), hw - 4.0, tr - 7.0, Color(0.18, 0.78, 0.96, 0.28))
		# Glossy top glass sheen bar inside capsule
		_draw_capsule(c + Vector2(0.0, -tr * 0.44), hw - 6.0, tr * 0.30, Color(1.0, 1.0, 1.0, 0.26))
		# Luminous frosted outer rim + subtle inner bevel
		_draw_capsule_outline(c, hw, tr, Color(0.92, 0.99, 1.0, 0.88), 2.6)
		_draw_capsule_outline(c, hw - 1.0, tr - 3.0, Color(0.38, 0.92, 1.0, 0.42), 1.4)

		# 2. Crisp left/right directional chevrons (unmistakably sideways-only!)
		for s in [-1.0, 1.0]:
			var cx_ch: float = c.x + s * (hw + 14.0)
			var active_side: bool = (s < 0.0 and steer < -0.1) or (s > 0.0 and steer > 0.1)
			var ch_col: Color = Color(0.88, 1.0, 1.0, 0.96) if active_side else Color(0.82, 0.96, 1.0, 0.56)
			var pts := PackedVector2Array([
				Vector2(cx_ch - s * 7.0, c.y - 10.0),
				Vector2(cx_ch + s * 4.0, c.y),
				Vector2(cx_ch - s * 7.0, c.y + 10.0),
			])
			draw_polyline(pts, ch_col, 3.0, true)

		# 3. Tiny glistening condensation beads on the frosted glass track
		_draw_water_bead(c + Vector2(-hw - 10.0, -24.0), 3.6)
		_draw_water_bead(c + Vector2(hw + 18.0, -18.0), 2.8)
		_draw_water_bead(c + Vector2(hw - 12.0, 26.0), 3.0)

		# 4. Glowing iridescent soap-bubble thumb knob gliding strictly horizontally!
		var kp: Vector2 = c + Vector2(knob.x, 0.0)
		var kr: float = KNOB_R * (1.06 if held else 1.0)
		draw_circle(kp + Vector2(0.0, 3.0), kr + 2.0, Color(0.01, 0.18, 0.34, 0.30))
		draw_circle(kp, kr, Color(0.08, 0.58, 0.86, 0.62))
		draw_circle(kp + Vector2(0.0, kr * 0.22), kr * 0.72, Color(0.32, 0.95, 1.0, 0.34))
		# Top glossy specular crescent
		draw_circle(kp + Vector2(-kr * 0.22, -kr * 0.36), kr * 0.34, Color(1.0, 1.0, 1.0, 0.44))
		draw_circle(kp + Vector2(-kr * 0.34, -kr * 0.44), kr * 0.14, Color(1.0, 1.0, 1.0, 0.88))
		draw_arc(kp, kr, 0.0, TAU, 36, Color(0.95, 1.0, 1.0, 0.94), 2.6, true)

		# Cute animated goldfish swimming inside the horizontal bubble knob!
		var fdir: float = _facing
		var wag: float = sin(_t * 8.0) * 2.4
		var fc: Vector2 = kp + Vector2(0.0, 2.0)
		var tail := PackedVector2Array([
			fc + Vector2(-fdir * 12.0 * FISH_SCALE, 0.0),
			fc + Vector2(-fdir * 22.0 * FISH_SCALE, -8.0 * FISH_SCALE + wag),
			fc + Vector2(-fdir * 22.0 * FISH_SCALE, 8.0 * FISH_SCALE + wag),
		])
		draw_colored_polygon(tail, fish_col.lightened(0.14))
		# Sleek oval goldfish body
		draw_set_transform(fc, 0.0, Vector2(1.28 * FISH_SCALE, 0.82 * FISH_SCALE))
		draw_circle(Vector2.ZERO, 12.0, fish_col)
		draw_circle(Vector2(0.0, -3.5), 7.5, fish_col.lightened(0.26))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# Crisp cartoon eye
		var eye_p: Vector2 = fc + Vector2(fdir * 8.5 * FISH_SCALE, -2.5 * FISH_SCALE)
		draw_circle(eye_p, 3.6, Color(1.0, 1.0, 1.0, 0.98))
		draw_circle(eye_p + Vector2(fdir * 1.1, 0.0), 1.9, Color(0.06, 0.10, 0.18, 1.0))


## Bespoke 2000s Nintendo Wii / Frutiger Aero Aqua-Glass DROP Orb Button (Bottom-Left)
class DropOrbButton extends Control:
	var is_held: bool = false
	var sanctuary_mode: bool = false
	var _active_idx: int = -1
	var _mouse_down: bool = false
	var _ripple_t: float = 1.0
	var _t: float = 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func reset_hold() -> void:
		is_held = false
		_active_idx = -1
		_mouse_down = false
		queue_redraw()

	func _process(delta: float) -> void:
		_t += delta
		if is_held:
			_ripple_t = fmod(_ripple_t + delta * 1.8, 1.0)
			queue_redraw()
		elif _ripple_t < 1.0:
			_ripple_t = minf(1.0, _ripple_t + delta * 2.4)
			queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			var te := event as InputEventScreenTouch
			if te.pressed and _active_idx == -1:
				_active_idx = te.index
				is_held = true
				_ripple_t = 0.0
			elif not te.pressed and te.index == _active_idx:
				_active_idx = -1
				is_held = false
			queue_redraw()
			accept_event()
		elif event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				_mouse_down = mb.pressed
				is_held = mb.pressed
				if mb.pressed:
					_ripple_t = 0.0
				queue_redraw()
				accept_event()

	func _draw_bead(p: Vector2, r: float) -> void:
		draw_circle(p + Vector2(0.0, r * 0.30), r * 0.96, Color(0.01, 0.18, 0.36, 0.38))
		draw_circle(p, r, Color(0.78, 0.97, 1.0, 0.62))
		draw_circle(p + Vector2(-r * 0.32, -r * 0.34), r * 0.36, Color(1.0, 1.0, 1.0, 0.96))

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var base_r: float = minf(size.x, size.y) * 0.43
		var rr: float = base_r * (0.93 if is_held else 1.0)

		# Expanding water ripple ring when held
		if is_held or _ripple_t < 1.0:
			var rip_r: float = rr + _ripple_t * 22.0
			draw_arc(c, rip_r, 0.0, TAU, 36, Color(0.45, 0.98, 1.0, (1.0 - _ripple_t) * 0.72), 2.8, true)

		# 1. Soft outer drop shadow + luminous frosted rim
		draw_circle(c + Vector2(0.0, 5.0), rr + 3.0, Color(0.01, 0.12, 0.28, 0.36))
		if is_held:
			draw_circle(c, rr + 7.0, Color(0.22, 0.94, 1.0, 0.34))

		# 2. Multi-stop cerulean/cobalt -> turquoise translucent gel-glass orb
		draw_circle(c, rr, Color(0.03, 0.34, 0.68, 0.78 if not is_held else 0.92))
		draw_circle(c + Vector2(0.0, rr * 0.18), rr * 0.78, Color(0.08, 0.66, 0.92, 0.58))
		# Bottom caustic bounce light crescent
		draw_arc(c + Vector2(0.0, rr * 0.04), rr * 0.80, 0.32, PI - 0.32, 24, Color(0.46, 0.98, 1.0, 0.55), 5.0, true)

		# 3. Classic 2000s Nintendo Wii / Frutiger Aero curved top specular glass crescent
		draw_set_transform(c + Vector2(0.0, -rr * 0.34), 0.0, Vector2(1.0, 0.58))
		draw_circle(Vector2.ZERO, rr * 0.70, Color(1.0, 1.0, 1.0, 0.36))
		draw_circle(Vector2(-rr * 0.14, -rr * 0.12), rr * 0.36, Color(1.0, 1.0, 1.0, 0.44))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Crisp outer frosted glass ring + inner aqua bevel
		draw_arc(c, rr, 0.0, TAU, 44, Color(0.94, 1.0, 1.0, 0.94), 3.0, true)
		draw_arc(c, rr - 3.2, 0.0, TAU, 40, Color(0.42, 0.94, 1.0, 0.48), 1.6, true)

		# 4. Bespoke crisp vector icon: SWIM fish/wave in Sanctuary, or downward droplet in gameplay!
		if sanctuary_mode:
			var sw_ic: Color = Color(1.0, 1.0, 1.0, 0.98)
			var sw_gl: Color = Color(0.32, 0.98, 0.90, 0.50)
			# Sleek swimming fish silhouette + wave arc + SWIM label
			var body_pts := PackedVector2Array([
				c + Vector2(rr * 0.40, -rr * 0.14),
				c + Vector2(rr * 0.08, -rr * 0.34),
				c + Vector2(-rr * 0.24, -rr * 0.18),
				c + Vector2(-rr * 0.44, -rr * 0.32),
				c + Vector2(-rr * 0.34, -rr * 0.14),
				c + Vector2(-rr * 0.44, rr * 0.04),
				c + Vector2(-rr * 0.24, -rr * 0.10),
				c + Vector2(rr * 0.08, rr * 0.08),
			])
			draw_colored_polygon(body_pts, sw_ic)
			draw_circle(c + Vector2(rr * 0.18, -rr * 0.18), rr * 0.055, Color(0.04, 0.36, 0.64))
			var wave := PackedVector2Array([
				c + Vector2(-rr * 0.42, rr * 0.20),
				c + Vector2(-rr * 0.16, rr * 0.10),
				c + Vector2(rr * 0.12, rr * 0.22),
				c + Vector2(rr * 0.40, rr * 0.12),
			])
			draw_polyline(wave, sw_gl, 5.5, true)
			draw_polyline(wave, sw_ic, 2.6, true)
			var sf: Font = ThemeDB.fallback_font
			if sf:
				draw_string(sf, c + Vector2(-24.0, rr * 0.54), "SWIM", HORIZONTAL_ALIGNMENT_CENTER, 48.0, 14, sw_ic)
			_draw_bead(c + Vector2(-rr * 0.56, -rr * 0.22), 4.0)
			_draw_bead(c + Vector2(rr * 0.54, -rr * 0.34), 3.2)
			return
		# 4. Bespoke crisp vector icon: stylized downward water droplet + double dive chevron!
		var ic: Color = Color(1.0, 1.0, 1.0, 0.98)
		var glow_ic: Color = Color(0.38, 0.96, 1.0, 0.46)
		var drop_poly := PackedVector2Array([
			c + Vector2(0.0, -rr * 0.48),
			c + Vector2(rr * 0.22, -rr * 0.12),
			c + Vector2(rr * 0.18, rr * 0.04),
			c + Vector2(0.0, rr * 0.12),
			c + Vector2(-rr * 0.18, rr * 0.04),
			c + Vector2(-rr * 0.22, -rr * 0.12),
		])
		draw_colored_polygon(drop_poly, ic)
		draw_circle(c + Vector2(-rr * 0.07, -rr * 0.14), rr * 0.055, Color(0.10, 0.60, 0.92, 0.55))
		for dy_off in [rr * 0.22, rr * 0.42]:
			var ch := PackedVector2Array([
				c + Vector2(-rr * 0.30, dy_off - rr * 0.12),
				c + Vector2(0.0, dy_off + rr * 0.10),
				c + Vector2(rr * 0.30, dy_off - rr * 0.12),
			])
			draw_polyline(ch, glow_ic, 6.5, true)
			draw_polyline(ch, ic, 3.2, true)

		# 5. Cold-drink-commercial sparkling condensation droplets glistening on the glass orb!
		_draw_bead(c + Vector2(-rr * 0.56, -rr * 0.22), 4.0)
		_draw_bead(c + Vector2(rr * 0.54, -rr * 0.34), 3.2)
		_draw_bead(c + Vector2(rr * 0.48, rr * 0.42), 3.5)


## Bespoke 2000s Frutiger Aero Aqua-Gold Rare-Item Hydro-DASH Orb Button (Stacked Above DROP)
class DashItemBubbleButton extends Control:
	signal item_triggered
	var sanctuary_mode: bool = false
	var _count: int = 0
	var _pulse_t: float = 0.0
	var _pressed_anim: float = 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func set_count(cnt: int) -> void:
		_count = maxi(0, cnt)
		queue_redraw()

	func _process(delta: float) -> void:
		_pulse_t += delta * 3.4
		if _pressed_anim > 0.0:
			_pressed_anim = maxf(0.0, _pressed_anim - delta * 5.0)
		if _count > 0 or _pressed_anim > 0.0:
			queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		var pressed_now: bool = false
		if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
			pressed_now = true
		elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			pressed_now = true
		if pressed_now and (_count > 0 or sanctuary_mode):
			_pressed_anim = 1.0
			item_triggered.emit()
			accept_event()

	func _draw_bead(p: Vector2, r: float, alpha_m: float) -> void:
		draw_circle(p + Vector2(0.0, r * 0.28), r * 0.94, Color(0.01, 0.22, 0.34, 0.32 * alpha_m))
		draw_circle(p, r, Color(0.84, 0.99, 1.0, 0.60 * alpha_m))
		draw_circle(p + Vector2(-r * 0.32, -r * 0.32), r * 0.36, Color(1.0, 1.0, 1.0, 0.95 * alpha_m))

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.42
		var charged: bool = (_count > 0) or sanctuary_mode
		var pulse: float = (sin(_pulse_t) * 0.5 + 0.5) if charged else 0.0
		var rr: float = r * (1.0 - _pressed_anim * 0.10 + pulse * (0.045 if charged else 0.0))

		# Outer soft shadow + radiant electric aqua-gold aura when charged
		draw_circle(c + Vector2(0.0, 4.0), rr + 2.5, Color(0.01, 0.14, 0.26, 0.30 if charged else 0.16))
		if charged:
			draw_circle(c, rr + 9.0 + pulse * 5.0, Color(0.18, 0.96, 1.0, 0.24 + pulse * 0.18))
			draw_circle(c, rr + 4.0, Color(1.0, 0.90, 0.38, 0.34 + pulse * 0.18))

		# Multi-stop glossy aqua-emerald/gold gel-glass orb
		var base_col: Color = Color(0.04, 0.52, 0.72, 0.84) if charged else Color(0.05, 0.26, 0.44, 0.28)
		draw_circle(c, rr, base_col)
		if charged:
			draw_circle(c + Vector2(0.0, rr * 0.18), rr * 0.78, Color(0.18, 0.92, 0.88, 0.58))
			draw_arc(c + Vector2(0.0, rr * 0.05), rr * 0.78, 0.35, PI - 0.35, 22, Color(1.0, 0.94, 0.54, 0.62), 4.5, true)

		# Classic curved Wii / Frutiger Aero top specular highlight
		draw_set_transform(c + Vector2(0.0, -rr * 0.34), 0.0, Vector2(1.0, 0.58))
		draw_circle(Vector2.ZERO, rr * 0.68, Color(1.0, 1.0, 1.0, 0.40 if charged else 0.18))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		draw_arc(c, rr, 0.0, TAU, 40, Color(0.96, 1.0, 1.0, 0.95 if charged else 0.38), 2.8 if charged else 1.8, true)

		if sanctuary_mode:
			# Crisp upward dolphin BREACH leap arc + BREACH label!
			var br_ic := Color(1.0, 0.98, 0.78, 0.98)
			var br_gl := Color(0.28, 0.98, 1.0, 0.52)
			var arc_pts := PackedVector2Array([
				c + Vector2(-rr * 0.38, rr * 0.14),
				c + Vector2(-rr * 0.16, -rr * 0.24),
				c + Vector2(rr * 0.16, -rr * 0.24),
				c + Vector2(rr * 0.36, rr * 0.08),
			])
			draw_polyline(arc_pts, br_gl, 7.0, true)
			draw_polyline(arc_pts, br_ic, 3.4, true)
			var arrow := PackedVector2Array([
				c + Vector2(rr * 0.14, -rr * 0.04),
				c + Vector2(rr * 0.38, rr * 0.10),
				c + Vector2(rr * 0.36, -rr * 0.18),
			])
			draw_polyline(arrow, br_ic, 3.2, true)
			var bf: Font = ThemeDB.fallback_font
			if bf:
				draw_string(bf, c + Vector2(-32.0, rr * 0.54), "BREACH", HORIZONTAL_ALIGNMENT_CENTER, 64.0, 13, br_ic)
			_draw_bead(c + Vector2(-rr * 0.52, -rr * 0.28), 3.4, 1.0)
			return
		# Bespoke crisp vector icon: sleek double hydro-speed chevron + sparkling bubble trail!
		var ic: Color = Color(1.0, 0.97, 0.72, 0.98) if charged else Color(0.84, 0.96, 1.0, 0.32)
		var glow_ic: Color = Color(0.28, 0.98, 1.0, 0.48) if charged else Color(0.0, 0.0, 0.0, 0.0)
		for dx_off in [-rr * 0.12, rr * 0.14]:
			var ch := PackedVector2Array([
				c + Vector2(dx_off - rr * 0.18, -rr * 0.30),
				c + Vector2(dx_off + rr * 0.16, 0.0),
				c + Vector2(dx_off - rr * 0.18, rr * 0.30),
			])
			if charged:
				draw_polyline(ch, glow_ic, 6.5, true)
			draw_polyline(ch, ic, 3.4, true)
		# Trailing hydro-sparkle bubbles
		draw_circle(c + Vector2(-rr * 0.44, -rr * 0.14), rr * 0.075, ic)
		draw_circle(c + Vector2(-rr * 0.48, rr * 0.12), rr * 0.055, ic)

		# Sparkling water condensation beads
		var bm: float = 1.0 if charged else 0.45
		_draw_bead(c + Vector2(-rr * 0.52, -rr * 0.28), 3.4, bm)
		_draw_bead(c + Vector2(rr * 0.50, rr * 0.34), 3.0, bm)

		# Count badge if > 1
		if _count > 1:
			var bc: Vector2 = c + Vector2(rr * 0.68, -rr * 0.64)
			draw_circle(bc, 13.0, Color(1.0, 0.80, 0.14, 0.98))
			draw_arc(bc, 13.0, 0.0, TAU, 20, Color(1.0, 1.0, 1.0, 0.96), 2.0, true)
			var f: Font = ThemeDB.fallback_font
			if f:
				draw_string(f, bc + Vector2(-5.0, 5.5), str(_count), HORIZONTAL_ALIGNMENT_CENTER, -1, 15, Color(0.05, 0.16, 0.28))
