extends "res://scripts/room_kit.gd"
## Room 13 - the cellar storeroom (chapter three opens: ages 12 and up).
## Crates piled over the corner (sliding blocks, 11 moves) -> an old chest: nine gold coins
## and 墨's note "one is fake, heavier". Coin bag on the balance (9 coins, 2 weighings,
## against an adversary) -> the fake coin. Crack it in the vice -> a paper strip: "the gate
## code is the bottom row of the jar square, left to right".
## Jar shelf: 4 x 4 KenKen on the jar lids -> bottom row 3 1 4 2 -> the iron gate.
## Red herring: the shopping list nailed to a barrel is full of numbers and means nothing.

const Unblock = preload("res://scripts/puzzles/unblock.gd")
const Coins = preload("res://scripts/puzzles/coins.gd")
const Latin = preload("res://scripts/puzzles/latin.gd")

const CRATES := {"title": "挪开木箱", "min_moves": 11,
	"help": "木箱只能顺着长边滑。把带铁角的旧宝箱从右边的缺口推出来！",
	"blocks": [[1, 2, 2, "h"], [4, 3, 2, "h"], [2, 3, 2, "v"], [3, 2, 3, "v"], [2, 5, 3, "h"], [5, 0, 3, "v"], [1, 0, 2, "h"], [2, 1, 2, "h"], [4, 1, 2, "v"]],
	"solution": [[0, -1], [4, -2], [6, -1], [7, -2], [2, -3], [3, -2], [1, -3], [3, 3], [5, 3], [8, -1], [0, 4]]}
const COINS := {"n": 9, "weighings": 2, "mode": "heavy", "title": "九枚金币",
	"help": "有一枚假金币，里面灌了铅，比真的重一点。天平只许用两次！"}
const JARS := {"n": 4, "title": "腌菜坛子阵", "variant": "kenken",
	"help": "每行每列都是 1 到 4。框里的数照着符号算，正好等于左上角的数",
	"givens": "................", "solution": "2413432112343142",
	"cages": [{"cells": [0, 4], "op": "÷", "target": 2}, {"cells": [1, 2], "op": "+", "target": 5},
		{"cells": [3, 6, 7], "op": "×", "target": 6}, {"cells": [5, 9, 13], "op": "+", "target": 6},
		{"cells": [10, 11, 14], "op": "×", "target": 48}, {"cells": [8, 12], "op": "-", "target": 2},
		{"cells": [15], "op": "=", "target": 2}]}
const GATE_ROW := 3                  # the strip says: the bottom row
const GATE_CODE := [3, 1, 4, 2]
## The red herring.
const SHOPPING := [["土豆", 12], ["洋葱", 7], ["苹果", 25], ["奶酪", 3]]


func room_items() -> Dictionary:
	return {
		"bag": {"name": "金币袋", "desc": "一个小布袋，里面装着九枚一模一样的金币。"},
		"fake": {"name": "假金币", "desc": "比别的金币重一点点的那一枚。里面好像有东西？"},
	}


func room_clues() -> Dictionary:
	return {"list": "木桶上的采购单", "note": "宝箱里的纸条", "strip": "假金币里的纸卷", "jars": "坛子阵"}


func intro() -> String:
	return "活板门下面是又冷又潮的地窖，欢迎来到地下迷宫！从这一章开始，有的纸条看起来很有用，其实是在捣乱——要分清哪些线索才是真的。"


func setup() -> void:
	animated = true
	add_spot("lantern", Rect2(560, 30, 90, 110))
	add_spot("jars", Rect2(140, 70, 300, 270))
	add_spot("cheese", Rect2(140, 360, 190, 140))
	add_spot("barrel", Rect2(350, 330, 130, 175))
	add_spot("list", Rect2(368, 370, 80, 70))
	add_spot("crates", Rect2(500, 240, 260, 260))
	add_spot("scale", Rect2(780, 300, 170, 200))
	add_spot("vice", Rect2(780, 190, 170, 100))
	add_spot("mouse", Rect2(960, 450, 60, 50))
	add_spot("gate", Rect2(1010, 110, 160, 390))


