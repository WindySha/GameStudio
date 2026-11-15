extends "res://scripts/room_base.gd"
## Room 1 - the professor's study (tutorial room).
## Painting (colour order) + bookshelf (count the books) -> drawer code 5-3-4 -> diary.
## Rug -> minute hand -> wall clock; diary sum 7:00 + 8 h 30 min -> set the clock to 3:30
## -> key -> door.

const ClockSet = preload("res://scripts/puzzles/clock_set.gd")

## Books on the three shelves: b 5, r 3, y 4 (and g 2 to distract).
const BOOKS := [["b", "r", "y", "b", "g"], ["y", "b", "r", "y", "b"], ["r", "g", "y", "b"]]
const BOOK_COLORS := {"b": Color("4d8fe8"), "r": Color("ef5b5b"), "y": Color("ffc93c"), "g": Color("5cc46b")}
const CODE := [5, 3, 4]


func room_items() -> Dictionary:
	return {
		"hand": {"name": "分针", "desc": "一根长长的指针，好像是从挂钟上掉下来的。"},
		"key": {"name": "铜钥匙", "desc": "一把亮闪闪的铜钥匙。"},
	}


func room_clues() -> Dictionary:
	return {"note": "桌上的便条", "painting": "墙上的画", "shelf": "书架", "diary": "教授的日记"}


func intro() -> String:
	return "这里是教授的书房，门被锁住了。点一点房间里的东西，找找线索吧！"


func setup() -> void:
	animated = true
	add_spot("door", Rect2(990, 140, 170, 370))
	add_spot("shelf", Rect2(130, 96, 280, 404))
	add_spot("painting", Rect2(460, 86, 250, 170))
	add_spot("clock", Rect2(818, 78, 144, 140))
	add_spot("plant", Rect2(850, 330, 110, 170))
	add_spot("lamp", Rect2(452, 226, 104, 104))
	add_spot("drawer", Rect2(550, 362, 240, 104))
	add_spot("note", Rect2(676, 276, 120, 62))
	add_spot("rug", Rect2(400, 552, 440, 120))
	add_spot("hand", Rect2(730, 574, 130, 88), func() -> bool: return on("rug_up") and not on("got_hand"))
	add_spot("key", Rect2(850, 216, 80, 76), func() -> bool: return on("clock_done") and not on("got_key"))


func on_tap(id: String) -> void:
	match id:
		"note":
			show_clue("note")
		"painting":
			show_clue("painting")
		"shelf":
			show_clue("shelf")
		"drawer":
			if on("drawer_open"):
				show_clue("diary")
			else:
				open_puzzle("res://scripts/puzzles/code_lock.gd", {"code": CODE, "title": "抽屉上的密码锁"}, func() -> void:
					turn_on("drawer_open")
					sfx("open")
					say("抽屉打开了！里面有一本日记，点一下看看。", "happy"))
		"rug":
			if on("rug_up"):
				say("地毯已经掀开了。")
			else:
				turn_on("rug_up")
				sfx("page")
				say("地毯下面压着一根长长的指针！", "wow")
		"hand":
			turn_on("got_hand")
			give("hand")
			say("拿到了【分针】。它应该装在哪里呢？")
		"clock":
			if on("clock_done"):
				say("挂钟指着下午茶时间，3 点 30 分。")
			elif not on("hand_on"):
				say("挂钟只有一根短短的时针，长长的分针不见了。", "think")
			else:
				open_puzzle("res://scripts/puzzles/clock_set.gd", {"target": [3, 30], "start": [12, 0]}, func() -> void:
					turn_on("clock_done")
					say("当——挂钟下面的小门弹开了，里面挂着一把钥匙！", "wow"))
		"key":
			turn_on("got_key")
			give("key")
			say("拿到了【铜钥匙】！快去试试开门。", "happy")
		"door":
			if not on("door_open"):
				sfx("wrong")
				say("门锁着，需要一把钥匙才能打开。", "think")
		"plant":
			say("一盆绿油油的盆栽，没有藏东西。")
		"lamp":
			turn_on("lamp_off", not on("lamp_off"))
			sfx("switch")


