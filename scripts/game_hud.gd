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

var steer_value: float = 0.0
var drop_held: bool = false
var jump_held: bool = false
var jump_pressed: bool = false
var dash_pressed: bool = false

var _steer_touch_idx: int = -1
var _drop_touch_idx: int = -1
var _jump_touch_idx: int = -1
var _dash_touch_idx: int = -1
var _has_jump: bool = false
var _has_dash: bool = false
var _is_playing: bool = false

var _hud_root: Control
var _title_overlay: Control
var _perk_overlay: Control
var _pause_overlay: Control
var _gameover_overlay: Control
var _gameover_card: PanelContainer

var _stage_lbl: Label
var _hearts_lbl: Label
var _dist_lbl: Label
var _speed_lbl: Label
var _coins_lbl: Label
var _progress_bar: ProgressBar
var _toast_lbl: Label
var _toast_timer: float = 0.0
var _biome_banner: Label
var _biome_banner_timer: float = 0.0
var _music_btn: Button
var _music_on: bool = true

var _steer_track: Panel
var _steer_thumb: Panel
var _drop_btn: Panel
var _jump_btn: Panel
var _dash_btn: Panel
var _dash_cd_bar: ProgressBar

var _perk_cards_box: VBoxContainer
var _perk_sub_lbl: Label
var _gameover_sub_lbl: Label
var _fish_buttons: Dictionary = {}
var _selected_fish_id: String = "gary"

var _font_bold: Font
var _font_mono: Font

# Custom crisp vector icon Control (used for downward-arrow DROP button, JUMP/DASH, all 11 perks, and 10 fish swatches!)
class VectorIcon extends Control:
	var icon_kind: String = "drop_arrow"
	var icon_color: Color = Color(1.0, 1.0, 1.0, 0.98)

	func _init(kind: String, col: Color = Color(1.0, 1.0, 1.0, 0.98)) -> void:
		icon_kind = kind
		icon_color = col
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.36
		var dark := Color(0.02, 0.09, 0.18, 0.88)

		match icon_kind:
			"drop_arrow":
				# Bold crisp downward arrow with dark outline (replaces "DROP" text!)
				var shaft := Rect2(c.x - r * 0.28, c.y - r * 0.82, r * 0.56, r * 0.92)
				var head := PackedVector2Array([
					Vector2(c.x - r * 0.78, c.y + r * 0.02),
					Vector2(c.x + r * 0.78, c.y + r * 0.02),
					Vector2(c.x, c.y + r * 0.94),
				])
				# Dark outline backing
				draw_rect(shaft.grow(3.5), dark)
				var head_bg := PackedVector2Array([
					Vector2(c.x - r * 0.86, c.y - r * 0.03),
					Vector2(c.x + r * 0.86, c.y - r * 0.03),
					Vector2(c.x, c.y + r * 1.02),
				])
				draw_colored_polygon(head_bg, dark)
				draw_rect(shaft, icon_color)
				draw_colored_polygon(head, icon_color)
			"jump_arrow":
				var shaft := Rect2(c.x - r * 0.24, c.y - r * 0.06, r * 0.48, r * 0.82)
				var head := PackedVector2Array([
					Vector2(c.x - r * 0.72, c.y + r * 0.02),
					Vector2(c.x + r * 0.72, c.y + r * 0.02),
					Vector2(c.x, c.y - r * 0.86),
				])
				draw_rect(shaft, icon_color)
				draw_colored_polygon(head, icon_color)
			"dash_bolt", "unlock_dash", "turbo_dash":
				var bolt := PackedVector2Array([
					Vector2(c.x + r * 0.15, c.y - r * 0.92),
					Vector2(c.x - r * 0.55, c.y + r * 0.06),
					Vector2(c.x - r * 0.02, c.y + r * 0.06),
					Vector2(c.x - r * 0.22, c.y + r * 0.94),
					Vector2(c.x + r * 0.58, c.y - r * 0.10),
					Vector2(c.x + r * 0.04, c.y - r * 0.10),
				])
				draw_colored_polygon(bolt, icon_color)
			"max_heart":
				# Crisp heart icon!
				draw_circle(Vector2(c.x - r * 0.36, c.y - r * 0.22), r * 0.44, icon_color)
				draw_circle(Vector2(c.x + r * 0.36, c.y - r * 0.22), r * 0.44, icon_color)
				var tri := PackedVector2Array([
					Vector2(c.x - r * 0.78, c.y - r * 0.06),
					Vector2(c.x + r * 0.78, c.y - r * 0.06),
					Vector2(c.x, c.y + r * 0.88),
				])
				draw_colored_polygon(tri, icon_color)
			"unlock_jump", "spring_jump":
				# Upward chevron waves
				for off in [-0.26, 0.22]:
					var pts := PackedVector2Array([
						Vector2(c.x - r * 0.68, c.y + r * (off + 0.36)),
						Vector2(c.x, c.y + r * (off - 0.34)),
						Vector2(c.x + r * 0.68, c.y + r * (off + 0.36)),
					])
					draw_polyline(pts, icon_color, 5.5, true)
			"extra_dash":
				# Double forward chevrons
				for off in [-0.34, 0.24]:
					var pts := PackedVector2Array([
						Vector2(c.x + r * (off - 0.32), c.y - r * 0.60),
						Vector2(c.x + r * (off + 0.28), c.y),
						Vector2(c.x + r * (off - 0.32), c.y + r * 0.60),
					])
					draw_polyline(pts, icon_color, 5.5, true)
			"landing_boost":
				# Downhill slope curve + spark
				var pts := PackedVector2Array([
					Vector2(c.x - r * 0.82, c.y - r * 0.56),
					Vector2(c.x - r * 0.10, c.y + r * 0.24),
					Vector2(c.x + r * 0.82, c.y + r * 0.56),
				])
				draw_polyline(pts, icon_color, 5.5, true)
				draw_circle(Vector2(c.x + r * 0.42, c.y - r * 0.35), r * 0.24, Color(1.0, 0.92, 0.35))
			"top_speed", "accel":
				# Speedometer arc + needle
				draw_arc(Vector2(c.x, c.y + r * 0.18), r * 0.78, PI, TAU, 20, icon_color, 5.0)
				draw_line(Vector2(c.x, c.y + r * 0.18), Vector2(c.x + r * 0.55, c.y - r * 0.42), Color(1.0, 0.86, 0.25), 5.0)
				draw_circle(Vector2(c.x, c.y + r * 0.18), r * 0.16, icon_color)
			"magnet":
				# Horseshoe U-magnet
				draw_arc(Vector2(c.x, c.y + r * 0.08), r * 0.56, 0.0, PI, 18, icon_color, 6.0)
				draw_line(Vector2(c.x - r * 0.56, c.y + r * 0.08), Vector2(c.x - r * 0.56, c.y - r * 0.62), icon_color, 6.0)
				draw_line(Vector2(c.x + r * 0.56, c.y + r * 0.08), Vector2(c.x + r * 0.56, c.y - r * 0.62), icon_color, 6.0)
			"coin_mult":
				# Glossy bubble trio
				draw_arc(Vector2(c.x - r * 0.25, c.y - r * 0.12), r * 0.46, 0.0, TAU, 18, icon_color, 4.0)
				draw_arc(Vector2(c.x + r * 0.42, c.y + r * 0.24), r * 0.32, 0.0, TAU, 16, icon_color, 3.5)
				draw_circle(Vector2(c.x - r * 0.40, c.y - r * 0.26), r * 0.12, Color(1, 1, 1, 0.9))
			"fish_badge":
				# Cute stylized fish icon tinted with each species' signature color!
				var body := PackedVector2Array()
				for k in range(12):
					var a: float = float(k) / 12.0 * TAU
					body.append(Vector2(c.x + cos(a) * r * 0.72, c.y + sin(a) * r * 0.44))
				var tail := PackedVector2Array([
					Vector2(c.x - r * 0.55, c.y),
					Vector2(c.x - r * 1.12, c.y - r * 0.48),
					Vector2(c.x - r * 1.12, c.y + r * 0.48),
				])
				draw_colored_polygon(tail, icon_color)
				draw_colored_polygon(body, icon_color)
				draw_circle(Vector2(c.x + r * 0.36, c.y - r * 0.06), r * 0.15, Color(1, 1, 1, 0.95))
				draw_circle(Vector2(c.x + r * 0.40, c.y - r * 0.06), r * 0.075, dark)

