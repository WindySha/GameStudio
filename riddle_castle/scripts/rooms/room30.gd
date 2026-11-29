extends "res://scripts/room_kit.gd"
## Room 30 - the Heart of Riddles (the finale, for grown-ups).
## The master's letter: "riddles give the order; the guardians give the place - pedestal is
## the column, stair is the row; the square gives the digits."
## Five guardians (logic grid 5 x 4, thirteen purely relative clues) -> where each guardian
## stands, which gem, which character plaque, on which stair -> they hand over a star stone.
## Star stone in the brazier lights the floor -> killer sudoku 6 x 6 (no givens) on the floor.
## Riddle stele (strict quiz, four character riddles) -> 告, 重, 歹, 也 in that order.
## 告 is held by the magician: pedestal 3, stair 2 -> column 3, row 2 of the square = 3;
## 重: pedestal 1, stair 5 -> 1; 歹: pedestal 2, stair 3 -> 6; 也: pedestal 5, stair 1 -> 2.
## The Heart opens with 3162 -> heart crystal -> the grand door -> the final ending.

const LogicGrid = preload("res://scripts/puzzles/logic_grid.gd")
const Latin = preload("res://scripts/puzzles/latin.gd")
const Quiz = preload("res://scripts/puzzles/quiz.gd")

const PLACES := ["1号台座", "2号台座", "3号台座", "4号台座", "5号台座"]
const GRID := {"title": "五位守护者", "positions": PLACES,
	"help": "点格子换内容，点线索可以划掉。排好以后按“检查”",
	"cats": [
		{"name": "守护者", "values": ["钟表匠", "炼金师", "魔术师", "乐师", "天文学家"]},
		{"name": "宝石", "values": ["红宝石", "蓝宝石", "绿宝石", "紫水晶", "琥珀"]},
		{"name": "字牌", "values": ["告", "重", "歹", "也", "明"]},
		{"name": "台阶", "values": ["1 级", "2 级", "3 级", "5 级", "6 级"]}],
	"clues": [
		{"text": "站 5 级台阶的守护者往右数第 2 座，是魔术师。", "type": "gap", "a": "魔术师", "b": "5 级", "k": 2},
		{"text": "举“歹”的守护者紧挨在站 2 级的守护者左边。", "type": "left", "a": "歹", "b": "2 级"},
		{"text": "捧紫水晶的守护者和钟表匠相邻。", "type": "next", "a": "紫水晶", "b": "钟表匠"},
		{"text": "乐师没有站在 1 级台阶上。", "type": "not_same", "a": "1 级", "b": "乐师"},
		{"text": "举“重”的守护者和站 3 级的守护者相邻。", "type": "next", "a": "重", "b": "3 级"},
		{"text": "天文学家捧着琥珀。", "type": "same", "a": "天文学家", "b": "琥珀"},
		{"text": "捧蓝宝石的往右数第 2 座，捧着红宝石。", "type": "gap", "a": "红宝石", "b": "蓝宝石", "k": 2},
		{"text": "举“明”的守护者不在 5 号台座。", "type": "not_at", "a": "明", "b": 4},
		{"text": "举“告”的守护者在炼金师左边（不一定紧挨）。", "type": "before", "a": "告", "b": "炼金师"},
		{"text": "站 2 级的守护者和举“明”的守护者相邻。", "type": "next", "a": "2 级", "b": "明"},
		{"text": "举“明”的守护者站在 6 级台阶上。", "type": "same", "a": "6 级", "b": "明"},
		{"text": "捧琥珀的往右数第 3 座，是炼金师。", "type": "gap", "a": "炼金师", "b": "琥珀", "k": 3},
		{"text": "捧琥珀的守护者举着“重”。", "type": "same", "a": "琥珀", "b": "重"}],
	"solution": [
		["天文学家", "乐师", "魔术师", "炼金师", "钟表匠"],
		["琥珀", "绿宝石", "蓝宝石", "紫水晶", "红宝石"],
		["重", "歹", "告", "明", "也"],
		["5 级", "3 级", "2 级", "6 级", "1 级"]]}
