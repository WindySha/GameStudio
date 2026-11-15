extends "res://scripts/puzzle_base.gd"
## The classic crossing puzzle: a little pirate rows a cat, a mouse and a cheese over the
## water. The boat carries the pirate and at most one thing; cat + mouse or mouse + cheese
## must never be left alone together. A crossing that would break the rule is refused
## (the boat turns back), so nothing is ever lost.
## actions: ["load", "cat" | "mouse" | "cheese"] (put it in the boat / take it out), "go"

const THINGS := ["cat", "mouse", "cheese"]
const NAMES := {"cat": "小猫", "mouse": "老鼠", "cheese": "奶酪"}
const SOLUTION := [["load", "mouse"], "go", "go", ["load", "cat"], "go", ["load", "mouse"], "go",
	["load", "cheese"], "go", "go", ["load", "mouse"], "go"]
const SCENE := Rect2(24, 112, 992, 352)
## Where each thing waits on the near bank (the far bank mirrors these).
const SLOTS := {"cat": Vector2(104, 300), "mouse": Vector2(226, 292), "cheese": Vector2(166, 404)}

var state := {}                 # see fresh()
var _boat_draw := 0.0           # 0..1: where the boat is drawn (it glides after the logic)
var _riding := ""               # what sat in the boat on the crossing being animated
var _fail_text := ""
var _fail_pair: Array = []
var _fail_time := 0.0
var _bump := 0.0


func setup() -> void:
	title = "把它们都运到对岸"
	help = "船一次只能带一样东西。猫和老鼠、老鼠和奶酪，不能单独留在一起！"
	size_px = Vector2(1040, 560)
	can_reset = true
	live = true
	reset()


func reset() -> void:
	state = fresh()
	_boat_draw = 0.0
	_riding = ""
	_fail_time = 0.0
	_bump = 0.0


func auto_steps() -> Array:
	return SOLUTION.duplicate(true)


## A new game: everything on the near bank (0); the far bank is 1.
static func fresh() -> Dictionary:
	return {"cat": 0, "mouse": 0, "cheese": 0, "boat": 0, "cargo": "", "trips": 0}


## Applies one action to a state. Returns "ok", "far" (that thing is on the other bank),
## "cat_mouse" / "mouse_cheese" (crossing refused: those two would be left alone) or "done".
static func apply(s: Dictionary, action: Variant) -> String:
	if action is Array:
		var thing: String = action[1]
		if s.cargo == thing:
			s.cargo = ""
		elif int(s[thing]) != int(s.boat):
			return "far"
		else:
			s.cargo = thing
		return "ok"
	var alone: Array = []
	for thing in THINGS:
		if int(s[thing]) == int(s.boat) and s.cargo != thing:
			alone.append(thing)
	if alone.has("cat") and alone.has("mouse"):
		return "cat_mouse"
	if alone.has("mouse") and alone.has("cheese"):
		return "mouse_cheese"
	s.boat = 1 - int(s.boat)
	if s.cargo != "":
		s[s.cargo] = s.boat
		s.cargo = ""
	s.trips = int(s.trips) + 1
	for thing in THINGS:
		if int(s[thing]) != 1:
			return "ok"
	return "done"


func act(action: Variant) -> void:
	var cargo_before: String = state.cargo
	var result := apply(state, action)
	match result:
		"far":
			Audio.sfx("wrong")
			say("船在另一边，够不着%s。先把船划过去吧。" % NAMES[action[1]], "think")
		"cat_mouse", "mouse_cheese":
			_fail_pair = ["cat", "mouse"] if result == "cat_mouse" else ["mouse", "cheese"]
			_fail_text = "不行！你一走，小猫就要抓老鼠了。" if result == "cat_mouse" else "不行！你一走，老鼠就要偷吃奶酪了。"
			_fail_time = 3.2
			_bump = 1.0
			wrong(_fail_text + "船又划了回来。")
		"ok", "done":
			if action is Array:
				Audio.sfx("move")
			else:
				_riding = cargo_before
				_fail_time = 0.0
				Audio.sfx("water")
			if result == "done":
				finish()


