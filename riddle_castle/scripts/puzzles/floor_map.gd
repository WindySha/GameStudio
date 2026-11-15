extends "res://scripts/puzzle_base.gd"
## The cabin floor seen from above: pry up the plank the treasure map leads to.
## The twist is the compass painted on the floor - its north points to the LEFT, so the
## map's "north / east / south / west" must be turned before counting planks. Reading
## the map the usual way (north at the top) ends on a plank with a crab under it.
## params: known (bool)       the treasure map was found, so its route is repeated here
##         pried (Array)      planks opened on an earlier visit
##         on_pry (Callable)  called with the list of opened planks to remember them
## actions: ["pry", index]    index = row * COLS + column

const COLS := 6
const ROWS := 5
const START := Vector2i(2, 3)
const STEPS := [["N", 2], ["E", 3], ["S", 1], ["W", 1]]
const DIR_NAMES := {"N": "北", "E": "东", "S": "南", "W": "西"}
## How the compass on this floor points, and how a map is normally read.
const FLOOR_DIRS := {"N": Vector2i(-1, 0), "E": Vector2i(0, -1), "S": Vector2i(1, 0), "W": Vector2i(0, 1)}
const MAP_DIRS := {"N": Vector2i(0, -1), "E": Vector2i(1, 0), "S": Vector2i(0, 1), "W": Vector2i(-1, 0)}
const SIDE_WORDS := {"N": "左", "E": "上", "S": "右", "W": "下"}
const CELL := Vector2(86, 76)
const ORIGIN := Vector2(36, 120)

var opened: Array = []
var misses := 0
var known := false
var _on_pry: Callable


func setup() -> void:
	known = bool(params.get("known", false))
	_on_pry = params.get("on_pry", Callable())
	for v in params.get("pried", []):
		opened.append(int(v))
	title = "撬开藏宝的木板"
	help = "从木桶那一格出发，照着藏宝图数格子，再点木板把它撬开"
	size_px = Vector2(1040, 560)


func auto_steps() -> Array:
	return [["pry", target()]]


## The squares walked through when the steps are read with the given directions
## (empty when the walk leaves the floor).
static func walk(dirs: Dictionary) -> Array:
	var cells: Array = [START]
	var at := START
	for step in STEPS:
		var d: Vector2i = dirs[step[0]]
		for i in int(step[1]):
			at += d
			if at.x < 0 or at.x >= COLS or at.y < 0 or at.y >= ROWS:
				return []
			cells.append(at)
	return cells


static func index_of(cell: Vector2i) -> int:
	return cell.y * COLS + cell.x


static func _end_of(dirs: Dictionary) -> int:
	var path := walk(dirs)
	if path.is_empty():
		return -1
	var last: Vector2i = path[path.size() - 1]
	return index_of(last)


## The plank with the key: the map read with the floor's own compass.
static func target() -> int:
	return _end_of(FLOOR_DIRS)


## The plank reached by reading the map with north at the top (a crab lives there).
static func trap() -> int:
	return _end_of(MAP_DIRS)


## The map's route as short sentences, e.g. "向北走 2 格".
static func route_lines() -> Array:
	var lines: Array = []
	for step in STEPS:
		lines.append("向%s走 %d 格" % [DIR_NAMES[step[0]], int(step[1])])
	return lines


## The route in plain left/up/right/down words, for the last hint.
static func answer_text() -> String:
	var parts: Array = []
	for step in STEPS:
		parts.append("往%s %d 格" % [SIDE_WORDS[step[0]], int(step[1])])
	return "，".join(PackedStringArray(parts))


func act(action: Variant) -> void:
	var index: int = action[1]
	if index == index_of(START):
		Audio.sfx("wrong")
		say("木桶压在这块木板上，撬不动。要从这里出发去数格子。", "think")
		return
	if opened.has(index):
		say("这块木板已经撬开过了。")
		return
	opened.append(index)
	if index == target():
		Audio.sfx("open")
		finish()
		return
	misses += 1
	if _on_pry.is_valid():
		_on_pry.call(opened.duplicate())
	if index == trap():
		Audio.sfx("pop")
		wrong("哎呀，钻出一只小螃蟹！你是不是把“北”当成上面了？看看地板上的指南针。")
	elif not known:
		wrong("下面是空的。先找到藏宝图，再照着图来撬吧。")
	elif misses % 3 == 0:
		wrong("别乱撬！照着藏宝图，从木桶出发，一步一步数格子。")
	else:
		wrong("这块木板下面是空的。")


func _cell_rect(index: int) -> Rect2:
	return Rect2(ORIGIN + Vector2((index % COLS) * CELL.x, (index / COLS) * CELL.y), CELL)