const KILLER := {"n": 6, "box": [3, 2], "killer": true, "variant": "killer", "title": "心之方阵",
	"help": "每行、每列、每个 3×2 的宫都是 1 到 6；虚线框里的数加起来等于框角的数，而且不重复",
	"givens": "....................................", "solution": "614523253614361452425361136245542136",
	"cages": [{"cells": [10, 16, 22, 28], "op": "+", "target": 16}, {"cells": [7, 12, 13], "op": "+", "target": 14},
		{"cells": [3, 9, 14, 15], "op": "+", "target": 16}, {"cells": [18, 19, 25], "op": "+", "target": 9},
		{"cells": [24, 30, 31], "op": "+", "target": 10}, {"cells": [20, 21, 27], "op": "+", "target": 10},
		{"cells": [11, 17, 23], "op": "+", "target": 7}, {"cells": [4, 5], "op": "+", "target": 5},
		{"cells": [26, 32, 33], "op": "+", "target": 9}, {"cells": [1, 2, 8], "op": "+", "target": 8},
		{"cells": [0, 6], "op": "+", "target": 8}, {"cells": [29, 34, 35], "op": "+", "target": 14}]}
const RIDDLES := {"title": "谜语碑", "strict": true, "help": "四道字谜，每题打一个字。答错一道，就要从第一道重新开始",
	"rounds": [
		{"q": "第一谜：一口咬掉牛尾巴", "options": ["吉", "名", "告", "舌", "生"], "answer": 2, "note": "打一个字"},
		{"q": "第二谜：千里相逢", "options": ["理", "重", "量", "野", "厘"], "answer": 1, "note": "打一个字"},
		{"q": "第三谜：一千零一夜", "options": ["多", "岁", "梦", "外", "歹"], "answer": 4, "note": "打一个字"},
		{"q": "第四谜：有水能养鱼，有土能种树，\n有人不是你，有马跑天下", "options": ["他", "池", "也", "地", "驰"], "answer": 2, "note": "打一个字"}]}
const HEART_CODE := [3, 1, 6, 2]
const GEM_COLORS := {"红宝石": Color("e8455d"), "蓝宝石": Color("4d7fe8"), "绿宝石": Color("3fbf7a"), "紫水晶": Color("9a6fe0"), "琥珀": Color("f0a830")}
const STAIRS := {"1 级": 1, "2 级": 2, "3 级": 3, "5 级": 5, "6 级": 6}
const PEDESTAL_X := [262.0, 422.0, 582.0, 742.0, 902.0]


func room_items() -> Dictionary:
	return {
		"stone": {"name": "星光石", "desc": "守护者们交给你的石头，里面像装着一小片星空。"},
		"crystal": {"name": "心之水晶", "desc": "从谜语之心里取出的水晶，暖暖的，一闪一闪。"},
	}


func room_clues() -> Dictionary:
	return {"letter": "墨先生的信", "guardians": "守护者的位置", "square": "心之方阵", "riddles": "四个谜底"}


func intro() -> String:
	return "到了……这就是谜语之心！它悬在大殿中央，一闪一闪，像在等你。五位守护者站在台座上，一动不动。"


func setup() -> void:
	animated = true
	add_spot("sky", Rect2(130, 20, 330, 110))
	add_spot("heart", Rect2(500, 26, 280, 254))
	add_spot("stele", Rect2(112, 214, 100, 296))
	add_spot("guardians", Rect2(206, 290, 752, 222))
	add_spot("lectern", Rect2(964, 360, 84, 150))
	add_spot("brazier", Rect2(318, 520, 104, 112))
	add_spot("mosaic", Rect2(444, 520, 392, 118))
	add_spot("chair", Rect2(870, 524, 150, 108))
	add_spot("door", Rect2(1050, 160, 120, 340))


