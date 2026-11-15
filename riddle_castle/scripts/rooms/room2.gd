extends "res://scripts/room_base.gd"
## Room 2 - the bubbling laboratory.
## Beaker -> 4 g weight -> balance scale: weigh the red (5), green (7) and blue (3) potions
## -> cabinet code green-blue-red = 7-3-5 -> 3-litre jug -> sink: measure exactly 4 litres
## with the 5 l and 3 l jugs -> pour into the machine's tank -> number patterns on its
## screen (13, 32, 16) -> the metal door opens.

const ScalePuzzle = preload("res://scripts/puzzles/scale.gd")
const JugsPuzzle = preload("res://scripts/puzzles/jugs.gd")

const CODE := [7, 3, 5]
const LOCK_ORDER := ["green", "blue", "red"]
const STEEL := Color("aebccc")
const STEEL_DARK := Color("5a6578")
const COUNTER := Color("e9eef5")
const UNIT := Color("7fb3c8")
const GLASS := Color(0.9, 0.97, 1.0, 0.8)


func room_items() -> Dictionary:
	return {
		"weight4": {"name": "4 克砝码", "desc": "一个沉甸甸的铜砝码，上面刻着 4。"},
		"jug3": {"name": "3 升的空瓶", "desc": "一个玻璃瓶，装满正好是 3 升。"},
		"water4": {"name": "4 升水", "desc": "大瓶里不多不少，正好装着 4 升水。"},
	}


func room_clues() -> Dictionary:
	return {"poster": "墙上的海报", "weigh": "称重记录", "label": "水箱上的标签"}


func intro() -> String:
	return "这里是咕噜实验室。金属门由那台大机器控制，可是机器睡着了……先找找线索吧！"


func setup() -> void:
	animated = true
	add_spot("door", Rect2(1024, 140, 142, 366))
	add_spot("panel", Rect2(762, 250, 232, 240))
	add_spot("tank", Rect2(760, 84, 158, 162))
	add_spot("drawers", Rect2(128, 394, 370, 104))
	add_spot("scale", Rect2(124, 262, 284, 112))
	add_spot("bottles", Rect2(408, 292, 100, 82))
	add_spot("glass", Rect2(126, 124, 114, 90))
	add_spot("beaker", Rect2(244, 132, 76, 86))
	add_spot("poster", Rect2(354, 64, 162, 182))
	add_spot("cupboard", Rect2(528, 432, 194, 66))
	add_spot("sink", Rect2(524, 276, 204, 150))
	add_spot("cabinet", Rect2(534, 64, 182, 190))
	add_spot("jug3", Rect2(585, 118, 80, 128), func() -> bool: return on("cab_open") and not on("got_jug"))


func on_tap(id: String) -> void:
	match id:
		"poster":
			show_clue("poster")
		"glass":
			say("瓶瓶罐罐里装着五颜六色的药水，咕噜咕噜冒着泡。可别乱喝！")
		"beaker":
			if on("got_w4"):
				say("烧杯已经空了。")
			else:
				turn_on("got_w4")
				give("weight4")
				say("烧杯里藏着一个【4 克砝码】！它应该放在哪里呢？", "wow")
		"scale":
			if on("weighed"):
				show_clue("weigh")
			elif has("weight4"):
				say("你手里有一个 4 克砝码，先把它放到天平旁边吧：点右边格子里的砝码，再点天平。", "think")
			else:
				var options := {"has4": on("w4_on"), "done": st.get("bal", []), "on_balance": _record}
				open_puzzle("res://scripts/puzzles/scale.gd", options, func() -> void:
					turn_on("weighed")
					say("三瓶药水都称好了！结果记在线索本里，点右边的小本子就能看。", "happy"))
		"bottles":
			say("三瓶药水：红色、绿色、蓝色。它们各有多重呢？用天平称一称就知道了。")
		"drawers":
			say("抽屉里只有几块抹布和一把小刷子。")
		"cupboard":
			say("水池下面放着水桶和拖把，没有别的东西。")
		"cabinet":
			if not on("cab_open"):
				open_puzzle("res://scripts/puzzles/code_lock.gd", {"code": CODE, "title": "柜子上的密码锁", "label": _lock_label}, func() -> void:
					turn_on("cab_open")
					sfx("open")
					say("柜门打开了！里面有一个玻璃瓶，点一下拿走。", "happy"))
			elif on("got_jug"):
				say("柜子已经空了。")
		"jug3":
			turn_on("got_jug")
			give("jug3")
			say("拿到了【3 升的空瓶】。量水的时候也许用得上。")
		"sink":
			if on("tank_full"):
				say("水龙头滴答滴答。4 升水已经倒进机器里了。")
			elif on("got_water"):
				say("水已经量好了，快把它倒进机器的水箱。")
			elif has("jug3"):
				say("你手里有一个 3 升的瓶子，把它拿到水池边吧：先点右边格子里的瓶子，再点水池。", "think")
			elif not on("jug_on"):
				say("水池边只有一个 5 升的大瓶子。光靠它，量不出正好 4 升水……要是再有一个瓶子就好了。", "think")
			else:
				open_puzzle("res://scripts/puzzles/jugs.gd", {}, func() -> void:
					turn_on("got_water")
					give("water4")
					say("量好了，正好 4 升！快把水倒进机器的水箱。", "happy"))
		"tank":
			if on("tank_full"):
				say("水箱里正好 4 升水，机器很满意。")
			elif has("water4"):
				say("水已经量好了。先点右边格子里的水瓶，再点水箱，把水倒进去。", "think")
			else:
				show_clue("label")
		"panel":
			if on("machine_done"):
				say("机器哼着歌，金属门已经打开了。", "happy")
			elif has("water4"):
				say("机器还在睡觉。先点右边格子里的水瓶，再点机器，把水倒进水箱。", "think")
			elif not on("tank_full"):
				say("呼噜……呼噜……机器睡着了。它头上的水箱是空的，旁边还挂着一张标签。", "think")
			else:
				open_puzzle("res://scripts/puzzles/sequences.gd", {}, func() -> void:
					turn_on("machine_done")
					sfx("unlock")
					say("嘀嘀——密码正确！金属门打开了，快出去吧！", "happy"))
		"door":
			if on("machine_done"):
				turn_on("out")
				say("逃出实验室啦！", "happy")
				escape()
			else:
				sfx("wrong")
				say("金属门关得紧紧的，上面亮着红灯。旁边的大机器好像能控制它。", "think")


