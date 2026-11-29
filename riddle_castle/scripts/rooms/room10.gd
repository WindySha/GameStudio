extends "res://scripts/room_kit.gd"
## Room 10 - the glass greenhouse (chapter two).
## Valve box (pipes 6 x 5, two outlets) -> water reaches the sprinkler over the flower bed
## and the tap. The bed blooms: six flowers with 1, 1, 2, 3, 5, 8 petals (each is the sum of
## the two before it).
## Seed safe (code-breaking, 3 different digits: 2-0-5) -> a magic seed. The empty can is
## filled at the tap; seed + water in the big pot -> a beanstalk up to the roof, where the
## gate key hangs. The garden gate: padlock (key) + flower lock (quiz: the first eight
## flowers have 54 petals in all, the 12th flower has 144).

const Pipes = preload("res://scripts/puzzles/pipes.gd")
const Codebreak = preload("res://scripts/puzzles/codebreak.gd")
const Quiz = preload("res://scripts/puzzles/quiz.gd")

const PIPES := {"cols": 6, "rows": 5, "tiles": "LTLLLLLLLLLILILLLLLLILIIIITLTT",
	"start": [3, 3, 1, 0, 0, 0, 2, 2, 1, 2, 2, 1, 2, 0, 0, 2, 2, 1, 0, 1, 1, 3, 2, 2, 2, 2, 0, 1, 1, 1],
	"solution": [-1, -1, -1, -1, 1, 2, -1, -1, -1, 1, 3, 0, -1, -1, 1, 3, -1, 0, -1, -1, 0, 1, 1, 1, 1, 1, 3, 3, -1, -1],
	"source": [0, 4, 3], "sinks": [[5, 2, 1], [5, 3, 1]], "title": "温室的水阀箱",
	"help": "点水管让它转动。让水从左下角的总阀，流到右边的两个出水口"}
const SAFE := {"length": 3, "symbols": 10, "distinct": true, "secret": [2, 0, 5],
	"rows": [[[7, 1, 6], 0, 0], [[2, 5, 1], 1, 1], [[0, 4, 3], 0, 1], [[2, 7, 4], 1, 0], [[0, 3, 2], 0, 2]],
	"title": "种子保险箱", "help": "三个数字各不相同。看看以前试过的密码和它们亮的灯，推出真正的密码"}
## Petals of the six flowers in the bed (each flower = the two before it added up).
const BED := [1, 1, 2, 3, 5, 8]
const GATE := {"title": "花瓣锁", "help": "墨先生的花圃一直往右种下去……",
	"rounds": [
		{"q": "照花圃的规律一直种下去：第 1 朵到第 8 朵花，一共有几片花瓣？", "answer": 54},
		{"q": "那么，第 12 朵花有几片花瓣？", "answer": 144}]}


func room_items() -> Dictionary:
	return {
		"can": {"name": "空喷壶", "desc": "一只绿色的喷壶，里面一滴水也没有。"},
		"canfull": {"name": "满满的喷壶", "desc": "装满了清水，沉甸甸的。"},
		"seed": {"name": "神奇种子", "desc": "一颗亮闪闪的种子，纸包上写着：“浇一次水，长到天上。”"},
		"gatekey": {"name": "花园门钥匙", "desc": "钥匙柄上缠着一圈细细的豆藤。"},
	}


func room_clues() -> Dictionary:
	return {"bed": "开花的花圃"}


func intro() -> String:
	return "哇，一间玻璃温室！花都蔫了，土也干裂了。墨先生的木牌上写着：“让花开起来，答案就在花瓣里。”"


func setup() -> void:
	animated = true
	add_spot("valve", Rect2(140, 140, 130, 150))
	add_spot("thermo", Rect2(300, 110, 60, 170))
	add_spot("hive", Rect2(410, 70, 100, 100))
	add_spot("tap", Rect2(130, 310, 160, 190))
	add_spot("can", Rect2(296, 520, 110, 90), func() -> bool: return not on("got_can"))
	add_spot("bed", Rect2(330, 380, 420, 150))
	add_spot("pot", Rect2(770, 350, 150, 150))
	add_spot("safe", Rect2(890, 250, 120, 120))
	add_spot("beam", Rect2(740, 20, 200, 90), func() -> bool: return on("stalk") and not on("got_gatekey"))
	add_spot("gate", Rect2(1062, 160, 108, 340))


