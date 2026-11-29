extends "res://scripts/room_kit.gd"
## Room 27 - the hourglass chamber (chapter five, adults). Nothing here says what it is for.
## Jewel board (peg solitaire, the last jewel must end in the gold ring) -> a sand measure.
## The measure completes the sand bench: four measures 14/11/8/3 litres, split 14 into 7 + 7 (10
## pours, no way to add or pour away sand) -> lamp oil.
## Oil in the bridge model's lamp: six travellers 1/2/7/9/11/12 minutes, 33 minutes of oil
## (the two slowest must cross together - twice) -> the traveller's diary: when each
## coloured hourglass was first turned.
## The hourglass judge (strict quiz: 4 + 7 make 9 / 7 and 11 meet at 77) steps aside ->
## the shelf: how long each coloured glass runs.
## The door opens the moment all three glasses run out together: red 10 min from minute 0,
## blue 8 min from minute 2, green 9 min from minute 4 -> minute 130.

const Pegs = preload("res://scripts/puzzles/pegs.gd")
const Jugs = preload("res://scripts/puzzles/jugs_n.gd")
const Bridge = preload("res://scripts/puzzles/bridge.gd")
const Quiz = preload("res://scripts/puzzles/quiz.gd")

const JEWELS := {"board": "triangle5", "empty": 3, "goal": {"left": 1, "at": 8}, "title": "宝珠盘",
	"help": "宝珠跳过旁边的一颗，落进后面的空洞，被跳过的那颗拿走。最后只能剩一颗，而且要停在金圈里"}
const SAND := {"caps": [14, 11, 8, 3], "start": [14, 0, 0, 0], "goal": {"state": [7, 7, 0, 0]}, "title": "分沙台",
	"help": "把沙分成 14 升瓶、11 升瓶各 7 升。沙子不能添，也不能倒掉"}
const TRAVEL := {"times": [1, 2, 7, 9, 11, 12], "limit": 33, "title": "沙漠吊桥",
	"help": "桥上一次最多两个人，要拿着灯，按慢的那个人的速度走。灯油只够 33 分钟！"}
const JUDGE := {"title": "沙漏法官", "strict": true,
	"help": "两道题都答对，法官才会让路。答错一道，就要从头再来",
	"rounds": [
		{"q": "4 分钟、7 分钟的沙漏各一个。哪种做法能量出正好 9 分钟？\n甲：同时开漏，谁漏完就把谁翻过来；4 分钟的第二次漏完时，把 7 分钟的也翻一下，等它漏完。\n乙：同时开漏；7 分钟的漏完时，把 4 分钟的翻过来，等它漏完。\n丙：先漏完 7 分钟的，再等 4 分钟的漏到一半。",
			"options": ["甲", "乙", "丙"], "answer": 0},
		{"q": "一只 7 分钟的沙漏和一只 11 分钟的沙漏同时开始漏，每只一漏完就立刻翻过来。它们第一次同时漏完，是在第几分钟？", "answer": 77},
	]}
## The three coloured glasses on the shelf: minutes per run, and when the diary says each
## was first turned.
const GLASSES := {"red": 10, "blue": 8, "green": 9}
const TURNED := {"red": 0, "blue": 2, "green": 4}
const GLASS_COLORS := {"red": Color("e05a4a"), "blue": Color("4d7fe8"), "green": Color("4fae5f")}
const GLASS_NAMES := {"red": "红沙漏", "blue": "蓝沙漏", "green": "绿沙漏"}
const CODE := [1, 3, 0]


func room_items() -> Dictionary:
	return {
		"measure": {"name": "小量瓶", "desc": "一只能装 3 升沙的小量瓶。"},
		"oil": {"name": "灯油", "desc": "一小瓶灯油，正好够一盏灯烧 33 分钟。"},
	}


func room_clues() -> Dictionary:
	return {"diary": "旅人的日记", "shelf": "架上的三只沙漏"}


