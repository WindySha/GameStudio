extends "res://scripts/room_kit.gd"
## Room 11 - the old library (chapter two, its hardest room before the finale).
## Coat -> library card -> the card catalogue opens -> the reading register (logic grid:
## four seats, readers, books, card colours).
## Book carts (sokoban, 3 carts) -> a hatch in the floor -> magnifier -> the globe's tiny
## engraving: 13 coordinates. The 5 x 5 character grid carved over the fireplace turns them
## into "依次读出蓝卡红卡黄卡的座位". The register says: blue card seat 3, red card seat 1,
## yellow card seat 4 -> the lock behind the secret bookcase opens with 3-1-4.

const Sokoban = preload("res://scripts/puzzles/sokoban.gd")
const LogicGrid = preload("res://scripts/puzzles/logic_grid.gd")
const CodeLock = preload("res://scripts/puzzles/code_lock.gd")

const CARTS := {"title": "把书车推回车位", "min_pushes": 12, "map": [
	"########",
	"#      #",
	"#. ##$ #",
	"# @$ $.#",
	"#    # #",
	"#   .  #",
	"########"], "solution": "DRRULDDRRRUULLRRUULDULLLDDDLDRRURURLLLDLU",
	"help": "咕咕一次只能推一辆书车，不能拉。把三辆书车都推到有标记的车位上"}
const SEATS := ["1 号座", "2 号座", "3 号座", "4 号座"]
const REGISTER := {"title": "阅览室登记簿", "positions": SEATS,
	"help": "四位读者坐成一排。点格子换内容，全部填好再按“检查”",
	"cats": [{"name": "读者", "values": ["阿书", "小舟", "青禾", "大川"]},
		{"name": "借的书", "values": ["诗集", "地图册", "菜谱", "星图"]},
		{"name": "借书证", "values": ["红卡", "黄卡", "绿卡", "蓝卡"]}],
	"clues": [
		{"text": "借星图的人，紧挨在借诗集的人左边。", "type": "left", "a": "星图", "b": "诗集"},
		{"text": "小舟坐在最边上。", "type": "ends", "a": "小舟"},
		{"text": "拿红卡的人借的是菜谱。", "type": "same", "a": "红卡", "b": "菜谱"},
		{"text": "青禾紧挨在阿书的左边。", "type": "left", "a": "青禾", "b": "阿书"},
		{"text": "阿书拿的不是蓝卡。", "type": "not_same", "a": "蓝卡", "b": "阿书"},
		{"text": "大川在拿绿卡的人右边，不一定挨着。", "type": "before", "a": "绿卡", "b": "大川"},
		{"text": "借地图册的人也坐在最边上。", "type": "ends", "a": "地图册"},
		{"text": "拿黄卡的人紧挨着借诗集的人。", "type": "next", "a": "黄卡", "b": "诗集"},
		{"text": "拿红卡的人紧挨在拿绿卡的人左边。", "type": "left", "a": "红卡", "b": "绿卡"}],
	"solution": [["青禾", "阿书", "大川", "小舟"], ["菜谱", "星图", "诗集", "地图册"], ["红卡", "绿卡", "蓝卡", "黄卡"]]}
## The character grid over the fireplace (columns A-E, rows 1-5) and the globe's coordinates.
const GRID := ["出茶依的猫", "水灯花黄雨", "风位星座次", "卡月读窗火", "蓝山书门红"]
const COORDS := ["C1", "E3", "C4", "A1", "A5", "A4", "E5", "A4", "D2", "A4", "D1", "D3", "B3"]
const MESSAGE := "依次读出蓝卡红卡黄卡的座位"
## The message names three cards; their seats, in that order, open the bookcase.
const CARD_ORDER := ["蓝卡", "红卡", "黄卡"]
const BOOKCASE_CODE := [3, 1, 4]


