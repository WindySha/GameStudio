class_name Rider
extends Enemy
## A grumpy little storm sprite that floats about in a cloud and lobs hailstones
## at the panda. Stomp it (or hit it with a rice ball) and the empty cloud
## drifts down - hop in to fly it for a while. The node origin is the cloud centre.

const TRACK_SPEED := 115.0
const RANGE := 4.5 * 64.0

var origin: Vector2
var interval := 2.6
var _throw := 1.6
var _windup := 0.0
var _body: Sprite2D
var _front: Sprite2D


func setup_rider(p_level: Level, pos: Vector2, difficulty: float) -> void:
	level = p_level
	kind = "rider"
	z_index = 3
	origin = pos
	position = pos
	half_width = 34.0
	height = 58.0
	interval = lerpf(3.0, 1.3, clampf(difficulty, 0.0, 1.0))
	sprite = Fx.sprite("enemies/cloud_ride.svg")
	add_child(sprite)
	_body = Fx.sprite("enemies/rider.svg")
	_body.position = Vector2(0, -22)
	add_child(_body)
	_front = Fx.sprite("enemies/cloud_ride_front.svg")
	add_child(_front)
	_t = randf() * 4.0
	_throw = randf_range(1.8, 2.6)


## Only the creature (the part above the cloud) counts.
func get_rect() -> Rect2:
	return Rect2(global_position.x - half_width, global_position.y - height + 6.0, half_width * 2.0, height)


func center() -> Vector2:
	return global_position + Vector2(0, -22)


func _physics_process(delta: float) -> void:
	if dead or not level.is_awake(global_position.x):
		return
	_t += delta
	var p := level.player
	var want_x := clampf(p.global_position.x, origin.x - RANGE, origin.x + RANGE)
	global_position.x = move_toward(global_position.x, want_x, TRACK_SPEED * delta)
	global_position.y = origin.y + sin(_t * 2.1) * 9.0
	_body.flip_h = p.global_position.x < global_position.x
	if _windup > 0.0:
		_windup -= delta
		_body.position.y = -22.0 - sin((0.45 - _windup) / 0.45 * PI) * 12.0
		if _windup <= 0.0:
			_fire(p)
	else:
		_throw -= delta
		if _throw <= 0.0 and absf(p.global_position.x - global_position.x) < 400.0 and p.control:
			_throw = interval
			_windup = 0.45
	_check_player()


func _fire(p: Player) -> void:
	var dx := p.global_position.x - global_position.x
	var shot := Shot.new()
	shot.setup(level, global_position + Vector2(0, -30), Vector2(clampf(dx * 0.9, -260.0, 260.0), -230.0))
	level.fx_layer.add_child(shot)
	Audio.play_sfx("whoosh", -12.0, 1.8, 0.1)


## A frozen cloud rider just tumbles out of its cloud.
func hit_by_snowball() -> bool:
	die()
	return true


func die() -> void:
	if dead:
		return
	dead = true
	Audio.play_sfx("stomp", -2.0, 1.1, 0.08)
	Fx.puff(level.fx_layer, center())
	Fx.burst(level.fx_layer, center(), "fx/ministar.svg", 5, Color(1, 0.92, 0.45), 240.0, 0.5, 0.45, 520.0)
	var cloud := CloudRide.new()
	cloud.setup(level, global_position, false)
	level.add_object(cloud)
	queue_free()
