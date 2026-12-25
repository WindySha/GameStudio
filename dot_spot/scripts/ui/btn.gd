extends Node2D
## A big round (or rounded) button with a picture on it. No text needed.
## The screen it belongs to tells it about touches (see ui/screen.gd).

const Icons = preload("res://scripts/ui/icons.gd")
const Dotty = preload("res://scripts/art/dotty.gd")

var icon := "play"
var color := Color("ff9a3d")
var icon_color := Color.WHITE
var radius := 40.0             # half the size, in screen units; set by the screen's layout
var round := true
var off := false               # a setting that is switched off: a line through the icon
var enabled := true
var on_press := Callable()
var pulse := false             # gently breathes to invite a tap
var dotty: Node2D = null       # the hint button carries Dotty
var _down := false
var _squash := 1.0
var _t := 0.0


func _ready() -> void:
	if icon == "dotty":
		dotty = Dotty.new()
		dotty.bust = true
		add_child(dotty)
	set_process(pulse or icon == "dotty")


func set_radius(r: float) -> void:
	radius = r
	if dotty:
		dotty.scale = Vector2.ONE * r / 50.0
		dotty.position = Vector2(0, r * 2.05)
	queue_redraw()


func hit(global_pos: Vector2) -> bool:
	if not enabled or not is_visible_in_tree():
		return false
	var p := to_local(global_pos)
	return p.length() <= radius * 1.2 if round else (absf(p.x) <= radius * 1.15 and absf(p.y) <= radius * 1.15)


func press_down() -> void:
	_down = true
	_squash = 0.9
	queue_redraw()


func release(inside: bool) -> void:
	_down = false
	var tw := create_tween()
	tw.tween_property(self, "_squash", 1.08, 0.08)
	tw.tween_property(self, "_squash", 1.0, 0.12)
	tw.tween_callback(queue_redraw)
	set_process(true)
	if inside and on_press.is_valid():
		Audio.sfx("tap")
		on_press.call()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if not pulse and dotty == null and _squash == 1.0 and not _down:
		set_process(false)


func _draw() -> void:
	var k := _squash * (1.0 + (0.045 * sin(_t * 3.2) if pulse else 0.0))
	var r := radius * k
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var face := color if enabled else Color("c9c4d4")
	var edge := face.darkened(0.22)
	var drop := 0.0 if _down else r * 0.13
	if round:
		draw_circle(Vector2(0, r * 0.2), r * 1.02, Color(0.25, 0.15, 0.3, 0.16), true, -1.0, true)
		draw_circle(Vector2(0, r * 0.13), r, edge, true, -1.0, true)
		draw_circle(Vector2(0, r * 0.13 - drop), r, face, true, -1.0, true)
		draw_arc(Vector2(0, r * 0.13 - drop), r * 0.8, PI * 1.12, PI * 1.6, 12, Color(1, 1, 1, 0.4), r * 0.09, true)
	else:
		var sb := Icons._box(edge, r * 0.36)
		draw_style_box(Icons._box(Color(0.25, 0.15, 0.3, 0.16), r * 0.36), Rect2(-r * 1.02, -r * 0.82, r * 2.04, r * 2.04))
		draw_style_box(sb, Rect2(-r, -r + r * 0.13, r * 2, r * 2))
		draw_style_box(Icons._box(face, r * 0.36), Rect2(-r, -r + r * 0.13 - drop, r * 2, r * 2))
	if dotty:
		dotty.scale = Vector2.ONE * r / 50.0
		dotty.position = Vector2(0, r * 2.05 - drop)
	else:
		draw_set_transform(Vector2(0, r * 0.13 - drop), 0.0, Vector2.ONE)
		Icons.draw(self, icon, r * 0.5, icon_color, off)
