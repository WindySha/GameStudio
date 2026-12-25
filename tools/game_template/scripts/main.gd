extends Node2D
## A tiny game that already works on every platform: tap the star, it jumps somewhere else.
## Replace it with your own.

const RADIUS := 60.0

var score := 0
var star := Vector2(640, 420)
var label := Label.new()


func _ready() -> void:
	label.position = Vector2(48, 32)
	label.add_theme_font_size_override("font_size", 44)
	add_child(label)
	_show_score()


func _process(_delta: float) -> void:
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	# Touches arrive as mouse clicks, too: see "pointing" in project.godot.
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if event.position.distance_to(star) < RADIUS * 1.3:
			score += 1
			_show_score()
			_move_star()


func _move_star() -> void:
	var area := get_viewport_rect().size
	star = Vector2(
		randf_range(RADIUS * 2, area.x - RADIUS * 2), randf_range(RADIUS * 3, area.y - RADIUS * 2))


func _show_score() -> void:
	label.text = "%s\n点到了 %d 颗星星" % [ProjectSettings.get_setting("application/config/name"), score]


func _draw() -> void:
	var beat := 1.0 + 0.08 * sin(Time.get_ticks_msec() / 200.0)
	var points := PackedVector2Array()
	for i in 10:
		var length := RADIUS * beat * (1.0 if i % 2 == 0 else 0.48)
		points.append(star + Vector2.UP.rotated(TAU * i / 10.0) * length)
	draw_colored_polygon(points, Color("#ffd34d"))
