extends "res://scripts/puzzle_base.gd"
## The Latin-square family in one engine: every row and every column holds 1..n once, plus
## any mix of extra rules - sudoku boxes, KenKen cages, killer-sudoku sum cages, futoshiki
## "smaller than" signs and skyscraper clues around the edge.
## params:
##   n          grid size 4-9
##   givens     string of n*n characters, row by row: "." = empty, "1".."9" = given
##   solution   string of n*n digits (the only solution: check_params proves it)
##   variant    optional label: "sudoku" | "kenken" | "killer" | "futoshiki" | "skyscraper"
##              (only picks the default title and help; guessed from the rules if missing)
##   box        [bw, bh]: sudoku boxes bw wide and bh tall, e.g. [3, 2] for 6 x 6, [3, 3] for 9 x 9
##   cages      [{"cells": [indices], "op": "+" | "-" | "×" | "÷" | "=", "target": int}]
##              KenKen: the cage's numbers combine with op to give target ("-" and "÷" take two
##              cells; "=" or a single cell is a fixed number). Numbers may repeat inside a cage
##              when the cells share no row or column.
##   killer     true: cages are killer-sudoku cages - their numbers add up to target and are
##              all different (op is ignored)
##   ineq       [[a, b], ...]: the number in cell a is smaller than the one in cell b
##              (a and b side by side or one above the other)
##   sky        {"top": [...], "bottom": [...], "left": [...], "right": [...]}: n clues per side,
##              0 = no clue. A clue says how many "buildings" (the numbers are heights) are
##              seen from that side: a taller one hides every lower one behind it.
##   title, help   texts
## actions: ["cell", index] chooses a cell, ["num", digit] writes it, "erase" clears it

const PAD_W := 84.0
const PAD_H := 68.0

var n := 4
var givens: Array = []
var solution: Array = []
var box: Array = []
var cages: Array = []
var killer := false
var ineq: Array = []
var sky := {}
var cells: Array = []
var sel := -1
var cell_px := 80.0
var grid := Rect2()
var _cage_of: Array = []
var _misses := 0


func setup() -> void:
	n = clampi(int(params.get("n", 4)), 3, 9)
	givens = digits_of(str(params.get("givens", "")), n)
	solution = digits_of(str(params.get("solution", "")), n)
	box = params.get("box", [])
	cages = params.get("cages", [])
	killer = bool(params.get("killer", false))
	ineq = params.get("ineq", [])
	sky = params.get("sky", {})
	_cage_of = []
	_cage_of.resize(n * n)
	_cage_of.fill(-1)
	for ci in cages.size():
		for c in cages[ci].cells:
			_cage_of[int(c)] = ci
	var variant := str(params.get("variant", _guess_variant()))
	var titles := {"sudoku": "数独", "kenken": "算式方阵", "killer": "杀手数独", "futoshiki": "不等号方阵", "skyscraper": "摩天楼"}
	var helps := {
		"sudoku": "每一行、每一列、每个粗框里，1 到 %d 都只出现一次" % n,
		"kenken": "每行每列 1 到 %d 各一次；粗框里的数按角上的符号算，结果等于角上的数" % n,
		"killer": "行、列、粗框里 1 到 %d 各一次；虚线框里的数不重复，加起来等于角上的数" % n,
		"futoshiki": "每行每列 1 到 %d 各一次；两格之间的尖角指向小的那个数" % n,
		"skyscraper": "每行每列 1 到 %d 各一次；数是楼的高度，边上的数是从那边能看到几栋楼" % n,
	}
	title = params.get("title", titles.get(variant, "数字方阵"))
	help = params.get("help", helps.get(variant, "每一行、每一列，1 到 %d 都只出现一次" % n))
	var margin := 42.0 if not sky.is_empty() else 0.0
	cell_px = floorf(minf(92.0, (440.0 - margin * 2.0) / n))
	var side := cell_px * n
	grid = Rect2(Vector2(44 + margin, 116 + margin + (440.0 - margin * 2.0 - side) * 0.5), Vector2(side, side))
	var pad_cols := 3 if n > 4 else 2
	size_px = Vector2(maxf(900.0, grid.end.x + margin + 60 + pad_cols * (PAD_W + 10) + 40), 566)
	can_reset = true
	reset()


