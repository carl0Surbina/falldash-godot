class_name GameHUD
extends CanvasLayer

signal play_pressed
signal pause_pressed
signal resume_pressed
signal restart_pressed
signal switch_fish_pressed
signal perk_selected(perk_id: String)
signal fish_selected(fish_id: String)
signal music_toggled(enabled: bool)
signal tilt_sensitivity_changed(val: float)
signal tutorial_dismissed

var steer_value: float = 0.0
var drop_held: bool = false
var jump_held: bool = false
var jump_pressed: bool = false
var dash_pressed: bool = false

# Tilt steering state (Android accelerometer + low-pass filter + auto-neutral calibration)
var tilt_sensitivity: float = 1.15
var _tilt_neutral_x: float = 0.0
var _tilt_smooth_x: float = 0.0
var _keyboard_steer_active: bool = false

# Buttonless touch gesture state (tap & hold = DROP, quick swipe-up = DASH)
var _touch_active_idx: int = -1
var _touch_start_pos: Vector2 = Vector2.ZERO
var _touch_start_ms: int = 0
var _touch_swiped_dash: bool = false

var _has_jump: bool = false
var _has_dash: bool = true
var _is_playing: bool = false

var _hud_root: Control
var _title_overlay: Control
var _perk_overlay: Control
var _pause_overlay: Control
var _gameover_overlay: Control
var _gameover_card: PanelContainer
var _tutorial_panel: TutorialPanel

var _pause_btn: Button
var _stage_lbl: Label
var _hearts_box: HBoxContainer
var _dist_lbl: Label
var _speed_lbl: Label
var _coins_lbl: Label
var _progress_bar: ProgressBar
var _toast_pill: Control
var _toast_lbl: Label
var _toast_timer: float = 0.0
var _biome_banner: Label
var _biome_banner_timer: float = 0.0
var _music_btn: Button
var _music_on: bool = true
var _tilt_slider: HSlider
var _tilt_val_lbl: Label

var _perk_cards_box: VBoxContainer
var _perk_sub_lbl: Label
var _gameover_sub_lbl: Label
var _fish_buttons: Dictionary = {}
var _selected_fish_id: String = "gary"

var _font_bold: Font
var _font_mono: Font

# Glossy Frutiger Aero top-half specular dome highlight + corner water droplets overlay!
class AeroGlossOverlay extends Control:
	var corner_r: float = 26.0
	var show_droplets: bool = true

	func _init(radius: float = 26.0, droplets: bool = true) -> void:
		corner_r = radius
		show_droplets = droplets
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 12.0 or h < 12.0:
			return
		# Luminous glossy top-half white glass specular dome highlight
		var inset: float = 4.0
		var gloss_h: float = h * 0.44
		draw_rect(Rect2(Vector2(inset + corner_r * 0.45, inset), Vector2(maxf(0.0, w - (inset + corner_r * 0.45) * 2.0), gloss_h)), Color(1.0, 1.0, 1.0, 0.22), true)
		# Crisp luminous top inner rim line
		draw_line(Vector2(corner_r * 0.65, 3.0), Vector2(w - corner_r * 0.65, 3.0), Color(1.0, 1.0, 1.0, 0.72), 2.2, true)
		# Subtle bottom aqua bounce reflection
		draw_line(Vector2(corner_r * 0.7, h - 3.5), Vector2(w - corner_r * 0.7, h - 3.5), Color(0.65, 0.98, 1.0, 0.48), 2.0, true)

		# Tiny glossy Frutiger Aero water droplets perched on panel corners!
		if show_droplets:
			var drops: Array = [
				[Vector2(w - 18.0, 14.0), 6.5],
				[Vector2(w - 30.0, 22.0), 3.8],
				[Vector2(18.0, h - 14.0), 5.2],
			]
			for dp in drops:
				var pos: Vector2 = dp[0]
				var r: float = float(dp[1])
				draw_circle(pos, r, Color(0.74, 0.97, 1.0, 0.42))
				draw_arc(pos, r, 0.0, TAU, 16, Color(1.0, 1.0, 1.0, 0.78), 1.4, true)
				draw_circle(pos + Vector2(-r * 0.32, -r * 0.32), r * 0.28, Color(1.0, 1.0, 1.0, 0.90))

# Radiant Frutiger Aero floating callout pill ("HYDRO SKIM!", "SLOPE BOOST!", etc.) with bubble accents!
class AeroToastPill extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 10.0 or h < 10.0:
			return
		var r: float = h * 0.48
		# Outer luminous cyan halo
		draw_rect(Rect2(Vector2(r * 0.5, 0.0), Vector2(w - r, h)), Color(0.18, 0.78, 1.0, 0.52), true)
		draw_circle(Vector2(r * 0.65, h * 0.5), r * 0.95, Color(0.18, 0.78, 1.0, 0.52))
		draw_circle(Vector2(w - r * 0.65, h * 0.5), r * 0.95, Color(0.18, 0.78, 1.0, 0.52))
		# Glossy top specular sheen
		draw_rect(Rect2(Vector2(r * 0.7, 4.0), Vector2(maxf(0.0, w - r * 1.4), h * 0.40)), Color(1.0, 1.0, 1.0, 0.34), true)
		# Crisp white glass rim
		draw_line(Vector2(r * 0.65, 2.5), Vector2(w - r * 0.65, 2.5), Color(0.95, 1.0, 1.0, 0.95), 2.5, true)
		draw_line(Vector2(r * 0.65, h - 2.5), Vector2(w - r * 0.65, h - 2.5), Color(0.70, 0.98, 1.0, 0.88), 2.5, true)
		# Floating tiny soap bubbles around the callout pill!
		var bubs: Array = [
			[Vector2(-8.0, 8.0), 9.0],
			[Vector2(14.0, -6.0), 5.0],
			[Vector2(w + 8.0, 10.0), 10.0],
			[Vector2(w - 10.0, h + 6.0), 6.5],
		]
		for b in bubs:
			var p: Vector2 = b[0]
			var br: float = float(b[1])
			draw_circle(p, br, Color(0.78, 0.98, 1.0, 0.34))
			draw_arc(p, br, 0.0, TAU, 18, Color(1.0, 1.0, 1.0, 0.88), 1.6, true)
			draw_circle(p + Vector2(-br * 0.32, -br * 0.32), br * 0.28, Color(1.0, 1.0, 1.0, 0.92))