func room_items() -> Dictionary:
	return {
		"card": {"name": "借书证", "desc": "一张旧借书证，背面写着：可开卡片柜。"},
		"magnifier": {"name": "放大镜", "desc": "黄铜边的放大镜，能看清很小很小的字。"},
	}


func room_clues() -> Dictionary:
	return {"grid": "壁炉上的字格", "coords": "地球仪上的小字", "seats": "阅览室座位（已填好）"}


func intro() -> String:
	return "一座落满灰尘的旧图书馆。墨先生最爱读书，他说：“书里藏着出口，可你得先学会读它。”"


func setup() -> void:
	animated = true
	add_spot("shelf", Rect2(120, 60, 210, 240))
	add_spot("catalogue", Rect2(130, 310, 180, 190))
	add_spot("coat", Rect2(330, 180, 90, 320))
	add_spot("grid", Rect2(460, 60, 240, 190))
	add_spot("fire", Rect2(450, 290, 260, 210))
	add_spot("globe", Rect2(720, 300, 140, 200))
	add_spot("ladder", Rect2(880, 60, 100, 440))
	add_spot("carts", Rect2(290, 508, 360, 100))
	add_spot("desk", Rect2(700, 530, 300, 100))
	add_spot("bookcase", Rect2(1004, 60, 166, 440))


func on_tap(id: String) -> void:
	match id:
		"shelf":
			say("书架上全是厚厚的旧书。《怎样数星星》《一百种汤》《咕咕鸟的一生》……咦，最后一本是什么？")
		"catalogue":
			if on("register_done"):
				show_clue("seats")
			elif on("drawer_open"):
				open_puzzle("res://scripts/puzzles/logic_grid.gd", REGISTER, func() -> void:
					turn_on("register_done")
					note_clue("seats")
					say("登记簿填好了！四位读者坐在哪里、借了什么、拿什么颜色的卡，全清楚了。", "happy"))
			else:
				say("一个卡片柜，几十个小抽屉都锁着。中间有一道窄缝，像是插卡用的。", "think")
		"coat":
			if on("got_card"):
				say("一件旧大衣，口袋里只剩一颗薄荷糖。")
			else:
				turn_on("got_card")
				give("card")
				say("大衣口袋里有一张【借书证】！", "happy")
		"grid":
			show_clue("grid")
		"fire":
			say("壁炉里的火噼啪作响。墨先生说过：书和火要隔开三步远。")
		"globe":
			if clues.has("coords"):
				show_clue("coords")
			else:
				say("一个旧地球仪。赤道上好像刻着一圈小小的字，太小了，看不清。", "think")
		"ladder":
			say("滑轮梯子能沿着书架滑来滑去。咕咕会飞，用不着梯子。")
		"carts":
			if on("carts_done"):
				say("三辆书车整整齐齐地停在车位上。")
			else:
				open_puzzle("res://scripts/puzzles/sokoban.gd", CARTS, func() -> void:
					turn_on("carts_done")
					give("magnifier")
					sfx("open")
					say("书车都停好了！一辆书车底下的地板翘起来，暗格里有一个【放大镜】。", "wow"))
		"desk":
			say("阅读桌上摊着一本《猫咪天文学》，正翻到“怎样在夜里数猫”。")
		"bookcase":
			if not on("found_lock"):
				turn_on("found_lock")
				say("右边这个书架有点怪：一本书抽出来，后面藏着一个三位数的密码锁！", "wow")
			lock(BOOKCASE_CODE, "书架后的密码锁", func() -> void:
				turn_on("bookcase_open")
				sfx("unlock")
				say("咔哒——整个书架像门一样转开了！后面是一条暗道。", "happy")
				escape(), "锁上刻着一行小字：先读懂书，再开书架")


## Adds a clue to the notebook without opening it.
func note_clue(id: String) -> void:
	if not clues.has(id):
		clues.append(id)
		changed()


