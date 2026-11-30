extends RefCounted
## Look of the menus and the HUD: one font, a few colours, soft rounded panels, and
## buttons whose icons are drawn with code.
##
##   const UI = preload("res://scripts/ui/ui.gd")
##   add_child(UI.label("提灯小狐", 72))
##   add_child(UI.text_button("开始", my_function))

const Pal = preload("res://scripts/art/palette.gd")
const CJK: FontFile = preload("res://assets/fonts/ZCOOLKuaiLe-Regular.ttf")

const INK := Color("1d2340")
const CREAM := Color("fff6e0")
const GOLD := Color("ffd166")
const GOLD_DARK := Color("e0a93b")
const PANEL := Color(0.09, 0.11, 0.22, 0.86)
const GLASS := Color(0.09, 0.11, 0.22, 0.5)
const SOFT := Color(1, 1, 1, 0.72)

static var FONT: Font
static var _styles := {}


static func _static_init() -> void:
	# Chinese in the playful ZCOOL KuaiLe; digits and Latin letters from the engine's
	# clean built-in font, a little bolder so they match.
	var mixed := FontVariation.new()
	mixed.base_font = ThemeDB.fallback_font
	mixed.variation_embolden = 0.5
	mixed.fallbacks = [CJK]
	FONT = mixed


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = FONT
	t.default_font_size = 24
	return t


static func box(color: Color, radius := 22, border := Color(0, 0, 0, 0), border_w := 0, shadow := 0) -> StyleBoxFlat:
	var key := [color, radius, border, border_w, shadow]
	if not _styles.has(key):
		var sb := StyleBoxFlat.new()
		sb.bg_color = color
		sb.set_corner_radius_all(radius)
		sb.corner_detail = 10
		sb.anti_aliasing = true
		if border_w > 0:
			sb.border_color = border
			sb.set_border_width_all(border_w)
		if shadow > 0:
			sb.shadow_color = Color(0, 0, 0, 0.28)
			sb.shadow_size = shadow
			sb.shadow_offset = Vector2(0, shadow * 0.5)
		sb.set_content_margin_all(0)
		_styles[key] = sb
	return _styles[key]


