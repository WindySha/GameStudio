class_name Updraft
extends Node2D
## A floor fan blowing a column of wind straight up. Inside the column the panda
## is lifted (see Player); at the top it can drift off sideways onto a ledge.

const T := 64
const HEIGHT_TILES := 7

var rect: Rect2
var _fan: Sprite2D
var _t := 0.0


func setup(level: Level, cell: Vector2i) -> void:
	position = level.cell_bottom(cell.x, cell.y)
	z_index = 1
	var top := cell.y
	while top > cell.y - HEIGHT_TILES and top > 0 and not level.is_solid(cell.x, top - 1):
		top -= 1
	rect = Rect2(cell.x * T - 6.0, top * T, T + 12.0, (cell.y + 1 - top) * T)
	var wind := CPUParticles2D.new()
	wind.texture = Fx.tex("fx/wind.svg")
	wind.amount = 14
	wind.lifetime = 1.1
	wind.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	wind.emission_rect_extents = Vector2(22, 4)
	wind.direction = Vector2.UP
	wind.spread = 4.0
	var speed := rect.size.y / 1.1
	wind.initial_velocity_min = speed * 0.8
	wind.initial_velocity_max = speed
	wind.gravity = Vector2.ZERO
	wind.scale_amount_min = 0.35
	wind.scale_amount_max = 0.55
	wind.color = Color(1, 1, 1, 0.55)
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.2, Color(1, 1, 1, 1))
	fade.add_point(0.75, Color(1, 1, 1, 0.8))
	wind.color_ramp = fade
	wind.position = Vector2(0, -20)
	wind.z_index = 6
	add_child(wind)
	_fan = Fx.sprite("items/fan.svg", true)
	add_child(_fan)


func _process(delta: float) -> void:
	_t += delta
	_fan.scale.x = 0.5 * (1.0 + sin(_t * 40.0) * 0.015)
