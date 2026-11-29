extends "res://scripts/puzzle_base.gd"
## Code-breaking safe: a few earlier attempts are shown with their feedback lamps, and the
## player works out the secret code from them. Every own attempt is answered with lamps
## too, so careful reasoning wins long before blind guessing would.
## Feedback: a filled lamp = a right symbol in the right place; a ring = a right symbol in
## the wrong place (each symbol of the code counts once).
## params:
##   length     3-5 symbols
##   symbols    how many different symbols may be used: digits 0..symbols-1 (up to 10)
##   distinct   true: the code never repeats a symbol
##   rows       given clue rows: [[[symbols...], right_place, wrong_place], ...]
##   secret     [symbols...]  (check_params proves it is the only code fitting the rows)
##   style      "digits" (default) or "gems" (coloured jewels instead of digits)
##   title, help
## actions: ["up", i], ["down", i] turn dial i, "try" tests the dials

const GEM_COLORS := [Color("ef5b5b"), Color("ff9f43"), Color("ffd23c"), Color("5cc46b"), Color("3fc9d6"),
	Color("4d6fe8"), Color("9a6fd6"), Color("ff8fab"), Color("f4f1ea"), Color("4a4458")]
const ROW_H := 54.0
const HISTORY := 3

var length := 3
var symbols := 10
var distinct := true
var rows: Array = []
var secret: Array = []
var gems := false
var dials: Array = []
var tries: Array = []                # the player's own attempts: [[symbols], right, wrong]
var _misses := 0


func setup() -> void:
	length = clampi(int(params.get("length", 3)), 2, 5)
	symbols = clampi(int(params.get("symbols", 10)), 2, 10)
	distinct = bool(params.get("distinct", true))
	rows = params.get("rows", [])
	secret = params.get("secret", [])
	gems = str(params.get("style", "digits")) == "gems"
	title = params.get("title", "宝石保险箱" if gems else "猜密码保险箱")
	var what := "颜色" if gems else "数字"
	help = params.get("help", "根据线索推理出密码。实心灯：%s和位置都对；空心灯：有这个%s，但位置不对" % [what, what])
	size_px = Vector2(1000, 566)
	reset()


func reset() -> void:
	dials.clear()
	for i in length:
		dials.append(0)
	tries.clear()


func auto_steps() -> Array:
	var steps: Array = []
	for i in length:
		var s := int(secret[i])
		if s <= symbols - s:
			for k in s:
				steps.append(["up", i])
		else:
			for k in symbols - s:
				steps.append(["down", i])
	steps.append("try")
	return steps


func act(action: Variant) -> void:
	if action is Array and (action[0] == "up" or action[0] == "down"):
		var i := int(action[1])
		dials[i] = posmod(int(dials[i]) + (1 if action[0] == "up" else -1), symbols)
		Audio.sfx("dial", 1.0 + 0.04 * int(dials[i]))
	elif action == "try":
		if distinct and _has_repeat(dials):
			say("这把锁的密码里，%s都不一样哦。" % ("颜色" if gems else "数字"), "think")
			return
		if dials == secret:
			Audio.sfx("unlock")
			finish()
			return
		var f := feedback(dials, secret)
		tries.append([dials.duplicate(), f[0], f[1]])
		_misses += 1
		if _misses % 3 == 0:
			wrong("不对。把每一条线索都对照一遍：哪些%s肯定没有？" % ("颜色" if gems else "数字"))
		else:
			wrong()


static func _has_repeat(code: Array) -> bool:
	var seen := {}
	for v in code:
		if seen.has(int(v)):
			return true
		seen[int(v)] = true
	return false


## [right symbol right place, right symbol wrong place] of guess g against code s.
static func feedback(g: Array, s: Array) -> Array:
	var right := 0
	var count_g := {}
	var count_s := {}
	for i in g.size():
		if int(g[i]) == int(s[i]):
			right += 1
		count_g[int(g[i])] = int(count_g.get(int(g[i]), 0)) + 1
		count_s[int(s[i])] = int(count_s.get(int(s[i]), 0)) + 1
	var common := 0
	for k in count_g:
		common += mini(int(count_g[k]), int(count_s.get(k, 0)))
	return [right, common - right]


# ----------------------------------------------------------------------- drawing