func on_use(item: String, id: String) -> bool:
	if item == "card" and id == "catalogue":
		drop("card")
		turn_on("drawer_open")
		sfx("open")
		say("借书证插进窄缝，一个抽屉弹了出来，里面是阅览室的登记簿。点卡片柜打开它。", "happy")
		return true
	if item == "magnifier" and id == "globe":
		drop("magnifier")
		sfx("page")
		say("放大镜下，赤道上刻着一串字母加数字：C1、E3、C4……像是什么东西的坐标。", "wow")
		show_clue("coords")
		return true
	if item == "magnifier" and id == "grid":
		say("字格上的字够大，用不着放大镜。哪里的字特别小呢？", "think")
		return true
	return false


func hints() -> Array:
	return [
		{"done": on("got_card"), "spot": "coat", "tips": ["卡片柜要插一张卡。衣帽架上那件大衣的口袋里，好像鼓鼓的。"]},
		{"done": on("drawer_open"), "spot": "catalogue", "tips": ["把借书证插进卡片柜：先点借书证，再点卡片柜。"]},
		{"done": on("register_done"), "spot": "catalogue", "puzzle": "logic_grid", "auto": true, "tips": [
			"先找最确定的：小舟和借地图册的人都坐在最边上。青禾紧挨在阿书的左边，所以青禾不会在 4 号座，阿书不会在 1 号座。",
			"拿红卡的人紧挨在拿绿卡的人左边，借星图的人紧挨在借诗集的人左边。试试把青禾放在 1 号座：那青禾、阿书是 1、2 号，小舟在 4 号。",
			"1 号：青禾、菜谱、红卡；2 号：阿书、星图、绿卡；3 号：大川、诗集、蓝卡；4 号：小舟、地图册、黄卡。"]},
		{"done": on("carts_done"), "spot": "carts", "puzzle": "sokoban", "auto": true, "tips": [
			"地上的书车要推回有标记的车位。咕咕只能推不能拉——别把书车推进角落里！",
			"右边中间那辆离车位最近，往右推一下就到。左上角的车位只能从下面往上推进去哦。推错了就点“撤销”。",
			"这一关最少要推 12 次。再点一次灯泡，咕咕演示给你看。"]},
		{"done": clues.has("coords"), "spot": "globe", "tips": [
			"地球仪的赤道上刻着很小的字，眼睛看不清……",
			"用放大镜看地球仪：先点放大镜，再点地球仪。"]},
		{"done": clues.has("grid"), "spot": "grid", "tips": ["壁炉上方刻着一个 5 × 5 的字格，点开看看。"]},
		{"done": on("bookcase_open"), "spot": "bookcase", "puzzle": "code_lock", "auto": true, "tips": [
			"地球仪上的“C1”是坐标：C 是字格的第 3 列，1 是第 1 行。按顺序一个一个找出字来，就能读出一句话。",
			"读出来是：“依次读出蓝卡红卡黄卡的座位”。再看看登记簿：拿蓝卡、红卡、黄卡的人分别坐在几号座？",
			"蓝卡在 3 号座，红卡在 1 号座，黄卡在 4 号座。密码是 3、1、4。"]},
	]


func walkthrough() -> Array:
	return [
		["tap", "grid"], ["tap", "coat"], ["use", "card", "catalogue"], ["tap", "catalogue"], ["solve"],
		["tap", "carts"], ["solve"], ["use", "magnifier", "globe"],
		["tap", "bookcase"], ["solve"],
	]


static func decode() -> String:
	var out := ""
	for c: String in COORDS:
		var col := "ABCDE".find(c[0])
		var row := int(c.substr(1)) - 1
		out += str(GRID[row])[col]
	return out