func on_tap(id: String) -> void:
	match id:
		"lantern":
			say("一盏昏黄的油灯，火苗一跳一跳的。地窖里的影子也跟着晃来晃去。")
		"cheese":
			say("一整排大奶酪，闻起来有点臭……这是奶酪正在变香的味道！")
		"mouse":
			say("墙角有个老鼠洞，里面黑漆漆的。看来这里的奶酪很受欢迎。")
		"barrel", "list":
			show_clue("list")
		"jars":
			if on("jars_done"):
				show_clue("jars")
			else:
				open_puzzle("res://scripts/puzzles/latin.gd", JARS, func() -> void:
					turn_on("jars_done")
					clues.append("jars")
					changed()
					say("十六个坛子的数字都填好了！坛子阵已经记进线索本。", "happy"))
		"crates":
			if on("crates_done"):
				if not on("chest_open"):
					turn_on("chest_open")
					sfx("open")
					give("bag")
					say("旧宝箱里有一袋金币，还有一张纸条。拿到了【金币袋】！", "happy")
					show_clue("note")
				else:
					show_clue("note")
			else:
				open_puzzle("res://scripts/puzzles/unblock.gd", CRATES, func() -> void:
					turn_on("crates_done")
					sfx("open")
					say("旧宝箱被推出来了！点一下宝箱，打开看看。", "happy"))
		"scale":
			if on("coins_done"):
				say("天平静静地停着，九枚金币已经比过了。")
			elif not on("bag_on"):
				say("一架老天平，两个秤盘空空的。旁边写着：“只许称两次。”", "think")
			else:
				open_puzzle("res://scripts/puzzles/coins.gd", COINS, func() -> void:
					turn_on("coins_done")
					give("fake")
					say("找到了！这枚金币沉甸甸的。拿到了【假金币】——它里面好像是空心的？", "wow"))
		"vice":
			if on("cracked"):
				show_clue("strip")
			else:
				say("工作台上夹着一把老虎钳，用它夹什么东西都能夹得开。", "think")
		"gate":
			if not clues.has("strip"):
				say("一道铁栅门，门上挂着四位数的密码锁。", "think")
			lock(GATE_CODE, "铁栅门的密码锁", func() -> void:
				turn_on("gate_open")
				sfx("unlock")
				say("咔嚓——铁栅门打开了！", "happy")
				escape())


func on_use(item: String, id: String) -> bool:
	if item == "bag" and id == "scale":
		drop("bag")
		turn_on("bag_on")
		sfx("use")
		say("九枚金币倒在了天平旁边。点一下天平开始称吧，只有两次机会！", "happy")
		return true
	if item == "fake" and id == "vice":
		drop("fake")
		turn_on("cracked")
		sfx("pop")
		say("老虎钳一夹，假金币“咔”地裂成两半，里面卷着一张小纸条！", "wow")
		show_clue("strip")
		return true
	return false


func hints() -> Array:
	return [
		{"done": on("crates_done"), "spot": "crates", "puzzle": "unblock", "auto": true, "tips": [
			"角落里的木箱堆得乱七八糟，后面好像压着一个旧宝箱。点开木箱堆，把宝箱挪出来。",
			"宝箱要从右边出去，挡在它右边的是那只竖着的长箱子。先想办法让长箱子能往上或往下让开。",
			"一共要挪 11 次。实在想不出来，可以让咕咕演示一遍。"]},
		{"done": on("chest_open"), "spot": "crates", "tips": ["宝箱推出来了，点一下它，看看里面有什么。"]},
		{"done": on("bag_on"), "spot": "scale", "tips": ["把金币放到天平那儿：先点金币袋，再点天平。"]},
		{"done": on("coins_done"), "spot": "scale", "puzzle": "coins", "auto": true, "tips": [
			"九枚金币只称两次。关键是：天平每次有三种结果——左边重、右边重、一样重。",
			"把九枚分成三组，每组三枚。先拿两组放上去称：哪边重，假币就在哪组；一样重，假币就在没上秤的那组。",
			"第二次从那三枚里拿两枚，一边一枚：重的那枚就是假币；一样重，就是剩下的那一枚。"]},
		{"done": on("cracked"), "spot": "vice", "tips": ["假金币里面是空心的。用工作台上的老虎钳夹开它：先点假金币，再点老虎钳。"]},
		{"done": on("jars_done"), "spot": "jars", "puzzle": "latin", "auto": true, "tips": [
			"架子上的坛子排成 4 × 4。每行每列都是 1 到 4，每个框里的数按符号算出来要等于框角上的数。",
			"右下角单独一格写着“2”，它就是 2。“48×”的三格只能是 4、4、3 那样的组合……从最确定的框开始。",
			"答案从上到下：2413、4321、1234、3142。"]},
		{"done": on("gate_open"), "spot": "gate", "puzzle": "code_lock", "auto": true, "tips": [
			"木桶上的采购单只是一张普通的购物清单，跟密码没关系！真正的线索在假金币里的小纸条上。",
			"纸条说：大门的密码是坛子阵最下面一行，从左往右读。",
			"坛子阵最下面一行是 3、1、4、2。密码是 3142。"]},
	]


