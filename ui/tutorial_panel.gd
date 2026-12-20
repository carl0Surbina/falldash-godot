class_name TutorialPanel
extends Control

## Compact AA Frutiger Aero "HOW TO PLAY" glass modal + reusable SlopeDropAnim
## used on both the How-To-Play modal and the v0.14.0 Map Loading Screen.
## Accurately demonstrates Haste/DROP downhill slope-angle matching physics!

signal dismissed
signal bubble_pop_requested(ctrl: Control)

class SlopeDropAnim extends Control:
	var _t: float = 0.0
	var freeze_t: float = -1.0 # For deterministic screenshot verification

	func _ready() -> void:
		custom_minimum_size = Vector2(448.0, 214.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		if freeze_t >= 0.0:
			_t = freeze_t
		else:
			_t = fmod(_t + delta * 0.34, 1.0)
		queue_redraw()

	func _hill_y(u: float, h: float) -> float:
		# Left crest at u=0.22 -> long steep downhill slope u=0.26..0.68 -> gentle uphill at u=0.84
		var crest1: float = exp(-pow((u - 0.22) / 0.16, 2.0)) * (h * 0.50)
		var valley: float = exp(-pow((u - 0.68) / 0.18, 2.0)) * (h * 0.10)
		var crest2: float = exp(-pow((u - 0.94) / 0.14, 2.0)) * (h * 0.34)
		return h * 0.80 - crest1 + valley - crest2

	func _hill_slope(u: float, w: float, h: float) -> float:
		var du: float = 0.008
		var dy: float = _hill_y(minf(1.0, u + du), h) - _hill_y(maxf(0.0, u - du), h)
		return dy / (2.0 * du * w)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 10.0 or h < 10.0:
			return

		var fnt: Font = ThemeDB.fallback_font

		# Luminous Frutiger Aero sky-to-aqua backdrop
		draw_rect(Rect2(0.0, 0.0, w, h), Color(0.46, 0.84, 1.00, 0.96), true)
		draw_rect(Rect2(0.0, 0.0, w, h * 0.46), Color(0.84, 0.97, 1.00, 0.55), true)
		for b in [[0.12, 0.20, 14.0], [0.88, 0.18, 17.0], [0.76, 0.32, 9.0]]:
			var bp := Vector2(w * b[0], h * b[1])
			draw_circle(bp, b[2], Color(1.0, 1.0, 1.0, 0.22))
			draw_arc(bp, b[2], 0.0, TAU, 18, Color(1.0, 1.0, 1.0, 0.55), 1.5, true)

		# Glossy green Frutiger Aero hill wave
		var pts := PackedVector2Array()
		var ridge := PackedVector2Array()
		var segs: int = 56
		for i in range(segs + 1):
			var u: float = float(i) / float(segs)
			var p := Vector2(u * w, _hill_y(u, h))
			pts.append(p)
			ridge.append(p)
		pts.append(Vector2(w, h))
		pts.append(Vector2(0.0, h))
		draw_colored_polygon(pts, Color(0.18, 0.68, 0.30, 0.96))

		# Highlight the DOWNHILL landing sweet spot (u = 0.30 .. 0.60) in glowing emerald-aqua
		var good_pts := PackedVector2Array()
		for i in range(18):
			var u: float = lerpf(0.30, 0.60, float(i) / 17.0)
			good_pts.append(Vector2(u * w, _hill_y(u, h)))
		draw_polyline(good_pts, Color(0.35, 1.0, 0.86, 0.98), 6.0, true)

		# Highlight the UPHILL penalty face (u = 0.78 .. 0.96) in warm coral-red
		var bad_pts := PackedVector2Array()
		for i in range(12):
			var u: float = lerpf(0.78, 0.96, float(i) / 11.0)
			bad_pts.append(Vector2(u * w, _hill_y(u, h)))
		draw_polyline(bad_pts, Color(1.0, 0.38, 0.28, 0.92), 5.0, true)

		# Crisp sunlit ridge outline
		draw_polyline(ridge, Color(0.94, 1.0, 0.96, 0.88), 2.2, true)

		# Clear zone labels
		if fnt:
			draw_string(fnt, Vector2(w * 0.33, _hill_y(0.45, h) + 28.0), "DOWNHILL ✓", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.86, 1.0, 0.95, 0.96))
			draw_string(fnt, Vector2(w * 0.77, _hill_y(0.86, h) + 24.0), "UPHILL ✗", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.86, 0.82, 0.95))

		# Dashed dotted arc showing the bad floaty trajectory (NOT holding DROP -> slams uphill!)
		for k in range(10):
			var fu: float = lerpf(0.24, 0.82, float(k) / 9.0)
			var fy: float = lerpf(_hill_y(0.22, h) - 18.0, _hill_y(0.82, h) - 10.0, float(k) / 9.0) - sin(float(k) / 9.0 * PI) * 44.0
			draw_circle(Vector2(fu * w, fy), 2.2, Color(1.0, 0.45, 0.35, 0.48))

		# Accurate Haste/DROP motion cycle:
		# 0.00..0.24: Glide up & launch off crest
		# 0.24..0.52: Airborne over downhill -> HOLD DROP dives parallel to slope!
		# 0.52..0.88: PERFECT! slope-matched landing -> gold/aqua speed surge down the valley!
		# 0.88..1.00: Brief breath before loop
		var du: float = 0.06
		var dy: float = _hill_y(du, h) - 14.0
		var holding: bool = false
		var perfect_land: bool = false
		var boosting: bool = false
		var tangent_angle: float = 0.0

		if _t < 0.24:
			var p0: float = _t / 0.24
			du = lerpf(0.05, 0.26, p0)
			var launch_arc: float = sin(maxf(0.0, (p0 - 0.55) / 0.45) * PI * 0.5) * 26.0
			dy = _hill_y(du, h) - 14.0 - launch_arc
		elif _t < 0.52:
			var p1: float = (_t - 0.24) / 0.28
			du = lerpf(0.26, 0.47, p1)
			var start_y: float = _hill_y(0.26, h) - 40.0
			var end_y: float = _hill_y(0.47, h) - 14.0
			# Curved dive matching the downhill slope tangent!
			dy = lerpf(start_y, end_y, pow(p1, 1.55))
			holding = true
			tangent_angle = atan(_hill_slope(0.45, w, h))
		else:
			var p2: float = clampf((_t - 0.52) / 0.38, 0.0, 1.0)
			du = lerpf(0.47, 0.90, pow(p2, 0.72))
			dy = _hill_y(du, h) - 14.0
			boosting = true
			perfect_land = p2 < 0.45

		var dpos := Vector2(du * w, dy)

		# Glowing speed chevrons along downhill when boosting
		var boost_lit: float = clampf((_t - 0.50) / 0.16, 0.0, 1.0)
		for k in range(4):
			var cu: float = 0.46 + float(k) * 0.072
			var cy: float = _hill_y(cu, h) - 13.0
			var cx: float = cu * w
			var wave: float = 0.30 + 0.70 * boost_lit * (0.55 + 0.45 * sin(_t * TAU * 5.0 - float(k) * 0.9))
			var col := Color(1.0, 0.96, 0.54, clampf(wave, 0.25, 1.0)) if boost_lit > 0.2 else Color(0.76, 1.0, 1.0, 0.38)
			var chev := PackedVector2Array([
				Vector2(cx - 6.0, cy - 8.0),
				Vector2(cx + 6.0, cy + 1.0),
				Vector2(cx - 5.0, cy + 8.0),
			])
			draw_polyline(chev, col, 3.6, true)

		# During HOLD DROP: show parallel alignment tangent line & pulsing DROP ring!
		if holding:
			var dir := Vector2(cos(tangent_angle), sin(tangent_angle))
			draw_line(dpos - dir * 28.0, dpos + dir * 34.0, Color(1.0, 0.94, 0.42, 0.92), 3.0, true)
			var pulse: float = fmod(_t * 7.0, 1.0)
			draw_arc(dpos, 17.0 + pulse * 22.0, 0.0, TAU, 28, Color(0.65, 1.0, 0.96, (1.0 - pulse) * 0.95), 3.2, true)
			# Mini DROP button badge at top-left
			draw_circle(Vector2(44.0, 34.0), 22.0, Color(0.06, 0.54, 0.92, 0.90))
			draw_arc(Vector2(44.0, 34.0), 22.0, 0.0, TAU, 24, Color(1.0, 1.0, 1.0, 0.95), 2.4, true)
			if fnt:
				draw_string(fnt, Vector2(26.0, 39.0), "DROP", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 1.0, 1.0, 0.98))
				draw_string(fnt, dpos + Vector2(-46.0, -24.0), "HOLD DROP!", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.04, 0.24, 0.46, 0.98))

		# PERFECT! burst ring & speed streaks on clean slope-matched landing!
		if perfect_land:
			var lp: float = clampf((_t - 0.52) / 0.17, 0.0, 1.0)
			var lpos := Vector2(0.47 * w, _hill_y(0.47, h) - 10.0)
			draw_arc(lpos, 12.0 + lp * 36.0, 0.0, TAU, 28, Color(1.0, 0.94, 0.36, (1.0 - lp) * 0.95), 3.6, true)
			if fnt:
				draw_string(fnt, lpos + Vector2(-48.0, -26.0 - lp * 14.0), "PERFECT! +SPEED", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.98, 0.94, 0.36, 1.0 - lp * 0.35))

		if boosting:
			for s in range(3):
				var off_y: float = float(s - 1) * 6.5
				draw_line(dpos + Vector2(-16.0, off_y - 2.0), dpos + Vector2(-54.0 - float(s) * 10.0, off_y - 8.0), Color(0.82, 1.0, 0.98, 0.88), 3.0, true)

		# Glossy translucent blue water droplet + tiny orange Gary fish inside!
		var rad: float = 16.0
		var glow_col: Color = Color(1.0, 0.92, 0.38, 0.55) if (holding or perfect_land) else Color(0.04, 0.28, 0.48, 0.26)
		draw_circle(dpos + Vector2(0.0, 3.0), rad * 1.12, glow_col)
		draw_circle(dpos, rad, Color(0.22, 0.80, 1.0, 0.90))
		draw_circle(dpos + Vector2(1.5, 1.0), rad * 0.40, Color(1.0, 0.56, 0.14, 0.96))
		draw_circle(dpos + Vector2(6.0, -1.5), 2.3, Color(0.06, 0.08, 0.12, 0.95))
		draw_circle(dpos + Vector2(-5.0, -6.0), rad * 0.32, Color(1.0, 1.0, 1.0, 0.88))
		draw_arc(dpos, rad, 0.0, TAU, 26, Color(1.0, 1.0, 1.0, 0.96), 2.4, true)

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
	vb.add_theme_constant_override("separation", 14)
	card.add_child(vb)

	var title := Label.new()
	title.text = "HOW TO PLAY"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color(0.04, 0.32, 0.56))
	vb.add_child(title)

	var anim := SlopeDropAnim.new()
	anim.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(anim)

	var desc := Label.new()
	desc.text = "Hold DROP over downhill slopes so your dive matches the slope angle for a PERFECT! speed boost. Avoid landing flat on uphill faces!"
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.add_theme_font_size_override("font_size", 18)
	desc.add_theme_color_override("font_color", Color(0.05, 0.24, 0.42))
	vb.add_child(desc)

	var btn := Button.new()
	btn.text = "GOT IT!"
	btn.custom_minimum_size = Vector2(220.0, 62.0)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_size_override("font_size", 24)
	btn.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	btn.add_theme_stylebox_override("normal", _make_tex_box("res://assets/ui/btn_emerald_9p.png", 34.0, 34.0, 24.0, 12.0))
	btn.add_theme_stylebox_override("hover", _make_tex_box("res://assets/ui/btn_emerald_9p.png", 34.0, 34.0, 24.0, 12.0))
	btn.add_theme_stylebox_override("pressed", _make_tex_box("res://assets/ui/btn_emerald_pressed_9p.png", 34.0, 34.0, 24.0, 12.0))
	btn.pressed.connect(func() -> void:
		bubble_pop_requested.emit(btn)
		visible = false
		dismissed.emit()
	)
	vb.add_child(btn)
