extends "res://scripts/puzzle_base.gd"
## Sort the coloured potions: pour between test tubes until every tube holds a single
## colour (or nothing). Pouring moves the whole top layer of one colour, as much as fits,
## and only onto an empty tube or onto the same colour. Each colour also carries a small
## white sign, so the colours never have to be told apart by hue alone.
## params:
##   tubes      Array of Arrays of colour indices, bottom layer first, e.g. [[0, 1, 0, 1], [1, 0, 1, 0], []]
##   capacity   layers per tube (default 4); every colour must appear exactly capacity times
##   solution   optional [[from, to], ...] (the owl plays it; found by search when missing)
##   colors     optional palette (Array of Color)
##   title, help
## actions: ["tube", i] - the first tap lifts a tube, the second pours it into another
##          (tapping the lifted tube again puts it back), "undo"

const PALETTE := [Color("ef5b5b"), Color("4d8fe8"), Color("ffc93c"), Color("5cc46b"), Color("8a6fd6"),
	Color("ff9f43"), Color("ff8fab"), Color("3fb6b2"), Color("a0704a")]
const TUBE_W := 68.0
const BASE_Y := 486.0

var tubes: Array = []
var cap := 4
var palette: Array = []
var sel := -1
var moves := 0
var history: Array = []
var _plan: Array = []
var layer_h := 60.0


func setup() -> void:
	cap = int(params.get("capacity", 4))
	layer_h = floorf(minf(60.0, 290.0 / cap))
	palette = params.get("colors", PALETTE)
	title = params.get("title", "分药水")
	help = params.get("help", "先点一根试管，再点另一根把药水倒进去。让每根试管只装一种颜色！")
	size_px = Vector2(1040, 570)
	can_reset = true
	reset()


func reset() -> void:
	tubes = []
	for t0: Array in params.get("tubes", []):
		tubes.append(t0.duplicate())
	sel = -1
	moves = 0
	history.clear()


func auto_steps() -> Array:
	if _plan.is_empty():
		_plan = params.get("solution", [])
		if _plan.is_empty():
			_plan = solve(params.get("tubes", []), cap)
	var steps: Array = []
	for mv: Array in _plan:
		steps.append(["tube", int(mv[0])])
		steps.append(["tube", int(mv[1])])
	return steps


func act(action: Variant) -> void:
	if action is String and action == "undo":
		if history.is_empty():
			say("还没有倒过药水呢。")
			return
		tubes = history.pop_back()
		moves -= 1
		sel = -1
		Audio.sfx("move", 0.8)
		return
	if not (action is Array) or action[0] != "tube":
		return
	var i := int(action[1])
	if sel < 0:
		if (tubes[i] as Array).is_empty():
			say("这根试管是空的。先点一根装着药水的试管。")
			return
		sel = i
		Audio.sfx("tap", 1.2)
		return
	if sel == i:
		sel = -1
		Audio.sfx("tap", 0.9)
		return
	var amount := pour_amount(tubes, sel, i, cap)
	if amount == 0:
		var full := (tubes[i] as Array).size() >= cap
		sel = -1
		wrong("那根试管已经满了。" if full else "倒不进去：只能倒在同一种颜色上面，或者倒进空试管。")
		return
	history.append(_copy(tubes))
	tubes = poured(tubes, sel, i, cap)
	sel = -1
	moves += 1
	Audio.sfx("water")
	if is_sorted(tubes, cap):
		finish()


static func _copy(ts: Array) -> Array:
	var out: Array = []
	for t0: Array in ts:
		out.append(t0.duplicate())
	return out


# ------------------------------------------------------------------ rules (static)

## Layers that would flow from tube a into tube b.
static func pour_amount(ts: Array, a: int, b: int, capacity: int) -> int:
	var src: Array = ts[a]
	var dst: Array = ts[b]
	if a == b or src.is_empty() or dst.size() >= capacity:
		return 0
	var c: int = src.back()
	if not dst.is_empty() and int(dst.back()) != c:
		return 0
	var run := 0
	for k in range(src.size() - 1, -1, -1):
		if int(src[k]) != c:
			break
		run += 1
	return mini(run, capacity - dst.size())


static func poured(ts: Array, a: int, b: int, capacity: int) -> Array:
	var out := _copy(ts)
	for k in pour_amount(ts, a, b, capacity):
		out[b].append(out[a].pop_back())
	return out


static func is_sorted(ts: Array, capacity: int) -> bool:
	for t0: Array in ts:
		if t0.is_empty():
			continue
		if t0.size() != capacity:
			return false
		for c in t0:
			if int(c) != int(t0[0]):
				return false
	return true


static func _key(ts: Array) -> String:
	var parts: Array = []
	for t0: Array in ts:
		parts.append(",".join(PackedStringArray(t0.map(func(v: Variant) -> String: return str(v)))))
	parts.sort()
	return "|".join(PackedStringArray(parts))


