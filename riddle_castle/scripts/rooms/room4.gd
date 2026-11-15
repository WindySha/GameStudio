extends "res://scripts/room_base.gd"
## Room 4 - the captain's cabin of a pirate ship.
## Logbook (four sentences) -> put the four portraits in order -> hidden treasure map.
## Barrel -> crowbar -> floor planks: follow the map, but the compass painted on the floor
## has north on the left -> chest key -> chest -> cat / mouse / cheese figures -> puzzle
## box (river crossing) -> wheel handle -> door.

const Portraits = preload("res://scripts/puzzles/portraits.gd")
const FloorMap = preload("res://scripts/puzzles/floor_map.gd")
const River = preload("res://scripts/puzzles/river.gd")

const WOOD_WALL := Color("9c6436")
const WOOD_FLOOR := Color("c08a4e")
const STEEL := Color("7f8a9c")


func room_items() -> Dictionary:
	return {
		"crowbar": {"name": "撬棍", "desc": "一根结实的铁撬棍，能撬开钉紧的木板。"},
		"chest_key": {"name": "宝箱钥匙", "desc": "一把沉甸甸的铁钥匙。"},
		"figures": {"name": "三个小雕像", "desc": "小猫、老鼠和奶酪，底下都有一个小圆柱。"},
		"handle": {"name": "舵轮把手", "desc": "一个木头把手，像是从舵轮上掉下来的。"},
	}


func room_clues() -> Dictionary:
	return {"log": "船长日志", "map": "藏宝图"}


func intro() -> String:
	return "我们上了一艘海盗船！舱门上的舵轮锁转不动。先看看船长的书桌吧。"


func setup() -> void:
	animated = true
	add_spot("door", Rect2(1000, 140, 160, 372))
	add_spot("porthole", Rect2(160, 84, 170, 172))
	add_spot("portraits", Rect2(422, 90, 414, 188))
	add_spot("lantern", Rect2(872, 40, 86, 128))
	add_spot("barrel", Rect2(128, 322, 126, 190))
	add_spot("chest", Rect2(258, 384, 150, 128))
	add_spot("desk", Rect2(430, 340, 320, 164))
	add_spot("log", Rect2(504, 286, 152, 62))
	add_spot("box", Rect2(770, 330, 136, 180))
	add_spot("floor", Rect2(460, 530, 360, 120))


func on_tap(id: String) -> void:
	match id:
		"log":
			show_clue("log")
		"portraits":
			if on("portraits_done"):
				show_clue("map")
			else:
				open_puzzle("res://scripts/puzzles/portraits.gd", {"known": clues.has("log")}, func() -> void:
					turn_on("portraits_done")
					sfx("open")
					say("咔——画像下面弹出一个暗格，里面有一卷藏宝图！点一下看看。", "wow"))
		"barrel":
			if on("got_crowbar"):
				say("木桶里空空的，只剩下一点海盐。")
			else:
				turn_on("got_crowbar")
				give("crowbar")
				say("木桶里插着一根【撬棍】！它能撬开钉紧的东西。", "wow")
		"floor":
			if on("floor_done"):
				say("木板下面的钥匙已经拿走了。")
			elif on("floor_ready"):
				_open_floor()
			else:
				say("地板上画着一个指南针。木板钉得很紧，用手撬不开。", "think")
		"chest":
			if on("chest_open"):
				say("宝箱已经打开了，里面的小雕像被你拿走啦。")
			else:
				sfx("wrong")
				say("一只沉甸甸的宝箱，上面挂着大锁，需要钥匙才能打开。", "think")
		"box":
			if on("box_done"):
				say("机关盒已经打开了。")
			elif on("box_ready"):
				_open_river()
			else:
				say("小桌上有个机关盒，盒子上有三个小圆坑，好像要放上什么东西。", "think")
		"door":
			if not on("door_open"):
				sfx("wrong")
				say("舱门上有个舵轮锁。可是舵轮少了一个把手，转不动。", "think")
		"porthole":
			say("圆圆的舷窗外面，是一望无际的蓝色大海。")
		"lantern":
			say("一盏油灯，跟着船轻轻地摇来摇去。")
		"desk":
			say("船长的书桌。抽屉里只有几块饼干屑。")


