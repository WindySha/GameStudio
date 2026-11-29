extends "res://scripts/room_kit.gd"
## Room 28 - the star-map hall (chapter five: grown-ups).
## Statue -> brush -> dust off the stone tablet -> nonogram 10 x 10: a constellation. But the
## master took the rubbing from the BACK of the tablet, so it is mirrored.
## Star panel (lights-out 5 x 5 where a tap switches the four DIAGONAL neighbours) -> the dome
## lights up: the star map, with magnitudes beside every star (smaller = brighter) and a comet.
## Astrolabe: find the constellation that is the rubbing's mirror image, read its magnitudes
## from the brightest star along the lines: 2-5-3-4 (the unmirrored twin is a trap) -> key.
## Key opens the glass over the six-tower model -> skyscrapers 6 x 6 (9 clues, empty grid).
## Star gate (no hint on it): the comet crosses sectors F1, D2, C4, A5 in that order; the towers
## standing there are 4, 2, 3, 6 high -> 4236.

const Nonogram = preload("res://scripts/puzzles/nonogram.gd")
const Lights = preload("res://scripts/puzzles/lights.gd")
const Latin = preload("res://scripts/puzzles/latin.gd")

const NONOGRAM := {"title": "石板上的格子", "color": Color("2a3a6a"),
	"help": "数字是每一行、每一列里连着涂黑的格子数。全部对上，石板上的图案就出来了",
	"reveal": "图案出来了：四颗星连成的星座。石板角落还刻着一行小字……",
	"rows": [".#########", ".##.....##", "..#.....#.", "..#.....#.", "..#.....#.",
		"...#....#.", "...##...#.", "...##...#.", "........##", "........##"]}
## The four stars of the rubbing (centres in the 10 x 10 grid), in line order.
const RUBBING_STARS := [Vector2(4, 7), Vector2(2, 1), Vector2(9, 1), Vector2(9, 9)]
const LIGHTS := {"n": 5, "shape": "x", "presses": [0, 3, 6, 8, 12, 13, 14, 15, 21], "title": "星辰阵",
	"color": Color("bfe3ff"), "help": "点一颗星，它和斜对角的四颗星都会变：亮的变暗，暗的变亮。让二十五颗星全部亮起来"}
## Constellations on the star map: box origin in sector units, stars in the same 0-10 grid as
## the rubbing, magnitudes in line order. "mirror" is the rubbing seen from the front.
const CONSTELLATIONS := [
	{"name": "mirror", "at": Vector2(3.9, 3.3), "stars": [Vector2(6, 7), Vector2(8, 1), Vector2(1, 1), Vector2(1, 9)], "mags": [2, 5, 3, 4]},
	{"name": "twin", "at": Vector2(0.25, 0.25), "stars": [Vector2(4, 7), Vector2(2, 1), Vector2(9, 1), Vector2(9, 9)], "mags": [4, 2, 6, 3]},
	{"name": "kite", "at": Vector2(4.2, 1.55), "stars": [Vector2(1, 5), Vector2(5, 1), Vector2(9, 4), Vector2(5, 9), Vector2(1, 5)], "mags": [3, 6, 1, 5, 3]},
	{"name": "ladle", "at": Vector2(0.35, 2.35), "stars": [Vector2(1, 2), Vector2(4, 4), Vector2(7, 3), Vector2(9, 7)], "mags": [5, 1, 4, 6]},
]
const ASTROLABE_CODE := [2, 5, 3, 4]
const SKY := {"n": 6, "variant": "skyscraper", "title": "六塔模型", "givens": "....................................",
	"solution": "362154156243541362423516635421214635",
	"help": "每行每列各有高 1-6 的塔一座。边上的数字：从那一边看过去，能看到几座塔",
	"sky": {"top": [0, 0, 2, 5, 0, 2], "bottom": [0, 5, 0, 0, 2, 0], "left": [0, 0, 0, 0, 0, 3], "right": [3, 3, 0, 0, 5, 0]}}
## The comet's path: sectors as [column 0-5 (A-F), row 0-5 (1-6)], in flight order.
const COMET := [Vector2i(5, 0), Vector2i(3, 1), Vector2i(2, 3), Vector2i(0, 4)]
const DOOR_CODE := [4, 2, 3, 6]
const COLS := "ABCDEF"