func intro() -> String:
	return "沙漏密室。到处都是沙子在流……这里的机关一个字也不肯多说，我们得自己弄明白每样东西是干什么用的。"


func setup() -> void:
	animated = true
	add_spot("dune", Rect2(110, 520, 220, 110))
	add_spot("giant", Rect2(560, 50, 160, 340))
	add_spot("jewels", Rect2(140, 290, 180, 200))
	add_spot("bench", Rect2(360, 360, 260, 140))
	add_spot("shelf", Rect2(780, 150, 190, 250), func() -> bool: return on("judge_done"))
	add_spot("judge", Rect2(790, 140, 170, 340), func() -> bool: return not on("judge_done"))
	add_spot("bridge", Rect2(620, 490, 320, 130))
	add_spot("door", Rect2(1030, 150, 140, 340))


func on_tap(id: String) -> void:
	match id:
		"dune":
			say("沙堆里探出一只小蜥蜴，看了我们一眼，又钻回去了。")
		"giant":
			say("一只比人还高的大沙漏，漏完一次要整整一个小时。它慢悠悠的，好像跟这些机关都没关系。")
		"jewels":
			if on("jewels_done"):
				say("宝珠盘只剩金圈里的那一颗了。")
			else:
				open_puzzle("res://scripts/puzzles/pegs.gd", JEWELS, func() -> void:
					turn_on("jewels_done")
					sfx("open")
					give("measure")
					say("最后一颗宝珠落进金圈，底座里“咕噜”滚出一只【小量瓶】。", "happy"))
		"bench":
			if on("sand_done"):
				say("两个 7 升正好分好了，沙台安安静静的。")
			elif not on("measure_in"):
				say("台子上有三只量瓶：14 升、11 升、8 升，最大的装满了沙。旁边还有一个空位，少了一只。", "think")
			else:
				open_puzzle("res://scripts/puzzles/jugs_n.gd", SAND, func() -> void:
					turn_on("sand_done")
					sfx("open")
					give("oil")
					say("沙子分得一粒不差！台子下面的暗格开了，里面是一小瓶【灯油】。", "happy"))
		"bridge":
			if on("bridge_done"):
				show_clue("diary")
			elif not on("oil_in"):
				say("一座吊桥的模型，桥头站着六个小旅人，桥边的灯没有油。", "think")
			else:
				open_puzzle("res://scripts/puzzles/bridge.gd", TRAVEL, func() -> void:
					turn_on("bridge_done")
					sfx("bell", 1.2)
					say("六个小旅人都过了桥！最后一个人的背包里，掉出一本小日记。", "wow")
					show_clue("diary"))
		"judge":
			open_puzzle("res://scripts/puzzles/quiz.gd", JUDGE, func() -> void:
				turn_on("judge_done")
				sfx("gear")
				say("沙漏法官点点头，慢慢挪到一边——它身后是一个架子，上面放着三只彩色沙漏。", "wow"))
		"shelf":
			show_clue("shelf")
		"door":
			if on("door_open"):
				return
			if not on("judge_done"):
				say("一扇沙岩大门，上面有三个数字转轮。门上刻着一行小字：“时辰一到，门自然会开。”", "think")
			lock(CODE, "沙岩大门", _open_door, "三个转轮")


func _open_door() -> void:
	turn_on("door_open")
	sfx("unlock")
	say("第 130 分钟——三只沙漏同时漏完！沙岩大门轰隆隆地打开了。", "happy")
	escape()


func on_use(item: String, id: String) -> bool:
	if item == "measure" and id == "bench":
		drop("measure")
		turn_on("measure_in")
		sfx("use")
		say("小量瓶放上了空位。现在台上有四只量瓶了。", "happy")
		return true
	if item == "oil" and id == "bridge":
		drop("oil")
		turn_on("oil_in")
		sfx("use")
		say("灯油倒进了桥边的小灯，灯亮了。灯油只够 33 分钟哦。", "happy")
		return true
	return false


