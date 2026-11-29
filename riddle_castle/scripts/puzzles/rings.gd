extends "res://scripts/puzzle_base.gd"
## Linked rings on a safe door. Every ring has a golden mark; the door opens when all the
## marks line up under the red pointer at the top. Each button turns several rings at
## once (clockwise only), so the rings cannot simply be set one by one.
## params:
##   count     rings, 2-4 (ring 0 is the innermost)
##   n         positions per ring, 4-8
##   start     how many steps clockwise from the top each ring's mark starts, e.g. [1, 0, 4]
##   links     one row per button: how many steps that button turns each ring,
##             e.g. [[1, 1, 0], [0, 1, 1], [0, 0, 1]]
##   symbols   optional: per ring, n short labels (text) printed on the segments, segment 0
##             being the golden mark; default: little shapes
##   title, help
## actions: ["btn", b]
## Presses add up in any order, so the minimum is the smallest press counts that solve
## the system modulo n (fewest_presses() finds it by breadth-first search).

const CENTER := Vector2(300, 336)
const HUB := 34.0
const RING_COLORS := [Color("f4a77a"), Color("8fd68f"), Color("8fb8f0"), Color("b9a3ea")]
const SHAPES := ["dot", "tri", "square", "diamond", "ring", "bar", "cross"]

var count := 3
var n := 6
var start: Array = []
var links: Array = []
var symbols: Array = []
var turned: Array = []          # total steps each ring has turned (offset = turned mod n)
var moves := 0
var _disp: Array = []
var _last_t := 0.0


func setup() -> void:
	count = clampi(int(params.get("count", 3)), 2, 4)
	n = clampi(int(params.get("n", 6)), 4, 8)
	start = params.get("start", [1, 0, 0])
	links = params.get("links", [[1, 1, 0], [0, 1, 1], [0, 0, 1]])
	symbols = params.get("symbols", [])
	title = params.get("title", "保险箱的转盘")
	help = params.get("help", "按钮会同时转动几个圈。让每一圈的金色记号都转到最上面的红箭头下！")
	size_px = Vector2(1040, 570)
	can_reset = true
	live = true
	reset()
	_disp = turned.map(func(v: int) -> float: return float(v))


func reset() -> void:
	turned = start.map(func(v: Variant) -> int: return int(v))
	moves = 0


func offsets() -> Array:
	return turned.map(func(v: int) -> int: return posmod(v, n))


func auto_steps() -> Array:
	var steps: Array = []
	for b in shortest(n, links, start):
		steps.append(["btn", int(b)])
	return steps


func act(action: Variant) -> void:
	if not (action is Array) or action[0] != "btn":
		return
	var b: int = action[1]
	for r in count:
		turned[r] += int(links[b][r])
	moves += 1
	Audio.sfx("gear", 0.9 + 0.08 * b)
	if not offsets().any(func(o: int) -> bool: return o != 0):
		Audio.sfx("unlock")
		finish()


static func _key(state: Array, base: int) -> int:
	var k := 0
	for v in state:
		k = k * base + posmod(int(v), base)
	return k


## Fewest presses (as button indices) from start to all marks on top; [] if impossible.
static func shortest(size: int, lk: Array, from: Array) -> Array:
	var s0: Array = from.map(func(v: Variant) -> int: return posmod(int(v), size))
	var goal := 0
	var prev := {_key(s0, size): null}
	var queue: Array = [s0]
	var head := 0
	while head < queue.size():
		var s: Array = queue[head]
		head += 1
		var key := _key(s, size)
		if key == goal:
			var path: Array = []
			while prev[key] != null:
				path.push_front(prev[key][1])
				key = prev[key][0]
			return path
		for b in lk.size():
			var nxt: Array = []
			for r in s.size():
				nxt.append(posmod(int(s[r]) + int(lk[b][r]), size))
			var nk := _key(nxt, size)
			if not prev.has(nk):
				prev[nk] = [key, b]
				queue.append(nxt)
	return []