func room_items() -> Dictionary:
	return {
		"brush": {"name": "毛刷", "desc": "一把软软的鬃毛刷，扫灰正好。"},
		"key": {"name": "铜钥匙", "desc": "星盘里掉出来的小钥匙，柄上刻着六座塔。"},
	}


func room_clues() -> Dictionary:
	return {"rubbing": "石板拓片", "starmap": "穹顶星图", "towers": "六塔模型"}


func intro() -> String:
	return "星图大殿：穹顶上画着整片星空，可现在黑漆漆的。墨先生留了话：“星星只给认真看的人指路。”"


func setup() -> void:
	animated = true
	add_spot("statue", Rect2(130, 210, 120, 300))
	add_spot("tablet", Rect2(262, 100, 150, 200))
	add_spot("panel", Rect2(270, 322, 140, 180))
	add_spot("dome", Rect2(432, 26, 416, 268))
	add_spot("model", Rect2(510, 352, 260, 180))
	add_spot("telescope", Rect2(874, 96, 150, 190))
	add_spot("astrolabe", Rect2(872, 300, 150, 200))
	add_spot("meteor", Rect2(300, 540, 150, 80))
	add_spot("door", Rect2(1050, 160, 120, 340))


func on_tap(id: String) -> void:
	match id:
		"statue":
			if not on("got_brush"):
				turn_on("got_brush")
				give("brush")
				say("天文学家的雕像一手指着星空，一手握着一把【毛刷】。借来用用！", "happy")
			else:
				say("雕像的手指着穹顶。看来天文学家最关心的，还是头顶的星星。")
		"tablet":
			if not on("clean"):
				say("墙上嵌着一块石板，落满了厚厚的灰，什么也看不清。", "think")
			elif on("nono_done"):
				show_clue("rubbing")
			else:
				open_puzzle("res://scripts/puzzles/nonogram.gd", NONOGRAM, func() -> void:
					turn_on("nono_done")
					_note("rubbing")
					say("石板角落刻着：“此图拓自石碑背面。——墨”。拓片已经记进线索本了。", "wow"))
		"panel":
			if on("lit"):
				say("二十五颗星全亮着，穹顶的星图也亮了。")
			else:
				open_puzzle("res://scripts/puzzles/lights.gd", LIGHTS, func() -> void:
					turn_on("lit")
					sfx("bell", 1.2)
					say("星辰阵全亮了！穹顶上一颗接一颗地亮起了星星——快看星图！", "wow"))
		"dome":
			if on("lit"):
				show_clue("starmap")
			else:
				say("穹顶黑漆漆的，只隐约看到一些刻线。下面那个镶着星星的石台，也许能把它点亮？", "think")
		"astrolabe":
			if on("astro_open"):
				say("星盘已经打开了，指针停在最亮的那颗星上。")
			else:
				lock(ASTROLABE_CODE, "铜星盘", func() -> void:
					turn_on("astro_open")
					sfx("open")
					give("key")
					say("星盘咔哒一声转开了，掉出一把【铜钥匙】！", "happy"),
					"星盘边缘刻着：“从最亮的星出发，沿线而读。”", _star_label)
		"model":
			if on("sky_done"):
				show_clue("towers")
			elif not on("glass_open"):
				say("玻璃罩下面是一块六乘六的底座，四周刻着数字。罩子上有个小锁孔。", "think")
			else:
				open_puzzle("res://scripts/puzzles/latin.gd", SKY, func() -> void:
					turn_on("sky_done")
					_note("towers")
					say("六六三十六座塔全部立好了！底座的边上刻着 A 到 F 和 1 到 6。我把它记进线索本了。", "happy"))
		"telescope":
			say("望远镜对着穹顶。看了半天，只看到一只飞蛾……")
		"meteor":
			say("一块陨石，摸起来冰冰凉凉。它从那么远的地方来，一定也认识很多星星。")
		"door":
			if on("door_open"):
				return
			if not clues.has("starmap"):
				say("星门上有四个转轮，转轮上刻着星星，别的什么也没写。", "think")
			lock(DOOR_CODE, "星门", _open_door, "星门上什么提示也没有", _star_label)


func _open_door() -> void:
	turn_on("door_open")
	sfx("unlock")
	say("星门缓缓打开，一道星光照了进来。墨先生的声音在大殿里回响：“你看星星，比我还仔细。”", "happy")
	escape()


func _note(id: String) -> void:
	if not clues.has(id):
		clues.append(id)
		changed()