# Crisp custom vector icons for Ruby Crystal Heart, Coin Orb, Speedometer, all 18 Perks & 10 Fish Swatches!
class VectorIcon extends Control:
	var icon_kind: String = "ruby_heart"
	var icon_color: Color = Color(1.0, 1.0, 1.0, 0.98)

	func _init(kind: String, col: Color = Color(1.0, 1.0, 1.0, 0.98)) -> void:
		icon_kind = kind
		icon_color = col
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.38
		var dark := Color(0.02, 0.14, 0.28, 0.85)

		match icon_kind:
			"ruby_heart":
				var fill_c: Color = icon_color
				draw_circle(c + Vector2(-r * 0.42, -r * 0.18), r * 0.50, fill_c)
				draw_circle(c + Vector2(r * 0.42, -r * 0.18), r * 0.50, fill_c)
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(-r * 0.88, -r * 0.02),
					c + Vector2(r * 0.88, -r * 0.02),
					c + Vector2(0.0, r * 0.96),
				]), fill_c)
				# Faceted ruby crystal specular highlight!
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(-r * 0.56, -r * 0.42),
					c + Vector2(-r * 0.12, -r * 0.44),
					c + Vector2(-r * 0.28, -r * 0.08),
				]), Color(1.0, 0.92, 0.94, 0.82))
			"ruby_heart_empty":
				var ec := Color(0.32, 0.56, 0.72, 0.42)
				draw_circle(c + Vector2(-r * 0.42, -r * 0.18), r * 0.48, ec)
				draw_circle(c + Vector2(r * 0.42, -r * 0.18), r * 0.48, ec)
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(-r * 0.85, -r * 0.02),
					c + Vector2(r * 0.85, -r * 0.02),
					c + Vector2(0.0, r * 0.92),
				]), ec)
			"coin_orb":
				draw_circle(c, r * 0.90, Color(1.0, 0.78, 0.14, 0.98))
				draw_arc(c, r * 0.90, 0.0, TAU, 20, Color(1.0, 0.96, 0.65, 0.96), 2.0, true)
				draw_circle(c + Vector2(-r * 0.28, -r * 0.28), r * 0.26, Color(1.0, 1.0, 0.92, 0.82))
			"speedometer":
				draw_arc(c + Vector2(0, r * 0.18), r * 0.82, PI, TAU, 20, Color(0.86, 0.99, 1.0, 0.96), 2.4, true)
				draw_line(c + Vector2(0, r * 0.18), c + Vector2(r * 0.54, -r * 0.36), Color(0.45, 0.98, 1.0, 1.0), 2.8, true)
				draw_circle(c + Vector2(0, r * 0.18), r * 0.16, Color(1, 1, 1, 0.98))
			"max_heart", "poseidon_core":
				draw_circle(c + Vector2(-r * 0.40, -r * 0.16), r * 0.46, icon_color)
				draw_circle(c + Vector2(r * 0.40, -r * 0.16), r * 0.46, icon_color)
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(-r * 0.82, 0.0),
					c + Vector2(r * 0.82, 0.0),
					c + Vector2(0.0, r * 0.90),
				]), icon_color)
				draw_line(c + Vector2(-r * 0.26, 0.0), c + Vector2(r * 0.26, 0.0), Color(1, 1, 1, 0.96), 2.8, true)
				draw_line(c + Vector2(0.0, -r * 0.26), c + Vector2(0.0, r * 0.26), Color(1, 1, 1, 0.96), 2.8, true)
			"turbo_dash", "extra_dash", "drop_charge":
				var bolt := PackedVector2Array([
					c + Vector2(r * 0.14, -r * 0.92),
					c + Vector2(-r * 0.55, r * 0.08),
					c + Vector2(0.0, r * 0.08),
					c + Vector2(-r * 0.16, r * 0.92),
					c + Vector2(r * 0.58, -r * 0.10),
					c + Vector2(r * 0.04, -r * 0.10),
				])
				draw_colored_polygon(bolt, icon_color)
			"landing_boost", "tidal_surge", "double_drop_nova":
				draw_polyline(PackedVector2Array([c + Vector2(-r * 0.78, -r * 0.25), c + Vector2(0.0, r * 0.30), c + Vector2(r * 0.78, -r * 0.25)]), icon_color, 4.2, true)
				draw_polyline(PackedVector2Array([c + Vector2(-r * 0.60, -r * 0.78), c + Vector2(0.0, -r * 0.26), c + Vector2(r * 0.60, -r * 0.78)]), Color(1, 1, 1, 0.92), 3.4, true)
			"top_speed", "accel", "skim_turbo":
				draw_arc(c + Vector2(0, r * 0.22), r * 0.78, PI, TAU, 22, icon_color, 3.6, true)
				draw_line(c + Vector2(0, r * 0.22), c + Vector2(r * 0.54, -r * 0.38), Color(1, 1, 1, 0.96), 3.2, true)
				draw_circle(c + Vector2(0, r * 0.22), r * 0.16, Color(1, 1, 1, 0.96))
			"ramp_master":
				var ramp := PackedVector2Array([
					c + Vector2(-r * 0.85, r * 0.65),
					c + Vector2(r * 0.78, r * 0.65),
					c + Vector2(r * 0.78, -r * 0.55),
				])
				draw_colored_polygon(ramp, icon_color)
				draw_line(c + Vector2(-r * 0.55, r * 0.22), c + Vector2(r * 0.45, -r * 0.68), Color(1, 1, 1, 0.95), 3.0, true)
			"prism_shield":
				var sh := PackedVector2Array([
					c + Vector2(0.0, -r * 0.88),
					c + Vector2(r * 0.74, -r * 0.48),
					c + Vector2(r * 0.60, r * 0.38),
					c + Vector2(0.0, r * 0.90),
					c + Vector2(-r * 0.60, r * 0.38),
					c + Vector2(-r * 0.74, -r * 0.48),
				])
				draw_colored_polygon(sh, icon_color)
				draw_polyline(sh, Color(1, 1, 1, 0.92), 2.4, true)
			"magnet", "skyline_magnet", "bubble_trail":
				draw_arc(c + Vector2(0, -r * 0.10), r * 0.58, 0.0, PI, 20, icon_color, 5.2, true)
				draw_line(c + Vector2(-r * 0.58, -r * 0.68), c + Vector2(-r * 0.58, -r * 0.08), icon_color, 5.2, true)
				draw_line(c + Vector2(r * 0.58, -r * 0.68), c + Vector2(r * 0.58, -r * 0.08), icon_color, 5.2, true)
				draw_line(c + Vector2(-r * 0.58, -r * 0.72), c + Vector2(-r * 0.58, -r * 0.46), Color(1, 1, 1, 0.96), 5.6, true)
				draw_line(c + Vector2(r * 0.58, -r * 0.72), c + Vector2(r * 0.58, -r * 0.46), Color(1, 1, 1, 0.96), 5.6, true)
			"coin_mult", "golden_current":
				draw_circle(c, r * 0.72, Color(icon_color.r, icon_color.g, icon_color.b, 0.36))
				draw_arc(c, r * 0.72, 0.0, TAU, 22, icon_color, 3.2, true)
				draw_circle(c + Vector2(-r * 0.25, -r * 0.25), r * 0.22, Color(1, 1, 1, 0.90))
			"fish_swatch":
				var tail := PackedVector2Array([
					c + Vector2(-r * 0.35, 0.0),
					c + Vector2(-r * 0.96, -r * 0.46),
					c + Vector2(-r * 0.96, r * 0.46),
				])
				draw_colored_polygon(tail, Color(icon_color.r, icon_color.g, icon_color.b, 0.90))
				var body := PackedVector2Array()
				for k in range(12):
					var a: float = float(k) / 12.0 * TAU
					body.append(c + Vector2(cos(a) * r * 0.68 + r * 0.14, sin(a) * r * 0.44))
				draw_colored_polygon(body, icon_color)
				draw_circle(c + Vector2(r * 0.48, -r * 0.08), r * 0.15, Color(1, 1, 1, 0.96))
				draw_circle(c + Vector2(r * 0.52, -r * 0.08), r * 0.08, dark)