## A solution as [from, to] pairs, by depth-first search that never returns to a position
## it has seen ([] when there is none within max_nodes).
static func solve(start: Array, capacity: int, max_nodes := 200000) -> Array:
	var seen := {_key(start): true}
	var stack: Array = [[_copy(start), []]]
	var nodes := 0
	while not stack.is_empty():
		var top: Array = stack.pop_back()
		var ts: Array = top[0]
		var path: Array = top[1]
		if is_sorted(ts, capacity):
			return path
		nodes += 1
		if nodes > max_nodes:
			return []
		var options: Array = []
		for a in ts.size():
			var src: Array = ts[a]
			if src.is_empty():
				continue
			var uniform := true
			for c in src:
				if int(c) != int(src[0]):
					uniform = false
			if uniform and src.size() == capacity:
				continue
			for b in ts.size():
				var amount := pour_amount(ts, a, b, capacity)
				if amount == 0:
					continue
				var dst: Array = ts[b]
				if uniform and dst.is_empty():
					continue
				var score := 2 if not dst.is_empty() else 0
				if amount + dst.size() == capacity:
					score += 1
				options.append([score, a, b])
		options.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
		# best option last, so it is popped first
		for o: Array in options:
			var next := poured(ts, o[1], o[2], capacity)
			var key := _key(next)
			if not seen.has(key):
				seen[key] = true
				stack.append([next, path + [[o[1], o[2]]]])
	return []


static func check_params(p: Dictionary) -> Array:
	var errors: Array = []
	var ts: Array = p.get("tubes", [])
	var capacity := int(p.get("capacity", 4))
	if ts.size() < 3 or ts.size() > 10:
		errors.append("3-10 tubes please (has %d)" % ts.size())
	var counts := {}
	for t0: Array in ts:
		if t0.size() > capacity:
			errors.append("a tube holds more than %d layers" % capacity)
		for c in t0:
			counts[int(c)] = int(counts.get(int(c), 0)) + 1
	var pal: Array = p.get("colors", PALETTE)
	for c in counts:
		if counts[c] != capacity:
			errors.append("colour %d appears %d times, not %d" % [c, counts[c], capacity])
		if c < 0 or c >= pal.size():
			errors.append("colour %d is not in the palette" % c)
	if not errors.is_empty():
		return errors
	if is_sorted(ts, capacity):
		return ["the tubes are already sorted"]
	var sol: Array = p.get("solution", [])
	if not sol.is_empty():
		var cur := _copy(ts)
		for k in sol.size():
			var mv: Array = sol[k]
			if pour_amount(cur, int(mv[0]), int(mv[1]), capacity) == 0:
				return ["solution pour %d (%d -> %d) is not possible" % [k + 1, mv[0], mv[1]]]
			cur = poured(cur, int(mv[0]), int(mv[1]), capacity)
			if is_sorted(cur, capacity) and k < sol.size() - 1:
				return ["the solution is finished already after %d pours" % (k + 1)]
		if not is_sorted(cur, capacity):
			return ["the solution does not sort the tubes"]
	elif solve(ts, capacity).is_empty():
		errors.append("no solution found")
	return errors


# --------------------------------------------------------------------- drawing

func _tube_rect(i: int) -> Rect2:
	var n := tubes.size()
	var gap := minf(44.0, (920.0 - n * TUBE_W) / maxf(1.0, n - 1))
	var total := n * TUBE_W + (n - 1) * gap
	var x := (size_px.x - total) * 0.5 + i * (TUBE_W + gap)
	var h := cap * layer_h + 26.0
	var lift := 36.0 if i == sel else 0.0
	return Rect2(x, BASE_Y - h - lift, TUBE_W, h)


func paint(ci: Control) -> void:
	# rack
	Art.box(ci, Rect2(60, BASE_Y - 10, size_px.x - 120, 26), Color("a8693a"), 8, Art.INK, 3)
	for i in tubes.size():
		var r := _tube_rect(i)
		_draw_tube(ci, r, tubes[i])
		zone(Rect2(r.position.x - 10, BASE_Y - cap * layer_h - 80, TUBE_W + 20, cap * layer_h + 96), ["tube", i])
	Art.text(ci, Vector2(70, 534), "倒了 %d 次" % moves, 26, Art.INK)
	button(ci, Rect2(size_px.x - 230, 508, 160, 50), "撤销", "undo", Art.CREAM, 26)


