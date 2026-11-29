extends "res://scripts/room_kit.gd"
## Room 25 - the hall of mirrors (chapter five opens: adults).
## Mirror-makers' register (logic grid 5 x 4, 12 clues) -> the lectern drawer: a matchbox.
## Matchbox at the candelabra: the matches spell 76+5=12; move exactly two -> 18-6=12 ->
## the last match lights the candles.
## The big mirror is shattered: sliding puzzle 4 x 4 (60-move scramble) -> it is whole again,
## and in the candlelight it shows what hangs BEHIND the player: the door code board.
## The aha: a mirror swaps left and right - the digits come in reverse order and each one is
## flipped (a mirrored 2 looks like 5 and the other way round; 0 and 8 stay). The mirror
## shows 2805, so the code is 2085.

const LogicGrid = preload("res://scripts/puzzles/logic_grid.gd")
const Matches = preload("res://scripts/puzzles/matches.gd")
const Slide = preload("res://scripts/puzzles/slide.gd")

const REGISTER := {"title": "镜匠名册", "help": "五面古镜从左到右排成一排。读线索，把表格填完整",
	"positions": ["1号镜", "2号镜", "3号镜", "4号镜", "5号镜"],
	"cats": [{"name": "镜匠", "values": ["老秦", "阿柳", "白婆婆", "小顾", "胡师傅"]},
		{"name": "镜框", "values": ["金框", "银框", "铜框", "木框", "玉框"]},
		{"name": "镜中", "values": ["月亮", "烛火", "白鸽", "古钟", "玫瑰"]},
		{"name": "宝石", "values": ["红宝石", "蓝宝石", "绿松石", "珍珠", "紫水晶"]}],
	"clues": [
		{"text": "银框镜和镶紫水晶的镜子紧挨着。", "type": "next", "a": "银框", "b": "紫水晶"},
		{"text": "铜框的那面镜子里照出了古钟。", "type": "same", "a": "铜框", "b": "古钟"},
		{"text": "从照出玫瑰的往右数 4 面，是照出白鸽的。", "type": "gap", "a": "白鸽", "b": "玫瑰", "k": 4},
		{"text": "小顾做的镜子紧挨在银框镜左边。", "type": "left", "a": "小顾", "b": "银框"},
		{"text": "胡师傅做的镜子紧挨在老秦做的镜子左边。", "type": "left", "a": "胡师傅", "b": "老秦"},
		{"text": "镶珍珠的镜子里照出了玫瑰。", "type": "same", "a": "珍珠", "b": "玫瑰"},
		{"text": "镶蓝宝石的镜子不是玉框的。", "type": "not_same", "a": "蓝宝石", "b": "玉框"},
		{"text": "玉框的镜子和银框的镜子不挨着。", "type": "not_next", "a": "玉框", "b": "银框"},
		{"text": "照出烛火的镜子是阿柳做的。", "type": "same", "a": "烛火", "b": "阿柳"},
		{"text": "银框镜在木框镜左边（不一定紧挨着）。", "type": "before", "a": "银框", "b": "木框"},
		{"text": "白婆婆做的镜子紧挨在照出烛火的镜子左边。", "type": "left", "a": "白婆婆", "b": "烛火"},
		{"text": "木框的镜子紧挨在镶红宝石的镜子左边。", "type": "left", "a": "木框", "b": "红宝石"}],
	"solution": [["小顾", "白婆婆", "阿柳", "胡师傅", "老秦"], ["金框", "银框", "木框", "铜框", "玉框"],
		["玫瑰", "月亮", "烛火", "古钟", "白鸽"], ["珍珠", "蓝宝石", "紫水晶", "红宝石", "绿松石"]]}
const MATCHES := {"equation": "76+5=12", "moves": 2, "answers": ["18-6=12"], "title": "火柴盒里的算式",
	"help": "正好移动两根火柴，让等式成立。最后一根火柴，就留给蜡烛"}
