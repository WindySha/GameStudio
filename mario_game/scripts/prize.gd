class_name Prize
extends Node2D
## What pops out of a surprise block: it jumps up, then flies to the panda by
## itself, so nothing can be lost down a pit. `kind` is a pocket kind (1-7) or
## 0 for a heart.

var level: Level
var kind := 0
var _sprite: Sprite2D
var _t := 0.0


func setup(p_level: Level, pos: Vector2, p_kind: int) -> void:
	level = p_level
	kind = p_kind
	position = pos
	z_index = 7
	_sprite = Fx.sprite("items/heart.svg" if kind == 0 else Game.ITEM_ICONS[kind - 1])
	add_child(_sprite)
	scale = Vector2(0.3, 0.3)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "position:y", pos.y - 80.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_t += delta
	if _t < 0.55:
		return
	var target := level.player.center()
	position = position.move_toward(target, (500.0 + _t * 900.0) * delta)
	if position.distance_to(target) < 24.0 or _t > 2.5:
		if kind == 0:
			level.player.heal()
			Audio.play_sfx("heart")
		else:
			level.player.collect_power(kind)
		Fx.sparkle(level.fx_layer, position, Color(1, 0.95, 0.6), 10)
		queue_free()
