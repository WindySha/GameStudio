extends "res://scripts/puzzle_base.gd"
## Gear train: connect the motor (left) to the clock (right) by putting the right gear on
## each of the three axles, then choose which way the motor must turn.
## Neighbouring gears mesh only when their two radii add up to the distance between their
## centres, so exactly one arrangement works: large, small, medium.
## params: big (bool) the large gear is in the tray; winder (bool) the motor has been wound
## actions: ["take", size] / ["peg", index] / ["dir", 1 or -1] / "start"
## (size 1 = small, 2 = medium, 3 = large; direction 1 = clockwise)

const U := 36.0                                   # pixels per unit of radius
const TOOTH := 7.0
const MOTOR_R := 2
const CLOCK_R := 3
const MOTOR_POS := Vector2(120, 326)
const LINKS: Array[int] = [5, 4, 3, 5]            # centre distances: motor-1, 1-2, 2-3, 3-clock
const LINK_DEG: Array[float] = [-25.0, 30.0, -20.0, 15.0]
const ANSWER: Array[int] = [3, 1, 2]
const COLORS := {1: Color("ff9f43"), 2: Color("5cc46b"), 3: Color("4d8fe8")}
const NAMES := {1: "小", 2: "中", 3: "大"}
const STEEL := Color("c9ced6")

var has_big := true
var has_winder := true
var pegs: Array = [0, 0, 0]          # gear size on each axle, 0 = empty
var sel := 0                         # tray gear picked up
var dir := 0                         # chosen motor direction
var running := 0                     # 1 forwards, -1 the wrong way round
var spin := 0.0
var _stop_at := 0.0


func setup() -> void:
	has_big = bool(params.get("big", true))
	has_winder = bool(params.get("winder", true))
	title = "齿轮墙"
	help = "相邻的齿轮要正好咬合：不能挤在一起，也不能碰不到"
	size_px = Vector2(1040, 570)
	can_reset = true
	live = true
	reset()
	if not has_big:
		say("齿轮盘里只有两个齿轮，好像还少一个大的。", "think")
	elif not has_winder:
		say("马达的发条松了。齿轮可以先装上，不过要找到发条钥匙才能开动。", "think")


func reset() -> void:
	pegs = [0, 0, 0]
	sel = 0
	dir = 0
	running = 0
	spin = 0.0


func auto_steps() -> Array:
	var steps: Array = []
	for i in 3:
		steps.append(["take", ANSWER[i]])
		steps.append(["peg", i])
	steps.append(["dir", 1])
	steps.append("start")
	return steps


func act(action: Variant) -> void:
	if action is Array:
		match action[0]:
			"take":
				var size: int = action[1]
				if _in_tray(size):
					sel = 0 if sel == size else size
					Audio.sfx("tap", 1.2)
			"peg":
				var i: int = action[1]
				if int(pegs[i]) > 0:
					pegs[i] = 0
					dir = 0
					running = 0
					Audio.sfx("move")
				elif sel > 0:
					pegs[i] = sel
					sel = 0
					Audio.sfx("move")
					_after_place()
				else:
					say("先在右边的齿轮盘里点一个齿轮，再点这根轴。")
			"dir":
				if fits(pegs):
					dir = int(action[1])
					Audio.sfx("switch")
	elif action == "start":
		if not fits(pegs):
			return
		if not has_winder:
			wrong("马达没上发条，转不起来。先去找发条钥匙吧！")
		elif dir == 0:
			say("先选一选：马达往哪边转？")
		elif dir < 0:
			running = -1
			_stop_at = t + 1.8
			Audio.sfx("gear", 0.8)
			wrong("哎呀，大钟倒着走了！相邻的两个齿轮，转的方向总是相反的。再想想马达该往哪边转。")
		else:
			running = 1
			Audio.sfx("gear")
			finish()


func _after_place() -> void:
	if fits(pegs):
		say("咬合得刚刚好！现在选一选马达往哪边转，再按“开动”。", "happy")
	elif not pegs.has(0):
		say("还没有全部咬合：有的挤在一起，有的碰不到。换换位置试试。", "think")
	elif not has_big and pegs.has(1) and pegs.has(2):
		say("还空着一根轴，齿轮盘里却没有齿轮了……少了一个大齿轮。", "think")


func _in_tray(size: int) -> bool:
	return (size != 3 or has_big) and not pegs.has(size)


