extends "res://scripts/room_kit.gd"
## Room 24 - the weather station on the roof of the stargazing tower (chapter four's last
## room, ages 15 and up). Three hard puzzles feed one meta-step:
## Nest -> bronze horse; the horse completes the knight board in the weather vane's base ->
## swap the knights (16 moves) -> the vane turns and points NORTH-EAST.
## Ice yard: slide the ice (27 moves) -> the lens crate comes out -> lens into the beacon.
## Barometer: KenKen 5 x 5 -> the calibration grid. The log says: start at the corner the
## wind blows FROM and read the four corners clockwise. The vane's arrow points where the
## wind comes from (the poster says so) -> NE = top right: 5 1 4 3 -> the beacon shines ->
## the hatch opens: the way down to the Heart of Riddles.

const Knights = preload("res://scripts/puzzles/knights.gd")
const Unblock = preload("res://scripts/puzzles/unblock.gd")
const Latin = preload("res://scripts/puzzles/latin.gd")

const KNIGHTS := {"title": "铜马换位", "min_moves": 16,
	"help": "马走“日”字，只能跳到空格上。让浅色和深色的铜马交换位置，底座的机关才会松开",
	"board": ["....", ".#..", "..#.", "...."],
	"start": [".BW.", ".#..", "..#W", "..B."],
	"goal": [".WB.", ".#..", "..#B", "..W."]}
const ICE := {"title": "冻住的货箱", "min_moves": 27,
	"help": "箱子只能顺着自己的长边滑动。把金色的透镜箱从右边的缺口推出去！",
	"blocks": [[1, 2, 2, "h"], [3, 0, 3, "h"], [4, 1, 2, "h"], [5, 3, 2, "v"], [2, 4, 2, "h"], [4, 3, 3, "v"],
		[3, 1, 2, "v"], [2, 3, 2, "h"], [1, 5, 2, "h"], [1, 3, 2, "v"], [2, 0, 2, "v"]],
	"exit_row": 2,
	"solution": [[0, -1], [3, -1], [5, -1], [8, 3], [9, 1], [7, -2], [6, 1], [10, 2], [2, -2], [5, -1], [4, 2],
		[6, 2], [10, 2], [0, 2], [7, 2], [9, -4], [0, -2], [7, -2], [6, -2], [10, -2], [4, -4], [3, 1], [6, 1],
		[8, -2], [5, 2], [10, 1], [0, 4]]}
const DIAL := {"n": 5, "title": "校准气压盘", "givens": ".........................",
	"help": "每行每列都是 1 到 5。粗线框里的数，用左上角的算法算出左上角的结果",
	"solution": "3421513452513242514342531",
	"cages": [{"cells": [18, 23, 24], "op": "×", "target": 12}, {"cells": [16, 21], "op": "+", "target": 7},
		{"cells": [5, 6, 7], "op": "×", "target": 12}, {"cells": [8, 13], "op": "-", "target": 3},
		{"cells": [9, 14, 19], "op": "×", "target": 24}, {"cells": [17, 22], "op": "÷", "target": 5},
		{"cells": [0, 1, 2], "op": "×", "target": 24}, {"cells": [10, 11, 12], "op": "+", "target": 9},
		{"cells": [15, 20], "op": "+", "target": 6}, {"cells": [3, 4], "op": "÷", "target": 5}]}
## Where the vane points once it is free (the direction the wind comes from).
const WIND := "NE"
## Corners read clockwise, starting from each compass corner.
const CLOCKWISE := {"NW": ["TL", "TR", "BR", "BL"], "NE": ["TR", "BR", "BL", "TL"],
	"SE": ["BR", "BL", "TL", "TR"], "SW": ["BL", "TL", "TR", "BR"]}
const CODE := [5, 1, 4, 3]


func room_items() -> Dictionary:
	return {
		"horse": {"name": "铜马", "desc": "一匹小小的铜马棋子，被鸟儿叼得亮晶晶的。"},
		"lens": {"name": "灯塔透镜", "desc": "一块沉甸甸的玻璃透镜，能把灯光聚成一束。"},
	}


func room_clues() -> Dictionary:
	return {"log": "值班日志", "poster": "气象小常识", "vane": "风向标", "dial": "校准好的气压盘"}


func intro() -> String:
	return "我们到了观星塔的最顶上——气象站！风好大。墨先生说，点亮这座灯塔，就能看见通往“谜语之心”的路。"


