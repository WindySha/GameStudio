extends "res://scripts/room_kit.gd"
## Room 14 - the old mine tunnel (chapter three, ages 12 and up).
## Lantern board (lights-out 4 x 4, six taps) -> the tunnel is lit and a crystal vein shows.
## Rail map (number-jump maze 6 x 6, 11 jumps) -> the cart rolls into the buffer, a crate
## breaks: pickaxe. Pickaxe on the vein -> four crystals crack open, a digit in each.
## Miner's locker (code-breaking, 4 digits from 3 clue rows) -> fuse + the miner's note:
## "the lift code: the crystals' digits, in the order of the lift buttons' colours".
## Fuse in the control box -> the buttons light up red, yellow, green, blue -> 3 6 8 1.
## Red herrings: the old badge No. 4719, and the locker's own code 8914.

const Lights = preload("res://scripts/puzzles/lights.gd")
const JumpMaze = preload("res://scripts/puzzles/jump_maze.gd")
const Codebreak = preload("res://scripts/puzzles/codebreak.gd")

const LANTERNS := {"n": 4, "presses": [3, 8, 9, 10, 11, 12], "title": "矿灯板",
	"color": Color("ffcf5a"), "help": "点一盏矿灯，它和上下左右的灯都会变。把十六盏灯全点亮！"}
const RAILS := {"title": "矿车轨道图", "min_steps": 11, "start": [0, 4],
	"help": "道岔上的数字是矿车要跑的格数，只能直着跑。把矿车开到宝石那一格！",
	"grid": [[4, 4, 3, 3, 2, 4], [3, 2, 4, 2, 4, 0], [1, 2, 4, 3, 2, 3], [3, 4, 4, 4, 3, 5], [4, 1, 2, 2, 2, 1], [4, 3, 2, 3, 1, 3]]}
const LOCKER := {"length": 4, "symbols": 10, "distinct": true, "secret": [8, 9, 1, 4],
	"title": "矿工的柜子", "rows": [[[9, 7, 4, 8], 0, 3], [[4, 7, 1, 8], 1, 2], [[1, 7, 2, 4], 1, 1]]}
## The crystals in the vein, left to right: [colour name, colour, digit inside].
const CRYSTALS := [["绿", Color("4fcf6f"), 8], ["红", Color("e84a4a"), 3], ["蓝", Color("4a8ae8"), 1], ["黄", Color("f2c632"), 6]]
## The lift buttons from top to bottom (indices into CRYSTALS).
const BUTTONS := [1, 3, 0, 2]
const LIFT_CODE := [3, 6, 8, 1]
const BADGE := 4719


func room_items() -> Dictionary:
	return {
		"pick": {"name": "矿镐", "desc": "一把结实的矿镐，镐头有点生锈了。"},
		"fuse": {"name": "保险丝", "desc": "一截玻璃管保险丝，上面写着“电梯”。"},
	}


func room_clues() -> Dictionary:
	return {"badge": "地上的旧工牌", "note": "矿工的字条", "crystals": "矿脉里的矿石", "panel": "电梯控制盒"}


func intro() -> String:
	return "这是一条废弃的矿道，黑乎乎的，只有几盏矿灯在闪。尽头有一部旧电梯——得想办法让它动起来。"


func setup() -> void:
	animated = true
	add_spot("lanterns", Rect2(140, 60, 250, 210))
	add_spot("vein", Rect2(420, 70, 290, 150))
	add_spot("railmap", Rect2(140, 300, 190, 200))
	add_spot("cart", Rect2(360, 360, 220, 150))
	add_spot("locker", Rect2(700, 220, 130, 290))
	add_spot("helmet", Rect2(840, 420, 90, 80))
	add_spot("badge", Rect2(600, 548, 100, 60))
	add_spot("panel", Rect2(880, 230, 70, 140))
	add_spot("lift", Rect2(960, 90, 205, 410))


