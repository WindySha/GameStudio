extends "res://scripts/room_base.gd"
## Room 3 - the pharaoh's treasure chamber.
## Jar -> small ring -> altar (Tower of Hanoi, 4 rings) -> bronze mirror -> mirror stands
## (steer the sunbeam to the crystal) -> the carving lights up: four picture equations
## (sun 4, moon 3, eye 2, pyramid 9) -> stone door, symbols eye-pyramid-moon-sun = 2-9-3-4.

const CODE := [2, 9, 3, 4]
const DOOR_ORDER := ["eye", "pyramid", "moon", "sun"]
## The carving: each equation is a list of [sign, symbol] terms and their total.
const EQS := [
	{"terms": [[1, "sun"], [1, "sun"]], "value": 8},
	{"terms": [[1, "sun"], [1, "moon"]], "value": 7},
	{"terms": [[1, "moon"], [1, "moon"], [1, "eye"]], "value": 8},
	{"terms": [[1, "pyramid"], [-1, "sun"]], "value": 5},
]
const SAND := Color("d8b36c")
const STONE_DARK := Color("9c7b4a")
const S1 := Vector2(742, 404)        # mirrors on the three stands
const S2 := Vector2(818, 436)
const S3 := Vector2(888, 398)
const CRYSTAL := Vector2(852, 150)


func room_items() -> Dictionary:
	return {
		"ring": {"name": "小金环", "desc": "一个小小的金环，好像是从祭台上掉下来的。"},
		"mirror": {"name": "铜镜", "desc": "一面擦得亮亮的铜镜，可以反射阳光。"},
	}


func room_clues() -> Dictionary:
	return {"tablet": "石板上的规矩", "carving": "发光的壁画"}


func intro() -> String:
	return "我们钻进金字塔里啦！这是法老的宝库，石门关得紧紧的。四处看看有什么机关吧。"


func setup() -> void:
	animated = true
	add_spot("statue", Rect2(114, 236, 124, 290))
	add_spot("tablet", Rect2(250, 232, 92, 112))
	add_spot("jar", Rect2(244, 380, 108, 146))
	add_spot("torch", Rect2(354, 118, 62, 150))
	add_spot("torch2", Rect2(884, 196, 56, 120))
	add_spot("wall", Rect2(436, 56, 392, 208))
	add_spot("altar", Rect2(394, 284, 302, 242))
	add_spot("drawer", Rect2(484, 434, 122, 88), func() -> bool: return on("hanoi_done") and not on("got_mirror"))
	add_spot("stands", Rect2(700, 350, 222, 180))
	add_spot("door", Rect2(950, 150, 212, 380))


func on_tap(id: String) -> void:
	match id:
		"tablet":
			show_clue("tablet")
		"jar":
			if on("got_ring"):
				say("大陶罐已经空了。")
			else:
				turn_on("got_ring")
				give("ring")
				say("陶罐里藏着一个【小金环】！它好像是祭台上的。", "wow")
		"altar":
			if on("hanoi_done"):
				say("四个金环都搬到右边的柱子上了，真漂亮！", "happy")
			elif not on("ring_on"):
				say("石头祭台上有三根柱子，左边套着三个金环。咦，最小的那个环不见了。", "think")
			else:
				open_puzzle("res://scripts/puzzles/hanoi.gd", {"count": 4}, func() -> void:
					turn_on("hanoi_done")
					sfx("open")
					say("轰隆——祭台的石抽屉弹开了，里面有一面铜镜！", "wow"))
		"drawer":
			turn_on("got_mirror")
			give("mirror")
			say("拿到了【铜镜】。镜子可以反射阳光，把它装到哪里好呢？")
		"stands":
			if on("lit"):
				say("阳光被镜子一路反射，照亮了墙上的壁画。", "happy")
			elif not on("mirror_on"):
				say("这些架子上装着铜镜，可以反射阳光。可是中间那个架子是空的。", "think")
			else:
				open_puzzle("res://scripts/puzzles/mirrors.gd", {}, func() -> void:
					turn_on("lit")
					say("蓝水晶亮起来了！墙上黑黑的地方出现了发光的壁画，快看看！", "wow"))
		"wall":
			if on("lit"):
				show_clue("carving")
			else:
				say("墙上好像刻着什么，可是太暗了，看不清。要是有光照过来就好了。", "think")
		"door":
			if not on("door_open"):
				var label := func(ci: CanvasItem, index: int, center: Vector2) -> void:
					Art.box(ci, Rect2(center - Vector2(34, 27), Vector2(68, 54)), Color("ecd9a6"), 10, Art.INK, 3)
					symbol(ci, DOOR_ORDER[index], center, 20)
				var lock := {"code": CODE, "title": "石门上的转轮锁", "help": "每个图形代表一个数字，想一想它们各是几", "label": label}
				open_puzzle("res://scripts/puzzles/code_lock.gd", lock, func() -> void:
					turn_on("door_open")
					sfx("open")
					say("轰隆隆——石门升起来了！", "happy")
					escape())
		"statue":
			say("一只石头猫，脖子上戴着金项圈。它笑眯眯的，一点也不吓人。", "happy")
		"torch", "torch2":
			say("火把烧得正旺，暖烘烘的。可惜它的光照不到那面黑黑的墙。")


