extends "res://scripts/puzzle_base.gd"
## Picture logic grid (数织 / nonogram). The numbers beside each row and above each
## column are the lengths of the runs of filled squares in that line, in order, with at
## least one empty square between runs. Fill the right squares and a picture appears.
## params:
##   rows     Array of strings, "#" filled and "." empty, 5x5 up to 10x10 (any rectangle);
##            the clues are computed from it, and check_params makes sure the clues allow
##            exactly one picture
##   title, help, color (fill colour)
##   reveal   optional text the owl says once the picture is finished ("图案是数字 4")
## Two pens on the right: "涂黑" (a tap fills / empties a square) and "打叉" (a tap marks
## a square as surely empty, just a note for the player). A line whose clue is satisfied
## turns its numbers grey. Solved when every row and column matches its clue.
## actions: ["cell", index] (index = row * columns + column), ["pen", "fill" | "cross"]

const EMPTY := 0
const FILLED := 1
const CROSSED := 2
const NUM := 20                     # clue font size
const NUM_STEP := 22.0              # spacing between clue numbers

var rows: Array = []
var w := 5
var h := 5
var row_clues: Array = []
var col_clues: Array = []
var cells: Array = []
var pen := "fill"
var fill_col := Color("3a3350")
var reveal := ""


func setup() -> void:
	rows = params.get("rows", ["#####", "#...#", "#...#", "#...#", "#####"])
	h = rows.size()
	w = str(rows[0]).length()
	row_clues = []
	for r in rows:
		row_clues.append(line_clue(str(r)))
	col_clues = []
	for c in w:
		col_clues.append(line_clue(column(rows, c)))
	fill_col = params.get("color", Color("3a3350"))
	reveal = str(params.get("reveal", ""))
	title = params.get("title", "数织")
	help = params.get("help", "数字是每一行、每一列里连续涂黑的格子有几个，按顺序排")
	size_px = Vector2(1040, 570)
	can_reset = true
	reset()


func reset() -> void:
	cells = []
	cells.resize(w * h)
	cells.fill(EMPTY)
	pen = "fill"


func auto_steps() -> Array:
	var steps: Array = []
	for y in h:
		for x in w:
			if str(rows[y])[x] == "#":
				steps.append(["cell", y * w + x])
	return steps


func act(action: Variant) -> void:
	if not (action is Array):
		return
	if action[0] == "pen":
		pen = str(action[1])
		Audio.sfx("tap", 1.2)
		return
	if action[0] != "cell":
		return
	var i := int(action[1])
	if pen == "fill":
		cells[i] = EMPTY if cells[i] == FILLED else FILLED
		Audio.sfx("pop" if cells[i] == FILLED else "tap", 1.0 + 0.1 * (i % 3))
	else:
		cells[i] = EMPTY if cells[i] == CROSSED else CROSSED
		Audio.sfx("tap", 0.8)
	if _all_done():
		if reveal != "":
			say(reveal, "wow")
		finish()


func _all_done() -> bool:
	for y in h:
		if not _row_ok(y):
			return false
	for x in w:
		if not _col_ok(x):
			return false
	return true


func _row_line(y: int) -> String:
	var s := ""
	for x in w:
		s += "#" if cells[y * w + x] == FILLED else "."
	return s


func _col_line(x: int) -> String:
	var s := ""
	for y in h:
		s += "#" if cells[y * w + x] == FILLED else "."
	return s


func _row_ok(y: int) -> bool:
	return line_clue(_row_line(y)) == row_clues[y]


func _col_ok(x: int) -> bool:
	return line_clue(_col_line(x)) == col_clues[x]


## Run lengths of "#" in a line, e.g. "##.#.." -> [2, 1]; an empty line gives [].
static func line_clue(line: String) -> Array:
	var out: Array = []
	var run := 0
	for ch in line:
		if ch == "#":
			run += 1
		elif run > 0:
			out.append(run)
			run = 0
	if run > 0:
		out.append(run)
	return out


static func column(pic: Array, c: int) -> String:
	var s := ""
	for r in pic:
		s += str(r)[c]
	return s


