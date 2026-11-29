extends "res://scripts/room_kit.gd"
## Room 17 - the hall of steles (chapter three, ages 12 and up).
## Stele III: the chronicle of four kings (logic grid) -> which king, relic and dynasty
## belongs to each stele. Stone slab equation (two matchsticks) -> chisel. Chisel on the
## cracked plaster -> stele IV shows a cipher. Stele II: "turn the wheel by the number of
## burning torches" (5 of the 7 sconces burn) -> the stone wheel decodes the pinyin
## CONG GU DAO JIN (从古到今: from the oldest to the newest). The door wants the stele
## numbers from the first dynasty to the fourth: 2-4-3-1.
## Red herring: stele I's numbers (twelve pillars, nine feet).

const Cipher = preload("res://scripts/puzzles/cipher.gd")
const LogicGrid = preload("res://scripts/puzzles/logic_grid.gd")
const Matches = preload("res://scripts/puzzles/matches.gd")
const B3 = preload("res://scripts/rooms/art_b3.gd")

const NUMERALS := ["I", "II", "III", "IV"]
const CHRONICLE := {"title": "四王史记", "help": "石碑 III 上刻着四位王的事。把表格填好，点线索可以划掉它",
	"positions": ["I号碑", "II号碑", "III号碑", "IV号碑"],
	"cats": [{"name": "王", "values": ["青王", "赤王", "白王", "黑王"]},
		{"name": "圣物", "values": ["太阳", "月亮", "鱼", "鹰"]},
		{"name": "年代", "values": ["第一代", "第二代", "第三代", "第四代"]}],
	"clues": [
		{"text": "第四代王是青王。", "type": "same", "a": "第四代", "b": "青王"},
		{"text": "第一代王的石碑，紧挨在黑王石碑的左边。", "type": "left", "a": "第一代", "b": "黑王"},
		{"text": "黑王的石碑和第二代王的石碑紧挨着。", "type": "next", "a": "黑王", "b": "第二代"},
		{"text": "刻着鹰的石碑在第一代王的石碑左边（不一定紧挨着）。", "type": "before", "a": "鹰", "b": "第一代"},
		{"text": "刻着太阳的石碑和刻着鱼的石碑不挨着。", "type": "not_next", "a": "太阳", "b": "鱼"},
		{"text": "白王的石碑在刻着太阳的石碑左边（不一定紧挨着）。", "type": "before", "a": "白王", "b": "太阳"}],
	"solution": [["青王", "白王", "黑王", "赤王"], ["鹰", "鱼", "月亮", "太阳"], ["第四代", "第一代", "第三代", "第二代"]]}
const SLAB := {"equation": "4+5=13", "moves": 2, "answers": ["7+6=13"], "title": "石板上的算式",
	"help": "移动两根石条，让等式成立。点石条拿起来，再点空位放下"}
## The seven torch sconces: [x, y, burning].
const TORCHES := [[150, 118, true], [270, 118, false], [420, 118, true], [570, 118, true], [720, 118, false], [880, 118, true], [1004, 118, true]]
const PLAIN := "CONG GU DAO JIN"
const WHEEL := {"text": "HTSL LZ IFT ONS", "shift": 5, "title": "石头转轮",
	"help": "外圈刻着密文，内圈是原文。转动内圈，直到下面读出有意义的话"}
const DOOR_CODE := [2, 4, 3, 1]
const HERRING := [1, 2, 9]


func room_items() -> Dictionary:
	return {"chisel": {"name": "石匠的凿子", "desc": "一把又沉又钝的铁凿子，敲墙皮正合适。"}}


func room_clues() -> Dictionary:
	return {"stele1": "石碑 I", "stele2": "石碑 II", "kings": "四王史记", "stele4": "石碑 IV", "decoded": "转轮破译的话"}


func intro() -> String:
	return "好安静的大厅……四块古老的石碑排成一排，石门上有四个转轮。墨先生最喜欢把谜语刻在石头上了。"


