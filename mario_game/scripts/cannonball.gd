class_name Cannonball
extends Enemy
## A cannonball flying straight along. It can be stomped (a good bounce!) or
## knocked out with a rice ball. The node origin is the ball's centre.

var vx := 0.0
var _life := 7.0


func setup_ball(p_level: Level, pos: Vector2, side: int, difficulty: float) -> void:
	level = p_level
	kind = "cannonball"
	stompable = true
	z_index = 4
	half_width = 18.0
	height = 34.0
	position = pos
	vx = side * lerpf(200.0, 330.0, clampf(difficulty, 0.0, 1.0))
	sprite = Fx.sprite("enemies/cannonball.svg")
	sprite.flip_h = side > 0
	add_child(sprite)


func get_rect() -> Rect2:
	return Rect2(global_position.x - half_width, global_position.y - height * 0.5, half_width * 2.0, height)


func center() -> Vector2:
	return global_position


func _physics_process(delta: float) -> void:
	if dead:
		return
	_life -= delta
	position.x += vx * delta
	position.y += sin(_life * 9.0) * 0.4
	var cx := int(floor((position.x + signf(vx) * 16.0) / T))
	var cy := int(floor(position.y / T))
	if _life <= 0.0 or level.is_solid(cx, cy) or position.x < -40.0 or position.x > level.width_px + 40.0:
		_burst()
		return
	_check_player()


func hit_by_snowball() -> bool:
	die()
	return true


func _burst() -> void:
	dead = true
	Fx.puff(level.fx_layer, position, Color(0.8, 0.8, 0.85, 0.9), 6)
	queue_free()
