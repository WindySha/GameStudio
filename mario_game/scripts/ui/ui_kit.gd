class_name UI
extends RefCounted
## Shared look for buttons, panels and labels (chunky, colourful, easy to tap).

const INK := Color("#2E3040")
const GREEN := Color("#3FC46A")
const BLUE := Color("#3FA9F5")
const ORANGE := Color("#FF9F43")
const PINK := Color("#FF6B8B")
const PURPLE := Color("#9B7BEA")
const GRAY := Color("#9AA5B8")
const CREAM := Color("#FFF7E3")
const ICONS := "res://assets/sprites/ui/icon_%s.svg"


static func label(text: String, size: int, color := Color.WHITE, outline := 0, outline_color := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", outline_color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func box(color: Color, radius := 26, depth := 8, pressed := false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.border_color = color.darkened(0.3)
	sb.border_width_bottom = 2 if pressed else depth
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 10 + (depth - 2 if pressed else 0)
	sb.content_margin_bottom = 10 + (2 if pressed else depth)
	sb.shadow_color = Color(0, 0, 0, 0.2)
	sb.shadow_size = 2 if pressed else 6
	sb.shadow_offset = Vector2(0, 1 if pressed else 4)
	sb.anti_aliasing = true
	return sb


static func _focus_box(radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.set_corner_radius_all(radius + 4)
	sb.set_border_width_all(5)
	sb.border_color = Color(1, 1, 1, 0.95)
	sb.set_expand_margin_all(5)
	sb.anti_aliasing = true
	return sb


## A big friendly button. `icon` is the name of an icon in assets/sprites/ui (optional).
static func button(text: String, color := GREEN, icon := "", font_size := 36,
		min_size := Vector2(240, 88)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	var radius := int(minf(min_size.y * 0.32, 30.0))
	b.add_theme_stylebox_override("normal", box(color, radius))
	b.add_theme_stylebox_override("hover", box(color.lightened(0.13), radius))
	b.add_theme_stylebox_override("pressed", box(color.darkened(0.08), radius, 8, true))
	b.add_theme_stylebox_override("disabled", box(GRAY, radius))
	b.add_theme_stylebox_override("focus", _focus_box(radius))
	b.add_theme_font_size_override("font_size", font_size)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color",
			"font_hover_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(state, Color.WHITE)
	b.add_theme_constant_override("outline_size", 8)
	b.add_theme_color_override("font_outline_color", color.darkened(0.45))
	if icon != "":
		b.icon = load(ICONS % icon)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", int(font_size * 1.2))
		b.add_theme_constant_override("h_separation", 12)
		if text == "":
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.pressed.connect(func() -> void: Audio.play_sfx("click", -4.0))
	_add_bounce(b)
	return b


## Square icon-only button.
static func icon_button(icon: String, color := BLUE, size := 76.0) -> Button:
	var b := button("", color, icon, int(size * 0.42), Vector2(size, size))
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var sb := b.get_theme_stylebox(state) as StyleBoxFlat
		sb.content_margin_left = 10
		sb.content_margin_right = 10
	return b


static func set_icon(b: Button, icon: String) -> void:
	b.icon = load(ICONS % icon)


static func _add_bounce(b: Button) -> void:
	b.resized.connect(func() -> void: b.pivot_offset = b.size * 0.5)
	b.button_down.connect(func() -> void:
		b.create_tween().tween_property(b, "scale", Vector2(0.94, 0.94), 0.06))
	b.button_up.connect(func() -> void:
		b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.18) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))


static func panel(color := CREAM, radius := 40) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(6)
	sb.border_color = Color.WHITE
	sb.set_content_margin_all(34)
	sb.shadow_color = Color(0, 0, 0, 0.28)
	sb.shadow_size = 14
	sb.shadow_offset = Vector2(0, 8)
	sb.anti_aliasing = true
	p.add_theme_stylebox_override("panel", sb)
	return p


static func texture_rect(path: String, size: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load("res://assets/sprites/" + path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(size, size)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## Extra screen-edge margins (left, top, right, bottom) in canvas units, so nothing
## important hides under a phone's notch or rounded corners.
static func safe_margins(viewport: Viewport) -> Vector4:
	var margins := Vector4(18, 12, 18, 12)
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