func setup() -> void:
	animated = true
	add_spot("stele1", Rect2(130, 160, 120, 270))
	add_spot("stele2", Rect2(282, 160, 120, 270))
	add_spot("stele3", Rect2(434, 160, 120, 270))
	add_spot("stele4", Rect2(586, 150, 130, 290))
	add_spot("wheel", Rect2(752, 250, 190, 250))
	add_spot("statue", Rect2(880, 470, 140, 110))
	add_spot("slab", Rect2(150, 470, 300, 120))
	add_spot("pillar", Rect2(960, 140, 70, 320))
	add_spot("door", Rect2(1044, 150, 126, 350))
	add_spot("chisel", Rect2(250, 490, 110, 60), func() -> bool: return on("slab_done") and not on("got_chisel"))


func on_tap(id: String) -> void:
	match id:
		"stele1":
			show_clue("stele1")
		"stele2":
			show_clue("stele2")
		"stele3":
			if on("kings_done"):
				show_clue("kings")
			else:
				open_puzzle("res://scripts/puzzles/logic_grid.gd", CHRONICLE, func() -> void:
					turn_on("kings_done")
					sfx("unlock")
					say("四位王的事都对上了！我把这张表记进线索本。", "happy")
					show_clue("kings"))
		"stele4":
			if on("stele4_open"):
				show_clue("stele4")
			else:
				say("这里只有一面裂开的墙皮，墙皮后面好像还藏着一块石碑。要是有工具把墙皮敲掉就好了。", "think")
		"slab":
			if on("slab_done"):
				say("石板上的等式已经成立了：7 + 6 = 13。")
			else:
				open_puzzle("res://scripts/puzzles/matches.gd", SLAB, func() -> void:
					turn_on("slab_done")
					sfx("open")
					say("等式成立了！石板“咔啦”一声挪开，下面藏着一把凿子。", "wow"))
		"chisel":
			turn_on("got_chisel")
			give("chisel")
			say("拿到了【石匠的凿子】。哪里需要敲一敲呢？")
		"wheel":
			if on("wheel_done"):
				show_clue("decoded")
			elif not on("stele4_open"):
				say("一个能转动的石头转轮，内外两圈刻着字母。可是要破译的密文在哪儿呢？", "think")
			else:
				open_puzzle("res://scripts/puzzles/cipher.gd", WHEEL, func() -> void:
					turn_on("wheel_done")
					sfx("unlock")
					say("CONG GU DAO JIN——是拼音！“从古到今”。", "wow")
					show_clue("decoded"))
		"statue":
			say("一尊倒下的石像，只剩一个大脑袋，表情好像在说：“别看我，我也不知道密码。”")
		"pillar":
			say("又粗又高的石柱。火把在柱子上一闪一闪。")
		"door":
			if on("door_open"):
				return
			lock(DOOR_CODE, "石门的四个转轮", _on_door, "转轮上刻着：从左往右，第一位到第四位")


func _on_door() -> void:
	turn_on("door_open")
	sfx("unlock")
	say("石门轰隆隆地沉进地里！后面传来机器的嗡嗡声。", "happy")
	escape()


func on_use(item: String, id: String) -> bool:
	if item == "chisel" and id == "stele4":
		drop("chisel")
		turn_on("stele4_open")
		sfx("gear")
		say("叮叮当当……墙皮哗啦啦掉了下来，露出石碑 IV！上面刻着一串奇怪的字母。", "wow")
		show_clue("stele4")
		return true
	return false