static func fewest_presses(p: Dictionary) -> int:
	var path := shortest(int(p.get("n", 6)), p.get("links", []), p.get("start", []))
	return path.size() if not path.is_empty() else -1


# ---------------------------------------------------------------------- drawing

func _width() -> float:
	return [0.0, 0.0, 72.0, 54.0, 40.0][count]


func _shape(ci: CanvasItem, kind: String, c: Vector2, s: float, col: Color) -> void:
	match kind:
		"dot":
			Art.disc(ci, c, 6 * s, col, Art.CLEAR, 0)
		"tri":
			Art.tri(ci, c + Vector2(0, -8) * s, c + Vector2(7, 6) * s, c + Vector2(-7, 6) * s, col, Art.CLEAR, 0)
		"square":
			ci.draw_rect(Rect2(c - Vector2(6, 6) * s, Vector2(12, 12) * s), col)
		"diamond":
			Art.poly(ci, PackedVector2Array([c + Vector2(0, -8) * s, c + Vector2(7, 0) * s, c + Vector2(0, 8) * s, c + Vector2(-7, 0) * s]), col, Art.CLEAR, 0)
		"ring":
			Art.ring(ci, c, 6 * s, col, 3 * s)
		"bar":
			ci.draw_rect(Rect2(c - Vector2(8, 3) * s, Vector2(16, 6) * s), col)
		"cross":
			Art.line(ci, c + Vector2(-6, -6) * s, c + Vector2(6, 6) * s, col, 3 * s)
			Art.line(ci, c + Vector2(6, -6) * s, c + Vector2(-6, 6) * s, col, 3 * s)


func paint(ci: Control) -> void:
	var dt := clampf(t - _last_t, 0.0, 0.1)
	_last_t = t
	for r in count:
		_disp[r] = move_toward(float(_disp[r]), float(turned[r]), dt * 6.0)
	var w := _width()
	# door plate
	Art.disc(ci, CENTER, HUB + w * count + 18, Color("7d8796"), Art.INK, 4)
	for r in range(count - 1, -1, -1):
		var r_out := HUB + w * (r + 1)
		var r_in := HUB + w * r
		var base_a := -PI * 0.5 + float(_disp[r]) * TAU / n
		for k in n:
			var a0 := base_a + (k - 0.5) * TAU / n
			var a1 := base_a + (k + 0.5) * TAU / n
			var pts := PackedVector2Array()
			for j in 9:
				var a := lerpf(a0, a1, j / 8.0)
				pts.append(CENTER + Vector2(cos(a), sin(a)) * r_out)
			for j in 9:
				var a2 := lerpf(a1, a0, j / 8.0)
				pts.append(CENTER + Vector2(cos(a2), sin(a2)) * r_in)
			var fill: Color = RING_COLORS[r]
			if k == 0:
				fill = Art.GOLD
			elif k % 2 == 1:
				fill = fill.darkened(0.08)
			Art.poly(ci, pts, fill, Art.INK, 2)
			var mid := CENTER + Vector2(cos(base_a + k * TAU / n), sin(base_a + k * TAU / n)) * (r_in + r_out) * 0.5
			var s := clampf(w / 50.0, 0.8, 1.3)
			if not symbols.is_empty() and r < symbols.size() and k < Array(symbols[r]).size():
				Art.ctext(ci, mid, str(symbols[r][k]), int(22 * s), Art.INK)
			elif k == 0:
				Art.star(ci, mid, 11 * s, Art.WHITE, Art.INK, 2)
			else:
				_shape(ci, SHAPES[(k - 1 + r * 2) % SHAPES.size()], mid, s, Color(Art.INK, 0.7))
	Art.disc(ci, CENTER, HUB, Color("c9ced6"), Art.INK, 3)
	Art.disc(ci, CENTER, HUB * 0.4, Color("5a6070"), Art.INK, 2)
	# pointer
	var top := CENTER.y - HUB - w * count
	Art.tri(ci, Vector2(CENTER.x - 16, top - 26), Vector2(CENTER.x + 16, top - 26), Vector2(CENTER.x, top - 2), Art.RED, Art.INK, 3)
	# buttons
	for b in links.size():
		var col := b % 2
		var row := b / 2
		var rect := Rect2(612 + col * 206, 140 + row * 118, 188, 100)
		Art.slab(ci, rect, Art.CREAM, 18)
		var ic := rect.position + Vector2(52, 50)
		for r in count:
			var steps := int(links[b][r])
			var rad := 12.0 + r * 9.0
			if steps > 0:
				Art.ring(ci, ic, rad, RING_COLORS[r].darkened(0.25), 6)
			else:
				Art.ring(ci, ic, rad, Color(Art.INK, 0.18), 2)
		var y0 := rect.position.y + 50 - (count - 1) * 11.0
		var shown := 0
		for r in count:
			var steps2 := int(links[b][r])
			if steps2 <= 0:
				continue
			var cy := y0 + shown * 22.0
			Art.disc(ci, Vector2(rect.position.x + 112, cy), 8, RING_COLORS[r].darkened(0.25), Art.INK, 2)
			Art.text(ci, Vector2(rect.position.x + 126, cy), "+%d" % steps2, 20, Art.INK)
			shown += 1
		zone(rect.grow(4), ["btn", b])
	var info_y := 140.0 + ceili(links.size() / 2.0) * 118.0 + 20.0
	Art.ctext(ci, Vector2(818, info_y + 10), "已经按了 %d 下" % moves, 26, Art.INK)
	Art.para(ci, Rect2(612, info_y + 40, 394, 90), "按钮上的小圆圈表示它会转动哪几圈，“+2”就是转两格。每次都是顺时针转。", 20, Color("7a6a8c"))