func on_use(item: String, id: String) -> bool:
	if item == "ring" and id == "altar":
		drop("ring")
		turn_on("ring_on")
		sfx("use")
		say("小金环套回去了！点一下祭台，试着搬动金环吧。", "happy")
		return true
	if item == "mirror" and id == "stands":
		drop("mirror")
		turn_on("mirror_on")
		sfx("use")
		say("铜镜装好了！点一下镜架，转一转镜子试试。", "happy")
		return true
	return false


func hints() -> Array:
	return [
		{"done": on("got_ring"), "spot": "jar", "tips": [
			"祭台上少了一个最小的金环。它会藏在哪儿呢？",
			"点一下左边的大陶罐，看看里面。"]},
		{"done": on("ring_on"), "spot": "altar", "tips": [
			"把小金环放回祭台：先点右边格子里的金环，再点祭台。"]},
		{"done": on("hanoi_done"), "spot": "altar", "puzzle": "hanoi", "auto": true, "tips": [
			"点祭台，把四个金环全部搬到右边的柱子。一次搬一个，大环不能压小环。",
			"先把上面三个小环搬到中间的柱子，再把最大的环搬到右边，最后把三个小环搬到它上面。",
			"最少要 15 步。小窍门：最小的环每隔一步动一次，总是按 左、中、右、左 的顺序转圈。"]},
		{"done": on("got_mirror"), "spot": "drawer", "tips": ["祭台的石抽屉打开了，把里面的铜镜拿走。"]},
		{"done": on("mirror_on"), "spot": "stands", "tips": [
			"把铜镜装到空的镜架上：先点格子里的铜镜，再点镜架。"]},
		{"done": on("lit"), "spot": "stands", "puzzle": "mirrors", "auto": true, "tips": [
			"点一下镜架。转动镜子，让阳光一站一站地反射，最后照到蓝水晶上。",
			"阳光碰到斜放的镜子会拐弯。从阳光照进来的地方开始，一面一面地调，看光往哪儿走。",
			"阳光的路线是：向下，向右，向上，向右，向下，最后向右照到水晶。角落里的几面镜子用不着。"]},
		{"done": clues.has("carving"), "spot": "wall", "tips": ["墙上的壁画被照亮了，点一下看看。"]},
		{"done": on("door_open"), "spot": "door", "puzzle": "code_lock", "auto": true, "tips": [
			"壁画上的每个图形代表一个数字。石门上四个图形的顺序，就是密码的顺序。",
			"太阳 + 太阳 = 8，所以太阳是 4。接着算月亮、眼睛和金字塔。",
			"太阳 4，月亮 3，眼睛 2，金字塔 9。石门上是眼睛、金字塔、月亮、太阳，密码是 2、9、3、4。"]},
	]


func walkthrough() -> Array:
	return [
		["tap", "tablet"], ["tap", "statue"], ["tap", "wall"], ["tap", "jar"], ["use", "ring", "altar"],
		["tap", "altar"], ["solve"], ["tap", "drawer"], ["use", "mirror", "stands"],
		["tap", "stands"], ["solve"], ["tap", "wall"], ["tap", "door"], ["solve"],
	]


## The equations must pin down exactly one value per symbol, and that must give the door code.
static func selftest() -> Array:
	var errors: Array = []
	var names := ["sun", "moon", "eye", "pyramid"]
	var found: Array = []
	for a in 10:
		for b in 10:
			for c in 10:
				for d in 10:
					var value := {"sun": a, "moon": b, "eye": c, "pyramid": d}
					var ok := true
					for eq in EQS:
						var total := 0
						for term in eq.terms:
							total += int(term[0]) * int(value[term[1]])
						if total != int(eq.value):
							ok = false
					if ok:
						found.append(value)
	if found.size() != 1:
		errors.append("room 3: the picture equations have %d solutions (must be exactly 1)" % found.size())
		return errors
	var answer: Dictionary = found[0]
	for i in DOOR_ORDER.size():
		if not names.has(DOOR_ORDER[i]) or int(answer[DOOR_ORDER[i]]) != int(CODE[i]):
			errors.append("room 3: door wheel %d does not match the equations" % (i + 1))
	return errors