func on_use(item: String, id: String) -> bool:
	if item == "weight4" and id == "scale":
		drop("weight4")
		turn_on("w4_on")
		sfx("use")
		say("4 克砝码放到天平旁边了。现在可以称更重的东西啦！", "happy")
		return true
	if item == "jug3" and id == "sink":
		drop("jug3")
		turn_on("jug_on")
		sfx("use")
		say("两个瓶子都在水池边了：一个 5 升，一个 3 升。点一下水池，开始量水。")
		return true
	if item == "water4" and (id == "tank" or id == "panel"):
		drop("water4")
		turn_on("tank_full")
		sfx("water")
		say("咕噜咕噜……正好 4 升！机器醒过来了，快看看它的屏幕。", "wow")
		return true
	return false


## The scale puzzle reports each potion the first time it is balanced.
func _record(id: String) -> void:
	var bal: Array = st.get("bal", [])
	if not bal.has(id):
		bal.append(id)
	st["bal"] = bal
	if not clues.has("weigh"):
		clues.append("weigh")
	changed()


func _lock_label(ci: CanvasItem, index: int, center: Vector2) -> void:
	var col: Color = ScalePuzzle.COLORS[LOCK_ORDER[index]]
	ScalePuzzle.draw_bottle(ci, center + Vector2(0, 26), 0.46, col)


func hints() -> Array:
	return [
		{"done": clues.has("poster") or on("weighed"), "spot": "poster", "tips": [
			"墙上贴着一张海报，看看上面写了什么。"]},
		{"done": on("got_w4"), "spot": "beaker", "tips": [
			"天平旁边只有 1 克和 2 克的砝码，好像少了一个。在架子上的玻璃杯里找找。",
			"点一下架子上那个闪闪发光的烧杯。"]},
		{"done": on("w4_on"), "spot": "scale", "tips": [
			"把 4 克砝码放到天平那里：先点右边格子里的砝码，再点天平。"]},
		{"done": on("weighed"), "spot": "scale", "puzzle": "scale", "auto": true, "tips": [
			"点开天平。左边放一瓶药水，右边放砝码，一个一个试，直到天平变平。",
			"天平平了，右边砝码上的数加起来，就是药水的重量。红、绿、蓝三瓶都要称。",
			"红色药水：1 克和 4 克；绿色药水：1 克、2 克和 4 克；蓝色药水：1 克和 2 克。"]},
		{"done": on("cab_open"), "spot": "cabinet", "puzzle": "code_lock", "auto": true, "tips": [
			"柜子的密码就是三瓶药水的重量。注意看锁上面药水的颜色顺序。",
			"锁上面的顺序是绿、蓝、红。打开线索本，把每瓶药水的砝码加起来。",
			"绿色 7 克，蓝色 3 克，红色 5 克。密码是 7、3、5。"]},
		{"done": on("got_jug"), "spot": "jug3", "tips": ["柜门打开了，把里面的玻璃瓶拿走。"]},
		{"done": on("jug_on"), "spot": "sink", "tips": [
			"把 3 升的瓶子拿到水池边：先点右边格子里的瓶子，再点水池。"]},
		{"done": on("got_water"), "spot": "sink", "puzzle": "jugs", "auto": true, "tips": [
			"机器需要正好 4 升水。点开水池，用 5 升和 3 升两个瓶子倒来倒去。",
			"把 5 升瓶装满，倒进 3 升瓶，大瓶里就剩 2 升。想办法把这 2 升留在小瓶里！",
			"装满大瓶，倒进小瓶，倒掉小瓶，把大瓶剩下的 2 升倒进小瓶，再装满大瓶，倒满小瓶。大瓶里正好剩 4 升。"]},
		{"done": on("tank_full"), "spot": "tank", "tips": [
			"把 4 升水倒进机器：先点右边格子里的水瓶，再点机器头上的玻璃水箱。"]},
		{"done": on("machine_done"), "spot": "panel", "puzzle": "sequences", "auto": true, "tips": [
			"机器醒了！点一下它的屏幕。每一行数字都有规律，找出问号是几。",
			"第一行每次加 3；第二行每次乘 2；第三行加的数越来越大：加 1、加 2、加 3……",
			"三个问号是 13、32 和 16。"]},
		{"done": on("out"), "spot": "door", "tips": ["金属门已经打开了，点一下门就能出去。"]},
	]


