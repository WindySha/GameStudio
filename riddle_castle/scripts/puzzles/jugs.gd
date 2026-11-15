extends "res://scripts/puzzle_base.gd"
## The classic measuring puzzle: with a 5-litre and a 3-litre jug, get exactly 4 litres
## into the big one. Fill, empty, or pour one jug into the other until it is full.
## actions: "fillA", "fillB", "emptyA", "emptyB", "AtoB", "BtoA"   (A = 5 l, B = 3 l)

const CAP_A := 5
const CAP_B := 3
const GOAL := 4
const MOVES := ["fillA", "fillB", "emptyA", "emptyB", "AtoB", "BtoA"]
const SOLUTION := ["fillA", "AtoB", "emptyB", "AtoB", "fillA", "AtoB"]
const LITRE := 54.0                 # height of one litre at scale 1

var a := 0
var b := 0
var moves := 0
var _show_a := 0.0
var _show_b := 0.0


func setup() -> void:
	title = "量出 4 升水"
	help = "两个瓶子倒来倒去，让大瓶里正好有 4 升水"
	size_px = Vector2(960, 560)
	can_reset = true
	live = true
	reset()


func reset() -> void:
	a = 0
	b = 0
	moves = 0


func auto_steps() -> Array:
	return SOLUTION.duplicate()


## One move on a state (x = litres in the big jug, y = litres in the small jug).
static func apply(state: Vector2i, move: String) -> Vector2i:
	var x := state.x
	var y := state.y
	match move:
		"fillA":
			x = CAP_A
		"fillB":
			y = CAP_B
		"emptyA":
			x = 0
		"emptyB":
			y = 0
		"AtoB":
			var poured := mini(x, CAP_B - y)
			x -= poured
			y += poured
		"BtoA":
			var poured2 := mini(y, CAP_A - x)
			y -= poured2
			x += poured2
	return Vector2i(x, y)


func act(action: Variant) -> void:
	var next := apply(Vector2i(a, b), str(action))
	if next == Vector2i(a, b):
		Audio.sfx("tap")
		return
	a = next.x
	b = next.y
	moves += 1
	Audio.sfx("water", 1.0 + 0.04 * (moves % 4))
	if a == GOAL:
		finish()
	elif moves == 12:
		say("倒了好多次啦。想一想：5 升倒满 3 升，大瓶里会剩下几升？", "think")


func _process(delta: float) -> void:
	super(delta)
	var k := minf(1.0, delta * 8.0)
	_show_a = lerpf(_show_a, float(a), k)
	_show_b = lerpf(_show_b, float(b), k)


func paint(ci: Control) -> void:
	var floor_y := 412.0
	var ax := 240.0
	var bx := 590.0
	# table line
	Art.box(ci, Rect2(60, floor_y, 660, 12), Color("c9a25f"), 6, Art.INK, 3)
	draw_jug(ci, Vector2(ax, floor_y), 1.0, CAP_A, _show_a)
	draw_jug(ci, Vector2(bx, floor_y), 1.0, CAP_B, _show_b)
	# the goal mark on the big jug
	var goal_y := floor_y - 5.0 - GOAL * LITRE
	Art.arrow(ci, Vector2(ax - 138, goal_y), Vector2(ax - 84, goal_y), Art.RED, 5, 14)
	Art.ctext(ci, Vector2(ax - 150, goal_y - 24), "目标", 22, Art.RED)

	Art.ctext(ci, Vector2(ax, floor_y + 34), "大瓶 5 升：现在有 %d 升" % a, 22, Art.INK)
	Art.ctext(ci, Vector2(bx, floor_y + 34), "小瓶 3 升：现在有 %d 升" % b, 22, Art.INK)
	button(ci, Rect2(ax - 114, 468, 108, 56), "装满", "fillA", Color("8fd0ff"), 26)
	button(ci, Rect2(ax + 6, 468, 108, 56), "倒掉", "emptyA", Art.CREAM, 26)
	button(ci, Rect2(bx - 114, 468, 108, 56), "装满", "fillB", Color("8fd0ff"), 26)
	button(ci, Rect2(bx + 6, 468, 108, 56), "倒掉", "emptyB", Art.CREAM, 26)

	# pouring between the jugs
	var mid := (ax + bx) * 0.5 + 19.0
	button(ci, Rect2(mid - 71, 150, 142, 60), "倒进小瓶", "AtoB", Art.GOLD, 25)
	Art.arrow(ci, Vector2(mid - 46, 230), Vector2(mid + 46, 230), Art.INK, 5, 14)
	button(ci, Rect2(mid - 71, 318, 142, 60), "倒进大瓶", "BtoA", Art.GOLD, 25)
	Art.arrow(ci, Vector2(mid + 46, 398), Vector2(mid - 46, 398), Art.INK, 5, 14)

	# info card
	var card := Rect2(746, 128, 188, 300)
	Art.box(ci, card, Color(1, 1, 1, 0.65), 18, Color(Art.INK, 0.35), 2)
	Art.ctext(ci, Vector2(card.get_center().x, card.position.y + 34), "目标", 26, Art.RED)
	Art.para(ci, Rect2(card.position + Vector2(16, 58), Vector2(156, 80)), "大瓶里正好\n4 升水", 26, Art.INK, Art.C)
	Art.line(ci, card.position + Vector2(20, 148), card.position + Vector2(168, 148), Color(Art.INK, 0.25), 2)
	Art.ctext(ci, Vector2(card.get_center().x, card.position.y + 180), "已经倒了", 22, Color("7a6a8c"))
	Art.ctext(ci, Vector2(card.get_center().x, card.position.y + 222), "%d 次" % moves, 40, Art.INK)
	Art.para(ci, Rect2(card.position + Vector2(14, 252), Vector2(160, 44)), "最少 6 次就够", 20, Color("9a8aa8"), Art.C)


