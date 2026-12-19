class_name TutorialPanel
extends Control

## Compact AA Frutiger Aero "HOW TO PLAY" glass modal with a smoothly looping
## 2D CanvasItem animation demonstrating the slope-drop speed-boost mechanic.

signal dismissed
signal bubble_pop_requested(ctrl: Control)

class SlopeDropAnim extends Control:
	var _t: float = 0.0

	func _ready() -> void:
		custom_minimum_size = Vector2(436.0, 196.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t = fmod(_t + delta * 0.44, 1.0)
		queue_redraw()

	func _hill_y(u: float, h: float) -> float:
		var crest: float = exp(-pow((u - 0.34) / 0.21, 2.0)) * (h * 0.56)
		var valley: float = exp(-pow((u - 0.76) / 0.24, 2.0)) * (h * 0.10)
		return h * 0.84 - crest + valley

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 10.0 or h < 10.0:
			return

		# Luminous Frutiger Aero sky-to-aqua backdrop
		draw_rect(Rect2(0.0, 0.0, w, h), Color(0.56, 0.88, 1.00, 0.95), true)
		draw_rect(Rect2(0.0, 0.0, w, h * 0.48), Color(0.84, 0.97, 1.00, 0.52), true)
		# Soft sunlit bokeh bubbles in background
		for b in [[0.14, 0.24, 14.0], [0.84, 0.20, 18.0], [0.74, 0.36, 9.0]]:
			var bp := Vector2(w * b[0], h * b[1])
			draw_circle(bp, b[2], Color(1.0, 1.0, 1.0, 0.22))
			draw_arc(bp, b[2], 0.0, TAU, 18, Color(1.0, 1.0, 1.0, 0.55), 1.6, true)

		# Glossy green Frutiger Aero hill wave
		var pts := PackedVector2Array()
		var ridge := PackedVector2Array()
		var segs: int = 44
		for i in range(segs + 1):
			var u: float = float(i) / float(segs)
			var p := Vector2(u * w, _hill_y(u, h))
			pts.append(p)
			ridge.append(p)
		pts.append(Vector2(w, h))
		pts.append(Vector2(0.0, h))
		draw_colored_polygon(pts, Color(0.24, 0.78, 0.32, 0.96))

		# Glossy sunlit upper-slope highlight ribbon
		var hi_pts := PackedVector2Array()
		for i in range(segs + 1):
			var u: float = float(i) / float(segs)
			hi_pts.append(Vector2(u * w, _hill_y(u, h) + 2.0))
		for i in range(segs, -1, -1):
			var u: float = float(i) / float(segs)
			hi_pts.append(Vector2(u * w, _hill_y(u, h) + 15.0))
		draw_colored_polygon(hi_pts, Color(0.62, 0.98, 0.48, 0.56))
		draw_polyline(ridge, Color(0.92, 1.0, 0.92, 0.95), 3.0, true)

		# Glowing cyan speed-boost chevrons (>>>) along the downhill backside!
		var boost_lit: float = clampf((_t - 0.50) / 0.22, 0.0, 1.0)
		for k in range(4):
			var cu: float = 0.49 + float(k) * 0.088
			var cy: float = _hill_y(cu, h) - 12.0
			var cx: float = cu * w
			var wave: float = 0.38 + 0.62 * boost_lit * (0.55 + 0.45 * sin(_t * TAU * 4.0 - float(k) * 0.85))
			var col := Color(0.74, 1.0, 1.0, clampf(wave, 0.32, 1.0))
			var chev := PackedVector2Array([
				Vector2(cx - 7.0, cy - 10.0),
				Vector2(cx + 6.0, cy - 1.0),
				Vector2(cx - 5.0, cy + 8.0),
			])
			draw_polyline(chev, col, 4.2, true)

		# Droplet motion: crest launch -> HOLD dive -> downhill rocket!
		var du: float = 0.08
		var dy: float = _hill_y(du, h) - 15.0
		var holding: bool = false
		var boosting: bool = false
		if _t < 0.32:
			var p0: float = _t / 0.32
			du = lerpf(0.07, 0.37, p0)
			dy = _hill_y(du, h) - 15.0 - sin(p0 * PI) * 20.0
		elif _t < 0.58:
			var p1: float = (_t - 0.32) / 0.26
			du = lerpf(0.37, 0.57, p1)
			var arc_y: float = lerpf(_hill_y(0.37, h) - 34.0, _hill_y(0.57, h) - 14.0, p1 * p1)
			dy = arc_y
			holding = true
		else:
			var p2: float = (_t - 0.58) / 0.42
			du = lerpf(0.57, 0.94, pow(p2, 0.78))
			dy = _hill_y(du, h) - 14.0
			boosting = true

		var dpos := Vector2(du * w, dy)

		# Animated HOLD pulse ring + crisp badge right at the dive sweet spot!
		if holding:
			var pulse: float = fmod(_t * 6.5, 1.0)
			draw_arc(dpos, 18.0 + pulse * 24.0, 0.0, TAU, 28, Color(0.82, 0.99, 1.0, (1.0 - pulse) * 0.95), 3.4, true)
			draw_circle(dpos, 17.0, Color(0.10, 0.76, 1.0, 0.26))
			var fnt: Font = ThemeDB.fallback_font
			if fnt:
				draw_string(fnt, dpos + Vector2(-24.0, -26.0), "HOLD!", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.04, 0.24, 0.46, 0.98))

		# Speed streaks behind droplet during downhill boost!
		if boosting:
			for s in range(3):
				var off_y: float = float(s - 1) * 7.5
				draw_line(dpos + Vector2(-18.0, off_y - 3.0), dpos + Vector2(-50.0 - float(s) * 9.0, off_y - 10.0), Color(0.84, 1.0, 1.0, 0.85), 3.0, true)

		# Glossy translucent blue water droplet + tiny orange Gary fish inside!
		var rad: float = 17.0
		draw_circle(dpos + Vector2(0.0, 4.0), rad * 0.95, Color(0.04, 0.28, 0.48, 0.26))
		draw_circle(dpos, rad, Color(0.24, 0.80, 1.0, 0.88))
		draw_circle(dpos + Vector2(1.5, 1.0), rad * 0.40, Color(1.0, 0.56, 0.14, 0.96))
		draw_circle(dpos + Vector2(6.5, -1.5), 2.4, Color(0.06, 0.08, 0.12, 0.95))
		draw_circle(dpos + Vector2(-5.5, -6.5), rad * 0.34, Color(1.0, 1.0, 1.0, 0.88))
		draw_arc(dpos, rad, 0.0, TAU, 26, Color(1.0, 1.0, 1.0, 0.96), 2.5, true)

		# Crisp rounded glass frame border
		draw_rect(Rect2(1.5, 1.5, w - 3.0, h - 3.0), Color(1.0, 1.0, 1.0, 0.90), false, 3.0)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()


