extends "res://scripts/room_kit.gd"
## Room 29 - the clockwork heart (chapter five: grown-ups).
## Toolbox -> wrench frees the six steam valves -> logic gates (6 switches, 2 lamps: boiler lit,
## alarm dark; only A, D, F open works) -> steam: the wall of gears turns, except one.
## Counterweight hold (needs steam) -> sokoban, 4 crates, 41 pushes at least -> the lift brings up
## the master's gear note: "the 12-tooth pinion turned 12 times; how often did the other TURNING
## gears turn? read them left to right".
## Every meshing gear passes the same number of teeth (144), so a gear of T teeth turns 144 / T
## times whatever its place in the train: 36 -> 4, 72 -> 2, 24 -> 6, 48 -> 3. The 30-tooth gear
## does not mesh and stands still (144 / 30 is not even whole). Code 4263.
## The heart (needs steam) -> four linked rings, 8 positions, 26 presses at least -> mainspring
## -> the vault door's lock is wound -> 4263 opens it.

const Gates = preload("res://scripts/puzzles/gates.gd")
const Sokoban = preload("res://scripts/puzzles/sokoban.gd")
const Rings = preload("res://scripts/puzzles/rings.gd")

const GATES := {"inputs": 6, "title": "蒸汽阀门", "targets": [1, 0],
	"help": "拨动六个阀门：让第一盏灯（锅炉）亮起来，第二盏灯（警报）保持熄灭",
	"gates": [{"op": "NAND", "in": ["C", "D"]}, {"op": "NAND", "in": ["g0", "F"]}, {"op": "NOR", "in": ["B", "C"]},
		{"op": "XOR", "in": ["g0", "g1"]}, {"op": "NOT", "in": ["E"]}, {"op": "AND", "in": ["D", "g2"]},
		{"op": "AND", "in": ["A", "g4"]}, {"op": "NAND", "in": ["g5", "g3"]}],
	"outputs": ["g6", "g7"]}
const VALVES_OPEN := [true, false, false, true, false, true]
const SOKOBAN := {"title": "配重舱", "min_pushes": 41,
	"help": "把四块铜配重推到发光的托盘上。只能推，不能拉，推进死角就只好撤销",
	"map": [
		"##########",
		"# # # +# #",
		"#   #$$ .#",
		"#    $   #",
		"# $###  ##",
		"#   .# . #",
		"##########"],
	"solution": "DDLLLULLDRDURRRRUULDRDLLLULDRRRURRRDLLRDDLUULLLULLDRRRRRLLLLLDDRRLULURRRRURRDDLUU"}
const RINGS := {"count": 4, "n": 8, "start": [0, 4, 2, 7], "title": "机械之心",
	"help": "每个按钮都会同时转动好几圈齿环。把四个金色记号都转到最上面的红箭头下",
	"links": [[0, 1, 0, 1], [3, 2, 0, 0], [0, 1, 0, 2], [1, 3, 1, 2]]}
## The gear wall: teeth, centre, whether it meshes into the train (the decoy does not), and
## whether it is the drive pinion. Radius = teeth * GEAR_K, and meshing centres are exactly
## r1 + r2 apart (selftest checks).
const GEAR_K := 1.45
const GEARS := [
	{"teeth": 36, "c": Vector2(190, 232), "train": true},
	{"teeth": 72, "c": Vector2(331.39, 166.07), "train": true},
	{"teeth": 24, "c": Vector2(437.87, 255.42), "train": true},
	{"teeth": 48, "c": Vector2(523.88, 195.19), "train": true},
	{"teeth": 12, "c": Vector2(567.38, 270.54), "train": true, "drive": true},
	{"teeth": 30, "c": Vector2(612, 84), "train": false},
]
const PINION_TURNS := 12
const DOOR_CODE := [4, 2, 6, 3]


func room_items() -> Dictionary:
	return {
		"wrench": {"name": "大扳手", "desc": "一把沉甸甸的铜扳手，拧阀门正合适。"},
		"spring": {"name": "主发条", "desc": "机械之心里取出的主发条，卷得紧紧的。"},
	}


func room_clues() -> Dictionary:
	return {"gears": "齿轮墙", "note": "墨的齿轮笔记"}


func intro() -> String:
	return "这里是城堡的机械之心。整座城堡的机关都靠它带动，可现在它一动不动，连蒸汽都停了。"


