extends "res://scripts/room_kit.gd"
## Room 20 - the map room (chapter four: ages 15 and up).
## Sea chart (number-jump maze, 18 jumps) -> the treasure island is a button, the globe
## opens -> brass compass.
## Model city (5 x 5 skyscrapers, 9 edge clues) -> the tower heights of every street.
## Explorers' board (4 x 4 logic grid) -> the drawer under it opens: 墨's note says to walk
## the street of the 北极星号 captain in the direction he sailed and read the towers.
## The captain is 苏铭, who sailed to the SOUTHERN rainforest (the ship's name misleads), his
## street runs left-right on the model - and the compass put on the model shows that north
## is the model's RIGHT side, so "south" means reading the street from right to left:
## 2-5-1-4-3 opens the door.

const JumpMaze = preload("res://scripts/puzzles/jump_maze.gd")
const Latin = preload("res://scripts/puzzles/latin.gd")
const LogicGrid = preload("res://scripts/puzzles/logic_grid.gd")

const CHART := {"title": "群岛海图", "min_steps": 18, "start": [0, 4],
	"help": "船停在港口。岛上的数字是这一跳要走的格数，只能横着或竖着跳。跳到宝岛上！",
	"grid": [[5, 5, 4, 4, 4, 2, 5], [4, 3, 4, 5, 5, 3, 5], [2, 5, 0, 4, 3, 4, 4], [5, 4, 3, 5, 5, 2, 2],
		[3, 3, 3, 5, 4, 5, 3], [4, 2, 1, 3, 4, 2, 1], [1, 1, 2, 5, 3, 1, 2]]}
const CITY := {"n": 5, "variant": "skyscraper", "title": "模型城市",
	"help": "每条街上的塔 1 到 5 层各一座。边上的数字：从那边望去能看见几座塔",
	"givens": ".........................", "solution": "2143512543341524532153214",
	"sky": {"top": [4, 0, 0, 0, 1], "bottom": [0, 2, 3, 3, 0], "left": [3, 3, 3, 0, 0], "right": [0, 3, 0, 0, 0]}}
const EXPLORERS := {"title": "四位探险家", "help": "按出发的先后把表格填好。点格子换内容，点线索可以划掉它",
	"positions": ["第1个", "第2个", "第3个", "第4个"],
	"cats": [{"name": "探险家", "values": ["高远", "苏铭", "白帆", "林海"]},
		{"name": "目的地", "values": ["北方冰原", "南方雨林", "西方荒漠", "东方群岛"]},
		{"name": "船", "values": ["信天翁号", "北极星号", "风暴号", "珊瑚号"]},
		{"name": "伙伴", "values": ["乌龟", "鹦鹉", "黑猫", "猎犬"]}],
	"clues": [
		{"text": "北极星号紧接在风暴号的前一个出发。", "type": "left", "a": "北极星号", "b": "风暴号"},
		{"text": "林海比苏铭晚两个出发。", "type": "gap", "a": "林海", "b": "苏铭", "k": 2},
		{"text": "鹦鹉跟着北极星号出海。", "type": "same", "a": "鹦鹉", "b": "北极星号"},
		{"text": "白帆没有去东方群岛。", "type": "not_same", "a": "白帆", "b": "东方群岛"},
		{"text": "带乌龟的人比去西方荒漠的人先出发。", "type": "before", "a": "乌龟", "b": "西方荒漠"},
		{"text": "猎犬在珊瑚号上。", "type": "same", "a": "珊瑚号", "b": "猎犬"},
		{"text": "去南方雨林的人和带黑猫的人，出发顺序紧挨着。", "type": "next", "a": "南方雨林", "b": "黑猫"},
		{"text": "高远坐的是信天翁号。", "type": "same", "a": "高远", "b": "信天翁号"},
		{"text": "带猎犬的人和带乌龟的人，出发顺序不挨着。", "type": "not_next", "a": "猎犬", "b": "乌龟"},
		{"text": "去南方雨林的人比去东方群岛的人先出发。", "type": "before", "a": "南方雨林", "b": "东方群岛"},
		{"text": "黑猫在风暴号上。", "type": "same", "a": "风暴号", "b": "黑猫"}],
	"solution": [["高远", "苏铭", "白帆", "林海"], ["北方冰原", "南方雨林", "西方荒漠", "东方群岛"],
		["信天翁号", "北极星号", "风暴号", "珊瑚号"], ["乌龟", "鹦鹉", "黑猫", "猎犬"]]}