func _make_tex_box(tex_path: String, m_h: float = 34.0, m_v: float = 34.0, pad_h: float = 20.0, pad_v: float = 16.0) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = load(tex_path)
	sb.texture_margin_left = m_h
	sb.texture_margin_right = m_h
	sb.texture_margin_top = m_v
	sb.texture_margin_bottom = m_v
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.18, 0.36, 0.62)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(492.0, 0.0)
	card.add_theme_stylebox_override("panel", _make_tex_box("res://assets/ui/panel_glass_9p.png", 44.0, 44.0, 24.0, 24.0))
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	card.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(hdr)

	var sp := Control.new()
	sp.custom_minimum_size = Vector2(52.0, 52.0)
	hdr.add_child(sp)

	var title := Label.new()
	title.text = "HOW TO PLAY"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.04, 0.22, 0.42))
	title.add_theme_color_override("font_shadow_color", Color(1.0, 1.0, 1.0, 0.78))
	title.add_theme_constant_override("shadow_offset_y", 2)
	hdr.add_child(title)

	var x_btn := Button.new()
	x_btn.text = "×"
	x_btn.custom_minimum_size = Vector2(52.0, 52.0)
	var xst := StyleBoxTexture.new()
	xst.texture = load("res://assets/ui/btn_bubble_orb.png")
	var xst_p := StyleBoxTexture.new()
	xst_p.texture = load("res://assets/ui/btn_bubble_orb_pressed.png")
	x_btn.add_theme_stylebox_override("normal", xst)
	x_btn.add_theme_stylebox_override("hover", xst)
	x_btn.add_theme_stylebox_override("pressed", xst_p)
	x_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	x_btn.add_theme_font_size_override("font_size", 28)
	x_btn.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	x_btn.add_theme_color_override("font_outline_color", Color(0.03, 0.30, 0.56, 0.85))
	x_btn.add_theme_constant_override("outline_size", 4)
	x_btn.pressed.connect(func() -> void:
		bubble_pop_requested.emit(x_btn)
		visible = false
		dismissed.emit()
	)
	hdr.add_child(x_btn)

	var anim_wrap := PanelContainer.new()
	var aw_st := StyleBoxFlat.new()
	aw_st.bg_color = Color(0.86, 0.97, 1.0, 0.55)
	aw_st.border_color = Color(1.0, 1.0, 1.0, 0.92)
	aw_st.set_border_width_all(3)
	aw_st.set_corner_radius_all(18)
	aw_st.set_content_margin_all(4)
	anim_wrap.add_theme_stylebox_override("panel", aw_st)
	anim_wrap.add_child(SlopeDropAnim.new())
	vb.add_child(anim_wrap)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 10)
	vb.add_child(cols)

	var items := [
		["TILT", "Steer left
& right"],
		["HOLD", "Drop into
slopes"],
		["SWIPE UP", "Hydro dash
burst"],
	]
	for it in items:
		var box := PanelContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bst := StyleBoxFlat.new()
		bst.bg_color = Color(0.04, 0.34, 0.62, 0.48)
		bst.border_color = Color(0.86, 0.98, 1.0, 0.78)
		bst.set_border_width_all(2)
		bst.set_corner_radius_all(16)
		bst.set_content_margin_all(10)
		box.add_theme_stylebox_override("panel", bst)
		cols.add_child(box)

		var cv := VBoxContainer.new()
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		cv.add_theme_constant_override("separation", 4)
		box.add_child(cv)

		var h_lbl := Label.new()
		h_lbl.text = it[0]
		h_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		h_lbl.add_theme_font_size_override("font_size", 18)
		h_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
		h_lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.22, 0.44, 0.85))
		h_lbl.add_theme_constant_override("outline_size", 4)
		cv.add_child(h_lbl)

		var s_lbl := Label.new()
		s_lbl.text = it[1]
		s_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s_lbl.add_theme_font_size_override("font_size", 15)
		s_lbl.add_theme_color_override("font_color", Color(0.92, 0.99, 1.0))
		cv.add_child(s_lbl)

	var ok_btn := Button.new()
	ok_btn.text = "GOT IT!"
	ok_btn.custom_minimum_size = Vector2(0.0, 68.0)
	ok_btn.add_theme_font_size_override("font_size", 26)
	ok_btn.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	ok_btn.add_theme_color_override("font_outline_color", Color(0.02, 0.30, 0.22, 0.88))
	ok_btn.add_theme_constant_override("outline_size", 5)
	var st_n := _make_tex_box("res://assets/ui/btn_emerald_9p.png", 38.0, 18.0, 22.0, 10.0)
	var st_p := _make_tex_box("res://assets/ui/btn_emerald_pressed_9p.png", 38.0, 18.0, 22.0, 10.0)
	ok_btn.add_theme_stylebox_override("normal", st_n)
	ok_btn.add_theme_stylebox_override("hover", st_n)
	ok_btn.add_theme_stylebox_override("pressed", st_p)
	ok_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	ok_btn.pressed.connect(func() -> void:
		bubble_pop_requested.emit(ok_btn)
		visible = false
		dismissed.emit()
	)
	vb.add_child(ok_btn)
