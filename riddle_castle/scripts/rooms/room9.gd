extends "res://scripts/room_kit.gd"
## Room 9 - the castle kitchen (chapter two).
## Price board made of spaghetti (matchsticks, move one) -> the counter drawer -> oven mitt.
## Mitt on the hot pot -> share 12 litres of soup into two 6-litre portions with the 9- and
## 4-litre pans (jugs) -> a key at the bottom of the pot -> the pantry.
## Pantry: guest list (14 names, 2 crossed out = 12 guests) + recipe for 4 (3 eggs, 200 g
## flour) -> ingredient cabinet (quiz: 9 eggs, 3 bags of 250 g) -> cake batter.
## Batter in the oven -> digital timer: wall clock 2:35 + 15 + 40 + 15 minutes = 3:45 ->
## the cake has the door key baked inside -> door.

const ClockSet = preload("res://scripts/puzzles/clock_set.gd")
const Matches = preload("res://scripts/puzzles/matches.gd")
const Jugs = preload("res://scripts/puzzles/jugs_n.gd")
const Quiz = preload("res://scripts/puzzles/quiz.gd")
const CodeLock = preload("res://scripts/puzzles/code_lock.gd")

const MATCHES := {"equation": "12+9=4", "moves": 1, "answers": ["12-8=4"], "title": "意大利面算式",
	"help": "这道算式是用意大利面摆的。只挪动一根面条，让它变成对的！"}
const SOUP := {"caps": [12, 9, 4], "start": [12, 0, 0], "goal": {"state": [6, 6, 0]}, "title": "平分一锅汤",
	"help": "两位客人要一样多：大锅留 6 升，9 升的桶里也装 6 升"}
## The recipe (for RECIPE_PEOPLE people) and the steps in the oven, in minutes.
const RECIPE_PEOPLE := 4
const RECIPE_EGGS := 3
const RECIPE_FLOUR := 200
const BAG := 250
const OVEN_STEPS := [15, 40, 15]
const CLOCK_NOW := [2, 35]
## The guest list: [name, crossed out].
const GUESTS := [["阿福", false], ["小雪", false], ["大熊", false], ["橙子", true], ["老马", false], ["丁丁", false],
	["米粒", false], ["阿杰", true], ["豆芽", false], ["小满", false], ["石头", false], ["花卷", false],
	["青青", false], ["胖虎", false]]
const CABINET := {"title": "食材柜的秤", "help": "按今晚的客人数，算出要拿多少食材",
	"rounds": [
		{"q": "今晚的蛋糕要让每位客人吃到一份。按菜谱，一共要放几个鸡蛋？", "answer": 9,
			"note": "看看墙上的菜谱和门后的客人名单"},
		{"q": "面粉一袋 250 克。做今晚的蛋糕，至少要拆开几袋面粉？", "answer": 3}]}
const TIMER_CODE := [3, 4, 5]


func room_items() -> Dictionary:
	return {
		"mitt": {"name": "隔热手套", "desc": "厚厚的棉手套，拿烫东西不怕烫手。"},
		"pantrykey": {"name": "储藏室钥匙", "desc": "钥匙上挂着一个小小的胡萝卜木牌。"},
		"batter": {"name": "蛋糕面糊", "desc": "一盆搅好的面糊，香喷喷的，就差烤了。"},
		"doorkey": {"name": "大门钥匙", "desc": "从蛋糕里烤出来的钥匙，还热乎乎的。"},
	}


func room_clues() -> Dictionary:
	return {"recipe": "墙上的菜谱", "guests": "门后的客人名单"}


func intro() -> String:
	return "好香啊！这是城堡的大厨房，炉子上还炖着汤。墨先生在菜谱下面写着：“想出去？先请客人吃顿饭吧。”"


