class_name CloudRide
extends Node2D
## An empty cloud. Touch it to climb in and fly (see Player.mount_cloud).
## A cloud won from a rider sinks to jumping height and fades after a while;
## the ones placed in bonus stages wait for ever.

const T := 64
const WAIT := 12.0

var level: Level
var _waits_forever := false
var _left := WAIT
var _rest_y := 0.0
var _t := 0.0
var _back: Sprite2D
var _front: Sprite2D


func setup(p_level: Level, pos: Vector2, forever: bool) -> void:
	level = p_level
	position = pos
	_waits_forever = forever
	z_index = 4
	_back = Fx.sprite("enemies/cloud_ride.svg")
	add_child(_back)
	_front = Fx.sprite("enemies/cloud_ride_front.svg")
	add_child(_front)
	_rest_y = pos.y
	if not forever:
		# Sink until it hangs about a tile and a half above the ground.
		var cx := int(floor(pos.x / T))
		for cy in range(int(floor(pos.y / T)), level.rows):
			if level.is_floor(cx, cy):
				_rest_y = maxf(pos.y, cy * T - 100.0)
				break


func _physics_process(delta: float) -> void:
	_t += delta
	position.y = move_toward(position.y, _rest_y, 90.0 * delta) + sin(_t * 2.4) * 0.35
	if not _waits_forever:
		_left -= delta
		modulate.a = 1.0 if (_left > 3.0 or fmod(_left, 0.3) > 0.15) else 0.35
		if _left <= 0.0:
			Fx.puff(level.fx_layer, position, Color(1, 1, 1, 0.9), 10)
			queue_free()
			return
	var p := level.player
	if p and p.control and p.riding <= 0.0 and level.state == "play":
		var mine := Rect2(position.x - 52.0, position.y - 34.0, 104.0, 60.0)
		if p.get_rect().intersects(mine):
			p.global_position = position + Vector2(0, 14)
			p.mount_cloud()
			queue_free()