func hints() -> Array:
	return [
		{"done": on("jewels_done"), "spot": "jewels", "puzzle": "pegs", "auto": true, "tips": [
			"左边的宝珠盘：最后剩下的那一颗必须停在金圈里。先别急着跳，想想最后一跳是从哪里跳进金圈的。",
			"每跳一次少一颗。开头的几跳决定了以后有没有路：尽量别把宝珠孤零零地留在角上。",
			"实在跳不通，就按撤销退回几步，或者再点一次灯泡让咕咕演示。"]},
		{"done": on("measure_in"), "spot": "bench", "tips": [
			"沙台上少了一只量瓶：先点右边格子里的小量瓶，再点沙台。"]},
		{"done": on("sand_done"), "spot": "bench", "puzzle": "jugs_n", "auto": true, "tips": [
			"沙子只能在四只量瓶之间倒来倒去，倒到满或倒空为止。最少 10 次。",
			"3 升的小量瓶是关键：用它一次次地把沙“搬”回大瓶，慢慢凑出 7。",
			"依次倒：14 倒进 8，8 倒进 11，11 倒进 3，3 倒进 14，14 倒进 8，11 倒进 3，8 倒进 11，3 倒进 14，11 倒进 3，3 倒进 14。"]},
		{"done": on("oil_in"), "spot": "bridge", "tips": ["桥边的灯没有油：先点右边格子里的灯油，再点吊桥模型。"]},
		{"done": on("bridge_done"), "spot": "bridge", "puzzle": "bridge", "auto": true, "tips": [
			"如果总让最快的人陪着每个人过去，要 41 分钟，灯油不够。",
			"最慢的两个人要一起过桥，这样只花一次 12 分钟。可是谁把灯送回来？先让两个快的人在对岸等着。",
			"1 和 2 过（2），1 回（1），11 和 12 过（12），2 回（2），1 和 2 过（2），1 回（1），7 和 9 过（9），2 回（2），1 和 2 过（2）：正好 33 分钟。"]},
		{"done": on("judge_done"), "spot": "judge", "puzzle": "quiz", "auto": true, "tips": [
			"第一题：把三种做法一分钟一分钟地演一遍。沙漏里的沙不能“漏一半”就停住量。",
			"第二题：两只沙漏都在自己的整数倍时刻漏完，找 7 和 11 第一次同时出现的倍数。",
			"答案：甲；77。"]},
		{"done": clues.has("shelf"), "spot": "shelf", "tips": ["法官让开了，看看它身后架子上的三只沙漏。"]},
		{"done": on("door_open"), "spot": "door", "puzzle": "code_lock", "auto": true, "tips": [
			"门上写着“时辰一到，门自然会开”。日记里说，门只在三只沙漏同时漏完的那一刻打开。把日记和架子上的沙漏放在一起看。",
			"红沙漏 10 分钟，从第 0 分钟开始，在 10、20、30……漏完；蓝沙漏 8 分钟，从第 2 分钟开始，在 10、18、26……漏完。先找红和蓝同时漏完的时刻，再看绿沙漏。",
			"红和蓝在第 10、50、90、130 分钟一起漏完；绿沙漏从第 4 分钟起每 9 分钟漏完一次，130 − 4 = 126 = 9 × 14。答案是 130。"]},
	]


func walkthrough() -> Array:
	return [
		["tap", "door"], ["close"],
		["tap", "jewels"], ["solve"], ["use", "measure", "bench"], ["tap", "bench"], ["solve"],
		["use", "oil", "bridge"], ["tap", "bridge"], ["solve"], ["tap", "judge"], ["solve"],
		["tap", "shelf"], ["tap", "door"], ["solve"],
	]


## The door minute follows from the diary and the shelf; the bridge is tight; the judge's
## answers are right.
static func door_minute() -> int:
	for minute in range(1, 2000):
		var all_out := true
		for c in GLASSES:
			var since := minute - int(TURNED[c])
			if since <= 0 or since % int(GLASSES[c]) != 0:
				all_out = false
				break
		if all_out:
			return minute
	return -1