func _ready() -> void:
	layer = 10
	if ResourceLoader.exists("res://assets/fonts/PlusJakartaSans-Bold.ttf"):
		_font_bold = load("res://assets/fonts/PlusJakartaSans-Bold.ttf")
	if ResourceLoader.exists("res://assets/fonts/JetBrainsMono-Bold.ttf"):
		_font_mono = load("res://assets/fonts/JetBrainsMono-Bold.ttf")
	_build_ui()

func _make_glass_style(bg: Color, border: Color, radius: int = 28, border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.01, 0.06, 0.14, 0.34)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 3)
	return sb

func _style_label(lbl: Label, size: int, color: Color = Color(1, 1, 1, 0.98), mono: bool = false) -> void:
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.08, 0.18, 0.94))
	lbl.add_theme_constant_override("outline_size", 5)
	lbl.add_theme_color_override("font_shadow_color", Color(0.01, 0.05, 0.12, 0.72))
	lbl.add_theme_constant_override("shadow_offset_x", 0)
	lbl.add_theme_constant_override("shadow_offset_y", 2)
	if mono and _font_mono:
		lbl.add_theme_font_override("font", _font_mono)
	elif _font_bold:
		lbl.add_theme_font_override("font", _font_bold)

func _build_ui() -> void:
	_hud_root = Control.new()
	_hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud_root)

	# --- TOP HIGH-CONTRAST FROSTED GLASS HUD BAR ---
	var top_panel := PanelContainer.new()
	top_panel.anchor_left = 0.0
	top_panel.anchor_right = 1.0
	top_panel.anchor_top = 0.0
	top_panel.anchor_bottom = 0.0
	top_panel.offset_left = 28
	top_panel.offset_right = -28
	top_panel.offset_top = 44
	top_panel.offset_bottom = 176
	top_panel.add_theme_stylebox_override("panel", _make_glass_style(Color(0.03, 0.13, 0.26, 0.74), Color(0.56, 0.94, 1.0, 0.80), 26, 2))
	_hud_root.add_child(top_panel)

	var top_margin := MarginContainer.new()
	top_margin.add_theme_constant_override("margin_left", 22)
	top_margin.add_theme_constant_override("margin_right", 22)
	top_margin.add_theme_constant_override("margin_top", 12)
	top_margin.add_theme_constant_override("margin_bottom", 12)
	top_panel.add_child(top_margin)

	var top_vb := VBoxContainer.new()
	top_vb.add_theme_constant_override("separation", 8)
	top_margin.add_child(top_vb)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 14)
	top_vb.add_child(top_row)

	_stage_lbl = Label.new()
	_stage_lbl.text = "ZONE 01 · AERO MEADOW"
	_style_label(_stage_lbl, 26, Color(0.76, 0.97, 1.0, 0.98))
	top_row.add_child(_stage_lbl)

	_hearts_lbl = Label.new()
	_hearts_lbl.text = "♥"
	_style_label(_hearts_lbl, 32, Color(1.0, 0.34, 0.44, 1.0))
	top_row.add_child(_hearts_lbl)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(spacer)

	var pause_btn := Button.new()
	pause_btn.text = "II"
	pause_btn.custom_minimum_size = Vector2(68, 52)
	pause_btn.add_theme_stylebox_override("normal", _make_glass_style(Color(0.06, 0.24, 0.42, 0.85), Color(0.72, 0.96, 1.0, 0.88), 22, 2))
	pause_btn.add_theme_stylebox_override("pressed", _make_glass_style(Color(0.14, 0.44, 0.68, 0.95), Color(1, 1, 1, 1), 22, 2))
	pause_btn.add_theme_font_size_override("font_size", 24)
	if _font_bold:
		pause_btn.add_theme_font_override("font", _font_bold)
	pause_btn.pressed.connect(func() -> void: pause_pressed.emit())
	top_row.add_child(pause_btn)

	# Second row inside top panel: Distance, Bubbles, Speed + Progress Bar
	var stats_row := HBoxContainer.new()
	stats_row.add_theme_constant_override("separation", 18)
	top_vb.add_child(stats_row)

	_dist_lbl = Label.new()
	_dist_lbl.text = "0 m"
	_style_label(_dist_lbl, 26, Color(0.94, 0.98, 1.0, 0.98), true)
	stats_row.add_child(_dist_lbl)

	_coins_lbl = Label.new()
	_coins_lbl.text = "○ 0"
	_style_label(_coins_lbl, 26, Color(1.0, 0.92, 0.42, 0.98), true)
	stats_row.add_child(_coins_lbl)

	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_row.add_child(sp2)

	_speed_lbl = Label.new()
	_speed_lbl.text = "65 KM/H"
	_style_label(_speed_lbl, 30, Color(0.45, 0.98, 0.88, 1.0), true)
	stats_row.add_child(_speed_lbl)

	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = 100.0
	_progress_bar.value = 0.0
	_progress_bar.show_percentage = false
	_progress_bar.custom_minimum_size = Vector2(0, 8)
	_progress_bar.add_theme_stylebox_override("background", _make_glass_style(Color(0.02, 0.08, 0.16, 0.7), Color(0.4, 0.8, 1.0, 0.4), 4, 1))
	_progress_bar.add_theme_stylebox_override("fill", _make_glass_style(Color(0.32, 0.96, 1.0, 0.96), Color(1, 1, 1, 0.9), 4, 0))
	top_vb.add_child(_progress_bar)

	# --- CENTER TOAST & BIOME BANNER ---
	_toast_lbl = Label.new()
	_toast_lbl.anchor_left = 0.08
	_toast_lbl.anchor_right = 0.92
	_toast_lbl.anchor_top = 0.22
	_toast_lbl.anchor_bottom = 0.29
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_lbl.modulate.a = 0.0
	_toast_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label(_toast_lbl, 38, Color(1.0, 0.98, 0.82, 1.0))
	_hud_root.add_child(_toast_lbl)

	_biome_banner = Label.new()
	_biome_banner.anchor_left = 0.06
	_biome_banner.anchor_right = 0.94
	_biome_banner.anchor_top = 0.13
	_biome_banner.anchor_bottom = 0.21
	_biome_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_biome_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_biome_banner.modulate.a = 0.0
	_biome_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label(_biome_banner, 44, Color(0.84, 0.99, 1.0, 1.0))
	_hud_root.add_child(_biome_banner)

	# --- BOTTOM-LEFT: High-Contrast Ergonomic Horizontal Steering Lever (raised well above Android home bar!) ---
	_steer_track = Panel.new()
	_steer_track.anchor_left = 0.0
	_steer_track.anchor_right = 0.0
	_steer_track.anchor_top = 1.0
	_steer_track.anchor_bottom = 1.0
	_steer_track.offset_left = 48
	_steer_track.offset_right = 468
	_steer_track.offset_top = -324
	_steer_track.offset_bottom = -230
	_steer_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_steer_track.add_theme_stylebox_override("panel", _make_glass_style(Color(0.03, 0.14, 0.28, 0.68), Color(0.62, 0.94, 1.0, 0.85), 47, 2))
	_hud_root.add_child(_steer_track)

	var center_line := ColorRect.new()
	center_line.color = Color(0.75, 0.96, 1.0, 0.55)
	center_line.anchor_left = 0.12
	center_line.anchor_right = 0.88
	center_line.anchor_top = 0.5
	center_line.anchor_bottom = 0.5
	center_line.offset_top = -2
	center_line.offset_bottom = 2
	center_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_steer_track.add_child(center_line)

	_steer_thumb = Panel.new()
	_steer_thumb.size = Vector2(78, 78)
	_steer_thumb.position = Vector2((420.0 - 78.0) * 0.5, 8.0)
	_steer_thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_steer_thumb.add_theme_stylebox_override("panel", _make_glass_style(Color(0.18, 0.72, 0.96, 0.92), Color(1.0, 1.0, 1.0, 0.98), 39, 3))
	_steer_track.add_child(_steer_thumb)

	# --- BOTTOM-RIGHT: High-Contrast Downward Arrow DROP Button + Unlockable JUMP & DASH ---
	_drop_btn = _make_icon_ring("drop_arrow", Vector2(174, 174), 87, Color(0.04, 0.22, 0.42, 0.78))
	_drop_btn.anchor_left = 1.0
	_drop_btn.anchor_right = 1.0
	_drop_btn.anchor_top = 1.0
	_drop_btn.anchor_bottom = 1.0
	_drop_btn.offset_left = -226
	_drop_btn.offset_right = -52
	_drop_btn.offset_top = -352
	_drop_btn.offset_bottom = -178
	_hud_root.add_child(_drop_btn)

	_jump_btn = _make_icon_ring("jump_arrow", Vector2(126, 126), 63, Color(0.04, 0.30, 0.38, 0.80))
	_jump_btn.anchor_left = 1.0
	_jump_btn.anchor_right = 1.0
	_jump_btn.anchor_top = 1.0
	_jump_btn.anchor_bottom = 1.0
	_jump_btn.offset_left = -202
	_jump_btn.offset_right = -76
	_jump_btn.offset_top = -504
	_jump_btn.offset_bottom = -378
	_jump_btn.visible = false
	_hud_root.add_child(_jump_btn)

	_dash_btn = _make_icon_ring("dash_bolt", Vector2(126, 126), 63, Color(0.10, 0.20, 0.46, 0.80))
	_dash_btn.anchor_left = 1.0
	_dash_btn.anchor_right = 1.0
	_dash_btn.anchor_top = 1.0
	_dash_btn.anchor_bottom = 1.0
	_dash_btn.offset_left = -360
	_dash_btn.offset_right = -234
	_dash_btn.offset_top = -444
	_dash_btn.offset_bottom = -318
	_dash_btn.visible = false
	_hud_root.add_child(_dash_btn)

	_dash_cd_bar = ProgressBar.new()
	_dash_cd_bar.min_value = 0.0
	_dash_cd_bar.max_value = 1.0
	_dash_cd_bar.value = 1.0
	_dash_cd_bar.show_percentage = false
	_dash_cd_bar.anchor_left = 0.18
	_dash_cd_bar.anchor_right = 0.82
	_dash_cd_bar.anchor_top = 0.80
	_dash_cd_bar.anchor_bottom = 0.86
	_dash_cd_bar.add_theme_stylebox_override("background", _make_glass_style(Color(0.02, 0.08, 0.16, 0.7), Color(0.5, 0.9, 1.0, 0.4), 4, 0))
	_dash_cd_bar.add_theme_stylebox_override("fill", _make_glass_style(Color(0.45, 0.98, 1.0, 0.96), Color(1, 1, 1, 0.8), 4, 0))
	_dash_btn.add_child(_dash_cd_bar)

	_build_title_overlay()
	_build_perk_overlay()
	_build_pause_overlay()
	_build_gameover_overlay()

