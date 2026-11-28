class_name Flyer
extends Enemy
## A bee (or a bat at night) that floats along a fixed path - either side to
## side or up and down. It can be stomped. The node origin is the body centre.

var origin: Vector2
var vertical := false
var travel := 150.0
var period := 4.5
var _wings: Array[Sprite2D] = []


func setup_flyer(p_level: Level, theme: String, is_vertical: bool) -> void:
	level = p_level
	kind = "flyer"
	vertical = is_vertical
	z_index = 3
	half_width = 24.0
	height = 40.0
	travel = (104.0 if vertical else 150.0) * (1.0 + Game.world_of(Game.current_level) * 0.012)
	period = 3.6 if vertical else 4.6
	var is_bat := theme in ["night", "cave", "swamp", "castle", "space"]
	for side: int in [-1, 1]:
		var wing := Sprite2D.new()
		wing.texture = Fx.themed("enemies/wing_%s.svg", theme)
		wing.scale = Vector2(0.5, 0.5)
		if is_bat:
			wing.position = Vector2(side * 16, -2)
			wing.scale.x = -0.5 * side
		else:
			wing.position = Vector2(-4 + side * 8, -14)
			wing.rotation = side * 0.35
		add_child(wing)
		_wings.append(wing)
	sprite = Sprite2D.new()
	sprite.texture = Fx.themed("enemies/flyer_%s.svg", theme)
	sprite.scale = _base_scale
	add_child(sprite)
	_t = randf() * period


func get_rect() -> Rect2:
	return Rect2(global_position.x - half_width, global_position.y - height * 0.5, half_width * 2.0, height)


func center() -> Vector2:
	return global_position


func _physics_process(delta: float) -> void:
	if dead or not level.is_awake(origin.x) or _tick_frozen(delta):
		return
	_t += delta * speed_scale()
	var a := _t * TAU / period
	if vertical:
		global_position = origin + Vector2(0, sin(a) * travel)
	else:
		global_position = origin + Vector2(sin(a) * travel, sin(_t * 3.1) * 8.0)
		var facing_left := cos(a) < 0.0
		sprite.flip_h = facing_left
	var flap := sin(_t * 34.0)
	for i in _wings.size():
		var side := -1.0 if i == 0 else 1.0
		if _wings[i].position.y < -8.0:
			_wings[i].rotation = side * (0.35 + flap * 0.45)
		else:
			_wings[i].scale.y = 0.5 * (0.75 + flap * 0.3)
	_check_player()