## Glass jug standing on pos (bottom centre). k = 1: one litre is LITRE px high.
## amount may be fractional while the water level is animating.
static func draw_jug(ci: CanvasItem, pos: Vector2, k: float, capacity: int, amount: float, numbers := true) -> void:
	var w := (150.0 if capacity >= 5 else 124.0) * k
	var unit := LITRE * k
	var h := capacity * unit + 24.0 * k
	var body := Rect2(pos.x - w * 0.5, pos.y - h, w, h)
	var line_w := maxf(2.0, 4.0 * k)
	# handle and spout
	Art.arc(ci, Vector2(body.end.x - 2 * k, body.position.y + h * 0.42), 30 * k, -PI * 0.5, PI * 0.5, Art.INK, maxf(4.0, 16.0 * k))
	Art.arc(ci, Vector2(body.end.x - 2 * k, body.position.y + h * 0.42), 30 * k, -PI * 0.5, PI * 0.5, Color("dff1fb"), maxf(1.5, 8.0 * k))
	Art.tri(ci, body.position + Vector2(2 * k, 0), body.position + Vector2(-16 * k, -2 * k), body.position + Vector2(2 * k, 20 * k), Color("dff1fb"), Art.INK, line_w)
	Art.box(ci, body, Color(0.88, 0.96, 1.0, 0.92), 14 * k, Art.INK, line_w)
	if amount > 0.03:
		var wh := amount * unit
		var water := Rect2(body.position.x + 5 * k, pos.y - 5 * k - wh, w - 10 * k, wh)
		Art.box(ci, water, Color("5bb8f0"), minf(9 * k, wh * 0.5))
		ci.draw_rect(Rect2(water.position, Vector2(water.size.x, minf(wh, maxf(2.0, 5 * k)))), Color("a9dcfb"))
	for i in range(1, capacity + 1):
		var y := pos.y - 5 * k - i * unit
		Art.line(ci, Vector2(body.position.x + 4 * k, y), Vector2(body.position.x + 30 * k, y), Art.INK, maxf(1.5, 3.0 * k))
		if numbers and k >= 0.6:
			Art.text(ci, Vector2(body.position.x + 38 * k, y), str(i), int(24 * k), Art.INK)


static func selftest() -> Array:
	var errors: Array = []
	# breadth-first search over every reachable state
	var start := Vector2i(0, 0)
	var dist := {start: 0}
	var queue: Array = [start]
	var best := -1
	while not queue.is_empty():
		var state: Vector2i = queue.pop_front()
		if state.x == GOAL:
			best = int(dist[state])
			break
		for move in MOVES:
			var next := apply(state, move)
			if not dist.has(next):
				dist[next] = int(dist[state]) + 1
				queue.append(next)
	if best != SOLUTION.size():
		errors.append("shortest solution is %d moves, the scripted one has %d" % [best, SOLUTION.size()])
	var s := start
	for i in SOLUTION.size():
		var before := s
		s = apply(s, SOLUTION[i])
		if s == before:
			errors.append("scripted move %s does nothing" % SOLUTION[i])
		if s.x == GOAL and i < SOLUTION.size() - 1:
			errors.append("scripted solution reaches the goal before its last move")
	if s.x != GOAL:
		errors.append("scripted solution ends with %d litres" % s.x)
	return errors
