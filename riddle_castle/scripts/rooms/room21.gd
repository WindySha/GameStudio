extends "res://scripts/room_kit.gd"
## Room 21 - the observatory (chapter four: ages 15 and up).
## Dome panel (lights-out 5 x 5, 10 taps) -> the dome's slit opens.
## Lens case (bulls-and-cows, 4 different digits, 3 clue rows) -> lens.
## Lens in the telescope + open dome -> through it, a plate on the opposite tower tells how
## the door code is built: the number drawn by the stars, then the days until the three
## planets of the orrery are back at their start together.
## Orrery (strict quiz, 3 rounds: the planets' periods 4/6/10 -> 60 days, ...) -> the planets
## align, the star projector lights the star chart.
## Star chart (10 x 10 nonogram) -> the stars draw "58". Door: 5-8-6-0.

const Lights = preload("res://scripts/puzzles/lights.gd")
const Codebreak = preload("res://scripts/puzzles/codebreak.gd")
const Quiz = preload("res://scripts/puzzles/quiz.gd")
const Nonogram = preload("res://scripts/puzzles/nonogram.gd")

const DOME := {"n": 5, "presses": [5, 6, 9, 13, 15, 18, 20, 22, 23, 24], "title": "穹顶星灯",
	"color": Color("bfe3ff"), "help": "点一盏灯，它和上下左右的灯都会变。二十五盏全亮，天窗才会打开"}
const CASE := {"length": 4, "symbols": 10, "distinct": true, "secret": [8, 0, 7, 4],
	"rows": [[[4, 5, 9, 7], 0, 2], [[7, 8, 4, 0], 0, 4], [[5, 1, 7, 8], 1, 1]],
	"title": "镜片盒", "help": "四个不同的数字。实心灯：数字和位置都对；空心灯：有这个数字，但位置不对"}
## The planets' periods in days (red, blue, gold) - the orrery's brass plate.
const PERIODS := [4, 6, 10]
const FIRST_LOG := [8, 40]          # the first observation at 8:40 ...
const LOG_EVERY := 25               # ... then one every 25 minutes
const LOG_NTH := 9
const COMET_EVERY := 7
const COMET_FIRST_AGE := 10
const COMET_TIMES := 9
const ORRERY := {"title": "太阳系仪", "strict": true,
	"help": "三道题都答对，行星才会排成一线。答错一道，就要从第一道重新来过",
	"rounds": [
		{"q": "红行星 4 天绕太阳一圈，蓝行星 6 天一圈，金行星 10 天一圈。今晚三颗行星都在起点。至少再过多少天，三颗行星会再一次同时回到起点？", "answer": 60},
		{"q": "天文学家晚上 8:40 第一次记录星空，以后每隔 25 分钟记一次。第 9 次记录是几点几分？", "answer": 1200,
			"note": "用四位数字输入，比如 9:05 输入 0905"},
		{"q": "一颗彗星每 7 年回来一次。墨先生 10 岁那年第一次看到它，以后它每次回来都去看，一共看到了 9 次。最后一次看到它时，墨先生多少岁？", "answer": 66},
	]}
const STARS := {"title": "星图板", "color": Color("3a4a8a"), "reveal": "星星连成了一个数：58！",
	"help": "数字是每一行、每一列里连续亮着的星格有几个，按顺序排",
	"rows": ["....#.....", "####..##..", "#....#..#.", "#....#..#.", "###.#.##.#",
		"...#.#..#.", "...#.#..#.", "#..#.#..#.", ".##...##..", "........#."]}
## The digits hidden in the star chart, 4 wide and 8 tall, at columns 0 and 5 from row 1.
const DIGIT_5 := ["####", "#...", "#...", "###.", "...#", "...#", "#..#", ".##."]
const DIGIT_8 := [".##.", "#..#", "#..#", ".##.", "#..#", "#..#", "#..#", ".##."]
const DOOR_CODE := [5, 8, 6, 0]


func room_items() -> Dictionary:
	return {"lens": {"name": "望远镜镜片", "desc": "一块又厚又亮的玻璃镜片，边上刻着刻度。"}}