func _star_label(ci: CanvasItem, index: int, c: Vector2) -> void:
	Art.disc(ci, c, 22, Color("2a3a6a"), Art.INK, 3)
	Art.star(ci, c, 11, Color("ffe7a0"), Art.INK, 2)



func on_use(item: String, id: String) -> bool:
	if item == "brush" and id == "tablet":
		drop("brush")
		turn_on("clean")
		sfx("page")
		say("刷刷刷……灰扫掉了！石板上是一张十乘十的空格子，四周刻满了数字。点一下试试。", "happy")
		return true
	if item == "key" and id == "model":
		drop("key")
		turn_on("glass_open")
		sfx("unlock")
		say("玻璃罩打开了。底座上空空的，六座一排的塔楼要你自己摆上去。", "happy")
		return true
	return false


func hints() -> Array:
	return [
		{"done": on("got_brush"), "spot": "statue", "tips": [
			"天文学家的雕像手里好像握着什么东西。", "点一下雕像，把毛刷拿下来。"]},
		{"done": on("clean"), "spot": "tablet", "tips": [
			"墙上的石板落满了灰。用毛刷扫一扫：先点右边格子里的毛刷，再点石板。"]},
		{"done": on("nono_done"), "spot": "tablet", "puzzle": "nonogram", "auto": true, "tips": [
			"先找最长的那几行、那几列：第一行要涂 9 格，十格里只能空一格，左边留不留空？看看第一列的数字。",
			"右边两列都很满：第 9 列是 2 和 7 和 2……先把能确定的格子涂上，确定是空的格子打叉，一行一列地推下去。",
			"图案是四颗星连成的线：左下方一颗，往左上连到左上角，横着连到右上角，再一直往下连到右下角。"]},
		{"done": on("lit"), "spot": "panel", "puzzle": "lights", "auto": true, "tips": [
			"点开镶着星星的石台。注意：点一颗星，变的是它自己和斜对角的四颗，上下左右的不变！",
			"像棋盘一样把星分成黑白两种格子：点白格只会影响白格，点黑格只影响黑格。两种格子可以分开来解。",
			"依次点：第 1 行第 1、4 颗，第 2 行第 2、4 颗，第 3 行第 3、4、5 颗，第 4 行第 1 颗，第 5 行第 2 颗。"]},
		{"done": clues.has("starmap"), "spot": "dome", "tips": ["穹顶亮了，点一下看看上面的星图。"]},
		{"done": on("astro_open"), "spot": "astrolabe", "puzzle": "code_lock", "auto": true, "tips": [
			"星盘要四个数字。拓片上的星座，星图上能找到吗？别忘了石板角落那句话：拓片是从石碑“背面”拓下来的。",
			"从背面拓，左右就反了：要找的是拓片的镜像。和拓片一模一样的那个是陷阱！星等数字越小越亮，从最亮的星出发，沿着连线读。",
			"镜像的那个星座在星图的右下方，从星等 2 出发沿线读：2、5、3、4。"]},
		{"done": on("glass_open"), "spot": "model", "tips": [
			"玻璃罩上有个锁孔：先点右边格子里的铜钥匙，再点塔楼模型。"]},
		{"done": on("sky_done"), "spot": "model", "puzzle": "latin", "auto": true, "tips": [
			"每行每列都有高 1 到 6 的塔各一座。边上的数字是从那一边看过去能看到几座：高塔会挡住后面所有矮的塔。",
			"能看到 5 座，说明那一排几乎是从矮到高排的：6 一定在最远的一头或倒数第二个。先用几个 5 定下几座 6 高的塔，再看 2 和 3。",
			"答案（从上往下每行）：362154、156243、541362、423516、635421、214635。"]},
		{"done": on("door_open"), "spot": "door", "puzzle": "code_lock", "auto": true, "tips": [
			"星门什么也没写。想想星图上的那颗彗星：它一路划过了哪些星区？",
			"星图和塔楼模型一样，都分成 A 到 F 列、1 到 6 行。顺着彗星飞的方向，看它经过的四个星区里，塔有多高。",
			"彗星依次经过 F1、D2、C4、A5，那里的塔高是 4、2、3、6。密码 4236。"]},
	]


func walkthrough() -> Array:
	return [
		["tap", "statue"], ["tap", "door"], ["close"], ["use", "brush", "tablet"], ["tap", "tablet"], ["solve"],
		["tap", "panel"], ["solve"], ["tap", "dome"], ["tap", "astrolabe"], ["solve"],
		["use", "key", "model"], ["tap", "model"], ["solve"], ["tap", "door"], ["solve"],
	]