static func label(text: String, size := 24, color := CREAM, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Chinese text broken into lines no wider than "width": never a comma or full stop at
## the start of a line, never a break inside a number or a Latin word.
## (Not called "wrap": inside this class that name would mean GDScript's own wrap().)
const NO_LINE_START := "，。！？、；：）》”’…—,.!?;:)%"
const NO_LINE_END := "（《“‘("


static func wrap_text(text: String, size: int, width: float) -> String:
	var out := ""
	for paragraph in text.split("\n"):
		var line := ""
		for i in paragraph.length():
			var ch := paragraph[i]
			var test := line + ch
			if line != "" and FONT.get_string_size(test, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width and not NO_LINE_START.contains(ch):
				# Find a decent place to break: not inside a word, not after an opening bracket.
				var cut := line.length()
				while cut > 1 and (_is_word(line[cut - 1]) and _is_word(ch if cut == line.length() else line[cut]) or NO_LINE_END.contains(line[cut - 1])):
					cut -= 1
				if cut <= 1:
					cut = line.length()
				out += line.substr(0, cut).strip_edges(false, true) + "\n"
				line = line.substr(cut).strip_edges(true, false) + ch
			else:
				line = test
		out += line + "\n"
	return out.trim_suffix("\n")


static func _is_word(ch: String) -> bool:
	var c := ch.unicode_at(0)
	return (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122)


## A label whose text is already broken into lines (see wrap_text).
static func wrapped(text: String, size: int, width: float, color := CREAM, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	return label(wrap_text(text, size, width), size, color, align)


## Label with a dark rim, readable over the bright world.
static func outlined(text: String, size := 24, color := CREAM, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := label(text, size, color, align)
	l.add_theme_color_override("font_outline_color", Color(0.07, 0.09, 0.2, 0.75))
	l.add_theme_constant_override("outline_size", maxi(4, size / 5))
	return l


static func panel(color := PANEL, radius := 26, shadow := 14) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(color, radius, Color(1, 1, 1, 0.16), 2, shadow))
	return p


## A wide button with text. kind: "gold" (the main action) or "glass".
static func text_button(text: String, action: Callable, kind := "gold", size := 30, min_size := Vector2(240, 68)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", FONT)
	b.add_theme_font_size_override("font_size", size)
	var radius := int(min_size.y * 0.5)
	if kind == "gold":
		b.add_theme_stylebox_override("normal", box(GOLD, radius, Color("fff0bf"), 3, 8))
		b.add_theme_stylebox_override("hover", box(Color("ffdc86"), radius, Color("fff7dc"), 3, 8))
		b.add_theme_stylebox_override("pressed", box(GOLD_DARK, radius, Color("fff0bf"), 3, 2))
		b.add_theme_stylebox_override("disabled", box(Color(0.6, 0.6, 0.65, 0.6), radius))
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(state, INK)
	else:
		b.add_theme_stylebox_override("normal", box(Color(0.09, 0.11, 0.22, 0.55), radius, Color(1, 1, 1, 0.6), 2))
		b.add_theme_stylebox_override("hover", box(Color(0.14, 0.17, 0.32, 0.7), radius, Color(1, 1, 1, 0.85), 2))
		b.add_theme_stylebox_override("pressed", box(Color(0.05, 0.06, 0.14, 0.7), radius, Color(1, 1, 1, 0.6), 2))
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(state, CREAM)
	b.pressed.connect(func() -> void:
		Audio.sfx("tap")
		action.call())
	return b


## A round button with a drawn icon: "pause", "hint", "restart", "back", "music",
## "sound", "close", "map", "next", "turn".
static func round_button(icon: String, action: Callable, diameter := 68.0) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(diameter, diameter)
	b.size = Vector2(diameter, diameter)
	b.focus_mode = Control.FOCUS_NONE
	var r := int(diameter * 0.5)
	b.add_theme_stylebox_override("normal", box(GLASS, r, Color(1, 1, 1, 0.5), 2))
	b.add_theme_stylebox_override("hover", box(Color(0.14, 0.17, 0.32, 0.7), r, Color(1, 1, 1, 0.8), 2))
	b.add_theme_stylebox_override("pressed", box(Color(0.05, 0.06, 0.14, 0.7), r, Color(1, 1, 1, 0.5), 2))
	b.set_meta("icon", icon)
	b.set_meta("off", false)
	b.draw.connect(func() -> void:
		draw_icon(b, str(b.get_meta("icon")), b.size * 0.5, b.size.x * 0.24, CREAM)
		if b.get_meta("off"):
			b.draw_line(b.size * 0.5 + Vector2(-1, -1) * b.size.x * 0.26, b.size * 0.5 + Vector2(1, 1) * b.size.x * 0.26, Color("ff8f8f"), 5.0, true))
	b.pressed.connect(func() -> void:
		Audio.sfx("tap")
		action.call())
	return b


static func draw_icon(ci: CanvasItem, icon: String, c: Vector2, r: float, color: Color) -> void:
	match icon:
		"pause":
			ci.draw_rect(Rect2(c + Vector2(-r * 0.75, -r), Vector2(r * 0.5, r * 2)), color)
			ci.draw_rect(Rect2(c + Vector2(r * 0.25, -r), Vector2(r * 0.5, r * 2)), color)
		"back":
			ci.draw_colored_polygon([c + Vector2(-r, 0), c + Vector2(r * 0.5, -r), c + Vector2(r * 0.5, r)], color)
		"next":
			ci.draw_colored_polygon([c + Vector2(r, 0), c + Vector2(-r * 0.5, -r), c + Vector2(-r * 0.5, r)], color)
		"close":
			ci.draw_line(c + Vector2(-r, -r) * 0.8, c + Vector2(r, r) * 0.8, color, r * 0.36, true)
			ci.draw_line(c + Vector2(r, -r) * 0.8, c + Vector2(-r, r) * 0.8, color, r * 0.36, true)
		"restart":
			ci.draw_arc(c, r * 0.85, -PI * 0.35, PI * 1.25, 24, color, r * 0.32, true)
			var tip := c + Vector2(cos(-PI * 0.35), sin(-PI * 0.35)) * r * 0.85
			ci.draw_colored_polygon([tip + Vector2(r * 0.55, r * 0.15), tip + Vector2(-r * 0.45, -r * 0.5), tip + Vector2(-r * 0.25, r * 0.55)], color)
		"hint":
			# A light bulb.
			ci.draw_circle(c + Vector2(0, -r * 0.25), r * 0.72, color)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.36, r * 0.38), Vector2(r * 0.72, r * 0.26)), color)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.24, r * 0.74), Vector2(r * 0.48, r * 0.2)), color)
		"map":
			for i in 3:
				for j in 3:
					ci.draw_circle(c + Vector2(i - 1, j - 1) * r * 0.72, r * 0.2, color)
		"music":
			ci.draw_circle(c + Vector2(-r * 0.45, r * 0.6), r * 0.36, color)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.2, -r * 0.9), Vector2(r * 0.2, r * 1.55)), color)
			ci.draw_colored_polygon([c + Vector2(-r * 0.2, -r * 0.9), c + Vector2(r * 0.75, -r * 0.55), c + Vector2(r * 0.75, -r * 0.1), c + Vector2(-r * 0.2, -r * 0.45)], color)
		"sound":
			ci.draw_colored_polygon([c + Vector2(-r, -r * 0.35), c + Vector2(-r * 0.4, -r * 0.35), c + Vector2(r * 0.2, -r * 0.9), c + Vector2(r * 0.2, r * 0.9), c + Vector2(-r * 0.4, r * 0.35), c + Vector2(-r, r * 0.35)], color)
			ci.draw_arc(c + Vector2(r * 0.2, 0), r * 0.6, -PI * 0.3, PI * 0.3, 10, color, r * 0.2, true)
		"turn":
			# A little island with a ring going round it: turn the view.
			ci.draw_colored_polygon([c + Vector2(-r * 0.62, -r * 0.5), c + Vector2(0, -r * 0.82), c + Vector2(r * 0.62, -r * 0.5), c + Vector2(0, r * 0.22)], color)
			var ring := PackedVector2Array()
			for i in 25:
				var a := lerpf(-PI * 0.12, PI * 1.12, i / 24.0)
				ring.append(c + Vector2(cos(a) * r * 1.12, r * 0.12 + sin(a) * r * 0.62))
			ci.draw_polyline(ring, color, r * 0.24, true)
			var head := ring[0]
			ci.draw_colored_polygon([head + Vector2(-r * 0.2, -r * 0.62), head + Vector2(r * 0.42, r * 0.12), head + Vector2(-r * 0.5, r * 0.2)], color)
		"jump":
			ci.draw_colored_polygon([c + Vector2(0, -r), c + Vector2(r, r * 0.1), c + Vector2(r * 0.4, r * 0.1), c + Vector2(r * 0.4, r), c + Vector2(-r * 0.4, r), c + Vector2(-r * 0.4, r * 0.1), c + Vector2(-r, r * 0.1)], color)


