extends RefCounted
## The pictures on the buttons, drawn with code. Each is drawn around (0, 0) in a box of
## about 2 x 2 (so -1 .. 1), scaled by "s".

const CJK: FontFile = preload("res://assets/fonts/ZCOOLKuaiLe-Regular.ttf")

static var _font: Font


## Chinese in the playful ZCOOL KuaiLe; Latin letters and digits from the engine's clean
## built-in font, made bolder so the two go together.
static func font() -> Font:
	if _font == null:
		var mixed := FontVariation.new()
		mixed.base_font = ThemeDB.fallback_font
		mixed.variation_embolden = 0.9
		mixed.fallbacks = [CJK]
		_font = mixed
	return _font


static func draw(ci: CanvasItem, icon: String, s: float, color: Color, off := false) -> void:
	var w := s * 0.2
	match icon:
		"play":
			_poly(ci, [Vector2(-0.45, -0.7), Vector2(0.75, 0.0), Vector2(-0.45, 0.7)], s, color, 0.16)
		"next":
			_line(ci, [Vector2(-0.7, 0), Vector2(0.55, 0)], s, color, w * 1.2)
			_line(ci, [Vector2(0.05, -0.55), Vector2(0.65, 0), Vector2(0.05, 0.55)], s, color, w * 1.2)
		"back":
			_line(ci, [Vector2(0.7, 0), Vector2(-0.55, 0)], s, color, w * 1.2)
			_line(ci, [Vector2(-0.05, -0.55), Vector2(-0.65, 0), Vector2(-0.05, 0.55)], s, color, w * 1.2)
		"replay":
			ci.draw_arc(Vector2.ZERO, s * 0.6, -PI * 0.35, PI * 1.35, 28, color, w * 1.15, true)
			ci.draw_circle(Vector2(cos(PI * 1.35), sin(PI * 1.35)) * s * 0.6, w * 0.57, color)
			_poly(ci, [Vector2(0.18, -0.95), Vector2(0.78, -0.42), Vector2(0.05, -0.2)], s, color, 0.08)
		"map":
			for x: float in [-0.44, 0.44]:
				for y: float in [-0.44, 0.44]:
					ci.draw_style_box(_box(color, s * 0.14), Rect2(Vector2(x - 0.32, y - 0.32) * s, Vector2(0.64, 0.64) * s))
		"music":
			_line(ci, [Vector2(-0.3, 0.45), Vector2(-0.3, -0.6), Vector2(0.5, -0.78), Vector2(0.5, 0.25)], s, color, w * 0.85)
			ci.draw_circle(Vector2(-0.5, 0.48) * s, s * 0.26, color, true, -1.0, true)
			ci.draw_circle(Vector2(0.3, 0.28) * s, s * 0.26, color, true, -1.0, true)
		"sound":
			_poly(ci, [Vector2(-0.8, -0.24), Vector2(-0.42, -0.24), Vector2(0.0, -0.62), Vector2(0.0, 0.62), Vector2(-0.42, 0.24), Vector2(-0.8, 0.24)], s, color, 0.1)
			ci.draw_arc(Vector2(0.05, 0), s * 0.38, -0.8, 0.8, 12, color, w * 0.8, true)
			ci.draw_arc(Vector2(0.05, 0), s * 0.72, -0.8, 0.8, 16, color, w * 0.8, true)
		"voice":
			# a speech bubble with a smile
			ci.draw_style_box(_box(color, s * 0.42), Rect2(Vector2(-0.8, -0.72) * s, Vector2(1.6, 1.16) * s))
			_poly(ci, [Vector2(-0.4, 0.3), Vector2(-0.52, 0.86), Vector2(0.06, 0.36)], s, color, 0.05)
			var inner := Color(1, 1, 1, 0.0)
			inner = Color.from_hsv(0, 0, 1.0 - color.v * 0.75 if color.v > 0.5 else 1.0)
			ci.draw_arc(Vector2(0, -0.2) * s, s * 0.34, 0.35, PI - 0.35, 12, inner, w * 0.7, true)
		"lock":
			ci.draw_arc(Vector2(0, -0.22) * s, s * 0.38, PI, TAU, 16, color, w * 0.95, true)
			ci.draw_style_box(_box(color, s * 0.18), Rect2(Vector2(-0.62, -0.22) * s, Vector2(1.24, 1.0) * s))
		"star":
			fill(ci, star(Vector2.ZERO, s * 0.95, s * 0.46), color)
		"check":
			_line(ci, [Vector2(-0.6, 0.05), Vector2(-0.15, 0.5), Vector2(0.65, -0.45)], s, color, w * 1.3)
		"zh", "en":
			var text := "中" if icon == "zh" else "EN"
			var fs := int(s * (1.5 if icon == "zh" else 1.0))
			var f := font()
			var size := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
			ci.draw_string(f, Vector2(-size.x * 0.5, f.get_ascent(fs) - f.get_height(fs) * 0.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)
	if off:
		ci.draw_line(Vector2(-0.8, 0.8) * s, Vector2(0.8, -0.8) * s, Color(1, 1, 1, 0.95), w * 1.9, true)
		ci.draw_line(Vector2(-0.8, 0.8) * s, Vector2(0.8, -0.8) * s, Color("e0566a"), w * 0.95, true)


static func star(c: Vector2, r_out: float, r_in: float, n := 5, rot := 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n * 2:
		pts.append(c + Vector2.UP.rotated(rot + PI * i / n) * (r_out if i % 2 == 0 else r_in))
	return pts


static func _box(color: Color, radius: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(int(radius))
	sb.corner_detail = 8
	sb.anti_aliasing = true
	return sb


static func _line(ci: CanvasItem, pts: Array, s: float, color: Color, width: float) -> void:
	var scaled := PackedVector2Array()
	for p: Vector2 in pts:
		scaled.append(p * s)
	ci.draw_polyline(scaled, color, width, true)
	for p in scaled:
		ci.draw_circle(p, width * 0.5, color, true, -1.0, true)


static func _poly(ci: CanvasItem, pts: Array, s: float, color: Color, round_w: float) -> void:
	var scaled := PackedVector2Array()
	for p: Vector2 in pts:
		scaled.append(p * s)
	fill(ci, scaled, color)
	var loop := scaled.duplicate()
	loop.append(scaled[0])
	loop.append(scaled[1])
	ci.draw_polyline(loop, color, round_w * s * 2.0, true)


## A filled polygon that is simply left out when it is too thin or too small to fill
## (a star just as it starts to grow), instead of the engine reporting an error.
static func fill(ci: CanvasItem, pts: PackedVector2Array, color: Color) -> void:
	if pts.size() >= 3 and not Geometry2D.triangulate_polygon(pts).is_empty():
		ci.draw_colored_polygon(pts, color)