func setup() -> void:
	animated = true
	add_spot("railing", Rect2(110, 396, 1060, 74))
	add_spot("moon", Rect2(380, 40, 110, 90))
	add_spot("vane", Rect2(150, 60, 190, 410))
	add_spot("poster", Rect2(355, 240, 140, 125))
	add_spot("beacon", Rect2(560, 86, 160, 280))
	add_spot("console", Rect2(588, 372, 104, 76))
	add_spot("barometer", Rect2(780, 236, 150, 234))
	add_spot("anemometer", Rect2(950, 44, 130, 120))
	add_spot("nest", Rect2(962, 268, 100, 64))
	add_spot("log", Rect2(1035, 356, 135, 114))
	add_spot("ice", Rect2(320, 494, 240, 124))
	add_spot("hatch", Rect2(580, 506, 160, 96))


func on_tap(id: String) -> void:
	match id:
		"railing":
			say("往栏杆外一看，城堡的屋顶全在脚下……好高！咕咕的翅膀都在发抖。", "wow")
		"moon":
			say("月亮躲在云后面，一会儿出来，一会儿又藏起来。")
		"anemometer":
			say("风速计的小碗转得飞快，呼呼呼——今晚的风真大。")
		"poster":
			show_clue("poster")
		"log":
			show_clue("log")
		"nest":
			if on("got_horse"):
				say("鸟窝里只剩几根羽毛了。")
			else:
				turn_on("got_horse")
				give("horse")
				say("风速计下面的鸟窝里有个亮晶晶的东西——是一匹【铜马】！鸟儿最喜欢叼亮东西了。", "wow")
		"vane":
			if on("vane_free"):
				show_clue("vane")
			elif not on("horse_in"):
				say("风向标被底座的机关卡住了，指着南边一动不动。底座上有一个小棋盘，好像少了一匹铜马。", "think")
			else:
				open_puzzle("res://scripts/puzzles/knights.gd", KNIGHTS, func() -> void:
					turn_on("vane_free")
					sfx("gear")
					say("咔哒——机关松开了！风向标呼地转了起来，最后稳稳地停住。", "wow"))
		"ice":
			if on("ice_done"):
				say("货箱都挪开了，透镜箱已经拿出来了。")
			else:
				open_puzzle("res://scripts/puzzles/unblock.gd", ICE, func() -> void:
					turn_on("ice_done")
					sfx("open")
					give("lens")
					say("金箱子从冻住的货箱堆里滑了出来！里面是一块【灯塔透镜】。", "happy"))
		"barometer":
			if on("dial_done"):
				show_clue("dial")
			else:
				open_puzzle("res://scripts/puzzles/latin.gd", DIAL, func() -> void:
					turn_on("dial_done")
					sfx("bell", 1.2)
					say("气压盘校准好了！指针跳回了正确的位置。", "happy")
					show_clue("dial"))
		"beacon":
			if on("lit"):
				say("灯塔的光柱穿过云层，照在远处一座看不见的高塔上。")
			elif on("lens_in"):
				say("透镜装好了。灯塔下面的控制台上，有一把四位数的口令锁。")
			else:
				say("一座大灯塔，可是灯罩里空空的——聚光的透镜不见了。", "think")
		"console":
			if on("lit"):
				say("口令已经输对了，灯塔亮着。")
			elif not on("lens_in"):
				say("控制台上有一把口令锁。可是灯罩里没有透镜，就算打开开关，光也聚不起来。先找到透镜吧。", "think")
			else:
				lock(CODE, "灯塔的口令锁", _light, "四位口令")
		"hatch":
			if on("lit"):
				turn_on("down")
				sfx("open")
				say("我们顺着楼梯往下走，去找“谜语之心”！", "happy")
				escape()
			else:
				sfx("wrong")
				say("地板上有一扇活板门，没有锁孔，也没有把手，怎么也打不开。", "think")


func _light() -> void:
	turn_on("lit")
	sfx("finale")
	say("灯塔亮了！光柱穿过云层，照亮了远处一座看不见的高塔……脚下的活板门“嘭”地弹开了！", "wow")


func on_use(item: String, id: String) -> bool:
	if item == "horse" and id == "vane":
		drop("horse")
		turn_on("horse_in")
		sfx("use")
		say("铜马放回了底座的棋盘上。现在点一下风向标，试试底座的机关吧。", "happy")
		return true
	if item == "lens" and (id == "beacon" or id == "console"):
		drop("lens")
		turn_on("lens_in")
		sfx("use")
		say("透镜稳稳地装进了灯罩。只差控制台上的口令了。", "happy")
		return true
	return false


