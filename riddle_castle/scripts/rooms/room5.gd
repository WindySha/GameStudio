extends "res://scripts/room_base.gd"
## Room 5 - the "Little Star" space module (starts in dim emergency light).
## Floating toolbox -> battery -> power panel (circuit puzzle) -> lights on.
## Star-chart sudoku -> its four glowing cells give the locker code 3-4-2-1 -> nav chip
## -> navigation console (one-stroke constellation; the memo on the wall gives the trick)
## -> launch console (press the sums in rising order) -> escape-pod hatch.

const Sudoku = preload("res://scripts/puzzles/sudoku.gd")
const OneStroke = preload("res://scripts/puzzles/one_stroke.gd")

const WALL := Color("5d6f94")
const FLOOR := Color("3c4664")
const METAL := Color("8c9bbd")
const DARK := Color("2b3350")
const SCREEN_OFF := Color("151a2e")
const SCREEN_ON := Color("103c4c")
const SCREEN_INK := Color("7fe3d0")


func room_items() -> Dictionary:
	return {
		"battery": {"name": "能量电池", "desc": "一块沉甸甸的电池，里面还有电。"},
		"chip": {"name": "导航芯片", "desc": "一块闪着蓝光的小芯片，上面画着星星。"},
	}


func room_clues() -> Dictionary:
	return {"memo": "教授的备忘", "sudoku": "星图数独"}


func intro() -> String:
	return "这里是星星号太空舱。糟糕，停电了，只有红色的应急灯还亮着！先想办法把电接通吧。"


func setup() -> void:
	animated = true
	add_spot("window", Rect2(470, 60, 330, 200))
	add_spot("panel", Rect2(126, 116, 168, 218))
	add_spot("locker", Rect2(126, 366, 168, 204))
	add_spot("nav", Rect2(442, 306, 194, 236))
	add_spot("launch", Rect2(648, 306, 204, 236))
	add_spot("chart", Rect2(836, 86, 168, 188))
	add_spot("memo", Rect2(858, 294, 128, 106))
	add_spot("hatch", Rect2(1020, 190, 152, 350))
	add_spot("toolbox", Rect2(312, 236, 124, 128))


func on_tap(id: String) -> void:
	var lit := on("power_on")
	match id:
		"toolbox":
			if on("got_battery"):
				say("工具箱已经空了，它还在慢悠悠地飘着。")
			else:
				turn_on("got_battery")
				give("battery")
				say("工具箱里有一块【能量电池】！它能装在哪里呢？", "happy")
		"panel":
			if lit:
				say("电源已经接通，灯全亮了。")
			elif not on("battery_in"):
				say("墙上的电源盒里空空的，少了一块电池。", "think")
			else:
				open_puzzle("res://scripts/puzzles/circuit.gd", {}, func() -> void:
					turn_on("power_on")
					sfx("bell")
					say("来电啦！灯亮了，屏幕也醒了。看看墙上的星图屏幕吧。", "happy"))
		"chart":
			if not lit:
				say("屏幕黑黑的，没有电。", "think")
			elif on("sudoku_done"):
				show_clue("sudoku")
			else:
				open_puzzle("res://scripts/puzzles/sudoku.gd", {}, func() -> void:
					if not clues.has("sudoku"):
						clues.append("sudoku")
					turn_on("sudoku_done")
					say("数独解开了！金框格子里的数，按小圆牌 1、2、3、4 的顺序读出来，是一个密码。已经记进线索本啦。", "happy"))
		"memo":
			if lit:
				show_clue("memo")
			else:
				say("墙上贴着一张纸条，可是太暗了，看不清上面的字。", "think")
		"locker":
			if not on("locker_open"):
				open_puzzle("res://scripts/puzzles/code_lock.gd", {"code": Sudoku.code(), "title": "储物柜的密码锁"}, func() -> void:
					turn_on("locker_open")
					sfx("open")
					say("柜门开了！里面有一块闪闪发光的芯片。", "wow"))
			elif not on("got_chip"):
				turn_on("got_chip")
				give("chip")
				say("拿到了【导航芯片】。把它插到导航台上试试。", "happy")
			else:
				say("储物柜里已经空了。")
		"nav":
			if not lit:
				say("导航台没有电，按什么都没反应。", "think")
			elif not on("chip_in"):
				say("导航台的屏幕上写着：请插入导航芯片。", "think")
			elif on("route_set"):
				say("航线已经设定好了。去右边的发射台看看吧。")
			else:
				open_puzzle("res://scripts/puzzles/one_stroke.gd", {}, func() -> void:
					turn_on("route_set")
					say("航线设定完成！现在可以到发射台启动逃生舱了。", "happy"))
		"launch":
			if not lit:
				say("发射台没有电，按钮都是暗的。", "think")
			elif not on("route_set"):
				say("发射台提示：请先在导航台设定航线。", "think")
			elif on("launched"):
				say("逃生舱已经启动，舱门打开了。")
			else:
				open_puzzle("res://scripts/puzzles/launch.gd", {}, func() -> void:
					turn_on("launched")
					sfx("open")
					say("发射程序启动！逃生舱的舱门打开了，快进去！", "wow"))
		"hatch":
			if on("launched"):
				turn_on("hatch_open")
				say("坐稳了，出发！", "happy")
				escape()
			else:
				sfx("wrong")
				say("逃生舱的舱门关得紧紧的。要在发射台启动它才行。", "think")
		"window":
			say("窗外有一颗戴着光环的行星，还有好多一闪一闪的星星。")