func setup() -> void:
	animated = true
	add_spot("clockwork", Rect2(130, 30, 530, 310))
	add_spot("valves", Rect2(130, 352, 250, 150))
	add_spot("toolbox", Rect2(392, 520, 140, 90))
	add_spot("hold", Rect2(560, 516, 210, 110))
	add_spot("heart", Rect2(680, 84, 230, 340))
	add_spot("boiler", Rect2(928, 220, 104, 284))
	add_spot("whistle", Rect2(930, 40, 100, 120))
	add_spot("door", Rect2(1045, 176, 125, 324))


func steam() -> bool:
	return on("steam")


func on_tap(id: String) -> void:
	match id:
		"toolbox":
			if not on("got_wrench"):
				turn_on("got_wrench")
				give("wrench")
				say("工具箱里有一把【大扳手】。墨先生的工具都擦得锃亮。", "happy")
			else:
				say("工具箱里只剩几颗螺丝，还有一张字条：“借了要还。——墨”")
		"valves":
			if steam():
				say("锅炉灯亮着，警报灯灭着。蒸汽呼呼地流进管子里。")
			elif not on("valves_free"):
				say("六个阀门都锈死了，用手根本拧不动。", "think")
			else:
				open_puzzle("res://scripts/puzzles/gates.gd", GATES, func() -> void:
					turn_on("steam")
					sfx("gear")
					say("呜——蒸汽冲进了管道！墙上的齿轮咔哒咔哒地转起来了。咦，好像有一个没动？", "wow"))
		"clockwork":
			if steam():
				show_clue("gears")
			else:
				say("满墙的大齿轮，每个上面都刻着齿数。没有蒸汽，它们一动不动。", "think")
		"hold":
			if on("soko_done"):
				show_clue("note")
			elif not steam():
				say("地上有一扇液压舱门，没有蒸汽打不开。", "think")
			else:
				open_puzzle("res://scripts/puzzles/sokoban.gd", SOKOBAN, func() -> void:
					turn_on("soko_done")
					sfx("open")
					_note("note")
					say("四块配重都就位了！升降台托上来一只铁盒，里面是墨先生的齿轮笔记。我记进线索本了。", "happy"))
		"heart":
			if on("heart_open"):
				say("机械之心敞开着，里面的小齿轮还在轻轻地转。")
			elif not steam():
				say("一颗黄铜做的大心脏，外面套着四圈齿环。没有蒸汽，它冷冰冰的。", "think")
			else:
				open_puzzle("res://scripts/puzzles/rings.gd", RINGS, func() -> void:
					turn_on("heart_open")
					sfx("unlock")
					give("spring")
					say("四个记号对齐了！机械之心“扑通”跳了一下，弹出一卷【主发条】。", "wow"))
		"boiler":
			say("锅炉咕嘟咕嘟地响。" if steam() else "锅炉是凉的。墨先生在上面贴了张纸：“别用它烤红薯。”")
		"whistle":
			sfx("bell", 1.6)
			say("嘟——汽笛响了一声。" if steam() else "汽笛没有蒸汽，只发出“噗”的一声。")
		"door":
			if on("door_open"):
				return
			if not on("wound"):
				say("圆形的保险门。锁芯里空空的，少了能让它转起来的东西。", "think")
			else:
				lock(DOOR_CODE, "保险门", _open_door, "四个齿轮转盘", _gear_label)


func _open_door() -> void:
	turn_on("door_open")
	sfx("unlock")
	say("保险门一圈一圈地转开了。机械之心在身后跳得又稳又有力——城堡又活过来了！", "happy")
	escape()


func _note(id: String) -> void:
	if not clues.has(id):
		clues.append(id)
		changed()


func _gear_label(ci: CanvasItem, _index: int, c: Vector2) -> void:
	draw_gear(ci, c, 20, 10, 0.0, Color("c9a24a"))


func on_use(item: String, id: String) -> bool:
	if item == "wrench" and id == "valves":
		drop("wrench")
		turn_on("valves_free")
		sfx("gear")
		say("嘎吱嘎吱……六个阀门都拧松了。点一下阀门台，看看该开哪几个。", "happy")
		return true
	if item == "spring" and id == "door":
		drop("spring")
		turn_on("wound")
		sfx("gear")
		say("主发条装进了门锁，四个齿轮转盘“咔”地弹了出来。", "happy")
		return true
	return false


