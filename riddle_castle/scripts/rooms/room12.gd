extends "res://scripts/room_kit.gd"
## Room 12 - the magician's backstage (chapter-two finale, ages 10 and up: the hardest of
## the chapter, four puzzles in two branches).
## Mind-reading machine (two "think of a number" tricks: 5, 8) -> the missing figurine for
## the bridge model -> night bridge 1/3/6/9 minutes in 19 -> the card-table key -> 6 x 6
## sudoku on the card table; four of its cells carry a card suit.
## Four assistants' trunks (truth-and-lies, two rounds: red, then yellow) -> wand -> tap the
## top hat -> a rabbit with the joker: the trapdoor's suit dials are the suit cells' numbers
## -> spade 6, heart 3, diamond 2, club 5 -> the trapdoor opens on 墨's journal page -> down.

const Latin = preload("res://scripts/puzzles/latin.gd")
const Bridge = preload("res://scripts/puzzles/bridge.gd")
const Quiz = preload("res://scripts/puzzles/quiz.gd")

## The two number tricks: each step is [op, value]; "x" subtracts the number thought of.
const TRICKS := [
	[["+", 7], ["*", 2], ["-", 4], ["/", 2], ["x", 0]],
	[["*", 3], ["+", 12], ["/", 3], ["x", 0], ["*", 2]],
]
const TRICK_ANSWERS := [5, 8]
const MIND := {"title": "读心机", "help": "读心机说：“不管你想的是几，我都知道结果！”", "rounds": [
	{"q": "想一个数，加上 7，再乘 2，减去 4，除以 2，最后减去你一开始想的那个数。\n结果是几？", "answer": 5,
		"note": "读心机的眼睛一眨一眨：试一个数就知道了"},
	{"q": "再想一个数，乘 3，加上 12，除以 3，减去你一开始想的数，最后再乘 2。\n结果是几？", "answer": 8},
]}

## The trunks: what each says about where the wand is: [true = "is in", trunk].
const TRUNK_NAMES := ["红", "蓝", "绿", "黄"]
const TRUNK_COLORS := [Color("d9534f"), Color("4d7fd9"), Color("4fae5f"), Color("f2b632")]
const TRUNK_ROUNDS := [
	{"says": [[false, 2], [true, 2], [false, 0]], "true_count": 1, "answer": 0},
	{"says": [[true, 3], [false, 0], [true, 0], [false, 2]], "true_count": 3, "answer": 3},
]

const BRIDGE := {"times": [1, 3, 6, 9], "limit": 19, "names": ["白鸽", "小兔", "助手", "魔术师"],
	"title": "午夜吊桥（模型）", "help": "桥上一次最多两个人，要提着灯，按慢的人的速度走。灯油只够 19 分钟！"}
const CARDS := {"n": 6, "box": [3, 2], "title": "扑克牌桌",
	"help": "每一行、每一列、每个粗线小框里，1 到 6 都只出现一次",
	"givens": "1.....34..6...2..4..3.......4.6....3", "solution": "126435345261562314413652231546654123"}
## Suit cells on the card table (spade, heart, diamond, club) and the trapdoor code.
const SUIT_CELLS := [2, 15, 23, 31]
const SUITS := ["spade", "heart", "diamond", "club"]
const SUIT_NAMES := ["黑桃", "红心", "方块", "梅花"]
const TRAP_CODE := [6, 3, 2, 5]

var _hat_at := -100.0


func room_items() -> Dictionary:
	return {
		"figure": {"name": "魔术师小人偶", "desc": "一个戴高帽子的木头小人，底座上写着“9 分钟”。"},
		"tablekey": {"name": "小铜钥匙", "desc": "一把小小的铜钥匙，柄上刻着一张扑克牌。"},
		"wand": {"name": "魔杖", "desc": "黑色的魔杖，两头是白色的。挥一挥，会发生什么呢？"},
	}


func room_clues() -> Dictionary:
	return {"poster": "魔术之夜海报", "cloth": "牌桌上的桌布", "joker": "兔子叼着的小丑牌", "journal": "墨先生的日记"}


func intro() -> String:
	return "这里是魔术师的后台！墨先生年轻时当过魔术师。这是城堡东翼的最后一间，也是最难的一间——有好几条线索要拼到一起哦。"


func setup() -> void:
	animated = true
	add_spot("poster", Rect2(130, 60, 130, 170))
	add_spot("mirror", Rect2(290, 50, 190, 200))
	add_spot("model", Rect2(130, 270, 260, 230))
	add_spot("rack", Rect2(410, 200, 150, 300))
	add_spot("magicbox", Rect2(585, 160, 160, 340))
	add_spot("hat", Rect2(775, 270, 120, 230))
	add_spot("cage", Rect2(960, 30, 110, 160))
	add_spot("trunks", Rect2(900, 370, 268, 130))
	add_spot("table", Rect2(560, 505, 300, 125))
	add_spot("trapdoor", Rect2(900, 528, 250, 100))