func on_tap(id: String) -> void:
	match id:
		"lectern":
			show_clue("letter")
		"guardians":
			if on("grid_done"):
				show_clue("guardians")
			else:
				open_puzzle("res://scripts/puzzles/logic_grid.gd", GRID, func() -> void:
					turn_on("grid_done")
					_note("guardians")
					give("stone")
					sfx("bell", 1.1)
					say("五位守护者一齐睁开了眼睛，把一块【星光石】放在你手心。它们的位置我记进线索本了。", "wow"))
		"brazier":
			say("火盆里的星光一闪一闪。" if on("floor_lit") else "一只空空的铜火盆，盆底刻着一颗星星。", "normal" if on("floor_lit") else "think")
		"mosaic":
			if on("square_done"):
				show_clue("square")
			elif not on("floor_lit"):
				say("地上是一块六乘六的石砖方阵，黑乎乎的，看不清上面刻着什么。", "think")
			else:
				open_puzzle("res://scripts/puzzles/latin.gd", KILLER, func() -> void:
					turn_on("square_done")
					_note("square")
					say("方阵里的三十六个数字一起亮了起来！我把它记进线索本了。", "happy"))
		"stele":
			if on("riddles_done"):
				show_clue("riddles")
			else:
				open_puzzle("res://scripts/puzzles/quiz.gd", RIDDLES, func() -> void:
					turn_on("riddles_done")
					_note("riddles")
					say("石碑上的四个谜底依次亮起：告、重、歹、也。顺序我也记下来了！", "wow"))
		"heart":
			if on("heart_open"):
				say("谜语之心敞开着，暖暖的光照着整座大殿。")
			else:
				if not clues.has("letter"):
					say("谜语之心上有四个水晶转轮。旁边讲台上好像有一封信。", "think")
				lock(HEART_CODE, "谜语之心", _open_heart, "四个水晶转轮，什么提示也没有", _crystal_label)
		"chair":
			say("一把旧扶手椅，上面放着一顶礼帽和半杯凉掉的茶。墨先生好像刚刚还坐在这里。")
		"sky":
			say("穹顶上的极光像丝带一样流动。三十间密室，一路走来，真不容易。")
		"door":
			if not on("door_open"):
				sfx("wrong")
				say("一扇金色的大门，门中间有一个心形的凹槽。", "think")


func _open_heart() -> void:
	turn_on("heart_open")
	sfx("open")
	give("crystal")
	say("四个转轮同时亮起——谜语之心缓缓打开，一颗【心之水晶】落到你手里！", "wow")


func _note(id: String) -> void:
	if not clues.has(id):
		clues.append(id)
		changed()


func _crystal_label(ci: CanvasItem, index: int, c: Vector2) -> void:
	var cols := [Color("e8455d"), Color("f0a830"), Color("3fbf7a"), Color("4d7fe8")]
	Art.poly(ci, PackedVector2Array([c + Vector2(0, -20), c + Vector2(15, -4), c + Vector2(0, 20), c + Vector2(-15, -4)]), cols[index], Art.INK, 3)


func on_use(item: String, id: String) -> bool:
	if item == "stone" and id == "brazier":
		drop("stone")
		turn_on("floor_lit")
		sfx("bell", 1.3)
		say("星光石落进火盆，地上的方阵一格一格亮了起来！", "happy")
		return true
	if item == "crystal" and id == "door":
		drop("crystal")
		turn_on("door_open")
		sfx("unlock")
		say("水晶嵌进大门，墨先生的声音响了起来：“孩子，谢谢你走到这里。三十间密室，只想告诉你一件事：真正的谜语之心，是一颗永远好奇的心。从今天起，你就是新的谜语大师。”", "happy")
		escape()
		return true
	return false


func hints() -> Array:
	return [
		{"done": clues.has("letter"), "spot": "lectern", "tips": ["右边的讲台上有一封信，先读一读。"]},
		{"done": on("grid_done"), "spot": "guardians", "puzzle": "logic_grid", "auto": true, "tips": [
			"先抓住最确定的：举“明”的站在 6 级台阶上；琥珀和“重”在同一个人手里；天文学家捧着琥珀。",
			"炼金师在琥珀右边第 3 座，所以琥珀只能在 1 号或 2 号台座。两种都试一试，看哪一种和其他线索不打架。",
			"1号：天文学家、琥珀、重、5 级；2号：乐师、绿宝石、歹、3 级；3号：魔术师、蓝宝石、告、2 级；4号：炼金师、紫水晶、明、6 级；5号：钟表匠、红宝石、也、1 级。"]},
		{"done": on("floor_lit"), "spot": "brazier", "tips": [
			"守护者给的星光石，正好放进地上的空火盆：先点星光石，再点火盆。"]},
		{"done": on("square_done"), "spot": "mosaic", "puzzle": "latin", "auto": true, "tips": [
			"杀手数独：虚线框里的数加起来等于框角的数，框里不能重复。先看两格的小框：和是 5 只能是 1+4 或 2+3，和是 8 只能是 2+6 或 3+5。",
			"每行、每列、每宫的和都是 21。用 21 减去整块框住的部分，就能算出框外剩下的那一格。",
			"答案（每行）：614523、253614、361452、425361、136245、542136。"]},
		{"done": on("riddles_done"), "spot": "stele", "puzzle": "quiz", "auto": true, "tips": [
			"字谜要把字拆开再拼：“一口咬掉牛尾巴”——牛去掉下面那一竖，再加一个口。",
			"“千里相逢”：千和里叠起来。“一千零一夜”：一加夕。最后一题：加上水、土、人、马，分别是池、地、他、驰。",
			"四个谜底依次是：告、重、歹、也。"]},
		{"done": on("heart_open"), "spot": "heart", "puzzle": "code_lock", "auto": true, "tips": [
			"信上说：谜语排次序，守护者指方位，方阵说数字。第一个谜底是“告”——举“告”字牌的守护者站在哪里？",
			"举“告”的是魔术师：3 号台座、2 级台阶，就去方阵的第 3 列、第 2 行。接着找“重”“歹”“也”。",
			"“告”在第 3 列第 2 行，是 3；“重”在第 1 列第 5 行，是 1；“歹”在第 2 列第 3 行，是 6；“也”在第 5 列第 1 行，是 2。密码 3162。"]},
		{"done": on("door_open"), "spot": "door", "tips": [
			"大门中间有个心形的凹槽：先点心之水晶，再点大门。"]},
	]


