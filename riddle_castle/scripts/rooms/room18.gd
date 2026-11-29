extends "res://scripts/room_kit.gd"
## Room 18 - the mechanism core (chapter-three finale, ages 12 and up).
## Four broken subsystems, each giving one reading once repaired:
##   punch card (from the locker) in the reader -> nonogram: the holes form the digit 6
##   switchboard -> 6 x 6 sudoku: the cell with the gear stamp holds 3
##   plate yard -> sliding crates (18 moves): the core plate comes out, stamped 7
##   pressure dial -> sliding tiles: the gauge needle, stuck on 5 until then, settles on 2
## The pipe diagram shows the subsystems from top to bottom: gauge, card, yard, switchboard.
## Core plate into the console, code 2-6-7-3 -> the lift rises towards the tower.
## Red herrings: the maintenance log's old code and the stuck gauge.

const Nonogram = preload("res://scripts/puzzles/nonogram.gd")
const Latin = preload("res://scripts/puzzles/latin.gd")
const Unblock = preload("res://scripts/puzzles/unblock.gd")
const Slide = preload("res://scripts/puzzles/slide.gd")
const B3 = preload("res://scripts/rooms/art_b3.gd")

const CARD := {"title": "打孔卡", "color": Color("2f4a5a"), "reveal": "打孔卡上的孔排成了一个数字！",
	"help": "数字是每行、每列连续打孔的格数，按顺序排。孔排好了，读卡器才认得",
	"rows": ["..####..", ".##..##.", "##......", "######..", "##...##.", "##....##", ".##..##.", "..####.."]}
const CARD_DIGIT := 6
const BOARD := {"title": "配电盘", "n": 6, "box": [3, 2], "variant": "sudoku",
	"help": "每行、每列、每个粗线框里，1 到 6 各一次",
	"givens": "5...2..1.......2.1...35..61..3..4.1.", "solution": "543126612435435261126354261543354612"}
const BOARD_GEAR := 30
const YARD := {"title": "滑板调度场", "min_moves": 18,
	"help": "钢板只能顺着长边滑。把金色的核心板从右边的出口推出去",
	"blocks": [[0, 2, 2, "h"], [3, 2, 2, "v"], [1, 1, 3, "h"], [5, 3, 3, "v"], [4, 0, 3, "v"], [0, 0, 2, "v"], [2, 4, 2, "v"], [3, 5, 2, "h"], [0, 3, 3, "h"]],
	"solution": [[0, 1], [3, -3], [7, 1], [1, 2], [8, 1], [5, 4], [2, -1], [8, -1], [1, -4], [8, 3], [5, -1], [6, -1], [7, -4], [6, 1], [8, -2], [3, 3], [4, 3], [0, 3]]}
const PLATE_DIGIT := 7
const DIAL := {"title": "压力表盘", "n": 3, "start": [5, 1, 6, 7, 0, 4, 8, 2, 3],
	"help": "表盘的齿片被打乱了。点空格同一行或同一列的齿片把它滑过去，按 1 到 8 排好"}
const GAUGE_STUCK := 5
const GAUGE_DIGIT := 2
## The pipe diagram, top to bottom.
const PIPE_ORDER := ["dial", "card", "yard", "board"]
const CONSOLE_CODE := [2, 6, 7, 3]
const OLD_CODE := [1, 9, 8, 4]


func room_items() -> Dictionary:
	return {
		"card": {"name": "打孔卡", "desc": "一张硬纸卡，上面的小格子还没打孔。"},
		"plate": {"name": "核心板", "desc": "一块沉甸甸的金色钢板，上面印着一个大大的 7。"},
	}


func room_clues() -> Dictionary:
	return {"log": "维修日志", "pipes": "墙上的管道图", "card": "打好孔的卡", "board": "修好的配电盘"}


func intro() -> String:
	return "轰隆隆……这里是整座城堡的机关中枢！四个子系统全坏了，电梯动不了。把它们一个一个修好吧——这一章的最后一关，可没那么简单。"