## Street signs on the model: [name, "row" or "col", index] (rows top to bottom, columns left to right).
const STREETS := [["林海路", "row", 0], ["苏铭路", "row", 2], ["高远路", "col", 1], ["白帆路", "col", 3]]
## Where the compass needle's north points on the model (as drawn in the notebook): the right.
const NORTH := Vector2i(1, 0)
const DOOR_CODE := [2, 5, 1, 4, 3]
const DESTINATION_DIRS := {"北方冰原": "N", "南方雨林": "S", "西方荒漠": "W", "东方群岛": "E"}


func room_items() -> Dictionary:
	return {"compass": {"name": "黄铜罗盘", "desc": "沉甸甸的黄铜罗盘，指针总是指着北方。"}}


func room_clues() -> Dictionary:
	return {"city": "模型城市", "note": "墨先生的批注"}


func intro() -> String:
	return "这是墨先生的地图室。墙上挂满了海图，桌上摆着一座小小的模型城市。门上的锁要五位数——墨先生肯定又把它藏在地图里了。"


func setup() -> void:
	animated = true
	add_spot("chart", Rect2(132, 52, 306, 238))
	add_spot("board", Rect2(462, 62, 246, 210))
	add_spot("worldmap", Rect2(868, 66, 170, 150))
	add_spot("shelf", Rect2(738, 92, 108, 390))
	add_spot("globe", Rect2(866, 262, 128, 238))
	add_spot("city", Rect2(282, 322, 432, 190))
	add_spot("rug", Rect2(360, 540, 560, 96))
	add_spot("lamp", Rect2(140, 300, 110, 210))
	add_spot("door", Rect2(1062, 160, 108, 340))


func on_tap(id: String) -> void:
	match id:
		"chart":
			if on("chart_done"):
				say("海图上，红线从港口一路跳到了宝岛。")
			else:
				open_puzzle("res://scripts/puzzles/jump_maze.gd", CHART, func() -> void:
					turn_on("chart_done")
					sfx("open")
					give("compass")
					say("船一到宝岛，海图后面“咔嗒”一声——地球仪裂开了一条缝，里面滚出一个【黄铜罗盘】！", "wow"))
		"board":
			if on("board_done"):
				show_clue("note")
			else:
				open_puzzle("res://scripts/puzzles/logic_grid.gd", EXPLORERS, func() -> void:
					turn_on("board_done")
					sfx("open")
					say("软木板下面弹出一个小抽屉，里面夹着一张纸条。点一下软木板看看。", "happy"))
		"city":
			if on("city_done"):
				show_clue("city")
			else:
				open_puzzle("res://scripts/puzzles/latin.gd", CITY, func() -> void:
					turn_on("city_done")
					say("模型城市的塔楼都摆回去了！每座塔有几层，都记到线索本里了。", "happy"))
		"globe":
			if on("chart_done"):
				say("地球仪已经空了。转起来呼呼响。")
			else:
				say("地球仪上有一条细细的缝，却怎么也掰不开。好像和墙上的海图连着一根细绳。", "think")
		"worldmap":
			say("一张世界地图，上面好多岛屿都没有名字，只画着问号。墨先生在角落写着：“地图上没有的地方，才最值得去。”")
		"shelf":
			say("书架上全是探险日志。翻了几本：冰原、雨林、荒漠、群岛……四个人，四次远航。")
		"rug":
			say("地毯上织着一朵大大的罗盘玫瑰。不过织出来的罗盘可不会自己转——真正的北方要问真正的罗盘。", "think")
		"lamp":
			say("一盏绿罩子的台灯。墨先生说：好的地图要在夜里读，因为白天大家都忙着走路。")
		"door":
			if not on("door_open"):
				lock(DOOR_CODE, "五位数的门锁", _on_door, "五个转轮，五座塔")


func _on_door() -> void:
	turn_on("door_open")
	sfx("unlock")
	say("咔嗒——门开了！原来北极星号是往南开的，墨先生真会捉弄人。", "happy")
	escape()