func walkthrough() -> Array:
	return [
		["tap", "poster"], ["tap", "beaker"], ["use", "weight4", "scale"],
		["tap", "scale"], ["solve"], ["tap", "cabinet"], ["solve"], ["tap", "jug3"],
		["use", "jug3", "sink"], ["tap", "sink"], ["solve"],
		["use", "water4", "tank"], ["tap", "panel"], ["solve"], ["tap", "door"],
	]


# --------------------------------------------------------------------- drawing

func draw_room() -> void:
	var ext := 640.0
	var full := W + ext * 2
	# tiled wall
	draw_rect(Rect2(-ext, -400, full, 800), Color("d6eee4"))
	var x := -ext
	while x < W + ext:
		draw_line(Vector2(x, -400), Vector2(x, 400), Color("c2e2d6"), 2.0)
		x += 64.0
	var y := -368.0
	while y < 400.0:
		draw_line(Vector2(-ext, y), Vector2(W + ext, y), Color("c2e2d6"), 2.0)
		y += 64.0
	draw_rect(Rect2(-ext, 400, full, 100), Color("9fd0c0"))
	x = -ext + 32.0
	while x < W + ext:
		draw_line(Vector2(x, 404), Vector2(x, 500), Color("8cc2b1"), 2.0)
		x += 64.0
	draw_rect(Rect2(-ext, 394, full, 10), Color("78b3a2"))
	# chequered floor
	draw_rect(Rect2(-ext, 500, full, 640), Color("c3cfdc"))
	for row in 7:
		for col in 27:
			if (row + col) % 2 == 0:
				draw_rect(Rect2(-ext + col * 96.0, 500 + row * 96.0, 96, 96), Color("b2c0d0"))
	draw_rect(Rect2(-ext, 500, full, 10), Color(0, 0, 0, 0.2))
	# pipe under the ceiling
	Art.box(self, Rect2(-ext, 20, full, 20), Color("8fa3b8"), 4, Art.INK, 3)
	x = -ext + 100.0
	while x < W + ext:
		Art.box(self, Rect2(x, 14, 22, 32), STEEL, 5, Art.INK, 3)
		x += 280.0

	_shelf()
	_poster_small()
	_cabinet()
	_door()
	_machine()
	_bench()
	_sink()


