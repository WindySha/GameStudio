extends "res://scripts/room_kit.gd"
## Room 16 - the alchemy workshop (chapter three, ages 12 and up).
## Formula book (the rules of the room) - test-tube rack: sort five potions (water sort)
## -> a hidden drawer gives the valve handle. Handle on the still -> three valves (logic
## gates) -> frost potion. Frost on the roaring furnace -> the fire dies and the furnace door
## shows a 5 x 5 futoshiki with sun, moon and star marks. The door lock's three wheels are
## marked star, sun, moon (in that order!), so the marked cells' numbers go 4-5-2.
## Red herrings: the apprentice's note (a failed try) and the star chart's numbers.

const Gates = preload("res://scripts/puzzles/gates.gd")
const Latin = preload("res://scripts/puzzles/latin.gd")
const WaterSort = preload("res://scripts/puzzles/water_sort.gd")
const B3 = preload("res://scripts/rooms/art_b3.gd")

const WATER := {"title": "药架上的五色药水", "tubes": [[4, 1, 0, 2], [2, 4, 3, 2], [0, 1, 3, 2], [4, 1, 3, 1], [0, 4, 0, 3], [], []],
	"help": "先点一根试管，再点另一根把药水倒过去。每根试管只装一种颜色，暗格才会打开"}
const VALVES := {"title": "蒸馏器的三个阀门", "inputs": 3,
	"help": "拨动阀门 A、B、C。只有一种拨法能让冰霜药水流出来（右边的灯亮）",
	"gates": [{"op": "NOT", "in": ["A"]}, {"op": "OR", "in": ["A", "B"]}, {"op": "AND", "in": ["g1", "C"]},
		{"op": "AND", "in": ["g0", "g2"]}], "outputs": ["g3"]}
const TABLET := {"title": "炉门上的炼金阵", "n": 5, "variant": "futoshiki",
	"help": "每行每列 1 到 5 各一次。两格之间的尖角指向较小的数",
	"givens": "......................31.", "solution": "5123412453351424352124315",
	"ineq": [[6, 7], [10, 15], [19, 14], [7, 8], [22, 17], [12, 7], [14, 9], [1, 0], [3, 4], [20, 21]]}
## The three marked cells of the tablet.
const MARKS := {"sun": 11, "moon": 18, "star": 4}
## The marks on the door lock's wheels, left to right.
const LOCK_ORDER := ["star", "sun", "moon"]
const DOOR_CODE := [4, 5, 2]
const APPRENTICE_TRY := [3, 1, 4]
const CHART_NUMBERS := {"sun": 7, "moon": 3, "star": 9}
const TUBE_COLORS := [Color("ef5b5b"), Color("4d8fe8"), Color("ffc93c"), Color("5cc46b"), Color("8a6fd6")]


func room_items() -> Dictionary:
	return {
		"handle": {"name": "阀门把手", "desc": "一个黄铜做的阀门把手，转起来咯吱响。"},
		"frost": {"name": "冰霜药水", "desc": "一小瓶冒着白气的蓝色药水，摸上去冰凉冰凉的。"},
	}


func room_clues() -> Dictionary:
	return {"book": "炼金之书", "note": "学徒的纸条", "chart": "墙上的星象图", "tablet": "炉门上的炼金阵"}


func intro() -> String:
	return "一股怪味……这是墨先生的炼金工坊！炉火烧得正旺，门上挂着一把奇怪的锁。先翻翻讲台上那本厚厚的书吧。"


func setup() -> void:
	animated = true
	add_spot("shelf", Rect2(130, 66, 236, 196))
	add_spot("chart", Rect2(392, 82, 156, 156))
	add_spot("note", Rect2(560, 100, 100, 84))
	add_spot("rack", Rect2(130, 272, 240, 228))
	add_spot("book", Rect2(384, 282, 128, 218))
	add_spot("cauldron", Rect2(530, 360, 230, 170))
	add_spot("still", Rect2(780, 70, 240, 222))
	add_spot("furnace", Rect2(780, 300, 240, 200))
	add_spot("door", Rect2(1052, 160, 118, 340))
	add_spot("handle", Rect2(206, 396, 100, 56), func() -> bool: return on("sorted") and not on("got_handle"))
	add_spot("flask", Rect2(950, 226, 70, 70), func() -> bool: return on("distilled") and not on("got_frost"))