func _guess_variant() -> String:
	if killer:
		return "killer"
	if not cages.is_empty():
		return "kenken"
	if not ineq.is_empty():
		return "futoshiki"
	if not sky.is_empty():
		return "skyscraper"
	return "sudoku" if not box.is_empty() else "latin"


func reset() -> void:
	cells = givens.duplicate()
	sel = -1


func auto_steps() -> Array:
	var steps: Array = []
	for i in n * n:
		if int(givens[i]) == 0:
			steps.append(["cell", i])
			steps.append(["num", int(solution[i])])
	return steps


func act(action: Variant) -> void:
	if action is Array and action[0] == "cell":
		var i := int(action[1])
		if int(givens[i]) != 0:
			say("这个数是题目给的，不能改哦。")
			return
		sel = i
		Audio.sfx("tap", 1.2)
	elif action is Array and action[0] == "num":
		if sel < 0:
			say("先点一个空格子，再点下面的数字。", "think")
			return
		cells[sel] = int(action[1])
		Audio.sfx("dial", 1.0 + 0.04 * int(action[1]))
		_check_full()
	elif action == "erase":
		if sel >= 0:
			cells[sel] = 0
			Audio.sfx("tap")


func _check_full() -> void:
	if cells.has(0):
		return
	if cells == solution:
		finish()
		return
	_misses += 1
	if not conflicts(cells).is_empty():
		wrong("格子填满啦，可是有红色的数字重复了。改一改再试试。")
	else:
		wrong(["格子都填满了，不过还有规则没满足。再检查一遍吧！", "差一点点！一条一条地对照规则，看看哪里不对。"][_misses % 2])


## Cells whose number appears twice in a row, column or box (only filled cells count).
func conflicts(g: Array) -> Dictionary:
	var bad := {}
	for unit: Array in units(n, box):
		var seen := {}
		for i: int in unit:
			var v := int(g[i])
			if v == 0:
				continue
			if seen.has(v):
				bad[i] = true
				bad[seen[v]] = true
			else:
				seen[v] = i
	return bad


# ----------------------------------------------------------------------- drawing

func paint(ci: Control) -> void:
	var bad := conflicts(cells)
	var cp := cell_px
	Art.box(ci, grid.grow(6), Art.INK, 10)
	for i in n * n:
		var r := _cell_rect(i)
		var fill := Color("f1e6cf") if int(givens[i]) != 0 else Art.WHITE
		if i == sel:
			fill = Color("ffe9a0")
		ci.draw_rect(r, fill)
		zone(r, ["cell", i])
	# thin grid lines, then boxes / cages in thick lines
	for k in range(1, n):
		Art.line(ci, grid.position + Vector2(k * cp, 0), grid.position + Vector2(k * cp, grid.size.y), Color("b8ad9a"), 1.5)
		Art.line(ci, grid.position + Vector2(0, k * cp), grid.position + Vector2(grid.size.x, k * cp), Color("b8ad9a"), 1.5)
	if not cages.is_empty() and not killer:
		_paint_region_lines(ci, _cage_of, 4.0, Art.INK)
	if not box.is_empty():
		var region: Array = []
		for i in n * n:
			region.append(((i / n) / int(box[1])) * 100 + (i % n) / int(box[0]))
		_paint_region_lines(ci, region, 4.0, Art.INK)
	if killer:
		_paint_killer_cages(ci)
	ci.draw_rect(grid, Art.INK, false, 4.0)
	if not cages.is_empty():
		_paint_cage_labels(ci)
	for pair: Array in ineq:
		_paint_chevron(ci, int(pair[0]), int(pair[1]))
	if not sky.is_empty():
		_paint_sky(ci)
	# numbers
	var label_room := not cages.is_empty()
	for i in n * n:
		var v := int(cells[i])
		if v == 0:
			continue
		var c := _cell_rect(i).get_center() + Vector2(0, cp * 0.06 if label_room else 0.0)
		var col := Art.INK if int(givens[i]) != 0 else Color("2f62c0")
		if bad.has(i):
			col = Art.RED
		Art.ctext(ci, c, str(v), int(cp * (0.5 if label_room else 0.56)), col)
	_paint_pad(ci)