func on_tap(id: String) -> void:
	match id:
		"lanterns":
			if on("lit"):
				say("十六盏矿灯全亮着，矿道亮堂堂的。")
			else:
				open_puzzle("res://scripts/puzzles/lights.gd", LANTERNS, func() -> void:
					turn_on("lit")
					say("矿灯全亮了！石壁上露出一条闪闪发光的矿脉。", "wow"))
		"vein":
			if on("cracked"):
				show_clue("crystals")
			elif on("lit"):
				say("石壁里嵌着四块彩色矿石：绿、红、蓝、黄。它们包在石头里，得想办法敲开。", "think")
			else:
				say("这里黑漆漆的，好像有什么东西在闪，可是看不清。", "think")
		"railmap":
			if on("rails_done"):
				say("轨道图上的道岔都扳好了。")
			else:
				open_puzzle("res://scripts/puzzles/jump_maze.gd", RAILS, func() -> void:
					turn_on("rails_done")
					sfx("gear")
					give("pick")
					say("矿车“哐当哐当”冲到轨道尽头，撞翻了一个木箱，滚出来一把【矿镐】！", "wow"))
		"cart":
			say("一辆旧矿车停在铁轨上。旁边的木牌上画着轨道图。" if not on("rails_done") else "矿车停在轨道尽头，车斗里装满了石头。")
		"locker":
			if on("locker_open"):
				show_clue("note")
			else:
				open_puzzle("res://scripts/puzzles/codebreak.gd", LOCKER, func() -> void:
					turn_on("locker_open")
					sfx("open")
					give("fuse")
					say("柜门开了！里面有一截【保险丝】和一张字条。", "happy")
					clues.append("note")
					changed())
		"helmet":
			say("一顶矿工安全帽，帽子上的灯早就不亮了。上面写着：“安全第一”。")
		"badge":
			show_clue("badge")
		"panel":
			if on("power"):
				show_clue("panel")
			else:
				say("电梯旁边的控制盒打开着，里面空了一格，标着“保险丝”。", "think")
		"lift":
			if not on("power"):
				sfx("wrong")
				say("电梯一点动静都没有——没有电。旁边的控制盒好像少了什么。", "think")
			else:
				lock(LIFT_CODE, "电梯密码", func() -> void:
					turn_on("lift_open")
					sfx("unlock")
					say("电梯“嗡”地一声启动了，铁栅门拉开了！", "happy")
					escape(), "四个转轮旁边画着四种颜色", _color_label)


func on_use(item: String, id: String) -> bool:
	if item == "pick" and id == "vein":
		if not on("lit"):
			say("太黑了，看不清矿脉在哪里，先把矿灯都点亮吧。", "think")
			return true
		drop("pick")
		turn_on("cracked")
		sfx("pop")
		say("叮叮当当——四块矿石都敲开了，每一块里面都藏着一个数字！", "wow")
		show_clue("crystals")
		return true
	if item == "fuse" and (id == "panel" or id == "lift"):
		drop("fuse")
		turn_on("power")
		sfx("switch")
		say("保险丝装好了！控制盒上四个彩色按钮从上到下亮了起来。", "happy")
		show_clue("panel")
		return true
	return false


func _color_label(ci: CanvasItem, index: int, c: Vector2) -> void:
	Art.disc(ci, c, 24, Art.CREAM, Art.INK, 3)
	draw_crystal(ci, c, 0.55, CRYSTALS[BUTTONS[index]][1])