func _make_icon_ring(icon_kind: String, sz: Vector2, rad: int, bg_col: Color) -> Panel:
	var p := Panel.new()
	p.custom_minimum_size = sz
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", _make_glass_style(bg_col, Color(0.76, 0.98, 1.0, 0.94), rad, 3))
	var ico := VectorIcon.new(icon_kind, Color(1.0, 1.0, 1.0, 0.98))
	ico.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p.add_child(ico)
	return p

func _build_title_overlay() -> void:
	_title_overlay = Control.new()
	_title_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_title_overlay)

	# Reusable Frutiger Aero animated moving water background with swimming fish!
	var wbg := WaterBackground.new()
	_title_overlay.add_child(wbg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 44)
	margin.add_theme_constant_override("margin_right", 44)
	margin.add_theme_constant_override("margin_top", 84)
	margin.add_theme_constant_override("margin_bottom", 84)
	_title_overlay.add_child(margin)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 24)
	margin.add_child(vb)

	var title := Label.new()
	title.text = "FALLDASH"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(title, 86, Color(1.0, 1.0, 1.0, 1.0))
	vb.add_child(title)

	var sub := Label.new()
	sub.text = "PICK YOUR SWIMMER · DIVE INTO SLOPES"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(sub, 25, Color(0.78, 0.98, 1.0, 0.96))
	vb.add_child(sub)

	# High-contrast frosted Fish Picker Card (2 columns x 5 rows = all 10 selectable 3D fish!)
	var picker_card := PanelContainer.new()
	picker_card.add_theme_stylebox_override("panel", _make_glass_style(Color(0.03, 0.13, 0.26, 0.78), Color(0.58, 0.95, 1.0, 0.85), 30, 2))
	vb.add_child(picker_card)

	var pm := MarginContainer.new()
	pm.add_theme_constant_override("margin_left", 22)
	pm.add_theme_constant_override("margin_right", 22)
	pm.add_theme_constant_override("margin_top", 22)
	pm.add_theme_constant_override("margin_bottom", 22)
	picker_card.add_child(pm)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	pm.add_child(grid)

	for f in PlayerDroplet.FISH_CATALOG:
		var fid: String = str(f["id"])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 96)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.clip_contents = true
		btn.pressed.connect(func() -> void:
			set_selected_fish(fid)
			fish_selected.emit(fid)
		)

		var hb := HBoxContainer.new()
		hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hb.add_theme_constant_override("separation", 10)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(hb)

		var pad_l := Control.new()
		pad_l.custom_minimum_size = Vector2(8, 0)
		pad_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(pad_l)

		var ico := VectorIcon.new("fish_badge", f["col"])
		ico.custom_minimum_size = Vector2(64, 64)
		ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(ico)

		var tvb := VBoxContainer.new()
		tvb.alignment = BoxContainer.ALIGNMENT_CENTER
		tvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(tvb)

		var nm := Label.new()
		nm.text = str(f["name"])
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_label(nm, 26, Color(1, 1, 1, 0.98))
		tvb.add_child(nm)

		var sb_lbl := Label.new()
		sb_lbl.text = str(f["sub"])
		sb_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_label(sb_lbl, 18, Color(0.72, 0.93, 1.0, 0.90))
		tvb.add_child(sb_lbl)

		grid.add_child(btn)
		_fish_buttons[fid] = btn

	set_selected_fish(_selected_fish_id)

	var play_btn := Button.new()
	play_btn.text = "PLAY"
	play_btn.custom_minimum_size = Vector2(0, 114)
	play_btn.add_theme_stylebox_override("normal", _make_glass_style(Color(0.06, 0.52, 0.84, 0.92), Color(0.86, 0.99, 1.0, 1.0), 56, 3))
	play_btn.add_theme_stylebox_override("pressed", _make_glass_style(Color(0.14, 0.68, 0.96, 1.0), Color(1, 1, 1, 1), 56, 3))
	play_btn.add_theme_font_size_override("font_size", 46)
	if _font_bold:
		play_btn.add_theme_font_override("font", _font_bold)
	play_btn.pressed.connect(func() -> void: play_pressed.emit())
	vb.add_child(play_btn)