# --------------------------------------------------------------------- symbols

## The four carved symbols, shared by the clue, the stone door and its lock. r = half size.
static func symbol(ci: CanvasItem, kind: String, c: Vector2, r: float) -> void:
	var w := maxf(2.0, r * 0.11)
	match kind:
		"sun":
			for i in 8:
				var a := TAU * i / 8.0
				var d := Vector2(cos(a), sin(a))
				var n := Vector2(-d.y, d.x)
				Art.tri(ci, c + d * r * 0.62 + n * r * 0.2, c + d * r * 0.62 - n * r * 0.2, c + d * r * 1.04, Art.ORANGE, Art.INK, w * 0.8)
			Art.disc(ci, c, r * 0.58, Art.GOLD, Art.INK, w)
		"moon":
			var outer := Art.oval_pts(c + Vector2(-r * 0.08, 0), r * 0.92, r * 0.92, 32)
			var bite := Art.oval_pts(c + Vector2(r * 0.4, -r * 0.16), r * 0.74, r * 0.74, 28)
			for part in Geometry2D.clip_polygons(outer, bite):
				Art.poly(ci, part, Color("cfe3ff"), Art.INK, w)
		"eye":
			var pts := PackedVector2Array()
			for i in 13:
				var k := i / 12.0
				pts.append(c + Vector2(-r + 2.0 * r * k, -sin(PI * k) * r * 0.56))
			for i in range(11, 0, -1):
				var k2 := i / 12.0
				pts.append(c + Vector2(-r + 2.0 * r * k2, sin(PI * k2) * r * 0.56))
			Art.poly(ci, pts, Art.WHITE, Art.INK, w)
			Art.disc(ci, c, r * 0.36, Art.TEAL, Art.INK, w * 0.8)
			Art.disc(ci, c, r * 0.15, Art.INK, Art.CLEAR, 0)
			Art.arc(ci, c + Vector2(0, r * 0.5), r * 1.3, PI + 0.72, TAU - 0.72, Art.INK, w * 1.2)
		"pyramid":
			var top := c + Vector2(0, -r * 0.86)
			var left := c + Vector2(-r, r * 0.72)
			var right := c + Vector2(r, r * 0.72)
			Art.tri(ci, left, right, top, Color("e3b24c"), Art.INK, w)
			for k3 in [0.38, 0.69]:
				Art.line(ci, top.lerp(left, k3), top.lerp(right, k3), Color("a8792a"), w * 0.8)
			Art.line(ci, top.lerp(left, 0.38).lerp(top.lerp(right, 0.38), 0.5), top.lerp(left, 0.69).lerp(top.lerp(right, 0.69), 0.5), Color("a8792a"), w * 0.8)
			Art.line(ci, top.lerp(left, 0.69).lerp(top.lerp(right, 0.69), 0.28), left.lerp(right, 0.28), Color("a8792a"), w * 0.8)
			Art.line(ci, top.lerp(left, 0.69).lerp(top.lerp(right, 0.69), 0.72), left.lerp(right, 0.72), Color("a8792a"), w * 0.8)


## The four equations, one per row, filling r.
func _equations(ci: CanvasItem, r: Rect2, ink: Color) -> void:
	var row_h := r.size.y / EQS.size()
	var step := minf(row_h * 0.96, r.size.x / 7.0)
	var sr := step * 0.36
	var fs := int(step * 0.56)
	var x0 := r.position.x + (r.size.x - step * 7.0) * 0.5 + step * 0.5
	for i in EQS.size():
		var eq: Dictionary = EQS[i]
		var terms: Array = eq.terms
		var x := x0
		var y := r.position.y + row_h * (i + 0.5)
		for k in terms.size():
			var term: Array = terms[k]
			if k > 0:
				_sign(ci, Vector2(x, y), step * 0.19, int(term[0]) > 0, ink)
				x += step
			symbol(ci, str(term[1]), Vector2(x, y), sr)
			x += step
		Art.line(ci, Vector2(x - step * 0.19, y - step * 0.09), Vector2(x + step * 0.19, y - step * 0.09), ink, maxf(2.0, step * 0.08))
		Art.line(ci, Vector2(x - step * 0.19, y + step * 0.09), Vector2(x + step * 0.19, y + step * 0.09), ink, maxf(2.0, step * 0.08))
		x += step
		Art.ctext(ci, Vector2(x, y), str(eq.value), fs, ink)