func _process(delta: float) -> void:
	super(delta)
	_boat_draw = move_toward(_boat_draw, float(state.boat), delta * 1.7)
	_fail_time = maxf(0.0, _fail_time - delta)
	_bump = maxf(0.0, _bump - delta * 1.8)
	if is_equal_approx(_boat_draw, float(state.boat)):
		_riding = ""


func _slot(thing: String, side: int) -> Vector2:
	var p: Vector2 = SLOTS[thing]
	return p if side == 0 else Vector2(size_px.x - p.x, p.y)


func paint(ci: Control) -> void:
	var r := SCENE
	# sky, sea and the two sandy banks
	Art.grad(ci, Rect2(r.position, Vector2(r.size.x, 120)), Color("bfe6ff"), Color("e6f6ff"))
	ci.draw_rect(Rect2(r.position.x, r.position.y + 112, r.size.x, r.size.y - 112), Color("4aa3df"))
	Art.disc(ci, r.position + Vector2(520, 46), 26, Color("ffe27a"), Color("f2c14e"), 3)
	for i in 14:
		var wx := r.position.x + 330 + (i % 7) * 52 + (26 if i >= 7 else 0)
		var wy := r.position.y + 190 + (i / 7) * 110 + (i % 3) * 22
		Art.arc(ci, Vector2(wx + sin(t * 1.5 + i) * 6.0, wy), 13, PI * 1.15, PI * 1.85, Color(1, 1, 1, 0.55), 3)
	for side in 2:
		var pts := PackedVector2Array()
		for p in [Vector2(0, 96), Vector2(210, 84), Vector2(286, 122), Vector2(312, 210), Vector2(286, 290), Vector2(318, 352), Vector2(0, 352)]:
			pts.append(r.position + (p if side == 0 else Vector2(r.size.x - p.x, p.y)))
		Art.poly(ci, pts, Color("f3dba0"), Art.INK, 3)
		var gx := r.position.x + (60.0 if side == 0 else r.size.x - 60.0)
		for g in 3:
			var gp := Vector2(gx + (g * 74.0 if side == 0 else -g * 74.0), r.position.y + 118 + (g % 2) * 8)
			Art.tri(ci, gp + Vector2(-9, 0), gp + Vector2(0, -16), gp + Vector2(2, 0), Art.GREEN, Art.INK, 2)
			Art.tri(ci, gp + Vector2(0, 0), gp + Vector2(10, -13), gp + Vector2(11, 0), Art.GREEN, Art.INK, 2)
	# a flag marks the far bank
	var pole := r.position + Vector2(r.size.x - 44, 150)
	Art.line(ci, pole, pole + Vector2(0, -84), Art.INK, 5)
	Art.poly(ci, PackedVector2Array([pole + Vector2(0, -84), pole + Vector2(-58, -70), pole + Vector2(0, -52)]), Art.RED)
	Art.ctext(ci, r.position + Vector2(r.size.x - 152, 72), "对岸", 26, Art.INK, Art.CREAM, 6)
	ci.draw_rect(r, Art.INK, false, 3.0)

	# the boat
	var dir := 1.0 if int(state.boat) == 0 else -1.0
	var bx := lerpf(432.0, 608.0, _boat_draw) + dir * 46.0 * sin(clampf(_bump, 0.0, 1.0) * PI)
	var boat_pos := Vector2(bx, 388 + sin(t * 2.4) * 3.0)
	var moving := not is_equal_approx(_boat_draw, float(state.boat))
	var in_boat: String = state.cargo
	if in_boat == "" and moving:
		in_boat = _riding
	zone(Rect2(bx - 104, 296, 208, 138), "go")
	draw_rower(ci, boat_pos + Vector2(-44, -50), 1.0)
	if in_boat != "":
		draw_thing(ci, in_boat, boat_pos + Vector2(44, -44), 0.74)
		zone(Rect2(boat_pos.x + 4, boat_pos.y - 92, 84, 84), ["load", in_boat])
	Art.poly(ci, PackedVector2Array([boat_pos + Vector2(-102, -16), boat_pos + Vector2(102, -16),
		boat_pos + Vector2(74, 30), boat_pos + Vector2(-74, 30)]), Color("a8693a"), Art.INK, 3)
	Art.line(ci, boat_pos + Vector2(-94, -2), boat_pos + Vector2(94, -2), Color("7a4a28"), 4)
	for n in 2:
		Art.arc(ci, boat_pos + Vector2(-96 + n * 192, 30), 15, PI * 1.1, PI * 1.9, Color(1, 1, 1, 0.7), 3)
	# the oar, over the near side of the boat
	var rowing := moving or _bump > 0.0
	var hand := boat_pos + Vector2(-38, -24)
	var blade := boat_pos + Vector2(-66 + (sin(t * 6.0) * 12.0 if rowing else 0.0), 42)
	Art.line(ci, hand, blade, Art.INK, 8)
	Art.line(ci, hand, blade, Color("d39a55"), 4)
	ci.draw_set_transform(blade, (blade - hand).angle() - PI / 2, Vector2.ONE)
	Art.oval(ci, Vector2(0, 4), 9, 16, Color("d39a55"), Art.INK, 2.5)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	Art.disc(ci, hand, 6, Color("ffd2a6"), Art.INK, 2.5)

	# things waiting on the banks
	for thing in THINGS:
		var id: String = thing
		if id == in_boat:
			continue
		var pos := _slot(id, int(state[id]))
		Art.shadow(ci, pos + Vector2(0, 44), 38, 8)
		draw_thing(ci, id, pos, 1.0)
		zone(Rect2(pos - Vector2(56, 58), Vector2(112, 112)), ["load", id])
		if _fail_time > 0.0 and _fail_pair.has(id):
			var mark := pos + Vector2(34, -52 + sin(t * 12.0) * 3.0)
			Art.disc(ci, mark, 16, Art.RED, Art.INK, 3)
			Art.ctext(ci, mark, "!", 26, Art.WHITE)

	if _fail_time > 0.0:
		var band := Rect2(r.position.x + 246, r.position.y + 12, 500, 60)
		Art.box(ci, band, Art.WHITE, 18, Art.RED, 4, 6)
		Art.ctext(ci, band.get_center(), _fail_text, 26, Art.INK)

	# controls
	var go := Rect2(400, 478, 240, 64)
	Art.slab(ci, go, Art.GOLD, 18)
	Art.ctext(ci, go.get_center() + Vector2(-22 * dir, 0), "开船", 32)
	Art.arrow(ci, go.get_center() + Vector2(34 * dir, 0), go.get_center() + Vector2(78 * dir, 0), Art.INK, 6, 18)
	zone(go.grow(4), "go")
	Art.text(ci, Vector2(40, 510), "已经划了 %d 趟" % int(state.trips), 26, Color("7a6a8c"))
	# picture reminder of the two forbidden pairs
	for n in 2:
		var px := 716.0 + n * 158.0
		draw_thing(ci, "cat" if n == 0 else "mouse", Vector2(px, 508), 0.42)
		draw_thing(ci, "mouse" if n == 0 else "cheese", Vector2(px + 84, 510), 0.42)
		Art.line(ci, Vector2(px + 31, 497), Vector2(px + 53, 519), Art.RED, 5)
		Art.line(ci, Vector2(px + 53, 497), Vector2(px + 31, 519), Art.RED, 5)


