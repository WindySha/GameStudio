extends "res://scripts/puzzle_base.gd"
## Matchstick equations: move exactly the given number of matches so the sum is true.
## Digits are seven-segment (1 is the two right-hand sticks, 6 and 9 have their top and
## bottom bars, 7 is the top bar and the two right sticks). Each of the two signs is built
## from up to four sticks: "+" is a middle bar and an upright, "-" the middle bar alone,
## "=" an upper and a lower bar - so sticks may also be moved into or out of the signs,
## as long as the result still reads "number sign number sign number" with exactly one "=".
## params:
##   equation   e.g. "5+7=2" (numbers of 1-2 digits, signs + - =)
##   moves      how many matches must be moved: 1 or 2
##   answers    every true equation reachable by moving exactly that many matches;
##              check_params proves the list is complete, so the first is the demo's answer
##   title, help
## A move = tap a match to lift it, then tap an empty dashed place to put it down.
## actions: ["slot", index] (lifts the match there, or puts the lifted one down there),
##          "reset_all" (the big "重来" button)

const L := 60.0                      # length of one stick
const DIGIT_W := 76.0
const SIGN_W := 96.0
const GAP := 12.0
const ORDER := "abcdefg"
const SEGMENTS := {0: "abcdef", 1: "bc", 2: "abdeg", 3: "abcdg", 4: "bcfg", 5: "acdfg", 6: "acdefg", 7: "abc", 8: "abcdefg", 9: "abcdfg"}
const SIGN_ORDER := "mvud"           # middle bar, upright, upper bar, lower bar
const SIGN_STICKS := {"+": "mv", "-": "m", "=": "ud"}
const WOOD := Color("f2c97d")
const HEAD := Color("d9443a")

var equation := "5+7=2"
var need := 1
var answers: Array = []
var kinds: Array = []                # per glyph: "d" or "s"
var start: Array = []                # sticks present at the start, per slot
var sticks: Array = []
var sel := -1
var _slots: Array = []               # per slot: [from, to] in panel coordinates


func setup() -> void:
	equation = str(params.get("equation", "5+7=2"))
	need = clampi(int(params.get("moves", 1)), 1, 3)
	answers = params.get("answers", [])
	kinds = glyph_kinds(equation)
	start = to_state(equation)
	title = params.get("title", "移动火柴")
	help = params.get("help", "只能移动 %d 根火柴，让等式成立。点火柴拿起来，再点空位放下" % need)
	size_px = Vector2(1000, 560)
	can_reset = true
	_place_slots()
	reset()


func reset() -> void:
	sticks = start.duplicate()
	sel = -1


func auto_steps() -> Array:
	var steps: Array = []
	if answers.is_empty():
		return steps
	var goal := to_state(str(answers[0]))
	var taken: Array = []
	var put: Array = []
	for i in start.size():
		if start[i] and not goal[i]:
			taken.append(i)
		elif goal[i] and not start[i]:
			put.append(i)
	for k in mini(taken.size(), put.size()):
		steps.append(["slot", taken[k]])
		steps.append(["slot", put[k]])
	return steps


func act(action: Variant) -> void:
	if action is String and action == "reset_all":
		reset()
		Audio.sfx("tap")
		return
	if not (action is Array) or action[0] != "slot":
		return
	var i := int(action[1])
	if sticks[i]:
		sel = -1 if sel == i else i
		Audio.sfx("tap", 1.2)
		return
	if sel < 0:
		say("先点一根火柴把它拿起来，再点一个空位放下。", "think")
		return
	sticks[sel] = false
	sticks[i] = true
	sel = -1
	Audio.sfx("move")
	var used := moved()
	if used == need and is_true(decode(kinds, sticks)):
		finish()
	elif used > need:
		say("移动的火柴太多啦！只能动 %d 根。把火柴放回原处，或者点左上角重来。" % need, "think")
	elif used == need:
		wrong("等式还不成立。再想想别的移法！")


## Matches that have left their starting place.
func moved() -> int:
	var n := 0
	for i in start.size():
		if start[i] and not sticks[i]:
			n += 1
	return n


# ------------------------------------------------------------------ the rules

static func glyph_kinds(eq: String) -> Array:
	var out: Array = []
	for ch in eq:
		out.append("d" if ch >= "0" and ch <= "9" else "s")
	return out


## Stick presence per slot (7 per digit, 4 per sign).
static func to_state(eq: String) -> Array:
	var st: Array = []
	for ch in eq:
		if ch >= "0" and ch <= "9":
			var seg: String = SEGMENTS[int(ch)]
			for c in ORDER:
				st.append(seg.contains(c))
		else:
			var on: String = SIGN_STICKS.get(ch, "")
			for c in SIGN_ORDER:
				st.append(on.contains(c))
	return st