func _ready() -> void:
	layer = 10
	if ResourceLoader.exists("res://assets/fonts/PlusJakartaSans-Bold.ttf"):
		_font_bold = load("res://assets/fonts/PlusJakartaSans-Bold.ttf")
	if ResourceLoader.exists("res://assets/fonts/JetBrainsMono-Bold.ttf"):
		_font_mono = load("res://assets/fonts/JetBrainsMono-Bold.ttf")
	_build_ui()

func _make_aero_style(bg: Color, border: Color, radius: int = 24, border_w: int = 3) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.shadow_color = Color(0.02, 0.24, 0.44, 0.36)
	s.shadow_size = 14
	s.shadow_offset = Vector2(0, 4)
	return s

func _style_label(lbl: Label, size_px: int, col: Color, mono: bool = false, outline_px: int = 5) -> void:
	if mono and _font_mono:
		lbl.add_theme_font_override("font", _font_mono)
	elif _font_bold:
		lbl.add_theme_font_override("font", _font_bold)
	lbl.add_theme_font_size_override("font_size", size_px)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.20, 0.38, 0.92))
	lbl.add_theme_constant_override("outline_size", outline_px)

func _make_aero_button(text: String, bg: Color, border: Color, min_h: float = 58.0, font_sz: int = 22) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(0, min_h)
	var n := _make_aero_style(bg, border, int(min_h * 0.48), 3)
	var h := _make_aero_style(Color(minf(1.0, bg.r + 0.08), minf(1.0, bg.g + 0.08), minf(1.0, bg.b + 0.06), bg.a), Color(1, 1, 1, 1), int(min_h * 0.48), 3)
	var p := _make_aero_style(Color(bg.r * 0.85, bg.g * 0.85, bg.b * 0.85, bg.a), border, int(min_h * 0.48), 3)
	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("pressed", p)
	if _font_bold:
		btn.add_theme_font_override("font", _font_bold)
	btn.add_theme_font_size_override("font_size", font_sz)
	btn.add_theme_color_override("font_color", Color(1, 1, 1))
	btn.add_theme_color_override("font_outline_color", Color(0.02, 0.20, 0.36, 0.92))
	btn.add_theme_constant_override("outline_size", 5)
	return btn