func paint(ci: Control) -> void:
	var board_rect := Rect2(ORIGIN - Vector2(8, 8), Vector2(COLS * CELL.x + 16, ROWS * CELL.y + 16))
	Art.box(ci, board_rect, Color("5e3819"), 12, Art.INK, 3)
	var start_index := index_of(START)
	for index in COLS * ROWS:
		var cell := _cell_rect(index).grow(-3)
		var c := cell.get_center()
		zone(cell, ["pry", index])
		if opened.has(index):
			Art.box(ci, cell, Color("2e1c10"), 6, Art.INK, 2.5)
			Art.box(ci, cell.grow(-7), Color("4a3020"), 4)
			if index == target():
				Art.glow(ci, c, 60, Color(Art.GOLD, 0.9))
				ci.draw_set_transform(c, -0.5, Vector2.ONE)
				Art.key(ci, Vector2(4, 0), 0.8, Color("c9ced6"))
				ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			elif index == trap():
				draw_crab(ci, c + Vector2(0, 4 + sin(t * 9.0) * 1.5), 1.0)
			else:
				Art.ctext(ci, c, "空", 28, Color(1, 1, 1, 0.45))
			continue
		var shade := Art.rnd(index * 13 + 5)
		Art.box(ci, cell, Color("c08a4e").lightened(0.1 * shade).darkened(0.08 * (1.0 - shade)), 6, Art.INK, 2.5)
		for g in 2:
			var gy := cell.position.y + 22 + g * 26 + Art.rnd(index * 7 + g) * 8.0
			var gx := cell.position.x + 10 + Art.rnd(index * 3 + g * 11) * 26.0
			Art.line(ci, Vector2(gx, gy), Vector2(gx + 22 + Art.rnd(index + g) * 16.0, gy), Color("9a6a36"), 2)
		for n in 4:
			Art.disc(ci, Vector2(cell.position.x + (9 if n % 2 == 0 else cell.size.x - 9), cell.position.y + (9 if n < 2 else cell.size.y - 9)),
				2.6, Color("5e3819"), Art.CLEAR, 0)
		if index == start_index:
			draw_barrel_top(ci, c, 27)
	Art.text(ci, Vector2(ORIGIN.x, 532), "圆圆的是木桶，从它那一格出发。", 24, Color("7a6a8c"))

	# the compass painted on the floor
	var cc := Vector2(800, 288)
	Art.ctext(ci, Vector2(cc.x, 126), "地板上画着一个指南针", 24, Color("7a6a8c"))
	draw_compass(ci, cc, 86)

	# the route from the treasure map
	var area := Rect2(590, 432, 422, 112)
	if not known:
		Art.box(ci, area, Color("fff9e8"), 12, Art.INK, 3)
		Art.para(ci, area.grow(-14), "该撬哪一块呢？先找到藏宝图，再照着图来撬。", 24, Color("7a6a8c"), Art.L, true)
		return
	Art.text(ci, Vector2(area.position.x, area.position.y + 14), "藏宝图：从木桶出发", 24, Color("7a6a8c"))
	for i in STEPS.size():
		var chip := Rect2(area.position.x + i * 107, area.position.y + 42, 92, 54)
		Art.box(ci, chip, Color("f3e3b6"), 12, Art.INK, 3)
		Art.ctext(ci, chip.get_center(), "%s %d 格" % [DIR_NAMES[STEPS[i][0]], int(STEPS[i][1])], 24)
		if i > 0:
			Art.arrow(ci, Vector2(chip.position.x - 14, chip.get_center().y), Vector2(chip.position.x - 1, chip.get_center().y), Art.INK, 3, 9)


