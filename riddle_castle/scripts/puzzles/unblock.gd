extends "res://scripts/puzzle_base.gd"
## Sliding crates in a 6 x 6 yard: get the golden treasure crate out through the gap in the
## right-hand wall. Every crate slides only along its own length (long side left-right
## crates move left-right, tall crates move up-down) and none can jump over another.
## params:
##   blocks     [[col, row, length, "h" | "v"], ...]   block 0 is the treasure: horizontal,
##              on the exit row
##   exit_row   row of the gap in the right wall (default: block 0's row)
##   solution   [[block, delta], ...]   delta in cells, + is right / down (the owl plays it)
##   min_moves  optional: check_params confirms by search that this is the fewest moves
##              (one move = one crate sliding any distance)
##   title, help
## actions: ["cell", col, row] - tap a crate to pick it, then tap an empty cell in its line
##          to slide it there (the same tap on another crate picks that one instead)

const N := 6
const CELL := 70.0
const ORIGIN := Vector2(78, 124)

var blocks: Array = []               # [fixed coordinate, length, "h"/"v"] per crate
var pos: Array = []                  # moving coordinate per crate
var start_pos: Array = []
var exit_row := 2
var sel := -1
var moves := 0
var _out_at := -1.0


func setup() -> void:
	var spec: Array = params.get("blocks", [[0, 2, 2, "h"]])
	exit_row = int(params.get("exit_row", int(spec[0][1])))
	for b: Array in spec:
		var h := str(b[3]) == "h"
		blocks.append([int(b[1]) if h else int(b[0]), int(b[2]), "h" if h else "v"])
		start_pos.append(int(b[0]) if h else int(b[1]))
	title = params.get("title", "挪箱子")
	help = params.get("help", "箱子只能顺着自己的长边滑动。把金色宝箱从右边的缺口推出去！")
	size_px = Vector2(1040, 570)
	can_reset = true
	live = true
	reset()


func reset() -> void:
	pos = start_pos.duplicate()
	sel = -1
	moves = 0
	_out_at = -1.0


func auto_steps() -> Array:
	var steps: Array = []
	var p := start_pos.duplicate()
	for mv: Array in params.get("solution", []):
		var b := int(mv[0])
		var d := int(mv[1])
		var length: int = blocks[b][1]
		steps.append(["cell"] + _cell_of(b, int(p[b])))
		var to := int(p[b]) + length - 1 + d if d > 0 else int(p[b]) + d
		steps.append(["cell"] + _cell_of(b, to))
		p[b] = int(p[b]) + d
	return steps


## [col, row] of the cell at moving coordinate k on crate b's line.
func _cell_of(b: int, k: int) -> Array:
	return [k, blocks[b][0]] if blocks[b][2] == "h" else [blocks[b][0], k]


func act(action: Variant) -> void:
	if not (action is Array) or action[0] != "cell" or _out_at >= 0.0:
		return
	var c := int(action[1])
	var r := int(action[2])
	var grid := occupancy(blocks, pos)
	var here: int = grid[r * N + c]
	if here >= 0:
		sel = here
		Audio.sfx("tap", 1.2)
		return
	if sel < 0:
		say("先点一只箱子，再点它要去的空格。")
		return
	var b: Array = blocks[sel]
	var k := c if b[2] == "h" else r
	if (b[2] == "h" and r != b[0]) or (b[2] == "v" and c != b[0]):
		wrong("这只箱子只能%s滑。点它那一%s上的空格吧。" % ["左右" if b[2] == "h" else "上下", "行" if b[2] == "h" else "列"])
		return
	var p: int = pos[sel]
	var d := k - (p + int(b[1]) - 1) if k > p else k - p
	for step in range(1, absi(d) + 1):
		var probe := p + int(b[1]) - 1 + step if d > 0 else p - step
		var cell := _cell_of(sel, probe)
		if grid[int(cell[1]) * N + int(cell[0])] >= 0:
			wrong("路上有别的箱子挡着，滑不过去。")
			return
	pos[sel] = p + d
	moves += 1
	Audio.sfx("move")
	if int(pos[0]) == N - int(blocks[0][1]):
		sel = -1
		_out_at = t
		finish()


func _slide_out() -> float:
	return 0.0 if _out_at < 0.0 else minf((t - _out_at) * 360.0, 260.0)


# ------------------------------------------------------------------ rules (static)

