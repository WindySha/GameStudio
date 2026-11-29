extends "res://scripts/puzzle_base.gd"
## Peg solitaire: a peg jumps over its neighbour in a straight line into an empty hole,
## and the peg jumped over is taken away. Keep jumping until only a few pegs are left.
## params:
##   board     "triangle5" (15 holes, rows of 1..5), "triangle6" (21 holes), or a custom
##             board {"holes": [[x, y], ...] in grid units, "lines": [[a, b, c], ...]}
##             where a peg on a may jump over b into c (and c over b into a)
##   empty     the hole that starts empty (holes are numbered row by row from the top)
##   goal      {"left": k}  at most k pegs left (the puzzle ends as soon as that is true)
##             {"left": 1, "at": hole}  exactly one peg left, standing in that hole
##             (the hole is marked with a golden ring)
##   solution  optional list of [from, to] jumps used for the owl's demonstration;
##             without it one is searched for (fast for the triangle boards)
##   title, help
## How to play: tap a peg (its possible landing holes light up), then tap a landing hole.
## actions: ["peg", i] (pick up / put down), ["hole", i] (jump the picked peg there), "undo"

static var _found := {}

var holes: Array = []           # Vector2 positions in grid units
var lines: Array = []           # [a, b, c] jump lines, used both ways
var empty_hole := 0
var goal := {}
var pegs := 0                   # bit i set = hole i holds a peg
var sel := -1
var undo_stack: Array = []
var _stuck_told := false


func setup() -> void:
	var b := board_of(params)
	holes = b[0]
	lines = b[1]
	empty_hole = int(params.get("empty", 0))
	goal = params.get("goal", {"left": 1})
	title = params.get("title", "跳棋子")
	help = params.get("help", "棋子跳过旁边的一颗，落到后面的空洞里，被跳过的那颗就拿走")
	size_px = Vector2(1040, 570)
	can_reset = true
	live = true
	reset()


func reset() -> void:
	pegs = ((1 << holes.size()) - 1) & ~(1 << empty_hole)
	sel = -1
	undo_stack = []
	_stuck_told = false


## [holes, lines] of a board description.
static func board_of(p: Dictionary) -> Array:
	var spec: Variant = p.get("board", "triangle5")
	if spec is Dictionary:
		var hs: Array = []
		for h in spec.get("holes", []):
			hs.append(Vector2(float(h[0]), float(h[1])))
		return [hs, spec.get("lines", [])]
	var rows := 6 if str(spec) == "triangle6" else 5
	var hs2: Array = []
	var index := {}
	for r in rows:
		for c in r + 1:
			index[Vector2i(r, c)] = hs2.size()
			hs2.append(Vector2(c - r * 0.5, r * 0.866))
	var ls: Array = []
	for r in rows:
		for c in r + 1:
			for d: Vector2i in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 1)]:
				var mid := Vector2i(r, c) + d
				var end := Vector2i(r, c) + d * 2
				if index.has(mid) and index.has(end):
					ls.append([index[Vector2i(r, c)], index[mid], index[end]])
	return [hs2, ls]


## Every jump [from, over, to] possible in a position.
static func jumps(state: int, ls: Array) -> Array:
	var out: Array = []
	for l: Array in ls:
		var a: int = l[0]
		var b: int = l[1]
		var c: int = l[2]
		if state & (1 << b):
			if state & (1 << a) and not state & (1 << c):
				out.append([a, b, c])
			if state & (1 << c) and not state & (1 << a):
				out.append([c, b, a])
	return out


static func count_bits(v: int) -> int:
	var k := 0
	while v:
		v &= v - 1
		k += 1
	return k


static func goal_met(state: int, g: Dictionary) -> bool:
	var left := count_bits(state)
	if g.has("at"):
		return left == 1 and state == (1 << int(g.at))
	return left <= int(g.get("left", 1))


## A list of [from, to] jumps reaching the goal from the start, or [] if none exists.
static func search(p: Dictionary) -> Array:
	var b := board_of(p)
	var start: int = ((1 << b[0].size()) - 1) & ~(1 << int(p.get("empty", 0)))
	var g: Dictionary = p.get("goal", {"left": 1})
	var key := str([p.get("board", "triangle5"), start, g])
	if _found.has(key):
		return _found[key]
	var fail := {}
	var path: Array = []
	var ok := _dfs(start, b[1], g, fail, path)
	var result: Array = path if ok else []
	_found[key] = result
	return result