func on_tap(id: String) -> void:
	match id:
		"valve":
			if on("water"):
				say("水管都接好了，哗哗地流着水。")
			else:
				open_puzzle("res://scripts/puzzles/pipes.gd", PIPES, func() -> void:
					turn_on("water")
					sfx("water")
					say("哗——水流起来了！喷头给花圃浇上了水，水龙头也有水了。", "wow"))
		"thermo":
			say("温度计指着 28 度。花喜欢暖和，咕咕的电路板也喜欢。")
		"hive":
			say("一个小蜂箱，蜜蜂嗡嗡地进进出出。它们数花瓣比谁都快。")
		"tap":
			if on("water"):
				say("水龙头哗哗地流着清水。")
			else:
				say("拧开水龙头，一滴水也没有。水管好像在左边那个水阀箱里断开了。", "think")
		"can":
			turn_on("got_can")
			give("can")
			say("捡到一只【空喷壶】。", "happy")
		"bed":
			if on("water"):
				show_clue("bed")
			else:
				say("花圃里的六朵花全都蔫了，花苞紧紧闭着。它们渴坏了。", "think")
		"pot":
			if on("stalk"):
				say("豆藤一直长到了玻璃屋顶上，叶子比咕咕还大！")
			elif on("planted"):
				say("种子已经种下了，可是土干巴巴的。", "think")
			else:
				say("一只空空的大花盆，土很松软，像是在等一颗种子。", "think")
		"safe":
			if on("safe_open"):
				say("保险箱空了。")
			else:
				open_puzzle("res://scripts/puzzles/codebreak.gd", SAFE, func() -> void:
					turn_on("safe_open")
					give("seed")
					sfx("open")
					say("保险箱开了！里面是一包【神奇种子】。", "happy"))
		"beam":
			turn_on("got_gatekey")
			give("gatekey")
			say("顺着豆藤看上去，屋顶的横梁上挂着一把【花园门钥匙】！拿到了。", "wow")
		"gate":
			if not on("gate_unlocked"):
				sfx("wrong")
				say("花园门上挂着一把大挂锁，旁边还有一个刻着花瓣的数字锁。", "think")
			else:
				if not clues.has("bed"):
					say("花瓣锁要问花瓣的事。先让花圃里的花开起来吧。", "think")
				open_puzzle(QUIZ, GATE, func() -> void:
					turn_on("gate_open")
					sfx("unlock")
					say("花瓣锁“咔”地弹开了，花园门开了！", "happy")
					escape())


func _grow() -> void:
	if on("planted") and on("watered"):
		turn_on("stalk")
		sfx("pop")
		say("种子“噗”地冒出芽，豆藤一路长到了玻璃屋顶！屋顶上好像挂着什么。", "wow")


func on_use(item: String, id: String) -> bool:
	if item == "can" and id == "tap":
		if not on("water"):
			say("水龙头没有水。先修好左边的水阀箱。", "think")
			return true
		drop("can")
		give("canfull")
		sfx("water")
		say("喷壶装满了水。", "happy")
		return true
	if item == "seed" and id == "pot":
		drop("seed")
		turn_on("planted")
		sfx("use")
		say("种子种进了大花盆。", "normal")
		_grow()
		return true
	if item == "canfull" and id == "pot":
		drop("canfull")
		turn_on("watered")
		sfx("water")
		say("给大花盆浇透了水。", "normal")
		_grow()
		return true
	if (item == "can" or item == "canfull") and id == "bed":
		say("花圃有喷头浇水，用不着喷壶。", "think")
		return true
	if item == "gatekey" and id == "gate":
		drop("gatekey")
		turn_on("gate_unlocked")
		sfx("unlock")
		say("大挂锁打开了！还剩一把花瓣锁。点花园门试试。", "happy")
		return true
	return false