func hints() -> Array:
	return [
		{"done": clues.has("log"), "spot": "log", "tips": ["右边小桌上有一本值班日志，看看墨先生写了什么。"]},
		{"done": clues.has("poster"), "spot": "poster", "tips": ["栏杆边立着一块告示牌，上面的小常识也许有用。"]},
		{"done": on("got_horse"), "spot": "nest", "tips": [
			"风向标底座的棋盘少了一匹铜马。附近有没有亮晶晶的东西？",
			"鸟儿最爱叼亮东西。看看风速计下面的鸟窝。"]},
		{"done": on("horse_in"), "spot": "vane", "tips": ["把铜马放回去：先点右边格子里的铜马，再点风向标。"]},
		{"done": on("vane_free"), "spot": "vane", "puzzle": "knights", "auto": true, "tips": [
			"先数一数每个格子能跳到哪几格。右上角和左下角那两格，马根本跳不进去，别打它们的主意。",
			"这块棋盘上的路很窄，大多数格子只有两三条出路。先让一匹马让到岔路口旁边，别的马才能从它身边过去。",
			"最少要跳 16 步，浅色和深色的马要轮流前进。实在想不出，再点一次灯泡让咕咕演示。"]},
		{"done": on("ice_done"), "spot": "ice", "puzzle": "unblock", "auto": true, "tips": [
			"货箱堆最少要挪 27 次。从金箱子要走的那一行看起：是谁挡着它？要挪开挡路的，又得先挪开谁？",
			"两只三格长的箱子最占地方。先想清楚它们最后要停在哪里，再给它们腾出空位。",
			"倒着想：金箱子出门前，它右边那几格必须全空；为了让竖箱子让开，它们上下要先有空位。实在卡住，再点一次灯泡让咕咕演示。"]},
		{"done": on("lens_in"), "spot": "beacon", "tips": ["把透镜装进灯塔：先点右边格子里的透镜，再点灯塔。"]},
		{"done": on("dial_done"), "spot": "barometer", "puzzle": "latin", "auto": true, "tips": [
			"打开仪器柜上的气压盘。从约束最紧的框入手：“5÷”的两个格子只能是 1 和 5。",
			"第一行左边三格乘起来是 24，右边两格是 1 和 5，所以左边三格是 2、3、4。再看第二行“12×”、第三行“9+”……",
			"答案（从上到下每一行）：34215、13452、51324、25143、42531。"]},
		{"done": on("lit"), "spot": "console", "puzzle": "code_lock", "auto": true, "tips": [
			"日志说：从今晚风吹来的方向那个角开始，顺时针读气压盘四个角的数。风从哪里吹来？",
			"告示牌说：风向标的箭头指着风吹来的方向。风向标现在指着东北，所以从右上角开始。",
			"右上角 5，顺时针到右下角 1、左下角 4、左上角 3。口令是 5143。"]},
		{"done": on("down"), "spot": "hatch", "tips": ["灯塔亮了，脚下的活板门打开了，点一下它往下走吧。"]},
	]


func walkthrough() -> Array:
	return [
		["tap", "log"], ["tap", "poster"], ["tap", "vane"], ["tap", "nest"], ["use", "horse", "vane"],
		["tap", "vane"], ["solve"], ["tap", "ice"], ["solve"], ["use", "lens", "beacon"],
		["tap", "barometer"], ["solve"], ["tap", "console"], ["solve"],
		["tap", "hatch"],
	]


## The code is the dial's four corners, clockwise from the corner the wind comes from.
static func selftest() -> Array:
	var errors: Array = []
	var sol: String = DIAL.solution
	var corner := {"TL": int(sol[0]), "TR": int(sol[4]), "BL": int(sol[20]), "BR": int(sol[24])}
	var read: Array = []
	for c in CLOCKWISE[WIND]:
		read.append(corner[c])
	if read != CODE:
		errors.append("room24: the corners read %s, the beacon code is %s" % [str(read), str(CODE)])
	# the other three starting corners must not give the same code (the wind matters)
	for other in CLOCKWISE:
		if other != WIND:
			var alt: Array = []
			for c in CLOCKWISE[other]:
				alt.append(corner[c])
			if alt == CODE:
				errors.append("room24: starting at %s gives the same code" % other)
	for line in Knights.check_params(KNIGHTS):
		errors.append("room24 knights: " + line)
	for line in Unblock.check_params(ICE):
		errors.append("room24 ice: " + line)
	for line in Latin.check_params(DIAL):
		errors.append("room24 dial: " + line)
	return errors