## The astrolabe code comes from the mirrored constellation, the twin really is the unmirrored
## rubbing, the door code from the comet's sectors in the solved tower grid.
static func selftest() -> Array:
	var errors: Array = []
	for line in Nonogram.check_params(NONOGRAM):
		errors.append("room28 nonogram: " + line)
	for line in Lights.check_params(LIGHTS):
		errors.append("room28 lights: " + line)
	for line in Latin.check_params(SKY):
		errors.append("room28 towers: " + line)
	# the rubbing's stars are where the picture's 2 x 2 blocks are
	var rows: Array = NONOGRAM.rows
	for s: Vector2 in RUBBING_STARS:
		for d: Vector2 in [Vector2(-1, -1), Vector2(0, -1), Vector2(-1, 0), Vector2(0, 0)]:
			var p := s + d
			if str(rows[int(p.y)])[int(p.x)] != "#":
				errors.append("room28: rubbing star %s is not drawn in the nonogram" % str(s))
	var mirror: Dictionary = CONSTELLATIONS[0]
	var twin: Dictionary = CONSTELLATIONS[1]
	for i in RUBBING_STARS.size():
		if twin.stars[i] != RUBBING_STARS[i]:
			errors.append("room28: the twin is not the rubbing itself")
		if mirror.stars[i] != Vector2(10 - RUBBING_STARS[i].x, RUBBING_STARS[i].y):
			errors.append("room28: the answer constellation is not the rubbing's mirror image")
	# read from the brightest (smallest magnitude) star, which must be an end of the line
	var mags: Array = mirror.mags
	var lo: int = mags.min()
	var read: Array = []
	if mags[0] == lo and mags.count(lo) == 1:
		read = mags.duplicate()
	elif mags[mags.size() - 1] == lo and mags.count(lo) == 1:
		read = mags.duplicate()
		read.reverse()
	else:
		errors.append("room28: the brightest star of the answer is not at an end")
	if read != ASTROLABE_CODE:
		errors.append("room28: reading the mirror constellation gives %s, the astrolabe wants %s" % [str(read), str(ASTROLABE_CODE)])
	# the comet's sectors in the solved towers
	var sol: String = SKY.solution
	var door: Array = []
	for c: Vector2i in COMET:
		door.append(int(sol[c.y * 6 + c.x]))
	if door != DOOR_CODE:
		errors.append("room28: the comet reads %s in the towers, the door wants %s" % [str(door), str(DOOR_CODE)])
	if Lights.start_state(5, LIGHTS.presses, "x").count(false) < 6:
		errors.append("room28: too few dark stars on the panel")
	return errors


# ------------------------------------------------------------------- drawing

func draw_room() -> void:
	backdrop("night", Color("232a5e"), "stone", Color("3b3f5e"), 500.0, 28)
	_pillar(Rect2(118, 30, 0, 0))
	_dome()
	_tablet()
	_statue()
	_panel()
	_model()
	_telescope()
	_astrolabe()
	_meteor()
	Props.door(self, Rect2(1066, 176, 96, 316), on("door_open"), Color("3d4f8f"), "arch")
	if not on("door_open"):
		for i in 4:
			Art.star(self, Vector2(1090 + (i % 2) * 48, 270 + (i / 2) * 60), 9, Color("ffe7a0"), Art.INK, 2)


func _pillar(_r: Rect2) -> void:
	for x in [-60.0, 1290.0]:
		Art.box(self, Rect2(x, 20, 70, 480), Color("4a5080"), 6, Art.INK, 3)
		for k in 4:
			Art.line(self, Vector2(x + 14 + k * 14, 40), Vector2(x + 14 + k * 14, 480), Color("3a406a"), 3)


func _dome() -> void:
	var r := Rect2(440, 34, 400, 252)
	Art.box(self, r.grow(10), Color("8a7a4a"), 30, Art.INK, 4)
	draw_star_map(self, r, on("lit"), t, false)


