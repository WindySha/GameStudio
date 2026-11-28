class_name Swimmer
extends Enemy
## Water creatures: a fish that swims from side to side and a jellyfish that
## bobs up and down. Both can be stomped (or hit with a rice ball). The node
## origin is the body centre.

var origin: Vector2
var vertical := false
var travel := 96.0
var period := 4.2


func setup_swimmer(p_level: Level, is_jelly: bool) -> void:
	level = p_level
	kind = "jelly" if is_jelly else "fish"
	vertical = is_jelly
	z_index = 3
	half_width = 22.0 if is_jelly else 26.0
	height = 44.0 if is_jelly else 36.0
	travel = 100.0 if is_jelly else 96.0
	period = 3.8 if is_jelly else 4.4
	sprite = Fx.sprite("enemies/jelly.svg" if is_jelly else "enemies/fish.svg")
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
		global_position = origin + Vector2(sin(_t * 1.3) * 6.0, sin(a) * travel)
		var pulse := sin(a * 2.0) * 0.08
		sprite.scale = _base_scale * Vector2(1.0 - pulse, 1.0 + pulse)
	else:
		global_position = origin + Vector2(sin(a) * travel, sin(_t * 2.2) * 6.0)
		sprite.flip_h = cos(a) < 0.0
	_check_player()