func on_tap(id: String) -> void:
	match id:
		"poster":
			show_clue("poster")
		"mirror":
			say("镜子四周亮着一圈小灯泡。镜子里的你，看起来很像一位真正的魔术师！")
		"rack":
			say("衣架上挂着披风、条纹衣服和亮闪闪的裙子。口袋里都是空的，魔术师可不会把秘密藏在这么容易的地方。")
		"cage":
			say("笼子里的白鸽歪着头看你，“咕咕”叫了两声。咦，它是在学我说话吗？", "wow")
		"magicbox":
			if on("mind_done"):
				say("读心机的眼睛闭上了，好像在打瞌睡。")
			else:
				open_puzzle(QUIZ, MIND, func() -> void:
					turn_on("mind_done")
					sfx("open")
					give("figure")
					say("读心机“叮”的一声打开了小门，掉出来一个【魔术师小人偶】！", "happy"))
		"model":
			if on("bridge_done"):
				say("四个小人都过了桥，吊桥模型安安静静的。")
			elif not on("figure_in"):
				say("桌上是一座吊桥模型，桥这头站着白鸽、小兔和助手三个小人。底座上写着“四人过桥”，好像少了一个。", "think")
			else:
				open_puzzle("res://scripts/puzzles/bridge.gd", BRIDGE, func() -> void:
					turn_on("bridge_done")
					sfx("open")
					give("tablekey")
					say("四个小人都过了桥！模型底下弹出一个小抽屉，里面有一把【小铜钥匙】。", "happy"))
		"table":
			if not on("table_open"):
				say("牌桌的桌面盖着一块木板，木板上有个小小的锁孔。", "think")
			elif on("cards_done"):
				show_clue("cloth")
			else:
				open_puzzle("res://scripts/puzzles/latin.gd", CARDS, func() -> void:
					turn_on("cards_done")
					say("牌桌上的数字全部填好了！其中四个格子画着扑克牌的花色，特别显眼。", "happy"))
		"hat":
			if on("hat_done"):
				_hat_at = t
				say("小兔子从帽子里探出头，冲你眨了眨眼睛。")
			else:
				say("一顶空空的大礼帽放在凳子上。魔术师表演时，总要先用什么东西敲一敲它……", "think")
		"trunks":
			if on("trunks_done"):
				say("四个箱子都打开了，里面只剩下一些彩色的手帕。")
			else:
				open_puzzle(QUIZ, trunk_quiz(), func() -> void:
					turn_on("trunks_done")
					sfx("open")
					give("wand")
					say("黄箱子“啪”地打开了，里面躺着一根【魔杖】！", "happy"))
		"trapdoor":
			if on("trap_open"):
				turn_on("down")
				sfx("escape")
				say("顺着台阶往下走……地下好像有一座迷宫！", "wow")
				escape()
			else:
				if not clues.has("joker"):
					say("地板上有一扇活板门，锁上有四个转轮，分别画着黑桃、红心、方块和梅花。", "think")
				lock(TRAP_CODE, "活板门的花色锁", _on_trap_open, "四个转轮上画着四种花色", _suit_label)


func _on_trap_open() -> void:
	turn_on("trap_open")
	sfx("unlock")
	say("活板门打开了！台阶上放着一页旧日记。", "wow")
	show_clue("journal")


func on_use(item: String, id: String) -> bool:
	if item == "figure" and id == "model":
		drop("figure")
		turn_on("figure_in")
		sfx("use")
		say("魔术师小人偶站到了桥头。四个人到齐了，点一下模型试试让他们过桥吧！", "happy")
		return true
	if item == "tablekey" and id == "table":
		drop("tablekey")
		turn_on("table_open")
		sfx("unlock")
		say("木盖板打开了！桌布上画着一个 6 × 6 的格子，有四格画着扑克牌的花色。", "happy")
		show_clue("cloth")
		return true
	if item == "wand" and id == "hat":
		drop("wand")
		turn_on("hat_done")
		_hat_at = t
		sfx("pop")
		say("魔杖一敲——一只小白兔从帽子里蹦了出来，嘴里还叼着一张扑克牌！", "wow")
		show_clue("joker")
		return true
	return false


func _suit_label(ci: CanvasItem, index: int, c: Vector2) -> void:
	Art.disc(ci, c, 24, Art.CREAM, Art.INK, 3)
	draw_suit(ci, SUITS[index], c, 0.7)