## Which crate covers each cell (-1 = empty), row by row.
static func occupancy(bl: Array, p: Array) -> PackedInt32Array:
	var grid := PackedInt32Array()
	grid.resize(N * N)
	grid.fill(-1)
	for i in bl.size():
		for k in int(bl[i][1]):
			var c: int = int(p[i]) + k if bl[i][2] == "h" else int(bl[i][0])
			var r: int = int(bl[i][0]) if bl[i][2] == "h" else int(p[i]) + k
			if c >= 0 and r >= 0 and c < N and r < N:
				grid[r * N + c] = i
	return grid


## Fewest moves to free the treasure (breadth-first search; states are coded as one
## integer in base 6). -1 unsolvable, -2 search too big.
static func min_moves(bl: Array, start: Array, max_states := 120000) -> int:
	var n := bl.size()
	var powers := PackedInt64Array()
	var pw := 1
	for i in n:
		powers.append(pw)
		pw *= N
	var key0 := 0
	for i in n:
		key0 += int(start[i]) * powers[i]
	var goal_x := N - int(bl[0][1])
	var seen := {key0: true}
	var frontier := PackedInt64Array([key0])
	var depth := 0
	var p := PackedInt32Array()
	p.resize(n)
	var grid := PackedInt32Array()
	grid.resize(N * N)
	while frontier.size() > 0:
		var next := PackedInt64Array()
		for key in frontier:
			var rest := key
			for i in n:
				p[i] = rest % N
				rest /= N
			if p[0] == goal_x:
				return depth
			grid.fill(-1)
			for i in n:
				var fixed: int = bl[i][0]
				var h: bool = bl[i][2] == "h"
				for k in int(bl[i][1]):
					grid[(fixed * N + p[i] + k) if h else ((p[i] + k) * N + fixed)] = i
			for i in n:
				var fixed2: int = bl[i][0]
				var h2: bool = bl[i][2] == "h"
				var length: int = bl[i][1]
				for dir in [-1, 1]:
					var d: int = dir
					while true:
						var probe: int = p[i] + d if dir < 0 else p[i] + length - 1 + d
						if probe < 0 or probe >= N:
							break
						if grid[(fixed2 * N + probe) if h2 else (probe * N + fixed2)] >= 0:
							break
						var nk: int = key + d * powers[i]
						if not seen.has(nk):
							seen[nk] = true
							next.append(nk)
						d += dir
		if seen.size() > max_states:
			return -2
		frontier = next
		depth += 1
	return -1


static func check_params(prm: Dictionary) -> Array:
	var errors: Array = []
	var spec: Array = prm.get("blocks", [])
	if spec.is_empty():
		return ["unblock needs blocks"]
	var bl: Array = []
	var start: Array = []
	for b: Array in spec:
		var h := str(b[3]) == "h"
		if int(b[2]) < 2 or int(b[2]) > 3:
			errors.append("crate %s: length must be 2 or 3" % str(b))
		bl.append([int(b[1]) if h else int(b[0]), int(b[2]), "h" if h else "v"])
		start.append(int(b[0]) if h else int(b[1]))
		var end_c := int(b[0]) + (int(b[2]) - 1 if h else 0)
		var end_r := int(b[1]) + (0 if h else int(b[2]) - 1)
		if int(b[0]) < 0 or int(b[1]) < 0 or end_c >= N or end_r >= N:
			errors.append("crate %s leaves the yard" % str(b))
	if not errors.is_empty():
		return errors
	var ex := int(prm.get("exit_row", int(spec[0][1])))
	if bl[0][2] != "h" or int(bl[0][0]) != ex:
		errors.append("block 0 must be horizontal on the exit row")
	var cells := 0
	for b2: Array in bl:
		cells += int(b2[1])
	var grid := occupancy(bl, start)
	var filled := 0
	for v in grid:
		if v >= 0:
			filled += 1
	if filled != cells:
		errors.append("crates overlap")
	if int(start[0]) == N - int(bl[0][1]):
		errors.append("the treasure is already at the gap")
	if not errors.is_empty():
		return errors
	# play the solution
	var p := start.duplicate()
	var sol: Array = prm.get("solution", [])
	if sol.is_empty():
		return ["a solution is needed (the owl plays it)"]
	for m in sol.size():
		if int(p[0]) == N - int(bl[0][1]):
			return ["the solution frees the treasure already after %d moves" % m]
		var b3 := int(sol[m][0])
		var d := int(sol[m][1])
		if b3 < 0 or b3 >= bl.size() or d == 0:
			return ["solution move %d is malformed" % (m + 1)]
		var g := occupancy(bl, p)
		var length := int(bl[b3][1])
		for s in range(1, absi(d) + 1):
			var probe: int = int(p[b3]) + length - 1 + s if d > 0 else int(p[b3]) - s
			if probe < 0 or probe >= N:
				return ["solution move %d slides crate %d out of the yard" % [m + 1, b3]]
			var idx: int = (int(bl[b3][0]) * N + probe) if bl[b3][2] == "h" else (probe * N + int(bl[b3][0]))
			if g[idx] >= 0:
				return ["solution move %d runs crate %d into crate %d" % [m + 1, b3, g[idx]]]
		p[b3] = int(p[b3]) + d
	if int(p[0]) != N - int(bl[0][1]):
		return ["the solution does not bring the treasure to the gap"]
	if prm.has("min_moves"):
		var best := min_moves(bl, start)
		if best >= 0 and best != int(prm.min_moves):
			errors.append("fewest moves is %d, not %d" % [best, int(prm.min_moves)])
		elif best == -1:
			errors.append("the search finds no way out")
	return errors


