extends "res://scripts/puzzle_base.gd"
## Rotate wire tiles until the battery (left) is connected to the lamp (right).
## Wires that carry current light up at once, so the child can follow the flow.
## actions: ["turn", column, row]

const COLS := 5
const ROWS := 4
const SRC_ROW := 1          # the battery feeds the left side of cell (0, SRC_ROW)
const LAMP_ROW := 2         # the lamp hangs on the right side of cell (COLS - 1, LAMP_ROW)
const CELL := 92.0
## Sides a shape touches at rotation 0 (0 up, 1 right, 2 down, 3 left); a tap turns it clockwise.
const SHAPES := {"I": [0, 2], "L": [0, 1], "T": [0, 1, 2]}
const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
## Row by row: [shape, rotation at the start, rotation in the planned solution (-1 = not on the path)].
const TILES := [
	["L", 1, -1], ["L", 0, 1], ["I", 0, 1], ["L", 3, 2], ["L", 2, -1],
	["L", 0, 2], ["T", 2, 0], ["I", 0, -1], ["I", 1, 0], ["I", 1, -1],
	["L", 1, 0], ["L", 1, 3], ["T", 1, -1], ["L", 2, 0], ["I", 0, 1],
	["L", 3, -1], ["I", 1, -1], ["L", 0, -1], ["T", 3, -1], ["L", 2, -1],
]
## The planned path as [column, row], from the battery to the lamp.
const PATH := [[0, 1], [0, 2], [1, 2], [1, 1], [1, 0], [2, 0], [3, 0], [3, 1], [3, 2], [4, 2]]

var rots: Array = []


func setup() -> void:
	title = "接通电路"
	help = "点一下电线方块，它就会转动。让电从电池一路流到灯泡"
	size_px = Vector2(880, 560)
	can_reset = true
	reset()


func reset() -> void:
	rots = start_rots()


func auto_steps() -> Array:
	return plan()


func act(action: Variant) -> void:
	if action is Array and action[0] == "turn":
		var index: int = int(action[2]) * COLS + int(action[1])
		rots[index] = (int(rots[index]) + 1) % 4
		Audio.sfx("switch", 1.0 + 0.03 * (index % 6))
		if lamp_lit(rots):
			finish()


# ------------------------------------------------------------------------ rules

static func start_rots() -> Array:
	var out: Array = []
	for tile in TILES:
		out.append(int(tile[1]))
	return out


## Sides touched by the tile at index when it is turned rot quarter turns.
static func tile_sides(index: int, rot: int) -> Array:
	var out: Array = []
	var base: Array = SHAPES[TILES[index][0]]
	for side in base:
		out.append((int(side) + rot) % 4)
	return out


## For every cell: does current from the battery reach it?
static func flow(r: Array) -> Array:
	var lit: Array = []
	lit.resize(COLS * ROWS)
	lit.fill(false)
	var first := SRC_ROW * COLS
	if not tile_sides(first, int(r[first])).has(3):
		return lit
	lit[first] = true
	var queue: Array = [first]
	while not queue.is_empty():
		var cur: int = queue.pop_back()
		for side in tile_sides(cur, int(r[cur])):
			var d: Vector2i = DIRS[int(side)]
			var nx := cur % COLS + d.x
			var ny := int(cur / float(COLS)) + d.y
			if nx < 0 or nx >= COLS or ny < 0 or ny >= ROWS:
				continue
			var n := ny * COLS + nx
			if not lit[n] and tile_sides(n, int(r[n])).has((int(side) + 2) % 4):
				lit[n] = true
				queue.append(n)
	return lit


static func lamp_lit(r: Array) -> bool:
	var last := LAMP_ROW * COLS + COLS - 1
	return bool(flow(r)[last]) and tile_sides(last, int(r[last])).has(1)


## The taps that turn the planned path into place, from the battery towards the lamp.
static func plan() -> Array:
	var steps: Array = []
	for cell in PATH:
		var index: int = int(cell[1]) * COLS + int(cell[0])
		var tile: Array = TILES[index]
		var turns := posmod(int(tile[2]) - int(tile[1]), 2 if tile[0] == "I" else 4)
		for k in turns:
			steps.append(["turn", int(cell[0]), int(cell[1])])
	return steps


static func selftest() -> Array:
	var errors: Array = []
	if TILES.size() != COLS * ROWS:
		errors.append("expected %d tiles, found %d" % [COLS * ROWS, TILES.size()])
		return errors
	var r := start_rots()
	if lamp_lit(r):
		errors.append("the start position already lights the lamp")
	var steps := plan()
	if steps.size() < 8:
		errors.append("the planned solution is too short to be a puzzle")
	for i in steps.size():
		var s: Array = steps[i]
		var index: int = int(s[2]) * COLS + int(s[1])
		r[index] = (int(r[index]) + 1) % 4
		if i < steps.size() - 1 and lamp_lit(r):
			errors.append("the lamp lights before the last planned turn (turn %d)" % (i + 1))
			break
	if not lamp_lit(r):
		errors.append("the planned turns do not light the lamp")
	var lit := flow(r)
	for cell in PATH:
		if not lit[int(cell[1]) * COLS + int(cell[0])]:
			errors.append("path cell %s carries no current in the solution" % str(cell))
	return errors


