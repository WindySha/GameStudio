extends "res://scripts/room_kit.gd"
## Room 23 - the inventor's lab (chapter four: ages 15 and up).
## Four machines must be brought back to life; each shows its number plate once it works:
##   calibration bench  - find the bad coin among 12 (heavier OR lighter) in 3 weighings,
##                        against an adversary -> plate 2, the drawer gives a battery
##   coolant pipes      - wrench (toolbox) opens the valve cover, then a 7 x 5 pipe puzzle with
##                        three outlets and no leaks -> plate 7
##   reagent rack       - water sort, 7 colours, 2 spare tubes -> plate 9
##   robot              - battery -> its chest screen shows 4
## The inventor's journal gives four rules for the start-up order (only one order fits:
## calibration, coolant, reagents, robot) and says the main switch wants the plate numbers in
## that order: 2-7-9-4.

const Coins = preload("res://scripts/puzzles/coins.gd")
const WaterSort = preload("res://scripts/puzzles/water_sort.gd")
const Pipes = preload("res://scripts/puzzles/pipes.gd")

const BENCH := {"n": 12, "weighings": 3, "mode": "either", "title": "校准台：十二枚齿轮币",
	"help": "有一枚齿轮币做坏了，不知道偏重还是偏轻。只能称三次：找出它，还要说出是重是轻！"}
const RACK := {"title": "试剂架", "help": "先点一根试管，再点另一根把试剂倒进去。让每根试管只装一种颜色",
	"tubes": [[0, 5, 3, 0], [4, 1, 3, 6], [5, 2, 3, 2], [0, 2, 5, 1], [5, 6, 1, 2], [4, 3, 6, 0], [1, 6, 4, 4], [], []],
	"solution": [[1, 7], [2, 8], [1, 2], [3, 1], [4, 8], [4, 1], [4, 7], [3, 4], [3, 8], [0, 3], [5, 3], [5, 7],
		[0, 5], [0, 4], [0, 3], [2, 0], [2, 8], [2, 4], [5, 0], [6, 5], [6, 7], [1, 6], [1, 5]]}
const COOLANT := {"cols": 7, "rows": 5, "tiles": "LILLILLTIILLILLLLLIITLLITLLLLILLIIL",
	"start": [3, 0, 3, 2, 2, 0, 2, 3, 0, 1, 0, 2, 0, 1, 3, 3, 1, 3, 3, 1, 3, 2, 2, 3, 3, 2, 0, 0, 1, 2, 0, 2, 0, 0, 0],
	"solution": [1, 1, 2, -1, -1, -1, 1, 2, -1, 0, -1, 1, 1, 3, 0, 2, 0, 2, 0, -1, -1, 1, 3, -1, 0, 3, -1, 1, 0, 1, 2, 0, 1, 1, 3],
	"source": [0, 1, 3], "sinks": [[6, 0, 1], [6, 3, 1], [2, 4, 2]], "no_leaks": true, "title": "冷却水管",
	"help": "点一下管子它就转个方向。让冷却水流到三个出口，而且不能有漏水的口子"}
const SYSTEMS := ["calib", "coolant", "reagent", "robot"]
const NAMES := {"calib": "校准台", "coolant": "冷却管", "reagent": "试剂架", "robot": "机器人"}
const PLATES := {"calib": 2, "coolant": 7, "reagent": 9, "robot": 4}
## The journal's start-up rules, as data: [kind, a, b].
const RULES := [["last", "robot", ""], ["before", "coolant", "reagent"], ["not_just_before", "calib", "reagent"], ["not_first", "coolant", ""]]
const RULE_TEXT := [
	"机器人一定要最后一个叫醒——它的起床气可大了。",
	"试剂架要在冷却管之后启动，不然试剂会沸腾。",
	"校准台不能紧挨在试剂架前面启动，它们会互相干扰。",
	"冷却管不是第一个启动的。",
]
const DOOR_CODE := [2, 7, 9, 4]


func room_items() -> Dictionary:
	return {
		"wrench": {"name": "扳手", "desc": "一把沉甸甸的活动扳手。"},
		"battery": {"name": "大电池", "desc": "一块闪着绿光的大电池，上面画着一个小机器人。"},
	}