static func selftest() -> Array:
	var errors: Array = []
	if decode() != MESSAGE:
		errors.append("room11: the coordinates read '%s', not '%s'" % [decode(), MESSAGE])
	var seen := {}
	for row: String in GRID:
		for ch in row:
			if seen.has(ch):
				errors.append("room11: '%s' appears twice in the grid" % ch)
			seen[ch] = true
	var code: Array = []
	for card: String in CARD_ORDER:
		if not MESSAGE.contains(card):
			errors.append("room11: the message does not name %s" % card)
		code.append(REGISTER.solution[2].find(card) + 1)
	if code != BOOKCASE_CODE:
		errors.append("room11: the cards sit at %s, the bookcase code is %s" % [str(code), str(BOOKCASE_CODE)])
	for line in Sokoban.check_params(CARTS):
		errors.append("room11 carts: " + line)
	for line in LogicGrid.check_params(REGISTER):
		errors.append("room11 register: " + line)
	return errors


# --------------------------------------------------------------------- drawing

func draw_room() -> void:
	backdrop("wood", Color("5a3a28"), "carpet", Color("2f5a4a"), 500.0, 11)
	draw_rect(Rect2(-640, -400, 2560, 450), Color(0, 0, 0, 0.18))
	Props.shelf(self, Rect2(120, 60, 210, 240), Color("6b4024"), 21)
	Props.shelf(self, Rect2(-200, 40, 300, 460), Color("6b4024"), 22, 4)
	Props.shelf(self, Rect2(720, 60, 270, 230), Color("6b4024"), 23)
	_catalogue()
	_coat()
	_fireplace()
	_grid_panel()
	_globe()
	_ladder()
	_bookcase()
	_carts()
	_desk()


func _catalogue() -> void:
	var r := Rect2(132, 312, 176, 188)
	Art.shadow(self, Vector2(r.get_center().x, r.end.y + 2), 100, 8)
	Art.box(self, r, Color("8a5529"), 6, Art.INK, 3)
	for row in 4:
		for col in 3:
			var d := Rect2(r.position.x + 10 + col * 54, r.position.y + 12 + row * 42, 48, 34)
			var open := on("drawer_open") and row == 1 and col == 1
			if open:
				Art.box(self, Rect2(d.position + Vector2(-4, 10), d.size + Vector2(8, 4)), Color("c99a60"), 4, Art.INK, 2)
				Art.box(self, Rect2(d.position + Vector2(6, 2), Vector2(36, 14)), Color("2f5a8a") if not on("register_done") else Color("3a8a5a"), 2, Art.INK, 1.5)
			else:
				Art.box(self, d, Color("a8693a"), 4, Art.INK, 2)
				Art.box(self, Rect2(d.position + Vector2(14, 6), Vector2(20, 8)), Color("fffaf0"), 2, Art.INK, 1)
				Art.disc(self, d.get_center() + Vector2(0, 8), 3, Art.GOLD, Art.INK, 1)
	if not on("drawer_open"):
		Art.box(self, Rect2(r.get_center().x - 22, r.end.y - 14, 44, 6), Art.INK, 2)
	glint(Vector2(r.end.x - 6, r.position.y + 6), on("drawer_open") and not on("register_done"))


func _coat() -> void:
	Art.line(self, Vector2(375, 500), Vector2(375, 200), Color("4a2a18"), 8)
	Art.line(self, Vector2(345, 500), Vector2(405, 500), Color("4a2a18"), 8)
	for side in [-1, 1]:
		Art.line(self, Vector2(375, 212), Vector2(375 + side * 26, 196), Color("4a2a18"), 6)
	Art.poly(self, PackedVector2Array([Vector2(350, 214), Vector2(400, 214), Vector2(414, 400), Vector2(336, 400)]), Color("7a4a6a"), Art.INK, 3)
	Art.line(self, Vector2(375, 220), Vector2(375, 396), Color("5a3050"), 3)
	Art.box(self, Rect2(384, 320, 24, 26), Color("6a3a5a"), 4, Art.INK, 2)
	if not on("got_card"):
		Art.box(self, Rect2(388, 308, 16, 16), Color("fffaf0"), 2, Art.INK, 1.5)
		glint(Vector2(412, 302))