func _tablet() -> void:
	var r := Rect2(270, 108, 134, 184)
	Art.box(self, r, Color("8c8676"), 8, Art.INK, 3)
	var inner := r.grow(-12)
	if not on("clean"):
		draw_rect(inner, Color("a39c88"))
		for i in 14:
			var p := inner.position + Vector2(Art.rnd(i * 3 + 7) * inner.size.x, Art.rnd(i * 5 + 1) * inner.size.y)
			Art.oval(self, p, 8 + Art.rnd(i) * 10, 4, Color("b8b19c"), Art.CLEAR, 0)
		return
	draw_rect(inner, Color("6e6a5e"))
	var cell := inner.size.x / 10.0
	var rows: Array = NONOGRAM.rows
	for y in 10:
		for x in 10:
			var cr := Rect2(inner.position + Vector2(x * cell, 14 + y * cell), Vector2(cell, cell))
			if on("nono_done") and str(rows[y])[x] == "#":
				draw_rect(cr.grow(-1), Color("dfe7ff"))
			else:
				draw_rect(cr, Color("5a574e"), false, 1.0)
	if not on("nono_done"):
		glint(r.position + Vector2(124, 10))


func _statue() -> void:
	Props.pedestal(self, Rect2(146, 420, 90, 84), Color("8e88a8"))
	var c := Vector2(191, 330)
	var stone := Color("b4aec8")
	Art.poly(self, PackedVector2Array([c + Vector2(-34, 90), c + Vector2(-26, -10), c + Vector2(26, -10), c + Vector2(34, 90)]), stone, Art.INK, 3)
	Art.disc(self, c + Vector2(0, -34), 26, stone, Art.INK, 3)
	Art.poly(self, PackedVector2Array([c + Vector2(-30, -48), c + Vector2(0, -92), c + Vector2(30, -48)]), Color("7c76a0"), Art.INK, 3)
	Art.star(self, c + Vector2(0, -70), 7, Color("ffe7a0"), Art.INK, 1.5)
	# arm pointing up at the dome
	Art.line(self, c + Vector2(20, 0), c + Vector2(56, -76), Art.INK, 14)
	Art.line(self, c + Vector2(20, 0), c + Vector2(56, -76), stone, 9)
	# the other hand holds the brush
	Art.line(self, c + Vector2(-20, 4), c + Vector2(-40, 50), Art.INK, 13)
	Art.line(self, c + Vector2(-20, 4), c + Vector2(-40, 50), stone, 8)
	if not on("got_brush"):
		_brush(self, c + Vector2(-42, 64), 0.8)
		glint(c + Vector2(-20, 52))


func _panel() -> void:
	Props.pedestal(self, Rect2(282, 400, 116, 100), Color("6e6a8e"))
	var top := Rect2(276, 330, 128, 74)
	Art.box(self, top, Color("2a2f58"), 10, Art.INK, 3)
	var lit := Lights.start_state(5, LIGHTS.presses, "x") if not on("lit") else []
	for i in 25:
		var p := top.position + Vector2(18 + (i % 5) * 23, 12 + (i / 5) * 12.5)
		var on_now: bool = on("lit") or bool(lit[i])
		if on_now:
			Art.glow(self, p, 10, Color(0.75, 0.88, 1.0, 0.6))
		Art.star(self, p, 5, Color("e8f3ff") if on_now else Color("4a4f7a"), Art.INK, 1)
	if not on("lit"):
		glint(top.position + Vector2(120, 2))


func _model() -> void:
	Props.table(self, Rect2(500, 470, 280, 66), Color("6a4a3a"))
	# the board, seen at a slant: row 0 at the back, row 5 at the front
	var front := Vector2(548, 466)
	var cw := 30.0
	var depth := 8.0
	var skew := 5.0
	var corners := PackedVector2Array([front + Vector2(skew * 6, -depth * 6), front + Vector2(skew * 6 + cw * 6, -depth * 6),
		front + Vector2(cw * 6, 0), front])
	Art.poly(self, corners, Color("8a7a5a"), Art.INK, 3)
	Art.box(self, Rect2(front.x - 2, front.y, cw * 6 + 4, 10), Color("6a5a3a"), 2, Art.INK, 2)
	if on("sky_done"):
		var sol: String = SKY.solution
		for row in 6:
			for col in 6:
				var h := float(int(sol[row * 6 + col]))
				var back := 5 - row
				var base := front + Vector2(skew * back + col * cw + 4, -depth * back - 2)
				var face := Rect2(base + Vector2(0, -h * 9.0), Vector2(cw - 8, h * 9.0))
				var col_c := Color("c9d4ff").darkened(0.05 * (6.0 - h))
				Art.poly(self, PackedVector2Array([face.position, face.position + Vector2(skew * 0.8, -depth * 0.8),
					face.position + Vector2(face.size.x + skew * 0.8, -depth * 0.8), Vector2(face.end.x, face.position.y)]), col_c.lightened(0.3), Art.INK, 1.5)
				Art.box(self, face, col_c, 1, Art.INK, 1.5)
	# glass cover
	var dome := PackedVector2Array()
	for i in 21:
		var a := PI + PI * i / 20.0
		dome.append(Vector2(640, 476) + Vector2(cos(a) * 112, sin(a) * 104))
	if not on("glass_open"):
		draw_colored_polygon(dome, Color(0.8, 0.9, 1.0, 0.18))
		Art.path(self, dome, Color(1, 1, 1, 0.75), 3)
		Art.arc(self, Vector2(640, 476), 90, PI * 1.15, PI * 1.35, Color(1, 1, 1, 0.8), 4)
		Art.disc(self, Vector2(640, 378), 6, Art.GOLD, Art.INK, 2)
	elif not on("sky_done"):
		glint(Vector2(744, 410))