func on_use(item: String, id: String) -> bool:
	if item == "crowbar" and id == "floor":
		drop("crowbar")
		turn_on("floor_ready")
		sfx("use")
		_open_floor()
		return true
	if item == "crowbar" and id == "chest":
		say("宝箱的锁太结实，撬棍撬不开。得找到钥匙才行。", "think")
		return true
	if item == "chest_key" and id == "chest":
		drop("chest_key")
		turn_on("chest_open")
		sfx("unlock")
		give("figures")
		say("宝箱打开了！里面有小猫、老鼠和奶酪三个小雕像。", "happy")
		return true
	if item == "figures" and id == "box":
		drop("figures")
		turn_on("box_ready")
		sfx("use")
		_open_river()
		return true
	if item == "handle" and id == "door":
		drop("handle")
		turn_on("door_open")
		sfx("unlock")
		say("舵轮转起来了——舱门打开啦！", "happy")
		escape()
		return true
	return false


func _open_floor() -> void:
	var remember := func(list: Array) -> void:
		turn_on("pried", list)
	open_puzzle("res://scripts/puzzles/floor_map.gd",
		{"known": clues.has("map"), "pried": st.get("pried", []), "on_pry": remember}, func() -> void:
			turn_on("floor_done")
			give("chest_key")
			say("木板下面藏着一把【宝箱钥匙】！", "wow"))


func _open_river() -> void:
	open_puzzle("res://scripts/puzzles/river.gd", {}, func() -> void:
		turn_on("box_done")
		give("handle")
		say("咔嗒！机关盒打开了，里面是一个【舵轮把手】。", "wow"))


func hints() -> Array:
	return [
		{"done": clues.has("log"), "spot": "log", "tips": [
			"先看看船长的书桌，上面摊着一本日志。",
			"点一下书桌上的航海日志。"]},
		{"done": on("portraits_done"), "spot": "portraits", "puzzle": "portraits", "auto": true, "tips": [
			"日志里说了四个海盗怎么排队。墙上的画像挂错了，点画像，把它们排对。",
			"先看前两句：红胡子不在两头，铁钩手紧挨在他右边。所以他们俩只能站第 2、3 位，或者第 3、4 位。再用后两句试一试。",
			"从左到右是：独眼龙、红胡子、铁钩手、小辫子。"]},
		{"done": clues.has("map"), "spot": "portraits", "tips": [
			"画像下面的暗格打开了，点一下，看看里面的藏宝图。"]},
		{"done": on("got_crowbar"), "spot": "barrel", "tips": [
			"藏宝图说宝藏在地板下面。要撬开木板，得先找一件工具。",
			"看看左边的木桶，里面插着东西。"]},
		{"done": on("floor_ready"), "spot": "floor", "tips": [
			"用撬棍撬地板：先点右边格子里的撬棍，再点画着指南针的地板。"]},
		{"done": on("floor_done"), "spot": "floor", "puzzle": "floor_map", "auto": true, "tips": [
			"照着藏宝图，从木桶那一格出发，一步一步数格子。别忘了看地板上的指南针！",
			"地板上的指南针，“北”指着左边。所以向北是往左走，向东是往上走，向南是往右走，向西是往下走。",
			"从木桶那一格出发：%s。撬开最后停下的那块木板。" % FloorMap.answer_text()]},
		{"done": on("chest_open"), "spot": "chest", "tips": [
			"用钥匙打开宝箱：先点右边格子里的宝箱钥匙，再点宝箱。"]},
		{"done": on("box_ready"), "spot": "box", "tips": [
			"小桌上的机关盒有三个小圆坑。把三个小雕像放上去：先点雕像，再点机关盒。"]},
		{"done": on("box_done"), "spot": "box", "puzzle": "river", "auto": true, "tips": [
			"船一次只能带一样东西。想一想：哪两样东西可以放心地留在一起？",
			"小猫不吃奶酪！所以第一趟先带老鼠过去。还有一个秘诀：船回来的时候，也可以带东西回来。",
			"带老鼠过去，空船回来；带小猫过去，把老鼠带回来；带奶酪过去，空船回来；最后再带老鼠过去。"]},
		{"done": on("door_open"), "spot": "door", "tips": [
			"把把手装回舵轮：先点右边格子里的舵轮把手，再点舱门。"]},
	]