static func selftest() -> Array:
	var errors: Array = []
	var m := door_minute()
	var digits: Array = []
	for ch in "%03d" % m:
		digits.append(int(ch))
	if digits != CODE:
		errors.append("room27: the glasses meet at minute %d, the door code is %s" % [m, str(CODE)])
	if (7 * 11) != int(JUDGE.rounds[1].answer):
		errors.append("room27: the second judge question is wrong")
	# round 1, method A: the 4-minute glass runs out for the second time at minute 8; the
	# 7-minute glass was turned at minute 7, so turning it again lets one minute flow back
	var four_twice := 4 * 2
	var seven_turned := 7
	if four_twice <= seven_turned or four_twice + (four_twice - seven_turned) != 9:
		errors.append("room27: method A does not measure 9 minutes")
	var plan: Array = Bridge.best_plan(TRAVEL.times, 2)
	if int(plan[0]) != int(TRAVEL.limit):
		errors.append("room27: the bridge needs %d minutes, not %d" % [int(plan[0]), int(TRAVEL.limit)])
	for line in Pegs.check_params(JEWELS):
		errors.append("room27 jewels: " + line)
	for line in Jugs.check_params(SAND):
		errors.append("room27 sand: " + line)
	for line in Bridge.check_params(TRAVEL):
		errors.append("room27 bridge: " + line)
	for line in Quiz.check_params(JUDGE):
		errors.append("room27 judge: " + line)
	return errors


# --------------------------------------------------------------------- drawing

func draw_room() -> void:
	backdrop("stone", Color("b58a4a"), "sand", Color("e2c27a"), 470, 27)
	Art.grad(self, Rect2(-640, -400, 2560, 520), Color(0.35, 0.2, 0.05, 0.35), Color(0.35, 0.2, 0.05, 0.0))
	for i in 7:
		var x := 160.0 + i * 160.0
		var y := fmod(t * 40.0 + i * 97.0, 420.0)
		draw_line(Vector2(x, y), Vector2(x, y + 18), Color(1, 0.9, 0.6, 0.35), 2.0)
	_giant()
	_shelf_and_judge()
	_jewel_board()
	_bench()
	_bridge_model()
	_dune()
	_door()


## An hourglass of height h standing on base; frac = how much sand is still on top (0..1).
static func hourglass(ci: CanvasItem, base: Vector2, h: float, sand: Color, frac: float, wood := Color("8a5a2a")) -> void:
	var w := h * 0.42
	Art.box(ci, Rect2(base + Vector2(-w * 0.62, -h * 0.07), Vector2(w * 1.24, h * 0.07)), wood, 4, Art.INK, 2.5)
	Art.box(ci, Rect2(base + Vector2(-w * 0.62, -h), Vector2(w * 1.24, h * 0.07)), wood, 4, Art.INK, 2.5)
	var top := base + Vector2(0, -h * 0.93)
	var mid := base + Vector2(0, -h * 0.5)
	var bot := base + Vector2(0, -h * 0.07)
	var glass := Color(0.85, 0.95, 1.0, 0.35)
	Art.poly(ci, PackedVector2Array([top + Vector2(-w * 0.5, 0), top + Vector2(w * 0.5, 0), mid + Vector2(w * 0.06, 0), mid + Vector2(-w * 0.06, 0)]), glass, Art.INK, 2)
	Art.poly(ci, PackedVector2Array([mid + Vector2(-w * 0.06, 0), mid + Vector2(w * 0.06, 0), bot + Vector2(w * 0.5, 0), bot + Vector2(-w * 0.5, 0)]), glass, Art.INK, 2)
	var f := clampf(frac, 0.0, 1.0)
	if f > 0.02:
		var sy := lerpf(mid.y, top.y, f * 0.9)
		var sw := lerpf(w * 0.06, w * 0.5, (mid.y - sy) / (mid.y - top.y))
		ci.draw_colored_polygon(PackedVector2Array([Vector2(base.x - sw, sy), Vector2(base.x + sw, sy), mid + Vector2(w * 0.05, -2), mid + Vector2(-w * 0.05, -2)]), sand)
		Art.line(ci, mid, bot + Vector2(0, -4), sand, maxf(1.5, w * 0.04))
	var pile := lerpf(0.9, 0.1, f)
	ci.draw_colored_polygon(PackedVector2Array([bot + Vector2(-w * 0.46, -2), bot + Vector2(w * 0.46, -2), bot + Vector2(0, -h * 0.4 * pile)]), sand)
	for sx in [-1, 1]:
		Art.line(ci, base + Vector2(sx * w * 0.55, -h * 0.07), base + Vector2(sx * w * 0.55, -h * 0.93), wood.darkened(0.2), 4)