func set_selected_fish(fid: String) -> void:
	_selected_fish_id = fid
	for k in _fish_buttons.keys():
		var b := _fish_buttons[k] as Button
		if k == fid:
			b.add_theme_stylebox_override("normal", _make_glass_style(Color(0.08, 0.44, 0.72, 0.94), Color(0.55, 0.98, 1.0, 1.0), 22, 3))
			b.add_theme_stylebox_override("pressed", _make_glass_style(Color(0.12, 0.54, 0.84, 0.98), Color(1, 1, 1, 1), 22, 3))
		else:
			b.add_theme_stylebox_override("normal", _make_glass_style(Color(0.04, 0.16, 0.30, 0.78), Color(0.42, 0.78, 0.96, 0.45), 22, 1))
			b.add_theme_stylebox_override("pressed", _make_glass_style(Color(0.08, 0.28, 0.48, 0.88), Color(0.75, 0.95, 1.0, 0.85), 22, 2))

func _build_perk_overlay() -> void:
	_perk_overlay = Control.new()
	_perk_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_perk_overlay.visible = false
	add_child(_perk_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.10, 0.22, 0.68)
	_perk_overlay.add_child(dim)

	var card := PanelContainer.new()
	card.anchor_left = 0.06
	card.anchor_right = 0.94
	card.anchor_top = 0.14
	card.anchor_bottom = 0.86
	card.add_theme_stylebox_override("panel", _make_glass_style(Color(0.03, 0.13, 0.26, 0.88), Color(0.58, 0.96, 1.0, 0.92), 34, 2))
	_perk_overlay.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 30)
	margin.add_theme_constant_override("margin_right", 30)
	margin.add_theme_constant_override("margin_top", 30)
	margin.add_theme_constant_override("margin_bottom", 30)
	card.add_child(margin)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 20)
	margin.add_child(vb)

	var hdr := Label.new()
	hdr.text = "ZONE MILESTONE"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(hdr, 46, Color(0.76, 0.98, 1.0, 1.0))
	vb.add_child(hdr)

	_perk_sub_lbl = Label.new()
	_perk_sub_lbl.text = "Pick a Perk to Keep Gliding!"
	_perk_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_perk_sub_lbl, 24, Color(1.0, 0.94, 0.68, 0.98))
	vb.add_child(_perk_sub_lbl)

	_perk_cards_box = VBoxContainer.new()
	_perk_cards_box.add_theme_constant_override("separation", 18)
	vb.add_child(_perk_cards_box)

