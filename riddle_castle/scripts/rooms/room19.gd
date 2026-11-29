extends "res://scripts/room_kit.gd"
## Room 19 - the watchmaker's workshop (chapter four opens: ages 15 and up).
## Display case: four linked dials (rings, 14 presses at best) -> pendulum.
## Jewel board on the bench (peg solitaire, exactly one peg left) -> the watchmaker's note:
## "every clock on the wall is the same time later than the one to its left; the sixth is
## the time that opens the grandfather clock" - and clock III hangs upside down.
## Cuckoo clock: three clock-angle questions in strict mode -> the grandfather clock's key.
## Key + pendulum in the grandfather clock, set it to 8:15 (1:10, 2:35, 4:00, 5:25, 6:50,
## always 1 h 25 min more) -> the case swings open: a stair up the tower.

const Rings = preload("res://scripts/puzzles/rings.gd")
const Pegs = preload("res://scripts/puzzles/pegs.gd")
const Quiz = preload("res://scripts/puzzles/quiz.gd")
const B3 = preload("res://scripts/rooms/art_b3.gd")

const CASE := {"title": "陈列柜的四个表盘", "count": 4, "n": 6, "start": [5, 3, 5, 4],
	"links": [[0, 0, 0, 1], [0, 2, 1, 1], [1, 2, 0, 2], [2, 1, 2, 2]],
	"help": "每个按钮同时转动好几圈表盘。让四圈的金色记号都转到最上面"}
const JEWELS := {"title": "宝石轴承板", "board": "triangle5", "empty": 3, "goal": {"left": 1},
	"help": "宝石跳过旁边的一颗，落进后面的空孔，被跳过的那颗拿走。最后只能剩下一颗！"}
const CUCKOO := {"title": "布谷鸟的三个问题", "strict": true,
	"help": "布谷鸟只给真正懂钟表的人开门。答错一题，就要从头再来",
	"rounds": [
		{"q": "4 点整以后，时针和分针第一次重合，是在 4 点几分？\n（只填整数部分）", "answer": 21},
		{"q": "3 点 40 分时，时针和分针之间较小的那个夹角是多少度？", "answer": 130},
		{"q": "一天 24 小时里，时针和分针正好成一条直线、而且指向相反的方向，一共有几次？", "answer": 22},
	]}
## The five wall clocks, left to right: [hour, minute]. Clock III (index 2) hangs upside down.
const WALL := [[1, 10], [2, 35], [4, 0], [5, 25], [6, 50]]
const UPSIDE_DOWN := 2
const TARGET := [8, 15]
const NUMERALS := ["I", "II", "III", "IV", "V"]


func room_items() -> Dictionary:
	return {
		"pendulum": {"name": "铜摆锤", "desc": "一个亮闪闪的铜摆锤，老爷钟就缺它。"},
		"key": {"name": "钟门钥匙", "desc": "一把小小的钥匙，柄上刻着一只布谷鸟。"},
	}


func room_clues() -> Dictionary:
	return {"wall": "墙上的五座钟", "note": "钟表匠的便条"}


func intro() -> String:
	return "电梯停在了观星塔的第一层。滴答、滴答……满墙的钟都在响，却没有一座是对的。从这里开始，谜题是给 15 岁以上的大侦探准备的了。"


func setup() -> void:
	animated = true
	add_spot("wall", Rect2(130, 60, 540, 160))
	add_spot("cuckoo", Rect2(690, 50, 150, 230))
	add_spot("window", Rect2(860, 70, 130, 170))
	add_spot("case", Rect2(130, 280, 200, 220))
	add_spot("bench", Rect2(350, 320, 310, 180))
	add_spot("loupe", Rect2(590, 290, 70, 50))
	add_spot("drawers", Rect2(680, 300, 160, 200))
	add_spot("grandfather", Rect2(1004, 100, 166, 400))
	add_spot("pendulum", Rect2(190, 360, 80, 110), func() -> bool: return on("case_open") and not on("got_pendulum"))


