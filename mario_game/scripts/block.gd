class_name Block
extends StaticBody2D
## A block the panda bumps from below (big or small):
##   SURPRISE  the glowing question block: a star and a prize pop out
##   ROBOT     appears after a few failed tries: calls the helper robot
## Afterwards it stays as a plain solid block.

enum Type { SURPRISE, ROBOT }

const T := 64

var level: Level
var cell := Vector2i.ZERO
var type: Type = Type.SURPRISE
var used := false
var _sprite: Sprite2D
var _glow: Sprite2D
var _hint: Label
var _t := 0.0


func setup(p_level: Level, p_cell: Vector2i, p_type: Type) -> void:
	level = p_level
	cell = p_cell
	type = p_type
	position = Vector2(cell.x * T + T * 0.5, cell.y * T + T * 0.5)
	collision_layer = 1
	collision_mask = 0
	z_index = 1
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(T, T)
	shape.shape = box
	add_child(shape)
	_glow = Fx.sprite("fx/glow.svg", false, 0.42)
	_glow.modulate = Color(1.0, 0.92, 0.5, 0.45) if type == Type.SURPRISE else Color(0.5, 0.9, 1.0, 0.6)
	add_child(_glow)
	_sprite = Fx.sprite("items/qblock.svg" if type == Type.SURPRISE else "items/robot_block.svg")
	add_child(_sprite)
	_t = cell.x * 0.7
	if type == Type.ROBOT:
		_hint = UI.label("顶一下：机器人来帮忙！", 24, Color.WHITE, 8)
		_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_hint.size = Vector2(320, 40)
		_hint.position = Vector2(-160, -96)
		_hint.z_index = 9
		add_child(_hint)


func _process(delta: float) -> void:
	if used:
		return
	_t += delta
	_glow.scale = Vector2(0.42, 0.42) * (1.0 + sin(_t * 4.0) * 0.08)
	if _hint:
		_hint.position.y = -96.0 + sin(_t * 3.0) * 5.0


## Hit from below. Returns true the first time.
func bump() -> bool:
	var tw := create_tween()
	tw.tween_property(_sprite, "position:y", -14.0, 0.07)
	tw.tween_property(_sprite, "position:y", 0.0, 0.14).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	if used:
		Audio.play_sfx("click", -4.0, 0.7)
		return false
	used = true
	Audio.play_sfx("bonk", -2.0)
	_glow.visible = false
	if type == Type.SURPRISE:
		_sprite.texture = Fx.tex("items/qblock_used.svg")
	else:
		_hint.queue_free()
		_hint = null
		var fade := create_tween()
		fade.tween_interval(0.2)
		fade.tween_property(_sprite, "modulate", Color(0.7, 0.75, 0.85), 0.3)
	return true
