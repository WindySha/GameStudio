extends "res://scripts/puzzle_base.gd"
## Find the counterfeit coin with a balance scale. The fake is never decided in advance:
## the scale answers every weighing with the result that leaves the MOST coins still
## suspicious (an "adversary"), so only a real plan works - lucky guesses never do.
## params:
##   n           number of coins, 3-13
##   weighings   how many weighings are allowed
##   mode        "heavy": the fake is heavier
##               "either": the fake is heavier OR lighter, and the player must say which
##   title, help texts
## How to play: tap a coin to move it off the scale -> left pan -> right pan -> off, then
## "称一称" (both pans must hold the same number of coins). "找到了" switches to answering:
## tap the fake coin (and 偏重 / 偏轻 in "either" mode) and confirm.
## actions: ["coin", i] / "weigh" / "found" / "back" / ["pick", i] / ["sign", 1 or -1] / "confirm"
## (coins are numbered from 0 in actions, but shown as 1..n)
##
## Worst-case limits: "heavy" n coins need 3^w >= n; "either" with the verdict needs
## n <= (3^w - 3) / 2 (3 coins in 2 weighings, 12 coins in 3).

const COIN_R := 28.0
const PIVOT := Vector2(318, 168)
const BEAM := 196.0
const ROW_Y := 428.0
const RESULT_TEXT := {1: "左边重", 0: "一样重", -1: "右边重"}

static var _memo := {}

var n := 9
var weighings := 2
var either := false
var place: Array = []            # 0 off the scale, 1 left pan, 2 right pan
var cands: Array = []            # [coin, +1 heavy / -1 light] still possible
var history: Array = []          # {"l": coins, "r": coins, "res": 1 / 0 / -1}
var tilt := 0                    # result shown by the beam while the pans are unchanged
var picking := false
var pick := -1
var pick_sign := 0
var _angle := 0.0
var _last_t := 0.0


func setup() -> void:
	n = clampi(int(params.get("n", 9)), 3, 13)
	weighings = maxi(1, int(params.get("weighings", 2)))
	either = str(params.get("mode", "heavy")) == "either"
	title = params.get("title", "找出假硬币")
	if either:
		help = params.get("help", "有一枚假硬币，不知道偏重还是偏轻。找出它，还要说出是重是轻！")
	else:
		help = params.get("help", "有一枚假硬币比别的重一点。只许称 %d 次，把它找出来！" % weighings)
	size_px = Vector2(1040, 570)
	can_reset = true
	live = true
	reset()


func reset() -> void:
	place = []
	place.resize(n)
	place.fill(0)
	cands = initial_cands(n, either)
	history = []
	tilt = 0
	picking = false
	pick = -1
	pick_sign = 0


static func initial_cands(count: int, both: bool) -> Array:
	var out: Array = []
	for i in count:
		out.append([i, 1])
		if both:
			out.append([i, -1])
	return out


# ----------------------------------------------------------------------- rules

## What the scale shows if candidate c = [coin, sign] is the fake.
static func outcome(c: Array, left: Array, right: Array) -> int:
	if left.has(int(c[0])):
		return int(c[1])
	if right.has(int(c[0])):
		return -int(c[1])
	return 0


## The adversary's answer: the outcome shared by the most candidates (ties: level first).
static func adversary(candidates: Array, left: Array, right: Array) -> int:
	var counts := {0: 0, 1: 0, -1: 0}
	for c: Array in candidates:
		counts[outcome(c, left, right)] += 1
	var best := 0
	for r in [0, 1, -1]:
		if counts[r] > counts[best]:
			best = r
	return best


static func filtered(candidates: Array, left: Array, right: Array, res: int) -> Array:
	return candidates.filter(func(c: Array) -> bool: return outcome(c, left, right) == res)


## Per coin: "u" could be heavy or light, "h" only heavy, "l" only light, "g" genuine.
static func statuses(candidates: Array, count: int) -> Array:
	var heavy := {}
	var light := {}
	for c: Array in candidates:
		if int(c[1]) > 0:
			heavy[int(c[0])] = true
		else:
			light[int(c[0])] = true
	var out: Array = []
	for i in count:
		if heavy.has(i) and light.has(i):
			out.append("u")
		elif heavy.has(i):
			out.append("h")
		elif light.has(i):
			out.append("l")
		else:
			out.append("g")
	return out