func room_clues() -> Dictionary:
	return {"journal": "发明家日志"}


func intro() -> String:
	return "发明家实验室！机器全都停着：校准台、冷却管、试剂架，还有一个打瞌睡的机器人。总电闸锁着，要四位密码。"


func setup() -> void:
	animated = true
	add_spot("rack", Rect2(126, 92, 286, 152))
	add_spot("balance", Rect2(126, 258, 290, 246))
	add_spot("pipes", Rect2(432, 70, 300, 230))
	add_spot("journal", Rect2(496, 340, 150, 66))
	add_spot("toolbox", Rect2(458, 458, 134, 80))
	add_spot("table", Rect2(600, 400, 120, 100))
	add_spot("blackboard", Rect2(752, 50, 296, 168))
	add_spot("robot", Rect2(752, 232, 180, 272))
	add_spot("coil", Rect2(944, 246, 104, 258))
	add_spot("door", Rect2(1062, 160, 108, 340))


func on_tap(id: String) -> void:
	match id:
		"toolbox":
			if on("got_wrench"):
				say("工具箱里还有螺丝刀和锤子，不过暂时用不上。")
			else:
				turn_on("got_wrench")
				give("wrench")
				say("打开工具箱，拿到了一把【扳手】。", "happy")
		"pipes":
			if on("coolant_done"):
				say("冷却水哗哗地流着，编号牌上亮着 7。")
			elif not on("valve_open"):
				say("冷却管中间有个阀门盖，六角螺母拧得紧紧的，徒手打不开。", "think")
			else:
				open_puzzle("res://scripts/puzzles/pipes.gd", COOLANT, func() -> void:
					turn_on("coolant_done")
					sfx("water")
					say("冷却水流通了！冷却管的编号牌亮了：7。", "happy"))
		"balance":
			if on("calib_done"):
				say("校准台的编号牌亮着 2。抽屉已经空了。")
			else:
				open_puzzle("res://scripts/puzzles/coins.gd", BENCH, func() -> void:
					turn_on("calib_done")
					sfx("open")
					give("battery")
					say("找到坏币了！校准台的编号牌亮起 2，下面的抽屉弹出一块【大电池】。", "wow"))
		"rack":
			if on("reagent_done"):
				say("七种试剂各归各位，试剂架的编号牌亮着 9。")
			else:
				open_puzzle("res://scripts/puzzles/water_sort.gd", RACK, func() -> void:
					turn_on("reagent_done")
					sfx("pop")
					say("试剂分好了！试剂架的编号牌亮了：9。", "happy"))
		"robot":
			if on("robot_on"):
				say("机器人揉揉眼睛，胸口的屏幕上亮着 4。它说：“早上好……不对，是晚上好。”", "happy")
			else:
				say("机器人缩着脖子打瞌睡，胸口有一个空空的电池槽。", "think")
		"journal":
			show_clue("journal")
		"blackboard":
			say("黑板上写满了算式，最下面一行写着：“发明 = 99% 的失败 + 1% 的不放弃。”")
		"coil":
			sfx("switch", 1.4)
			say("滋啦！线圈顶上跳出一道小闪电。离远点，离远点！", "wow")
		"table":
			say("桌上散着图纸和半个没装完的小闹钟。")
		"door":
			if not on("door_open"):
				lock(DOOR_CODE, "总电闸", _on_door, "按启动顺序输入四个编号", _plate_label)


func _on_door() -> void:
	turn_on("door_open")
	sfx("unlock")
	say("总电闸合上了！所有机器一起嗡嗡作响，门也开了。", "happy")
	escape()


func _plate_label(ci: CanvasItem, index: int, c: Vector2) -> void:
	Art.box(ci, Rect2(c - Vector2(26, 18), Vector2(52, 36)), Color("3a4250"), 6, Art.INK, 2.5)
	Art.ctext(ci, c, "第%d" % (index + 1), 20, Art.CREAM)


func on_use(item: String, id: String) -> bool:
	if item == "wrench" and id == "pipes":
		drop("wrench")
		turn_on("valve_open")
		sfx("gear")
		say("咔咔咔——阀门盖拧下来了！里面是一排可以转动的水管。", "happy")
		return true
	if item == "battery" and id == "robot":
		drop("battery")
		turn_on("robot_on")
		sfx("switch")
		say("电池装进去，机器人“哔”地睁开眼睛，胸口的屏幕亮起：4。", "wow")
		return true
	return false