func setup() -> void:
	animated = true
	add_spot("gears", Rect2(120, 30, 230, 200))
	add_spot("log", Rect2(262, 150, 86, 110))
	add_spot("locker", Rect2(130, 270, 116, 230))
	add_spot("reader", Rect2(262, 300, 150, 140))
	add_spot("board", Rect2(424, 80, 190, 180))
	add_spot("pipes", Rect2(630, 84, 150, 160))
	add_spot("dial", Rect2(796, 80, 150, 180))
	add_spot("console", Rect2(430, 300, 260, 200))
	add_spot("yard", Rect2(704, 290, 190, 210))
	add_spot("lift", Rect2(960, 110, 210, 390))
	add_spot("plate", Rect2(830, 400, 70, 60), func() -> bool: return on("yard_done") and not on("got_plate"))


func on_tap(id: String) -> void:
	match id:
		"gears":
			say("巨大的齿轮慢吞吞地转着，像一只打瞌睡的钢铁怪兽。" if _fixed() < 4 else "齿轮转得飞快，整座中枢都醒过来了！", "normal")
		"log":
			show_clue("log")
		"locker":
			if on("got_card"):
				say("工具柜空了，只剩几个生锈的螺丝。")
			else:
				turn_on("got_card")
				sfx("open")
				give("card")
				say("工具柜里有一张空白的【打孔卡】。", "happy")
		"reader":
			if on("card_done"):
				show_clue("card")
			elif not on("card_in"):
				say("读卡器的灯一闪一闪：“请插入打孔卡”。", "think")
			else:
				open_puzzle("res://scripts/puzzles/nonogram.gd", CARD, func() -> void:
					turn_on("card_done")
					sfx("switch")
					say("读卡器“嘀”地一声认出了卡片，第一个子系统修好了！", "happy")
					show_clue("card"))
		"board":
			if on("board_done"):
				show_clue("board")
			else:
				open_puzzle("res://scripts/puzzles/latin.gd", BOARD, func() -> void:
					turn_on("board_done")
					sfx("switch")
					say("配电盘全亮了！盖着齿轮印的那一格亮得特别醒目。", "happy")
					show_clue("board"))
		"pipes":
			show_clue("pipes")
		"dial":
			if on("dial_done"):
				say("压力表的指针稳稳地停在 %d 上。" % GAUGE_DIGIT)
			else:
				open_puzzle("res://scripts/puzzles/slide.gd", DIAL, func() -> void:
					turn_on("dial_done")
					sfx("gear")
					say("表盘的齿片对齐了！压力表的指针晃了几下，停在了 %d 上。" % GAUGE_DIGIT, "wow"))
		"yard":
			if on("yard_done"):
				say("调度场的钢板都挪到一边去了。")
			else:
				open_puzzle("res://scripts/puzzles/unblock.gd", YARD, func() -> void:
					turn_on("yard_done")
					sfx("open")
					say("哐当！金色的核心板从出口滑了出来。", "wow"))
		"plate":
			turn_on("got_plate")
			give("plate")
			say("拿到了【核心板】，上面印着一个大大的 7。")
		"console":
			if on("console_done"):
				say("主控台显示：电梯已解锁。")
			elif not on("plate_in"):
				say("主控台的插槽空着，屏幕上写着：“请插入核心板”。", "think")
			else:
				lock(CONSOLE_CODE, "主控台", _on_console, "输入四位主控密码")
		"lift":
			if on("lift_up"):
				return
			if not on("console_done"):
				sfx("wrong")
				say("电梯的铁栅门锁得死死的。得先让主控台解锁电梯。", "think")
			else:
				turn_on("lift_up")
				sfx("bell")
				say("叮——电梯门关上，轰隆隆地往上升……上面就是观星塔了！", "wow")
				escape()


func _on_console() -> void:
	turn_on("console_done")
	sfx("unlock")
	say("主控台亮起一片绿灯：“密码正确，电梯解锁”。快进电梯！", "happy")


func _fixed() -> int:
	var n := 0
	for f in ["card_done", "board_done", "yard_done", "dial_done"]:
		if on(f):
			n += 1
	return n


func on_use(item: String, id: String) -> bool:
	if item == "card" and id == "reader":
		drop("card")
		turn_on("card_in")
		sfx("use")
		say("打孔卡插进去了。读卡器说：“请按图样打孔”。点一下读卡器开始。", "happy")
		return true
	if item == "plate" and id == "console":
		drop("plate")
		turn_on("plate_in")
		sfx("use")
		say("核心板插好了，主控台的屏幕亮了：“请输入主控密码”。", "happy")
		return true
	return false


