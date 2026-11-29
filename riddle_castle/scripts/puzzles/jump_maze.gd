extends "res://scripts/puzzle_base.gd"
## Number-jump maze: 咕咕 stands on a numbered tile. The number says exactly how far it
## must jump - straight up, down, left or right, never off the board - and the aim is the
## gem tile. Some tiles lead nowhere, so the trick is to work backwards from the gem.
## params:
##   grid       Array of rows (Arrays of ints); 0 marks the gem tile (exactly one)
##   start      [col, row] where 咕咕 begins
##   solution   optional [[col, row], ...] tiles landed on, gem last (BFS finds one if missing)
##   min_steps  optional: check_params insists the shortest route is at least this long
##   title, help
## actions: ["jump", col, row]

const AREA := Rect2(40, 114, 600, 440)

var grid: Array = []
var start := Vector2i.ZERO
var cur := Vector2i.ZERO
var trail: Array = []                # Vector2i tiles visited, start first
var steps := 0


func setup() -> void:
	grid = params.get("grid", [[1, 0]])
	var s: Array = params.get("start", [0, 0])
	start = Vector2i(int(s[0]), int(s[1]))
	title = params.get("title", "跳格子迷宫")
	help = params.get("help", "格子上的数字是要跳的格数：只能上下左右直着跳。跳到宝石上！")
	size_px = Vector2(1040, 570)
	can_reset = true
	live = true
	reset()


func reset() -> void:
	cur = start
	trail = [start]
	steps = 0


func auto_steps() -> Array:
	var path: Array = params.get("solution", [])
	if path.is_empty():
		path = shortest(grid, [start.x, start.y])
	var out: Array = []
	for cell: Array in path:
		out.append(["jump", int(cell[0]), int(cell[1])])
	return out


func act(action: Variant) -> void:
	if not (action is Array) or action[0] != "jump":
		return
	var to := Vector2i(int(action[1]), int(action[2]))
	if to == cur:
		return
	if not jumps(grid, cur).has(to):
		var k := int(grid[cur.y][cur.x])
		wrong("从这一格只能直直地跳 %d 格：上、下、左、右选一个方向。" % k)
		return
	cur = to
	trail.append(to)
	steps += 1
	Audio.sfx("pop", 1.0 + 0.03 * mini(steps, 10))
	if int(grid[cur.y][cur.x]) == 0:
		finish()
	elif jumps(grid, cur).is_empty():
		say("糟糕，从这一格哪儿也跳不出去了！点左上角的圆箭头重新开始吧。", "think")


# ------------------------------------------------------------------ rules (static)

static func jumps(g: Array, c: Vector2i) -> Array:
	var out: Array = []
	var k := int(g[c.y][c.x])
	if k == 0:
		return out
	for d: Vector2i in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
		var n := c + d * k
		if n.y >= 0 and n.y < g.size() and n.x >= 0 and n.x < (g[n.y] as Array).size():
			out.append(n)
	return out


## The shortest route as [[col, row], ...] (start excluded, gem last); [] if none.
static func shortest(g: Array, s: Array) -> Array:
	var from := Vector2i(int(s[0]), int(s[1]))
	var prev := {from: from}
	var queue: Array = [from]
	var head := 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		if int(g[c.y][c.x]) == 0:
			var path: Array = []
			while c != from:
				path.push_front([c.x, c.y])
				c = prev[c]
			return path
		for n: Vector2i in jumps(g, c):
			if not prev.has(n):
				prev[n] = c
				queue.append(n)
	return []


static func check_params(p: Dictionary) -> Array:
	var errors: Array = []
	var g: Array = p.get("grid", [])
	if g.is_empty():
		return ["jump_maze needs a grid"]
	var cols := (g[0] as Array).size()
	var gems := 0
	for row: Array in g:
		if row.size() != cols:
			errors.append("rows have different lengths")
		for v in row:
			if int(v) < 0:
				errors.append("negative number in the grid")
			if int(v) == 0:
				gems += 1
	if gems != 1:
		errors.append("the grid needs exactly one 0 (the gem), has %d" % gems)
	if g.size() > 8 or cols > 9:
		errors.append("at most 9 columns x 8 rows fit the panel")
	var s: Array = p.get("start", [0, 0])
	if int(s[0]) < 0 or int(s[1]) < 0 or int(s[1]) >= g.size() or int(s[0]) >= cols:
		errors.append("start is off the grid")
	if not errors.is_empty():
		return errors
	if int(g[int(s[1])][int(s[0])]) == 0:
		return ["start is on the gem"]
	var best := shortest(g, s)
	if best.is_empty():
		return ["the gem cannot be reached from the start"]
	if p.has("min_steps") and best.size() < int(p.min_steps):
		errors.append("shortest route is %d jumps, fewer than min_steps %d" % [best.size(), int(p.min_steps)])
	var sol: Array = p.get("solution", [])
	if not sol.is_empty():
		var c := Vector2i(int(s[0]), int(s[1]))
		for k in sol.size():
			var n := Vector2i(int(sol[k][0]), int(sol[k][1]))
			if not jumps(g, c).has(n):
				return ["solution jump %d to %s is not allowed" % [k + 1, str(n)]]
			c = n
			if int(g[c.y][c.x]) == 0 and k < sol.size() - 1:
				return ["the solution reaches the gem early"]
		if int(g[c.y][c.x]) != 0:
			errors.append("the solution does not end on the gem")
	return errors


# --------------------------------------------------------------------- drawing

func _cell() -> float:
	return floorf(minf(76.0, minf(AREA.size.x / (grid[0] as Array).size(), AREA.size.y / grid.size())))


