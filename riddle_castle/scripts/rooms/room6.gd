extends "res://scripts/room_base.gd"
## Room 6 - the top of the clock tower (finale). The professor is locked in his workshop.
## Safe (magic square) -> big gear.  Owl statues (truth and lies, two rounds) -> winding key.
## Gear wall (needs both) -> the tower clock runs -> the cuckoo house opens: a scroll with
## four classic brain-teasers whose answers 4-6-2-3 open the workshop door.

const Gears = preload("res://scripts/puzzles/gears.gd")
const TruthOwls = preload("res://scripts/puzzles/truth_owls.gd")

const CODE: Array[int] = [4, 6, 2, 3]
const QUESTIONS: Array[String] = [
	"把一根木头锯成 5 段，要锯几次？",
	"一条 10 米长的小路，每隔 2 米种一棵树，\n两头都种，一共要种几棵？",
	"笼子里有鸡和兔一共 3 只，\n数一数有 10 条腿。兔子有几只？",
	"井深 5 米。蜗牛白天向上爬 3 米，\n晚上滑下 2 米。第几天它能爬出井口？",
]
const CLOCK := Vector2(640, 200)
const MOTOR := Vector2(185, 287)
const TRAIN_SCALE := 0.361

var _bell_at := -100.0
var _prof_line := 0


func room_items() -> Dictionary:
	return {
		"gear": {"name": "大齿轮", "desc": "一个沉甸甸的蓝色大齿轮。"},
		"winder": {"name": "发条钥匙", "desc": "给马达上发条用的钥匙。"},
	}


func room_clues() -> Dictionary:
	return {"blueprint": "教授的图纸", "scroll": "终极谜题"}


func intro() -> String:
	return "这里是钟楼的最顶上，教授就被锁在右边的工作间里！大钟停了，先想办法让它重新走起来吧。"


func setup() -> void:
	animated = true
	add_spot("clock", Rect2(520, 70, 240, 250))
	add_spot("gears", Rect2(130, 140, 320, 240))
	add_spot("bench", Rect2(140, 390, 320, 112))
	add_spot("bell", Rect2(840, 40, 100, 130))
	add_spot("owls", Rect2(786, 250, 208, 100))
	add_spot("safe", Rect2(820, 378, 140, 128))
	add_spot("blueprint", Rect2(694, 350, 96, 110))
	add_spot("cuckoo", Rect2(596, 322, 88, 96))
	add_spot("prof", Rect2(1024, 174, 122, 138))
	add_spot("door", Rect2(1010, 314, 150, 190))


func on_tap(id: String) -> void:
	match id:
		"safe":
			if on("safe_open"):
				say("保险箱已经空了。")
			else:
				open_puzzle("res://scripts/puzzles/magic_square.gd", {}, func() -> void:
					turn_on("safe_open")
					sfx("open")
					give("gear")
					say("保险箱打开了！里面有一个大齿轮。", "happy"))
		"owls":
			if on("owls_done"):
				say("三只猫头鹰雕像安安静静地站着，不再说话了。")
			else:
				open_puzzle("res://scripts/puzzles/truth_owls.gd", {}, func() -> void:
					turn_on("owls_done")
					give("winder")
					say("金猫头鹰张开嘴，吐出了一把发条钥匙！", "happy"))
		"gears":
			if on("clock_run"):
				say("齿轮咔哒咔哒地转着，一个带动一个，大钟走起来了！", "happy")
			else:
				open_puzzle("res://scripts/puzzles/gears.gd", {"big": on("gear_in"), "winder": on("wound")}, func() -> void:
					turn_on("clock_run")
					sfx("bell")
					say("当——当——大钟走起来了！钟下面的小木屋打开了门，里面有一卷纸。", "wow"))
		"cuckoo":
			if on("clock_run"):
				show_clue("scroll")
			else:
				say("大钟下面有一座小木屋，门关得紧紧的。大钟走起来，它才会打开吧？", "think")
		"blueprint":
			show_clue("blueprint")
		"clock":
			if on("clock_run"):
				say("大钟滴答滴答地走着，真好听！", "happy")
			else:
				say("这是大钟的背面。指针一动也不动——带动它的齿轮断开了。", "think")
		"bench":
			if on("clock_run"):
				say("教授的工作台。齿轮都装到墙上去了。")
			elif on("gear_in"):
				say("三个齿轮都在这儿了。点一下齿轮墙，把它们装到轴上吧。")
			else:
				say("工作台上有一个小齿轮和一个中齿轮。墙上有三根轴，好像还少一个大的。", "think")
		"bell":
			_bell_at = t
			sfx("bell")
			say("当——钟声传遍了整座城堡。")
		"prof":
			_professor_talks()
		"door":
			if not clues.has("scroll"):
				say("门上有一把四位密码锁，四个轮子上标着 1、2、3、4。密码藏在哪里呢？", "think")
			open_puzzle("res://scripts/puzzles/code_lock.gd", {"code": CODE, "title": "工作间的密码锁",
				"help": "四道题的答案，就是四位密码", "label": _lock_label}, _on_free)