func _build_pause_overlay() -> void:
	_pause_overlay = Control.new()
	_pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.visible = false
	add_child(_pause_overlay)

	var wbg := WaterBackground.new()
	_pause_overlay.add_child(wbg)

	var card := PanelContainer.new()
	card.anchor_left = 0.12
	card.anchor_right = 0.88
	card.anchor_top = 0.25
	card.anchor_bottom = 0.74
	card.add_theme_stylebox_override("panel", _make_glass_style(Color(0.03, 0.13, 0.26, 0.86), Color(0.62, 0.96, 1.0, 0.92), 34, 2))
	_pause_overlay.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 36)
	margin.add_theme_constant_override("margin_bottom", 36)
	card.add_child(margin)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 20)
	margin.add_child(vb)

	var hdr := Label.new()
	hdr.text = "PAUSED"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(hdr, 56)
	vb.add_child(hdr)

	var res_btn := Button.new()
	res_btn.text = "RESUME"
	res_btn.custom_minimum_size = Vector2(0, 92)
	res_btn.add_theme_stylebox_override("normal", _make_glass_style(Color(0.06, 0.50, 0.82, 0.92), Color(0.84, 0.99, 1.0, 1.0), 46, 2))
	res_btn.add_theme_font_size_override("font_size", 34)
	if _font_bold:
		res_btn.add_theme_font_override("font", _font_bold)
	res_btn.pressed.connect(func() -> void: resume_pressed.emit())
	vb.add_child(res_btn)

	_music_btn = Button.new()
	_music_btn.text = "MUSIC: ON"
	_music_btn.custom_minimum_size = Vector2(0, 84)
	_music_btn.add_theme_stylebox_override("normal", _make_glass_style(Color(0.05, 0.24, 0.44, 0.88), Color(0.62, 0.94, 1.0, 0.85), 42, 2))
	_music_btn.add_theme_font_size_override("font_size", 28)
	if _font_bold:
		_music_btn.add_theme_font_override("font", _font_bold)
	_music_btn.pressed.connect(func() -> void:
		_music_on = not _music_on
		_music_btn.text = "MUSIC: ON" if _music_on else "MUSIC: OFF"
		music_toggled.emit(_music_on)
	)
	vb.add_child(_music_btn)

	var rst_btn := Button.new()
	rst_btn.text = "RESTART"
	rst_btn.custom_minimum_size = Vector2(0, 84)
	rst_btn.add_theme_stylebox_override("normal", _make_glass_style(Color(0.04, 0.18, 0.34, 0.85), Color(0.55, 0.88, 1.0, 0.72), 42, 2))
	rst_btn.add_theme_font_size_override("font_size", 30)
	if _font_bold:
		rst_btn.add_theme_font_override("font", _font_bold)
	rst_btn.pressed.connect(func() -> void: restart_pressed.emit())
	vb.add_child(rst_btn)