func hints() -> Array:
	return [
		{"done": on("got_wrench"), "spot": "toolbox", "tips": [
			"冷却管上的阀门盖是六角螺母拧住的。实验室里总该有趁手的工具。",
			"桌子前面地上有个工具箱，点开它。"]},
		{"done": on("valve_open"), "spot": "pipes", "tips": [
			"用扳手拧开阀门盖：先点右边格子里的扳手，再点冷却管。"]},
		{"done": on("coolant_done"), "spot": "pipes", "puzzle": "pipes", "auto": true, "tips": [
			"三个出口，而且不许漏水：每根管子的每个口都要接着另一根管子，或者正好是出口。",
			"先从角落和边上下手——角上的弯管只有一种朝向不会对着墙。再从三个出口倒着往回接。",
			"慢慢转也行，或者再点一次灯泡，让咕咕把每根管子转到位。"]},
		{"done": on("calib_done"), "spot": "balance", "puzzle": "coins", "auto": true, "tips": [
			"十二枚币、只称三次，还不知道坏币是重是轻。每一次称都要让三种结果（左重、平衡、右重）都有用。",
			"第一次：1、2、3、4 对 5、6、7、8。平衡的话，坏币在 9 到 12 里：第二次称 9、10、11 对 1、2、3（都是好币）。",
			"第一次不平衡（比如左边重）：第二次把 1、2、5 放左边，3、6 和一枚好币（比如 9）放右边，再看结果决定第三次比哪一对。也可以再点灯泡看咕咕演示。"]},
		{"done": on("robot_on"), "spot": "robot", "tips": [
			"机器人胸口的电池槽空着。先点右边格子里的大电池，再点机器人。"]},
		{"done": on("reagent_done"), "spot": "rack", "puzzle": "water_sort", "auto": true, "tips": [
			"七种试剂只有两根空试管，一不小心就会把自己堵死。倒之前多想两步。",
			"尽量让空试管只用来“收集”一种颜色，别随手往里倒不同的颜色。先把最容易凑齐的颜色凑出来，腾出位置。",
			"第一步把第 2 根管顶上的试剂倒进第 8 根空管，再把第 3 根管顶上的倒进第 9 根……后面跟着咕咕的演示走。"]},
		{"done": clues.has("journal"), "spot": "journal", "tips": ["桌上摊着发明家的日志，点开看看。"]},
		{"done": on("door_open"), "spot": "door", "puzzle": "code_lock", "auto": true, "tips": [
			"日志里有四条启动规则，四台机器修好后各自亮出一个编号。",
			"机器人最后；试剂在冷却之后；冷却不是第一个——那第一个只能是校准台。再看校准台不能紧挨在试剂前面。",
			"顺序是：校准台、冷却管、试剂架、机器人，编号 2、7、9、4。"]},
	]


func walkthrough() -> Array:
	return [
		["tap", "pipes"], ["tap", "toolbox"], ["use", "wrench", "pipes"],
		["tap", "pipes"], ["solve"],
		["tap", "balance"], ["solve"], ["use", "battery", "robot"],
		["tap", "rack"], ["solve"],
		["tap", "journal"],
		["tap", "door"], ["solve"],
	]


## Exactly one start-up order fits the journal, and it spells the door code.
static func selftest() -> Array:
	var errors: Array = []
	for line in Coins.check_params(BENCH):
		errors.append("room23 bench: " + line)
	for line in WaterSort.check_params(RACK):
		errors.append("room23 rack: " + line)
	for line in Pipes.check_params(COOLANT):
		errors.append("room23 coolant: " + line)
	if RULES.size() != RULE_TEXT.size():
		errors.append("room23: rules and their texts do not match")
	var fits: Array = []
	for order in _orders(SYSTEMS.duplicate()):
		var ok := true
		for rule: Array in RULES:
			var a: int = order.find(rule[1])
			var b: int = order.find(rule[2]) if rule[2] != "" else -1
			match rule[0]:
				"last":
					ok = ok and a == order.size() - 1
				"before":
					ok = ok and a < b
				"not_just_before":
					ok = ok and a != b - 1
				"not_first":
					ok = ok and a != 0
		if ok:
			fits.append(order)
	if fits.size() != 1:
		errors.append("room23: %d start-up orders fit the journal" % fits.size())
	else:
		var code: Array = []
		for s in fits[0]:
			code.append(PLATES[s])
		if code != DOOR_CODE:
			errors.append("room23: the start-up order gives %s, the door code is %s" % [str(code), str(DOOR_CODE)])
	return errors