func _professor_talks() -> void:
	if on("clock_run"):
		say("教授说：“大钟走起来了！快看看小木屋里的纸卷，四道题的答案就是密码！”", "happy")
		return
	var lines: Array[String] = [
		"教授在窗户里招手：“小侦探，你终于来啦！我把自己锁在里面了，密码……我给忘了！”",
		"教授说：“密码藏在大钟里。先让大钟重新走起来吧！对了，我的茶都放凉了……”",
		"教授说：“别着急，慢慢想。我在里面数齿轮玩，已经数到第 386 个了。”",
	]
	say(lines[_prof_line % lines.size()], "wow" if _prof_line == 0 else "normal")
	_prof_line += 1


func _on_free() -> void:
	turn_on("free")
	sfx("unlock")
	say("教授冲了出来：“太棒了，小侦探！你的脑袋比我的齿轮转得还快，谢谢你救了我！”", "happy")
	escape()


func _lock_label(ci: CanvasItem, index: int, c: Vector2) -> void:
	Art.disc(ci, c, 21, Art.CREAM, Art.INK, 3)
	Art.ctext(ci, c, str(index + 1), 28)


func on_use(item: String, id: String) -> bool:
	if item == "gear" and (id == "gears" or id == "bench"):
		drop("gear")
		turn_on("gear_in")
		sfx("use")
		say("大齿轮也放到工作台上了。点一下齿轮墙，把三个齿轮装到轴上吧。", "happy")
		return true
	if item == "winder" and id == "gears":
		drop("winder")
		turn_on("wound")
		sfx("gear")
		say("咔咔咔——马达的发条上紧了！", "happy")
		return true
	return false


func hints() -> Array:
	return [
		{"done": on("safe_open"), "spot": "safe", "puzzle": "magic_square", "auto": true, "tips": [
			"点开保险箱。每一行、每一列、每条斜线加起来都要是 15。先找只差一个数的那条线。",
			"中间一列已经有 5 和 1，最上面就是 15 - 5 - 1 = 9。斜线上有 4 和 5，右下角就是 6。接着算别的线。",
			"答案：第一行 4、9、2，第二行 3、5、7，第三行 8、1、6。"]},
		{"done": on("owls_done"), "spot": "owls", "puzzle": "truth_owls", "auto": true, "tips": [
			"点开架子上的三只猫头鹰雕像。先假设发条在某一只那里，再数一数有几句真话。",
			"第一关只有一句真话。假如发条在银猫头鹰那里：金说了假话，银说了假话，只有铜说了真话——正好一句！",
			"第一关选银猫头鹰。第二关只有一句假话：假如发条在金猫头鹰那里，只有金自己说了假话，所以选金猫头鹰。"]},
		{"done": on("gear_in"), "spot": "gears", "tips": [
			"把大齿轮送到齿轮墙去：先点右边格子里的大齿轮，再点齿轮墙。"]},
		{"done": on("wound"), "spot": "gears", "tips": [
			"马达要上发条：先点右边格子里的发条钥匙，再点齿轮墙。"]},
		{"done": on("clock_run"), "spot": "gears", "puzzle": "gears", "auto": true, "tips": [
			"点开齿轮墙。三个齿轮要一个咬住一个，把马达和大钟连起来。挤在一起、碰不到都不行。",
			"从左到右，三根轴上依次装：大齿轮、小齿轮、中齿轮。",
			"相邻的齿轮转的方向相反。一串 5 个齿轮，第 1、3、5 个方向相同，所以马达也选“顺时针”，再按“开动”。"]},
		{"done": clues.has("scroll"), "spot": "cuckoo", "tips": [
			"大钟下面的小木屋打开了，点一下，看看里面的纸卷。"]},
		{"done": on("free"), "spot": "door", "puzzle": "code_lock", "auto": true, "tips": [
			"纸卷上有四道题，每题的答案是密码的一位。画一画、数一数：锯 1 次木头变 2 段；种树要数间隔；兔子可以一只一只地试。",
			"第 1 题：锯成 5 段要锯 4 次。第 2 题：10 米有 5 个间隔，两头都种，一共 5 + 1 = 6 棵。第 3 题：2 只兔子加 1 只鸡，2 × 4 + 2 = 10 条腿，兔子有 2 只。",
			"第 4 题：蜗牛每天只多爬 1 米，两天后在 2 米高，第 3 天白天再爬 3 米就出井了。密码是 4、6、2、3，去开工作间的门吧。"]},
	]


