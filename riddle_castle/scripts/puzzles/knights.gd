extends "res://scripts/puzzle_base.gd"
## Swap the knights: the cream and the dark knights must change places. A knight moves
## like a chess knight - two squares straight, then one to the side - and only onto an
## empty square; any knight may move at any time.
## params:
##   board      Array of strings: "." a square, "#" no square
##   start      same shape: "W" cream knight, "B" dark knight, "." empty ("#" where no square)
##   goal       same shape, the position to reach
##   solution   optional [[from_col, from_row, to_col, to_row], ...] (BFS finds one if missing)
##   min_moves  optional: check_params confirms by search that this is the fewest moves
##   title, help
## actions: ["sq", col, row] - tap a knight to pick it, then tap the square it jumps to

const JUMPS := [Vector2i(1, 2), Vector2i(2, 1), Vector2i(-1, 2), Vector2i(-2, 1),
	Vector2i(1, -2), Vector2i(2, -1), Vector2i(-1, -2), Vector2i(-2, -1)]
const AREA := Rect2(40, 114, 560, 440)
const CREAM := Color("f6eedc")
const DARK := Color("3d3656")

var layout: Array = []
var pieces := {}                     # Vector2i -> "W" / "B"
var goal := {}
var sel := Vector2i(-1, -1)
var moves := 0


func setup() -> void:
	layout = params.get("board", ["...", "...", "..."])
	goal = read_pieces(params.get("goal", layout))
	title = params.get("title", "骑士换位")
	help = params.get("help", "马走“日”字：直走两格再拐一格，只能跳到空格上。让两种颜色的马交换位置！")
	size_px = Vector2(1040, 570)
	can_reset = true
	reset()


func reset() -> void:
	pieces = read_pieces(params.get("start", layout))
	sel = Vector2i(-1, -1)
	moves = 0


func auto_steps() -> Array:
	var sol: Array = params.get("solution", [])
	if sol.is_empty():
		sol = solve(layout, params.get("start", layout), params.get("goal", layout))
	var out: Array = []
	for mv: Array in sol:
		out.append(["sq", int(mv[0]), int(mv[1])])
		out.append(["sq", int(mv[2]), int(mv[3])])
	return out


func act(action: Variant) -> void:
	if not (action is Array) or action[0] != "sq":
		return
	var c := Vector2i(int(action[1]), int(action[2]))
	if not is_square(layout, c):
		return
	if pieces.has(c):
		sel = c
		Audio.sfx("tap", 1.2)
		return
	if sel.x < 0:
		say("先点一匹马，再点它要跳去的空格。")
		return
	if not JUMPS.has(c - sel):
		wrong("马要走“日”字：先直走两格，再往旁边拐一格。")
		return
	pieces[c] = pieces[sel]
	pieces.erase(sel)
	sel = c
	moves += 1
	Audio.sfx("move")
	if pieces == goal:
		sel = Vector2i(-1, -1)
		finish()


# ------------------------------------------------------------------ rules (static)

static func is_square(b: Array, c: Vector2i) -> bool:
	return c.y >= 0 and c.y < b.size() and c.x >= 0 and c.x < str(b[c.y]).length() and str(b[c.y])[c.x] != "#"


static func read_pieces(rows: Array) -> Dictionary:
	var out := {}
	for y in rows.size():
		var row := str(rows[y])
		for x in row.length():
			if row[x] == "W" or row[x] == "B":
				out[Vector2i(x, y)] = row[x]
	return out


## Shortest solution as [[from_col, from_row, to_col, to_row], ...]; [] if impossible.
static func solve(b: Array, start_rows: Array, goal_rows: Array, max_states := 100000) -> Array:
	var squares: Array = []
	for y in b.size():
		for x in str(b[y]).length():
			if str(b[y])[x] != "#":
				squares.append(Vector2i(x, y))
	var index := {}
	for i in squares.size():
		index[squares[i]] = i
	var links: Array = []
	for sq: Vector2i in squares:
		var to: Array = []
		for j: Vector2i in JUMPS:
			if index.has(sq + j):
				to.append(index[sq + j])
		links.append(to)
	var s0 := _code(squares, read_pieces(start_rows))
	var g := _code(squares, read_pieces(goal_rows))
	var prev := {s0: null}
	var queue: Array = [s0]
	var head := 0
	while head < queue.size():
		var s: String = queue[head]
		head += 1
		if s == g:
			var path: Array = []
			while prev[s] != null:
				var step: Array = prev[s]
				var a: Vector2i = squares[step[1]]
				var c: Vector2i = squares[step[2]]
				path.push_front([a.x, a.y, c.x, c.y])
				s = step[0]
			return path
		for i in squares.size():
			if s[i] == ".":
				continue
			for j: int in links[i]:
				if s[j] != ".":
					continue
				var bytes := s.to_ascii_buffer()
				bytes[j] = bytes[i]
				bytes[i] = 46
				var n := bytes.get_string_from_ascii()
				if not prev.has(n):
					prev[n] = [s, i, j]
					queue.append(n)
		if prev.size() > max_states:
			return []
	return []


