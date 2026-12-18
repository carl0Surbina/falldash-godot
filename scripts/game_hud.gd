class_name GameHUD
extends CanvasLayer

signal play_pressed
signal pause_pressed
signal resume_pressed
signal restart_pressed
signal perk_selected(perk_id: String)
signal music_toggled(enabled: bool)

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
var _gameover_overlay: Control

var _stage_lbl: Label
var _hearts_lbl: Label
var _speed_lbl: Label
var _coins_lbl: Label
var _progress_bar: ProgressBar
var _toast_lbl: Label
var _toast_timer: float = 0.0
var _biome_banner: Label
var _biome_banner_timer: float = 0.0
var _music_btn: Button
var _music_on: bool = true
var _gameover_sub: Label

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

func _make_wispy_style(bg_alpha: float, border_alpha: float, radius: int = 44, border_w: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.96, 0.98, 1.0, bg_alpha)
	sb.border_color = Color(1.0, 1.0, 1.0, border_alpha)
	sb.border_width_left = border_w
	sb.border_width_right = border_w
	sb.border_width_top = border_w
	sb.border_width_bottom = border_w
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	return sb

func _style_label(lbl: Label, size: int, color: Color = Color(1, 1, 1, 0.94), mono: bool = false) -> void:
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.14, 0.28, 0.45))
	lbl.add_theme_constant_override("shadow_offset_x", 0)
	lbl.add_theme_constant_override("shadow_offset_y", 2)
	if mono and _font_mono:
		lbl.add_theme_font_override("font", _font_mono)
	elif _font_bold:
		lbl.add_theme_font_override("font", _font_bold)