func walkthrough() -> Array:
	return [
		["tap", "prof"], ["tap", "blueprint"],
		["tap", "safe"], ["solve"],
		["tap", "owls"], ["solve"],
		["use", "gear", "gears"], ["use", "winder", "gears"],
		["tap", "gears"], ["solve"],
		["tap", "cuckoo"],
		["tap", "door"], ["solve"],
	]


## The four brain-teasers, worked out by simple simulation, must give the door code.
static func selftest() -> Array:
	var errors: Array = []
	var answers: Array[int] = []
	# 1. sawing a log into 5 pieces: every cut makes one more piece
	var pieces := 1
	var cuts := 0
	while pieces < 5:
		pieces += 1
		cuts += 1
	answers.append(cuts)
	# 2. a 10 m path, a tree every 2 m, both ends planted
	var trees := 0
	var at := 0
	while at <= 10:
		trees += 1
		at += 2
	answers.append(trees)
	# 3. chickens and rabbits: 3 animals, 10 legs
	var rabbit_options: Array[int] = []
	for rabbits in 4:
		if rabbits * 4 + (3 - rabbits) * 2 == 10:
			rabbit_options.append(rabbits)
	if rabbit_options.size() != 1:
		errors.append("room6: the chicken-and-rabbit question has %d answers" % rabbit_options.size())
	answers.append(rabbit_options[0] if not rabbit_options.is_empty() else -1)
	# 4. the snail in a 5 m well: up 3 m by day, down 2 m by night
	var height := 0
	var day := 0
	while true:
		day += 1
		height += 3
		if height >= 5:
			break
		height -= 2
	answers.append(day)
	if answers != CODE:
		errors.append("room6: the teasers give %s but the door code is %s" % [str(answers), str(CODE)])
	if QUESTIONS.size() != CODE.size():
		errors.append("room6: questions and code digits do not match")
	return errors


# --------------------------------------------------------------------- drawing

func draw_room() -> void:
	var ext := 640.0
	var run := on("clock_run")
	# brick tower wall, darker towards the roof, and a plank floor
	Art.bricks(self, Rect2(-ext, -400, W + ext * 2, 900), Color("8a6d66"), 112, 50, 6)
	Art.grad(self, Rect2(-ext, -400, W + ext * 2, 640), Color(0.1, 0.07, 0.2, 0.62), Color(0.1, 0.07, 0.2, 0.0))
	Art.wood(self, Rect2(-ext, 500, W + ext * 2, 640), Color("a8743f"), 58, false, 5)
	draw_rect(Rect2(-ext, 488, W + ext * 2, 14), Color("5c3b22"))
	draw_rect(Rect2(-ext, 500, W + ext * 2, 8), Color(0, 0, 0, 0.25))
	# roof beams
	for flip: int in [0, 1]:
		var brace := PackedVector2Array([Vector2(40, 30), Vector2(98, 30), Vector2(-40, 320), Vector2(-98, 320)])
		if flip == 1:
			for i in brace.size():
				brace[i] = Vector2(W - brace[i].x, brace[i].y)
		Art.poly(self, brace, Color("6b4526"), Art.INK, 3)
		# on wide phones the brace ends on a post instead of in mid-air
		Art.wood(self, Rect2(-114.0 if flip == 0 else W + 70.0, 34, 44, 456), Color("6b4526"), 44, true, 11 + flip)
		draw_rect(Rect2(-114.0 if flip == 0 else W + 70.0, 34, 44, 456), Art.INK, false, 3.0)
	Art.wood(self, Rect2(-ext, 0, W + ext * 2, 34), Color("6b4526"), 34, false, 9)
	draw_rect(Rect2(-ext, 31, W + ext * 2, 4), Color(Art.INK, 0.8))
	# the shaft that carries the motion from the gear wall to the clock
	Art.line(self, Vector2(396, 284), Vector2(516, 240), Art.INK, 13)
	Art.line(self, Vector2(396, 284), Vector2(516, 240), Color("c9a25f"), 7)

	_clock(run)
	_cuckoo(run)
	_gear_wall(run)
	_wall_bits()
	_bell()
	_owl_shelf()
	_door()
	# floor things
	Art.oval(self, Vector2(660, 606), 214, 44, Color("3f6f8a"), Art.INK, 3)
	Art.oval(self, Vector2(660, 606), 184, 33, Color("5b93ad"), Color("f5e3b0"), 4)
	_bench(run)
	_crate()
	_safe()