func on_tap(id: String) -> void:
	match id:
		"wall":
			show_clue("wall")
		"cuckoo":
			if on("quiz_done"):
				say("布谷鸟缩回了小木屋，偶尔探出头来叫一声：“布谷！”")
			else:
				say("小木门一开，布谷鸟探出头来：“答对我的三个问题，才把钥匙给你！”", "wow")
				open_puzzle("res://scripts/puzzles/quiz.gd", CUCKOO, func() -> void:
					turn_on("quiz_done")
					give("key")
					say("布谷鸟叫了三声，吐出一把【钟门钥匙】！", "happy"))
		"window":
			say("窗外是一圈一圈往上转的楼梯，塔顶的星星好像伸手就能摘到。")
		"case":
			if on("case_open"):
				say("陈列柜开着，里面摆着几块没修好的怀表。")
			else:
				open_puzzle("res://scripts/puzzles/rings.gd", CASE, func() -> void:
					turn_on("case_open")
					sfx("open")
					say("四个金色记号对齐了，陈列柜的玻璃门弹开了！里面挂着一个铜摆锤。", "wow"))
		"pendulum":
			turn_on("got_pendulum")
			give("pendulum")
			say("拿到了【铜摆锤】。")
		"bench":
			if on("jewels_done"):
				show_clue("note")
			else:
				open_puzzle("res://scripts/puzzles/pegs.gd", JEWELS, func() -> void:
					turn_on("jewels_done")
					sfx("open")
					say("只剩一颗宝石了！轴承板“咔”地翘起来，下面压着一张便条。", "wow")
					show_clue("note"))
		"loupe":
			say("钟表匠的放大镜。透过它看咕咕，咕咕的眼睛变得比盘子还大。")
		"drawers":
			say("几十个小抽屉，装满了齿轮、发条和螺丝。最下面一格写着：“别翻了，钥匙不在这儿。——墨”")
		"grandfather":
			if on("door_open"):
				return
			if not on("key_in"):
				say("一座高高的老爷钟，玻璃门锁着，钟摆的位置空空的。", "think")
			elif not on("pendulum_in"):
				say("钟门打开了，可是钟摆不见了，指针也拨不动。", "think")
			else:
				open_puzzle("res://scripts/puzzles/clock_set.gd", {"target": TARGET, "start": [12, 0], "title": "拨动老爷钟",
					"help": "拨到对的时间，钟箱就会打开。拨好后按“确定”"}, _on_clock)


func _on_clock() -> void:
	turn_on("door_open")
	sfx("bell")
	say("当——当——老爷钟敲了八下，整个钟箱像门一样转开了，后面是往上的楼梯！", "wow")
	escape()


func on_use(item: String, id: String) -> bool:
	if item == "key" and id == "grandfather":
		drop("key")
		turn_on("key_in")
		sfx("unlock")
		say("咔嗒，老爷钟的玻璃门打开了。钟摆还空着呢。", "happy")
		return true
	if item == "pendulum" and id == "grandfather":
		if not on("key_in"):
			say("玻璃门锁着，摆锤放不进去。", "think")
			return true
		drop("pendulum")
		turn_on("pendulum_in")
		sfx("gear")
		say("摆锤挂好了，老爷钟“滴答滴答”地走起来了！现在可以拨指针了。", "happy")
		return true
	return false


