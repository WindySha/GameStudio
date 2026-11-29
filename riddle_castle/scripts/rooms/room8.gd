extends "res://scripts/room_kit.gd"
## Room 8 - the silent gallery (chapter two).
## 墨's note: every picture hides a number; read them in the order they were painted.
##   《向日葵》: count the flowers -> 7.
##   《古城堡》: torn into nine pieces (3 x 3 picture slide) -> once mended, the back of its
##               frame shows the number 5, and a UV torch is taped there.
##   《隐形画》: a blank canvas; under the UV torch a grid of numbers appears (nonogram) -> 2.
## The bust hides a small key -> the desk drawer -> the register (logic grid: which year,
## which painter) gives the order: 1888 古城堡, 1895 隐形画, 1902 向日葵 -> door 5-2-7.

const Slide = preload("res://scripts/puzzles/slide.gd")
const Nonogram = preload("res://scripts/puzzles/nonogram.gd")
const LogicGrid = preload("res://scripts/puzzles/logic_grid.gd")

const SUNFLOWERS := 7
const TAG_NUMBER := 5
const SLIDE := {"n": 3, "start": [4, 3, 6, 2, 8, 1, 5, 0, 7], "style": "picture", "title": "修补《古城堡》",
	"help": "点一块挨着空格的碎片，它就会滑过去。把画拼回原样！"}
const CANVAS := {"rows": [".###.", "#...#", "...#.", "..#..", "#####"], "title": "紫光下的画布",
	"help": "格子旁边的数字，是这一行（列）连在一起的黑格有几个", "color": Color("4a2a6a"),
	"reveal": "画布上出现了一个数字：2！"}
const CANVAS_DIGIT := 2
const YEARS := ["1888 年", "1895 年", "1902 年"]
const REGISTER := {"title": "馆长的登记簿", "positions": YEARS,
	"help": "点格子换名字，把每一年画的画和画家填好，再按“检查”",
	"cats": [{"name": "画", "values": ["古城堡", "隐形画", "向日葵"]},
		{"name": "画家", "values": ["老松", "青青", "小桐"]}],
	"clues": [
		{"text": "青青的画，是三幅里画得最晚的。", "type": "at", "a": "青青", "b": 2},
		{"text": "老松的画，比隐形画画得早。", "type": "before", "a": "老松", "b": "隐形画"},
		{"text": "向日葵不是小桐画的。", "type": "not_same", "a": "向日葵", "b": "小桐"},
		{"text": "古城堡比向日葵画得早。", "type": "before", "a": "古城堡", "b": "向日葵"},
		{"text": "小桐没有画古城堡。", "type": "not_same", "a": "小桐", "b": "古城堡"}],
	"solution": [["古城堡", "隐形画", "向日葵"], ["老松", "小桐", "青青"]]}
const DOOR_CODE := [5, 2, 7]


func room_items() -> Dictionary:
	return {
		"smallkey": {"name": "小铜钥匙", "desc": "一把小小的铜钥匙，像是开抽屉用的。"},
		"uv": {"name": "紫光手电", "desc": "照出来的光是紫色的，能让看不见的颜料发光。"},
	}


func room_clues() -> Dictionary:
	return {"note": "墨先生的便条", "sunflower": "《向日葵》", "tag": "《古城堡》画框背面",
		"canvas": "画布上的数字", "register": "登记簿（已填好）"}


func intro() -> String:
	return "这是一间安静的画廊，墙上的画好像都在看着我们。教授说，东翼是他的老师墨先生布置的——小心，墨先生最爱在画里藏东西！"


func setup() -> void:
	animated = true
	add_spot("sunflower", Rect2(140, 70, 200, 250))
	add_spot("castle_wall", Rect2(470, 60, 230, 190))
	add_spot("note", Rect2(930, 120, 100, 120))
	add_spot("lamps", Rect2(760, 20, 140, 60))
	add_spot("desk", Rect2(130, 360, 260, 140))
	add_spot("bust", Rect2(405, 270, 100, 230))
	add_spot("stand", Rect2(520, 280, 170, 220))
	add_spot("canvas", Rect2(730, 200, 170, 300))
	add_spot("rope", Rect2(500, 520, 420, 70))
	add_spot("bench", Rect2(180, 560, 260, 80))
	add_spot("door", Rect2(1062, 160, 108, 340))


