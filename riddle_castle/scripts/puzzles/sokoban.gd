extends "res://scripts/puzzle_base.gd"
## Push the crates onto the marked spots (the room seen from above). 咕咕 can push one
## crate at a time and never pull, so a crate shoved into a corner is stuck for good:
## "撤销" takes moves back one by one.
## params:
##   map        Array of strings: "#" wall, " " floor, "." spot, "$" crate, "*" crate on a
##              spot, "@" 咕咕, "+" 咕咕 on a spot (at most 12 x 9; rows may be ragged)
##   solution   String of U / D / L / R that solves the map (check_params proves it; the owl's
##              demonstration plays it)
##   min_pushes optional: check_params confirms by search that no solution needs fewer pushes
##   title, help
##   floor, crate   optional colours
## actions: ["move", "U" | "D" | "L" | "R"] (the arrow pad, or a tap on the cell next to
##          咕咕 - the same action), "undo"

const DIRS := {"U": Vector2i(0, -1), "D": Vector2i(0, 1), "L": Vector2i(-1, 0), "R": Vector2i(1, 0)}
const PAD_C := Vector2(850, 322)
const PAD_B := 88.0
const AREA := Rect2(36, 112, 620, 440)

var info := {}
var player := Vector2i.ZERO
var crates: Array = []              # Vector2i
var moves := 0
var pushes := 0
var history: Array = []             # [player, crates, moves, pushes] before each move
var floor_col := Color("eadcc0")
var crate_col := Color("c58f4f")
var _warned := false


func setup() -> void:
	info = parse(params.get("map", ["#####", "#@$.#", "#####"]))
	floor_col = params.get("floor", floor_col)
	crate_col = params.get("crate", crate_col)
	title = params.get("title", "推箱子")
	help = params.get("help", "把每只箱子都推到标记上。只能推，不能拉！")
	size_px = Vector2(1040, 570)
	can_reset = true
	reset()


func reset() -> void:
	player = info.player
	crates = info.crates.duplicate()
	moves = 0
	pushes = 0
	history.clear()
	_warned = false


func auto_steps() -> Array:
	var steps: Array = []
	for ch in str(params.get("solution", "")):
		steps.append(["move", ch])
	return steps


func act(action: Variant) -> void:
	if action is String and action == "undo":
		if history.is_empty():
			say("还一步都没走呢。")
			return
		var last: Array = history.pop_back()
		player = last[0]
		crates = last[1]
		moves = last[2]
		pushes = last[3]
		_warned = false
		Audio.sfx("move", 0.8)
		return
	if not (action is Array) or action[0] != "move":
		return
	var res := step(info, player, crates, DIRS[action[1]])
	if res.is_empty():
		Audio.sfx("tap", 0.7)
		return
	history.append([player, crates.duplicate(), moves, pushes])
	player = res.p
	crates = res.crates
	moves += 1
	if res.pushed:
		pushes += 1
		Audio.sfx("move")
	else:
		Audio.sfx("tap", 1.1)
	if is_solved(info, crates):
		finish()
	elif res.pushed and not _warned and _stuck(res.moved):
		_warned = true
		say("这只箱子卡在墙角里了，再也推不出来啦。点“撤销”退回去吧。", "think")


func _stuck(c: Vector2i) -> bool:
	if info.goals.has(c):
		return false
	var up := is_wall(info, c + Vector2i(0, -1))
	var down := is_wall(info, c + Vector2i(0, 1))
	var left := is_wall(info, c + Vector2i(-1, 0))
	var right := is_wall(info, c + Vector2i(1, 0))
	return (up or down) and (left or right)


# ------------------------------------------------------------------ rules (static)