func hints() -> Array:
	return [
		{"done": on("got_wrench"), "spot": "toolbox", "tips": ["地上有个工具箱，打开看看。"]},
		{"done": on("valves_free"), "spot": "valves", "tips": [
			"阀门锈死了：先点右边格子里的大扳手，再点阀门台。"]},
		{"done": steam(), "spot": "valves", "puzzle": "gates", "auto": true, "tips": [
			"从后往前想：警报灯要灭，它前面那个“与非”门的两个输入就必须都是亮的。",
			"锅炉灯要亮，A 必须开、E 必须关；警报灯要灭，D 必须开、B 和 C 都要关……再想想 F。",
			"打开 A、D、F 三个阀门，其余都关着。"]},
		{"done": clues.has("gears"), "spot": "clockwork", "tips": ["蒸汽来了，点一下齿轮墙，把它记下来。"]},
		{"done": on("soko_done"), "spot": "hold", "puzzle": "sokoban", "auto": true, "tips": [
			"地上的舱门开了。推配重之前先想好顺序：靠墙的配重只能沿着墙走，别把它推进角落。",
			"先处理挡路的两块：把上面那两块配重先挪开，给其他配重让出通道。卡住了就按“撤销”。",
			"这一关很长，可以让咕咕演示一遍：再点一次小灯泡。"]},
		{"done": clues.has("note"), "spot": "hold", "tips": ["升降台上的铁盒里有墨先生的笔记，点一下舱门看看。"]},
		{"done": on("heart_open"), "spot": "heart", "puzzle": "rings", "auto": true, "tips": [
			"按钮按的顺序没关系，只和每个按钮一共按几下有关。最里圈已经对好了，要让它转一圈回来。",
			"最里圈只有第 2 个按钮（+3）和第 4 个按钮（+1）会带动。把每个按钮按几下设成未知数，每一圈加起来的步数都要正好补成 8 的倍数。",
			"四个按钮依次按 7 下、6 下、7 下、6 下（顺序随意），一共 26 下。"]},
		{"done": on("wound"), "spot": "door", "tips": [
			"保险门的锁芯是空的：先点右边格子里的主发条，再点保险门。"]},
		{"done": on("door_open"), "spot": "door", "puzzle": "code_lock", "auto": true, "tips": [
			"笔记说：12 齿的小齿轮转了 12 圈。注意只算“转动”的齿轮：蒸汽来了以后，有一个齿轮一直没动。",
			"咬合的齿轮，转过的齿数都一样多：12 × 12 = 144 个齿。一个齿轮有几个齿，就用 144 去除。",
			"从左往右：36 齿转 4 圈，72 齿转 2 圈，24 齿转 6 圈，48 齿转 3 圈（30 齿的那个不转）。密码 4263。"]},
	]


func walkthrough() -> Array:
	return [
		["tap", "toolbox"], ["use", "wrench", "valves"], ["tap", "valves"], ["solve"],
		["tap", "clockwork"], ["tap", "hold"], ["solve"],
		["tap", "heart"], ["solve"], ["use", "spring", "door"], ["tap", "door"], ["solve"],
	]


