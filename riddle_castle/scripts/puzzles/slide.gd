extends "res://scripts/puzzle_base.gd"
## Sliding tiles: put the tiles back in order (1, 2, 3 ... with the gap at the bottom
## right). Tapping a tile in the gap's row or column slides it - and every tile between
## it and the gap - one step towards the gap.
## params:
##   n          3 or 4
##   start      Array of n*n tile numbers (0 = the gap), row by row; or instead:
##   scramble   number of random moves from the solved board, with
##   seed       the random seed (the same seed always gives the same board)
##   solution   (only with a 4x4 "start") the cells to tap, in order, that solve it
##   style      "numbers" (default) or "picture": a little castle landscape cut into tiles,
##              each with a small number in its corner so it stays solvable by eye
##   title, help
## The demonstration: 3x3 is solved optimally at runtime (two-sided breadth-first search,
## a few milliseconds); 4x4 replays the scramble backwards, or the given "solution".
## actions: ["tap", cell index]

const PIC := [
	# [colour, kind, data] in a 1 x 1 picture; kind "rect" [x, y, w, h], "oval" [cx, cy, rx, ry],
	# "poly" [x0, y0, x1, y1, ...]
	[Color("8fd3ff"), "rect", [0.0, 0.0, 1.0, 0.62]],
	[Color("c6ecff"), "rect", [0.0, 0.42, 1.0, 0.2]],
	[Color("ffe066"), "oval", [0.8, 0.17, 0.1, 0.1]],
	[Color("ffffff"), "oval", [0.2, 0.16, 0.12, 0.05]],
	[Color("ffffff"), "oval", [0.3, 0.13, 0.09, 0.05]],
	[Color("7ccf6b"), "oval", [0.2, 0.86, 0.55, 0.32]],
	[Color("5cb85c"), "oval", [0.88, 0.9, 0.5, 0.33]],
	[Color("8c7bd6"), "rect", [0.36, 0.34, 0.28, 0.4]],
	[Color("7564c4"), "rect", [0.29, 0.24, 0.12, 0.5]],
	[Color("7564c4"), "rect", [0.59, 0.24, 0.12, 0.5]],
	[Color("ef5b5b"), "poly", [0.27, 0.25, 0.35, 0.08, 0.43, 0.25]],
	[Color("ef5b5b"), "poly", [0.57, 0.25, 0.65, 0.08, 0.73, 0.25]],
	[Color("4a3c2a"), "rect", [0.455, 0.56, 0.09, 0.18]],
	[Color("ffd76a"), "rect", [0.33, 0.33, 0.04, 0.07]],
	[Color("ffd76a"), "rect", [0.63, 0.33, 0.04, 0.07]],
	[Color("3f8f4a"), "rect", [0.1, 0.55, 0.03, 0.12]],
	[Color("2f9e57"), "oval", [0.115, 0.52, 0.07, 0.09]],
	[Color("d9a441"), "rect", [0.0, 0.94, 1.0, 0.06]],
]
const TILE_COLORS := [Color("ffb36b"), Color("ffd76a"), Color("8fdc7a"), Color("6fc8e8"), Color("a99af0"), Color("ff9ab8")]

var n := 3
var start: Array = []
var tiles: Array = []
var moves := 0
var style := "numbers"
var _plan: Array = []                # the demonstration's taps
var _pieces := {}                    # tile number -> clipped picture polygons


func setup() -> void:
	n = clampi(int(params.get("n", 3)), 2, 5)
	style = str(params.get("style", "numbers"))
	var made := make_start(params)
	start = made[0]
	_plan = made[1]
	title = params.get("title", "滑块拼图")
	help = params.get("help", "点空格同一行或同一列的方块，它就会滑过去。把方块按顺序排好")
	size_px = Vector2(980, 560)
	can_reset = true
	if style == "picture":
		_cut_picture()
	reset()


func reset() -> void:
	tiles = start.duplicate()
	moves = 0


func auto_steps() -> Array:
	var steps: Array = []
	for c in _plan:
		steps.append(["tap", int(c)])
	return steps