func _fireplace() -> void:
	var r := Rect2(450, 270, 260, 230)
	Art.box(self, Rect2(r.position.x - 14, r.position.y - 16, r.size.x + 28, 24), Color("a89a88"), 4, Art.INK, 3)
	Art.bricks(self, r, Color("9a6a5a"), 52, 26, 11)
	draw_rect(r, Art.INK, false, 3.0)
	var box := Rect2(r.position.x + 50, r.position.y + 60, r.size.x - 100, r.size.y - 60)
	Art.poly(self, PackedVector2Array([Vector2(box.position.x, box.end.y), Vector2(box.position.x, box.position.y + 40),
		Vector2(box.get_center().x, box.position.y), Vector2(box.end.x, box.position.y + 40), box.end]), Color("1a1012"), Art.INK, 3)
	var fc := Vector2(box.get_center().x, box.end.y - 14)
	Art.glow(self, fc + Vector2(0, -30), 110, Color(1, 0.55, 0.2, 0.5))
	for i in 5:
		var h := 40.0 + sin(t * 7.0 + i * 1.7) * 8.0 + (20.0 if i == 2 else 0.0)
		var x := fc.x - 40 + i * 20
		Art.poly(self, PackedVector2Array([Vector2(x - 12, fc.y), Vector2(x, fc.y - h), Vector2(x + 12, fc.y)]), Art.ORANGE if i % 2 else Art.GOLD, Art.CLEAR, 0)
	Art.box(self, Rect2(fc.x - 56, fc.y - 4, 112, 14), Color("5a3a20"), 4, Art.INK, 2)


func _grid_panel() -> void:
	var p := Rect2(470, 70, 220, 170)
	Art.box(self, p, Color("a8763f"), 8, Art.INK, 3)
	var cell := 28.0
	var g := Rect2(p.position + Vector2(52, 26), Vector2(cell * 5, cell * 5))
	for i in 5:
		Art.ctext(self, Vector2(g.position.x + (i + 0.5) * cell, p.position.y + 14), "ABCDE"[i], 14, Art.CREAM)
		Art.ctext(self, Vector2(p.position.x + 38, g.position.y + (i + 0.5) * cell), str(i + 1), 14, Art.CREAM)
		for j in 5:
			Art.ctext(self, g.position + Vector2((j + 0.5) * cell, (i + 0.5) * cell), str(GRID[i])[j], 18, Color("3a2414"))
	draw_rect(g, Color("3a2414"), false, 2.0)
	glint(Vector2(p.end.x - 6, p.position.y + 6), not clues.has("grid"))


func _globe() -> void:
	var c := Vector2(790, 384)
	Art.shadow(self, Vector2(790, 502), 50, 8)
	Art.line(self, Vector2(790, 440), Vector2(790, 490), Color("6b4526"), 8)
	Art.box(self, Rect2(752, 486, 76, 14), Color("6b4526"), 4, Art.INK, 2)
	Art.arc(self, c, 62, PI * 0.6, PI * 2.1, Color("c9a25f"), 6)
	Art.disc(self, c, 52, Color("5aa0d8"), Art.INK, 3)
	Art.oval(self, c + Vector2(-16, -14), 18, 12, Color("7cc46b"), Art.CLEAR, 0)
	Art.oval(self, c + Vector2(20, 10), 14, 20, Color("7cc46b"), Art.CLEAR, 0)
	Art.oval(self, c + Vector2(-8, 26), 10, 6, Color("7cc46b"), Art.CLEAR, 0)
	Art.line(self, c + Vector2(-52, 0), c + Vector2(52, 0), Color("ffd76a"), 2)
	for i in 8:
		Art.disc(self, c + Vector2(-42 + i * 12, 0), 1.5, Art.INK, Art.CLEAR, 0)
	glint(Vector2(840, 330), on("carts_done") and not clues.has("coords"))