func room_clues() -> Dictionary:
	return {"view": "望远镜里的牌子", "plate": "太阳系仪的铭牌", "stars": "星图"}


func intro() -> String:
	return "天文台到了！大望远镜对着屋顶，可是穹顶的天窗关得严严实实。墨先生最喜欢在星星里藏秘密。"


func setup() -> void:
	animated = true
	add_spot("shutter", Rect2(540, 20, 200, 110))
	add_spot("poster", Rect2(292, 84, 176, 150))
	add_spot("panel", Rect2(132, 236, 150, 176))
	add_spot("chart", Rect2(812, 82, 236, 226))
	add_spot("telescope", Rect2(566, 146, 210, 336))
	add_spot("orrery", Rect2(186, 356, 262, 156))
	add_spot("starglobe", Rect2(462, 398, 96, 122))
	add_spot("case", Rect2(846, 360, 168, 130))
	add_spot("stool", Rect2(700, 470, 120, 70))
	add_spot("door", Rect2(1062, 160, 108, 340))


func on_tap(id: String) -> void:
	match id:
		"shutter":
			say("天窗开着，能看见对面的钟楼和满天的星星。" if on("dome_open") else "穹顶的天窗关着。旁边墙上那块满是小灯的面板，大概就是开关。", "normal" if on("dome_open") else "think")
		"poster":
			say("墙上画着一个月的月相：从细细的月牙到圆圆的满月，再变回月牙。")
		"panel":
			if on("dome_open"):
				say("二十五盏星灯都亮着，天窗开得大大的。")
			else:
				open_puzzle("res://scripts/puzzles/lights.gd", DOME, func() -> void:
					turn_on("dome_open")
					sfx("gear")
					say("星灯全亮了！轰隆隆——穹顶的天窗缓缓打开，夜空露出来了。", "wow"))
		"case":
			if on("case_open"):
				say("镜片盒空了，只剩下天鹅绒衬垫。")
			else:
				open_puzzle("res://scripts/puzzles/codebreak.gd", CASE, func() -> void:
					turn_on("case_open")
					sfx("open")
					give("lens")
					say("镜片盒打开了，里面躺着一块【望远镜镜片】。", "happy"))
		"telescope":
			if not on("lens_in"):
				say("大望远镜的目镜是空的——镜片不见了。", "think")
			elif not on("dome_open"):
				say("镜片装好了，可是天窗还关着，望远镜里只看见黑乎乎的屋顶。", "think")
			else:
				show_clue("view")
		"orrery":
			if on("orrery_done"):
				show_clue("plate")
			else:
				open_puzzle("res://scripts/puzzles/quiz.gd", ORRERY, func() -> void:
					turn_on("orrery_done")
					if not clues.has("plate"):
						clues.append("plate")
					changed()
					sfx("bell")
					say("三颗行星“咔”地排成一线，太阳系仪顶上的灯亮了，一束光照到了右边的星图板上！铭牌上的题也记进线索本了。", "wow"))
		"chart":
			if on("chart_done"):
				show_clue("stars")
			elif not on("orrery_done"):
				say("星图板黑乎乎的，只隐约看见一格一格的方框。要是有一束光照过来就好了。", "think")
			else:
				open_puzzle("res://scripts/puzzles/nonogram.gd", STARS, func() -> void:
					turn_on("chart_done")
					if not clues.has("stars"):
						clues.append("stars")
					changed()
					say("星星连成了一个数——58！我把它画进线索本了。", "wow"))
		"starglobe":
			say("一个画满星座的天球仪。和地球仪正好相反：我们是从里面往外看星星的。")
		"stool":
			say("望远镜旁边的小板凳，坐垫都磨亮了。墨先生一定常常在这里看一整夜。")
		"door":
			if not on("door_open"):
				lock(DOOR_CODE, "天文台的门锁", _on_door, "四个转轮，上面画着小星星", _star_label)


func _on_door() -> void:
	turn_on("door_open")
	sfx("unlock")
	say("咔嗒——门开了！星星和行星一起告诉了我们答案。", "happy")
	escape()