func on_use(item: String, id: String) -> bool:
	if item == "hand" and id == "clock":
		drop("hand")
		turn_on("hand_on")
		sfx("use")
		say("分针装好了！现在点一下挂钟，就可以拨动指针。", "happy")
		return true
	if item == "key" and id == "door":
		drop("key")
		turn_on("door_open")
		sfx("unlock")
		say("咔嗒——门开了！", "happy")
		escape()
		return true
	return false


func hints() -> Array:
	return [
		{"done": clues.has("note"), "spot": "note", "tips": [
			"先到处点一点。书桌上好像有一张小纸条。",
			"点一下书桌上的便条看看。"]},
		{"done": on("drawer_open"), "spot": "drawer", "puzzle": "code_lock", "auto": true, "tips": [
			"便条说：书的颜色藏着数字，画里的顺序就是密码。看看墙上的画和书架吧。",
			"画上的气球从左到右是蓝、红、黄。数一数书架上蓝色、红色、黄色的书各有几本。",
			"蓝色书 5 本，红色书 3 本，黄色书 4 本。抽屉的密码是 5、3、4。"]},
		{"done": clues.has("diary"), "spot": "drawer", "tips": ["抽屉打开了，点一下抽屉，看看里面的日记。"]},
		{"done": on("got_hand"), "spot": "rug", "tips": [
			"挂钟少了一根分针。它会掉到哪里去呢？找找地上。",
			"掀开地毯看一看，再把指针捡起来。"]},
		{"done": on("hand_on"), "spot": "clock", "tips": [
			"把分针装回挂钟：先点右边格子里的分针，再点挂钟。"]},
		{"done": on("clock_done"), "spot": "clock", "puzzle": "clock_set", "auto": true, "tips": [
			"日记里说：7:00 起床，再过 8 小时 30 分就是下午茶时间。算一算是几点？",
			"7 点再过 8 小时是 15 点，也就是下午 3 点；再过 30 分是 3 点 30 分。",
			"把挂钟拨到 3:30：分针指着 6，时针在 3 和 4 的正中间。"]},
		{"done": on("got_key"), "spot": "key", "tips": ["挂钟下面的小门打开了，把钥匙拿走。"]},
		{"done": on("door_open"), "spot": "door", "tips": ["用钥匙开门：先点右边格子里的钥匙，再点门。"]},
	]


func walkthrough() -> Array:
	return [
		["tap", "note"], ["tap", "painting"], ["tap", "shelf"],
		["tap", "drawer"], ["solve"], ["tap", "drawer"],
		["tap", "rug"], ["tap", "hand"], ["use", "hand", "clock"],
		["tap", "clock"], ["solve"], ["tap", "key"], ["use", "key", "door"],
	]


# --------------------------------------------------------------------- drawing

func draw_room() -> void:
	var ext := 640.0
	# wall, wainscot and floor (drawn wider and taller than the stage for other screen shapes)
	draw_rect(Rect2(-ext, -400, W + ext * 2, 800), Color("3f6f73"))
	Art.dots(self, Rect2(-ext, -40, W + ext * 2, 440), Color("4a7e80"), 84, 5)
	Art.wood(self, Rect2(-ext, 400, W + ext * 2, 100), Color("9a6238"), 72, true, 4)
	draw_rect(Rect2(-ext, 392, W + ext * 2, 12), Color("7a4a28"))
	Art.wood(self, Rect2(-ext, 500, W + ext * 2, 640), Color("c99257"), 58, false, 2)
	draw_rect(Rect2(-ext, 500, W + ext * 2, 10), Color(0, 0, 0, 0.22))

	_painting(self, Rect2(470, 96, 230, 150))
	_wall_clock()
	_door()
	Art.shadow(self, Vector2(270, 504), 160, 12)
	_shelf(self, Rect2(130, 96, 280, 404))
	_desk()
	_plant()
	_rug()


