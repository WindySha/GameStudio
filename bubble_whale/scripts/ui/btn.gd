extends Control
## A button for small fingers: a round glossy face with a picture on it, or a card with
## whatever the screen puts inside. It squeezes when pressed and acts when let go.

const Art = preload("res://scripts/view/art.gd")
const UI = preload("res://scripts/ui/ui.gd")

signal pressed

## "round" (a picture on a glossy disc), "card" (a panel; the screen adds children),
## "pill" (a wide button with a picture and a word).
var shape := "round"
var kind := "aqua"
var icon_name := ""
var text := ""
## Draws the red stroke across the picture (a switch that is off).
var crossed := false
var locked := false
var card_color := Color(1, 1, 1, 0.92)
var card_border := Color(1, 1, 1, 1)
var _down := false
var _hover := false
var _squeeze := 0.0
var _tween: Tween


static func make(p_kind: String, p_icon: String, action: Callable, p_text := "") -> Control:
	var b: Control = load("res://scripts/ui/btn.gd").new()
	b.kind = p_kind
	b.icon_name = p_icon
	b.text = p_text
	b.pressed.connect(action)
	return b


static func card(action: Callable, color := Color(1, 1, 1, 0.92)) -> Control:
	var b: Control = load("res://scripts/ui/btn.gd").new()
	b.shape = "card"
	b.card_color = color
	b.pressed.connect(action)
	return b


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _ready() -> void:
	mouse_entered.connect(func() -> void:
		_hover = true
		queue_redraw())
	mouse_exited.connect(func() -> void:
		_hover = false
		_down = false
		_squeeze_to(0.0)
		queue_redraw())
	resized.connect(func() -> void:
		pivot_offset = size * 0.5
		queue_redraw())


func set_icon(p_icon: String, p_crossed := false) -> void:
	icon_name = p_icon
	crossed = p_crossed
	queue_redraw()


func set_text(p_text: String) -> void:
	text = p_text
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_down = true
			_squeeze_to(1.0)
		elif _down:
			_down = false
			_squeeze_to(0.0)
			if Rect2(Vector2.ZERO, size).has_point(event.position):
				press()
		accept_event()
	elif event is InputEventScreenTouch or event is InputEventScreenDrag:
		accept_event()


## What a tap does (also called by tests).
func press() -> void:
	if locked:
		Audio.sfx("locked")
		var tw := create_tween()
		tw.tween_property(self, "rotation", 0.06, 0.05)
		tw.tween_property(self, "rotation", -0.06, 0.08)
		tw.tween_property(self, "rotation", 0.0, 0.05)
		return
	Audio.sfx("tap")
	pressed.emit()


func _squeeze_to(v: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "_squeeze", v, 0.08)
	_tween.tween_callback(queue_redraw)


func _process(_delta: float) -> void:
	var want := Vector2.ONE * (1.0 - 0.08 * _squeeze + (0.03 if _hover and not _down else 0.0))
	if not scale.is_equal_approx(want):
		scale = want


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	match shape:
		"card":
			var radius := minf(size.x, size.y) * 0.14
			draw_style_box(UI.box(card_color, radius, card_border, maxf(3.0, radius * 0.14), radius * 0.5), r)
		"pill":
			var radius := size.y * 0.5
			var c := {"gold": [Color("ffd84d"), Color("e58a00")], "aqua": [Color("56c8f5"), Color("1a86c4")], "pink": [Color("ff8fbd"), Color("d8448a")], "green": [Color("6fd97a"), Color("22994a")]}
			var pair: Array = c.get(kind, c.aqua)
			draw_style_box(UI.box(pair[1], radius, Color(0, 0, 0, 0), 0.0, radius * 0.25), Rect2(r.position + Vector2(0, size.y * 0.07), r.size))
			draw_style_box(UI.box(pair[0], radius, Color(1, 1, 1, 0.8), maxf(2.0, size.y * 0.05)), r)
			draw_style_box(UI.box(Color(1, 1, 1, 0.3), radius * 0.6), Rect2(size.x * 0.08, size.y * 0.1, size.x * 0.84, size.y * 0.3))
			var font := get_theme_font("font", "Label")
			var fs := int(size.y * 0.42)
			var icon_w := size.y * 0.56 if icon_name != "" else 0.0
			var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var room := size.x - size.y * 0.5 - icon_w
			if tw > room:
				fs = int(fs * room / tw)
				tw = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var x := (size.x - tw - icon_w - (size.y * 0.12 if icon_w > 0.0 else 0.0)) * 0.5
			if icon_name != "":
				draw_texture_rect(Art.icon(icon_name), Rect2(x, (size.y - icon_w) * 0.5, icon_w, icon_w), false)
				x += icon_w + size.y * 0.12
			var base := (size.y + font.get_ascent(fs) - font.get_descent(fs)) * 0.5
			draw_string_outline(font, Vector2(x, base), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(fs * 0.2), UI.INK)
			draw_string(font, Vector2(x, base), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
		_:
			var side := minf(size.x, size.y)
			var face := Rect2((size - Vector2(side, side)) * 0.5, Vector2(side, side * 132.0 / 128.0))
			draw_texture_rect(Art.button(kind), face, false, Color(0.75, 0.78, 0.86) if locked else Color.WHITE)
			if text != "":
				var font := get_theme_font("font", "Label")
				var fs := int(side * (0.4 if text.length() <= 2 else 0.3))
				if text.is_valid_int():
					font = UI.digits()
					fs = int(side * 0.42)
				var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				var base := side * 0.47 + (font.get_ascent(fs) - font.get_descent(fs)) * 0.5
				var at := Vector2((size.x - tw) * 0.5, face.position.y + base)
				draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(fs * 0.22), UI.INK)
				draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
			elif icon_name != "":
				var k := side * 0.54
				var ir := Rect2(face.position + Vector2((side - k) * 0.5, side * 0.47 - k * 0.5), Vector2(k, k))
				draw_texture_rect(Art.icon(icon_name), Rect2(ir.position + Vector2(0, side * 0.025), ir.size), false, Color(0.05, 0.2, 0.4, 0.3))
				draw_texture_rect(Art.icon(icon_name), ir, false)
				if crossed:
					draw_texture_rect(Art.icon("off"), ir.grow(side * 0.06), false)