func hints() -> Array:
	return [
		{"done": on("case_open"), "spot": "case", "puzzle": "rings", "auto": true, "tips": [
			"陈列柜上的四圈表盘被按钮连在一起，每个按钮都会同时转好几圈。按的先后顺序没关系，只看每个按钮一共按了几下。",
			"左上的按钮只转最外圈，正好留到最后收尾。先看最里圈：只有下面两个按钮会转它。把里面三圈对好以后，再用左上按钮补齐最外圈。",
			"左上按 3 下，右上按 5 下，左下按 5 下，右下按 1 下（顺序随便），一共 14 下。"]},
		{"done": on("got_pendulum"), "spot": "pendulum", "tips": ["陈列柜里有一个铜摆锤，拿走它。"]},
		{"done": on("jewels_done"), "spot": "bench", "puzzle": "pegs", "auto": true, "tips": [
			"工作台上的轴承板是跳棋：只能剩下一颗。",
			"别让宝石落单在角落里——角上的宝石很难再被跳走。尽量从边往中间跳。",
			"整盘一共 13 跳。卡住了就撤销几步，换一条路。"]},
		{"done": on("quiz_done"), "spot": "cuckoo", "puzzle": "quiz", "auto": true, "tips": [
			"布谷鸟的题都和钟面角度有关：分针每分钟走 6 度，时针每分钟走 0.5 度，所以分针每分钟追上时针 5.5 度。",
			"第一题：4 点时分针落后 120 度，追上要 120 ÷ 5.5 ≈ 21.8 分钟。第二题：3:40 分针在 240 度，时针在 110 度。",
			"答案依次是 21、130、22（12 小时里成直线反向 11 次，一天就是 22 次）。"]},
		{"done": on("key_in"), "spot": "grandfather", "tips": ["用钟门钥匙打开老爷钟：先点钥匙，再点老爷钟。"]},
		{"done": on("pendulum_in"), "spot": "grandfather", "tips": ["把铜摆锤挂进老爷钟：先点摆锤，再点老爷钟。"]},
		{"done": clues.has("wall"), "spot": "wall", "tips": ["钟表匠的便条提到了墙上的钟。点一下墙上的五座钟，仔细看清楚。"]},
		{"done": on("door_open"), "spot": "grandfather", "puzzle": "clock_set", "auto": true, "tips": [
			"便条说：墙上每一座钟都比左边那座晚同样长的时间，第六个时间就是老爷钟要拨的。III 号钟挂倒了。",
			"III 号钟倒过来看：金点（12 点）在下面，所以它是 4:00。五座钟是 1:10、2:35、4:00、5:25、6:50，每次多 1 小时 25 分。",
			"再往后 1 小时 25 分是 8:15：分针指 3，时针在 8 和 9 之间偏 8 一点。"]},
	]


func walkthrough() -> Array:
	return [
		["tap", "case"], ["solve"], ["tap", "pendulum"],
		["tap", "bench"], ["solve"], ["tap", "wall"],
		["tap", "cuckoo"], ["solve"],
		["use", "key", "grandfather"], ["use", "pendulum", "grandfather"],
		["tap", "grandfather"], ["solve"],
	]


static func selftest() -> Array:
	var errors: Array = []
	# the wall clocks march on by a fixed step, and the sixth time is the target
	var mins: Array = WALL.map(func(hm: Array) -> int: return int(hm[0]) * 60 + int(hm[1]))
	var step: int = mins[1] - mins[0]
	for i in range(1, mins.size()):
		if mins[i] - mins[i - 1] != step:
			errors.append("room19: the wall clocks do not keep a constant step")
	var nxt: int = mins[mins.size() - 1] + step
	if [nxt / 60, nxt % 60] != TARGET:
		errors.append("room19: the sixth time is %d:%02d, the target is %s" % [nxt / 60, nxt % 60, str(TARGET)])
	if int(TARGET[1]) % 5 != 0 or int(TARGET[0]) < 1 or int(TARGET[0]) > 12:
		errors.append("room19: the target cannot be set on the clock")
	# the upside-down clock read the wrong way breaks the pattern
	var hm: Array = WALL[UPSIDE_DOWN]
	var wrong_h := posmod(int(hm[0]) + 6, 12)
	var wrong_m := posmod(int(hm[1]) + 30, 60)
	if wrong_h * 60 + wrong_m == int(mins[UPSIDE_DOWN]):
		errors.append("room19: the upside-down clock reads the same both ways")
	# the cuckoo's answers, worked out
	var first_overlap := 0
	for k in 12:
		var m: float = 360.0 * k / 5.5
		if m > 240.0:
			first_overlap = int(floor(m - 240.0))
			break
	var angle := absf(240.0 - (3 * 30.0 + 40 * 0.5))
	angle = minf(angle, 360.0 - angle)
	var opposite := 0
	var k2 := 0
	while (180.0 + 360.0 * k2) / 5.5 < 1440.0:
		opposite += 1
		k2 += 1
	var answers := [first_overlap, int(angle), opposite]
	for i in 3:
		if int(CUCKOO.rounds[i].answer) != answers[i]:
			errors.append("room19: cuckoo question %d should be %d" % [i + 1, answers[i]])
	for line in Rings.check_params(CASE):
		errors.append("room19 case: " + line)
	if Rings.fewest_presses(CASE) < 12:
		errors.append("room19: the display case is too easy")
	for line in Pegs.check_params(JEWELS):
		errors.append("room19 jewels: " + line)
	for line in Quiz.check_params(CUCKOO):
		errors.append("room19 quiz: " + line)
	return errors


