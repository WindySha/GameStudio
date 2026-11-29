extends "res://scripts/puzzle_base.gd"
## Water pipes: turn the pipe tiles until water runs from the tap to every outlet.
## Water fills the pipes it reaches at once, so the player can follow it.
## params:
##   cols, rows   grid size, up to 7 x 5
##   tiles        one shape per cell, row by row - an Array of strings, or one String with a
##                letter per cell: "I" straight, "L" corner, "T" three-way, "X" cross,
##                "E" dead end, "." no tile
##   start        rotation of every cell at the start (0-3, quarter turns clockwise)
##   solution     planned rotation of every cell (-1 = this tile is not needed)
##   source       [col, row, side]: the tap is outside that cell, on that side
##   sinks        [[col, row, side], ...]: outlets outside those cells, on those sides
##                (side 0 up, 1 right, 2 down, 3 left)
##   no_leaks     true: also every pipe end the water reaches must lead somewhere
##   title, help
## actions: ["turn", index] (index = row * cols + col; turns that tile a quarter clockwise)

## Sides a shape opens to at rotation 0 (0 up, 1 right, 2 down, 3 left).
const SHAPES := {"I": [0, 2], "L": [0, 1], "T": [0, 1, 2], "X": [0, 1, 2, 3], "E": [0]}
const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const WATER := Color("4fb3ff")
const PIPE := Color("b8bfcc")

var cols := 5
var rows := 4
var tiles: Array = []
var start: Array = []
var solution: Array = []
var source: Array = [0, 0, 3]
var sinks: Array = []
var no_leaks := false
var rots: Array = []
var wet := {}
var moves := 0


func setup() -> void:
	cols = int(params.get("cols", 5))
	rows = int(params.get("rows", 4))
	tiles = tile_list(params.get("tiles", ""))
	start = params.get("start", [])
	solution = params.get("solution", [])
	source = params.get("source", [0, 0, 3])
	sinks = params.get("sinks", [])
	no_leaks = bool(params.get("no_leaks", false))
	title = params.get("title", "接通水管")
	help = params.get("help", "点一下水管，它就会转一下。让水从水龙头流到每一个出水口")
	size_px = Vector2(1000, 560)
	can_reset = true
	reset()


func reset() -> void:
	rots = start.duplicate()
	moves = 0
	wet = flood(cols, rows, tiles, rots, source)


func auto_steps() -> Array:
	var steps: Array = []
	for i in tiles.size():
		for k in taps_needed(str(tiles[i]), int(start[i]), int(solution[i])):
			steps.append(["turn", i])
	return steps


func act(action: Variant) -> void:
	if not (action is Array) or action[0] != "turn":
		return
	var i := int(action[1])
	if str(tiles[i]) == ".":
		return
	rots[i] = (int(rots[i]) + 1) % 4
	moves += 1
	var before := wet.size()
	wet = flood(cols, rows, tiles, rots, source)
	Audio.sfx("water" if wet.size() > before else "gear", 1.1)
	if is_solved(cols, rows, tiles, rots, source, sinks, no_leaks):
		finish()


# ------------------------------------------------------------------ the rules

static func tile_list(raw: Variant) -> Array:
	var out: Array = []
	if raw is String:
		for ch in str(raw):
			out.append(ch)
	else:
		for t in raw:
			out.append(str(t))
	return out


static func openings(shape: String, rot: int) -> Array:
	var out: Array = []
	for s in SHAPES.get(shape, []):
		out.append((int(s) + rot) % 4)
	return out


## Cells the water reaches: {cell index: true}.
static func flood(c: int, r: int, t: Array, rs: Array, src: Array) -> Dictionary:
	var seen := {}
	var first := int(src[1]) * c + int(src[0])
	if not openings(str(t[first]), int(rs[first])).has(int(src[2])):
		return seen
	seen[first] = true
	var stack := [first]
	while not stack.is_empty():
		var i: int = stack.pop_back()
		var x := i % c
		var y := i / c
		for s in openings(str(t[i]), int(rs[i])):
			var d: Vector2i = DIRS[s]
			var nx := x + d.x
			var ny := y + d.y
			if nx < 0 or ny < 0 or nx >= c or ny >= r:
				continue
			var j := ny * c + nx
			if seen.has(j):
				continue
			if openings(str(t[j]), int(rs[j])).has((s + 2) % 4):
				seen[j] = true
				stack.append(j)
	return seen


static func is_solved(c: int, r: int, t: Array, rs: Array, src: Array, outs: Array, strict: bool) -> bool:
	var reached := flood(c, r, t, rs, src)
	for o: Array in outs:
		var i := int(o[1]) * c + int(o[0])
		if not reached.has(i) or not openings(str(t[i]), int(rs[i])).has(int(o[2])):
			return false
	if strict:
		for i: int in reached:
			var x := i % c
			var y := i / c
			for s in openings(str(t[i]), int(rs[i])):
				if _end_ok(c, r, t, rs, src, outs, x, y, s):
					continue
				return false
	return true


