extends "res://scripts/room_kit.gd"
## Room 7 - the moonlit music room (chapter two opens: ages 10 and up).
## Light panel (lights-out 3 x 3) -> the stage is lit, the score on the stand can be read.
## Beat chart + score: the beats in lines I, II, III open the cello case (7-4-5) -> crank.
## Crank in the music box -> it plays, the lid shows the pin cylinder unrolled. The cylinder
## turns to the RIGHT, so the pins are read from right to left: 5 6 5 3 1 2 on the piano
## -> the piano lid springs open -> key -> door.

const Lights = preload("res://scripts/puzzles/lights.gd")
const Melody = preload("res://scripts/puzzles/melody.gd")

## Note values in beats: w whole, h half, q quarter, e single eighth, ee two beamed eighths.
const BEATS := {"w": 4.0, "h": 2.0, "q": 1.0, "e": 0.5, "ee": 1.0}
## The three lines of the score: [kind, height on the staff (0 = bottom line, 8 = top)].
const SCORE := [
	[["w", 2], ["q", 4], ["q", 5], ["ee", 3]],
	[["h", 6], ["e", 4], ["ee", 2], ["e", 5]],
	[["q", 3], ["e", 5], ["h", 4], ["e", 1], ["q", 6]],
]
const CASE_CODE := [7, 4, 5]
const LIGHTS := {"n": 3, "presses": [1, 3, 4, 8], "title": "舞台灯光", "color": Color("ffd76a"),
	"help": "点一盏灯，它和上下左右的灯都会变。让九盏灯全部亮起来！"}
## The tune as it is played (the order the pins reach the comb).
const TUNE := [5, 6, 5, 3, 1, 2]


func room_items() -> Dictionary:
	return {
		"crank": {"name": "摇柄", "desc": "一根弯弯的小摇柄，好像是给什么东西上弦用的。"},
		"key": {"name": "银钥匙", "desc": "一把雕着音符的银钥匙。"},
	}


func room_clues() -> Dictionary:
	return {"beats": "墙上的节拍表", "score": "谱架上的乐谱", "drum": "八音盒的滚筒"}


func intro() -> String:
	return "欢迎来到城堡东翼！这是一间月光下的音乐室。这里的谜题比楼下难一些，要多动动脑筋哦。"


func setup() -> void:
	animated = true
	add_spot("window", Rect2(140, 70, 170, 180))
	add_spot("poster", Rect2(330, 86, 140, 170))
	add_spot("chandelier", Rect2(690, 20, 150, 70))
	add_spot("curtain", Rect2(540, 40, 420, 330))
	add_spot("stand", Rect2(700, 250, 130, 160))
	add_spot("panel", Rect2(430, 240, 100, 128))
	add_spot("piano", Rect2(130, 290, 290, 220))
	add_spot("musicbox", Rect2(430, 380, 110, 70))
	add_spot("table", Rect2(420, 450, 130, 80))
	add_spot("case", Rect2(970, 210, 82, 300))
	add_spot("door", Rect2(1062, 160, 108, 340))
	add_spot("key", Rect2(220, 270, 110, 60), func() -> bool: return on("piano_open") and not on("got_key"))