func _build_gameover_overlay() -> void:
	_gameover_overlay = Control.new()
	_gameover_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_gameover_overlay.visible = false
	add_child(_gameover_overlay)

	var wbg := WaterBackground.new()
	_gameover_overlay.add_child(wbg)

	_gameover_card = PanelContainer.new()
	_gameover_card.anchor_left = 0.10
	_gameover_card.anchor_right = 0.90
	_gameover_card.anchor_top = 0.24
	_gameover_card.anchor_bottom = 0.76
	_gameover_card.add_theme_stylebox_override("panel", _make_glass_style(Color(0.03, 0.13, 0.26, 0.88), Color(0.62, 0.96, 1.0, 0.94), 34, 2))
	_gameover_overlay.add_child(_gameover_card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 36)
	margin.add_theme_constant_override("margin_bottom", 36)
	_gameover_card.add_child(margin)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 22)
	margin.add_child(vb)

	var hdr := Label.new()
	hdr.text = "SPLASHED OUT!"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(hdr, 52, Color(0.76, 0.98, 1.0, 1.0))
	vb.add_child(hdr)

	_gameover_sub_lbl = Label.new()
	_gameover_sub_lbl.text = "Zone 01 · 0 m · 0 Bubbles"
	_gameover_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_gameover_sub_lbl, 28, Color(1.0, 0.94, 0.68, 0.98))
	vb.add_child(_gameover_sub_lbl)

	var again_btn := Button.new()
	again_btn.text = "PLAY AGAIN"
	again_btn.custom_minimum_size = Vector2(0, 96)
	again_btn.add_theme_stylebox_override("normal", _make_glass_style(Color(0.06, 0.52, 0.84, 0.94), Color(0.86, 0.99, 1.0, 1.0), 48, 3))
	again_btn.add_theme_font_size_override("font_size", 36)
	if _font_bold:
		again_btn.add_theme_font_override("font", _font_bold)
	again_btn.pressed.connect(func() -> void: restart_pressed.emit())
	vb.add_child(again_btn)

	var fish_btn := Button.new()
	fish_btn.text = "SWITCH FISH"
	fish_btn.custom_minimum_size = Vector2(0, 86)
	fish_btn.add_theme_stylebox_override("normal", _make_glass_style(Color(0.05, 0.24, 0.44, 0.88), Color(0.62, 0.94, 1.0, 0.85), 43, 2))
	fish_btn.add_theme_font_size_override("font_size", 30)
	if _font_bold:
		fish_btn.add_theme_font_override("font", _font_bold)
	fish_btn.pressed.connect(func() -> void: switch_fish_pressed.emit())
	vb.add_child(fish_btn)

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