func hints() -> Array:
	return [
		{"done": on("water"), "spot": "valve", "puzzle": "pipes", "auto": true, "tips": [
			"花都渴坏了，水龙头也没水。点开左边墙上的水阀箱，把水管接起来。",
			"水从左下角流进来，要同时流到右边的两个出水口。先接通一条，再找那块能分岔的三通管。",
			"水先沿着最下面一行往右流，在第 3 格的三通管分成两路：一路往上、一级一级拐到右上角再往下，流到上面的出水口；另一路往右、再往上，流到下面的出水口。还不行就再点一次灯泡，看咕咕演示。"]},
		{"done": clues.has("bed"), "spot": "bed", "tips": ["花开了！点花圃，看看每朵花各有几片花瓣。"]},
		{"done": on("safe_open"), "spot": "safe", "puzzle": "codebreak", "auto": true, "tips": [
			"保险箱上记着以前试过的五次密码。实心灯 = 数字对、位置也对；空心圈 = 数字对，位置不对。",
			"第一行 7、1、6 一个灯都没亮，这三个数字都不在密码里。第五行 0、3、2 有两个空心圈……",
			"密码是 2、0、5。可以对一对：拿 2、0、5 去比每一行，亮的灯都正好对得上。"]},
		{"done": on("got_can"), "spot": "can", "tips": ["水龙头下面的地上有一只空喷壶，捡起来。"]},
		{"done": on("watered"), "spot": "tap", "tips": [
			"大花盆要种子，也要水。先用喷壶去水龙头接满水：点喷壶，再点水龙头。",
			"装满水以后，点满满的喷壶，再点大花盆。"]},
		{"done": on("planted"), "spot": "pot", "tips": ["把神奇种子种进大花盆：点种子，再点花盆。"]},
		{"done": on("got_gatekey"), "spot": "beam", "tips": ["豆藤长到屋顶了，看看横梁上挂着什么。"]},
		{"done": on("gate_unlocked"), "spot": "gate", "tips": ["用花园门钥匙打开大挂锁：点钥匙，再点花园门。"]},
		{"done": on("gate_open"), "spot": "gate", "puzzle": "quiz", "auto": true, "tips": [
			"花瓣的数字有规律：1、1、2、3、5、8……你看出来后面一朵和前面两朵的关系了吗？",
			"每朵花的花瓣数 = 前面两朵加起来。接着是 13、21、34、55、89、144。前 8 朵一共：1 + 1 + 2 + 3 + 5 + 8 + 13 + 21。",
			"前 8 朵一共 54 片；第 12 朵有 144 片。"]},
	]


func walkthrough() -> Array:
	return [
		["tap", "bed"], ["tap", "valve"], ["solve"], ["tap", "bed"],
		["tap", "safe"], ["solve"], ["tap", "can"], ["use", "can", "tap"],
		["use", "seed", "pot"], ["use", "canfull", "pot"], ["tap", "beam"],
		["use", "gatekey", "gate"], ["tap", "gate"], ["solve"],
	]


static func petals(k: int) -> int:
	var a := 1
	var b := 1
	for i in range(2, k):
		var c := a + b
		a = b
		b = c
	return b if k > 1 else 1


static func selftest() -> Array:
	var errors: Array = []
	for i in BED.size():
		if BED[i] != petals(i + 1):
			errors.append("room10: flower %d has %d petals, the rule says %d" % [i + 1, BED[i], petals(i + 1)])
	var first8 := 0
	for k in range(1, 9):
		first8 += petals(k)
	if GATE.rounds[0].answer != first8 or GATE.rounds[1].answer != petals(12):
		errors.append("room10: the gate expects %s, the flowers give %d and %d" % [str([GATE.rounds[0].answer, GATE.rounds[1].answer]), first8, petals(12)])
	for line in Pipes.check_params(PIPES):
		errors.append("room10 pipes: " + line)
	for line in Codebreak.check_params(SAFE):
		errors.append("room10 safe: " + line)
	for line in Quiz.check_params(GATE):
		errors.append("room10 gate: " + line)
	return errors


# --------------------------------------------------------------------- drawing

func draw_room() -> void:
	Art.grad(self, Rect2(-640, -400, 2560, 900), Color("9fd8f0"), Color("e8f6e8"))
	backdrop("plain", Color(0, 0, 0, 0), "dirt", Color("8a6a4a"), 500.0, 10)
	_glass()
	_valve_box()
	_thermometer()
	_hive()
	_tap()
	if not on("got_can"):
		_can(self, Vector2(350, 576), 1.0, false)
		glint(Vector2(392, 536))
	_bed()
	_pot()
	_safe()
	Props.door(self, Rect2(1072, 170, 96, 320), on("gate_open"), Color("4f8a5a"), "metal")
	if not on("gate_unlocked"):
		Art.padlock(self, Vector2(1100, 330), 0.9, Art.GOLD)