func on_tap(id: String) -> void:
	match id:
		"shelf":
			say("架子上摆满了瓶瓶罐罐：龙涎、月光露、打嗝水……最好一瓶都别碰。")
		"chart":
			show_clue("chart")
		"note":
			show_clue("note")
		"book":
			show_clue("book")
		"cauldron":
			say("大坩埚咕嘟咕嘟冒着绿泡泡，闻起来像煮糊了的袜子。" if not on("cooled") else "炉火灭了，坩埚也安静下来，只剩下一圈绿色的锅底。")
		"rack":
			if on("sorted"):
				say("五根试管整整齐齐，一管一个颜色。")
			else:
				open_puzzle("res://scripts/puzzles/water_sort.gd", WATER, func() -> void:
					turn_on("sorted")
					sfx("open")
					say("最后一滴倒好了！桌子下面“咔”地弹出一个暗格，里面有个黄铜把手。", "wow"))
		"handle":
			turn_on("got_handle")
			give("handle")
			say("拿到了【阀门把手】。哪里少了一个把手呢？")
		"still":
			if on("distilled"):
				say("蒸馏器的玻璃管里还挂着几滴冰霜药水。")
			elif not on("handle_on"):
				say("一套玻璃蒸馏器，管子上有三个阀门。中间那个阀门的把手不见了，转不动。", "think")
			else:
				open_puzzle("res://scripts/puzzles/gates.gd", VALVES, func() -> void:
					turn_on("distilled")
					sfx("water")
					say("咕噜噜……一股蓝色的药水顺着弯管流进了小瓶子，瓶口冒着白气！", "wow"))
		"flask":
			turn_on("got_frost")
			give("frost")
			say("拿到了【冰霜药水】，冻得手指发麻。")
		"furnace":
			if not on("cooled"):
				say("炉火太旺了，根本靠近不了。炉门上好像刻着格子，可是被火光晃得看不清。", "think")
			elif on("tablet_done"):
				show_clue("tablet")
			else:
				open_puzzle("res://scripts/puzzles/latin.gd", TABLET, func() -> void:
					turn_on("tablet_done")
					sfx("unlock")
					say("炼金阵解开了，每一格都亮了起来！日、月、星三个记号下面的数字看得清清楚楚。", "happy")
					show_clue("tablet"))
		"door":
			if on("door_open"):
				return
			if not clues.has("book"):
				say("门上有一把三轮密码锁，三个转轮上分别刻着星星、太阳和月亮。", "think")
			lock(DOOR_CODE, "刻着记号的门锁", _on_door, "三个转轮上刻着：星、日、月", _lock_label)


func _on_door() -> void:
	turn_on("door_open")
	sfx("unlock")
	say("咔——锁开了！门后是一条往下的石阶，墙上刻满了字。", "happy")
	escape()


func _lock_label(ci: CanvasItem, index: int, c: Vector2) -> void:
	Art.disc(ci, c, 24, Color("3d2f4a"), Art.INK, 3)
	B3.mark(ci, LOCK_ORDER[index], c, 15)


func on_use(item: String, id: String) -> bool:
	if item == "handle" and id == "still":
		drop("handle")
		turn_on("handle_on")
		sfx("use")
		say("把手装好了！现在三个阀门都能拧了。点一下蒸馏器试试。", "happy")
		return true
	if item == "frost" and id == "furnace":
		drop("frost")
		turn_on("cooled")
		sfx("water")
		say("呲——白气腾起，炉火一下子灭了！炉门上露出一个 5×5 的炼金阵，有三格刻着太阳、月亮和星星。", "wow")
		show_clue("tablet")
		return true
	if item == "frost" and id == "cauldron":
		say("把冰霜药水倒进坩埚？它会冻成一块绿色的冰砖……还是留着对付更热的东西吧。", "think")
		return true
	return false


