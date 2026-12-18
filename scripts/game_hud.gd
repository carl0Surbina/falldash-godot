class_name GameHUD
extends CanvasLayer

signal play_pressed
signal pause_pressed
signal resume_pressed
signal restart_pressed
signal perk_selected(perk_id: String)

var steer_value: float = 0.0
var drop_held: bool = false
var jump_pressed: bool = false
var jump_held: bool = false
var dash_pressed: bool = false

var _steer_touch_idx: int = -1
var _drop_touch_idx: int = -1
var _jump_touch_idx: int = -1
var _dash_touch_idx: int = -1

var _font_bold: Font
var _font_mono: Font

var _hud_root: Control
var _title_overlay: Control
var _perk_overlay: Control
var _pause_overlay: Control

var _stage_lbl: Label
var _speed_lbl: Label
var _coins_lbl: Label
var _progress_bar: ProgressBar
var _toast_lbl: Label
var _toast_timer: float = 0.0

var _steer_track: Panel
var _steer_thumb: Panel
var _drop_btn: Panel
var _jump_btn: Panel
var _dash_btn: Panel
var _dash_cd_bar: ProgressBar

var _perk_cards_box: VBoxContainer
var _perk_sub_lbl: Label

var _has_jump: bool = false
var _has_dash: bool = false
var _is_playing: bool = false

func _ready() -> void:
	layer = 10
	if ResourceLoader.exists("res://assets/fonts/BarlowCondensed-ExtraBold.ttf"):
		_font_bold = load("res://assets/fonts/BarlowCondensed-ExtraBold.ttf")
	if ResourceLoader.exists("res://assets/fonts/SpaceMono-Bold.ttf"):
		_font_mono = load("res://assets/fonts/SpaceMono-Bold.ttf")
	_build_ui()
	show_title()

func _make_glass_style(bg: Color, border: Color, radius: int = 28, border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = border_w
	sb.border_width_right = border_w
	sb.border_width_top = border_w
	sb.border_width_bottom = border_w
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.shadow_color = Color(0.05, 0.25, 0.42, 0.16)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 4)
	return sb

func _style_label(lbl: Label, size: int, color: Color = Color(1, 1, 1, 0.96), mono: bool = false) -> void:
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_shadow_color", Color(0.04, 0.20, 0.34, 0.45))
	lbl.add_theme_constant_override("shadow_offset_x", 0)
	lbl.add_theme_constant_override("shadow_offset_y", 2)
	if mono and _font_mono:
		lbl.add_theme_font_override("font", _font_mono)
	elif _font_bold:
		lbl.add_theme_font_override("font", _font_bold)