func _build_ui() -> void:
	_hud_root = Control.new()
	_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud_root)

	# --- TOP WISPY HAIRLINE HUD WITH 3 TRANSLUCENT HEARTS ---
	var top_wrap := VBoxContainer.new()
	top_wrap.anchor_left = 0.0
	top_wrap.anchor_right = 1.0
	top_wrap.offset_left = 44
	top_wrap.offset_right = -44
	top_wrap.offset_top = 48
	top_wrap.offset_bottom = 140
	top_wrap.add_theme_constant_override("separation", 8)
	top_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(top_wrap)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 18)
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_wrap.add_child(top_row)

	_stage_lbl = Label.new()
	_stage_lbl.text = "STAGE 01"
	_style_label(_stage_lbl, 28, Color(1.0, 1.0, 1.0, 0.94))
	top_row.add_child(_stage_lbl)

	# Wispy translucent 3-heart indicator (Avatar frosted white aesthetic)
	_hearts_lbl = Label.new()
	_hearts_lbl.text = "♥ ♥ ♥"
	_hearts_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(_hearts_lbl, 30, Color(1.0, 1.0, 1.0, 0.92))
	top_row.add_child(_hearts_lbl)

	_coins_lbl = Label.new()
	_coins_lbl.text = "○ 0"
	_style_label(_coins_lbl, 26, Color(0.95, 0.99, 1.0, 0.92), true)
	top_row.add_child(_coins_lbl)

	_speed_lbl = Label.new()
	_speed_lbl.text = "120 KM/H"
	_style_label(_speed_lbl, 26, Color(1.0, 1.0, 1.0, 0.96), true)
	top_row.add_child(_speed_lbl)

	var pause_btn := Button.new()
	pause_btn.text = "II"
	pause_btn.custom_minimum_size = Vector2(64, 54)
	pause_btn.add_theme_stylebox_override("normal", _make_wispy_style(0.10, 0.48, 27, 1))
	pause_btn.add_theme_stylebox_override("pressed", _make_wispy_style(0.24, 0.80, 27, 1))
	pause_btn.add_theme_font_size_override("font_size", 22)
	if _font_bold:
		pause_btn.add_theme_font_override("font", _font_bold)
	pause_btn.pressed.connect(func() -> void: pause_pressed.emit())
	top_row.add_child(pause_btn)

	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = 100.0
	_progress_bar.value = 0.0
	_progress_bar.show_percentage = false
	_progress_bar.custom_minimum_size = Vector2(0, 5)
	_progress_bar.add_theme_stylebox_override("background", _make_wispy_style(0.18, 0.30, 3, 0))
	var pb_fill := StyleBoxFlat.new()
	pb_fill.bg_color = Color(0.88, 0.99, 1.0, 0.92)
	pb_fill.corner_radius_top_left = 3
	pb_fill.corner_radius_top_right = 3
	pb_fill.corner_radius_bottom_left = 3
	pb_fill.corner_radius_bottom_right = 3
	_progress_bar.add_theme_stylebox_override("fill", pb_fill)
	top_wrap.add_child(_progress_bar)

	_toast_lbl = Label.new()
	_toast_lbl.anchor_left = 0.1
	_toast_lbl.anchor_right = 0.9
	_toast_lbl.anchor_top = 0.14
	_toast_lbl.anchor_bottom = 0.20
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_lbl.text = ""
	_toast_lbl.modulate.a = 0.0
	_style_label(_toast_lbl, 46, Color(0.96, 1.0, 1.0, 0.95))
	_hud_root.add_child(_toast_lbl)

	# --- BOTTOM-LEFT: Wispy Horizontal Steering Lever ---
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
	_steer_track.add_theme_stylebox_override("panel", _make_wispy_style(0.09, 0.45, 47, 1))
	_hud_root.add_child(_steer_track)

	var center_line := ColorRect.new()
	center_line.color = Color(1.0, 1.0, 1.0, 0.34)
	center_line.anchor_left = 0.12
	center_line.anchor_right = 0.88
	center_line.anchor_top = 0.5
	center_line.anchor_bottom = 0.5
	center_line.offset_top = -1
	center_line.offset_bottom = 1
	center_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_steer_track.add_child(center_line)

	_steer_thumb = Panel.new()
	_steer_thumb.size = Vector2(76, 76)
	_steer_thumb.position = Vector2((420.0 - 76.0) * 0.5, 9.0)
	_steer_thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_steer_thumb.add_theme_stylebox_override("panel", _make_wispy_style(0.32, 0.86, 38, 2))
	_steer_track.add_child(_steer_thumb)

	# --- BOTTOM-RIGHT: Wispy Frosted Hairline DROP button + Unlockable JUMP & DASH ---
	_drop_btn = _make_action_ring("DROP", Vector2(168, 168), 84)
	_drop_btn.anchor_left = 1.0
	_drop_btn.anchor_right = 1.0
	_drop_btn.anchor_top = 1.0
	_drop_btn.anchor_bottom = 1.0
	_drop_btn.offset_left = -222
	_drop_btn.offset_right = -54
	_drop_btn.offset_top = -346
	_drop_btn.offset_bottom = -178
	_hud_root.add_child(_drop_btn)

	_jump_btn = _make_action_ring("JUMP", Vector2(124, 124), 62)
	_jump_btn.anchor_left = 1.0
	_jump_btn.anchor_right = 1.0
	_jump_btn.anchor_top = 1.0
	_jump_btn.anchor_bottom = 1.0
	_jump_btn.offset_left = -200
	_jump_btn.offset_right = -76
	_jump_btn.offset_top = -496
	_jump_btn.offset_bottom = -372
	_jump_btn.visible = false
	_hud_root.add_child(_jump_btn)

	_dash_btn = _make_action_ring("DASH", Vector2(124, 124), 62)
	_dash_btn.anchor_left = 1.0
	_dash_btn.anchor_right = 1.0
	_dash_btn.anchor_top = 1.0
	_dash_btn.anchor_bottom = 1.0
	_dash_btn.offset_left = -356
	_dash_btn.offset_right = -232
	_dash_btn.offset_top = -440
	_dash_btn.offset_bottom = -316
	_dash_btn.visible = false
	_hud_root.add_child(_dash_btn)

	_dash_cd_bar = ProgressBar.new()
	_dash_cd_bar.min_value = 0.0
	_dash_cd_bar.max_value = 1.0
	_dash_cd_bar.value = 1.0
	_dash_cd_bar.show_percentage = false
	_dash_cd_bar.anchor_left = 0.18
	_dash_cd_bar.anchor_right = 0.82
	_dash_cd_bar.anchor_top = 0.78
	_dash_cd_bar.anchor_bottom = 0.84
	_dash_cd_bar.add_theme_stylebox_override("background", _make_wispy_style(0.16, 0.25, 3, 0))
	_dash_cd_bar.add_theme_stylebox_override("fill", _make_wispy_style(0.85, 0.9, 3, 0))
	_dash_btn.add_child(_dash_cd_bar)

	# Wispy Biome Transition Banner
	_biome_banner = Label.new()
	_biome_banner.anchor_left = 0.08
	_biome_banner.anchor_right = 0.92
	_biome_banner.anchor_top = 0.16
	_biome_banner.anchor_bottom = 0.24
	_biome_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_biome_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_biome_banner.modulate.a = 0.0
	_biome_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label(_biome_banner, 42, Color(1.0, 1.0, 1.0, 0.96))
	_hud_root.add_child(_biome_banner)

	_build_title_overlay()
	_build_perk_overlay()
	_build_pause_overlay()
	_build_gameover_overlay()