# --------------------------------------------------------------------- drawing

func draw_room() -> void:
	backdrop("night", Color("34446e"), "metal", Color("5d6575"), 470, 24)
	_clouds()
	Art.glow(self, Vector2(430, 84), 120, Color(1, 0.95, 0.7, 0.25))
	Art.disc(self, Vector2(430, 84), 34, Color("fff3c4"), Color("e8d48a"), 3)
	draw_colored_polygon(Art.oval_pts(Vector2(404, 104), 56, 18, 18), Color("8a96b8"))
	if on("lit"):
		_beam()
	_railing()
	_vane()
	_signboard()
	_beacon()
	_cabinet()
	_anemometer()
	_desk()
	_ice_tray()
	_hatch()


func _clouds() -> void:
	for i in 6:
		var x := fmod(Art.rnd(i * 5 + 1) * 1800.0 + t * (6.0 + i * 2.0), 2200.0) - 500.0
		var y := 60.0 + Art.rnd(i * 5 + 2) * 230.0
		var col := Color(0.62, 0.68, 0.82, 0.35 + 0.2 * Art.rnd(i))
		for k in 4:
			draw_colored_polygon(Art.oval_pts(Vector2(x + k * 46, y + (k % 2) * -14), 54, 24, 18), col)


func _beam() -> void:
	var c := Vector2(640, 238)
	var pulse := 0.8 + 0.2 * sin(t * 3.0)
	Art.poly(self, PackedVector2Array([c + Vector2(20, -16), Vector2(1700, -240), Vector2(1700, 120), c + Vector2(20, 16)]), Color(1, 0.95, 0.65, 0.22 * pulse), Art.CLEAR, 0)
	Art.glow(self, c, 210, Color(1, 0.92, 0.55, 0.55 * pulse))
	# the far tower the beam reveals
	Art.poly(self, PackedVector2Array([Vector2(1210, 300), Vector2(1240, 120), Vector2(1270, 300)]), Color(0.75, 0.6, 1.0, 0.6), Art.CLEAR, 0)


func _railing() -> void:
	Art.box(self, Rect2(-640, 396, 2560, 12), Color("8a93a6"), 4, Art.INK, 3)
	Art.box(self, Rect2(-640, 432, 2560, 8), Color("6f788c"), 3, Art.INK, 2)
	var x := -620.0
	while x < 1900:
		Art.box(self, Rect2(x, 396, 12, 74), Color("7a8398"), 3, Art.INK, 2)
		x += 86


func _vane() -> void:
	var c := Vector2(245, 140)
	# pole and base
	Art.box(self, Rect2(238, 150, 14, 216), Color("6b6f7a"), 4, Art.INK, 3)
	var base := Rect2(180, 352, 130, 116)
	Art.shadow(self, Vector2(base.get_center().x, base.end.y + 2), 80, 10)
	Art.box(self, base, Color("8a6a3a"), 10, Art.INK, 3)
	var board := Rect2(base.position.x + 25, base.position.y + 18, 80, 80)
	Art.box(self, board.grow(4), Color("5a4020"), 4, Art.INK, 2)
	for i in 16:
		var cx := i % 4
		var cy := i / 4
		var cell := Rect2(board.position + Vector2(cx * 20, cy * 20), Vector2(20, 20))
		var hole := (cx == 1 and cy == 1) or (cx == 2 and cy == 2)
		draw_rect(cell, Color("2a1b12") if hole else (Color("e8d3a8") if (cx + cy) % 2 == 0 else Color("b98a57")))
	if on("horse_in") or on("vane_free"):
		for p in [Vector2(1, 0), Vector2(2, 0), Vector2(3, 2), Vector2(2, 3)]:
			Art.disc(self, board.position + p * 20 + Vector2(10, 10), 6, Color("d9a441"), Art.INK, 1.5)
	else:
		for p in [Vector2(1, 0), Vector2(2, 0), Vector2(3, 2)]:
			Art.disc(self, board.position + p * 20 + Vector2(10, 10), 6, Color("d9a441"), Art.INK, 1.5)
		Art.ring(self, board.position + Vector2(2, 3) * 20 + Vector2(10, 10), 6, Art.RED, 2.5)
	# compass disc seen from a little above, with the four letters
	Art.oval(self, c, 70, 24, Color("b9c0cc"), Art.INK, 3)
	for spec in [["北", Vector2(0, -46)], ["南", Vector2(0, 46)], ["东", Vector2(94, 0)], ["西", Vector2(-94, 0)]]:
		Art.disc(self, c + spec[1], 15, Art.CREAM, Art.INK, 2)
		Art.ctext(self, c + spec[1], spec[0], 18, Art.INK)
	# the arrow: frozen pointing south until the base is unlocked, then north-east
	var dir := Vector2(0, 1)
	if on("vane_free"):
		dir = Vector2(1, -1).normalized()
		dir = dir.rotated(sin(t * 2.5) * 0.04)
	var tip := c + Vector2(dir.x * 50, dir.y * 18)
	var tail := c - Vector2(dir.x * 50, dir.y * 18)
	Art.line(self, tail, tip, Art.INK, 7)
	Art.line(self, tail, tip, Color("d9a441"), 4)
	var d := (tip - tail).normalized()
	var n := Vector2(-d.y, d.x)
	Art.poly(self, PackedVector2Array([tip + d * 14, tip + n * 9, tip - n * 9]), Color("d9a441"), Art.INK, 2.5)
	Art.poly(self, PackedVector2Array([tail, tail - d * 18 + n * 16, tail - d * 26, tail - d * 18 - n * 16]), Color("c0392b"), Art.INK, 2.5)
	Art.disc(self, c, 6, Color("6b6f7a"), Art.INK, 2)
	if not on("vane_free"):
		for k in 5:
			Art.sparkle(self, c + Vector2(-50 + k * 25, 26 - (k % 2) * 10), 5, Color(0.85, 0.95, 1, 0.85))