func _star_label(ci: CanvasItem, index: int, c: Vector2) -> void:
	Art.disc(ci, c, 22, Color("26306a"), Art.INK, 3)
	Art.star(ci, c, 12 if index < 2 else 9, Color("bfe3ff") if index < 2 else Art.GOLD, Art.INK, 1.5)


func on_use(item: String, id: String) -> bool:
	if item == "lens" and id == "telescope":
		drop("lens")
		turn_on("lens_in")
		sfx("use")
		if on("dome_open"):
			say("镜片装好了！望远镜正对着窗外——点一下望远镜看看。", "happy")
		else:
			say("镜片装好了。可惜天窗还关着，什么也看不见。", "think")
		return true
	return false


func hints() -> Array:
	return [
		{"done": on("dome_open"), "spot": "panel", "puzzle": "lights", "auto": true, "tips": [
			"天窗不开，望远镜就是摆设。左边墙上那块面板，有二十五盏小灯。",
			"5 x 5 的灯阵也能用“赶灯”的办法：先随便决定第一行点哪些，然后每一行都去点“上一行还灭着的灯”正下方那一盏。最后一行全亮了就成功，不行就换一种第一行。",
			"要点的十盏：第 2 行的第 1、2 盏和第 5 盏，第 3 行第 4 盏，第 4 行第 1、4 盏，第 5 行第 1、3、4、5 盏。"]},
		{"done": on("case_open"), "spot": "case", "puzzle": "codebreak", "auto": true, "tips": [
			"书架上的镜片盒有四个转轮，旁边亮着三行以前试过的密码和小灯。",
			"7840 那一行四个空心灯：密码就是 7、8、4、0 这四个数字，只是一个都不在原来的位置上。再用另外两行决定顺序。",
			"5178 有一个实心灯：要么 7 在第三位，要么 8 在第四位。试下去只有一种排法：8、0、7、4。"]},
		{"done": on("lens_in"), "spot": "telescope", "tips": [
			"望远镜的目镜空着。把镜片装上：先点右边格子里的镜片，再点望远镜。"]},
		{"done": clues.has("view"), "spot": "telescope", "tips": [
			"镜片装好、天窗也开了，点一下望远镜，看看对面钟楼上有什么。"]},
		{"done": on("orrery_done"), "spot": "orrery", "puzzle": "quiz", "auto": true, "tips": [
			"太阳系仪的三道题，答错一道就得从头来。每道题都别急着按，先在心里（或纸上）算清楚。",
			"第一题找 4、6、10 的最小公倍数。第二题：第 9 次和第 1 次之间隔了 8 段 25 分钟。第三题：看到 9 次，中间只隔了 8 个 7 年。",
			"答案：60；1200（也就是 12:00）；66。"]},
		{"done": on("chart_done"), "spot": "chart", "puzzle": "nonogram", "auto": true, "tips": [
			"光照亮了星图板。这是一张 10 x 10 的数织：数字告诉你每一行、每一列连续的星格有几个。",
			"先填长的：第 2 行“4 2”、第 5 行“3 1 2 1”都能定下不少格子。全是“1”的行，要靠列的数字来排除。",
			"填好后星星连成两个数字：左边是 5，右边是 8，周围还点缀着四颗小星星。"]},
		{"done": on("door_open"), "spot": "door", "puzzle": "code_lock", "auto": true, "tips": [
			"望远镜里的牌子说清楚了门的密码是怎么来的。翻翻线索本，把两样东西接起来。",
			"前两位是星图上星星连成的数；后两位是三颗行星再一次同时回到起点要等的天数。",
			"58 接上 60：门的密码是 5、8、6、0。"]},
	]


func walkthrough() -> Array:
	return [
		["tap", "telescope"], ["tap", "chart"],
		["tap", "panel"], ["solve"],
		["tap", "case"], ["solve"],
		["use", "lens", "telescope"], ["tap", "telescope"],
		["tap", "orrery"], ["solve"],
		["tap", "chart"], ["solve"],
		["tap", "door"], ["solve"],
	]


static func _lcm(a: int, b: int) -> int:
	var x := a
	var y := b
	while y != 0:
		var r := x % y
		x = y
		y = r
	return a / x * b