func setup() -> void:
	animated = true
	add_spot("pans", Rect2(150, 22, 220, 64))
	add_spot("board", Rect2(140, 92, 240, 160))
	add_spot("counter", Rect2(130, 360, 270, 140))
	add_spot("recipe", Rect2(760, 100, 110, 140))
	add_spot("clock", Rect2(888, 70, 100, 100))
	add_spot("hood", Rect2(470, 110, 250, 80))
	add_spot("pot", Rect2(500, 196, 190, 120))
	add_spot("oven", Rect2(480, 360, 230, 140))
	add_spot("pantry", Rect2(870, 196, 150, 304))
	add_spot("guests", Rect2(886, 230, 70, 90), func() -> bool: return on("pantry_open"))
	add_spot("cabinet", Rect2(960, 290, 60, 200), func() -> bool: return on("pantry_open"))
	add_spot("cat", Rect2(280, 540, 160, 90))
	add_spot("door", Rect2(1062, 160, 108, 340))


func on_tap(id: String) -> void:
	match id:
		"pans":
			say("一排铜锅擦得亮亮的，能照出咕咕的脸。")
		"board":
			if on("board_done"):
				say("意大利面算式变对了：12 − 8 = 4。")
			else:
				open_puzzle("res://scripts/puzzles/matches.gd", MATCHES, func() -> void:
					turn_on("board_done")
					sfx("open")
					say("算式对了！灶台下面的抽屉“咔”地弹了出来。", "happy"))
		"counter":
			if not on("board_done"):
				say("灶台下的抽屉卡住了，上面贴着字条：“先把算式摆对。”", "think")
			elif not on("got_mitt"):
				turn_on("got_mitt")
				give("mitt")
				say("抽屉里有一副【隔热手套】。", "happy")
			else:
				say("抽屉里只剩几根牙签。")
		"recipe":
			show_clue("recipe")
		"clock":
			say("墙上的挂钟滴答滴答地走着。")
		"hood":
			say("大烟囱罩。汤的香味全从这里飘走了，真可惜。")
		"pot":
			if on("soup_done"):
				say("汤已经分好了，两份一样多。")
			elif on("mitt_on"):
				_open_soup()
			else:
				say("大锅里有 12 升热汤，烫得直冒烟！得戴上手套才能端。旁边放着一个 9 升的桶和一个 4 升的小锅。", "think")
		"oven":
			if on("cake_done"):
				say("烤箱还暖烘烘的，蛋糕已经烤好了。")
			elif on("batter_in"):
				_open_timer()
			else:
				say("烤箱是空的，门上有一个电子定时钟。先准备点东西放进去吧。", "think")
		"pantry":
			if on("pantry_open"):
				say("储藏室里凉飕飕的。门后贴着名单，右边是食材柜。")
			else:
				say("储藏室的门锁着，钥匙孔旁边画着一根胡萝卜。", "think")
		"guests":
			show_clue("guests")
		"cabinet":
			if on("cabinet_done"):
				say("食材都拿出来了。")
			else:
				open_puzzle(QUIZ, CABINET, func() -> void:
					turn_on("cabinet_done")
					give("batter")
					say("食材柜打开了！把鸡蛋和面粉搅一搅，做成了一盆【蛋糕面糊】。", "happy"))
		"cat":
			say("一只橘猫守着空碗：“喵——”它说它要一份汤。咕咕说：先救我们出去吧！")
		"door":
			if not on("door_open"):
				sfx("wrong")
				say("厨房的大门锁着。钥匙会藏在哪里呢？", "think")


func _open_soup() -> void:
	open_puzzle("res://scripts/puzzles/jugs_n.gd", SOUP, func() -> void:
		turn_on("soup_done")
		give("pantrykey")
		say("汤分好了！大锅见底的时候，露出了一把挂着胡萝卜木牌的【储藏室钥匙】。", "wow"))


func _open_timer() -> void:
	lock(TIMER_CODE, "烤箱定时钟", func() -> void:
		turn_on("cake_done")
		give("doorkey")
		sfx("bell")
		say("叮！蛋糕烤好了。切开一看——里面竟然烤着一把【大门钥匙】！", "wow"),
		"把定时钟拨到蛋糕出炉的时刻：几时几分", _timer_label)