# --------------------------------------------------------------------- drawing

func draw_room() -> void:
	backdrop("wood", Color("4a3226"), "wood", Color("7a5236"), 500.0, 19)
	Art.grad(self, Rect2(-640, -400, 2560, 540), Color(0.1, 0.05, 0.02, 0.45), Color(0.1, 0.05, 0.02, 0.0))
	for i in WALL.size():
		var c := Vector2(178 + i * 108, 138)
		if i == UPSIDE_DOWN:
			Art.line(self, Vector2(c.x - 18, 60), c + Vector2(-18, -40), Color("6b4526"), 2)
			Art.line(self, Vector2(c.x + 18, 60), c + Vector2(18, -40), Color("6b4526"), 2)
		else:
			Art.disc(self, Vector2(c.x, c.y - 52), 4, Color("c9a25f"), Art.INK, 1.5)
		clock_face(self, c, 44, WALL[i][0], WALL[i][1], i == UPSIDE_DOWN, [Color("e9dfc8"), Color("d8e4e8"), Color("efe2c0"), Color("e4d8e8"), Color("dfe8d4")][i])
		Art.ctext(self, c + Vector2(0, 62), NUMERALS[i], 20, Color("f3e6c4"))
	glint(Vector2(668, 66), not clues.has("wall"))
	_cuckoo()
	Props.window(self, Rect2(872, 82, 106, 140), Color("1a1f4a"), Color("4a3f7a"), true)
	_case()
	_bench()
	_drawers()
	_grandfather()


## A clock face without numerals: 12 ticks, a gold dot at 12, two hands.
## flipped = the whole clock hangs upside down.
static func clock_face(ci: CanvasItem, c: Vector2, r: float, h: int, m: int, flipped := false, face := Color("efe2c0")) -> void:
	var turn := PI if flipped else 0.0
	Art.disc(ci, c, r + 6, Color("8a5529"), Art.INK, 3)
	Art.disc(ci, c, r, face, Art.INK, 2)
	for i in 12:
		var a := turn - PI * 0.5 + TAU * i / 12.0
		var inner := r * (0.78 if i % 3 == 0 else 0.86)
		Art.line(ci, c + Vector2(cos(a), sin(a)) * inner, c + Vector2(cos(a), sin(a)) * r * 0.95, Art.INK, maxf(1.5, r * (0.06 if i % 3 == 0 else 0.035)))
	var top := turn - PI * 0.5
	Art.disc(ci, c + Vector2(cos(top), sin(top)) * r * 0.62, maxf(2.5, r * 0.09), Color("e8b13a"), Art.INK, 1.5)
	var ma := turn - PI * 0.5 + TAU * m / 60.0
	var ha := turn - PI * 0.5 + TAU * (h % 12 + m / 60.0) / 12.0
	Art.line(ci, c, c + Vector2(cos(ha), sin(ha)) * r * 0.5, Art.INK, maxf(2.5, r * 0.11))
	Art.line(ci, c, c + Vector2(cos(ma), sin(ma)) * r * 0.78, Art.INK, maxf(2.0, r * 0.07))
	Art.disc(ci, c, maxf(2.5, r * 0.08), Art.INK, Art.CLEAR, 0)


