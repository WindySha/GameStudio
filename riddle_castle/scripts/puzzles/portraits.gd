extends "res://scripts/puzzle_base.gd"
## Hang the four pirate portraits in the order the captain's log describes (a small
## logic-grid deduction: exactly one order fits the four sentences).
## params: known (bool) - the log has been read, so its four sentences are repeated here
## actions: ["pick", i] (tap portrait i; picking a second one swaps the two), "check"

const NAMES := {"red": "红胡子", "eye": "独眼龙", "hook": "铁钩手", "pig": "小辫子"}
const START := ["pig", "hook", "eye", "red"]
const SOLUTION := ["eye", "red", "hook", "pig"]
const RULES := ["红胡子不站在两头。", "铁钩手紧挨在红胡子的右边。", "独眼龙不挨着铁钩手。", "小辫子不挨着独眼龙。"]
## The same sentences, broken by hand so they sit well in the narrow reminder note.
const NOTE_RULES := ["红胡子不站在两头。", "铁钩手紧挨在\n红胡子的右边。", "独眼龙不挨着铁钩手。", "小辫子不挨着独眼龙。"]
const FRAME := Vector2(152, 206)

var order: Array = []
var picked := -1
var tries := 0
var known := false


func setup() -> void:
	known = bool(params.get("known", false))
	title = "给海盗画像排队"
	help = "点一张画像，再点另一张，它们就会交换位置"
	size_px = Vector2(1040, 560)
	can_reset = true
	reset()


func reset() -> void:
	order = START.duplicate()
	picked = -1


## Do the four sentences of the log all hold for this left-to-right order?
static func fits(o: Array) -> bool:
	var red: int = o.find("red")
	var hook: int = o.find("hook")
	var eye: int = o.find("eye")
	var pig: int = o.find("pig")
	return red != 0 and red != 3 and hook == red + 1 and absi(eye - hook) != 1 and absi(pig - eye) != 1


## The taps that sort an order into SOLUTION, followed by "check".
static func swaps_from(from: Array) -> Array:
	var steps: Array = []
	var o: Array = from.duplicate()
	for i in o.size():
		if o[i] != SOLUTION[i]:
			var j: int = o.find(SOLUTION[i])
			steps.append(["pick", i])
			steps.append(["pick", j])
			var moved: Variant = o[i]
			o[i] = o[j]
			o[j] = moved
	steps.append("check")
	return steps


func auto_steps() -> Array:
	return swaps_from(START)


func act(action: Variant) -> void:
	if action is Array:
		var i: int = action[1]
		if picked < 0:
			picked = i
			Audio.sfx("tap", 1.2)
		elif picked == i:
			picked = -1
		else:
			var moved: Variant = order[picked]
			order[picked] = order[i]
			order[i] = moved
			picked = -1
			Audio.sfx("move")
		return
	picked = -1
	if fits(order):
		Audio.sfx("unlock")
		finish()
		return
	tries += 1
	if not known:
		wrong("排得不对。书桌上的航海日志里，写着排队的秘密，先去看看吧。")
	elif tries % 2 == 1:
		wrong("还不对。把日志里的四句话，一句一句对照着检查。")
	else:
		wrong("再想想：先确定红胡子和铁钩手站在哪里。")


func _frame_rect(i: int) -> Rect2:
	return Rect2(32 + i * (FRAME.x + 10), TOP + 24, FRAME.x, FRAME.y)


func paint(ci: Control) -> void:
	# the wall behind the portraits
	Art.box(ci, Rect2(20, TOP + 6, 662, 244), Color("b9824a"), 16, Art.INK, 3)
	var row_y := TOP + 290
	for i in 4:
		var fr := _frame_rect(i)
		var chosen := i == picked
		if chosen:
			fr.position.y -= 8
			Art.glow(ci, fr.get_center(), 170, Color(Art.GOLD, 0.9))
		draw_framed(ci, str(order[i]), fr, true, chosen)
		zone(_frame_rect(i).grow(4), ["pick", i])
		var spot := Vector2(_frame_rect(i).get_center().x, row_y)
		if i < 3:
			Art.arrow(ci, spot + Vector2(34, 0), spot + Vector2(FRAME.x + 10 - 34, 0), Color("b9a8c8"), 4, 13)
		Art.disc(ci, spot, 21, Art.CREAM, Art.INK, 3)
		Art.ctext(ci, spot, str(i + 1), 26)
	Art.ctext(ci, Vector2(48, row_y), "左边", 24, Color("7a6a8c"))
	Art.ctext(ci, Vector2(654, row_y), "右边", 24, Color("7a6a8c"))
	button(ci, Rect2(231, 458, 240, 68), "排好了", "check", Art.GREEN, 32)

	# the log, as a reminder
	var note := Rect2(696, TOP + 6, 324, 428)
	Art.box(ci, note, Color("fff9e8"), 12, Art.INK, 3, 6)
	ci.draw_rect(Rect2(note.position.x + 3, note.position.y + 8, 14, note.size.y - 16), Color("c0392b"))
	Art.ctext(ci, Vector2(note.get_center().x + 6, note.position.y + 32), "船长日志", 28)
	if not known:
		Art.para(ci, Rect2(note.position.x + 34, note.position.y + 76, note.size.x - 54, 300),
			"这四个海盗该怎么排队呢？\n\n书桌上的航海日志里，也许写着答案。", 24, Color("7a6a8c"))
		return
	var y := note.position.y + 70
	for i in NOTE_RULES.size():
		Art.disc(ci, Vector2(note.position.x + 46, y + 17), 15, Art.GOLD, Art.INK, 2.5)
		Art.ctext(ci, Vector2(note.position.x + 46, y + 17), str(i + 1), 22)
		y += Art.para(ci, Rect2(note.position.x + 72, y, note.size.x - 80, 100), NOTE_RULES[i], 24) + 22