## A dew drop, filled or only outlined, for counters.
static func draw_dew(ci: CanvasItem, c: Vector2, r: float, full: bool) -> void:
	var pts := PackedVector2Array()
	pts.append(c + Vector2(0, -r * 1.35))
	for i in 13:
		var a := -PI * 0.18 + (PI * 1.36) * i / 12.0
		pts.append(c + Vector2(cos(a), sin(a) * 0.95 + 0.2) * r)
	if full:
		ci.draw_colored_polygon(pts, Color("7fe3ff"))
		ci.draw_circle(c + Vector2(-r * 0.3, r * 0.05), r * 0.22, Color(1, 1, 1, 0.9))
	else:
		ci.draw_colored_polygon(pts, Color(1, 1, 1, 0.16))
	pts.append(pts[0])
	ci.draw_polyline(pts, Color(1, 1, 1, 0.95) if full else Color(1, 1, 1, 0.5), 2.0, true)


## A little lantern for the map: lit or not.
static func draw_lantern(ci: CanvasItem, c: Vector2, r: float, lit: bool) -> void:
	var body := Color("ffd166") if lit else Color(1, 1, 1, 0.22)
	var frame := Color("5d5270") if lit else Color(1, 1, 1, 0.5)
	if lit:
		for i in 4:
			ci.draw_circle(c, r * (2.2 - i * 0.35), Color(1.0, 0.82, 0.42, 0.07))
	ci.draw_colored_polygon([c + Vector2(0, -r * 1.25), c + Vector2(r * 0.8, -r * 0.6), c + Vector2(-r * 0.8, -r * 0.6)], frame)
	ci.draw_rect(Rect2(c + Vector2(-r * 0.6, -r * 0.6), Vector2(r * 1.2, r * 1.3)), body)
	ci.draw_rect(Rect2(c + Vector2(-r * 0.72, r * 0.7), Vector2(r * 1.44, r * 0.26)), frame)
	if lit:
		ci.draw_circle(c + Vector2(0, r * 0.05), r * 0.3, Color(1, 1, 1, 0.9))
