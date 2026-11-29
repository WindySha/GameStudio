extends "res://scripts/room_kit.gd"
## Room 15 - the underground dock (chapter three, ages 12 and up: the hardest so far).
## Calendar (today is 12 June) + notice board (two tide tables: 11 June, the red herring,
## and 12 June; low tides 12 h 25 min apart) + the dock clock (10:05) -> the next low tide
## is 15:45 -> typed into the harbour master's booth -> boat key.
## Quay (sokoban, 3 crates, 22 pushes) -> the crane swings over an oar.
## Water-gate wheels (3 linked rings, 10 presses) -> the gate opens.
## Key + oar on the boat, gate open -> row away down the underground river.

const Sokoban = preload("res://scripts/puzzles/sokoban.gd")
const Rings = preload("res://scripts/puzzles/rings.gd")
const Quiz = preload("res://scripts/puzzles/quiz.gd")

const TODAY := 12                     # 12 June
## Tide tables on the board: [day of June, first low tide hour, minute].
const TABLES := [[11, 2, 55], [12, 3, 20]]
const GAP_MIN := 12 * 60 + 25         # between two low tides
const CLOCK := [10, 5]                # the dock clock
const DEPART := 1545
const BOOTH := {"title": "码头管理员的窗口", "help": "管理员留了一块牌子：“下一次低潮时开船。”",
	"rounds": [{"q": "地下河的隧道很低，只有低潮时小船才钻得过去。\n请输入下一次低潮的时间，船就在那时出发。\n（四位数：小时在前、分钟在后，例如 9 点 05 分写 0905）",
		"answer": 1545, "note": "看看码头的挂钟、日历和布告栏"}]}
const QUAY := {"title": "码头装货", "min_pushes": 22,
	"help": "把三只货箱都推到红圈标记上（就是码头上画锚的地方）。只能推，不能拉！",
	"floor": Color("b8b0a0"), "crate": Color("b5814a"),
	"map": ["########", "#.#  @ #", "#. $## #", "# # $ ##", "# $    #", "#  #.  #", "########"],
	"solution": "LLDLLDDRRRDRRULLLLDLUUURRDULLDDRRRDRRULULDLLLUURRDRDLLDLUU"}
const GATE := {"count": 3, "n": 6, "start": [3, 4, 4], "links": [[1, 1, 0], [0, 1, 2], [2, 0, 1]],
	"title": "水闸的转轮", "help": "三个按钮都会同时转动好几圈。让三圈的金色记号都转到最上面的红箭头下，水闸就会打开！"}


func room_items() -> Dictionary:
	return {
		"boatkey": {"name": "船钥匙", "desc": "一把系着软木塞的钥匙，掉进水里也不会沉。"},
		"oar": {"name": "船桨", "desc": "一支木头船桨。没有它，小船可划不动。"},
	}


func room_clues() -> Dictionary:
	return {"calendar": "墙上的日历", "tides": "布告栏上的潮汐表"}


func intro() -> String:
	return "叮咚——是水声！这里是地下河上的一个小码头。一条小船拴在岸边，可是前面的水闸关着，船也被锁住了。"


func setup() -> void:
	animated = true
	add_spot("calendar", Rect2(140, 70, 96, 120))
	add_spot("clock", Rect2(250, 64, 104, 104))
	add_spot("board", Rect2(372, 64, 210, 170))
	add_spot("lamp", Rect2(600, 60, 60, 100))
	add_spot("booth", Rect2(130, 230, 210, 270))
	add_spot("quay", Rect2(360, 300, 290, 200))
	add_spot("crane", Rect2(680, 40, 120, 250))
	add_spot("wheels", Rect2(820, 210, 140, 180))
	add_spot("tunnel", Rect2(980, 90, 190, 400))
	add_spot("bollard", Rect2(560, 470, 70, 70))
	add_spot("water", Rect2(140, 570, 470, 70))
	add_spot("boat", Rect2(640, 530, 340, 110))