static func selftest() -> Array:
	var errors: Array = []
	for line in Lights.check_params(DOME):
		errors.append("room21 dome: " + line)
	if Lights.fewest_taps(5, DOME.presses, "plus") != DOME.presses.size():
		errors.append("room21: the dome lamps have a shorter solution than planned")
	for line in Codebreak.check_params(CASE):
		errors.append("room21 case: " + line)
	for line in Quiz.check_params(ORRERY):
		errors.append("room21 orrery: " + line)
	for line in Nonogram.check_params(STARS):
		errors.append("room21 stars: " + line)
	# the quiz answers, worked out
	var days := 1
	for p in PERIODS:
		days = _lcm(days, int(p))
	var minutes: int = int(FIRST_LOG[0]) * 60 + int(FIRST_LOG[1]) + (LOG_NTH - 1) * LOG_EVERY
	var clock := (minutes / 60) % 24 * 100 + minutes % 60
	var age := COMET_FIRST_AGE + (COMET_TIMES - 1) * COMET_EVERY
	var answers := [days, clock, age]
	for i in 3:
		if int(ORRERY.rounds[i].answer) != answers[i]:
			errors.append("room21: orrery round %d should be %d" % [i + 1, answers[i]])
	# the star chart really shows 5 and 8
	var rows: Array = STARS.rows
	for y in 8:
		for x in 4:
			if rows[y + 1][x] != DIGIT_5[y][x] or rows[y + 1][x + 5] != DIGIT_8[y][x]:
				errors.append("room21: the star chart does not draw 58 at row %d" % (y + 2))
				return errors
	var code := [5, 8, days / 10, days % 10]
	if code != DOOR_CODE:
		errors.append("room21: the plate's rule gives %s, the door code is %s" % [str(code), str(DOOR_CODE)])
	return errors


# --------------------------------------------------------------------- drawing

func draw_room() -> void:
	backdrop("night", Color("26306a"), "metal", Color("4e5566"), 500.0, 21)
	_dome()
	_poster()
	_panel()
	_chart()
	if on("orrery_done") and not on("chart_done"):
		Art.poly(self, PackedVector2Array([Vector2(318, 372), Vector2(330, 372), Vector2(1030, 290), Vector2(830, 110)]), Color(1, 0.95, 0.7, 0.1), Art.CLEAR, 0)
	_telescope()
	_orrery()
	_star_globe()
	_case()
	_stool()
	Props.door(self, Rect2(1072, 170, 96, 320), on("door_open"), Color("3a4a7a"), "metal")


func _dome() -> void:
	# ribs of the dome
	for k in [-1, 1]:
		for j in 3:
			var x0: float = 640 + k * (260 + j * 220)
			Art.line(self, Vector2(x0, 500), Vector2(640 + k * (90 + j * 70), -20), Color("1a2250"), 6)
	var slit := Rect2(566, -40, 148, 236)
	if on("dome_open"):
		Art.grad(self, slit, Color("05081c"), Color("1a2a5a"))
		for i in 14:
			Art.sparkle(self, slit.position + Vector2(10 + Art.rnd(i * 5) * 128, 50 + Art.rnd(i * 5 + 1) * 170), 2.5 + Art.rnd(i) * 3.0, Color(1, 1, 0.9, 0.5 + 0.4 * sin(t * 2.0 + i)))
		# the opposite clock tower, far away
		Art.box(self, Rect2(612, 120, 56, 80), Color("101530"), 3, Color("2a3060"), 2)
		Art.tri(self, Vector2(606, 122), Vector2(674, 122), Vector2(640, 92), Color("101530"), Color("2a3060"), 2)
		Art.box(self, Rect2(626, 146, 28, 20), Color("e8d48a"), 2)
		Art.disc(self, Vector2(690, 30), 14, Color("fff3c4"), Color("e8d48a"), 2)
	else:
		Art.box(self, slit, Color("5a6278"), 4, Art.INK, 3)
		for k in 5:
			Art.line(self, Vector2(slit.position.x + 4, 6 + k * 40), Vector2(slit.end.x - 4, 6 + k * 40), Color("444b5e"), 4)
	draw_rect(slit, Art.INK, false, 3.0)