func _timer_label(ci: CanvasItem, index: int, c: Vector2) -> void:
	Art.box(ci, Rect2(c - Vector2(26, 18), Vector2(52, 36)), Color("2a2d38"), 8, Art.INK, 2)
	Art.ctext(ci, c, "时" if index == 0 else "分", 22, Color("7cf2c8"))


func on_use(item: String, id: String) -> bool:
	if item == "mitt" and id == "pot":
		drop("mitt")
		turn_on("mitt_on")
		sfx("use")
		say("戴上手套，可以端汤了。", "happy")
		_open_soup()
		return true
	if item == "pantrykey" and id == "pantry":
		drop("pantrykey")
		turn_on("pantry_open")
		sfx("unlock")
		say("储藏室打开了！门后贴着一张客人名单，右边是食材柜。", "happy")
		return true
	if item == "batter" and id == "oven":
		drop("batter")
		turn_on("batter_in")
		sfx("use")
		say("面糊放进烤箱了。定时钟要拨到蛋糕出炉的时刻。", "normal")
		_open_timer()
		return true
	if item == "doorkey" and id == "door":
		drop("doorkey")
		turn_on("door_open")
		sfx("unlock")
		say("咔嗒——门开了！走之前，咕咕偷偷给橘猫留了一碗汤。", "happy")
		escape()
		return true
	return false


func hints() -> Array:
	return [
		{"done": on("board_done"), "spot": "board", "puzzle": "matches", "auto": true, "tips": [
			"左上角的黑板上，用意大利面摆了一道错的算式。只能挪一根面条。",
			"12 + 9 = 4 怎么也不对。如果把加号变成减号呢？加号上那根竖着的面条可以挪到别处去。",
			"把加号竖着的那根面条挪到 9 的左下角，9 就变成了 8：12 − 8 = 4。"]},
		{"done": on("got_mitt"), "spot": "counter", "tips": ["灶台下面的抽屉弹出来了，看看里面有什么。"]},
		{"done": on("mitt_on"), "spot": "pot", "tips": ["汤锅太烫了。先点右边格子里的手套，再点汤锅。"]},
		{"done": on("soup_done"), "spot": "pot", "puzzle": "jugs_n", "auto": true, "tips": [
			"倒汤只能“倒空”或者“倒满”。想让装满的 9 升桶里剩下 6 升，就要从桶里倒出 3 升——如果小锅里先有 1 升，再从桶里把它倒满，正好倒出 3 升！",
			"先把桶倒满 9 升，再从桶里倒满 4 升小锅两次，桶里就剩 1 升。倒回大锅、把 1 升挪进小锅，再装满桶，从桶里补满小锅……",
			"依次：大锅倒进桶，桶倒进小锅，小锅倒回大锅，桶倒进小锅，小锅倒回大锅，桶倒进小锅，大锅倒进桶，桶倒进小锅，小锅倒回大锅。"]},
		{"done": on("pantry_open"), "spot": "pantry", "tips": ["用储藏室钥匙开门：先点钥匙，再点储藏室的门。"]},
		{"done": clues.has("recipe"), "spot": "recipe", "tips": ["墙上贴着一张蛋糕菜谱，点开看看。"]},
		{"done": clues.has("guests"), "spot": "guests", "tips": ["储藏室的门后贴着一张客人名单。"]},
		{"done": on("cabinet_done"), "spot": "cabinet", "puzzle": "quiz", "auto": true, "tips": [
			"菜谱是 4 人份的。先数清楚今晚来几位客人——名单上被划掉的人不来了哦！",
			"名单上 14 个名字，划掉 2 个，一共 12 位客人，是菜谱的 3 倍。鸡蛋：3 × 3 = 9 个。",
			"面粉：200 克 × 3 = 600 克。一袋 250 克，两袋只有 500 克不够，要拆开 3 袋。答案是 9 和 3。"]},
		{"done": on("batter_in"), "spot": "oven", "tips": ["把蛋糕面糊放进烤箱：先点面糊，再点烤箱。"]},
		{"done": on("cake_done"), "spot": "oven", "puzzle": "code_lock", "auto": true, "tips": [
			"出炉时刻 = 现在的时间 + 菜谱上烤箱的三步一共几分钟。现在几点了？看看墙上的挂钟。",
			"挂钟上时针在 2 和 3 之间，分针指着 7，所以现在是 2 点 35 分。三步一共 15 + 40 + 15 = 70 分钟。",
			"2 点 35 分再过 70 分钟：先过 25 分钟到 3 点整，再过 45 分钟，是 3 点 45 分。定时钟拨到 3、4、5。"]},
		{"done": on("door_open"), "spot": "door", "tips": ["用大门钥匙开门：先点钥匙，再点门。"]},
	]