func hints() -> Array:
	return [
		{"done": clues.has("poster"), "spot": "poster", "tips": ["墙上的海报介绍了今晚的节目。每个节目都藏着一个机关，先看看海报。"]},
		{"done": on("mind_done"), "spot": "magicbox", "puzzle": "quiz", "auto": true, "tips": [
			"读心机让你想一个数，再照着算。不知道想几？随便挑一个数，真的算一遍就知道了。",
			"用 1 试第一题：1 + 7 = 8，× 2 = 16，− 4 = 12，÷ 2 = 6，再减去 1，得 5。换别的数试试，结果还是 5！",
			"第一题的答案是 5，第二题的答案是 8。"]},
		{"done": on("figure_in"), "spot": "model", "tips": [
			"读心机里掉出来的小人偶，正好是吊桥模型上缺的那一个：先点小人偶，再点模型。"]},
		{"done": on("bridge_done"), "spot": "model", "puzzle": "bridge", "auto": true, "tips": [
			"四个人过桥，一次最多两个，还要有人把灯送回来。好办法：让最慢的两个人一起走！",
			"先让最快的两个过桥，最快的回来送灯；再让最慢的两个一起过去，桥那边第二快的回来送灯；最后两个快的再一起过去。",
			"白鸽和小兔过去（3 分），白鸽回来（1 分），助手和魔术师过去（9 分），小兔回来（3 分），白鸽和小兔过去（3 分）：正好 19 分钟。"]},
		{"done": on("table_open"), "spot": "table", "tips": [
			"小铜钥匙的柄上刻着扑克牌，它是开牌桌的：先点钥匙，再点牌桌。"]},
		{"done": on("cards_done"), "spot": "table", "puzzle": "latin", "auto": true, "tips": [
			"每一行、每一列、每个粗线框出的 2 × 3 小框里，1 到 6 都只能出现一次。先找只能填一个数的格子。",
			"看左上的小框：已经有 1、3、4，最上面一行还有 1……一格一格地排除。右下角的小框已经有 3、4、6，也是好突破口。",
			"答案（从上到下每一行）：126435、345261、562314、413652、231546、654123。"]},
		{"done": on("trunks_done"), "spot": "trunks", "puzzle": "quiz", "auto": true, "tips": [
			"四个箱子上各写着一句话。先假设魔杖在某个箱子里，再数一数一共有几句真话，看看合不合规则。",
			"第一题：红箱子和蓝箱子说的话正好相反，必定一真一假。规则是只有一句真话，所以绿箱子说的是假话——魔杖就在红箱子里。",
			"第一题选红箱子。第二题假设魔杖在黄箱子里：红、蓝、黄说的都对，只有绿说错了，正好一句假话。选黄箱子。"]},
		{"done": on("hat_done"), "spot": "hat", "tips": ["魔术师都用魔杖敲帽子：先点魔杖，再点大礼帽。"]},
		{"done": on("trap_open"), "spot": "trapdoor", "puzzle": "code_lock", "auto": true, "tips": [
			"小丑牌上说：活板门的四个花色转轮，就是牌桌上画着花色的四个格子。",
			"先把牌桌上的数独做完，再翻开线索本里的桌布：黑桃、红心、方块、梅花那四格各是几？",
			"黑桃格是 6，红心格是 3，方块格是 2，梅花格是 5。密码是 6、3、2、5。"]},
		{"done": on("down"), "spot": "trapdoor", "tips": ["活板门开了，台阶通向地下。点一下活板门，往下走吧！"]},
	]


func walkthrough() -> Array:
	return [
		["tap", "poster"], ["tap", "magicbox"], ["solve"], ["use", "figure", "model"],
		["tap", "model"], ["solve"], ["use", "tablekey", "table"], ["tap", "table"], ["solve"],
		["tap", "trunks"], ["solve"], ["use", "wand", "hat"],
		["tap", "trapdoor"], ["solve"], ["tap", "trapdoor"],
	]


## The trunk quiz, its question texts written from the statement data.
static func trunk_quiz() -> Dictionary:
	var rounds: Array = []
	for r: Dictionary in TRUNK_ROUNDS:
		var says: Array = r.says
		var lines := ""
		for i in says.size():
			lines += "%s箱子：%s\n" % [TRUNK_NAMES[i], trunk_sentence(says[i])]
		var nums := ["零", "一", "两", "三", "四"]
		var rule := "%s句话里有%s句是真的。" % [nums[says.size()], nums[int(r.true_count)]]
		if int(r.true_count) == 1:
			rule = "%s句话里只有一句是真的。" % nums[says.size()]
		elif int(r.true_count) == says.size() - 1:
			rule = "%s句话里只有一句是假的。" % nums[says.size()]
		lines += rule + "魔杖在哪个箱子里？"
		var opts: Array = []
		for i in says.size():
			opts.append(TRUNK_NAMES[i] + "箱子")
		rounds.append({"q": lines, "options": opts, "answer": int(r.answer)})
	return {"title": "四位助手的箱子", "help": "助手们各捧着一个箱子，箱子上写着一句话。魔杖藏在哪儿？", "rounds": rounds}


static func trunk_sentence(claim: Array) -> String:
	return "魔杖%s%s箱子里。" % ["在" if claim[0] else "不在", TRUNK_NAMES[int(claim[1])]]


static func selftest() -> Array:
	var errors: Array = []
	# the number tricks always give the same result
	for k in TRICKS.size():
		for x in range(1, 30):
			var v := float(x)
			for step: Array in TRICKS[k]:
				match str(step[0]):
					"+": v += step[1]
					"-": v -= step[1]
					"*": v *= step[1]
					"/": v /= step[1]
					"x": v -= x
			if not is_equal_approx(v, TRICK_ANSWERS[k]):
				errors.append("room12: trick %d gives %s for %d" % [k + 1, str(v), x])
				break
		if int(MIND.rounds[k].answer) != TRICK_ANSWERS[k]:
			errors.append("room12: mind-reader round %d answer does not match the trick" % (k + 1))
	# the trunks: exactly one hiding place fits each rule
	for r: Dictionary in TRUNK_ROUNDS:
		var fits: Array = []
		for w in r.says.size():
			var count := 0
			for claim: Array in r.says:
				if (int(claim[1]) == w) == bool(claim[0]):
					count += 1
			if count == int(r.true_count):
				fits.append(w)
		if fits != [int(r.answer)]:
			errors.append("room12: trunk round fits %s, answer %d" % [str(fits), r.answer])
	# the suit cells of the solved card table give the trapdoor code
	var code: Array = []
	for cell: int in SUIT_CELLS:
		code.append(int(str(CARDS.solution)[cell]))
		if str(CARDS.givens)[cell] != ".":
			errors.append("room12: suit cell %d is a given" % cell)
	if code != TRAP_CODE:
		errors.append("room12: suit cells read %s, trapdoor code %s" % [str(code), str(TRAP_CODE)])
	for line in Latin.check_params(CARDS):
		errors.append("room12 cards: " + line)
	for line in Bridge.check_params(BRIDGE):
		errors.append("room12 bridge: " + line)
	for line in Quiz.check_params(MIND):
		errors.append("room12 mind: " + line)
	for line in Quiz.check_params(trunk_quiz()):
		errors.append("room12 trunks: " + line)
	return errors