func walkthrough() -> Array:
	return [
		["tap", "list"], ["tap", "crates"], ["solve"], ["tap", "crates"], ["use", "bag", "scale"],
		["tap", "scale"], ["solve"], ["use", "fake", "vice"], ["tap", "jars"], ["solve"],
		["tap", "gate"], ["solve"],
	]


static func selftest() -> Array:
	var errors: Array = []
	var row: Array = []
	for c in 4:
		row.append(int(str(JARS.solution)[GATE_ROW * 4 + c]))
	if row != GATE_CODE:
		errors.append("room13: the jar square's bottom row is %s, the gate code %s" % [str(row), str(GATE_CODE)])
	var herring: Array = []
	for item: Array in SHOPPING:
		herring.append(int(item[1]))
	if herring.slice(0, 4) == GATE_CODE:
		errors.append("room13: the red herring happens to be the code")
	for line in Unblock.check_params(CRATES):
		errors.append("room13 crates: " + line)
	for line in Coins.check_params(COINS):
		errors.append("room13 coins: " + line)
	for line in Latin.check_params(JARS):
		errors.append("room13 jars: " + line)
	return errors


# --------------------------------------------------------------------- drawing

func draw_room() -> void:
	backdrop("stone", Color("5d5a62"), "dirt", Color("6a5642"), 500.0, 13)
	Art.grad(self, Rect2(-640, -400, 2560, 560), Color(0.05, 0.04, 0.08, 0.55), Color(0.05, 0.04, 0.08, 0.0))
	# beams
	Art.wood(self, Rect2(-640, 0, 2560, 30), Color("4a3424"), 30, false, 13)
	draw_rect(Rect2(-640, 28, 2560, 4), Art.INK)
	for x in [480.0, 980.0]:
		Art.wood(self, Rect2(x, 30, 24, 470), Color("4a3424"), 24, true, int(x))
		draw_rect(Rect2(x, 30, 24, 470), Art.INK, false, 2.0)
	_lantern()
	_jar_shelf()
	_cheese()
	_barrel()
	_vice()
	_crates()
	_scale()
	_gate()
	# mouse hole
	Art.poly(self, Art.oval_pts(Vector2(990, 498), 22, 26).slice(18, 36) + PackedVector2Array([Vector2(1012, 498)]), Color("1a1418"), Art.INK, 2)
	if fmod(t, 6.0) < 1.2:
		Art.disc(self, Vector2(984, 486), 2.5, Color("ffe08a"), Art.CLEAR, 0)
		Art.disc(self, Vector2(994, 486), 2.5, Color("ffe08a"), Art.CLEAR, 0)


func _lantern() -> void:
	var c := Vector2(605, 92)
	Art.line(self, Vector2(605, 30), Vector2(605, 58), Art.INK, 3)
	var flick := 0.85 + 0.15 * sin(t * 7.0) * sin(t * 3.1)
	Art.glow(self, c, 230 * flick, Color(1, 0.8, 0.45, 0.35))
	Art.box(self, Rect2(c.x - 22, c.y - 30, 44, 56), Color(1, 0.85, 0.5, 0.75), 8, Art.INK, 3)
	Art.oval(self, c + Vector2(0, 4), 7, 13 * flick, Art.GOLD, Art.ORANGE, 2)
	Art.box(self, Rect2(c.x - 28, c.y - 38, 56, 10), Color("3a3a40"), 3, Art.INK, 2)
	Art.box(self, Rect2(c.x - 28, c.y + 24, 56, 10), Color("3a3a40"), 3, Art.INK, 2)