func walkthrough() -> Array:
	return [
		["tap", "recipe"], ["tap", "board"], ["solve"], ["tap", "counter"],
		["use", "mitt", "pot"], ["solve"], ["use", "pantrykey", "pantry"],
		["tap", "guests"], ["tap", "cabinet"], ["solve"],
		["use", "batter", "oven"], ["solve"], ["use", "doorkey", "door"],
	]


static func guest_count() -> int:
	var n := 0
	for g: Array in GUESTS:
		if not g[1]:
			n += 1
	return n


static func selftest() -> Array:
	var errors: Array = []
	var guests := guest_count()
	if guests % RECIPE_PEOPLE != 0:
		errors.append("room9: %d guests is not a whole number of recipes" % guests)
	var times := guests / RECIPE_PEOPLE
	var eggs := RECIPE_EGGS * times
	var bags := ceili(float(RECIPE_FLOUR * times) / BAG)
	if CABINET.rounds[0].answer != eggs or CABINET.rounds[1].answer != bags:
		errors.append("room9: the cabinet expects %s, the recipe gives %d eggs and %d bags" % [str([CABINET.rounds[0].answer, CABINET.rounds[1].answer]), eggs, bags])
	if (RECIPE_FLOUR * times) % BAG == 0:
		errors.append("room9: the flour fits the bags exactly, the rounding-up twist is lost")
	var total := CLOCK_NOW[0] * 60 + CLOCK_NOW[1]
	for m in OVEN_STEPS:
		total += m
	var h := (total / 60 - 1) % 12 + 1
	var code := [h, (total % 60) / 10, total % 10]
	if code != TIMER_CODE:
		errors.append("room9: the cake is ready at %s, the timer code is %s" % [str(code), str(TIMER_CODE)])
	for line in Matches.check_params(MATCHES):
		errors.append("room9 matches: " + line)
	for line in Jugs.check_params(SOUP):
		errors.append("room9 soup: " + line)
	if Jugs.fewest_moves(SOUP) < 8:
		errors.append("room9: the soup is shared too quickly")
	for line in Quiz.check_params(CABINET):
		errors.append("room9 cabinet: " + line)
	return errors


# --------------------------------------------------------------------- drawing

func draw_room() -> void:
	backdrop("tiles", Color("dbe8ee"), "stone", Color("9c8f80"), 500.0, 9)
	# a band of blue tiles and a little pattern
	draw_rect(Rect2(-640, 330, 2560, 18), Color("4d7fb8"))
	for i in 64:
		var x := -640.0 + i * 52.0 + 26.0
		Art.disc(self, Vector2(x, 339), 4, Color("dbe8ee"), Art.CLEAR, 0)
	_pans()
	_board()
	_counter()
	_recipe_sheet()
	ClockSet.draw_face(self, Vector2(938, 120), 46, CLOCK_NOW[0], CLOCK_NOW[1])
	_stove()
	_pantry()
	_cat()
	Props.door(self, Rect2(1072, 170, 96, 320), on("door_open"), Color("a8693a"), "wood")


