extends RefCounted
## Sizes and small building blocks shared by every screen.
##
## Nothing has a fixed place: each screen asks metrics() how big the window is right
## now and where the safe part of it lies (away from camera holes, rounded corners and
## the gesture bar), and lays itself out again whenever that changes: turning the
## phone, unfolding it, resizing the window.

const INK := Color("1c3566")
const CREAM := Color("fffaf0")
const GOLD := Color("ffcb2e")


## {"size": the whole window, "safe": the part to put things in, "u": the size of one
## "unit" of interface (1.0 on a 720-high landscape window; larger on tall screens so
## buttons keep their size under a thumb), "wide": side-by-side layouts fit}
static func metrics(viewport: Viewport) -> Dictionary:
	var size := viewport.get_visible_rect().size
	var u := clampf(minf(size.x, size.y) / 720.0, 1.0, 2.2)
	var m := 10.0 * u
	var left := m
	var top := m
	var right := m
	var bottom := m
	if OS.has_feature("mobile"):
		var window := DisplayServer.window_get_size()
		var safe := DisplayServer.get_display_safe_area()
		if window.x > 0 and window.y > 0 and safe.size.x > 0 and safe.size.y > 0:
			var k := size.x / float(window.x)
			left += maxf(0.0, safe.position.x) * k
			top += maxf(0.0, safe.position.y) * k
			right += maxf(0.0, window.x - safe.end.x) * k
			bottom += maxf(0.0, window.y - safe.end.y) * k
	var inset: PackedFloat32Array = test_inset
	if inset.size() == 4:
		left += inset[0] * u
		top += inset[1] * u
		right += inset[2] * u
		bottom += inset[3] * u
	return {
		"size": size, "u": u,
		"safe": Rect2(left, top, maxf(10.0, size.x - left - right), maxf(10.0, size.y - top - bottom)),
		"wide": size.x / size.y >= 0.75,
		"landscape": size.x >= size.y,
	}


## For tests: pretend the screen has cut-outs (left, top, right, bottom, in units).
static var test_inset := PackedFloat32Array()


static var _digits: FontVariation

## Numbers are drawn in the engine's own plain round font: in the playful Chinese one
## a 6 looks like a b, which is no help to a child who is just learning them.
static func digits() -> Font:
	if _digits == null:
		_digits = FontVariation.new()
		_digits.base_font = ThemeDB.fallback_font
		_digits.variation_embolden = 0.9
	return _digits


static func label(text: String, color := CREAM, outline := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", color)
	if outline.a > 0.0:
		l.add_theme_color_override("font_outline_color", outline)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Gives a label its place and a font size that makes its text fit into it.
static func place_label(l: Label, rect: Rect2, font_size: float, outline_share := 0.22) -> void:
	var font := l.get_theme_font("font")
	var size := maxf(8.0, font_size)
	var lines := l.text.split("\n")
	var widest := 1.0
	for line in lines:
		widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size)).x)
	if widest > rect.size.x * 0.96:
		size = maxf(8.0, size * rect.size.x * 0.96 / widest)
	l.add_theme_font_size_override("font_size", int(size))
	l.add_theme_constant_override("outline_size", int(size * outline_share))
	l.position = rect.position
	l.size = rect.size


static func box(color: Color, radius: float, border := Color(1, 1, 1, 0.0), border_w := 0.0, shadow := 0.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(int(radius))
	sb.corner_detail = 12
	sb.anti_aliasing = true
	if border_w > 0.0:
		sb.border_color = border
		sb.set_border_width_all(int(maxf(1.0, border_w)))
	if shadow > 0.0:
		sb.shadow_color = Color(0.04, 0.12, 0.3, 0.3)
		sb.shadow_size = int(shadow)
		sb.shadow_offset = Vector2(0, shadow * 0.45)
	return sb


static func image(tex: Texture2D) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


static func place(c: Control, rect: Rect2) -> void:
	c.position = rect.position
	c.size = rect.size
	c.pivot_offset = rect.size * 0.5
