extends RefCounted
## The pen every picture is drawn with: rounded shapes, a thick dark outline, a soft shadow
## on the lower right of every shape, and faces.
##
## It either draws on a CanvasItem (inside its _draw) or only writes down what it would
## draw ("recording"). The checker uses the recording to compare the two pictures of a level
## shape by shape and to measure where every object really is.
##
##   var pen := Pen.new()
##   pen.ci = self                      # inside _draw()
##   pen.push(Vector2(400, 500), Vector2(1.2, 1.2))
##   pen.ellipse(Vector2(0, -40), 30, 40, Color("f6a") )
##   pen.pop()

const INK := Color("4a2f3d")
const WHITE := Color("fffdf6")
const BLUSH := Color("ff8fa0")
const EYE := Color("33222c")

var ci: CanvasItem = null
var recording := false
## One entry per drawn primitive: [tag, kind ("f" fill, "l" line, "c" dot), points, colour, width]
var rec: Array = []
## Polygons that could not be triangulated (reported by the checker).
var bad: Array = []
var tag := ""
var xf := Transform2D.IDENTITY
var ink := INK
var lw := 5.0
var shading := true
var _stack: Array[Transform2D] = []


# ------------------------------------------------------------------ transform

func push(pos: Vector2, scale := Vector2.ONE, rot := 0.0) -> void:
	_stack.append(xf)
	xf = xf * Transform2D(rot, scale, 0.0, pos)


func pop() -> void:
	xf = _stack.pop_back()


func reset() -> void:
	_stack.clear()
	xf = Transform2D.IDENTITY


## How much the current transform enlarges things (for line widths).
func zoom() -> float:
	return sqrt(absf(xf.x.cross(xf.y)))


func _w(width: float) -> float:
	return width * pow(zoom(), 0.7)


# ------------------------------------------------------------------ low level

func _emit_fill(pts: PackedVector2Array, color: Color) -> void:
	if pts.size() < 3:
		return
	if Geometry2D.triangulate_polygon(pts).is_empty():
		bad.append([tag, pts.size()])
		return
	if recording:
		rec.append([tag, "f", pts, color, 0.0])
	if ci:
		ci.draw_colored_polygon(pts, color)


func _emit_line(pts: PackedVector2Array, color: Color, width: float) -> void:
	if pts.size() < 2:
		return
	if recording:
		rec.append([tag, "l", pts, color, width])
	if ci:
		ci.draw_polyline(pts, color, width, true)


func _emit_dot(c: Vector2, r: float, color: Color) -> void:
	if recording:
		rec.append([tag, "c", PackedVector2Array([c]), color, r])
	if ci:
		ci.draw_circle(c, r, color, true, -1.0, true)


func _fill(world: PackedVector2Array, color: Color, shade: bool) -> void:
	_emit_fill(world, color)
	if not (shade and shading) or color.a < 0.99:
		return
	var bb := bounds(world)
	var d := minf(bb.size.x, bb.size.y)
	if d < 16.0:
		return
	var off := (Vector2(-0.075, -0.095) * d).limit_length(13.0)
	var moved := Transform2D(0.0, off) * world
	var dark := color.lerp(ink, 0.17)
	dark.s = minf(1.0, dark.s * 1.08)
	for piece: PackedVector2Array in Geometry2D.clip_polygons(world, moved):
		if piece.size() < 3 or Geometry2D.is_polygon_clockwise(piece):
			continue
		if absf(area(piece)) < 6.0 or Geometry2D.triangulate_polygon(piece).is_empty():
			continue
		_emit_fill(piece, dark)


func _rim(world: PackedVector2Array, width: float, color: Color) -> void:
	var loop := world.duplicate()
	loop.append(world[0])
	loop.append(world[1])
	_emit_line(loop, color, width)


# ------------------------------------------------------------------ shapes

## Any closed shape given by its points (local coordinates). o = outline thickness factor.
func shape(pts: PackedVector2Array, fill: Color, o := 1.0, shade := true) -> void:
	var world := xf * pts
	if fill.a > 0.0:
		_fill(world, fill, shade)
	if o > 0.0:
		_rim(world, _w(lw * o), ink)


## Vertical colour bands across the whole picture: stops = [[y, colour], ...] from top to bottom.
func bands(stops: Array, x0 := 0.0, x1 := 800.0) -> void:
	for i in stops.size() - 1:
		var a: Array = stops[i]
		var b: Array = stops[i + 1]
		var pts := xf * PackedVector2Array([Vector2(x0, a[0]), Vector2(x1, a[0]), Vector2(x1, b[0]), Vector2(x0, b[0])])
		var cols := PackedColorArray([a[1], a[1], b[1], b[1]])
		if recording:
			rec.append([tag, "g", pts, a[1], 0.0])
			rec.append([tag, "g", pts, b[1], 1.0])
		if ci:
			ci.draw_polygon(pts, cols)


func ellipse(c: Vector2, rx: float, ry: float, fill: Color, rot := 0.0, o := 1.0, shade := true) -> void:
	shape(ell(c, rx, ry, rot), fill, o, shade)