## Can a position with u unknown, h maybe-heavy, l maybe-light and g genuine coins always
## be settled (one candidate left) in w weighings?
static func solvable(u: int, h: int, l: int, g: int, w: int) -> bool:
	var c := 2 * u + h + l
	if c <= 1:
		return true
	if w <= 0 or c > int(pow(3, w)):
		return false
	var key := "%d,%d,%d,%d,%d" % [u, h, l, mini(g, 13), w]
	if _memo.has(key):
		return _memo[key]
	var ok := not find_weighing(u, h, l, g, w).is_empty()
	_memo[key] = ok
	return ok


## A weighing [u1, u2, h1, h2, l1, l2, g1, g2] (how many of each kind go left / right)
## after which every possible result is still solvable; [] if there is none.
static func find_weighing(u: int, h: int, l: int, g: int, w: int) -> Array:
	var total := u + h + l + g
	for u1 in u + 1:
		for u2 in u - u1 + 1:
			for h1 in h + 1:
				for h2 in h - h1 + 1:
					for l1 in l + 1:
						for l2 in l - l1 + 1:
							var a := u1 + h1 + l1
							var b := u2 + h2 + l2
							if a + b == 0 or absi(a - b) > g:
								continue
							var outs := [[u - u1 - u2, h - h1 - h2, l - l1 - l2], [0, u1 + h1, u2 + l2], [0, u2 + h2, u1 + l1]]
							var good := true
							for o: Array in outs:
								if 2 * o[0] + o[1] + o[2] == 0:
									continue
								if not solvable(o[0], o[1], o[2], total - o[0] - o[1] - o[2], w - 1):
									good = false
									break
							if good:
								return [u1, u2, h1, h2, l1, l2, maxi(0, b - a), maxi(0, a - b)]
	return []


## Concrete pans for a category weighing, taking coins of each kind in number order.
static func concrete(st: Array, plan: Array) -> Array:
	var left: Array = []
	var right: Array = []
	var kinds := ["u", "h", "l", "g"]
	for k in 4:
		var want_l: int = plan[k * 2]
		var want_r: int = plan[k * 2 + 1]
		for i in st.size():
			if st[i] != kinds[k]:
				continue
			if want_l > 0:
				left.append(i)
				want_l -= 1
			elif want_r > 0:
				right.append(i)
				want_r -= 1
	return [left, right]


# ---------------------------------------------------------------------- playing

func auto_steps() -> Array:
	var steps: Array = []
	var sim := initial_cands(n, either)
	var sim_place: Array = []
	sim_place.resize(n)
	sim_place.fill(0)
	for k in weighings:
		if sim.size() <= 1:
			break
		var st := statuses(sim, n)
		var plan := find_weighing(st.count("u"), st.count("h"), st.count("l"), st.count("g"), weighings - k)
		if plan.is_empty():
			break
		var pans := concrete(st, plan)
		for i in n:
			var want := 1 if pans[0].has(i) else (2 if pans[1].has(i) else 0)
			for _tap in posmod(want - int(sim_place[i]), 3):
				steps.append(["coin", i])
			sim_place[i] = want
		steps.append("weigh")
		sim = filtered(sim, pans[0], pans[1], adversary(sim, pans[0], pans[1]))
	steps.append("found")
	if not sim.is_empty():
		steps.append(["pick", int(sim[0][0])])
		if either:
			steps.append(["sign", int(sim[0][1])])
	steps.append("confirm")
	return steps


func act(action: Variant) -> void:
	if action is Array:
		match action[0]:
			"coin":
				if not picking:
					var i: int = action[1]
					place[i] = (int(place[i]) + 1) % 3
					tilt = 0
					Audio.sfx("tap", 1.0 + 0.1 * int(place[i]))
			"pick":
				pick = int(action[1])
				Audio.sfx("tap")
			"sign":
				pick_sign = int(action[1])
				Audio.sfx("tap", 1.1)
		return
	match action:
		"weigh":
			_weigh()
		"found":
			picking = true
			pick = -1
			pick_sign = 0
			Audio.sfx("page")
		"back":
			picking = false
		"confirm":
			_confirm()