func _shelf() -> void:
	for bx in [150.0, 320.0]:
		var dir := 1.0 if bx < 200.0 else -1.0
		Art.tri(self, Vector2(bx, 226), Vector2(bx, 252), Vector2(bx + 24 * dir, 226), Color("8fa3b8"), Art.INK, 2.5)
	Art.box(self, Rect2(124, 212, 222, 14), COUNTER, 5, Art.INK, 3)
	# conical flask with bubbles
	Art.poly(self, PackedVector2Array([Vector2(152, 136), Vector2(168, 136), Vector2(168, 162), Vector2(194, 210),
		Vector2(126, 210), Vector2(152, 162)]), GLASS)
	draw_colored_polygon(PackedVector2Array([Vector2(146, 180), Vector2(174, 180), Vector2(190, 207), Vector2(130, 207)]), Color("b48be0"))
	for i in 3:
		var ph := fmod(t * 0.7 + i * 0.37, 1.0)
		Art.disc(self, Vector2(150 + i * 10, 202 - ph * 20.0), 2.5 + i, Color(1, 1, 1, 0.8 * (1.0 - ph)), Art.CLEAR, 0)
	Art.box(self, Rect2(148, 130, 24, 8), GLASS, 3, Art.INK, 2.5)
	# test tubes in a rack
	var tube_cols := [Color("ff8fab"), Color("ffc93c"), Color("5cc46b")]
	for i in 3:
		var tx := 204.0 + i * 13.0
		Art.box(self, Rect2(tx, 148, 9, 60), GLASS, 4, Art.INK, 2)
		var tc: Color = tube_cols[i]
		Art.box(self, Rect2(tx + 2, 178 - i * 6, 5, 28 + i * 6), tc, 2)
	Art.box(self, Rect2(198, 184, 46, 9), Color("b9783f"), 3, Art.INK, 2.5)
	Art.box(self, Rect2(198, 204, 46, 8), Color("b9783f"), 3, Art.INK, 2.5)
	# the beaker that hides the 4 g weight
	Art.box(self, Rect2(256, 150, 52, 62), GLASS, 8, Art.INK, 3)
	if not on("got_w4"):
		ScalePuzzle.draw_weight(self, Vector2(286, 208), 0.58, 4)
		Art.box(self, Rect2(258, 152, 48, 58), Color(0.9, 0.97, 1.0, 0.35), 6)
		Art.sparkle(self, Vector2(306, 148), 10 + sin(t * 4.0) * 2.0, Color(1, 1, 1, 0.95))
	for i in 3:
		Art.line(self, Vector2(260, 166 + i * 13), Vector2(270, 166 + i * 13), Color(Art.INK, 0.5), 2)
	Art.line(self, Vector2(250, 150), Vector2(314, 150), Art.INK, 4)


func _poster_small() -> void:
	var p := Rect2(360, 70, 150, 170)
	Art.box(self, p, Color("fffdf5"), 6, Art.INK, 3, 4)
	draw_rect(Rect2(372, 62, 26, 14), Color(1, 0.9, 0.5, 0.85))
	draw_rect(Rect2(472, 62, 26, 14), Color(1, 0.9, 0.5, 0.85))
	Art.box(self, Rect2(374, 86, 122, 28), Color("ffd76a"), 8, Art.INK, 2)
	Art.ctext(self, Vector2(435, 100), "天平", 20)
	var pans := _balance(self, Vector2(435, 204), 0.62)
	var left: Vector2 = pans[0]
	var right: Vector2 = pans[1]
	ScalePuzzle.draw_bottle(self, left, 0.2, Color("b48be0"))
	ScalePuzzle.draw_weight(self, right, 0.36, 2)
	for i in 2:
		Art.line(self, Vector2(378, 216 + i * 10), Vector2(492 - i * 30, 216 + i * 10), Color("b9c2d0"), 3)
	if not clues.has("poster"):
		Art.sparkle(self, Vector2(504, 78), 10 + sin(t * 4.0) * 2.0, Color(1, 1, 1, 0.95))


## Small level balance standing on base. Returns the centres of its two pans.
func _balance(ci: CanvasItem, base: Vector2, k: float) -> Array:
	var brass := Color("e8ac3a")
	var pivot := base + Vector2(0, -92) * k
	var thin := maxf(1.5, 2.0 * k)
	Art.box(ci, Rect2(base + Vector2(-40, -10) * k, Vector2(80, 10) * k), brass.darkened(0.2), 4 * k, Art.INK, maxf(2.0, 3 * k))
	Art.box(ci, Rect2(base + Vector2(-5, -92) * k, Vector2(10, 84) * k), brass, 3 * k, Art.INK, maxf(2.0, 3 * k))
	var pans: Array = []
	for side in [-1.0, 1.0]:
		var e: Vector2 = pivot + Vector2(70.0 * side, 0) * k
		var pan: Vector2 = e + Vector2(0, 50) * k
		Art.line(ci, e, pan + Vector2(-24, 0) * k, Art.INK, thin)
		Art.line(ci, e, pan + Vector2(24, 0) * k, Art.INK, thin)
		Art.poly(ci, PackedVector2Array([pan + Vector2(-30, 0) * k, pan + Vector2(30, 0) * k, pan + Vector2(20, 9) * k,
			pan + Vector2(-20, 9) * k]), Color("c9ced6"), Art.INK, maxf(2.0, 2.5 * k))
		pans.append(pan)
	Art.line(ci, pivot + Vector2(-70, 0) * k, pivot + Vector2(70, 0) * k, Art.INK, maxf(4.0, 8 * k))
	Art.line(ci, pivot + Vector2(-70, 0) * k, pivot + Vector2(70, 0) * k, brass, maxf(2.0, 4 * k))
	Art.disc(ci, pivot, 7 * k, Art.GOLD, Art.INK, maxf(2.0, 2.5 * k))
	return pans