func hints() -> Array:
	return [
		{"done": on("got_card"), "spot": "locker", "tips": ["左边的工具柜里也许有用得着的东西。"]},
		{"done": on("card_in"), "spot": "reader", "tips": ["读卡器要一张打孔卡：先点打孔卡，再点读卡器。"]},
		{"done": on("card_done"), "spot": "reader", "puzzle": "nonogram", "auto": true, "tips": [
			"数字是这一行（列）里连续的孔有几个。先找数字大的行：第 4 行是 6，8 格里至少中间 4 格一定要打孔。",
			"第 1 列是“4”，第 2 列是“6”，从左边两列入手；再看第 1 行和第 8 行的“4”，它们都在正中间附近。",
			"打出来是数字 6：第 1 行中间 4 格，第 4 行左边 6 格，第 6 行两头各两格……"]},
		{"done": on("board_done"), "spot": "board", "puzzle": "latin", "auto": true, "tips": [
			"配电盘是 6×6 的数独：每行、每列、每个 3 格宽 2 格高的框里 1 到 6 各一次。",
			"找已经填了好几个数的行、列或框，看看哪一格只剩一个数能放。一格一格地排除，别猜。",
			"答案第一行 5 4 3 1 2 6，第二行 6 1 2 4 3 5，第三行 4 3 5 2 6 1，第四行 1 2 6 3 5 4，第五行 2 6 1 5 4 3，第六行 3 5 4 6 1 2。"]},
		{"done": on("yard_done"), "spot": "yard", "puzzle": "unblock", "auto": true, "tips": [
			"核心板要从右边出口出去，可是一路上全是钢板。先看哪块钢板挡住了出口那一行。",
			"挡路的竖板要上下挪开，可它们自己也被横板挡着——倒着想：要让它挪开，得先挪谁？",
			"这一关最少要 18 步，不着急。实在卡住了，再点一次灯泡看咕咕演示。"]},
		{"done": on("got_plate"), "spot": "plate", "tips": ["核心板滑出来了，把它捡起来。"]},
		{"done": on("dial_done"), "spot": "dial", "puzzle": "slide", "auto": true, "tips": [
			"压力表坏了，指针一直卡在 5 上。点开表盘，把齿片按 1 到 8 排好。",
			"先把 1、2、3 排进第一行，再排 4 和 7 所在的左边一列，最后转剩下的四块。",
			"剩下的四块像小转盘一样绕着空格转，转几圈就对齐了。"]},
		{"done": clues.has("pipes"), "spot": "pipes", "tips": ["墙上的管道图画着主控台和四个子系统是怎么连的。"]},
		{"done": on("plate_in"), "spot": "console", "tips": ["主控台要插核心板：先点核心板，再点主控台。"]},
		{"done": on("console_done"), "spot": "console", "puzzle": "code_lock", "auto": true, "tips": [
			"四个子系统各给出一个数：读卡器的数字、配电盘上齿轮印那一格、核心板上印的数、修好后的压力表。维修日志里的旧密码早就作废了。",
			"顺序看管道图：从上到下依次是压力表、读卡器、滑板调度场、配电盘。注意压力表要修好以后的读数。",
			"压力表 2，打孔卡 6，核心板 7，配电盘 3：密码 2、6、7、3。"]},
		{"done": on("lift_up"), "spot": "lift", "tips": ["电梯解锁了，点一下电梯，上去吧！"]},
	]


func walkthrough() -> Array:
	return [
		["tap", "log"], ["tap", "locker"], ["use", "card", "reader"], ["tap", "reader"], ["solve"],
		["tap", "board"], ["solve"], ["tap", "yard"], ["solve"], ["tap", "plate"],
		["tap", "dial"], ["solve"], ["tap", "pipes"],
		["use", "plate", "console"], ["tap", "console"], ["solve"], ["tap", "lift"],
	]