func act(action: Variant) -> void:
	if not (action is Array) or action[0] != "tap":
		return
	var i := int(action[1])
	var gap := tiles.find(0)
	if i == gap or (i % n != gap % n and i / n != gap / n):
		return
	var step := 1 if i > gap else -1
	if i / n != gap / n:
		step *= n
	var at := gap
	while at != i:
		tiles[at] = tiles[at + step]
		at += step
		moves += 1
	tiles[i] = 0
	Audio.sfx("move", 0.9 + randf() * 0.2)
	if tiles == solved_board(n):
		finish()


static func solved_board(size: int) -> Array:
	var b: Array = []
	for i in range(1, size * size):
		b.append(i)
	b.append(0)
	return b


## [start board, demonstration taps] from the params.
static func make_start(p: Dictionary) -> Array:
	var size := clampi(int(p.get("n", 3)), 2, 5)
	if p.has("start"):
		var b: Array = []
		for v in p.start:
			b.append(int(v))
		var plan: Array = []
		if p.has("solution"):
			for c in p.solution:
				plan.append(int(c))
		elif size == 3:
			plan = solve3(b)
		return [b, plan]
	# random walk of the gap from the solved board, never stepping straight back
	var rng := RandomNumberGenerator.new()
	rng.seed = int(p.get("seed", 1))
	var board := solved_board(size)
	var gap := board.size() - 1
	var prev := -1
	var walk: Array = []          # gap positions visited, in order
	for k in int(p.get("scramble", 30)):
		var options := neighbours(size, gap)
		options.erase(prev)
		var nxt: int = options[rng.randi_range(0, options.size() - 1)]
		board[gap] = board[nxt]
		board[nxt] = 0
		prev = gap
		walk.append(gap)
		gap = nxt
	var plan2: Array
	if size == 3:
		plan2 = solve3(board)
	else:
		# tapping the cell the gap came from, in reverse order, undoes the walk
		plan2 = walk.duplicate()
		plan2.reverse()
	return [board, plan2]


static func neighbours(size: int, cell: int) -> Array:
	var out: Array = []
	var x := cell % size
	var y := cell / size
	if y > 0:
		out.append(cell - size)
	if y < size - 1:
		out.append(cell + size)
	if x > 0:
		out.append(cell - 1)
	if x < size - 1:
		out.append(cell + 1)
	return out


## Fewest-move solution of a 3x3 board as the cells to tap (two-sided breadth-first
## search). Returns [] for an unsolvable board.
static func solve3(board: Array) -> Array:
	var goal := solved_board(3)
	var a := _key(board)
	var b := _key(goal)
	if a == b:
		return []
	if not solvable(board, 3):
		return []
	var parents_a := {a: -1}
	var parents_b := {b: -1}
	var dist_a := {a: 0}
	var dist_b := {b: 0}
	var front_a: Array = [a]
	var front_b: Array = [b]
	var meet := -1
	var best := 1 << 30
	while meet < 0 and not front_a.is_empty() and not front_b.is_empty():
		var grow_a := front_a.size() <= front_b.size()
		var front: Array = front_a if grow_a else front_b
		var mine: Dictionary = parents_a if grow_a else parents_b
		var mine_d: Dictionary = dist_a if grow_a else dist_b
		var other_d: Dictionary = dist_b if grow_a else dist_a
		var next: Array = []
		for s: int in front:
			for t: int in _next_keys(s):
				if mine.has(t):
					continue
				mine[t] = s
				mine_d[t] = int(mine_d[s]) + 1
				next.append(t)
				# finish the whole level, keeping the shortest meeting point
				if other_d.has(t) and int(mine_d[t]) + int(other_d[t]) < best:
					best = int(mine_d[t]) + int(other_d[t])
					meet = t
		if grow_a:
			front_a = next
		else:
			front_b = next
	if meet < 0:
		return []
	var path: Array = []
	var s2: int = meet
	while s2 != -1:
		path.push_front(s2)
		s2 = parents_a[s2]
	s2 = parents_b[meet]
	while s2 != -1:
		path.append(s2)
		s2 = parents_b[s2]
	# each step: the gap moves to where the tapped tile was
	var taps: Array = []
	for i in range(1, path.size()):
		taps.append(_gap_of(path[i]))
	return taps


## Board as an integer, nine base-9 digits (position 0 in the lowest digit).
static func _key(board: Array) -> int:
	var k := 0
	for i in range(board.size() - 1, -1, -1):
		k = k * 9 + int(board[i])
	return k


static func _gap_of(k: int) -> int:
	for i in 9:
		if k % 9 == 0:
			return i
		k /= 9
	return -1