func _cabinet() -> void:
	var body := Rect2(540, 70, 170, 180)
	if on("cab_open"):
		Art.box(self, body, Color("dfe6ee"), 10, Art.INK, 3)
		Art.box(self, body.grow(-8), Color("8797ad"), 6, Art.INK, 2.5)
		Art.grad(self, Rect2(551, 81, 148, 34), Color(0, 0, 0, 0.28), Color(0, 0, 0, 0.0))
		Art.box(self, Rect2(549, 138, 152, 8), Color("dfe6ee"), 2, Art.INK, 2)
		Art.box(self, Rect2(549, 232, 152, 9), Color("dfe6ee"), 2, Art.INK, 2)
		Art.poly(self, PackedVector2Array([Vector2(540, 70), Vector2(518, 82), Vector2(518, 262), Vector2(540, 250)]), Color("eef2f7"))
		Art.poly(self, PackedVector2Array([Vector2(710, 70), Vector2(732, 82), Vector2(732, 262), Vector2(710, 250)]), Color("eef2f7"))
		if not on("got_jug"):
			JugsPuzzle.draw_jug(self, Vector2(622, 232), 0.44, 3, 0.0, false)
			Art.sparkle(self, Vector2(654, 142), 10 + sin(t * 4.0) * 2.0, Color(1, 1, 1, 0.95))
		return
	Art.box(self, body, Color("eef2f7"), 10, Art.INK, 3)
	Art.line(self, Vector2(625, 74), Vector2(625, 246), Color("9aa7b8"), 3)
	Art.box(self, Rect2(606, 196, 10, 30), STEEL, 4, Art.INK, 2)
	Art.box(self, Rect2(634, 196, 10, 30), STEEL, 4, Art.INK, 2)
	# lock plate with the three potion colours above the wheels
	Art.box(self, Rect2(578, 104, 94, 78), Art.GOLD, 10, Art.INK, 3)
	for i in 3:
		var col: Color = ScalePuzzle.COLORS[LOCK_ORDER[i]]
		Art.disc(self, Vector2(599 + i * 26, 122), 8, col, Art.INK, 2.5)
		Art.box(self, Rect2(589 + i * 26, 138, 20, 32), Art.WHITE, 4, Art.INK, 2)
		Art.ctext(self, Vector2(599 + i * 26, 154), "?", 18, Color("9a8aa8"))


func _door() -> void:
	var frame := Rect2(1030, 150, 130, 350)
	var open := on("machine_done")
	Art.box(self, frame.grow(10), STEEL_DARK, 8, Art.INK, 4)
	var lamp := Vector2(1095, 122)
	Art.glow(self, lamp, 34, Color(Art.GREEN if open else Art.RED, 0.5 + 0.2 * sin(t * 4.0)))
	Art.disc(self, lamp, 10, Art.GREEN if open else Art.RED, Art.INK, 3)
	if open:
		Art.grad(self, frame, Color("fffbe0"), Color("ffe9a8"))
		Art.glow(self, frame.get_center(), 230, Color(1, 0.97, 0.7, 0.5))
		Art.box(self, Rect2(1030, 150, 24, 350), STEEL, 2, Art.INK, 3)
		Art.box(self, Rect2(1136, 150, 24, 350), STEEL, 2, Art.INK, 3)
		return
	Art.box(self, frame, STEEL, 4, Art.INK, 3)
	Art.line(self, Vector2(1095, 152), Vector2(1095, 498), Color("7d8b9d"), 3)
	Art.disc(self, Vector2(1095, 246), 32, STEEL_DARK, Art.INK, 3)
	Art.disc(self, Vector2(1095, 246), 24, Color("bfe6ff"), Art.INK, 3)
	Art.arc(self, Vector2(1095, 246), 16, PI * 1.1, PI * 1.6, Color(1, 1, 1, 0.8), 4)
	# warning stripes along the bottom
	var band := Rect2(1036, 448, 118, 44)
	draw_rect(band, Art.GOLD)
	for i in 6:
		var sx := 1020.0 + i * 28.0
		Art.clipped(self, PackedVector2Array([Vector2(sx, 492), Vector2(sx + 14, 492), Vector2(sx + 36, 448), Vector2(sx + 22, 448)]), band, Art.INK)
	draw_rect(band, Art.INK, false, 3.0)
	for i in 2:
		Art.box(self, Rect2(1066 + i * 44, 340, 14, 44), STEEL_DARK, 6, Art.INK, 2.5)


