extends RefCounted
## Small factory for the real Control widgets (buttons, labels) used around the drawings.
##   const UI = preload("res://scripts/ui.gd")

const Art = preload("res://scripts/art.gd")


static func _style(fill: Color, radius: float, lip: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(int(radius))
	sb.corner_detail = 10
	sb.border_color = Art.INK
	sb.set_border_width_all(3)
	sb.shadow_color = Color(Art.INK, 0.55)
	sb.shadow_size = 1 if lip > 0.0 else 0
	sb.shadow_offset = Vector2(0, lip)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


static func _dress(b: Button, fill: Color, radius: float) -> void:
	b.add_theme_stylebox_override("normal", _style(fill, radius, 5))
	b.add_theme_stylebox_override("hover", _style(fill.lightened(0.08), radius, 5))
	b.add_theme_stylebox_override("pressed", _style(fill.darkened(0.12), radius, 1))
	b.add_theme_stylebox_override("disabled", _style(Color("b9b4c4"), radius, 5))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func() -> void: Audio.sfx("tap"))


## Big friendly text button.
static func button(text: String, min_size := Vector2(240, 76), fill := Art.GOLD, font_size := 32) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.size = min_size
	b.add_theme_font_size_override("font_size", font_size)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, Art.INK)
	b.add_theme_color_override("font_disabled_color", Color("77708a"))
	_dress(b, fill, 22)
	return b


## Round button with one of Art.icon()'s pictograms.
static func round_button(kind: String, diameter := 72.0, fill := Art.CREAM) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(diameter, diameter)
	b.size = Vector2(diameter, diameter)
	b.set_meta("icon", kind)
	_dress(b, fill, diameter * 0.5)
	b.draw.connect(func() -> void:
		Art.icon(b, str(b.get_meta("icon")), b.size * 0.5, diameter / 64.0))
	return b


static func label(text: String, font_size := 28, col := Art.INK, outline := Art.CLEAR, outline_size := 8) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	if outline.a > 0.0:
		l.add_theme_color_override("font_outline_color", outline)
		l.add_theme_constant_override("outline_size", outline_size)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Extra screen-edge margins (left, top, right, bottom) in canvas units, so nothing
## important hides under a phone's camera cut-out or rounded corners.
static func safe_margins(viewport: Viewport) -> Vector4:
	var margins := Vector4(14, 12, 14, 12)
	if not OS.has_feature("mobile"):
		return margins
	var window := DisplayServer.window_get_size()
	var safe := DisplayServer.get_display_safe_area()
	if window.x <= 0 or window.y <= 0 or safe.size.x <= 0:
		return margins
	var k := viewport.get_visible_rect().size.x / float(window.x)
	margins.x += maxf(0.0, safe.position.x) * k
	margins.y += maxf(0.0, safe.position.y) * k
	margins.z += maxf(0.0, window.x - safe.end.x) * k
	margins.w += maxf(0.0, window.y - safe.end.y) * k
	return margins