const _POW9 := [1, 9, 81, 729, 6561, 59049, 531441, 4782969, 43046721]


static func _next_keys(k: int) -> Array:
	var gap := _gap_of(k)
	var out: Array = []
	for nb in neighbours(3, gap):
		var v: int = (k / int(_POW9[nb])) % 9
		out.append(k - v * int(_POW9[nb]) + v * int(_POW9[gap]))
	return out


## Standard parity test for sliding puzzles.
static func solvable(board: Array, size: int) -> bool:
	var inv := 0
	var flat: Array = board.filter(func(v: int) -> bool: return v != 0)
	for i in flat.size():
		for j in range(i + 1, flat.size()):
			if int(flat[i]) > int(flat[j]):
				inv += 1
	if size % 2 == 1:
		return inv % 2 == 0
	var gap_row_from_bottom := size - board.find(0) / size
	return (inv + gap_row_from_bottom) % 2 == 1


## Plays taps on a board; returns the board afterwards, or [] if a tap is illegal.
static func play(board: Array, size: int, taps: Array) -> Array:
	var b := board.duplicate()
	for c in taps:
		var gap := b.find(0)
		if not neighbours(size, gap).has(int(c)):
			return []
		b[gap] = b[int(c)]
		b[int(c)] = 0
	return b


# --------------------------------------------------------------------- picture

func _cut_picture() -> void:
	_pieces.clear()
	for tile in range(1, n * n):
		var home := tile - 1
		var src := Rect2(Vector2(home % n, home / n) / n, Vector2.ONE / n)
		var frame := PackedVector2Array([src.position, Vector2(src.end.x, src.position.y), src.end, Vector2(src.position.x, src.end.y)])
		var list: Array = []
		for part: Array in PIC:
			var pts := _shape(part)
			for clip in Geometry2D.intersect_polygons(pts, frame):
				if clip.size() >= 3:
					var local := PackedVector2Array()
					for q in clip:
						local.append((q - src.position) * n)
					list.append([part[0], local])
		_pieces[tile] = list


static func _shape(part: Array) -> PackedVector2Array:
	var d: Array = part[2]
	match str(part[1]):
		"rect":
			return PackedVector2Array([Vector2(d[0], d[1]), Vector2(d[0] + d[2], d[1]), Vector2(d[0] + d[2], d[1] + d[3]), Vector2(d[0], d[1] + d[3])])
		"oval":
			return Art.oval_pts(Vector2(d[0], d[1]), d[2], d[3], 28)
		_:
			var pts := PackedVector2Array()
			for i in range(0, d.size(), 2):
				pts.append(Vector2(d[i], d[i + 1]))
			return pts


func _draw_picture(ci: CanvasItem, r: Rect2) -> void:
	for part: Array in PIC:
		var pts := _shape(part)
		var out := PackedVector2Array()
		for q in pts:
			out.append(r.position + q * r.size)
		Art.clipped(ci, out, r, part[0])


# ----------------------------------------------------------------------- paint

func _cell() -> float:
	return 124.0 if n <= 3 else 98.0


func paint(ci: Control) -> void:
	var cell := _cell()
	var board_r := Rect2(70, 118 + (430 - cell * n) * 0.5, cell * n, cell * n)
	Art.box(ci, board_r.grow(14), Color("7a5a3a"), 20, Art.INK, 4)
	ci.draw_rect(board_r, Color("3a2a1e"))
	for i in n * n:
		var v := int(tiles[i])
		var r := Rect2(board_r.position + Vector2(i % n, i / n) * cell, Vector2(cell, cell)).grow(-3)
		zone(r.grow(3), ["tap", i])
		if v == 0:
			continue
		_draw_tile(ci, r, v, int(v) == i + 1)
	# target preview and the move count
	var side_x := board_r.end.x + 70
	var prev := Rect2(side_x, 156, 200, 200)
	Art.ctext(ci, Vector2(prev.get_center().x, 128), "目标", 24, Color("6b5f7a"))
	Art.box(ci, prev.grow(8), Color("7a5a3a"), 12, Art.INK, 3)
	var pc := prev.size.x / n
	if style == "picture":
		_draw_picture(ci, prev)
		for k in range(1, n):
			Art.line(ci, prev.position + Vector2(k * pc, 0), prev.position + Vector2(k * pc, prev.size.y), Color(1, 1, 1, 0.7), 2)
			Art.line(ci, prev.position + Vector2(0, k * pc), prev.position + Vector2(prev.size.x, k * pc), Color(1, 1, 1, 0.7), 2)
		ci.draw_rect(Rect2(prev.position + Vector2(n - 1, n - 1) * pc, Vector2(pc, pc)), Color("3a2a1e"))
	else:
		ci.draw_rect(prev, Color("3a2a1e"))
		for i in n * n - 1:
			_draw_tile(ci, Rect2(prev.position + Vector2(i % n, i / n) * pc, Vector2(pc, pc)).grow(-2), i + 1, false, 0.45)
	ci.draw_rect(prev, Art.INK, false, 2.0)
	Art.ctext(ci, Vector2(prev.get_center().x, prev.end.y + 50), "已经走了 %d 步" % moves, 28)
	var right := 0
	for i in n * n - 1:
		if int(tiles[i]) == i + 1:
			right += 1
	Art.ctext(ci, Vector2(prev.get_center().x, prev.end.y + 92), "放对了 %d / %d 块" % [right, n * n - 1], 24, Color("6b5f7a"))