static func _code(squares: Array, ps: Dictionary) -> String:
	var s := ""
	for sq in squares:
		s += str(ps.get(sq, "."))
	return s


static func check_params(p: Dictionary) -> Array:
	var errors: Array = []
	var b: Array = p.get("board", [])
	var st: Array = p.get("start", [])
	var gl: Array = p.get("goal", [])
	if b.is_empty() or st.size() != b.size() or gl.size() != b.size():
		return ["board, start and goal need the same number of rows"]
	if b.size() > 5 or str(b[0]).length() > 6:
		errors.append("at most 6 x 5 squares fit the panel")
	for rows: Array in [st, gl]:
		for y in b.size():
			if str(rows[y]).length() != str(b[y]).length():
				errors.append("row %d has the wrong length" % y)
				continue
			for x in str(b[y]).length():
				var ch := str(rows[y])[x]
				if (str(b[y])[x] == "#") != (ch == "#"):
					errors.append("square (%d, %d) does not match the board" % [x, y])
				if not ch in [".", "#", "W", "B"]:
					errors.append("unknown piece '%s'" % ch)
	if not errors.is_empty():
		return errors
	var ps := read_pieces(st)
	var gs := read_pieces(gl)
	if ps.values().count("W") != gs.values().count("W") or ps.values().count("B") != gs.values().count("B"):
		return ["start and goal have different knights"]
	if ps == gs:
		return ["the start is already the goal"]
	var best := solve(b, st, gl)
	if best.is_empty():
		return ["the goal cannot be reached (or the search is too big)"]
	if p.has("min_moves") and best.size() != int(p.min_moves):
		errors.append("fewest moves is %d, not %d" % [best.size(), int(p.min_moves)])
	var sol: Array = p.get("solution", [])
	if not sol.is_empty():
		var cur := ps.duplicate()
		for k in sol.size():
			var a := Vector2i(int(sol[k][0]), int(sol[k][1]))
			var c := Vector2i(int(sol[k][2]), int(sol[k][3]))
			if not cur.has(a) or cur.has(c) or not JUMPS.has(c - a) or not is_square(b, c):
				return ["solution move %d is not a legal knight move" % (k + 1)]
			cur[c] = cur[a]
			cur.erase(a)
		if cur != gs:
			errors.append("the solution does not reach the goal")
	return errors


# --------------------------------------------------------------------- drawing

func _dims() -> Vector2i:
	var w := 0
	for row in layout:
		w = maxi(w, str(row).length())
	return Vector2i(w, layout.size())


func _cell() -> float:
	var d := _dims()
	return floorf(minf(108.0, minf(AREA.size.x / d.x, AREA.size.y / d.y)))


func _rect(c: Vector2i) -> Rect2:
	var cs := _cell()
	var d := _dims()
	var o := AREA.position + (AREA.size - Vector2(d) * cs) * 0.5
	return Rect2(o + Vector2(c) * cs, Vector2(cs, cs))