# --------------------------------------------------------------------- drawing

func _rect_of(i: int, k: int) -> Rect2:
	var b: Array = blocks[i]
	var length := int(b[1])
	if b[2] == "h":
		return Rect2(ORIGIN + Vector2(k, int(b[0])) * CELL, Vector2(length, 1) * CELL)
	return Rect2(ORIGIN + Vector2(int(b[0]), k) * CELL, Vector2(1, length) * CELL)


func paint(ci: Control) -> void:
	var yard := Rect2(ORIGIN, Vector2(N, N) * CELL)
	# the outside lane behind the gap
	var lane := Rect2(yard.end.x, ORIGIN.y + exit_row * CELL - 4, 150, CELL + 8)
	Art.box(ci, lane, Color("d8cdb6"), 8, Art.INK, 3)
	for k in 3:
		Art.tri(ci, lane.position + Vector2(40 + k * 36, 22), lane.position + Vector2(40 + k * 36, CELL - 14),
			lane.position + Vector2(60 + k * 36, CELL * 0.5 + 4), Color(Art.GOLD, 0.8), Art.CLEAR, 0)
	# walls and floor
	Art.box(ci, yard.grow(16), Color("7a6a5a"), 14, Art.INK, 4)
	ci.draw_rect(yard, Color("e8dcc4"))
	for k in range(1, N):
		ci.draw_line(ORIGIN + Vector2(k * CELL, 0), ORIGIN + Vector2(k * CELL, yard.size.y), Color("d4c6aa"), 2.0)
		ci.draw_line(ORIGIN + Vector2(0, k * CELL), ORIGIN + Vector2(yard.size.x, k * CELL), Color("d4c6aa"), 2.0)
	# the gap in the right wall
	ci.draw_rect(Rect2(yard.end.x - 2, ORIGIN.y + exit_row * CELL + 2, 20, CELL - 4), Color("e8dcc4"))
	# reachable cells of the picked crate
	var grid := occupancy(blocks, pos)
	if sel >= 0:
		for k in _reachable(sel, grid):
			var cell := _cell_of(sel, k)
			var cc := ORIGIN + (Vector2(int(cell[0]), int(cell[1])) + Vector2(0.5, 0.5)) * CELL
			Art.disc(ci, cc, 12, Color(Art.GOLD, 0.6), Color(Art.INK, 0.4), 2)
	# crates
	for i in blocks.size():
		var r := _rect_of(i, int(pos[i])).grow(-5)
		if i == 0:
			r.position.x += _slide_out()
		_crate(ci, r, i, i == sel)
	# every cell is tappable
	for row in N:
		for col in N:
			zone(Rect2(ORIGIN + Vector2(col, row) * CELL, Vector2(CELL, CELL)), ["cell", col, row])
	# side panel
	var side := Rect2(724, 130, 280, 250)
	Art.box(ci, side, Art.WHITE, 18, Art.INK, 3)
	Art.ctext(ci, Vector2(side.get_center().x, side.position.y + 40), "已经挪了 %d 次" % moves, 30, Art.INK)
	Art.para(ci, Rect2(side.position.x + 22, side.position.y + 80, side.size.x - 44, 150),
		"先点一只箱子，再点它那一行（或那一列）上的空格，它就会滑过去。", 22, Color("6b5f7a"))
	if params.has("min_moves"):
		Art.ctext(ci, Vector2(side.get_center().x, side.end.y + 34), "高手最少只要 %d 次" % int(params.min_moves), 22, Color("8a7a9c"))


func _reachable(i: int, grid: PackedInt32Array) -> Array:
	var out: Array = []
	var b: Array = blocks[i]
	for dir in [-1, 1]:
		var d: int = dir
		while true:
			var probe: int = int(pos[i]) + d if dir < 0 else int(pos[i]) + int(b[1]) - 1 + d
			if probe < 0 or probe >= N:
				break
			var cell := _cell_of(i, probe)
			if grid[int(cell[1]) * N + int(cell[0])] >= 0:
				break
			out.append(probe)
			d += dir
	return out


