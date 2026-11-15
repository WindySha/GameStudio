extends "res://scripts/puzzle_base.gd"
## Balance scale: put one potion on the left pan and weights on the right pan until the
## beam is level. The puzzle never prints a sum - adding the weights is the player's job.
## It is finished when all three potions have been balanced once.
## params:
##   has4        bool, is the 4 g weight available (otherwise only 1 g and 2 g)
##   done        Array of bottle ids balanced on an earlier visit
##   on_balance  Callable(id: String), called when a bottle is balanced for the first time
## actions: ["bottle", id] (put on / take off the left pan), ["w", grams] (toggle a weight)

const BOTTLES := {"red": 5, "green": 7, "blue": 3}
const ORDER := ["red", "green", "blue"]
const NAMES := {"red": "红色药水", "green": "绿色药水", "blue": "蓝色药水"}
const COLORS := {"red": Color("ef5b5b"), "green": Color("5cc46b"), "blue": Color("4d8fe8")}
## The only set of weights that balances each bottle.
const COMBOS := {"red": [1, 4], "green": [1, 2, 4], "blue": [1, 2]}
const ALL_WEIGHTS := [1, 2, 4]
const TILT := 0.15

var has4 := true
var bottle := ""
var on_pan := {}                    # grams -> true while that weight is on the right pan
var balanced: Array = []
var _angle := 0.0
var _on_balance: Callable
var _told_missing := false


func setup() -> void:
	has4 = bool(params.get("has4", true))
	balanced = Array(params.get("done", [])).duplicate()
	_on_balance = params.get("on_balance", Callable())
	title = "天平"
	help = "左边放一瓶药水，右边放砝码，让天平变平"
	size_px = Vector2(1000, 560)
	live = true
	reset()


func reset() -> void:
	bottle = ""
	on_pan.clear()


func auto_steps() -> Array:
	return [["bottle", "red"], ["w", 1], ["w", 4], ["bottle", "green"], ["w", 2], ["bottle", "blue"], ["w", 4]]


func weights() -> Array:
	return ALL_WEIGHTS if has4 else [1, 2]


func right_sum() -> int:
	var total := 0
	for g in ALL_WEIGHTS:
		if on_pan.get(g, false):
			total += int(g)
	return total


## Positive = the potion side is heavier.
func diff() -> int:
	var left: int = BOTTLES[bottle] if bottle != "" else 0
	return left - right_sum()


func act(action: Variant) -> void:
	var a: Array = action
	if a[0] == "bottle":
		var id: String = a[1]
		bottle = "" if bottle == id else id
		Audio.sfx("move")
	else:
		var g: int = a[1]
		if not weights().has(g):
			return
		on_pan[g] = not bool(on_pan.get(g, false))
		Audio.sfx("move", 1.3)
	if bottle == "":
		return
	var d := diff()
	if d == 0:
		if not balanced.has(bottle):
			balanced.append(bottle)
			Audio.sfx("star")
			if _on_balance.is_valid():
				_on_balance.call(bottle)
			if balanced.size() >= ORDER.size():
				finish()
			else:
				say("天平平了！%s称好了。把右边砝码上的数加起来，就是它的重量。再称别的药水吧。" % NAMES[bottle], "happy")
	elif d > 0 and not has4 and right_sum() == 3 and not _told_missing:
		_told_missing = true
		say("1 克和 2 克都放上去了，还是药水重。看来少了一个更重的砝码，在实验室里找找吧！", "think")


func _process(delta: float) -> void:
	super(delta)
	var target := 0.0
	if bottle != "" or right_sum() > 0:
		target = TILT * signf(float(diff()))
	_angle = lerpf(_angle, target, minf(1.0, delta * 9.0))