static func _orders(items: Array) -> Array:
	if items.size() <= 1:
		return [items]
	var out: Array = []
	for i in items.size():
		var rest := items.duplicate()
		var first = rest.pop_at(i)
		for tail in _orders(rest):
			out.append([first] + tail)
	return out


# --------------------------------------------------------------------- drawing

func draw_room() -> void:
	backdrop("tiles", Color("d6e0e6"), "metal", Color("66707c"), 500.0, 23)
	_rack()
	_pipes()
	_blackboard()
	_balance()
	Props.table(self, Rect2(450, 396, 280, 104), Color("8a92a6"))
	_journal()
	_toolbox()
	_robot()
	_coil()
	Props.door(self, Rect2(1072, 170, 96, 320), on("door_open"), Color("5a6a7a"), "metal")
	# the main switch box beside the door
	Art.box(self, Rect2(1040, 300, 26, 60), Color("3a4250"), 4, Art.INK, 2)
	Art.box(self, Rect2(1046, 306 if not on("door_open") else 330, 14, 24), Art.RED if not on("door_open") else Art.GREEN, 3, Art.INK, 1.5)


## A system's number plate: dark until the machine works.
func _plate(p: Vector2, system: String, working: bool) -> void:
	var r := Rect2(p - Vector2(20, 15), Vector2(40, 30))
	Art.box(self, r, Color("2a303a"), 5, Art.INK, 2)
	if working:
		Art.glow(self, r.get_center(), 28, Color(0.5, 1.0, 0.6, 0.4))
		Art.ctext(self, r.get_center(), str(PLATES[system]), 22, Color("8ff0a0"))
	else:
		Art.ctext(self, r.get_center(), "-", 20, Color(1, 1, 1, 0.25))


func _rack() -> void:
	Art.box(self, Rect2(132, 228, 270, 14), Color("8a92a6"), 3, Art.INK, 2)
	var tubes: Array = RACK.tubes
	var palette: Array = WaterSort.PALETTE
	for i in tubes.size():
		var x := 150.0 + i * 25.0
		var tube := Rect2(x, 120, 18, 108)
		Art.box(self, tube, Color(1, 1, 1, 0.35), 8, Art.INK, 2)
		var layers: Array = tubes[i]
		if on("reagent_done"):
			layers = [] if i >= 7 else [i, i, i, i]
		for k in layers.size():
			var col: Color = palette[int(layers[k]) % palette.size()]
			draw_rect(Rect2(x + 3, 222 - (k + 1) * 24, 12, 23), col)
	_plate(Vector2(392, 136), "reagent", on("reagent_done"))
	glint(Vector2(392, 104), not on("reagent_done"))