## Reads a map. Cells outside the walls (spaces in ragged rows) are not part of the room.
static func parse(rows: Array) -> Dictionary:
	var h := rows.size()
	var w := 0
	for r in rows:
		w = maxi(w, str(r).length())
	var walls: Array = []
	var goals: Array = []
	var crate_list: Array = []
	var start := Vector2i(-1, -1)
	var players := 0
	var bad := ""
	for y in h:
		var row := str(rows[y])
		for x in w:
			var ch := row[x] if x < row.length() else "#"
			if not ch in ["#", " ", ".", "$", "*", "@", "+"]:
				bad = ch
			walls.append(ch == "#")
			if ch in [".", "*", "+"]:
				goals.append(Vector2i(x, y))
			if ch in ["$", "*"]:
				crate_list.append(Vector2i(x, y))
			if ch in ["@", "+"]:
				start = Vector2i(x, y)
				players += 1
	var out := {"w": w, "h": h, "walls": walls, "goals": goals, "crates": crate_list, "player": start,
		"players": players, "bad": bad, "inside": {}}
	# the room: everything 咕咕 could ever walk on
	if players == 1:
		var seen := {start: true}
		var stack: Array = [start]
		while not stack.is_empty():
			var c: Vector2i = stack.pop_back()
			for d: Vector2i in DIRS.values():
				var n := c + d
				if not seen.has(n) and not is_wall(out, n):
					seen[n] = true
					stack.append(n)
		out.inside = seen
	return out


static func is_wall(m: Dictionary, c: Vector2i) -> bool:
	if c.x < 0 or c.y < 0 or c.x >= int(m.w) or c.y >= int(m.h):
		return true
	return bool(m.walls[c.y * int(m.w) + c.x])


## One move: {} when blocked, else {"p", "crates", "pushed", "moved"}.
static func step(m: Dictionary, p: Vector2i, cs: Array, d: Vector2i) -> Dictionary:
	var n := p + d
	if is_wall(m, n):
		return {}
	var out := cs.duplicate()
	var k := cs.find(n)
	if k >= 0:
		var n2 := n + d
		if is_wall(m, n2) or cs.has(n2):
			return {}
		out[k] = n2
		return {"p": n, "crates": out, "pushed": true, "moved": n2}
	return {"p": n, "crates": out, "pushed": false, "moved": n}


static func is_solved(m: Dictionary, cs: Array) -> bool:
	for g in m.goals:
		if not cs.has(g):
			return false
	return true


## Fewest pushes that solve the map, by breadth-first search over (crates, area 咕咕 can
## reach). -1 when unsolvable, -2 when the search grew past max_states.
static func min_pushes(m: Dictionary, max_states := 60000) -> int:
	var w := int(m.w)
	var cells := w * int(m.h)
	var walls := PackedByteArray()
	walls.resize(cells)
	for i in cells:
		walls[i] = 1 if m.walls[i] else 0
	var start := PackedInt32Array()
	for c: Vector2i in m.crates:
		start.append(c.y * w + c.x)
	start.sort()
	var goal := PackedInt32Array()
	for g: Vector2i in m.goals:
		goal.append(g.y * w + g.x)
	goal.sort()
	var goal_key := _crate_key(goal, cells)
	var p0: Vector2i = m.player
	var frontier: Array = [[start, p0.y * w + p0.x]]
	var seen := {}
	var depth := 0
	var offsets := [-w, w, -1, 1]
	var occ := PackedByteArray()
	occ.resize(cells)
	var area := PackedByteArray()
	area.resize(cells)
	while not frontier.is_empty():
		var next: Array = []
		for state: Array in frontier:
			var cr: PackedInt32Array = state[0]
			occ.fill(0)
			for c in cr:
				occ[c] = 1
			# flood the area 咕咕 can reach and name it by its smallest cell
			area.fill(0)
			var p: int = state[1]
			area[p] = 1
			var low := p
			var stack: Array = [p]
			while not stack.is_empty():
				var c2: int = stack.pop_back()
				for o: int in offsets:
					var n := c2 + o
					if n < 0 or n >= cells or area[n] == 1 or walls[n] == 1 or occ[n] == 1:
						continue
					if absi(o) == 1 and n / w != c2 / w:
						continue
					area[n] = 1
					low = mini(low, n)
					stack.append(n)
			var ck := _crate_key(cr, cells)
			var key := ck * cells + low
			if seen.has(key):
				continue
			seen[key] = true
			if ck == goal_key:
				return depth
			for i in cr.size():
				var c3: int = cr[i]
				for o2: int in offsets:
					var stand := c3 - o2
					var dest := c3 + o2
					if stand < 0 or dest < 0 or stand >= cells or dest >= cells:
						continue
					if absi(o2) == 1 and (dest / w != c3 / w or stand / w != c3 / w):
						continue
					if area[stand] == 0 or walls[dest] == 1 or occ[dest] == 1:
						continue
					var nc := cr.duplicate()
					nc[i] = dest
					nc.sort()
					next.append([nc, c3])
		if seen.size() > max_states:
			return -2
		frontier = next
		depth += 1
	return -1