func _build_ui() -> void:
	# Active Gameplay HUD container
	_hud_root = Control.new()
	_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud_root)

	# --- TOP BAR (Wispy translucent white/silver pills) ---
	var top_bar := HBoxContainer.new()
	top_bar.anchor_left = 0.0
	top_bar.anchor_right = 1.0
	top_bar.offset_left = 36
	top_bar.offset_right = -36
	top_bar.offset_top = 56
	top_bar.offset_bottom = 148
	top_bar.add_theme_constant_override("separation", 16)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(top_bar)

	# Stage + Progress pill
	var stage_pill := PanelContainer.new()
	stage_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_pill.add_theme_stylebox_override("panel", _make_glass_style(Color(0.96, 0.98, 1.0, 0.28), Color(1, 1, 1, 0.58), 26, 2))
	top_bar.add_child(stage_pill)

	var st_vb := VBoxContainer.new()
	st_vb.add_theme_constant_override("separation", 6)
	var st_margin := MarginContainer.new()
	st_margin.add_theme_constant_override("margin_left", 20)
	st_margin.add_theme_constant_override("margin_right", 20)
	st_margin.add_theme_constant_override("margin_top", 10)
	st_margin.add_theme_constant_override("margin_bottom", 10)
	st_margin.add_child(st_vb)
	stage_pill.add_child(st_margin)

	var st_row := HBoxContainer.new()
	st_vb.add_child(st_row)
	_stage_lbl = Label.new()
	_stage_lbl.text = "STAGE 1"
	_style_label(_stage_lbl, 30)
	_stage_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	st_row.add_child(_stage_lbl)

	_coins_lbl = Label.new()
	_coins_lbl.text = "0"
	_style_label(_coins_lbl, 28, Color(1.0, 0.96, 0.72), true)
	st_row.add_child(_coins_lbl)

	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = 100.0
	_progress_bar.value = 0.0
	_progress_bar.show_percentage = false
	_progress_bar.custom_minimum_size = Vector2(0, 12)
	var pb_bg := _make_glass_style(Color(1, 1, 1, 0.22), Color(1, 1, 1, 0.35), 6, 1)
	var pb_fill := _make_glass_style(Color(0.45, 0.96, 1.0, 0.92), Color(1, 1, 1, 0.8), 6, 1)
	_progress_bar.add_theme_stylebox_override("background", pb_bg)
	_progress_bar.add_theme_stylebox_override("fill", pb_fill)
	st_vb.add_child(_progress_bar)

	# Speed pill
	var spd_pill := PanelContainer.new()
	spd_pill.custom_minimum_size = Vector2(180, 0)
	spd_pill.add_theme_stylebox_override("panel", _make_glass_style(Color(0.96, 0.98, 1.0, 0.28), Color(1, 1, 1, 0.58), 26, 2))
	top_bar.add_child(spd_pill)

	_speed_lbl = Label.new()
	_speed_lbl.text = "50 KM/H"
	_speed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speed_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(_speed_lbl, 28, Color(1, 1, 1, 0.98), true)
	spd_pill.add_child(_speed_lbl)

	# Pause button
	var pause_btn := Button.new()
	pause_btn.text = "II"
	pause_btn.custom_minimum_size = Vector2(86, 86)
	pause_btn.add_theme_stylebox_override("normal", _make_glass_style(Color(0.96, 0.98, 1.0, 0.30), Color(1, 1, 1, 0.62), 26, 2))
	pause_btn.add_theme_stylebox_override("pressed", _make_glass_style(Color(0.85, 0.96, 1.0, 0.50), Color(1, 1, 1, 0.85), 26, 2))
	pause_btn.add_theme_font_size_override("font_size", 30)
	if _font_bold:
		pause_btn.add_theme_font_override("font", _font_bold)
	pause_btn.pressed.connect(func() -> void: pause_pressed.emit())
	top_bar.add_child(pause_btn)

	# Floating Toast label (PERFECT! / HYDRO SKIM! / BOOST RING!)
	_toast_lbl = Label.new()
	_toast_lbl.anchor_left = 0.1
	_toast_lbl.anchor_right = 0.9
	_toast_lbl.anchor_top = 0.16
	_toast_lbl.anchor_bottom = 0.22
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_lbl.text = ""
	_toast_lbl.modulate.a = 0.0
	_style_label(_toast_lbl, 52, Color(0.92, 0.99, 1.0))
	_hud_root.add_child(_toast_lbl)

	# --- BOTTOM-LEFT: Horizontal Sliding Steering Lever (wispy translucent white/gray) ---
	_steer_track = Panel.new()
	_steer_track.anchor_left = 0.0
	_steer_track.anchor_right = 0.0
	_steer_track.anchor_top = 1.0
	_steer_track.anchor_bottom = 1.0
	_steer_track.offset_left = 44
	_steer_track.offset_right = 470
	_steer_track.offset_top = -220
	_steer_track.offset_bottom = -96
	_steer_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_steer_track.add_theme_stylebox_override("panel", _make_glass_style(Color(0.95, 0.97, 0.99, 0.24), Color(1, 1, 1, 0.56), 62, 2))
	_hud_root.add_child(_steer_track)

	var steer_hint := Label.new()
	steer_hint.text = "◀   STEER   ▶"
	steer_hint.set_anchors_preset(Control.PRESET_FULL_RECT)
	steer_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	steer_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(steer_hint, 24, Color(1, 1, 1, 0.55))
	_steer_track.add_child(steer_hint)

	_steer_thumb = Panel.new()
	_steer_thumb.size = Vector2(104, 104)
	_steer_thumb.position = Vector2((426.0 - 104.0) * 0.5, 10.0)
	_steer_thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_steer_thumb.add_theme_stylebox_override("panel", _make_glass_style(Color(1, 1, 1, 0.72), Color(1, 1, 1, 0.96), 52, 3))
	_steer_track.add_child(_steer_thumb)

	# --- BOTTOM-RIGHT: Fast DROP button (always visible) + Unlockable JUMP & DASH ---
	_drop_btn = _make_action_pill("DROP", Vector2(214, 140), Color(0.92, 0.98, 1.0, 0.34), Color(1, 1, 1, 0.72))
	_drop_btn.anchor_left = 1.0
	_drop_btn.anchor_right = 1.0
	_drop_btn.anchor_top = 1.0
	_drop_btn.anchor_bottom = 1.0
	_drop_btn.offset_left = -258
	_drop_btn.offset_right = -44
	_drop_btn.offset_top = -236
	_drop_btn.offset_bottom = -96
	_hud_root.add_child(_drop_btn)

	_jump_btn = _make_action_pill("JUMP", Vector2(170, 106), Color(0.90, 0.99, 0.96, 0.30), Color(1, 1, 1, 0.65))
	_jump_btn.anchor_left = 1.0
	_jump_btn.anchor_right = 1.0
	_jump_btn.anchor_top = 1.0
	_jump_btn.anchor_bottom = 1.0
	_jump_btn.offset_left = -234
	_jump_btn.offset_right = -64
	_jump_btn.offset_top = -362
	_jump_btn.offset_bottom = -256
	_jump_btn.visible = false
	_hud_root.add_child(_jump_btn)

	_dash_btn = _make_action_pill("DASH", Vector2(170, 106), Color(0.84, 0.96, 1.0, 0.32), Color(0.75, 0.98, 1.0, 0.78))
	_dash_btn.anchor_left = 1.0
	_dash_btn.anchor_right = 1.0
	_dash_btn.anchor_top = 1.0
	_dash_btn.anchor_bottom = 1.0
	_dash_btn.offset_left = -428
	_dash_btn.offset_right = -258
	_dash_btn.offset_top = -362
	_dash_btn.offset_bottom = -256
	_dash_btn.visible = false
	_hud_root.add_child(_dash_btn)

	_dash_cd_bar = ProgressBar.new()
	_dash_cd_bar.min_value = 0.0
	_dash_cd_bar.max_value = 1.0
	_dash_cd_bar.value = 1.0
	_dash_cd_bar.show_percentage = false
	_dash_cd_bar.anchor_left = 0.12
	_dash_cd_bar.anchor_right = 0.88
	_dash_cd_bar.anchor_top = 0.80
	_dash_cd_bar.anchor_bottom = 0.90
	_dash_cd_bar.add_theme_stylebox_override("background", _make_glass_style(Color(1, 1, 1, 0.18), Color(1, 1, 1, 0.28), 4, 1))
	_dash_cd_bar.add_theme_stylebox_override("fill", _make_glass_style(Color(0.55, 0.98, 1.0, 0.95), Color(1, 1, 1, 0.9), 4, 1))
	_dash_btn.add_child(_dash_cd_bar)

	_build_title_overlay()
	_build_perk_overlay()
	_build_pause_overlay()