func on_tap(id: String) -> void:
	match id:
		"calendar":
			show_clue("calendar")
		"clock":
			say("码头的挂钟：现在是 %d 点 %02d 分。" % CLOCK)
		"board":
			show_clue("tides")
		"lamp":
			say("墙上的煤油灯照着水面，水面上的光一闪一闪的。")
		"water":
			say("地下河的水凉凉的，还能看见几条透明的小鱼游过去。", "wow")
		"bollard":
			say("小船的缆绳拴在系船柱上，绳结打得结结实实。")
		"crane":
			say("一台老吊车，钩子空荡荡地晃着。" if on("quay_done") else "一台老吊车，钩子上挂着一支船桨。可是吊臂被货箱挡住了，转不过来。")
		"booth":
			if on("booth_done"):
				say("管理员的窗口关上了，牌子上写着：“祝你一路顺风！”")
			else:
				open_puzzle(QUIZ, BOOTH, func() -> void:
					turn_on("booth_done")
					sfx("open")
					give("boatkey")
					say("窗口里的小抽屉弹了出来，里面是一把【船钥匙】！", "happy"))
		"quay":
			if on("quay_done"):
				say("三只货箱都整整齐齐地放在锚标上。")
			else:
				open_puzzle("res://scripts/puzzles/sokoban.gd", QUAY, func() -> void:
					turn_on("quay_done")
					sfx("gear")
					give("oar")
					say("货箱都放好了，吊臂终于能转过来了！钩子把【船桨】送到了你手里。", "happy"))
		"wheels":
			if on("gate_open"):
				say("水闸已经升起来了，水哗哗地流进了隧道。")
			else:
				open_puzzle("res://scripts/puzzles/rings.gd", GATE, func() -> void:
					turn_on("gate_open")
					sfx("water")
					say("轰隆隆——水闸升起来了！隧道口打开了。", "wow"))
		"tunnel":
			say("隧道口很低，水闸已经打开了。" if on("gate_open") else "地下河流进一条低低的隧道，隧道口被一道铁水闸挡住了。", "normal" if on("gate_open") else "think")
		"boat":
			if not on("unchained"):
				say("小船被一条铁链锁在岸边，锁上有个钥匙孔。", "think")
			elif not on("oar_in"):
				say("小船的锁打开了，可是船里没有桨。", "think")
			elif not on("gate_open"):
				say("前面的水闸还关着，船出不去。", "think")
			else:
				turn_on("sailed")
				sfx("water")
				say("坐稳啦！小船顺着地下河，慢慢划进了隧道……", "happy")
				escape()


func on_use(item: String, id: String) -> bool:
	if item == "boatkey" and id == "boat":
		drop("boatkey")
		turn_on("unchained")
		sfx("unlock")
		say("咔嗒——铁链松开了！", "happy")
		return true
	if item == "oar" and id == "boat":
		drop("oar")
		turn_on("oar_in")
		sfx("use")
		say("船桨放进小船里了。", "happy")
		return true
	return false


func hints() -> Array:
	return [
		{"done": clues.has("calendar"), "spot": "calendar", "tips": ["墙上挂着一本日历，先看看今天是几号。"]},
		{"done": clues.has("tides"), "spot": "board", "tips": ["布告栏上贴着潮汐表，点开看看。"]},
		{"done": on("booth_done"), "spot": "booth", "puzzle": "quiz", "auto": true, "tips": [
			"日历上今天是 6 月 12 日。布告栏上有两张潮汐表，6 月 11 日那张是昨天的，没有用！",
			"今天第一次低潮是 3:20。再过 12 小时 25 分就是第二次低潮。挂钟现在是 10:05，第一次低潮已经过去了。",
			"3:20 加 12 小时 25 分是 15:45。在窗口输入 1545。"]},
		{"done": on("quay_done"), "spot": "quay", "puzzle": "sokoban", "auto": true, "tips": [
			"码头上的货箱挡住了吊车。把三只货箱都推到红圈标记上，推错了可以按“撤销”。",
			"左上角的两个红圈在一条窄窄的死胡同里：先把一只箱子一直推到最里面那个红圈，再推第二只进去。千万别把箱子推进没有红圈的墙角。",
			"这一关最少要推 22 次。实在推不动，就让咕咕演示一遍。"]},
		{"done": on("gate_open"), "spot": "wheels", "puzzle": "rings", "auto": true, "tips": [
			"水闸旁边有三个转轮，每个按钮会同时转动好几圈。按钮只能顺时针转，转过头就要再转一整圈。",
			"按钮按的先后顺序不要紧，要紧的是每个按钮按几下。先数一数每一圈离红箭头还差几格。",
			"答案：第一个按钮按 5 下，第二个按 3 下，第三个按 2 下（先按哪个都行）。"]},
		{"done": on("unchained"), "spot": "boat", "tips": ["用船钥匙打开铁链：先点船钥匙，再点小船。"]},
		{"done": on("oar_in"), "spot": "boat", "tips": ["把船桨放进小船：先点船桨，再点小船。"]},
		{"done": on("sailed"), "spot": "boat", "tips": ["水闸开了，船也准备好了。点一下小船，出发吧！"]},
	]