func _ladder() -> void:
	for x in [900.0, 960.0]:
		Art.line(self, Vector2(x - 8, 60), Vector2(x + 8, 498), Color("8a5529"), 7)
	for k in 9:
		var y := 90.0 + k * 46.0
		Art.line(self, Vector2(900 - 8 + y * 0.036, y), Vector2(960 - 8 + y * 0.036, y), Color("a8693a"), 5)
	Art.line(self, Vector2(880, 56), Vector2(990, 56), Color("c9a25f"), 4)


func _bookcase() -> void:
	var r := Rect2(1010, 70, 160, 430)
	if on("bookcase_open"):
		Art.box(self, r, Color("1a1012"), 4, Art.INK, 3)
		Art.glow(self, r.get_center(), 200, Color(1, 0.9, 0.6, 0.35))
		Art.grad(self, r.grow(-8), Color("3a2a20"), Color("fff2b8"))
		Art.poly(self, PackedVector2Array([Vector2(r.end.x, r.position.y), Vector2(r.end.x + 50, r.position.y + 30), Vector2(r.end.x + 50, r.end.y + 20), r.end]), Color("6b4024"), Art.INK, 3)
		return
	Props.shelf(self, r, Color("6b4024"), 31, 4)
	if on("found_lock"):
		Art.box(self, Rect2(1066, 190, 50, 60), Color("1a1012"), 3, Art.INK, 2)
		Art.box(self, Rect2(1074, 202, 34, 36), Color("c9a25f"), 4, Art.INK, 2)
		for k in 3:
			Art.box(self, Rect2(1077 + k * 10, 212, 8, 14), Art.WHITE, 2, Art.INK, 1)
	else:
		Art.box(self, Rect2(1074, 186, 26, 66), Color("8a2a3a"), 3, Art.INK, 2)
		Art.padlock(self, Vector2(1087, 220), 0.3, Art.GOLD)


func _carts() -> void:
	var parked := on("carts_done")
	var spots := [Vector2(340, 566), Vector2(460, 574), Vector2(580, 566)]
	if not parked:
		spots = [Vector2(360, 574), Vector2(470, 556), Vector2(560, 582)]
	for i in 3:
		var c: Vector2 = spots[i]
		Art.shadow(self, c + Vector2(0, 26), 48, 6)
		Art.box(self, Rect2(c + Vector2(-44, -22), Vector2(88, 40)), Color("8a5529"), 6, Art.INK, 3)
		for b in 5:
			var col: Color = [Art.RED, Art.BLUE, Art.GOLD, Art.GREEN, Art.PURPLE][(b + i) % 5]
			Art.box(self, Rect2(c + Vector2(-38 + b * 15, -44), Vector2(13, 24)), col, 2, Art.INK, 1.5)
		for wx in [-30, 30]:
			Art.disc(self, c + Vector2(wx, 22), 7, Color("5a5f6c"), Art.INK, 2)
	glint(Vector2(630, 528), not parked)


func _desk() -> void:
	Props.table(self, Rect2(710, 548, 280, 80), Color("6b4024"))
	Art.poly(self, PackedVector2Array([Vector2(780, 548), Vector2(850, 540), Vector2(920, 548), Vector2(850, 556)]), Color("fffaf0"), Art.INK, 2)
	Art.line(self, Vector2(850, 540), Vector2(850, 556), Art.INK, 2)
	Props.lamp(self, Vector2(950, 548), 0.55, true, Color("5cc46b"))