func hints() -> Array:
	return [
		{"done": on("kings_done"), "spot": "stele3", "puzzle": "logic_grid", "auto": true, "tips": [
			"石碑 III 刻着四位王的事。点开它，把每块碑的王、圣物、年代填出来。",
			"先用两条“紧挨着”的线索：第一代紧挨在黑王左边，黑王又紧挨着第二代——所以第二代在黑王的另一边。再看鹰一定在第一代左边，第一代不可能在 I 号碑。",
			"I 号碑：青王、鹰、第四代；II：白王、鱼、第一代；III：黑王、月亮、第三代；IV：赤王、太阳、第二代。"]},
		{"done": on("slab_done"), "spot": "slab", "puzzle": "matches", "auto": true, "tips": [
			"地上的石板是一道火柴棍算式，要移动两根才能成立。",
			"等号右边的 13 可以不动，试着同时改变两个加数：把一个数变大、另一个也变一变。",
			"把 4 变成 7，把 5 变成 6：7 + 6 = 13。"]},
		{"done": on("got_chisel"), "spot": "chisel", "tips": ["石板下面有一把凿子，拿走它。"]},
		{"done": on("stele4_open"), "spot": "stele4", "tips": [
			"右边那面裂开的墙皮后面还有一块石碑。",
			"用凿子敲掉墙皮：先点凿子，再点墙皮。"]},
		{"done": clues.has("stele2"), "spot": "stele2", "tips": ["石碑 II 上刻着转轮的用法，去读一读。"]},
		{"done": on("wheel_done"), "spot": "wheel", "puzzle": "cipher", "auto": true, "tips": [
			"石碑 II 说：转轮要拨的格数，等于大厅里正在燃烧的火把数。仔细数一数墙上的火把（有的已经灭了）。",
			"七个火把架里有五个在烧，所以把内圈转 5 格。墨先生的密文是拼音。",
			"把内圈往右转 5 格，读出 CONG GU DAO JIN，然后按“就是它！”。"]},
		{"done": on("door_open"), "spot": "door", "puzzle": "code_lock", "auto": true, "tips": [
			"两条线索要合起来用：转轮说“从古到今”，四王史记告诉你每一代王在哪块碑。石碑 I 上的数字和门锁没关系。",
			"按年代从第一代排到第四代，依次写下那位王所在石碑的编号。",
			"第一代在 II 号碑，第二代在 IV 号碑，第三代在 III 号碑，第四代在 I 号碑：2、4、3、1。"]},
	]


func walkthrough() -> Array:
	return [
		["tap", "stele1"], ["tap", "stele2"], ["tap", "stele3"], ["solve"],
		["tap", "slab"], ["solve"], ["tap", "chisel"], ["use", "chisel", "stele4"],
		["tap", "wheel"], ["solve"], ["tap", "door"], ["solve"],
	]


static func lit_torches() -> int:
	var n := 0
	for tc: Array in TORCHES:
		if tc[2]:
			n += 1
	return n


static func selftest() -> Array:
	var errors: Array = []
	if lit_torches() != int(WHEEL.shift):
		errors.append("room17: %d torches burn but the wheel turns %d" % [lit_torches(), int(WHEEL.shift)])
	if Cipher.decode(str(WHEEL.text), int(WHEEL.shift)) != PLAIN:
		errors.append("room17: the wheel decodes to '%s', not '%s'" % [Cipher.decode(str(WHEEL.text), int(WHEEL.shift)), PLAIN])
	var eras: Array = CHRONICLE.solution[2]
	var code: Array = []
	for era in ["第一代", "第二代", "第三代", "第四代"]:
		code.append(eras.find(era) + 1)
	if code != DOOR_CODE:
		errors.append("room17: the dynasties sit on steles %s, the door wants %s" % [str(code), str(DOOR_CODE)])
	var backwards := code.duplicate()
	backwards.reverse()
	if backwards == DOOR_CODE or HERRING == DOOR_CODE.slice(0, 3):
		errors.append("room17: the door opens without the reading order / with the herring")
	for line in LogicGrid.check_params(CHRONICLE):
		errors.append("room17 chronicle: " + line)
	for line in Matches.check_params(SLAB):
		errors.append("room17 slab: " + line)
	for line in Cipher.check_params(WHEEL):
		errors.append("room17 wheel: " + line)
	return errors


# --------------------------------------------------------------------- drawing

func draw_room() -> void:
	backdrop("stone", Color("b4a68c"), "stone", Color("8f846e"), 500.0, 17)
	Art.grad(self, Rect2(-640, -400, 2560, 560), Color(0.12, 0.09, 0.05, 0.55), Color(0.12, 0.09, 0.05, 0.0))
	for i in TORCHES.size():
		var tc: Array = TORCHES[i]
		B3.torch(self, Vector2(tc[0], tc[1]), 1.0, tc[2], t, i)
	_pillar(Rect2(966, 140, 58, 360))
	for i in 3:
		_stele(self, Rect2(140 + i * 152, 170, 100, 250), i, true)
	_stele4()
	_wheel()
	_slab()
	_statue()
	Props.door(self, Rect2(1060, 168, 96, 324), on("door_open"), Color("8a7e68"), "stone")
	if not on("door_open"):
		for i in 4:
			Art.disc(self, Vector2(1080 + i * 19, 300), 8, Color("6a604e"), Art.INK, 2)