func _pans() -> void:
	Art.line(self, Vector2(150, 30), Vector2(370, 30), Color("6b4526"), 6)
	for i in 4:
		var c := Vector2(180 + i * 56, 66)
		Art.line(self, Vector2(c.x, 30), Vector2(c.x, 44), Art.INK, 3)
		Art.disc(self, c, 18 + (i % 2) * 4, Color("d9874a"), Art.INK, 3)
		Art.disc(self, c, 11 + (i % 2) * 3, Color("e8a066"), Art.CLEAR, 0)


func _board() -> void:
	var inner := Props.chalkboard(self, Rect2(140, 92, 240, 150))
	Art.ctext(self, Vector2(inner.get_center().x, inner.position.y + 18), "今日特价", 18, Color(1, 1, 1, 0.75))
	# the spaghetti sum drawn small (12+9=4, or 12-8=4 once solved)
	var txt := "12-8=4" if on("board_done") else "12+9=4"
	var x := inner.position.x + 22
	for ch in txt:
		_mini_glyph(Vector2(x, inner.position.y + 46), ch)
		x += 30
	glint(Vector2(372, 98), not on("board_done"))


## A tiny spaghetti glyph (decoration only; the puzzle draws the real thing).
func _mini_glyph(p: Vector2, ch: String) -> void:
	var col := Color("f2d27a")
	var segs := {"0": "abcdef", "1": "bc", "2": "abged", "3": "abgcd", "4": "fgbc", "5": "afgcd", "6": "afgedc",
		"7": "abc", "8": "abcdefg", "9": "abcdfg"}
	var w := 16.0
	var h := 18.0
	if ch == "+" or ch == "-":
		Art.line(self, p + Vector2(0, h), p + Vector2(w, h), col, 4)
		if ch == "+":
			Art.line(self, p + Vector2(w * 0.5, h - 8), p + Vector2(w * 0.5, h + 8), col, 4)
		return
	if ch == "=":
		Art.line(self, p + Vector2(0, h - 5), p + Vector2(w, h - 5), col, 4)
		Art.line(self, p + Vector2(0, h + 5), p + Vector2(w, h + 5), col, 4)
		return
	var pos := {"a": [Vector2(0, 0), Vector2(w, 0)], "b": [Vector2(w, 0), Vector2(w, h)], "c": [Vector2(w, h), Vector2(w, h * 2)],
		"d": [Vector2(0, h * 2), Vector2(w, h * 2)], "e": [Vector2(0, h), Vector2(0, h * 2)], "f": [Vector2(0, 0), Vector2(0, h)],
		"g": [Vector2(0, h), Vector2(w, h)]}
	for s in str(segs.get(ch, "")):
		Art.line(self, p + pos[s][0], p + pos[s][1], col, 4)


func _counter() -> void:
	Art.shadow(self, Vector2(265, 502), 140, 10)
	Art.box(self, Rect2(130, 372, 270, 128), Color("b98a57"), 6, Art.INK, 3)
	Art.box(self, Rect2(124, 360, 282, 20), Color("e4ddd0"), 4, Art.INK, 3)
	Art.box(self, Rect2(140, 452, 120, 40), Color("a8763f"), 4, Art.INK, 2)
	Art.box(self, Rect2(270, 452, 120, 40), Color("a8763f"), 4, Art.INK, 2)
	if on("board_done"):
		Art.box(self, Rect2(150, 392, 230, 54), Color("3a2a1e"), 4, Art.INK, 2)
		Art.box(self, Rect2(146, 420, 238, 44), Color("c99a60"), 6, Art.INK, 3)
		if not on("got_mitt"):
			Art.oval(self, Vector2(230, 418), 34, 16, Color("ef5b5b"), Art.INK, 2.5)
			Art.oval(self, Vector2(290, 416), 34, 16, Color("ef5b5b"), Art.INK, 2.5)
			glint(Vector2(330, 400))
	else:
		Art.box(self, Rect2(146, 392, 238, 50), Color("c99a60"), 6, Art.INK, 3)
		Art.box(self, Rect2(240, 410, 50, 12), Art.GOLD, 5, Art.INK, 2)
	# jars on the counter
	for i in 3:
		var jc := Vector2(170 + i * 46, 344)
		Art.box(self, Rect2(jc - Vector2(16, 18), Vector2(32, 36)), Color(0.85, 0.95, 1.0, 0.8), 6, Art.INK, 2)
		Art.box(self, Rect2(jc - Vector2(16, 24), Vector2(32, 10)), [Art.RED, Art.GREEN, Art.GOLD][i], 3, Art.INK, 2)