func walkthrough() -> Array:
	return [
		["tap", "calendar"], ["tap", "clock"], ["tap", "board"], ["tap", "booth"], ["solve"],
		["tap", "quay"], ["solve"], ["tap", "wheels"], ["solve"],
		["use", "boatkey", "boat"], ["use", "oar", "boat"], ["tap", "boat"],
	]


## The next low tide after the clock's time on today's table.
static func next_low_tide(day: int) -> int:
	for tb: Array in TABLES:
		if int(tb[0]) == day:
			var now := int(CLOCK[0]) * 60 + int(CLOCK[1])
			var low := int(tb[1]) * 60 + int(tb[2])
			while low <= now:
				low += GAP_MIN
			return (low / 60) * 100 + low % 60
	return -1


static func selftest() -> Array:
	var errors: Array = []
	if next_low_tide(TODAY) != DEPART:
		errors.append("room15: the next low tide is %d, the booth wants %d" % [next_low_tide(TODAY), DEPART])
	if int(BOOTH.rounds[0].answer) != DEPART:
		errors.append("room15: the booth's answer is not the departure time")
	if next_low_tide(TODAY - 1) == DEPART:
		errors.append("room15: yesterday's table gives the same answer, the red herring is harmless")
	for line in Quiz.check_params(BOOTH):
		errors.append("room15 booth: " + line)
	for line in Sokoban.check_params(QUAY):
		errors.append("room15 quay: " + line)
	for line in Rings.check_params(GATE):
		errors.append("room15 gate: " + line)
	if Rings.fewest_presses(GATE) != 10:
		errors.append("room15: the water gate needs %d presses, the hint says 10" % Rings.fewest_presses(GATE))
	return errors


# --------------------------------------------------------------------- drawing

func draw_room() -> void:
	backdrop("bricks", Color("455866"), "stone", Color("6d6f74"), 500.0, 15)
	Art.grad(self, Rect2(-640, -400, 2560, 600), Color(0.04, 0.06, 0.12, 0.5), Color(0.04, 0.06, 0.12, 0.0))
	# water drips on the wall
	for i in 6:
		var x := 150.0 + i * 190.0
		var y := fmod(t * 60.0 + i * 70.0, 420.0) + 40.0
		Art.oval(self, Vector2(x, y), 3, 5, Color(0.7, 0.85, 1.0, 0.5), Art.CLEAR, 0)
	_water()
	_tunnel()
	_calendar(self, Rect2(146, 76, 84, 108))
	glint(Vector2(226, 80), not clues.has("calendar"))
	_clock()
	_board(self, Rect2(378, 70, 198, 156))
	glint(Vector2(570, 76), not clues.has("tides"))
	_lamp()
	_booth()
	_quay()
	_crane()
	_wheels()
	_bollard()
	_boat()