func hints() -> Array:
	return [
		{"done": clues.has("book"), "spot": "book", "tips": ["讲台上的炼金之书写着这个工坊的规矩，先读一读。"]},
		{"done": on("sorted"), "spot": "rack", "puzzle": "water_sort", "auto": true, "tips": [
			"书上第一条：五色药水各归其管。点开桌上的试管架。",
			"倒之前先想好：一次只能把最上面同颜色的一层倒过去，而且只能倒进空管或同颜色的上面。先腾出一根空管当“中转站”。",
			"别急着把两根空管都填上。一种颜色凑齐四层后就别再动它，慢慢就理顺了。"]},
		{"done": on("got_handle"), "spot": "handle", "tips": ["桌下的暗格打开了，把黄铜把手拿出来。"]},
		{"done": on("handle_on"), "spot": "still", "tips": ["蒸馏器中间的阀门少了把手：先点右边格子里的把手，再点蒸馏器。"]},
		{"done": on("distilled"), "spot": "still", "puzzle": "gates", "auto": true, "tips": [
			"从右边的灯往回推：最后是一个“与”门，它的两根线都得亮。",
			"其中一根来自“非 A”，所以 A 必须关上。另一根要求 C 开着，还要“A 或 B”亮——A 已经关了，那 B 呢？",
			"A 关、B 开、C 开。"]},
		{"done": on("got_frost"), "spot": "flask", "tips": ["蒸馏器出口的小瓶子里接满了冰霜药水，拿走它。"]},
		{"done": on("cooled"), "spot": "furnace", "tips": [
			"书上说要熄灭炉火才能看到炼金阵。什么东西能浇灭这么旺的火？",
			"把冰霜药水泼到炉子上：先点药水，再点炉子。"]},
		{"done": on("tablet_done"), "spot": "furnace", "puzzle": "latin", "auto": true, "tips": [
			"点开炉门上的炼金阵。尖角总是指向小的那个数，所以被尖角“指着”的格子不可能是 5，“背对”尖角的格子不可能是 1。",
			"从角落入手：第一行最右边比它左边的数大；第五行已经有 3 和 1，第四列只剩下几个数可以放……一格一格地排除。",
			"答案第一行 5 1 2 3 4，第二行 1 2 4 5 3，第三行 3 5 1 4 2，第四行 4 3 5 2 1，第五行 2 4 3 1 5。"]},
		{"done": on("door_open"), "spot": "door", "puzzle": "code_lock", "auto": true, "tips": [
			"书上第四条：门锁的转轮各认其记——每个转轮转到炼金阵里“同样记号”的那一格的数。学徒的纸条和星象图都是瞎猜的，别信。",
			"注意门锁上三个记号的顺序是星、日、月，跟书上说的顺序不一样。看看线索本里的炼金阵：星在第一行最右边，日在第三行第二格，月在第四行第四格。",
			"星 = 4，日 = 5，月 = 2，所以转成 4、5、2。"]},
	]


func walkthrough() -> Array:
	return [
		["tap", "book"], ["tap", "note"], ["tap", "rack"], ["solve"], ["tap", "handle"],
		["use", "handle", "still"], ["tap", "still"], ["solve"], ["tap", "flask"],
		["use", "frost", "furnace"], ["tap", "furnace"], ["solve"],
		["tap", "door"], ["solve"],
	]