func _telescope() -> void:
	var p := Vector2(950, 280)
	for leg in [-30, 0, 30]:
		Art.line(self, p, p + Vector2(leg, 34), Art.INK, 4)
	draw_set_transform(p + Vector2(0, -6), -0.75, Vector2.ONE)
	Art.box(self, Rect2(-20, -16, 130, 32), Color("b08a3a"), 10, Art.INK, 3)
	Art.box(self, Rect2(96, -20, 26, 40), Color("8a6a2a"), 6, Art.INK, 3)
	Art.box(self, Rect2(-40, -10, 24, 20), Color("8a6a2a"), 5, Art.INK, 3)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _astrolabe() -> void:
	Props.table(self, Rect2(882, 430, 130, 70), Color("5a3a2a"))
	var c := Vector2(947, 368)
	Art.disc(self, c, 58, Color("c9a24a"), Art.INK, 4)
	Art.disc(self, c, 46, Color("e2c06a"), Art.INK, 2)
	for i in 24:
		var a := TAU * i / 24.0
		Art.line(self, c + Vector2(cos(a), sin(a)) * 40, c + Vector2(cos(a), sin(a)) * 46, Art.INK, 2)
	var spin := 0.0 if on("astro_open") else sin(t * 0.6) * 0.15
	for i in 4:
		var a2 := spin + TAU * i / 4.0 + 0.4
		Art.line(self, c, c + Vector2(cos(a2), sin(a2)) * 36, Color("8a6a2a"), 3)
		Art.star(self, c + Vector2(cos(a2), sin(a2)) * 30, 5, Color("ffe7a0"), Art.INK, 1)
	Art.disc(self, c, 7, Color("8a6a2a"), Art.INK, 2)
	Art.box(self, Rect2(c.x - 8, c.y - 74, 16, 18), Color("c9a24a"), 4, Art.INK, 2)
	if on("astro_open"):
		Art.arc(self, c, 60, -0.4, 0.9, Color("fff2b8"), 4)


func _meteor() -> void:
	var c := Vector2(374, 586)
	Art.shadow(self, c + Vector2(0, 18), 54, 9)
	Art.poly(self, PackedVector2Array([c + Vector2(-50, 10), c + Vector2(-34, -20), c + Vector2(6, -28), c + Vector2(46, -8), c + Vector2(52, 16), c + Vector2(10, 24), c + Vector2(-30, 22)]), Color("4a4458"), Art.INK, 3)
	for p in [Vector2(-20, -6), Vector2(14, -12), Vector2(26, 6), Vector2(-6, 10)]:
		Art.disc(self, c + p, 5, Color("3a3448"), Art.CLEAR, 0)
	Art.sparkle(self, c + Vector2(30, -18), 5 + sin(t * 3.0), Color(0.8, 0.9, 1.0, 0.9))


static func _brush(ci: CanvasItem, p: Vector2, s: float) -> void:
	Art.box(ci, Rect2(p + Vector2(-5, -30) * s, Vector2(10, 34) * s), Color("8a5529"), 4 * s, Art.INK, 2)
	Art.box(ci, Rect2(p + Vector2(-12, 2) * s, Vector2(24, 10) * s), Color("c9ced6"), 2, Art.INK, 2)
	for k in 6:
		Art.line(ci, p + Vector2(-11 + k * 4.4, 12) * s, p + Vector2(-13 + k * 5.2, 30) * s, Color("e8d6a8"), 3 * s)