## A drawn plus or minus sign (so it looks the same at every size).
func _sign(ci: CanvasItem, c: Vector2, half: float, plus: bool, ink: Color) -> void:
	var w := maxf(2.0, half * 0.42)
	Art.line(ci, c - Vector2(half, 0), c + Vector2(half, 0), ink, w)
	if plus:
		Art.line(ci, c - Vector2(0, half), c + Vector2(0, half), ink, w)


# --------------------------------------------------------------------- drawing

func draw_room() -> void:
	var ext := 640.0
	# sandstone walls, a painted band, and the stone floor
	Art.bricks(self, Rect2(-ext, -400, W + ext * 2, 920), SAND, 128, 64, 5)
	for band in [[300.0, 7.0, Color("b5552f")], [309.0, 12.0, Color("2f8f9d")], [323.0, 7.0, Color("e8ac3a")]]:
		draw_rect(Rect2(-ext, band[0], W + ext * 2, band[1]), band[2])
	Art.grad(self, Rect2(-ext, -400, W + ext * 2, 640), Color(0.16, 0.09, 0.03, 0.62), Color(0.16, 0.09, 0.03, 0.0))
	Art.bricks(self, Rect2(-ext, 520, W + ext * 2, 620), Color("b88c4c"), 190, 72, 9)
	draw_rect(Rect2(-ext, 520, W + ext * 2, 12), Color(0, 0, 0, 0.25))

	_alcove()
	_torch(Vector2(385, 214), 0.0)
	_torch(Vector2(912, 268), 1.7)
	_door()
	_statue()
	_tablet(self, Rect2(254, 238, 84, 100), true)
	_jars()
	_altar()
	_sunbeam()
	_carving_and_crystal()
	_stands()


const ALCOVE := Rect2(440, 62, 384, 196)


## The dark recess in the back wall (drawn first; the sunbeam passes in front of it).
func _alcove() -> void:
	var r := ALCOVE
	Art.box(self, r.grow(12), STONE_DARK, 12, Art.INK, 4)
	if on("lit"):
		Art.glow(self, r.get_center(), 330, Color(1, 0.93, 0.55, 0.5))
		Art.glow(self, CRYSTAL, 70 + sin(t * 5.0) * 5.0, Color(0.6, 0.9, 1.0, 0.85))
		Art.box(self, r, Color("f7e3a4"), 6, Art.INK, 3)
	else:
		Art.box(self, r, Color("33241a"), 6, Art.INK, 3)
		for i in 4:
			for k in 5:
				Art.box(self, Rect2(r.position + Vector2(50 + k * 62, 26 + i * 40), Vector2(34, 22)), Color("3f2e22"), 6)
		Art.ctext(self, r.get_center(), "?", 70, Color("5a4434"))


## Drawn after the sunbeam so the glowing carving stays crisp.
func _carving_and_crystal() -> void:
	var lit := on("lit")
	if lit:
		_equations(self, ALCOVE.grow(-8), Color("6b4a1a"))
		if not clues.has("carving"):
			Art.sparkle(self, Vector2(ALCOVE.end.x - 22, ALCOVE.position.y + 22), 13 + sin(t * 4.0) * 3.0, Color(1, 1, 1, 0.95))
	Art.disc(self, CRYSTAL, 26, STONE_DARK, Art.INK, 3)
	var body := Color("8fdcff") if lit else Color("4d8fe8")
	Art.poly(self, PackedVector2Array([CRYSTAL + Vector2(0, -19), CRYSTAL + Vector2(14, -6), CRYSTAL + Vector2(14, 7),
		CRYSTAL + Vector2(0, 19), CRYSTAL + Vector2(-14, 7), CRYSTAL + Vector2(-14, -6)]), body, Art.INK, 2.5)
	Art.poly(self, PackedVector2Array([CRYSTAL + Vector2(0, -19), CRYSTAL + Vector2(14, -6), CRYSTAL, CRYSTAL + Vector2(-14, -6)]),
		body.lightened(0.4), Art.INK, 2)
	if lit:
		Art.sparkle(self, CRYSTAL + Vector2(20, -20), 9 + sin(t * 5.0) * 2.0, Color(1, 1, 1, 0.95))