func _machine() -> void:
	var awake := on("tank_full")
	var happy := on("machine_done")
	Art.shadow(self, Vector2(875, 506), 150, 12)
	Art.box(self, Rect2(774, 486, 46, 18), STEEL_DARK, 6, Art.INK, 3)
	Art.box(self, Rect2(930, 486, 46, 18), STEEL_DARK, 6, Art.INK, 3)
	# chimney, steam when running
	Art.box(self, Rect2(924, 180, 44, 70), Color("8fa3b8"), 6, Art.INK, 3)
	Art.box(self, Rect2(916, 172, 60, 16), STEEL, 6, Art.INK, 3)
	if awake:
		for i in 3:
			var ph := fmod(t * 0.45 + i / 3.0, 1.0)
			Art.disc(self, Vector2(946 + sin(ph * 6.0 + i) * 8.0, 162 - ph * 80.0), 7 + ph * 11.0, Color(1, 1, 1, 0.8 * (1.0 - ph)), Art.CLEAR, 0)
	else:
		var drift := fmod(t * 0.5, 1.0)
		Art.ctext(self, Vector2(944 + drift * 8.0, 152 - drift * 18.0), "z", 24, Color(Art.INK, 0.9 * (1.0 - drift)))
		Art.ctext(self, Vector2(964 + drift * 8.0, 122 - drift * 18.0), "Z", 32, Color(Art.INK, 0.75 * (1.0 - drift)))
	# antenna
	var wob := sin(t * 5.0) * (5.0 if awake else 0.0)
	Art.line(self, Vector2(892, 244), Vector2(892 + wob, 208), Art.INK, 4)
	Art.disc(self, Vector2(892 + wob, 200), 9, Art.GREEN if awake else Art.RED, Art.INK, 3)
	# water tank with a funnel
	var tank := Rect2(772, 112, 86, 134)
	Art.poly(self, PackedVector2Array([Vector2(786, 84), Vector2(844, 84), Vector2(826, 114), Vector2(804, 114)]), STEEL)
	Art.box(self, tank, GLASS, 12, Art.INK, 4)
	if awake:
		Art.box(self, Rect2(778, 240 - 88, 74, 88), Color("5bb8f0"), 8)
		draw_rect(Rect2(778, 240 - 88, 74, 5), Color("a9dcfb"))
		for i in 3:
			var ph2 := fmod(t * 0.6 + i * 0.3, 1.0)
			Art.disc(self, Vector2(796 + i * 18, 234 - ph2 * 70.0), 3 + i, Color(1, 1, 1, 0.7 * (1.0 - ph2)), Art.CLEAR, 0)
	for i in range(1, 6):
		var my := 240.0 - i * 22.0
		Art.line(self, Vector2(776, my), Vector2(792, my), Art.INK if i != 4 else Art.RED, 2.5 if i != 4 else 4.0)
	Art.tri(self, Vector2(862, 152), Vector2(874, 145), Vector2(874, 159), Art.RED, Art.INK, 2)
	if not awake:
		# the label tied to the tank
		Art.line(self, Vector2(858, 124), Vector2(870, 126), Art.INK, 2)
		Art.box(self, Rect2(868, 110, 46, 30), Color("fffdf5"), 4, Art.INK, 2.5)
		Art.ctext(self, Vector2(891, 125), "4 升", 17, Art.RED)
		if not clues.has("label"):
			Art.sparkle(self, Vector2(914, 106), 10 + sin(t * 4.0) * 2.0, Color(1, 1, 1, 0.95))
	# body with a face
	Art.box(self, Rect2(752, 240, 246, 252), Color("f6b55e"), 28, Art.INK, 4)
	Art.box(self, Rect2(764, 252, 222, 228), Color(0, 0, 0, 0), 20, Color("d98d3a"), 3)
	for corner in [Vector2(778, 266), Vector2(972, 266), Vector2(778, 466), Vector2(972, 466)]:
		Art.disc(self, corner, 4, Color("d98d3a"), Art.CLEAR, 0)
	for side in [-1.0, 1.0]:
		var e := Vector2(875 + side * 44.0, 288)
		Art.disc(self, e, 21, Art.WHITE, Art.INK, 3)
		if happy:
			Art.arc(self, e + Vector2(0, 5), 11, PI + 0.3, TAU - 0.3, Art.INK, 4)
		elif awake:
			Art.disc(self, e + Vector2(sin(t * 1.3) * 6.0, 2), 8, Art.INK, Art.CLEAR, 0)
			Art.disc(self, e + Vector2(sin(t * 1.3) * 6.0 - 3, -1), 2.5, Art.WHITE, Art.CLEAR, 0)
		else:
			Art.arc(self, e + Vector2(0, -3), 11, 0.3, PI - 0.3, Art.INK, 4)
	var scr := Rect2(795, 324, 160, 84)
	Art.box(self, scr, Color("1d2b3f"), 14, Art.INK, 4)
	if happy:
		Art.icon(self, "check", scr.get_center(), 1.5, Color("8dffb0"))
	elif awake:
		Art.ctext(self, scr.get_center(), "1  4  7  ?", 28, Color(0.55, 1.0, 0.69, 0.7 + 0.3 * sin(t * 5.0)))
		Art.sparkle(self, Vector2(958, 322), 10 + sin(t * 4.0) * 2.0, Color(1, 1, 1, 0.95))
	else:
		Art.line(self, Vector2(820, 366), Vector2(930, 366), Color("4a6078"), 4)
	var lights := [Art.RED, Art.GOLD, Art.GREEN]
	for i in 3:
		var lc: Color = lights[i]
		Art.disc(self, Vector2(835 + i * 40, 444), 12, lc if awake else lc.darkened(0.5), Art.INK, 3)
	for i in 3:
		Art.line(self, Vector2(940, 432 + i * 10), Vector2(972, 432 + i * 10), Color("d98d3a"), 3)