# --------------------------------------------------------------------- drawing

func draw_room() -> void:
	backdrop("stripes", Color("4f2645"), "wood", Color("6b4630"), 500.0, 12)
	# stage curtain peeking in on the right
	Art.poly(self, PackedVector2Array([Vector2(1180, -20), Vector2(1300, -20), Vector2(1300, 500), Vector2(1200, 500), Vector2(1220, 240)]), Color("a52a3a"), Art.INK, 3)
	_poster(self, Rect2(135, 66, 120, 158))
	glint(Vector2(250, 72), not clues.has("poster"))
	_mirror()
	_model()
	_rack()
	_magic_box()
	_hat()
	_cage()
	_trunks()
	_trapdoor()
	_card_table()


func _poster(ci: CanvasItem, r: Rect2) -> void:
	Art.box(ci, r, Color("3a1d5c"), 6, Art.INK, 3, 4)
	Art.box(ci, r.grow(-6), Color(0, 0, 0, 0), 4, Art.GOLD, 2)
	Art.ctext(ci, Vector2(r.get_center().x, r.position.y + 26), "魔术之夜", 22, Art.GOLD)
	var hc := Vector2(r.get_center().x, r.position.y + 92)
	_top_hat(ci, hc, 0.55)
	for i in 5:
		Art.star(ci, r.position + Vector2(16 + i * 22, r.size.y - 22), 6, Art.GOLD, Art.CLEAR, 0)
	Art.disc(ci, Vector2(r.get_center().x, r.position.y + 5), 6, Art.RED, Art.INK, 2)


func _mirror() -> void:
	var r := Rect2(300, 62, 170, 160)
	Art.box(self, r.grow(16), Color("e8c06a"), 14, Art.INK, 3)
	Art.grad(self, r, Color("b9d4e6"), Color("e8f2f8"))
	Art.line(self, r.position + Vector2(30, 20), r.position + Vector2(70, 120), Color(1, 1, 1, 0.6), 6)
	draw_rect(r, Art.INK, false, 2.0)
	for i in 7:
		for side in [0, 1]:
			var p := Vector2(r.position.x - 8 + side * (r.size.x + 16), r.position.y + 6 + i * 25)
			Props.bulb(self, p, 6, true, Color("fff1b8"))
	for i in 5:
		Props.bulb(self, Vector2(r.position.x + 20 + i * 32, r.position.y - 8), 6, true, Color("fff1b8"))
	# dressing shelf
	Art.box(self, Rect2(r.position.x - 24, r.end.y + 18, r.size.x + 48, 16), Color("8a5a3a"), 4, Art.INK, 3)
	Art.box(self, Rect2(r.position.x + 10, r.end.y + 4, 20, 16), Art.PINK, 4, Art.INK, 2)
	Art.disc(self, Vector2(r.end.x - 30, r.end.y + 10), 9, Color("c9e8f0"), Art.INK, 2)


func _model() -> void:
	Props.table(self, Rect2(130, 372, 260, 128), Color("7a4a32"))
	var base := Rect2(140, 328, 240, 44)
	Art.box(self, base, Color("5a7a4a"), 8, Art.INK, 3)
	# two cliffs and the bridge
	Art.poly(self, PackedVector2Array([Vector2(146, 330), Vector2(146, 296), Vector2(190, 290), Vector2(204, 330)]), Color("9a8a70"), Art.INK, 3)
	Art.poly(self, PackedVector2Array([Vector2(316, 330), Vector2(330, 290), Vector2(374, 296), Vector2(374, 330)]), Color("9a8a70"), Art.INK, 3)
	Art.line(self, Vector2(196, 294), Vector2(324, 294), Color("6b4526"), 3)
	for i in 9:
		var x := 202.0 + i * 14
		var sag := sin(PI * (i + 0.5) / 9.0) * 8.0
		Art.box(self, Rect2(x, 296 + sag, 10, 6), Color("c58f4f"), 1, Art.INK, 1.5)
	# little figures
	var colors := [Art.WHITE, Color("f5d0d8"), Art.BLUE, Color("3a2a3a")]
	for i in 4:
		if i == 3 and not on("figure_in"):
			continue
		var across := on("bridge_done")
		var p := Vector2((332 if across else 152) + i * 11, 292 if across else 294)
		Art.box(self, Rect2(p + Vector2(-5, -12), Vector2(10, 14)), colors[i], 3, Art.INK, 1.5)
		Art.disc(self, p + Vector2(0, -17), 5.5, Color("ffd9b0"), Art.INK, 1.5)
	Props.candle(self, Vector2(260, 330), 0.3, t, true)
	if on("bridge_done") and not on("table_open"):
		Art.box(self, Rect2(230, 350, 60, 18), Color("4a3a2a"), 3, Art.INK, 2)