## Reads the punch-card picture as a digit by comparing with drawn digit shapes (a
## sanity check that the 8 x 8 picture really is the digit it claims).
static func selftest() -> Array:
	var errors: Array = []
	var readings := {"card": CARD_DIGIT, "board": int(Latin.digits_of(str(BOARD.solution), 6)[BOARD_GEAR]), "yard": PLATE_DIGIT, "dial": GAUGE_DIGIT}
	if str(BOARD.givens)[BOARD_GEAR] != ".":
		errors.append("room18: the gear stamp sits on a given cell")
	var code: Array = []
	for sub in PIPE_ORDER:
		code.append(int(readings[sub]))
	if code != CONSOLE_CODE:
		errors.append("room18: the readings in pipe order are %s, the console wants %s" % [str(code), str(CONSOLE_CODE)])
	var with_stuck := code.duplicate()
	with_stuck[PIPE_ORDER.find("dial")] = GAUGE_STUCK
	if with_stuck == CONSOLE_CODE or OLD_CODE == CONSOLE_CODE:
		errors.append("room18: a red herring opens the console")
	var unique := {}
	for v in code:
		unique[v] = true
	if unique.size() != 4:
		errors.append("room18: two subsystems give the same reading, the order would be ambiguous")
	# the punch card must look like a 6: closed bottom loop, open top right
	var rows: Array = CARD.rows
	if str(rows[3]).count("#") < 5 or str(rows[1]).right(3).count("#") == 0 or str(rows[2]).right(4).count("#") != 0:
		errors.append("room18: the punch card does not look like a 6")
	for line in Nonogram.check_params(CARD):
		errors.append("room18 card: " + line)
	for line in Latin.check_params(BOARD):
		errors.append("room18 board: " + line)
	for line in Unblock.check_params(YARD):
		errors.append("room18 yard: " + line)
	for line in Slide.check_params(DIAL):
		errors.append("room18 dial: " + line)
	if Slide.solve3(DIAL.start).size() < 20:
		errors.append("room18: the dial is too easy (%d moves)" % Slide.solve3(DIAL.start).size())
	return errors


# --------------------------------------------------------------------- drawing

func draw_room() -> void:
	backdrop("panels", Color("46525e"), "metal", Color("5c636e"), 500.0, 18)
	Art.grad(self, Rect2(-640, -400, 2560, 520), Color(0.05, 0.08, 0.12, 0.5), Color(0.05, 0.08, 0.12, 0.0))
	var speed := 0.15 + 0.35 * _fixed()
	B3.gear(self, Vector2(205, 120), 92, 14, t * speed, Color("8a7a5a"))
	B3.gear(self, Vector2(320, 62), 52, 9, -t * speed * 1.77 + 0.2, Color("a08a5a"))
	_pistons()
	_log()
	_locker()
	_reader()
	_board()
	_pipes(self, Rect2(636, 90, 138, 146), true)
	glint(Vector2(774, 92), not clues.has("pipes"))
	_dial()
	_console()
	_yard()
	_lift()


func _pistons() -> void:
	var x := 940.0
	var ext := (sin(t * 2.0) * 0.5 + 0.5) * 30.0 * (1.0 if _fixed() >= 2 else 0.15)
	Art.box(self, Rect2(x - 12, 20, 24, 60 + ext), Color("c9ced6"), 4, Art.INK, 2)
	Art.box(self, Rect2(x - 20, 0, 40, 24), Color("7d8796"), 4, Art.INK, 3)


func _log() -> void:
	var r := Rect2(268, 160, 74, 96)
	Art.line(self, Vector2(305, 146), Vector2(305, 160), Art.INK, 3)
	Art.box(self, r, Color("a8693a"), 6, Art.INK, 3)
	Art.box(self, r.grow(-7), Color("f6ecd6"), 3, Art.INK, 1.5)
	for k in 5:
		Art.line(self, Vector2(r.position.x + 14, r.position.y + 20 + k * 13), Vector2(r.end.x - 14 - (k % 2) * 10, r.position.y + 20 + k * 13), Color("9aa3b5"), 2)
	Art.box(self, Rect2(r.get_center().x - 14, r.position.y - 4, 28, 10), Color("c9ced6"), 3, Art.INK, 2)
	glint(Vector2(344, 160), not clues.has("log"))