func _torch(c: Vector2, phase: float) -> void:
	var flick := sin(t * 9.0 + phase) * 0.5 + sin(t * 14.3 + phase * 2.0) * 0.5
	Art.glow(self, c + Vector2(0, -34), 120 + flick * 8.0, Color(1, 0.72, 0.3, 0.42))
	Art.box(self, Rect2(c.x - 16, c.y + 18, 32, 12), Color("6b4a2a"), 5, Art.INK, 3)
	Art.poly(self, PackedVector2Array([c + Vector2(-11, -6), c + Vector2(11, -6), c + Vector2(5, 44), c + Vector2(-5, 44)]), Color("8a5529"))
	Art.box(self, Rect2(c.x - 15, c.y - 14, 30, 12), Color("c9a25f"), 5, Art.INK, 3)
	var h := 46.0 + flick * 5.0
	Art.poly(self, PackedVector2Array([c + Vector2(-13, -14), c + Vector2(-16, -30), c + Vector2(-4 + flick * 3.0, -14 - h),
		c + Vector2(15, -30), c + Vector2(13, -14)]), Color("ff8a3c"), Art.INK, 2.5)
	Art.poly(self, PackedVector2Array([c + Vector2(-7, -15), c + Vector2(-8, -27), c + Vector2(flick * 2.0, -15 - h * 0.6),
		c + Vector2(8, -27), c + Vector2(7, -15)]), Color("ffe08a"), Art.CLEAR, 0)


func _door() -> void:
	var frame := Rect2(964, 164, 184, 356)
	Art.box(self, frame.grow(16), STONE_DARK, 12, Art.INK, 4)
	for i in 5:
		Art.line(self, Vector2(952, 216 + i * 62), Vector2(964, 216 + i * 62), Color("7d6038"), 3)
		Art.line(self, Vector2(1148, 216 + i * 62), Vector2(1160, 216 + i * 62), Color("7d6038"), 3)
	if on("door_open"):
		Art.grad(self, frame, Color("fff6c9"), Color("ffd98a"))
		Art.glow(self, frame.get_center(), 250, Color(1, 0.95, 0.6, 0.5))
		# the slab has risen: only its lower edge still shows at the top
		Art.box(self, Rect2(frame.position, Vector2(frame.size.x, 64)), Color("cdb07a"), 4, Art.INK, 3)
		for i in 4:
			symbol(self, DOOR_ORDER[i], Vector2(frame.position.x + 32 + i * 40, frame.position.y + 32), 14)
		return
	Art.box(self, frame, Color("cdb07a"), 4, Art.INK, 3)
	Art.line(self, Vector2(frame.position.x + 8, 304), Vector2(frame.end.x - 8, 304), Color("a88a55"), 3)
	Art.line(self, Vector2(frame.position.x + 8, 430), Vector2(frame.end.x - 8, 430), Color("a88a55"), 3)
	# carved symbols and the wheel lock under them
	Art.box(self, Rect2(frame.position.x + 10, 196, frame.size.x - 20, 60), Color("e2cb96"), 10, Color("8a6d3b"), 3)
	for i in 4:
		symbol(self, DOOR_ORDER[i], Vector2(frame.position.x + 32 + i * 40, 226), 15)
	Art.box(self, Rect2(frame.position.x + 16, 330, frame.size.x - 32, 68), Color("c9853a"), 12, Art.INK, 3)
	for i in 4:
		Art.box(self, Rect2(frame.position.x + 26 + i * 35, 344, 28, 40), Art.WHITE, 6, Art.INK, 2.5)
		Art.ctext(self, Vector2(frame.position.x + 40 + i * 35, 364), "?", 22, Color("8a7a66"))