## Cat, mouse or cheese, about 90 px tall at s = 1, centred on c.
static func draw_thing(ci: CanvasItem, thing: String, c: Vector2, s: float) -> void:
	var w := maxf(1.2, 3.0 * s)
	match thing:
		"cat":
			var fur := Color("f4a340")
			Art.arc(ci, c + Vector2(24, 24) * s, 16 * s, -PI * 0.55, PI * 0.5, Art.INK, 10 * s)
			Art.arc(ci, c + Vector2(24, 24) * s, 16 * s, -PI * 0.55, PI * 0.5, fur, 5.5 * s)
			Art.oval(ci, c + Vector2(0, 22) * s, 24 * s, 23 * s, fur, Art.INK, w)
			Art.oval(ci, c + Vector2(0, 28) * s, 12 * s, 14 * s, Color("ffe6c2"), Art.CLEAR, 0)
			Art.tri(ci, c + Vector2(-23, -24) * s, c + Vector2(-19, -47) * s, c + Vector2(-4, -36) * s, fur, Art.INK, w)
			Art.tri(ci, c + Vector2(23, -24) * s, c + Vector2(19, -47) * s, c + Vector2(4, -36) * s, fur, Art.INK, w)
			Art.disc(ci, c + Vector2(0, -17) * s, 24 * s, fur, Art.INK, w)
			for n in 3:
				Art.line(ci, c + Vector2(-7 + n * 7, -39) * s, c + Vector2(-7 + n * 7, -31) * s, Color("c9762a"), 2.5 * s)
			Art.disc(ci, c + Vector2(-9, -20) * s, 3.8 * s, Art.INK, Art.CLEAR, 0)
			Art.disc(ci, c + Vector2(9, -20) * s, 3.8 * s, Art.INK, Art.CLEAR, 0)
			Art.tri(ci, c + Vector2(-3.5, -13) * s, c + Vector2(3.5, -13) * s, c + Vector2(0, -8.5) * s, Art.PINK, Art.INK, 1.5 * s)
			Art.arc(ci, c + Vector2(-4, -8) * s, 4 * s, 0.1, PI - 0.3, Art.INK, 2 * s)
			Art.arc(ci, c + Vector2(4, -8) * s, 4 * s, 0.3, PI - 0.1, Art.INK, 2 * s)
			for n in 2:
				var side := -1.0 if n == 0 else 1.0
				Art.line(ci, c + Vector2(side * 12, -10) * s, c + Vector2(side * 30, -13) * s, Art.INK, 1.5 * s)
				Art.line(ci, c + Vector2(side * 12, -7) * s, c + Vector2(side * 30, -5) * s, Art.INK, 1.5 * s)
		"mouse":
			var grey := Color("b3b9c6")
			Art.path(ci, PackedVector2Array([c + Vector2(16, 32) * s, c + Vector2(32, 36) * s, c + Vector2(40, 24) * s, c + Vector2(36, 12) * s]), Art.INK, 7 * s)
			Art.path(ci, PackedVector2Array([c + Vector2(16, 32) * s, c + Vector2(32, 36) * s, c + Vector2(40, 24) * s, c + Vector2(36, 12) * s]), Art.PINK, 3.5 * s)
			Art.oval(ci, c + Vector2(0, 20) * s, 22 * s, 20 * s, grey, Art.INK, w)
			Art.oval(ci, c + Vector2(0, 26) * s, 11 * s, 12 * s, Color("e9ecf2"), Art.CLEAR, 0)
			for n in 2:
				var ear := c + Vector2(-17 if n == 0 else 15, -24) * s
				Art.disc(ci, ear, 13 * s, grey, Art.INK, w)
				Art.disc(ci, ear, 7 * s, Art.PINK, Art.CLEAR, 0)
			Art.oval(ci, c + Vector2(-1, -6) * s, 20 * s, 17 * s, grey, Art.INK, w)
			Art.disc(ci, c + Vector2(-8, -9) * s, 3.3 * s, Art.INK, Art.CLEAR, 0)
			Art.disc(ci, c + Vector2(6, -9) * s, 3.3 * s, Art.INK, Art.CLEAR, 0)
			Art.disc(ci, c + Vector2(-1, 0) * s, 4 * s, Art.PINK, Art.INK, 1.5 * s)
			for n in 2:
				var side2 := -1.0 if n == 0 else 1.0
				Art.line(ci, c + Vector2(-1 + side2 * 7, 1) * s, c + Vector2(-1 + side2 * 24, -2) * s, Art.INK, 1.5 * s)
				Art.line(ci, c + Vector2(-1 + side2 * 7, 4) * s, c + Vector2(-1 + side2 * 24, 7) * s, Art.INK, 1.5 * s)
		"cheese":
			Art.poly(ci, PackedVector2Array([c + Vector2(-36, 30) * s, c + Vector2(38, 30) * s, c + Vector2(38, -4) * s, c + Vector2(-36, 12) * s]), Color("ffd23e"), Art.INK, w)
			Art.poly(ci, PackedVector2Array([c + Vector2(-36, 12) * s, c + Vector2(38, -4) * s, c + Vector2(22, -22) * s, c + Vector2(-24, -6) * s]), Color("ffe88a"), Art.INK, w)
			Art.disc(ci, c + Vector2(-14, 20) * s, 6 * s, Color("e8a820"), Art.CLEAR, 0)
			Art.disc(ci, c + Vector2(14, 14) * s, 8 * s, Color("e8a820"), Art.CLEAR, 0)
			Art.disc(ci, c + Vector2(28, 24) * s, 3.5 * s, Color("e8a820"), Art.CLEAR, 0)
			Art.oval(ci, c + Vector2(2, -8) * s, 7 * s, 4 * s, Color("f2c14e"), Art.CLEAR, 0)