func on_use(item: String, id: String) -> bool:
	if item == "battery" and id == "panel":
		drop("battery")
		turn_on("battery_in")
		sfx("use")
		say("电池装好了！可是里面的电线乱成一团。点一下电源盒，把线路接通。")
		return true
	if item == "chip" and id == "nav":
		drop("chip")
		turn_on("chip_in")
		sfx("use")
		say("芯片插好了，屏幕上出现了一张星座图。点一下导航台。", "happy")
		return true
	return false


func hints() -> Array:
	return [
		{"done": on("got_battery"), "spot": "toolbox", "tips": [
			"停电了，得先找到一块电池。看看房间里飘着什么东西？",
			"点一下飘在空中的红色工具箱。"]},
		{"done": on("battery_in"), "spot": "panel", "tips": [
			"把电池装进左边墙上的电源盒：先点右边格子里的电池，再点电源盒。"]},
		{"done": on("power_on"), "spot": "panel", "puzzle": "circuit", "auto": true, "tips": [
			"点开电源盒。转动电线方块，让电从电池一路流到灯泡。",
			"从电池那一头开始，一块一块往前接。电线发亮，就说明电已经流到那里了。",
			"电要这样走：先向下一格，向右一格，向上走到最顶上一行，向右两格，向下两格，再向右到灯泡。"]},
		{"done": on("sudoku_done"), "spot": "chart", "puzzle": "sudoku", "auto": true, "tips": [
			"墙上的星图屏幕亮了，点开看看。每一行、每一列、每个粗框里，1 2 3 4 都只能出现一次。",
			"先找最容易的格子。第一行已经有 1 和 4，还差 2 和 3；最右边一列已经有 2 了，所以右上角只能填 3。",
			"答案是：第一行 2 1 4 3，第二行 4 3 1 2，第三行 1 2 3 4，第四行 3 4 2 1。"]},
		{"done": on("locker_open"), "spot": "locker", "puzzle": "code_lock", "auto": true, "tips": [
			"储物柜的密码藏在数独里。打开线索本，看看那四个金框格子。",
			"按小圆牌 1、2、3、4 的顺序，把金框格子里的数读出来。",
			"储物柜的密码是 3、4、2、1。"]},
		{"done": on("got_chip"), "spot": "locker", "tips": ["储物柜打开了，点一下，把里面的芯片拿走。"]},
		{"done": on("chip_in"), "spot": "nav", "tips": [
			"把导航芯片插进导航台：先点右边格子里的芯片，再点导航台。"]},
		{"done": on("route_set"), "spot": "nav", "puzzle": "one_stroke", "auto": true, "tips": [
			"要一笔画完所有的线。墙上贴着教授的备忘，上面有一个小窍门。",
			"数一数每颗星星连着几条线。只有最下面的两颗星星连着 3 条线（单数），要从它们当中的一颗出发。",
			"从左下角出发，这样走：左上、最顶上、右上、左上、中间、右上、右下、中间、左下、右下。"]},
		{"done": on("launched"), "spot": "launch", "puzzle": "launch", "auto": true, "tips": [
			"点开发射台。先把六个按钮上的算式都算出来。",
			"六个得数是 12、14、16、18、21、25。从小到大按。",
			"按的顺序是：3×4，6+8，4×4，2×9，30−9，45−20。"]},
		{"done": on("hatch_open"), "spot": "hatch", "tips": ["逃生舱的舱门打开了。点一下舱门，出发！"]},
	]


