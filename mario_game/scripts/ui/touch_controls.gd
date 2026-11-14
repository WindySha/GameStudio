class_name TouchControls
extends CanvasLayer
## Big on-screen buttons for phones and tablets: left / right on the left side,
## jump on the right, and - only while the panda can throw rice balls - a fire
## button next to jump. Hidden when there is no touch screen.

const DIR := "res://assets/sprites/ui/"

var _left: TouchScreenButton
var _right: TouchScreenButton
var _jump: TouchScreenButton
var _fire: TouchScreenButton


func _ready() -> void:
	layer = 11
	if not Game.is_touch():
		visible = false
		return
	_left = _button("left", "move_left", 0.5, true)
	_right = _button("right", "move_right", 0.5, true)
	_jump = _button("jump", "jump", 0.62, false)
	_fire = _button("fire", "fire", 0.46, false)
	_fire.visible = false
	get_viewport().size_changed.connect(_layout)
	_layout()


func _button(icon: String, action: String, button_scale: float, passby: bool) -> TouchScreenButton:
	var b := TouchScreenButton.new()
	if not ResourceLoader.exists(DIR + "touch_%s.svg" % icon):
		icon = "jump"
	b.texture_normal = load(DIR + "touch_%s.svg" % icon)
	b.texture_pressed = load(DIR + "touch_%s_down.svg" % icon)
	b.action = action
	# Sliding a thumb from one arrow to the other should switch direction without lifting.
	b.passby_press = passby
	var hit := CircleShape2D.new()
	hit.radius = 172.0
	b.shape = hit
	b.shape_centered = true
	b.shape_visible = false
	b.scale = Vector2(button_scale, button_scale)
	add_child(b)
	return b


func _place(b: TouchScreenButton, center: Vector2) -> void:
	b.position = center - b.texture_normal.get_size() * b.scale * 0.5


func _layout() -> void:
	var size := get_viewport().get_visible_rect().size
	var m := UI.safe_margins(get_viewport())
	var y := size.y - m.w - 100.0
	_place(_left, Vector2(m.x + 100.0, y))
	_place(_right, Vector2(m.x + 290.0, y))
	_place(_jump, Vector2(size.x - m.z - 125.0, y - 14.0))
	_place(_fire, Vector2(size.x - m.z - 310.0, y + 18.0))


func set_fire(on: bool) -> void:
	if _fire and _fire.visible != on:
		_fire.visible = on