func _crate(ci: CanvasItem, r: Rect2, i: int, picked: bool) -> void:
	if picked:
		Art.glow(ci, r.get_center(), maxf(r.size.x, r.size.y) * 0.75, Color(1, 0.9, 0.4, 0.6))
	if i == 0:
		Art.box(ci, r, Color("f2b632"), 10, Art.INK, 4 if not picked else 6)
		Art.box(ci, Rect2(r.position.x + 8, r.position.y + 8, r.size.x - 16, r.size.y * 0.32), Color("ffd96a"), 6, Color("b9831c"), 2)
		Art.box(ci, Rect2(r.get_center().x - 12, r.get_center().y - 6, 24, 24), Color("b9831c"), 4, Art.INK, 2.5)
		Art.disc(ci, Vector2(r.get_center().x, r.get_center().y + 4), 4, Art.INK, Art.CLEAR, 0)
		for k in 3:
			Art.sparkle(ci, r.position + Vector2(r.size.x * (0.2 + 0.3 * k), 10 + 4 * sin(t * 3.0 + k)), 5, Color(1, 1, 1, 0.85))
		return
	var long := int(blocks[i][1]) == 3
	var col := Color("8fa3b8") if long else Color("c58f4f").lerp(Color("a8693a"), Art.rnd(i * 7))
	Art.box(ci, r, col, 8, Art.GOLD if picked else Art.INK, 6 if picked else 3)
	var inner := r.grow(-9)
	if long:
		for k in 3:
			var p := inner.position + inner.size * Vector2(0.5, (k + 0.5) / 3.0) if blocks[i][2] == "v" else inner.position + inner.size * Vector2((k + 0.5) / 3.0, 0.5)
			Art.disc(ci, p, 5, col.darkened(0.3), Art.CLEAR, 0)
		ci.draw_rect(inner, col.darkened(0.2), false, 2.0)
	else:
		ci.draw_rect(inner, col.darkened(0.15), false, 3.0)
		Art.line(ci, inner.position, inner.end, col.darkened(0.25), 4)
		Art.line(ci, Vector2(inner.end.x, inner.position.y), Vector2(inner.position.x, inner.end.y), col.darkened(0.25), 4)


static func samples() -> Array:
	return [
		# 12+: 8 moves at least
		{"title": "挪箱子", "min_moves": 8,
			"blocks": [[1, 2, 2, "h"], [3, 1, 2, "v"], [4, 0, 3, "v"], [3, 5, 2, "h"], [3, 3, 2, "h"], [3, 4, 2, "h"], [2, 3, 2, "v"]],
			"solution": [[0, -1], [1, -1], [3, -1], [6, -3], [4, -1], [5, -1], [2, 3], [0, 4]]},
		# 15+: 18 moves at least
		{"title": "仓库里的宝箱", "min_moves": 18,
			"blocks": [[0, 2, 2, "h"], [2, 5, 2, "h"], [2, 1, 3, "v"], [5, 2, 2, "v"], [2, 4, 2, "h"], [5, 0, 2, "v"], [0, 3, 2, "h"], [0, 4, 2, "v"], [4, 1, 3, "v"], [3, 1, 2, "v"]],
			"solution": [[1, 1], [2, -1], [3, 1], [4, 1], [8, -1], [6, 3], [2, 3], [0, 1], [7, -4], [0, -1], [2, -3], [1, -3], [4, -3], [6, -3], [2, 3], [8, 3], [9, -1], [0, 4]]},
		# adult: 34 moves at least, almost every crate has to move several times
		{"title": "石板迷阵", "min_moves": 34,
			"blocks": [[1, 2, 2, "h"], [5, 1, 3, "v"], [4, 1, 3, "v"], [0, 0, 2, "h"], [4, 4, 2, "h"], [1, 3, 3, "h"], [0, 1, 2, "h"], [3, 0, 2, "h"], [2, 0, 2, "v"], [3, 4, 2, "v"], [0, 2, 3, "v"]],
			"solution": [[1, -1], [10, 1], [0, -1], [8, 1], [7, -1], [2, -1], [5, 2], [8, 3], [0, 1], [5, -2], [2, 1], [6, 1], [7, 1], [3, 1], [10, -3], [5, -1], [9, -3], [5, 1], [10, 3], [0, -1], [3, -1], [6, -1], [7, -1], [2, -1], [5, 2], [8, -3], [4, -2], [5, -2], [1, 3], [2, 3], [7, 2], [8, -1], [9, -1], [0, 4]]},
	]