func walkthrough() -> Array:
	return [
		["tap", "toolbox"], ["use", "battery", "panel"], ["tap", "panel"], ["solve"],
		["tap", "memo"], ["tap", "chart"], ["solve"], ["tap", "chart"],
		["tap", "locker"], ["solve"], ["tap", "locker"],
		["use", "chip", "nav"], ["tap", "nav"], ["solve"],
		["tap", "launch"], ["solve"], ["tap", "hatch"],
	]


# --------------------------------------------------------------------- drawing

func draw_room() -> void:
	var ext := 640.0
	var lit := on("power_on")
	_walls(ext, lit)
	if lit:
		_window()
	_locker()
	_consoles()
	_chart()
	_memo()
	_hatch()
	_pencil()
	if not lit:
		# emergency lighting: everything dark except what glows by itself
		draw_rect(Rect2(-ext, -400, W + ext * 2, 1540), Color(0.02, 0.03, 0.1, 0.62))
		_window()
		var pulse := 0.5 + 0.5 * sin(t * 3.0)
		Art.glow(self, Vector2(380, 44), 200 + 40 * pulse, Color(1, 0.25, 0.2, 0.22 + 0.3 * pulse))
	_beacon(lit)
	_panel()
	_toolbox()


func _twinkle(p: Vector2) -> void:
	Art.sparkle(self, p, 10 + sin(t * 4.0) * 2.0, Color(1, 1, 1, 0.95))


func _walls(ext: float, lit: bool) -> void:
	draw_rect(Rect2(-ext, -400, W + ext * 2, 920), WALL)
	for i in range(-4, 12):
		var x := i * 160.0
		Art.box(self, Rect2(x + 8, 34, 144, 472), WALL.lightened(0.08), 22, WALL.darkened(0.25), 3)
		for p in [Vector2(24, 52), Vector2(136, 52), Vector2(24, 488), Vector2(136, 488)]:
			draw_circle(Vector2(x + p.x, p.y), 4.5, WALL.darkened(0.3))
	# ceiling with a light strip
	draw_rect(Rect2(-ext, -400, W + ext * 2, 424), WALL.darkened(0.22))
	if lit:
		Art.glow(self, Vector2(640, 16), 520, Color(1, 0.97, 0.8, 0.16))
	Art.box(self, Rect2(200, 6, 880, 14), Color("fdf6d8") if lit else Color("394158"), 7, Art.INK, 2.5)
	# floor: metal plates
	draw_rect(Rect2(-ext, 520, W + ext * 2, 620), FLOOR)
	var y := 578.0
	while y < 1140.0:
		draw_line(Vector2(-ext, y), Vector2(W + ext, y), FLOOR.darkened(0.22), 3.0)
		y += 58.0
	for i in range(-5, 17):
		var fx := i * 128.0
		draw_line(Vector2(fx, 530), Vector2(640 + (fx - 640) * 2.1, 1140), FLOOR.darkened(0.22), 3.0)
	# warning stripe along the bottom of the wall
	draw_rect(Rect2(-ext, 512, W + ext * 2, 18), Art.GOLD)
	for i in range(-17, 50):
		var sx := i * 40.0
		draw_colored_polygon(PackedVector2Array([Vector2(sx, 512), Vector2(sx + 18, 512), Vector2(sx + 8, 530), Vector2(sx - 10, 530)]), Art.INK)
	draw_line(Vector2(-ext, 512), Vector2(W + ext, 512), Art.INK, 3.0)
	draw_line(Vector2(-ext, 530), Vector2(W + ext, 530), Art.INK, 3.0)


