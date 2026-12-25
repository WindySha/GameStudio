extends RefCounted
## Checks a level mechanically, from what the two pictures really paint:
##   - the right number of things and differences for its age group
##   - the two pictures differ in the listed things and in NOTHING else
##   - every difference can be seen: nothing painted later covers it
##   - every difference keeps away from the edge and from the other differences
##   - every tap zone is at least 64 dp on every supported screen, and larger than the thing
##   - a colour difference is also a difference for red-green colour-blind eyes and in
##     brightness (or it is marked as having a second cue)
## Returns a list of problems (empty = fine).

const Scene = preload("res://scripts/scene.gd")
const Layout = preload("res://scripts/layout.gd")
const Levels = preload("res://scripts/levels.gd")
const Pen = preload("res://scripts/art/pen.gd")

const TYPES := ["color", "count", "presence", "size", "direction", "shape"]
## Things and differences per age group: [min things, max things, min differences, max differences]
const TIERS := {1: [7, 10, 3, 3], 2: [11, 13, 4, 5], 3: [15, 17, 5, 6]}
## The smallest size of what changed, per age group (picture units of 800).
const MIN_CHANGE := {1: 60.0, 2: 32.0, 3: 22.0}
const MIN_DP := 64.0
const EDGE := 8.0            # a zone stays this far inside the picture
const EDGE_THING := 20.0     # what changed stays this far inside
const MAX_COVERED := 0.12    # share of a difference that later things may cover
## Screens the game must work on: [pixels wide, pixels high, pixels per dp, name]
const SCREENS := [
	[1280, 720, 1.0, "desktop window"],
	[2400, 1080, 3.0, "phone, sideways"],
	[1080, 2400, 3.0, "phone, upright"],
	[904, 2316, 2.5, "folding phone closed (cover screen)"],
	[2208, 1840, 2.5, "folding phone open, wide"],
	[1840, 2208, 2.5, "folding phone open, tall"],
	[2076, 2152, 2.5, "folding phone open, nearly square"],
	[2048, 1536, 2.0, "tablet"],
]


## The size the game draws in for a window of these pixels (stretch: canvas_items + expand, base 1280 x 720).
static func logical_size(px: Vector2) -> Vector2:
	var k := minf(px.x / 1280.0, px.y / 720.0)
	return px / k


## Side of a picture in dp on a screen from SCREENS (no cut-outs).
static func picture_dp(screen: Array) -> float:
	var px := Vector2(screen[0], screen[1])
	var size := logical_size(px)
	var lay := Layout.play(size, Rect2(Vector2.ZERO, size))
	return float(lay.pic) * (px.x / size.x) / float(screen[2])