func _glass() -> void:
	# white glazing bars over the sky, a sloping roof line and hanging plants
	for i in range(-6, 22):
		var x := i * 96.0
		Art.line(self, Vector2(x, -40), Vector2(x, 492), Color(1, 1, 1, 0.9), 6)
	for y in [110.0, 250.0, 380.0]:
		Art.line(self, Vector2(-640, y), Vector2(1920, y), Color(1, 1, 1, 0.9), 5)
	for i in 30:
		var p := Vector2(-600 + Art.rnd(i * 5 + 10) * 2400, 20 + Art.rnd(i * 5 + 11) * 300)
		Art.line(self, p, p + Vector2(18, -18), Color(1, 1, 1, 0.5), 3)
	Art.box(self, Rect2(-640, 486, 2560, 16), Color("e8e8e0"), 2, Art.INK, 2)
	for x in [560.0, 680.0]:
		Art.line(self, Vector2(x, 0), Vector2(x, 60), Color("6b8a5a"), 3)
		for k in 6:
			Art.oval(self, Vector2(x + (k % 2) * 14 - 7, 30 + k * 10), 10, 6, Color("5cb85c"), Art.INK, 1.5)


func _valve_box() -> void:
	var r := Rect2(150, 150, 110, 130)
	Art.box(self, r, Color("7a8f9c"), 10, Art.INK, 3)
	Art.box(self, r.grow(-10), Color("a8b8c4"), 6, Art.INK, 2)
	Props.pipe(self, PackedVector2Array([Vector2(205, 280), Vector2(205, 310)]), 12, Color("9aa3b5"))
	var wheel := Vector2(205, 210)
	Art.disc(self, wheel, 30, Art.RED if not on("water") else Art.GREEN, Art.INK, 3)
	for k in 4:
		var a := TAU * k / 4.0 + (t * 2.0 if on("water") else 0.0)
		Art.line(self, wheel, wheel + Vector2(cos(a), sin(a)) * 26, Art.INK, 4)
	Art.disc(self, wheel, 8, Color("c9ced6"), Art.INK, 2)
	glint(Vector2(256, 156), not on("water"))


func _thermometer() -> void:
	Art.box(self, Rect2(312, 120, 36, 150), Art.WHITE, 16, Art.INK, 3)
	Art.box(self, Rect2(325, 140, 10, 100), Color("eeeeee"), 5, Art.INK, 1.5)
	draw_rect(Rect2(326, 180, 8, 60), Art.RED)
	Art.disc(self, Vector2(330, 250), 11, Art.RED, Art.INK, 2)
	for k in 5:
		Art.line(self, Vector2(338, 146 + k * 20), Vector2(344, 146 + k * 20), Art.INK, 2)


func _hive() -> void:
	Art.line(self, Vector2(460, 20), Vector2(460, 80), Art.INK, 3)
	Art.oval(self, Vector2(460, 120), 42, 44, Color("e8b84a"), Art.INK, 3)
	for k in 3:
		Art.arc(self, Vector2(460, 104 + k * 18), 38 - k * 4, 0.2, PI - 0.2, Color("c9922a"), 3)
	Art.disc(self, Vector2(460, 140), 7, Color("4a3a20"), Art.INK, 2)
	for i in 2:
		var b := Vector2(460 + cos(t * 2.5 + i * 3.0) * 60, 130 + sin(t * 3.4 + i) * 30)
		Art.oval(self, b, 7, 5, Art.GOLD, Art.INK, 1.5)
		Art.oval(self, b + Vector2(0, -6), 4, 3, Color(1, 1, 1, 0.8), Art.INK, 1)


func _tap() -> void:
	# a stone sink on legs with a brass tap above it
	Props.pipe(self, PackedVector2Array([Vector2(205, 310), Vector2(205, 340), Vector2(236, 340)]), 12, Color("c9a25f"))
	Art.box(self, Rect2(226, 334, 22, 14), Color("c9a25f"), 4, Art.INK, 2)
	if on("water"):
		var drop := fmod(t * 120.0, 40.0)
		Art.line(self, Vector2(240, 350), Vector2(240, 400), Color(0.3, 0.7, 1.0, 0.7), 5)
		Art.disc(self, Vector2(240, 360 + drop), 3, Color(0.3, 0.7, 1.0, 0.9), Art.CLEAR, 0)
	Art.box(self, Rect2(140, 390, 140, 40), Color("c8c0b0"), 10, Art.INK, 3)
	Art.box(self, Rect2(152, 394, 116, 16), Color("6a8a9a") if on("water") else Color("8a8270"), 6, Art.INK, 2)
	for x in [156.0, 248.0]:
		Art.box(self, Rect2(x, 428, 16, 72), Color("a8a090"), 3, Art.INK, 2)