func circle(c: Vector2, r: float, fill: Color, o := 1.0, shade := true) -> void:
	shape(ell(c, r, r), fill, o, shade)


func rect(r: Rect2, radius: float, fill: Color, o := 1.0, shade := true) -> void:
	shape(rrect(r, radius), fill, o, shade)


## Polygon with rounded corners.
func poly(points: Array, fill: Color, radius := 6.0, o := 1.0, shade := true) -> void:
	shape(rpoly(points, radius), fill, o, shade)


## Smooth closed blob through the points.
func blob(points: Array, fill: Color, o := 1.0, shade := true) -> void:
	shape(smooth(points, true), fill, o, shade)


## Flat patch without outline or shadow (cheeks, spots, highlights).
func patch(pts: PackedVector2Array, fill: Color) -> void:
	_emit_fill(xf * pts, fill)


func spot(c: Vector2, r: float, fill: Color) -> void:
	patch(ell(c, r, r, 0.0, 20), fill)


func oval(c: Vector2, rx: float, ry: float, fill: Color, rot := 0.0) -> void:
	patch(ell(c, rx, ry, rot, 24), fill)


## Open line with round ends. Width in scene units.
func stroke(pts: PackedVector2Array, color: Color, width: float) -> void:
	var world := xf * pts
	var w := _w(width)
	_emit_line(world, color, w)
	_emit_dot(world[0], w * 0.5, color)
	_emit_dot(world[world.size() - 1], w * 0.5, color)


func line(a: Vector2, b: Vector2, color: Color, width: float) -> void:
	stroke(PackedVector2Array([a, b]), color, width)


## Smooth open line through the points, in the outline colour by default.
func curve(points: Array, width := -1.0, color := Color(0, 0, 0, 0)) -> void:
	stroke(smooth(points, false), ink if color.a == 0.0 else color, lw if width < 0.0 else width)


func arc(c: Vector2, r: float, a0: float, a1: float, width := -1.0, color := Color(0, 0, 0, 0), ry := -1.0) -> void:
	stroke(arc_pts(c, r, a0, a1, 14, ry), ink if color.a == 0.0 else color, lw if width < 0.0 else width)


## White shine on something round.
func gloss(c: Vector2, rx: float, ry: float, rot := -0.6, alpha := 0.55) -> void:
	patch(ell(c, rx, ry, rot, 16), Color(1, 1, 1, alpha))


## Soft shadow on the ground under an object.
func ground_shadow(c: Vector2, rx: float, ry := -1.0, alpha := 0.16) -> void:
	patch(ell(c, rx, rx * 0.26 if ry < 0.0 else ry, 0.0, 24), Color(0.2, 0.12, 0.25, alpha))


# ------------------------------------------------------------------ faces

## A face: two eyes, cheeks and a mouth. u = half the distance from eye to eye, roughly.
## expr: happy, joy, o, sleep, wink, cat, shy, calm
func face(c: Vector2, u: float, expr := "happy", cheeks := true, look := Vector2.ZERO, mouth_dy := 0.36, eyes := true) -> void:
	var ex := u * 0.42
	var ey := 0.0
	var er := u * 0.125
	if cheeks:
		for side: float in [-1.0, 1.0]:
			oval(c + Vector2(side * u * 0.7, u * 0.3), u * 0.2, u * 0.14, Color(BLUSH, 0.6))
	for side: float in ([-1.0, 1.0] if eyes else []):
		var e := c + Vector2(side * ex, ey)
		var closed: bool = expr == "sleep" or expr == "joy" or (expr == "wink" and side > 0.0)
		if closed:
			var up := expr != "sleep"
			arc(e + Vector2(0, er * (0.5 if up else -0.2)), er * 1.15, PI if up else 0.0, TAU if up else PI, maxf(2.2, u * 0.075), EYE)
		else:
			oval(e + look * er * 0.5, er, er * 1.25, EYE)
			spot(e + look * er * 0.5 + Vector2(-er * 0.3, -er * 0.45), er * 0.38, WHITE)
	var m := c + Vector2(0, u * mouth_dy)
	var mw := maxf(2.2, u * 0.075)
	match expr:
		"joy":
			var pts := arc_pts(m + Vector2(0, -u * 0.06), u * 0.24, 0.0, PI, 12)
			patch(pts, Color("7a2f3f"))
			oval(m + Vector2(0, u * 0.1), u * 0.12, u * 0.07, Color("ff8a8a"))
			var loop := pts.duplicate()
			loop.append(pts[0])
			stroke(loop, EYE, mw)
		"o":
			oval(m + Vector2(0, u * 0.02), u * 0.09, u * 0.11, EYE)
		"cat":
			arc(m + Vector2(-u * 0.1, -u * 0.06), u * 0.1, 0.1, PI - 0.1, mw, EYE)
			arc(m + Vector2(u * 0.1, -u * 0.06), u * 0.1, 0.1, PI - 0.1, mw, EYE)
		"calm", "sleep":
			arc(m + Vector2(0, -u * 0.12), u * 0.13, 0.5, PI - 0.5, mw, EYE)
		"shy":
			arc(m + Vector2(0, -u * 0.1), u * 0.1, 0.3, PI - 0.3, mw, EYE)
		_:
			arc(m + Vector2(0, -u * 0.16), u * 0.24, 0.45, PI - 0.45, mw, EYE)