## The gear wall really meshes, the turns give the door code, and the puzzles check out.
static func selftest() -> Array:
	var errors: Array = []
	for line in Gates.check_params(GATES):
		errors.append("room29 gates: " + line)
	for line in Sokoban.check_params(SOKOBAN):
		errors.append("room29 sokoban: " + line)
	for line in Rings.check_params(RINGS):
		errors.append("room29 rings: " + line)
	if Rings.fewest_presses(RINGS) < 20:
		errors.append("room29: the heart rings are too easy (%d presses)" % Rings.fewest_presses(RINGS))
	# the valves drawn open in the room are the circuit's (unique) answer
	var val := {}
	for i in 6:
		val["ABCDEF"[i]] = bool(VALVES_OPEN[i])
	var gates: Array = GATES.gates
	for k in gates.size():
		var g: Dictionary = gates[k]
		var ins: Array = g["in"].map(func(ref: String) -> bool: return bool(val[ref]))
		var out := false
		match str(g.op):
			"AND": out = not ins.has(false)
			"OR": out = ins.has(true)
			"XOR": out = ins.count(true) % 2 == 1
			"NOT": out = not ins[0]
			"NAND": out = ins.has(false)
			"NOR": out = not ins.has(true)
		val["g%d" % k] = out
	var outs: Array = GATES.outputs
	for k in outs.size():
		if int(val[outs[k]]) != int(GATES.targets[k]):
			errors.append("room29: the valves drawn open do not light the lamps as asked")
	# meshing: consecutive train gears touch, nothing else touches
	var train: Array = GEARS.filter(func(g: Dictionary) -> bool: return g.train)
	for i in train.size() - 1:
		var a: Dictionary = train[i]
		var b: Dictionary = train[i + 1]
		var d: float = a.c.distance_to(b.c)
		var want: float = (a.teeth + b.teeth) * GEAR_K
		if absf(d - want) > 1.5:
			errors.append("room29: gears %d and %d do not mesh (%.1f apart, need %.1f)" % [a.teeth, b.teeth, d, want])
	for i in GEARS.size():
		for j in range(i + 1, GEARS.size()):
			var g1: Dictionary = GEARS[i]
			var g2: Dictionary = GEARS[j]
			var adjacent: bool = g1.train and g2.train and absi(train.find(g1) - train.find(g2)) == 1
			if not adjacent and g1.c.distance_to(g2.c) < (g1.teeth + g2.teeth) * GEAR_K + 10.0:
				errors.append("room29: gears %d and %d touch but should not" % [g1.teeth, g2.teeth])
	# the code: turning gears other than the pinion, left to right, 144 / teeth
	var passed := 0
	for g: Dictionary in GEARS:
		if g.get("drive", false):
			passed = PINION_TURNS * int(g.teeth)
	var others: Array = GEARS.filter(func(g: Dictionary) -> bool: return g.train and not g.get("drive", false))
	others.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.c.x < b.c.x)
	var code: Array = []
	for g: Dictionary in others:
		if passed % int(g.teeth) != 0:
			errors.append("room29: a turning gear makes a fraction of a turn")
		code.append(passed / int(g.teeth))
	if code != DOOR_CODE:
		errors.append("room29: the gears give %s, the door wants %s" % [str(code), str(DOOR_CODE)])
	return errors


# ------------------------------------------------------------------- drawing

func draw_room() -> void:
	backdrop("panels", Color("6e5233"), "metal", Color("4a4850"), 500.0, 29)
	_pipes()
	_clockwork(self, Vector2.ZERO, 1.0, t if steam() else 0.0, false)
	_valves()
	_heart()
	_boiler()
	_hold()
	_toolbox()
	Props.door(self, Rect2(1054, 196, 112, 296), on("door_open"), Color("8a6a3a"), "vault")
	if on("wound") and not on("door_open"):
		for i in 4:
			draw_gear(self, Vector2(1080 + (i % 2) * 52, 300 + (i / 2) * 84), 13, 8, t, Color("e8c060"))


func _pipes() -> void:
	var col := Color("b08a4a")
	Props.pipe(self, PackedVector2Array([Vector2(-200, 26), Vector2(670, 26), Vector2(670, 70), Vector2(980, 70), Vector2(980, 220)]), 16, col)
	Props.pipe(self, PackedVector2Array([Vector2(380, 430), Vector2(420, 430), Vector2(420, 330), Vector2(680, 330)]), 12, col)
	if steam():
		for i in 4:
			var p := Vector2(1000 + sin(t * 2.0 + i) * 8, 30 - fmod(t * 30.0 + i * 20.0, 80.0))
			Art.disc(self, p, 8 + i * 2, Color(1, 1, 1, 0.25), Art.CLEAR, 0)


static func draw_gear(ci: CanvasItem, c: Vector2, rad: float, teeth: int, angle: float, col: Color) -> void:
	var shown := clampi(teeth, 8, 36)
	var pts := PackedVector2Array()
	for i in shown * 4:
		var a := angle + TAU * i / (shown * 4.0)
		var out := (i % 4) < 2
		pts.append(c + Vector2(cos(a), sin(a)) * (rad + (5.0 if out else -1.0)))
	Art.poly(ci, pts, col, Art.INK, 2.5)
	Art.disc(ci, c, rad * 0.72, col.lightened(0.1), Art.INK, 2)
	for k in 4:
		var a2 := angle + TAU * k / 4.0
		Art.line(ci, c + Vector2(cos(a2), sin(a2)) * rad * 0.2, c + Vector2(cos(a2), sin(a2)) * rad * 0.66, col.darkened(0.25), maxf(3.0, rad * 0.12))
	Art.disc(ci, c, maxf(4.0, rad * 0.16), Color("5a4a3a"), Art.INK, 2)