func _poster() -> void:
	var r := Rect2(300, 92, 160, 132)
	Art.box(self, r, Color("e8e0c8"), 6, Art.INK, 3, 4)
	Art.ctext(self, Vector2(r.get_center().x, r.position.y + 20), "月相", 20)
	for i in 8:
		var c := r.position + Vector2(24 + (i % 4) * 37, 58 + (i / 4) * 42)
		Art.disc(self, c, 13, Color("2a2a3a"), Art.CLEAR, 0)
		# the lit part: the moon minus a shadow disc sliding across it
		var shift := 26.0 * i / 4.0 if i <= 4 else -26.0 * (8 - i) / 4.0
		var moon := Art.oval_pts(c, 13, 13, 28)
		var shade := Art.oval_pts(c + Vector2(-shift, 0), 13, 13, 28)
		for part in Geometry2D.clip_polygons(moon, shade):
			if not Geometry2D.is_polygon_clockwise(part) or part.size() >= 3:
				draw_colored_polygon(part, Color("fff3c4"))
		Art.ring(self, c, 13, Art.INK, 1.5)


func _panel() -> void:
	var r := Rect2(142, 246, 130, 156)
	Art.box(self, r, Color("6a7080"), 10, Art.INK, 3)
	Art.box(self, r.grow(-10), Color("1e2236"), 6, Art.INK, 2)
	var start := Lights.start_state(5, DOME.presses, "plus")
	for i in 25:
		var c := r.position + Vector2(25 + (i % 5) * 20, 27 + (i / 5) * 20)
		var lit: bool = on("dome_open") or bool(start[i])
		Props.bulb(self, c, 6, lit, Color("bfe3ff"))
	Art.box(self, Rect2(r.position.x + 30, r.end.y - 34, 70, 18), Art.GREEN if on("dome_open") else Art.RED, 5, Art.INK, 2)
	glint(r.position + Vector2(r.size.x - 4, 6), not on("dome_open"))


func _chart() -> void:
	var r := Rect2(822, 92, 216, 206)
	Art.box(self, r.grow(6), Color("5a4a3a"), 6, Art.INK, 3)
	var lit := on("orrery_done")
	Art.box(self, r, Color("1c2448") if lit else Color("0e1124"), 4, Art.INK, 2)
	var cell := 19.0
	var o := r.position + Vector2(13, 8)
	if lit:
		Art.glow(self, r.get_center(), 150, Color(1, 0.95, 0.7, 0.18))
		for k in 11:
			Art.line(self, o + Vector2(k * cell, 0), o + Vector2(k * cell, 10 * cell), Color(1, 1, 1, 0.12), 1)
			Art.line(self, o + Vector2(0, k * cell), o + Vector2(10 * cell, k * cell), Color(1, 1, 1, 0.12), 1)
	if on("chart_done"):
		var rows: Array = STARS.rows
		for y in 10:
			for x in 10:
				if rows[y][x] == "#":
					Art.star(self, o + Vector2((x + 0.5) * cell, (y + 0.5) * cell), 7, Color("bfe3ff"), Art.CLEAR, 0)
	elif lit:
		glint(r.position + Vector2(r.size.x - 6, 6))