static func selftest() -> Array:
	var errors: Array = []
	var digits := Latin.digits_of(str(TABLET.solution), 5)
	var code: Array = []
	for kind in LOCK_ORDER:
		code.append(int(digits[int(MARKS[kind])]))
	if code != DOOR_CODE:
		errors.append("room16: the marked cells read %s in lock order, the lock wants %s" % [str(code), str(DOOR_CODE)])
	var seen := {}
	for kind in MARKS:
		var cell := int(MARKS[kind])
		if str(TABLET.givens)[cell] != ".":
			errors.append("room16: the %s mark sits on a given cell" % kind)
		seen[int(digits[cell])] = true
	if seen.size() != 3:
		errors.append("room16: two marked cells hold the same number")
	var sun_moon_star: Array = [int(digits[int(MARKS.sun)]), int(digits[int(MARKS.moon)]), int(digits[int(MARKS.star)])]
	if sun_moon_star == DOOR_CODE:
		errors.append("room16: reading in book order already works, the lock-order twist is lost")
	var herring: Array = []
	for kind in LOCK_ORDER:
		herring.append(int(CHART_NUMBERS[kind]))
	if herring == DOOR_CODE or APPRENTICE_TRY == DOOR_CODE:
		errors.append("room16: a red herring opens the door")
	for line in WaterSort.check_params(WATER):
		errors.append("room16 rack: " + line)
	for line in Gates.check_params(VALVES):
		errors.append("room16 still: " + line)
	for line in Latin.check_params(TABLET):
		errors.append("room16 tablet: " + line)
	return errors


# --------------------------------------------------------------------- drawing

func draw_room() -> void:
	backdrop("bricks", Color("3d2f4a"), "stone", Color("5a5264"), 500.0, 16)
	Art.grad(self, Rect2(-640, -400, 2560, 520), Color(0.08, 0.04, 0.14, 0.55), Color(0.08, 0.04, 0.14, 0.0))
	_shelf()
	_chart(self, Rect2(400, 88, 140, 140))
	glint(Vector2(540, 92), not clues.has("chart"))
	Props.paper(self, Vector2(608, 142), Vector2(84, 66), 0.1, Color("f6ecd6"))
	Art.disc(self, Vector2(606, 112), 6, Art.RED, Art.INK, 2)
	glint(Vector2(650, 110), not clues.has("note"))
	_rack_table()
	_lectern()
	_cauldron()
	_furnace()
	_still()
	_door()


func _shelf() -> void:
	for k in 2:
		var y := 150.0 + k * 100.0
		Art.box(self, Rect2(132, y, 232, 14), Color("6b4526"), 4, Art.INK, 3)
		for b in [140.0, 350.0]:
			Art.tri(self, Vector2(b, y + 14), Vector2(b + 14, y + 14), Vector2(b, y + 36), Color("5a3a20"), Art.INK, 2)
	var specs := [[160, 150, 0, Color("ef5b5b")], [198, 150, 1, Color("5cc46b")], [236, 150, 2, Color("ffc93c")], [276, 150, 0, Color("8a6fd6")],
		[318, 150, 1, Color("4d8fe8")], [168, 250, 2, Color("ff9f43")], [212, 250, 1, Color("3fb6b2")], [252, 250, 0, Color("ff8fab")], [300, 250, 2, Color("a0704a")], [338, 250, 1, Color("c9d6e8")]]
	for sp in specs:
		B3.bottle(self, Vector2(sp[0], sp[1]), 0.9, sp[3], sp[2])
	# a skull-shaped jar for atmosphere
	Art.disc(self, Vector2(340, 124), 14, Color("e9e2d0"), Art.INK, 2.5)
	Art.disc(self, Vector2(335, 122), 3, Art.INK, Art.CLEAR, 0)
	Art.disc(self, Vector2(345, 122), 3, Art.INK, Art.CLEAR, 0)


func _chart(ci: CanvasItem, r: Rect2) -> void:
	var c := r.get_center()
	var rad := r.size.x * 0.5
	Art.disc(ci, c, rad, Color("1f2a52"), Art.INK, 3)
	Art.ring(ci, c, rad * 0.72, Color("c9a25f"), 2)
	for i in 12:
		var a := TAU * i / 12.0
		Art.line(ci, c + Vector2(cos(a), sin(a)) * rad * 0.72, c + Vector2(cos(a), sin(a)) * rad * 0.98, Color("c9a25f"), 2)
	var k := rad / 70.0
	B3.sun(ci, c + Vector2(-30, -22) * k, 9 * k)
	B3.moon(ci, c + Vector2(30, -22) * k, 12 * k)
	B3.star(ci, c + Vector2(0, 30) * k, 12 * k)
	if rad > 60:
		Art.ctext(ci, c + Vector2(-30, 4) * k, str(CHART_NUMBERS.sun), int(18 * k), Art.CREAM)
		Art.ctext(ci, c + Vector2(30, 4) * k, str(CHART_NUMBERS.moon), int(18 * k), Art.CREAM)
		Art.ctext(ci, c + Vector2(0, 54) * k, str(CHART_NUMBERS.star), int(18 * k), Art.CREAM)