## Does the pipe end at side s of cell (x, y) lead into another pipe, the tap or an outlet?
static func _end_ok(c: int, r: int, t: Array, rs: Array, src: Array, outs: Array, x: int, y: int, s: int) -> bool:
	if x == int(src[0]) and y == int(src[1]) and s == int(src[2]):
		return true
	for o: Array in outs:
		if x == int(o[0]) and y == int(o[1]) and s == int(o[2]):
			return true
	var d: Vector2i = DIRS[s]
	var nx := x + d.x
	var ny := y + d.y
	if nx < 0 or ny < 0 or nx >= c or ny >= r:
		return false
	var j := ny * c + nx
	return openings(str(t[j]), int(rs[j])).has((s + 2) % 4)


## Fewest quarter turns from one rotation to another that opens the same sides.
static func taps_needed(shape: String, from: int, to: int) -> int:
	if to < 0 or shape == ".":
		return 0
	var want := openings(shape, to)
	want.sort()
	for k in 4:
		var have := openings(shape, (from + k) % 4)
		have.sort()
		if have == want:
			return k
	return 0


# ---------------------------------------------------------------------- drawing

## Room kept free around the grid on each side (up, right, down, left) for the tap and
## the outlets drawn there.
func _pads() -> Array:
	var pads := [18.0, 18.0, 18.0, 18.0]
	for e: Array in [source] + sinks:
		pads[int(e[2])] = 60.0
	return pads


func _cell() -> float:
	var pads := _pads()
	return floorf(minf(minf(400.0 - pads[0] - pads[2], 404.0) / rows, minf(900.0 - pads[1] - pads[3], 700.0) / cols))


func _grid() -> Rect2:
	var cell := _cell()
	var pads := _pads()
	var size := Vector2(cols, rows) * cell
	var area := Rect2(50 + pads[3], 116 + pads[0], 900 - pads[1] - pads[3], 400 - pads[0] - pads[2])
	return Rect2(area.position + (area.size - size) * 0.5, size)


func paint(ci: Control) -> void:
	var cell := _cell()
	var grid := _grid()
	Art.box(ci, grid.grow(14), Color("6b5a48"), 18, Art.INK, 4)
	ci.draw_rect(grid, Color("8a7560"))
	for i in tiles.size():
		var r := Rect2(grid.position + Vector2(i % cols, i / cols) * cell, Vector2(cell, cell))
		Art.box(ci, r.grow(-2), Color("9c8670"), 8, Color("6b5a48"), 2)
		var shape := str(tiles[i])
		if shape == ".":
			continue
		_draw_pipe(ci, r, shape, int(rots[i]), wet.has(i))
		zone(r, ["turn", i])
	# tap and outlets
	_draw_end(ci, grid, cell, source, true, true)
	for o: Array in sinks:
		var i := int(o[1]) * cols + int(o[0])
		var full := wet.has(i) and openings(str(tiles[i]), int(rots[i])).has(int(o[2]))
		_draw_end(ci, grid, cell, o, false, full)
	var done_count := 0
	for o: Array in sinks:
		var j := int(o[1]) * cols + int(o[0])
		if wet.has(j) and openings(str(tiles[j]), int(rots[j])).has(int(o[2])):
			done_count += 1
	Art.ctext(ci, Vector2(size_px.x * 0.5, size_px.y - 26), "出水口 %d / %d    转了 %d 下" % [done_count, sinks.size(), moves], 24, Art.INK)


func _draw_pipe(ci: CanvasItem, r: Rect2, shape: String, rot: int, full: bool) -> void:
	var c := r.get_center()
	var half := r.size.x * 0.5
	var w := r.size.x * 0.26
	var col := WATER if full else PIPE
	for s in openings(shape, rot):
		var d := Vector2(DIRS[s])
		Art.line(ci, c, c + d * half, Art.INK, w + 6)
	for s in openings(shape, rot):
		var d2 := Vector2(DIRS[s])
		Art.line(ci, c, c + d2 * (half - 1), col, w)
		Art.line(ci, c + d2 * (half - 8), c + d2 * (half - 1), col.darkened(0.15), w + 4)
	Art.disc(ci, c, w * 0.62, col.darkened(0.08), Art.INK, 3)
	if shape == "E":
		Art.disc(ci, c, w * 0.75, col.darkened(0.2), Art.INK, 3)
	if full:
		Art.disc(ci, c + Vector2(-w, -w) * 0.18, w * 0.16, Color(1, 1, 1, 0.7), Art.CLEAR, 0)