# ---------------------------------------------------------------------- layout

func _max_len(clues: Array) -> int:
	var m := 1
	for c: Array in clues:
		m = maxi(m, c.size())
	return m


## [grid rect, cell size, row-clue width, column-clue height]
func _geom() -> Array:
	var clue_w := _max_len(row_clues) * NUM_STEP + 14.0
	var clue_h := _max_len(col_clues) * NUM_STEP + 8.0
	var side := 200.0
	var avail_w := size_px.x - 60.0 - side - clue_w
	var avail_h := size_px.y - 100.0 - clue_h - 18.0
	var cell := floorf(minf(72.0, minf(avail_w / w, avail_h / h)))
	var block := Vector2(clue_w + cell * w, clue_h + cell * h)
	var origin := Vector2(30.0 + (size_px.x - 60.0 - side - block.x) * 0.5, 100.0 + (avail_h - cell * h) * 0.5)
	var grid := Rect2(origin + Vector2(clue_w, clue_h), Vector2(cell * w, cell * h))
	return [grid, cell, clue_w, clue_h]


func paint(ci: Control) -> void:
	var lay := _geom()
	var grid: Rect2 = lay[0]
	var cell: float = lay[1]
	var clue_w: float = lay[2]
	var clue_h: float = lay[3]
	# clue strips
	Art.box(ci, Rect2(grid.position.x - clue_w, grid.position.y, clue_w - 4, grid.size.y), Color("f1e6cc"), 8)
	Art.box(ci, Rect2(grid.position.x, grid.position.y - clue_h, grid.size.x, clue_h - 4), Color("f1e6cc"), 8)
	for y in h:
		var cl: Array = row_clues[y]
		var ok := _row_ok(y)
		var col := Color("b9b0c4") if ok else Art.INK
		var nums: Array = cl if not cl.is_empty() else [0]
		for k in nums.size():
			var cx := grid.position.x - 12.0 - (nums.size() - 1 - k) * NUM_STEP - NUM_STEP * 0.5 + 6
			Art.ctext(ci, Vector2(cx, grid.position.y + (y + 0.5) * cell), str(nums[k]), NUM, col)
	for x in w:
		var cl2: Array = col_clues[x]
		var ok2 := _col_ok(x)
		var col2 := Color("b9b0c4") if ok2 else Art.INK
		var nums2: Array = cl2 if not cl2.is_empty() else [0]
		for k in nums2.size():
			var cy := grid.position.y - 10.0 - (nums2.size() - 1 - k) * NUM_STEP - NUM_STEP * 0.5 + 4
			Art.ctext(ci, Vector2(grid.position.x + (x + 0.5) * cell, cy), str(nums2[k]), NUM, col2)
	# the grid
	Art.box(ci, grid.grow(4), Art.WHITE, 6, Art.INK, 3)
	for y in h:
		for x in w:
			var i := y * w + x
			var r := Rect2(grid.position + Vector2(x, y) * cell, Vector2(cell, cell))
			match int(cells[i]):
				FILLED:
					ci.draw_rect(r.grow(-1.5), fill_col)
				CROSSED:
					var d := cell * 0.24
					Art.line(ci, r.get_center() + Vector2(-d, -d), r.get_center() + Vector2(d, d), Color("c0392b"), 2.5)
					Art.line(ci, r.get_center() + Vector2(d, -d), r.get_center() + Vector2(-d, d), Color("c0392b"), 2.5)
			zone(r, ["cell", i])
	for x in range(1, w):
		var thick := x % 5 == 0
		Art.line(ci, Vector2(grid.position.x + x * cell, grid.position.y), Vector2(grid.position.x + x * cell, grid.end.y), Art.INK if thick else Color("c9c1b4"), 2.5 if thick else 1.5)
	for y in range(1, h):
		var thick2 := y % 5 == 0
		Art.line(ci, Vector2(grid.position.x, grid.position.y + y * cell), Vector2(grid.end.x, grid.position.y + y * cell), Art.INK if thick2 else Color("c9c1b4"), 2.5 if thick2 else 1.5)
	ci.draw_rect(grid, Art.INK, false, 3.0)
	# pens
	var px := size_px.x - 210.0
	Art.text(ci, Vector2(px + 10, 150), "笔：", 24, Color("6b5f7a"))
	_pen_button(ci, Rect2(px, 172, 180, 70), "fill", "涂黑")
	_pen_button(ci, Rect2(px, 256, 180, 70), "cross", "打叉")
	Art.para(ci, Rect2(px, 344, 180, 120), "打叉只是给自己做记号：这一格肯定不涂。", 20, Color("8a7a9c"))
	var left := 0
	for y in h:
		if _row_ok(y):
			left += 1
	Art.text(ci, Vector2(px + 4, 486), "对了 %d / %d 行" % [left, h], 22, Art.INK)