## The gear wall, also used (scaled) on the notebook page. time drives the turning gears.
static func _clockwork(ci: CanvasItem, origin: Vector2, s: float, time: float, labels: bool) -> void:
	var dir := 1.0
	for g: Dictionary in GEARS:
		var rad: float = g.teeth * GEAR_K * s
		var c: Vector2 = origin + g.c * s
		var angle := 0.0
		if g.train:
			angle = dir * time * 6.0 / float(g.teeth)
			dir = -dir
		var col := Color("c9a24a") if g.train else Color("9a8a6a")
		if g.get("drive", false):
			col = Color("d9643a")
		draw_gear(ci, c, rad, int(g.teeth), angle, col)
		if not g.train:
			# a broken stub of axle: it is not connected to anything
			Art.line(ci, c + Vector2(-rad * 0.3, rad * 0.9), c + Vector2(rad * 0.2, rad * 1.25), Art.INK, 3)
		if labels:
			var tag := "%d 齿" % int(g.teeth)
			var at := c
			if g.get("drive", false):
				tag = "驱动小齿轮 12 齿"
				at = c + Vector2(rad + 86, 6)
			var tw := Art.text_width(tag, 18) + 14
			Art.box(ci, Rect2(at + Vector2(-tw * 0.5, -12), Vector2(tw, 24)), Color(1, 1, 1, 0.9), 8, Art.INK, 1.5)
			Art.ctext(ci, at, tag, 18, Art.INK)
		else:
			Art.ctext(ci, c + Vector2(0, rad * 0.45 if rad > 30 else rad + 14), str(int(g.teeth)), 16 if rad > 30 else 14, Color("3a2a1a"))


func _valves() -> void:
	var r := Rect2(136, 356, 238, 142)
	Art.box(self, r, Color("5a4a3a"), 10, Art.INK, 3)
	for i in 6:
		var c := r.position + Vector2(36 + (i % 3) * 60, 40 + (i / 3) * 62)
		var open: bool = steam() and bool(VALVES_OPEN[i])
		var rust := not on("valves_free")
		Art.disc(self, c, 22, Color("a0522d") if rust else (Art.GREEN.darkened(0.2) if open else Color("c94a3a")), Art.INK, 3)
		for k in 4:
			var a := (0.8 if open else 0.0) + TAU * k / 4.0
			Art.line(self, c, c + Vector2(cos(a), sin(a)) * 18, Art.INK, 4)
		Art.disc(self, c, 6, Color("c9ced6"), Art.INK, 2)
		Art.ctext(self, c + Vector2(26, -18), "ABCDEF"[i], 16, Art.CREAM)
	for k in 2:
		var lc := Vector2(r.end.x - 26, r.position.y + 36 + k * 66)
		var lit := steam() and k == 0
		Props.bulb(self, lc, 11, lit, Art.GOLD if k == 0 else Art.RED)
	if on("got_wrench") and not on("valves_free"):
		glint(r.position + Vector2(r.size.x - 10, 6))