func on_use(item: String, id: String) -> bool:
	if item == "compass" and id == "city":
		drop("compass")
		turn_on("compass_on")
		sfx("use")
		say("把罗盘放到模型城市的角上……咦？指针指向北方，可北方竟然在模型的右边！", "wow")
		show_clue("city")
		return true
	if item == "compass" and id in ["rug", "chart", "globe"]:
		say("罗盘的指针稳稳地指着同一个方向。放在这里没什么用，也许该放到需要分清东南西北的地方。", "think")
		return true
	return false


func hints() -> Array:
	return [
		{"done": on("chart_done"), "spot": "chart", "puzzle": "jump_maze", "auto": true, "tips": [
			"地球仪和墙上的海图连着一根细绳。海图上那些带数字的小岛，好像不是随便画的。",
			"数字是这一跳必须走的格数。从港口往前试很容易迷路，不如从宝岛倒着想：哪几个岛能一步跳到宝岛？",
			"第一跳往上 3 格，接着往右 4 格、往下 5 格……一共 18 跳。实在跳不过去，就再点一次灯泡让咕咕演示。"]},
		{"done": on("city_done"), "spot": "city", "puzzle": "latin", "auto": true, "tips": [
			"桌上的模型城市少了塔楼。边上的数字是从那个方向望过去，能看见几座塔——高的会挡住后面矮的。",
			"看到“1”，紧挨着它的一定是最高的 5 层塔；看到“4”，说明从那边看过去塔几乎是一座比一座高。先填这些。",
			"从上往下五条街：2 1 4 3 5 / 1 2 5 4 3 / 3 4 1 5 2 / 4 5 3 2 1 / 5 3 2 1 4。"]},
		{"done": on("board_done"), "spot": "board", "puzzle": "logic_grid", "auto": true, "tips": [
			"软木板上钉着四位探险家的照片和十一条线索。先找最“硬”的线索：谁坐什么船、谁带什么伙伴。",
			"“林海比苏铭晚两个出发”只有两种可能：苏铭第 1、林海第 3，或者苏铭第 2、林海第 4。再结合北极星号和风暴号的顺序试一试。",
			"出发顺序：高远（北方冰原，信天翁号，乌龟）、苏铭（南方雨林，北极星号，鹦鹉）、白帆（西方荒漠，风暴号，黑猫）、林海（东方群岛，珊瑚号，猎犬）。"]},
		{"done": clues.has("note"), "spot": "board", "tips": ["软木板下面的小抽屉打开了，点一下软木板看看纸条。"]},
		{"done": on("compass_on"), "spot": "city", "tips": [
			"纸条说要“朝他远航的方向走”。可是模型上的街，哪条是南北向、哪条是东西向？",
			"模型上没有标方向，地毯上织的罗盘也只是装饰。把真正的罗盘放到模型城市上：先点右边格子里的罗盘，再点模型。"]},
		{"done": on("door_open"), "spot": "door", "puzzle": "code_lock", "auto": true, "tips": [
			"三件事凑在一起：北极星号的船长是谁、他去了哪个方向、他的街在模型上的哪里。",
			"北极星号的船长是苏铭，他去的是南方雨林——往南走。苏铭路是模型中间那一横行；罗盘的北指向模型右边，所以往南就是从右往左走。",
			"苏铭路从左到右是 3 4 1 5 2，从右往左读：2、5、1、4、3。"]},
	]


func walkthrough() -> Array:
	return [
		["tap", "globe"], ["tap", "chart"], ["solve"],
		["tap", "city"], ["solve"], ["tap", "city"],
		["tap", "board"], ["solve"], ["tap", "board"],
		["use", "compass", "city"],
		["tap", "door"], ["solve"],
	]