func on_tap(id: String) -> void:
	match id:
		"note":
			show_clue("note")
		"sunflower":
			show_clue("sunflower")
		"castle_wall":
			if on("castle_fixed"):
				say("《古城堡》挂回墙上了。蓝天、红屋顶、两座塔——真好看。")
			else:
				say("墙上空着一块，下面的铜牌写着《古城堡》。画被撕坏了，放在旁边的架子上。", "think")
		"lamps":
			say("两盏射灯照着墙上的画。灯泡热乎乎的，可别摸。")
		"stand":
			if on("castle_fixed"):
				show_clue("tag")
			else:
				open_puzzle("res://scripts/puzzles/slide.gd", SLIDE, _on_castle_fixed)
		"canvas":
			if on("canvas_done"):
				show_clue("canvas")
			elif on("canvas_lit"):
				_open_canvas()
			else:
				say("一块雪白的画布，上面什么也没有。可墨先生说，这也是一幅画……", "think")
		"bust":
			if on("got_smallkey"):
				say("大理石胸像的底座抽屉已经空了。他的鼻子可真挺。")
			else:
				turn_on("got_smallkey")
				give("smallkey")
				say("胸像的底座上有个小抽屉，里面躺着一把【小铜钥匙】！", "wow")
		"desk":
			if on("register_done"):
				show_clue("register")
			elif on("drawer_open"):
				open_puzzle("res://scripts/puzzles/logic_grid.gd", REGISTER, _on_register_done)
			else:
				say("馆长的书桌。抽屉锁着，钥匙孔小小的。", "think")
		"rope":
			say("红色的天鹅绒围绳。上面挂着牌子：“请勿触摸展品”——咕咕不是展品，可以摸。")
		"bench":
			say("看画的长椅。坐下来歇一歇，画好像会动起来……其实是你累了。")
		"door":
			if not clues.has("note"):
				say("大门上有一把三位数的密码锁。墙上那张便条，也许说了密码藏在哪里。", "think")
			lock(DOOR_CODE, "画廊大门", _on_door_open, "三幅画的数字，按画好的先后排列")


func _on_castle_fixed() -> void:
	turn_on("castle_fixed")
	give("uv")
	note_clue("tag")
	sfx("open")
	say("画拼好了，挂回了墙上！画框背面写着“藏品 5 号”，还用胶带粘着一支【紫光手电】。", "happy")


func _open_canvas() -> void:
	open_puzzle("res://scripts/puzzles/nonogram.gd", CANVAS, func() -> void:
		turn_on("canvas_done")
		note_clue("canvas")
		say("隐形颜料画出了一个大大的 2！记进线索本了。", "wow"))


func _on_register_done() -> void:
	turn_on("register_done")
	note_clue("register")
	say("登记簿填好了！现在知道三幅画是哪一年画的了。", "happy")


func _on_door_open() -> void:
	turn_on("door_open")
	sfx("unlock")
	say("咔嗒——大门开了！墨先生的画，原来是用来藏密码的。", "happy")
	escape()


## Adds a clue to the notebook without opening it (used right after a puzzle).
func note_clue(id: String) -> void:
	if not clues.has(id):
		clues.append(id)
		changed()


func on_use(item: String, id: String) -> bool:
	if item == "uv" and id == "canvas":
		drop("uv")
		turn_on("canvas_lit")
		sfx("switch")
		say("紫光一照，画布上浮现出一圈数字和格子！", "wow")
		_open_canvas()
		return true
	if item == "smallkey" and id == "desk":
		drop("smallkey")
		turn_on("drawer_open")
		sfx("open")
		say("抽屉开了，里面是馆长的登记簿，可惜三幅画的那一页还没填完。点书桌打开它。", "happy")
		return true
	return false