func _telescope() -> void:
	var base := Vector2(660, 480)
	Art.shadow(self, base + Vector2(0, 12), 80, 12)
	# pier and fork mount
	Art.poly(self, PackedVector2Array([base + Vector2(-46, 10), base + Vector2(46, 10), base + Vector2(26, -96), base + Vector2(-26, -96)]), Color("6a7080"), Art.INK, 3)
	Art.box(self, Rect2(base + Vector2(-40, -112), Vector2(80, 24)), Color("8a92a6"), 6, Art.INK, 3)
	# the tube, tilted up towards the slit
	var a := Vector2(600, 400)
	var b := Vector2(700, 168)
	var d := (b - a).normalized()
	var n := Vector2(-d.y, d.x)
	var tube := PackedVector2Array([a + n * 26, b + n * 34, b - n * 34, a - n * 26])
	Art.poly(self, tube, Color("e8e4dc"), Art.INK, 3)
	for k in [0.25, 0.6]:
		var p := a.lerp(b, k)
		Art.line(self, p + n * (28 + 6 * k), p - n * (28 + 6 * k), Color("c9a25f"), 7)
	Art.poly(self, PackedVector2Array([b + n * 38, b + n * 38 + d * 14, b - n * 38 + d * 14, b - n * 38]), Color("3a3f4e"), Art.INK, 3)
	# eyepiece at the low end
	var e := a - d * 10 + n * 18
	Art.box(self, Rect2(e - Vector2(12, 12), Vector2(24, 24)), Color("3a3f4e"), 4, Art.INK, 2)
	if on("lens_in"):
		Art.disc(self, e, 7, Color("9fd8ff"), Art.INK, 1.5)
	elif on("case_open"):
		glint(e + Vector2(14, -14))
	Art.disc(self, a.lerp(b, 0.45), 12, Color("8a92a6"), Art.INK, 2.5)


func _orrery() -> void:
	Props.table(self, Rect2(196, 430, 244, 78), Color("5a3a24"))
	var c := Vector2(318, 396)
	Art.oval(self, c + Vector2(0, 30), 70, 12, Color("c9a25f"), Art.INK, 2.5)
	Art.line(self, c + Vector2(0, 30), c, Color("c9a25f"), 6)
	var radii := [48.0, 76.0, 104.0]
	var cols := [Art.RED, Art.BLUE, Art.GOLD]
	for i in 3:
		Art.oval(self, c, radii[i], radii[i] * 0.28, Color(0, 0, 0, 0), Color("c9a25f"), 2)
	Art.glow(self, c, 40, Color(1, 0.8, 0.3, 0.5))
	Art.disc(self, c, 14, Color("ffcf4a"), Art.INK, 2.5)
	for i in 3:
		var ang := -PI * 0.5 + 0.35 if on("orrery_done") else t * (0.6 / float(PERIODS[i])) * TAU + i * 2.1
		var p := c + Vector2(cos(ang) * radii[i], sin(ang) * radii[i] * 0.28)
		Art.line(self, c, p, Color("c9a25f"), 2)
		Art.disc(self, p, 8 + i * 1.5, cols[i], Art.INK, 2)
	# brass plate on the front of the table
	Art.box(self, Rect2(286, 444, 64, 22), Color("e8c48a"), 3, Art.INK, 2)
	for k in 3:
		Art.line(self, Vector2(292, 450 + k * 5), Vector2(344 - k * 8, 450 + k * 5), Color(Art.INK, 0.5), 1.5)
	if on("orrery_done"):
		Art.glow(self, c + Vector2(0, -24), 30, Color(1, 0.95, 0.7, 0.6))
	else:
		glint(c + Vector2(110, -20))


func _star_globe() -> void:
	var c := Vector2(510, 440)
	Art.shadow(self, Vector2(510, 514), 34, 6)
	Art.line(self, Vector2(510, 512), Vector2(510, 470), Color("c9a25f"), 6)
	Art.box(self, Rect2(488, 506, 44, 10), Color("8a5529"), 3, Art.INK, 2)
	Art.disc(self, c, 34, Color("1c2a5a"), Art.INK, 3)
	for i in 9:
		Art.sparkle(self, c + Vector2(cos(i * 2.4) * (8 + i * 2.5), sin(i * 2.4) * (8 + i * 2.5)), 3, Color(1, 1, 0.9, 0.8))
	Art.arc(self, c, 42, -PI * 0.8, PI * 0.8, Color("c9a25f"), 4)