func _water() -> void:
	Art.grad(self, Rect2(-640, 560, 2560, 400), Color("2e5f7a"), Color("16324a"))
	draw_rect(Rect2(-640, 556, 2560, 8), Color("5a5c62"))
	for i in 14:
		var x := -40.0 + i * 100.0 + sin(t * 1.3 + i) * 10.0
		var y := 600.0 + (i % 3) * 30.0
		Art.arc(self, Vector2(x, y), 18, PI * 1.15, PI * 1.85, Color(1, 1, 1, 0.25), 3)
	# little fish
	var fx := fmod(t * 40.0, 600.0) + 160.0
	Art.oval(self, Vector2(fx, 612), 10, 4, Color(0.85, 0.95, 1.0, 0.5), Art.CLEAR, 0)
	Art.tri(self, Vector2(fx - 10, 612), Vector2(fx - 18, 607), Vector2(fx - 18, 617), Color(0.85, 0.95, 1.0, 0.5), Art.CLEAR, 0)


func _tunnel() -> void:
	var r := Rect2(990, 110, 170, 452)
	Art.poly(self, Props._arch_pts(r.grow(14)), Color("5a6670"), Art.INK, 4)
	Art.poly(self, Props._arch_pts(r), Color("0e1620"), Art.INK, 3)
	Art.grad(self, Rect2(r.position.x + 6, 450, r.size.x - 12, 106), Color("1e3f56"), Color("16324a"))
	if on("gate_open"):
		Art.glow(self, Vector2(r.get_center().x, 400), 120, Color(0.4, 0.7, 1.0, 0.2))
		var gy := r.position.y + 30.0
		for i in 7:
			Art.line(self, Vector2(r.position.x + 20 + i * 22, gy), Vector2(r.position.x + 20 + i * 22, gy + 60), Color("5a5a66"), 5)
		Art.line(self, Vector2(r.position.x + 10, gy + 60), Vector2(r.end.x - 10, gy + 60), Color("5a5a66"), 6)
	else:
		for i in 7:
			var x := r.position.x + 20 + i * 22
			Art.line(self, Vector2(x, r.position.y + 90), Vector2(x, 560), Art.INK, 7)
			Art.line(self, Vector2(x, r.position.y + 90), Vector2(x, 560), Color("7a7a86"), 3)
		for y in [r.position.y + 150, 420.0, 520.0]:
			Art.line(self, Vector2(r.position.x + 6, y), Vector2(r.end.x - 6, y), Art.INK, 7)
			Art.line(self, Vector2(r.position.x + 6, y), Vector2(r.end.x - 6, y), Color("7a7a86"), 3)


static func _calendar(ci: CanvasItem, r: Rect2) -> void:
	Art.box(ci, r, Art.WHITE, 6, Art.INK, 3, 4)
	Art.box(ci, Rect2(r.position, Vector2(r.size.x, r.size.y * 0.28)), Art.RED, 6, Art.INK, 3)
	Art.ctext(ci, Vector2(r.get_center().x, r.position.y + r.size.y * 0.14), "6 月", int(r.size.y * 0.16), Art.WHITE)
	Art.ctext(ci, Vector2(r.get_center().x, r.position.y + r.size.y * 0.6), str(TODAY), int(r.size.y * 0.4), Art.INK)
	for k in 2:
		Art.disc(ci, Vector2(r.position.x + r.size.x * (0.3 + 0.4 * k), r.position.y + 2), maxf(3.0, r.size.x * 0.05), Color("9aa3b5"), Art.INK, 1.5)


func _clock() -> void:
	var c := Vector2(302, 116)
	Art.disc(self, c, 46, Color("8a5529"), Art.INK, 3)
	Art.disc(self, c, 38, Color("fffaf0"), Art.INK, 2)
	for i in 12:
		var a := TAU * i / 12.0 - PI / 2
		Art.line(self, c + Vector2(cos(a), sin(a)) * 30, c + Vector2(cos(a), sin(a)) * 35, Art.INK, 2)
	var mins := float(CLOCK[1])
	var hrs := float(CLOCK[0] % 12) + mins / 60.0
	var ha := TAU * hrs / 12.0 - PI / 2
	var ma := TAU * mins / 60.0 - PI / 2
	Art.line(self, c, c + Vector2(cos(ha), sin(ha)) * 20, Art.INK, 5)
	Art.line(self, c, c + Vector2(cos(ma), sin(ma)) * 30, Art.INK, 3)
	Art.disc(self, c, 4, Art.RED, Art.INK, 1.5)