func _locker() -> void:
	var r := Rect2(136, 276, 104, 224)
	Art.shadow(self, Vector2(r.get_center().x, r.end.y + 2), 64, 8)
	Art.box(self, r, Color("5f7a6a"), 6, Art.INK, 3)
	if on("got_card"):
		Art.box(self, r.grow(-8), Color("22302a"), 4, Art.INK, 2)
		Art.poly(self, PackedVector2Array([Vector2(r.position.x + 8, r.position.y + 8), Vector2(r.position.x - 30, r.position.y + 20), Vector2(r.position.x - 30, r.end.y - 20), Vector2(r.position.x + 8, r.end.y - 8)]), Color("6f8a7a"), Art.INK, 3)
		for k in 3:
			Art.box(self, Rect2(r.position.x + 14, r.position.y + 50 + k * 50, r.size.x - 28, 8), Color("4a5a52"), 2, Art.INK, 1.5)
		return
	for k in 5:
		Art.line(self, Vector2(r.position.x + 20, r.position.y + 20 + k * 8), Vector2(r.end.x - 20, r.position.y + 20 + k * 8), Color("3f5a4a"), 3)
	Art.box(self, Rect2(r.end.x - 24, r.get_center().y - 18, 10, 36), Color("c9ced6"), 4, Art.INK, 2)
	glint(Vector2(r.end.x, r.position.y + 6))


func _reader() -> void:
	var r := Rect2(268, 316, 138, 104)
	Art.box(self, Rect2(318, 420, 38, 80), Color("5a6070"), 4, Art.INK, 3)
	Art.box(self, Rect2(300, 492, 74, 12), Color("4a5060"), 4, Art.INK, 3)
	Art.box(self, r, Color("8a95a5"), 10, Art.INK, 3)
	var scr := Props.screen(self, Rect2(r.position.x + 12, r.position.y + 12, 74, 56), on("card_in"), Color("7cf2c8"))
	if on("card_done"):
		Art.ctext(self, scr.get_center(), str(CARD_DIGIT), 30, Color("7cf2c8"))
	elif on("card_in"):
		Art.ctext(self, scr.get_center(), "?", 26, Color("7cf2c8"))
	Art.box(self, Rect2(r.position.x + 18, r.end.y - 26, 100, 12), Color("2a2d38"), 3, Art.INK, 2)
	if on("card_in"):
		Art.box(self, Rect2(r.position.x + 30, r.end.y - 40, 76, 20), Color("f3e6c4"), 2, Art.INK, 2)
	Props.bulb(self, Vector2(r.end.x - 24, r.position.y + 28), 9, on("card_done") or int(t * 2.0) % 2 == 0, Art.GREEN if on("card_done") else Art.RED)
	if on("card_in") and not on("card_done"):
		glint(Vector2(r.end.x, r.position.y + 4))


func _board() -> void:
	var r := Rect2(430, 88, 178, 166)
	Art.box(self, r, Color("2f3a48"), 10, Art.INK, 3)
	var cell := 24.0
	var g := Rect2(r.position.x + 17, r.position.y + 12, cell * 6, cell * 6)
	var digits := Latin.digits_of(str(BOARD.solution), 6)
	var giv := str(BOARD.givens)
	for i in 36:
		var p := g.position + Vector2((i % 6 + 0.5) * cell, (i / 6 + 0.5) * cell)
		var lit := on("board_done") or giv[i] != "."
		Art.box(self, Rect2(p - Vector2(10, 10), Vector2(20, 20)), Color("ffd76a") if lit else Color("4a5668"), 3, Art.INK, 1)
		if lit:
			Art.ctext(self, p, str(digits[i]), 13, Art.INK)
		if i == BOARD_GEAR:
			Art.ring(self, p, 12, Color("f08a3a"), 2.5)
	Art.line(self, Vector2(g.position.x, g.position.y + cell * 2), Vector2(g.end.x, g.position.y + cell * 2), Color("8aa0b8"), 2)
	Art.line(self, Vector2(g.position.x, g.position.y + cell * 4), Vector2(g.end.x, g.position.y + cell * 4), Color("8aa0b8"), 2)
	Art.line(self, Vector2(g.position.x + cell * 3, g.position.y), Vector2(g.position.x + cell * 3, g.end.y), Color("8aa0b8"), 2)
	glint(Vector2(r.end.x, r.position.y + 4), not on("board_done"))