## Compass rose whose north points LEFT. sy < 1 squashes it (painted on a floor seen
## from the side); painted = pale paint instead of a solid dial.
static func draw_compass(ci: CanvasItem, c: Vector2, radius: float, sy := 1.0, letter := 36, painted := false) -> void:
	var cream := Color("f6e7bd", 0.85) if painted else Art.CREAM
	var line_col := Color("5e3819", 0.8) if painted else Art.INK
	var ring := Art.oval_pts(c, radius, radius * sy, 40)
	if painted:
		ring.append(ring[0])
		Art.path(ci, ring, cream, 4)
	else:
		Art.poly(ci, ring, cream, Art.INK, 3)
		Art.poly(ci, Art.oval_pts(c, radius * 0.8, radius * 0.8 * sy, 40), Color("fbeccb"), Color(Art.INK, 0.35), 2)
	for i in 4:
		var a := PI / 4 + i * PI / 2
		var tip := c + Vector2(cos(a), sin(a) * sy) * radius * 0.52
		var off := Vector2(cos(a + PI / 2), sin(a + PI / 2) * sy) * radius * 0.11
		Art.poly(ci, PackedVector2Array([c + off, tip, c - off]), Color(cream, 0.6) if painted else Color("c9b28a"), line_col, 2)
	var dirs := [Vector2(-1, 0), Vector2(0, -1), Vector2(1, 0), Vector2(0, 1)]
	var names := ["北", "东", "南", "西"]
	var reach := Vector2(radius + letter * 0.78, radius * sy + letter * 0.72)
	for i in 4:
		var d: Vector2 = dirs[i]
		var tip2 := c + Vector2(d.x, d.y * sy) * radius * 0.92
		var off2 := Vector2(-d.y, d.x * sy) * radius * 0.16
		var fill := Art.RED if i == 0 else (Color(cream, 0.9) if painted else Color("4a5a78"))
		Art.poly(ci, PackedVector2Array([c + off2, tip2, c - off2]), fill, line_col, 2.5)
		var word: String = names[i]
		if painted:
			Art.ctext(ci, c + Vector2(d.x * reach.x, d.y * reach.y), word, letter, Art.RED.lightened(0.25) if i == 0 else Color("fff4dc"), Color("5e3819", 0.85), 6)
		else:
			Art.ctext(ci, c + Vector2(d.x * reach.x, d.y * reach.y), word, letter, Art.RED.darkened(0.1) if i == 0 else Art.INK)
	Art.oval(ci, c, radius * 0.1, radius * 0.1 * sy, Art.GOLD, line_col, 2)


## A barrel seen from above.
static func draw_barrel_top(ci: CanvasItem, c: Vector2, radius: float) -> void:
	Art.disc(ci, c, radius, Color("8a5529"), Art.INK, 3)
	Art.disc(ci, c, radius * 0.78, Color("b9783f"), Color("5e3819"), 2.5)
	for i in 3:
		var x := c.x + (i - 1) * radius * 0.42
		var half := sqrt(maxf(0.0, pow(radius * 0.76, 2.0) - pow(x - c.x, 2.0)))
		Art.line(ci, Vector2(x, c.y - half), Vector2(x, c.y + half), Color("8a5529"), 2)
	Art.disc(ci, c + Vector2(radius * 0.3, -radius * 0.25), radius * 0.13, Color("3a2415"), Art.CLEAR, 0)


## A small red crab, about 60 px wide at s = 1.
static func draw_crab(ci: CanvasItem, c: Vector2, s: float) -> void:
	var shell := Color("ef5b5b")
	for n in 2:
		var side := -1.0 if n == 0 else 1.0
		for j in 3:
			Art.line(ci, c + Vector2(side * 14, 4 + j * 5) * s, c + Vector2(side * 27, 10 + j * 6) * s, Art.INK, 3.0 * s)
		Art.line(ci, c + Vector2(side * 16, -6) * s, c + Vector2(side * 25, -16) * s, Art.INK, 4.0 * s)
		Art.disc(ci, c + Vector2(side * 27, -19) * s, 8 * s, shell, Art.INK, 2.5 * s)
		Art.line(ci, c + Vector2(side * 7, -10) * s, c + Vector2(side * 8, -20) * s, Art.INK, 2.5 * s)
		Art.disc(ci, c + Vector2(side * 8, -22) * s, 4.2 * s, Art.WHITE, Art.INK, 2.0 * s)
		Art.disc(ci, c + Vector2(side * 8, -22) * s, 1.8 * s, Art.INK, Art.CLEAR, 0)
	Art.oval(ci, c, 20 * s, 14 * s, shell, Art.INK, 2.5 * s)
	Art.arc(ci, c + Vector2(0, 1) * s, 7 * s, 0.3, PI - 0.3, Art.INK, 2.0 * s)


static func selftest() -> Array:
	var errors: Array = []
	var right := walk(FLOOR_DIRS)
	var naive := walk(MAP_DIRS)
	if right.is_empty():
		errors.append("the real route leaves the floor")
	if naive.is_empty():
		errors.append("the north-is-up route leaves the floor")
	if errors.is_empty():
		if target() == trap():
			errors.append("both readings of the map end on the same plank")
		if target() == index_of(START) or trap() == index_of(START):
			errors.append("a route ends on the barrel")
		if target() < 0 or target() >= COLS * ROWS:
			errors.append("target is off the grid")
	# north on the left means: east up, south right, west down (a quarter turn)
	for key in ["N", "E", "S", "W"]:
		var m: Vector2i = MAP_DIRS[key]
		var f: Vector2i = FLOOR_DIRS[key]
		if f != Vector2i(m.y, -m.x):
			errors.append("FLOOR_DIRS[%s] is not MAP_DIRS turned a quarter left" % key)
	if STEPS.size() != 4:
		errors.append("the map should have 4 steps")
	return errors