## The door code follows from the logic grid, the street signs, the compass and the city.
static func selftest() -> Array:
	var errors: Array = []
	for line in JumpMaze.check_params(CHART):
		errors.append("room20 chart: " + line)
	for line in Latin.check_params(CITY):
		errors.append("room20 city: " + line)
	for line in LogicGrid.check_params(EXPLORERS):
		errors.append("room20 explorers: " + line)
	# who captained the 北极星号, and where did he go?
	var sol: Array = EXPLORERS.solution
	var place: int = sol[2].find("北极星号")
	var captain: String = sol[0][place]
	var dir: String = DESTINATION_DIRS[sol[1][place]]
	var street: Array = []
	for s: Array in STREETS:
		if s[0] == captain + "路":
			street = s
	if street.is_empty():
		errors.append("room20: no street is named after %s" % captain)
		return errors
	# the compass turns the model: which screen direction is the destination?
	var dirs := {"N": NORTH, "E": Vector2i(-NORTH.y, NORTH.x), "S": -NORTH, "W": Vector2i(NORTH.y, -NORTH.x)}
	var walk: Vector2i = dirs[dir]
	var heights: Array = []
	var digits := str(CITY.solution)
	for k in 5:
		var cell := Vector2i(k, int(street[2])) if street[1] == "row" else Vector2i(int(street[2]), k)
		heights.append(int(digits[cell.y * 5 + cell.x]))
	var along := Vector2i(1, 0) if street[1] == "row" else Vector2i(0, 1)
	if walk == along:
		pass
	elif walk == -along:
		heights.reverse()
	else:
		errors.append("room20: %s's street does not run towards %s" % [captain, dir])
	if heights != DOOR_CODE:
		errors.append("room20: walking the street gives %s, the door code is %s" % [str(heights), str(DOOR_CODE)])
	# reading it the naive way (north = up, or left to right) must give something else
	var naive: Array = heights.duplicate()
	naive.reverse()
	if naive == DOOR_CODE:
		errors.append("room20: the street reads the same both ways")
	return errors


# --------------------------------------------------------------------- drawing

func draw_room() -> void:
	backdrop("wood", Color("4a3226"), "carpet", Color("27405e"), 500.0, 20)
	_compass_rug(Vector2(640, 590))
	_sea_chart(self, Rect2(140, 60, 290, 222), false)
	glint(Vector2(420, 66), not on("chart_done"))
	_board()
	_world_map()
	Props.shelf(self, Rect2(742, 96, 100, 380), Color("6b4526"), 20, 4)
	_globe()
	_lamp()
	_city_table()
	Props.door(self, Rect2(1072, 170, 96, 320), on("door_open"), Color("3f6b52"), "wood")


func _compass_rug(c: Vector2) -> void:
	Art.oval(self, c, 260, 62, Color("8a2f3a"), Art.INK, 3)
	Art.oval(self, c, 230, 52, Color("a8414c"), Color("e8c48a"), 4)
	for i in 8:
		var a := TAU * i / 8.0
		var long := 1.0 if i % 2 == 0 else 0.6
		var tip := c + Vector2(cos(a) * 200.0 * long, sin(a) * 46.0 * long)
		var side := Vector2(-sin(a), cos(a) * 0.23) * 16.0
		Art.poly(self, PackedVector2Array([c + side, tip, c - side]), Color("e8c48a") if i % 2 == 0 else Color("f5e2b8"), Art.INK, 2)
	Art.oval(self, c, 18, 6, Art.GOLD, Art.INK, 2)


## The archipelago chart (also drawn small in no clue; the puzzle has its own board).
func _sea_chart(ci: CanvasItem, r: Rect2, _big: bool) -> void:
	Art.box(ci, r.grow(8), Color("7a4a2a"), 8, Art.INK, 3)
	Art.box(ci, r, Color("e9d3a2"), 4, Art.INK, 2)
	var g: Array = CHART.grid
	var cell := Vector2((r.size.x - 20) / 7.0, (r.size.y - 20) / 7.0)
	var o := r.position + Vector2(10, 10)
	for y in 7:
		for x in 7:
			var c := o + Vector2((x + 0.5) * cell.x, (y + 0.5) * cell.y)
			if int(g[y][x]) == 0:
				Art.line(ci, c + Vector2(-8, -8), c + Vector2(8, 8), Art.RED, 4)
				Art.line(ci, c + Vector2(8, -8), c + Vector2(-8, 8), Art.RED, 4)
			else:
				var rr := 7.0 + Art.rnd(x * 7 + y) * 4.0
				Art.oval(ci, c, rr + 3, rr, Color("9bbf7a"), Color("6b8a4a"), 1.5)
	var s: Array = CHART.start
	var sp := o + Vector2((float(s[0]) + 0.5) * cell.x, (float(s[1]) + 0.5) * cell.y)
	Art.tri(ci, sp + Vector2(-8, 6), sp + Vector2(8, 6), sp + Vector2(0, -10), Color("c0392b"), Art.INK, 1.5)
	if on("chart_done"):
		var pts := PackedVector2Array([sp])
		for p: Array in JumpMaze.shortest(CHART.grid, CHART.start):
			pts.append(o + Vector2((float(p[0]) + 0.5) * cell.x, (float(p[1]) + 0.5) * cell.y))
		ci.draw_polyline(pts, Color(Art.RED, 0.7), 2.5, true)
	# compass rose drawn on the chart
	Art.disc(ci, r.end - Vector2(20, 20), 12, Color("f5e2b8"), Art.INK, 1.5)
	Art.tri(ci, r.end - Vector2(20, 34), r.end - Vector2(25, 20), r.end - Vector2(15, 20), Art.RED, Art.CLEAR, 0)