func _heart() -> void:
	var c := Vector2(795, 250)
	var beat := 1.0 + (0.04 * maxf(0.0, sin(t * 6.0)) if on("heart_open") else 0.0)
	var pts := PackedVector2Array()
	for i in 48:
		var a := TAU * i / 48.0
		var x := 16.0 * pow(sin(a), 3)
		var y := -(13.0 * cos(a) - 5.0 * cos(2 * a) - 2.0 * cos(3 * a) - cos(4 * a))
		pts.append(c + Vector2(x, y) * 6.6 * beat)
	if on("heart_open"):
		Art.glow(self, c, 170, Color(1, 0.55, 0.3, 0.35))
	Art.poly(self, pts, Color("b07a3a"), Art.INK, 4)
	var inner := PackedVector2Array()
	for p in pts:
		inner.append(c + (p - c) * 0.86)
	Art.poly(self, inner, Color("8a5a2a"), Color("d9a45a"), 3)
	# the four rings
	var spin := t * 0.4 if on("heart_open") else 0.0
	for k in 4:
		var rad := 26.0 + k * 17.0
		Art.ring(self, c + Vector2(0, 4), rad, Color("e0b860"), 7)
		Art.ring(self, c + Vector2(0, 4), rad, Art.INK, 1.5)
		var a := spin * (1.0 + k * 0.3) + k * 1.3
		Art.disc(self, c + Vector2(0, 4) + Vector2(cos(a), sin(a)) * rad, 4.5, Art.GOLD, Art.INK, 1.5)
	Art.disc(self, c + Vector2(0, 4), 16, Color("ff8a4a") if on("heart_open") else Color("6a4a3a"), Art.INK, 3)
	if on("heart_open"):
		Art.glow(self, c + Vector2(0, 4), 30, Color(1, 0.7, 0.4, 0.8))
	elif steam():
		glint(c + Vector2(90, -90))
	# the pendulum below it
	var swing := sin(t * 2.4) * 0.35 if steam() else 0.0
	var top := c + Vector2(0, 118)
	var bob := top + Vector2(sin(swing), cos(swing)) * 70
	Art.line(self, top, bob, Art.INK, 4)
	Art.disc(self, bob, 15, Color("c9a24a"), Art.INK, 3)


func _boiler() -> void:
	var r := Rect2(934, 226, 92, 274)
	Art.shadow(self, Vector2(r.get_center().x, r.end.y + 2), 56, 8)
	Art.box(self, r, Color("8a4a2a"), 30, Art.INK, 3)
	for k in 4:
		Art.line(self, Vector2(r.position.x + 4, r.position.y + 50 + k * 54), Vector2(r.end.x - 4, r.position.y + 50 + k * 54), Color("6a3a1a"), 4)
	Props.gauge(self, Vector2(r.get_center().x, r.position.y + 60), 24, 0.75 if steam() else 0.05)
	var fire := Rect2(r.position.x + 22, r.end.y - 70, 48, 40)
	Art.box(self, fire, Color("2a1a14"), 8, Art.INK, 2)
	if steam():
		Art.glow(self, fire.get_center(), 40, Color(1, 0.5, 0.2, 0.6))
		Art.oval(self, fire.get_center() + Vector2(0, 6), 12, 14 + sin(t * 9.0) * 2.0, Art.ORANGE, Art.CLEAR, 0)
	# whistle on the pipe
	Art.box(self, Rect2(960, 80, 40, 60), Color("c9a24a"), 6, Art.INK, 3)
	Art.box(self, Rect2(966, 60, 28, 22), Color("b08a3a"), 4, Art.INK, 2)


func _hold() -> void:
	var r := Rect2(566, 526, 200, 92)
	Art.box(self, r, Color("3a3a40"), 8, Art.INK, 3)
	if on("soko_done"):
		Art.box(self, r.grow(-10), Color("1a1a20"), 6, Art.INK, 2)
		Art.box(self, Rect2(r.get_center() + Vector2(-34, -22), Vector2(68, 40)), Color("7a7a84"), 6, Art.INK, 3)
		Art.line(self, r.get_center() + Vector2(-34, -6), r.get_center() + Vector2(34, -6), Art.INK, 2)
		if not clues.has("note"):
			glint(r.get_center() + Vector2(40, -26))
		return
	for k in 2:
		var leaf := Rect2(r.position.x + 10 + k * 92, r.position.y + 10, 88, r.size.y - 20)
		Art.box(self, leaf, Color("5a5a64"), 4, Art.INK, 2)
		for j in 4:
			Art.line(self, leaf.position + Vector2(10, 14 + j * 16), leaf.position + Vector2(leaf.size.x - 10, 14 + j * 16), Color("4a4a54"), 3)
	if steam():
		Art.box(self, Rect2(r.get_center() + Vector2(-18, -8), Vector2(36, 16)), Art.GREEN, 4, Art.INK, 2)
		glint(r.position + Vector2(r.size.x - 8, 6))
	else:
		Art.box(self, Rect2(r.get_center() + Vector2(-18, -8), Vector2(36, 16)), Art.RED, 4, Art.INK, 2)