func _cell_rect(i: int) -> Rect2:
	return Rect2(grid.position + Vector2((i % n) * cell_px, (i / n) * cell_px), Vector2(cell_px, cell_px))


## Thick lines between neighbouring cells that belong to different regions.
func _paint_region_lines(ci: Control, region: Array, w: float, col: Color) -> void:
	for i in n * n:
		var x := i % n
		var y := i / n
		var r := _cell_rect(i)
		if x + 1 < n and region[i] != region[i + 1]:
			Art.line(ci, Vector2(r.end.x, r.position.y), r.end, col, w)
		if y + 1 < n and region[i] != region[i + n]:
			Art.line(ci, Vector2(r.position.x, r.end.y), r.end, col, w)


func _paint_killer_cages(ci: Control) -> void:
	var inset := maxf(4.0, cell_px * 0.09)
	var col := Color("8a5aa8")
	for i in n * n:
		var cage := int(_cage_of[i])
		if cage < 0:
			continue
		var x := i % n
		var y := i / n
		var r := _cell_rect(i).grow(-inset)
		var same_up := y > 0 and int(_cage_of[i - n]) == cage
		var same_down := y + 1 < n and int(_cage_of[i + n]) == cage
		var same_left := x > 0 and int(_cage_of[i - 1]) == cage
		var same_right := x + 1 < n and int(_cage_of[i + 1]) == cage
		# extend edges towards same-cage neighbours so the outline runs on between cells
		var x0 := r.position.x - (inset if same_left else 0.0)
		var x1 := r.end.x + (inset if same_right else 0.0)
		var y0 := r.position.y - (inset if same_up else 0.0)
		var y1 := r.end.y + (inset if same_down else 0.0)
		if not same_up:
			ci.draw_dashed_line(Vector2(x0, r.position.y), Vector2(x1, r.position.y), col, 2.0, 5.0)
		if not same_down:
			ci.draw_dashed_line(Vector2(x0, r.end.y), Vector2(x1, r.end.y), col, 2.0, 5.0)
		if not same_left:
			ci.draw_dashed_line(Vector2(r.position.x, y0), Vector2(r.position.x, y1), col, 2.0, 5.0)
		if not same_right:
			ci.draw_dashed_line(Vector2(r.end.x, y0), Vector2(r.end.x, y1), col, 2.0, 5.0)


func _paint_cage_labels(ci: Control) -> void:
	var fs := int(clampf(cell_px * 0.24, 14.0, 22.0))
	for cage: Dictionary in cages:
		var first := 999
		for c in cage.cells:
			first = mini(first, int(c))
		var text := cage_label(cage, killer)
		var r := _cell_rect(first)
		var p := r.position + Vector2(maxf(5.0, cell_px * 0.1) + (2.0 if killer else 0.0), fs * 0.62 + (4.0 if killer else 3.0))
		var w := Art.text_width(text, fs)
		ci.draw_rect(Rect2(p + Vector2(-2, -fs * 0.55), Vector2(w + 4, fs * 1.1)), Color(1, 1, 1, 0.85) if int(givens[first]) == 0 and first != sel else Color(1, 1, 1, 0.0))
		Art.text(ci, p, text, fs, Color("6a3f8a") if killer else Art.INK)


static func cage_label(cage: Dictionary, sum_only := false) -> String:
	var op := str(cage.get("op", "+"))
	if sum_only:
		return str(int(cage.target))
	if op == "=" or cage.cells.size() == 1:
		return str(int(cage.target))
	if op == "-":
		op = "−"
	return "%d%s" % [int(cage.target), op]


## A "<" sign on the edge between a (smaller) and b: the point faces the smaller number.
func _paint_chevron(ci: Control, a: int, b: int) -> void:
	var ca := _cell_rect(a).get_center()
	var cb := _cell_rect(b).get_center()
	var mid := (ca + cb) * 0.5
	var d := (cb - ca).normalized()
	var perp := Vector2(-d.y, d.x)
	var s := cell_px * 0.15
	Art.disc(ci, mid, s * 1.45, Art.CREAM, Color("b8ad9a"), 1.5)
	Art.path(ci, PackedVector2Array([mid + d * s * 0.55 + perp * s, mid - d * s * 0.55, mid + d * s * 0.55 - perp * s]), Art.RED.darkened(0.2), maxf(3.0, cell_px * 0.06))