func walkthrough() -> Array:
	return [
		["tap", "lectern"], ["tap", "heart"], ["close"], ["tap", "guardians"], ["solve"],
		["use", "stone", "brazier"], ["tap", "mosaic"], ["solve"], ["tap", "stele"], ["solve"],
		["tap", "heart"], ["solve"], ["use", "crystal", "door"],
	]


## The riddles' answers pick the guardians, the guardians' pedestal and stair pick the cells,
## and the solved square gives the Heart's code.
static func selftest() -> Array:
	var errors: Array = []
	for line in LogicGrid.check_params(GRID):
		errors.append("room30 guardians: " + line)
	for line in Latin.check_params(KILLER):
		errors.append("room30 square: " + line)
	for line in Quiz.check_params(RIDDLES):
		errors.append("room30 riddles: " + line)
	var sol: Array = GRID.solution
	var answers: Array = []
	for r: Dictionary in RIDDLES.rounds:
		answers.append(r.options[int(r.answer)])
	if answers != ["告", "重", "歹", "也"]:
		errors.append("room30: the riddle answers are %s" % str(answers))
	var square: String = KILLER.solution
	var code: Array = []
	for ch: String in answers:
		var place: int = sol[2].find(ch)
		if place < 0:
			errors.append("room30: no guardian holds %s" % ch)
			continue
		var row: int = STAIRS[sol[3][place]]
		code.append(int(square[(row - 1) * 6 + place]))
	if code != HEART_CODE:
		errors.append("room30: the riddles, guardians and square give %s, the Heart wants %s" % [str(code), str(HEART_CODE)])
	for c in GRID.cats:
		for v in c.values:
			if c.name == "宝石" and not GEM_COLORS.has(v):
				errors.append("room30: no colour for %s" % v)
			if c.name == "台阶" and not STAIRS.has(v):
				errors.append("room30: no stair height for %s" % v)
	return errors


# ------------------------------------------------------------------- drawing

func draw_room() -> void:
	backdrop("night", Color("2a1a4e"), "tiles", Color("3a2c5c"), 500.0, 30)
	_aurora()
	_heart()
	_stele()
	_guardians()
	_lectern()
	_mosaic()
	_brazier()
	_chair()
	Props.door(self, Rect2(1064, 176, 98, 316), on("door_open"), Color("c9962e"), "arch")
	if not on("door_open"):
		var c := Vector2(1113, 330)
		_heart_shape(self, c, 2.2, Color("6a3a1a") if not on("heart_open") else Color("ffdf8a"), Art.INK)


func _aurora() -> void:
	var bands := [[Color(0.4, 1.0, 0.7, 0.16), 60.0, 0.0], [Color(0.5, 0.7, 1.0, 0.14), 110.0, 1.7], [Color(1.0, 0.5, 0.8, 0.10), 160.0, 3.1]]
	for b: Array in bands:
		var pts := PackedVector2Array()
		var bottom := PackedVector2Array()
		for i in 41:
			var x := -640.0 + i * 64.0
			var y: float = b[1] + sin(x * 0.006 + t * 0.4 + b[2]) * 26.0
			pts.append(Vector2(x, y))
			bottom.append(Vector2(x, y + 70 + sin(x * 0.01 + t * 0.6) * 14))
		bottom.reverse()
		pts.append_array(bottom)
		draw_colored_polygon(pts, b[0])


