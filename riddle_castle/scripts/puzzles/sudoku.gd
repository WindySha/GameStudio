extends "res://scripts/puzzle_base.gd"
## 4 x 4 sudoku with the digits 1-4: every row, column and 2 x 2 box holds each digit once.
## Four cells glow and carry a little order badge; read in that order they are a code
## that the room uses for a lock.
## actions: ["cell", index] selects an empty cell, ["key", digit] writes into it (0 erases)

const N := 4
const CELL := 92.0
const SOLUTION := [
	2, 1, 4, 3,
	4, 3, 1, 2,
	1, 2, 3, 4,
	3, 4, 2, 1,
]
## 0 = the player fills it in.
const GIVEN := [
	0, 1, 4, 0,
	0, 0, 0, 2,
	1, 0, 0, 0,
	0, 4, 2, 0,
]
## Indices of the glowing cells, in reading order (badges 1 to 4).
const GLOW := [3, 4, 9, 15]

var cells: Array = []
var sel := -1


func setup() -> void:
	title = "星图数独"
	help = "每一行、每一列、每个粗框里，1 2 3 4 都只出现一次"
	size_px = Vector2(900, 560)
	can_reset = true
	reset()


func reset() -> void:
	cells = GIVEN.duplicate()
	sel = -1


func auto_steps() -> Array:
	var steps: Array = []
	for i in N * N:
		if int(GIVEN[i]) == 0:
			steps.append(["cell", i])
			steps.append(["key", int(SOLUTION[i])])
	return steps


func act(action: Variant) -> void:
	if not (action is Array):
		return
	var value: int = int(action[1])
	if action[0] == "cell":
		if int(GIVEN[value]) != 0:
			say("灰色格子里的数是题目给的，不能改哦。")
			return
		sel = value
		Audio.sfx("tap", 1.2)
	elif action[0] == "key":
		if sel < 0:
			say("先点一个空格子，再点右边的数字。")
			return
		cells[sel] = value
		Audio.sfx("move")
		if not cells.has(0):
			if cells == SOLUTION:
				sel = -1
				finish()
			else:
				wrong("有数字重复了。红色的数字要再想一想。")


# ------------------------------------------------------------------------ rules

## The lock code: the digits of the glowing cells in badge order.
static func code() -> Array:
	var out: Array = []
	for index in GLOW:
		out.append(int(SOLUTION[int(index)]))
	return out


## For every cell: does its digit also appear in the same row, column or box?
static func clashes(values: Array) -> Array:
	var bad: Array = []
	bad.resize(N * N)
	bad.fill(false)
	for a in N * N:
		var va: int = int(values[a])
		if va == 0:
			continue
		var ra := int(a / float(N))
		var ca := a % N
		for b in N * N:
			if b == a or int(values[b]) != va:
				continue
			var rb := int(b / float(N))
			var cb := b % N
			if ra == rb or ca == cb or (int(ra / 2.0) == int(rb / 2.0) and int(ca / 2.0) == int(cb / 2.0)):
				bad[a] = true
	return bad


## Number of ways to finish the grid (stops counting at limit).
static func count_solutions(grid: Array, limit := 2) -> int:
	var spot := grid.find(0)
	if spot < 0:
		return 1
	var total := 0
	for d in range(1, N + 1):
		grid[spot] = d
		if not clashes(grid)[spot]:
			total += count_solutions(grid, limit - total)
			if total >= limit:
				break
	grid[spot] = 0
	return total


static func selftest() -> Array:
	var errors: Array = []
	if SOLUTION.size() != N * N or GIVEN.size() != N * N:
		errors.append("grid size is wrong")
		return errors
	if SOLUTION.has(0) or clashes(SOLUTION).has(true):
		errors.append("the stored solution breaks the rules")
	var givens := 0
	for i in N * N:
		if int(GIVEN[i]) != 0:
			givens += 1
			if int(GIVEN[i]) != int(SOLUTION[i]):
				errors.append("given digit at cell %d contradicts the solution" % i)
	if givens < 4 or givens > 8:
		errors.append("%d given digits (expected about 6)" % givens)
	var found := count_solutions(GIVEN.duplicate(), 3)
	if found != 1:
		errors.append("the puzzle must have exactly one solution, found %d" % found)
	var seen := {}
	for index in GLOW:
		if int(GIVEN[int(index)]) != 0:
			errors.append("glowing cell %d is a given digit" % int(index))
		seen[int(index)] = true
	if GLOW.size() != 4 or seen.size() != 4:
		errors.append("there must be four different glowing cells")
	if code().size() != 4:
		errors.append("the code must have four digits")
	return errors