const SHARDS := {"n": 4, "scramble": 60, "seed": 2525, "style": "picture", "title": "碎镜拼图",
	"help": "点一块碎片，它会滑向空位。把十五块碎片按顺序拼回去"}
## The code board that hangs behind the player, and what a mirror makes of each digit.
const CODE := [2, 0, 8, 5]
const MIRRORED := {0: 0, 1: 1, 2: 5, 5: 2, 8: 8}


func room_items() -> Dictionary:
	return {"matchbox": {"name": "火柴盒", "desc": "一个小火柴盒，里面的火柴摆成了一道算式。"}}


func room_clues() -> Dictionary:
	return {"note": "地上的字条", "mirror": "镜子里的影子"}


func intro() -> String:
	return "最后一章，谜语之心。这里是镜之回廊：到处都是镜子，到处都是我们自己。小心，镜子里的东西，未必是它本来的样子。"


func setup() -> void:
	animated = true
	add_spot("left_mirror", Rect2(140, 60, 130, 170))
	add_spot("right_mirror", Rect2(820, 60, 130, 170))
	add_spot("lectern", Rect2(160, 290, 170, 200))
	add_spot("candles", Rect2(390, 220, 110, 260))
	add_spot("mirror", Rect2(520, 80, 230, 400))
	add_spot("note", Rect2(770, 520, 130, 80))
	add_spot("vase", Rect2(890, 330, 100, 150))
	add_spot("door", Rect2(1030, 150, 140, 340))


func on_tap(id: String) -> void:
	match id:
		"left_mirror":
			say("镜子里的咕咕冲你眨了眨眼——等等，那就是咕咕自己。", "wow")
		"right_mirror":
			say("这是一面哈哈镜，把人照得又高又瘦，像根面条。")
		"vase":
			say("花瓶里插着银色的玫瑰。在镜子里看，它们像是开在另一个房间。")
		"note":
			show_clue("note")
		"lectern":
			if on("register_done"):
				say("名册已经对上了，讲台的抽屉开着。")
			else:
				open_puzzle("res://scripts/puzzles/logic_grid.gd", REGISTER, func() -> void:
					turn_on("register_done")
					sfx("open")
					give("matchbox")
					say("名册合上的一瞬间，讲台的小抽屉弹开了，里面有一个【火柴盒】。", "happy"))
		"candles":
			if on("lit"):
				say("烛光在镜子之间来回反射，整条回廊都亮了。")
			elif on("box_out"):
				open_puzzle("res://scripts/puzzles/matches.gd", MATCHES, _light)
			else:
				say("一座银烛台，上面的蜡烛都没点着。", "think")
		"mirror":
			if not on("mirror_whole"):
				open_puzzle("res://scripts/puzzles/slide.gd", SHARDS, func() -> void:
					turn_on("mirror_whole")
					sfx("bell", 1.4)
					say("最后一块碎片归位，大镜子又变得光溜溜的了！" + ("镜子里好像照出了什么……" if on("lit") else "可惜屋里太暗，看不清镜子里有什么。"), "wow"))
			elif not on("lit"):
				say("大镜子拼好了，可是屋里太暗，看不清镜子里有什么。要是能点上蜡烛就好了。", "think")
			else:
				show_clue("mirror")
		"door":
			if on("door_open"):
				return
			lock(CODE, "镜之门", _open_door, "四个转轮，什么提示也没有")


func _light() -> void:
	turn_on("lit")
	sfx("pop")
	say("等式成立了！火柴盒里多出的那根火柴“嚓”地一声着了，蜡烛一根根亮起来。", "happy")


func _open_door() -> void:
	turn_on("door_open")
	sfx("unlock")
	say("门开了！原来镜子里的影子，要倒过来、翻过来看才是真的。", "happy")
	escape()


func on_use(item: String, id: String) -> bool:
	if item == "matchbox" and id == "candles":
		drop("matchbox")
		turn_on("box_out")
		sfx("use")
		say("火柴盒放在烛台上，抽开一看——火柴摆成了一道算式，盒盖上写着：“只动两根。”")
		open_puzzle("res://scripts/puzzles/matches.gd", MATCHES, _light)
		return true
	return false