func _build_ui() -> void:
	_hud_root = Control.new()
	_hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud_root)

	# --- TOP GLOSSY FRUTIGER AERO AQUA-GLASS CAPSULE (matches approved mockup!) ---
	var top_bar := PanelContainer.new()
	top_bar.anchor_left = 0.0
	top_bar.anchor_right = 1.0
	top_bar.offset_left = 18.0
	top_bar.offset_right = -18.0
	top_bar.offset_top = 26.0
	top_bar.offset_bottom = 128.0
	var top_style := _make_aero_style(Color(0.12, 0.62, 0.90, 0.68), Color(0.88, 0.99, 1.0, 0.96), 34, 3)
	top_style.content_margin_left = 16
	top_style.content_margin_right = 14
	top_style.content_margin_top = 10
	top_style.content_margin_bottom = 10
	top_bar.add_theme_stylebox_override("panel", top_style)
	_hud_root.add_child(top_bar)
	top_bar.add_child(AeroGlossOverlay.new(34.0, true))

	var top_vb := VBoxContainer.new()
	top_vb.add_theme_constant_override("separation", 6)
	top_bar.add_child(top_vb)

	var main_row := HBoxContainer.new()
	main_row.add_theme_constant_override("separation", 12)
	main_row.alignment = BoxContainer.ALIGNMENT_CENTER
	top_vb.add_child(main_row)

	# Left: Ruby Crystal Heart(s)!
	_hearts_box = HBoxContainer.new()
	_hearts_box.add_theme_constant_override("separation", 4)
	_hearts_box.alignment = BoxContainer.ALIGNMENT_CENTER
	main_row.add_child(_hearts_box)

	# Middle stack: Zone name on top, Coin Orb + Distance + Speedometer on bottom
	var mid_vb := VBoxContainer.new()
	mid_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_vb.add_theme_constant_override("separation", 2)
	main_row.add_child(mid_vb)

	_stage_lbl = Label.new()
	_stage_lbl.text = "ZONE 01 · AERO MEADOW"
	_style_label(_stage_lbl, 19, Color(1.0, 1.0, 1.0), false, 4)
	mid_vb.add_child(_stage_lbl)

	var stats_row := HBoxContainer.new()
	stats_row.add_theme_constant_override("separation", 10)
	mid_vb.add_child(stats_row)

	var coin_ic := VectorIcon.new("coin_orb")
	coin_ic.custom_minimum_size = Vector2(22, 22)
	stats_row.add_child(coin_ic)

	_coins_lbl = Label.new()
	_coins_lbl.text = "0"
	_style_label(_coins_lbl, 18, Color(1.0, 0.94, 0.45), true, 4)
	stats_row.add_child(_coins_lbl)

	_dist_lbl = Label.new()
	_dist_lbl.text = "0 m"
	_style_label(_dist_lbl, 18, Color(1.0, 1.0, 1.0), true, 4)
	stats_row.add_child(_dist_lbl)

	var spd_ic := VectorIcon.new("speedometer")
	spd_ic.custom_minimum_size = Vector2(24, 22)
	stats_row.add_child(spd_ic)

	_speed_lbl = Label.new()
	_speed_lbl.text = "65 KM/H"
	_style_label(_speed_lbl, 18, Color(0.84, 1.0, 1.0), true, 4)
	stats_row.add_child(_speed_lbl)

	# Right: Glossy Round Frutiger Aero Aqua-Glass Pause Orb!
	_pause_btn = Button.new()
	_pause_btn.text = "||"
	_pause_btn.custom_minimum_size = Vector2(56, 56)
	var p_n := _make_aero_style(Color(0.22, 0.78, 0.98, 0.86), Color(0.92, 1.0, 1.0, 0.98), 28, 3)
	var p_p := _make_aero_style(Color(0.14, 0.62, 0.88, 0.92), Color(1, 1, 1, 1), 28, 3)
	_pause_btn.add_theme_stylebox_override("normal", p_n)
	_pause_btn.add_theme_stylebox_override("hover", p_n)
	_pause_btn.add_theme_stylebox_override("pressed", p_p)
	if _font_bold:
		_pause_btn.add_theme_font_override("font", _font_bold)
	_pause_btn.add_theme_font_size_override("font_size", 22)
	_pause_btn.add_theme_color_override("font_color", Color(1, 1, 1))
	_pause_btn.pressed.connect(func() -> void: pause_pressed.emit())
	main_row.add_child(_pause_btn)

	# Glowing liquid-cyan progress tube tucked cleanly inside the bottom of the top capsule!
	_progress_bar = ProgressBar.new()
	_progress_bar.show_percentage = false
	_progress_bar.custom_minimum_size = Vector2(0, 10)
	_progress_bar.max_value = 100.0
	var pb_bg := _make_aero_style(Color(0.04, 0.28, 0.48, 0.65), Color(0.76, 0.97, 1.0, 0.75), 5, 1)
	var pb_fg := _make_aero_style(Color(0.32, 0.98, 1.0, 0.98), Color(0.92, 1.0, 1.0, 0.95), 5, 1)
	_progress_bar.add_theme_stylebox_override("background", pb_bg)
	_progress_bar.add_theme_stylebox_override("fill", pb_fg)
	top_vb.add_child(_progress_bar)

	# --- RADIANT FRUTIGER AERO FLOATING CALLOUT PILL ("HYDRO SKIM!", "SLOPE BOOST!", etc.) ---
	_toast_pill = AeroToastPill.new()
	_toast_pill.anchor_left = 0.5
	_toast_pill.anchor_right = 0.5
	_toast_pill.anchor_top = 0.17
	_toast_pill.anchor_bottom = 0.17
	_toast_pill.offset_left = -168.0
	_toast_pill.offset_right = 168.0
	_toast_pill.offset_top = 0.0
	_toast_pill.offset_bottom = 66.0
	_toast_pill.visible = false
	_hud_root.add_child(_toast_pill)

	_toast_lbl = Label.new()
	_toast_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(_toast_lbl, 28, Color(1.0, 1.0, 1.0), false, 6)
	_toast_pill.add_child(_toast_lbl)

	# Biome transition banner
	_biome_banner = Label.new()
	_biome_banner.anchor_left = 0.5
	_biome_banner.anchor_right = 0.5
	_biome_banner.anchor_top = 0.25
	_biome_banner.anchor_bottom = 0.25
	_biome_banner.offset_left = -240.0
	_biome_banner.offset_right = 240.0
	_biome_banner.offset_top = 0.0
	_biome_banner.offset_bottom = 52.0
	_biome_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_biome_banner, 30, Color(1.0, 1.0, 1.0), false, 6)
	_biome_banner.visible = false
	_hud_root.add_child(_biome_banner)

	update_hearts(1, 1)

	_build_title_overlay()
	_build_perk_overlay()
	_build_pause_overlay()
	_build_gameover_overlay()

	_tutorial_panel = TutorialPanel.new()
	_tutorial_panel.dismissed.connect(func() -> void: tutorial_dismissed.emit())
	add_child(_tutorial_panel)