func hints() -> Array:
	return [
		{"done": clues.has("note"), "spot": "note", "tips": ["门边的墙上贴着墨先生的便条，先看看它说了什么。"]},
		{"done": clues.has("sunflower"), "spot": "sunflower", "tips": ["便条说向日葵的数字要“数一数”。点开左边那幅《向日葵》。"]},
		{"done": on("castle_fixed"), "spot": "stand", "puzzle": "slide", "auto": true, "tips": [
			"架子上那幅《古城堡》被撕成了九块。点开它，把画拼回原样。",
			"先把第一行拼好（左上角是太阳左边的天空），再拼最左边一列，最后剩下的四块转着圈就能拼好。",
			"这块拼图要 21 步才能拼好。再点一次灯泡，咕咕演示给你看。"]},
		{"done": on("canvas_lit"), "spot": "canvas", "tips": [
			"拼好的画框背面粘着一支紫光手电。空白的画布用普通的眼睛看不见……",
			"先点右边格子里的紫光手电，再点那块空白的画布。"]},
		{"done": on("canvas_done"), "spot": "canvas", "puzzle": "nonogram", "auto": true, "tips": [
			"数字说的是“连在一起的黑格有几个”。最下面一行是 5：整行都要涂黑！",
			"先涂最确定的：最下面一行是 5，整行涂黑。第一行是 3，三格要连在一起；再对照每一列上面的数字，一格一格地推。",
			"答案是一个数字 2：第一行中间三格，第二行最左和最右，第三行右数第二格，第四行正中间，第五行全部。"]},
		{"done": on("got_smallkey"), "spot": "bust", "tips": ["书桌的抽屉要一把小钥匙。那尊大理石胸像的底座，好像有个小抽屉。"]},
		{"done": on("drawer_open"), "spot": "desk", "tips": ["用小铜钥匙打开书桌：先点钥匙，再点书桌。"]},
		{"done": on("register_done"), "spot": "desk", "puzzle": "logic_grid", "auto": true, "tips": [
			"先填最确定的：青青的画最晚，把青青放进 1902 年那一列。",
			"小桐既不画向日葵，也不画古城堡，所以小桐画的是隐形画。再想想：老松要比隐形画早……",
			"1888 年：古城堡，老松；1895 年：隐形画，小桐；1902 年：向日葵，青青。"]},
		{"done": on("door_open"), "spot": "door", "puzzle": "code_lock", "auto": true, "tips": [
			"便条说：三幅画各藏一个数字，按画好的先后（从早到晚）排起来，就是密码。",
			"从早到晚是：古城堡（1888）、隐形画（1895）、向日葵（1902）。它们的数字：画框背面 5，画布上 2，向日葵有几朵？",
			"向日葵一共 7 朵，所以密码是 5、2、7。"]},
	]


func walkthrough() -> Array:
	return [
		["tap", "note"], ["tap", "sunflower"], ["tap", "stand"], ["solve"],
		["use", "uv", "canvas"], ["solve"],
		["tap", "bust"], ["use", "smallkey", "desk"], ["tap", "desk"], ["solve"],
		["tap", "door"], ["solve"],
	]


static func selftest() -> Array:
	var errors: Array = []
	# the picture order comes from the register's solution (years run left to right)
	var digit_of := {"古城堡": TAG_NUMBER, "隐形画": CANVAS_DIGIT, "向日葵": SUNFLOWERS}
	var code: Array = []
	for name: String in REGISTER.solution[0]:
		code.append(digit_of[name])
	if code != DOOR_CODE:
		errors.append("room8: the pictures in year order give %s, the door code is %s" % [str(code), str(DOOR_CODE)])
	# the nonogram really draws the digit 2 (compare with a hand-drawn 2)
	if CANVAS.rows != [".###.", "#...#", "...#.", "..#..", "#####"]:
		errors.append("room8: the canvas picture changed, check that it still shows the digit %d" % CANVAS_DIGIT)
	if _sunflower_heads().size() != SUNFLOWERS:
		errors.append("room8: the painting shows %d sunflowers, not %d" % [_sunflower_heads().size(), SUNFLOWERS])
	for line in Slide.check_params(SLIDE):
		errors.append("room8 slide: " + line)
	if Slide.make_start(SLIDE)[1].size() < 18:
		errors.append("room8: the torn painting is too quick to mend")
	for line in Nonogram.check_params(CANVAS):
		errors.append("room8 canvas: " + line)
	for line in LogicGrid.check_params(REGISTER):
		errors.append("room8 register: " + line)
	return errors