func _pillar(r: Rect2) -> void:
	Art.box(self, Rect2(r.position.x - 10, r.position.y - 16, r.size.x + 20, 20), Color("c8bca4"), 4, Art.INK, 3)
	Art.box(self, r, Color("c2b69c"), 2, Art.INK, 3)
	for k in 3:
		Art.line(self, Vector2(r.position.x + 14 + k * 15, r.position.y + 6), Vector2(r.position.x + 14 + k * 15, r.end.y - 6), Color("a89c84"), 3)
	Art.box(self, Rect2(r.position.x - 10, r.end.y - 6, r.size.x + 20, 20), Color("a89c84"), 4, Art.INK, 3)


## One stele (rounded top). index 0-3; small = the room view (the carving is suggested).
func _stele(ci: CanvasItem, r: Rect2, index: int, small: bool) -> void:
	Art.shadow(ci, Vector2(r.get_center().x, r.end.y + 4), r.size.x * 0.6, 10)
	var col: Color = [Color("9a9484"), Color("8e8a7c"), Color("a39a86"), Color("948e7e")][index]
	Art.box(ci, Rect2(r.position.x - 10, r.end.y - 18, r.size.x + 20, 26), col.darkened(0.2), 4, Art.INK, 3)
	var pts := Props._arch_pts(r)
	Art.poly(ci, pts, col, Art.INK, 3)
	Art.ctext(ci, Vector2(r.get_center().x, r.position.y + (40 if small else 60)), NUMERALS[index], 28 if small else 44, Color("4a4436"))
	if small:
		for k in 6:
			var y := r.position.y + 78 + k * 22
			Art.line(ci, Vector2(r.position.x + 18, y), Vector2(r.end.x - 18 - (k % 3) * 10, y), Color(Art.INK, 0.3), 3)
		var shown := {0: "stele1", 1: "stele2", 2: "kings"}
		if index == 2:
			glint(r.position + Vector2(r.size.x - 6, 10), not on("kings_done"))
		elif index < 2:
			glint(r.position + Vector2(r.size.x - 6, 10), not clues.has(shown[index]))


func _stele4() -> void:
	var r := Rect2(596, 170, 100, 250)
	if on("stele4_open"):
		_stele(self, r, 3, true)
		for i in 5:
			var x := r.position.x + 18 + i * 16
			Art.disc(self, Vector2(x, r.end.y - 4), 6 + Art.rnd(i) * 4, Color("e6dcc8"), Art.INK, 1.5)
		glint(r.position + Vector2(r.size.x, 10), not clues.has("stele4"))
		return
	# cracked plaster in front of it
	var wall := Rect2(586, 154, 124, 280)
	Art.box(self, wall, Color("d8ccb4"), 6, Art.INK, 3)
	Art.path(self, PackedVector2Array([Vector2(610, 170), Vector2(640, 230), Vector2(624, 280), Vector2(660, 340), Vector2(648, 410)]), Color("6a604e"), 3)
	Art.path(self, PackedVector2Array([Vector2(640, 230), Vector2(690, 250), Vector2(700, 300)]), Color("6a604e"), 2.5)
	Art.path(self, PackedVector2Array([Vector2(660, 340), Vector2(600, 370)]), Color("6a604e"), 2.5)
	draw_rect(Rect2(628, 268, 40, 30), Color("9a9484"))
	Art.text(self, Vector2(636, 284), "IV", 18, Color("4a4436"))
	glint(Vector2(704, 164))