func hints() -> Array:
	return [
		{"done": on("lit"), "spot": "lanterns", "puzzle": "lights", "auto": true, "tips": [
			"矿道太黑了。左边木板上挂着十六盏矿灯，点开把它们全点亮。",
			"一盏灯会带着上下左右的邻居一起变。办法：先只管第一行，然后用第二行去补第一行的灭灯，第三行补第二行……最后一行不对，就回头换一种第一行的点法。",
			"依次点：第一行最右边；第三行四盏全点；第四行最左边。"]},
		{"done": on("rails_done"), "spot": "railmap", "puzzle": "jump_maze", "auto": true, "tips": [
			"矿车旁边的木牌上是轨道图。数字是矿车要跑的格数，只能上下左右直着跑。",
			"从宝石往回想：哪些格子能一下跳到宝石？宝石左边隔两格的“2”就能。再找能跳到那一格的格子……",
			"路线一共 11 步：往上到顶，右 4 格，左 2 格，右 3 格，下 4 格，下 1 格，左 3 格，左 2 格，上 4 格，右 3 格，最后右 2 格到宝石。"]},
		{"done": on("cracked"), "spot": "vein", "tips": [
			"矿灯照亮了石壁上的矿脉。用矿镐把矿石敲开：先点矿镐，再点矿脉。"]},
		{"done": on("locker_open"), "spot": "locker", "puzzle": "codebreak", "auto": true, "tips": [
			"柜子上有三行旧记录。实心灯 = 数字和位置都对；空心灯 = 有这个数字，但位置不对。",
			"先看第一行：9、7、4、8 里有三个在密码里，可是位置全不对。再用第二、三行确定哪个数字在哪一位。别忘了你也可以自己试，柜子会亮灯告诉你结果。",
			"密码是 8914。"]},
		{"done": on("power"), "spot": "panel", "tips": ["电梯没电。把柜子里的保险丝装进控制盒：先点保险丝，再点控制盒。"]},
		{"done": on("lift_open"), "spot": "lift", "puzzle": "code_lock", "auto": true, "tips": [
			"工牌上的号码和柜子的密码，都不是电梯的密码！矿工的字条说：按电梯按钮的颜色顺序，读出矿石里的数字。",
			"控制盒上的按钮从上到下是：红、黄、绿、蓝。再看矿石：红色矿石里是 3……",
			"红 3、黄 6、绿 8、蓝 1。电梯密码是 3681。"]},
	]


func walkthrough() -> Array:
	return [
		["tap", "badge"], ["tap", "lanterns"], ["solve"], ["tap", "railmap"], ["solve"],
		["use", "pick", "vein"], ["tap", "locker"], ["solve"], ["use", "fuse", "panel"],
		["tap", "lift"], ["solve"],
	]


static func selftest() -> Array:
	var errors: Array = []
	var code: Array = []
	for b: int in BUTTONS:
		code.append(int(CRYSTALS[b][2]))
	if code != LIFT_CODE:
		errors.append("room14: the buttons read %s, the lift code is %s" % [str(code), str(LIFT_CODE)])
	var vein: Array = CRYSTALS.map(func(c: Array) -> int: return int(c[2]))
	if vein == LIFT_CODE:
		errors.append("room14: the vein order already gives the code, the button twist is lost")
	if LOCKER.secret == LIFT_CODE or str(BADGE) == "".join(LIFT_CODE.map(func(d: int) -> String: return str(d))):
		errors.append("room14: a red herring is the real code")
	for line in Lights.check_params(LANTERNS):
		errors.append("room14 lanterns: " + line)
	if Lights.fewest_taps(4, LANTERNS.presses, "plus") != LANTERNS.presses.size():
		errors.append("room14: the lantern board has a shorter solution than planned")
	for line in JumpMaze.check_params(RAILS):
		errors.append("room14 rails: " + line)
	for line in Codebreak.check_params(LOCKER):
		errors.append("room14 locker: " + line)
	return errors


# --------------------------------------------------------------------- drawing

func draw_room() -> void:
	backdrop("cave", Color("4a3a30"), "dirt", Color("5a4632"), 500.0, 14)
	# timber frames
	for x in [400.0, 690.0, 940.0]:
		Art.wood(self, Rect2(x, 40, 22, 460), Color("6b4a2a"), 22, true, int(x))
		draw_rect(Rect2(x, 40, 22, 460), Art.INK, false, 2.0)
	Art.wood(self, Rect2(-640, 24, 2560, 26), Color("6b4a2a"), 26, false, 14)
	draw_rect(Rect2(-640, 22, 2560, 4), Art.INK)
	_rails()
	_vein()
	_lantern_board()
	_rail_map()
	_locker()
	_helmet()
	_cart()
	_lift()
	_panel()
	_badge()
	if not on("lit"):
		draw_rect(Rect2(-640, -400, 2560, 1200), Color(0.03, 0.02, 0.06, 0.42))
		Art.glow(self, Vector2(265, 160), 200, Color(1, 0.8, 0.4, 0.18))