func set_hud_visible(vis: bool) -> void:
	_hud_root.visible = vis

func show_pause() -> void:
	_is_playing = false
	_reset_touches()
	_pause_overlay.visible = true

func show_gameover(stage_num: int, bubbles: int, dist_m: int = 0) -> void:
	_is_playing = false
	_reset_touches()
	_gameover_sub_lbl.text = "Zone %02d · %d m · %d Bubbles" % [stage_num, dist_m, bubbles]
	_gameover_overlay.visible = true
	_gameover_overlay.modulate.a = 0.0
	_gameover_overlay.position = Vector2(0.0, 260.0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_gameover_overlay, "modulate:a", 1.0, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_gameover_overlay, "position:y", 0.0, 0.48).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _perk_icon_color(pid: String) -> Color:
	match pid:
		"max_heart": return Color(1.0, 0.36, 0.48)
		"unlock_jump", "spring_jump": return Color(0.40, 0.98, 0.72)
		"unlock_dash", "extra_dash", "turbo_dash": return Color(0.42, 0.90, 1.0)
		"landing_boost": return Color(1.0, 0.76, 0.24)
		"top_speed", "accel": return Color(0.98, 0.88, 0.30)
		"magnet": return Color(0.86, 0.56, 1.0)
		"coin_mult": return Color(0.54, 0.96, 1.0)
		_: return Color(1, 1, 1)

func show_perks(stage_num: int, choices: Array[Dictionary], coins_count: int) -> void:
	_is_playing = false
	_reset_touches()
	_perk_overlay.visible = true
	_perk_sub_lbl.text = "Zone %02d Clear · %d Bubbles · Pick a Perk" % [stage_num, coins_count]

	for ch in _perk_cards_box.get_children():
		ch.queue_free()

	for p in choices:
		var pid: String = str(p["id"])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 168)
		btn.add_theme_stylebox_override("normal", _make_glass_style(Color(0.05, 0.22, 0.40, 0.88), Color(0.58, 0.95, 1.0, 0.85), 26, 2))
		btn.add_theme_stylebox_override("pressed", _make_glass_style(Color(0.10, 0.42, 0.68, 0.96), Color(1, 1, 1, 1), 26, 3))
		btn.pressed.connect(func() -> void: perk_selected.emit(pid))

		var hb := HBoxContainer.new()
		hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hb.add_theme_constant_override("separation", 16)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(hb)

		var pad := Control.new()
		pad.custom_minimum_size = Vector2(12, 0)
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(pad)

		# Distinct custom vector icon for EVERY perk card!
		var ico_wrap := Panel.new()
		ico_wrap.custom_minimum_size = Vector2(96, 96)
		ico_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ico_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ico_wrap.add_theme_stylebox_override("panel", _make_glass_style(Color(0.02, 0.11, 0.22, 0.90), _perk_icon_color(pid), 22, 2))
		var ico := VectorIcon.new(pid, _perk_icon_color(pid))
		ico.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ico_wrap.add_child(ico)
		hb.add_child(ico_wrap)

		var tvb := VBoxContainer.new()
		tvb.alignment = BoxContainer.ALIGNMENT_CENTER
		tvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(tvb)

		var t_lbl := Label.new()
		t_lbl.text = "[%s]  %s" % [str(p["tag"]), str(p["title"])]
		t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_label(t_lbl, 28, Color(1, 1, 1, 1))
		tvb.add_child(t_lbl)

		var d_lbl := Label.new()
		d_lbl.text = str(p["desc"])
		d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_label(d_lbl, 22, Color(0.80, 0.95, 1.0, 0.94))
		tvb.add_child(d_lbl)

		var pad_r := Control.new()
		pad_r.custom_minimum_size = Vector2(12, 0)
		pad_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(pad_r)

		_perk_cards_box.add_child(btn)

func _reset_touches() -> void:
	_steer_touch_idx = -1
	_drop_touch_idx = -1
	_jump_touch_idx = -1
	_dash_touch_idx = -1
	steer_value = 0.0
	drop_held = false
	jump_held = false
	jump_pressed = false
	dash_pressed = false