func _jar_shelf() -> void:
	var r := Rect2(150, 80, 280, 250)
	Art.box(self, r, Color("6b4526"), 6, Art.INK, 3)
	Art.box(self, r.grow(-8), Color("3a2414"), 4, Art.INK, 2)
	var sol := str(JARS.solution)
	for i in 16:
		var cx := r.position.x + 40 + (i % 4) * 66
		var cy := r.position.y + 50 + (i / 4) * 58
		var jar := Color("b07a4a") if (i % 3) else Color("8a9a6a")
		Art.oval(self, Vector2(cx, cy + 6), 22, 18, jar, Art.INK, 2.5)
		Art.box(self, Rect2(cx - 14, cy - 18, 28, 12), Color("e8dcc0"), 3, Art.INK, 2)
		if on("jars_done"):
			Art.ctext(self, Vector2(cx, cy + 8), sol[i], 18, Art.INK)
	for k in 4:
		Art.box(self, Rect2(r.position.x + 6, r.position.y + 74 + k * 58, r.size.x - 12, 8), Color("8a5a3a"), 2, Art.INK, 2)
	glint(Vector2(r.end.x - 6, r.position.y + 10), not on("jars_done"))


func _cheese() -> void:
	for i in 3:
		var c := Vector2(180 + i * 56, 470 - (i % 2) * 6)
		Art.oval(self, c + Vector2(0, 14), 30, 12, Color("d9a43a"), Art.INK, 2.5)
		Art.box(self, Rect2(c.x - 30, c.y - 14, 60, 28), Color("f2c14e"), 2, Art.CLEAR, 0)
		Art.line(self, Vector2(c.x - 30, c.y - 14), Vector2(c.x - 30, c.y + 14), Art.INK, 2.5)
		Art.line(self, Vector2(c.x + 30, c.y - 14), Vector2(c.x + 30, c.y + 14), Art.INK, 2.5)
		Art.oval(self, c + Vector2(0, -14), 30, 12, Color("ffd76a"), Art.INK, 2.5)
		Art.disc(self, c + Vector2(-8, -14), 3, Color("e0b048"), Art.CLEAR, 0)
	Art.oval(self, Vector2(236, 412), 30, 12, Color("ffd76a"), Art.INK, 2.5)
	Art.box(self, Rect2(206, 412, 60, 24), Color("f2c14e"), 2, Art.CLEAR, 0)
	Art.line(self, Vector2(206, 412), Vector2(206, 436), Art.INK, 2.5)
	Art.line(self, Vector2(266, 412), Vector2(266, 436), Art.INK, 2.5)


func _barrel() -> void:
	Props.barrel(self, Rect2(356, 340, 116, 160), Color("8a5a3a"))
	Props.paper(self, Vector2(408, 404), Vector2(64, 50), 0.08, Color("f8f1dc"))
	Art.disc(self, Vector2(406, 382), 3, Color("9aa3b5"), Art.INK, 1.5)
	glint(Vector2(442, 382), not clues.has("list"))


func _vice() -> void:
	var r := Rect2(790, 230, 150, 20)
	Art.box(self, Rect2(r.position.x, r.position.y, r.size.x, 18), Color("7a4a32"), 4, Art.INK, 3)
	Art.box(self, Rect2(r.position.x + 10, r.position.y + 18, 12, 40), Color("5a3a22"), 2, Art.INK, 2)
	Art.box(self, Rect2(r.end.x - 22, r.position.y + 18, 12, 40), Color("5a3a22"), 2, Art.INK, 2)
	# the vice
	Art.box(self, Rect2(820, 196, 30, 34), Color("5a6a7a"), 4, Art.INK, 2.5)
	Art.box(self, Rect2(858, 196, 30, 34), Color("5a6a7a"), 4, Art.INK, 2.5)
	Art.line(self, Vector2(888, 210), Vector2(926, 210), Color("c9ced6"), 5)
	Art.line(self, Vector2(926, 196), Vector2(926, 224), Art.INK, 5)
	if on("cracked"):
		Art.disc(self, Vector2(836, 238), 7, Art.GOLD, Art.INK, 2)
		Art.disc(self, Vector2(870, 238), 7, Art.GOLD, Art.INK, 2)