func _pipes() -> void:
	var r := Rect2(440, 78, 284, 214)
	Art.box(self, r, Color("aab4c0"), 10, Art.INK, 3)
	Props.pipe(self, PackedVector2Array([Vector2(452, 120), Vector2(520, 120), Vector2(520, 250), Vector2(712, 250)]), 14, Color("7aa8c8"))
	Props.pipe(self, PackedVector2Array([Vector2(600, 90), Vector2(600, 180), Vector2(712, 180)]), 14, Color("7aa8c8"))
	var c := Vector2(600, 190)
	if on("valve_open"):
		Art.disc(self, c, 40, Color("2a3a4a"), Art.INK, 3)
		for k in 3:
			for j in 3:
				Art.box(self, Rect2(c + Vector2(-27 + j * 19, -27 + k * 19), Vector2(15, 15)), Color("5a8ab0") if on("coolant_done") else Color("6a7480"), 3, Art.INK, 1.5)
		Art.disc(self, c + Vector2(56, -30), 20, Color("c9ced6"), Art.INK, 2.5)
	else:
		Art.disc(self, c, 40, Color("c9ced6"), Art.INK, 3)
		for i in 6:
			var a := TAU * i / 6.0
			Art.disc(self, c + Vector2(cos(a), sin(a)) * 30, 5, Color("8a92a6"), Art.INK, 1.5)
		Art.poly(self, PackedVector2Array([c + Vector2(-10, -6), c + Vector2(0, -12), c + Vector2(10, -6), c + Vector2(10, 6), c + Vector2(0, 12), c + Vector2(-10, 6)]), Color("8a92a6"), Art.INK, 2)
	if on("coolant_done"):
		for k in 4:
			var p := Vector2(452 + fmod(t * 60.0 + k * 70.0, 260.0), 250)
			Art.disc(self, p, 3, Color(1, 1, 1, 0.7), Art.CLEAR, 0)
	Props.gauge(self, Vector2(478, 200), 22, 0.85 if on("coolant_done") else 0.1)
	_plate(Vector2(690, 110), "coolant", on("coolant_done"))
	glint(Vector2(716, 84), not on("coolant_done"))


func _blackboard() -> void:
	var inner := Props.chalkboard(self, Rect2(760, 58, 280, 150))
	var lines := ["F = m a", "2 + 7 = 9", "4 × 4 = 16", "? ? ? ?"]
	for i in lines.size():
		Art.text(self, inner.position + Vector2(18, 22 + i * 30), lines[i], 22, Color(1, 1, 1, 0.75))
	Art.line(self, inner.position + Vector2(150, 30), inner.position + Vector2(240, 90), Color(1, 1, 1, 0.4), 2)
	Art.ring(self, inner.position + Vector2(210, 60), 22, Color(1, 1, 1, 0.4), 2)


func _balance() -> void:
	Props.table(self, Rect2(136, 392, 272, 108), Color("6b4526"))
	var c := Vector2(272, 300)
	Art.box(self, Rect2(c.x - 22, 376, 44, 16), Color("c9a25f"), 4, Art.INK, 2)
	Art.line(self, Vector2(c.x, 376), c, Color("c9a25f"), 8)
	var tilt := 0.0 if on("calib_done") else sin(t * 1.3) * 0.08
	var arm := Vector2(cos(tilt), sin(tilt)) * 90
	Art.line(self, c - arm, c + arm, Art.INK, 7)
	Art.line(self, c - arm, c + arm, Color("c9a25f"), 4)
	for side in [-1, 1]:
		var e: Vector2 = c + arm * side
		Art.line(self, e, e + Vector2(-20, 40), Art.INK, 1.5)
		Art.line(self, e, e + Vector2(20, 40), Art.INK, 1.5)
		Art.oval(self, e + Vector2(0, 42), 28, 7, Color("c9a25f"), Art.INK, 2)
	Art.disc(self, c, 7, Art.GOLD, Art.INK, 2)
	# the twelve coins in two rows on the bench
	for i in 12:
		var p2 := Vector2(152 + (i % 6) * 16 + (i / 6) * 162, 385)
		Art.disc(self, p2, 7, Color("e8c48a"), Art.INK, 1.5)
	# drawer
	var d := Rect2(216, 430, 112, 30)
	if on("calib_done"):
		Art.box(self, Rect2(d.position.x - 6, d.position.y + 8, d.size.x + 12, 30), Color("5a3a24"), 4, Art.INK, 2)
		Art.box(self, Rect2(d.position.x, d.position.y + 8, d.size.x, 10), Color("2a1b12"), 2)
	else:
		Art.box(self, d, Color("8a5529"), 4, Art.INK, 2)
		Art.disc(self, d.get_center(), 4, Art.GOLD, Art.INK, 1.5)
	_plate(Vector2(380, 290), "calib", on("calib_done"))
	glint(Vector2(394, 264), not on("calib_done"))