func _rack() -> void:
	Art.line(self, Vector2(420, 220), Vector2(420, 498), Art.INK, 6)
	Art.line(self, Vector2(550, 220), Vector2(550, 498), Art.INK, 6)
	Art.line(self, Vector2(408, 498), Vector2(432, 498), Art.INK, 6)
	Art.line(self, Vector2(538, 498), Vector2(562, 498), Art.INK, 6)
	Art.line(self, Vector2(414, 224), Vector2(556, 224), Color("c9ced6"), 6)
	var cols := [Color("2a2a5a"), Color("e04a5a"), Color("8a6fd6")]
	for i in 3:
		var x := 446.0 + i * 38
		Art.line(self, Vector2(x, 224), Vector2(x, 238), Art.INK, 2)
		var body := PackedVector2Array([Vector2(x - 16, 240), Vector2(x + 16, 240), Vector2(x + 24 + i * 4, 380 + i * 18), Vector2(x - 24 - i * 4, 380 + i * 18)])
		Art.poly(self, body, cols[i], Art.INK, 3)
		if i == 1:
			for k in 4:
				Art.line(self, Vector2(x - 18 - k, 270 + k * 28), Vector2(x + 18 + k, 270 + k * 28), Art.WHITE, 4)
		if i == 2:
			for k in 6:
				Art.sparkle(self, Vector2(x - 14 + (k % 3) * 14, 300 + (k / 3) * 40), 4, Color(1, 1, 1, 0.8))


func _magic_box() -> void:
	var r := Rect2(600, 196, 130, 300)
	Art.shadow(self, Vector2(r.get_center().x, r.end.y + 4), 80, 10)
	Art.box(self, r, Color("4a2a7a"), 12, Art.INK, 3)
	for i in 6:
		Art.star(self, r.position + Vector2(18 + (i % 2) * 90, 120 + (i / 2) * 50), 7, Art.GOLD, Art.CLEAR, 0)
	# the eye on top
	var eye := Vector2(r.get_center().x, r.position.y - 4)
	Art.box(self, Rect2(eye.x - 40, eye.y - 34, 80, 40), Color("2a1a4a"), 20, Art.INK, 3)
	if on("mind_done"):
		Art.arc(self, eye + Vector2(0, -14), 14, 0.3, PI - 0.3, Art.GOLD, 4)
	else:
		var blink := fmod(t, 3.3) < 0.15
		Art.oval(self, eye + Vector2(0, -14), 22, 3 if blink else 13, Art.WHITE, Art.INK, 2)
		if not blink:
			Art.disc(self, eye + Vector2(sin(t * 0.9) * 8, -14), 6, Art.PURPLE, Art.INK, 1.5)
	# little door
	var door := Rect2(r.position.x + 30, r.position.y + 26, 70, 80)
	if on("mind_done"):
		Art.box(self, door, Color("1a1028"), 6, Art.INK, 2)
		Art.poly(self, PackedVector2Array([door.position, door.position + Vector2(-26, 8), door.position + Vector2(-26, 88), door.position + Vector2(0, 80)]), Color("6a4a9a"), Art.INK, 2)
	else:
		Art.box(self, door, Color("6a4a9a"), 6, Art.INK, 2)
		Art.disc(self, door.position + Vector2(58, 40), 4, Art.GOLD, Art.INK, 1.5)
		Art.ctext(self, door.get_center(), "?", 40, Art.GOLD)
		glint(Vector2(r.end.x - 6, r.position.y + 20))


func _hat() -> void:
	var c := Vector2(835, 350)
	# stool
	Art.shadow(self, Vector2(c.x, 500), 44, 8)
	Art.box(self, Rect2(c.x - 8, 372, 16, 124), Color("6b4526"), 4, Art.INK, 3)
	Art.line(self, Vector2(c.x, 470), Vector2(c.x - 36, 498), Art.INK, 5)
	Art.line(self, Vector2(c.x, 470), Vector2(c.x + 36, 498), Art.INK, 5)
	Art.oval(self, Vector2(c.x, 372), 50, 10, Color("8a5a3a"), Art.INK, 3)
	_top_hat(self, c, 1.0)
	if on("hat_done"):
		var hop := maxf(0.0, sin(clampf((t - _hat_at) * 3.0, 0.0, PI))) * 30.0
		var rc := c + Vector2(0, -60 - hop)
		Art.oval(self, rc + Vector2(-10, -32), 7, 20, Art.WHITE, Art.INK, 2.5)
		Art.oval(self, rc + Vector2(10, -32), 7, 20, Art.WHITE, Art.INK, 2.5)
		Art.oval(self, rc + Vector2(-10, -30), 3, 13, Art.PINK, Art.CLEAR, 0)
		Art.oval(self, rc + Vector2(10, -30), 3, 13, Art.PINK, Art.CLEAR, 0)
		Art.disc(self, rc, 20, Art.WHITE, Art.INK, 2.5)
		Art.disc(self, rc + Vector2(-7, -3), 2.5, Art.INK, Art.CLEAR, 0)
		Art.disc(self, rc + Vector2(7, -3), 2.5, Art.INK, Art.CLEAR, 0)
		Art.disc(self, rc + Vector2(0, 5), 3, Art.PINK, Art.CLEAR, 0)
		Art.oval(self, c + Vector2(0, -44), 30, 6, Color("3a3350"), Art.INK, 2)
		Art.box(self, Rect2(c + Vector2(-26, -44), Vector2(52, 10)), Color("2a2340"), 2, Art.CLEAR, 0)