func on_tap(id: String) -> void:
	match id:
		"window":
			say("窗外的月亮又大又圆，月光洒在钢琴上。")
		"poster":
			show_clue("beats")
		"chandelier":
			say("水晶吊灯轻轻晃着，叮叮当当。")
		"curtain":
			say("红丝绒的幕布，摸起来软软的。" if on("lights") else "舞台上黑漆漆的，什么也看不清。墙上那个小箱子好像能开灯？", "normal" if on("lights") else "think")
		"stand":
			if on("lights"):
				show_clue("score")
			else:
				say("舞台上太黑了，谱架上好像放着一张纸，可是看不清。得先把灯打开。", "think")
		"panel":
			if on("lights"):
				say("九盏舞台灯都亮着，舞台亮堂堂的。")
			else:
				open_puzzle("res://scripts/puzzles/lights.gd", LIGHTS, func() -> void:
					turn_on("lights")
					say("舞台灯全亮了！谱架上有一张乐谱，去看看。", "happy"))
		"case":
			if on("case_open"):
				say("大提琴盒空空的，大提琴不知道去哪儿了。")
			else:
				lock(CASE_CODE, "大提琴盒的密码锁", func() -> void:
					turn_on("case_open")
					sfx("open")
					give("crank")
					say("大提琴盒打开了！里面没有大提琴，只有一根【摇柄】。", "happy"),
					"三个转轮旁边刻着 I、II、III", _roman_label)
		"musicbox":
			if on("box_open"):
				show_clue("drum")
			else:
				say("一个漂亮的八音盒，侧面有个小孔，好像缺了摇柄。", "think")
		"table":
			say("小圆桌上摆着一个八音盒。")
		"piano":
			if on("piano_open"):
				say("钢琴盖开着，刚才那首曲子真好听。")
			else:
				if not clues.has("drum"):
					say("钢琴上贴着一张字条：“弹对曲子，琴盖自开。”可是要弹什么曲子呢？", "think")
				open_puzzle("res://scripts/puzzles/melody.gd", {"notes": TUNE, "title": "弹奏钢琴",
					"help": "弹出正确的曲子，琴盖就会打开。弹错了没关系，从头再弹一遍"}, func() -> void:
					turn_on("piano_open")
					sfx("open")
					say("最后一个音落下，钢琴盖“砰”地弹开了，里面有一把钥匙！", "wow"))
		"key":
			turn_on("got_key")
			give("key")
			say("拿到了【银钥匙】！", "happy")
		"door":
			if not on("door_open"):
				sfx("wrong")
				say("门锁着，锁孔上雕着一个小音符。", "think")


func on_use(item: String, id: String) -> bool:
	if item == "crank" and id == "musicbox":
		drop("crank")
		turn_on("box_open")
		sfx("bell", 1.3)
		say("摇呀摇……八音盒叮叮咚咚地唱起歌来，盒盖也打开了！", "wow")
		show_clue("drum")
		return true
	if item == "key" and id == "door":
		drop("key")
		turn_on("door_open")
		sfx("unlock")
		say("咔嗒——门开了！", "happy")
		escape()
		return true
	return false


func _roman_label(ci: CanvasItem, index: int, c: Vector2) -> void:
	Art.disc(ci, c, 22, Art.CREAM, Art.INK, 3)
	Art.ctext(ci, c, ["I", "II", "III"][index], 24)


func hints() -> Array:
	return [
		{"done": on("lights"), "spot": "panel", "puzzle": "lights", "auto": true, "tips": [
			"舞台太黑了，看不清谱架上的东西。墙上那个小箱子能控制舞台灯，点开它。",
			"一盏灯会带着上下左右的邻居一起变。好办法：先只管第一行，再用下一行的灯去把上一行补亮。",
			"依次点：第一行中间、第二行左边、正中间、右下角。"]},
		{"done": clues.has("beats"), "spot": "poster", "tips": ["墙上贴着一张节拍表，点开看看。"]},
		{"done": clues.has("score"), "spot": "stand", "tips": ["舞台亮了，看看谱架上的乐谱。"]},
		{"done": on("case_open"), "spot": "case", "puzzle": "code_lock", "auto": true, "tips": [
			"乐谱上写着“大提琴盒 I · II · III”。数一数每一行一共有几拍，就是那一位密码。",
			"按节拍表：全音符 4 拍，二分音符 2 拍，四分音符 1 拍，单独的八分音符半拍，连在一起的两个八分音符一共 1 拍。第 I 行：4 + 1 + 1 + 1 = 7。",
			"第 II 行：2 + 半拍 + 1 + 半拍 = 4；第 III 行：1 + 半拍 + 2 + 半拍 + 1 = 5。密码是 7、4、5。"]},
		{"done": on("box_open"), "spot": "musicbox", "tips": [
			"八音盒缺一个摇柄：先点右边格子里的摇柄，再点八音盒。"]},
		{"done": on("piano_open"), "spot": "piano", "puzzle": "melody", "auto": true, "tips": [
			"八音盒的盒盖上画着滚筒展开的样子：每颗小钉子碰到铁梳子就响一个音，左边的数字是音的高低。",
			"注意箭头：滚筒往右转，钉子是从右边先碰到梳子的——所以要从右往左读！",
			"从右往左读是 5、6、5、3、1、2。到钢琴上依次弹这几个键。"]},
		{"done": on("got_key"), "spot": "key", "tips": ["钢琴盖弹开了，把里面的钥匙拿出来。"]},
		{"done": on("door_open"), "spot": "door", "tips": ["用钥匙开门：先点右边格子里的钥匙，再点门。"]},
	]