func hints() -> Array:
	return [
		{"done": clues.has("note"), "spot": "note", "tips": ["大镜子脚下的地上有一张字条。"]},
		{"done": on("register_done"), "spot": "lectern", "puzzle": "logic_grid", "auto": true, "tips": [
			"讲台上的镜匠名册是一道排排看。“往右数 4 面”只能是从 1 号到 5 号：玫瑰在 1 号，白鸽在 5 号。",
			"照出烛火的是阿柳做的，白婆婆紧挨在它左边；胡师傅又紧挨在老秦左边。这两对镜匠只能怎么摆？再结合银框、木框、玉框的位置。",
			"答案：镜匠 小顾、白婆婆、阿柳、胡师傅、老秦；镜框 金、银、木、铜、玉；镜中 玫瑰、月亮、烛火、古钟、白鸽；宝石 珍珠、蓝宝石、紫水晶、红宝石、绿松石。"]},
		{"done": on("box_out"), "spot": "candles", "tips": ["火柴盒该给蜡烛用：先点右边格子里的火柴盒，再点烛台。"]},
		{"done": on("lit"), "spot": "candles", "puzzle": "matches", "auto": true, "tips": [
			"76+5=12 要移动正好两根。试着让左边变成减法：把加号的竖棍拿走。",
			"加号的竖棍拿走变成减号；7 去掉上面一横就成了 1。这两根放到哪里，能让 6 和 5 各多一根？",
			"6 加一根变 8，5 加一根变 6：18 − 6 = 12。"]},
		{"done": on("mirror_whole"), "spot": "mirror", "puzzle": "slide", "auto": true, "tips": [
			"大镜子碎成了十五块。先把第一行 1、2、3、4 拼好，再拼第二行。",
			"每一行的最后两块要一起进位：先把 4 放到 3 的位置下面，再让 3 和 4 一起转上去。最后两行一列一列地拼。",
			"实在拼不动，再点一次灯泡让咕咕演示。"]},
		{"done": clues.has("mirror"), "spot": "mirror", "tips": ["镜子拼好了，蜡烛也亮了。看看镜子里照出了什么。"]},
		{"done": on("door_open"), "spot": "door", "puzzle": "code_lock", "auto": true, "tips": [
			"字条说密码挂在你身后。镜子照出来的正是你身后的东西——可镜子会把左右颠倒过来。",
			"所以镜子里的数要从右往左读，而且每个数字自己也翻了个面：镜子里的 2 其实是 5，5 其实是 2，0 和 8 不变。",
			"镜子里看到 2805。倒过来是 5082，再把每个数翻回来：2085。"]},
	]


func walkthrough() -> Array:
	return [
		["tap", "note"], ["tap", "lectern"], ["solve"], ["use", "matchbox", "candles"], ["solve"],
		["tap", "mirror"], ["solve"], ["tap", "mirror"], ["tap", "door"], ["solve"],
	]


## What the mirror shows must be a different, valid-looking number, and reading it back
## (reverse order, flip each digit) must give the code.
static func mirror_view(code: Array) -> Array:
	var seen: Array = []
	for i in range(code.size() - 1, -1, -1):
		seen.append(MIRRORED[int(code[i])])
	return seen


static func selftest() -> Array:
	var errors: Array = []
	for d in CODE:
		if not MIRRORED.has(int(d)):
			errors.append("room25: digit %d does not look like a digit in a mirror" % int(d))
	if errors.is_empty():
		var seen := mirror_view(CODE)
		if seen == CODE:
			errors.append("room25: the mirror shows the code itself, the twist is lost")
		var only_reversed := CODE.duplicate()
		only_reversed.reverse()
		if seen == only_reversed:
			errors.append("room25: flipping the digits changes nothing")
		if mirror_view(seen) != CODE:
			errors.append("room25: reading the mirror back does not give the code")
	for line in LogicGrid.check_params(REGISTER):
		errors.append("room25 register: " + line)
	for line in Matches.check_params(MATCHES):
		errors.append("room25 matches: " + line)
	for line in Slide.check_params(SHARDS):
		errors.append("room25 shards: " + line)
	return errors