func _make_action_pill(label_text: String, sz: Vector2, bg: Color, border: Color) -> Panel:
	var p := Panel.new()
	p.custom_minimum_size = sz
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", _make_glass_style(bg, border, 38, 2))
	var lbl := Label.new()
	lbl.text = label_text
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(lbl, 34, Color(1, 1, 1, 0.95))
	p.add_child(lbl)
	return p

func _build_title_overlay() -> void:
	_title_overlay = Control.new()
	_title_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_title_overlay)

	var card := PanelContainer.new()
	card.anchor_left = 0.10
	card.anchor_right = 0.90
	card.anchor_top = 0.24
	card.anchor_bottom = 0.72
	card.add_theme_stylebox_override("panel", _make_glass_style(Color(0.96, 0.99, 1.0, 0.30), Color(1, 1, 1, 0.72), 42, 3))
	_title_overlay.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 42)
	margin.add_theme_constant_override("margin_right", 42)
	margin.add_theme_constant_override("margin_top", 56)
	margin.add_theme_constant_override("margin_bottom", 56)
	card.add_child(margin)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 24)
	margin.add_child(vb)

	var title := Label.new()
	title.text = "FALLDASH"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(title, 104, Color(1, 1, 1, 0.98))
	vb.add_child(title)

	var sub := Label.new()
	sub.text = "FRUTIGER AERO · GODOT 4 NATIVE"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(sub, 28, Color(0.90, 0.98, 1.0, 0.92), true)
	vb.add_child(sub)

	var hint := Label.new()
	hint.text = "Slide left to carve · Hold DROP to dive onto downslopes\nSkim water pools · Unlock Jump & Dash via Stage Perks"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(hint, 26, Color(0.96, 0.99, 1.0, 0.88))
	vb.add_child(hint)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 20)
	vb.add_child(spacer)

	var play_btn := Button.new()
	play_btn.text = "PLAY"
	play_btn.custom_minimum_size = Vector2(0, 118)
	play_btn.add_theme_stylebox_override("normal", _make_glass_style(Color(0.22, 0.86, 0.98, 0.82), Color(1, 1, 1, 0.95), 36, 3))
	play_btn.add_theme_stylebox_override("hover", _make_glass_style(Color(0.32, 0.92, 1.0, 0.90), Color(1, 1, 1, 1.0), 36, 3))
	play_btn.add_theme_stylebox_override("pressed", _make_glass_style(Color(0.14, 0.74, 0.92, 0.92), Color(1, 1, 1, 0.95), 36, 3))
	play_btn.add_theme_font_size_override("font_size", 46)
	if _font_bold:
		play_btn.add_theme_font_override("font", _font_bold)
	play_btn.pressed.connect(func() -> void: play_pressed.emit())
	vb.add_child(play_btn)