static func _board(ci: CanvasItem, r: Rect2) -> void:
	Art.box(ci, r, Color("8a6a4a"), 6, Art.INK, 3)
	Art.box(ci, r.grow(-8), Color("c9a77a"), 4, Art.INK, 2)
	for k in 2:
		var p := Rect2(r.position.x + 16 + k * 92, r.position.y + 18, 80, 108)
		Art.box(ci, p, Color("f8f4e8") if k == 1 else Color("e8e0cc"), 3, Art.INK, 2)
		Art.ctext(ci, Vector2(p.get_center().x, p.position.y + 14), "潮汐表", 14, Art.INK)
		for j in 5:
			Art.line(ci, p.position + Vector2(10, 32 + j * 14), p.position + Vector2(p.size.x - 10, 32 + j * 14), Color(Art.INK, 0.4), 2)
		Art.disc(ci, Vector2(p.get_center().x, p.position.y + 2), 4, Art.RED if k == 1 else Art.BLUE, Art.INK, 1.5)


func _lamp() -> void:
	var c := Vector2(630, 112)
	var flick := 0.9 + 0.1 * sin(t * 6.0)
	Art.glow(self, c, 150 * flick, Color(1, 0.8, 0.45, 0.3))
	Art.line(self, Vector2(608, 140), Vector2(630, 140), Art.INK, 4)
	Art.box(self, Rect2(c.x - 14, c.y - 24, 28, 40), Color(1, 0.85, 0.5, 0.8), 6, Art.INK, 2.5)
	Art.oval(self, c, 5, 9 * flick, Art.GOLD, Art.ORANGE, 1.5)


func _booth() -> void:
	var r := Rect2(140, 250, 190, 250)
	Art.shadow(self, Vector2(r.get_center().x, r.end.y + 4), 110, 10)
	Art.wood(self, r, Color("6a7a5a"), 30, true, 5)
	draw_rect(r, Art.INK, false, 3.0)
	Art.poly(self, PackedVector2Array([r.position + Vector2(-16, 0), r.position + Vector2(r.size.x + 16, 0), r.position + Vector2(r.size.x * 0.5, -40)]), Color("a5443a"), Art.INK, 3)
	var win := Rect2(r.position.x + 30, r.position.y + 40, r.size.x - 60, 80)
	if on("booth_done"):
		Art.box(self, win, Color("5a4a3a"), 4, Art.INK, 3)
		for k in 5:
			Art.line(self, Vector2(win.position.x, win.position.y + 10 + k * 15), Vector2(win.end.x, win.position.y + 10 + k * 15), Color("3a2a1a"), 3)
	else:
		Art.box(self, win, Color("fff2b8"), 4, Art.INK, 3)
		Art.glow(self, win.get_center(), 70, Color(1, 0.9, 0.5, 0.3))
		glint(Vector2(win.end.x - 6, win.position.y + 6))
	Art.box(self, Rect2(r.position.x + 20, r.position.y + 130, r.size.x - 40, 40), Color("f8f1dc"), 3, Art.INK, 2)
	Art.ctext(self, Vector2(r.get_center().x, r.position.y + 150), "管理员", 22, Art.INK)
	Art.box(self, Rect2(r.position.x + 20, r.position.y + 124, r.size.x - 40, 8), Color("8a5a3a"), 2, Art.INK, 2)


func _quay() -> void:
	# anchor marks on the stones, crates on top until the quay puzzle is done
	var marks := [Vector2(410, 470), Vector2(500, 486), Vector2(590, 470)]
	for m: Vector2 in marks:
		_anchor(self, m, 0.5, Color(1, 1, 1, 0.35))
	if on("quay_done"):
		for m: Vector2 in marks:
			Props.crate(self, Rect2(m - Vector2(36, 50), Vector2(72, 64)), Color("b5814a"))
	else:
		Props.crate(self, Rect2(370, 330, 80, 70), Color("b5814a"))
		Props.crate(self, Rect2(470, 380, 76, 66), Color("a87440"))
		Props.crate(self, Rect2(560, 330, 80, 70), Color("c58f4f"))
		glint(Vector2(640, 326))