## The little pirate who rows the boat (head and shoulders; the hull hides the rest).
static func draw_rower(ci: CanvasItem, c: Vector2, s: float) -> void:
	var skin := Color("ffd2a6")
	Art.box(ci, Rect2(c + Vector2(-20, 16) * s, Vector2(40, 34) * s), Art.WHITE, 12 * s, Art.INK, 3 * s)
	for n in 2:
		Art.line(ci, c + Vector2(-17, 26 + n * 10) * s, c + Vector2(17, 26 + n * 10) * s, Art.RED, 4 * s)
	Art.disc(ci, c, 20 * s, skin, Art.INK, 3 * s)
	var cap := PackedVector2Array()
	for i in 9:
		var a := deg_to_rad(190.0 + i * 20.0)
		cap.append(c + Vector2(cos(a) * 21.5, sin(a) * 22.0) * s)
	Art.poly(ci, cap, Art.RED, Art.INK, 3 * s)
	Art.tri(ci, c + Vector2(-20, -5) * s, c + Vector2(-34, -10) * s, c + Vector2(-32, 2) * s, Art.RED, Art.INK, 2 * s)
	Art.disc(ci, c + Vector2(-6, 2) * s, 2.8 * s, Art.INK, Art.CLEAR, 0)
	Art.disc(ci, c + Vector2(8, 2) * s, 2.8 * s, Art.INK, Art.CLEAR, 0)
	Art.arc(ci, c + Vector2(1, 7) * s, 6 * s, 0.3, PI - 0.3, Art.INK, 2.2 * s)