static func _dfs(state: int, ls: Array, g: Dictionary, fail: Dictionary, path: Array) -> bool:
	if goal_met(state, g):
		return true
	if fail.has(state):
		return false
	for j: Array in jumps(state, ls):
		var next := (state & ~(1 << int(j[0])) & ~(1 << int(j[1]))) | (1 << int(j[2]))
		path.append([j[0], j[2]])
		if _dfs(next, ls, g, fail, path):
			return true
		path.pop_back()
	fail[state] = true
	return false


func auto_steps() -> Array:
	var plan: Array = params.get("solution", [])
	if plan.is_empty():
		plan = search(params if not params.is_empty() else {"empty": empty_hole, "goal": goal})
	var steps: Array = []
	for j in plan:
		steps.append(["peg", int(j[0])])
		steps.append(["hole", int(j[1])])
	return steps


func _landings(from: int) -> Array:
	var out: Array = []
	for j: Array in jumps(pegs, lines):
		if int(j[0]) == from:
			out.append(j)
	return out


func act(action: Variant) -> void:
	if action is String and action == "undo":
		if undo_stack.is_empty():
			say("还没有跳过呢。", "think")
			return
		pegs = int(undo_stack.pop_back())
		sel = -1
		_stuck_told = false
		Audio.sfx("tap", 0.8)
		return
	if not (action is Array):
		return
	var i: int = action[1]
	if action[0] == "peg":
		if sel == i:
			sel = -1
		elif _landings(i).is_empty():
			sel = -1
			say("这颗棋子现在没有地方可以跳。", "think")
			return
		else:
			sel = i
		Audio.sfx("tap")
	elif action[0] == "hole":
		if sel < 0:
			say("先点一颗棋子，再点它要跳到的空洞。", "think")
			return
		for j: Array in _landings(sel):
			if int(j[2]) == i:
				undo_stack.append(pegs)
				pegs = (pegs & ~(1 << int(j[0])) & ~(1 << int(j[1]))) | (1 << int(j[2]))
				sel = -1
				Audio.sfx("pop")
				_after_jump()
				return
		say("跳不到那里：要正好跳过旁边的一颗棋子，落进紧挨着的空洞。", "think")


func _after_jump() -> void:
	if goal_met(pegs, goal):
		finish()
		return
	if jumps(pegs, lines).is_empty() and not _stuck_told:
		_stuck_told = true
		var left := count_bits(pegs)
		say("没有棋子能跳了，还剩 %d 颗。按“悔一步”退回去，或者点左上角从头再来吧！" % left, "think")


# ---------------------------------------------------------------------- drawing

func _geom() -> Array:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for h: Vector2 in holes:
		lo = Vector2(minf(lo.x, h.x), minf(lo.y, h.y))
		hi = Vector2(maxf(hi.x, h.x), maxf(hi.y, h.y))
	var span := hi - lo
	var sp := minf(96.0, minf(460.0 / maxf(span.x, 1.0), 316.0 / maxf(span.y, 1.0)))
	var origin := Vector2(330, 332) - span * sp * 0.5 - lo * sp
	return [origin, sp]


func _pos(i: int, lay: Array) -> Vector2:
	return lay[0] + holes[i] * lay[1]


