class_name Mover
extends AnimatableBody2D
## A three-tile-wide platform that glides back and forth between two points.
## The panda can jump up through it from below.

const T := 64
const WIDTH := 3 * T

var from_pos: Vector2
var to_pos: Vector2
var period := 5.0
var _t := 0.0


func setup(cell: Vector2i, travel: Vector2i, seconds: float, start_phase := 0.0) -> void:
	from_pos = Vector2(cell.x * T + WIDTH * 0.5, cell.y * T + 14.0)
	to_pos = from_pos + Vector2(travel) * T
	period = maxf(seconds, 1.0)
	_t = start_phase * period
	position = _where()
	collision_layer = 1
	collision_mask = 0
	sync_to_physics = true
	z_index = 2
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(WIDTH - 10.0, 24.0)
	shape.shape = box
	shape.one_way_collision = true
	shape.one_way_collision_margin = 8.0
	add_child(shape)
	var sprite := Fx.sprite("items/mover_h.svg" if travel.y == 0 else "items/mover_v.svg")
	sprite.position = Vector2(0, 2)
	add_child(sprite)


func _where() -> Vector2:
	return from_pos.lerp(to_pos, 0.5 - 0.5 * cos(_t * TAU / period))


func _physics_process(delta: float) -> void:
	_t += delta
	position = _where()


## Rectangle swept by the top surface over a whole cycle (used by the auto-play bot).
func top_y() -> float:
	return position.y - 12.0