# --------------------------------------------------------------------- drawing

func draw_room() -> void:
	backdrop("diamond", Color("6e2a36"), "wood", Color("c9a06a"), 500.0, 8)
	draw_rect(Rect2(-640, 0, 2560, 26), Color("4a1a24"))
	Art.box(self, Rect2(-640, 22, 2560, 10), Color("c9a25f"), 2, Art.INK, 2)
	_lamps()
	Props.frame(self, Rect2(150, 80, 180, 230), Color("d9a441"), _sunflowers)
	_plaque(Vector2(240, 330), "向日葵")
	glint(Vector2(322, 88), not clues.has("sunflower"))
	if on("castle_fixed"):
		Props.frame(self, Rect2(480, 70, 210, 160), Color("c9ced6"), _castle)
	else:
		Art.box(self, Rect2(480, 70, 210, 160), Color(0.0, 0.0, 0.0, 0.12), 6, Color(1, 1, 1, 0.18), 2)
		Art.disc(self, Vector2(585, 64), 4, Color("c9ced6"), Art.INK, 2)
		Art.line(self, Vector2(585, 64), Vector2(540, 86), Color(Art.INK, 0.5), 2)
		Art.line(self, Vector2(585, 64), Vector2(630, 86), Color(Art.INK, 0.5), 2)
	_plaque(Vector2(585, 250), "古城堡")
	Props.paper(self, Vector2(980, 180), Vector2(80, 100), 0.06, Color("fff6dc"))
	Art.disc(self, Vector2(1005, 214), 9, Art.RED.darkened(0.15), Art.INK, 2)
	Art.ctext(self, Vector2(1005, 214), "墨", 12, Art.CREAM)
	Art.disc(self, Vector2(980, 132), 5, Art.RED, Art.INK, 2)
	glint(Vector2(1020, 128), not clues.has("note"))
	_desk()
	_bust()
	_stand()
	_canvas()
	_rope()
	_bench()
	Props.door(self, Rect2(1072, 170, 96, 320), on("door_open"), Color("e6d7bd"), "arch")


func _lamps() -> void:
	for x in [240.0, 585.0]:
		Art.line(self, Vector2(x + 60, 26), Vector2(x + 40, 44), Art.INK, 4)
		Art.poly(self, PackedVector2Array([Vector2(x + 26, 40), Vector2(x + 54, 40), Vector2(x + 48, 60), Vector2(x + 32, 60)]), Color("3a3a4a"), Art.INK, 2.5)
		Art.poly(self, PackedVector2Array([Vector2(x + 32, 60), Vector2(x + 48, 60), Vector2(x + 90, 280), Vector2(x - 10, 280)]), Color(1, 0.95, 0.75, 0.07), Art.CLEAR, 0)
	# the two lamps also over the canvas side
	Art.box(self, Rect2(790, 30, 80, 14), Color("3a3a4a"), 6, Art.INK, 2)
	for k in 2:
		Props.bulb(self, Vector2(806 + k * 48, 54), 9, true, Color("fff1b0"))


func _plaque(c: Vector2, title_text: String) -> void:
	Art.box(self, Rect2(c.x - 46, c.y - 12, 92, 24), Color("c9a25f"), 4, Art.INK, 2)
	Art.ctext(self, c, title_text, 16, Art.INK)


## The sunflower painting inside r: a blue vase with SUNFLOWERS flowers.
static func _sunflowers(ci: CanvasItem, r: Rect2) -> void:
	Art.grad(ci, r, Color("f7e2a8"), Color("e8b86a"))
	ci.draw_rect(Rect2(r.position.x, r.end.y - r.size.y * 0.22, r.size.x, r.size.y * 0.22), Color("a8693a"))
	var vase := Vector2(r.get_center().x, r.end.y - r.size.y * 0.12)
	var k := r.size.x / 160.0
	for h: Vector2 in _sunflower_heads():
		var head := r.position + h * r.size
		Art.line(ci, vase + Vector2(0, -40) * k, head, Color("4f8a3a"), 3 * k)
	for h: Vector2 in _sunflower_heads():
		var head2 := r.position + h * r.size
		for p in 10:
			var a := TAU * p / 10.0
			Art.oval(ci, head2 + Vector2(cos(a), sin(a)) * 11 * k, 6 * k, 6 * k, Color("ffc93c"), Art.INK, maxf(1.0, 1.5 * k))
		Art.disc(ci, head2, 8 * k, Color("7a4a1e"), Art.INK, maxf(1.0, 1.5 * k))
	Props.vase(ci, vase + Vector2(0, 8) * k, 1.1 * k, Color("4d8fe8"))