func paint(ci: Control) -> void:
	var brass := Color("e8ac3a")
	var pivot := Vector2(350, 226)
	var arm := 200.0
	var left_end := pivot + Vector2(-arm * cos(_angle), arm * sin(_angle))
	var right_end := pivot + Vector2(arm * cos(_angle), -arm * sin(_angle))
	var level := bottle != "" and diff() == 0

	# status line
	var status := "先选一瓶药水，放到左边的盘子上"
	var status_col := Color("7a6a8c")
	if bottle != "":
		if level:
			status = "平衡了！"
			status_col = Art.GREEN.darkened(0.25)
		elif diff() > 0:
			status = "药水这边重"
		else:
			status = "砝码这边重"
	Art.ctext(ci, Vector2(350, 136), status, 38 if level else 28, status_col)

	# stand
	Art.box(ci, Rect2(250, 476, 200, 26), brass.darkened(0.2), 10, Art.INK, 3)
	Art.box(ci, Rect2(339, 226, 22, 254), brass, 6, Art.INK, 3)
	# pans hang from the beam ends
	for side in [-1, 1]:
		var e: Vector2 = left_end if side < 0 else right_end
		var pan := e + Vector2(0, 150)
		Art.line(ci, e, pan + Vector2(-78, 0), Art.INK, 3)
		Art.line(ci, e, pan + Vector2(78, 0), Art.INK, 3)
		if level:
			Art.glow(ci, pan + Vector2(0, -40), 120, Color(Art.GREEN, 0.28))
		Art.poly(ci, PackedVector2Array([pan + Vector2(-90, 0), pan + Vector2(90, 0), pan + Vector2(62, 24), pan + Vector2(-62, 24)]), Color("c9ced6"))
		if side < 0:
			if bottle != "":
				var col: Color = COLORS[bottle]
				draw_bottle(ci, pan, 1.0, col)
				zone(Rect2(pan + Vector2(-50, -120), Vector2(100, 124)), ["bottle", bottle])
		else:
			var slot := 0
			for g in ALL_WEIGHTS:
				if on_pan.get(g, false):
					var wp := pan + Vector2(-56 + slot * 56, 0)
					draw_weight(ci, wp, 1.0, g)
					zone(Rect2(wp + Vector2(-28, -62), Vector2(56, 66)), ["w", g])
				slot += 1
	Art.line(ci, left_end, right_end, Art.INK, 18)
	Art.line(ci, left_end, right_end, brass, 11)
	Art.disc(ci, left_end, 8, brass, Art.INK, 3)
	Art.disc(ci, right_end, 8, brass, Art.INK, 3)
	Art.disc(ci, pivot, 17, Art.GOLD, Art.INK, 3)

	# potion rack
	Art.text(ci, Vector2(646, 122), "药水（点一下，放上或拿下）", 22, Color("7a6a8c"))
	Art.box(ci, Rect2(640, 140, 330, 164), Color(1, 1, 1, 0.6), 18, Color(Art.INK, 0.35), 2)
	for i in ORDER.size():
		var id: String = ORDER[i]
		var base := Vector2(705 + i * 100, 284)
		var bcol: Color = COLORS[id]
		draw_bottle(ci, base, 1.0, bcol, bottle == id)
		if balanced.has(id):
			Art.disc(ci, base + Vector2(34, -106), 15, Art.GREEN, Art.INK, 2.5)
			Art.icon(ci, "check", base + Vector2(34, -106), 0.55, Art.WHITE)
		zone(Rect2(655 + i * 100, 144, 100, 156), ["bottle", id])

	# weight tray
	Art.text(ci, Vector2(646, 330), "砝码（点一下，放上或拿下）", 22, Color("7a6a8c"))
	Art.box(ci, Rect2(640, 348, 330, 140), Color(1, 1, 1, 0.6), 18, Color(Art.INK, 0.35), 2)
	for i in ALL_WEIGHTS.size():
		var g: int = ALL_WEIGHTS[i]
		var base := Vector2(705 + i * 100, 446)
		if not weights().has(g):
			Art.box(ci, Rect2(base + Vector2(-26, -56), Vector2(52, 56)), Color(0, 0, 0, 0.05), 10, Color(Art.INK, 0.3), 2)
			Art.ctext(ci, base + Vector2(0, -28), "?", 34, Color(Art.INK, 0.35))
			Art.ctext(ci, base + Vector2(0, 22), "少一个", 20, Color("9a8aa8"))
			continue
		draw_weight(ci, base, 1.0, g, bool(on_pan.get(g, false)))
		Art.ctext(ci, base + Vector2(0, 22), "%d 克" % g, 22, Art.INK)
		zone(Rect2(655 + i * 100, 352, 100, 132), ["w", g])
	Art.ctext(ci, Vector2(805, 522), "已经称好 %d / 3 瓶" % balanced.size(), 24, Color("7a6a8c"))