func _symbol(ci: CanvasItem, c: Vector2, v: int, s: float) -> void:
	if gems:
		var col: Color = GEM_COLORS[v % GEM_COLORS.size()]
		var pts := PackedVector2Array([c + Vector2(-16, -8) * s, c + Vector2(-8, -17) * s, c + Vector2(8, -17) * s,
			c + Vector2(16, -8) * s, c + Vector2(0, 18) * s])
		Art.poly(ci, pts, col, Art.INK, 2.5)
		Art.line(ci, c + Vector2(-16, -8) * s, c + Vector2(16, -8) * s, col.darkened(0.3), 2)
		Art.tri(ci, c + Vector2(-8, -15) * s, c + Vector2(-2, -15) * s, c + Vector2(-9, -9) * s, Color(1, 1, 1, 0.7), Art.CLEAR, 0)
	else:
		Art.box(ci, Rect2(c - Vector2(21, 24) * s, Vector2(42, 48) * s), Art.WHITE, 8, Art.INK, 2.5)
		Art.ctext(ci, c, str(v), int(34 * s), Art.INK)


func _lamps(ci: CanvasItem, p: Vector2, right: int, wrong_place: int) -> void:
	var per_row := length if length <= 3 else ceili(length / 2.0)
	var top := 0.0 if length <= 3 else -8.0
	var k := 0
	for i in length:
		var c := p + Vector2((k % per_row) * 22, top + (k / per_row) * 20 + (10.0 if length <= 3 else 0.0))
		if i < right:
			Art.disc(ci, c, 8, Art.GREEN, Art.INK, 2)
		elif i < right + wrong_place:
			Art.disc(ci, c, 8, Art.WHITE, Art.ORANGE.darkened(0.15), 3)
		else:
			Art.disc(ci, c, 4, Color("cfc6b4"), Art.CLEAR, 0)
		k += 1


func _code_row(ci: CanvasItem, origin: Vector2, code: Array, right: int, wrong_place: int, s := 1.0) -> void:
	for i in code.size():
		_symbol(ci, origin + Vector2(i * 52 * s, 0), int(code[i]), s)
	_lamps(ci, origin + Vector2(code.size() * 52 * s + 2, -10 * s), right, wrong_place)


func paint(ci: Control) -> void:
	# clue rows
	var left := Rect2(30, 114, 470, 420)
	Art.box(ci, left, Color("fffaf0"), 18, Art.INK, 3)
	Art.text(ci, left.position + Vector2(20, 26), "线索", 26, Art.RED.darkened(0.2))
	var row_h := minf(ROW_H, 300.0 / maxf(1.0, rows.size()))
	for r in rows.size():
		var y := left.position.y + 76 + r * row_h
		Art.text(ci, Vector2(left.position.x + 20, y), "%d." % (r + 1), 24, Color("8a7a9c"))
		var data: Array = rows[r]
		_code_row(ci, Vector2(left.position.x + 84, y), data[0], int(data[1]), int(data[2]), minf(1.0, row_h / ROW_H))
	# legend
	var ly := left.end.y - 56
	Art.line(ci, Vector2(left.position.x + 16, ly - 18), Vector2(left.end.x - 16, ly - 18), Color("e2d8c4"), 2)
	var what := "颜色" if gems else "数字"
	Art.disc(ci, Vector2(left.position.x + 30, ly + 4), 8, Art.GREEN, Art.INK, 2)
	Art.text(ci, Vector2(left.position.x + 46, ly + 4), "%s对，位置也对" % what, 20, Color("5a4f6a"))
	Art.disc(ci, Vector2(left.position.x + 30, ly + 32), 8, Art.WHITE, Art.ORANGE.darkened(0.15), 3)
	Art.text(ci, Vector2(left.position.x + 46, ly + 32), "有这个%s，可是位置不对" % what, 20, Color("5a4f6a"))
	if distinct:
		Art.text(ci, Vector2(left.position.x + 290, ly + 4), "密码里%s不重复" % what, 20, Color("8a7a9c"))
	# the safe's dials
	var right := Rect2(530, 114, 440, 420)
	Art.box(ci, right, Color("7d8796"), 22, Art.INK, 4)
	Art.box(ci, right.grow(-12), Color("8f99a8"), 16, Color(Art.INK, 0.5), 2)
	var dw := 70.0
	var gap := 14.0
	var total := length * dw + (length - 1) * gap
	var x0 := right.get_center().x - total * 0.5
	for i in length:
		var x := x0 + i * (dw + gap)
		var up := Rect2(x + 8, 136, dw - 16, 40)
		Art.slab(ci, up, Art.CREAM, 12, 4)
		Art.tri(ci, up.get_center() + Vector2(-12, 7), up.get_center() + Vector2(12, 7), up.get_center() + Vector2(0, -9), Art.INK, Art.CLEAR, 0)
		zone(up.grow(6), ["up", i])
		var win := Rect2(x, 186, dw, 78)
		Art.box(ci, win, Color("fbf6ea"), 12, Art.INK, 3)
		_symbol(ci, win.get_center(), int(dials[i]), 1.2)
		var down := Rect2(x + 8, 274, dw - 16, 40)
		Art.slab(ci, down, Art.CREAM, 12, 4)
		Art.tri(ci, down.get_center() + Vector2(-12, -7), down.get_center() + Vector2(12, -7), down.get_center() + Vector2(0, 9), Art.INK, Art.CLEAR, 0)
		zone(down.grow(6), ["down", i])
	button(ci, Rect2(right.get_center().x - 100, 330, 200, 60), "试一试", "try", Art.GREEN, 30)
	# the player's own attempts
	var hist := Rect2(right.position.x + 20, 404, right.size.x - 40, 118)
	Art.box(ci, hist, Color(0, 0, 0, 0.12), 12)
	if tries.is_empty():
		Art.ctext(ci, hist.get_center(), "你试过的密码会显示在这里", 20, Color(1, 1, 1, 0.8))
	else:
		var shown := tries.slice(maxi(0, tries.size() - HISTORY))
		for k in shown.size():
			var tr: Array = shown[k]
			var y := hist.position.y + 22 + k * 37
			Art.text(ci, Vector2(hist.position.x + 10, y), "第%d次" % (tries.size() - shown.size() + k + 1), 18, Color(1, 1, 1, 0.85))
			_code_row(ci, Vector2(hist.position.x + 92, y), tr[0], int(tr[1]), int(tr[2]), 0.68)