func _process(delta: float) -> void:
	super(delta)
	if running != 0:
		spin += delta * 1.7 * running
		if running < 0 and not done and t > _stop_at:
			running = 0


func paint(ci: Control) -> void:
	var plate := Rect2(26, 112, 786, 350)
	Art.box(ci, plate, Color("39456b"), 18, Art.INK, 3)
	for corner: Vector2 in [Vector2(46, 132), Vector2(792, 132), Vector2(46, 442), Vector2(792, 442)]:
		Art.disc(ci, corner, 6, Color("5a6894"), Art.INK, 2)
	var c := centres()
	draw_train(ci, MOTOR_POS, 1.0, pegs, spin)
	# motor: red cap, the chosen direction
	Art.disc(ci, c[0], 22, Art.RED, Art.INK, 3)
	if dir != 0:
		turn_arrow(ci, c[0], 46, dir > 0, Art.INK, 5.0)
	Art.ctext(ci, c[0] + Vector2(0, 104), "马达", 26, Art.CREAM)
	# clock gear: little clock face and the direction it has to turn
	var k: Vector2 = c[4]
	Art.disc(ci, k, 30, Art.CREAM, Art.INK, 3)
	Art.line(ci, k, k + Vector2(0, -19), Art.INK, 4)
	Art.line(ci, k, k + Vector2(13, 6), Art.INK, 4)
	turn_arrow(ci, k, 62, true, Art.RED if running < 0 else Art.INK, 6.0)
	Art.ctext(ci, Vector2(656, 150), "大钟：要顺时针转", 26, Art.CREAM)
	# axles
	for i in 3:
		var p: Vector2 = c[i + 1]
		var size: int = pegs[i]
		if size > 0:
			var half := maxf(44.0, size * U * 0.62)
			zone(Rect2(p - Vector2(half, half), Vector2(half, half) * 2.0), ["peg", i])
		else:
			if sel > 0:
				Art.ring(ci, p, sel * U, Color(1, 1, 1, 0.28 + 0.2 * sin(t * 5.0)), 3)
			Art.ring(ci, p, 26.0 + (sin(t * 4.0) * 3.0 if sel > 0 else 0.0), Color(1, 1, 1, 0.5), 3)
			zone(Rect2(p - Vector2(44, 44), Vector2(88, 88)), ["peg", i])

	# tray
	var tray := Rect2(828, 112, 196, 350)
	Art.box(ci, tray, Color("e9dcc0"), 18, Art.INK, 3)
	Art.ctext(ci, Vector2(tray.get_center().x, 132), "齿轮盘", 24, Color("7a6a8c"))
	var slots := {1: Rect2(840, 150, 172, 76), 2: Rect2(840, 232, 172, 96), 3: Rect2(840, 334, 172, 120)}
	for size: int in [1, 2, 3]:
		var slot: Rect2 = slots[size]
		var gc := Vector2(slot.position.x + 64, slot.get_center().y)
		if _in_tray(size):
			var chosen := sel == size
			if chosen:
				Art.glow(ci, gc, size * U * 0.5 + 44, Color(Art.GOLD, 0.9))
			Art.box(ci, slot, Color(1, 1, 1, 0.75), 14, Art.GOLD if chosen else Color(Art.INK, 0.35), 5 if chosen else 2)
			draw_gear(ci, gc, size * U * 0.5, size * 8, 0.0, COLORS[size], TOOTH * 0.5)
			Art.ctext(ci, Vector2(slot.end.x - 28, slot.get_center().y), NAMES[size], 30)
			zone(slot, ["take", size])
		else:
			Art.box(ci, slot, Color(0, 0, 0, 0.05), 14, Color(Art.INK, 0.2), 2)
			if size == 3 and not has_big:
				Art.ring(ci, gc, size * U * 0.5, Color(Art.INK, 0.25), 3)
				Art.ctext(ci, gc, "?", 40, Color(Art.INK, 0.35))

	# bottom strip
	if fits(pegs):
		Art.text(ci, Vector2(40, 517), "马达往哪边转？", 26)
		for d: int in [-1, 1]:
			var r := Rect2(244 if d < 0 else 464, 482, 204, 66)
			Art.slab(ci, r, Art.GOLD if dir == d else Art.CREAM, 18)
			turn_arrow(ci, Vector2(r.position.x + 40, r.get_center().y + 2), 16, d > 0, Art.INK, 4.0, -230.0, 250.0)
			Art.ctext(ci, Vector2(r.position.x + 124, r.get_center().y), "顺时针" if d > 0 else "逆时针", 28)
			zone(r.grow(4), ["dir", d])
		button(ci, Rect2(838, 480, 176, 68), "开动", "start", Art.GREEN, 34)
	else:
		Art.para(ci, Rect2(40, 472, 770, 84), "把齿轮装到三根轴上，让它们一个咬住一个，把马达和大钟连起来。先点右边的齿轮，再点一根轴；点一下装好的齿轮可以取下来。",
			24, Color("6b5f7a"), Art.L, true)