func _journal() -> void:
	draw_set_transform(Vector2(570, 382), -0.06, Vector2.ONE)
	Art.box(self, Rect2(-62, -22, 124, 40), Color("fffaf0"), 4, Art.INK, 2.5)
	Art.line(self, Vector2(0, -22), Vector2(0, 18), Color(Art.INK, 0.6), 2)
	for k in 3:
		Art.line(self, Vector2(-52, -12 + k * 9), Vector2(-8, -12 + k * 9), Color("9aa3b5"), 2)
		Art.line(self, Vector2(8, -12 + k * 9), Vector2(52, -12 + k * 9), Color("9aa3b5"), 2)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	glint(Vector2(630, 360), not clues.has("journal"))


func _toolbox() -> void:
	var r := Rect2(466, 476, 118, 54)
	Art.shadow(self, Vector2(r.get_center().x, r.end.y + 2), 62, 7)
	if on("got_wrench"):
		Art.box(self, Rect2(r.position.x + 4, r.position.y - 22, r.size.x - 8, 24), Color("a83a3a"), 6, Art.INK, 2.5)
	Art.box(self, r, Color("c0392b"), 6, Art.INK, 3)
	Art.box(self, Rect2(r.position.x, r.position.y + 14, r.size.x, 8), Color("8a2a20"), 2)
	Art.arc(self, Vector2(r.get_center().x, r.position.y), 18, PI, TAU, Art.INK, 4)
	glint(r.end + Vector2(-4, -50), not on("got_wrench"))


func _robot() -> void:
	var c := Vector2(842, 380)
	var awake := on("robot_on")
	var bob := sin(t * 2.0) * 3.0 if awake else 0.0
	Art.shadow(self, Vector2(842, 500), 70, 10)
	for x in [812, 872]:
		Art.box(self, Rect2(x - 12, 448, 24, 48), Color("8a92a6"), 4, Art.INK, 2.5)
		Art.box(self, Rect2(x - 18, 488, 36, 12), Color("5a6070"), 4, Art.INK, 2)
	var body := Rect2(c.x - 60, 330 + bob, 120, 122)
	Art.box(self, body, Color("b8c4d0"), 16, Art.INK, 3)
	var screen := Rect2(c.x - 34, 352 + bob, 68, 52)
	Art.box(self, screen, Color("1a2a2a") if awake else Color("2a2d34"), 8, Art.INK, 2.5)
	if awake:
		Art.glow(self, screen.get_center(), 50, Color(0.5, 1.0, 0.6, 0.35))
		Art.ctext(self, screen.get_center(), str(PLATES.robot), 36, Color("8ff0a0"))
	else:
		Art.box(self, Rect2(screen.position + Vector2(14, 14), Vector2(40, 24)), Color("3a3d44"), 4, Color("5a6070"), 2)
	for side in [-1, 1]:
		Art.line(self, Vector2(c.x + side * 60, 360 + bob), Vector2(c.x + side * 82, 420 + bob - (14.0 if awake and side == 1 else 0.0) * (1 + sin(t * 3.0))), Color("8a92a6"), 12)
		Art.disc(self, Vector2(c.x + side * 82, 420 + bob), 10, Color("5a6070"), Art.INK, 2)
	var head := Vector2(c.x, 300 + bob)
	Art.line(self, head + Vector2(0, -30), head + Vector2(0, -52), Art.INK, 3)
	Art.disc(self, head + Vector2(0, -56), 6, Art.RED if awake else Color("8a5a5a"), Art.INK, 2)
	Art.box(self, Rect2(head - Vector2(42, 32), Vector2(84, 62)), Color("c9d4de"), 20, Art.INK, 3)
	for side in [-1, 1]:
		var e := head + Vector2(side * 18, -2)
		if awake:
			Art.disc(self, e, 9, Color("8ff0a0"), Art.INK, 2)
		else:
			Art.line(self, e + Vector2(-8, 0), e + Vector2(8, 0), Art.INK, 3)
	if not awake:
		Art.text(self, head + Vector2(44, -40 + sin(t * 2.0) * 3.0), "Z", 22, Color(Art.INK, 0.6))
		Art.text(self, head + Vector2(58, -58 + sin(t * 2.0 + 1.0) * 3.0), "z", 18, Color(Art.INK, 0.45))