static func _heart_shape(ci: CanvasItem, c: Vector2, s: float, fill: Color, border: Color) -> void:
	var pts := PackedVector2Array()
	for i in 48:
		var a := TAU * i / 48.0
		var x := 16.0 * pow(sin(a), 3)
		var y := -(13.0 * cos(a) - 5.0 * cos(2 * a) - 2.0 * cos(3 * a) - cos(4 * a))
		pts.append(c + Vector2(x, y) * s)
	Art.poly(ci, pts, fill, border, 3)


func _heart() -> void:
	var c := Vector2(640, 146 + sin(t * 1.4) * 5.0)
	var open := on("heart_open")
	var pulse := 1.0 + 0.04 * maxf(0.0, sin(t * (5.0 if open else 2.4)))
	Art.glow(self, c, (230.0 if open else 170.0) * pulse, Color(1, 0.4, 0.55, 0.5 if open else 0.32))
	if open:
		for i in 12:
			var a := TAU * i / 12.0 + t * 0.2
			draw_colored_polygon(PackedVector2Array([c, c + Vector2(cos(a - 0.05), sin(a - 0.05)) * 300, c + Vector2(cos(a + 0.05), sin(a + 0.05)) * 300]), Color(1, 0.85, 0.7, 0.1))
	_heart_shape(self, c, 7.2 * pulse, Color("e8455d") if open else Color("b8344e"), Art.INK)
	# crystal facets
	_heart_shape(self, c + Vector2(0, -4), 5.0 * pulse, Color(1, 0.6, 0.7, 0.35), Color(1, 1, 1, 0.5))
	Art.line(self, c + Vector2(-60, -40), c + Vector2(0, 60), Color(1, 1, 1, 0.3), 3)
	Art.line(self, c + Vector2(60, -40), c + Vector2(0, 60), Color(1, 1, 1, 0.3), 3)
	Art.line(self, c + Vector2(-60, -40), c + Vector2(60, -40), Color(1, 1, 1, 0.25), 3)
	if open:
		Art.disc(self, c + Vector2(0, 4), 26, Color("fff2b8"), Art.INK, 3)
		Art.ctext(self, c + Vector2(0, 4), "?", 40, Art.RED.darkened(0.2))
	else:
		for i in 4:
			_crystal_label(self, i, c + Vector2(-54 + i * 36, 6))
	for i in 6:
		var a2 := t * 0.5 + TAU * i / 6.0
		Art.star(self, c + Vector2(cos(a2) * 150, sin(a2) * 60), 8, Art.GOLD, Art.INK, 2)


func _stele() -> void:
	var r := Rect2(118, 222, 88, 280)
	Art.shadow(self, Vector2(r.get_center().x, r.end.y + 2), 56, 8)
	var pts := PackedVector2Array([Vector2(r.position.x, r.end.y), Vector2(r.position.x + 4, r.position.y + 30),
		Vector2(r.get_center().x, r.position.y), Vector2(r.end.x - 4, r.position.y + 30), r.end])
	Art.poly(self, pts, Color("7a7690"), Art.INK, 3)
	for k in 4:
		var y := r.position.y + 60 + k * 52
		var lit := on("riddles_done")
		Art.box(self, Rect2(r.position.x + 18, y, r.size.x - 36, 38), Color("ffe7a0") if lit else Color("5a566e"), 6, Art.INK, 2)
		if lit:
			Art.ctext(self, Vector2(r.get_center().x, y + 19), ["告", "重", "歹", "也"][k], 26, Art.INK)
		else:
			Art.ctext(self, Vector2(r.get_center().x, y + 19), "?", 24, Color("8a86a0"))
	if not on("riddles_done"):
		glint(r.position + Vector2(r.size.x - 6, 26))