func _rack_table() -> void:
	Props.table(self, Rect2(132, 360, 236, 140), Color("7a4e30"))
	if on("sorted") and not on("got_handle"):
		Art.box(self, Rect2(214, 396, 84, 40), Color("5a3a20"), 4, Art.INK, 3)
		Art.box(self, Rect2(214, 396, 84, 10), Color("2a1b12"), 2)
		_handle(self, Vector2(256, 418), 0.8)
		glint(Vector2(300, 398))
	# the rack
	Art.box(self, Rect2(146, 338, 208, 22), Color("a8693a"), 4, Art.INK, 3)
	Art.box(self, Rect2(146, 300, 208, 12), Color("a8693a"), 4, Art.INK, 2.5)
	for i in 7:
		var x := 158.0 + i * 28.0
		var tube := Rect2(x, 278, 20, 76)
		var layers: Array = []
		if on("sorted"):
			layers = [[0, 0, 0, 0], [1, 1, 1, 1], [2, 2, 2, 2], [3, 3, 3, 3], [4, 4, 4, 4], [], []][i]
		else:
			layers = WATER.tubes[i]
		for k in layers.size():
			draw_rect(Rect2(x + 3, tube.end.y - 6 - (k + 1) * 16, 14, 16), TUBE_COLORS[int(layers[k])])
		Art.box(self, tube, Color(0.85, 0.92, 1.0, 0.25), 9, Art.INK, 2.5)
	Art.box(self, Rect2(146, 300, 208, 12), Color("a8693a"), 4, Art.INK, 2.5)
	glint(Vector2(356, 282), not on("sorted"))


func _lectern() -> void:
	Art.shadow(self, Vector2(448, 500), 50, 8)
	Art.box(self, Rect2(428, 340, 40, 156), Color("6b4526"), 4, Art.INK, 3)
	Art.box(self, Rect2(404, 488, 88, 14), Color("5a3a20"), 4, Art.INK, 3)
	Art.poly(self, PackedVector2Array([Vector2(388, 340), Vector2(508, 340), Vector2(496, 300), Vector2(400, 300)]), Color("7a4e30"), Art.INK, 3)
	# open book
	Art.poly(self, PackedVector2Array([Vector2(398, 330), Vector2(448, 336), Vector2(448, 300), Vector2(402, 292)]), Color("f3e6c4"), Art.INK, 2.5)
	Art.poly(self, PackedVector2Array([Vector2(498, 330), Vector2(448, 336), Vector2(448, 300), Vector2(494, 292)]), Color("efe0bb"), Art.INK, 2.5)
	for k in 3:
		Art.line(self, Vector2(408, 304 + k * 9), Vector2(440, 308 + k * 9), Color("9aa3b5"), 2)
		Art.line(self, Vector2(456, 308 + k * 9), Vector2(488, 304 + k * 9), Color("9aa3b5"), 2)
	glint(Vector2(500, 290), not clues.has("book"))