func _make_action_ring(label_text: String, sz: Vector2, rad: int) -> Panel:
	var p := Panel.new()
	p.custom_minimum_size = sz
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", _make_wispy_style(0.11, 0.62, rad, 2))
	var lbl := Label.new()
	lbl.text = label_text
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(lbl, 30, Color(1, 1, 1, 0.92))
	p.add_child(lbl)
	return p

func _build_title_overlay() -> void:
	_title_overlay = Control.new()
	_title_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_title_overlay)

	var card := PanelContainer.new()
	card.anchor_left = 0.10
	card.anchor_right = 0.90
	card.anchor_top = 0.25
	card.anchor_bottom = 0.70
	card.add_theme_stylebox_override("panel", _make_wispy_style(0.14, 0.58, 36, 2))
	_title_overlay.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 42)
	margin.add_theme_constant_override("margin_right", 42)
	margin.add_theme_constant_override("margin_top", 50)
	margin.add_theme_constant_override("margin_bottom", 50)
	card.add_child(margin)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 22)
	margin.add_child(vb)

	var title := Label.new()
	title.text = "FALLDASH"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(title, 102, Color(1, 1, 1, 0.98))
	vb.add_child(title)

	var sub := Label.new()
	sub.text = "FRUTIGER AERO · GODOT 4"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(sub, 26, Color(0.92, 0.98, 1.0, 0.90), true)
	vb.add_child(sub)

	var play_btn := Button.new()
	play_btn.text = "PLAY"
	play_btn.custom_minimum_size = Vector2(0, 110)
	play_btn.add_theme_stylebox_override("normal", _make_wispy_style(0.24, 0.85, 55, 2))
	play_btn.add_theme_stylebox_override("pressed", _make_wispy_style(0.42, 1.0, 55, 2))
	play_btn.add_theme_font_size_override("font_size", 42)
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
	dim.color = Color(0.04, 0.22, 0.40, 0.36)
	_perk_overlay.add_child(dim)

	var card := PanelContainer.new()
	card.anchor_left = 0.08
	card.anchor_right = 0.92
	card.anchor_top = 0.16
	card.anchor_bottom = 0.85
	card.add_theme_stylebox_override("panel", _make_wispy_style(0.16, 0.62, 34, 2))
	_perk_overlay.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 36)
	margin.add_theme_constant_override("margin_bottom", 36)
	card.add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 18)
	margin.add_child(vb)

	var hdr := Label.new()
	hdr.text = "STAGE CLEAR"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(hdr, 60, Color(1, 1, 1, 0.98))
	vb.add_child(hdr)

	_perk_sub_lbl = Label.new()
	_perk_sub_lbl.text = "Choose 1 Perk"
	_perk_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_perk_sub_lbl, 26, Color(0.92, 0.98, 1.0, 0.92))
	vb.add_child(_perk_sub_lbl)

	_perk_cards_box = VBoxContainer.new()
	_perk_cards_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_perk_cards_box.add_theme_constant_override("separation", 16)
	vb.add_child(_perk_cards_box)

func _build_pause_overlay() -> void:
	_pause_overlay = Control.new()
	_pause_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.visible = false
	add_child(_pause_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.04, 0.20, 0.36, 0.40)
	_pause_overlay.add_child(dim)

	var card := PanelContainer.new()
	card.anchor_left = 0.14
	card.anchor_right = 0.86
	card.anchor_top = 0.27
	card.anchor_bottom = 0.71
	card.add_theme_stylebox_override("panel", _make_wispy_style(0.16, 0.62, 34, 2))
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
	_style_label(hdr, 54)
	vb.add_child(hdr)

	var res_btn := Button.new()
	res_btn.text = "RESUME"
	res_btn.custom_minimum_size = Vector2(0, 90)
	res_btn.add_theme_stylebox_override("normal", _make_wispy_style(0.24, 0.85, 45, 2))
	res_btn.add_theme_font_size_override("font_size", 34)
	if _font_bold:
		res_btn.add_theme_font_override("font", _font_bold)
	res_btn.pressed.connect(func() -> void: resume_pressed.emit())
	vb.add_child(res_btn)

	_music_btn = Button.new()
	_music_btn.text = "MUSIC: ON"
	_music_btn.custom_minimum_size = Vector2(0, 82)
	_music_btn.add_theme_stylebox_override("normal", _make_wispy_style(0.16, 0.68, 41, 1))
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
	rst_btn.add_theme_stylebox_override("normal", _make_wispy_style(0.12, 0.58, 42, 1))
	rst_btn.add_theme_font_size_override("font_size", 30)
	if _font_bold:
		rst_btn.add_theme_font_override("font", _font_bold)
	rst_btn.pressed.connect(func() -> void: restart_pressed.emit())
	vb.add_child(rst_btn)