## Fewest crossings in which the job can be done, by breadth-first search.
static func min_crossings() -> int:
	var start: Array = [0, 0, 0, 0]          # cat, mouse, cheese, boat
	var seen := {start: 0}
	var queue: Array = [start]
	while not queue.is_empty():
		var cur: Array = queue.pop_front()
		if cur == [1, 1, 1, 1]:
			return int(seen[cur])
		for carry in [-1, 0, 1, 2]:
			var who: int = carry
			if who >= 0 and int(cur[who]) != int(cur[3]):
				continue
			var nxt: Array = cur.duplicate()
			nxt[3] = 1 - int(cur[3])
			if who >= 0:
				nxt[who] = nxt[3]
			var cat_left: bool = int(nxt[0]) == int(cur[3])
			var mouse_left: bool = int(nxt[1]) == int(cur[3])
			var cheese_left: bool = int(nxt[2]) == int(cur[3])
			if (cat_left and mouse_left) or (mouse_left and cheese_left):
				continue
			if not seen.has(nxt):
				seen[nxt] = int(seen[cur]) + 1
				queue.append(nxt)
	return -1


static func selftest() -> Array:
	var errors: Array = []
	var fewest := min_crossings()
	if fewest != 7:
		errors.append("the shortest solution takes %d crossings, expected 7" % fewest)
	var s := fresh()
	var last := ""
	for action in SOLUTION:
		if last == "done":
			errors.append("SOLUTION goes on after the puzzle is solved")
		last = apply(s, action)
		if last != "ok" and last != "done":
			errors.append("SOLUTION step %s is refused (%s)" % [str(action), last])
	if last != "done":
		errors.append("SOLUTION does not finish the puzzle")
	if int(s.trips) != fewest:
		errors.append("SOLUTION uses %d crossings, the minimum is %d" % [int(s.trips), fewest])
	# the two classic mistakes must be refused and must not change anything
	var bad := fresh()
	if apply(bad, "go") != "cat_mouse" or int(bad.boat) != 0 or int(bad.trips) != 0:
		errors.append("leaving all three alone is not refused cleanly")
	apply(bad, ["load", "cat"])
	if apply(bad, "go") != "mouse_cheese" or int(bad.boat) != 0:
		errors.append("taking the cat first is not refused")
	return errors