# --------------------------------------------------------------------- drawing

func draw_room() -> void:
	backdrop("diamond", Color("525d74"), "tiles", Color("cdd4e0"), 480, 25)
	var dim := 0.0 if on("lit") else 0.28
	_wall_mirror(self, Rect2(150, 70, 110, 150), false)
	_wall_mirror(self, Rect2(830, 70, 110, 150), true)
	_lectern()
	_candelabra()
	_big_mirror()
	_vase()
	Props.door(self, Rect2(1044, 168, 112, 312), on("door_open"), Color("8a93a6"), "arch")
	_note()
	if dim > 0.0:
		draw_rect(Rect2(-640, -400, 2560, 1200), Color(0.05, 0.05, 0.12, dim))


func _wall_mirror(ci: CanvasItem, r: Rect2, funny: bool) -> void:
	var c := r.get_center()
	Art.oval(ci, c, r.size.x * 0.5, r.size.y * 0.5, Color("c9ced6"), Art.INK, 4)
	Art.oval(ci, c, r.size.x * 0.5 - 10, r.size.y * 0.5 - 10, Color("a8c4dc") if not funny else Color("b8d0c8"), Art.INK, 2)
	if funny:
		Art.oval(ci, c + Vector2(0, 6), 10, 44, Color(0.3, 0.6, 0.65, 0.5), Art.CLEAR, 0)
	else:
		Art.owl(ci, c + Vector2(0, 14), 0.5, "happy" if fmod(t, 4.0) < 2.0 else "normal")
	Art.line(ci, c + Vector2(-26, -40), c + Vector2(-8, -54), Color(1, 1, 1, 0.6), 4)


func _lectern() -> void:
	var r := Rect2(170, 300, 150, 190)
	Art.shadow(self, Vector2(r.get_center().x, r.end.y + 2), 80, 10)
	Art.poly(self, PackedVector2Array([Vector2(196, 490), Vector2(212, 352), Vector2(278, 352), Vector2(294, 490)]), Color("6b4a3a"), Art.INK, 3)
	Art.poly(self, PackedVector2Array([Vector2(166, 340), Vector2(324, 316), Vector2(330, 352), Vector2(160, 370)]), Color("8a5a3a"), Art.INK, 3)
	# the register lying open
	Art.poly(self, PackedVector2Array([Vector2(184, 336), Vector2(246, 326), Vector2(248, 346), Vector2(186, 356)]), Color("f6efe0"), Art.INK, 2)
	Art.poly(self, PackedVector2Array([Vector2(246, 326), Vector2(308, 318), Vector2(310, 338), Vector2(248, 346)]), Color("f6efe0"), Art.INK, 2)
	Art.box(self, Rect2(214, 400, 62, 22), Color("5a3a2a"), 3, Art.INK, 2)
	if on("register_done"):
		Art.box(self, Rect2(220, 418, 50, 14), Color("2a1b12"), 2, Art.INK, 2)
	glint(Vector2(316, 310), not on("register_done"))


func _candelabra() -> void:
	var base := Vector2(445, 476)
	Art.shadow(self, base + Vector2(0, 2), 40, 8)
	Art.box(self, Rect2(base + Vector2(-30, -12), Vector2(60, 12)), Color("c9ced6"), 4, Art.INK, 3)
	Art.box(self, Rect2(base + Vector2(-5, -200), Vector2(10, 190)), Color("c9ced6"), 3, Art.INK, 2.5)
	Art.arc(self, base + Vector2(0, -200), 36, 0.0, PI, Color("c9ced6"), 6)
	Art.arc(self, base + Vector2(0, -200), 36, 0.0, PI, Art.INK, 2)
	for x in [-36, 0, 36]:
		Props.candle(self, base + Vector2(x, -200 - (16 if x == 0 else 0)), 0.6, t + x, on("lit"))
	if on("box_out") and not on("lit"):
		Art.box(self, Rect2(base + Vector2(18, -26), Vector2(30, 16)), Color("d9443a"), 2, Art.INK, 2)
	glint(base + Vector2(46, -240), on("box_out") and not on("lit"))