func _giant() -> void:
	Art.shadow(self, Vector2(640, 392), 90, 10)
	hourglass(self, Vector2(640, 392), 330, Color("f0d080"), 0.5 + 0.5 * sin(t * 0.05))


func _shelf_and_judge() -> void:
	var r := Rect2(790, 170, 170, 220)
	# the shelf with the three glasses (behind the judge until it steps aside)
	Art.box(self, r, Color("6b4526"), 6, Art.INK, 3)
	Art.box(self, Rect2(r.position.x + 8, r.position.y + 8, r.size.x - 16, r.size.y - 16), Color("4a2e18"), 4, Art.INK, 2)
	Art.box(self, Rect2(r.position.x, r.position.y + 150, r.size.x, 12), Color("8a5a3a"), 3, Art.INK, 2)
	var keys := ["red", "blue", "green"]
	for i in 3:
		var c: String = keys[i]
		hourglass(self, Vector2(r.position.x + 34 + i * 51, r.position.y + 150), 96, GLASS_COLORS[c], 0.4 + 0.3 * sin(t * 0.4 + i))
	if not on("judge_done"):
		_judge(Vector2(875, 476), 1.0)
	else:
		_judge(Vector2(1000, 476), 0.8)
		glint(Vector2(r.end.x - 6, r.position.y + 6), not clues.has("shelf"))


func _judge(base: Vector2, s: float) -> void:
	var stone := Color("cdbb96")
	Art.shadow(self, base + Vector2(0, 2), 60 * s, 9)
	Art.box(self, Rect2(base + Vector2(-56, -40) * s, Vector2(112, 40) * s), stone.darkened(0.15), 4, Art.INK, 3)
	Art.poly(self, PackedVector2Array([base + Vector2(-44, -40) * s, base + Vector2(-34, -230) * s, base + Vector2(34, -230) * s, base + Vector2(44, -40) * s]), stone, Art.INK, 3)
	Art.disc(self, base + Vector2(0, -262) * s, 34 * s, stone, Art.INK, 3)
	Art.box(self, Rect2(base + Vector2(-40, -300) * s, Vector2(80, 16) * s), stone.darkened(0.1), 4, Art.INK, 2.5)
	Art.arc(self, base + Vector2(-12, -266) * s, 6 * s, PI + 0.3, TAU - 0.3, Art.INK, 2.5)
	Art.arc(self, base + Vector2(12, -266) * s, 6 * s, PI + 0.3, TAU - 0.3, Art.INK, 2.5)
	Art.line(self, base + Vector2(-8, -246) * s, base + Vector2(8, -246) * s, Art.INK, 2.5)
	# it holds a small hourglass
	hourglass(self, base + Vector2(0, -120) * s, 70 * s, Color("f0d080"), 0.6, Color("9a7a5a"))
	if not on("judge_done"):
		glint(base + Vector2(46, -290) * s)