func _rails() -> void:
	for y in [520.0, 556.0]:
		Art.line(self, Vector2(300, y), Vector2(900, y), Color("4a4a52"), 7)
		Art.line(self, Vector2(300, y - 2), Vector2(900, y - 2), Color("9a9aa8"), 2)
	for i in 16:
		var x := 310.0 + i * 38
		Art.box(self, Rect2(x, 512, 12, 52), Color("5a3a22"), 2, Art.INK, 1.5)
	Art.box(self, Rect2(890, 500, 30, 66), Color("c0392b"), 4, Art.INK, 3)
	for k in 3:
		Art.line(self, Vector2(892, 508 + k * 20), Vector2(918, 516 + k * 20), Art.WHITE, 4)


func _vein() -> void:
	var lit := on("lit")
	var seam := PackedVector2Array([Vector2(430, 140), Vector2(480, 104), Vector2(560, 120), Vector2(640, 92), Vector2(700, 130), Vector2(650, 176), Vector2(560, 160), Vector2(480, 186)])
	Art.poly(self, seam, Color("3a2c24") if lit else Color("2a2018"), Art.INK, 3)
	for i in CRYSTALS.size():
		var c := Vector2(470 + i * 64, 140 + (i % 2) * 8)
		var col: Color = CRYSTALS[i][1]
		if not lit:
			draw_crystal(self, c, 0.8, col.darkened(0.7))
			continue
		if on("cracked"):
			Art.glow(self, c, 40, Color(col, 0.5))
			draw_crystal(self, c, 0.95, col)
			Art.ctext(self, c + Vector2(0, 2), str(CRYSTALS[i][2]), 24, Art.WHITE, Art.INK, 5)
		else:
			Art.oval(self, c, 26, 22, Color("6a5a4a"), Art.INK, 2.5)
			draw_crystal(self, c + Vector2(0, -4), 0.55, col)
			Art.sparkle(self, c + Vector2(12, -14), 5 + sin(t * 4.0 + i) * 2.0, Color(1, 1, 1, 0.9))


static func draw_crystal(ci: CanvasItem, c: Vector2, s: float, col: Color) -> void:
	var pts := PackedVector2Array([c + Vector2(0, -30) * s, c + Vector2(18, -10) * s, c + Vector2(14, 22) * s,
		c + Vector2(-14, 22) * s, c + Vector2(-18, -10) * s])
	Art.poly(ci, pts, col, Art.INK, maxf(1.5, 2.5 * s))
	Art.line(ci, c + Vector2(0, -30) * s, c + Vector2(0, 22) * s, col.lightened(0.3), maxf(1.0, 2.0 * s))
	Art.line(ci, c + Vector2(-18, -10) * s, c + Vector2(18, -10) * s, col.darkened(0.2), maxf(1.0, 2.0 * s))


func _lantern_board() -> void:
	var r := Rect2(150, 70, 230, 190)
	Art.wood(self, r, Color("7a5530"), 46, false, 3)
	draw_rect(r, Art.INK, false, 3.0)
	var lit_cells: Array = [] if on("lit") else Lights.start_state(4, LANTERNS.presses, "plus")
	for i in 16:
		var c := r.position + Vector2(30 + (i % 4) * 57, 26 + (i / 4) * 46)
		var lit_now: bool = on("lit") or bool(lit_cells[i])
		Art.line(self, c + Vector2(0, -16), c + Vector2(0, -10), Art.INK, 2)
		if lit_now:
			Art.glow(self, c, 26, Color(1, 0.8, 0.4, 0.55))
		Art.box(self, Rect2(c + Vector2(-9, -10), Vector2(18, 22)), Color("ffcf5a") if lit_now else Color("4a4440"), 4, Art.INK, 2)
	glint(Vector2(r.end.x - 4, r.position.y + 4), not on("lit"))