func _window() -> void:
	var frame := Rect2(470, 60, 330, 200)
	Art.box(self, frame.grow(14), METAL, 44, Art.INK, 4)
	Art.box(self, frame, Color("0c0f2e"), 32, Art.INK, 3)
	for i in 30:
		var p := frame.position + Vector2(30 + Art.rnd(i * 5 + 1) * (frame.size.x - 60), 16 + Art.rnd(i * 5 + 2) * (frame.size.y - 32))
		var tw := 0.5 + 0.5 * sin(t * (1.0 + Art.rnd(i) * 2.0) + i)
		Art.sparkle(self, p, 2.5 + Art.rnd(i * 7) * 4.0, Color(1, 1, 0.9, 0.3 + 0.65 * tw))
	# ringed planet
	var pc := Vector2(704, 146)
	_ring(pc, 74, 18, -0.35, PI, TAU)
	Art.disc(self, pc, 40, Color("f2a65a"), Art.INK, 3)
	Art.oval(self, pc + Vector2(-5, -14), 24, 5, Color("e2893c"), Art.CLEAR, 0)
	Art.oval(self, pc + Vector2(7, 12), 22, 5, Color("e2893c"), Art.CLEAR, 0)
	_ring(pc, 74, 18, -0.35, 0.0, PI)
	# a little blue planet
	Art.disc(self, Vector2(548, 204), 21, Color("6fb7f0"), Art.INK, 3)
	Art.oval(self, Vector2(541, 198), 8, 6, Color("7ed68a"), Art.CLEAR, 0)
	Art.oval(self, Vector2(556, 212), 6, 4, Color("7ed68a"), Art.CLEAR, 0)
	for bx in [512.0, 635.0, 758.0]:
		draw_circle(Vector2(bx, 53), 4.0, Art.INK)
		draw_circle(Vector2(bx, 267), 4.0, Art.INK)


## Half of a tilted planet ring (angles from..to on the ellipse).
func _ring(c: Vector2, rx: float, ry: float, tilt: float, from: float, to: float) -> void:
	var pts := PackedVector2Array()
	for i in 17:
		var a := lerpf(from, to, i / 16.0)
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry).rotated(tilt))
	Art.path(self, pts, Art.INK, 11)
	Art.path(self, pts, Color("ffe3a3"), 6)


func _beacon(lit: bool) -> void:
	var blink := 0.5 + 0.5 * sin(t * 3.0)
	Art.disc(self, Vector2(380, 34), 15, Color("8a3a3a") if lit else Color(1.0, 0.25 + 0.2 * blink, 0.22), Art.INK, 3)
	Art.box(self, Rect2(358, 18, 44, 12), Color("394158"), 5, Art.INK, 3)


func _bolt(ci: CanvasItem, c: Vector2, k: float, col: Color) -> void:
	Art.poly(ci, PackedVector2Array([c + Vector2(4, -18) * k, c + Vector2(-10, 2) * k, c + Vector2(-1, 2) * k, c + Vector2(-5, 18) * k,
		c + Vector2(10, -4) * k, c + Vector2(1, -4) * k, c + Vector2(6, -18) * k]), col, Art.INK, maxf(1.5, 2.0 * k))


## Upright battery, about 30 x 58 at k = 1, centred on c.
func _battery(ci: CanvasItem, c: Vector2, k: float) -> void:
	Art.box(ci, Rect2(c + Vector2(-7, -30) * k, Vector2(14, 10) * k), Color("c9ced6"), 3 * k, Art.INK, maxf(2.0, 2.0 * k))
	Art.box(ci, Rect2(c + Vector2(-15, -22) * k, Vector2(30, 48) * k), Art.GREEN, 6 * k, Art.INK, maxf(2.5, 2.2 * k))
	Art.box(ci, Rect2(c + Vector2(-15, -22) * k, Vector2(30, 13) * k), Art.GOLD, 5 * k, Art.INK, maxf(2.5, 2.2 * k))
	_bolt(ci, c + Vector2(0, 9) * k, 0.62 * k, Art.WHITE)


