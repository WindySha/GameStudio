class_name FireBar
extends StaticBody2D
## A stone block with a chain of fireballs going round it. Watch for the gap,
## then go! The block itself is solid; the fire cannot be stomped or shot.

const T := 64
const FIRST := 40.0
const SPACING := 27.0
const RADIUS := 13.0

var level: Level
var spin := 1.6
var angle := 0.0
var _balls: Array[Sprite2D] = []


func setup(p_level: Level, cell: Vector2i, length: int, speed: float) -> void:
	level = p_level
	position = Vector2(cell.x * T + T * 0.5, cell.y * T + T * 0.5)
	collision_layer = 1
	collision_mask = 0
	z_index = 4
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(T, T)
	shape.shape = box
	add_child(shape)
	add_child(Fx.sprite("items/firebar_hub.svg"))
	spin = speed
	angle = fmod(cell.x * 1.7 + cell.y, TAU)
	for i in length:
		var ball := Fx.sprite("fx/fireball.svg")
		ball.z_index = 1
		add_child(ball)
		_balls.append(ball)
	_place()


func reach() -> float:
	return FIRST + SPACING * (_balls.size() - 1) + RADIUS


func _place() -> void:
	var dir := Vector2.from_angle(angle)
	for i in _balls.size():
		_balls[i].position = dir * (FIRST + SPACING * i)
		_balls[i].rotation = angle * 3.0


func _physics_process(delta: float) -> void:
	if not level.is_awake(position.x):
		return
	angle = fmod(angle + spin * delta, TAU)
	_place()
	var p := level.player
	if not p.control or p.global_position.distance_to(position) > reach() + 70.0:
		return
	var r := p.get_rect().grow(-4.0)
	for ball in _balls:
		var c := position + ball.position
		var nearest := Vector2(clampf(c.x, r.position.x, r.end.x), clampf(c.y, r.position.y, r.end.y))
		if nearest.distance_to(c) < RADIUS:
			p.hurt(c)
			return