func _rail_map() -> void:
	var r := Rect2(150, 310, 170, 140)
	Art.line(self, Vector2(r.get_center().x, r.end.y), Vector2(r.get_center().x, 500), Color("5a3a22"), 10)
	Art.box(self, r, Color("d9c8a0"), 6, Art.INK, 3)
	for k in 6:
		Art.line(self, r.position + Vector2(14, 16 + k * 22), r.position + Vector2(r.size.x - 14, 16 + k * 22), Color("9a8a6a"), 2)
		Art.line(self, r.position + Vector2(16 + k * 28, 12), r.position + Vector2(16 + k * 28, r.size.y - 12), Color("9a8a6a"), 2)
	Art.path(self, PackedVector2Array([r.position + Vector2(18, 100), r.position + Vector2(18, 16), r.position + Vector2(130, 16), r.position + Vector2(130, 40), r.position + Vector2(156, 40)]), Art.RED, 3)
	draw_crystal(self, r.position + Vector2(156, 38), 0.3, Color("4fcf6f"))
	glint(Vector2(r.end.x - 4, r.position.y + 4), not on("rails_done"))


func _cart() -> void:
	var x := 380.0 if not on("rails_done") else 736.0
	var r := Rect2(x, 420, 150, 80)
	Art.poly(self, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), Vector2(r.end.x - 16, r.end.y), Vector2(r.position.x + 16, r.end.y)]), Color("7a7a86"), Art.INK, 3)
	for k in 3:
		Art.line(self, Vector2(r.position.x + 10 + k * 4, r.position.y + 20 + k * 20), Vector2(r.end.x - 10 - k * 4, r.position.y + 20 + k * 20), Color("5a5a66"), 3)
	for p in [Vector2(r.position.x + 36, r.end.y + 6), Vector2(r.end.x - 36, r.end.y + 6)]:
		Art.disc(self, p, 14, Color("3a3a42"), Art.INK, 3)
		Art.disc(self, p, 5, Color("9a9aa8"), Art.INK, 2)
	if on("rails_done"):
		for i in 5:
			Art.disc(self, Vector2(r.position.x + 30 + i * 22, r.position.y - 6 + (i % 2) * 4), 12, Color("6a5a4a"), Art.INK, 2)
		# the crate the cart knocked over, in pieces on the ground
		Art.box(self, Rect2(640, 470, 40, 30), Color("a87440"), 2, Art.INK, 2)
		Art.line(self, Vector2(616, 500), Vector2(650, 486), Color("a87440"), 6)
		Art.line(self, Vector2(690, 498), Vector2(716, 492), Color("a87440"), 6)


func _locker() -> void:
	var r := Rect2(710, 230, 110, 270)
	Art.shadow(self, Vector2(r.get_center().x, r.end.y + 2), 66, 8)
	Art.box(self, r, Color("5a7a6a"), 6, Art.INK, 3)
	if on("locker_open"):
		Art.box(self, r.grow(-8), Color("1e2a26"), 4, Art.INK, 2)
		Art.poly(self, PackedVector2Array([Vector2(r.end.x - 8, r.position.y + 8), Vector2(r.end.x + 30, r.position.y + 18), Vector2(r.end.x + 30, r.end.y - 18), Vector2(r.end.x - 8, r.end.y - 8)]), Color("6a8a7a"), Art.INK, 3)
		Art.box(self, Rect2(r.position.x + 20, r.position.y + 40, 60, 10), Color("8a8a8a"), 2, Art.INK, 2)
		return
	for k in 4:
		Art.line(self, Vector2(r.position.x + 30, r.position.y + 24 + k * 10), Vector2(r.end.x - 30, r.position.y + 24 + k * 10), Art.INK, 3)
	Art.box(self, Rect2(r.position.x + 22, r.position.y + 120, 66, 40), Color("c9a25f"), 5, Art.INK, 2.5)
	for i in 4:
		Art.box(self, Rect2(r.position.x + 27 + i * 15, r.position.y + 126, 12, 28), Art.WHITE, 3, Art.INK, 1.5)
	for i in 3:
		Art.disc(self, Vector2(r.position.x + 36 + i * 20, r.position.y + 176), 5, Art.GOLD, Art.INK, 1.5)
	glint(Vector2(r.end.x - 6, r.position.y + 8))