func _paint_sky(ci: Control) -> void:
	var cp := cell_px
	var fs := int(clampf(cp * 0.4, 18.0, 30.0))
	for k in n:
		var spots := [
			["top", grid.position + Vector2((k + 0.5) * cp, -26)],
			["bottom", Vector2(grid.position.x + (k + 0.5) * cp, grid.end.y + 26)],
			["left", grid.position + Vector2(-26, (k + 0.5) * cp)],
			["right", Vector2(grid.end.x + 26, grid.position.y + (k + 0.5) * cp)],
		]
		for spot: Array in spots:
			var clues: Array = sky.get(spot[0], [])
			if k < clues.size() and int(clues[k]) > 0:
				Art.disc(ci, spot[1], 17, Color("ffe9a0"), Art.INK, 2.5)
				Art.ctext(ci, spot[1], str(int(clues[k])), fs, Art.INK)


func _pad_origin() -> Vector2:
	var margin := 42.0 if not sky.is_empty() else 0.0
	return Vector2(grid.end.x + margin + 64, 132)


func _paint_pad(ci: Control) -> void:
	var cols := 3 if n > 4 else 2
	var o := _pad_origin()
	for d in range(1, n + 1):
		var k := d - 1
		var r := Rect2(o + Vector2((k % cols) * (PAD_W + 10), (k / cols) * (PAD_H + 10)), Vector2(PAD_W, PAD_H))
		button(ci, r, str(d), ["num", d], Art.CREAM, 34)
	var rows := ceili(float(n) / cols)
	var er := Rect2(o + Vector2(0, rows * (PAD_H + 10)), Vector2(cols * (PAD_W + 10) - 10, 60))
	button(ci, er, "擦掉", "erase", Color("f3c6c6"), 28)
	var left := cells.count(0)
	var note := "还有 %d 格没填" % left if left > 0 else "全部填满了！"
	Art.ctext(ci, Vector2(er.get_center().x, er.end.y + 30), note, 22, Color("7a6a8c"))
	var rules := _rule_lines()
	var box_h := 20.0 + rules.size() * 30.0
	if not rules.is_empty() and er.end.y + 56 + box_h <= size_px.y - 12:
		var rb := Rect2(er.position.x, er.end.y + 54, er.size.x, box_h)
		Art.box(ci, rb, Art.WHITE, 14, Color("b8ad9a"), 2)
		for k in rules.size():
			Art.text(ci, rb.position + Vector2(14, 25 + k * 30), rules[k], 20, Color("5a4f6a"))
	elif sel < 0 and left > 0:
		Art.ctext(ci, Vector2(er.get_center().x, er.end.y + 60), "先点一个空格", 20, Color("9a8aa8"))


## One line per KenKen operation that appears, e.g. "3−  大的减小的得 3".
func _rule_lines() -> Array:
	if cages.is_empty() or killer:
		return []
	var seen := {}
	var lines: Array = []
	for cage: Dictionary in cages:
		var op := str(cage.get("op", "+"))
		if cage.cells.size() == 1:
			op = "="
		if op == "−":
			op = "-"
		if seen.has(op):
			continue
		seen[op] = true
		var t := int(cage.target)
		match op:
			"+":
				lines.append("%d+  加起来得 %d" % [t, t])
			"-":
				lines.append("%d−  大的减小的得 %d" % [t, t])
			"×":
				lines.append("%d×  乘起来得 %d" % [t, t])
			"÷":
				lines.append("%d÷  大的除以小的得 %d" % [t, t])
			"=":
				lines.append("%d  这一格就是 %d" % [t, t])
	return lines


# ------------------------------------------------------------- rules and solver

static func digits_of(s: String, size: int) -> Array:
	var out: Array = []
	for k in size * size:
		var ch := s[k] if k < s.length() else "."
		out.append(int(ch) if ch >= "1" and ch <= "9" else 0)
	return out