func _board() -> void:
	var r := Rect2(470, 70, 230, 170)
	Art.box(self, r.grow(6), Color("7a4a2a"), 6, Art.INK, 3)
	Art.box(self, r, Color("c79a62"), 4, Art.INK, 2)
	Art.dots(self, r.grow(-4), Color("b0844e"), 18, 1.5)
	var names := ["高远", "苏铭", "白帆", "林海"]
	var cols := [Color("4d8fe8"), Color("5cc46b"), Color("ff9f43"), Color("8a6fd6")]
	var pins: Array = []
	for i in 4:
		var c := r.position + Vector2(36 + i * 53, 62 + (i % 2) * 34)
		draw_set_transform(c, -0.08 + 0.05 * i, Vector2.ONE)
		Art.box(self, Rect2(-22, -28, 44, 56), Art.WHITE, 2, Art.INK, 2)
		Art.disc(self, Vector2(0, -8), 10, Color("ffd9b0"), Art.INK, 1.5)
		Art.box(self, Rect2(-14, 4, 28, 14), cols[i], 4, Art.INK, 1.5)
		Art.ctext(self, Vector2(0, 22), names[i], 12, Art.INK)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		Art.disc(self, c + Vector2(0, -28), 4, Art.RED, Art.INK, 1.5)
		pins.append(c + Vector2(0, -28))
	for i in 3:
		Art.line(self, pins[i], pins[i + 1], Color(Art.RED, 0.8), 2)
	for k in 3:
		Props.paper(self, r.position + Vector2(40 + k * 70, 148), Vector2(56, 30), -0.1 + k * 0.1, Color("fffaf0"))
	# the little drawer under the board
	var d := Rect2(r.position.x + 70, r.end.y + 8, 90, 26)
	if on("board_done"):
		Art.box(self, Rect2(d.position.x - 4, d.position.y + 8, d.size.x + 8, 26), Color("8a5529"), 4, Art.INK, 2)
		if not clues.has("note"):
			Props.paper(self, d.get_center() + Vector2(0, 12), Vector2(60, 18), 0.05)
			glint(d.end + Vector2(6, 2))
	else:
		Art.box(self, d, Color("8a5529"), 4, Art.INK, 2)
		Art.disc(self, d.get_center(), 4, Art.GOLD, Art.INK, 1.5)
	glint(r.position + Vector2(r.size.x - 8, 8), not on("board_done"))


func _world_map() -> void:
	var r := Rect2(876, 74, 156, 132)
	Art.box(self, r.grow(6), Color("7a4a2a"), 6, Art.INK, 3)
	Art.box(self, r, Color("a9cde0"), 2, Art.INK, 2)
	for blob in [[Vector2(36, 40), 22.0], [Vector2(96, 30), 16.0], [Vector2(110, 86), 26.0], [Vector2(46, 98), 14.0]]:
		Art.oval(self, r.position + blob[0], blob[1] * 1.3, blob[1], Color("d9c48a"), Color("8a7a4a"), 1.5)
	for q in [Vector2(70, 64), Vector2(132, 54), Vector2(20, 70)]:
		Art.ctext(self, r.position + q, "?", 16, Color("5a4a3a"))


