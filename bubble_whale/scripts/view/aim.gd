extends Node2D
## The dotted aim line. It draws the path that Board.trace() returned and nothing else:
## the dots, the two equal angles where the path meets a wall, and a ghost of the
## bubble where it will come to rest.

const Art = preload("res://scripts/view/art.gd")
const Board = preload("res://scripts/sim/board.gd")

const DOT_GAP := 0.46
const DOT_SIZE := 0.085

var trace := {}
var color := Color.WHITE
var bubble := 0
## Full: the whole path with bounces and the ghost. Short: only the first stretch.
var full := true
var short_length := 4.2
var ghost_at := Vector2.ZERO
var strength := 1.0
var _t := 0.0


func show_trace(p_trace: Dictionary, p_bubble: int, p_ghost: Vector2) -> void:
	trace = p_trace
	bubble = p_bubble
	color = Art.bubble_color(p_bubble)
	ghost_at = p_ghost
	visible = true
	queue_redraw()


func clear() -> void:
	if visible:
		visible = false
		trace = {}


func _process(delta: float) -> void:
	if visible:
		_t += delta
		queue_redraw()


func _draw() -> void:
	if trace.is_empty():
		return
	var pts: PackedVector2Array = trace.points
	var dot := Art.dot()
	var limit := INF if full else short_length
	var flow := fmod(_t * 1.1, DOT_GAP)
	var travelled := 0.0
	var next_dot := 0.75 + flow
	var count := 0
	for i in range(1, pts.size()):
		var a := pts[i - 1]
		var b := pts[i]
		var seg := a.distance_to(b)
		if seg < 1e-6:
			continue
		var dir := (b - a) / seg
		if not full and i > 1:
			break
		while next_dot < travelled + seg:
			if next_dot > limit:
				break
			# The last dots stop short of the ghost so it stays clear.
			if full and i == pts.size() - 1 and next_dot > travelled + seg - 0.55:
				break
			var p := a + dir * (next_dot - travelled)
			var fade := 1.0
			if not full:
				fade = clampf((limit - next_dot) / 1.4, 0.0, 1.0)
			var r := DOT_SIZE * (1.15 if count % 2 == 0 else 0.9)
			draw_texture_rect(dot, Rect2(p - Vector2(r, r) * 1.5, Vector2(r, r) * 3.0), false, Color(0.05, 0.12, 0.3, 0.3 * fade * strength))
			draw_texture_rect(dot, Rect2(p - Vector2(r, r) * 1.28, Vector2(r, r) * 2.56), false, Color(1, 1, 1, 0.95 * fade * strength))
			draw_texture_rect(dot, Rect2(p - Vector2(r, r) * 0.82, Vector2(r, r) * 1.64), false, Color(color, fade * strength))
			next_dot += DOT_GAP
			count += 1
		travelled += seg
		if full and i < pts.size() - 1:
			_draw_bounce(a, b, pts[i + 1])
	if full and trace.cell != Board.NO_CELL:
		var pulse := 0.5 + 0.5 * sin(_t * 5.0)
		var tex := Art.bubble(bubble)
		var s := 0.5 * (0.94 + 0.04 * pulse)
		draw_texture_rect(Art.glow(), Rect2(ghost_at - Vector2(0.8, 0.8), Vector2(1.6, 1.6)), false, Color(1, 1, 1, 0.3 + 0.2 * pulse))
		draw_texture_rect(tex, Rect2(ghost_at - Vector2(s, s), Vector2(s, s) * 2.0), false, Color(1, 1, 1, 0.55 + 0.15 * pulse))


## Where the path meets a wall: two slices of the same size, one for the way in and
## one for the way out, on either side of a little line that stands straight out from
## the wall. Angle in = angle out, without a word.
func _draw_bounce(from: Vector2, at: Vector2, to: Vector2) -> void:
	var into_board := 1.0 if at.x < from.x else -1.0  # away from the wall
	var normal := Vector2(into_board, 0.0)
	var d_in := (from - at).normalized()
	var d_out := (to - at).normalized()
	var radius := 0.82
	var slice := Color(1.0, 0.93, 0.5, 0.82 * strength)
	_wedge(at, normal, d_in, radius, slice)
	_wedge(at, normal, d_out, radius, slice)
	draw_line(at, at + normal * 1.05, Color(1, 1, 1, 0.9 * strength), 0.045, true)
	_arc(at, normal, d_in, radius, Color(1, 1, 1, 0.95 * strength))
	_arc(at, normal, d_out, radius, Color(1, 1, 1, 0.95 * strength))
	var pulse := 0.5 + 0.5 * sin(_t * 6.0)
	var r := 0.16 + 0.05 * pulse
	draw_texture_rect(Art.sparkle(), Rect2(at - Vector2(r, r) * 1.6, Vector2(r, r) * 3.2), false, Color(1, 1, 0.8, strength))


func _wedge(at: Vector2, a: Vector2, b: Vector2, radius: float, c: Color) -> void:
	var a0 := a.angle()
	var sweep := a.angle_to(b)
	if absf(sweep) < 0.02:
		return
	var pts := PackedVector2Array([at])
	var steps := 10
	for i in steps + 1:
		var ang := a0 + sweep * i / steps
		pts.append(at + Vector2(cos(ang), sin(ang)) * radius)
	draw_colored_polygon(pts, c)


func _arc(at: Vector2, a: Vector2, b: Vector2, radius: float, c: Color) -> void:
	var a0 := a.angle()
	var sweep := a.angle_to(b)
	var pts := PackedVector2Array()
	var steps := 10
	for i in steps + 1:
		var ang := a0 + sweep * i / steps
		pts.append(at + Vector2(cos(ang), sin(ang)) * radius)
	draw_polyline(pts, c, 0.04, true)