func _draw_tube(ci: CanvasItem, r: Rect2, layers: Array) -> void:
	var glass := r.grow_individual(0, 0, 0, 0)
	Art.box(ci, glass, Color(1, 1, 1, 0.55), 30, Art.CLEAR, 0)
	var inner := Rect2(r.position.x + 7, r.end.y - 7 - cap * layer_h, TUBE_W - 14, cap * layer_h)
	for k in layers.size():
		var c := int(layers[k])
		var lr := Rect2(inner.position.x, inner.end.y - (k + 1) * layer_h, inner.size.x, layer_h)
		var col: Color = palette[c % palette.size()]
		if k == 0:
			Art.box(ci, lr, col, 22, Art.CLEAR, 0)
			ci.draw_rect(Rect2(lr.position.x, lr.position.y, lr.size.x, layer_h * 0.5), col)
		else:
			ci.draw_rect(lr, col)
		_sign(ci, lr.get_center(), c)
	Art.box(ci, glass, Color(0, 0, 0, 0), 30, Art.INK, 4 if r.position.y > BASE_Y - cap * layer_h - 40 else 5)
	Art.line(ci, glass.position + Vector2(14, 22), glass.position + Vector2(14, glass.size.y - 40), Color(1, 1, 1, 0.7), 5)
	Art.box(ci, Rect2(r.position.x - 8, r.position.y - 4, TUBE_W + 16, 14), Color("e9e2d0"), 6, Art.INK, 3)


## The little white sign of colour c.
func _sign(ci: CanvasItem, p: Vector2, c: int) -> void:
	var w := Color(1, 1, 1, 0.85)
	match c % 9:
		0:
			Art.disc(ci, p, 7, w, Art.CLEAR, 0)
		1:
			Art.ring(ci, p, 8, w, 4)
		2:
			Art.line(ci, p + Vector2(-11, 0), p + Vector2(11, 0), w, 5)
		3:
			Art.line(ci, p + Vector2(-9, 0), p + Vector2(9, 0), w, 5)
			Art.line(ci, p + Vector2(0, -9), p + Vector2(0, 9), w, 5)
		4:
			Art.tri(ci, p + Vector2(0, -10), p + Vector2(10, 8), p + Vector2(-10, 8), w, Art.CLEAR, 0)
		5:
			Art.poly(ci, PackedVector2Array([p + Vector2(0, -11), p + Vector2(9, 0), p + Vector2(0, 11), p + Vector2(-9, 0)]), w, Art.CLEAR, 0)
		6:
			ci.draw_rect(Rect2(p - Vector2(7, 7), Vector2(14, 14)), w)
		7:
			Art.line(ci, p + Vector2(-8, -8), p + Vector2(8, 8), w, 5)
			Art.line(ci, p + Vector2(8, -8), p + Vector2(-8, 8), w, 5)
		8:
			Art.disc(ci, p + Vector2(-7, 0), 5, w, Art.CLEAR, 0)
			Art.disc(ci, p + Vector2(7, 0), 5, w, Art.CLEAR, 0)


static func samples() -> Array:
	return [
		# 10+: 3 colours, 2 empty tubes - 11 pours at best
		{"title": "分药水", "tubes": [[1, 0, 2, 0], [2, 1, 2, 0], [1, 0, 1, 2], [], []],
			"solution": [[0, 3], [0, 4], [0, 3], [1, 3], [1, 4], [0, 1], [2, 4], [2, 1], [2, 3], [1, 2], [1, 4]]},
		# 12-15: 5 colours, 2 empty tubes - 17 pours at best
		{"title": "五色药水", "tubes": [[4, 3, 1, 3], [2, 3, 1, 0], [1, 3, 4, 2], [4, 0, 2, 1], [0, 2, 0, 4], [], []],
			"solution": [[0, 5], [0, 6], [0, 5], [3, 6], [2, 3], [2, 0], [2, 5], [2, 6], [4, 0], [1, 4], [1, 6], [1, 5], [3, 1], [4, 3], [4, 1], [3, 4], [0, 3]]},
		# 10-12: 4 colours, no stored solution (the owl finds one by search) - 14 pours at best
		{"title": "四色药水", "tubes": [[1, 3, 1, 2], [1, 2, 1, 0], [3, 0, 2, 0], [3, 2, 0, 3], [], []]},
		# adult: 7 colours, only 2 empty tubes - 24 pours at best, easy to paint yourself into a corner
		{"title": "炼金师的七色药水", "tubes": [[5, 3, 1, 6], [6, 3, 6, 4], [0, 1, 3, 4], [5, 0, 2, 4], [1, 0, 2, 6], [1, 5, 5, 2], [4, 2, 3, 0], [], []],
			"solution": [[0, 7], [1, 8], [1, 7], [2, 8], [1, 2], [1, 7], [2, 1], [0, 2], [0, 1], [3, 8], [4, 7], [3, 4], [6, 3], [6, 1], [4, 6], [3, 4], [0, 3], [5, 0], [5, 3], [2, 5], [4, 2], [4, 5], [6, 0], [6, 8]]},
	]