static func _anchor(ci: CanvasItem, c: Vector2, s: float, col: Color) -> void:
	Art.ring(ci, c + Vector2(0, -30) * s, 8 * s, col, 4 * s)
	Art.line(ci, c + Vector2(0, -22) * s, c + Vector2(0, 26) * s, col, 5 * s)
	Art.line(ci, c + Vector2(-16, -12) * s, c + Vector2(16, -12) * s, col, 5 * s)
	Art.arc(ci, c + Vector2(0, 4) * s, 22 * s, 0.2, PI - 0.2, col, 5 * s)


func _crane() -> void:
	Art.box(self, Rect2(730, 160, 24, 340), Color("b5652a"), 3, Art.INK, 3)
	for k in 6:
		Art.line(self, Vector2(732, 170 + k * 54), Vector2(752, 196 + k * 54), Color("8a4a1a"), 3)
	var swing := 0.0 if on("quay_done") else sin(t * 1.2) * 0.04
	var tip := Vector2(690, 60)
	Art.line(self, Vector2(742, 170), tip, Art.INK, 12)
	Art.line(self, Vector2(742, 170), tip, Color("c9752a"), 7)
	var hook := tip + Vector2(sin(swing) * 120, 120)
	Art.line(self, tip, hook, Art.INK, 2.5)
	Art.arc(self, hook + Vector2(0, 10), 10, 0, PI * 1.3, Color("9a9aa8"), 4)
	if not on("quay_done"):
		_oar(self, hook + Vector2(0, 22), 0.9, 1.2)


static func _oar(ci: CanvasItem, p: Vector2, s: float, rot := 0.0) -> void:
	ci.draw_set_transform(p, rot, Vector2.ONE * s)
	Art.box(ci, Rect2(-50, -4, 70, 8), Color("c58f4f"), 3, Art.INK, 2)
	Art.oval(ci, Vector2(32, 0), 18, 9, Color("d9a05f"), Art.INK, 2)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _wheels() -> void:
	var r := Rect2(830, 220, 120, 160)
	Art.box(self, r, Color("5a6070"), 10, Art.INK, 3)
	var cols := [Color("f4a77a"), Color("8fd68f"), Color("8fb8f0")]
	var c := r.get_center() + Vector2(0, -12)
	for i in 3:
		var rad := 46.0 - i * 13.0
		Art.disc(self, c, rad, cols[2 - i], Art.INK, 2.5)
	Art.disc(self, c, 8, Art.GOLD, Art.INK, 2)
	var marks := GATE.start if not on("gate_open") else [0, 0, 0]
	for i in 3:
		var a := TAU * float(marks[i]) / 6.0 - PI / 2
		var rad2 := 14.0 + i * 13.0
		Art.disc(self, c + Vector2(cos(a), sin(a)) * rad2, 4, Art.GOLD, Art.INK, 1.5)
	Art.tri(self, c + Vector2(-6, -56), c + Vector2(6, -56), c + Vector2(0, -46), Art.RED, Art.INK, 1.5)
	for k in 3:
		Art.disc(self, Vector2(r.position.x + 30 + k * 30, r.end.y - 18), 9, Color("c9ced6"), Art.INK, 2)
	glint(Vector2(r.end.x - 4, r.position.y + 6), not on("gate_open"))


func _bollard() -> void:
	var c := Vector2(594, 520)
	Art.box(self, Rect2(c.x - 16, c.y - 30, 32, 40), Color("3a3a42"), 8, Art.INK, 3)
	Art.oval(self, c + Vector2(0, -30), 20, 7, Color("4a4a52"), Art.INK, 2.5)
	if not on("sailed"):
		var end := Vector2(700, 590) if not on("unchained") else Vector2(690, 560)
		Art.path(self, PackedVector2Array([c + Vector2(10, -16), c + Vector2(60, 30), end]), Color("c9a77a"), 4)