func _wheel() -> void:
	var c := Vector2(846, 340)
	Props.pedestal(self, Rect2(796, 420, 100, 80), Color("a89c84"))
	Art.disc(self, c, 86, Color("9a907c"), Art.INK, 4)
	Art.disc(self, c, 62, Color("b0a690"), Art.INK, 3)
	var turn := float(WHEEL.shift) if on("wheel_done") else 0.0
	for i in 26:
		var a := -PI * 0.5 + TAU * i / 26.0
		var a2 := a + TAU * turn / 26.0
		Art.ctext(self, c + Vector2(cos(a), sin(a)) * 74, char(65 + i), 11, Color("3a3428"))
		Art.ctext(self, c + Vector2(cos(a2), sin(a2)) * 51, char(65 + i), 10, Color("5a5040"))
	Art.disc(self, c, 26, Color("8a8070"), Art.INK, 3)
	Art.line(self, c + Vector2(-16, 0), c + Vector2(16, 0), Color("5a5040"), 6)
	if on("stele4_open") and not on("wheel_done"):
		glint(Vector2(930, 262))


func _slab() -> void:
	var r := Rect2(160, 480, 280, 90)
	Art.shadow(self, Vector2(r.get_center().x, r.end.y + 4), 160, 12)
	if on("slab_done"):
		Art.box(self, Rect2(r.position.x + 60, r.position.y + 6, r.size.x, r.size.y - 10), Color("a89c84"), 6, Art.INK, 3)
		Art.box(self, Rect2(r.position.x, r.position.y + 10, 180, 70), Color("3a3024"), 6, Art.INK, 3)
		if not on("got_chisel"):
			_chisel(self, Vector2(306, 520), 0.9)
			glint(Vector2(350, 496))
		return
	Art.box(self, r, Color("b8ac94"), 6, Art.INK, 3)
	Art.box(self, r.grow(-8), Color("c8bca4"), 4, Color("8f846e"), 2)
	# tiny carved equation 4 + 5 = 13
	var x := r.position.x + 30
	var y := r.get_center().y
	_mini_digit(x, y, "bcfg")
	_plus(x + 46, y)
	_mini_digit(x + 76, y, "acdfg")
	Art.line(self, Vector2(x + 118, y - 6), Vector2(x + 138, y - 6), Color("6a4a2a"), 4)
	Art.line(self, Vector2(x + 118, y + 6), Vector2(x + 138, y + 6), Color("6a4a2a"), 4)
	_mini_digit(x + 156, y, "bc")
	_mini_digit(x + 186, y, "abcdg")
	glint(Vector2(r.end.x - 6, r.position.y + 4))


func _mini_digit(x: float, y: float, segs: String) -> void:
	var w := 18.0
	var h := 18.0
	var col := Color("6a4a2a")
	var seg := {"a": [Vector2(x, y - h), Vector2(x + w, y - h)], "b": [Vector2(x + w, y - h), Vector2(x + w, y)],
		"c": [Vector2(x + w, y), Vector2(x + w, y + h)], "d": [Vector2(x, y + h), Vector2(x + w, y + h)],
		"e": [Vector2(x, y), Vector2(x, y + h)], "f": [Vector2(x, y - h), Vector2(x, y)], "g": [Vector2(x, y), Vector2(x + w, y)]}
	for s in segs:
		Art.line(self, seg[s][0], seg[s][1], col, 4)


func _plus(x: float, y: float) -> void:
	Art.line(self, Vector2(x, y), Vector2(x + 20, y), Color("6a4a2a"), 4)
	Art.line(self, Vector2(x + 10, y - 10), Vector2(x + 10, y + 10), Color("6a4a2a"), 4)


func _statue() -> void:
	var c := Vector2(950, 530)
	Art.shadow(self, c + Vector2(0, 44), 70, 10)
	Art.oval(self, c, 58, 48, Color("b8ac94"), Art.INK, 3)
	Art.arc(self, c + Vector2(-20, -8), 9, PI + 0.3, TAU - 0.3, Art.INK, 3)
	Art.arc(self, c + Vector2(20, -8), 9, PI + 0.3, TAU - 0.3, Art.INK, 3)
	Art.line(self, c + Vector2(-14, 22), c + Vector2(14, 22), Art.INK, 3)
	Art.path(self, PackedVector2Array([c + Vector2(30, -40), c + Vector2(22, -10), c + Vector2(40, 10)]), Color("6a604e"), 2.5)
	Art.box(self, Rect2(c.x - 70, c.y + 30, 34, 18), Color("a89c84"), 4, Art.INK, 2.5)