# ----------------------------------------------------------- shared geometry and drawing

## True when the three gear sizes mesh everywhere along the chain.
static func fits(sizes: Array) -> bool:
	var r: Array[int] = [MOTOR_R, int(sizes[0]), int(sizes[1]), int(sizes[2]), CLOCK_R]
	for i in 4:
		if r[i] <= 0 or r[i + 1] <= 0 or r[i] + r[i + 1] != LINKS[i]:
			return false
	return true


## Centres of motor, axle 1, 2, 3 and the clock gear, in panel pixels.
static func centres() -> Array[Vector2]:
	var pts: Array[Vector2] = [MOTOR_POS]
	var p := MOTOR_POS
	for i in 4:
		var a := deg_to_rad(LINK_DEG[i])
		p += Vector2(cos(a), sin(a)) * (LINKS[i] * U)
		pts.append(p)
	return pts


## Rotation that makes gear B's teeth sit in the gaps of gear A (alpha = direction A -> B).
static func mesh_angle(angle_a: float, alpha: float, teeth_a: int, teeth_b: int) -> float:
	var ua := (angle_a - alpha) * teeth_a / TAU
	return alpha + PI + (0.5 - ua) * TAU / teeth_b


## Rotation of all five gears for a motor angle. A link that does not mesh passes no motion on.
static func chain_angles(motor_angle: float, sizes: Array) -> Array[float]:
	var r: Array[int] = [MOTOR_R, int(sizes[0]), int(sizes[1]), int(sizes[2]), CLOCK_R]
	var pts := centres()
	var out: Array[float] = [motor_angle]
	for i in 4:
		if r[i] > 0 and r[i + 1] > 0 and r[i] + r[i + 1] == LINKS[i]:
			out.append(mesh_angle(out[i], (pts[i + 1] - pts[i]).angle(), r[i] * 8, r[i + 1] * 8))
		else:
			out.append(0.0)
	return out