## Square chip with pins, about 44 x 44 at k = 1, centred on c.
func _chip(ci: CanvasItem, c: Vector2, k: float) -> void:
	for i in 3:
		var o := (i - 1) * 11.0 * k
		Art.line(ci, c + Vector2(o, -24 * k), c + Vector2(o, 24 * k), Color("c9ced6"), 4 * k)
		Art.line(ci, c + Vector2(-24 * k, o), c + Vector2(24 * k, o), Color("c9ced6"), 4 * k)
	Art.box(ci, Rect2(c - Vector2(18, 18) * k, Vector2(36, 36) * k), Art.BLUE, 6 * k, Art.INK, maxf(2.5, 2.5 * k))
	Art.star(ci, c, 10 * k, Art.GOLD, Art.INK, maxf(1.5, 1.8 * k))


func _panel() -> void:
	var body := Rect2(130, 120, 160, 210)
	Art.line(self, Vector2(210, 124), Vector2(210, 22), Art.INK, 10)
	Art.line(self, Vector2(210, 124), Vector2(210, 22), Color("f2a65a"), 5)
	Art.box(self, body, Color("e9b44c"), 16, Art.INK, 4)
	Art.box(self, Rect2(142, 132, 136, 46), Color("3a4058"), 10, Art.INK, 3)
	_bolt(self, Vector2(178, 155), 1.0, Art.GOLD)
	var lamp := Art.GREEN
	if not on("power_on"):
		lamp = Art.RED if fmod(t, 1.0) < 0.6 else Color("6b2a2a")
	Art.disc(self, Vector2(246, 155), 12, lamp, Art.INK, 3)
	var slot := Rect2(166, 194, 88, 122)
	Art.box(self, slot, Color("2a2f45"), 12, Art.INK, 3)
	if on("battery_in"):
		_battery(self, slot.get_center() + Vector2(0, 6), 1.9)
		if not on("power_on"):
			_twinkle(Vector2(272, 196))
	else:
		Art.box(self, Rect2(186, 222, 48, 72), Color(1, 1, 1, 0.0), 8, Color("77819c"), 3)
		Art.ctext(self, Vector2(210, 208), "+", 26, Color("9aa5c0"))
		Art.ctext(self, Vector2(210, 303), "-", 26, Color("9aa5c0"))


func _locker() -> void:
	var body := Rect2(130, 370, 160, 196)
	Art.shadow(self, Vector2(210, 568), 100, 10)
	Art.box(self, body, Color("7483a8"), 14, Art.INK, 4)
	if on("locker_open"):
		Art.box(self, body.grow(-12), Color("1d2238"), 8, Art.INK, 3)
		Art.line(self, Vector2(146, 492), Vector2(274, 492), Color("56628a"), 6)
		if not on("got_chip"):
			Art.glow(self, Vector2(210, 460), 62, Color(0.4, 0.8, 1, 0.55))
			_chip(self, Vector2(210, 462), 1.05)
			_twinkle(Vector2(240, 432))
		Art.poly(self, PackedVector2Array([Vector2(130, 374), Vector2(108, 392), Vector2(108, 578), Vector2(130, 562)]), Color("94a3c6"))
		return
	Art.box(self, body.grow(-12), Color("94a3c6"), 8, Color("56628a"), 3)
	for k in 3:
		Art.line(self, Vector2(162, 398 + k * 12), Vector2(258, 398 + k * 12), Color("56628a"), 4)
	Art.box(self, Rect2(158, 448, 104, 44), Art.GOLD, 8, Art.INK, 3)
	for k in 4:
		Art.box(self, Rect2(165 + k * 23.5, 457, 19, 26), Art.WHITE, 4, Art.INK, 2)
	Art.box(self, Rect2(194, 514, 32, 13), Color("3a4058"), 6, Art.INK, 2.5)
	if on("sudoku_done"):
		_twinkle(Vector2(268, 442))


