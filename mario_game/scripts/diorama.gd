class_name Diorama
extends Node2D
## A strip of themed ground with a few decorations: the little stage used by
## the menu screens.

const GROUND_Y := 624.0

var _tops: Array[Texture2D] = []
var _fill: Texture2D


func setup(theme: String, seed_value := 2024) -> void:
	_tops = [Fx.themed("tiles/%s_14_0.svg", theme), Fx.themed("tiles/%s_14_1.svg", theme)]
	_fill = Fx.themed("tiles/%s_15_0.svg", theme)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in 30:
		var deco: Sprite2D
		if rng.randf() < 0.2:
			deco = _deco("deco/%%s_b%d.svg" % rng.randi_range(0, 1), theme)
		else:
			deco = _deco("deco/%%s_s%d.svg" % rng.randi_range(0, 3), theme)
		deco.position = Vector2(-150 + i * 105 + rng.randf_range(-30, 30), GROUND_Y + 6)
		deco.flip_h = rng.randf() < 0.5
		deco.show_behind_parent = true
		add_child(deco)
	queue_redraw()


func _deco(pattern: String, theme: String) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = Fx.themed(pattern, theme)
	s.scale = Vector2(0.5, 0.5)
	s.centered = false
	s.offset = Vector2(-s.texture.get_width() * 0.5, -s.texture.get_height())
	return s


func _draw() -> void:
	if _fill == null:
		return
	for i in range(-4, 52):
		draw_texture_rect(_tops[i & 1], Rect2(i * 64, GROUND_Y, 64, 64), false)
		for row in range(1, 9):
			var shade := 1.0 - minf(row, 5) * 0.035
			draw_texture_rect(_fill, Rect2(i * 64, GROUND_Y + row * 64, 64, 64), false, Color(shade, shade, shade))