# ------------------------------------------------------------------ point makers (static)

static func ell(c: Vector2, rx: float, ry: float, rot := 0.0, n := 0) -> PackedVector2Array:
	if n <= 0:
		n = clampi(int(maxf(rx, ry) * 0.5) + 14, 16, 48)
	var pts := PackedVector2Array()
	pts.resize(n)
	var cr := cos(rot)
	var sr := sin(rot)
	for i in n:
		var a := TAU * i / n
		var p := Vector2(cos(a) * rx, sin(a) * ry)
		pts[i] = c + Vector2(p.x * cr - p.y * sr, p.x * sr + p.y * cr)
	return pts


static func arc_pts(c: Vector2, r: float, a0: float, a1: float, n := 14, ry := -1.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.resize(n + 1)
	var yr := r if ry < 0.0 else ry
	for i in n + 1:
		var a := lerpf(a0, a1, float(i) / n)
		pts[i] = c + Vector2(cos(a) * r, sin(a) * yr)
	return pts


static func rrect(r: Rect2, radius: float) -> PackedVector2Array:
	var rad := minf(radius, minf(r.size.x, r.size.y) * 0.5)
	if rad < 0.5:
		return PackedVector2Array([r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)])
	var pts := PackedVector2Array()
	var corners := [
		[r.position + Vector2(r.size.x - rad, rad), -PI / 2],
		[r.end - Vector2(rad, rad), 0.0],
		[r.position + Vector2(rad, r.size.y - rad), PI / 2],
		[r.position + Vector2(rad, rad), PI],
	]
	for corner: Array in corners:
		for i in 7:
			var a: float = corner[1] + (PI / 2) * i / 6.0
			pts.append(corner[0] + Vector2(cos(a), sin(a)) * rad)
	return pts


## Polygon with every corner rounded off.
static func rpoly(points: Array, radius: float) -> PackedVector2Array:
	var n := points.size()
	var pts := PackedVector2Array()
	for i in n:
		var p: Vector2 = points[i]
		var a: Vector2 = points[(i + n - 1) % n]
		var b: Vector2 = points[(i + 1) % n]
		var da := minf(radius, p.distance_to(a) * 0.45)
		var db := minf(radius, p.distance_to(b) * 0.45)
		if da < 0.6 or db < 0.6:
			pts.append(p)
			continue
		var p0 := p + (a - p).normalized() * da
		var p1 := p + (b - p).normalized() * db
		for k in 6:
			var t := k / 5.0
			pts.append(p0.lerp(p, t).lerp(p.lerp(p1, t), t))
	return pts


## Catmull-Rom curve through the points.
static func smooth(points: Array, closed: bool, per := 7) -> PackedVector2Array:
	var n := points.size()
	var pts := PackedVector2Array()
	var last := n if closed else n - 1
	for i in last:
		var p0: Vector2 = points[(i - 1 + n) % n] if closed else points[maxi(i - 1, 0)]
		var p1: Vector2 = points[i]
		var p2: Vector2 = points[(i + 1) % n] if closed else points[mini(i + 1, n - 1)]
		var p3: Vector2 = points[(i + 2) % n] if closed else points[mini(i + 2, n - 1)]
		for k in per:
			var t := float(k) / per
			pts.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t))
	if not closed:
		pts.append(points[n - 1])
	return pts


static func star(c: Vector2, r_out: float, r_in: float, n := 5, rot := 0.0, round := 0.3) -> PackedVector2Array:
	var raw := []
	for i in n * 2:
		var r := r_out if i % 2 == 0 else r_in
		raw.append(c + Vector2.UP.rotated(rot + PI * i / n) * r)
	return rpoly(raw, r_out * round)


static func heart(c: Vector2, s: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 40:
		var t := TAU * i / 40.0
		var x := 16.0 * pow(sin(t), 3)
		var y := -(13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t))
		pts.append(c + Vector2(x, y) * s / 17.0)
	return pts


## A leaf or petal from base point along +x (rotated by rot), length len, width wid.
static func leaf(base: Vector2, length: float, wid: float, rot: float, tip := 0.6) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := 12
	for i in n + 1:
		var t := float(i) / n
		pts.append(Vector2(t * length, -sin(pow(t, tip) * PI) * wid * 0.5))
	for i in range(n - 1, 0, -1):
		var t := float(i) / n
		pts.append(Vector2(t * length, sin(pow(t, tip) * PI) * wid * 0.5))
	return Transform2D(rot, base) * pts


static func bounds(pts: PackedVector2Array) -> Rect2:
	var r := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		r = r.expand(p)
	return r


static func area(pts: PackedVector2Array) -> float:
	var a := 0.0
	var n := pts.size()
	for i in n:
		a += pts[i].cross(pts[(i + 1) % n])
	return a * 0.5
