class_name Bullet
extends Node2D
## A rice ball (汤圆) thrown by the panda. It hops along the ground and knocks
## out the first creature it touches.

const T := 64
const GRAVITY := 1500.0
const BOUNCE := -380.0
const LIFE := 1.7
const MAX_BOUNCES := 4

var level: Level
var speed := Vector2.ZERO
var _life := LIFE
var _bounces := 0
var _sprite: Sprite2D


func setup(p_level: Level, pos: Vector2, p_speed: Vector2) -> void:
	level = p_level
	position = pos
	speed = p_speed
	z_index = 1
	_sprite = Fx.sprite("items/bullet.svg")
	add_child(_sprite)
	level.bullets += 1


func _exit_tree() -> void:
	if level:
		level.bullets -= 1


func _physics_process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		_pop()
		return
	speed.y = minf(speed.y + GRAVITY * delta, 800.0)
	var next := position + speed * delta
	var cx := int(floor(next.x / T))
	var cy := int(floor(next.y / T))
	# The floor (or a thin platform) under the ball: bounce.
	if speed.y > 0.0:
		var by := int(floor((next.y + 10.0) / T))
		if level.is_floor(cx, by) and position.y + 10.0 <= by * T + 12.0:
			next.y = by * T - 10.0
			speed.y = BOUNCE
			_bounces += 1
			if _bounces > MAX_BOUNCES:
				_pop()
				return
	if level.is_solid(int(floor((next.x + signf(speed.x) * 10.0) / T)), cy) or next.x < 0.0 or next.x > level.width_px \
			or next.y > level.height_px + 100.0 or level.in_lava(next):
		_pop()
		return
	position = next
	_sprite.rotation += signf(speed.x) * 14.0 * delta
	for e in level.enemies:
		if not is_instance_valid(e) or e.dead:
			continue
		if e.get_rect().grow(9.0).has_point(position) and e.hit_by_bullet():
			_pop()
			return


func _pop() -> void:
	Fx.burst(level.fx_layer, position, "fx/puff.svg", 4, Color(1, 1, 1, 0.9), 90.0, 0.3, 0.3, -20.0)
	queue_free()