func _origin() -> Vector2:
	var cs := _cell()
	return AREA.position + (AREA.size - Vector2((grid[0] as Array).size(), grid.size()) * cs) * 0.5


func _center(c: Vector2i) -> Vector2:
	return _origin() + (Vector2(c) + Vector2(0.5, 0.5)) * _cell()


func paint(ci: Control) -> void:
	var cs := _cell()
	var o := _origin()
	var rows := grid.size()
	var cols := (grid[0] as Array).size()
	Art.box(ci, Rect2(o, Vector2(cols, rows) * cs).grow(12), Color("5a4a6e"), 16, Art.INK, 4)
	var legal := jumps(grid, cur)
	for y in rows:
		for x in cols:
			var c := Vector2i(x, y)
			var r := Rect2(o + Vector2(x, y) * cs, Vector2(cs, cs)).grow(-3)
			var k := int(grid[y][x])
			var visited := trail.has(c)
			Art.box(ci, r, Color("f3e6c8") if not visited else Color("e6d2a6"), 8, Color("8a7a5a"), 2)
			if legal.has(c) and not done:
				Art.box(ci, r.grow(-3), Color(Art.GOLD, 0.35 + 0.15 * sin(t * 5.0)), 6, Color(Art.GOLD, 0.9), 3)
			if k == 0:
				_gem(ci, r.get_center(), cs * 0.3)
			elif c != cur:
				Art.ctext(ci, r.get_center(), str(k), int(cs * 0.48), Art.INK)
			zone(r.grow(3), ["jump", x, y])
	# the trail
	for i in range(1, trail.size()):
		var a := _center(trail[i - 1])
		var b := _center(trail[i])
		Art.arrow(ci, a.lerp(b, 0.18), a.lerp(b, 0.82), Color(Art.RED, 0.75), 4, 13)
	# 咕咕 with the number it stands on
	var oc := _center(cur)
	Art.owl(ci, oc + Vector2(0, -cs * 0.06), cs / 128.0, "happy" if done else "normal", fmod(t, 3.3) < 0.12)
	if int(grid[cur.y][cur.x]) > 0:
		Art.disc(ci, oc + Vector2(cs * 0.3, cs * 0.3), cs * 0.17, Art.WHITE, Art.INK, 2.5)
		Art.ctext(ci, oc + Vector2(cs * 0.3, cs * 0.3), str(grid[cur.y][cur.x]), int(cs * 0.26), Art.RED.darkened(0.2))
	# side panel
	var side := Rect2(700, 130, 300, 300)
	Art.box(ci, side, Art.WHITE, 18, Art.INK, 3)
	Art.ctext(ci, Vector2(side.get_center().x, side.position.y + 38), "已经跳了 %d 步" % steps, 30)
	Art.para(ci, Rect2(side.position.x + 24, side.position.y + 80, side.size.x - 48, 200),
		"咕咕站的格子上写着几，就要直直地跳几格。闪光的格子是现在能跳到的地方。\n\n跳进死路了？就从宝石倒着往回想！", 22, Color("6b5f7a"))


func _gem(ci: CanvasItem, c: Vector2, rad: float) -> void:
	Art.glow(ci, c, rad * 2.4, Color(0.5, 0.9, 1.0, 0.45 + 0.15 * sin(t * 3.0)))
	var pts := PackedVector2Array([c + Vector2(-rad, -rad * 0.35), c + Vector2(-rad * 0.5, -rad * 0.85), c + Vector2(rad * 0.5, -rad * 0.85),
		c + Vector2(rad, -rad * 0.35), c + Vector2(0, rad)])
	Art.poly(ci, pts, Color("5fd3f0"), Art.INK, 3)
	Art.line(ci, c + Vector2(-rad, -rad * 0.35), c + Vector2(rad, -rad * 0.35), Color("2a8fb0"), 2)
	Art.line(ci, c + Vector2(-rad * 0.35, -rad * 0.35), c + Vector2(0, rad), Color("2a8fb0"), 2)
	Art.line(ci, c + Vector2(rad * 0.35, -rad * 0.35), c + Vector2(0, rad), Color("2a8fb0"), 2)
	Art.sparkle(ci, c + Vector2(rad * 0.6, -rad * 0.9), rad * 0.35, Color(1, 1, 1, 0.9))


static func samples() -> Array:
	return [
		# 10+: 5 x 5, shortest route 7 jumps (only one shortest route)
		{"title": "跳格子迷宫", "min_steps": 7, "start": [4, 4],
			"grid": [[1, 2, 1, 3, 2], [3, 1, 1, 3, 3], [3, 3, 4, 3, 2], [1, 0, 3, 1, 3], [2, 1, 2, 3, 2]]},
		# 12-15: 6 x 6, shortest route 12 jumps (only one shortest route)
		{"title": "石板跳跳", "min_steps": 12, "start": [1, 1],
			"grid": [[2, 1, 4, 2, 3, 0], [1, 3, 1, 1, 4, 3], [2, 3, 4, 3, 2, 3], [1, 1, 2, 4, 4, 1], [2, 2, 4, 1, 3, 3], [3, 1, 5, 1, 4, 3]]},
		# adult: 7 x 7, shortest route 20 jumps, and only one route that short
		{"title": "长长的跳跃", "min_steps": 20, "start": [2, 0],
			"grid": [[4, 4, 3, 1, 5, 3, 3], [4, 3, 3, 4, 5, 3, 5], [5, 4, 1, 5, 3, 4, 1], [3, 5, 5, 6, 2, 5, 2], [1, 4, 1, 0, 2, 4, 4], [1, 4, 3, 4, 5, 5, 4], [3, 3, 3, 4, 1, 4, 1]]},
	]
