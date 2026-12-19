class_name WaterBackground
extends Control

var _rect: ColorRect
var _time: float = 0.0
var _fish: Array[Dictionary] = []
var _bubbles: Array[Dictionary] = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_rect = ColorRect.new()
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.show_behind_parent = true
	var smat := ShaderMaterial.new()
	smat.shader = load("res://shaders/ui_water_bg.gdshader")
	_rect.material = smat
	add_child(_rect)

	var rng := RandomNumberGenerator.new()
	rng.seed = 8080
	var palette: Array[Color] = [
		Color(1.0, 0.50, 0.12, 0.88),
		Color(1.0, 0.84, 0.18, 0.86),
		Color(0.98, 0.34, 0.44, 0.84),
		Color(0.38, 0.96, 1.0, 0.80),
		Color(0.96, 0.98, 1.0, 0.86),
		Color(0.28, 0.62, 1.0, 0.86),
	]
	for i in range(8):
		var dir: float = 1.0 if (i % 2 == 0) else -1.0
		_fish.append({
			"x": fmod(0.12 + float(i) * 0.13, 0.92) + 0.04,
			"y": 0.09 + float(i) * 0.112 + rng.randf_range(-0.02, 0.02),
			"dir": dir,
			"speed": rng.randf_range(0.036, 0.072),
			"scale": rng.randf_range(24.0, 40.0),
			"phase": rng.randf_range(0.0, TAU),
			"color": palette[i % palette.size()],
		})

	for i in range(26):
		_bubbles.append({
			"x": rng.randf(),
			"y": rng.randf(),
			"r": rng.randf_range(6.0, 20.0),
			"spd": rng.randf_range(0.028, 0.068),
			"phase": rng.randf_range(0.0, TAU),
		})

func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	for f in _fish:
		f["x"] = float(f["x"]) + float(f["dir"]) * float(f["speed"]) * delta
		if float(f["dir"]) > 0.0 and float(f["x"]) > 1.15:
			f["x"] = -0.15
		elif float(f["dir"]) < 0.0 and float(f["x"]) < -0.15:
			f["x"] = 1.15
	for b in _bubbles:
		b["y"] = float(b["y"]) - float(b["spd"]) * delta
		if float(b["y"]) < -0.06:
			b["y"] = 1.06
	queue_redraw()

func _draw() -> void:
	var sz: Vector2 = size
	if sz.x <= 1.0 or sz.y <= 1.0:
		return

	# Draw translucent rising glossy bokeh bubbles
	for b in _bubbles:
		var bx: float = (float(b["x"]) + sin(_time * 1.4 + float(b["phase"])) * 0.015) * sz.x
		var by: float = float(b["y"]) * sz.y
		var br: float = float(b["r"])
		draw_circle(Vector2(bx, by), br, Color(0.84, 0.99, 1.0, 0.16))
		draw_arc(Vector2(bx, by), br, 0.0, TAU, 20, Color(1.0, 1.0, 1.0, 0.42), 1.8)
		draw_circle(Vector2(bx - br * 0.32, by - br * 0.32), br * 0.25, Color(1.0, 1.0, 1.0, 0.65))

	# Draw charming animated swimming fish gliding across the water!
	for f in _fish:
		var fx: float = float(f["x"]) * sz.x
		var fy: float = float(f["y"]) * sz.y + sin(_time * 2.2 + float(f["phase"])) * 11.0
		var dir: float = float(f["dir"])
		var sc: float = float(f["scale"])
		var col: Color = f["color"]
		var wag: float = sin(_time * 7.5 + float(f["phase"])) * sc * 0.24

		# Flowing tail fin
		var tail_pts := PackedVector2Array([
			Vector2(fx - dir * sc * 0.55, fy),
			Vector2(fx - dir * sc * 1.42, fy - sc * 0.48 + wag),
			Vector2(fx - dir * sc * 1.15, fy + wag * 0.5),
			Vector2(fx - dir * sc * 1.42, fy + sc * 0.48 + wag),
		])
		draw_colored_polygon(tail_pts, Color(col.r, col.g, col.b, col.a * 0.88))

		# Soft dorsal fin
		var dorsal_pts := PackedVector2Array([
			Vector2(fx + dir * sc * 0.16, fy - sc * 0.32),
			Vector2(fx - dir * sc * 0.36, fy - sc * 0.70),
			Vector2(fx - dir * sc * 0.48, fy - sc * 0.24),
		])
		draw_colored_polygon(dorsal_pts, Color(col.r, col.g, col.b, col.a * 0.82))

		# Smooth elliptical fish body
		var body_pts := PackedVector2Array()
		for k in range(16):
			var a: float = float(k) / 16.0 * TAU
			body_pts.append(Vector2(fx + cos(a) * sc * 0.80, fy + sin(a) * sc * 0.42))
		draw_colored_polygon(body_pts, col)

		# Soft glossy highlight & cute eye
		draw_circle(Vector2(fx + dir * sc * 0.12, fy - sc * 0.14), sc * 0.17, Color(1.0, 1.0, 1.0, 0.28))
		draw_circle(Vector2(fx + dir * sc * 0.45, fy - sc * 0.06), sc * 0.12, Color(1.0, 1.0, 1.0, 0.96))
		draw_circle(Vector2(fx + dir * sc * 0.49, fy - sc * 0.06), sc * 0.06, Color(0.05, 0.08, 0.14, 0.98))