func _signboard() -> void:
	Art.box(self, Rect2(418, 360, 12, 110), Color("6b4526"), 3, Art.INK, 2)
	var r := Rect2(362, 246, 126, 114)
	Art.box(self, r, Color("e8ecf4"), 8, Art.INK, 3, 4)
	Art.ctext(self, Vector2(r.get_center().x, r.position.y + 22), "气象常识", 20)
	# little vane drawing with its arrow pointing at a cloud
	var c := r.position + Vector2(40, 74)
	Art.line(self, c + Vector2(-24, 8), c + Vector2(20, -8), Art.INK, 3)
	Art.tri(self, c + Vector2(26, -11), c + Vector2(14, -12), c + Vector2(18, -1), Art.INK, Art.CLEAR, 0)
	Art.tri(self, c + Vector2(-24, 8), c + Vector2(-34, 2), c + Vector2(-30, 16), Art.RED, Art.INK, 1.5)
	draw_colored_polygon(Art.oval_pts(r.position + Vector2(96, 56), 18, 10, 12), Color("9aa8c8"))
	for k in 3:
		Art.line(self, r.position + Vector2(72, 54 + k * 6), r.position + Vector2(56, 60 + k * 6), Color("6f7a9a"), 2)
	glint(r.position + Vector2(r.size.x - 8, 8), not clues.has("poster"))


func _beacon() -> void:
	var lit := on("lit")
	# pedestal with the console
	Art.shadow(self, Vector2(640, 470), 100, 12)
	Art.poly(self, PackedVector2Array([Vector2(570, 470), Vector2(586, 330), Vector2(694, 330), Vector2(710, 470)]), Color("c9ccd6"), Art.INK, 3)
	for k in 3:
		Art.line(self, Vector2(580 + k * 4, 380 + k * 30), Vector2(700 - k * 4, 380 + k * 30), Color("a9aebb"), 3)
	var con := Rect2(596, 380, 88, 58)
	Art.box(self, con, Color("3a4050"), 8, Art.INK, 3)
	for i in 4:
		Art.box(self, Rect2(con.position.x + 8 + i * 19, con.position.y + 12, 15, 22), Art.GREEN if lit else Art.WHITE, 3, Art.INK, 1.5)
	Art.disc(self, Vector2(con.get_center().x, con.end.y - 10), 5, Art.GREEN if lit else Art.RED, Art.INK, 1.5)
	# gallery
	Art.box(self, Rect2(560, 318, 160, 18), Color("7a8398"), 4, Art.INK, 3)
	# lantern room
	var glass := Rect2(582, 150, 116, 170)
	Art.box(self, glass, Color("3a4a6a") if not lit else Color(1, 0.95, 0.7, 0.9), 10, Art.INK, 3)
	for k in 3:
		Art.line(self, Vector2(glass.position.x + 29 * (k + 1), glass.position.y + 4), Vector2(glass.position.x + 29 * (k + 1), glass.end.y - 4), Color(Art.INK, 0.6), 3)
	if on("lens_in"):
		Art.oval(self, Vector2(640, 238), 30, 44, Color(0.8, 0.95, 1.0, 0.85) if not lit else Color(1, 1, 0.85), Art.INK, 3)
		Art.oval(self, Vector2(640, 238), 18, 30, Color(1, 1, 1, 0.5), Art.CLEAR, 0)
	else:
		Art.box(self, Rect2(626, 246, 28, 34), Color("5a6070"), 4, Art.INK, 2)
	if lit:
		Art.glow(self, Vector2(640, 238), 120, Color(1, 0.95, 0.6, 0.8))
	# roof
	Art.poly(self, PackedVector2Array([Vector2(556, 154), Vector2(724, 154), Vector2(640, 92)]), Color("c0392b"), Art.INK, 3)
	Art.disc(self, Vector2(640, 88), 9, Art.GOLD, Art.INK, 2.5)
	if not on("lens_in"):
		glint(Vector2(700, 160), on("ice_done"))