func _recipe_sheet() -> void:
	Props.paper(self, Vector2(815, 170), Vector2(96, 130), -0.04, Color("fffaf0"))
	Art.ctext(self, Vector2(815, 120), "蛋糕", 18, Art.RED.darkened(0.2))
	Art.disc(self, Vector2(815, 106), 5, Art.RED, Art.INK, 2)
	glint(Vector2(860, 108), not clues.has("recipe"))


func _stove() -> void:
	# hood and chimney
	Art.poly(self, PackedVector2Array([Vector2(500, 110), Vector2(690, 110), Vector2(730, 186), Vector2(460, 186)]), Color("8a8f9c"), Art.INK, 3)
	Art.box(self, Rect2(560, -40, 70, 152), Color("7a7f8c"), 4, Art.INK, 3)
	# the range
	Art.shadow(self, Vector2(595, 502), 140, 10)
	Art.box(self, Rect2(470, 320, 250, 180), Color("3a3d48"), 10, Art.INK, 3)
	Art.box(self, Rect2(462, 312, 266, 18), Color("5a5f6c"), 6, Art.INK, 3)
	for x in [500.0, 690.0]:
		Art.disc(self, Vector2(x, 344), 8, Color("c9ced6"), Art.INK, 2)
	# the oven door with a window and the digital timer
	var od := Rect2(492, 372, 206, 118)
	Art.box(self, od, Color("4a4e5c"), 8, Art.INK, 3)
	var win := Rect2(516, 404, 158, 70)
	Art.box(self, win, Color("1e1a1a") if not on("batter_in") else Color("6a3a1a"), 6, Art.INK, 2)
	if on("batter_in") and not on("cake_done"):
		Art.glow(self, win.get_center(), 90, Color(1, 0.55, 0.2, 0.45))
	if on("cake_done") or on("batter_in"):
		Art.oval(self, win.get_center() + Vector2(0, 14), 44, 14, Color("e8b86a") if on("cake_done") else Color("f4e2b0"), Art.INK, 2)
	Art.box(self, Rect2(560, 378, 70, 22), Color("13202a"), 4, Art.INK, 2)
	var shown := "%d:%d%d" % TIMER_CODE if on("cake_done") else "0:00"
	Art.ctext(self, Vector2(595, 389), shown, 16, Color("7cf2c8"))
	# pot (or the two portions once shared)
	if on("soup_done"):
		Art.box(self, Rect2(512, 252, 80, 62), Color("8a8f9c"), 10, Art.INK, 3)
		Art.box(self, Rect2(604, 262, 74, 52), Color("c9ced6"), 10, Art.INK, 3)
		Art.oval(self, Vector2(552, 256), 36, 8, Color("e8a066"), Art.INK, 2)
		Art.oval(self, Vector2(641, 266), 33, 7, Color("e8a066"), Art.INK, 2)
	else:
		Art.box(self, Rect2(520, 228, 150, 86), Color("8a8f9c"), 14, Art.INK, 3)
		Art.oval(self, Vector2(595, 232), 72, 14, Color("e8a066"), Art.INK, 3)
		for side in [-1, 1]:
			Art.box(self, Rect2(595 + side * 82 - 8, 246, 16, 22), Color("5a5f6c"), 4, Art.INK, 2)
		for i in 3:
			var sx := 560.0 + i * 34.0
			var rise := fmod(t * 30.0 + i * 20.0, 60.0)
			Art.arc(self, Vector2(sx + sin(t * 2.0 + i) * 4.0, 210 - rise), 8, PI * 0.2, PI * 1.2, Color(1, 1, 1, 0.6 - rise / 120.0), 3)
		glint(Vector2(676, 226), not on("mitt_on"))