func _clock(run: bool) -> void:
	var c := CLOCK
	Art.glow(self, c, 260, Color(1, 0.9, 0.55, 0.42 if run else 0.24))
	Art.disc(self, c, 140, Color("4a3628"), Art.INK, 4)
	Art.disc(self, c, 124, Color("ffe9a8") if run else Color("e3d3a4"), Art.INK, 3)
	for i in 12:
		var d := Vector2.from_angle(TAU * i / 12.0)
		Art.line(self, c + d * 100, c + d * 116, Color("7a5a3a"), 8.0 if i % 3 == 0 else 5.0)
	Gears.draw_gear(self, c, 46, 12, t * 0.9 if run else 0.4, Color("d9a441"), 6.0)
	var minute := (t * 0.5 if run else TAU * 2.0 / 12.0) - PI / 2
	var hour := (t * 0.5 / 12.0 if run else 0.0) + TAU * 10.0 / 12.0 - PI / 2
	Art.line(self, c, c + Vector2.from_angle(hour) * 62, Art.INK, 10)
	Art.line(self, c, c + Vector2.from_angle(minute) * 98, Art.INK, 7)
	Art.disc(self, c, 11, Art.RED, Art.INK, 3)


func _cuckoo(run: bool) -> void:
	Art.box(self, Rect2(602, 352, 76, 60), Color("b9783f"), 8, Art.INK, 3)
	Art.tri(self, Vector2(590, 358), Vector2(690, 358), Vector2(640, 322), Color("a23b4a"), Art.INK, 3)
	var door := Rect2(622, 366, 36, 40)
	if not run:
		Art.box(self, door, Color("d9a441"), 12, Art.INK, 2.5)
		Art.disc(self, Vector2(651, 388), 3, Art.INK, Art.CLEAR, 0)
		return
	Art.box(self, door, Color("2a1b12"), 12, Art.INK, 2.5)
	Art.poly(self, PackedVector2Array([Vector2(658, 366), Vector2(676, 373), Vector2(676, 411), Vector2(658, 406)]), Color("d9a441"), Art.INK, 2.5)
	Art.box(self, Rect2(626, 383, 28, 16), Art.PAPER, 7, Art.INK, 2)
	draw_rect(Rect2(637, 384, 6, 14), Art.RED)
	if not clues.has("scroll"):
		Art.sparkle(self, Vector2(660, 372), 11 + sin(t * 4.0) * 2.5, Color(1, 1, 1, 0.95))


func _gear_wall(run: bool) -> void:
	var plate := Rect2(140, 150, 300, 222)
	Art.box(self, plate, Color("39456b"), 14, Art.INK, 3)
	for corner: Vector2 in [Vector2(154, 164), Vector2(426, 164), Vector2(154, 358), Vector2(426, 358)]:
		Art.disc(self, corner, 4.5, Color("5a6894"), Art.INK, 1.5)
	var sizes: Array = [3, 1, 2] if run else [0, 0, 0]
	Gears.draw_train(self, MOTOR, TRAIN_SCALE, sizes, t * 1.3 if run else 0.0)
	Art.disc(self, MOTOR, 8, Art.RED, Art.INK, 2)
	if on("wound"):
		# the winding key sits in the motor, seen from the front: two golden loops
		var turn := t * 1.3 if run else 0.6
		for side: int in [-1, 1]:
			var wing := MOTOR + Vector2.from_angle(turn) * 10.0 * side
			Art.disc(self, wing, 8, Art.GOLD, Art.INK, 2.5)
			Art.disc(self, wing, 3, Art.GOLD.darkened(0.4), Art.CLEAR, 0)
		Art.disc(self, MOTOR, 4, Art.GOLD.darkened(0.2), Art.INK, 2)
	if not run:
		Art.sparkle(self, Vector2(416, 176), 10 + sin(t * 4.0) * 2.0, Color(1, 1, 1, 0.9))