static func _top_hat(ci: CanvasItem, c: Vector2, s: float) -> void:
	Art.oval(ci, c + Vector2(0, 14) * s, 48 * s, 10 * s, Color("2a2340"), Art.INK, 3)
	Art.box(ci, Rect2(c + Vector2(-30, -44) * s, Vector2(60, 58) * s), Color("2a2340"), 6 * s, Art.INK, 3)
	Art.box(ci, Rect2(c + Vector2(-30, -2) * s, Vector2(60, 12) * s), Art.RED, 2, Art.INK, 2)
	Art.oval(ci, c + Vector2(0, -44) * s, 30 * s, 6 * s, Color("3a3350"), Art.INK, 2)


func _cage() -> void:
	var c := Vector2(1015, 120)
	Art.line(self, Vector2(1015, -40), Vector2(1015, 52), Art.INK, 3)
	Art.disc(self, Vector2(1015, 52), 8, Art.CLEAR, Art.GOLD, 3)
	Art.oval(self, Vector2(c.x, c.y + 56), 46, 10, Color("c9a25f"), Art.INK, 3)
	for i in 7:
		var x := c.x - 42 + i * 14
		Art.line(self, Vector2(x, c.y + 56), Vector2(c.x + (x - c.x) * 0.5, 64), Color("c9a25f"), 2.5)
	Art.arc(self, Vector2(c.x, 100), 44, PI, TAU, Color("c9a25f"), 3)
	# the dove
	var bob := sin(t * 2.0) * 2.0
	Art.oval(self, Vector2(c.x - 4, c.y + 32 + bob), 20, 13, Art.WHITE, Art.INK, 2.5)
	Art.disc(self, Vector2(c.x + 14, c.y + 22 + bob), 9, Art.WHITE, Art.INK, 2.5)
	Art.disc(self, Vector2(c.x + 17, c.y + 20 + bob), 2, Art.INK, Art.CLEAR, 0)
	Art.tri(self, Vector2(c.x + 22, c.y + 21 + bob), Vector2(c.x + 30, c.y + 24 + bob), Vector2(c.x + 22, c.y + 26 + bob), Art.ORANGE, Art.INK, 1.5)
	Art.line(self, Vector2(c.x - 30, c.y + 46), Vector2(c.x + 30, c.y + 46), Color("8a5529"), 4)


func _trunks() -> void:
	for i in 4:
		var r := Rect2(906 + i * 66, 400, 58, 92)
		var col: Color = TRUNK_COLORS[i]
		Art.shadow(self, Vector2(r.get_center().x, r.end.y + 2), 34, 6)
		var open := on("trunks_done") and i == 3
		if open:
			Art.box(self, Rect2(r.position.x + 2, r.position.y - 30, r.size.x - 4, 32), col.darkened(0.15), 8, Art.INK, 2.5)
			Art.box(self, Rect2(r.position.x + 6, r.position.y - 4, r.size.x - 12, 12), Color("2a1b12"), 3, Art.INK, 2)
		else:
			Art.box(self, Rect2(r.position.x, r.position.y - 6, r.size.x, 26), col.lightened(0.08), 10, Art.INK, 2.5)
		Art.box(self, Rect2(r.position.x, r.position.y + 14, r.size.x, r.size.y - 14), col, 6, Art.INK, 2.5)
		Art.box(self, Rect2(r.get_center().x - 7, r.position.y + 10, 14, 16), Art.GOLD, 3, Art.INK, 2)
		Art.box(self, Rect2(r.position.x + 8, r.position.y + 40, r.size.x - 16, 30), Color("fff4dc"), 3, Art.INK, 1.5)
		for k in 3:
			Art.line(self, Vector2(r.position.x + 13, r.position.y + 48 + k * 8), Vector2(r.end.x - 13 - k * 5, r.position.y + 48 + k * 8), Color(Art.INK, 0.4), 2)
	if not on("trunks_done"):
		glint(Vector2(1160, 394))


func _card_table() -> void:
	var c := Vector2(710, 560)
	Art.shadow(self, c + Vector2(0, 58), 150, 14)
	Art.box(self, Rect2(c.x - 12, c.y + 10, 24, 56), Color("5a3a22"), 4, Art.INK, 3)
	Art.oval(self, c, 150, 40, Color("6b4526"), Art.INK, 3)
	if on("table_open"):
		Art.oval(self, c + Vector2(0, -4), 136, 32, Color("2e7d4f"), Art.INK, 2)
		for i in 6:
			draw_set_transform(c + Vector2(-90 + i * 36, -6 + (i % 2) * 6), -0.2 + i * 0.08, Vector2.ONE)
			Art.box(self, Rect2(-11, -15, 22, 30), Art.WHITE, 3, Art.INK, 2)
			draw_suit(self, SUITS[i % 4], Vector2.ZERO, 0.35)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		glint(c + Vector2(130, -30), not on("cards_done"))
	else:
		Art.oval(self, c + Vector2(0, -4), 136, 32, Color("8a5a3a"), Art.INK, 2)
		for k in 4:
			Art.line(self, c + Vector2(-120 + k * 6, -8 + k * 6), c + Vector2(120 - k * 6, -8 + k * 6), Color("6b4526"), 2)
		Art.box(self, Rect2(c.x - 9, c.y - 14, 18, 14), Art.GOLD, 3, Art.INK, 2)
		Art.disc(self, c + Vector2(0, -8), 2.5, Art.INK, Art.CLEAR, 0)