static func check_params(p: Dictionary) -> Array:
	var errors: Array = []
	var size := int(p.get("length", 3))
	var syms := int(p.get("symbols", 10))
	var dist := bool(p.get("distinct", true))
	var sec: Array = p.get("secret", [])
	var given: Array = p.get("rows", [])
	if size < 2 or size > 5:
		errors.append("length must be 2-5")
	if syms < 2 or syms > 10 or (dist and syms < size):
		errors.append("symbols must be 2-10 (and at least length when distinct)")
	if sec.size() != size:
		errors.append("secret must have %d symbols" % size)
		return errors
	for v in sec:
		if int(v) < 0 or int(v) >= syms:
			errors.append("secret uses symbol %d, only 0-%d exist" % [v, syms - 1])
	if dist and _has_repeat(sec):
		errors.append("secret repeats a symbol but distinct is true")
	for r: Array in given:
		var g: Array = r[0]
		if g.size() != size:
			errors.append("clue %s has the wrong length" % str(g))
			continue
		var f := feedback(g, sec)
		if f[0] != int(r[1]) or f[1] != int(r[2]):
			errors.append("clue %s should show %d right + %d misplaced, not %d + %d" % [str(g), f[0], f[1], r[1], r[2]])
		if g == sec:
			errors.append("a clue row is the secret itself")
	if not errors.is_empty():
		return errors
	if pow(syms, size) > 200000:
		errors.append("too many possible codes to check")
		return errors
	# count every code that fits all clue rows
	var fits := 0
	var code: Array = []
	code.resize(size)
	code.fill(0)
	while true:
		if not (dist and _has_repeat(code)):
			var ok := true
			for r: Array in given:
				var f2 := feedback(r[0], code)
				if f2[0] != int(r[1]) or f2[1] != int(r[2]):
					ok = false
					break
			if ok:
				fits += 1
		var k := size - 1
		while k >= 0:
			code[k] = int(code[k]) + 1
			if int(code[k]) < syms:
				break
			code[k] = 0
			k -= 1
		if k < 0:
			break
	if fits != 1:
		errors.append("%d codes fit the clues, there must be exactly one" % fits)
	return errors


static func samples() -> Array:
	return [
		# 0. three different digits, four clue rows (age 10+)
		{"length": 3, "symbols": 10, "distinct": true, "secret": [0, 8, 2],
			"rows": [[[1, 3, 7], 0, 0], [[5, 1, 2], 1, 0], [[9, 4, 6], 0, 0], [[8, 5, 4], 0, 1]]},
		# 1. four different digits, five rows of "one right" feedback (15+)
		{"length": 4, "symbols": 10, "distinct": true, "secret": [4, 1, 3, 9],
			"rows": [[[5, 8, 3, 6], 1, 0], [[0, 5, 2, 9], 1, 0], [[7, 5, 0, 9], 1, 0], [[4, 0, 5, 6], 1, 0], [[0, 8, 5, 6], 0, 0]]},
		# 2. four jewels out of six colours, repeats allowed (adult)
		{"length": 4, "symbols": 6, "distinct": false, "style": "gems", "secret": [3, 0, 2, 3],
			"rows": [[[1, 2, 3, 2], 0, 2], [[0, 2, 4, 2], 0, 2], [[0, 4, 0, 4], 0, 1], [[0, 5, 2, 0], 1, 1], [[3, 2, 4, 4], 1, 1]]},
	]