static func _can(ci: CanvasItem, c: Vector2, s: float, full: bool) -> void:
	Art.shadow(ci, c + Vector2(0, 28) * s, 34 * s, 6 * s)
	Art.line(ci, c + Vector2(22, -6) * s, c + Vector2(54, -34) * s, Art.INK, 9 * s)
	Art.line(ci, c + Vector2(22, -6) * s, c + Vector2(54, -34) * s, Color("4fae5f"), 5 * s)
	Art.box(ci, Rect2(c + Vector2(48, -42) * s, Vector2(16, 12) * s), Color("4fae5f"), 3 * s, Art.INK, 2)
	Art.box(ci, Rect2(c + Vector2(-26, -22) * s, Vector2(52, 50) * s), Color("4fae5f"), 10 * s, Art.INK, 3)
	Art.arc(ci, c + Vector2(-26, 0) * s, 18 * s, PI * 0.5, PI * 1.5, Art.INK, 5 * s)
	if full:
		Art.box(ci, Rect2(c + Vector2(-20, -18) * s, Vector2(40, 10) * s), Color("4fb3ff"), 3 * s, Art.CLEAR, 0)


func _bed() -> void:
	var r := Rect2(330, 430, 420, 90)
	Art.shadow(self, Vector2(r.get_center().x, r.end.y + 4), 230, 10)
	Art.box(self, r, Color("8a5a3a"), 8, Art.INK, 3)
	Art.box(self, Rect2(r.position.x + 10, r.position.y + 8, r.size.x - 20, 26), Color("5a3a20"), 6, Art.INK, 2)
	# sprinkler pipe on two posts
	for x in [340.0, 740.0]:
		Art.line(self, Vector2(x, 432), Vector2(x, 330), Color("8a8f9c"), 5)
	Art.line(self, Vector2(336, 332), Vector2(744, 332), Color("8a8f9c"), 7)
	for i in 6:
		var x := 375.0 + i * 66.0
		Art.disc(self, Vector2(x, 334), 5, Color("c9ced6"), Art.INK, 1.5)
		if on("water") and fmod(t * 1.5 + i * 0.3, 2.0) < 1.0:
			for d in 3:
				Art.line(self, Vector2(x, 340), Vector2(x - 10 + d * 10, 364), Color(0.3, 0.7, 1.0, 0.6), 2)
		_flower(Vector2(x, 432), int(BED[i]), on("water"), i)
	glint(Vector2(744, 380), on("water") and not clues.has("bed"))


## One flower of the bed: drooping bud when dry, open with its petals when watered.
func _flower(base: Vector2, petal_count: int, open: bool, i: int) -> void:
	var cols := [Color("ff8fab"), Color("ffc93c"), Color("b78cff"), Color("ff9f43"), Color("ef5b5b"), Color("8fd3ff")]
	if not open:
		Art.path(self, PackedVector2Array([base, base + Vector2(0, -34), base + Vector2(10, -48)]), Color("8a9a5a"), 4)
		Art.oval(self, base + Vector2(14, -50), 7, 10, Color(cols[i]).darkened(0.35), Art.INK, 2)
		return
	var head := base + Vector2(0, -62)
	Art.line(self, base, head, Color("4f8a3a"), 4)
	Art.oval(self, base + Vector2(-10, -22), 9, 5, Color("5cb85c"), Art.INK, 1.5)
	draw_flower(self, head, petal_count, 1.0, cols[i])


## A flower head with a given number of petals (s = 1 is about 44 px across).
static func draw_flower(ci: CanvasItem, head: Vector2, petal_count: int, s: float, col: Color) -> void:
	for p in petal_count:
		var a := TAU * p / petal_count - PI / 2
		var pc := head + Vector2(cos(a), sin(a)) * 13 * s
		ci.draw_set_transform(pc, a + PI / 2, Vector2.ONE)
		Art.oval(ci, Vector2.ZERO, 5.5 * s, 10 * s, col, Art.INK, maxf(1.2, 1.8 * s))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	Art.disc(ci, head, 7 * s, Color("ffd76a"), Art.INK, maxf(1.2, 1.8 * s))