func _build_gameover_overlay() -> void:
	_gameover_overlay = Control.new()
	_gameover_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_gameover_overlay.visible = false
	add_child(_gameover_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.04, 0.18, 0.34, 0.44)
	_gameover_overlay.add_child(dim)

	var card := PanelContainer.new()
	card.anchor_left = 0.12
	card.anchor_right = 0.88
	card.anchor_top = 0.32
	card.anchor_bottom = 0.66
	card.add_theme_stylebox_override("panel", _make_wispy_style(0.16, 0.65, 34, 2))
	_gameover_overlay.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 38)
	margin.add_theme_constant_override("margin_bottom", 38)
	card.add_child(margin)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 20)
	margin.add_child(vb)

	var hdr := Label.new()
	hdr.text = "RUN OVER"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(hdr, 60)
	vb.add_child(hdr)

	_gameover_sub = Label.new()
	_gameover_sub.text = "Stage 1 · 0 Bubbles"
	_gameover_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_gameover_sub, 28, Color(0.92, 0.98, 1.0, 0.92), true)
	vb.add_child(_gameover_sub)

	var retry_btn := Button.new()
	retry_btn.text = "RETRY"
	retry_btn.custom_minimum_size = Vector2(0, 96)
	retry_btn.add_theme_stylebox_override("normal", _make_wispy_style(0.26, 0.88, 48, 2))
	retry_btn.add_theme_font_size_override("font_size", 38)
	if _font_bold:
		retry_btn.add_theme_font_override("font", _font_bold)
	retry_btn.pressed.connect(func() -> void: restart_pressed.emit())
	vb.add_child(retry_btn)

func show_title() -> void:
	_is_playing = false
	_hud_root.visible = false
	_title_overlay.visible = true
	_perk_overlay.visible = false
	_pause_overlay.visible = false
	_gameover_overlay.visible = false
	_reset_touches()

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
	_pause_overlay.visible = true
	_reset_touches()

func show_gameover(stage_num: int, bubbles: int) -> void:
	_is_playing = false
	_hud_root.visible = false
	_gameover_overlay.visible = true
	_gameover_sub.text = "Stage %d · %d Bubbles Popped" % [stage_num, bubbles]
	_reset_touches()

func show_perks(stage_num: int, choices: Array[Dictionary], coins_count: int) -> void:
	_is_playing = false
	_hud_root.visible = false
	_perk_overlay.visible = true
	_reset_touches()
	_perk_sub_lbl.text = "Zone %d Milestone · %d Bubbles · Pick a Perk" % [stage_num, coins_count]

	for ch in _perk_cards_box.get_children():
		ch.queue_free()

	for p in choices:
		var pid: String = str(p["id"])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 170)
		btn.text = "[%s]  %s\n%s" % [str(p["tag"]), str(p["title"]), str(p["desc"])]
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.add_theme_stylebox_override("normal", _make_wispy_style(0.18, 0.65, 26, 2))
		btn.add_theme_stylebox_override("pressed", _make_wispy_style(0.36, 0.95, 26, 2))
		btn.add_theme_font_size_override("font_size", 27)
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

func update_hearts(hp: int, max_hp: int = 3) -> void:
	var s: String = ""
	for i in range(max_hp):
		if i > 0:
			s += " "
		s += "♥" if i < hp else "♡"
	_hearts_lbl.text = s

func update_stats(stage_num: int, progress_01: float, speed_kmh: int, coins_count: int, dash_cd_frac: float, biome_name: String = "") -> void:
	if biome_name != "":
		_stage_lbl.text = "ZONE %02d · %s" % [stage_num, biome_name]
	else:
		_stage_lbl.text = "ZONE %02d" % stage_num
	_progress_bar.value = clampf(progress_01 * 100.0, 0.0, 100.0)
	_speed_lbl.text = "%d KM/H" % speed_kmh
	_coins_lbl.text = "○ %d" % coins_count
	if _has_dash:
		_dash_cd_bar.value = clampf(1.0 - dash_cd_frac, 0.0, 1.0)

func show_toast(msg: String) -> void:
	_toast_lbl.text = msg
	_toast_lbl.modulate.a = 1.0
	_toast_timer = 1.15

func show_biome_banner(biome_name: String) -> void:
	if _biome_banner:
		_biome_banner.text = biome_name
		_biome_banner_timer = 3.2

func consume_one_shot_inputs() -> void:
	jump_pressed = false
	dash_pressed = false

func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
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
		drop_held = Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_SHIFT)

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