func _consoles() -> void:
	var lit := on("power_on")
	Art.shadow(self, Vector2(642, 548), 236, 12)
	# navigation monitor
	Art.box(self, Rect2(527, 398, 20, 20), Color("3a4058"), 3, Art.INK, 3)
	var nav := Rect2(452, 312, 170, 94)
	Art.box(self, nav, DARK, 14, Art.INK, 4)
	var ns := nav.grow(-10)
	Art.box(self, ns, SCREEN_ON if lit else SCREEN_OFF, 8)
	if lit:
		_nav_screen(ns)
	# launch board with six lamps
	Art.box(self, Rect2(737, 398, 20, 20), Color("3a4058"), 3, Art.INK, 3)
	var board := Rect2(662, 312, 170, 94)
	Art.box(self, board, DARK, 14, Art.INK, 4)
	var lamp_cols := [Art.RED, Art.GOLD, Art.BLUE, Art.PURPLE, Art.PINK, Art.TEAL]
	for i in 6:
		var c := Vector2(board.position.x + 34 + (i % 3) * 51, board.position.y + 30 + int(i / 3.0) * 36)
		var col := Color("46547e")
		if lit and on("launched"):
			col = Art.GREEN
		elif lit:
			col = lamp_cols[i]
		Art.disc(self, c, 13, col, Art.INK, 2.5)
	# the desk both stand on
	Art.poly(self, PackedVector2Array([Vector2(424, 434), Vector2(438, 410), Vector2(846, 410), Vector2(860, 434)]), Color("6a78a3"))
	Art.box(self, Rect2(430, 430, 424, 112), Color("46527a"), 12, Art.INK, 4)
	Art.line(self, Vector2(642, 438), Vector2(642, 536), Art.INK, 3)
	for i in 2:
		var plate := Rect2(472 + i * 210, 452, 130, 44)
		Art.box(self, plate, DARK, 10, Art.INK, 3)
		Art.ctext(self, plate.get_center(), "导航台" if i == 0 else "发射台", 26, Art.CREAM if lit else Color("8f9bb5"))
	# chip slot under the navigation plate
	Art.box(self, Rect2(508, 510, 58, 16), SCREEN_OFF, 5, Art.INK, 2.5)
	if on("chip_in"):
		Art.box(self, Rect2(518, 506, 38, 12), Art.BLUE, 4, Art.INK, 2.5)
	if lit and on("chip_in") and not on("route_set"):
		_twinkle(Vector2(614, 318))
	if lit and on("route_set") and not on("launched"):
		_twinkle(Vector2(824, 318))


func _nav_screen(ns: Rect2) -> void:
	if not on("chip_in"):
		var ink := Color(SCREEN_INK, 0.7 + 0.3 * sin(t * 4.0))
		Art.ctext(self, ns.get_center() + Vector2(0, -15), "请插入", 22, ink)
		Art.ctext(self, ns.get_center() + Vector2(0, 15), "导航芯片", 22, ink)
		return
	var k := 0.17
	var o := ns.get_center() - Vector2(290, 330) * k
	var col := Art.GOLD if on("route_set") else Color(1, 1, 1, 0.5)
	for l in OneStroke.LINES:
		var a: Vector2 = o + OneStroke.STARS[int(l[0])] * k
		var b: Vector2 = o + OneStroke.STARS[int(l[1])] * k
		Art.line(self, a, b, col, 2.5)
	for s in OneStroke.STARS:
		var sp: Vector2 = o + s * k
		draw_circle(sp, 4.0, Art.GOLD if on("route_set") else Art.WHITE)