func _build_title_overlay() -> void:
	_title_overlay = Control.new()
	_title_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_title_overlay)

	var wbg := WaterBackground.new()
	_title_overlay.add_child(wbg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 54)
	margin.add_theme_constant_override("margin_bottom", 46)
	_title_overlay.add_child(margin)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 16)
	margin.add_child(vb)

	# Clean Frutiger Aero Title (ZERO cheesy AI-slop subtitles!)
	var title := Label.new()
	title.text = "FALLDASH"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(title, 54, Color(1.0, 1.0, 1.0), false, 8)
	vb.add_child(title)

	# Luminous Frutiger Aero Frosted Sky-Aqua Glass 10-Fish Picker Card
	var picker_card := PanelContainer.new()
	var p_st := _make_aero_style(Color(0.10, 0.58, 0.88, 0.72), Color(0.88, 0.99, 1.0, 0.95), 28, 3)
	p_st.content_margin_left = 14
	p_st.content_margin_right = 14
	p_st.content_margin_top = 14
	p_st.content_margin_bottom = 14
	picker_card.add_theme_stylebox_override("panel", p_st)
	vb.add_child(picker_card)
	picker_card.add_child(AeroGlossOverlay.new(28.0, true))

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	picker_card.add_child(grid)

	for f in PlayerDroplet.FISH_CATALOG:
		var fid: String = str(f["id"])
		var fname: String = str(f["name"])
		var fsub: String = str(f["sub"])
		var fcol: Color = f["col"]

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 56)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var hb := HBoxContainer.new()
		hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_theme_constant_override("separation", 8)
		hb.offset_left = 10
		hb.offset_right = -8
		btn.add_child(hb)

		var sw := VectorIcon.new("fish_swatch", fcol)
		sw.custom_minimum_size = Vector2(34, 34)
		hb.add_child(sw)

		var tvb := VBoxContainer.new()
		tvb.alignment = BoxContainer.ALIGNMENT_CENTER
		tvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var l1 := Label.new()
		l1.text = fname
		_style_label(l1, 16, Color(1.0, 1.0, 1.0), false, 3)
		var l2 := Label.new()
		l2.text = fsub
		_style_label(l2, 11, Color(0.84, 0.98, 1.0), false, 2)
		tvb.add_child(l1)
		tvb.add_child(l2)
		hb.add_child(tvb)

		btn.pressed.connect(func() -> void:
			set_selected_fish(fid)
			fish_selected.emit(fid)
		)
		grid.add_child(btn)
		_fish_buttons[fid] = btn

	set_selected_fish(_selected_fish_id)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	vb.add_child(btn_row)

	var how_btn := _make_aero_button("HOW TO PLAY", Color(0.16, 0.66, 0.94, 0.88), Color(0.88, 0.99, 1.0, 0.96), 62.0, 19)
	how_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	how_btn.pressed.connect(func() -> void: show_tutorial())
	btn_row.add_child(how_btn)

	var play_btn := _make_aero_button("PLAY", Color(0.16, 0.80, 0.44, 0.96), Color(0.90, 1.0, 0.95, 0.98), 62.0, 26)
	play_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play_btn.pressed.connect(func() -> void: play_pressed.emit())
	btn_row.add_child(play_btn)

func set_selected_fish(fid: String) -> void:
	_selected_fish_id = fid
	for k in _fish_buttons.keys():
		var b: Button = _fish_buttons[k]
		var sel: bool = (str(k) == fid)
		var bg := Color(0.16, 0.78, 0.98, 0.90) if sel else Color(0.06, 0.36, 0.64, 0.68)
		var bd := Color(1.0, 1.0, 1.0, 0.98) if sel else Color(0.76, 0.96, 1.0, 0.60)
		var st := _make_aero_style(bg, bd, 16, 3 if sel else 2)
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
	dim.color = Color(0.02, 0.20, 0.38, 0.56)
	_perk_overlay.add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 60)
	margin.add_theme_constant_override("margin_bottom", 60)
	_perk_overlay.add_child(margin)

	var card := PanelContainer.new()
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var cst := _make_aero_style(Color(0.10, 0.56, 0.86, 0.80), Color(0.88, 0.99, 1.0, 0.96), 30, 3)
	cst.content_margin_left = 18
	cst.content_margin_right = 18
	cst.content_margin_top = 20
	cst.content_margin_bottom = 20
	card.add_theme_stylebox_override("panel", cst)
	margin.add_child(card)
	card.add_child(AeroGlossOverlay.new(30.0, true))

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 14)
	card.add_child(vb)

	var title := Label.new()
	title.text = "ZONE MILESTONE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(title, 30, Color(1.0, 1.0, 1.0), false, 6)
	vb.add_child(title)

	_perk_sub_lbl = Label.new()
	_perk_sub_lbl.text = "Pick a Perk"
	_perk_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_perk_sub_lbl, 16, Color(0.92, 0.99, 1.0), false, 4)
	vb.add_child(_perk_sub_lbl)

	_perk_cards_box = VBoxContainer.new()
	_perk_cards_box.add_theme_constant_override("separation", 12)
	vb.add_child(_perk_cards_box)

