class_name Ember
extends Enemy
## A little flame that leaps straight up out of the lava every few seconds.
## It cannot be stomped or shot - wait for it to drop back, then jump.

const LEAP_TIME := 1.5
const PERIOD := 3.0

var column_x := 0.0
var peak_y := 0.0
var _base_y := 0.0


func setup_ember(p_level: Level, x: float, top_y: float) -> void:
	level = p_level
	kind = "ember"
	stompable = false
	z_index = 4
	half_width = 18.0
	height = 38.0
	column_x = x
	peak_y = top_y
	_base_y = level.liquid_y + 40.0
	sprite = Fx.sprite("enemies/ember.svg")
	add_child(sprite)
	position = Vector2(x, _base_y)
	_t = randf() * PERIOD


func get_rect() -> Rect2:
	return Rect2(global_position.x - half_width, global_position.y - height * 0.5, half_width * 2.0, height)


func center() -> Vector2:
	return global_position


func hit_by_bullet() -> bool:
	return false


func hit_by_snowball() -> bool:
	return false


func knocked_by_candy() -> bool:
	return false


func _physics_process(delta: float) -> void:
	if not level.is_awake(column_x):
		return
	_t = fmod(_t + delta, PERIOD)
	if _t > LEAP_TIME:
		position.y = _base_y
		sprite.visible = false
		return
	var k := _t / LEAP_TIME
	var was_hidden := not sprite.visible
	sprite.visible = true
	position = Vector2(column_x, lerpf(_base_y, peak_y, sin(k * PI)))
	sprite.flip_v = k > 0.5
	sprite.scale = _base_scale * Vector2(1.0 - absf(cos(k * PI)) * 0.15, 1.0 + absf(cos(k * PI)) * 0.2)
	if was_hidden:
		Fx.burst(level.fx_layer, Vector2(column_x, level.liquid_y), "fx/dot.svg", 6, Color(1.0, 0.7, 0.2, 0.95), 200.0, 0.45, 0.4, 600.0, 40.0)
	if position.y < level.liquid_y:
		_check_player()