func paint(ci: Control) -> void:
	var lay := _geom()
	var sp: float = lay[1]
	var rad := clampf(sp * 0.26, 16.0, 26.0)
	# board
	var hull := PackedVector2Array()
	for i in holes.size():
		hull.append(_pos(i, lay))
	hull = Geometry2D.convex_hull(hull)
	var grown := Geometry2D.offset_polygon(hull, rad + 20, Geometry2D.JOIN_ROUND)
	if not grown.is_empty():
		Art.poly(ci, grown[0], Color("b9783f"), Art.INK, 4)
		var inner := Geometry2D.offset_polygon(hull, rad + 8, Geometry2D.JOIN_ROUND)
		if not inner.is_empty():
			Art.poly(ci, inner[0], Color("c98a4f"), Color("8a5529"), 2)
	var land: Array = []
	if sel >= 0:
		for j: Array in _landings(sel):
			land.append(int(j[2]))
	for i in holes.size():
		var c := _pos(i, lay)
		Art.disc(ci, c, rad, Color("4a2e1a"), Art.INK, 2)
		if goal.has("at") and int(goal.at) == i:
			Art.ring(ci, c, rad + 6, Art.GOLD, 5)
		if pegs & (1 << i):
			if sel == i:
				Art.glow(ci, c, rad * 2.6, Color(Art.GOLD, 0.8))
			Art.disc(ci, c + Vector2(0, -3), rad - 2, Color("ef5b5b") if sel != i else Color("ff8a5b"), Art.INK, 3)
			Art.disc(ci, c + Vector2(-rad * 0.3, -rad * 0.45), rad * 0.28, Color(1, 1, 1, 0.75), Art.CLEAR, 0)
			zone(Rect2(c - Vector2(sp, sp) * 0.5, Vector2(sp, sp)), ["peg", i])
		else:
			if land.has(i):
				Art.ring(ci, c, rad - 4 + sin(t * 6.0) * 2.0, Art.GREEN, 5)
			zone(Rect2(c - Vector2(sp, sp) * 0.5, Vector2(sp, sp)), ["hole", i])
	# side panel
	var panel := Rect2(690, 124, 320, 300)
	Art.box(ci, panel, Art.WHITE, 18, Art.INK, 3)
	Art.ctext(ci, Vector2(panel.get_center().x, panel.position.y + 30), "目标", 26, Art.RED)
	var gtext := ""
	if goal.has("at"):
		gtext = "最后只剩 1 颗，\n而且要停在金圈里"
	elif int(goal.get("left", 1)) <= 1:
		gtext = "最后只剩 1 颗棋子"
	else:
		gtext = "最后最多剩 %d 颗棋子" % int(goal.left)
	Art.para(ci, Rect2(panel.position + Vector2(16, 54), Vector2(panel.size.x - 32, 80)), gtext, 24, Art.INK, Art.C)
	Art.line(ci, panel.position + Vector2(24, 140), Vector2(panel.end.x - 24, panel.position.y + 140), Color(Art.INK, 0.2), 2)
	Art.ctext(ci, Vector2(panel.get_center().x, panel.position.y + 172), "还剩", 22, Color("7a6a8c"))
	Art.ctext(ci, Vector2(panel.get_center().x, panel.position.y + 222), "%d 颗" % count_bits(pegs), 46, Art.INK)
	Art.ctext(ci, Vector2(panel.get_center().x, panel.position.y + 272), "已经跳了 %d 步" % undo_stack.size(), 20, Color("7a6a8c"))
	button(ci, Rect2(760, 450, 180, 60), "悔一步", "undo", Art.CREAM, 28)


static func check_params(p: Dictionary) -> Array:
	var errors: Array = []
	var spec: Variant = p.get("board", "triangle5")
	if not (spec is Dictionary) and not ["triangle5", "triangle6"].has(str(spec)):
		errors.append("board must be triangle5, triangle6 or a custom dictionary")
		return errors
	var b := board_of(p)
	var hs: Array = b[0]
	var e := int(p.get("empty", 0))
	var g: Dictionary = p.get("goal", {"left": 1})
	if hs.size() < 6 or hs.size() > 40:
		errors.append("6-40 holes please")
	if e < 0 or e >= hs.size():
		errors.append("empty hole is off the board")
	if g.has("at") and (int(g.at) < 0 or int(g.at) >= hs.size()):
		errors.append("goal hole is off the board")
	for l: Array in b[1]:
		for h in l:
			if int(h) < 0 or int(h) >= hs.size():
				errors.append("a jump line uses a hole that does not exist")
	if not errors.is_empty():
		return errors
	var start: int = ((1 << hs.size()) - 1) & ~(1 << e)
	if goal_met(start, g):
		errors.append("the start already meets the goal")
		return errors
	var plan: Array = p.get("solution", [])
	if plan.is_empty():
		if search(p).is_empty():
			errors.append("the goal cannot be reached from this start")
	else:
		# replay the given solution
		var state := start
		for j in plan:
			var hit: Array = []
			for cand: Array in jumps(state, b[1]):
				if int(cand[0]) == int(j[0]) and int(cand[2]) == int(j[1]):
					hit = cand
			if hit.is_empty():
				errors.append("solution jump %s is not legal" % str(j))
				return errors
			state = (state & ~(1 << int(hit[0])) & ~(1 << int(hit[1]))) | (1 << int(hit[2]))
		if not goal_met(state, g):
			errors.append("the given solution does not reach the goal")
	return errors


static func samples() -> Array:
	return [
		{"board": "triangle5", "empty": 0, "goal": {"left": 2}},
		{"board": "triangle5", "empty": 4, "goal": {"left": 1}},
		{"board": "triangle5", "empty": 0, "goal": {"left": 1, "at": 0}, "title": "回到起点"},
		{"board": "triangle6", "empty": 0, "goal": {"left": 1}},
	]