func _build_pause_overlay() -> void:
	_pause_overlay = Control.new()
	_pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.visible = false
	add_child(_pause_overlay)

	var wbg := WaterBackground.new()
	_pause_overlay.add_child(wbg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(410, 0)
	var cst := _make_aero_style(Color(0.10, 0.58, 0.88, 0.80), Color(0.88, 0.99, 1.0, 0.96), 28, 3)
	cst.content_margin_left = 24
	cst.content_margin_right = 24
	cst.content_margin_top = 24
	cst.content_margin_bottom = 24
	card.add_theme_stylebox_override("panel", cst)
	center.add_child(card)
	card.add_child(AeroGlossOverlay.new(28.0, true))

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	card.add_child(vb)

	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(title, 34, Color(1.0, 1.0, 1.0), false, 6)
	vb.add_child(title)

	var resume_btn := _make_aero_button("RESUME", Color(0.16, 0.80, 0.44, 0.96), Color(0.90, 1.0, 0.95, 0.98), 58.0, 22)
	resume_btn.pressed.connect(func() -> void: resume_pressed.emit())
	vb.add_child(resume_btn)

	# Tilt Sensitivity Slider + Recenter Tilt inside Pause Menu!
	var tilt_panel := PanelContainer.new()
	var tst := _make_aero_style(Color(0.06, 0.36, 0.66, 0.68), Color(0.76, 0.96, 1.0, 0.72), 18, 2)
	tst.content_margin_left = 14
	tst.content_margin_right = 14
	tst.content_margin_top = 10
	tst.content_margin_bottom = 10
	tilt_panel.add_theme_stylebox_override("panel", tst)
	vb.add_child(tilt_panel)

	var tvb := VBoxContainer.new()
	tvb.add_theme_constant_override("separation", 6)
	tilt_panel.add_child(tvb)

	var thb := HBoxContainer.new()
	tvb.add_child(thb)
	var tlbl := Label.new()
	tlbl.text = "TILT SENSITIVITY"
	tlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(tlbl, 15, Color(0.90, 0.99, 1.0), false, 3)
	thb.add_child(tlbl)

	_tilt_val_lbl = Label.new()
	_tilt_val_lbl.text = "%.2fx" % tilt_sensitivity
	_style_label(_tilt_val_lbl, 15, Color(0.68, 1.0, 1.0), true, 3)
	thb.add_child(_tilt_val_lbl)

	_tilt_slider = HSlider.new()
	_tilt_slider.min_value = 0.50
	_tilt_slider.max_value = 2.00
	_tilt_slider.step = 0.05
	_tilt_slider.value = tilt_sensitivity
	_tilt_slider.value_changed.connect(func(v: float) -> void:
		tilt_sensitivity = v
		_tilt_val_lbl.text = "%.2fx" % v
		tilt_sensitivity_changed.emit(v)
	)
	tvb.add_child(_tilt_slider)

	var recenter_btn := _make_aero_button("RECENTER TILT", Color(0.16, 0.64, 0.92, 0.88), Color(0.86, 0.99, 1.0, 0.92), 44.0, 16)
	recenter_btn.pressed.connect(func() -> void:
		calibrate_tilt()
		show_toast("TILT RECENTERED!")
	)
	tvb.add_child(recenter_btn)

	_music_btn = _make_aero_button("MUSIC: ON", Color(0.14, 0.56, 0.86, 0.88), Color(0.84, 0.98, 1.0, 0.92), 52.0, 19)
	_music_btn.pressed.connect(func() -> void:
		_music_on = not _music_on
		_music_btn.text = "MUSIC: ON" if _music_on else "MUSIC: OFF"
		music_toggled.emit(_music_on)
	)
	vb.add_child(_music_btn)

	var restart_btn := _make_aero_button("RESTART", Color(0.24, 0.48, 0.78, 0.88), Color(0.82, 0.96, 1.0, 0.90), 52.0, 19)
	restart_btn.pressed.connect(func() -> void: restart_pressed.emit())
	vb.add_child(restart_btn)

func _build_gameover_overlay() -> void:
	_gameover_overlay = Control.new()
	_gameover_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_gameover_overlay.visible = false
	add_child(_gameover_overlay)

	var wbg := WaterBackground.new()
	_gameover_overlay.add_child(wbg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_gameover_overlay.add_child(center)

	_gameover_card = PanelContainer.new()
	_gameover_card.custom_minimum_size = Vector2(410, 0)
	var cst := _make_aero_style(Color(0.10, 0.56, 0.86, 0.84), Color(0.88, 0.99, 1.0, 0.96), 28, 3)
	cst.content_margin_left = 24
	cst.content_margin_right = 24
	cst.content_margin_top = 26
	cst.content_margin_bottom = 26
	_gameover_card.add_theme_stylebox_override("panel", cst)
	center.add_child(_gameover_card)
	_gameover_card.add_child(AeroGlossOverlay.new(28.0, true))

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	_gameover_card.add_child(vb)

	var title := Label.new()
	title.text = "SPLATTERED!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(title, 36, Color(1.0, 1.0, 1.0), false, 6)
	vb.add_child(title)

	_gameover_sub_lbl = Label.new()
	_gameover_sub_lbl.text = "0 m · 0 Bubbles"
	_gameover_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_gameover_sub_lbl, 20, Color(0.86, 1.0, 1.0), true, 4)
	vb.add_child(_gameover_sub_lbl)

	var again_btn := _make_aero_button("PLAY AGAIN", Color(0.16, 0.80, 0.44, 0.96), Color(0.90, 1.0, 0.95, 0.98), 60.0, 23)
	again_btn.pressed.connect(func() -> void: restart_pressed.emit())
	vb.add_child(again_btn)

	var fish_btn := _make_aero_button("SWITCH FISH", Color(0.16, 0.66, 0.94, 0.90), Color(0.88, 0.99, 1.0, 0.96), 56.0, 20)
	fish_btn.pressed.connect(func() -> void: switch_fish_pressed.emit())
	vb.add_child(fish_btn)

func calibrate_tilt() -> void:
	var acc: Vector3 = Input.get_accelerometer()
	if acc.length_squared() > 0.01:
		_tilt_neutral_x = clampf(acc.x / 9.81, -0.45, 0.45)
	else:
		_tilt_neutral_x = 0.0
	_tilt_smooth_x = 0.0

func set_tilt_sensitivity(v: float) -> void:
	tilt_sensitivity = clampf(v, 0.50, 2.00)
	if _tilt_slider:
		_tilt_slider.value = tilt_sensitivity
	if _tilt_val_lbl:
		_tilt_val_lbl.text = "%.2fx" % tilt_sensitivity

func show_tutorial() -> void:
	if _tutorial_panel:
		_tutorial_panel.visible = true

func show_title() -> void:
	_is_playing = false
	_reset_touches()
	_hud_root.visible = false
	_title_overlay.visible = true
	_perk_overlay.visible = false
	_pause_overlay.visible = false
	_gameover_overlay.visible = false

func show_gameplay() -> void:
	_is_playing = true
	_hud_root.visible = true
	_title_overlay.visible = false
	_perk_overlay.visible = false
	_pause_overlay.visible = false
	_gameover_overlay.visible = false

func show_pause() -> void:
	_is_playing = false
	_reset_touches()
	_pause_overlay.visible = true

func show_gameover(stage_num: int, coins: int, dist_m: int) -> void:
	_is_playing = false
	_reset_touches()
	_hud_root.visible = false
	_gameover_sub_lbl.text = "Zone %02d · %d m · %d Bubbles" % [stage_num, dist_m, coins]
	_gameover_overlay.visible = true
	_gameover_overlay.modulate.a = 0.0
	_gameover_overlay.position.y = 110.0
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_gameover_overlay, "modulate:a", 1.0, 0.42).set_ease(Tween.EASE_OUT)
	tw.tween_property(_gameover_overlay, "position:y", 0.0, 0.48).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _rarity_colors(rar: String) -> Dictionary:
	match rar:
		"rare":
			return {
				"bg": Color(0.10, 0.42, 0.88, 0.86),
				"border": Color(0.68, 0.90, 1.0, 0.98),
				"badge_bg": Color(0.16, 0.56, 1.0, 0.98),
				"accent": Color(0.64, 0.92, 1.0),
				"label": "RARE",
			}
		"epic":
			return {
				"bg": Color(0.36, 0.20, 0.78, 0.86),
				"border": Color(0.76, 0.88, 1.0, 0.98),
				"badge_bg": Color(0.58, 0.30, 0.96, 0.98),
				"accent": Color(0.84, 0.72, 1.0),
				"label": "EPIC",
			}
		"legendary":
			return {
				"bg": Color(0.76, 0.54, 0.08, 0.88),
				"border": Color(1.0, 0.96, 0.66, 1.0),
				"badge_bg": Color(0.98, 0.74, 0.12, 1.0),
				"accent": Color(1.0, 0.94, 0.52),
				"label": "LEGENDARY ★",
			}
		_:
			return {
				"bg": Color(0.10, 0.60, 0.84, 0.84),
				"border": Color(0.84, 0.98, 1.0, 0.96),
				"badge_bg": Color(0.14, 0.74, 0.92, 0.96),
				"accent": Color(0.76, 0.99, 1.0),
				"label": "COMMON",
			}