func _wall_clock() -> void:
	var c := Vector2(890, 148)
	# little cabinet under the clock, with the key once the clock is solved
	var hatch := Rect2(866, 206, 48, 58)
	Art.box(self, hatch, Color("8a5529"), 8, Art.INK, 3)
	if on("clock_done"):
		Art.box(self, hatch.grow(-5), Color("2a1b12"), 5)
		Art.poly(self, PackedVector2Array([hatch.position + Vector2(48, 0), hatch.position + Vector2(74, 10), hatch.position + Vector2(74, 62), hatch.position + Vector2(48, 58)]), Color("a8693a"))
		if not on("got_key"):
			Art.line(self, Vector2(890, 212), Vector2(890, 228), Color("c9ced6"), 3)
			draw_set_transform(Vector2(890, 250), PI / 2, Vector2.ONE)
			Art.key(self, Vector2.ZERO, 0.62)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			Art.sparkle(self, Vector2(906, 232) + Vector2(0, sin(t * 4.0) * 2.0), 9, Color(1, 1, 1, 0.9))
	else:
		Art.disc(self, hatch.get_center(), 5, Art.GOLD, Art.INK, 2)
	var h := 3 if on("clock_done") else 12
	var m := 30 if on("clock_done") else 0
	ClockSet.draw_face(self, c, 62, h, m, on("hand_on"))


func _door() -> void:
	var frame := Rect2(1000, 150, 150, 352)
	Art.box(self, frame.grow(12), Color("6b4226"), 10, Art.INK, 4)
	if on("door_open"):
		Art.grad(self, frame, Color("fff6c9"), Color("ffe08a"))
		Art.glow(self, frame.get_center(), 240, Color(1, 0.95, 0.6, 0.5))
		Art.poly(self, PackedVector2Array([Vector2(1150, 150), Vector2(1196, 170), Vector2(1196, 520), Vector2(1150, 502)]), Color("b0703c"))
		return
	Art.box(self, frame, Color("b0703c"), 6, Art.INK, 3)
	for k in 2:
		Art.box(self, Rect2(1018, 172 + k * 166, 114, 140), Color("c58349"), 8, Color("8a5529"), 3)
	Art.disc(self, Vector2(1028, 336), 12, Art.GOLD)
	Art.box(self, Rect2(1022, 356, 12, 20), Art.INK, 5)