func _pot() -> void:
	var base := Vector2(845, 500)
	if on("stalk"):
		var pts := PackedVector2Array()
		for i in 25:
			var y := 440.0 - i * 18.0
			pts.append(Vector2(845 + sin(i * 0.7 + t * 0.8) * 22, y))
		Art.path(self, pts, Art.INK, 14)
		Art.path(self, pts, Color("4f9a3a"), 10)
		for i in range(1, 24, 2):
			var side := -1.0 if i % 4 == 1 else 1.0
			Art.oval(self, pts[i] + Vector2(side * 22, 0), 18, 9, Color("5cc46b"), Art.INK, 2)
		Art.line(self, Vector2(740, 40), Vector2(950, 40), Color("8a5529"), 12)
		if not on("got_gatekey"):
			Art.line(self, Vector2(880, 40), Vector2(880, 64), Art.INK, 2)
			draw_set_transform(Vector2(880, 80), PI / 2, Vector2.ONE)
			Art.key(self, Vector2.ZERO, 0.6, Art.GOLD)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			glint(Vector2(904, 62))
	elif on("planted"):
		Art.line(self, Vector2(845, 410), Vector2(845, 396), Color("6b8a3a"), 3)
		Art.oval(self, Vector2(851, 394), 6, 3, Color("8fdc7a"), Art.INK, 1.5)
	Art.shadow(self, base + Vector2(0, 2), 74, 10)
	Art.poly(self, PackedVector2Array([base + Vector2(-64, -96), base + Vector2(64, -96), base + Vector2(48, 0), base + Vector2(-48, 0)]), Color("c96a3a"), Art.INK, 3)
	Art.box(self, Rect2(base + Vector2(-72, -110), Vector2(144, 22)), Color("d9824a"), 6, Art.INK, 3)
	Art.oval(self, base + Vector2(0, -100), 60, 8, Color("6a4a30") if not on("watered") else Color("3a2a1a"), Art.INK, 1.5)


func _safe() -> void:
	Art.box(self, Rect2(880, 364, 140, 14), Color("8a5529"), 3, Art.INK, 2)
	for x in [890.0, 1000.0]:
		Art.line(self, Vector2(x, 378), Vector2(x, 400), Color("6b4526"), 4)
	Props.safe(self, Rect2(896, 262, 108, 100), on("safe_open"), Color("5a8a6a"))
	if not on("safe_open"):
		for k in 3:
			Art.disc(self, Vector2(920 + k * 30, 276), 4, Color("ffd76a"), Art.INK, 1.5)
		glint(Vector2(1006, 262))
	elif not on("planted"):
		Art.box(self, Rect2(926, 300, 40, 30), Color("fff4dc"), 3, Art.INK, 2)


func draw_item(ci: CanvasItem, id: String, r: Rect2) -> void:
	var k := r.size.x / 70.0
	var c := r.get_center()
	match id:
		"can", "canfull":
			_can(ci, c + Vector2(-8, 4) * k, 0.62 * k, id == "canfull")
		"seed":
			Art.box(ci, Rect2(c + Vector2(-20, -24) * k, Vector2(40, 48) * k), Color("fff4dc"), 4 * k, Art.INK, 2)
			Art.oval(ci, c + Vector2(0, 2) * k, 9 * k, 13 * k, Color("b0703c"), Art.INK, 2)
			Art.sparkle(ci, c + Vector2(10, -12) * k, 7 * k, Art.GOLD)
		"gatekey":
			ci.draw_set_transform(c, -0.6, Vector2.ONE)
			Art.key(ci, Vector2(4, 0) * k, 0.85 * k, Art.GOLD)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			Art.arc(ci, c + Vector2(-14, 8) * k, 10 * k, 0.0, PI * 1.5, Color("4f9a3a"), 3)


func draw_clue(ci: CanvasItem, id: String, r: Rect2) -> void:
	if id != "bed":
		return
	var p := Rect2(r.position + Vector2(10, 10), Vector2(700, 370))
	Art.box(ci, p, Color("eef7e8"), 14, Art.INK, 3, 6)
	Art.ctext(ci, Vector2(p.get_center().x, p.position.y + 34), "花圃里的六朵花（从左往右）", 28)
	var cols := [Color("ff8fab"), Color("ffc93c"), Color("b78cff"), Color("ff9f43"), Color("ef5b5b"), Color("8fd3ff")]
	for i in BED.size():
		var x := p.position.x + 70 + i * 112
		var head := Vector2(x, p.position.y + 150)
		Art.line(ci, head, Vector2(x, p.position.y + 260), Color("4f8a3a"), 5)
		draw_flower(ci, head, int(BED[i]), 2.0, cols[i])
		Art.ctext(ci, Vector2(x, p.position.y + 286), "第 %d 朵" % (i + 1), 22, Color("6b5f7a"))
		Art.ctext(ci, Vector2(x, p.position.y + 324), "%d 瓣" % int(BED[i]), 26, Art.RED.darkened(0.2))