func _cuckoo() -> void:
	var c := Vector2(765, 150)
	Art.poly(self, PackedVector2Array([c + Vector2(-76, -40), c + Vector2(0, -98), c + Vector2(76, -40)]), Color("6b3a20"), Art.INK, 3)
	Art.box(self, Rect2(c + Vector2(-62, -44), Vector2(124, 120)), Color("a8693a"), 6, Art.INK, 3)
	for k in 4:
		Art.line(self, c + Vector2(-58 + k * 39, -40), c + Vector2(-58 + k * 39, 72), Color("8a5529"), 2)
	clock_face(self, c + Vector2(0, 20), 30, 10, 10, false, Color("f6ecd6"))
	var door := Rect2(c + Vector2(-16, -86), Vector2(32, 34))
	if on("quiz_done"):
		Art.box(self, door, Color("2a1b12"), 4, Art.INK, 2)
		var peek := 4.0 + sin(t * 1.5) * 4.0
		Art.disc(self, c + Vector2(0, -68 + 0) + Vector2(0, 8 - peek), 9, Color("8fd3e8"), Art.INK, 2)
		Art.tri(self, c + Vector2(6, -66 - peek + 8), c + Vector2(16, -63 - peek + 8), c + Vector2(6, -60 - peek + 8), Art.ORANGE, Art.INK, 1.5)
	else:
		Art.box(self, door, Color("c58349"), 4, Art.INK, 2)
		Art.disc(self, door.get_center() + Vector2(8, 0), 2.5, Art.GOLD, Art.CLEAR, 0)
		glint(Vector2(836, 64))
	# weights on chains
	for k in 2:
		var x := c.x - 26 + k * 52
		var drop := 40.0 + (sin(t * 0.3 + k) * 8.0 if on("quiz_done") else 0.0)
		Art.line(self, Vector2(x, c.y + 76), Vector2(x, c.y + 76 + drop), Color("c9a25f"), 2)
		Art.box(self, Rect2(x - 7, c.y + 76 + drop, 14, 30), Color("6a5030"), 6, Art.INK, 2)


func _case() -> void:
	var r := Rect2(138, 290, 186, 210)
	Art.shadow(self, Vector2(r.get_center().x, r.end.y + 2), 110, 10)
	Art.box(self, r, Color("6b3a20"), 8, Art.INK, 3)
	var glass := r.grow(-14)
	glass.size.y -= 60
	Art.box(self, glass, Color(0.75, 0.88, 1.0, 0.18) if not on("case_open") else Color("2a1b12"), 4, Art.INK, 2)
	if on("case_open"):
		Art.poly(self, PackedVector2Array([glass.position, glass.position + Vector2(-34, 12), Vector2(glass.position.x - 34, glass.end.y - 12), Vector2(glass.position.x, glass.end.y)]), Color(0.75, 0.88, 1.0, 0.3), Art.INK, 2)
		for k in 2:
			Art.disc(self, glass.position + Vector2(30 + k * 40, glass.size.y - 22), 14, Color("c9a25f"), Art.INK, 2)
		if not on("got_pendulum"):
			Art.line(self, Vector2(230, 368), Vector2(230, 430), Color("c9a25f"), 3)
			Art.disc(self, Vector2(230, 444), 18, Color("e8b13a"), Art.INK, 3)
			glint(Vector2(258, 420))
	else:
		for k in 3:
			Art.line(self, glass.position + Vector2(10 + k * 30, 10), glass.position + Vector2(40 + k * 30, 60), Color(1, 1, 1, 0.25), 3)
	# the four linked dials on the base
	var dc := Vector2(r.get_center().x, r.end.y - 34)
	for k in 4:
		Art.ring(self, dc, 26 - k * 6, [Color("f4a77a"), Color("8fd68f"), Color("8fb8f0"), Color("b9a3ea")][3 - k], 4)
	Art.tri(self, dc + Vector2(-5, -32), dc + Vector2(5, -32), dc + Vector2(0, -24), Art.RED, Art.CLEAR, 0)
	glint(Vector2(r.end.x, r.position.y + 6), not on("case_open"))