static func _crate_key(cr: PackedInt32Array, cells: int) -> int:
	var key := 0
	for c in cr:
		key = key * cells + c
	return key


static func check_params(p: Dictionary) -> Array:
	var errors: Array = []
	var rows: Array = p.get("map", [])
	if rows.is_empty():
		return ["sokoban needs a map"]
	var m := parse(rows)
	if m.bad != "":
		errors.append("unknown map character '%s'" % m.bad)
	if int(m.w) > 12 or int(m.h) > 9:
		errors.append("the map is %d x %d, at most 12 x 9 fits the panel" % [m.w, m.h])
	if int(m.players) != 1:
		return errors + ["the map needs exactly one @ or + (has %d)" % m.players]
	if m.crates.size() != m.goals.size() or m.crates.is_empty():
		errors.append("%d crates but %d spots" % [m.crates.size(), m.goals.size()])
	for c in m.crates + m.goals:
		if not m.inside.has(c):
			errors.append("cell %s is outside the room" % str(c))
	if is_solved(m, m.crates):
		errors.append("every crate is already on a spot")
	if not errors.is_empty():
		return errors
	var sol := str(p.get("solution", ""))
	if sol == "":
		return ["a solution string is needed (the owl plays it)"]
	var pl: Vector2i = m.player
	var cs: Array = m.crates.duplicate()
	var used := 0
	for i in sol.length():
		var ch := sol[i]
		if not DIRS.has(ch):
			return ["solution has an unknown move '%s'" % ch]
		if is_solved(m, cs):
			return ["the solution is already finished after %d moves" % i]
		var res := step(m, pl, cs, DIRS[ch])
		if res.is_empty():
			return ["solution move %d (%s) walks into a wall or a stuck crate" % [i + 1, ch]]
		pl = res.p
		cs = res.crates
		if res.pushed:
			used += 1
	if not is_solved(m, cs):
		return ["the solution does not put every crate on a spot"]
	if p.has("min_pushes"):
		var best := min_pushes(m)
		if best >= 0 and best != int(p.min_pushes):
			errors.append("fewest pushes is %d, not %d" % [best, int(p.min_pushes)])
		if used < best:
			errors.append("solution uses fewer pushes than the search allows")
	return errors


# --------------------------------------------------------------------- drawing

func _cell_size() -> float:
	return floorf(minf(64.0, minf(AREA.size.x / int(info.w), AREA.size.y / int(info.h))))


func _origin() -> Vector2:
	var cs := _cell_size()
	return AREA.position + (AREA.size - Vector2(int(info.w), int(info.h)) * cs) * 0.5


func _cell_rect(c: Vector2i) -> Rect2:
	var cs := _cell_size()
	return Rect2(_origin() + Vector2(c) * cs, Vector2(cs, cs))


