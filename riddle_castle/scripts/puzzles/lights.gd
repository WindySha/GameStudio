extends "res://scripts/puzzle_base.gd"
## Light every lamp. Tapping a lamp switches it AND some of its neighbours (on becomes off,
## off becomes on), so lamps cannot be fixed one at a time.
## params:
##   n         grid size, 3-6 (default 3)
##   presses   the planned solution: cell indices (row * n + column); the starting position
##             is "all lit" with these cells pressed once, so it is always solvable
##   shape     which lamps a tap switches besides itself:
##             "plus" (up, down, left, right: the classic), "x" (the four diagonals),
##             "row" (its whole row and column)
##   title, help, color (lamp colour)
## actions: ["tap", index]

const SHAPES := {
	"plus": [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)],
	"x": [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1)],
}

var n := 3
var presses: Array = []
var shape := "plus"
var lamp_col := Art.GOLD
var lit: Array = []
var moves := 0


func setup() -> void:
	n = clampi(int(params.get("n", 3)), 2, 6)
	presses = params.get("presses", [0])
	shape = str(params.get("shape", "plus"))
	lamp_col = params.get("color", Art.GOLD)
	title = params.get("title", "点亮所有的灯")
	help = params.get("help", "点一盏灯，它和它旁边的灯都会变：亮的变灭，灭的变亮")
	size_px = Vector2(980, 560)
	can_reset = true
	reset()


func reset() -> void:
	lit = start_state(n, presses, shape)
	moves = 0


func auto_steps() -> Array:
	var steps: Array = []
	for i in presses:
		steps.append(["tap", int(i)])
	return steps


func act(action: Variant) -> void:
	if not (action is Array) or action[0] != "tap":
		return
	lit = toggled(lit, n, int(action[1]), shape)
	moves += 1
	Audio.sfx("switch", 0.9 + 0.2 * float(lit.count(true)) / lit.size())
	if not lit.has(false):
		finish()


## Cells switched by tapping index i.
static func affected(size: int, i: int, how: String) -> Array:
	var x := i % size
	var y := i / size
	var out := [i]
	if how == "row":
		for k in size:
			if k != x:
				out.append(y * size + k)
			if k != y:
				out.append(k * size + x)
		return out
	for d: Vector2i in SHAPES.get(how, SHAPES.plus):
		var nx := x + d.x
		var ny := y + d.y
		if nx >= 0 and ny >= 0 and nx < size and ny < size:
			out.append(ny * size + nx)
	return out


static func toggled(state: Array, size: int, i: int, how: String) -> Array:
	var out := state.duplicate()
	for k in affected(size, i, how):
		out[k] = not out[k]
	return out


static func start_state(size: int, plan: Array, how: String) -> Array:
	var state: Array = []
	state.resize(size * size)
	state.fill(true)
	for i in plan:
		state = toggled(state, size, int(i), how)
	return state


func _cell() -> float:
	return [0.0, 0.0, 120.0, 112.0, 96.0, 82.0, 70.0][n]