func _pantry() -> void:
	var r := Rect2(880, 206, 130, 290)
	Art.box(self, r.grow(8), Color("6b4526"), 8, Art.INK, 3)
	if on("pantry_open"):
		draw_rect(r, Color("2c3a44"))
		# shelves and the ingredient cabinet inside
		for k in 3:
			Art.box(self, Rect2(r.position.x + 4, r.position.y + 70 + k * 72, r.size.x - 8, 8), Color("8a5529"), 2, Art.INK, 1.5)
		Art.box(self, Rect2(962, 300, 50, 186), Color("c99a60") if not on("cabinet_done") else Color("e6d2a8"), 4, Art.INK, 2.5)
		if not on("cabinet_done"):
			Art.disc(self, Vector2(987, 380), 10, Color("c9ced6"), Art.INK, 2)
			glint(Vector2(1006, 300))
		# the door swung open, with the guest list on its back
		Art.poly(self, PackedVector2Array([Vector2(880, 206), Vector2(860, 222), Vector2(860, 480), Vector2(880, 496)]), Color("a8693a"), Art.INK, 3)
		Art.box(self, Rect2(890, 236, 60, 80), Color("fffaf0"), 3, Art.INK, 2)
		for k in 5:
			Art.line(self, Vector2(898, 250 + k * 12), Vector2(942 - (k % 2) * 10, 250 + k * 12), Color("9aa3b5"), 2)
		glint(Vector2(950, 236), not clues.has("guests"))
		Art.box(self, Rect2(900, 410, 36, 50), Color("fff4dc"), 6, Art.INK, 2)
		Art.ctext(self, Vector2(918, 436), "面", 16, Art.INK)
	else:
		Art.box(self, r, Color("a8693a"), 4, Art.INK, 3)
		for k in 2:
			Art.box(self, Rect2(r.position.x + 14, r.position.y + 18 + k * 140, r.size.x - 28, 122), Color("b98a57"), 6, Color("8a5529"), 2)
		Art.disc(self, Vector2(r.position.x + 22, r.get_center().y + 10), 8, Art.GOLD, Art.INK, 2)
		_carrot(Vector2(r.position.x + 22, r.get_center().y - 26), 0.6)


func _carrot(c: Vector2, s: float) -> void:
	Art.tri(self, c + Vector2(-7, -10) * s, c + Vector2(7, -10) * s, c + Vector2(0, 18) * s, Art.ORANGE, Art.INK, 2)
	Art.line(self, c + Vector2(0, -10) * s, c + Vector2(-5, -20) * s, Art.GREEN, 3)
	Art.line(self, c + Vector2(0, -10) * s, c + Vector2(5, -20) * s, Art.GREEN, 3)


func _cat() -> void:
	var c := Vector2(330, 594)
	Art.shadow(self, c + Vector2(20, 32), 70, 8)
	Art.oval(self, c + Vector2(60, 26), 24, 9, Color("c9ced6"), Art.INK, 2.5)
	Art.oval(self, c, 34, 26, Color("f2a65a"), Art.INK, 3)
	Art.disc(self, c + Vector2(-26, -22), 18, Color("f2a65a"), Art.INK, 3)
	Art.tri(self, c + Vector2(-40, -32), c + Vector2(-36, -50), c + Vector2(-26, -36), Color("f2a65a"), Art.INK, 2.5)
	Art.tri(self, c + Vector2(-20, -36), c + Vector2(-12, -50), c + Vector2(-10, -30), Color("f2a65a"), Art.INK, 2.5)
	var blink := fmod(t, 4.0) < 0.15
	for ex in [-32, -20]:
		if blink:
			Art.line(self, c + Vector2(ex - 3, -24), c + Vector2(ex + 3, -24), Art.INK, 2)
		else:
			Art.disc(self, c + Vector2(ex, -24), 2.5, Art.INK, Art.CLEAR, 0)
	Art.path(self, PackedVector2Array([c + Vector2(30, 10), c + Vector2(50, -6 + sin(t * 3.0) * 5.0), c + Vector2(44, -26)]), Color("f2a65a"), 7)