func _desk() -> void:
	Art.shadow(self, Vector2(634, 506), 210, 12)
	# legs and body
	Art.box(self, Rect2(466, 350, 338, 150), Color("a8693a"), 8, Art.INK, 3)
	Art.box(self, Rect2(478, 366, 68, 122), Color("8a5529"), 6, Color("6b4226"), 2)
	# drawer
	if on("drawer_open"):
		Art.box(self, Rect2(562, 372, 216, 44), Color("3a2415"), 4, Art.INK, 3)
		Art.box(self, Rect2(552, 404, 236, 72), Color("c58349"), 8, Art.INK, 3)
		Art.box(self, Rect2(600, 380, 86, 36), Color("c0392b"), 5, Art.INK, 3)
		Art.box(self, Rect2(606, 384, 10, 32), Art.GOLD, 2)
		Art.box(self, Rect2(640, 432, 60, 14), Art.GOLD, 7, Art.INK, 2.5)
		if not clues.has("diary"):
			Art.sparkle(self, Vector2(690, 384), 10 + sin(t * 4.0) * 2.0, Color(1, 1, 1, 0.95))
	else:
		Art.box(self, Rect2(560, 372, 220, 74), Color("c58349"), 8, Art.INK, 3)
		Art.box(self, Rect2(628, 388, 84, 40), Art.GOLD, 8, Art.INK, 3)
		for k in 3:
			Art.box(self, Rect2(636 + k * 24, 396, 20, 24), Art.WHITE, 4, Art.INK, 2)
	# top
	Art.box(self, Rect2(446, 328, 378, 26), Color("c58349"), 8, Art.INK, 3)
	# lamp
	if not on("lamp_off"):
		Art.glow(self, Vector2(508, 268), 120, Color(1, 0.9, 0.5, 0.45))
	Art.box(self, Rect2(486, 316, 44, 14), Color("5a6578"), 6, Art.INK, 3)
	Art.line(self, Vector2(508, 316), Vector2(508, 276), Art.INK, 6)
	Art.poly(self, PackedVector2Array([Vector2(480, 282), Vector2(536, 282), Vector2(524, 238), Vector2(492, 238)]),
		Color("e06a5a") if on("lamp_off") else Color("ffb347"))
	# note
	draw_set_transform(Vector2(736, 310), -0.12, Vector2.ONE)
	Art.box(self, Rect2(-40, -22, 80, 44), Art.WHITE, 4, Art.INK, 2.5)
	for k in 3:
		Art.line(self, Vector2(-28, -10 + k * 10), Vector2(28 - k * 12, -10 + k * 10), Color("9aa3b5"), 2.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if not clues.has("note"):
		Art.sparkle(self, Vector2(772, 286), 10 + sin(t * 4.0) * 2.0, Color(1, 1, 1, 0.95))


func _plant() -> void:
	Art.shadow(self, Vector2(905, 504), 50, 8)
	for spec in [[-34, -84, -0.5], [30, -92, 0.45], [-8, -120, -0.08], [-44, -40, -0.9], [44, -46, 0.9]]:
		draw_set_transform(Vector2(905 + spec[0], 440 + spec[1]), spec[2], Vector2.ONE)
		Art.oval(self, Vector2.ZERO, 20, 40, Color("4fae5f"), Art.INK, 3)
		Art.line(self, Vector2(0, -30), Vector2(0, 34), Color("2f7d44"), 2.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	Art.poly(self, PackedVector2Array([Vector2(868, 440), Vector2(942, 440), Vector2(932, 500), Vector2(878, 500)]), Color("d9773e"))
	Art.box(self, Rect2(862, 430, 86, 18), Color("e58a52"), 6, Art.INK, 3)


func _rug() -> void:
	var c := Vector2(620, 612)
	var layers := [[222.0, 58.0, Color("b7475a"), Art.INK, 3.0], [190.0, 44.0, Color("d9667a"), Color("f5c26b"), 4.0],
		[120.0, 24.0, Color("b7475a"), Color("f5c26b"), 3.0]]
	if not on("rug_up"):
		for l in layers:
			Art.oval(self, c, l[0], l[1], l[2], l[3], l[4])
		return
	# the right end is folded back: only the part left of the fold stays flat
	var fold := 742.0
	var keep := PackedVector2Array([Vector2(300, 500), Vector2(fold, 500), Vector2(fold, 720), Vector2(300, 720)])
	for l in layers:
		for part in Geometry2D.intersect_polygons(Art.oval_pts(c, l[0], l[1]), keep):
			Art.poly(self, part, l[2], l[3], l[4])
	Art.poly(self, PackedVector2Array([Vector2(fold, 566), Vector2(fold - 70, 600), Vector2(fold - 58, 640), Vector2(fold, 660)]), Color("8f3545"))
	if not on("got_hand"):
		_hand(self, Vector2(766, 640), Vector2(842, 598), 1.0)
		Art.sparkle(self, Vector2(826, 590), 10 + sin(t * 4.0) * 2.0, Color(1, 1, 1, 0.95))


func _hand(ci: CanvasItem, from: Vector2, to: Vector2, k: float) -> void:
	var d := (to - from).normalized()
	var n := Vector2(-d.y, d.x)
	Art.poly(ci, PackedVector2Array([from + n * 5 * k, to, from - n * 5 * k]), Art.RED.darkened(0.25), Art.INK, 2.5 * k)
	Art.disc(ci, from, 9 * k, Art.GOLD, Art.INK, 2.5 * k)


func _painting(ci: CanvasItem, r: Rect2) -> void:
	var k := r.size.y / 150.0
	Art.box(ci, r, Color("d9a441"), 10 * k, Art.INK, maxf(3.0, 3.0 * k))
	var c := r.grow(-13 * k)
	Art.grad(ci, c, Color("bfe6ff"), Color("eaf7ff"))
	Art.clipped(ci, Art.oval_pts(Vector2(c.position.x + c.size.x * 0.3, c.end.y + 26 * k), c.size.x * 0.5, 50 * k, 24), c, Color("9bd67c"))
	ci.draw_rect(Rect2(c.position.x, c.end.y - 12 * k, c.size.x, 12 * k), Color("86c96a"))
	var cols := [BOOK_COLORS.b, BOOK_COLORS.r, BOOK_COLORS.y]
	for i in 3:
		var bc := Vector2(c.position.x + c.size.x * (0.2 + 0.3 * i), c.position.y + c.size.y * (0.4 - 0.06 * (i % 2)))
		Art.line(ci, bc + Vector2(0, 28 * k), Vector2(bc.x + 4 * k, c.end.y - 6 * k), Art.INK, maxf(1.5, 2.0 * k))
		Art.oval(ci, bc, 23 * k, 29 * k, cols[i], Art.INK, maxf(2.0, 3.0 * k))
		Art.tri(ci, bc + Vector2(-5, 28) * k, bc + Vector2(5, 28) * k, bc + Vector2(0, 35) * k, cols[i], Art.INK, maxf(1.5, 2.0 * k))
		Art.oval(ci, bc + Vector2(-8, -11) * k, 5 * k, 8 * k, Color(1, 1, 1, 0.55), Art.CLEAR, 0)
	ci.draw_rect(c, Art.INK, false, maxf(2.0, 2.0 * k))


func _shelf(ci: CanvasItem, r: Rect2) -> void:
	var k := r.size.x / 280.0
	Art.box(ci, r, Color("8a5529"), 8 * k, Art.INK, maxf(3.0, 3.0 * k))
	var inner := r.grow(-12 * k)
	ci.draw_rect(inner, Color("5e3819"))
	var row_h := inner.size.y / 3.0
	var bw := inner.size.x / 6.5
	for row in 3:
		var floor_y := inner.position.y + (row + 1) * row_h - 10 * k
		var x := inner.position.x + 8 * k
		var books: Array = BOOKS[row]
		for i in books.size():
			var hk := 0.66 + 0.2 * Art.rnd(row * 11 + i * 5 + 3)
			var wk := 0.82 + 0.3 * Art.rnd(row * 7 + i * 3 + 1)
			var b := Rect2(x, floor_y - (row_h - 16 * k) * hk, bw * wk, (row_h - 16 * k) * hk)
			var col: Color = BOOK_COLORS[books[i]]
			Art.box(ci, b, col, 4 * k, Art.INK, maxf(2.0, 2.5 * k))
			ci.draw_rect(Rect2(b.position.x + 3 * k, b.position.y + b.size.y * 0.18, b.size.x - 6 * k, 9 * k), col.lightened(0.45))
			ci.draw_rect(Rect2(b.position.x + 3 * k, b.end.y - b.size.y * 0.2, b.size.x - 6 * k, 4 * k), col.darkened(0.3))
			x += b.size.x + 4 * k
		# an ornament fills the rest of the shelf
		var oc := Vector2(inner.end.x - 26 * k, floor_y - 22 * k)
		match row:
			0:
				Art.disc(ci, oc + Vector2(0, -4) * k, 17 * k, Color("7fc6d9"), Art.INK, maxf(2.0, 2.5 * k))
				Art.box(ci, Rect2(oc + Vector2(-10, 13) * k, Vector2(20, 9) * k), Color("c9a25f"), 3 * k, Art.INK, 2)
			1:
				Art.box(ci, Rect2(oc + Vector2(-12, -20) * k, Vector2(24, 42) * k), Color("e9e6f2"), 10 * k, Art.INK, maxf(2.0, 2.5 * k))
			2:
				Art.box(ci, Rect2(oc + Vector2(-16, -18) * k, Vector2(32, 40) * k), Color("c9a25f"), 4 * k, Art.INK, maxf(2.0, 2.5 * k))
				Art.box(ci, Rect2(oc + Vector2(-10, -12) * k, Vector2(20, 28) * k), Color("f6efe0"), 2 * k)
		Art.box(ci, Rect2(inner.position.x - 2 * k, floor_y, inner.size.x + 4 * k, 10 * k), Color("a8693a"), 3 * k, Art.INK, maxf(2.0, 2.5 * k))


func draw_item(ci: CanvasItem, id: String, r: Rect2) -> void:
	var k := r.size.x / 70.0
	match id:
		"hand":
			_hand(ci, r.position + Vector2(14, 56) * k, r.position + Vector2(60, 10) * k, k)
		"key":
			draw_set_transform_on(ci, r.get_center(), -0.6)
			Art.key(ci, Vector2(4, 0) * k, 0.85 * k)
			draw_set_transform_on(ci, Vector2.ZERO, 0.0)


func draw_set_transform_on(ci: CanvasItem, pos: Vector2, rot: float) -> void:
	ci.draw_set_transform(pos, rot, Vector2.ONE)


func draw_clue(ci: CanvasItem, id: String, r: Rect2) -> void:
	match id:
		"note":
			var p := Rect2(r.position + Vector2(90, 40), Vector2(540, 300))
			Art.box(ci, p, Art.WHITE, 8, Art.INK, 3, 8)
			Art.para(ci, Rect2(p.position + Vector2(50, 50), Vector2(440, 150)), "书的颜色藏着数字，\n画里的顺序就是密码。", 40, Art.INK, Art.C)
			Art.text(ci, p.position + Vector2(300, 240), "——奇思教授", 28, Color("7a6a8c"))
		"painting":
			_painting(ci, Rect2(r.position + Vector2(110, 10), Vector2(500, 326)))
			Art.ctext(ci, Vector2(r.get_center().x, r.end.y - 28), "三只气球排排站。从左到右，是什么颜色？", 26, Color("7a6a8c"))
		"shelf":
			_shelf(ci, Rect2(r.position + Vector2(20, 0), Vector2(400, 400)))
			Art.para(ci, Rect2(r.position + Vector2(456, 60), Vector2(250, 300)), "书架上的书有好几种颜色。\n\n数一数：每种颜色的书各有几本？", 28, Art.INK)
		"diary":
			var page := Rect2(r.position + Vector2(40, 6), Vector2(640, 388))
			Art.box(ci, page, Color("fff9e8"), 10, Art.INK, 3, 8)
			ci.draw_rect(Rect2(page.position.x, page.position.y + 4, 26, page.size.y - 8), Color("c0392b"))
			for i in 6:
				Art.line(ci, page.position + Vector2(50, 84 + i * 52), page.position + Vector2(610, 84 + i * 52), Color("d9d2bd"), 2)
			Art.text(ci, page.position + Vector2(56, 44), "3 月 14 日    晴", 26, Color("7a6a8c"))
			Art.para(ci, Rect2(page.position + Vector2(56, 78), Vector2(550, 300)),
				"我每天早上 7:00 起床。\n起床后再过 8 小时 30 分，\n就是我的下午茶时间。\n把挂钟拨到下午茶时间，\n会有惊喜出现！", 34, Art.INK)