## The dome's star map. In a clue page labels = true adds the sector letters and numbers.
static func draw_star_map(ci: CanvasItem, r: Rect2, lit: bool, time := 0.0, labels := true) -> void:
	Art.grad(ci, r, Color("0e1230") if lit else Color("08091a"), Color("1e2552") if lit else Color("10122a"))
	var cell := Vector2(r.size.x / 6.0, r.size.y / 6.0)
	var grid_col := Color(0.6, 0.7, 1.0, 0.22 if lit else 0.08)
	for k in 7:
		ci.draw_line(Vector2(r.position.x + k * cell.x, r.position.y), Vector2(r.position.x + k * cell.x, r.end.y), grid_col, 1.5)
		ci.draw_line(Vector2(r.position.x, r.position.y + k * cell.y), Vector2(r.end.x, r.position.y + k * cell.y), grid_col, 1.5)
	if not lit:
		return
	# faint background stars
	for i in 40:
		var p := r.position + Vector2(Art.rnd(i * 7 + 3) * r.size.x, Art.rnd(i * 7 + 5) * r.size.y)
		Art.disc(ci, p, 1.5, Color(1, 1, 1, 0.35), Art.CLEAR, 0)
	var fs := 18 if labels else 11
	if labels:
		for k in 6:
			Art.ctext(ci, Vector2(r.position.x + (k + 0.5) * cell.x, r.position.y - 14), COLS[k], 22, Art.INK)
			Art.ctext(ci, Vector2(r.position.x - 16, r.position.y + (k + 0.5) * cell.y), str(k + 1), 22, Art.INK)
	# constellations: box of 1.7 sectors, stars sized by magnitude (smaller number = brighter)
	for con: Dictionary in CONSTELLATIONS:
		var box := Vector2(cell.x * 1.7, cell.y * 1.7)
		var o := r.position + Vector2(con.at.x * cell.x, con.at.y * cell.y)
		var pts := PackedVector2Array()
		for s: Vector2 in con.stars:
			pts.append(o + Vector2(s.x / 10.0 * box.x, s.y / 10.0 * box.y))
		ci.draw_polyline(pts, Color(0.7, 0.8, 1.0, 0.7), 2.0 if labels else 1.5, true)
		var seen := {}
		for i in pts.size():
			if seen.has(pts[i]):
				continue
			seen[pts[i]] = true
			var mag: int = con.mags[i]
			var rad := (9.0 - mag) * (0.9 if labels else 0.5)
			Art.glow(ci, pts[i], rad * 2.4, Color(1, 0.95, 0.7, 0.5))
			Art.disc(ci, pts[i], rad, Color("fff4c8"), Art.CLEAR, 0)
			Art.text(ci, pts[i] + Vector2(rad + 2, -rad - 4), str(mag), fs, Color("ffd76a"))
	# the comet: a dotted trail with arrows through the ringed points, head on the last one
	var way: Array = []
	for c: Vector2i in COMET:
		way.append(r.position + Vector2((c.x + 0.5) * cell.x, (c.y + 0.5) * cell.y))
	for i in way.size() - 1:
		var a: Vector2 = way[i]
		var b: Vector2 = way[i + 1]
		var n := int(a.distance_to(b) / (12.0 if labels else 9.0))
		for k in n:
			if k % 2 == 0:
				ci.draw_line(a.lerp(b, float(k) / n), a.lerp(b, float(k + 1) / n), Color(0.6, 1.0, 0.95, 0.75), 2.5)
		var mid := a.lerp(b, 0.55)
		var d := (b - a).normalized()
		var nrm := Vector2(-d.y, d.x)
		var hs := 9.0 if labels else 6.0
		ci.draw_colored_polygon(PackedVector2Array([mid + d * hs, mid - d * hs * 0.6 + nrm * hs * 0.8, mid - d * hs * 0.6 - nrm * hs * 0.8]), Color(0.6, 1.0, 0.95, 0.9))
	for i in way.size():
		Art.ring(ci, way[i], 10.0 if labels else 7.0, Color(0.6, 1.0, 0.95, 0.9), 2.5)
	var head: Vector2 = way[way.size() - 1]
	var prev: Vector2 = way[way.size() - 2]
	var back := (prev - head).normalized()
	ci.draw_colored_polygon(PackedVector2Array([head + Vector2(-back.y, back.x) * 7, head + back * (60.0 if labels else 40.0), head - Vector2(-back.y, back.x) * 7]), Color(0.7, 1.0, 0.95, 0.45))
	Art.glow(ci, head, 22 + sin(time * 4.0) * 3.0, Color(0.7, 1.0, 0.95, 0.8))
	Art.disc(ci, head, 5, Art.WHITE, Art.CLEAR, 0)