func _pen_button(ci: Control, r: Rect2, which: String, label: String) -> void:
	var chosen := pen == which
	if chosen:
		Art.box(ci, r.grow(5), Color(0, 0, 0, 0), 22, Art.GOLD, 5)
	Art.slab(ci, r, Art.CREAM if not chosen else Color("ffe9a8"), 18)
	var icon := Rect2(r.position + Vector2(18, 17), Vector2(36, 36))
	if which == "fill":
		ci.draw_rect(icon, fill_col)
		ci.draw_rect(icon, Art.INK, false, 2.0)
	else:
		ci.draw_rect(icon, Art.WHITE)
		ci.draw_rect(icon, Art.INK, false, 2.0)
		Art.line(ci, icon.position + Vector2(8, 8), icon.end - Vector2(8, 8), Color("c0392b"), 3)
		Art.line(ci, Vector2(icon.end.x - 8, icon.position.y + 8), Vector2(icon.position.x + 8, icon.end.y - 8), Color("c0392b"), 3)
	Art.ctext(ci, Vector2(r.position.x + 116, r.get_center().y), label, 28)
	zone(r.grow(4), ["pen", which])


# ----------------------------------------------------------------- the solver

## Every placement of a clue's runs in a line, consistent with known cells
## (-1 unknown, 0 empty, 1 filled). Returns [can_fill, can_empty] arrays, or [] if none.
static func _line_options(clue: Array, known: Array) -> Array:
	var n := known.size()
	var can_fill: Array = []
	var can_empty: Array = []
	can_fill.resize(n)
	can_fill.fill(false)
	can_empty.resize(n)
	can_empty.fill(false)
	var found := [false]
	var cur: Array = []
	cur.resize(n)
	cur.fill(0)
	_place(clue, 0, 0, known, cur, can_fill, can_empty, found)
	if not found[0]:
		return []
	return [can_fill, can_empty]


static func _place(clue: Array, bi: int, pos: int, known: Array, cur: Array, can_fill: Array, can_empty: Array, found: Array) -> void:
	var n := known.size()
	if bi == clue.size():
		for i in range(pos, n):
			if known[i] == 1:
				return
		found[0] = true
		for i in n:
			if i < pos:
				if cur[i] == 1:
					can_fill[i] = true
				else:
					can_empty[i] = true
			else:
				can_empty[i] = true
		return
	var b: int = clue[bi]
	var rest := 0
	for k in range(bi + 1, clue.size()):
		rest += int(clue[k]) + 1
	for s in range(pos, n - rest - b + 1):
		# cells pos..s-1 empty, s..s+b-1 filled, s+b empty (if not the end)
		var ok := true
		for i in range(pos, s):
			if known[i] == 1:
				ok = false
				break
		if not ok:
			break     # a filled cell was skipped: later starts skip it too
		for i in range(s, s + b):
			if known[i] == 0:
				ok = false
				break
		if ok and s + b < n and known[s + b] == 1:
			ok = false
		if not ok:
			continue
		for i in range(pos, s):
			cur[i] = 0
		for i in range(s, s + b):
			cur[i] = 1
		var next := s + b
		if s + b < n:
			cur[s + b] = 0
			next += 1
		_place(clue, bi + 1, next, known, cur, can_fill, can_empty, found)