func paint(ci: Control) -> void:
	var cell := _cell()
	var grid := Rect2(70, 112 + (436 - cell * n) * 0.5, cell * n, cell * n)
	Art.box(ci, grid.grow(18), Color("3a3350"), 24, Art.INK, 4)
	for i in n * n:
		var c := grid.position + Vector2((i % n + 0.5) * cell, (i / n + 0.5) * cell)
		var on: bool = lit[i]
		Art.box(ci, Rect2(c - Vector2(cell, cell) * 0.44, Vector2(cell, cell) * 0.88), Color("4a4266"), 14, Art.INK, 2)
		_bulb(ci, c, cell * 0.28, on)
		zone(Rect2(c - Vector2(cell, cell) * 0.5, Vector2(cell, cell)), ["tap", i])
	# legend: what one tap does
	var lx := grid.end.x + 90
	var panel := Rect2(lx, 132, size_px.x - lx - 40, 250)
	Art.box(ci, panel, Art.WHITE, 18, Art.INK, 3)
	Art.ctext(ci, Vector2(panel.get_center().x, panel.position.y + 28), "点中间这一盏，会变的是：", 22, Color("6b5f7a"))
	var mini := 5
	var mc := 30.0
	var mg := Rect2(panel.get_center().x - mc * mini * 0.5, panel.position.y + 56, mc * mini, mc * mini)
	var hit := affected(mini, 12, shape)
	for i in mini * mini:
		var p := mg.position + Vector2((i % mini + 0.5) * mc, (i / mini + 0.5) * mc)
		var on2 := hit.has(i)
		Art.disc(ci, p, 10, (Art.ORANGE if i == 12 else lamp_col) if on2 else Color("d8d2c4"), Art.INK, 2)
	Art.ctext(ci, Vector2(panel.get_center().x, panel.end.y + 34), "已经点了 %d 下" % moves, 26, Art.INK)
	var dark := lit.count(false)
	Art.ctext(ci, Vector2(panel.get_center().x, panel.end.y + 74), "还有 %d 盏没亮" % dark if dark > 0 else "全亮了！", 26, Art.RED if dark > 0 else Art.GREEN)


func _bulb(ci: CanvasItem, c: Vector2, rad: float, on: bool) -> void:
	if on:
		Art.glow(ci, c, rad * 2.6, Color(lamp_col, 0.6))
	Art.disc(ci, c, rad, lamp_col if on else Color("5d5670"), Art.INK, 3)
	if on:
		Art.disc(ci, c + Vector2(-rad, -rad) * 0.35, rad * 0.25, Color(1, 1, 1, 0.8), Art.CLEAR, 0)
	Art.box(ci, Rect2(c + Vector2(-rad * 0.45, rad * 0.8), Vector2(rad * 0.9, rad * 0.45)), Color("c9ced6"), 3, Art.INK, 2)


## Fewest taps that solve a position (brute force over tap subsets; fine up to 5 x 5
## for "plus" thanks to the light-chasing trick, and up to 4 x 4 for other shapes).
static func fewest_taps(size: int, plan: Array, how: String) -> int:
	var start := start_state(size, plan, how)
	var cells := size * size
	if how == "plus":
		# choose the first row, then each next row is forced ("chasing the lights")
		var best := 999
		for mask in 1 << size:
			var state := start.duplicate()
			var count := 0
			for x in size:
				if mask & (1 << x):
					state = toggled(state, size, x, how)
					count += 1
			for y in range(1, size):
				for x in size:
					if not state[(y - 1) * size + x]:
						state = toggled(state, size, y * size + x, how)
						count += 1
			if not state.has(false):
				best = mini(best, count)
		return best
	if cells > 16:
		return -1
	var best2 := 999
	for mask in 1 << cells:
		var state2 := start.duplicate()
		var count2 := 0
		for i in cells:
			if mask & (1 << i):
				state2 = toggled(state2, size, i, how)
				count2 += 1
		if not state2.has(false):
			best2 = mini(best2, count2)
	return best2


static func check_params(p: Dictionary) -> Array:
	var errors: Array = []
	var size := int(p.get("n", 3))
	var plan: Array = p.get("presses", [])
	var how := str(p.get("shape", "plus"))
	if size < 2 or size > 6:
		errors.append("n must be 2-6")
	var seen := {}
	for i in plan:
		if int(i) < 0 or int(i) >= size * size:
			errors.append("press %d is off the grid" % int(i))
		if seen.has(int(i)):
			errors.append("press %d is listed twice (two taps cancel out)" % int(i))
		seen[int(i)] = true
	if errors.is_empty() and not start_state(size, plan, how).has(false):
		errors.append("the starting position is already solved")
	return errors


static func samples() -> Array:
	return [
		{"n": 3, "presses": [0, 4, 8]},
		{"n": 4, "presses": [1, 6, 8, 11, 14], "color": Color("7cf2c8")},
		{"n": 5, "presses": [0, 6, 7, 12, 18, 21, 24], "shape": "x", "color": Color("ff8fab")},
	]