func _trapdoor() -> void:
	var pts := PackedVector2Array([Vector2(924, 540), Vector2(1126, 540), Vector2(1146, 618), Vector2(904, 618)])
	if on("trap_open"):
		Art.poly(self, pts, Color("140c10"), Art.INK, 3)
		for k in 4:
			var y := 550.0 + k * 17
			Art.line(self, Vector2(930 + k * 4, y), Vector2(1120 - k * 4, y), Color("3a2a22"), 5)
		Art.poly(self, PackedVector2Array([Vector2(924, 540), Vector2(1126, 540), Vector2(1112, 470), Vector2(938, 470)]), Color("8a5a3a"), Art.INK, 3)
		Art.glow(self, Vector2(1025, 590), 90, Color(0.4, 0.5, 1.0, 0.25))
		return
	Art.poly(self, pts, Color("8a5a3a"), Art.INK, 3)
	for k in range(1, 5):
		var x := 904.0 + k * 48.0
		Art.line(self, Vector2(x + 18 - k * 1.5, 541), Vector2(x, 617), Color("6b4526"), 3)
	Art.box(self, Rect2(992, 560, 66, 34), Color("c9a25f"), 6, Art.INK, 2.5)
	for i in 4:
		Art.box(self, Rect2(997 + i * 15, 566, 13, 22), Art.WHITE, 3, Art.INK, 1.5)
		draw_suit(self, SUITS[i], Vector2(1003.5 + i * 15, 577), 0.18)
	Art.disc(self, Vector2(940, 580), 8, Color("c9ced6"), Art.INK, 2)


## A card suit centred on c; s = 1 is about 44 px tall.
static func draw_suit(ci: CanvasItem, kind: String, c: Vector2, s := 1.0) -> void:
	var red := Color("d9343f")
	var black := Color("2a2340")
	match kind:
		"heart":
			Art.disc(ci, c + Vector2(-10, -6) * s, 11 * s, red, Art.CLEAR, 0)
			Art.disc(ci, c + Vector2(10, -6) * s, 11 * s, red, Art.CLEAR, 0)
			Art.tri(ci, c + Vector2(-20.5, -2) * s, c + Vector2(20.5, -2) * s, c + Vector2(0, 20) * s, red, Art.CLEAR, 0)
		"diamond":
			Art.poly(ci, PackedVector2Array([c + Vector2(0, -21) * s, c + Vector2(15, 0) * s, c + Vector2(0, 21) * s, c + Vector2(-15, 0) * s]), red, Art.CLEAR, 0)
		"spade":
			Art.disc(ci, c + Vector2(-10, 4) * s, 11 * s, black, Art.CLEAR, 0)
			Art.disc(ci, c + Vector2(10, 4) * s, 11 * s, black, Art.CLEAR, 0)
			Art.tri(ci, c + Vector2(-20.5, 0) * s, c + Vector2(20.5, 0) * s, c + Vector2(0, -21) * s, black, Art.CLEAR, 0)
			Art.tri(ci, c + Vector2(0, 6) * s, c + Vector2(-8, 21) * s, c + Vector2(8, 21) * s, black, Art.CLEAR, 0)
		"club":
			Art.disc(ci, c + Vector2(0, -10) * s, 9.5 * s, black, Art.CLEAR, 0)
			Art.disc(ci, c + Vector2(-10, 4) * s, 9.5 * s, black, Art.CLEAR, 0)
			Art.disc(ci, c + Vector2(10, 4) * s, 9.5 * s, black, Art.CLEAR, 0)
			Art.tri(ci, c + Vector2(0, 0) * s, c + Vector2(-8, 21) * s, c + Vector2(8, 21) * s, black, Art.CLEAR, 0)


func draw_item(ci: CanvasItem, id: String, r: Rect2) -> void:
	var k := r.size.x / 70.0
	var c := r.get_center()
	match id:
		"figure":
			Art.box(ci, Rect2(c + Vector2(-18, 18) * k, Vector2(36, 10) * k), Color("8a5a3a"), 3, Art.INK, 2)
			Art.box(ci, Rect2(c + Vector2(-11, -6) * k, Vector2(22, 26) * k), Color("3a2a3a"), 4, Art.INK, 2)
			Art.disc(ci, c + Vector2(0, -14) * k, 9 * k, Color("ffd9b0"), Art.INK, 2)
			_top_hat(ci, c + Vector2(0, -24) * k, 0.3 * k)
		"tablekey":
			ci.draw_set_transform(c, -0.6, Vector2.ONE)
			Art.key(ci, Vector2(4, 0) * k, 0.8 * k, Color("e0a84a"))
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"wand":
			Art.line(ci, c + Vector2(-24, 22) * k, c + Vector2(24, -22) * k, Art.INK, 10 * k)
			Art.line(ci, c + Vector2(-24, 22) * k, c + Vector2(-14, 13) * k, Art.WHITE, 6 * k)
			Art.line(ci, c + Vector2(14, -13) * k, c + Vector2(24, -22) * k, Art.WHITE, 6 * k)
			Art.sparkle(ci, c + Vector2(26, -26) * k, 9 * k, Art.GOLD)