## Gold frame with the pirate inside and (optionally) a name plate.
static func draw_framed(ci: CanvasItem, id: String, fr: Rect2, plate := true, chosen := false) -> void:
	var k := fr.size.x / 160.0
	Art.box(ci, fr, Color("ffd76a") if chosen else Color("d9a441"), 10 * k, Art.INK, maxf(2.5, 3.0 * k), 6 if plate else 0)
	var inner := Rect2(fr.position + Vector2(10, 10) * k, Vector2(fr.size.x - 20 * k, fr.size.y - (58 if plate else 20) * k))
	draw_pirate(ci, id, inner)
	ci.draw_rect(inner, Art.INK, false, maxf(2.0, 2.5 * k))
	if plate:
		var tag := Rect2(fr.position.x + 14 * k, fr.end.y - 44 * k, fr.size.x - 28 * k, 34 * k)
		Art.box(ci, tag, Art.CREAM, 8 * k, Art.INK, 2.5)
		Art.ctext(ci, tag.get_center(), str(NAMES[id]), maxi(24, int(25 * k)))


static func _cut(ci: CanvasItem, pts: PackedVector2Array, r: Rect2, fill: Color, bw: float) -> void:
	var frame := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	for part in Geometry2D.intersect_polygons(pts, frame):
		if part.size() >= 3:
			Art.poly(ci, part, fill, Art.INK, bw)