static func check_params(p: Dictionary) -> Array:
	var errors: Array = []
	var c := int(p.get("count", 3))
	var size := int(p.get("n", 6))
	var s0: Array = p.get("start", [])
	var lk: Array = p.get("links", [])
	if c < 2 or c > 4:
		errors.append("count must be 2-4")
	if size < 4 or size > 8:
		errors.append("n must be 4-8")
	if s0.size() != c:
		errors.append("start needs one offset per ring")
	if lk.is_empty() or lk.size() > 4:
		errors.append("1-4 buttons please")
	for row: Array in lk:
		if row.size() != c:
			errors.append("each button needs one step count per ring")
		elif not row.any(func(v: Variant) -> bool: return posmod(int(v), size) != 0):
			errors.append("a button that turns nothing")
	if p.has("symbols"):
		for r in Array(p.symbols).size():
			if Array(p.symbols[r]).size() != size:
				errors.append("ring %d needs %d symbols" % [r, size])
	if not errors.is_empty():
		return errors
	if not s0.any(func(v: Variant) -> bool: return posmod(int(v), size) != 0):
		errors.append("the marks already line up at the start")
	elif shortest(size, lk, s0).is_empty():
		errors.append("the marks can never all line up from this start")
	return errors


static func samples() -> Array:
	return [
		{"count": 3, "n": 6, "start": [1, 0, 4], "links": [[1, 1, 0], [0, 1, 1], [0, 0, 1]]},
		{"count": 4, "n": 6, "start": [1, 0, 4, 1], "links": [[1, 1, 0, 0], [0, 1, 1, 0], [0, 0, 1, 1], [1, 1, 1, 0]]},
		{"count": 4, "n": 8, "start": [1, 4, 3, 1], "links": [[1, 2, 0, 1], [0, 1, 3, 0], [2, 0, 1, 1], [1, 1, 0, 3]], "title": "大师的转盘锁"},
		{"count": 3, "n": 8, "start": [3, 6, 1], "links": [[1, 1, 0], [0, 1, 1], [1, 0, 1]],
			"symbols": [["7", "1", "2", "3", "4", "5", "6", "8"], ["A", "B", "C", "D", "E", "F", "G", "H"], ["0", "1", "2", "3", "4", "5", "6", "7"]]},
	]