func draw_item(ci: CanvasItem, id: String, r: Rect2) -> void:
	var k := r.size.x / 70.0
	var c := r.get_center()
	match id:
		"mitt":
			Art.oval(ci, c + Vector2(-2, 6) * k, 20 * k, 24 * k, Color("ef5b5b"), Art.INK, 2.5)
			Art.oval(ci, c + Vector2(18, -6) * k, 8 * k, 13 * k, Color("ef5b5b"), Art.INK, 2.5)
			Art.box(ci, Rect2(c + Vector2(-20, 22) * k, Vector2(36, 10) * k), Art.CREAM, 3 * k, Art.INK, 2)
		"pantrykey":
			ci.draw_set_transform(c, -0.6, Vector2.ONE)
			Art.key(ci, Vector2(4, 0) * k, 0.75 * k, Color("c9ced6"))
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"batter":
			Art.oval(ci, c + Vector2(0, 10) * k, 28 * k, 14 * k, Color("c9ced6"), Art.INK, 2.5)
			Art.oval(ci, c + Vector2(0, 4) * k, 24 * k, 8 * k, Color("f4e2b0"), Art.INK, 2)
			Art.line(ci, c + Vector2(6, 2) * k, c + Vector2(22, -24) * k, Color("8a5529"), 5 * k)
		"doorkey":
			ci.draw_set_transform(c, -0.6, Vector2.ONE)
			Art.key(ci, Vector2(4, 0) * k, 0.85 * k, Art.GOLD)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func draw_clue(ci: CanvasItem, id: String, r: Rect2) -> void:
	match id:
		"recipe":
			var p := Rect2(r.position + Vector2(80, 0), Vector2(560, 392))
			Art.box(ci, p, Color("fffaf0"), 8, Art.INK, 3, 8)
			Art.ctext(ci, Vector2(p.get_center().x, p.position.y + 36), "墨先生的蛋糕（%d 人份）" % RECIPE_PEOPLE, 30, Art.RED.darkened(0.2))
			Art.para(ci, Rect2(p.position + Vector2(40, 70), Vector2(480, 130)),
				"鸡蛋 %d 个    面粉 %d 克\n牛奶一杯    糖一勺" % [RECIPE_EGGS, RECIPE_FLOUR], 26, Art.INK)
			Art.line(ci, p.position + Vector2(40, 172), p.position + Vector2(520, 172), Color("d9d2bd"), 2)
			Art.para(ci, Rect2(p.position + Vector2(40, 186), Vector2(480, 190)),
				"烤箱三步：\n第一步：预热 %d 分钟\n第二步：放进去烤 %d 分钟\n第三步：关火再焖 %d 分钟，就可以出炉啦！" % OVEN_STEPS, 26, Art.INK)
		"guests":
			var p2 := Rect2(r.position + Vector2(150, 0), Vector2(420, 392))
			Art.box(ci, p2, Color("fffaf0"), 8, Art.INK, 3, 8)
			Art.ctext(ci, Vector2(p2.get_center().x, p2.position.y + 32), "今晚的客人", 28)
			for i in GUESTS.size():
				var col := i / 7
				var row := i % 7
				var pos := p2.position + Vector2(70 + col * 170, 80 + row * 42)
				Art.text(ci, pos, str(GUESTS[i][0]), 26)
				if GUESTS[i][1]:
					Art.line(ci, pos + Vector2(-8, 0), pos + Vector2(Art.text_width(str(GUESTS[i][0]), 26) + 8, 0), Art.RED, 4)
			Art.text(ci, p2.position + Vector2(40, p2.size.y - 22), "（划掉的说有事，不来了）", 20, Color("8a7a9c"))
