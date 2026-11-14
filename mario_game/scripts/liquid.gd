class_name Liquid
extends Node2D
## Draws the water or lava of a level: every empty cell below the surface line
## is filled, and the surface gets a gentle animated wave.

const T := 64
const WATER := Color(0.22, 0.58, 1.0, 0.32)
const WATER_TOP := Color(0.85, 0.96, 1.0, 0.85)
const LAVA := Color(1.0, 0.36, 0.08, 0.96)
const LAVA_TOP := Color(1.0, 0.86, 0.3, 1.0)

var level: Level
var is_lava := false
## Filled rectangles (merged runs of empty cells), sorted by x.
var _rects: Array[Rect2] = []
## Stretches of open surface: Vector2(x0, x1).
var _surface: Array[Vector2] = []
var _t := 0.0


func setup(p_level: Level) -> void:
	level = p_level
	is_lava = level.liquid == "lava"
	z_index = 6
	var y0 := level.liquid_y
	var first := int(floor(y0 / T))
	for cy in range(maxi(first, 0), level.rows):
		var x := 0
		while x < level.cols:
			if level.is_solid(x, cy):
				x += 1
				continue
			var x1 := x
			while x1 + 1 < level.cols and not level.is_solid(x1 + 1, cy):
				x1 += 1
			var top := maxf(cy * T, y0)
			var bottom := (cy + 1) * T + (600.0 if cy == level.rows - 1 else 0.0)
			_rects.append(Rect2(x * T, top, (x1 - x + 1) * T, bottom - top))
			if cy == first:
				# The wavy surface line only where there is open air above.
				var sx := x
				while sx <= x1:
					if level.is_solid(sx, cy - 1):
						sx += 1
						continue
					var ex := sx
					while ex + 1 <= x1 and not level.is_solid(ex + 1, cy - 1):
						ex += 1
					_surface.append(Vector2(sx * T, (ex + 1) * T))
					sx = ex + 1
			x = x1 + 1


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var view := get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	var body := LAVA if is_lava else WATER
	for r in _rects:
		if r.end.x < view.position.x or r.position.x > view.end.x:
			continue
		draw_rect(r, body)
	var y0 := level.liquid_y
	var crest := LAVA_TOP if is_lava else WATER_TOP
	for s in _surface:
		var a := maxf(s.x, view.position.x - 32.0)
		var b := minf(s.y, view.end.x + 32.0)
		if b <= a:
			continue
		var pts := PackedVector2Array()
		var x := a
		while x < b:
			pts.append(Vector2(x, y0 + _wave(x)))
			x += 16.0
		pts.append(Vector2(b, y0 + _wave(b)))
		if pts.size() >= 2:
			draw_polyline(pts, crest, 6.0 if is_lava else 4.0)
			if is_lava:
				var glow := PackedVector2Array()
				for q in pts:
					glow.append(q + Vector2(0, 9.0))
				draw_polyline(glow, Color(1.0, 0.62, 0.15, 0.9), 8.0)


func _wave(x: float) -> float:
	return sin(x * 0.045 + _t * (1.4 if is_lava else 2.2)) * (2.5 if is_lava else 3.5)