func _big_mirror() -> void:
	var frame := Rect2(530, 90, 210, 360)
	Art.shadow(self, Vector2(frame.get_center().x, 482), 120, 12)
	# stand
	Art.line(self, Vector2(560, 440), Vector2(540, 482), Art.INK, 8)
	Art.line(self, Vector2(710, 440), Vector2(730, 482), Art.INK, 8)
	Art.box(self, frame, Color("c9ced6"), 100, Art.INK, 4)
	var glass := frame.grow(-14)
	Art.box(self, glass, Color("8fb0c8"), 92, Art.INK, 2)
	if not on("mirror_whole"):
		var c := glass.get_center()
		for i in 9:
			var a := TAU * i / 9.0 + 0.3
			Art.line(self, c, c + Vector2(cos(a) * 100, sin(a) * 170), Color(1, 1, 1, 0.75), 2)
		Art.ring(self, c, 36, Color(1, 1, 1, 0.6), 2)
		Art.ring(self, c, 80, Color(1, 1, 1, 0.4), 2)
		glint(Vector2(frame.end.x - 10, frame.position.y + 30))
		return
	if on("lit"):
		var inner := Rect2(glass.position + Vector2(24, 70), glass.size - Vector2(48, 140))
		draw_set_transform(Vector2(inner.get_center().x * 2.0, 0), 0.0, Vector2(-1, 1))
		behind(self, inner, t)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		glint(Vector2(frame.end.x - 10, frame.position.y + 30), not clues.has("mirror"))
	Art.line(self, glass.position + Vector2(30, 60), glass.position + Vector2(60, 20), Color(1, 1, 1, 0.6), 5)


func _vase() -> void:
	Props.vase(self, Vector2(940, 476), 1.1, Color("8a93a6"))
	for k in 3:
		var tip := Vector2(920 + k * 20, 360 - (k % 2) * 16)
		Art.line(self, Vector2(940, 400), tip, Color("4a6a5a"), 3)
		Art.disc(self, tip, 9, Color("dfe4ea"), Art.INK, 2)


func _note() -> void:
	Props.paper(self, Vector2(834, 560), Vector2(90, 46), 0.18, Color("fffaf0"))
	glint(Vector2(876, 532), not clues.has("note"))


## The wall BEHIND the player as it really is (the mirror draws it flipped): the code board,
## a little clock and a window.
static func behind(ci: CanvasItem, r: Rect2, time := 0.0) -> void:
	Art.grad(ci, r, Color("3a2e48"), Color("4a3a5a"))
	var k := r.size.x / 300.0
	var board := Rect2(r.position + Vector2(30, 34) * k, Vector2(240, 120) * k)
	Art.box(ci, board, Color("2a2340"), 10 * k, Color("c9ced6"), 4 * k)
	ci.draw_string(Art.FONT, board.position + Vector2(18, 30) * k, "门的密码", Art.L, -1, int(24 * k), Art.CREAM)
	for i in CODE.size():
		seg_digit(ci, board.position + Vector2(36 + i * 56, 82) * k, 34 * k, int(CODE[i]), Color("ffd76a"))
	# clock
	var cc := r.position + Vector2(76, 210) * k
	Art.disc(ci, cc, 40 * k, Art.CREAM, Art.INK, 3 * k)
	for h in [12, 3, 6, 9]:
		var a: float = -PI / 2 + TAU * h / 12.0
		var p := cc + Vector2(cos(a), sin(a)) * 28 * k
		var s := str(h)
		var w := Art.FONT.get_string_size(s, Art.L, -1, int(18 * k)).x
		ci.draw_string(Art.FONT, p + Vector2(-w * 0.5, 7 * k), s, Art.L, -1, int(18 * k), Art.INK)
	Art.line(ci, cc, cc + Vector2(0, -24) * k, Art.INK, 3 * k)
	Art.line(ci, cc, cc + Vector2(16, 6) * k, Art.INK, 3 * k)
	# window with the moon on the right
	var win := Rect2(r.position + Vector2(170, 170) * k, Vector2(100, 90) * k)
	Art.box(ci, win, Color("1b1f4a"), 6 * k, Color("8a5529"), 5 * k)
	Art.disc(ci, win.position + Vector2(72, 30) * k, 14 * k, Color("fff3c4"), Art.CLEAR, 0)
	ci.draw_string(Art.FONT, r.position + Vector2(36, 300) * k, "——墨", Art.L, -1, int(20 * k), Color(1, 1, 1, 0.7))