func _bench() -> void:
	Art.shadow(self, Vector2(313, 506), 230, 12)
	Art.box(self, Rect2(128, 388, 370, 112), UNIT, 6, Art.INK, 3)
	for i in 3:
		Art.box(self, Rect2(140 + i * 120, 402, 108, 86), Color("96c4d6"), 8, Color("5f93a8"), 2.5)
		Art.box(self, Rect2(174 + i * 120, 436, 40, 12), COUNTER, 6, Art.INK, 2.5)
	Art.box(self, Rect2(116, 372, 394, 18), COUNTER, 6, Art.INK, 3)
	# the balance with its weights
	_balance(self, Vector2(226, 372), 1.0)
	ScalePuzzle.draw_weight(self, Vector2(338, 372), 0.62, 1)
	ScalePuzzle.draw_weight(self, Vector2(363, 372), 0.62, 2)
	if on("w4_on"):
		ScalePuzzle.draw_weight(self, Vector2(392, 372), 0.62, 4)
	if not on("weighed"):
		Art.sparkle(self, Vector2(302, 270), 10 + sin(t * 4.0 + 1.0) * 2.0, Color(1, 1, 1, 0.95))
	# three potions in a little stand
	for i in 3:
		var col: Color = ScalePuzzle.COLORS[ScalePuzzle.ORDER[i]]
		ScalePuzzle.draw_bottle(self, Vector2(429 + i * 31, 362), 0.42, col)
	Art.box(self, Rect2(408, 358, 100, 14), Color("b9783f"), 5, Art.INK, 2.5)


func _sink() -> void:
	Art.shadow(self, Vector2(624, 506), 120, 10)
	Art.box(self, Rect2(526, 388, 196, 112), UNIT, 6, Art.INK, 3)
	for i in 2:
		Art.box(self, Rect2(536 + i * 92, 400, 84, 90), Color("96c4d6"), 8, Color("5f93a8"), 2.5)
		Art.disc(self, Vector2(608 + i * 32, 446), 5, COUNTER, Art.INK, 2)
	Art.box(self, Rect2(516, 372, 216, 18), COUNTER, 6, Art.INK, 3)
	# tap with a falling drop
	Art.box(self, Rect2(540, 362, 26, 12), STEEL, 4, Art.INK, 2.5)
	Art.path(self, PackedVector2Array([Vector2(553, 364), Vector2(553, 312), Vector2(562, 300), Vector2(578, 300), Vector2(586, 310), Vector2(586, 322)]), Art.INK, 12)
	Art.path(self, PackedVector2Array([Vector2(553, 364), Vector2(553, 312), Vector2(562, 300), Vector2(578, 300), Vector2(586, 310), Vector2(586, 322)]), STEEL, 6)
	Art.box(self, Rect2(572, 366, 30, 8), Color("c3cfdc"), 4, Art.INK, 2)
	var fall := fmod(t * 0.8, 1.0)
	Art.disc(self, Vector2(586, 328 + fall * fall * 36.0), 3.5, Color("5bb8f0"), Art.CLEAR, 0)
	# the jugs
	if on("tank_full") or not on("got_water"):
		JugsPuzzle.draw_jug(self, Vector2(634, 372), 0.3, 5, 0.0, false)
	if on("jug_on"):
		JugsPuzzle.draw_jug(self, Vector2(694, 372), 0.3, 3, 0.0, false)
		if not on("got_water"):
			Art.sparkle(self, Vector2(716, 296), 10 + sin(t * 4.0 + 2.0) * 2.0, Color(1, 1, 1, 0.95))


func draw_item(ci: CanvasItem, id: String, r: Rect2) -> void:
	var k := r.size.x / 70.0
	match id:
		"weight4":
			ScalePuzzle.draw_weight(ci, Vector2(r.get_center().x, r.end.y - 9 * k), 0.95 * k, 4)
		"jug3":
			JugsPuzzle.draw_jug(ci, Vector2(r.get_center().x - 4 * k, r.end.y - 4 * k), 0.34 * k, 3, 0.0, false)
		"water4":
			JugsPuzzle.draw_jug(ci, Vector2(r.get_center().x - 4 * k, r.end.y - 3 * k), 0.21 * k, 5, 4.0, false)