func _toolbox() -> void:
	var r := Rect2(404, 548, 116, 56)
	Art.shadow(self, Vector2(r.get_center().x, r.end.y + 2), 64, 7)
	Art.box(self, r, Color("c0392b"), 6, Art.INK, 3)
	Art.box(self, Rect2(r.position.x, r.position.y - 4, r.size.x, 16), Color("a02a20"), 4, Art.INK, 3)
	Art.arc(self, Vector2(r.get_center().x, r.position.y - 4), 22, PI, TAU, Art.INK, 5)
	if not on("got_wrench"):
		glint(r.position + Vector2(r.size.x - 6, -6))


static func _wrench(ci: CanvasItem, c: Vector2, s: float) -> void:
	Art.line(ci, c + Vector2(-22, 22) * s, c + Vector2(14, -14) * s, Art.INK, 12 * s)
	Art.line(ci, c + Vector2(-22, 22) * s, c + Vector2(14, -14) * s, Color("c9a24a"), 7 * s)
	Art.disc(ci, c + Vector2(18, -18) * s, 12 * s, Color("c9a24a"), Art.INK, 2)
	Art.box(ci, Rect2(c + Vector2(16, -30) * s, Vector2(10, 12) * s), Color("6e5233"), 2, Art.CLEAR, 0)


static func _spring(ci: CanvasItem, c: Vector2, s: float) -> void:
	var pts := PackedVector2Array()
	for i in 60:
		var a := i * 0.42
		pts.append(c + Vector2(cos(a), sin(a)) * (3.0 + i * 0.42) * s)
	Art.path(ci, pts, Art.INK, 6 * s)
	Art.path(ci, pts, Color("d9b45a"), 3.5 * s)


func draw_item(ci: CanvasItem, id: String, r: Rect2) -> void:
	var k := r.size.x / 70.0
	match id:
		"wrench":
			_wrench(ci, r.get_center(), 1.1 * k)
		"spring":
			_spring(ci, r.get_center(), 1.05 * k)


func draw_clue(ci: CanvasItem, id: String, r: Rect2) -> void:
	match id:
		"gears":
			var page := Rect2(r.position + Vector2(10, 0), Vector2(700, 396))
			Art.box(ci, page, Color("efe2c4"), 10, Art.INK, 3, 6)
			var origin := page.position + Vector2(66 - 138, 34 - 41)
			_clockwork(ci, origin, 1.0, 0.0, true)
			# turning arrows on every gear of the train; the 30-tooth gear stands still
			var dir := 1.0
			for g: Dictionary in GEARS:
				if not g.train:
					continue
				var c: Vector2 = origin + g.c
				var rad: float = g.teeth * GEAR_K + 10.0
				var a0 := -2.4 if dir > 0 else -1.2
				Art.arc(ci, c, rad, a0, a0 + 0.8, Color("2a7a4a"), 4)
				var tip_a := a0 + (0.8 if dir > 0 else 0.0)
				var tip := c + Vector2(cos(tip_a), sin(tip_a)) * rad
				Art.disc(ci, tip, 5, Color("2a7a4a"), Art.CLEAR, 0)
				dir = -dir
			Art.line(ci, Vector2(page.position.x + 30, page.end.y - 92), Vector2(page.end.x - 30, page.end.y - 92), Color("c9b48a"), 2)
			Art.para(ci, Rect2(page.position.x + 34, page.end.y - 80, page.size.x - 68, 70),
				"绿色箭头：蒸汽来了以后在转的齿轮。右上角 30 齿的那个，轴是断的，一直没动。", 22, Color("5a4a3a"))
		"note":
			var p := Rect2(r.position + Vector2(100, 10), Vector2(520, 376))
			Art.box(ci, p, Color("fff9e8"), 8, Art.INK, 3, 6)
			for k in 6:
				Art.line(ci, p.position + Vector2(30, 90 + k * 46), p.position + Vector2(p.size.x - 30, 90 + k * 46), Color("e0d6bd"), 2)
			draw_gear(ci, p.position + Vector2(p.size.x - 56, 56), 30, 12, 0.3, Color("d9643a"))
			Art.para(ci, Rect2(p.position + Vector2(40, 40), Vector2(p.size.x - 120, 300)),
				"小齿轮（12 齿）转了 12 圈。\n\n墙上其他转动的齿轮，\n各转了几圈？\n\n从左往右读出来，门就会开。", 28, Art.INK)
			Art.text(ci, p.position + Vector2(p.size.x - 110, p.size.y - 34), "——墨", 26, Color("7a6a8c"))