static func units(size: int, bx: Array) -> Array:
	var out: Array = []
	for r in size:
		var row: Array = []
		for c in size:
			row.append(r * size + c)
		out.append(row)
	for c in size:
		var col: Array = []
		for r in size:
			col.append(r * size + c)
		out.append(col)
	if bx.size() == 2:
		var bw := int(bx[0])
		var bh := int(bx[1])
		for by in range(0, size, bh):
			for bxx in range(0, size, bw):
				var b: Array = []
				for y in bh:
					for x in bw:
						b.append((by + y) * size + bxx + x)
				out.append(b)
	return out


static func visible(line: Array) -> int:
	var best := 0
	var count := 0
	for v in line:
		if int(v) > best:
			best = int(v)
			count += 1
	return count


static func cage_ok(vals: Array, op: String, target: int, sum_cage: bool) -> bool:
	if sum_cage:
		var seen := {}
		var total := 0
		for v in vals:
			if seen.has(v):
				return false
			seen[v] = true
			total += int(v)
		return total == target
	match op:
		"+":
			var s := 0
			for v in vals:
				s += int(v)
			return s == target
		"×", "*", "x":
			var p := 1
			for v in vals:
				p *= int(v)
			return p == target
		"-", "−":
			return vals.size() == 2 and absi(int(vals[0]) - int(vals[1])) == target
		"÷", "/":
			if vals.size() != 2:
				return false
			var hi := maxi(int(vals[0]), int(vals[1]))
			var lo := mini(int(vals[0]), int(vals[1]))
			return lo > 0 and hi % lo == 0 and hi / lo == target
		"=":
			return vals.size() == 1 and int(vals[0]) == target
	return false


## Everything the solver needs, prepared once.
static func _model(p: Dictionary) -> Dictionary:
	var size := int(p.get("n", 4))
	var bx: Array = p.get("box", [])
	var peers: Array = []
	for i in size * size:
		peers.append({})
	for unit: Array in units(size, bx):
		for a: int in unit:
			for b: int in unit:
				if a != b:
					peers[a][b] = true
	var peer_lists: Array = []
	for d: Dictionary in peers:
		peer_lists.append(PackedInt32Array(d.keys()))
	var cg: Array = p.get("cages", [])
	var sum_cage := bool(p.get("killer", false))
	var tuples: Array = []
	var cage_of: Array = []
	cage_of.resize(size * size)
	cage_of.fill(-1)
	for ci in cg.size():
		var cc: Array = cg[ci].cells
		for c in cc:
			cage_of[int(c)] = ci
		var list: Array = []
		var vals: Array = []
		vals.resize(cc.size())
		vals.fill(1)
		while true:
			var ok := true
			for a in cc.size():
				for b in range(a + 1, cc.size()):
					if int(vals[a]) == int(vals[b]) and peers[int(cc[a])].has(int(cc[b])):
						ok = false
			if ok and cage_ok(vals, str(cg[ci].get("op", "+")), int(cg[ci].target), sum_cage):
				list.append(vals.duplicate())
			# next tuple
			var k := cc.size() - 1
			while k >= 0:
				vals[k] = int(vals[k]) + 1
				if int(vals[k]) <= size:
					break
				vals[k] = 1
				k -= 1
			if k < 0:
				break
		tuples.append(list)
	var ineq_of: Array = []
	for i in size * size:
		ineq_of.append([])
	for pair: Array in p.get("ineq", []):
		ineq_of[int(pair[0])].append([int(pair[1]), true])
		ineq_of[int(pair[1])].append([int(pair[0]), false])
	return {"n": size, "peers": peer_lists, "cages": cg, "tuples": tuples, "cage_of": cage_of,
		"ineq_of": ineq_of, "sky": p.get("sky", {}), "nodes": 0}