func walkthrough() -> Array:
	return [
		["tap", "log"], ["tap", "portraits"], ["solve"], ["tap", "portraits"],
		["tap", "barrel"], ["use", "crowbar", "floor"], ["solve"],
		["use", "chest_key", "chest"], ["use", "figures", "box"], ["solve"],
		["use", "handle", "door"],
	]


# --------------------------------------------------------------------- drawing

func draw_room() -> void:
	var ext := 640.0
	Art.wood(self, Rect2(-ext, -400, W + ext * 2, 900), WOOD_WALL, 62, false, 7)
	draw_rect(Rect2(-ext, 466, W + ext * 2, 34), Color("7a4a28"))
	draw_rect(Rect2(-ext, 462, W + ext * 2, 5), Color("5e3819"))
	Art.wood(self, Rect2(-ext, 500, W + ext * 2, 640), WOOD_FLOOR, 58, false, 5)
	draw_rect(Rect2(-ext, 500, W + ext * 2, 10), Color(0, 0, 0, 0.22))
	# ceiling beam and two posts
	for x in [36.0, 1216.0]:
		var post := Rect2(x, 30, 30, 472)
		Art.wood(self, post, Color("6b4226"), 30, true, 3)
		draw_rect(post, Art.INK, false, 3.0)
	var beam := Rect2(-ext, 0, W + ext * 2, 34)
	Art.wood(self, beam, Color("6b4226"), 34, false, 9)
	draw_rect(Rect2(-ext, 32, W + ext * 2, 4), Color("3a2415"))

	_bunting()
	_porthole()
	_portraits()
	_lantern()
	_door()
	_barrel()
	_chest()
	_desk()
	_table()
	_floor()


func _twinkle(p: Vector2) -> void:
	Art.sparkle(self, p, 10 + sin(t * 4.0) * 2.0, Color(1, 1, 1, 0.95))


func _bunting() -> void:
	var cols := [Art.RED, Art.CREAM, Art.BLUE, Art.GOLD]
	var pts := PackedVector2Array()
	for i in 12:
		pts.append(Vector2(392.0 + i * 43.5, 38.0 + sin(PI * i / 11.0) * 14.0))
	Art.path(self, pts, Art.INK, 2.5)
	for i in 11:
		var col: Color = cols[i % 4]
		Art.tri(self, pts[i] + Vector2(4, 1), pts[i + 1] + Vector2(-4, 1), (pts[i] + pts[i + 1]) * 0.5 + Vector2(0, 28), col, Art.INK, 2.5)


