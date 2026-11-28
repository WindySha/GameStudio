class_name TouchControls
extends CanvasLayer
## Big on-screen controls for phones and tablets. Hidden when there is no touch screen.
##
## Moving the panda works one of two ways (chosen in the settings):
##   stick    (default) a joystick: drag the ball inside the ring. Touching anywhere
##            in the lower-left part of the screen moves the ring under the thumb,
##            so it cannot be missed. While flying a cloud, up and down steer it.
##   buttons  the left / right arrow buttons of earlier versions.
## On the right there is always the jump button and - only while the panda can
## throw - a fire button next to it.

const DIR := "res://assets/sprites/ui/"
## How far the ball can be pulled from the centre of the ring (canvas pixels).
const STICK_REACH := 84.0
## Ball offsets below this fraction of the reach do nothing.
const DEAD_ZONE := 0.2
const BASE_SCALE := 0.66
const KNOB_SCALE := 0.62

var mode := "stick"
var _left: TouchScreenButton
var _right: TouchScreenButton
var _jump: TouchScreenButton
var _fire: TouchScreenButton
var _stick: Node2D
var _base: Sprite2D
var _knob: Sprite2D
## Where the ring rests, and where it is while a thumb holds it.
var _home := Vector2.ZERO
var _centre := Vector2.ZERO
## The finger on the stick (-1 = none) and the stick position (-1..1 on each axis).
var _finger := -1
var _vec := Vector2.ZERO
var _held := {}


func _ready() -> void:
	layer = 11
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not Game.is_touch():
		visible = false
		return
	_left = _button("left", "move_left", 0.5, true)
	_right = _button("right", "move_right", 0.5, true)
	_jump = _button("jump", "jump", 0.62, false)
	_fire = _button("fire", "fire", 0.46, false)
	_fire.visible = false
	_stick = Node2D.new()
	add_child(_stick)
	_base = Sprite2D.new()
	_base.texture = load(DIR + "joy_base.svg")
	_base.scale = Vector2(BASE_SCALE, BASE_SCALE)
	_stick.add_child(_base)
	_knob = Sprite2D.new()
	_knob.texture = load(DIR + "joy_knob.svg")
	_knob.scale = Vector2(KNOB_SCALE, KNOB_SCALE)
	_stick.add_child(_knob)
	get_viewport().size_changed.connect(_layout)
	Game.controls_changed.connect(_apply_mode)
	_layout()
	_apply_mode()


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
	b.process_mode = Node.PROCESS_MODE_PAUSABLE       # the buttons do nothing while paused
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
	_home = Vector2(m.x + 175.0, size.y - m.w - 140.0)
	if _finger < 0:
		_centre = _home
		_base.position = _home
		_knob.position = _home


func set_fire(on: bool) -> void:
	if _fire and _fire.visible != on:
		_fire.visible = on


## Shows the joystick or the arrow buttons, following the setting.
func _apply_mode() -> void:
	_release()
	mode = Game.controls_mode()
	_left.visible = mode == "buttons"
	_right.visible = mode == "buttons"
	_stick.visible = mode == "stick"
	_stick.modulate.a = 0.75


# ----------------------------------------------------------------- joystick --

## The part of the screen where a touch grabs the joystick: lower left, clear of
## the hearts and pocket buttons at the top.
func _in_zone(pos: Vector2) -> bool:
	var size := get_viewport().get_visible_rect().size
	return pos.x < size.x * 0.45 and pos.y > size.y * 0.32


func _input(event: InputEvent) -> void:
	if mode != "stick" or not visible or _stick == null:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and _finger < 0 and not get_tree().paused and _in_zone(touch.position):
			_finger = touch.index
			# A touch outside the ring moves the ring under the thumb.
			_centre = _home if touch.position.distance_to(_home) < STICK_REACH * 1.3 else touch.position
			_base.position = _centre
			_stick.modulate.a = 1.0
			_drag(touch.position)
		elif not touch.pressed and touch.index == _finger:
			_release()
	elif event is InputEventScreenDrag and (event as InputEventScreenDrag).index == _finger:
		_drag((event as InputEventScreenDrag).position)


func _drag(pos: Vector2) -> void:
	var d := pos - _centre
	if d.length() > STICK_REACH:
		d = d.normalized() * STICK_REACH
	_knob.position = _centre + d
	_vec = d / STICK_REACH
	_drive()


## Turns the stick position into the same actions the keyboard uses.
func _drive() -> void:
	var x := absf(_vec.x)
	# Past the dead zone the panda walks, and from a little over half way it runs flat out.
	var strength := 0.0 if x < DEAD_ZONE else lerpf(0.5, 1.0, clampf((x - DEAD_ZONE) / 0.4, 0.0, 1.0))
	_hold("move_right", strength if _vec.x > 0.0 else 0.0)
	_hold("move_left", strength if _vec.x < 0.0 else 0.0)
	_hold("move_down", 1.0 if _vec.y > 0.55 else 0.0)
	# Flying a cloud: pushing up climbs (like holding jump).
	var level := get_parent() as Level
	var flying := level != null and level.player != null and level.player.riding > 0.0
	_hold("jump", 1.0 if flying and _vec.y < -0.55 else 0.0)


func _hold(action: String, strength: float) -> void:
	if strength > 0.0:
		Input.action_press(action, strength)
		_held[action] = true
	elif _held.has(action):
		Input.action_release(action)
		_held.erase(action)


func _release() -> void:
	_finger = -1
	_vec = Vector2.ZERO
	for action: String in _held.keys():
		Input.action_release(action)
	_held.clear()
	if _knob == null:
		return
	_centre = _home
	_base.position = _home
	_stick.modulate.a = 0.75
	var tw := _knob.create_tween()
	tw.tween_property(_knob, "position", _home, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(_delta: float) -> void:
	if _finger < 0:
		return
	if get_tree().paused:
		_release()                    # don't leave the panda walking under the pause menu
	else:
		_drive()                      # whether up means "fly up" can change (got on / off a cloud)


func _exit_tree() -> void:
	for action: String in _held.keys():
		Input.action_release(action)
	_held.clear()