static func check(level: Dictionary) -> Array:
	var out := []
	var n: int = level.n
	var tier := Levels.tier(n)
	var limits: Array = TIERS[tier]
	var objs: Array = level.objs
	var diffs: Array = level.diffs
	if objs.size() < limits[0] or objs.size() > limits[1]:
		out.append("%d things, expected %d to %d" % [objs.size(), limits[0], limits[1]])
	if diffs.size() < limits[2] or diffs.size() > limits[3]:
		out.append("%d differences, expected %d to %d" % [diffs.size(), limits[2], limits[3]])
	var ids := {}
	for o: Dictionary in objs:
		if ids.has(o.id):
			out.append("two things are called " + str(o.id))
		ids[o.id] = o
	var diff_ids := {}
	for d: Dictionary in diffs:
		if not ids.has(d.id):
			out.append("difference names an unknown thing: " + str(d.id))
		if diff_ids.has(d.id):
			out.append("two differences on the same thing: " + str(d.id))
		diff_ids[d.id] = d
		if not (d.t in TYPES):
			out.append("unknown kind of difference: " + str(d.t))
	if not out.is_empty():
		return out

	var left := Scene.record(level, Scene.LEFT)
	var right := Scene.record(level, Scene.RIGHT)
	for bad: Array in left.bad + right.bad:
		out.append("cannot paint %s: %s" % [bad[0], bad[1]])

	# 1. Nothing differs except the listed things.
	var all_ids := {}
	for id: String in left.order + right.order:
		all_ids[id] = true
	for id: String in all_ids:
		var a: Array = left.by_id.get(id, [])
		var b: Array = right.by_id.get(id, [])
		var same := a.size() == b.size()
		if same:
			for i in a.size():
				if Scene.cmd_key(a[i]) != Scene.cmd_key(b[i]):
					same = false
					break
		if diff_ids.has(id) and same:
			out.append("%s: the difference changes nothing" % id)
		elif not diff_ids.has(id) and not same:
			out.append("%s differs between the pictures but is not a listed difference" % id)
	# ... and the things are painted in the same order in both pictures.
	var order_l: Array = left.order.filter(func(id: String) -> bool: return right.by_id.has(id))
	var order_r: Array = right.order.filter(func(id: String) -> bool: return left.by_id.has(id))
	if order_l != order_r:
		out.append("the things are painted in a different order in the two pictures")

	# 2. The zones.
	var zones := Scene.zones(level)
	var smallest_dp := 1.0e9
	for screen: Array in SCREENS:
		smallest_dp = minf(smallest_dp, picture_dp(screen))
	for i in zones.size():
		var z: Dictionary = zones[i]
		var d: Dictionary = diffs[i]
		var name := "%s (%s)" % [z.id, z.type]
		if z.empty:
			out.append(name + ": nothing visible changes")
			continue
		var box: Rect2 = z.box
		if maxf(box.size.x, box.size.y) < MIN_CHANGE[tier]:
			out.append("%s: the change is only %.0f units big, too small for this age (%.0f)" % [name, maxf(box.size.x, box.size.y), MIN_CHANGE[tier]])
		# on every screen at least 64 dp
		var dp := 2.0 * minf(z.rx, z.ry) / Scene.SIZE * smallest_dp
		if dp < MIN_DP:
			out.append("%s: tap zone is %.0f dp on the smallest screen, needs %.0f" % [name, dp, MIN_DP])
		# larger than what changed
		var far := 0.0
		for corner: Vector2 in [box.position, box.end, Vector2(box.position.x, box.end.y), Vector2(box.end.x, box.position.y)]:
			far = maxf(far, ((corner - z.c) / Vector2(z.rx, z.ry)).length())
		var reach := 0.0
		for cmd: Array in Scene.changed_commands(left.by_id.get(z.id, []), right.by_id.get(z.id, [])):
			if (cmd[3] as Color).a < 0.3:
				continue
			for p: Vector2 in cmd[2]:
				reach = maxf(reach, ((p - z.c) / Vector2(z.rx, z.ry)).length())
		if reach > 0.97:
			out.append("%s: the tap zone is not larger than what changed (reaches %.2f of it)" % [name, reach])
		# away from the edge
		if z.c.x - z.rx < EDGE or z.c.y - z.ry < EDGE or z.c.x + z.rx > Scene.SIZE - EDGE or z.c.y + z.ry > Scene.SIZE - EDGE:
			out.append("%s: tap zone touches the edge (centre %.0f, %.0f, radius %.0f x %.0f)" % [name, z.c.x, z.c.y, z.rx, z.ry])
		if box.position.x < EDGE_THING or box.position.y < EDGE_THING or box.end.x > Scene.SIZE - EDGE_THING or box.end.y > Scene.SIZE - EDGE_THING:
			out.append("%s: the change is too close to the edge %s" % [name, str(box)])
		# apart from the other zones
		for j in range(i + 1, zones.size()):
			if _ellipses_touch(z, zones[j]):
				out.append("%s: tap zone overlaps the one of %s" % [name, zones[j].id])
		# not covered by anything painted later, in either picture
		for rec: Dictionary in [left, right]:
			var covered := _covered(rec, z.id, box)
			if covered > MAX_COVERED:
				out.append("%s: %.0f%% of it is covered by things in front" % [name, covered * 100.0])
				break
		# kinds of difference that need a closer look
		match d.t:
			"color":
				out.append_array(_check_colours(name, ids[d.id], d))
			"size":
				var s0: float = ids[d.id].get("s", 1.0)
				var s1: float = d.set.get("s", s0)
				var ratio := maxf(s0, s1) / maxf(0.01, minf(s0, s1))
				if ratio < 1.38:
					out.append("%s: sizes %.2f and %.2f are too alike" % [name, s0, s1])
	return out