func _porthole() -> void:
	var c := Vector2(245, 170)
	Art.disc(self, c, 88, Color("c9973b"), Art.INK, 4)
	draw_circle(c, 68, Color("bfe6ff"), true, -1.0, true)
	Art.disc(self, c + Vector2(28, -30), 13, Color("ffe27a"), Color("f2c14e"), 2.5)
	Art.oval(self, c + Vector2(-26, -34), 18, 8, Color(1, 1, 1, 0.9), Art.CLEAR, 0)
	var level := c.y + 10.0 + sin(t * 1.1) * 5.0
	var glass := Art.oval_pts(c, 68, 68, 48)
	Art.clipped(self, glass, Rect2(c.x - 70, level, 140, 80), Color("3f8fd8"))
	Art.clipped(self, Art.oval_pts(Vector2(c.x - 30, level + 2), 22, 9, 16), Rect2(c.x - 70, level - 12, 140, 13), Color("f3dba0"))
	for i in 3:
		var wx := c.x - 34 + i * 30 + sin(t * 1.6 + i) * 4.0
		Art.arc(self, Vector2(wx, level + 22 + i * 9), 9, PI * 1.15, PI * 1.85, Color(1, 1, 1, 0.7), 2.5)
	Art.ring(self, c, 68, Art.INK, 3.5)
	Art.arc(self, c, 58, PI * 1.08, PI * 1.38, Color(1, 1, 1, 0.75), 5)
	for i in 8:
		var a := TAU * i / 8.0 + 0.39
		Art.disc(self, c + Vector2(cos(a), sin(a)) * 78, 4.5, Color("8a6420"), Art.INK, 2)


func _frame_rect(i: int) -> Rect2:
	return Rect2(432 + i * 102, 98, 88, 112)


func _portraits() -> void:
	var order: Array = Portraits.SOLUTION if on("portraits_done") else Portraits.START
	for i in 4:
		var fr := _frame_rect(i)
		var nail := Vector2(fr.get_center().x, fr.position.y - 12)
		Art.line(self, nail, fr.position + Vector2(18, 3), Color("3a2415"), 2)
		Art.line(self, nail, fr.position + Vector2(fr.size.x - 18, 3), Color("3a2415"), 2)
		Art.disc(self, nail, 3.5, STEEL, Art.INK, 1.5)
		Art.shadow(self, fr.get_center() + Vector2(4, 8), 46, 58, 0.16)
		Portraits.draw_framed(self, str(order[i]), fr, false)
	if on("portraits_done"):
		var nook := Rect2(588, 218, 104, 54)
		Art.box(self, nook, Color("2e1c10"), 6, Art.INK, 3)
		Art.poly(self, PackedVector2Array([Vector2(588, 272), Vector2(692, 272), Vector2(700, 288), Vector2(580, 288)]), WOOD_WALL.lightened(0.1))
		Art.box(self, Rect2(606, 234, 68, 24), Color("f3dfae"), 12, Art.INK, 2.5)
		draw_rect(Rect2(634, 234, 12, 24), Art.RED)
		draw_rect(Rect2(634, 234, 12, 24), Art.INK, false, 2.0)
		if not clues.has("map"):
			_twinkle(Vector2(676, 232))