func _build_perk_overlay() -> void:
	_perk_overlay = Control.new()
	_perk_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_perk_overlay.visible = false
	add_child(_perk_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.05, 0.24, 0.38, 0.42)
	_perk_overlay.add_child(dim)

	var card := PanelContainer.new()
	card.anchor_left = 0.07
	card.anchor_right = 0.93
	card.anchor_top = 0.15
	card.anchor_bottom = 0.86
	card.add_theme_stylebox_override("panel", _make_glass_style(Color(0.95, 0.99, 1.0, 0.34), Color(1, 1, 1, 0.78), 38, 3))
	_perk_overlay.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 36)
	margin.add_theme_constant_override("margin_bottom", 36)
	card.add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 20)
	margin.add_child(vb)

	var hdr := Label.new()
	hdr.text = "STAGE CLEAR!"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(hdr, 64, Color(1, 1, 1, 0.98))
	vb.add_child(hdr)

	_perk_sub_lbl = Label.new()
	_perk_sub_lbl.text = "Choose 1 Perk for the Next Stage"
	_perk_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_perk_sub_lbl, 28, Color(0.90, 0.98, 1.0, 0.92))
	vb.add_child(_perk_sub_lbl)

	_perk_cards_box = VBoxContainer.new()
	_perk_cards_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_perk_cards_box.add_theme_constant_override("separation", 18)
	vb.add_child(_perk_cards_box)

func _build_pause_overlay() -> void:
	_pause_overlay = Control.new()
	_pause_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.visible = false
	add_child(_pause_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.05, 0.22, 0.36, 0.45)
	_pause_overlay.add_child(dim)

	var card := PanelContainer.new()
	card.anchor_left = 0.14
	card.anchor_right = 0.86
	card.anchor_top = 0.32
	card.anchor_bottom = 0.66
	card.add_theme_stylebox_override("panel", _make_glass_style(Color(0.96, 0.99, 1.0, 0.36), Color(1, 1, 1, 0.78), 38, 3))
	_pause_overlay.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 40)
	margin.add_theme_constant_override("margin_bottom", 40)
	card.add_child(margin)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 22)
	margin.add_child(vb)

	var hdr := Label.new()
	hdr.text = "PAUSED"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(hdr, 58)
	vb.add_child(hdr)

	var res_btn := Button.new()
	res_btn.text = "RESUME"
	res_btn.custom_minimum_size = Vector2(0, 96)
	res_btn.add_theme_stylebox_override("normal", _make_glass_style(Color(0.22, 0.86, 0.98, 0.82), Color(1, 1, 1, 0.95), 30, 2))
	res_btn.add_theme_font_size_override("font_size", 36)
	if _font_bold:
		res_btn.add_theme_font_override("font", _font_bold)
	res_btn.pressed.connect(func() -> void: resume_pressed.emit())
	vb.add_child(res_btn)

	var rst_btn := Button.new()
	rst_btn.text = "RESTART RUN"
	rst_btn.custom_minimum_size = Vector2(0, 90)
	rst_btn.add_theme_stylebox_override("normal", _make_glass_style(Color(0.95, 0.98, 1.0, 0.30), Color(1, 1, 1, 0.72), 30, 2))
	rst_btn.add_theme_font_size_override("font_size", 32)
	if _font_bold:
		rst_btn.add_theme_font_override("font", _font_bold)
	rst_btn.pressed.connect(func() -> void: restart_pressed.emit())
	vb.add_child(rst_btn)