func _cauldron() -> void:
	var c := Vector2(645, 452)
	if not on("cooled"):
		for i in 3:
			B3.flame(self, Vector2(615 + i * 30, 518), 0.8, t, i)
	Art.shadow(self, Vector2(645, 524), 110, 12)
	for x in [585.0, 705.0]:
		Art.line(self, Vector2(x, 480), Vector2(x - (12 if x < 640 else -12), 522), Art.INK, 8)
	Art.oval(self, c, 104, 74, Color("2b2730"), Art.INK, 4)
	Art.oval(self, c + Vector2(0, -50), 100, 22, Color("3a3540"), Art.INK, 4)
	var brew := Color("7fe07a") if not on("cooled") else Color("4f8a4c")
	Art.oval(self, c + Vector2(0, -50), 86, 15, brew, Art.CLEAR, 0)
	if not on("cooled"):
		for i in 5:
			var ph := fmod(t * 0.8 + i * 0.37, 1.0)
			var bx := 590.0 + i * 26.0 + sin(i * 3.1) * 6.0
			Art.disc(self, Vector2(bx, 396 - ph * 50), 5 + ph * 4, Color(brew, 0.85 - ph * 0.8), Color(Art.INK, 0.6 - ph * 0.6), 2)


func _furnace() -> void:
	var r := Rect2(792, 300, 216, 200)
	Art.shadow(self, Vector2(r.get_center().x, r.end.y + 2), 120, 10)
	Art.bricks(self, r, Color("8a4a3a"), 54, 26, 3)
	draw_rect(r, Art.INK, false, 4.0)
	Art.box(self, Rect2(r.position.x - 8, r.position.y - 10, r.size.x + 16, 18), Color("5a3a30"), 4, Art.INK, 3)
	var door := Rect2(842, 352, 116, 116)
	if not on("cooled"):
		Art.box(self, door, Color("2a1410"), 10, Art.INK, 3)
		Art.glow(self, door.get_center(), 120, Color(1, 0.5, 0.2, 0.55))
		for i in 3:
			B3.flame(self, Vector2(870 + i * 30, 462), 1.2, t, i + 4)
		for k in 4:
			Art.line(self, Vector2(door.position.x + 6 + k * 34, door.position.y + 4), Vector2(door.position.x + 6 + k * 34, door.end.y - 4), Color("3a3030"), 4)
	else:
		Art.box(self, door, Color("6a7488"), 8, Art.INK, 3)
		var cell := door.size.x / 5.0
		var digits := Latin.digits_of(str(TABLET.solution), 5)
		for i in 25:
			var p := door.position + Vector2((i % 5 + 0.5) * cell, (i / 5 + 0.5) * cell)
			Art.box(self, Rect2(p - Vector2(cell, cell) * 0.42, Vector2(cell, cell) * 0.84), Color("8a94a8"), 3, Color("4a5468"), 1.5)
			if on("tablet_done"):
				Art.ctext(self, p, str(digits[i]), 14, Color("e8f4ff"))
		for kind in MARKS:
			var mi := int(MARKS[kind])
			if not on("tablet_done"):
				B3.mark(self, kind, door.position + Vector2((mi % 5 + 0.5) * cell, (mi / 5 + 0.5) * cell), 8)
		for k in 3:
			var ph := fmod(t * 0.5 + k * 0.33, 1.0)
			Art.disc(self, Vector2(860 + k * 40, 340 - ph * 70), 10 + ph * 12, Color(1, 1, 1, 0.3 * (1.0 - ph)), Art.CLEAR, 0)
		glint(Vector2(960, 352), not on("tablet_done"))