func show_perks(stage_num: int, choices: Array[Dictionary], coins: int) -> void:
	_is_playing = false
	_reset_touches()
	_perk_sub_lbl.text = "Zone %02d Clear · %d Bubbles · Pick a Perk" % [stage_num, coins]
	for ch in _perk_cards_box.get_children():
		ch.queue_free()

	for ch_data in choices:
		var pid: String = str(ch_data["id"])
		var title: String = str(ch_data["title"])
		var desc: String = str(ch_data["desc"])
		var rar: String = str(ch_data.get("rarity", "common"))
		var rc: Dictionary = _rarity_colors(rar)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 100)
		var st_n := _make_aero_style(rc["bg"], rc["border"], 22, 3)
		var st_h := _make_aero_style(Color(minf(1.0, (rc["bg"] as Color).r + 0.08), minf(1.0, (rc["bg"] as Color).g + 0.08), minf(1.0, (rc["bg"] as Color).b + 0.08), 0.94), Color(1, 1, 1, 1), 22, 3)
		btn.add_theme_stylebox_override("normal", st_n)
		btn.add_theme_stylebox_override("hover", st_h)
		btn.add_theme_stylebox_override("pressed", st_h)

		var gloss := AeroGlossOverlay.new(22.0, false)
		btn.add_child(gloss)

		var hb := HBoxContainer.new()
		hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_theme_constant_override("separation", 12)
		hb.offset_left = 14
		hb.offset_right = -14
		btn.add_child(hb)

		var icon_wrap := PanelContainer.new()
		icon_wrap.custom_minimum_size = Vector2(58, 58)
		icon_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_wrap.add_theme_stylebox_override("panel", _make_aero_style(Color(0.04, 0.24, 0.44, 0.65), rc["border"], 16, 2))
		var ico := VectorIcon.new(pid, rc["accent"])
		ico.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon_wrap.add_child(ico)
		hb.add_child(icon_wrap)

		var tvb := VBoxContainer.new()
		tvb.alignment = BoxContainer.ALIGNMENT_CENTER
		tvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tvb.add_theme_constant_override("separation", 3)

		var top_r := HBoxContainer.new()
		top_r.add_theme_constant_override("separation", 8)
		top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var t_lbl := Label.new()
		t_lbl.text = title
		_style_label(t_lbl, 19, Color(1.0, 1.0, 1.0), false, 4)
		top_r.add_child(t_lbl)

		var badge := PanelContainer.new()
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bst := _make_aero_style(rc["badge_bg"], Color(1, 1, 1, 0.90), 10, 1)
		bst.content_margin_left = 8
		bst.content_margin_right = 8
		bst.content_margin_top = 2
		bst.content_margin_bottom = 2
		badge.add_theme_stylebox_override("panel", bst)
		var bl := Label.new()
		bl.text = str(rc["label"])
		_style_label(bl, 11, Color(1, 1, 1), false, 2)
		badge.add_child(bl)
		top_r.add_child(badge)

		var d_lbl := Label.new()
		d_lbl.text = desc
		d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
		_style_label(d_lbl, 13, Color(0.94, 0.99, 1.0), false, 3)

		tvb.add_child(top_r)
		tvb.add_child(d_lbl)
		hb.add_child(tvb)

		btn.pressed.connect(func() -> void: perk_selected.emit(pid))
		_perk_cards_box.add_child(btn)

	_perk_overlay.visible = true