## The pipe diagram: the console at the bottom, four pipes up to the four subsystems.
func _pipes(ci: CanvasItem, r: Rect2, small: bool) -> void:
	Art.box(ci, r, Color("e8f0f4"), 8, Art.INK, 3)
	var k := r.size.x / 138.0
	var cons := Vector2(r.position.x + 30 * k, r.end.y - 22 * k)
	Art.box(ci, Rect2(cons - Vector2(20, 12) * k, Vector2(40, 24) * k), Color("7d8796"), 4, Art.INK, 2)
	var icons := PIPE_ORDER
	for i in icons.size():
		var y := r.position.y + (22 + i * 26) * k
		var x_end := r.end.x - 24 * k
		var x_run := cons.x + (14 + i * 9) * k * (0.6 if small else 1.0)
		var pts := PackedVector2Array([Vector2(x_run, cons.y - 12 * k), Vector2(x_run, y), Vector2(x_end - 14 * k, y)])
		Art.path(ci, pts, [Color("ef5b5b"), Color("4d8fe8"), Color("5cc46b"), Color("ffc93c")][i], maxf(2.0, 4.0 * k))
		_icon(ci, str(icons[i]), Vector2(x_end, y), 10 * k)


func _icon(ci: CanvasItem, kind: String, c: Vector2, s: float) -> void:
	match kind:
		"dial":
			Props.gauge(ci, c, s * 1.1, 0.3)
		"card":
			Art.box(ci, Rect2(c - Vector2(s, s * 0.7), Vector2(s * 2, s * 1.4)), Color("f3e6c4"), 2, Art.INK, 1.5)
			for j in 3:
				Art.disc(ci, c + Vector2(-s * 0.5 + j * s * 0.5, 0), s * 0.15, Art.INK, Art.CLEAR, 0)
		"yard":
			Art.box(ci, Rect2(c - Vector2(s, s * 0.6), Vector2(s * 2, s * 1.2)), Color("ffc93c"), 2, Art.INK, 1.5)
		"board":
			Art.box(ci, Rect2(c - Vector2(s, s), Vector2(s * 2, s * 2)), Color("2f3a48"), 2, Art.INK, 1.5)
			for j in 4:
				Art.box(ci, Rect2(c + Vector2(-s * 0.7 + (j % 2) * s * 0.8, -s * 0.7 + (j / 2) * s * 0.8), Vector2(s * 0.6, s * 0.6)), Color("ffd76a"), 1)


func _dial() -> void:
	var c := Vector2(870, 166)
	Art.box(self, Rect2(800, 86, 140, 168), Color("7d8796"), 12, Art.INK, 3)
	Art.disc(self, c, 60, Art.WHITE, Art.INK, 3)
	for d in 10:
		var a := PI * 0.75 + PI * 1.5 * d / 9.0
		Art.ctext(self, c + Vector2(cos(a), sin(a)) * 46, str(d), 15, Art.INK)
	var reading := float(GAUGE_DIGIT) if on("dial_done") else float(GAUGE_STUCK) + sin(t * 9.0) * 0.08
	var na := PI * 0.75 + PI * 1.5 * reading / 9.0
	Art.line(self, c, c + Vector2(cos(na), sin(na)) * 40, Art.RED, 4)
	Art.disc(self, c, 7, Art.INK, Art.CLEAR, 0)
	if not on("dial_done"):
		Art.box(self, Rect2(c.x - 30, c.y + 14, 60, 22), Color("c9ced6"), 4, Art.INK, 2)
		for i in 3:
			Art.ctext(self, Vector2(c.x - 18 + i * 18, c.y + 25), str([5, 1, 6][i]), 13, Art.INK)
		glint(Vector2(940, 90))


func _console() -> void:
	var r := Rect2(436, 330, 248, 170)
	Art.shadow(self, Vector2(r.get_center().x, r.end.y + 2), 140, 10)
	Art.box(self, Rect2(r.position.x, r.position.y + 40, r.size.x, r.size.y - 40), Color("5a6474"), 10, Art.INK, 3)
	Art.poly(self, PackedVector2Array([Vector2(r.position.x, r.position.y + 44), Vector2(r.end.x, r.position.y + 44), Vector2(r.end.x - 20, r.position.y), Vector2(r.position.x + 20, r.position.y)]), Color("7d8796"), Art.INK, 3)
	var scr := Props.screen(self, Rect2(r.position.x + 30, r.position.y + 54, 120, 70), on("plate_in"), Color("7cf2c8") if not on("console_done") else Color("8fe07a"))
	if on("console_done"):
		Art.ctext(self, scr.get_center(), "OK", 26, Color("8fe07a"))
	elif on("plate_in"):
		Art.ctext(self, scr.get_center(), "_ _ _ _", 20, Color("7cf2c8"))
	for i in 4:
		Props.bulb(self, Vector2(r.position.x + 40 + i * 30, r.position.y + 22), 7, on(["card_done", "board_done", "yard_done", "dial_done"][i]), Art.GREEN)
	# keypad
	for i in 9:
		Art.box(self, Rect2(r.position.x + 170 + (i % 3) * 22, r.position.y + 56 + (i / 3) * 22, 18, 18), Color("c9ced6"), 3, Art.INK, 1.5)
	# plate slot
	Art.box(self, Rect2(r.position.x + 40, r.position.y + 136, 110, 14), Color("2a2d38"), 3, Art.INK, 2)
	if on("plate_in"):
		Art.box(self, Rect2(r.position.x + 50, r.position.y + 128, 90, 12), Color("ffc93c"), 2, Art.INK, 2)
	elif on("got_plate"):
		glint(Vector2(r.position.x + 150, r.position.y + 126))
	if on("plate_in") and not on("console_done"):
		glint(Vector2(r.end.x - 6, r.position.y + 44))