func _guardians() -> void:
	var sol: Array = GRID.solution
	var solved := on("grid_done")
	for p in 5:
		var x: float = PEDESTAL_X[p]
		var base := Vector2(x, 500)
		var steps: int = STAIRS[sol[3][p]] if solved else 3
		# stairs
		for k in steps:
			var w := 116.0 - k * 10.0
			Art.box(self, Rect2(base.x - w * 0.5, base.y - (k + 1) * 11.0, w, 12), Color("8e86b0").darkened(0.04 * k), 3, Art.INK, 2)
		var top := Vector2(x, base.y - steps * 11.0)
		Art.box(self, Rect2(top.x - 34, top.y - 24, 68, 24), Color("b0a8cc"), 4, Art.INK, 2.5)
		Art.ctext(self, top + Vector2(0, -12), str(p + 1), 18, Art.INK)
		_guardian(top + Vector2(0, -24), p, solved)
	if not solved:
		glint(Vector2(940, 300))


func _guardian(feet: Vector2, p: int, solved: bool) -> void:
	var sol: Array = GRID.solution
	var who: String = sol[0][p] if solved else ""
	var robe := Color("6a5a9a") if solved else Color("5a5470")
	var body := PackedVector2Array([feet + Vector2(-30, 0), feet + Vector2(-18, -86), feet + Vector2(18, -86), feet + Vector2(30, 0)])
	Art.poly(self, body, robe, Art.INK, 3)
	Art.disc(self, feet + Vector2(0, -102), 18, Color("e8dcc8") if solved else Color("7a7490"), Art.INK, 3)
	if not solved:
		# a grey veil: nobody knows yet who stands where
		Art.poly(self, PackedVector2Array([feet + Vector2(-24, -84), feet + Vector2(0, -128), feet + Vector2(24, -84)]), Color("6a6488"), Art.INK, 2.5)
		Art.ctext(self, feet + Vector2(0, -50), "?", 30, Color("b0a8cc"))
		return
	var eye_y := feet.y - 104
	for side in [-1, 1]:
		Art.disc(self, Vector2(feet.x + side * 6, eye_y), 2.5, Art.INK, Art.CLEAR, 0)
	# emblem of each guardian, echoing the rooms where they worked
	var em := feet + Vector2(0, -136)
	match who:
		"钟表匠":
			Art.disc(self, em, 13, Color("c9a24a"), Art.INK, 2.5)
			for k in 8:
				var a := TAU * k / 8.0
				Art.line(self, em + Vector2(cos(a), sin(a)) * 13, em + Vector2(cos(a), sin(a)) * 18, Art.INK, 4)
		"炼金师":
			Art.disc(self, em + Vector2(0, 4), 12, Color("7cf2c8"), Art.INK, 2.5)
			Art.box(self, Rect2(em + Vector2(-5, -16), Vector2(10, 12)), Color("c9ced6"), 2, Art.INK, 2)
		"魔术师":
			Art.box(self, Rect2(em + Vector2(-14, -16), Vector2(28, 24)), Color("2a2340"), 3, Art.INK, 2)
			Art.box(self, Rect2(em + Vector2(-22, 6), Vector2(44, 7)), Color("2a2340"), 3, Art.INK, 2)
			Art.box(self, Rect2(em + Vector2(-14, 0), Vector2(28, 5)), Art.RED, 1, Art.CLEAR, 0)
		"乐师":
			Art.line(self, em + Vector2(4, 10), em + Vector2(4, -14), Art.INK, 4)
			Art.oval(self, em + Vector2(-3, 10), 8, 6, Art.INK, Art.CLEAR, 0)
			Art.path(self, PackedVector2Array([em + Vector2(4, -14), em + Vector2(14, -6), em + Vector2(12, 2)]), Art.INK, 4)
		"天文学家":
			draw_set_transform(em, -0.6, Vector2.ONE)
			Art.box(self, Rect2(-16, -6, 32, 12), Color("b08a3a"), 4, Art.INK, 2)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# gem in the hands and the character plaque
	var gem: Color = GEM_COLORS[sol[1][p]]
	var hand := feet + Vector2(0, -58)
	Art.glow(self, hand, 22, Color(gem, 0.6))
	Art.poly(self, PackedVector2Array([hand + Vector2(0, -11), hand + Vector2(9, 0), hand + Vector2(0, 11), hand + Vector2(-9, 0)]), gem, Art.INK, 2)
	Art.box(self, Rect2(feet + Vector2(-16, -36), Vector2(32, 30)), Color("fff2c8"), 4, Art.INK, 2)
	Art.ctext(self, feet + Vector2(0, -21), sol[2][p], 22, Art.INK)