## The equation the sticks spell, or "" if some glyph is not a digit or a sign.
static func decode(glyphs: Array, st: Array) -> String:
	var out := ""
	var i := 0
	for kind in glyphs:
		var on := ""
		if kind == "d":
			for k in 7:
				if st[i + k]:
					on += ORDER[k]
			i += 7
			var found := -1
			for d in 10:
				if SEGMENTS[d] == on:
					found = d
					break
			if found < 0:
				return ""
			out += str(found)
		else:
			for k in 4:
				if st[i + k]:
					on += SIGN_ORDER[k]
			i += 4
			var sign := ""
			for s in SIGN_STICKS:
				if SIGN_STICKS[s] == on:
					sign = s
			if sign == "":
				return ""
			out += sign
	return out


## "number sign number sign number" with exactly one "=", and both sides equal.
static func is_true(eq: String) -> bool:
	if eq == "" or eq.count("=") != 1:
		return false
	var sides := eq.split("=")
	var left: Variant = _value(sides[0])
	var right: Variant = _value(sides[1])
	return left != null and right != null and int(left) == int(right)


static func _value(expr: String) -> Variant:
	if expr == "":
		return null
	var total := 0
	var num := ""
	var sign := 1
	for ch in expr + "+":
		if ch >= "0" and ch <= "9":
			num += ch
		else:
			if num == "":
				return null
			total += sign * int(num)
			num = ""
			sign = 1 if ch == "+" else -1
	return total


## Every true equation reachable by moving exactly k matches.
static func solutions(eq: String, k: int) -> Array:
	var glyphs := glyph_kinds(eq)
	var st := to_state(eq)
	var on: Array = []
	var off: Array = []
	for i in st.size():
		if st[i]:
			on.append(i)
		else:
			off.append(i)
	var found := {}
	for taken in _combos(on, k):
		for put in _combos(off, k):
			var s2 := st.duplicate()
			for i in taken:
				s2[i] = false
			for i in put:
				s2[i] = true
			var text := decode(glyphs, s2)
			if is_true(text):
				found[text] = true
	var out := found.keys()
	out.sort()
	return out


static func _combos(items: Array, k: int) -> Array:
	var out: Array = []
	if k == 1:
		for a in items:
			out.append([a])
	elif k == 2:
		for i in items.size():
			for j in range(i + 1, items.size()):
				out.append([items[i], items[j]])
	elif k == 3:
		for i in items.size():
			for j in range(i + 1, items.size()):
				for m in range(j + 1, items.size()):
					out.append([items[i], items[j], items[m]])
	return out


# ---------------------------------------------------------------------- drawing

func _place_slots() -> void:
	_slots.clear()
	var total := 0.0
	for kind in kinds:
		total += (DIGIT_W if kind == "d" else SIGN_W) + GAP
	total -= GAP
	var x := (size_px.x - total) * 0.5
	var top := 168.0
	for kind in kinds:
		if kind == "d":
			var tl := Vector2(x + 8, top)
			var tr := tl + Vector2(L, 0)
			var ml := tl + Vector2(0, L)
			var mr := tl + Vector2(L, L)
			var bl := tl + Vector2(0, L * 2)
			var br := tl + Vector2(L, L * 2)
			for seg in [[tl, tr], [tr, mr], [mr, br], [bl, br], [ml, bl], [tl, ml], [ml, mr]]:
				_slots.append(seg)
			x += DIGIT_W + GAP
		else:
			var c := Vector2(x + SIGN_W * 0.5, top + L)
			var half := 30.0
			_slots.append([c + Vector2(-half, 0), c + Vector2(half, 0)])
			_slots.append([c + Vector2(0, -half), c + Vector2(0, half)])
			_slots.append([c + Vector2(-half, -26), c + Vector2(half, -26)])
			_slots.append([c + Vector2(-half, 26), c + Vector2(half, 26)])
			x += SIGN_W + GAP


func _slot_zone(i: int) -> Rect2:
	var a: Vector2 = _slots[i][0]
	var b: Vector2 = _slots[i][1]
	var in_sign := _is_sign_slot(i)
	var thick := 24.0 if in_sign else 32.0
	var inset := 2.0 if in_sign else 8.0
	if is_equal_approx(a.y, b.y):
		return Rect2(a.x + inset, a.y - thick * 0.5, b.x - a.x - inset * 2, thick)
	return Rect2(a.x - thick * 0.5, a.y + inset, thick, b.y - a.y - inset * 2)


func _is_sign_slot(i: int) -> bool:
	var at := 0
	for kind in kinds:
		var n := 7 if kind == "d" else 4
		if i < at + n:
			return kind == "s"
		at += n
	return false