func show_title() -> void:
	_is_playing = false
	_hud_root.visible = false
	_title_overlay.visible = true
	_perk_overlay.visible = false
	_pause_overlay.visible = false
	_reset_touches()

func show_gameplay() -> void:
	_is_playing = true
	_hud_root.visible = true
	_title_overlay.visible = false
	_perk_overlay.visible = false
	_pause_overlay.visible = false

func show_pause() -> void:
	_is_playing = false
	_pause_overlay.visible = true
	_reset_touches()

func show_perks(stage_num: int, choices: Array[Dictionary], coins_count: int) -> void:
	_is_playing = false
	_hud_root.visible = false
	_perk_overlay.visible = true
	_reset_touches()
	_perk_sub_lbl.text = "Stage %d Clear · %d Coins · Pick a Perk" % [stage_num, coins_count]

	for ch in _perk_cards_box.get_children():
		ch.queue_free()

	for p in choices:
		var pid: String = str(p["id"])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 175)
		btn.text = "[%s]  %s\n%s" % [str(p["tag"]), str(p["title"]), str(p["desc"])]
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.add_theme_stylebox_override("normal", _make_glass_style(Color(0.95, 0.99, 1.0, 0.36), Color(1, 1, 1, 0.80), 28, 2))
		btn.add_theme_stylebox_override("hover", _make_glass_style(Color(0.75, 0.96, 1.0, 0.56), Color(1, 1, 1, 0.98), 28, 3))
		btn.add_theme_stylebox_override("pressed", _make_glass_style(Color(0.32, 0.88, 0.98, 0.72), Color(1, 1, 1, 1.0), 28, 3))
		btn.add_theme_font_size_override("font_size", 28)
		if _font_bold:
			btn.add_theme_font_override("font", _font_bold)
		btn.pressed.connect(func() -> void: perk_selected.emit(pid))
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

func update_stats(stage_num: int, progress_01: float, speed_kmh: int, coins_count: int, dash_cd_frac: float) -> void:
	_stage_lbl.text = "STAGE %d" % stage_num
	_progress_bar.value = clampf(progress_01 * 100.0, 0.0, 100.0)
	_speed_lbl.text = "%d KM/H" % speed_kmh
	_coins_lbl.text = "%d" % coins_count
	if _has_dash:
		_dash_cd_bar.value = clampf(1.0 - dash_cd_frac, 0.0, 1.0)

func show_toast(msg: String) -> void:
	_toast_lbl.text = msg
	_toast_lbl.modulate.a = 1.0
	_toast_timer = 1.15

func consume_one_shot_inputs() -> void:
	jump_pressed = false
	dash_pressed = false

func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		_toast_lbl.modulate.a = clampf(_toast_timer * 1.4, 0.0, 1.0)

	# Keyboard fallback for desktop testing
	if _is_playing and _steer_touch_idx == -1:
		var kb_steer: float = 0.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			kb_steer -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			kb_steer += 1.0
		steer_value = lerpf(steer_value, kb_steer, minf(1.0, delta * 14.0))
	if _is_playing and _drop_touch_idx == -1:
		drop_held = Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_SHIFT)

	# Update sliding lever thumb visual
	var track_w: float = _steer_track.size.x
	var thumb_w: float = _steer_thumb.size.x
	var travel: float = maxf(1.0, (track_w - thumb_w - 20.0) * 0.5)
	_steer_thumb.position.x = (track_w - thumb_w) * 0.5 + steer_value * travel

func _input(event: InputEvent) -> void:
	if not _is_playing:
		return

	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.keycode == KEY_SPACE and _has_jump:
				jump_pressed = true
				jump_held = true
			elif ke.keycode == KEY_E and _has_dash:
				dash_pressed = true
		elif not ke.pressed and ke.keycode == KEY_SPACE:
			jump_held = false
		return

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
				jump_pressed = true
				jump_held = true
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