func _wall_bits() -> void:
	# tool board
	var board := Rect2(498, 356, 84, 78)
	Art.box(self, board, Color("b98a55"), 8, Art.INK, 3)
	Art.line(self, Vector2(518, 372), Vector2(518, 420), Color("9aa3b5"), 6)
	Art.disc(self, Vector2(518, 370), 8, Color("9aa3b5"), Art.INK, 2)
	Art.line(self, Vector2(542, 380), Vector2(542, 420), Color("8a5529"), 6)
	Art.box(self, Rect2(530, 366, 24, 14), Color("7d8596"), 3, Art.INK, 2)
	Art.line(self, Vector2(566, 398), Vector2(566, 420), Art.RED, 7)
	Art.line(self, Vector2(566, 368), Vector2(566, 398), Color("9aa3b5"), 3)
	# the blueprint pinned next to the cuckoo house
	draw_set_transform(Vector2(742, 405), 0.05, Vector2.ONE)
	Art.box(self, Rect2(-42, -49, 84, 98), Color("2f5f9e"), 4, Art.INK, 2.5)
	Art.ring(self, Vector2(-12, -8), 15, Color(1, 1, 1, 0.9), 2.5)
	Art.ring(self, Vector2(14, 6), 10, Color(1, 1, 1, 0.9), 2.5)
	for i in 3:
		Art.line(self, Vector2(-30, 26 + i * 8), Vector2(30 - i * 14, 26 + i * 8), Color(1, 1, 1, 0.7), 2)
	Art.disc(self, Vector2(-34, -41), 4, Art.RED, Art.INK, 1.5)
	Art.disc(self, Vector2(34, -41), 4, Art.RED, Art.INK, 1.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if not clues.has("blueprint"):
		Art.sparkle(self, Vector2(778, 364), 10 + sin(t * 4.0 + 1.0) * 2.0, Color(1, 1, 1, 0.95))
	# lantern
	Art.line(self, Vector2(476, 34), Vector2(476, 82), Art.INK, 3)
	Art.glow(self, Vector2(476, 104), 120, Color(1, 0.8, 0.4, 0.4 + 0.05 * sin(t * 7.0)))
	Art.box(self, Rect2(462, 86, 28, 38), Color("ffd76a"), 6, Art.INK, 3)
	Art.box(self, Rect2(457, 80, 38, 9), Art.INK, 4)
	Art.box(self, Rect2(459, 122, 34, 7), Art.INK, 3)


func _bell() -> void:
	var age := t - _bell_at
	var swing := 0.24 * sin(age * 9.0) * exp(-age * 1.5) if age < 6.0 else 0.0
	draw_set_transform(Vector2(890, 34), swing, Vector2.ONE)
	Art.line(self, Vector2(0, 0), Vector2(0, 34), Art.INK, 5)
	Art.disc(self, Vector2(0, 124), 9, Color("7a5a3a"), Art.INK, 2.5)
	Art.poly(self, PackedVector2Array([Vector2(-11, 32), Vector2(11, 32), Vector2(24, 56), Vector2(30, 88), Vector2(44, 112),
		Vector2(-44, 112), Vector2(-30, 88), Vector2(-24, 56)]), Color("e0aa3e"))
	Art.box(self, Rect2(-48, 108, 96, 12), Color("c98f2c"), 6, Art.INK, 3)
	Art.line(self, Vector2(-14, 50), Vector2(-22, 92), Color(1, 1, 1, 0.45), 5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _owl_shelf() -> void:
	Art.box(self, Rect2(786, 338, 208, 12), Color("8a5529"), 4, Art.INK, 3)
	Art.tri(self, Vector2(806, 350), Vector2(806, 370), Vector2(826, 350), Color("6b4526"), Art.INK, 2.5)
	Art.tri(self, Vector2(974, 350), Vector2(974, 370), Vector2(954, 350), Color("6b4526"), Art.INK, 2.5)
	for i in 3:
		var cx := 822.0 + i * 68.0
		Art.box(self, Rect2(cx - 22, 327, 44, 11), Color("b8ad9a"), 3, Art.INK, 2)
		TruthOwls.draw_statue(self, Vector2(cx, 302), 0.62, TruthOwls.METALS[i])
	if not on("owls_done"):
		Art.sparkle(self, Vector2(990, 262), 10 + sin(t * 4.0 + 2.0) * 2.0, Color(1, 1, 1, 0.95))


func _door() -> void:
	var d := Rect2(1014, 162, 142, 338)
	var col := Color("5f8f86")
	# name plate
	Art.box(self, Rect2(1013, 114, 144, 32), Color("e9dcc0"), 8, Art.INK, 2.5)
	Art.ctext(self, Vector2(1085, 130), "教授的工作间", 20)
	Art.box(self, d.grow(10), Color("5c4a42"), 10, Art.INK, 4)
	if on("free"):
		Art.grad(self, d, Color("fff6c9"), Color("ffd98a"))
		Art.glow(self, d.get_center(), 240, Color(1, 0.95, 0.6, 0.45))
		Art.professor(self, Vector2(1085, 318 - absf(sin(t * 5.0)) * 7.0), 1.2, true)
		Art.poly(self, PackedVector2Array([Vector2(1156, 162), Vector2(1204, 182), Vector2(1204, 522), Vector2(1156, 500)]), col)
		return
	var win := Rect2(1028, 180, 114, 128)
	draw_rect(win, Color("6b5138"))
	Art.glow(self, win.get_center() + Vector2(0, -24), 90, Color(1, 0.85, 0.5, 0.55))
	var face := Vector2(1085, 254 + sin(t * 2.0) * 2.0)
	Art.professor(self, face, 0.78, false)
	Art.disc(self, face + Vector2(40, -34 + sin(t * 7.0) * 6.0), 9, Color("ffd9b0"), Art.INK, 2.5)
	# the door leaf around the window
	draw_rect(Rect2(1014, 162, 142, 18), col)
	draw_rect(Rect2(1014, 180, 14, 128), col)
	draw_rect(Rect2(1142, 180, 14, 128), col)
	draw_rect(Rect2(1014, 308, 142, 192), col)
	draw_rect(d, Art.INK, false, 3.0)
	draw_rect(win, Art.INK, false, 4.0)
	Art.line(self, Vector2(1038, 226), Vector2(1066, 190), Color(1, 1, 1, 0.35), 5)
	Art.line(self, Vector2(1050, 236), Vector2(1088, 190), Color(1, 1, 1, 0.2), 4)
	Art.box(self, Rect2(1030, 392, 110, 94), col.darkened(0.12), 8, col.darkened(0.32), 2)
	# four-wheel lock
	Art.box(self, Rect2(1036, 326, 98, 48), Art.GOLD, 10, Art.INK, 3)
	for i in 4:
		Art.box(self, Rect2(1043 + i * 22, 335, 18, 30), Art.WHITE, 4, Art.INK, 2)
	Art.disc(self, Vector2(1126, 426), 9, Art.GOLD, Art.INK, 2.5)


func _bench(run: bool) -> void:
	Art.shadow(self, Vector2(300, 512), 186, 10)
	Art.box(self, Rect2(156, 444, 22, 66), Color("8a5529"), 4, Art.INK, 3)
	Art.box(self, Rect2(422, 444, 22, 66), Color("8a5529"), 4, Art.INK, 3)
	Art.box(self, Rect2(172, 476, 256, 12), Color("8a5529"), 4, Art.INK, 2.5)
	Art.box(self, Rect2(140, 430, 320, 18), Color("b9783f"), 6, Art.INK, 3)
	# oil can and a wrench
	Art.line(self, Vector2(192, 410), Vector2(214, 396), Art.INK, 6)
	Art.line(self, Vector2(192, 410), Vector2(214, 396), Art.RED, 3)
	Art.box(self, Rect2(164, 402, 32, 28), Art.RED, 7, Art.INK, 3)
	Art.line(self, Vector2(226, 425), Vector2(268, 425), Color("9aa3b5"), 7)
	Art.disc(self, Vector2(226, 424), 7, Color("9aa3b5"), Art.INK, 2)
	if run:
		return
	Gears.draw_gear(self, Vector2(302, 417), 11, 8, 0.2, Gears.COLORS[1], 2.4)
	Gears.draw_gear(self, Vector2(342, 406), 22, 16, 0.1, Gears.COLORS[2], 2.4)
	if on("gear_in"):
		Gears.draw_gear(self, Vector2(402, 395), 32.5, 24, 0.0, Gears.COLORS[3], 2.4)


func _crate() -> void:
	var r := Rect2(498, 446, 86, 60)
	Art.shadow(self, Vector2(541, 510), 52, 7)
	Art.box(self, r, Color("b9783f"), 5, Art.INK, 3)
	Art.line(self, r.position + Vector2(6, 6), r.end - Vector2(6, 6), Color("8a5529"), 5)
	Art.line(self, Vector2(r.end.x - 6, r.position.y + 6), Vector2(r.position.x + 6, r.end.y - 6), Color("8a5529"), 5)
	draw_rect(r.grow(-5), Color("8a5529"), false, 4.0)
	for i in 3:
		Art.oval(self, Vector2(541, 440 - i * 5), 24 - i * 3, 7, Color("d9c08a"), Art.INK, 2.5)


func _safe() -> void:
	var s := Rect2(826, 384, 128, 116)
	Art.shadow(self, Vector2(890, 508), 80, 9)
	Art.box(self, Rect2(838, 496, 24, 12), Art.INK, 4)
	Art.box(self, Rect2(918, 496, 24, 12), Art.INK, 4)
	Art.box(self, s, Color("4a6670"), 12, Art.INK, 3)
	if on("safe_open"):
		Art.box(self, s.grow(-12), Color("1f2b30"), 6, Art.INK, 2.5)
		Art.line(self, Vector2(840, 446), Vector2(940, 446), Color("3b4d55"), 4)
		Art.poly(self, PackedVector2Array([Vector2(826, 384), Vector2(790, 398), Vector2(790, 514), Vector2(826, 500)]), Color("5d7f8b"))
		return
	Art.box(self, s.grow(-9), Color("5d7f8b"), 8, Art.INK, 2.5)
	var given := {0: "4", 4: "5", 7: "1"}
	for i in 9:
		var tile := Rect2(843 + (i % 3) * 23, 400 + (i / 3) * 23, 20, 20)
		Art.box(self, tile, Art.CREAM, 4, Art.INK, 1.5)
		if given.has(i):
			Art.ctext(self, tile.get_center(), str(given[i]), 15)
	Art.disc(self, Vector2(930, 434), 13, Color("c9ced6"), Art.INK, 3)
	for k in 3:
		var dir := Vector2.from_angle(TAU * k / 3.0 + 0.5)
		Art.line(self, Vector2(930, 434), Vector2(930, 434) + dir * 17, Art.INK, 3)
	Art.sparkle(self, Vector2(946, 394), 10 + sin(t * 4.0 + 3.0) * 2.0, Color(1, 1, 1, 0.95))


func _winder(ci: CanvasItem, c: Vector2, k: float) -> void:
	var col := Art.GOLD
	Art.box(ci, Rect2(c + Vector2(-4, -6) * k, Vector2(8, 32) * k), col, 2 * k, Art.INK, maxf(1.0, 2.5 * k))
	Art.box(ci, Rect2(c + Vector2(-8, 20) * k, Vector2(16, 9) * k), col.darkened(0.2), 2 * k, Art.INK, maxf(1.0, 2.5 * k))
	for side: int in [-1, 1]:
		var wing := c + Vector2(13 * side, -14) * k
		Art.disc(ci, wing, 12 * k, col, Art.INK, maxf(1.5, 2.5 * k))
		Art.disc(ci, wing, 5 * k, col.darkened(0.4), Art.INK, maxf(1.0, 1.5 * k))


func draw_item(ci: CanvasItem, id: String, r: Rect2) -> void:
	var k := r.size.x / 70.0
	match id:
		"gear":
			Gears.draw_gear(ci, r.get_center(), 24 * k, 10, 0.3, Gears.COLORS[3], 5.0 * k)
		"winder":
			_winder(ci, r.get_center() + Vector2(0, 2) * k, 1.15 * k)


func draw_clue(ci: CanvasItem, id: String, r: Rect2) -> void:
	match id:
		"scroll":
			_draw_scroll(ci, r)
		"blueprint":
			_draw_blueprint(ci, r)


func _draw_scroll(ci: CanvasItem, r: Rect2) -> void:
	var p := Rect2(r.position + Vector2(6, 0), Vector2(708, 400))
	Art.box(ci, p, Color("fbe9bd"), 14, Art.INK, 3, 6)
	for i in 4:
		var y := p.position.y + 8 + i * 97
		if i > 0:
			Art.line(ci, Vector2(p.position.x + 24, y), Vector2(p.end.x - 24, y), Color("d9c08a"), 2)
		Art.disc(ci, Vector2(p.position.x + 46, y + 48), 23, Art.GOLD, Art.INK, 3)
		Art.ctext(ci, Vector2(p.position.x + 46, y + 48), str(i + 1), 30)
		Art.para(ci, Rect2(p.position.x + 86, y + 6, 510, 86), QUESTIONS[i], 25, Art.INK, Art.L, true)
		_teaser_icon(ci, i, Vector2(p.end.x - 58, y + 48))


func _teaser_icon(ci: CanvasItem, index: int, c: Vector2) -> void:
	match index:
		0:  # a log with saw marks
			Art.box(ci, Rect2(c + Vector2(-38, -13), Vector2(76, 26)), Color("b9783f"), 12, Art.INK, 3)
			Art.oval(ci, c + Vector2(30, 0), 7, 11, Color("e3b98a"), Art.INK, 2)
			for i in 4:
				Art.line(ci, c + Vector2(-26 + i * 12, -13), c + Vector2(-26 + i * 12, 13), Color(Art.INK, 0.55), 2)
		1:  # trees along a path
			Art.line(ci, c + Vector2(-40, 24), c + Vector2(40, 24), Color("b9783f"), 5)
			for i in 3:
				var base := c + Vector2(-28 + i * 28, 24)
				Art.line(ci, base, base + Vector2(0, -22), Color("8a5529"), 5)
				Art.disc(ci, base + Vector2(0, -32), 13, Art.GREEN, Art.INK, 2.5)
		2:  # a rabbit and a chick
			Art.oval(ci, c + Vector2(-26, -22), 5, 14, Art.WHITE, Art.INK, 2.5)
			Art.oval(ci, c + Vector2(-12, -22), 5, 14, Art.WHITE, Art.INK, 2.5)
			Art.disc(ci, c + Vector2(-19, 4), 18, Art.WHITE, Art.INK, 2.5)
			Art.disc(ci, c + Vector2(-25, 1), 2.5, Art.INK, Art.CLEAR, 0)
			Art.disc(ci, c + Vector2(-13, 1), 2.5, Art.INK, Art.CLEAR, 0)
			Art.disc(ci, c + Vector2(24, 8), 14, Art.GOLD, Art.INK, 2.5)
			Art.disc(ci, c + Vector2(20, 5), 2.2, Art.INK, Art.CLEAR, 0)
			Art.tri(ci, c + Vector2(34, 6), c + Vector2(34, 13), c + Vector2(43, 10), Art.ORANGE, Art.INK, 2)
		3:  # a snail
			Art.box(ci, Rect2(c + Vector2(-36, 10), Vector2(64, 14)), Color("f5c26b"), 7, Art.INK, 2.5)
			Art.line(ci, c + Vector2(22, 12), c + Vector2(30, -6), Art.INK, 2.5)
			Art.line(ci, c + Vector2(16, 12), c + Vector2(20, -6), Art.INK, 2.5)
			Art.disc(ci, c + Vector2(-10, -2), 20, Color("c98850"), Art.INK, 3)
			Art.arc(ci, c + Vector2(-10, -2), 11, 0.4, TAU - 0.6, Art.INK, 2.5)
			Art.arc(ci, c + Vector2(-10, -2), 4, 0.0, TAU, Art.INK, 2.5)


func _draw_blueprint(ci: CanvasItem, r: Rect2) -> void:
	var p := Rect2(r.position + Vector2(6, 0), Vector2(708, 400))
	var chalk := Color(1, 1, 1, 0.95)
	var paper := Color("2f5f9e")
	Art.box(ci, p, paper, 14, Art.INK, 3, 6)
	for i in range(1, 18):
		Art.line(ci, Vector2(p.position.x + i * 40, p.position.y + 6), Vector2(p.position.x + i * 40, p.end.y - 6), Color(1, 1, 1, 0.08), 2)
	for i in range(1, 10):
		Art.line(ci, Vector2(p.position.x + 6, p.position.y + i * 40), Vector2(p.end.x - 6, p.position.y + i * 40), Color(1, 1, 1, 0.08), 2)
	Art.ctext(ci, Vector2(p.get_center().x, p.position.y + 36), "齿轮怎么转？", 32, chalk)
	# two gears: opposite directions
	var a := p.position + Vector2(118, 172)
	var b := a + Vector2(90, 0)
	Gears.draw_gear(ci, a, 54, 12, 0.0, Color("7fa8e0"))
	Gears.draw_gear(ci, b, 36, 8, Gears.mesh_angle(0.0, 0.0, 12, 8), Color("f5c26b"))
	Gears.turn_arrow(ci, a, 76, true, chalk, 6.0, -128.0, 76.0)
	Gears.turn_arrow(ci, b, 58, false, chalk, 6.0, 52.0, 76.0)
	Art.para(ci, Rect2(p.position.x + 24, p.position.y + 244, 300, 80), "两个齿轮咬在一起，转的方向正好相反。", 25, chalk, Art.C)
	# three gears: the first and the third agree again
	var angle := 0.0
	for i in 3:
		var c := p.position + Vector2(452 + i * 72, 172)
		Gears.draw_gear(ci, c, 36, 8, angle, [Color("7fa8e0"), Color("f5c26b"), Color("8fd69b")][i])
		Gears.turn_arrow(ci, c, 58, i % 2 == 0, chalk, 6.0, -128.0 if i % 2 == 0 else 52.0, 76.0)
		angle = Gears.mesh_angle(angle, 0.0, 8, 8)
	Art.para(ci, Rect2(p.position.x + 364, p.position.y + 244, 320, 80), "三个齿轮排一串，第 1 个和第 3 个的方向又一样了！", 25, chalk, Art.C)
	Art.line(ci, Vector2(p.position.x + 344, p.position.y + 76), Vector2(p.position.x + 344, p.position.y + 318), Color(1, 1, 1, 0.3), 3)
	Art.ctext(ci, Vector2(p.get_center().x, p.end.y - 36), "想一想：一串 5 个齿轮，第 1 个和第 5 个呢？", 26, Art.GOLD)