func _helmet() -> void:
	Props.barrel(self, Rect2(850, 440, 70, 60), Color("6a4a2a"))
	var c := Vector2(885, 436)
	Art.poly(self, Art.oval_pts(c, 32, 26).slice(18, 36), Color("f2c632"), Art.INK, 3)
	Art.box(self, Rect2(c.x - 38, c.y - 2, 76, 8), Color("e0b020"), 3, Art.INK, 2)
	Art.disc(self, c + Vector2(0, -16), 7, Color("c9ced6"), Art.INK, 2)


func _lift() -> void:
	var r := Rect2(972, 100, 182, 396)
	Art.box(self, r.grow(8), Color("3a3a42"), 6, Art.INK, 4)
	Art.grad(self, r, Color("2a2a32"), Color("3a3a44"))
	if on("power"):
		Art.glow(self, Vector2(r.get_center().x, r.position.y + 40), 90, Color(1, 0.95, 0.7, 0.35))
		Props.bulb(self, Vector2(r.get_center().x, r.position.y + 30), 10, true, Color("fff2b8"))
	var open := on("lift_open")
	var bars := 7
	for i in bars:
		var x := r.position.x + 12 + i * 26
		if open:
			x = r.position.x + 8 + i * 6
		Art.line(self, Vector2(x, r.position.y + 50), Vector2(x, r.end.y - 6), Art.INK, 7)
		Art.line(self, Vector2(x, r.position.y + 50), Vector2(x, r.end.y - 6), Color("8a8a96"), 3)
	Art.line(self, Vector2(r.position.x, r.position.y + 50), Vector2(r.end.x, r.position.y + 50), Color("6a6a76"), 8)
	# cable going up
	Art.line(self, Vector2(r.get_center().x, -40), Vector2(r.get_center().x, r.position.y - 8), Art.INK, 4)


func _panel() -> void:
	var r := Rect2(890, 246, 50, 116)
	Art.box(self, r, Color("6a6a76"), 6, Art.INK, 3)
	for i in 4:
		var col: Color = CRYSTALS[BUTTONS[i]][1]
		var c := Vector2(r.get_center().x, r.position.y + 20 + i * 25)
		if on("power"):
			Art.glow(self, c, 18, Color(col, 0.6))
			Art.disc(self, c, 8, col, Art.INK, 2)
		else:
			Art.disc(self, c, 8, Color("3a3a42"), Art.INK, 2)


func _badge() -> void:
	draw_set_transform(Vector2(650, 580), 0.25, Vector2.ONE)
	Art.box(self, Rect2(-30, -18, 60, 36), Color("e8e0c8"), 4, Art.INK, 2)
	Art.box(self, Rect2(-24, -12, 18, 22), Color("9ab0c8"), 2, Art.INK, 1.5)
	Art.line(self, Vector2(0, -6), Vector2(22, -6), Color(Art.INK, 0.5), 2)
	Art.line(self, Vector2(0, 4), Vector2(18, 4), Color(Art.INK, 0.5), 2)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	glint(Vector2(680, 566), not clues.has("badge"))