func walkthrough() -> Array:
	return [
		["tap", "stand"], ["tap", "panel"], ["solve"], ["tap", "poster"], ["tap", "stand"],
		["tap", "case"], ["solve"], ["use", "crank", "musicbox"],
		["tap", "piano"], ["solve"], ["tap", "key"], ["use", "key", "door"],
	]


## The beats of each score line give the case code, the pins read right to left give the
## tune, and the puzzles' own checks pass.
static func selftest() -> Array:
	var errors: Array = []
	var sums: Array = []
	for line: Array in SCORE:
		var total := 0.0
		for n: Array in line:
			total += BEATS[n[0]]
		sums.append(int(total))
		if not is_equal_approx(total, roundf(total)):
			errors.append("room7: a score line has a half beat left over")
	if sums != CASE_CODE:
		errors.append("room7: the score lines add up to %s, the case code is %s" % [str(sums), str(CASE_CODE)])
	var pins := drum_pins()
	var read: Array = []
	for i in range(pins.size() - 1, -1, -1):
		read.append(pins[i])
	if read != TUNE:
		errors.append("room7: reading the drum right to left gives %s, not the tune" % str(read))
	if pins == TUNE:
		errors.append("room7: the drum reads the same both ways, the direction twist is lost")
	for line in Lights.check_params(LIGHTS):
		errors.append("room7 lights: " + line)
	if Lights.fewest_taps(3, LIGHTS.presses, "plus") != LIGHTS.presses.size():
		errors.append("room7: the light panel has a shorter solution than planned")
	for line in Melody.check_params({"notes": TUNE}):
		errors.append("room7 piano: " + line)
	return errors


## The pins from left to right as drawn on the unrolled cylinder.
static func drum_pins() -> Array:
	var pins: Array = TUNE.duplicate()
	pins.reverse()
	return pins


# --------------------------------------------------------------------- drawing

func draw_room() -> void:
	backdrop("stripes", Color("463a72"), "wood", Color("7a4e34"))
	Props.window(self, Rect2(150, 80, 150, 160), Color("141838"), Color("343a78"), true)
	Art.glow(self, Vector2(260, 420), 220, Color(0.75, 0.8, 1.0, 0.12))
	_poster(self, Rect2(340, 96, 120, 150))
	glint(Vector2(452, 104), not clues.has("beats"))
	_stage()
	_chandelier()
	_panel()
	_piano()
	_table()
	_cello_case()
	Props.door(self, Rect2(1072, 170, 96, 320), on("door_open"), Color("7a4a6a"), "arch")


func _poster(ci: CanvasItem, r: Rect2) -> void:
	Art.box(ci, r, Color("fbe9bd"), 6, Art.INK, 3, 4)
	Art.ctext(ci, Vector2(r.get_center().x, r.position.y + 22), "节拍表", 22)
	var kinds := ["w", "h", "q", "e"]
	for i in 4:
		draw_note(ci, kinds[i], r.position + Vector2(30, 56 + i * 26), 0.55)
		Art.line(ci, r.position + Vector2(54, 54 + i * 26), r.position + Vector2(r.size.x - 14, 54 + i * 26), Color(Art.INK, 0.35), 3)
	Art.disc(ci, Vector2(r.get_center().x, r.position.y + 5), 6, Art.RED, Art.INK, 2)


