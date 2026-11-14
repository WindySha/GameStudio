class_name Brick
extends StaticBody2D
## A block that a grown panda smashes by jumping into it from below. Each one
## hides a star. A small panda just rattles it.

const T := 64

var level: Level
var cell := Vector2i.ZERO
var _sprite: Sprite2D


func setup(p_level: Level, p_cell: Vector2i) -> void:
	level = p_level
	cell = p_cell
	position = Vector2(cell.x * T + T * 0.5, cell.y * T + T * 0.5)
	collision_layer = 1
	collision_mask = 0
	z_index = 1
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(T, T)
	shape.shape = box
	add_child(shape)
	_sprite = Fx.sprite("items/brick.svg")
	add_child(_sprite)


func rattle() -> void:
	var tw := create_tween()
	tw.tween_property(_sprite, "position:y", -9.0, 0.07)
	tw.tween_property(_sprite, "position:y", 0.0, 0.12).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	Audio.play_sfx("click", -4.0, 0.7)


func smash() -> void:
	Audio.play_sfx("crumble", -3.0, 1.3)
	Fx.burst(level.fx_layer, position, "fx/brick_bit.svg", 6, Color.WHITE, 280.0, 0.6, 0.5, 900.0)
	queue_free()
