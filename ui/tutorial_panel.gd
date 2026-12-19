class_name TutorialPanel
extends Control

signal dismissed

var _anim_canvas: Control
var _t: float = 0.0

class SlopeDropAnim extends Control:
	var t: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(0, 210)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _hill_y(u: float, h: float) -> float:
		# Smooth rolling crest at u=0.28 -> steep downhill chute at u=0.45..0.75 -> valley sweep!
		var base: float = h * 0.68
		var crest: float = -h * 0.28 * exp(-pow((u - 0.27) / 0.16, 2.0))
		var valley: float = h * 0.17 * exp(-pow((u - 0.72) / 0.22, 2.0))
		return base + crest + valley

	func _draw() -> void:
		var sz: Vector2 = size
		if sz.x < 10.0 or sz.y < 10.0:
			return
		var w: float = sz.x
		var h: float = sz.y

		# Glossy sunlit sky backdrop inside rounded card
		draw_rect(Rect2(Vector2.ZERO, sz), Color(0.28, 0.76, 0.98, 0.34), true)
		draw_rect(Rect2(Vector2(0, 0), Vector2(w, h * 0.45)), Color(1.0, 1.0, 1.0, 0.16), true)

		# Draw smooth Frutiger Aero green meadow hill curve
		var pts := PackedVector2Array()
		var top_pts := PackedVector2Array()
		var steps: int = 36
		for i in range(steps + 1):
			var u: float = float(i) / float(steps)
			var pt := Vector2(u * w, _hill_y(u, h))
			pts.append(pt)
			top_pts.append(pt)
		pts.append(Vector2(w, h))
		pts.append(Vector2(0, h))
		draw_colored_polygon(pts, Color(0.24, 0.68, 0.24, 0.92))
		draw_polyline(top_pts, Color(0.66, 0.94, 0.44, 0.96), 4.0, true)

		# Loop cycle (0..1 over 2.6s):
		# 0.00..0.30: ride up crest & launch into air
		# 0.30..0.58: HOLD to dive sharply onto backside downhill slope!
		# 0.58..1.00: SLOPE BOOST rocket forward with glowing cyan >>> chevrons!
		var cyc: float = fmod(t, 2.6) / 2.6
		var drop_u: float
		var drop_y: float
		var holding: bool = false
		var boosting: bool = false

		if cyc < 0.28:
			var f: float = cyc / 0.28
			drop_u = lerpf(0.06, 0.30, f)
			drop_y = _hill_y(drop_u, h) - 16.0 - sin(f * PI) * 8.0
		elif cyc < 0.56:
			var f: float = (cyc - 0.28) / 0.28
			holding = true
			drop_u = lerpf(0.30, 0.50, f)
			var arc_h: float = sin(f * PI) * 44.0 * (1.0 - f * 0.55)
			drop_y = lerpf(_hill_y(0.30, h) - 24.0, _hill_y(0.50, h) - 14.0, f * f) - arc_h
		else:
			var f: float = (cyc - 0.56) / 0.44
			boosting = true
			drop_u = lerpf(0.50, 0.94, 1.0 - pow(1.0 - f, 1.65))
			drop_y = _hill_y(drop_u, h) - 15.0

		var dpos := Vector2(drop_u * w, drop_y)

		# Glowing cyan speed-boost chevron arrows (>>>) along the downhill slope!
		for ci in range(4):
			var cu: float = 0.52 + float(ci) * 0.095
			var cp := Vector2(cu * w, _hill_y(cu, h) - 18.0)
			var next_p := Vector2((cu + 0.03) * w, _hill_y(cu + 0.03, h) - 18.0)
			var ang: float = (next_p - cp).angle()
			var pulse: float = 0.35 + 0.65 * (1.0 if boosting else 0.35) * (0.5 + 0.5 * sin(t * 9.0 - float(ci) * 1.1))
			var col := Color(0.45, 0.98, 1.0, pulse)
			var fwd := Vector2(cos(ang), sin(ang))
			var perp := Vector2(-fwd.y, fwd.x)
			var tip: Vector2 = cp + fwd * 9.0
			var a: Vector2 = cp - fwd * 6.0 + perp * 8.0
			var b: Vector2 = cp - fwd * 6.0 - perp * 8.0
			draw_polyline(PackedVector2Array([a, tip, b]), col, 3.6, true)

		# Pulsing "HOLD" ring & downward arrow during dive sweet spot!
		if holding:
			var pulse_r: float = 22.0 + sin(t * 14.0) * 5.0
			draw_arc(dpos, pulse_r, 0.0, TAU, 28, Color(0.60, 0.98, 1.0, 0.90), 3.0, true)
			draw_arc(dpos, pulse_r + 8.0, 0.0, TAU, 28, Color(1.0, 1.0, 1.0, 0.45), 1.8, true)
			# Crisp downward dive arrow right under droplet
			var ay: float = dpos.y + 22.0
			draw_line(Vector2(dpos.x, ay), Vector2(dpos.x, ay + 18.0), Color(1, 1, 1, 0.95), 3.5, true)
			draw_colored_polygon(PackedVector2Array([
				Vector2(dpos.x - 8.0, ay + 14.0),
				Vector2(dpos.x + 8.0, ay + 14.0),
				Vector2(dpos.x, ay + 24.0),
			]), Color(0.45, 0.98, 1.0, 0.98))

		# Motion trail when boosting
		if boosting:
			for tr in range(1, 5):
				var tu: float = maxf(0.48, drop_u - float(tr) * 0.035)
				var tp := Vector2(tu * w, _hill_y(tu, h) - 15.0)
				draw_circle(tp, 11.0 - float(tr) * 2.0, Color(0.48, 0.96, 1.0, 0.45 - float(tr) * 0.09))

		# Glossy translucent aqua water droplet + tiny orange goldfish inside!
		var dr: float = 16.0
		draw_circle(dpos, dr, Color(0.24, 0.86, 1.0, 0.78))
		draw_arc(dpos, dr, 0.0, TAU, 24, Color(1.0, 1.0, 1.0, 0.94), 2.4, true)
		draw_circle(dpos + Vector2(-5.0, -5.0), 4.5, Color(1.0, 1.0, 1.0, 0.75))
		draw_circle(dpos + Vector2(1.0, 1.0), 5.0, Color(1.0, 0.48, 0.08, 0.95))

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.16, 0.30, 0.52)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(468, 0)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.10, 0.56, 0.86, 0.84)
	st.border_color = Color(0.86, 0.98, 1.0, 0.95)
	st.set_border_width_all(3)
	st.set_corner_radius_all(28)
	st.shadow_color = Color(0.01, 0.18, 0.36, 0.48)
	st.shadow_size = 18
	st.content_margin_left = 22
	st.content_margin_right = 22
	st.content_margin_top = 20
	st.content_margin_bottom = 20
	card.add_theme_stylebox_override("panel", st)
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	card.add_child(vb)

	var title := Label.new()
	title.text = "HOW TO PLAY"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	title.add_theme_color_override("font_outline_color", Color(0.02, 0.22, 0.42, 0.92))
	title.add_theme_constant_override("outline_size", 6)
	vb.add_child(title)

	var anim_wrap := PanelContainer.new()
	var ast := StyleBoxFlat.new()
	ast.bg_color = Color(0.06, 0.34, 0.62, 0.68)
	ast.border_color = Color(0.76, 0.97, 1.0, 0.88)
	ast.set_border_width_all(2)
	ast.set_corner_radius_all(18)
	anim_wrap.add_theme_stylebox_override("panel", ast)
	vb.add_child(anim_wrap)

	_anim_canvas = SlopeDropAnim.new()
	anim_wrap.add_child(_anim_canvas)

	# 3 ultra-concise icon columns: TILT / HOLD / SWIPE UP
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 10)
	vb.add_child(cols)

	var items: Array = [
		["TILT", "Steer left & right"],
		["HOLD", "Drop into slopes"],
		["SWIPE UP", "Hydro dash burst"],
	]
	for it in items:
		var box := PanelContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bst := StyleBoxFlat.new()
		bst.bg_color = Color(0.06, 0.38, 0.68, 0.72)
		bst.border_color = Color(0.78, 0.97, 1.0, 0.76)
		bst.set_border_width_all(2)
		bst.set_corner_radius_all(16)
		bst.content_margin_left = 8
		bst.content_margin_right = 8
		bst.content_margin_top = 10
		bst.content_margin_bottom = 10
		box.add_theme_stylebox_override("panel", bst)
		var ivb := VBoxContainer.new()
		ivb.add_theme_constant_override("separation", 4)
		var l1 := Label.new()
		l1.text = str(it[0])
		l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l1.add_theme_font_size_override("font_size", 18)
		l1.add_theme_color_override("font_color", Color(0.68, 0.99, 1.0))
		l1.add_theme_color_override("font_outline_color", Color(0.02, 0.16, 0.32, 0.9))
		l1.add_theme_constant_override("outline_size", 4)
		var l2 := Label.new()
		l2.text = str(it[1])
		l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l2.autowrap_mode = TextServer.AUTOWRAP_WORD
		l2.add_theme_font_size_override("font_size", 13)
		l2.add_theme_color_override("font_color", Color(0.95, 0.99, 1.0))
		ivb.add_child(l1)
		ivb.add_child(l2)
		box.add_child(ivb)
		cols.add_child(box)

	var ok_btn := Button.new()
	ok_btn.text = "GOT IT"
	ok_btn.custom_minimum_size = Vector2(0, 58)
	var b_n := StyleBoxFlat.new()
	b_n.bg_color = Color(0.14, 0.78, 0.44, 0.96)
	b_n.border_color = Color(0.88, 1.0, 0.94, 0.98)
	b_n.set_border_width_all(3)
	b_n.set_corner_radius_all(28)
	var b_p := b_n.duplicate()
	b_p.bg_color = Color(0.10, 0.64, 0.36, 0.98)
	ok_btn.add_theme_stylebox_override("normal", b_n)
	ok_btn.add_theme_stylebox_override("hover", b_n)
	ok_btn.add_theme_stylebox_override("pressed", b_p)
	ok_btn.add_theme_font_size_override("font_size", 24)
	ok_btn.add_theme_color_override("font_color", Color(1, 1, 1))
	ok_btn.add_theme_color_override("font_outline_color", Color(0.02, 0.24, 0.14, 0.9))
	ok_btn.add_theme_constant_override("outline_size", 5)
	ok_btn.pressed.connect(func() -> void:
		visible = false
		dismissed.emit()
	)
	vb.add_child(ok_btn)

func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	if _anim_canvas:
		_anim_canvas.t = _t
		_anim_canvas.queue_redraw()