## Flower heads in the painting, in 0..1 picture coordinates.
static func _sunflower_heads() -> Array:
	return [Vector2(0.24, 0.2), Vector2(0.5, 0.13), Vector2(0.76, 0.21), Vector2(0.33, 0.39),
		Vector2(0.66, 0.38), Vector2(0.16, 0.52), Vector2(0.84, 0.52)]


## The mended castle picture (the very scene the slide puzzle cuts up).
static func _castle(ci: CanvasItem, r: Rect2) -> void:
	for part: Array in Slide.PIC:
		var pts := Slide._shape(part)
		var out := PackedVector2Array()
		for q in pts:
			out.append(r.position + q * r.size)
		Art.clipped(ci, out, r, part[0])


## The torn picture as it lies on the stand: the nine pieces in the puzzle's start order.
func _torn(ci: CanvasItem, r: Rect2) -> void:
	var tiles: Array = SLIDE.start
	var cs := r.size / 3.0
	for i in 9:
		var v := int(tiles[i])
		var dst := Rect2(r.position + Vector2(i % 3, i / 3) * cs, cs)
		if v == 0:
			ci.draw_rect(dst, Color("3a2a22"))
			continue
		var home := v - 1
		var src := Rect2(Vector2(home % 3, home / 3) * cs, cs)
		ci.draw_set_transform(dst.position - src.position, 0.0, Vector2.ONE)
		for part: Array in Slide.PIC:
			var pts := Slide._shape(part)
			var out := PackedVector2Array()
			for q in pts:
				out.append(q * r.size)
			Art.clipped(ci, out, src, part[0])
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		ci.draw_rect(dst.grow(-1), Color(Art.INK, 0.8), false, 2.0)


func _desk() -> void:
	Props.table(self, Rect2(140, 372, 240, 128), Color("8a5529"))
	Art.box(self, Rect2(176, 398, 168, 46), Color("6b4024"), 6, Art.INK, 3)
	if on("drawer_open"):
		Art.box(self, Rect2(170, 430, 180, 40), Color("a8693a"), 6, Art.INK, 3)
		Art.box(self, Rect2(214, 420, 92, 22), Color("2f5a8a") if not on("register_done") else Color("3a8a5a"), 4, Art.INK, 2)
		glint(Vector2(316, 420), not on("register_done"))
	else:
		Art.disc(self, Vector2(260, 421), 6, Art.GOLD, Art.INK, 2)
		Art.box(self, Rect2(257, 426, 6, 8), Art.INK, 2)
	Props.lamp(self, Vector2(340, 372), 0.6, true, Color("8fd3a8"))
	Props.paper(self, Vector2(200, 364), Vector2(56, 18), -0.05)


func _bust() -> void:
	Props.pedestal(self, Rect2(415, 362, 80, 138), Color("e4ddd0"))
	Props.bust(self, Vector2(455, 362), 0.95, Color("ece6da"))
	if on("got_smallkey"):
		Art.box(self, Rect2(437, 420, 36, 18), Color("3a3028"), 3, Art.INK, 2)
	else:
		Art.box(self, Rect2(437, 420, 36, 18), Color("d4ccbc"), 3, Art.INK, 2)
		Art.disc(self, Vector2(455, 429), 3, Art.INK, Art.CLEAR, 0)
		glint(Vector2(486, 410))