func draw_clue(ci: CanvasItem, id: String, r: Rect2) -> void:
	var grey := Color("7a6a8c")
	match id:
		"poster":
			var paper := Rect2(r.position + Vector2(10, 0), Vector2(700, 400))
			Art.box(ci, paper, Color("fffdf5"), 10, Art.INK, 3, 6)
			Art.box(ci, Rect2(paper.position + Vector2(24, 18), Vector2(250, 44)), Color("ffd76a"), 12, Art.INK, 2.5)
			Art.ctext(ci, paper.position + Vector2(149, 40), "天平怎么用？", 28)
			# worked example: a purple potion against 2 g + 4 g
			var pans := _balance(ci, paper.position + Vector2(146, 292), 1.55)
			var left: Vector2 = pans[0]
			var right: Vector2 = pans[1]
			ScalePuzzle.draw_bottle(ci, left, 0.56, Color("b48be0"))
			ScalePuzzle.draw_weight(ci, right + Vector2(-19, 0), 0.62, 2)
			ScalePuzzle.draw_weight(ci, right + Vector2(16, 0), 0.62, 4)
			Art.ctext(ci, paper.position + Vector2(146, 322), "2 克 + 4 克 = 6 克", 26, Art.INK)
			Art.ctext(ci, paper.position + Vector2(146, 356), "这瓶紫色药水重 6 克", 22, grey)
			var lines := ["左边的盘子放药水。", "右边的盘子放砝码。", "天平平了，砝码加起来，就是药水的重量。"]
			var ty := paper.position.y + 84
			for i in lines.size():
				Art.disc(ci, Vector2(paper.position.x + 326, ty + 18), 16, Art.TEAL, Art.INK, 2.5)
				Art.ctext(ci, Vector2(paper.position.x + 326, ty + 18), str(i + 1), 22, Art.WHITE)
				var line_text: String = lines[i]
				ty += Art.para(ci, Rect2(paper.position.x + 354, ty, 320, 80), line_text, 26, Art.INK) + 16
			var tip := Rect2(paper.position + Vector2(304, 300), Vector2(376, 78))
			Art.box(ci, tip, Color("ffe9a8"), 14, Art.INK, 2.5)
			Art.para(ci, tip.grow(-10), "柜子的密码：\n三瓶药水的重量", 24, Art.INK, Art.C, true)
		"weigh":
			var bal: Array = st.get("bal", [])
			for i in 3:
				var bottle_id: String = ScalePuzzle.ORDER[i]
				var cy := r.position.y + 56 + i * 106
				Art.box(ci, Rect2(r.position.x + 50, cy - 48, 620, 96), Color(1, 1, 1, 0.65), 18, Color(Art.INK, 0.3), 2)
				var col: Color = ScalePuzzle.COLORS[bottle_id]
				ScalePuzzle.draw_bottle(ci, Vector2(r.position.x + 120, cy + 42), 0.72, col)
				Art.ctext(ci, Vector2(r.position.x + 200, cy), "=", 44)
				if bal.has(bottle_id):
					var combo: Array = ScalePuzzle.COMBOS[bottle_id]
					for j in combo.size():
						var wx := r.position.x + 290 + j * 130
						if j > 0:
							Art.ctext(ci, Vector2(wx - 65, cy), "+", 40)
						var grams: int = combo[j]
						ScalePuzzle.draw_weight(ci, Vector2(wx, cy + 28), 1.0, grams)
				else:
					Art.text(ci, Vector2(r.position.x + 262, cy), "还没有称", 28, Color("9a8aa8"))
			Art.ctext(ci, Vector2(r.get_center().x, r.end.y - 24), "把砝码上的数加起来，就是药水的重量（克）。", 24, grey)
		"label":
			var tag := Rect2(r.position + Vector2(60, 34), Vector2(600, 320))
			Art.line(ci, tag.position + Vector2(40, 40), tag.position + Vector2(-30, -20), Art.INK, 3)
			Art.box(ci, tag, Color("fffdf5"), 18, Art.INK, 3, 8)
			Art.disc(ci, tag.position + Vector2(40, 40), 12, Art.CREAM, Art.INK, 3)
			JugsPuzzle.draw_jug(ci, tag.position + Vector2(120, 290), 0.62, 5, 4.0)
			Art.ctext(ci, tag.position + Vector2(400, 70), "机器的水箱", 34)
			Art.ctext(ci, tag.position + Vector2(400, 150), "请加入正好 4 升水", 38, Art.RED)
			Art.para(ci, Rect2(tag.position + Vector2(230, 200), Vector2(340, 90)), "多一点、少一点，\n机器都不肯开工！", 26, grey, Art.C)