func _still() -> void:
	var lit_glass := Color(0.82, 0.92, 1.0, 0.35)
	# big flask over the furnace
	Art.line(self, Vector2(860, 292), Vector2(860, 252), Art.INK, 6)
	Art.disc(self, Vector2(860, 210), 48, lit_glass, Art.INK, 3)
	Art.clipped(self, Art.oval_pts(Vector2(860, 210), 44, 44), Rect2(810, 214, 100, 50), Color("7fd0ff") if on("distilled") else Color("b38ae0"))
	Art.box(self, Rect2(850, 120, 20, 50), lit_glass, 4, Art.INK, 3)
	# the coiled pipe to the right
	var pipe := PackedVector2Array([Vector2(860, 122), Vector2(860, 96), Vector2(930, 96), Vector2(930, 150), Vector2(980, 150), Vector2(980, 222)])
	Art.path(self, pipe, Art.INK, 12)
	Art.path(self, pipe, Color("c9d6e8"), 7)
	# three valves A B C
	var valves := [Vector2(895, 96), Vector2(930, 124), Vector2(955, 150)]
	for i in 3:
		var vc: Vector2 = valves[i]
		Art.disc(self, vc, 11, Color("c9a25f"), Art.INK, 2.5)
		if i != 1 or on("handle_on"):
			Art.line(self, vc + Vector2(-13, 0), vc + Vector2(13, 0), Color("b3332e"), 5)
			Art.disc(self, vc, 4, Art.INK, Art.CLEAR, 0)
		else:
			Art.disc(self, vc, 4, Color("2a1b12"), Art.CLEAR, 0)
		Art.ctext(self, vc + Vector2(0, -24), "ABC"[i], 18, Art.CREAM, Art.INK, 4)
	if on("handle_on") and not on("distilled"):
		glint(Vector2(1000, 92))
	elif not on("handle_on"):
		glint(Vector2(946, 126))
	# the little flask at the outlet
	if on("distilled") and not on("got_frost"):
		Art.disc(self, Vector2(982, 262), 22, Color("7fd0ff"), Art.INK, 3)
		Art.box(self, Rect2(975, 228, 14, 18), lit_glass, 3, Art.INK, 2)
		for k in 2:
			var ph := fmod(t * 0.6 + k * 0.5, 1.0)
			Art.disc(self, Vector2(982 + sin(t * 2 + k) * 4, 222 - ph * 30), 5 + ph * 5, Color(1, 1, 1, 0.5 * (1.0 - ph)), Art.CLEAR, 0)
		glint(Vector2(1008, 236))
	elif not on("distilled"):
		Art.disc(self, Vector2(982, 262), 22, lit_glass, Art.INK, 3)
		Art.box(self, Rect2(975, 228, 14, 18), lit_glass, 3, Art.INK, 2)


func _door() -> void:
	Props.door(self, Rect2(1066, 170, 96, 320), on("door_open"), Color("5a4a6a"), "metal")
	if not on("door_open"):
		var panel := Rect2(1074, 286, 80, 32)
		Art.box(self, panel, Color("2a2238"), 6, Art.INK, 2.5)
		for i in 3:
			B3.mark(self, LOCK_ORDER[i], panel.position + Vector2(16 + i * 24, 16), 8)


static func _handle(ci: CanvasItem, c: Vector2, s: float) -> void:
	Art.line(ci, c + Vector2(-22, 0) * s, c + Vector2(22, 0) * s, Art.INK, 12 * s)
	Art.line(ci, c + Vector2(-22, 0) * s, c + Vector2(22, 0) * s, Color("d9a441"), 7 * s)
	Art.disc(ci, c, 10 * s, Color("c9a25f"), Art.INK, 2.5)
	Art.disc(ci, c, 4 * s, Art.INK, Art.CLEAR, 0)


func draw_item(ci: CanvasItem, id: String, r: Rect2) -> void:
	var k := r.size.x / 70.0
	match id:
		"handle":
			ci.draw_set_transform(r.get_center(), -0.5, Vector2.ONE)
			_handle(ci, Vector2.ZERO, 1.3 * k)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"frost":
			B3.bottle(ci, r.get_center() + Vector2(0, 26) * k, 1.2 * k, Color("7fd0ff"), 0)