func _crates() -> void:
	if on("crates_done"):
		Props.crate(self, Rect2(520, 380, 110, 110), Color("b5814a"))
		Props.crate(self, Rect2(640, 300, 100, 90), Color("a87440"))
		Props.crate(self, Rect2(560, 300, 70, 80), Color("c58f4f"))
		Props.chest(self, Rect2(640, 410, 110, 80), Color("7a5a3a"), on("chest_open"))
		if not on("chest_open"):
			glint(Vector2(744, 404))
		return
	Props.crate(self, Rect2(510, 380, 120, 112), Color("b5814a"))
	Props.crate(self, Rect2(630, 400, 120, 92), Color("a87440"))
	Props.crate(self, Rect2(540, 290, 100, 92), Color("c58f4f"))
	Props.crate(self, Rect2(650, 310, 90, 92), Color("b5814a"))
	Props.crate(self, Rect2(590, 240, 80, 52), Color("a87440"))
	glint(Vector2(752, 300))


func _scale() -> void:
	var base := Vector2(865, 490)
	Art.shadow(self, base + Vector2(0, 6), 70, 10)
	Art.box(self, Rect2(base.x - 50, base.y - 14, 100, 18), Color("8a6a3a"), 4, Art.INK, 3)
	Art.box(self, Rect2(base.x - 7, base.y - 150, 14, 138), Color("c9a25f"), 3, Art.INK, 2.5)
	var tilt := 0.0 if not on("coins_done") else 0.0
	var a := Vector2(base.x - 74, base.y - 140 + tilt)
	var b := Vector2(base.x + 74, base.y - 140 - tilt)
	Art.line(self, a, b, Art.INK, 8)
	Art.line(self, a, b, Color("c9a25f"), 4)
	Art.disc(self, Vector2(base.x, base.y - 142), 8, Art.GOLD, Art.INK, 2.5)
	for p: Vector2 in [a, b]:
		Art.line(self, p, p + Vector2(-26, 70), Art.INK, 2)
		Art.line(self, p, p + Vector2(26, 70), Art.INK, 2)
		Art.oval(self, p + Vector2(0, 72), 34, 9, Color("c9a25f"), Art.INK, 2.5)
	if on("bag_on") and not on("coins_done"):
		for i in 9:
			Art.disc(self, Vector2(800 + (i % 5) * 16, 478 - (i / 5) * 10), 7, Art.GOLD, Art.INK, 1.5)


func _gate() -> void:
	var r := Rect2(1022, 130, 140, 362)
	Art.box(self, r.grow(10), Color("4a4650"), 8, Art.INK, 4)
	if on("gate_open"):
		Art.grad(self, r, Color("2a2a3a"), Color("4a4a5a"))
		Art.glow(self, r.get_center(), 160, Color(0.5, 0.6, 1.0, 0.25))
		for i in 5:
			Art.line(self, Vector2(r.position.x + 6 + i * 6, r.position.y), Vector2(r.position.x + 6 + i * 6, r.end.y), Color("2a2a30"), 5)
		return
	Art.grad(self, r, Color("1c1a22"), Color("2a2830"))
	for i in 6:
		var x := r.position.x + 12 + i * 23
		Art.line(self, Vector2(x, r.position.y), Vector2(x, r.end.y), Art.INK, 9)
		Art.line(self, Vector2(x, r.position.y), Vector2(x, r.end.y), Color("6a6a78"), 5)
	for y in [r.position.y + 40, r.end.y - 40]:
		Art.line(self, Vector2(r.position.x, y), Vector2(r.end.x, y), Art.INK, 9)
		Art.line(self, Vector2(r.position.x, y), Vector2(r.end.x, y), Color("6a6a78"), 5)
	Art.box(self, Rect2(r.position.x + 30, r.get_center().y - 20, 80, 44), Color("c9a25f"), 6, Art.INK, 3)
	for i in 4:
		Art.box(self, Rect2(r.position.x + 36 + i * 18, r.get_center().y - 12, 14, 28), Art.WHITE, 3, Art.INK, 1.5)