func draw_item(ci: CanvasItem, id: String, r: Rect2) -> void:
	var k := r.size.x / 70.0
	var c := r.get_center()
	match id:
		"card":
			Art.box(ci, Rect2(c - Vector2(26, 17) * k, Vector2(52, 34) * k), Color("fffaf0"), 4 * k, Art.INK, 2)
			Art.box(ci, Rect2(c + Vector2(-22, -13) * k, Vector2(16, 18) * k), Color("8fd3ff"), 2, Art.INK, 1.5)
			for j in 3:
				Art.line(ci, c + Vector2(-2, -8 + j * 8) * k, c + Vector2(20, -8 + j * 8) * k, Color("9aa3b5"), 2)
		"magnifier":
			Art.line(ci, c + Vector2(8, 8) * k, c + Vector2(26, 26) * k, Color("6b4526"), 8 * k)
			Art.disc(ci, c + Vector2(-4, -4) * k, 18 * k, Color(0.8, 0.95, 1.0, 0.7), Color("c9a25f"), 5 * k)


func draw_clue(ci: CanvasItem, id: String, r: Rect2) -> void:
	match id:
		"grid":
			var p := Rect2(r.position + Vector2(160, 0), Vector2(400, 392))
			Art.box(ci, p, Color("c99a60"), 12, Art.INK, 3, 6)
			var cell := 62.0
			var g := Rect2(p.position + Vector2(64, 60), Vector2(cell * 5, cell * 5))
			for i in 5:
				Art.ctext(ci, Vector2(g.position.x + (i + 0.5) * cell, p.position.y + 34), "ABCDE"[i], 28, Art.INK)
				Art.ctext(ci, Vector2(p.position.x + 36, g.position.y + (i + 0.5) * cell), str(i + 1), 28, Art.INK)
				for j in 5:
					var cr := Rect2(g.position + Vector2(j, i) * cell, Vector2(cell, cell))
					Art.box(ci, cr.grow(-3), Color("fff4dc"), 6, Color("8a5529"), 2)
					Art.ctext(ci, cr.get_center(), str(GRID[i])[j], 34, Art.INK)
		"coords":
			var band := Rect2(r.position + Vector2(20, 60), Vector2(680, 270))
			Art.box(ci, band, Color("5aa0d8"), 20, Art.INK, 3, 6)
			Art.box(ci, Rect2(band.position.x, band.get_center().y - 60, band.size.x, 120), Color("ffd76a"), 6, Art.INK, 3)
			Art.ctext(ci, Vector2(band.get_center().x, band.position.y + 36), "地球仪赤道上的一圈小字", 24, Art.CREAM)
			var line1 := ""
			var line2 := ""
			for i in COORDS.size():
				if i < 7:
					line1 += COORDS[i] + "  "
				else:
					line2 += COORDS[i] + "  "
			Art.ctext(ci, Vector2(band.get_center().x, band.get_center().y - 26), line1.strip_edges(), 34, Art.INK)
			Art.ctext(ci, Vector2(band.get_center().x, band.get_center().y + 26), line2.strip_edges(), 34, Art.INK)
			Art.ctext(ci, Vector2(band.get_center().x, band.end.y - 32), "（字母是列，数字是行）", 22, Art.CREAM)
		"seats":
			var book := Rect2(r.position + Vector2(30, 10), Vector2(660, 370))
			Art.box(ci, book, Color("fffaf0"), 10, Art.INK, 3, 6)
			Art.ctext(ci, Vector2(book.get_center().x, book.position.y + 34), "阅览室登记（已核对）", 28)
			var head := ["座位", "读者", "借的书", "借书证"]
			for k in 4:
				Art.text(ci, book.position + Vector2(50 + k * 150, 84), head[k], 24, Color("7a6a8c"))
			for i in 4:
				var y := book.position.y + 136 + i * 56
				Art.line(ci, Vector2(book.position.x + 40, y - 28), Vector2(book.end.x - 40, y - 28), Color("d9d2bd"), 2)
				Art.text(ci, Vector2(book.position.x + 50, y), SEATS[i], 26)
				for k in 3:
					Art.text(ci, Vector2(book.position.x + 200 + k * 150, y), str(REGISTER.solution[k][i]), 26)