func _bench() -> void:
	Props.table(self, Rect2(356, 360, 300, 140), Color("8a5a36"))
	# jewel board
	var bc := Vector2(470, 336)
	Art.poly(self, PackedVector2Array([bc + Vector2(-70, 22), bc + Vector2(70, 22), bc + Vector2(0, -42)]), Color("c9a25f") if not on("jewels_done") else Color("b8945a"), Art.INK, 3)
	if on("jewels_done"):
		Props.paper(self, bc + Vector2(10, 26), Vector2(80, 34), 0.15, Color("f6ecd6"))
		Art.disc(self, bc + Vector2(0, -6), 6, Art.RED, Art.INK, 1.5)
	else:
		var b := Pegs.board_of(JEWELS)
		var holes: Array = b[0]
		for i in holes.size():
			var hp: Vector2 = holes[i]
			var p := bc + Vector2(hp.x * 22.0, -32 + hp.y * 14.0)
			if i == int(JEWELS.empty):
				Art.disc(self, p, 4, Color("6b4526"), Art.CLEAR, 0)
			else:
				Art.disc(self, p, 5, [Art.RED, Art.BLUE, Art.GREEN][i % 3], Art.INK, 1)
		glint(Vector2(540, 300))
	# loupe and tools
	Art.ring(self, Vector2(616, 320), 15, Art.INK, 5)
	Art.disc(self, Vector2(616, 320), 12, Color(0.8, 0.95, 1.0, 0.5), Art.CLEAR, 0)
	Art.line(self, Vector2(630, 332), Vector2(648, 348), Color("5a3a20"), 7)
	Art.line(self, Vector2(560, 352), Vector2(590, 344), Color("9aa3b5"), 4)


func _drawers() -> void:
	var r := Rect2(686, 306, 148, 194)
	Art.shadow(self, Vector2(r.get_center().x, r.end.y + 2), 86, 8)
	Art.box(self, r, Color("7a4a2a"), 6, Art.INK, 3)
	for row in 5:
		for col in 3:
			var d := Rect2(r.position.x + 10 + col * 44, r.position.y + 10 + row * 36, 40, 30)
			Art.box(self, d, Color("9a6238"), 3, Art.INK, 1.5)
			Art.disc(self, d.get_center(), 3, Art.GOLD, Art.INK, 1)