func draw_item(ci: CanvasItem, id: String, r: Rect2) -> void:
	var k := r.size.x / 70.0
	match id:
		"brush":
			ci.draw_set_transform(r.get_center() + Vector2(0, 6) * k, 0.5, Vector2.ONE)
			_brush(ci, Vector2.ZERO, 1.2 * k)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"key":
			ci.draw_set_transform(r.get_center(), -0.6, Vector2.ONE)
			Art.key(ci, Vector2(4, 0) * k, 0.85 * k, Color("d99a4a"))
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func draw_clue(ci: CanvasItem, id: String, r: Rect2) -> void:
	match id:
		"rubbing":
			var paper := Rect2(r.position + Vector2(40, 0), Vector2(640, 396))
			Art.box(ci, paper, Color("f2ead6"), 8, Art.INK, 3, 6)
			var g := Rect2(paper.position + Vector2(40, 30), Vector2(330, 330))
			var cell := g.size.x / 10.0
			var rows: Array = NONOGRAM.rows
			for y in 10:
				for x in 10:
					var cr := Rect2(g.position + Vector2(x * cell, y * cell), Vector2(cell, cell))
					if str(rows[y])[x] == "#":
						ci.draw_rect(cr, Color("2a2a3a"))
					ci.draw_rect(cr, Color(0, 0, 0, 0.12), false, 1.0)
			ci.draw_rect(g, Art.INK, false, 2.0)
			Art.para(ci, Rect2(paper.position + Vector2(400, 60), Vector2(210, 260)),
				"石板角落刻着一行小字：\n\n“此图拓自石碑背面。”\n\n——墨", 26, Art.INK)
		"starmap":
			var m := Rect2(r.position + Vector2(64, 30), Vector2(560, 340))
			Art.box(ci, m.grow(6), Color("8a7a4a"), 10, Art.INK, 3)
			draw_star_map(ci, m, true, 0.0, true)
			var legend := Rect2(m.end.x + 14, m.position.y + 40, 70, 240)
			Art.box(ci, legend, Color("fffaf0"), 10, Art.INK, 2)
			Art.ctext(ci, Vector2(legend.get_center().x, legend.position.y + 22), "星等", 20)
			for i in 6:
				var p := Vector2(legend.position.x + 22, legend.position.y + 56 + i * 30)
				Art.disc(ci, p, (9.0 - (i + 1)) * 0.9, Color("e0b83a"), Art.INK, 1.5)
				Art.text(ci, p + Vector2(16, 0), str(i + 1), 20)
			Art.ctext(ci, Vector2(r.get_center().x, r.end.y - 12), "星等：数字越小，星星越亮。", 22, Color("6b5f7a"))
		"towers":
			var page := Rect2(r.position + Vector2(150, 0), Vector2(420, 396))
			Art.box(ci, page, Color("fffaf0"), 10, Art.INK, 3, 6)
			var g2 := Rect2(page.position + Vector2(84, 80), Vector2(294, 294))
			var c2 := g2.size.x / 6.0
			var sol: String = SKY.solution
			for k in 6:
				Art.ctext(ci, Vector2(g2.position.x + (k + 0.5) * c2, g2.position.y - 22), COLS[k], 26, Art.RED.darkened(0.2))
				Art.ctext(ci, Vector2(g2.position.x - 24, g2.position.y + (k + 0.5) * c2), str(k + 1), 26, Art.RED.darkened(0.2))
			for row in 6:
				for col in 6:
					var cr2 := Rect2(g2.position + Vector2(col * c2, row * c2), Vector2(c2, c2))
					ci.draw_rect(cr2, Color("dfe6ff").darkened(0.06 * int(sol[row * 6 + col])))
					ci.draw_rect(cr2, Art.INK, false, 1.5)
					Art.ctext(ci, cr2.get_center(), sol[row * 6 + col], 28, Art.INK)
			Art.ctext(ci, Vector2(page.get_center().x, page.position.y + 20), "格子里的数字是塔的高度", 20, Color("6b5f7a"))
