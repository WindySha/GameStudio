extends Node2D
## What every screen shares: it lays itself out again whenever the window changes shape
## (a phone turned, a folding phone opened), and it hands touches to its buttons.
## Only ONE finger counts: while it is down, other fingers and palms are ignored.

const Layout = preload("res://scripts/layout.gd")
const Btn = preload("res://scripts/ui/btn.gd")
const Pal = preload("res://scripts/art/pal.gd")
const Icons = preload("res://scripts/ui/icons.gd")

var main: Node
var buttons: Array = []
var size := Vector2(1280, 720)
var safe := Rect2(0, 0, 1280, 720)
var u := 2.0
var _finger := -1
var _finger_at := 0
var _held: Node2D = null


func _ready() -> void:
	get_viewport().size_changed.connect(_on_resized)
	_measure()
	build()
	relayout()


func _measure() -> void:
	size = get_viewport_rect().size
	safe = Game.safe_rect(get_viewport())
	u = Layout.unit(size)


func _on_resized() -> void:
	_measure()
	relayout()
	queue_redraw()


## Lays the screen out for a given size (the tests use this to fold and unfold a phone).
func apply_size(new_size: Vector2, new_safe: Rect2) -> void:
	size = new_size
	safe = new_safe
	u = Layout.unit(size)
	relayout()
	queue_redraw()


## Override: create the nodes once.
func build() -> void:
	pass


## Override: put everything in place for "size", "safe" and "u". Must not lose any state.
func relayout() -> void:
	pass


## Override: a tap that hit no button.
func tapped(_pos: Vector2) -> void:
	pass


func on_back() -> void:
	pass


func add_button(icon: String, color: Color, on_press: Callable, parent: Node = null) -> Node2D:
	var b: Node2D = Btn.new()
	b.icon = icon
	b.color = color
	b.on_press = on_press
	(parent if parent else self).add_child(b)
	buttons.append(b)
	return b


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		touch(event.index, event.pressed, event.position)


## One touch event (also called by the tests).
func touch(index: int, pressed: bool, pos: Vector2) -> void:
	var now := Time.get_ticks_msec()
	if pressed:
		# A finger that never reported its lift (the app lost focus) must not block for ever.
		if _finger != -1 and now - _finger_at < 5000:
			return
		_finger = index
		_finger_at = now
		for i in range(buttons.size() - 1, -1, -1):
			if buttons[i].hit(pos):
				_held = buttons[i]
				_held.press_down()
				return
		tapped(pos)
	elif index == _finger:
		_finger = -1
		if _held:
			var b := _held
			_held = null
			b.release(b.hit(pos))


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_finger = -1
		if _held:
			_held.release(false)
			_held = null


func text_size(text: String, font_size: int) -> Vector2:
	return Icons.font().get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)


## Text centred on a point, with a soft rim so it reads on any background.
func draw_text(ci: CanvasItem, text: String, center: Vector2, font_size: int, color: Color, rim := Color(1, 1, 1, 0.9), rim_size := -1) -> void:
	var f := Icons.font()
	var lines := text.split("\n")
	var lh := f.get_height(font_size) * 0.95
	var y := center.y - lh * lines.size() * 0.5 + f.get_ascent(font_size)
	for line in lines:
		var w := f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var at := Vector2(center.x - w * 0.5, y)
		if rim.a > 0.0:
			ci.draw_string_outline(f, at, line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, rim_size if rim_size > 0 else maxi(4, font_size / 4), rim)
		ci.draw_string(f, at, line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
		y += lh