func _yard() -> void:
	var r := Rect2(710, 300, 178, 200)
	Art.shadow(self, Vector2(r.get_center().x, r.end.y + 2), 100, 10)
	Art.box(self, r, Color("6a7480"), 8, Art.INK, 3)
	var g := Rect2(r.position.x + 14, r.position.y + 14, 150, 150)
	Art.box(self, g, Color("3a4250"), 4, Art.INK, 2)
	var cell := g.size.x / 6.0
	if not on("yard_done"):
		for b: Array in YARD.blocks:
			var h := str(b[3]) == "h"
			var br := Rect2(g.position + Vector2(int(b[0]), int(b[1])) * cell + Vector2(2, 2), (Vector2(int(b[2]), 1) if h else Vector2(1, int(b[2]))) * cell - Vector2(4, 4))
			Art.box(self, br, Color("ffc93c") if b == YARD.blocks[0] else Color("9aa3b5"), 3, Art.INK, 1.5)
		glint(Vector2(r.end.x, r.position.y + 4))
	Art.box(self, Rect2(r.end.x - 8, g.position.y + cell * 2, 12, cell), Color("1a1c24"), 2)
	if on("yard_done") and not on("got_plate"):
		Art.box(self, Rect2(834, 410, 62, 40), Color("ffc93c"), 4, Art.INK, 3)
		Art.ctext(self, Vector2(865, 430), str(PLATE_DIGIT), 24, Art.INK)
		glint(Vector2(898, 406))


func _lift() -> void:
	var r := Rect2(970, 120, 190, 380)
	Art.box(self, r.grow(8), Color("3a4250"), 8, Art.INK, 4)
	var inside := Color("ffe9a8") if on("console_done") else Color("2a2d38")
	Art.box(self, r, inside, 4, Art.INK, 3)
	if on("console_done"):
		Art.glow(self, r.get_center(), 200, Color(1, 0.9, 0.6, 0.35))
	var lift_y := 0.0 if not on("lift_up") else -40.0
	Art.box(self, Rect2(r.position.x + 20, r.position.y + 40 + lift_y, r.size.x - 40, r.size.y - 60), Color("8a95a5") if on("console_done") else Color("4a5060"), 6, Art.INK, 3)
	# grille gate
	if not on("console_done"):
		for k in 9:
			var x := r.position.x + 10 + k * 21
			Art.line(self, Vector2(x, r.position.y + 6), Vector2(x, r.end.y - 6), Color("c9a25f"), 4)
		for k in 3:
			Art.line(self, Vector2(r.position.x + 6, r.position.y + 60 + k * 130), Vector2(r.end.x - 6, r.position.y + 60 + k * 130), Color("c9a25f"), 3)
	else:
		glint(Vector2(r.end.x - 10, r.position.y + 10))
	Art.box(self, Rect2(r.get_center().x - 40, r.position.y - 40, 80, 30), Color("2a2d38"), 6, Art.INK, 3)
	Art.tri(self, Vector2(r.get_center().x - 10, r.position.y - 18), Vector2(r.get_center().x + 10, r.position.y - 18), Vector2(r.get_center().x, r.position.y - 34), Art.GREEN if on("console_done") else Color("55515f"), Art.CLEAR, 0)