func draw_clue(ci: CanvasItem, id: String, r: Rect2) -> void:
	match id:
		"poster":
			var p := Rect2(r.position + Vector2(130, 0), Vector2(460, 396))
			Art.box(ci, p, Color("3a1d5c"), 12, Art.INK, 3, 6)
			Art.box(ci, p.grow(-10), Color(0, 0, 0, 0), 8, Art.GOLD, 3)
			Art.ctext(ci, Vector2(p.get_center().x, p.position.y + 44), "墨先生的魔术之夜", 32, Art.GOLD)
			var acts := ["一、读心机", "二、午夜吊桥", "三、扑克迷阵", "四、帽子戏法"]
			for i in acts.size():
				Art.text(ci, Vector2(p.position.x + 70, p.position.y + 110 + i * 52), acts[i], 30, Art.CREAM)
				Art.star(ci, Vector2(p.position.x + 46, p.position.y + 110 + i * 52), 9, Art.GOLD, Art.INK, 1.5)
			Art.para(ci, Rect2(p.position.x + 40, p.end.y - 92, p.size.x - 80, 70), "压轴好戏：消失的魔术师——他会从舞台上的活板门里消失！", 22, Color("e8d8f8"), Art.C)
		"joker":
			var card := Rect2(r.get_center().x - 150, r.position.y + 4, 300, 390)
			Art.box(ci, card, Art.WHITE, 18, Art.INK, 3, 6)
			Art.text(ci, card.position + Vector2(18, 28), "J", 34, Art.RED)
			Art.ctext(ci, Vector2(card.get_center().x, card.position.y + 92), "小丑牌", 32, Art.PURPLE)
			var hc := Vector2(card.get_center().x, card.position.y + 150)
			Art.tri(ci, hc + Vector2(-34, 10), hc + Vector2(0, -36), hc + Vector2(-4, 10), Art.RED, Art.INK, 2)
			Art.tri(ci, hc + Vector2(34, 10), hc + Vector2(0, -36), hc + Vector2(4, 10), Art.GREEN, Art.INK, 2)
			Art.disc(ci, hc + Vector2(0, 26), 22, Color("ffd9b0"), Art.INK, 2)
			Art.para(ci, Rect2(card.position.x + 22, card.position.y + 206, card.size.x - 44, 170),
				"活板门上的四个花色转轮，\n就是牌桌上画着花色的四个格子里的数。\n——墨", 24, Art.INK, Art.C)
		"cloth":
			var page := Rect2(r.position + Vector2(60, 0), Vector2(600, 396))
			Art.box(ci, page, Color("2e7d4f"), 14, Art.INK, 3, 6)
			var cell := 56.0
			var g := Rect2(page.position.x + 30, page.position.y + 30, cell * 6, cell * 6)
			Art.box(ci, g, Color("f6efe0"), 6, Art.INK, 3)
			var solved := on("cards_done")
			for i in 36:
				var p2 := g.position + Vector2((i % 6) * cell, (i / 6) * cell)
				var given := str(CARDS.givens)[i] != "."
				var si := SUIT_CELLS.find(i)
				if si >= 0:
					draw_suit(ci, SUITS[si], p2 + Vector2(cell * 0.5, cell * 0.5), 0.9)
				if given or solved:
					Art.ctext(ci, p2 + Vector2(cell * 0.5, cell * 0.5), str(CARDS.solution)[i], 30,
						Art.INK if given else (Art.WHITE if si >= 0 else Color("3a6ad0")), Art.INK if si >= 0 and not given else Art.CLEAR, 5)
			for k in range(1, 6):
				var w := 3.0 if k % 3 == 0 else 1.0
				ci.draw_line(Vector2(g.position.x + k * cell, g.position.y), Vector2(g.position.x + k * cell, g.end.y), Art.INK, w)
				var wh := 3.0 if k % 2 == 0 else 1.0
				ci.draw_line(Vector2(g.position.x, g.position.y + k * cell), Vector2(g.end.x, g.position.y + k * cell), Art.INK, wh)
			Art.para(ci, Rect2(g.end.x + 24, g.position.y + 20, page.end.x - g.end.x - 44, 300),
				"牌桌上的数独全部填好的时候，四张花色牌下面就会露出数字。" if not solved else "填好了！看看黑桃、红心、方块、梅花这四格。", 24, Art.CREAM)
		"journal":
			var pg := Rect2(r.position + Vector2(50, 0), Vector2(620, 396))
			Art.box(ci, pg, Color("f3e3c0"), 10, Art.INK, 3, 6)
			var lh := Art.line_height(26)
			for i in 8:
				Art.line(ci, pg.position + Vector2(40, 72 + (i + 1) * lh), pg.position + Vector2(580, 72 + (i + 1) * lh), Color("d9c49a"), 2)
			Art.text(ci, pg.position + Vector2(40, 40), "墨先生的日记 · 第一页", 28, Color("8a5a3a"))
			Art.para(ci, Rect2(pg.position + Vector2(40, 70), Vector2(540, 300)),
				"城堡下面还藏着一座迷宫：地窖、矿道、地下河……我把最得意的机关都放在了那里。\n能读到这一页，说明你已经是一个合格的魔术师助手了。\n往下走吧，别怕黑。——墨", 26, Art.INK)