## Fills in every cell the line logic forces. Returns false on a contradiction.
static func _propagate(g: Array, w: int, h: int, rc: Array, cc: Array) -> bool:
	var changed := true
	while changed:
		changed = false
		for y in h:
			var known: Array = g.slice(y * w, y * w + w)
			var opt := _line_options(rc[y], known)
			if opt.is_empty():
				return false
			for x in w:
				if known[x] < 0:
					if opt[0][x] and not opt[1][x]:
						g[y * w + x] = 1
						changed = true
					elif opt[1][x] and not opt[0][x]:
						g[y * w + x] = 0
						changed = true
		for x in w:
			var known2: Array = []
			for y in h:
				known2.append(g[y * w + x])
			var opt2 := _line_options(cc[x], known2)
			if opt2.is_empty():
				return false
			for y in h:
				if known2[y] < 0:
					if opt2[0][y] and not opt2[1][y]:
						g[y * w + x] = 1
						changed = true
					elif opt2[1][y] and not opt2[0][y]:
						g[y * w + x] = 0
						changed = true
	return true


## How many pictures fit the clues of pic (stops counting at limit).
static func count_solutions(pic: Array, limit := 2) -> int:
	var hh := pic.size()
	var ww := str(pic[0]).length()
	var rc: Array = []
	for r in pic:
		rc.append(line_clue(str(r)))
	var cc: Array = []
	for c in ww:
		cc.append(line_clue(column(pic, c)))
	var g: Array = []
	g.resize(ww * hh)
	g.fill(-1)
	var count := [0]
	_search(g, ww, hh, rc, cc, count, limit)
	return count[0]


static func _search(g: Array, w: int, h: int, rc: Array, cc: Array, count: Array, limit: int) -> void:
	if count[0] >= limit:
		return
	var work := g.duplicate()
	if not _propagate(work, w, h, rc, cc):
		return
	var at := work.find(-1)
	if at < 0:
		count[0] += 1
		return
	for v in [1, 0]:
		var next := work.duplicate()
		next[at] = v
		_search(next, w, h, rc, cc, count, limit)


static func check_params(p: Dictionary) -> Array:
	var errors: Array = []
	var pic: Array = p.get("rows", [])
	if pic.size() < 2 or pic.size() > 10:
		errors.append("nonogram: 2-10 rows please")
		return errors
	var ww := str(pic[0]).length()
	if ww < 2 or ww > 10:
		errors.append("nonogram: 2-10 columns please")
	for r in pic:
		if str(r).length() != ww:
			errors.append("nonogram: row '%s' has a different length" % str(r))
		for ch in str(r):
			if ch != "#" and ch != ".":
				errors.append("nonogram: only '#' and '.' allowed, found '%s'" % ch)
				return errors
	if not errors.is_empty():
		return errors
	if not str(pic).contains("#"):
		errors.append("nonogram: the picture is empty")
		return errors
	var n := count_solutions(pic, 2)
	if n != 1:
		errors.append("nonogram: the clues allow %s pictures, not exactly one" % ("several" if n > 1 else "no"))
	return errors


static func samples() -> Array:
	return [
		# 10+: a 5x5 digit
		{"rows": ["#..#.", "#..#.", "#####", "...#.", "...#."], "title": "数织：藏起来的数字",
			"reveal": "图案是数字 4！"},
		# 12+: an 8x8 digit
		{"rows": [".######.", "##....##", "......##", "...####.", "......##", "......##", "##....##", ".######."],
			"title": "数织：石板上的格子", "color": Color("2f6f8f"), "reveal": "图案是数字 3！"},
		# 15+ / adults: 10x10, row clues up to 5 numbers
		{"rows": [".#......#.", ".##....##.", ".########.", "##..##..##", "#.#.##.#.#", "##..##..##",
			".###..###.", ".#.####.#.", ".##.##.##.", "..##..##.."],
			"title": "数织：神秘的画像", "color": Color("4a3a6a"), "reveal": "是一只猫头鹰——跟咕咕长得一模一样！"},
	]