func update_hearts(hp: int, max_hp: int) -> void:
	if not _hearts_box:
		return
	for ch in _hearts_box.get_children():
		ch.queue_free()
	var n: int = maxi(1, max_hp)
	for i in range(n):
		var full: bool = i < hp
		var ic := VectorIcon.new("ruby_heart" if full else "ruby_heart_empty", Color(0.98, 0.16, 0.28))
		ic.custom_minimum_size = Vector2(36 if n <= 2 else 28, 36 if n <= 2 else 28)
		_hearts_box.add_child(ic)

func update_hud(stage_num: int, dist_m: int, speed_kmh: int, coins: int, progress_01: float, has_jump: bool, has_dash: bool, dash_cd_01: float, biome_name: String = "AERO MEADOW") -> void:
	_has_jump = has_jump
	_has_dash = has_dash
	_stage_lbl.text = "ZONE %02d · %s" % [stage_num, biome_name]
	_dist_lbl.text = "%d m" % dist_m
	_speed_lbl.text = "%d KM/H" % speed_kmh
	_coins_lbl.text = "%d" % coins
	_progress_bar.value = clampf(progress_01 * 100.0, 0.0, 100.0)
	var _unused: float = dash_cd_01

func show_toast(msg: String) -> void:
	_toast_lbl.text = msg
	_toast_pill.visible = true
	_toast_pill.modulate.a = 1.0
	_toast_timer = 1.35

func show_biome_banner(biome_name: String) -> void:
	_biome_banner.text = biome_name
	_biome_banner.visible = true
	_biome_banner.modulate.a = 1.0
	_biome_banner_timer = 2.0

func consume_jump_pressed() -> bool:
	var v: bool = jump_pressed
	jump_pressed = false
	return v

func consume_dash_pressed() -> bool:
	var v: bool = dash_pressed
	dash_pressed = false
	return v

func _reset_touches() -> void:
	_touch_active_idx = -1
	_touch_swiped_dash = false
	steer_value = 0.0
	drop_held = false
	jump_held = false
	jump_pressed = false
	dash_pressed = false

func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_pill.visible = false
		elif _toast_timer < 0.35:
			_toast_pill.modulate.a = _toast_timer / 0.35

	if _biome_banner_timer > 0.0:
		_biome_banner_timer -= delta
		if _biome_banner_timer <= 0.0:
			_biome_banner.visible = false
		elif _biome_banner_timer < 0.45:
			_biome_banner.modulate.a = _biome_banner_timer / 0.45

	if not _is_playing:
		return

	# Desktop keyboard steering/drop/dash + Android accelerometer tilt steering!
	var kb: float = 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		kb -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		kb += 1.0

	if absf(kb) > 0.01:
		_keyboard_steer_active = true
		steer_value = kb
	else:
		var acc: Vector3 = Input.get_accelerometer()
		if acc.length_squared() > 0.01:
			_keyboard_steer_active = false
			var raw_x: float = (acc.x / 9.81) - _tilt_neutral_x
			if absf(raw_x) < 0.05:
				raw_x = 0.0
			else:
				raw_x = signf(raw_x) * (absf(raw_x) - 0.05)
			var mapped: float = clampf(raw_x * 2.65 * tilt_sensitivity, -1.0, 1.0)
			_tilt_smooth_x = lerpf(_tilt_smooth_x, mapped, minf(1.0, delta * 12.0))
			steer_value = _tilt_smooth_x
		elif _keyboard_steer_active:
			_keyboard_steer_active = false
			steer_value = 0.0

	var kb_drop: bool = Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S)
	if _touch_active_idx == -1:
		drop_held = kb_drop

func _input(event: InputEvent) -> void:
	if not _is_playing:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kc: int = (event as InputEventKey).keycode
		if kc == KEY_SHIFT or kc == KEY_W or kc == KEY_UP:
			dash_pressed = true
		elif kc == KEY_ESCAPE:
			pause_pressed.emit()
		return

	# Buttonless Mobile Controls: Tap & Hold anywhere (outside Pause orb) = DROP; Quick Swipe Up = DASH!
	if event is InputEventScreenTouch:
		var te := event as InputEventScreenTouch
		var p: Vector2 = te.position
		if te.pressed:
			# Ignore touches inside the top Pause button rect
			if _pause_btn and _pause_btn.get_global_rect().grow(14.0).has_point(p):
				return
			if _touch_active_idx == -1:
				_touch_active_idx = te.index
				_touch_start_pos = p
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
		if de.index == _touch_active_idx and not _touch_swiped_dash:
			var dy: float = de.position.y - _touch_start_pos.y
			var elapsed_ms: int = Time.get_ticks_msec() - _touch_start_ms
			if dy < -65.0 and elapsed_ms <= 300:
				_touch_swiped_dash = true
				drop_held = false
				dash_pressed = true

func set_abilities(_has_jump: bool, _has_dash: bool) -> void:
	pass

func consume_one_shot_inputs() -> void:
	jump_pressed = false
	dash_pressed = false

func set_hud_visible(vis: bool) -> void:
	if _hud_root:
		_hud_root.visible = vis

func update_stats(stage_num: int, progress_01: float, speed_kmh: int, coins: int, dash_cd_01: float, biome_name: String = "AERO MEADOW", dist_m: int = 0) -> void:
	update_hud(stage_num, dist_m, speed_kmh, coins, progress_01, true, true, dash_cd_01, biome_name)