## The top of a head (bandana, fringe): an arc over the skull closed by a straight line.
static func _cap(c: Vector2, k: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 13:
		var a := deg_to_rad(194.0 + i * 12.66)
		pts.append(c + Vector2(cos(a) * 35.0, sin(a) * 39.5) * k)
	return pts


static func _eye(ci: CanvasItem, p: Vector2, k: float) -> void:
	Art.disc(ci, p, 4.6 * k, Art.INK, Art.CLEAR, 0)
	Art.disc(ci, p + Vector2(-1.4, -1.6) * k, 1.5 * k, Art.WHITE, Art.CLEAR, 0)


## One of the four pirates as a head-and-shoulders picture filling r.
static func draw_pirate(ci: CanvasItem, id: String, r: Rect2) -> void:
	var k := r.size.x / 150.0
	var c := r.position + Vector2(r.size.x * 0.5, r.size.y * 0.47)
	var w := maxf(1.5, 3.0 * k)
	var skin := Color("ffd2a6")
	var hair := Color("f08a3c")
	var bg: Color = {"red": Color("f6d58a"), "eye": Color("9fd3e8"), "hook": Color("c9b8ea"), "pig": Color("f9bcc8")}[id]
	var shirt: Color = {"red": Color("3b3566"), "eye": Color("f4f1ea"), "hook": Color("4d8fe8"), "pig": Color("5cc46b")}[id]
	ci.draw_rect(r, bg)
	_cut(ci, Art.oval_pts(c + Vector2(0, 82) * k, 60 * k, 38 * k), r, shirt, w)
	if id == "eye":
		for j in 2:
			var half := 30.0 + j * 16.0
			var sy := 58.0 + j * 12.0
			if c.y + sy * k < r.end.y - 2.0:
				Art.line(ci, c + Vector2(-half, sy) * k, c + Vector2(half, sy) * k, Art.RED, 4 * k)
	if id == "red":
		for j in 2:
			if c.y + (60 + j * 14) * k < r.end.y - 4.0:
				Art.disc(ci, c + Vector2(0, 60 + j * 14) * k, 3.5 * k, Art.GOLD, Art.INK, 1.5 * k)
	if id == "pig":
		for n in 2:
			var side := -1.0 if n == 0 else 1.0
			for j in 3:
				Art.disc(ci, c + Vector2(side * (41 + j * 7), -2 + j * 15) * k, (11 - j) * k, hair, Art.INK, w)
	for n in 2:
		var side2 := -1.0 if n == 0 else 1.0
		Art.disc(ci, c + Vector2(33 * side2, 2) * k, 7 * k, skin, Art.INK, w)
	Art.oval(ci, c, 33 * k, 37 * k, skin, Art.INK, w)

	match id:
		"red":
			var beard := Color("e0552d")
			Art.oval(ci, c + Vector2(0, 24) * k, 35 * k, 27 * k, beard, Art.INK, w)
			for dx in 3:
				Art.disc(ci, c + Vector2(-21 + dx * 21, 44) * k, 13 * k, beard, Art.INK, w)
			Art.oval(ci, c + Vector2(0, 30) * k, 30 * k, 19 * k, beard, Art.CLEAR, 0)
			Art.arc(ci, c + Vector2(0, 19) * k, 7 * k, 0.3, PI - 0.3, Art.INK, 2.5 * k)
			Art.oval(ci, c + Vector2(-12, 11) * k, 14 * k, 7 * k, beard.darkened(0.14), Art.INK, 2.2 * k)
			Art.oval(ci, c + Vector2(12, 11) * k, 14 * k, 7 * k, beard.darkened(0.14), Art.INK, 2.2 * k)
			Art.disc(ci, c + Vector2(0, 3) * k, 6.5 * k, skin.darkened(0.1), Art.INK, 2.0 * k)
			_eye(ci, c + Vector2(-13, -10) * k, k)
			_eye(ci, c + Vector2(13, -10) * k, k)
			Art.line(ci, c + Vector2(-22, -21) * k, c + Vector2(-6, -17) * k, beard.darkened(0.2), 5 * k)
			Art.line(ci, c + Vector2(22, -21) * k, c + Vector2(6, -17) * k, beard.darkened(0.2), 5 * k)
			Art.poly(ci, PackedVector2Array([c + Vector2(-50, -24) * k, c + Vector2(-34, -54) * k, c + Vector2(0, -64) * k,
				c + Vector2(34, -54) * k, c + Vector2(50, -24) * k, c + Vector2(0, -34) * k]), Color("2f2a4a"), Art.INK, w)
			Art.path(ci, PackedVector2Array([c + Vector2(-45, -27) * k, c + Vector2(0, -38) * k, c + Vector2(45, -27) * k]), Art.GOLD, 3 * k)
			Art.disc(ci, c + Vector2(0, -50) * k, 7 * k, Art.GOLD, Art.INK, 2.0 * k)
		"eye":
			Art.tri(ci, c + Vector2(33, -10) * k, c + Vector2(54, -18) * k, c + Vector2(52, -2) * k, Art.RED, Art.INK, 2.5 * k)
			Art.tri(ci, c + Vector2(33, -8) * k, c + Vector2(50, 6) * k, c + Vector2(40, 12) * k, Art.RED, Art.INK, 2.5 * k)
			Art.poly(ci, _cap(c, k), Art.RED, Art.INK, w)
			for p in [Vector2(-16, -26), Vector2(3, -31), Vector2(21, -22), Vector2(-4, -17)]:
				Art.disc(ci, c + p * k, 3.2 * k, Art.WHITE, Art.CLEAR, 0)
			Art.line(ci, c + Vector2(-33, -3) * k, c + Vector2(33, -7) * k, Art.INK, 3 * k)
			Art.oval(ci, c + Vector2(-13, -2) * k, 11 * k, 10 * k, Art.INK, Art.CLEAR, 0)
			_eye(ci, c + Vector2(13, 0) * k, k)
			Art.disc(ci, c + Vector2(0, 9) * k, 4.5 * k, skin.darkened(0.1), Art.INK, 2.0 * k)
			Art.arc(ci, c + Vector2(0, 15) * k, 13 * k, 0.35, PI - 0.35, Art.INK, 3 * k)
			ci.draw_rect(Rect2(c + Vector2(3, 25) * k, Vector2(6, 5) * k), Art.GOLD)
			for p in [Vector2(-16, 26), Vector2(-9, 32), Vector2(9, 32), Vector2(16, 26)]:
				Art.disc(ci, c + p * k, 1.6 * k, Color(Art.INK, 0.55), Art.CLEAR, 0)
		"hook":
			Art.poly(ci, _cap(c, k), Art.BLUE.darkened(0.1), Art.INK, w)
			Art.line(ci, c + Vector2(-32, -15) * k, c + Vector2(32, -15) * k, Color(1, 1, 1, 0.8), 4 * k)
			Art.tri(ci, c + Vector2(-33, -10) * k, c + Vector2(-52, -16) * k, c + Vector2(-50, 0) * k, Art.BLUE.darkened(0.1), Art.INK, 2.5 * k)
			_eye(ci, c + Vector2(-13, -1) * k, k)
			_eye(ci, c + Vector2(13, -1) * k, k)
			Art.disc(ci, c + Vector2(0, 8) * k, 5 * k, skin.darkened(0.1), Art.INK, 2.0 * k)
			Art.arc(ci, c + Vector2(0, 21) * k, 7 * k, 0.3, PI - 0.3, Art.INK, 2.5 * k)
			Art.oval(ci, c + Vector2(-11, 16) * k, 12 * k, 5 * k, Art.INK, Art.CLEAR, 0)
			Art.oval(ci, c + Vector2(11, 16) * k, 12 * k, 5 * k, Art.INK, Art.CLEAR, 0)
			Art.arc(ci, c + Vector2(-23, 11) * k, 5 * k, 0.2, PI * 0.95, Art.INK, 3 * k)
			Art.arc(ci, c + Vector2(23, 11) * k, 5 * k, PI * 0.05, PI - 0.2, Art.INK, 3 * k)
			# the hook hand, raised beside the face
			Art.arc(ci, c + Vector2(55, 30) * k, 12 * k, -PI * 1.1, PI * 0.5, Art.INK, 9 * k)
			Art.arc(ci, c + Vector2(55, 30) * k, 12 * k, -PI * 1.1, PI * 0.5, Color("d5dae2"), 4.5 * k)
			Art.box(ci, Rect2(c + Vector2(43, 42) * k, Vector2(25, 22) * k), Color("7a4a28"), 5 * k, Art.INK, 2.5 * k)
		"pig":
			var fringe := _cap(c, k)
			for p in [Vector2(22, -3), Vector2(11, -13), Vector2(0, -4), Vector2(-11, -13), Vector2(-22, -3)]:
				fringe.append(c + p * k)
			Art.poly(ci, fringe, hair, Art.INK, w)
			for n in 2:
				var side3 := -1.0 if n == 0 else 1.0
				var knot := c + Vector2(side3 * 36, -12) * k
				Art.tri(ci, knot, knot + Vector2(-9, -9) * k, knot + Vector2(-9, 7) * k, Art.PINK, Art.INK, 2.0 * k)
				Art.tri(ci, knot, knot + Vector2(9, -9) * k, knot + Vector2(9, 7) * k, Art.PINK, Art.INK, 2.0 * k)
				Art.disc(ci, c + Vector2(side3 * 19, 13) * k, 6 * k, Color(1, 0.5, 0.55, 0.45), Art.CLEAR, 0)
				for f in 3:
					Art.disc(ci, c + Vector2(side3 * (15 + f * 4), 8 + (f % 2) * 4) * k, 1.4 * k, Color("c9763f"), Art.CLEAR, 0)
				var e := c + Vector2(side3 * 13, 2) * k
				_eye(ci, e, k)
				Art.line(ci, e + Vector2(side3 * 3, -4) * k, e + Vector2(side3 * 8, -8) * k, Art.INK, 2.0 * k)
				Art.line(ci, e + Vector2(0, -5) * k, e + Vector2(side3 * 2, -10) * k, Art.INK, 2.0 * k)
			Art.arc(ci, c + Vector2(0, 14) * k, 11 * k, 0.3, PI - 0.3, Art.INK, 3 * k)


static func _orders(items: Array) -> Array:
	if items.size() <= 1:
		return [items.duplicate()]
	var out: Array = []
	for i in items.size():
		var rest: Array = items.duplicate()
		var head: Variant = rest.pop_at(i)
		for tail in _orders(rest):
			var one: Array = [head]
			one.append_array(tail)
			out.append(one)
	return out


static func selftest() -> Array:
	var errors: Array = []
	var good: Array = []
	var all: Array = _orders(["red", "eye", "hook", "pig"])
	if all.size() != 24:
		errors.append("expected 24 orders, got %d" % all.size())
	for o in all:
		if fits(o):
			good.append(o)
	if good.size() != 1:
		errors.append("%d orders fit the log, expected exactly 1" % good.size())
	elif good[0] != SOLUTION:
		errors.append("the order that fits is %s, not SOLUTION" % str(good[0]))
	if START == SOLUTION or fits(START):
		errors.append("the start order is already right")
	# play the scripted taps on a copy
	var o2: Array = START.duplicate()
	var pick := -1
	var checked := false
	for step in swaps_from(START):
		if step is Array:
			var i: int = step[1]
			if pick < 0:
				pick = i
			else:
				var moved: Variant = o2[pick]
				o2[pick] = o2[i]
				o2[i] = moved
				pick = -1
		else:
			checked = true
	if o2 != SOLUTION or not checked:
		errors.append("the scripted taps end at %s" % str(o2))
	for id in SOLUTION:
		if not NAMES.has(id):
			errors.append("no name for %s" % str(id))
	return errors