func _lectern() -> void:
	var c := Vector2(1004, 500)
	Art.poly(self, PackedVector2Array([c + Vector2(-20, 0), c + Vector2(-12, -90), c + Vector2(12, -90), c + Vector2(20, 0)]), Color("6a4a3a"), Art.INK, 3)
	Art.poly(self, PackedVector2Array([c + Vector2(-38, -88), c + Vector2(38, -98), c + Vector2(34, -126), c + Vector2(-34, -118)]), Color("8a5a3a"), Art.INK, 3)
	Props.paper(self, c + Vector2(0, -110), Vector2(52, 24), -0.12, Color("fff4dc"))
	glint(c + Vector2(30, -128), not clues.has("letter"))


func _mosaic() -> void:
	var r := Rect2(456, 526, 368, 106)
	Art.box(self, r.grow(6), Color("5a4a7a"), 8, Art.INK, 3)
	var lit := on("floor_lit")
	var sol: String = KILLER.solution
	var cw := r.size.x / 6.0
	var ch := r.size.y / 6.0
	for row in 6:
		for col in 6:
			var cr := Rect2(r.position + Vector2(col * cw, row * ch), Vector2(cw, ch))
			var shade := Color("3a2c5c") if (row + col) % 2 == 0 else Color("33264f")
			if lit:
				shade = shade.lightened(0.35 + 0.08 * sin(t * 2.0 + row + col))
			draw_rect(cr, shade)
			draw_rect(cr, Art.INK, false, 1.5)
			if on("square_done"):
				Art.ctext(self, cr.get_center(), sol[row * 6 + col], 14, Color("fff2b8"))
	if lit and not on("square_done"):
		glint(r.position + Vector2(r.size.x - 4, -2))


func _brazier() -> void:
	var c := Vector2(370, 600)
	Art.shadow(self, c + Vector2(0, 26), 44, 7)
	Art.box(self, Rect2(c.x - 8, c.y - 6, 16, 34), Color("8a6a3a"), 3, Art.INK, 2)
	Art.poly(self, PackedVector2Array([c + Vector2(-40, -40), c + Vector2(40, -40), c + Vector2(26, -6), c + Vector2(-26, -6)]), Color("b08a3a"), Art.INK, 3)
	if on("floor_lit"):
		Art.glow(self, c + Vector2(0, -52), 60, Color(0.6, 0.8, 1.0, 0.6))
		Art.star(self, c + Vector2(0, -54 + sin(t * 3.0) * 3.0), 14, Color("e8f3ff"), Art.INK, 2)
	elif has("stone"):
		glint(c + Vector2(36, -48))


func _chair() -> void:
	var c := Vector2(944, 618)
	Art.shadow(self, c + Vector2(0, 4), 64, 8)
	Art.box(self, Rect2(c.x - 54, c.y - 90, 108, 70), Color("8a2a3a"), 18, Art.INK, 3)
	Art.box(self, Rect2(c.x - 60, c.y - 34, 120, 34), Color("a03a4a"), 10, Art.INK, 3)
	for side in [-1, 1]:
		Art.box(self, Rect2(c.x + side * 54 - 10, c.y - 56, 20, 50), Color("7a2030"), 8, Art.INK, 3)
	# the master's top hat and teacup
	Art.box(self, Rect2(c.x - 30, c.y - 70, 34, 30), Color("2a2340"), 3, Art.INK, 2)
	Art.box(self, Rect2(c.x - 38, c.y - 44, 50, 7), Color("2a2340"), 3, Art.INK, 2)
	Art.box(self, Rect2(c.x + 18, c.y - 50, 18, 14), Art.WHITE, 3, Art.INK, 2)


static func _stone(ci: CanvasItem, c: Vector2, s: float) -> void:
	Art.glow(ci, c, 30 * s, Color(0.6, 0.8, 1.0, 0.6))
	Art.poly(ci, PackedVector2Array([c + Vector2(-18, -6) * s, c + Vector2(-6, -20) * s, c + Vector2(14, -16) * s, c + Vector2(20, 4) * s, c + Vector2(4, 20) * s, c + Vector2(-16, 12) * s]), Color("3a3a7a"), Art.INK, 2.5)
	Art.star(ci, c, 8 * s, Color("e8f3ff"), Art.CLEAR, 0)


func draw_item(ci: CanvasItem, id: String, r: Rect2) -> void:
	var k := r.size.x / 70.0
	match id:
		"stone":
			_stone(ci, r.get_center(), 1.1 * k)
		"crystal":
			Art.glow(ci, r.get_center(), 36 * k, Color(1, 0.5, 0.6, 0.6))
			_heart_shape(ci, r.get_center() + Vector2(0, 2) * k, 1.6 * k, Color("e8455d"), Art.INK)