func _jewel_board() -> void:
	Props.pedestal(self, Rect2(170, 400, 120, 90), Color("cdbb96"))
	var c := Vector2(230, 340)
	Art.poly(self, PackedVector2Array([c + Vector2(0, -60), c + Vector2(70, 56), c + Vector2(-70, 56)]), Color("8a5a2a"), Art.INK, 3)
	var k := 0
	for row in 5:
		for col in row + 1:
			var p := c + Vector2(-row * 12 + col * 24, -40 + row * 22)
			var full := k != 3 if not on("jewels_done") else k == 8
			Art.disc(self, p, 7, Color("e05a8a") if full else Color("3a2414"), Art.INK, 1.5)
			if k == 8:
				Art.ring(self, p, 10, Art.GOLD, 2.5)
			k += 1
	glint(c + Vector2(72, -56), not on("jewels_done"))


func _bench() -> void:
	Props.table(self, Rect2(370, 420, 240, 76), Color("8a6a3a"))
	var caps := [14, 11, 8, 3]
	var x := 390.0
	for i in 4:
		var h: float = 30.0 + caps[i] * 3.0
		var bw: float = 26.0 + caps[i] * 1.6
		if i == 3 and not on("measure_in"):
			Art.box(self, Rect2(x, 404, bw, 16), Color(0, 0, 0, 0.25), 6)
		else:
			var full := 0.0
			if i == 0:
				full = 0.5 if on("sand_done") else 1.0
			elif i == 1 and on("sand_done"):
				full = 7.0 / 11.0
			Art.box(self, Rect2(x, 420 - h, bw, h), Color("b98a57"), 6, Art.INK, 2.5)
			if full > 0.0:
				Art.box(self, Rect2(x + 4, 420 - h * full + 4, bw - 8, h * full - 8), Color("f0d080"), 3)
		x += bw + 12
	if on("measure_in") and not on("sand_done"):
		glint(Vector2(606, 360))


func _bridge_model() -> void:
	var r := Rect2(630, 520, 300, 90)
	Art.box(self, Rect2(r.position.x, r.end.y - 20, r.size.x, 22), Color("8a6a3a"), 4, Art.INK, 3)
	# two cliffs and the rope bridge
	Art.poly(self, PackedVector2Array([r.position + Vector2(0, 70), r.position + Vector2(0, 20), r.position + Vector2(70, 20), r.position + Vector2(90, 70)]), Color("c49a5a"), Art.INK, 2.5)
	Art.poly(self, PackedVector2Array([r.position + Vector2(210, 70), r.position + Vector2(230, 20), r.position + Vector2(300, 20), r.position + Vector2(300, 70)]), Color("c49a5a"), Art.INK, 2.5)
	var pts := PackedVector2Array()
	for i in 11:
		pts.append(r.position + Vector2(70 + i * 16, 20 + sin(PI * i / 10.0) * 16))
	Art.path(self, pts, Color("6b4526"), 4)
	for i in 10:
		Art.line(self, pts[i] + Vector2(0, -12), pts[i], Color("6b4526"), 1.5)
	var crossed := on("bridge_done")
	for i in 6:
		var px := (r.position.x + 236 + i * 10) if crossed else (r.position.x + 8 + i * 10)
		Art.disc(self, Vector2(px, r.position.y + 10), 4, Bridge.COLORS[i], Art.INK, 1.5)
		Art.line(self, Vector2(px, r.position.y + 14), Vector2(px, r.position.y + 20), Art.INK, 2)
	# the lamp
	var lp := r.position + Vector2(56, 2)
	Art.line(self, lp + Vector2(0, 18), lp + Vector2(0, -6), Art.INK, 2)
	Art.disc(self, lp + Vector2(0, -10), 6, Art.GOLD if on("oil_in") else Color("6a6070"), Art.INK, 1.5)
	if on("oil_in") and not crossed:
		Art.glow(self, lp + Vector2(0, -10), 24, Color(1, 0.85, 0.4, 0.6))
	glint(r.position + Vector2(r.size.x - 6, 4), on("oil_in") and not crossed)


