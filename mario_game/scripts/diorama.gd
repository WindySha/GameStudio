class_name Diorama
extends Node2D
## A strip of themed ground with a few decorations: the little stage used by
## the menu screens.

const GROUND_Y := 624.0

var _tops: Array[Texture2D] = []
var _fill: Texture2D


func setup(theme: String, seed_value := 2024) -> void:
	var dir := "res://assets/sprites/tiles/%s_" % theme
	_tops = [load(dir + "14_0.svg"), load(dir + "14_1.svg")]
	_fill = load(dir + "15_0.svg")
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in 30:
		var deco: Sprite2D
		if rng.randf() < 0.2:
			deco = Fx.sprite("deco/%s_b%d.svg" % [theme, rng.randi_range(0, 1)], true)
		else:
			deco = Fx.sprite("deco/%s_s%d.svg" % [theme, rng.randi_range(0, 3)], true)
		deco.position = Vector2(-150 + i * 105 + rng.randf_range(-30, 30), GROUND_Y + 6)
		deco.flip_h = rng.randf() < 0.5
		deco.show_behind_parent = true
		add_child(deco)
	queue_redraw()


func _draw() -> void:
	if _fill == null:
		return
	for i in range(-4, 52):
		draw_texture_rect(_tops[i & 1], Rect2(i * 64, GROUND_Y, 64, 64), false)
		for row in range(1, 9):
			var shade := 1.0 - minf(row, 5) * 0.035
			draw_texture_rect(_fill, Rect2(i * 64, GROUND_Y + row * 64, 64, 64), false, Color(shade, shade, shade))