static func _ellipses_touch(a: Dictionary, b: Dictionary) -> bool:
	if Scene.in_zone(a, b.c) or Scene.in_zone(b, a.c):
		return true
	for k in 72:
		var ang := TAU * k / 72.0
		var dir := Vector2(cos(ang), sin(ang))
		if Scene.in_zone(b, a.c + dir * Vector2(a.rx, a.ry)) or Scene.in_zone(a, b.c + dir * Vector2(b.rx, b.ry)):
			return true
	return false


## Share of "box" that the things painted after thing "id" cover (an upper estimate).
static func _covered(rec: Dictionary, id: String, box: Rect2) -> float:
	var at: int = rec.order.find(id)
	if at < 0:
		return 0.0
	var quad := PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)])
	var hidden := 0.0
	for k in range(at + 1, rec.order.size()):
		for cmd: Array in rec.by_id[rec.order[k]]:
			if cmd[1] != "f" or (cmd[3] as Color).a < 0.5:
				continue
			if not Pen.bounds(cmd[2]).intersects(box):
				continue
			for piece: PackedVector2Array in Geometry2D.intersect_polygons(quad, cmd[2]):
				if not Geometry2D.is_polygon_clockwise(piece):
					hidden += absf(Pen.area(piece))
	return hidden / maxf(1.0, box.get_area())


static func _check_colours(name: String, obj: Dictionary, d: Dictionary) -> Array:
	var out := []
	if d.get("cue", false):
		return out
	var any := false
	for key: String in d.set:
		if not (d.set[key] is Color):
			continue
		any = true
		if not (obj.get(key) is Color):
			out.append("%s: the first colour of '%s' must be written in the level, to compare" % [name, key])
			continue
		var a: Color = obj[key]
		var b: Color = d.set[key]
		var light := absf(lab(a).x - lab(b).x)
		var worst := minf(delta_e(simulate(a, "protan"), simulate(b, "protan")), delta_e(simulate(a, "deutan"), simulate(b, "deutan")))
		if light < 14.0 or worst < 28.0:
			out.append("%s: colours #%s and #%s are too alike for colour-blind eyes (brightness differs by %.0f, needs 14; colour-blind distance %.0f, needs 28)" % [name, a.to_html(false), b.to_html(false), light, worst])
	if not any:
		out.append(name + ": a colour difference without a colour")
	return out


# ------------------------------------------------------------------ colour science

static func _linear(v: float) -> float:
	return v / 12.92 if v <= 0.04045 else pow((v + 0.055) / 1.055, 2.4)


static func _srgb(v: float) -> float:
	var c := clampf(v, 0.0, 1.0)
	return c * 12.92 if c <= 0.0031308 else 1.055 * pow(c, 1.0 / 2.4) - 0.055


## How a colour looks without red cones ("protan") or green cones ("deutan"). Machado et al. 2009.
static func simulate(c: Color, kind: String) -> Color:
	var r := _linear(c.r)
	var g := _linear(c.g)
	var b := _linear(c.b)
	if kind == "protan":
		return Color(_srgb(0.152286 * r + 1.052583 * g - 0.204868 * b), _srgb(0.114503 * r + 0.786281 * g + 0.099216 * b), _srgb(-0.003882 * r - 0.048116 * g + 1.051998 * b))
	return Color(_srgb(0.367322 * r + 0.860646 * g - 0.227968 * b), _srgb(0.280085 * r + 0.672501 * g + 0.047413 * b), _srgb(-0.011820 * r + 0.042940 * g + 0.968881 * b))


## CIE L*a*b* (D65) as a Vector3(L, a, b).
static func lab(c: Color) -> Vector3:
	var r := _linear(c.r)
	var g := _linear(c.g)
	var b := _linear(c.b)
	var x := (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047
	var y := 0.2126 * r + 0.7152 * g + 0.0722 * b
	var z := (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883
	var f := func(t: float) -> float: return pow(t, 1.0 / 3.0) if t > 0.008856 else 7.787 * t + 16.0 / 116.0
	return Vector3(116.0 * f.call(y) - 16.0, 500.0 * (f.call(x) - f.call(y)), 200.0 * (f.call(y) - f.call(z)))


static func delta_e(a: Color, b: Color) -> float:
	return lab(a).distance_to(lab(b))