static func gear_pts(c: Vector2, radius: float, teeth: int, angle: float, tooth: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var pitch := TAU / teeth
	for i in teeth:
		var a := angle + i * pitch
		pts.append(c + Vector2.from_angle(a - 0.30 * pitch) * (radius - tooth))
		pts.append(c + Vector2.from_angle(a - 0.17 * pitch) * (radius + tooth))
		pts.append(c + Vector2.from_angle(a + 0.17 * pitch) * (radius + tooth))
		pts.append(c + Vector2.from_angle(a + 0.30 * pitch) * (radius - tooth))
	return pts


static func draw_gear(ci: CanvasItem, c: Vector2, radius: float, teeth: int, angle: float, col: Color, tooth := TOOTH) -> void:
	Art.poly(ci, gear_pts(c, radius, teeth, angle, tooth), col, Art.INK, clampf(radius * 0.06, 1.5, 3.0))
	Art.disc(ci, c, radius * 0.66, col.darkened(0.13), col.darkened(0.4), clampf(radius * 0.04, 1.0, 2.0))
	var holes := 3 if radius < 50.0 else (4 if radius < 90.0 else 6)
	for i in holes:
		Art.disc(ci, c + Vector2.from_angle(angle + TAU * i / holes) * radius * 0.42, radius * 0.11, col.darkened(0.48), Art.CLEAR, 0)
	Art.disc(ci, c, maxf(3.0, radius * 0.15), Color("f1ede0"), Art.INK, clampf(radius * 0.05, 1.0, 2.5))


## Curved arrow around c. Clockwise is the way a clock's hands go round on the screen.
static func turn_arrow(ci: CanvasItem, c: Vector2, radius: float, clockwise: bool, col: Color, w := 5.0,
		from_deg := -150.0, sweep_deg := 120.0) -> void:
	var a0 := deg_to_rad(from_deg)
	var a1 := a0 + deg_to_rad(sweep_deg)
	var head := w * 2.6
	var gap := head * 0.8 / radius
	var tip_a := a1 if clockwise else a0
	if clockwise:
		Art.arc(ci, c, radius, a0, a1 - gap, col, w)
	else:
		Art.arc(ci, c, radius, a0 + gap, a1, col, w)
	var normal := Vector2.from_angle(tip_a)
	var tangent := Vector2(-normal.y, normal.x) * (1.0 if clockwise else -1.0)
	var base := c + normal * radius - tangent * head * 0.8
	ci.draw_colored_polygon(PackedVector2Array([base + tangent * head * 1.1, base - normal * head * 0.75, base + normal * head * 0.75]), col)


## The whole train, also used small on the room's wall: origin = motor centre, k = scale.
static func draw_train(ci: CanvasItem, origin: Vector2, k: float, sizes: Array, motor_angle: float) -> void:
	var pts := centres()
	var ang := chain_angles(motor_angle, sizes)
	var r: Array[int] = [MOTOR_R, int(sizes[0]), int(sizes[1]), int(sizes[2]), CLOCK_R]
	for i: int in [0, 4, 1, 2, 3]:
		var c: Vector2 = origin + (pts[i] - MOTOR_POS) * k
		if r[i] <= 0:
			Art.disc(ci, c, maxf(7.0, 13.0 * k), STEEL, Art.INK, maxf(2.0, 3.0 * k))
			Art.disc(ci, c, maxf(2.5, 5.0 * k), Color("7d8596"), Art.CLEAR, 0)
			continue
		var col: Color = STEEL if i == 0 else (Art.GOLD if i == 4 else COLORS[r[i]])
		draw_gear(ci, c, r[i] * U * k, r[i] * 8, ang[i], col, TOOTH * k)


static func selftest() -> Array:
	var errors: Array = []
	var good: Array = []
	for a: int in [1, 2, 3]:
		for b: int in [1, 2, 3]:
			for c: int in [1, 2, 3]:
				if a != b and b != c and a != c and fits([a, b, c]):
					good.append([a, b, c])
	if good.size() != 1 or good[0] != [ANSWER[0], ANSWER[1], ANSWER[2]]:
		errors.append("gears: expected exactly one meshing arrangement %s, found %s" % [str(ANSWER), str(good)])
	if fits([0, 0, 0]) or fits([1, 2, 0]):
		errors.append("gears: an unfinished train counts as meshing")
	var pts := centres()
	var radii: Array[int] = [MOTOR_R, ANSWER[0], ANSWER[1], ANSWER[2], CLOCK_R]
	for i in 4:
		if absf(pts[i].distance_to(pts[i + 1]) - LINKS[i] * U) > 0.01:
			errors.append("gears: link %d has the wrong length" % i)
	for i in 5:
		for j in range(i + 2, 5):
			if pts[i].distance_to(pts[j]) < (radii[i] + radii[j]) * U + TOOTH * 2.0 + 4.0:
				errors.append("gears: gears %d and %d collide in the solution" % [i, j])
		if pts[i].x - radii[i] * U - TOOTH < 30.0 or pts[i].x + radii[i] * U + TOOTH > 808.0 \
				or pts[i].y - radii[i] * U - TOOTH < 116.0 or pts[i].y + radii[i] * U + TOOTH > 458.0:
			errors.append("gears: gear %d leaves the plate" % i)
	# neighbours turn opposite ways, so gear 5 (the clock) turns the same way as gear 1 (the motor)
	var before := chain_angles(0.0, ANSWER)
	var after := chain_angles(0.01, ANSWER)
	for i in 5:
		var turn := after[i] - before[i]
		if (turn > 0.0) != (i % 2 == 0) or is_zero_approx(turn):
			errors.append("gears: gear %d turns the wrong way" % i)
	# teeth really interleave at every contact
	for i in 4:
		var alpha := (pts[i + 1] - pts[i]).angle()
		var ua := (before[i] - alpha) * radii[i] * 8 / TAU
		var ub := (before[i + 1] - alpha - PI) * radii[i + 1] * 8 / TAU
		if absf(fposmod(ua + ub, 1.0) - 0.5) > 0.001:
			errors.append("gears: teeth of link %d do not interleave" % i)
	return errors