func _stand() -> void:
	# a wooden display stand (or an empty one once the picture is back on the wall)
	Art.line(self, Vector2(560, 498), Vector2(590, 300), Color("6b4526"), 8)
	Art.line(self, Vector2(650, 498), Vector2(620, 300), Color("6b4526"), 8)
	Art.line(self, Vector2(605, 290), Vector2(605, 498), Color("5a3a20"), 6)
	Art.box(self, Rect2(540, 402, 130, 12), Color("8a5529"), 3, Art.INK, 2.5)
	if on("castle_fixed"):
		Art.box(self, Rect2(560, 330, 90, 70), Color("c9ced6"), 4, Art.INK, 2)
		Art.box(self, Rect2(570, 340, 70, 50), Color("e6dfd0"), 2, Art.INK, 1.5)
		Art.ctext(self, Vector2(605, 365), str(TAG_NUMBER), 26, Art.INK)
		return
	var r := Rect2(536, 292, 138, 108)
	Art.box(self, r.grow(6), Color("c9ced6"), 4, Art.INK, 2.5)
	_torn(self, r)
	glint(Vector2(676, 290))


func _canvas() -> void:
	# easel
	Art.line(self, Vector2(760, 500), Vector2(800, 210), Color("8a5529"), 8)
	Art.line(self, Vector2(870, 500), Vector2(830, 210), Color("8a5529"), 8)
	Art.line(self, Vector2(815, 230), Vector2(815, 470), Color("6b4526"), 6)
	Art.box(self, Rect2(738, 392, 154, 12), Color("a8693a"), 3, Art.INK, 2.5)
	var c := Rect2(745, 220, 140, 170)
	Art.box(self, c, Color("fbf8f0"), 3, Art.INK, 3)
	if on("canvas_lit") or on("canvas_done"):
		Art.glow(self, c.get_center(), 120, Color(0.7, 0.4, 1.0, 0.35))
		var cell := 22.0
		var g := Rect2(c.get_center() - Vector2(cell * 2.5, cell * 2.5 - 10), Vector2(cell * 5, cell * 5))
		for i in 6:
			Art.line(self, Vector2(g.position.x + i * cell, g.position.y), Vector2(g.position.x + i * cell, g.end.y), Color(0.55, 0.3, 0.9, 0.5), 1.5)
			Art.line(self, Vector2(g.position.x, g.position.y + i * cell), Vector2(g.end.x, g.position.y + i * cell), Color(0.55, 0.3, 0.9, 0.5), 1.5)
		if on("canvas_done"):
			var rows: Array = CANVAS.rows
			for y in 5:
				for x in 5:
					if str(rows[y])[x] == "#":
						draw_rect(Rect2(g.position + Vector2(x, y) * cell, Vector2(cell, cell)).grow(-2), Color("4a2a6a"))
		else:
			glint(Vector2(c.end.x - 8, c.position.y + 8))


func _rope() -> void:
	for x in [520.0, 710.0, 900.0]:
		Art.shadow(self, Vector2(x, 588), 18, 5)
		Art.box(self, Rect2(x - 5, 520, 10, 66), Color("c9a25f"), 4, Art.INK, 2)
		Art.disc(self, Vector2(x, 518), 9, Art.GOLD, Art.INK, 2)
	for k in 2:
		var a := Vector2(520 + k * 190, 528)
		var b := Vector2(710 + k * 190, 528)
		var pts := PackedVector2Array()
		for i in 13:
			var f := i / 12.0
			pts.append(a.lerp(b, f) + Vector2(0, sin(f * PI) * 26))
		Art.path(self, pts, Art.INK, 9)
		Art.path(self, pts, Color("b0303f"), 6)


func _bench() -> void:
	Art.shadow(self, Vector2(310, 634), 130, 8)
	for x in [200.0, 400.0]:
		Art.box(self, Rect2(x, 594, 16, 40), Color("5a3a20"), 3, Art.INK, 2)
	Art.box(self, Rect2(184, 580, 252, 20), Color("8a5529"), 6, Art.INK, 3)