func _cabinet() -> void:
	var r := Rect2(790, 290, 130, 180)
	Art.shadow(self, Vector2(r.get_center().x, r.end.y + 2), 75, 10)
	Art.box(self, r, Color("6a7a5a"), 8, Art.INK, 3)
	for k in 2:
		Art.box(self, Rect2(r.position.x + 10 + k * 56, r.position.y + 70, 52, 100), Color("7d8e6a"), 6, Art.INK, 2)
	# the barometer dial on top (its grid shows once calibrated)
	var c := Vector2(855, 262)
	Art.disc(self, c, 44, Color("d9a441"), Art.INK, 3)
	Art.disc(self, c, 36, Art.CREAM, Art.INK, 2)
	if on("dial_done"):
		for i in 25:
			var p := c + Vector2((i % 5 - 2) * 11, (i / 5 - 2) * 11)
			draw_rect(Rect2(p - Vector2(4, 4), Vector2(8, 8)), Color("c9e8c0"))
		Art.line(self, c, c + Vector2(20, -20), Art.RED, 3)
	else:
		Art.line(self, c, c + Vector2(-24, 14 + sin(t * 9.0) * 6.0), Art.RED, 3)
		glint(c + Vector2(40, -34))
	Art.disc(self, c, 4, Art.INK, Art.CLEAR, 0)
	# thermometer on the side
	Art.box(self, Rect2(r.position.x + 18, r.position.y + 14, 14, 48), Art.WHITE, 6, Art.INK, 2)
	Art.box(self, Rect2(r.position.x + 22, r.position.y + 34, 6, 24), Art.RED, 3)


func _anemometer() -> void:
	var c := Vector2(1012, 96)
	Art.box(self, Rect2(1006, 100, 12, 370), Color("6b6f7a"), 4, Art.INK, 3)
	for i in 3:
		var a := t * 7.0 + TAU * i / 3.0
		var tip := c + Vector2(cos(a) * 52, sin(a) * 16)
		Art.line(self, c, tip, Art.INK, 4)
		Art.disc(self, tip, 13, Color("e8ecf4"), Art.INK, 2.5)
	Art.disc(self, c, 8, Color("c0392b"), Art.INK, 2)
	# nest on a little platform
	Art.box(self, Rect2(970, 314, 84, 10), Color("6b4526"), 3, Art.INK, 2)
	Art.oval(self, Vector2(1012, 306), 40, 14, Color("9a6b3a"), Art.INK, 3)
	for k in 6:
		Art.line(self, Vector2(980 + k * 12, 300), Vector2(990 + k * 12, 314), Color("6b4526"), 2)
	if not on("got_horse"):
		_horse(self, Vector2(1018, 296), 0.5)
		glint(Vector2(1036, 286))


func _desk() -> void:
	Props.table(self, Rect2(1040, 400, 126, 70), Color("8a6a4a"))
	Props.paper(self, Vector2(1100, 392), Vector2(84, 30), -0.06, Color("f6efe0"))
	Art.box(self, Rect2(1060, 378, 70, 18), Color("2f4a7a"), 3, Art.INK, 2)
	glint(Vector2(1150, 372), not clues.has("log"))