func _case() -> void:
	Art.box(self, Rect2(840, 486, 180, 14), Color("6b4526"), 3, Art.INK, 2)
	var r := Rect2(860, 392, 140, 94)
	if on("case_open"):
		Art.box(self, Rect2(r.position.x + 6, r.position.y - 40, r.size.x - 12, 46), Color("6a3a4a"), 8, Art.INK, 3)
		Art.box(self, r, Color("8a4a5a"), 8, Art.INK, 3)
		Art.box(self, r.grow(-12), Color("3a1a2a"), 6, Art.INK, 2)
		return
	Art.box(self, r, Color("8a4a5a"), 8, Art.INK, 3)
	Art.box(self, Rect2(r.position.x + 18, r.position.y + 30, 104, 36), Color("c9a25f"), 6, Art.INK, 2)
	for i in 4:
		Art.box(self, Rect2(r.position.x + 24 + i * 24, r.position.y + 35, 20, 26), Art.WHITE, 3, Art.INK, 1.5)
	for i in 3:
		Art.disc(self, Vector2(r.position.x + 30 + i * 18, r.position.y + 14), 4, Art.GOLD, Art.INK, 1)
	glint(r.end + Vector2(-4, -86))


func _stool() -> void:
	Art.shadow(self, Vector2(760, 538), 46, 7)
	for x in [728, 790]:
		Art.line(self, Vector2(x, 494), Vector2(x - 4 if x < 760 else x + 4, 536), Color("6b4526"), 7)
	Art.oval(self, Vector2(760, 492), 50, 12, Color("a8414c"), Art.INK, 3)


func draw_item(ci: CanvasItem, id: String, r: Rect2) -> void:
	if id == "lens":
		var c := r.get_center()
		Art.disc(ci, c, r.size.x * 0.38, Color("c9a25f"), Art.INK, 2.5)
		Art.disc(ci, c, r.size.x * 0.3, Color("bfe8ff"), Art.INK, 1.5)
		Art.arc(ci, c, r.size.x * 0.2, PI * 1.1, PI * 1.5, Color(1, 1, 1, 0.9), 3)


func draw_clue(ci: CanvasItem, id: String, r: Rect2) -> void:
	match id:
		"view":
			var c := r.get_center() + Vector2(0, -6)
			Art.disc(ci, c, 196, Color("05081c"), Art.INK, 4)
			for i in 20:
				Art.sparkle(ci, c + Vector2(cos(i * 1.7) * (40 + i * 7), sin(i * 1.7) * (40 + i * 7)) * 0.95, 2.5, Color(1, 1, 0.9, 0.6))
			var plate := Rect2(c.x - 180, c.y - 104, 360, 208)
			Art.box(ci, plate, Color("e8c48a"), 10, Art.INK, 3)
			Art.para(ci, plate.grow(-14), "门：四位数\n前两位：星图上星星连成的数\n后两位：三颗行星再一次\n同时回到起点要等的天数", 24, Art.INK, Art.C, true)
			Art.ring(ci, c, 196, Color("3a3f4e"), 18)
		"plate":
			var p := Rect2(r.position + Vector2(60, 20), Vector2(600, 330))
			Art.box(ci, p, Color("e8c48a"), 12, Art.INK, 3, 6)
			Art.box(ci, p.grow(-12), Color(0, 0, 0, 0), 8, Color("a8823a"), 3)
			Art.ctext(ci, Vector2(p.get_center().x, p.position.y + 42), "太阳系仪", 30)
			Art.para(ci, Rect2(p.position + Vector2(40, 80), Vector2(520, 220)), str(ORRERY.rounds[0].q), 26, Art.INK)
		"stars":
			var page := Rect2(r.position + Vector2(160, 0), Vector2(400, 396))
			Art.box(ci, page, Color("1c2448"), 10, Art.INK, 3, 6)
			var cell := 34.0
			var o := page.position + Vector2(30, 28)
			var rows: Array = STARS.rows
			for y in 10:
				for x in 10:
					if rows[y][x] == "#":
						Art.star(ci, o + Vector2((x + 0.5) * cell, (y + 0.5) * cell), 13, Color("bfe3ff"), Art.INK, 1.5)
					else:
						Art.disc(ci, o + Vector2((x + 0.5) * cell, (y + 0.5) * cell), 1.5, Color(1, 1, 1, 0.25), Art.CLEAR, 0)
			Art.text(ci, Vector2(page.end.x + 20, page.get_center().y), "= 58", 40, Art.INK)