func draw_item(ci: CanvasItem, id: String, r: Rect2) -> void:
	var k := r.size.x / 70.0
	match id:
		"smallkey":
			ci.draw_set_transform(r.get_center(), -0.6, Vector2.ONE)
			Art.key(ci, Vector2(4, 0) * k, 0.7 * k, Color("d9a441"))
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"uv":
			ci.draw_set_transform(r.get_center(), -0.7, Vector2.ONE)
			Art.box(ci, Rect2(Vector2(-26, -9) * k, Vector2(40, 18) * k), Color("3a3a4a"), 4 * k, Art.INK, 2)
			Art.box(ci, Rect2(Vector2(12, -13) * k, Vector2(14, 26) * k), Color("5a5a6a"), 4 * k, Art.INK, 2)
			Art.disc(ci, Vector2(27, 0) * k, 8 * k, Color("b78cff"), Art.INK, 2)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func draw_clue(ci: CanvasItem, id: String, r: Rect2) -> void:
	match id:
		"note":
			var p := Rect2(r.position + Vector2(70, 0), Vector2(580, 392))
			Art.box(ci, p, Color("fff6dc"), 8, Art.INK, 3, 8)
			Art.para(ci, Rect2(p.position + Vector2(40, 30), Vector2(500, 300)),
				"这里的三幅画，各藏着一个数字：\n《向日葵》——数一数花。\n《古城堡》——写在画框背面。\n《隐形画》——要用特别的光才看得见。\n\n把它们按画好的先后（从早到晚）排一排，就是大门的密码。", 26, Art.INK)
			Art.disc(ci, p.end - Vector2(56, 46), 26, Art.RED.darkened(0.15), Art.INK, 3)
			Art.ctext(ci, p.end - Vector2(56, 46), "墨", 30, Art.CREAM)
		"sunflower":
			Props.frame(ci, Rect2(r.position + Vector2(200, 0), Vector2(320, 380)), Color("d9a441"), _sunflowers)
		"tag":
			var back := Rect2(r.position + Vector2(130, 20), Vector2(460, 330))
			Art.wood(ci, back, Color("c9a06a"), 60, true, 4)
			ci.draw_rect(back, Art.INK, false, 3.0)
			Art.box(ci, Rect2(back.position + Vector2(130, 90), Vector2(200, 140)), Color("fffaf0"), 6, Art.INK, 3)
			Art.ctext(ci, back.position + Vector2(230, 124), "藏品", 28)
			Art.ctext(ci, back.position + Vector2(230, 182), "%d 号" % TAG_NUMBER, 54, Art.RED.darkened(0.2))
			Art.ctext(ci, Vector2(back.get_center().x, back.end.y + 26), "《古城堡》画框的背面", 22, Color("7a6a8c"))
		"canvas":
			var cv := Rect2(r.position + Vector2(230, 10), Vector2(260, 330))
			Art.box(ci, cv, Color("fbf8f0"), 4, Art.INK, 3)
			Art.glow(ci, cv.get_center(), 200, Color(0.7, 0.4, 1.0, 0.3))
			var cell := 44.0
			var g := Rect2(cv.get_center() - Vector2(cell * 2.5, cell * 2.5), Vector2(cell * 5, cell * 5))
			var rows: Array = CANVAS.rows
			for y in 5:
				for x in 5:
					if str(rows[y])[x] == "#":
						ci.draw_rect(Rect2(g.position + Vector2(x, y) * cell, Vector2(cell, cell)).grow(-2), Color("4a2a6a"))
			Art.ctext(ci, Vector2(cv.get_center().x, cv.end.y + 30), "《隐形画》在紫光下", 22, Color("7a6a8c"))
		"register":
			var book := Rect2(r.position + Vector2(60, 10), Vector2(600, 370))
			Art.box(ci, book, Color("fffaf0"), 10, Art.INK, 3, 6)
			Art.ctext(ci, Vector2(book.get_center().x, book.position.y + 36), "馆藏登记（已核对）", 30)
			var cols := [140.0, 330.0, 480.0]
			for k in 3:
				Art.text(ci, book.position + Vector2(cols[k] - 30, 92), ["年份", "画", "画家"][k], 24, Color("7a6a8c"))
			for i in 3:
				var y := book.position.y + 150 + i * 70
				Art.line(ci, Vector2(book.position.x + 40, y - 34), Vector2(book.end.x - 40, y - 34), Color("d9d2bd"), 2)
				Art.text(ci, Vector2(book.position.x + cols[0] - 30, y), YEARS[i], 26)
				Art.text(ci, Vector2(book.position.x + cols[1] - 30, y), "《%s》" % REGISTER.solution[0][i], 26)
				Art.text(ci, Vector2(book.position.x + cols[2] - 30, y), REGISTER.solution[1][i], 26)