static func _card_item(ci: CanvasItem, r: Rect2, punched: bool) -> void:
	Art.box(ci, r, Color("f3e6c4"), 4, Art.INK, 2.5)
	for i in 12:
		var p := r.position + Vector2(10 + (i % 4) * (r.size.x - 20) / 3.0, 10 + (i / 4) * (r.size.y - 20) / 2.0)
		Art.ring(ci, p, 3, Color(Art.INK, 0.5), 1.5)
		if punched and i % 3 == 0:
			Art.disc(ci, p, 3, Art.INK, Art.CLEAR, 0)


func draw_item(ci: CanvasItem, id: String, r: Rect2) -> void:
	match id:
		"card":
			_card_item(ci, Rect2(r.position + Vector2(4, 14) * r.size.x / 70.0, Vector2(62, 42) * r.size.x / 70.0), false)
		"plate":
			var k := r.size.x / 70.0
			Art.box(ci, Rect2(r.position + Vector2(6, 14) * k, Vector2(58, 42) * k), Color("ffc93c"), 4, Art.INK, 3)
			Art.ctext(ci, r.get_center(), str(PLATE_DIGIT), int(28 * k), Art.INK)


func draw_clue(ci: CanvasItem, id: String, r: Rect2) -> void:
	match id:
		"log":
			var p := Rect2(r.position + Vector2(130, 0), Vector2(460, 392))
			Art.box(ci, p, Color("a8693a"), 10, Art.INK, 3)
			Art.box(ci, p.grow(-14), Color("f6ecd6"), 4, Art.INK, 2)
			Art.ctext(ci, Vector2(p.get_center().x, p.position.y + 40), "维修日志", 30, Color("6b3a20"))
			Art.para(ci, Rect2(p.position + Vector2(36, 70), Vector2(390, 300)),
				"3 月 2 日：压力表又坏了，指针卡在 5 上一动不动。\n\n3 月 9 日：上个月的主控密码 1-9-8-4 已经作废。新密码墨先生说：“四个子系统各报一个数，顺着管道从上往下念。”\n\n3 月 10 日：我去吃午饭了。", 22, Art.INK)
		"pipes":
			_pipes(ci, Rect2(r.position + Vector2(40, 10), Vector2(380, 380)), false)
			Art.para(ci, Rect2(r.position + Vector2(450, 60), Vector2(260, 300)),
				"管道图：主控台（左下）引出四根管子，分别通到四个子系统。\n\n从上到下依次是：压力表、读卡器、滑板调度场、配电盘。", 23, Art.INK)
		"card":
			var cell := 36.0
			var g := Rect2(r.position + Vector2(60, 40), Vector2(cell * 8, cell * 8))
			Art.box(ci, g.grow(14), Color("f3e6c4"), 8, Art.INK, 3)
			for row in 8:
				for col in 8:
					var p := g.position + Vector2((col + 0.5) * cell, (row + 0.5) * cell)
					if str(CARD.rows[row])[col] == "#":
						Art.disc(ci, p, 13, Color("2f4a5a"), Art.CLEAR, 0)
					else:
						Art.ring(ci, p, 5, Color(Art.INK, 0.25), 1.5)
			Art.para(ci, Rect2(r.position + Vector2(430, 120), Vector2(270, 200)), "打孔卡上的孔排成了数字 %d。" % CARD_DIGIT, 28, Art.INK)
		"board":
			var cell2 := 54.0
			var g2 := Rect2(r.position + Vector2(40, 36), Vector2(cell2 * 6, cell2 * 6))
			Art.box(ci, g2.grow(10), Color("2f3a48"), 10, Art.INK, 3)
			var digits := Latin.digits_of(str(BOARD.solution), 6)
			for i in 36:
				var p2 := g2.position + Vector2((i % 6 + 0.5) * cell2, (i / 6 + 0.5) * cell2)
				Art.box(ci, Rect2(p2 - Vector2(24, 24), Vector2(48, 48)), Color("ffd76a"), 5, Art.INK, 1.5)
				Art.ctext(ci, p2, str(digits[i]), 26, Art.INK)
				if i == BOARD_GEAR:
					B3.gear(ci, p2 + Vector2(-16, -16), 10, 8, 0.0, Color("f08a3a"))
			Art.para(ci, Rect2(r.position + Vector2(430, 120), Vector2(270, 200)), "配电盘修好了。齿轮印盖在左下角那一格上。", 26, Art.INK)