func _lantern() -> void:
	draw_set_transform(Vector2(915, 34), sin(t * 1.4) * 0.07, Vector2.ONE)
	Art.line(self, Vector2.ZERO, Vector2(0, 54), Art.INK, 3)
	Art.glow(self, Vector2(0, 94), 120, Color(1, 0.85, 0.45, 0.42))
	Art.box(self, Rect2(-18, 52, 36, 12), Color("5a6578"), 4, Art.INK, 2.5)
	Art.box(self, Rect2(-24, 62, 48, 60), Color("fff0a8"), 8, Art.INK, 3)
	Art.oval(self, Vector2(0, 98), 8, 13 + sin(t * 9.0) * 1.5, Art.ORANGE, Art.CLEAR, 0)
	Art.oval(self, Vector2(0, 102), 4, 7, Color("fff3c4"), Art.CLEAR, 0)
	Art.line(self, Vector2(-9, 64), Vector2(-9, 120), Art.INK, 2.5)
	Art.line(self, Vector2(9, 64), Vector2(9, 120), Art.INK, 2.5)
	Art.box(self, Rect2(-27, 120, 54, 11), Color("5a6578"), 4, Art.INK, 2.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _door() -> void:
	var frame := Rect2(1010, 150, 140, 352)
	Art.box(self, frame.grow(12), Color("5e3819"), 10, Art.INK, 4)
	if on("door_open"):
		Art.grad(self, frame, Color("9fd8ff"), Color("e6f6ff"))
		draw_rect(Rect2(1010, 392, 140, 110), Color("3f8fd8"))
		Art.glow(self, Vector2(1080, 300), 230, Color(1, 0.97, 0.7, 0.55))
		Art.disc(self, Vector2(1090, 236), 24, Color("ffe27a"), Color("f2c14e"), 3)
		Art.poly(self, PackedVector2Array([Vector2(1150, 150), Vector2(1196, 170), Vector2(1196, 520), Vector2(1150, 502)]), Color("a8693a"))
		return
	Art.box(self, frame, Color("a8693a"), 6, Art.INK, 3)
	for k in 3:
		Art.line(self, Vector2(1045 + k * 35, 154), Vector2(1045 + k * 35, 498), Color("8a5529"), 3)
	for y in [176.0, 448.0]:
		Art.box(self, Rect2(1010, y, 140, 18), Color("5a6578"), 3, Art.INK, 2.5)
		for k in 4:
			Art.disc(self, Vector2(1026 + k * 36, y + 9), 3, Color("c9ced6"), Art.CLEAR, 0)
	_wheel(self, Vector2(1080, 316), 1.0, false)


## Ship's wheel; without its top-right handle until the player brings it.
func _wheel(ci: CanvasItem, c: Vector2, k: float, complete: bool) -> void:
	var wood := Color("d39a55")
	for i in 8:
		var a := TAU * i / 8.0 - PI / 2
		var d := Vector2(cos(a), sin(a))
		if i == 1 and not complete:
			continue
		Art.line(ci, c + d * 34 * k, c + d * 55 * k, Art.INK, 13 * k)
		Art.line(ci, c + d * 34 * k, c + d * 53.5 * k, wood, 7.5 * k)
	Art.ring(ci, c, 36 * k, Art.INK, 14 * k)
	Art.ring(ci, c, 36 * k, wood, 8.5 * k)
	for i in 8:
		var a2 := TAU * i / 8.0 - PI / 2
		var d2 := Vector2(cos(a2), sin(a2))
		Art.line(ci, c, c + d2 * 31 * k, Art.INK, 7 * k)
		Art.line(ci, c, c + d2 * 31 * k, wood, 3.5 * k)
	if not complete:
		var gap := c + Vector2(cos(-PI / 4), sin(-PI / 4)) * 36 * k
		Art.disc(ci, gap, 5.5 * k, Color("2e1c10"), Art.INK, 2)
	Art.disc(ci, c, 11 * k, Art.GOLD, Art.INK, 3)


func _barrel() -> void:
	var c := Vector2(190, 448)
	Art.shadow(self, Vector2(190, 506), 64, 10)
	var keep := PackedVector2Array([Vector2(100, 392), Vector2(280, 392), Vector2(280, 504), Vector2(100, 504)])
	for part in Geometry2D.intersect_polygons(Art.oval_pts(c, 58, 76, 40), keep):
		Art.poly(self, part, Color("b9783f"), Art.INK, 3)
	for dx in [-32.0, -11.0, 11.0, 32.0]:
		var reach := 76.0 * sqrt(maxf(0.0, 1.0 - pow(dx / 58.0, 2.0)))
		Art.line(self, Vector2(c.x + dx, maxf(396.0, c.y - reach + 4)), Vector2(c.x + dx, minf(500.0, c.y + reach - 4)), Color("8a5529"), 2.5)
	for y in [412.0, 484.0]:
		var half := 58.0 * sqrt(1.0 - pow((y - c.y) / 76.0, 2.0))
		Art.line(self, Vector2(c.x - half, y), Vector2(c.x + half, y), Art.INK, 13)
		Art.line(self, Vector2(c.x - half + 2.5, y), Vector2(c.x + half - 2.5, y), Color("5a6578"), 7.5)
	var top_half := 58.0 * sqrt(1.0 - pow((392.0 - c.y) / 76.0, 2.0))
	Art.oval(self, Vector2(c.x, 392), top_half, 11, Color("2e1c10"), Art.INK, 3)
	if not on("got_crowbar"):
		_crowbar(self, Vector2(180, 396), Vector2(214, 332), 1.0)
		_twinkle(Vector2(236, 338))


func _crowbar(ci: CanvasItem, from: Vector2, to: Vector2, k: float) -> void:
	var d := (to - from).normalized()
	var n := Vector2(-d.y, d.x)
	var hook := PackedVector2Array([from, to, to + d * 9 * k + n * 9 * k, to + n * 19 * k - d * 1 * k])
	Art.path(ci, hook, Art.INK, 10 * k)
	Art.path(ci, hook, STEEL, 5 * k)
	Art.line(ci, from, from + d * 12 * k, Color("c9ced6"), 5 * k)


func _chest() -> void:
	Art.shadow(self, Vector2(333, 508), 78, 9)
	var body := Rect2(266, 448, 134, 58)
	if on("chest_open"):
		Art.poly(self, PackedVector2Array([Vector2(264, 428), Vector2(402, 428), Vector2(394, 384), Vector2(272, 384)]), Color("8a5529"))
		for x in [292.0, 366.0]:
			Art.poly(self, PackedVector2Array([Vector2(x, 428), Vector2(x + 14, 428), Vector2(x + 13, 384), Vector2(x + 1, 384)]), Color("d9a441"), Art.INK, 2.5)
		Art.box(self, Rect2(266, 426, 134, 28), Color("2e1c10"), 4, Art.INK, 3)
		for k in 4:
			Art.disc(self, Vector2(290 + k * 28, 446 - (k % 2) * 4), 9, Art.GOLD, Art.INK, 2.5)
	else:
		Art.box(self, Rect2(262, 414, 142, 44), Color("a8693a"), 18, Art.INK, 3)
		for x in [292.0, 366.0]:
			Art.box(self, Rect2(x, 414, 14, 44), Color("d9a441"), 3, Art.INK, 2.5)
	Art.box(self, body, Color("b9783f"), 6, Art.INK, 3)
	for x in [292.0, 366.0]:
		Art.box(self, Rect2(x, 448, 14, 58), Color("d9a441"), 3, Art.INK, 2.5)
	if not on("chest_open"):
		Art.padlock(self, Vector2(333, 462), 0.62, Color("c9ced6"))


func _desk() -> void:
	Art.shadow(self, Vector2(588, 506), 196, 12)
	Art.box(self, Rect2(440, 360, 296, 142), Color("8a5529"), 8, Art.INK, 3)
	for k in 2:
		var drawer := Rect2(456 + k * 140, 378, 124, 50)
		Art.box(self, drawer, Color("a8693a"), 8, Art.INK, 3)
		Art.disc(self, drawer.get_center(), 7, Art.GOLD, Art.INK, 2.5)
	Art.box(self, Rect2(456, 440, 264, 48), Color("7a4a28"), 8, Color("5e3819"), 2)
	Art.box(self, Rect2(424, 338, 328, 26), Color("b9783f"), 8, Art.INK, 3)
	# spyglass
	Art.box(self, Rect2(442, 318, 46, 18), Color("c9973b"), 6, Art.INK, 2.5)
	Art.box(self, Rect2(484, 320, 20, 14), Color("e8c56a"), 4, Art.INK, 2.5)
	# logbook, open
	Art.line(self, Vector2(518, 339), Vector2(642, 339), Color("7a4a28"), 6)
	Art.poly(self, PackedVector2Array([Vector2(520, 336), Vector2(580, 331), Vector2(580, 300), Vector2(520, 306)]), Art.WHITE, Art.INK, 2.5)
	Art.poly(self, PackedVector2Array([Vector2(580, 331), Vector2(640, 336), Vector2(640, 306), Vector2(580, 300)]), Art.WHITE, Art.INK, 2.5)
	for k in 3:
		Art.line(self, Vector2(529, 314 + k * 7), Vector2(572, 310 + k * 7), Color("9aa3b5"), 2)
		Art.line(self, Vector2(588, 310 + k * 7), Vector2(631, 314 + k * 7), Color("9aa3b5"), 2)
	if not clues.has("log"):
		_twinkle(Vector2(644, 296))
	# ink pot and quill
	Art.poly(self, PackedVector2Array([Vector2(700, 322), Vector2(732, 262), Vector2(742, 268), Vector2(726, 300)]), Art.CREAM, Art.INK, 2.5)
	Art.line(self, Vector2(696, 330), Vector2(734, 266), Art.INK, 2.5)
	Art.box(self, Rect2(680, 316, 30, 22), Color("2f2a4a"), 7, Art.INK, 2.5)


func _table() -> void:
	Art.shadow(self, Vector2(838, 506), 64, 9)
	Art.box(self, Rect2(826, 420, 24, 76), Color("8a5529"), 4, Art.INK, 3)
	Art.box(self, Rect2(804, 490, 68, 14), Color("8a5529"), 6, Art.INK, 3)
	Art.box(self, Rect2(776, 404, 124, 20), Color("b9783f"), 8, Art.INK, 3)
	var b := Rect2(796, 350, 84, 54)
	if on("box_done"):
		Art.poly(self, PackedVector2Array([Vector2(796, 352), Vector2(880, 352), Vector2(872, 318), Vector2(804, 318)]), Color("a8693a"))
		Art.box(self, Rect2(800, 348, 76, 16), Color("2e1c10"), 4, Art.INK, 2.5)
	Art.box(self, b, Color("d39a55"), 8, Art.INK, 3)
	for k in 2:
		Art.box(self, Rect2(796 + k * 70, 350, 14, 14), Art.GOLD, 4, Art.INK, 2)
		Art.box(self, Rect2(796 + k * 70, 390, 14, 14), Art.GOLD, 4, Art.INK, 2)
	var dots := [Color("f4a340"), Color("b3b9c6"), Color("ffd23e")]
	for k in 3:
		var p := Vector2(817 + k * 21, 377)
		if on("box_ready"):
			var col: Color = dots[k]
			Art.disc(self, p, 8, col, Art.INK, 2.5)
		else:
			Art.disc(self, p, 7.5, Color("5e3819"), Art.INK, 2)
	if has("figures"):
		_twinkle(Vector2(884, 346))


func _floor() -> void:
	FloorMap.draw_compass(self, Vector2(640, 574), 80, 0.36, 24, true)
	if on("floor_done"):
		Art.box(self, Rect2(766, 548, 66, 30), Color("2e1c10"), 4, Art.INK, 3)
		draw_set_transform(Vector2(800, 600), -0.12, Vector2.ONE)
		Art.box(self, Rect2(-37, -9, 74, 18), WOOD_FLOOR.lightened(0.12), 3, Art.INK, 2.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	elif on("floor_ready"):
		_crowbar(self, Vector2(744, 640), Vector2(806, 616), 1.0)


func draw_item(ci: CanvasItem, id: String, r: Rect2) -> void:
	var k := r.size.x / 70.0
	var c := r.get_center()
	match id:
		"crowbar":
			_crowbar(ci, r.position + Vector2(14, 60) * k, r.position + Vector2(46, 14) * k, k)
		"chest_key":
			ci.draw_set_transform(c, -0.6, Vector2.ONE)
			Art.key(ci, Vector2(4, 0) * k, 0.85 * k, Color("aeb6c4"))
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"figures":
			River.draw_thing(ci, "cat", r.position + Vector2(20, 24) * k, 0.38 * k)
			River.draw_thing(ci, "mouse", r.position + Vector2(52, 28) * k, 0.36 * k)
			River.draw_thing(ci, "cheese", r.position + Vector2(36, 54) * k, 0.4 * k)
		"handle":
			ci.draw_set_transform(c, -0.7, Vector2.ONE)
			Art.box(ci, Rect2(Vector2(-30, -6) * k, Vector2(14, 12) * k), Color("c9ced6"), 3 * k, Art.INK, 2.5 * k)
			Art.box(ci, Rect2(Vector2(-18, -9) * k, Vector2(40, 18) * k), Color("d39a55"), 9 * k, Art.INK, 3 * k)
			Art.disc(ci, Vector2(24, 0) * k, 11 * k, Color("d39a55"), Art.INK, 3 * k)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func draw_clue(ci: CanvasItem, id: String, r: Rect2) -> void:
	match id:
		"log":
			var page := Rect2(r.position + Vector2(20, 0), Vector2(680, 400))
			Art.box(ci, page, Color("fff9e8"), 10, Art.INK, 3, 8)
			ci.draw_rect(Rect2(page.position.x + 2, page.position.y + 4, 24, page.size.y - 8), Color("7a4a28"))
			Art.text(ci, page.position + Vector2(50, 34), "四个海盗站成一排照相。从左到右：", 26, Color("7a6a8c"))
			for i in 4:
				var y := page.position.y + 82 + i * 44
				Art.disc(ci, Vector2(page.position.x + 68, y), 17, Art.GOLD, Art.INK, 2.5)
				Art.ctext(ci, Vector2(page.position.x + 68, y), str(i + 1), 24)
				Art.text(ci, Vector2(page.position.x + 98, y), Portraits.RULES[i], 30)
			var faces := ["pig", "red", "eye", "hook"]
			for i in 4:
				var face: String = faces[i]
				var fr := Rect2(page.position.x + 72 + i * 150, page.position.y + 250, 78, 96)
				Portraits.draw_framed(ci, face, fr, false)
				Art.ctext(ci, Vector2(fr.get_center().x, fr.end.y + 22), str(Portraits.NAMES[face]), 24)
		"map":
			var sheet := Rect2(r.position + Vector2(10, 0), Vector2(700, 400))
			Art.box(ci, sheet, Color("c9a25f"), 20, Art.INK, 3, 8)
			Art.box(ci, sheet.grow(-9), Color("f3dfae"), 12)
			var cell := Vector2(48, 44)
			var origin := sheet.position + Vector2(36, 78)
			Art.text(ci, Vector2(origin.x, sheet.position.y + 46), "船舱的地板", 26, Color("7a5a3a"))
			for index in FloorMap.COLS * FloorMap.ROWS:
				var cr := Rect2(origin + Vector2((index % FloorMap.COLS) * cell.x, (index / FloorMap.COLS) * cell.y), cell)
				ci.draw_rect(cr, Color("efd49a"))
				ci.draw_rect(cr, Color("8a6a3a"), false, 2.0)
			var start := origin + (Vector2(FloorMap.START) + Vector2(0.5, 0.5)) * cell
			FloorMap.draw_barrel_top(ci, start, 17)
			Art.line(ci, start + Vector2(0, 20), Vector2(start.x, origin.y + 232), Color("8a6a3a"), 2.5)
			Art.ctext(ci, Vector2(start.x, origin.y + 248), "木桶", 24, Color("7a5a3a"))
			var tx := origin.x + FloorMap.COLS * cell.x + 40
			Art.text(ci, Vector2(tx, sheet.position.y + 62), "从木桶出发：", 28)
			var lines: Array = FloorMap.route_lines()
			for i in lines.size():
				var y2 := sheet.position.y + 112 + i * 46
				Art.disc(ci, Vector2(tx + 16, y2), 16, Art.GOLD, Art.INK, 2.5)
				Art.ctext(ci, Vector2(tx + 16, y2), str(i + 1), 22)
				Art.text(ci, Vector2(tx + 44, y2), str(lines[i]), 30)
			Art.text(ci, Vector2(tx, sheet.position.y + 112 + lines.size() * 46 + 4), "宝藏就在脚下！", 28, Art.RED.darkened(0.2))
			Art.ctext(ci, Vector2(sheet.get_center().x, sheet.end.y - 30), "哪边是北？看看船舱地板上画的指南针！", 24, Color("7a5a3a"))