func _pans() -> Array:
	var left: Array = []
	var right: Array = []
	for i in n:
		if place[i] == 1:
			left.append(i)
		elif place[i] == 2:
			right.append(i)
	return [left, right]


func _weigh() -> void:
	if history.size() >= weighings:
		wrong("称的次数已经用完啦。点“找到了”说出你的答案吧。")
		return
	var pans := _pans()
	if pans[0].is_empty() or pans[1].is_empty():
		wrong("两个盘子里都要放硬币才能比哦。")
		return
	if pans[0].size() != pans[1].size():
		wrong("两边的硬币要一样多，比出来才有意义。")
		return
	var res := adversary(cands, pans[0], pans[1])
	cands = filtered(cands, pans[0], pans[1], res)
	history.append({"l": pans[0], "r": pans[1], "res": res})
	tilt = res
	Audio.sfx("gear")
	if history.size() >= weighings and cands.size() > 1:
		var others := _coin_list(cands)
		wrong("%s。可是称的次数用完了，%s都还有可能是假的。换个分法，重新来一次吧！"
			% [RESULT_TEXT[res], others])
		reset()


## "3 号和 7 号" / "3 号、5 号和 7 号" for the coins among the candidates.
static func _coin_list(candidates: Array) -> String:
	var coins: Array = []
	for c: Array in candidates:
		if not coins.has(int(c[0])):
			coins.append(int(c[0]))
	coins.sort()
	var names: Array = []
	for i in mini(coins.size(), 4):
		names.append("%d 号" % (int(coins[i]) + 1))
	if coins.size() > 4:
		return "、".join(names) + "等好几枚"
	if names.size() == 1:
		return names[0]
	return "、".join(names.slice(0, names.size() - 1)) + "和" + names[-1]


func _confirm() -> void:
	if pick < 0:
		say("先点一枚你认为是假的硬币。", "think")
		return
	var sign := 1
	if either:
		if pick_sign == 0:
			say("它是偏重还是偏轻？点一下“偏重”或“偏轻”。", "think")
			return
		sign = pick_sign
	var mine := [pick, sign]
	if cands.size() == 1 and cands[0] == mine:
		Audio.sfx("unlock")
		finish()
		return
	var msg := ""
	if cands.has(mine):
		var other: Array = cands[0] if cands[0] != mine else cands[1]
		msg = "现在还不能确定：%d 号%s也有可能是假的。重新来一次吧！" % [int(other[0]) + 1, _sign_word(int(other[1])) if either else ""]
	elif either and cands.has([pick, -sign]) and cands.size() == 1:
		msg = "硬币找对了，可是轻重说反了！再来一次。"
	elif cands.size() == 1:
		msg = "%d 号不可能是假的，看看称的记录再想一想。重新来一次吧！" % (pick + 1)
	else:
		msg = "%d 号不可能是假的，而且还有好几枚说不准。重新来一次吧！" % (pick + 1)
	wrong(msg)
	reset()


static func _sign_word(s: int) -> String:
	return "偏重" if s > 0 else "偏轻"


# ---------------------------------------------------------------------- drawing

func _row_x(i: int) -> float:
	var step := minf(76.0, 980.0 / n)
	return size_px.x * 0.5 - step * (n - 1) * 0.5 + i * step


static func draw_coin(ci: CanvasItem, c: Vector2, r: float, number: int, faded := false) -> void:
	var gold := Color("f2c230") if not faded else Color("f2c230", 0.3)
	var ink := Art.INK if not faded else Color(Art.INK, 0.3)
	Art.disc(ci, c, r, gold, ink, maxf(2.0, r * 0.1))
	Art.ring(ci, c, r * 0.76, Color("c99a1a", 0.9 if not faded else 0.25), maxf(1.5, r * 0.07))
	Art.ctext(ci, c, str(number), int(r * 0.95), ink)