## Candidate bit masks (bit v set = v allowed) of every cell, for the grid g.
static func _candidates(m: Dictionary, g: Array) -> Array:
	var size: int = m.n
	var full := ((1 << (size + 1)) - 1) & ~1
	var masks: Array = []
	masks.resize(size * size)
	for i in size * size:
		if int(g[i]) != 0:
			masks[i] = 0
			continue
		var used := 0
		for q in m.peers[i]:
			used |= 1 << int(g[q])
		var mask := full & ~used
		for pair: Array in m.ineq_of[i]:
			var o: int = pair[0]
			var less: bool = pair[1]
			if int(g[o]) != 0:
				if less:
					mask &= (1 << int(g[o])) - 1
				else:
					mask &= ~((1 << (int(g[o]) + 1)) - 1)
			elif less:
				mask &= ~(1 << size)
			else:
				mask &= ~2
		masks[i] = mask
	# cages: only values that some still-possible cage filling allows
	var cg: Array = m.cages
	for ci in cg.size():
		var cc: Array = cg[ci].cells
		var allow: Array = []
		allow.resize(cc.size())
		allow.fill(0)
		for tup: Array in m.tuples[ci]:
			var fits := true
			for k in cc.size():
				var v := int(g[int(cc[k])])
				if v != 0 and v != int(tup[k]):
					fits = false
					break
			if fits:
				for k in cc.size():
					allow[k] = int(allow[k]) | (1 << int(tup[k]))
		for k in cc.size():
			masks[int(cc[k])] = int(masks[int(cc[k])]) & int(allow[k])
	# skyscrapers: the cell k steps in from a clue c can be at most n - c + 1 + k
	var sk: Dictionary = m.sky
	if not sk.is_empty():
		for i in size * size:
			if int(g[i]) != 0:
				continue
			var r := i / size
			var c := i % size
			for spec: Array in [["top", c, r], ["bottom", c, size - 1 - r], ["left", r, c], ["right", r, size - 1 - c]]:
				var clues: Array = sk.get(spec[0], [])
				var clue := int(clues[spec[1]]) if int(spec[1]) < clues.size() else 0
				if clue > 0:
					var top := size - clue + 1 + int(spec[2])
					if top < size:
						masks[i] = int(masks[i]) & ((1 << (top + 1)) - 1)
					if clue == 1 and int(spec[2]) == 0:
						masks[i] = int(masks[i]) & (1 << size)
	return masks


static func _sky_ok(m: Dictionary, g: Array, i: int) -> bool:
	var sk: Dictionary = m.sky
	if sk.is_empty():
		return true
	var size: int = m.n
	var r := i / size
	var c := i % size
	var row: Array = []
	var col: Array = []
	for k in size:
		row.append(g[r * size + k])
		col.append(g[k * size + c])
	if not row.has(0):
		if not _clue_ok(sk, "left", r, row) or not _clue_ok(sk, "right", r, _reversed(row)):
			return false
	if not col.has(0):
		if not _clue_ok(sk, "top", c, col) or not _clue_ok(sk, "bottom", c, _reversed(col)):
			return false
	return true


static func _clue_ok(sk: Dictionary, side: String, k: int, line: Array) -> bool:
	var clues: Array = sk.get(side, [])
	return k >= clues.size() or int(clues[k]) == 0 or visible(line) == int(clues[k])


static func _reversed(a: Array) -> Array:
	var out := a.duplicate()
	out.reverse()
	return out


static func _search(m: Dictionary, g: Array, limit: int, found: Array) -> void:
	m.nodes = int(m.nodes) + 1
	if int(m.nodes) > 200000:
		return
	var masks := _candidates(m, g)
	var best := -1
	var best_count := 99
	for i in g.size():
		if int(g[i]) != 0:
			continue
		var mask := int(masks[i])
		var count := 0
		while mask:
			mask &= mask - 1
			count += 1
		if count == 0:
			return
		if count < best_count:
			best = i
			best_count = count
			if count == 1:
				break
	if best < 0:
		found.append(g.duplicate())
		return
	var cand := int(masks[best])
	for v in range(1, int(m.n) + 1):
		if not (cand & (1 << v)):
			continue
		g[best] = v
		if _sky_ok(m, g, best):
			_search(m, g, limit, found)
			if found.size() >= limit:
				g[best] = 0
				return
		g[best] = 0


## Up to limit solutions of the puzzle described by p (starting from its givens).
static func solutions(p: Dictionary, limit := 2) -> Array:
	var m := _model(p)
	var g := digits_of(str(p.get("givens", "")), int(p.get("n", 4)))
	var found: Array = []
	_search(m, g, limit, found)
	return found