func _dune() -> void:
	draw_colored_polygon(Art.oval_pts(Vector2(220, 610), 130, 50, 24), Color("d8b46a"))
	draw_colored_polygon(Art.oval_pts(Vector2(250, 600), 70, 26, 18), Color("e8c88a"))
	var peek := 0.5 + 0.5 * sin(t * 0.8)
	if peek > 0.7:
		Art.oval(self, Vector2(240, 584), 12, 6, Color("6aa84f"), Art.INK, 2)
		Art.disc(self, Vector2(246, 582), 1.8, Art.INK, Art.CLEAR, 0)


func _door() -> void:
	var frame := Rect2(1044, 168, 112, 312)
	Props.door(self, frame, on("door_open"), Color("c49a5a"), "stone")
	if not on("door_open"):
		for i in 3:
			var c := Vector2(frame.position.x + 28 + i * 28, frame.position.y + 120)
			Art.disc(self, c, 11, Color("e8d3a8"), Art.INK, 2)
		hourglass(self, Vector2(frame.get_center().x, frame.position.y + 96), 44, Color("f0d080"), 0.5)


func draw_item(ci: CanvasItem, id: String, r: Rect2) -> void:
	var k := r.size.x / 70.0
	match id:
		"measure":
			Art.box(ci, Rect2(r.get_center() + Vector2(-20, -18) * k, Vector2(40, 38) * k), Color("b98a57"), 6 * k, Art.INK, 2.5)
			Art.ctext(ci, r.get_center() + Vector2(0, 2) * k, "3", int(26 * k), Art.INK)
		"oil":
			Art.box(ci, Rect2(r.get_center() + Vector2(-14, -10) * k, Vector2(28, 34) * k), Color("e3b24c"), 8 * k, Art.INK, 2.5)
			Art.box(ci, Rect2(r.get_center() + Vector2(-6, -24) * k, Vector2(12, 16) * k), Color("9aa3b5"), 3 * k, Art.INK, 2)


func draw_clue(ci: CanvasItem, id: String, r: Rect2) -> void:
	match id:
		"diary":
			var page := Rect2(r.position + Vector2(50, 0), Vector2(620, 396))
			Art.box(ci, page, Color("f6e8c8"), 10, Art.INK, 3, 6)
			Art.text(ci, page.position + Vector2(36, 36), "旅人的日记", 28)
			var y := page.position.y + 80
			Art.para(ci, Rect2(page.position.x + 36, y, 548, 60), "进门的时候，我把三只沙漏一只一只翻了过来：", 24, Art.INK)
			y += 56
			for c in ["red", "blue", "green"]:
				hourglass(ci, Vector2(page.position.x + 64, y + 34), 44, GLASS_COLORS[c], 0.8)
				Art.text(ci, Vector2(page.position.x + 100, y + 16), "%s：第 %d 分钟翻过来" % [GLASS_NAMES[c], int(TURNED[c])], 26, Art.INK)
				y += 54
			Art.para(ci, Rect2(page.position.x + 36, y + 6, 548, 100),
				"之后每只一漏完，我就立刻把它翻过来。这扇门，只在三只沙漏同时漏完的那一刻打开。", 24, Art.INK)
		"shelf":
			var p := Rect2(r.position + Vector2(90, 10), Vector2(540, 380))
			Art.box(ci, p, Color("4a2e18"), 12, Art.INK, 3, 6)
			var keys := ["blue", "red", "green"]
			for i in 3:
				var c: String = keys[i]
				var base := Vector2(p.position.x + 100 + i * 170, p.position.y + 290)
				hourglass(ci, base, 230, GLASS_COLORS[c], 0.5)
				var plate := Rect2(base + Vector2(-56, 20), Vector2(112, 44))
				Art.box(ci, plate, Color("d9a441"), 6, Art.INK, 2.5)
				Art.ctext(ci, plate.get_center(), "%d 分钟" % int(GLASSES[c]), 26, Art.INK)