func draw_clue(ci: CanvasItem, id: String, r: Rect2) -> void:
	match id:
		"book":
			var p := Rect2(r.position + Vector2(20, 0), Vector2(680, 396))
			Art.box(ci, p, Color("f3e6c4"), 10, Art.INK, 3, 6)
			ci.draw_rect(Rect2(p.get_center().x - 3, p.position.y + 8, 6, p.size.y - 16), Color("c9b48a"))
			Art.ctext(ci, Vector2(p.position.x + 170, p.position.y + 34), "炼金之书 · 第一页", 26, Color("6b3a20"))
			Art.para(ci, Rect2(p.position.x + 30, p.position.y + 66, 290, 320),
				"一、五色药水，各归其管；管管纯色，暗格自开。\n\n二、蒸馏器三阀，开关得法，冰霜自来。\n\n三、炉火不熄，阵不现形。", 23, Art.INK)
			Art.ctext(ci, Vector2(p.position.x + 510, p.position.y + 34), "第二页", 26, Color("6b3a20"))
			Art.para(ci, Rect2(p.position.x + 360, p.position.y + 66, 296, 250),
				"四、炉门之阵：每行每列，一至五各一；尖角所指，必是小数。\n\n五、门有三轮，各刻一记。阵中同记之格是几，那一轮便转到几。", 23, Art.INK)
			Art.text(ci, Vector2(p.position.x + 520, p.end.y - 34), "—— 墨", 26, Color("6b3a20"))
		"note":
			var n := Rect2(r.position + Vector2(160, 20), Vector2(400, 330))
			B3.note_card(ci, n)
			Art.para(ci, Rect2(n.position + Vector2(40, 50), Vector2(320, 240)),
				"师父的门锁我试过 3、1、4，不对！\n\n我猜密码在墙上的星象图里，那上面有好多数字……\n\n—— 学徒小豆", 26, Art.INK)
		"chart":
			_chart(ci, Rect2(r.get_center() - Vector2(160, 190), Vector2(320, 320)))
			Art.ctext(ci, Vector2(r.get_center().x, r.end.y - 20), "一张画着日、月、星的星象图，旁边还写着数字。", 24, Color("7a6a8c"))
		"tablet":
			var g := Rect2(r.position + Vector2(36, 24), Vector2(340, 340))
			Art.box(ci, g.grow(10), Color("6a7488"), 12, Art.INK, 3)
			var cell := g.size.x / 5.0
			var digits := Latin.digits_of(str(TABLET.solution), 5)
			var giv := str(TABLET.givens)
			for i in 25:
				var p2 := g.position + Vector2((i % 5 + 0.5) * cell, (i / 5 + 0.5) * cell)
				Art.box(ci, Rect2(p2 - Vector2(cell, cell) * 0.4, Vector2(cell, cell) * 0.8), Color("e6ecf4"), 6, Art.INK, 2)
				if on("tablet_done") or giv[i] != ".":
					Art.ctext(ci, p2 + (Vector2(10, 10) if _marked(i) else Vector2.ZERO), str(digits[i]), 30 if not _marked(i) else 22, Art.INK)
			for kind in MARKS:
				var mi := int(MARKS[kind])
				var mp := g.position + Vector2((mi % 5 + 0.5) * cell, (mi / 5 + 0.5) * cell)
				B3.mark(ci, kind, mp + (Vector2(-12, -12) if on("tablet_done") else Vector2.ZERO), 13 if on("tablet_done") else 18)
			for pair in TABLET.ineq:
				var a := int(pair[0])
				var b := int(pair[1])
				var pa := g.position + Vector2((a % 5 + 0.5) * cell, (a / 5 + 0.5) * cell)
				var pb := g.position + Vector2((b % 5 + 0.5) * cell, (b / 5 + 0.5) * cell)
				var mid := (pa + pb) * 0.5
				var d := (pa - pb).normalized()
				var nrm := Vector2(-d.y, d.x)
				Art.path(ci, PackedVector2Array([mid - d * 5 + nrm * 7, mid + d * 5, mid - d * 5 - nrm * 7]), Color("b3332e"), 3)
			Art.para(ci, Rect2(r.position + Vector2(420, 40), Vector2(290, 330)),
				("炼金阵解开了！\n\n日、月、星三格里的数字都亮着。" if on("tablet_done") else "炉门上刻着一个 5×5 的阵。\n\n每行每列 1 到 5 各一次，红色尖角指向小的那个数。\n\n有三格刻着太阳、月亮和星星。"), 24, Art.INK)


func _marked(i: int) -> bool:
	return MARKS.values().has(i)