func draw_clue(ci: CanvasItem, id: String, r: Rect2) -> void:
	match id:
		"letter":
			var p := Rect2(r.position + Vector2(90, 0), Vector2(540, 396))
			Art.box(ci, p, Color("f6ead0"), 10, Art.INK, 3, 6)
			Art.para(ci, Rect2(p.position + Vector2(44, 34), Vector2(p.size.x - 88, 330)),
				"给最后一位来访者：\n\n心之锁要四个数字。\n谜语，排好次序；\n守护者，指明方位——\n　　台座是列，台阶是行；\n方阵，说出数字。", 28, Art.INK)
			Art.text(ci, p.position + Vector2(p.size.x - 120, p.size.y - 36), "——墨", 28, Color("7a6a8c"))
		"guardians":
			var sol: Array = GRID.solution
			var x0 := r.position.x + 100
			var cw := 120.0
			var heads := ["守护者", "宝石", "字牌", "台阶"]
			for col in 5:
				Art.box(ci, Rect2(x0 + col * cw, r.position.y + 20, cw - 6, 48), Color("d9cfee"), 8, Art.INK, 2)
				Art.ctext(ci, Vector2(x0 + col * cw + cw * 0.5 - 3, r.position.y + 44), PLACES[col], 22)
			for row in 4:
				var y := r.position.y + 80 + row * 76
				Art.ctext(ci, Vector2(r.position.x + 50, y + 30), heads[row], 22, Color("6b5f7a"))
				for col in 5:
					var cell := Rect2(x0 + col * cw, y, cw - 6, 64)
					Art.box(ci, cell, Art.WHITE, 8, Art.INK, 2)
					var v: String = sol[row][col]
					if row == 1:
						Art.disc(ci, cell.position + Vector2(18, 32), 9, GEM_COLORS[v], Art.INK, 2)
						Art.ctext(ci, cell.get_center() + Vector2(10, 0), v, 20)
					else:
						Art.ctext(ci, cell.get_center(), v, 30 if row == 2 else 22)
		"square":
			var sol2: String = KILLER.solution
			var page := Rect2(r.position + Vector2(170, 0), Vector2(380, 396))
			Art.box(ci, page, Color("efe8ff"), 10, Art.INK, 3, 6)
			var g := Rect2(page.position + Vector2(70, 60), Vector2(288, 288))
			var c2 := g.size.x / 6.0
			Art.text(ci, Vector2(g.position.x - 54, g.position.y - 30), "行 / 列", 18, Color("6b5f7a"))
			for k in 6:
				Art.ctext(ci, Vector2(g.position.x + (k + 0.5) * c2, g.position.y - 22), str(k + 1), 24, Art.RED.darkened(0.2))
				Art.ctext(ci, Vector2(g.position.x - 22, g.position.y + (k + 0.5) * c2), str(k + 1), 24, Art.RED.darkened(0.2))
			for row in 6:
				for col in 6:
					var cr := Rect2(g.position + Vector2(col * c2, row * c2), Vector2(c2, c2))
					ci.draw_rect(cr, Color("fffaf0"))
					ci.draw_rect(cr, Art.INK, false, 1.5)
					Art.ctext(ci, cr.get_center(), sol2[row * 6 + col], 26)
			ci.draw_rect(g, Art.INK, false, 3.0)
		"riddles":
			var p2 := Rect2(r.position + Vector2(60, 0), Vector2(600, 396))
			Art.box(ci, p2, Color("e6e2f0"), 10, Art.INK, 3, 6)
			var rounds: Array = RIDDLES.rounds
			for i in rounds.size():
				var rd: Dictionary = rounds[i]
				var y2 := p2.position.y + 28 + i * 90
				Art.box(ci, Rect2(p2.position.x + 24, y2, 64, 64), Color("ffe7a0"), 10, Art.INK, 3)
				Art.ctext(ci, Vector2(p2.position.x + 56, y2 + 32), rd.options[int(rd.answer)], 38)
				Art.para(ci, Rect2(p2.position.x + 110, y2 + 4, p2.size.x - 140, 64), str(rd.q).replace("\n", ""), 22, Art.INK, Art.L, true)