func paint(ci: Control) -> void:
	var dt := clampf(t - _last_t, 0.0, 0.1)
	_last_t = t
	_angle = move_toward(_angle, tilt * 0.16, dt * 0.9)
	var pans := _pans()
	_paint_scale(ci, pans)
	_paint_log(ci)
	# the row of coins
	var step := minf(76.0, 980.0 / n)
	for i in n:
		var c := Vector2(_row_x(i), ROW_Y)
		var on_scale: bool = place[i] != 0
		if picking and pick == i:
			Art.glow(ci, c, 52, Color(Art.GOLD, 0.9))
			Art.ring(ci, c, COIN_R + 6, Art.RED, 4)
		draw_coin(ci, c, COIN_R, i + 1, on_scale and not picking)
		if on_scale and not picking:
			var tag := Rect2(c.x - 22, ROW_Y + 34, 44, 26)
			Art.box(ci, tag, Color("4d8fe8") if place[i] == 1 else Color("ff9f43"), 10, Art.INK, 2)
			Art.ctext(ci, tag.get_center(), "左" if place[i] == 1 else "右", 20, Art.WHITE)
		zone(Rect2(c.x - step * 0.5, ROW_Y - 38, step, 92), ["pick", i] if picking else ["coin", i])
	# buttons
	if picking:
		Art.ctext(ci, Vector2(size_px.x * 0.5, ROW_Y + 50), "点一枚你认为是假的硬币", 20, Color("7a6a8c"))
		var x := 260.0
		if either:
			for k in 2:
				var s := 1 if k == 0 else -1
				var r := Rect2(x + k * 150, 496, 136, 58)
				button(ci, r, _sign_word(s), ["sign", s], Art.GOLD if pick_sign == s else Art.CREAM, 28)
				if pick_sign == s:
					Art.box(ci, r.grow(4), Color(0, 0, 0, 0), 20, Art.RED, 4)
			x += 310
		button(ci, Rect2(x, 496, 170, 58), "确定", "confirm", Art.GREEN, 30)
		button(ci, Rect2(x + 190, 496, 140, 58), "返回", "back", Art.CREAM, 28)
	else:
		button(ci, Rect2(300, 496, 200, 58), "称一称", "weigh", Art.GREEN, 30)
		button(ci, Rect2(540, 496, 200, 58), "找到了！", "found", Art.GOLD, 30)


func _paint_scale(ci: Control, pans: Array) -> void:
	var a := _angle
	var dl := Vector2(-BEAM * cos(a), BEAM * sin(a))
	var left_end := PIVOT + dl
	var right_end := PIVOT - dl
	# post and base
	Art.box(ci, Rect2(PIVOT.x - 9, PIVOT.y, 18, 196), Color("b98a57"), 4, Art.INK, 3)
	Art.poly(ci, PackedVector2Array([Vector2(PIVOT.x - 80, 382), Vector2(PIVOT.x + 80, 382), Vector2(PIVOT.x + 52, 356), Vector2(PIVOT.x - 52, 356)]), Color("a8693a"), Art.INK, 3)
	# beam
	Art.line(ci, left_end, right_end, Art.INK, 14)
	Art.line(ci, left_end, right_end, Color("d9a441"), 8)
	Art.disc(ci, PIVOT, 12, Art.GOLD, Art.INK, 3)
	# pointer
	Art.tri(ci, PIVOT + Vector2(-8, -12).rotated(-a), PIVOT + Vector2(8, -12).rotated(-a), PIVOT + Vector2(0, -52).rotated(-a), Art.RED, Art.INK, 2.5)
	for side in 2:
		var top := left_end if side == 0 else right_end
		var pan_c := top + Vector2(0, 92)
		Art.line(ci, top, pan_c + Vector2(-70, -4), Color(Art.INK, 0.8), 2.5)
		Art.line(ci, top, pan_c + Vector2(70, -4), Color(Art.INK, 0.8), 2.5)
		var coins: Array = pans[side]
		for k in coins.size():
			var row := k / 4
			var col := k % 4
			var in_row := mini(4, coins.size() - row * 4)
			var cc := pan_c + Vector2((col - (in_row - 1) * 0.5) * 34, -16 - row * 30)
			draw_coin(ci, cc, 16, int(coins[k]) + 1)
		var bowl := PackedVector2Array()
		for k in 13:
			var ang := PI * k / 12.0
			bowl.append(pan_c + Vector2(cos(ang) * -80, sin(ang) * 22))
		Art.poly(ci, bowl, Color("c9ced6"), Art.INK, 3)
		Art.ctext(ci, pan_c + Vector2(0, 40), "%s %d 枚" % ["左" if side == 0 else "右", coins.size()], 20, Color("6b5f7a"))
	if _pans_match_last(pans):
		var word: String = RESULT_TEXT[int(history[-1].res)]
		var r := Rect2(PIVOT.x - 70, 112, 140, 34)
		Art.box(ci, r, Color("fff0a8"), 12, Art.INK, 2)
		Art.ctext(ci, r.get_center(), word, 22, Art.INK)