func _draw_tile(ci: CanvasItem, r: Rect2, v: int, home: bool, k := 1.0) -> void:
	if style == "picture":
		ci.draw_rect(r, Color("8fd3ff"))
		for piece: Array in _pieces.get(v, []):
			var out := PackedVector2Array()
			for q: Vector2 in piece[1]:
				out.append(r.position + q * r.size)
			ci.draw_colored_polygon(out, piece[0])
		ci.draw_rect(r, Art.INK, false, 2.5 * k)
		if k >= 1.0:
			var tag := r.position + Vector2(16, 16)
			Art.disc(ci, tag, 13, Art.WHITE if not home else Color("c8f0c0"), Art.INK, 2)
			Art.ctext(ci, tag, str(v), 18)
		return
	var col: Color = TILE_COLORS[(v - 1) / n % TILE_COLORS.size()]
	Art.box(ci, r, col, 12 * k, Art.INK, maxf(1.5, 3.0 * k))
	Art.box(ci, Rect2(r.position + Vector2(5, 5) * k, Vector2(r.size.x - 10 * k, r.size.y * 0.35)), col.lightened(0.25), 8 * k)
	Art.ctext(ci, r.get_center(), str(v), int((54 if n <= 3 else 44) * k), Art.INK)
	if home and k >= 1.0:
		Art.disc(ci, r.position + Vector2(r.size.x - 14, 14), 6, Art.GREEN, Art.INK, 1.5)


static func check_params(p: Dictionary) -> Array:
	var errors: Array = []
	var size := int(p.get("n", 3))
	if size != 3 and size != 4:
		errors.append("slide: n must be 3 or 4")
		return errors
	if p.has("start"):
		var b: Array = p.start
		if b.size() != size * size:
			errors.append("slide: start needs %d numbers" % (size * size))
			return errors
		var sorted := b.duplicate()
		sorted.sort()
		for i in sorted.size():
			if int(sorted[i]) != i:
				errors.append("slide: start must hold 0..%d once each" % (size * size - 1))
				return errors
		if size == 4 and not p.has("solution"):
			errors.append("slide: a 4x4 start needs a solution (cells to tap)")
	elif not p.has("scramble"):
		errors.append("slide: give either start or scramble")
		return errors
	var made := make_start(p)
	var board: Array = made[0]
	if not solvable(board, size):
		errors.append("slide: the start position cannot be solved")
	if board == solved_board(size):
		errors.append("slide: the start position is already solved")
	var after := play(board, size, made[1])
	if after != solved_board(size):
		errors.append("slide: the demonstration does not solve the board")
	return errors


static func samples() -> Array:
	return [
		# 10+: 3x3 numbers, 20 moves at best
		{"n": 3, "start": [7, 5, 0, 2, 1, 6, 4, 3, 8], "title": "滑块拼图"},
		# 12+: 3x3 picture, 26 moves at best
		{"n": 3, "start": [8, 3, 0, 6, 5, 4, 1, 2, 7], "style": "picture", "title": "拼回城堡的画"},
		# adults: 4x4 numbers, 60 random moves
		{"n": 4, "scramble": 60, "seed": 7, "title": "十五格滑块"},
	]