func paint(ci: Control) -> void:
	var cs := _cell()
	var d := _dims()
	var whole := Rect2(_rect(Vector2i.ZERO).position, Vector2(d) * cs)
	Art.box(ci, whole.grow(14), Color("8a5529"), 14, Art.INK, 4)
	var targets: Array = []
	if sel.x >= 0:
		for j: Vector2i in JUMPS:
			if is_square(layout, sel + j) and not pieces.has(sel + j):
				targets.append(sel + j)
	for y in d.y:
		for x in d.x:
			var c := Vector2i(x, y)
			if not is_square(layout, c):
				ci.draw_rect(_rect(c), Color("8a5529"))
				continue
			var r := _rect(c)
			ci.draw_rect(r, Color("f0d9a8") if (x + y) % 2 == 0 else Color("b98a57"))
			if goal.has(c):
				Art.ring(ci, r.get_center(), cs * 0.4, Color(CREAM if goal[c] == "W" else DARK, 0.55), 4)
			if targets.has(c):
				Art.disc(ci, r.get_center(), cs * 0.16, Color(Art.GOLD, 0.9), Art.INK, 2)
			zone(r, ["sq", x, y])
	ci.draw_rect(whole, Art.INK, false, 3.0)
	for c2: Vector2i in pieces:
		var r2 := _rect(c2)
		if c2 == sel:
			Art.glow(ci, r2.get_center(), cs * 0.75, Color(1, 0.9, 0.4, 0.7))
		draw_knight(ci, r2.get_center() + Vector2(0, cs * 0.04), cs / 110.0, pieces[c2] == "W", c2 == sel)
	# the goal, small, and the move counter
	var side := Rect2(668, 120, 330, 330)
	Art.box(ci, side, Art.WHITE, 18, Art.INK, 3)
	Art.ctext(ci, Vector2(side.get_center().x, side.position.y + 30), "要变成这样：", 24, Color("6b5f7a"))
	var mc := floorf(minf(46.0, minf(250.0 / d.x, 200.0 / d.y)))
	var mo := Vector2(side.get_center().x - d.x * mc * 0.5, side.position.y + 58)
	for y2 in d.y:
		for x2 in d.x:
			var c3 := Vector2i(x2, y2)
			if not is_square(layout, c3):
				continue
			var mr := Rect2(mo + Vector2(x2, y2) * mc, Vector2(mc, mc))
			ci.draw_rect(mr, Color("f0d9a8") if (x2 + y2) % 2 == 0 else Color("b98a57"))
			if goal.has(c3):
				draw_knight(ci, mr.get_center() + Vector2(0, mc * 0.04), mc / 110.0, goal[c3] == "W", false)
	Art.ctext(ci, Vector2(side.get_center().x, side.end.y - 34), "已经走了 %d 步" % moves, 28)
	if params.has("min_moves"):
		Art.ctext(ci, Vector2(side.get_center().x, side.end.y + 30), "最少要走 %d 步" % int(params.min_moves), 22, Color("8a7a9c"))


## A knight: a horse head on a round base, facing left. s = 1 is about 90 px tall.
static func draw_knight(ci: CanvasItem, c: Vector2, s: float, light: bool, picked := false) -> void:
	var body := CREAM if light else DARK
	var line_col := Art.INK if light else Color("15111f")
	var detail := Color("c9b89a") if light else Color("6a6288")
	var w := maxf(1.5, 3.0 * s)
	Art.oval(ci, c + Vector2(0, 34) * s, 30 * s, 9 * s, body.darkened(0.15), line_col, w)
	var head := PackedVector2Array()
	for p in [Vector2(-16, 30), Vector2(-8, 8), Vector2(-24, 8), Vector2(-33, 0), Vector2(-30, -10), Vector2(-14, -24),
			Vector2(0, -32), Vector2(6, -44), Vector2(12, -31), Vector2(21, -18), Vector2(25, 4), Vector2(20, 30)]:
		head.append(c + p * s)
	Art.poly(ci, head, body, Art.GOLD if picked else line_col, w * (1.6 if picked else 1.0))
	# mane
	for k in 5:
		var a := c + Vector2(11 + k * 2.4, -26 + k * 11) * s
		Art.line(ci, a, a + Vector2(6, 3) * s, detail, maxf(1.2, 2.5 * s))
	# eye and nostril
	Art.disc(ci, c + Vector2(-9, -14) * s, 3.5 * s, line_col if light else Color("f6eedc"), Art.CLEAR, 0)
	Art.disc(ci, c + Vector2(-27, -2) * s, 2.2 * s, detail, Art.CLEAR, 0)


static func samples() -> Array:
	return [
		# 12+: four knights on a cross-shaped board, 8 moves at least
		{"title": "骑士换位", "min_moves": 8,
			"board": ["#..#", "....", "....", "#..#"],
			"start": ["#WW#", "....", "....", "#BB#"],
			"goal": ["#BB#", "....", "....", "#WW#"]},
		# 15+: the four corners of a 3 x 3 board, 16 moves at least
		{"title": "四角骑士", "min_moves": 16,
			"board": ["...", "...", "..."],
			"start": ["W.W", "...", "B.B"],
			"goal": ["B.B", "...", "W.W"]},
		# adult: a 3 x 4 board, 20 moves at least
		{"title": "骑士大挪移", "min_moves": 20,
			"board": ["....", "....", "...."],
			"start": ["W..B", ".BW.", "...."],
			"goal": ["B..W", ".WB.", "...."]},
	]