static func check_params(p: Dictionary) -> Array:
	var errors: Array = []
	var size := int(p.get("n", 0))
	if size < 3 or size > 9:
		return ["n must be 3-9"]
	var g := digits_of(str(p.get("givens", "")), size)
	var sol := digits_of(str(p.get("solution", "")), size)
	if str(p.get("solution", "")).length() != size * size or sol.has(0):
		return ["solution must be %d digits 1-%d" % [size * size, size]]
	if str(p.get("givens", "")).length() != size * size:
		errors.append("givens must have %d characters" % (size * size))
	for i in size * size:
		if int(sol[i]) > size:
			errors.append("solution has %d in a %d x %d grid" % [sol[i], size, size])
			return errors
		if int(g[i]) != 0 and int(g[i]) != int(sol[i]):
			errors.append("given at cell %d (%d) differs from the solution (%d)" % [i, g[i], sol[i]])
	var bx: Array = p.get("box", [])
	if bx.size() == 2 and (size % int(bx[0]) != 0 or size % int(bx[1]) != 0 or int(bx[0]) * int(bx[1]) != size):
		errors.append("box %s does not tile a %d x %d grid" % [str(bx), size, size])
	for unit: Array in units(size, bx):
		var seen := {}
		for i: int in unit:
			if seen.has(sol[i]):
				errors.append("solution repeats %d in a row, column or box" % sol[i])
				break
			seen[sol[i]] = true
	var sum_cage := bool(p.get("killer", false))
	var owner := {}
	for cage: Dictionary in p.get("cages", []):
		var vals: Array = []
		for c in cage.cells:
			if owner.has(int(c)):
				errors.append("cell %d is in two cages" % int(c))
			owner[int(c)] = true
			vals.append(sol[int(c)])
		var op := str(cage.get("op", "+"))
		if not sum_cage and op in ["-", "−", "÷", "/"] and cage.cells.size() != 2:
			errors.append("a '%s' cage needs exactly two cells" % op)
		if not cage_ok(vals, op, int(cage.target), sum_cage):
			errors.append("the solution breaks the cage %s" % str(cage))
	for pair: Array in p.get("ineq", []):
		var a := int(pair[0])
		var b := int(pair[1])
		if not ((a / size == b / size and absi(a - b) == 1) or absi(a - b) == size):
			errors.append("inequality %s joins cells that are not neighbours" % str(pair))
		if int(sol[a]) >= int(sol[b]):
			errors.append("the solution breaks the inequality %s" % str(pair))
	var sk: Dictionary = p.get("sky", {})
	if not sk.is_empty():
		for k in size:
			var row: Array = sol.slice(k * size, (k + 1) * size)
			var col: Array = []
			for r in size:
				col.append(sol[r * size + k])
			for spec: Array in [["left", row], ["right", _reversed(row)], ["top", col], ["bottom", _reversed(col)]]:
				if not _clue_ok(sk, spec[0], k, spec[1]):
					errors.append("the solution breaks the %s clue %d" % [spec[0], k])
	if not errors.is_empty():
		return errors
	var m := _model(p)
	var found: Array = []
	_search(m, g.duplicate(), 2, found)
	if int(m.nodes) > 200000:
		errors.append("the solver gave up (too many guesses): make the puzzle tighter")
	elif found.size() != 1:
		errors.append("the puzzle has %s solutions, it needs exactly one" % ("no" if found.is_empty() else "several"))
	elif found[0] != sol:
		errors.append("the puzzle's only solution is not the given solution")
	return errors