func _pans_match_last(pans: Array) -> bool:
	if history.is_empty():
		return false
	var last: Dictionary = history[-1]
	return last.l == pans[0] and last.r == pans[1]


func _paint_log(ci: Control) -> void:
	var panel := Rect2(640, 112, 370, 262)
	Art.box(ci, panel, Art.WHITE, 18, Art.INK, 3)
	Art.text(ci, panel.position + Vector2(18, 24), "称的记录", 24, Art.INK)
	var left := weighings - history.size()
	var lt := "还能称 %d 次" % left
	Art.text(ci, Vector2(panel.end.x - 18 - Art.text_width(lt, 22), panel.position.y + 24), lt, 22, Art.RED if left == 0 else Art.GREEN.darkened(0.25))
	Art.line(ci, panel.position + Vector2(14, 46), Vector2(panel.end.x - 14, panel.position.y + 46), Color(Art.INK, 0.2), 2)
	if history.is_empty():
		Art.para(ci, Rect2(panel.position + Vector2(20, 64), Vector2(panel.size.x - 40, 150)),
			"点下面的硬币，把它们放到左盘或右盘，再按“称一称”。", 22, Color("8a7a9c"))
	var rows := mini(history.size(), 4)
	var first := history.size() - rows
	var line_h := minf(52.0, 206.0 / maxf(1.0, rows))
	for k in rows:
		var e: Dictionary = history[first + k]
		var y := panel.position.y + 62 + k * line_h
		Art.text(ci, Vector2(panel.position.x + 18, y + 4), "第 %d 次" % (first + k + 1), 20, Color("8a7a9c"))
		var res_col: Color = Color("4d8fe8") if int(e.res) == 1 else (Color("ff9f43") if int(e.res) == -1 else Art.GREEN.darkened(0.2))
		Art.text(ci, Vector2(panel.end.x - 18 - Art.text_width(RESULT_TEXT[int(e.res)], 22), y + 4), RESULT_TEXT[int(e.res)], 22, res_col)
		var desc := "左 %s  ·  右 %s" % [_nums(e.l), _nums(e.r)]
		var fs := 20
		while fs > 14 and Art.text_width(desc, fs) > panel.size.x - 36:
			fs -= 1
		Art.text(ci, Vector2(panel.position.x + 18, y + 27), desc, fs, Art.INK)


static func _nums(coins: Array) -> String:
	var parts: Array = []
	for c in coins:
		parts.append(str(int(c) + 1))
	return " ".join(parts)


# ---------------------------------------------------------------------- checks

static func check_params(p: Dictionary) -> Array:
	var errors: Array = []
	var count := int(p.get("n", 9))
	var w := int(p.get("weighings", 2))
	var mode := str(p.get("mode", "heavy"))
	if count < 3 or count > 13:
		errors.append("n must be 3-13")
	if w < 1 or w > 4:
		errors.append("weighings must be 1-4")
	if mode != "heavy" and mode != "either":
		errors.append("mode must be heavy or either")
	if not errors.is_empty():
		return errors
	var ok := solvable(count, 0, 0, 0, w) if mode == "either" else solvable(0, count, 0, 0, w)
	if not ok:
		errors.append("%d coins (%s) cannot always be settled in %d weighings" % [count, mode, w])
	return errors


## Fewest weighings that always settle n coins in this mode (to judge the difficulty: a
## puzzle is hardest when "weighings" equals this number).
static func fewest_weighings(count: int, mode: String) -> int:
	for w in range(1, 6):
		if (solvable(count, 0, 0, 0, w) if mode == "either" else solvable(0, count, 0, 0, w)):
			return w
	return -1


static func samples() -> Array:
	return [
		{"n": 9, "weighings": 2, "mode": "heavy"},
		{"n": 12, "weighings": 3, "mode": "either", "title": "十二枚金币"},
		{"n": 3, "weighings": 2, "mode": "either", "title": "三枚旧铜币"},
		{"n": 7, "weighings": 3, "mode": "either"},
	]