func paint(ci: Control) -> void:
	var cs := _cell_size()
	var inside: Dictionary = info.inside
	# floor
	for c: Vector2i in inside:
		var r := _cell_rect(c)
		ci.draw_rect(r, floor_col if (c.x + c.y) % 2 == 0 else floor_col.darkened(0.05))
	# walls that touch the room
	for y in int(info.h):
		for x in int(info.w):
			var c2 := Vector2i(x, y)
			if not is_wall(info, c2):
				continue
			var near := false
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					if inside.has(c2 + Vector2i(dx, dy)):
						near = true
			if near:
				var r2 := _cell_rect(c2)
				ci.draw_rect(r2, Color("5e4f72"))
				ci.draw_rect(Rect2(r2.position, Vector2(cs, cs * 0.22)), Color("7a6a90"))
				ci.draw_rect(r2, Color("3e3352"), false, 2.0)
	# spots
	for g: Vector2i in info.goals:
		var gc := _cell_rect(g).get_center()
		Art.ring(ci, gc, cs * 0.3, Color("e0564f"), 4)
		Art.line(ci, gc + Vector2(-cs, -cs) * 0.14, gc + Vector2(cs, cs) * 0.14, Color("e0564f"), 4)
		Art.line(ci, gc + Vector2(cs, -cs) * 0.14, gc + Vector2(-cs, cs) * 0.14, Color("e0564f"), 4)
	# crates
	for c3: Vector2i in crates:
		_crate(ci, _cell_rect(c3).grow(-cs * 0.07), info.goals.has(c3))
	# 咕咕
	Art.owl(ci, _cell_rect(player).get_center() + Vector2(0, cs * 0.04), cs / 112.0, "happy" if done else "normal")
	# taps on the cells next to 咕咕
	for key in DIRS:
		var n: Vector2i = player + DIRS[key]
		if inside.has(n):
			zone(_cell_rect(n), ["move", key])
	# counters
	Art.box(ci, Rect2(712, 118, 276, 56), Art.WHITE, 16, Art.INK, 3)
	Art.ctext(ci, Vector2(850, 146), "走了 %d 步 · 推了 %d 下" % [moves, pushes], 24, Art.INK)
	# arrow pad
	for key in DIRS:
		var d: Vector2i = DIRS[key]
		var bc := PAD_C + Vector2(d) * (PAD_B + 8)
		var br := Rect2(bc - Vector2(PAD_B, PAD_B) * 0.5, Vector2(PAD_B, PAD_B))
		Art.slab(ci, br, Art.GOLD, 20)
		var v := Vector2(d)
		var nv := Vector2(-v.y, v.x)
		Art.tri(ci, bc + v * 22, bc - v * 14 + nv * 20, bc - v * 14 - nv * 20, Art.INK, Art.CLEAR, 0)
		zone(br.grow(4), ["move", key])
	Art.disc(ci, PAD_C, 24, Color("e9e2d0"), Art.INK, 3)
	button(ci, Rect2(770, 488, 160, 62), "撤销", "undo", Art.CREAM, 28)


func _crate(ci: CanvasItem, r: Rect2, placed: bool) -> void:
	var col := crate_col.lerp(Color("7cc46b"), 0.45) if placed else crate_col
	if placed:
		Art.glow(ci, r.get_center(), r.size.x * 0.9, Color(1, 0.9, 0.4, 0.45))
	Art.box(ci, r, col, 6, Art.INK, 3)
	var inner := r.grow(-r.size.x * 0.14)
	ci.draw_rect(inner, col.darkened(0.12), false, 3.0)
	Art.line(ci, inner.position, inner.end, col.darkened(0.25), 4)
	Art.line(ci, Vector2(inner.end.x, inner.position.y), Vector2(inner.position.x, inner.end.y), col.darkened(0.25), 4)


static func samples() -> Array:
	return [
		# easy, 2 crates (10+): 8 pushes at least
		{"title": "推箱子", "min_pushes": 8, "map": [
			"#######",
			"##  . #",
			"#.  ###",
			"# @$###",
			"# $  ##",
			"##    #",
			"#######"], "solution": "LDRDRRULUDDLUURULUR"},
		# medium, 3 crates (12-15): 19 pushes at least
		{"title": "仓库里的木箱", "min_pushes": 19, "map": [
			"########",
			"#.  @  #",
			"#   #  #",
			"# ##  $#",
			"##  $$ #",
			"#    ..#",
			"########"], "solution": "RDDDRUDLLDLLURRURRDDLLUURUURDDDULLDDRULLLDRRURUURULLLL"},
		# hard, 4 crates (adult): 32 pushes at least, and several crates block each other
		{"title": "地窖大搬家", "min_pushes": 32, "map": [
			"#########",
			"#.  #   #",
			"## $$   #",
			"##.    ##",
			"# $$#   #",
			"#.+  #  #",
			"#########"], "solution": "RUDLLURURRLLUURDLDRURRURRDLLLLDLDDRULUURRRRDDLURULLLULDDDRDLURURULULDDDUURRRRDLLL"},
	]