func _chart() -> void:
	var lit := on("power_on")
	var frame := Rect2(840, 90, 160, 180)
	Art.box(self, frame, DARK, 16, Art.INK, 4)
	var s := frame.grow(-12)
	Art.box(self, s, SCREEN_ON if lit else SCREEN_OFF, 8)
	if not lit:
		return
	Art.ctext(self, Vector2(s.get_center().x, s.position.y + 17), "星图", 20, SCREEN_INK)
	var cell := 28.0
	var o := Vector2(s.get_center().x - cell * 2, s.position.y + 36)
	for i in 16:
		var r := Rect2(o + Vector2(i % 4, int(i / 4.0)) * cell, Vector2(cell, cell)).grow(-2)
		var glow: bool = Sudoku.GLOW.has(i)
		draw_rect(r, Color(1, 0.8, 0.25, 0.92) if glow else Color(1, 1, 1, 0.16))
		if on("sudoku_done") or int(Sudoku.GIVEN[i]) != 0:
			Art.ctext(self, r.get_center(), str(Sudoku.SOLUTION[i]), 17, Art.INK if glow else Color("d9fff6"))
	if not on("sudoku_done"):
		_twinkle(Vector2(992, 98))


func _memo() -> void:
	draw_set_transform(Vector2(922, 348), 0.06, Vector2.ONE)
	Art.box(self, Rect2(-56, -44, 112, 88), Color("fff7c2"), 4, Art.INK, 2.5)
	Art.star(self, Vector2(-30, -12), 13, Art.GOLD, Art.INK, 2)
	for k in 3:
		Art.line(self, Vector2(-8, -24 + k * 12), Vector2(42, -24 + k * 12), Color("9aa3b5"), 2.5)
	for k in 2:
		Art.line(self, Vector2(-42, 16 + k * 12), Vector2(42 - k * 22, 16 + k * 12), Color("9aa3b5"), 2.5)
	Art.disc(self, Vector2(0, -40), 6, Art.RED, Art.INK, 2)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if on("power_on") and not clues.has("memo"):
		_twinkle(Vector2(974, 306))


func _hatch() -> void:
	var frame := Rect2(1030, 204, 132, 326)
	var open := on("launched")
	Art.box(self, frame.grow(13), METAL, 72, Art.INK, 4)
	Art.disc(self, Vector2(1096, 170), 11, Art.GREEN if open else Art.RED, Art.INK, 3)
	if open:
		Art.box(self, frame, Color("fff3c4"), 60, Art.INK, 4)
		Art.glow(self, frame.get_center(), 190, Color(1, 0.95, 0.6, 0.45))
		Art.box(self, Rect2(1066, 318, 60, 116), Color("e06a5a"), 24, Art.INK, 3)
		Art.box(self, Rect2(1056, 416, 80, 42), Color("c9503f"), 14, Art.INK, 3)
		if not on("hatch_open"):
			_twinkle(Vector2(1140, 250))
		return
	Art.box(self, frame, Color("d9624f"), 60, Art.INK, 4)
	Art.disc(self, Vector2(1096, 288), 37, METAL, Art.INK, 4)
	Art.disc(self, Vector2(1096, 288), 26, Color("1a2148"), Art.INK, 3)
	Art.oval(self, Vector2(1087, 279), 7, 10, Color(1, 1, 1, 0.35), Art.CLEAR, 0)
	var hub := Vector2(1096, 396)
	Art.ring(self, hub, 30, Art.INK, 13)
	Art.ring(self, hub, 30, Color("c9ced6"), 7)
	for i in 3:
		var d := Vector2.from_angle(TAU * i / 6.0 + 0.4)
		Art.line(self, hub - d * 30, hub + d * 30, Art.INK, 8)
		Art.line(self, hub - d * 28, hub + d * 28, Color("c9ced6"), 4)
	Art.disc(self, hub, 9, Art.GOLD, Art.INK, 3)
	var plate := Rect2(1052, 448, 88, 40)
	Art.box(self, plate, DARK, 8, Art.INK, 3)
	Art.ctext(self, plate.get_center(), "逃生舱", 22, Art.CREAM)