static func _chisel(ci: CanvasItem, c: Vector2, s: float) -> void:
	Art.box(ci, Rect2(c + Vector2(-34, -7) * s, Vector2(34, 14) * s), Color("8a5529"), 4, Art.INK, 2.5)
	Art.poly(ci, PackedVector2Array([c + Vector2(0, -6) * s, c + Vector2(30, -4) * s, c + Vector2(40, 0) * s, c + Vector2(30, 4) * s, c + Vector2(0, 6) * s]), Color("c9ced6"), Art.INK, 2.5)


func draw_item(ci: CanvasItem, id: String, r: Rect2) -> void:
	if id == "chisel":
		ci.draw_set_transform(r.get_center(), -0.7, Vector2.ONE)
		_chisel(ci, Vector2(-2, 0), 1.0 * r.size.x / 70.0)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func draw_clue(ci: CanvasItem, id: String, r: Rect2) -> void:
	match id:
		"stele1", "stele2", "stele4":
			var index := {"stele1": 0, "stele2": 1, "stele4": 3}[id] as int
			_stele(ci, Rect2(r.position + Vector2(40, 10), Vector2(220, 380)), index, false)
			var text := ""
			match id:
				"stele1":
					text = "此厅共有十二根石柱，\n每根高九尺，\n由九百名石匠\n造了十二年。"
				"stele2":
					text = "我的密文，\n是用拼音字母\n写成的。\n\n转轮拨几格？\n数一数大厅里\n此刻燃着的火把。"
				"stele4":
					text = str(WHEEL.text)
			if id == "stele4":
				Art.ctext(ci, Vector2(r.position.x + 150, r.position.y + 210), "HTSL LZ", 30, Color("3a3428"))
				Art.ctext(ci, Vector2(r.position.x + 150, r.position.y + 260), "IFT ONS", 30, Color("3a3428"))
				Art.para(ci, Rect2(r.position + Vector2(310, 80), Vector2(390, 260)),
					"石碑 IV 上刻着一串字母：\n\nHTSL LZ IFT ONS\n\n看起来不像任何一种话。旁边就是那个石头转轮。", 25, Art.INK)
			else:
				Art.para(ci, Rect2(r.position + Vector2(66, 110), Vector2(170, 260)), text, 20 if id == "stele2" else 21, Color("3a3428"))
				Art.para(ci, Rect2(r.position + Vector2(310, 100), Vector2(390, 240)),
					("石碑 I 上记着建这座大厅的事，有好多数字。" if id == "stele1" else "石碑 II 说明了石头转轮的用法。"), 25, Art.INK)
		"kings":
			var g := Rect2(r.position + Vector2(40, 30), Vector2(640, 300))
			Art.box(ci, g, Color("e8dcc4"), 10, Art.INK, 3)
			var cw := (g.size.x - 110) / 4.0
			var rows := ["王", "圣物", "年代"]
			for col in 4:
				Art.ctext(ci, Vector2(g.position.x + 110 + (col + 0.5) * cw, g.position.y + 34), "%s号碑" % NUMERALS[col], 24, Color("6b3a20"))
			for row in 3:
				var y := g.position.y + 90 + row * 72
				Art.line(ci, Vector2(g.position.x + 10, y - 34), Vector2(g.end.x - 10, y - 34), Color(Art.INK, 0.25), 2)
				Art.ctext(ci, Vector2(g.position.x + 56, y), rows[row], 24, Color("6b3a20"))
				for col in 4:
					Art.ctext(ci, Vector2(g.position.x + 110 + (col + 0.5) * cw, y), str(CHRONICLE.solution[row][col]), 26, Art.INK)
			Art.ctext(ci, Vector2(r.get_center().x, r.end.y - 34), "四位王的事全对上了。", 24, Color("7a6a8c"))
		"decoded":
			var p := Rect2(r.position + Vector2(110, 30), Vector2(500, 320))
			B3.note_card(ci, p)
			Art.ctext(ci, Vector2(p.get_center().x, p.position.y + 70), "HTSL LZ IFT ONS", 30, Color("8a7a6a"))
			Art.ctext(ci, Vector2(p.get_center().x, p.position.y + 150), PLAIN, 40, Art.INK)
			Art.ctext(ci, Vector2(p.get_center().x, p.position.y + 230), "从  古  到  今", 44, Art.RED.darkened(0.2))