## Round potion flask standing on pos (bottom centre). k = 1 is about 116 px tall.
## ghost = only a faint outline (the bottle is somewhere else).
static func draw_bottle(ci: CanvasItem, pos: Vector2, k: float, col: Color, ghost := false) -> void:
	var c := pos + Vector2(0, -36) * k
	var line_w := maxf(2.0, 3.0 * k)
	if ghost:
		var faint := Color(Art.INK, 0.22)
		Art.box(ci, Rect2(pos + Vector2(-11, -104) * k, Vector2(22, 44) * k), Color(0, 0, 0, 0), 4 * k, faint, 2)
		Art.disc(ci, c, 34 * k, Color(0, 0, 0, 0.04), faint, 2)
		return
	var glass := Color(0.9, 0.97, 1.0, 0.9)
	Art.box(ci, Rect2(pos + Vector2(-11, -106) * k, Vector2(22, 46) * k), glass, 4 * k, Art.INK, line_w)
	Art.disc(ci, c, 34 * k, glass, Art.INK, line_w)
	Art.clipped(ci, Art.oval_pts(c, 30 * k, 30 * k, 28), Rect2(c + Vector2(-34, -10) * k, Vector2(68, 46) * k), col)
	ci.draw_rect(Rect2(pos + Vector2(-8, -78) * k, Vector2(16, 18) * k), glass)
	Art.oval(ci, c + Vector2(-14, -2) * k, 5 * k, 9 * k, Color(1, 1, 1, 0.55), Art.CLEAR, 0)
	Art.box(ci, Rect2(pos + Vector2(-9, -118) * k, Vector2(18, 16) * k), Color("b9783f"), 4 * k, Art.INK, line_w)


## Brass weight standing on pos (bottom centre), with its number of grams on it.
static func draw_weight(ci: CanvasItem, pos: Vector2, k: float, grams: int, ghost := false) -> void:
	var w := (30.0 + 6.0 * grams) * k
	var h := (30.0 + 6.0 * grams) * k
	var body := PackedVector2Array([pos + Vector2(-w * 0.5, 0), pos + Vector2(w * 0.5, 0),
		pos + Vector2(w * 0.38, -h), pos + Vector2(-w * 0.38, -h)])
	if ghost:
		Art.poly(ci, body, Color(0, 0, 0, 0.04), Color(Art.INK, 0.22), 2)
		return
	var line_w := maxf(2.0, 3.0 * k)
	Art.box(ci, Rect2(pos + Vector2(-w * 0.16, -h - 9 * k), Vector2(w * 0.32, 12 * k)), Color("c98f2a"), 3 * k, Art.INK, line_w)
	Art.poly(ci, body, Color("f0b84a"), Art.INK, line_w)
	ci.draw_line(pos + Vector2(-w * 0.3, -h * 0.82), pos + Vector2(-w * 0.36, -h * 0.2), Color(1, 1, 1, 0.5), maxf(1.5, 2.5 * k))
	Art.ctext(ci, pos + Vector2(0, -h * 0.47), str(grams), int(maxf(12.0, h * 0.56)), Art.INK)


static func selftest() -> Array:
	var errors: Array = []
	for id in ORDER:
		var target: int = BOTTLES[id]
		var with_all := 0
		var with_small := 0
		for mask in 8:
			var total := 0
			for bit in 3:
				if mask & (1 << bit):
					total += int(ALL_WEIGHTS[bit])
			if total == target:
				with_all += 1
				if mask & 4 == 0:
					with_small += 1
		if with_all != 1:
			errors.append("%s has %d ways to balance instead of 1" % [id, with_all])
		if (with_small == 1) != (id == "blue"):
			errors.append("%s: wrong behaviour with only 1 g and 2 g" % id)
		var combo_sum := 0
		for g in COMBOS[id]:
			combo_sum += int(g)
		if combo_sum != target:
			errors.append("COMBOS of %s does not add up to its weight" % id)
	# replay the scripted solution on a bare model
	var left := ""
	var pan := {}
	var seen := {}
	for step in [["bottle", "red"], ["w", 1], ["w", 4], ["bottle", "green"], ["w", 2], ["bottle", "blue"], ["w", 4]]:
		if step[0] == "bottle":
			left = step[1]
		else:
			pan[step[1]] = not bool(pan.get(step[1], false))
		var total2 := 0
		for g in ALL_WEIGHTS:
			if pan.get(g, false):
				total2 += int(g)
		if left != "" and int(BOTTLES[left]) == total2:
			seen[left] = true
	if seen.size() != 3:
		errors.append("the scripted solution balances %d bottles, not 3" % seen.size())
	return errors