func _ice_tray() -> void:
	var r := Rect2(328, 506, 224, 106)
	Art.box(self, r, Color("6b7280"), 8, Art.INK, 3)
	var inner := r.grow(-8)
	draw_rect(inner, Color("2a3040"))
	var blocks := [[0, 0, 70, 30], [74, 0, 60, 46], [138, 4, 66, 26], [8, 36, 56, 52], [70, 50, 80, 38], [156, 34, 50, 54]]
	for b in blocks:
		var br := Rect2(inner.position + Vector2(b[0], b[1]), Vector2(b[2], b[3]))
		Art.box(self, br, Color("b98a57"), 4, Art.INK, 2)
		Art.line(self, br.position + Vector2(4, 4), br.end - Vector2(4, 4), Color("8a5a2a"), 2)
		Art.box(self, Rect2(br.position, Vector2(br.size.x, 8)), Color(0.85, 0.95, 1.0, 0.9), 3)
	if not on("ice_done"):
		Art.box(self, Rect2(inner.position + Vector2(70, 50), Vector2(80, 38)), Color("e3b24c"), 6, Art.INK, 2.5)
		glint(Vector2(r.end.x - 6, r.position.y + 4))


func _hatch() -> void:
	var r := Rect2(586, 520, 148, 72)
	if on("lit"):
		Art.box(self, r, Color("140c16"), 6, Art.INK, 3)
		for k in 4:
			Art.box(self, Rect2(r.position.x + 16 + k * 8, r.position.y + 10 + k * 14, r.size.x - 32 - k * 16, 10), Color("6b4a3a").darkened(k * 0.15), 2)
		Art.poly(self, PackedVector2Array([r.position, r.position + Vector2(r.size.x, 0), r.position + Vector2(r.size.x - 10, -46), r.position + Vector2(10, -46)]), Color("7a8398"), Art.INK, 3)
		Art.glow(self, r.get_center(), 90, Color(0.75, 0.6, 1.0, 0.4))
	else:
		Art.box(self, r, Color("7a8398"), 6, Art.INK, 3)
		for k in 3:
			Art.line(self, Vector2(r.position.x + 8, r.position.y + 18 + k * 18), Vector2(r.end.x - 8, r.position.y + 18 + k * 18), Color("5d6575"), 3)


## A small bronze knight (horse head) seen from the side. s = 1 is about 60 px tall.
static func _horse(ci: CanvasItem, c: Vector2, s: float) -> void:
	var col := Color("d9a441")
	Art.box(ci, Rect2(c + Vector2(-18, 14) * s, Vector2(36, 12) * s), col.darkened(0.15), 4 * s, Art.INK, 2)
	Art.poly(ci, PackedVector2Array([c + Vector2(-12, 14) * s, c + Vector2(-10, -6) * s, c + Vector2(-16, -16) * s,
		c + Vector2(-2, -30) * s, c + Vector2(14, -22) * s, c + Vector2(18, -12) * s, c + Vector2(6, -12) * s,
		c + Vector2(12, 14) * s]), col, Art.INK, 2)
	Art.disc(ci, c + Vector2(2, -21) * s, 2.5 * s, Art.INK, Art.CLEAR, 0)


func draw_item(ci: CanvasItem, id: String, r: Rect2) -> void:
	var k := r.size.x / 70.0
	match id:
		"horse":
			_horse(ci, r.get_center() + Vector2(0, 8) * k, 1.4 * k)
		"lens":
			Art.oval(ci, r.get_center(), 22 * k, 30 * k, Color(0.8, 0.95, 1.0, 0.9), Art.INK, 3)
			Art.oval(ci, r.get_center() + Vector2(-5, -6) * k, 8 * k, 14 * k, Color(1, 1, 1, 0.7), Art.CLEAR, 0)


