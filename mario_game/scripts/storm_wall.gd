class_name StormWall
extends Node2D
## The storm that chases the panda through a chase stage: a dark, rumbling wall
## at the left edge of the screen, drawn by code. Its x position is the edge.

var height := 720.0
var tint := Color(0.25, 0.22, 0.4)
var _t := 0.0


func setup(level_height: float, theme: String) -> void:
	height = level_height
	z_index = 9
	tint = {"desert": Color(0.62, 0.45, 0.25), "snow": Color(0.78, 0.86, 0.98), "aurora": Color(0.6, 0.75, 0.95),
			"volcano": Color(0.55, 0.18, 0.12), "castle": Color(0.45, 0.14, 0.12), "candy": Color(0.75, 0.45, 0.7),
			"temple": Color(0.6, 0.48, 0.25)}.get(theme, Color(0.3, 0.28, 0.45))


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-2400.0, -200.0, 2400.0, height + 400.0), tint.darkened(0.25))
	var y := -120.0
	var i := 0
	while y < height + 120.0:
		var wob := sin(_t * 3.0 + i * 1.3) * 14.0
		var r := 58.0 + sin(i * 2.1) * 14.0
		draw_circle(Vector2(-30.0 + wob, y), r, tint)
		draw_circle(Vector2(-14.0 + wob * 0.6, y - 10.0), r * 0.55, tint.lightened(0.25))
		y += 70.0
		i += 1
	# A few flashes of lightning in the storm.
	if fmod(_t, 2.3) < 0.08:
		var x := -90.0 - fmod(_t * 37.0, 120.0)
		draw_polyline(PackedVector2Array([Vector2(x, 80), Vector2(x + 30, 200), Vector2(x - 10, 260), Vector2(x + 25, 420)]),
				Color(1, 0.95, 0.6, 0.9), 6.0)