# --------------------------------------------------------------------- drawing

func paint(ci: Control) -> void:
	var origin := Vector2(96, TOP + 28)
	draw_board(ci, origin, CELL, cells, sel)
	for i in N * N:
		zone(Rect2(origin + Vector2(i % N, int(i / float(N))) * CELL, Vector2(CELL, CELL)), ["cell", i])
	var kx := 556.0
	Art.text(ci, Vector2(kx, TOP + 34), "先点空格子，再点数字：", 24, Color("7a6a8c"))
	for d in range(1, N + 1):
		var r := Rect2(kx + ((d - 1) % 2) * 134, TOP + 62 + int((d - 1) / 2.0) * 112, 120, 96)
		Art.slab(ci, r, Art.GOLD, 18)
		Art.ctext(ci, r.get_center(), str(d), 56, Art.INK)
		zone(r.grow(4), ["key", d])
	button(ci, Rect2(kx, TOP + 292, 254, 64), "擦掉", ["key", 0], Art.CREAM)
	Art.para(ci, Rect2(kx, TOP + 380, 264, 70), "亮着金框的格子很特别，解开以后要留意它们。", 21, Color("7a6a8c"))


## The grid itself, shared with the room's notebook clue. values: 16 digits (0 = empty).
static func draw_board(ci: CanvasItem, origin: Vector2, cell: float, values: Array, selected := -1) -> void:
	var side := cell * N
	Art.box(ci, Rect2(origin - Vector2(12, 12), Vector2(side + 24, side + 24)), Color("1f2a52"), 16, Art.INK, 4)
	var bad := clashes(values)
	for i in N * N:
		var r := Rect2(origin + Vector2(i % N, int(i / float(N))) * cell, Vector2(cell, cell)).grow(-5)
		var is_given := int(GIVEN[i]) != 0
		var fill := Color("c9d3ec") if is_given else Art.WHITE
		if GLOW.has(i):
			fill = Color("fff0c2")
		Art.box(ci, r, fill, 8, Art.INK, 2)
		var v: int = int(values[i])
		if v != 0:
			var col := Art.INK if is_given else Color("2f6fd6")
			if bad[i] and not is_given:
				col = Art.RED
			Art.ctext(ci, r.get_center(), str(v), int(cell * 0.6), col)
	# the 2 x 2 boxes
	var bar := Color("8ea2ee")
	ci.draw_rect(Rect2(origin + Vector2(side * 0.5 - 4, -8), Vector2(8, side + 16)), bar)
	ci.draw_rect(Rect2(origin + Vector2(-8, side * 0.5 - 4), Vector2(side + 16, 8)), bar)
	# glowing cells with their order badges
	for k in GLOW.size():
		var index: int = int(GLOW[k])
		var r2 := Rect2(origin + Vector2(index % N, int(index / float(N))) * cell, Vector2(cell, cell)).grow(-5)
		Art.box(ci, r2.grow(2), Color(1, 0.8, 0.2, 0.0), 10, Color("ffab1a"), 6)
		var badge := r2.position + Vector2(cell * 0.15, cell * 0.15)
		Art.disc(ci, badge, cell * 0.125, Art.GOLD, Art.INK, 2)
		Art.ctext(ci, badge, str(k + 1), int(cell * 0.19), Art.INK)
	if selected >= 0:
		var r3 := Rect2(origin + Vector2(selected % N, int(selected / float(N))) * cell, Vector2(cell, cell)).grow(-3)
		Art.box(ci, r3, Color(0.3, 0.56, 0.91, 0.18), 10, Art.BLUE, 6)