func _statue() -> void:
	Art.shadow(self, Vector2(176, 524), 70, 10)
	Art.box(self, Rect2(124, 428, 104, 94), Color("c8b48e"), 8, Art.INK, 3)
	Art.box(self, Rect2(116, 418, 120, 20), Color("d8c7a2"), 6, Art.INK, 3)
	for i in 3:
		Art.line(self, Vector2(144 + i * 32, 452), Vector2(144 + i * 32, 508), Color("a8946e"), 3)
	var fur := Color("3d4f73")
	var c := Vector2(176, 372)
	# tail, body, head
	Art.arc(self, c + Vector2(36, 26), 22, -PI * 0.5, PI * 0.5, Art.INK, 15)
	Art.arc(self, c + Vector2(36, 26), 22, -PI * 0.5, PI * 0.5, fur, 9)
	Art.oval(self, c, 36, 50, fur, Art.INK, 3)
	Art.tri(self, c + Vector2(-27, -84), c + Vector2(-23, -116), c + Vector2(-4, -92), fur, Art.INK, 3)
	Art.tri(self, c + Vector2(27, -84), c + Vector2(23, -116), c + Vector2(4, -92), fur, Art.INK, 3)
	Art.disc(self, c + Vector2(0, -72), 30, fur, Art.INK, 3)
	Art.arc(self, c + Vector2(-12, -74), 7, PI + 0.3, TAU - 0.3, Art.GOLD, 3.5)
	Art.arc(self, c + Vector2(12, -74), 7, PI + 0.3, TAU - 0.3, Art.GOLD, 3.5)
	Art.tri(self, c + Vector2(-4, -64), c + Vector2(4, -64), c + Vector2(0, -59), Art.PINK, Art.INK, 2)
	Art.arc(self, c + Vector2(-5, -59), 5, 0.2, PI - 0.2, Art.GOLD, 2.5)
	Art.arc(self, c + Vector2(5, -59), 5, 0.2, PI - 0.2, Art.GOLD, 2.5)
	Art.arc(self, c + Vector2(0, -68), 30, 0.5, PI - 0.5, Art.INK, 12)
	Art.arc(self, c + Vector2(0, -68), 30, 0.5, PI - 0.5, Art.GOLD, 7)
	Art.disc(self, c + Vector2(0, -36), 7, Art.TEAL, Art.INK, 2.5)
	Art.oval(self, c + Vector2(-14, 46), 12, 8, fur, Art.INK, 3)
	Art.oval(self, c + Vector2(14, 46), 12, 8, fur, Art.INK, 3)


func _tablet(ci: CanvasItem, r: Rect2, small: bool) -> void:
	var k := r.size.x / 84.0
	Art.box(ci, r, Color("c8b48e"), 16 * k, Art.INK, maxf(3.0, 3.0 * k))
	if small:
		for i in 3:
			Art.line(ci, r.position + Vector2(14, 58 + i * 14), r.position + Vector2(70 - i * 10, 58 + i * 14), Color("8c7a58"), 3)
		for i in 3:
			Art.line(ci, r.position + Vector2(22 + i * 20, 20), r.position + Vector2(22 + i * 20, 44), Color("8c7a58"), 3)
		Art.box(ci, Rect2(r.position + Vector2(12, 34), Vector2(20, 9)), Art.GOLD, 4, Art.INK, 2)
		Art.line(ci, r.position + Vector2(12, 46), r.position + Vector2(72, 46), Color("8c7a58"), 3)
		if not clues.has("tablet"):
			Art.sparkle(ci, r.position + Vector2(76, 8), 11 + sin(t * 4.0) * 2.5, Color(1, 1, 1, 0.95))


func _jars() -> void:
	Art.shadow(self, Vector2(300, 524), 62, 9)
	# the small jar behind
	Art.oval(self, Vector2(366, 492), 22, 28, Color("7fa6a8"), Art.INK, 3)
	Art.box(self, Rect2(352, 458, 28, 12), Color("9cc0c0"), 5, Art.INK, 3)
	# the big jar
	var c := Vector2(298, 458)
	var clay := Color("c9713d")
	Art.oval(self, c, 46, 60, clay, Art.INK, 3)
	Art.box(self, Rect2(c.x - 26, c.y - 72, 52, 22), clay.lightened(0.12), 8, Art.INK, 3)
	for i in 7:
		var x := c.x - 36 + i * 12
		Art.line(self, Vector2(x, c.y - 6 + (8 if i % 2 == 0 else -8)), Vector2(x + 12, c.y - 6 + (-8 if i % 2 == 0 else 8)), Color("fbe9bd"), 3)
	Art.arc(self, c, 46, 0.5, PI - 0.5, clay.darkened(0.25), 4)
	if on("got_ring"):
		# lid leaning against the jar
		Art.oval(self, Vector2(c.x - 54, c.y + 48), 26, 9, clay.lightened(0.2), Art.INK, 3)
		Art.oval(self, Vector2(c.x, c.y - 70), 18, 5, Color("3b2414"), Art.CLEAR, 0)
	else:
		Art.oval(self, Vector2(c.x, c.y - 74), 31, 9, clay.lightened(0.2), Art.INK, 3)
		Art.disc(self, Vector2(c.x, c.y - 84), 7, clay.lightened(0.2), Art.INK, 3)
		Art.sparkle(self, Vector2(c.x + 34, c.y - 86), 11 + sin(t * 4.0) * 2.5, Color(1, 1, 1, 0.95))