func set_abilities(has_jump: bool, has_dash: bool) -> void:
	_has_jump = has_jump
	_has_dash = has_dash
	_jump_btn.visible = has_jump
	_dash_btn.visible = has_dash

func update_hearts(hp: int, max_hp: int = 1) -> void:
	var s: String = ""
	for i in range(maxi(1, max_hp)):
		if i > 0:
			s += " "
		s += "♥" if i < hp else "♡"
	_hearts_lbl.text = s

func update_stats(stage_num: int, progress_01: float, speed_kmh: int, coins_count: int, dash_cd_frac: float, biome_name: String = "", dist_m: int = 0) -> void:
	if biome_name != "":
		_stage_lbl.text = "ZONE %02d · %s" % [stage_num, biome_name]
	else:
		_stage_lbl.text = "ZONE %02d" % stage_num
	_progress_bar.value = clampf(progress_01 * 100.0, 0.0, 100.0)
	_dist_lbl.text = "%d m" % dist_m
	_speed_lbl.text = "%d KM/H" % speed_kmh
	_coins_lbl.text = "○ %d" % coins_count
	if _has_dash:
		_dash_cd_bar.value = clampf(1.0 - dash_cd_frac, 0.0, 1.0)

func show_toast(msg: String) -> void:
	_toast_lbl.text = msg
	_toast_lbl.modulate.a = 1.0
	_toast_timer = 1.25

func show_biome_banner(biome_name: String) -> void:
	if _biome_banner:
		_biome_banner.text = biome_name
		_biome_banner_timer = 3.2

func consume_one_shot_inputs() -> void:
	jump_pressed = false
	dash_pressed = false

func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer = maxf(0.0, _toast_timer - delta)
		_toast_lbl.modulate.a = clampf(_toast_timer * 1.4, 0.0, 1.0)
	if _biome_banner_timer > 0.0:
		_biome_banner_timer = maxf(0.0, _biome_banner_timer - delta)
		var b_in: float = clampf((3.2 - _biome_banner_timer) * 2.5, 0.0, 1.0)
		var b_out: float = clampf(_biome_banner_timer * 1.1, 0.0, 1.0)
		_biome_banner.modulate.a = minf(b_in, b_out)

	if _is_playing and _steer_touch_idx == -1:
		var kb_steer: float = 0.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			kb_steer -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			kb_steer += 1.0
		steer_value = lerpf(steer_value, kb_steer, minf(1.0, delta * 14.0))
	if _is_playing and _drop_touch_idx == -1:
		drop_held = Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_SPACE)

	var track_w: float = _steer_track.size.x
	var thumb_w: float = _steer_thumb.size.x
	var travel: float = maxf(1.0, (track_w - thumb_w - 16.0) * 0.5)
	_steer_thumb.position.x = (track_w - thumb_w) * 0.5 + steer_value * travel

func _input(event: InputEvent) -> void:
	if not _is_playing:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_W or event.keycode == KEY_UP:
			if _has_jump:
				jump_pressed = true
		elif event.keycode == KEY_SHIFT:
			if _has_dash:
				dash_pressed = true
		elif event.keycode == KEY_ESCAPE:
			pause_pressed.emit()

	if event is InputEventScreenTouch:
		var te := event as InputEventScreenTouch
		var p: Vector2 = te.position
		if te.pressed:
			var steer_rect: Rect2 = _steer_track.get_global_rect().grow(36.0)
			var drop_rect: Rect2 = _drop_btn.get_global_rect().grow(24.0)
			var jump_rect: Rect2 = _jump_btn.get_global_rect().grow(20.0)
			var dash_rect: Rect2 = _dash_btn.get_global_rect().grow(20.0)

			if _steer_touch_idx == -1 and steer_rect.has_point(p):
				_steer_touch_idx = te.index
				_update_steer_from_x(p.x)
			elif _drop_touch_idx == -1 and drop_rect.has_point(p):
				_drop_touch_idx = te.index
				drop_held = true
			elif _has_jump and _jump_touch_idx == -1 and jump_rect.has_point(p):
				_jump_touch_idx = te.index
				jump_held = true
				jump_pressed = true
			elif _has_dash and _dash_touch_idx == -1 and dash_rect.has_point(p):
				_dash_touch_idx = te.index
				dash_pressed = true
		else:
			if te.index == _steer_touch_idx:
				_steer_touch_idx = -1
				steer_value = 0.0
			elif te.index == _drop_touch_idx:
				_drop_touch_idx = -1
				drop_held = false
			elif te.index == _jump_touch_idx:
				_jump_touch_idx = -1
				jump_held = false
			elif te.index == _dash_touch_idx:
				_dash_touch_idx = -1

	elif event is InputEventScreenDrag:
		var de := event as InputEventScreenDrag
		if de.index == _steer_touch_idx:
			_update_steer_from_x(de.position.x)

func _update_steer_from_x(global_x: float) -> void:
	var r: Rect2 = _steer_track.get_global_rect()
	var center_x: float = r.position.x + r.size.x * 0.5
	var half_w: float = maxf(1.0, r.size.x * 0.42)
	steer_value = clampf((global_x - center_x) / half_w, -1.0, 1.0)
