extends RefCounted
## One picture = the background of a level + its list of things. The right picture is the
## left one with the level's differences applied; both are painted by the same code.
##
## Also works out, from what is really painted, where each difference is (its "zone").

const Pen = preload("res://scripts/art/pen.gd")
const Kit = preload("res://scripts/art/kit.gd")
const Backdrops = preload("res://scripts/art/backdrops.gd")

const SIZE := 800.0
## Smallest half-width of a tap zone, in picture units (the picture is 800 wide). On the
## smallest phone layout a picture is about 340 dp wide, so 82 units = 35 dp = a 70 dp zone.
const MIN_R := 82.0
const LEFT := 0
const RIGHT := 1

static var _zone_cache := {}


## The things of one picture, differences applied for the right one.
static func objects(level: Dictionary, side: int) -> Array:
	var over := {}
	if side == RIGHT:
		for d: Dictionary in level.diffs:
			over[d.id] = d.set
	var out := []
	for o: Dictionary in level.objs:
		var q: Dictionary = o.duplicate(true)
		if over.has(o.id):
			q.merge(over[o.id], true)
		out.append(q)
	return out


static func paint_object(pen: Pen, o: Dictionary) -> void:
	if o.get("hide", false):
		return
	pen.tag = o.id
	var s: float = o.get("s", 1.0)
	pen.push(Vector2(o.x, o.y), Vector2(-s if o.get("flip", false) else s, s), deg_to_rad(o.get("rot", 0.0)))
	if not Kit.draw(pen, o.k, o):
		pen.bad.append([o.id, "unknown kind " + str(o.k)])
	pen.pop()


static func paint_background(pen: Pen, level: Dictionary) -> void:
	pen.reset()
	Backdrops.draw(pen, level.bg)


static func paint_objects(pen: Pen, level: Dictionary, side: int) -> void:
	pen.reset()
	for o: Dictionary in objects(level, side):
		paint_object(pen, o)


## Everything one picture paints, as a list per thing: {"order": [ids], "by_id": {id: [commands]}, "bad": [...]}
static func record(level: Dictionary, side: int) -> Dictionary:
	var pen := Pen.new()
	pen.recording = true
	paint_background(pen, level)
	paint_objects(pen, level, side)
	var by_id := {}
	var order := []
	for cmd: Array in pen.rec:
		if not by_id.has(cmd[0]):
			by_id[cmd[0]] = []
			order.append(cmd[0])
		by_id[cmd[0]].append(cmd)
	return {"order": order, "by_id": by_id, "bad": pen.bad}


static func cmd_key(cmd: Array) -> String:
	var parts := PackedStringArray([cmd[1], (cmd[3] as Color).to_html(), "%.2f" % cmd[4]])
	for p: Vector2 in cmd[2]:
		parts.append("%.2f,%.2f" % [p.x, p.y])
	return "|".join(parts)


static func cmd_bounds(cmd: Array) -> Rect2:
	var r := Pen.bounds(cmd[2])
	if cmd[1] == "l":
		return r.grow(cmd[4] * 0.5)
	if cmd[1] == "c":
		return r.grow(cmd[4])
	return r


## The commands of a thing that are in one picture but not in the other.
static func changed_commands(a: Array, b: Array) -> Array:
	var count := {}
	for cmd: Array in b:
		var k := cmd_key(cmd)
		count[k] = int(count.get(k, 0)) + 1
	var out := []
	var seen := {}
	for cmd: Array in a:
		var k := cmd_key(cmd)
		seen[k] = int(seen.get(k, 0)) + 1
		if int(count.get(k, 0)) > 0:
			count[k] -= 1
		else:
			out.append(cmd)
	for cmd: Array in b:
		var k := cmd_key(cmd)
		if int(seen.get(k, 0)) > 0:
			seen[k] -= 1
		else:
			out.append(cmd)
	return out


## Where the differences are: [{id, type, c, rx, ry, box}], one per difference, in order.
## "box" is the smallest rectangle around everything that differs.
static func zones(level: Dictionary) -> Array:
	var key: int = level.n
	if _zone_cache.has(key):
		return _zone_cache[key]
	var left := record(level, LEFT)
	var right := record(level, RIGHT)
	var out := []
	for d: Dictionary in level.diffs:
		var changed := changed_commands(left.by_id.get(d.id, []), right.by_id.get(d.id, []))
		var box := Rect2()
		var first := true
		for cmd: Array in changed:
			if (cmd[3] as Color).a < 0.3:
				continue    # soft shadows and glows do not count as the thing itself
			var b := cmd_bounds(cmd)
			box = b if first else box.merge(b)
			first = false
		var c := box.get_center()
		if d.has("zc"):
			c = Vector2(d.zc[0], d.zc[1])
		var rx := maxf(MIN_R, box.size.x * 0.5 * 1.12 + 12.0)
		var ry := maxf(MIN_R, box.size.y * 0.5 * 1.12 + 12.0)
		if d.has("zr"):
			rx = d.zr[0]
			ry = d.zr[1]
		# The zone is an ellipse, the box has corners: grow it until every changed point is
		# well inside.
		var reach := 0.0
		for cmd: Array in changed:
			if (cmd[3] as Color).a >= 0.3:
				for p: Vector2 in cmd[2]:
					reach = maxf(reach, ((p - c) / Vector2(rx, ry)).length())
		if reach > 0.9:
			rx *= reach / 0.9
			ry *= reach / 0.9
		out.append({"id": d.id, "type": d.t, "c": c, "rx": rx, "ry": ry, "box": box, "empty": first})
	_zone_cache[key] = out
	return out


static func in_zone(zone: Dictionary, p: Vector2) -> bool:
	var d: Vector2 = (p - zone.c) / Vector2(zone.rx, zone.ry)
	return d.length_squared() <= 1.0