func _altar() -> void:
	Art.shadow(self, Vector2(545, 524), 170, 11)
	Art.box(self, Rect2(416, 424, 258, 98), Color("c8b48e"), 8, Art.INK, 3)
	for i in 2:
		Art.box(self, Rect2(428 + i * 184, 438, 50, 70), Color("b8a37a"), 6, Color("8c7a58"), 2.5)
	# stone drawer
	if on("hanoi_done"):
		Art.box(self, Rect2(500, 444, 90, 40), Color("3b2a1c"), 4, Art.INK, 3)
		if not on("got_mirror"):
			_mirror_icon(self, Vector2(545, 468), 0.5)
		Art.box(self, Rect2(490, 478, 110, 42), Color("d8c7a2"), 8, Art.INK, 3)
		Art.disc(self, Vector2(545, 499), 6, STONE_DARK, Art.INK, 2.5)
		if not on("got_mirror"):
			Art.sparkle(self, Vector2(574, 448), 11 + sin(t * 4.0) * 2.5, Color(1, 1, 1, 0.95))
	else:
		Art.box(self, Rect2(500, 446, 90, 56), Color("d8c7a2"), 8, Art.INK, 3)
		Art.disc(self, Vector2(545, 474), 7, STONE_DARK, Art.INK, 2.5)
	Art.box(self, Rect2(400, 402, 290, 26), Color("d8c7a2"), 8, Art.INK, 3)
	# pegs and rings
	var peg_x := [455.0, 545.0, 635.0]
	for x in peg_x:
		Art.box(self, Rect2(x - 5, 300, 10, 104), Color("b0895a"), 5, Art.INK, 2.5)
	var stack: Array = [4, 3, 2]
	if on("ring_on"):
		stack.append(1)
	var px: float = peg_x[2] if on("hanoi_done") else peg_x[0]
	for k in stack.size():
		var w := 30.0 + float(stack[k]) * 12.0
		var rr := Rect2(px - w * 0.5, 402 - (k + 1) * 17.0, w, 16)
		Art.box(self, rr, Art.GOLD.darkened(0.04 * float(stack[k])), 8, Art.INK, 2.5)
		Art.box(self, Rect2(rr.position + Vector2(5, 3), Vector2(w - 10, 4)), Color(1, 1, 0.85, 0.7), 2)


func _sunbeam() -> void:
	# light falling from a hole in the ceiling onto the first mirror
	draw_colored_polygon(PackedVector2Array([Vector2(770, -400), Vector2(838, -400), S1 + Vector2(16, 0), S1 + Vector2(-16, 0)]), Color(1, 0.95, 0.6, 0.26))
	draw_colored_polygon(PackedVector2Array([Vector2(792, -400), Vector2(816, -400), S1 + Vector2(6, 0), S1 + Vector2(-6, 0)]), Color(1, 1, 0.8, 0.3))
	Art.glow(self, S1, 56, Color(1, 0.95, 0.6, 0.6))
	if on("lit"):
		var pts := PackedVector2Array([S1, S2, S3, CRYSTAL])
		draw_polyline(pts, Color(1, 0.9, 0.4, 0.3), 16, true)
		draw_polyline(pts, Color(1, 0.95, 0.55, 0.7), 8, true)
		draw_polyline(pts, Color(1, 1, 0.9, 1.0), 3, true)
	else:
		# without the right setting the light just falls on the floor
		var spot := Vector2(668, 566) if not on("mirror_on") else Vector2(1010, 580)
		var from := S1 if not on("mirror_on") else S2
		if on("mirror_on"):
			draw_polyline(PackedVector2Array([S1, S2]), Color(1, 0.95, 0.55, 0.6), 7, true)
		draw_colored_polygon(PackedVector2Array([from + Vector2(-5, 0), from + Vector2(5, 0), spot + Vector2(26, 0), spot + Vector2(-26, 0)]), Color(1, 0.95, 0.6, 0.2))
		draw_colored_polygon(Art.oval_pts(spot, 34, 10, 20), Color(1, 0.97, 0.7, 0.45))


func _stands() -> void:
	_stand(Vector2(S1.x, 512), S1, true)
	_stand(Vector2(S3.x, 508), S3, true)
	_stand(Vector2(S2.x, 528), S2, on("mirror_on"))