func _globe() -> void:
	var c := Vector2(930, 350)
	Art.shadow(self, Vector2(930, 498), 52, 9)
	Art.box(self, Rect2(900, 482, 60, 14), Color("8a5529"), 4, Art.INK, 2.5)
	Art.line(self, Vector2(930, 482), Vector2(930, 420), Color("c9a25f"), 8)
	Art.line(self, Vector2(930, 482), Vector2(930, 420), Art.INK, 2)
	Art.arc(self, c, 66, -PI * 0.75, PI * 0.75, Color("c9a25f"), 7)
	if on("chart_done"):
		# the top half is lifted open like a lid
		Art.disc(self, c + Vector2(0, 8), 50, Color("2e6aa8"), Art.INK, 3)
		Art.box(self, Rect2(c.x - 42, c.y - 4, 84, 18), Color("1a2a40"), 6, Art.INK, 2)
		draw_set_transform(c + Vector2(-20, -40), -0.6, Vector2.ONE)
		Art.arc(self, Vector2.ZERO, 50, PI, TAU, Art.INK, 4)
		Art.poly(self, Art.oval_pts(Vector2(0, -16), 50, 26, 24), Color("3f80c0"), Art.INK, 2.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		Art.disc(self, c, 54, Color("3f80c0"), Art.INK, 3)
		for blob in [[Vector2(-18, -14), 18.0], [Vector2(16, 10), 14.0], [Vector2(-6, 26), 9.0], [Vector2(22, -26), 8.0]]:
			Art.oval(self, c + blob[0], blob[1] * 1.2, blob[1], Color("6fb85a"), Color("3f7a3a"), 1.5)
		Art.line(self, c + Vector2(-54, 0), c + Vector2(54, 0), Color(Art.INK, 0.5), 2)


func _lamp() -> void:
	Props.table(self, Rect2(150, 400, 92, 100), Color("6b4526"))
	Art.glow(self, Vector2(196, 360), 110, Color(1, 0.95, 0.6, 0.32))
	Art.box(self, Rect2(180, 386, 32, 14), Color("c9a25f"), 5, Art.INK, 2)
	Art.line(self, Vector2(196, 386), Vector2(196, 352), Art.INK, 4)
	Art.poly(self, PackedVector2Array([Vector2(160, 356), Vector2(232, 356), Vector2(220, 318), Vector2(172, 318)]), Color("3f9a6a"), Art.INK, 3)


func _city_table() -> void:
	Props.table(self, Rect2(286, 432, 424, 76), Color("8a5529"))
	var board := Rect2(320, 344, 356, 92)
	Art.box(self, Rect2(board.position.x - 6, board.end.y - 6, board.size.x + 12, 14), Color("5a3a24"), 4, Art.INK, 2)
	Art.box(self, board, Color("cfd8c0"), 6, Art.INK, 2.5)
	# a slanted view: five rows of plots, the towers standing on them once solved
	var digits := str(CITY.solution)
	for y in 5:
		for x in 5:
			var p := Vector2(board.position.x + 34 + x * 66 + y * 6, board.position.y + 16 + y * 16)
			Art.box(self, Rect2(p - Vector2(12, 4), Vector2(24, 8)), Color("aab89a"), 2, Color(Art.INK, 0.5), 1)
			if on("city_done"):
				var h := int(digits[y * 5 + x])
				var tower := Rect2(p.x - 8, p.y - 4 - h * 9, 16, h * 9 + 2)
				Art.box(self, tower, Color("e8d9b8").darkened(0.06 * y), 2, Art.INK, 1.5)
				Art.tri(self, Vector2(p.x - 9, tower.position.y), Vector2(p.x + 9, tower.position.y), Vector2(p.x, tower.position.y - 7), Color("c0392b"), Art.INK, 1.2)
	if on("compass_on"):
		_compass(self, Vector2(board.end.x + 2, board.position.y + 4), 15)
	# tiny sextant decoration
	Art.arc(self, Vector2(300, 440), 22, PI * 1.1, PI * 1.6, Color("c9a25f"), 4)
	glint(Vector2(board.end.x - 6, board.position.y - 4), not on("city_done"))


## A brass compass; its needle's north points along NORTH on the model (to the right).
static func _compass(ci: CanvasItem, c: Vector2, rad: float, needle := true) -> void:
	Art.disc(ci, c, rad, Color("e8c48a"), Art.INK, 2.5)
	Art.disc(ci, c, rad * 0.8, Color("fff4dc"), Color("c9a25f"), 1.5)
	if needle:
		var n := Vector2(NORTH.x, NORTH.y)
		var side := Vector2(-n.y, n.x) * rad * 0.22
		Art.tri(ci, c + n * rad * 0.72, c + side, c - side, Art.RED, Art.INK, 1.2)
		Art.tri(ci, c - n * rad * 0.72, c + side, c - side, Color("5a6070"), Art.INK, 1.2)
	Art.disc(ci, c, rad * 0.12, Art.INK, Art.CLEAR, 0)


func draw_item(ci: CanvasItem, id: String, r: Rect2) -> void:
	if id == "compass":
		_compass(ci, r.get_center(), r.size.x * 0.4, false)
		Art.tri(ci, r.get_center() + Vector2(0, -r.size.x * 0.3), r.get_center() + Vector2(-5, 0), r.get_center() + Vector2(5, 0), Art.RED, Art.INK, 1.2)
		Art.tri(ci, r.get_center() + Vector2(0, r.size.x * 0.3), r.get_center() + Vector2(-5, 0), r.get_center() + Vector2(5, 0), Color("5a6070"), Art.INK, 1.2)


func draw_clue(ci: CanvasItem, id: String, r: Rect2) -> void:
	match id:
		"city":
			var page := Rect2(r.position + Vector2(40, 0), Vector2(640, 396))
			Art.box(ci, page, Color("f3ead2"), 10, Art.INK, 3, 6)
			Art.text(ci, page.position + Vector2(24, 30), "模型城市（从上往下看）", 24, Color("6b5f7a"))
			var cell := 50.0
			var grid := Rect2(page.position.x + 160, page.position.y + 64, cell * 5, cell * 5)
			Art.box(ci, grid.grow(6), Color("cfd8c0"), 6, Art.INK, 2)
			var digits := str(CITY.solution)
			for y in 5:
				for x in 5:
					var cr := Rect2(grid.position + Vector2(x, y) * cell, Vector2(cell, cell)).grow(-4)
					Art.box(ci, cr, Color("e8d9b8"), 6, Color(Art.INK, 0.6), 2)
					Art.ctext(ci, cr.get_center(), digits[y * 5 + x], 28, Art.INK)
			# street signs
			for s: Array in STREETS:
				if s[1] == "row":
					var y2 := grid.position.y + (float(s[2]) + 0.5) * cell
					Art.box(ci, Rect2(grid.position.x - 112, y2 - 15, 96, 30), Color("3f6b52"), 6, Art.INK, 2)
					Art.ctext(ci, Vector2(grid.position.x - 64, y2), s[0], 20, Art.CREAM)
					Art.line(ci, Vector2(grid.position.x - 16, y2), Vector2(grid.position.x - 6, y2), Art.INK, 3)
				else:
					var x2 := grid.position.x + (float(s[2]) + 0.5) * cell
					Art.box(ci, Rect2(x2 - 48, grid.end.y + 12, 96, 30), Color("3f6b52"), 6, Art.INK, 2)
					Art.ctext(ci, Vector2(x2, grid.end.y + 27), s[0], 20, Art.CREAM)
			Art.para(ci, Rect2(grid.end.x + 26, grid.position.y, 170, 120), "数字是塔楼的层数。绿牌子是路名。", 20, Color("6b5f7a"))
			if clues.has("city") and on("compass_on"):
				_compass(ci, Vector2(grid.end.x + 100, grid.end.y - 60), 46)
				Art.ctext(ci, Vector2(grid.end.x + 100, grid.end.y + 4), "罗盘：红针指北", 20, Art.RED.darkened(0.2))
			else:
				Art.disc(ci, Vector2(grid.end.x + 100, grid.end.y - 60), 46, Color(Art.INK, 0.06), Color(Art.INK, 0.25), 2)
				Art.ctext(ci, Vector2(grid.end.x + 100, grid.end.y - 60), "北在哪儿？", 18, Color(Art.INK, 0.4))
		"note":
			var p := Rect2(r.position + Vector2(90, 20), Vector2(540, 340))
			Art.box(ci, p, Color("fffaf0"), 8, Art.INK, 3, 8)
			Art.para(ci, Rect2(p.position + Vector2(40, 40), Vector2(460, 220)),
				"门的密码藏在模型城里。\n找到北极星号船长的那条路，\n朝他远航的方向走一遍，\n把路过的塔楼层数依次记下来。", 30, Art.INK)
			Art.text(ci, p.position + Vector2(380, 290), "——墨", 28, Color("7a6a8c"))