func draw_item(ci: CanvasItem, id: String, r: Rect2) -> void:
	var k := r.size.x / 70.0
	var c := r.get_center()
	match id:
		"pick":
			Art.line(ci, c + Vector2(-20, 24) * k, c + Vector2(10, -10) * k, Color("8a5a3a"), 7 * k)
			Art.poly(ci, PackedVector2Array([c + Vector2(-14, -26) * k, c + Vector2(4, -16) * k, c + Vector2(26, -2) * k, c + Vector2(30, 4) * k, c + Vector2(6, -8) * k, c + Vector2(-16, -20) * k]), Color("9a9aa8"), Art.INK, 2)
		"fuse":
			Art.box(ci, Rect2(c + Vector2(-24, -9) * k, Vector2(48, 18) * k), Color(0.8, 0.9, 1.0, 0.6), 6, Art.INK, 2)
			Art.box(ci, Rect2(c + Vector2(-30, -10) * k, Vector2(10, 20) * k), Color("c9ced6"), 2, Art.INK, 2)
			Art.box(ci, Rect2(c + Vector2(20, -10) * k, Vector2(10, 20) * k), Color("c9ced6"), 2, Art.INK, 2)
			Art.line(ci, c + Vector2(-20, 0) * k, c + Vector2(20, 0) * k, Art.ORANGE, 2)


func draw_clue(ci: CanvasItem, id: String, r: Rect2) -> void:
	match id:
		"badge":
			var b := Rect2(r.get_center().x - 230, r.position.y + 60, 460, 270)
			Art.box(ci, b, Color("e8e0c8"), 16, Art.INK, 3, 6)
			Art.box(ci, Rect2(b.position + Vector2(30, 40), Vector2(130, 170)), Color("9ab0c8"), 8, Art.INK, 2)
			Art.disc(ci, b.position + Vector2(95, 100), 30, Color("ffd9b0"), Art.INK, 2)
			Art.text(ci, b.position + Vector2(190, 70), "黑石矿 · 矿工证", 28)
			Art.text(ci, b.position + Vector2(190, 130), "姓名：老石头", 26)
			Art.text(ci, b.position + Vector2(190, 180), "编号：No.%d" % BADGE, 26, Color("3a6ad0"))
			Art.ctext(ci, Vector2(r.get_center().x, r.end.y - 30), "一张掉在地上的旧工牌。", 22, Color("7a6a8c"))
		"note":
			var n := Rect2(r.get_center().x - 280, r.position.y + 20, 560, 350)
			Art.box(ci, n, Color("efe6cc"), 8, Art.INK, 3, 6)
			Art.para(ci, Rect2(n.position + Vector2(40, 40), Vector2(480, 260)),
				"我总记不住电梯的密码，\n干脆把四个数字藏进了矿石里。\n开电梯时，按控制盒上按钮的颜色顺序，\n从上往下读出矿石里的数字就行。", 28, Art.INK)
			Art.text(ci, n.position + Vector2(380, 310), "——老石头", 26, Color("8a6a4a"))
		"crystals":
			var p := Rect2(r.position + Vector2(40, 30), Vector2(640, 330))
			Art.box(ci, p, Color("3a2c24"), 14, Art.INK, 3, 6)
			for i in CRYSTALS.size():
				var c := p.position + Vector2(100 + i * 146, 150)
				var col: Color = CRYSTALS[i][1]
				Art.glow(ci, c, 70, Color(col, 0.45))
				draw_crystal(ci, c, 2.2, col)
				Art.ctext(ci, c + Vector2(0, 6), str(CRYSTALS[i][2]), 54, Art.WHITE, Art.INK, 8)
				Art.ctext(ci, c + Vector2(0, 110), "%s色" % CRYSTALS[i][0], 26, Art.CREAM)
		"panel":
			var pr := Rect2(r.get_center().x - 120, r.position.y + 10, 240, 380)
			Art.box(ci, pr, Color("6a6a76"), 16, Art.INK, 3, 6)
			Art.ctext(ci, Vector2(pr.get_center().x, pr.position.y + 34), "电梯控制盒", 26, Art.CREAM)
			for i in 4:
				var col: Color = CRYSTALS[BUTTONS[i]][1]
				var c := Vector2(pr.get_center().x, pr.position.y + 100 + i * 72)
				Art.glow(ci, c, 50, Color(col, 0.5))
				Art.disc(ci, c, 26, col, Art.INK, 3)
				Art.text(ci, c + Vector2(42, 0), "%d" % (i + 1), 24, Art.CREAM)