static func samples() -> Array:
	return [
		# 0. 6 x 6 sudoku, 14 givens, singles only (age 10+)
		{"n": 6, "box": [3, 2], "givens": "3.5..1.24.6..3..25....1...3..2.4...6", "solution": "365241124563431625256314613452542136"},
		# 1. 4 x 4 KenKen with + - × (12+)
		{"n": 4, "givens": "................", "solution": "2134324114234312", "cages": [{"cells": [2, 6], "op": "×", "target": 12}, {"cells": [12, 13], "op": "+", "target": 7}, {"cells": [3, 7], "op": "+", "target": 5}, {"cells": [11, 14, 15], "op": "+", "target": 6}, {"cells": [0, 4, 5], "op": "×", "target": 12}, {"cells": [8, 9, 10], "op": "+", "target": 7}, {"cells": [1], "op": "=", "target": 1}]},
		# 2. 5 x 5 futoshiki, 3 givens and 10 signs (12+)
		{"n": 5, "givens": "........2.4....2.....3...", "solution": "3524151324425132413513452", "ineq": [[7, 12], [10, 5], [17, 16], [4, 9], [11, 12], [0, 1], [13, 8], [24, 19], [17, 22], [13, 12]]},
		# 3. 5 x 5 skyscrapers, 11 clues, empty grid (15+)
		{"n": 5, "givens": ".........................", "solution": "2134535124534124253114253", "sky": {"top": [0, 0, 3, 0, 0], "bottom": [0, 0, 0, 1, 3], "left": [4, 2, 0, 2, 0], "right": [0, 2, 3, 0, 0]}},
		# 4. 5 x 5 KenKen with all four operations (15+)
		{"n": 5, "givens": ".........................", "solution": "4215314325254313154253214", "cages": [{"cells": [3, 4], "op": "×", "target": 15}, {"cells": [18, 23, 24], "op": "×", "target": 16}, {"cells": [0, 1, 2], "op": "+", "target": 7}, {"cells": [13, 14, 19], "op": "+", "target": 6}, {"cells": [10, 11], "op": "+", "target": 7}, {"cells": [17, 22], "op": "×", "target": 10}, {"cells": [7, 8, 9], "op": "×", "target": 30}, {"cells": [15, 20, 21], "op": "+", "target": 11}, {"cells": [5, 6], "op": "×", "target": 4}, {"cells": [16], "op": "=", "target": 1}, {"cells": [12], "op": "=", "target": 4}]},
		# 5. 9 x 9 sudoku, 28 givens, solvable with singles (15+)
		{"n": 9, "box": [3, 3], "givens": "...2....87.3.6..1.82.7..3....4...8.76....7.4...2..1...24.......536.9.......57.6.4", "solution": "469213758753968412821745396314659827685327149972481563247136985536894271198572634"},
		# 6. 6 x 6 killer sudoku, no givens (adult)
		{"n": 6, "box": [3, 2], "killer": true, "givens": "....................................", "solution": "652314413562261435345621526143134256", "cages": [{"cells": [16, 17, 23], "op": "+", "target": 9}, {"cells": [9, 14, 15], "op": "+", "target": 10}, {"cells": [24, 25, 26, 31], "op": "+", "target": 16}, {"cells": [10, 11], "op": "+", "target": 8}, {"cells": [27, 33, 34], "op": "+", "target": 8}, {"cells": [18, 19], "op": "+", "target": 7}, {"cells": [1, 2], "op": "+", "target": 7}, {"cells": [3, 4, 5], "op": "+", "target": 8}, {"cells": [29, 35], "op": "+", "target": 9}, {"cells": [20, 21], "op": "+", "target": 11}, {"cells": [32], "op": "+", "target": 4}, {"cells": [7, 8, 13], "op": "+", "target": 10}, {"cells": [30], "op": "+", "target": 1}, {"cells": [22, 28], "op": "+", "target": 6}, {"cells": [0, 6, 12], "op": "+", "target": 12}]},
		# 7. 6 x 6 KenKen, one fixed cell (adult)
		{"n": 6, "givens": "....................................", "solution": "523146341625215463652314164532436251", "cages": [{"cells": [2, 3, 9, 10], "op": "+", "target": 12}, {"cells": [16, 22, 23], "op": "+", "target": 11}, {"cells": [27, 28, 34], "op": "+", "target": 13}, {"cells": [32, 33], "op": "×", "target": 12}, {"cells": [13, 14, 19, 20], "op": "×", "target": 50}, {"cells": [24, 30], "op": "-", "target": 3}, {"cells": [4, 5], "op": "-", "target": 2}, {"cells": [0, 1, 7, 8], "op": "+", "target": 12}, {"cells": [25, 26, 31], "op": "×", "target": 72}, {"cells": [29, 35], "op": "-", "target": 1}, {"cells": [15, 21], "op": "+", "target": 7}, {"cells": [11, 17], "op": "-", "target": 2}, {"cells": [6, 12], "op": "-", "target": 1}, {"cells": [18], "op": "=", "target": 6}]},
	]