func _boat() -> void:
	var bob := sin(t * 1.6) * 3.0
	var base := Vector2(810, 600 + bob)
	var hull := PackedVector2Array([base + Vector2(-160, -30), base + Vector2(160, -30), base + Vector2(120, 22), base + Vector2(-130, 22)])
	Art.poly(self, hull, Color("a5443a"), Art.INK, 3)
	Art.line(self, base + Vector2(-156, -22), base + Vector2(156, -22), Color("f2e8d0"), 5)
	Art.box(self, Rect2(base + Vector2(-90, -44), Vector2(30, 14)), Color("8a5a3a"), 3, Art.INK, 2)
	Art.box(self, Rect2(base + Vector2(40, -44), Vector2(30, 14)), Color("8a5a3a"), 3, Art.INK, 2)
	if on("oar_in"):
		_oar(self, base + Vector2(-10, -40), 1.0, -0.15)
	if not on("unchained"):
		Art.path(self, PackedVector2Array([base + Vector2(-150, -26), base + Vector2(-190, -10), base + Vector2(-210, -40)]), Color("7a7a86"), 4)
		Props.lockbox(self, Rect2(base + Vector2(-200, -30), Vector2(26, 24)), Color("c9a25f"), false)


func draw_item(ci: CanvasItem, id: String, r: Rect2) -> void:
	var k := r.size.x / 70.0
	var c := r.get_center()
	match id:
		"boatkey":
			ci.draw_set_transform(c, -0.6, Vector2.ONE)
			Art.key(ci, Vector2(8, 0) * k, 0.7 * k, Color("c9ced6"))
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			Art.box(ci, Rect2(c + Vector2(-30, 8) * k, Vector2(16, 20) * k), Color("d9b07a"), 4, Art.INK, 2)
		"oar":
			_oar(ci, c + Vector2(-4, 4) * k, 0.65 * k, -0.7)


func draw_clue(ci: CanvasItem, id: String, r: Rect2) -> void:
	match id:
		"calendar":
			_calendar(ci, Rect2(r.get_center().x - 130, r.position.y + 10, 260, 330))
			Art.ctext(ci, Vector2(r.get_center().x, r.end.y - 30), "星期三。日历每天撕一页，最上面这页就是今天。", 22, Color("7a6a8c"))
		"tides":
			var b := Rect2(r.position + Vector2(10, 0), Vector2(700, 396))
			Art.box(ci, b, Color("c9a77a"), 12, Art.INK, 3, 6)
			for k in TABLES.size():
				var tb: Array = TABLES[k]
				var p := Rect2(b.position.x + 30 + k * 330, b.position.y + 26, 310, 250)
				Art.box(ci, p, Color("e8e0cc") if k == 0 else Color("fbf7ec"), 6, Art.INK, 2.5)
				Art.disc(ci, Vector2(p.get_center().x, p.position.y + 4), 7, Art.BLUE if k == 0 else Art.RED, Art.INK, 2)
				Art.ctext(ci, Vector2(p.get_center().x, p.position.y + 40), "6 月 %d 日 潮汐表" % int(tb[0]), 26)
				var low := int(tb[1]) * 60 + int(tb[2])
				var rows := [["第一次低潮", low], ["第一次高潮", low + 372], ["第二次低潮", -1]]
				for j in rows.size():
					var y := p.position.y + 100 + j * 50
					Art.text(ci, Vector2(p.position.x + 24, y), str(rows[j][0]), 24)
					var v := int(rows[j][1])
					var txt := "%d:%02d" % [v / 60, v % 60] if v >= 0 else "？"
					Art.text(ci, Vector2(p.end.x - 100, y), txt, 26, Color("3a6ad0"))
			var note := Rect2(b.position.x + 120, b.end.y - 100, 460, 80)
			Art.box(ci, note, Color("fff7c8"), 4, Art.INK, 2)
			Art.para(ci, note.grow(-12), "每两次低潮之间，相隔 12 小时 25 分钟。", 24, Art.INK, Art.C, true)
