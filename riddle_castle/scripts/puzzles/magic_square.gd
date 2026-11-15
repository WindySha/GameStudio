extends "res://scripts/puzzle_base.gd"
## 3 x 3 magic square: every row, column and both diagonals add up to 15, each of 1-9 once.
## Three numbers are given; the sums of finished lines are shown as feedback.
## actions: ["cell", index 0-8] / ["num", 1-9] / "erase"

const GIVEN: Array[int] = [4, 0, 0, 0, 5, 0, 0, 1, 0]
const SOLUTION: Array[int] = [4, 9, 2, 3, 5, 7, 8, 1, 6]
const LINES := [[0, 1, 2], [3, 4, 5], [6, 7, 8], [0, 3, 6], [1, 4, 7], [2, 5, 8], [0, 4, 8], [2, 4, 6]]
const TARGET := 15
const CELL := 104.0
const GRID := Vector2(96, 122)

var cells: Array[int] = []
var sel := -1


func setup() -> void:
	title = "幻方保险箱"
	help = "每一横行、每一竖列、两条斜线上的三个数，加起来都要等于 15"
	size_px = Vector2(900, 560)
	can_reset = true
	reset()


func reset() -> void:
	cells.assign(GIVEN)
	sel = -1


func auto_steps() -> Array:
	var steps: Array = []
	for i in 9:
		if GIVEN[i] == 0:
			steps.append(["cell", i])
			steps.append(["num", SOLUTION[i]])
	return steps


func act(action: Variant) -> void:
	if action is Array and action[0] == "cell":
		var i: int = action[1]
		if GIVEN[i] != 0:
			say("这个数字是刻在保险箱上的，不能改。")
		else:
			sel = i
			Audio.sfx("tap", 1.2)
	elif action is Array and action[0] == "num":
		var n: int = action[1]
		if sel < 0:
			say("先点一个空格子，再点数字。")
		elif not cells.has(n):
			cells[sel] = n
			Audio.sfx("move")
			_check()
	elif action is String and action == "erase":
		if sel >= 0 and cells[sel] != 0:
			cells[sel] = 0
			Audio.sfx("switch")


func _check() -> void:
	if cells.has(0):
		return
	if is_magic(cells):
		Audio.sfx("unlock")
		finish()
	else:
		wrong("格子都填满了，可是有的线加起来不是 15。看看红色的数字，再调一调。")


static func line_sum(grid: Array[int], line: Array) -> int:
	var total := 0
	for index: int in line:
		if grid[index] == 0:
			return -1
		total += grid[index]
	return total


static func is_magic(grid: Array[int]) -> bool:
	for n in range(1, 10):
		if not grid.has(n):
			return false
	for line: Array in LINES:
		if line_sum(grid, line) != TARGET:
			return false
	return true


func _cell_rect(i: int) -> Rect2:
	return Rect2(GRID + Vector2(i % 3, i / 3) * CELL, Vector2(CELL, CELL))


func paint(ci: Control) -> void:
	# the safe door
	Art.box(ci, Rect2(GRID - Vector2(64, 10), Vector2(CELL * 3 + 132, CELL * 3 + 84)), Color("4a6670"), 22, Art.INK, 4)
	for i in 9:
		var r := _cell_rect(i).grow(-5)
		var fixed := GIVEN[i] != 0
		Art.box(ci, r, Color("f1d9a0") if fixed else Art.WHITE, 14, Art.GOLD if i == sel else Art.INK, 6 if i == sel else 3)
		if cells[i] != 0:
			Art.ctext(ci, r.get_center(), str(cells[i]), 58, Art.INK if fixed else Art.BLUE.darkened(0.2))
		elif i == sel:
			Art.ctext(ci, r.get_center(), "?", 50, Color(Art.GOLD.darkened(0.2), 0.6 + 0.3 * sin(t * 5.0)))
		zone(r, ["cell", i])
	# sums: rows on the right, columns below, diagonals in the two bottom corners
	for row in 3:
		_sum_tag(ci, Vector2(GRID.x + CELL * 3 + 34, GRID.y + CELL * (row + 0.5)), LINES[row])
	for col in 3:
		_sum_tag(ci, Vector2(GRID.x + CELL * (col + 0.5), GRID.y + CELL * 3 + 36), LINES[3 + col])
	_sum_tag(ci, Vector2(GRID.x + CELL * 3 + 34, GRID.y + CELL * 3 + 36), LINES[6])
	_sum_tag(ci, Vector2(GRID.x - 28, GRID.y + CELL * 3 + 36), LINES[7])

	# number keys
	var kx := 560.0
	Art.text(ci, Vector2(kx, TOP + 28), "1 到 9，每个数只能用一次", 24, Color("7a6a8c"))
	for n in range(1, 10):
		var key := Rect2(kx + ((n - 1) % 3) * 96, TOP + 56 + ((n - 1) / 3) * 86, 84, 74)
		if cells.has(n):
			Art.box(ci, key, Color(0, 0, 0, 0.06), 16, Color(Art.INK, 0.2), 2)
			Art.ctext(ci, key.get_center(), str(n), 40, Color(Art.INK, 0.22))
		else:
			Art.slab(ci, key, Art.CREAM.lightened(0.5), 16)
			Art.ctext(ci, key.get_center(), str(n), 42)
			zone(key.grow(4), ["num", n])
	button(ci, Rect2(kx, TOP + 322, 276, 62), "擦掉这一格", "erase", Art.PINK, 28)


func _sum_tag(ci: CanvasItem, c: Vector2, line: Array) -> void:
	var total := line_sum(cells, line)
	var r := Rect2(c - Vector2(27, 22), Vector2(54, 44))
	if total < 0:
		Art.box(ci, r, Color(1, 1, 1, 0.16), 14, Color(1, 1, 1, 0.4), 2)
		Art.ctext(ci, c, "?", 28, Color(1, 1, 1, 0.7))
	else:
		Art.box(ci, r, Art.GREEN if total == TARGET else Art.RED, 14, Art.INK, 3)
		Art.ctext(ci, c, str(total), 28, Art.WHITE)


static func selftest() -> Array:
	var errors: Array = []
	if not is_magic(SOLUTION):
		errors.append("magic_square: the stored solution is not a magic square")
	if is_magic(GIVEN):
		errors.append("magic_square: the start position is already solved")
	var free: Array[int] = []
	var left: Array[int] = []
	for i in 9:
		if GIVEN[i] == 0:
			free.append(i)
		elif GIVEN[i] != SOLUTION[i]:
			errors.append("magic_square: given number %d does not match the solution" % i)
	for n in range(1, 10):
		if not GIVEN.has(n):
			left.append(n)
	var found: Array = []
	var grid: Array[int] = []
	grid.assign(GIVEN)
	_search(grid, free, left, 0, found)
	if found.size() != 1:
		errors.append("magic_square: %d solutions instead of exactly 1" % found.size())
	elif found[0] != SOLUTION:
		errors.append("magic_square: the only solution is %s" % str(found[0]))
	return errors


static func _search(grid: Array[int], free: Array[int], left: Array[int], depth: int, found: Array) -> void:
	if depth == free.size():
		if is_magic(grid):
			found.append(grid.duplicate())
		return
	for n in left:
		if not grid.has(n):
			grid[free[depth]] = n
			_search(grid, free, left, depth + 1, found)
			grid[free[depth]] = 0