func _toolbox() -> void:
	var c := Vector2(374, 300 + sin(t * 1.6) * 8.0)
	draw_set_transform(c, sin(t * 1.1) * 0.09, Vector2.ONE)
	if on("got_battery"):
		# empty, lid floating open
		Art.box(self, Rect2(-48, -20, 96, 54), Color("d84f4f"), 10, Art.INK, 3)
		Art.box(self, Rect2(-40, -14, 80, 16), Color("5a1f25"), 5)
		Art.poly(self, PackedVector2Array([Vector2(-52, -24), Vector2(-60, -44), Vector2(40, -66), Vector2(50, -46)]), Color("b83c40"))
	else:
		Art.arc(self, Vector2(0, -34), 18, PI, TAU, Art.INK, 10)
		Art.arc(self, Vector2(0, -34), 18, PI, TAU, Color("c9ced6"), 4)
		Art.box(self, Rect2(-48, -20, 96, 54), Color("d84f4f"), 10, Art.INK, 3)
		Art.box(self, Rect2(-48, 2, 96, 12), Art.CREAM, 0, Art.INK, 2)
		Art.box(self, Rect2(-53, -36, 106, 22), Color("b83c40"), 8, Art.INK, 3)
		Art.box(self, Rect2(-9, -22, 18, 16), Art.GOLD, 4, Art.INK, 2.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if not on("got_battery"):
		Art.glow(self, c, 80, Color(1, 1, 0.8, 0.2))
		_twinkle(c + Vector2(48, -44))


## A pencil drifting about, just for fun.
func _pencil() -> void:
	draw_set_transform(Vector2(954 + sin(t * 0.7) * 10.0, 462 + cos(t * 0.9) * 8.0), 0.5 + t * 0.25, Vector2.ONE)
	Art.box(self, Rect2(-22, -5, 40, 10), Art.GOLD, 2, Art.INK, 2)
	Art.tri(self, Vector2(18, -5), Vector2(18, 5), Vector2(30, 0), Color("f3d2a2"), Art.INK, 2)
	Art.box(self, Rect2(-30, -5, 9, 10), Art.PINK, 2, Art.INK, 2)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func draw_item(ci: CanvasItem, id: String, r: Rect2) -> void:
	var k := r.size.x / 70.0
	match id:
		"battery":
			_battery(ci, r.get_center() + Vector2(0, 3) * k, 1.05 * k)
		"chip":
			_chip(ci, r.get_center(), 1.05 * k)


func draw_clue(ci: CanvasItem, id: String, r: Rect2) -> void:
	match id:
		"sudoku":
			Sudoku.draw_board(ci, r.position + Vector2(26, 16), 92.0, Sudoku.SOLUTION)
			Art.para(ci, Rect2(r.position + Vector2(440, 40), Vector2(270, 320)),
				"数独解开了！\n\n有四个格子亮着金框。按小圆牌 1、2、3、4 的顺序，把里面的数读出来，就是一个密码。", 27, Art.INK)
		"memo":
			var page := Rect2(r.position + Vector2(70, 14), Vector2(580, 372))
			Art.box(ci, page, Color("fff7c2"), 8, Art.INK, 3, 8)
			Art.disc(ci, Vector2(page.get_center().x, page.position.y + 10), 9, Art.RED, Art.INK, 2.5)
			Art.ctext(ci, Vector2(page.get_center().x, page.position.y + 56), "一笔画的小窍门", 36, Art.RED.darkened(0.15))
			Art.para(ci, Rect2(page.position + Vector2(44, 96), Vector2(492, 170)),
				"先数一数：每颗星星连着几条线？\n要从连着“单数”条线的星星出发，才能一笔画完！", 28, Art.INK)
			# two little examples
			_memo_star(ci, page.position + Vector2(150, 316), 3)
			_memo_star(ci, page.position + Vector2(400, 316), 4)
			Art.text(ci, page.position + Vector2(190, 316), "3 条：单数", 24, Art.GREEN.darkened(0.25))
			Art.text(ci, page.position + Vector2(440, 316), "4 条：双数", 24, Color("7a6a8c"))


func _memo_star(ci: CanvasItem, c: Vector2, lines: int) -> void:
	for i in lines:
		var d := Vector2.from_angle(TAU * i / lines - PI / 2)
		Art.line(ci, c, c + d * 30, Art.INK, 3)
	Art.star(ci, c, 13, Art.GOLD, Art.INK, 2)