func _stand(base: Vector2, top: Vector2, has_mirror: bool) -> void:
	Art.shadow(self, base + Vector2(0, 6), 30, 7)
	Art.poly(self, PackedVector2Array([base + Vector2(-22, 6), base + Vector2(22, 6), base + Vector2(12, -12), base + Vector2(-12, -12)]), Color("c8b48e"))
	Art.line(self, base + Vector2(0, -12), top + Vector2(0, 22), Art.INK, 9)
	Art.line(self, base + Vector2(0, -12), top + Vector2(0, 22), Color("b0895a"), 4)
	# the fork that holds a mirror
	Art.arc(self, top, 25, 0.25, PI - 0.25, Art.INK, 8)
	Art.arc(self, top, 25, 0.25, PI - 0.25, Color("b0895a"), 3.5)
	if has_mirror:
		Art.oval(self, top, 17, 22, Color("e8ac3a"), Art.INK, 3)
		Art.oval(self, top, 11, 16, Color("fff6d0"), Color("c98b2a"), 2)
		Art.line(self, top + Vector2(-5, 6), top + Vector2(5, -8), Color(1, 1, 1, 0.9), 3)


func _mirror_icon(ci: CanvasItem, c: Vector2, k: float) -> void:
	Art.box(ci, Rect2(c + Vector2(-6, 14) * k, Vector2(12, 30) * k), Color("b0895a"), 5 * k, Art.INK, maxf(2.0, 3.0 * k))
	Art.disc(ci, c + Vector2(0, -8) * k, 26 * k, Color("e8ac3a"), Art.INK, maxf(2.0, 3.0 * k))
	Art.disc(ci, c + Vector2(0, -8) * k, 18 * k, Color("fff6d0"), Color("c98b2a"), maxf(1.5, 2.0 * k))
	Art.line(ci, c + Vector2(-8, -2) * k, c + Vector2(6, -18) * k, Color(1, 1, 1, 0.95), maxf(2.0, 4.0 * k))


func draw_item(ci: CanvasItem, id: String, r: Rect2) -> void:
	var k := r.size.x / 70.0
	var c := r.get_center()
	match id:
		"ring":
			ci.draw_circle(c, 20 * k, Art.INK, false, 16 * k, true)
			ci.draw_circle(c, 20 * k, Art.GOLD, false, 10 * k, true)
			ci.draw_arc(c, 20 * k, PI * 1.1, PI * 1.6, 12, Color(1, 1, 0.85, 0.9), 3.5 * k, true)
		"mirror":
			_mirror_icon(ci, c + Vector2(0, -2) * k, k * 0.82)


func draw_clue(ci: CanvasItem, id: String, r: Rect2) -> void:
	match id:
		"tablet":
			var slab := Rect2(r.position + Vector2(30, 0), Vector2(660, 396))
			Art.box(ci, slab, Color("d8c7a2"), 26, Art.INK, 4, 8)
			Art.box(ci, slab.grow(-12), Color(0, 0, 0, 0), 18, Color("a8946e"), 3)
			Art.ctext(ci, Vector2(slab.get_center().x, slab.position.y + 50), "搬金环的规矩", 36, Color("6b4a1a"))
			var rules := ["一次只能搬一个金环。", "大环不能压在小环上面。", "把金环全部搬到最右边的柱子，机关就会打开。"]
			var y := slab.position.y + 92
			for i in rules.size():
				Art.disc(ci, Vector2(slab.position.x + 60, y + 20), 17, Art.GOLD, Art.INK, 3)
				Art.ctext(ci, Vector2(slab.position.x + 60, y + 20), str(i + 1), 24, Art.INK)
				y += Art.para(ci, Rect2(slab.position.x + 92, y, 350, 120), rules[i], 28, Art.INK) + 16
			# little picture: left peg full, right peg empty, arrow between
			var base := Vector2(slab.end.x - 190, slab.end.y - 70)
			Art.box(ci, Rect2(base.x - 16, base.y, 180, 14), Color("b8a37a"), 5, Art.INK, 3)
			for i in 3:
				Art.box(ci, Rect2(base.x + 10 + i * 60, base.y - 110, 8, 110), Color("b0895a"), 4, Art.INK, 2.5)
			for i in 4:
				var w := 54.0 - i * 10.0
				Art.box(ci, Rect2(base.x + 14 - w * 0.5, base.y - 20 - i * 19.0, w, 18), Art.GOLD, 8, Art.INK, 2.5)
			Art.arrow(ci, Vector2(base.x + 30, base.y - 136), Vector2(base.x + 134, base.y - 136), Art.RED.darkened(0.1), 6, 18)
		"carving":
			var wall := Rect2(r.position + Vector2(60, 0), Vector2(600, 396))
			Art.glow(ci, wall.get_center(), 420, Color(1, 0.93, 0.55, 0.45))
			Art.box(ci, wall, Color("f7e3a4"), 18, Art.INK, 4, 8)
			Art.box(ci, wall.grow(-10), Color(0, 0, 0, 0), 12, Color("d9b45c"), 3)
			_equations(ci, wall.grow(-24), Color("5a3d14"))