func _coil() -> void:
	var base := Vector2(994, 498)
	Art.shadow(self, base + Vector2(0, 2), 44, 8)
	Art.box(self, Rect2(base.x - 36, base.y - 24, 72, 24), Color("5a6070"), 6, Art.INK, 2.5)
	Art.box(self, Rect2(base.x - 16, 300, 32, base.y - 324), Color("c98850"), 6, Art.INK, 2.5)
	for k in 12:
		Art.line(self, Vector2(base.x - 16, 310 + k * 14), Vector2(base.x + 16, 316 + k * 14), Color("8a5a2a"), 2)
	Art.oval(self, Vector2(base.x, 290), 34, 18, Color("c9ced6"), Art.INK, 3)
	if int(t * 4.0) % 3 == 0:
		var a := Vector2(base.x + 30, 284)
		var pts := PackedVector2Array([a])
		for k in 4:
			pts.append(a + Vector2(10 + k * 9, -10 + (Art.rnd(int(t * 8.0) + k) - 0.5) * 30))
		Art.path(self, pts, Color("bfe3ff"), 3)


func draw_item(ci: CanvasItem, id: String, r: Rect2) -> void:
	var k := r.size.x / 70.0
	match id:
		"wrench":
			ci.draw_set_transform(r.get_center(), -0.7, Vector2.ONE)
			Art.box(ci, Rect2(Vector2(-26, -5) * k, Vector2(44, 10) * k), Color("c9ced6"), 4 * k, Art.INK, 2)
			Art.disc(ci, Vector2(22, 0) * k, 12 * k, Color("c9ced6"), Art.INK, 2)
			Art.box(ci, Rect2(Vector2(22, -4) * k, Vector2(14, 8) * k), Color("ffffff"), 1, Art.CLEAR, 0)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"battery":
			var b := Rect2(r.position + Vector2(14, 18) * k, Vector2(42, 34) * k)
			Art.box(ci, b, Color("3a8a4a"), 6, Art.INK, 2.5)
			Art.box(ci, Rect2(b.end.x, b.get_center().y - 6 * k, 6 * k, 12 * k), Color("c9ced6"), 2, Art.INK, 1.5)
			Art.line(ci, b.get_center() + Vector2(-8, 0) * k, b.get_center() + Vector2(8, 0) * k, Art.WHITE, 3)
			Art.line(ci, b.get_center() + Vector2(0, -8) * k, b.get_center() + Vector2(0, 8) * k, Art.WHITE, 3)


func draw_clue(ci: CanvasItem, id: String, r: Rect2) -> void:
	if id != "journal":
		return
	var page := Rect2(r.position + Vector2(20, 0), Vector2(680, 396))
	Art.box(ci, page, Color("fffaf0"), 10, Art.INK, 3, 6)
	Art.line(ci, Vector2(page.get_center().x, page.position.y + 10), Vector2(page.get_center().x, page.end.y - 10), Color(Art.INK, 0.3), 2)
	Art.text(ci, page.position + Vector2(24, 34), "启动规则", 26, Art.RED.darkened(0.2))
	var y := page.position.y + 64
	for i in RULE_TEXT.size():
		var h := Art.para(ci, Rect2(page.position.x + 24, y, 300, 90), "%d. %s" % [i + 1, RULE_TEXT[i]], 21, Art.INK)
		y += h + 12
	var right := Rect2(page.get_center().x + 20, page.position.y + 30, 300, 340)
	Art.para(ci, Rect2(right.position, Vector2(300, 120)), "总电闸的密码：\n把四台机器的编号，\n按启动的先后排好。", 24, Art.INK)
	for i in SYSTEMS.size():
		var s: String = SYSTEMS[i]
		var row := Vector2(right.position.x + 10, right.position.y + 160 + i * 44)
		Art.text(ci, row, NAMES[s], 22, Color("6b5f7a"))
		Art.box(ci, Rect2(row + Vector2(110, -16), Vector2(56, 32)), Color("2a303a"), 5, Art.INK, 2)
		var working := on({"calib": "calib_done", "coolant": "coolant_done", "reagent": "reagent_done", "robot": "robot_on"}[s])
		Art.ctext(ci, row + Vector2(138, 0), str(PLATES[s]) if working else "?", 22, Color("8ff0a0") if working else Color(1, 1, 1, 0.4))