func _grandfather() -> void:
	var r := Rect2(1018, 110, 140, 390)
	Art.shadow(self, Vector2(r.get_center().x, r.end.y + 2), 86, 10)
	if on("door_open"):
		Art.box(self, r.grow(4), Color("fff2b8"), 10, Art.INK, 3)
		Art.glow(self, r.get_center(), 220, Color(1, 0.95, 0.6, 0.5))
		for k in 6:
			Art.box(self, Rect2(r.position.x + 20, r.end.y - 40 - k * 50, 100, 12), Color("d8b880"), 3, Art.INK, 2)
		Art.poly(self, PackedVector2Array([Vector2(r.end.x, r.position.y), Vector2(r.end.x + 40, r.position.y + 20), Vector2(r.end.x + 40, r.end.y + 10), r.end]), Color("5a3220"), Art.INK, 3)
		return
	var wood := Color("5a3220")
	Art.poly(self, PackedVector2Array([Vector2(r.position.x - 6, r.position.y + 30), Vector2(r.get_center().x, r.position.y - 12), Vector2(r.end.x + 6, r.position.y + 30)]), wood.darkened(0.15), Art.INK, 3)
	Art.box(self, Rect2(r.position.x, r.position.y + 26, r.size.x, 120), wood, 8, Art.INK, 3)
	var h := 12
	var m := 0
	if on("pendulum_in"):
		h = 12
		m = int(t * 2.0) % 60
	clock_face(self, Vector2(r.get_center().x, r.position.y + 86), 46, h, m, false, Color("f6ecd6"))
	Art.box(self, Rect2(r.position.x + 14, r.position.y + 146, r.size.x - 28, 200), wood.lightened(0.05), 6, Art.INK, 3)
	var win := Rect2(r.position.x + 34, r.position.y + 166, r.size.x - 68, 150)
	Art.box(self, win, Color("2a1b12") if not on("key_in") else Color("3a2a1a"), 6, Art.INK, 2)
	if not on("key_in"):
		Art.box(self, win, Color(0.75, 0.88, 1.0, 0.18), 6, Art.INK, 2)
		Art.disc(self, Vector2(win.end.x - 8, win.get_center().y), 4, Art.GOLD, Art.INK, 1.5)
	if on("pendulum_in"):
		var sw := sin(t * 3.0) * 0.35
		var top := Vector2(win.get_center().x, win.position.y + 6)
		var bob := top + Vector2(sin(sw), cos(sw)) * 110
		Art.line(self, top, bob, Color("c9a25f"), 3)
		Art.disc(self, bob, 16, Color("e8b13a"), Art.INK, 3)
	Art.box(self, Rect2(r.position.x - 6, r.end.y - 30, r.size.x + 12, 30), wood.darkened(0.15), 6, Art.INK, 3)
	if on("key_in") and on("pendulum_in"):
		glint(Vector2(r.end.x, r.position.y + 40))


static func _key(ci: CanvasItem, c: Vector2, s: float) -> void:
	Art.key(ci, c, 0.8 * s, Color("e8b13a"))
	Art.disc(ci, c + Vector2(-16, 0) * s, 5 * s, Color("8fd3e8"), Art.CLEAR, 0)


func draw_item(ci: CanvasItem, id: String, r: Rect2) -> void:
	var k := r.size.x / 70.0
	match id:
		"pendulum":
			Art.line(ci, r.position + Vector2(35, 6) * k, r.position + Vector2(35, 40) * k, Color("c9a25f"), 4 * k)
			Art.disc(ci, r.position + Vector2(35, 48) * k, 15 * k, Color("e8b13a"), Art.INK, 3)
		"key":
			ci.draw_set_transform(r.get_center(), -0.6, Vector2.ONE)
			_key(ci, Vector2(4, 0) * k, k)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func draw_clue(ci: CanvasItem, id: String, r: Rect2) -> void:
	match id:
		"wall":
			for i in WALL.size():
				var c := Vector2(r.position.x + 76 + i * 142, r.position.y + 160)
				clock_face(ci, c, 58, WALL[i][0], WALL[i][1], i == UPSIDE_DOWN, Color("f6ecd6"))
				Art.ctext(ci, c + Vector2(0, 92), NUMERALS[i], 28, Art.INK)
				if i == UPSIDE_DOWN:
					Art.ctext(ci, c + Vector2(0, -88), "挂倒了？", 20, Color("8a7a9c"))
			Art.ctext(ci, Vector2(r.get_center().x, r.end.y - 40), "墙上的五座钟都没有数字，只在 12 点的位置有一个金点。", 22, Color("7a6a8c"))
		"note":
			var p := Rect2(r.position + Vector2(100, 10), Vector2(520, 370))
			B3.note_card(ci, p)
			Art.para(ci, Rect2(p.position + Vector2(44, 44), Vector2(436, 290)),
				"给来访的侦探：\n\n墙上的钟，从左往右，每一座都比左边那座晚同样长的时间。照这个规律，第六个时间，就是打开老爷钟的时间。\n\n（III 号钟挂倒了，我一直没空扶正。）\n\n—— 钟表匠", 24, Art.INK)