## The tap (is_source) or an outlet, just outside the grid on the given side.
func _draw_end(ci: CanvasItem, grid: Rect2, cell: float, at: Array, is_source: bool, full: bool) -> void:
	var s := int(at[2])
	var cc := grid.position + (Vector2(int(at[0]), int(at[1])) + Vector2(0.5, 0.5)) * cell
	var d := Vector2(DIRS[s])
	var p := cc + d * (cell * 0.5 + 26)
	Art.line(ci, cc + d * cell * 0.5, p, Art.INK, cell * 0.26 + 6)
	Art.line(ci, cc + d * cell * 0.5, p, WATER if full else PIPE, cell * 0.26)
	if is_source:
		Art.disc(ci, p, 24, Color("c9ced6"), Art.INK, 3)
		Art.disc(ci, p, 10, Art.RED, Art.INK, 2.5)
		Art.line(ci, p - d.orthogonal() * 18, p + d.orthogonal() * 18, Art.INK, 5)
	else:
		Art.disc(ci, p, 22, Color("8fdc7a") if full else Color("d8d2c4"), Art.INK, 3)
		if full:
			Art.glow(ci, p, 40, Color(WATER, 0.5))
			for k in 3:
				var a := -PI / 2 + (k - 1) * 0.6
				Art.disc(ci, p + Vector2(cos(a), sin(a)) * 12, 5, Color("ff8fab"), Art.INK, 1.5)
		else:
			Art.disc(ci, p, 8, Color("8a7a6a"), Art.CLEAR, 0)


static func check_params(p: Dictionary) -> Array:
	var errors: Array = []
	var c := int(p.get("cols", 0))
	var r := int(p.get("rows", 0))
	if c < 2 or c > 7 or r < 2 or r > 5:
		errors.append("pipes: grid must be 2-7 columns by 2-5 rows")
		return errors
	var t := tile_list(p.get("tiles", ""))
	var st: Array = p.get("start", [])
	var sol: Array = p.get("solution", [])
	if t.size() != c * r or st.size() != c * r or sol.size() != c * r:
		errors.append("pipes: tiles, start and solution need %d entries each" % (c * r))
		return errors
	for shape in t:
		if not (SHAPES.has(shape) or shape == "."):
			errors.append("pipes: unknown tile '%s'" % shape)
			return errors
	var src: Array = p.get("source", [])
	var outs: Array = p.get("sinks", [])
	if src.size() != 3 or outs.is_empty():
		errors.append("pipes: need a source [col, row, side] and at least one sink")
		return errors
	for e: Array in [src] + outs:
		var x := int(e[0])
		var y := int(e[1])
		var s := int(e[2])
		var on_edge := (s == 0 and y == 0) or (s == 2 and y == r - 1) or (s == 3 and x == 0) or (s == 1 and x == c - 1)
		if not on_edge:
			errors.append("pipes: %s is not on the outer edge of the grid" % str(e))
	var strict := bool(p.get("no_leaks", false))
	var planned: Array = []
	for i in t.size():
		planned.append(int(sol[i]) if int(sol[i]) >= 0 else int(st[i]))
	if not is_solved(c, r, t, planned, src, outs, strict):
		errors.append("pipes: the solution rotations do not bring water to every outlet")
	if is_solved(c, r, t, st, src, outs, strict):
		errors.append("pipes: the start is already solved")
	return errors


static func samples() -> Array:
	return [
		# 10+: 5 x 4, one outlet
		{"cols": 5, "rows": 4, "tiles": "TILLTLLLLLILILLLIIIL",
			"start": [1, 2, 2, 2, 2, 3, 0, 0, 1, 2, 1, 2, 1, 2, 1, 3, 0, 0, 2, 2],
			"solution": [-1, -1, -1, -1, -1, 2, -1, -1, -1, -1, 0, -1, -1, -1, 1, 0, 1, 1, 1, 3],
			"source": [0, 1, 3], "sinks": [[4, 2, 1]]},
		# 12+: 6 x 5, two outlets
		{"cols": 6, "rows": 5, "tiles": "LLILLLLLLTIILLLLLILITIIILLLLLI",
			"start": [3, 1, 3, 3, 1, 2, 3, 3, 2, 0, 2, 3, 0, 2, 1, 2, 0, 1, 1, 1, 0, 2, 2, 2, 1, 3, 0, 3, 1, 2],
			"solution": [2, -1, -1, -1, -1, -1, 0, 2, 1, 1, 1, 1, -1, 0, 3, 0, 2, -1, -1, -1, -1, -1, 0, -1, -1, -1, -1, -1, 0, 1],
			"source": [0, 0, 3], "sinks": [[5, 1, 1], [5, 4, 1]], "title": "给两块花圃浇水"},
		# 15+: 7 x 5, three outlets, no leaks allowed
		{"cols": 7, "rows": 5, "tiles": "LILILIILILILILLIITILLILTLLLILILTLLI",
			"start": [1, 3, 3, 2, 3, 0, 2, 3, 2, 3, 1, 1, 0, 1, 1, 1, 1, 0, 3, 1, 2, 1, 0, 1, 3, 2, 0, 1, 0, 2, 3, 3, 1, 3, 0],
			"solution": [-1, -1, -1, -1, 1, 1, 1, -1, -1, 1, 1, 3, -1, -1, 2, -1, 0, -1, -1, -1, -1, 0, -1, 0, 2, 1, 2, -1, 0, 1, 3, 0, 3, 0, 1],
			"source": [0, 2, 3], "sinks": [[6, 0, 1], [6, 4, 1], [3, 4, 2]], "no_leaks": true,
			"title": "三个出水口", "help": "让水流到三个出水口，而且水管不能有漏水的口子"},
	]