func _draw_stick(ci: CanvasItem, a: Vector2, b: Vector2, lifted: bool) -> void:
	var d := (b - a).normalized()
	var p := a + d * 4.0
	var q := b - d * 4.0
	if lifted:
		p += Vector2(0, -8)
		q += Vector2(0, -8)
		Art.glow(ci, (p + q) * 0.5, 46, Color(Art.GOLD, 0.7))
		Art.line(ci, p + Vector2(3, 13), q + Vector2(3, 13), Color(0, 0, 0, 0.2), 10)
		Art.line(ci, p, q, Art.GOLD, 20)
	Art.line(ci, p, q, Art.INK, 12)
	Art.line(ci, p, q, WOOD, 7)
	Art.oval(ci, q - d * 3.0, 7.5 if is_equal_approx(a.y, b.y) else 6.5, 6.5 if is_equal_approx(a.y, b.y) else 7.5, HEAD, Art.INK, 2)


func paint(ci: Control) -> void:
	var board := Rect2(40, 120, size_px.x - 80, 236)
	Art.box(ci, board, Color("3b2f2a"), 22, Art.INK, 4)
	for i in _slots.size():
		var a: Vector2 = _slots[i][0]
		var b: Vector2 = _slots[i][1]
		zone(_slot_zone(i), ["slot", i])
		if sticks[i]:
			continue
		# empty place: a faint dashed groove
		var col := Color(1, 1, 1, 0.45 if sel >= 0 else 0.16)
		var d := (b - a)
		var steps := 6
		for k in steps:
			if k % 2 == 0:
				Art.line(ci, a + d * (float(k) / steps) + d.normalized() * 4, a + d * (float(k + 1) / steps), col, 3)
	for i in _slots.size():
		if sticks[i] and i != sel:
			_draw_stick(ci, _slots[i][0], _slots[i][1], false)
	if sel >= 0:
		_draw_stick(ci, _slots[sel][0], _slots[sel][1], true)
	# status
	var used := moved()
	var line := "已移动 %d / 需要 %d 根" % [used, need]
	Art.ctext(ci, Vector2(size_px.x * 0.5, 392), line, 30, Art.RED if used > need else Art.INK)
	var hint := "点一根火柴把它拿起来" if sel < 0 else "现在点一个空位，把火柴放下"
	Art.ctext(ci, Vector2(size_px.x * 0.5, 434), hint, 24, Color("8a7a9c"))
	button(ci, Rect2(size_px.x * 0.5 - 100, 466, 200, 64), "重来", "reset_all", Art.CREAM, 28)


static func check_params(p: Dictionary) -> Array:
	var errors: Array = []
	var eq := str(p.get("equation", ""))
	var k := int(p.get("moves", 1))
	var given: Array = p.get("answers", [])
	if eq == "":
		return ["matches: no equation"]
	for ch in eq:
		if not ((ch >= "0" and ch <= "9") or ch in ["+", "-", "="]):
			return ["matches: '%s' is not a digit or + - =" % ch]
	var kinds_eq := glyph_kinds(eq)
	if kinds_eq.count("s") != 2:
		errors.append("matches: the equation needs exactly two signs (like 5+7=2)")
	if decode(kinds_eq, to_state(eq)) != eq:
		errors.append("matches: '%s' does not read back the same" % eq)
	if is_true(eq):
		errors.append("matches: the starting equation is already true")
	if k < 1 or k > 2:
		errors.append("matches: moves must be 1 or 2")
		return errors
	for a in given:
		if glyph_kinds(str(a)) != kinds_eq:
			errors.append("matches: answer '%s' does not have the same shape as the equation" % a)
	var found := solutions(eq, k)
	var want: Array = given.map(func(a: Variant) -> String: return str(a))
	want.sort()
	if found != want:
		errors.append("matches: moving %d gives %s, the answers say %s" % [k, str(found), str(want)])
	for fewer in range(1, k):
		var early := solutions(eq, fewer)
		if not early.is_empty():
			errors.append("matches: moving only %d already gives %s" % [fewer, str(early)])
	return errors


static func samples() -> Array:
	return [
		# 10+: one match, one digit and the sign change together
		{"equation": "5+7=2", "moves": 1, "answers": ["9-7=2"]},
		# 12+: one match, two-digit numbers; the sign and the last digit both change
		{"equation": "18-1=18", "moves": 1, "answers": ["18+1=19"], "title": "移动一根火柴"},
		# 15+ / adults: two matches, all four glyphs change (and no one-match answer exists)
		{"equation": "7-6=8", "moves": 2, "answers": ["1+8=9"], "title": "移动两根火柴"},
	]