func _stage() -> void:
	var lit := on("lights")
	var back := Rect2(560, 40, 380, 344)
	Art.grad(self, back, Color("3a2140") if lit else Color("120c1a"), Color("6a3550") if lit else Color("1a1222"))
	if lit:
		Art.poly(self, PackedVector2Array([Vector2(740, 40), Vector2(790, 40), Vector2(880, 384), Vector2(650, 384)]), Color(1, 0.95, 0.7, 0.18), Art.CLEAR, 0)
		Art.glow(self, Vector2(765, 360), 150, Color(1, 0.9, 0.6, 0.35))
	# platform
	Art.box(self, Rect2(530, 372, 440, 30), Color("9a6238") if lit else Color("4a3020"), 6, Art.INK, 3)
	Art.wood(self, Rect2(536, 400, 428, 98), Color("7a4a2a") if lit else Color("3a2414"), 34, true, 6)
	draw_rect(Rect2(536, 400, 428, 98), Art.INK, false, 3.0)
	# music stand
	var k := 1.0 if lit else 0.35
	Art.line(self, Vector2(765, 372), Vector2(765, 300), Color(Art.INK, 0.9), 5)
	for leg in [-26, 26]:
		Art.line(self, Vector2(765, 360), Vector2(765 + leg, 374), Color(Art.INK, 0.9), 4)
	draw_set_transform(Vector2(765, 284), -0.12, Vector2.ONE)
	Art.box(self, Rect2(-50, -34, 100, 68), Color(Color("fffaf0").darkened(1.0 - k), 1.0), 4, Art.INK, 2.5)
	if lit:
		for row in 3:
			for s in 5:
				Art.line(self, Vector2(-40, -26 + row * 22 + s * 3), Vector2(40, -26 + row * 22 + s * 3), Color("9aa3b5"), 1.0)
			for n in 4:
				Art.disc(self, Vector2(-30 + n * 20, -20 + row * 22 + (n % 3) * 2), 3, Art.INK, Art.CLEAR, 0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	Art.box(self, Rect2(712, 314, 106, 8), Color(Art.INK, 0.9), 3)
	if lit:
		glint(Vector2(812, 258), not clues.has("score"))
	# curtains
	for side in [0, 1]:
		var x0 := 540.0 if side == 0 else 900.0
		var pts := PackedVector2Array([Vector2(x0, 36), Vector2(x0 + 60, 36), Vector2(x0 + (40.0 if side == 0 else 20.0), 200), Vector2(x0 + 60, 380), Vector2(x0, 380)])
		if side == 1:
			pts = PackedVector2Array([Vector2(x0, 36), Vector2(x0 + 60, 36), Vector2(x0 + 60, 380), Vector2(x0, 380), Vector2(x0 + 20, 200)])
		Art.poly(self, pts, Color("b0303f"), Art.INK, 3)
		for f in 3:
			Art.line(self, Vector2(x0 + 12 + f * 16, 46), Vector2(x0 + 12 + f * 16, 370), Color("8a2232"), 3)
	Art.box(self, Rect2(530, 24, 440, 34), Color("c23a4a"), 6, Art.INK, 3)
	for i in 11:
		Art.disc(self, Vector2(550 + i * 40, 58), 7, Art.GOLD, Art.INK, 2)


func _chandelier() -> void:
	var c := Vector2(765, 46)
	Art.line(self, Vector2(765, -40), Vector2(765, 30), Art.INK, 3)
	Art.oval(self, c, 60, 12, Art.GOLD, Art.INK, 3)
	for i in 5:
		var p := c + Vector2(-48 + i * 24, 6)
		var sway := sin(t * 1.5 + i) * 1.5
		Art.line(self, p, p + Vector2(sway, 18), Color(Art.INK, 0.6), 2)
		Art.disc(self, p + Vector2(sway, 22), 5, Color(0.8, 0.95, 1.0, 0.9), Art.INK, 1.5)
	for i in 3:
		Props.candle(self, c + Vector2(-40 + i * 40, -4), 0.45, t)


func _panel() -> void:
	var r := Rect2(440, 246, 80, 116)
	Art.box(self, r, Color("6a7080"), 8, Art.INK, 3)
	Art.box(self, r.grow(-8), Color("2a2d38"), 4, Art.INK, 2)
	for i in 9:
		var c := r.position + Vector2(20 + (i % 3) * 20, 22 + (i / 3) * 20)
		var on_now := on("lights") or (int(t * 2.0 + i * 1.7) % 4 == 0)
		Art.disc(self, c, 6, Art.GOLD if on_now else Color("55515f"), Art.INK, 1.5)
	Art.box(self, Rect2(r.position.x + 18, r.end.y - 34, 44, 18), Art.RED if not on("lights") else Art.GREEN, 4, Art.INK, 2)
	glint(Vector2(522, 250), not on("lights"))


func _piano() -> void:
	var r := Rect2(140, 300, 270, 200)
	Art.shadow(self, Vector2(r.get_center().x, r.end.y + 4), 150, 12)
	var wood := Color("2e2230")
	# body
	Art.box(self, Rect2(r.position.x, r.position.y, r.size.x, 120), wood, 10, Art.INK, 3)
	Art.box(self, Rect2(r.position.x + 20, r.position.y + 20, r.size.x - 40, 74), wood.lightened(0.08), 8, Art.INK, 2)
	for i in 2:
		Props.candle(self, r.position + Vector2(60 + i * 150, 78), 0.5, t, true)
	# lid (raised when open)
	if on("piano_open"):
		Art.poly(self, PackedVector2Array([r.position + Vector2(-6, 2), r.position + Vector2(r.size.x + 6, 2), r.position + Vector2(r.size.x - 20, -40), r.position + Vector2(20, -40)]), wood.lightened(0.15), Art.INK, 3)
		Art.box(self, Rect2(r.position.x + 30, r.position.y - 4, r.size.x - 60, 14), Color("140c16"), 4, Art.INK, 2)
		if not on("got_key"):
			Art.key(self, Vector2(r.position.x + 140, r.position.y - 6), 0.7, Color("dfe4ea"))
			glint(Vector2(r.position.x + 186, r.position.y - 20))
	else:
		Art.box(self, Rect2(r.position.x - 6, r.position.y - 10, r.size.x + 12, 18), wood.lightened(0.12), 6, Art.INK, 3)
	# keyboard
	Art.box(self, Rect2(r.position.x - 10, r.position.y + 118, r.size.x + 20, 34), wood.lightened(0.05), 6, Art.INK, 3)
	var keys := Rect2(r.position.x + 6, r.position.y + 122, r.size.x - 12, 24)
	draw_rect(keys, Color("fff8e8"))
	for i in 15:
		var x := keys.position.x + keys.size.x * i / 15.0
		Art.line(self, Vector2(x, keys.position.y), Vector2(x, keys.end.y), Color(Art.INK, 0.6), 1.5)
		if i % 7 != 2 and i % 7 != 6 and i < 14:
			draw_rect(Rect2(x + keys.size.x / 15.0 - 5, keys.position.y, 10, 14), Art.INK)
	draw_rect(keys, Art.INK, false, 2.0)
	# lower body and legs
	Art.box(self, Rect2(r.position.x + 8, r.position.y + 152, r.size.x - 16, 40), wood, 6, Art.INK, 3)
	for x in [r.position.x + 14, r.end.x - 34]:
		Art.box(self, Rect2(x, r.position.y + 150, 20, 50), wood.lightened(0.06), 4, Art.INK, 3)


func _table() -> void:
	Art.shadow(self, Vector2(485, 528), 60, 8)
	Art.box(self, Rect2(478, 446, 14, 80), Color("6b4526"), 4, Art.INK, 2.5)
	Art.box(self, Rect2(450, 518, 70, 10), Color("6b4526"), 4, Art.INK, 2.5)
	Art.oval(self, Vector2(485, 446), 62, 12, Color("8a5a3a"), Art.INK, 3)
	# the music box
	var r := Rect2(446, 400, 78, 42)
	if on("box_open"):
		Art.box(self, Rect2(r.position.x + 4, r.position.y - 30, r.size.x - 8, 32), Color("e8c48a"), 6, Art.INK, 2.5)
		for i in 3:
			for j in 4:
				Art.disc(self, Vector2(r.position.x + 18 + j * 14, r.position.y - 22 + i * 8), 2, Art.INK, Art.CLEAR, 0)
		Art.sparkle(self, Vector2(r.end.x + 6, r.position.y - 30 + sin(t * 5.0) * 4.0), 6, Color(1, 1, 1, 0.9))
		draw_note(self, "e", Vector2(r.end.x + 18, r.position.y - 4 + sin(t * 3.0) * 6.0), 0.5)
	Art.box(self, r, Color("c0392b"), 6, Art.INK, 3)
	Art.box(self, Rect2(r.position.x, r.position.y + 14, r.size.x, 8), Art.GOLD, 2, Art.INK, 1.5)
	if on("box_open"):
		_crank(self, r.position + Vector2(r.size.x + 4, 26), 0.6, t * 6.0)
	else:
		Art.disc(self, r.position + Vector2(r.size.x, 26), 4, Art.INK, Art.CLEAR, 0)


func _cello_case() -> void:
	var c := Vector2(1011, 360)
	var body := Color("3a2a22")
	Art.shadow(self, Vector2(1011, 504), 46, 8)
	if on("case_open"):
		Art.oval(self, c + Vector2(0, 50), 38, 92, Color("7a2a3a"), Art.INK, 3)
		Art.oval(self, c + Vector2(0, -60), 26, 60, Color("7a2a3a"), Art.INK, 3)
		Art.oval(self, c + Vector2(-44, 30), 22, 100, body.lightened(0.1), Art.INK, 3)
		return
	Art.oval(self, c + Vector2(0, 50), 40, 94, body, Art.INK, 3)
	Art.oval(self, c + Vector2(0, -60), 27, 66, body, Art.INK, 3)
	Art.oval(self, c + Vector2(0, 50), 30, 82, body.lightened(0.08), Art.CLEAR, 0)
	Art.box(self, Rect2(c.x - 26, c.y + 10, 52, 30), Color("c9a25f"), 6, Art.INK, 2.5)
	for i in 3:
		Art.box(self, Rect2(c.x - 22 + i * 15, c.y + 15, 13, 20), Art.WHITE, 3, Art.INK, 1.5)
	glint(Vector2(c.x + 30, c.y + 4))


static func _crank(ci: CanvasItem, p: Vector2, s: float, spin := 0.0) -> void:
	var arm := Vector2(cos(spin), sin(spin)) * 26 * s
	Art.line(ci, p, p + arm, Art.INK, 9 * s)
	Art.line(ci, p, p + arm, Color("c9ced6"), 5 * s)
	Art.disc(ci, p, 6 * s, Color("c9ced6"), Art.INK, 2)
	Art.box(ci, Rect2(p + arm - Vector2(5, 12) * s, Vector2(10, 18) * s), Color("8a5529"), 4 * s, Art.INK, 2)


## A note symbol whose head is at p. s = 1 is about 48 px tall.
static func draw_note(ci: CanvasItem, kind: String, p: Vector2, s := 1.0) -> void:
	var w := maxf(1.5, 3.0 * s)
	var heads: Array = [p]
	if kind == "ee":
		heads = [p + Vector2(-14, 0) * s, p + Vector2(14, -4) * s]
	for h: Vector2 in heads:
		ci.draw_set_transform(h, -0.35, Vector2.ONE)
		var hollow := kind == "w" or kind == "h"
		Art.oval(ci, Vector2.ZERO, 10 * s if kind != "w" else 12 * s, 7 * s, Art.WHITE if hollow else Art.INK, Art.INK, w)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if kind != "w":
			Art.line(ci, h + Vector2(9, -2) * s, h + Vector2(9, -40) * s, Art.INK, w)
	if kind == "e":
		Art.path(ci, PackedVector2Array([p + Vector2(9, -40) * s, p + Vector2(22, -26) * s, p + Vector2(18, -14) * s]), Art.INK, w)
	elif kind == "ee":
		Art.line(ci, heads[0] + Vector2(9, -40) * s, heads[1] + Vector2(9, -40) * s, Art.INK, 7 * s)


func draw_item(ci: CanvasItem, id: String, r: Rect2) -> void:
	var k := r.size.x / 70.0
	match id:
		"crank":
			_crank(ci, r.position + Vector2(22, 46) * k, 1.4 * k, -0.7)
		"key":
			ci.draw_set_transform(r.get_center(), -0.6, Vector2.ONE)
			Art.key(ci, Vector2(4, 0) * k, 0.85 * k, Color("dfe4ea"))
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func draw_clue(ci: CanvasItem, id: String, r: Rect2) -> void:
	match id:
		"beats":
			var p := Rect2(r.position + Vector2(110, 0), Vector2(500, 392))
			Art.box(ci, p, Color("fbe9bd"), 10, Art.INK, 3, 6)
			Art.ctext(ci, Vector2(p.get_center().x, p.position.y + 36), "节拍表", 34)
			var rows := [["w", "全音符", "4 拍"], ["h", "二分音符", "2 拍"], ["q", "四分音符", "1 拍"],
				["e", "八分音符", "半拍"], ["ee", "两个八分音符连在一起", "1 拍"]]
			for i in rows.size():
				var y := p.position.y + 100 + i * 60
				draw_note(ci, rows[i][0], Vector2(p.position.x + 80, y + 16), 0.8)
				Art.text(ci, Vector2(p.position.x + 150, y), rows[i][1], 26)
				Art.text(ci, Vector2(p.end.x - 110, y), "= " + rows[i][2], 28, Art.RED.darkened(0.2))
		"score":
			var page := Rect2(r.position + Vector2(20, 0), Vector2(680, 396))
			Art.box(ci, page, Color("fffaf0"), 10, Art.INK, 3, 6)
			Art.ctext(ci, Vector2(page.get_center().x, page.position.y + 34), "大提琴盒   I · II · III", 30)
			for row in 3:
				var top := page.position.y + 90 + row * 104
				Art.ctext(ci, Vector2(page.position.x + 44, top + 24), ["I", "II", "III"][row], 30, Art.RED.darkened(0.2))
				for sl in 5:
					Art.line(ci, Vector2(page.position.x + 80, top + sl * 12), Vector2(page.end.x - 30, top + sl * 12), Color("9aa3b5"), 2)
				var line: Array = SCORE[row]
				for i in line.size():
					var x := page.position.x + 140 + i * 110
					var y := top + 48 - float(line[i][1]) * 6.0
					draw_note(ci, line[i][0], Vector2(x, y), 0.9)
				Art.line(ci, Vector2(page.end.x - 30, top), Vector2(page.end.x - 30, top + 48), Art.INK, 3)
		"drum":
			var lid := Rect2(r.position + Vector2(10, 0), Vector2(700, 396))
			Art.box(ci, lid, Color("e8c48a"), 14, Art.INK, 3, 6)
			Art.ctext(ci, Vector2(lid.get_center().x - 30, lid.position.y + 30), "滚筒展开图", 28)
			Art.arrow(ci, Vector2(lid.position.x + 420, lid.position.y + 30), Vector2(lid.position.x + 540, lid.position.y + 30), Art.RED.darkened(0.15), 6, 18)
			Art.text(ci, Vector2(lid.position.x + 552, lid.position.y + 30), "转动方向", 22, Art.RED.darkened(0.15))
			var grid := Rect2(lid.position.x + 80, lid.position.y + 64, 500, 308)
			Art.box(ci, grid, Color("f6ecd6"), 8, Art.INK, 2)
			var pins := drum_pins()
			var col_w := grid.size.x / (pins.size() + 1)
			var row_h := grid.size.y / 7.0
			for k in 7:
				var y := grid.end.y - (k + 0.5) * row_h
				Art.line(ci, Vector2(grid.position.x + 6, y), Vector2(grid.end.x - 6, y), Color(Art.INK, 0.15), 2)
				Art.ctext(ci, Vector2(grid.position.x - 26, y), str(k + 1), 26, Art.INK)
			for i in pins.size():
				var x := grid.position.x + (i + 1) * col_w
				var y2 := grid.end.y - (int(pins[i]) - 0.5) * row_h
				Art.disc(ci, Vector2(x, y2), 11, Color("8a6a3a"), Art.INK, 2.5)
			# the comb, on the right
			var comb := Rect2(grid.end.x + 18, grid.position.y, 46, grid.size.y)
			Art.box(ci, comb, Color("c9ced6"), 6, Art.INK, 3)
			for k in 7:
				var y3 := grid.end.y - (k + 0.5) * row_h
				Art.line(ci, Vector2(comb.position.x - 14, y3), Vector2(comb.position.x + 6, y3), Color("9aa3b5"), 5)
			for k in 3:
				Art.text(ci, Vector2(comb.end.x + 10, comb.get_center().y - 34 + k * 34), "铁梳子"[k], 24)