## A seven-segment digit centred on c, h tall.
static func seg_digit(ci: CanvasItem, c: Vector2, h: float, d: int, col: Color) -> void:
	var w := h * 0.55
	var segs: String = Matches.SEGMENTS[d]
	var pts := {"a": [Vector2(-w / 2, -h / 2), Vector2(w / 2, -h / 2)], "b": [Vector2(w / 2, -h / 2), Vector2(w / 2, 0)],
		"c": [Vector2(w / 2, 0), Vector2(w / 2, h / 2)], "d": [Vector2(-w / 2, h / 2), Vector2(w / 2, h / 2)],
		"e": [Vector2(-w / 2, 0), Vector2(-w / 2, h / 2)], "f": [Vector2(-w / 2, -h / 2), Vector2(-w / 2, 0)],
		"g": [Vector2(-w / 2, 0), Vector2(w / 2, 0)]}
	for s in "abcdefg":
		var on := segs.contains(s)
		var ab: Array = pts[s]
		Art.line(ci, c + ab[0], c + ab[1], col if on else Color(col, 0.12), maxf(2.0, h * 0.13))


func draw_item(ci: CanvasItem, id: String, r: Rect2) -> void:
	var k := r.size.x / 70.0
	if id == "matchbox":
		var b := Rect2(r.get_center() - Vector2(26, 16) * k, Vector2(52, 32) * k)
		Art.box(ci, b, Color("d9443a"), 4 * k, Art.INK, 2)
		Art.box(ci, b.grow(-6 * k), Color("f2c97d"), 2 * k, Art.INK, 1.5)
		for i in 3:
			Art.line(ci, b.position + Vector2(12 + i * 12, 10) * k, b.position + Vector2(12 + i * 12, 24) * k, Color("8a5a2a"), 2.5 * k)


func draw_clue(ci: CanvasItem, id: String, r: Rect2) -> void:
	match id:
		"note":
			var p := Rect2(r.position + Vector2(110, 40), Vector2(500, 300))
			Art.box(ci, p, Color("fffaf0"), 8, Art.INK, 3, 6)
			Art.para(ci, Rect2(p.position + Vector2(40, 46), Vector2(420, 180)),
				"门的密码，我挂在你身后的墙上了。\n可惜，你永远也转不过身去。", 30, Art.INK, Art.C, true)
			Art.text(ci, p.position + Vector2(330, 250), "——墨", 28, Color("7a6a8c"))
		"mirror":
			var frame := Rect2(r.position + Vector2(170, 0), Vector2(380, 396))
			Art.box(ci, frame, Color("c9ced6"), 40, Art.INK, 4)
			var inner := frame.grow(-26)
			ci.draw_set_transform(Vector2(inner.get_center().x * 2.0, 0), 0.0, Vector2(-1, 1))
			behind(ci, inner)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			Art.line(ci, inner.position + Vector2(20, 60), inner.position + Vector2(70, 14), Color(1, 1, 1, 0.5), 6)