# --------------------------------------------------------------------- drawing

func paint(ci: Control) -> void:
	var origin := Vector2((size_px.x - COLS * CELL) * 0.5, TOP + 24)
	var grid := Rect2(origin, Vector2(COLS * CELL, ROWS * CELL))
	var lit := flow(rots)
	var lamp_on := lamp_lit(rots)
	var hot := Color("ffd23f")
	var cold := Color("8f9bb5")
	var src := Vector2(origin.x, origin.y + (SRC_ROW + 0.5) * CELL)
	var out := Vector2(grid.end.x, origin.y + (LAMP_ROW + 0.5) * CELL)
	# leads from the battery and to the lamp
	_wire(ci, src + Vector2(-70, 0), src, hot)
	_wire(ci, out, out + Vector2(70, 0), hot if lamp_on else cold)
	Art.box(ci, grid.grow(12), Color("1c2340"), 18, Art.INK, 4)
	for index in COLS * ROWS:
		var cell := Vector2(index % COLS, int(index / float(COLS)))
		var r := Rect2(origin + cell * CELL, Vector2(CELL, CELL))
		Art.box(ci, r.grow(-4), Color("2f3a5c"), 12, Color("46547e"), 2)
		var c := r.get_center()
		var col := hot if lit[index] else cold
		if lit[index]:
			Art.glow(ci, c, 58, Color(1, 0.85, 0.3, 0.35))
		for side in tile_sides(index, int(rots[index])):
			var d: Vector2i = DIRS[int(side)]
			_wire(ci, c, c + Vector2(d) * (CELL * 0.5 - 4.0), col)
		Art.disc(ci, c, 11, col, Art.INK, 3)
		zone(r, ["turn", index % COLS, int(index / float(COLS))])
	_battery(ci, src + Vector2(-104, 0))
	_lamp(ci, out + Vector2(104, 0), lamp_on)
	Art.ctext(ci, Vector2(size_px.x * 0.5, size_px.y - 32), "发亮的电线，就是已经通上电的电线", 22, Color("7a6a8c"))


func _wire(ci: CanvasItem, a: Vector2, b: Vector2, col: Color) -> void:
	Art.line(ci, a, b, Art.INK, 20)
	Art.line(ci, a, b, col, 12)


func _battery(ci: CanvasItem, c: Vector2) -> void:
	Art.box(ci, Rect2(c + Vector2(-36, -56), Vector2(72, 112)), Art.GREEN, 12, Art.INK, 4)
	Art.box(ci, Rect2(c + Vector2(-16, -70), Vector2(32, 16)), Color("c9ced6"), 5, Art.INK, 3)
	Art.box(ci, Rect2(c + Vector2(-36, -56), Vector2(72, 30)), Art.GOLD, 10, Art.INK, 4)
	Art.poly(ci, PackedVector2Array([c + Vector2(5, -14), c + Vector2(-13, 14), c + Vector2(-2, 14), c + Vector2(-7, 40),
		c + Vector2(13, 8), c + Vector2(2, 8), c + Vector2(8, -14)]), Art.WHITE, Art.INK, 2.5)
	Art.ctext(ci, c + Vector2(0, 76), "电池", 24, Art.INK)


func _lamp(ci: CanvasItem, c: Vector2, lit: bool) -> void:
	if lit:
		Art.glow(ci, c + Vector2(0, -8), 110, Color(1, 0.9, 0.4, 0.75))
		for i in 8:
			var d := Vector2.from_angle(TAU * i / 8.0 + t)
			Art.line(ci, c + Vector2(0, -8) + d * 50, c + Vector2(0, -8) + d * 64, Art.GOLD, 5)
	Art.box(ci, Rect2(c + Vector2(-16, 22), Vector2(32, 26)), Color("c9ced6"), 6, Art.INK, 3)
	Art.disc(ci, c + Vector2(0, -8), 38, Color("fff3a8") if lit else Color("d8dce8"), Art.INK, 4)
	Art.path(ci, PackedVector2Array([c + Vector2(-12, 14), c + Vector2(-6, -6), c + Vector2(0, 6), c + Vector2(6, -6), c + Vector2(12, 14)]),
		Art.ORANGE if lit else Color("8f9bb5"), 3)
	Art.ctext(ci, c + Vector2(0, 76), "灯泡", 24, Art.INK)