func draw_item(ci: CanvasItem, id: String, r: Rect2) -> void:
	var k := r.size.x / 70.0
	var c := r.get_center()
	match id:
		"bag":
			Art.poly(ci, PackedVector2Array([c + Vector2(-18, -8) * k, c + Vector2(18, -8) * k, c + Vector2(26, 22) * k, c + Vector2(-26, 22) * k]), Color("c9a77a"), Art.INK, 2.5)
			Art.box(ci, Rect2(c + Vector2(-12, -18) * k, Vector2(24, 12) * k), Color("b08a5a"), 4, Art.INK, 2)
			Art.disc(ci, c + Vector2(4, 6) * k, 10 * k, Art.GOLD, Art.INK, 2)
			Art.ctext(ci, c + Vector2(4, 6) * k, "9", int(14 * k))
		"fake":
			Art.disc(ci, c, 22 * k, Color("e0b23a"), Art.INK, 3)
			Art.disc(ci, c, 15 * k, Color("f2c94e"), Color("b08a2a"), 2)
			Art.ctext(ci, c, "?", int(22 * k), Color("8a6a1a"))


func draw_clue(ci: CanvasItem, id: String, r: Rect2) -> void:
	match id:
		"list":
			var p := Rect2(r.get_center().x - 200, r.position.y + 10, 400, 380)
			Art.box(ci, p, Color("f8f1dc"), 6, Art.INK, 3, 6)
			Art.ctext(ci, Vector2(p.get_center().x, p.position.y + 40), "采购单", 34)
			for i in SHOPPING.size():
				var y := p.position.y + 110 + i * 56
				Art.text(ci, Vector2(p.position.x + 70, y), str(SHOPPING[i][0]), 30)
				Art.text(ci, Vector2(p.end.x - 120, y), "%d 个" % int(SHOPPING[i][1]) if i != 3 else "%d 块" % int(SHOPPING[i][1]), 30, Color("3a6ad0"))
				Art.line(ci, Vector2(p.position.x + 60, y + 24), Vector2(p.end.x - 60, y + 24), Color("d9cfb8"), 2)
			Art.text(ci, p.position + Vector2(220, 340), "——厨房", 24, Color("8a7a6a"))
		"note":
			var n := Rect2(r.get_center().x - 260, r.position.y + 30, 520, 320)
			Art.box(ci, n, Color("efe2c2"), 8, Art.INK, 3, 6)
			Art.para(ci, Rect2(n.position + Vector2(40, 40), Vector2(440, 220)),
				"九枚金币里有一枚是假的：\n它里面灌了铅，比真金币重一点。\n天平只许用两次，把它找出来。", 30, Art.INK)
			Art.text(ci, n.position + Vector2(360, 280), "——墨", 28, Color("8a5a3a"))
		"strip":
			var s := Rect2(r.position.x + 40, r.position.y + 130, 640, 130)
			Art.box(ci, s, Color("fbf4e0"), 4, Art.INK, 3, 6)
			Art.disc(ci, s.position + Vector2(-10, 65), 22, Color("e8dcc0"), Art.INK, 3)
			Art.disc(ci, s.end - Vector2(-10, 65), 22, Color("e8dcc0"), Art.INK, 3)
			Art.para(ci, s.grow_individual(-40, -18, -40, -18), "铁栅门的密码：坛子阵最下面的一行，从左往右读。", 30, Art.INK, Art.C, true)
			Art.ctext(ci, Vector2(r.get_center().x, r.position.y + 70), "假金币裂开了，里面卷着一张小纸条：", 26, Color("7a6a8c"))
		"jars":
			var page := Rect2(r.get_center().x - 220, r.position.y + 6, 440, 390)
			Art.box(ci, page, Color("3a2414"), 12, Art.INK, 3, 6)
			var sol := str(JARS.solution)
			for i in 16:
				var cx := page.position.x + 70 + (i % 4) * 100
				var cy := page.position.y + 64 + (i / 4) * 88
				Art.oval(ci, Vector2(cx, cy + 8), 34, 28, Color("b07a4a") if (i % 3) else Color("8a9a6a"), Art.INK, 3)
				Art.box(ci, Rect2(cx - 22, cy - 26, 44, 16), Color("e8dcc0"), 4, Art.INK, 2)
				Art.ctext(ci, Vector2(cx, cy + 10), sol[i], 32, Art.CREAM, Art.INK, 6)