func draw_clue(ci: CanvasItem, id: String, r: Rect2) -> void:
	match id:
		"log":
			var page := Rect2(r.position + Vector2(40, 0), Vector2(640, 396))
			Art.box(ci, page, Color("fffaf0"), 10, Art.INK, 3, 6)
			ci.draw_rect(Rect2(page.position.x, page.position.y + 4, 22, page.size.y - 8), Color("2f4a7a"))
			Art.text(ci, page.position + Vector2(50, 36), "气象站值班日志", 28)
			Art.text(ci, page.position + Vector2(400, 36), "11 月 29 日 夜", 22, Color("7a6a8c"))
			Art.text(ci, page.position + Vector2(50, 84), "天气：多云，大风      气压盘：待校准", 22, Color("5a5070"))
			Art.text(ci, page.position + Vector2(50, 122), "旧口令 2745", 22, Color("9a8aa8"))
			Art.line(ci, page.position + Vector2(46, 122), page.position + Vector2(196, 122), Art.RED, 3)
			Art.text(ci, page.position + Vector2(210, 122), "（已作废）", 20, Color("9a8aa8"))
			Art.para(ci, Rect2(page.position + Vector2(50, 160), Vector2(560, 180)),
				"新的口令藏在气压盘的四个角上。今晚的风从哪个方向吹来，就从那个方向的角开始，顺时针读出四个数。", 28, Art.INK)
			Art.text(ci, page.position + Vector2(470, 356), "——墨", 26, Color("7a6a8c"))
		"poster":
			var p := Rect2(r.position + Vector2(90, 0), Vector2(540, 396))
			Art.box(ci, p, Color("e8ecf4"), 10, Art.INK, 3, 6)
			Art.ctext(ci, Vector2(p.get_center().x, p.position.y + 36), "气象小常识", 32)
			var c := p.position + Vector2(140, 150)
			Art.line(ci, c + Vector2(-80, 30), c + Vector2(60, -24), Art.INK, 6)
			Art.tri(ci, c + Vector2(80, -32), c + Vector2(50, -36), c + Vector2(60, -12), Art.INK, Art.CLEAR, 0)
			Art.poly(ci, PackedVector2Array([c + Vector2(-80, 30), c + Vector2(-110, 14), c + Vector2(-96, 52)]), Art.RED, Art.INK, 2)
			for k in 3:
				Art.arrow(ci, c + Vector2(190, -50 + k * 26), c + Vector2(110, -20 + k * 26), Color("6f7a9a"), 4, 14)
			Art.text(ci, c + Vector2(200, -36), "风", 28, Color("6f7a9a"))
			Art.para(ci, Rect2(p.position + Vector2(36, 230), Vector2(470, 150)),
				"风向标的尾巴大，会被风推到下风的一边，所以箭头总是指着风吹来的方向。\n风从北边吹来，就叫北风。", 24, Art.INK)
		"vane":
			var p2 := Rect2(r.position + Vector2(90, 0), Vector2(540, 396))
			Art.box(ci, p2, Color("dfe6f2"), 10, Art.INK, 3, 6)
			var c2 := p2.get_center() + Vector2(0, 10)
			Art.oval(ci, c2, 220, 120, Color("b9c0cc"), Art.INK, 4)
			for spec in [["北", Vector2(0, -95)], ["南", Vector2(0, 95)], ["东", Vector2(190, 0)], ["西", Vector2(-190, 0)]]:
				Art.ctext(ci, c2 + spec[1], spec[0], 32, Art.INK)
			var dir := Vector2(1, -1).normalized()
			var tip := c2 + Vector2(dir.x * 150, dir.y * 82)
			var tail := c2 - Vector2(dir.x * 150, dir.y * 82)
			Art.line(ci, tail, tip, Art.INK, 12)
			Art.line(ci, tail, tip, Color("d9a441"), 7)
			var d := (tip - tail).normalized()
			var n := Vector2(-d.y, d.x)
			Art.poly(ci, PackedVector2Array([tip + d * 30, tip + n * 20, tip - n * 20]), Color("d9a441"), Art.INK, 3)
			Art.poly(ci, PackedVector2Array([tail, tail - d * 40 + n * 34, tail - d * 56, tail - d * 40 - n * 34]), Color("c0392b"), Art.INK, 3)
			Art.disc(ci, c2, 12, Color("6b6f7a"), Art.INK, 3)
		"dial":
			var p3 := Rect2(r.position + Vector2(150, 0), Vector2(420, 396))
			Art.box(ci, p3, Color("fbf3dc"), 10, Art.INK, 3, 6)
			var cell := 56.0
			var g := Rect2(p3.get_center() - Vector2(cell, cell) * 2.5 + Vector2(0, 8), Vector2(cell, cell) * 5)
			Art.ctext(ci, Vector2(g.get_center().x, g.position.y - 26), "北", 26, Art.RED.darkened(0.2))
			Art.ctext(ci, Vector2(g.get_center().x, g.end.y + 24), "南", 26, Color("6b5f7a"))
			Art.ctext(ci, Vector2(g.position.x - 26, g.get_center().y), "西", 26, Color("6b5f7a"))
			Art.ctext(ci, Vector2(g.end.x + 26, g.get_center().y), "东", 26, Color("6b5f7a"))
			var sol: String = DIAL.solution
			for i in 25:
				var cr := Rect2(g.position + Vector2((i % 5) * cell, (i / 5) * cell), Vector2(cell, cell))
				var corner := i in [0, 4, 20, 24]
				Art.box(ci, cr.grow(-2), Color("ffe9a8") if corner else Art.WHITE, 6, Art.INK, 2)
				Art.ctext(ci, cr.get_center(), sol[i], 32, Art.INK)
