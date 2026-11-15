extends "res://scripts/puzzle_base.gd"
## Tower of Hanoi with golden rings: move the whole stack from the left peg to the right
## peg, one ring at a time, never a bigger ring on a smaller one.
## params: count (number of rings, default 4)
## actions: ["peg", i] - the first tap lifts the top ring of a peg, the second drops it.

const PEG_X := [210.0, 450.0, 690.0]
const BASE_Y := 462.0
const RING_H := 46.0

var count := 4
var pegs: Array = [[], [], []]      # ring sizes, bottom first
var sel := -1                       # peg whose top ring is lifted (-1 = none)
var moves := 0


func setup() -> void:
	count = int(params.get("count", 4))
	title = params.get("title", "搬金环")
	help = params.get("help", "把金环全部搬到右边的柱子。一次搬一个，大环不能压小环。")
	size_px = Vector2(900, 560)
	can_reset = true
	reset()


func reset() -> void:
	var first: Array = []
	for ring_size in range(count, 0, -1):
		first.append(ring_size)
	pegs = [first, [], []]
	sel = -1
	moves = 0


func auto_steps() -> Array:
	var steps: Array = []
	for move in solution(count):
		steps.append(["peg", move[0]])
		steps.append(["peg", move[1]])
	return steps


## The shortest solution as [from, to] pairs.
static func solution(n: int) -> Array:
	var out: Array = []
	_plan(n, 0, 2, 1, out)
	return out


static func _plan(n: int, from: int, to: int, via: int, out: Array) -> void:
	if n == 0:
		return
	_plan(n - 1, from, via, to, out)
	out.append([from, to])
	_plan(n - 1, via, to, from, out)


func act(action: Variant) -> void:
	var i: int = action[1]
	var stack: Array = pegs[i]
	if sel < 0:
		if stack.is_empty():
			say("这根柱子是空的。先点一根有金环的柱子，把最上面的环拿起来。")
			return
		sel = i
		Audio.sfx("tap", 1.2)
		return
	if sel == i:
		sel = -1
		Audio.sfx("move")
		return
	var held: Array = pegs[sel]
	var ring: int = held.back()
	if not stack.is_empty() and int(stack.back()) < ring:
		sel = -1
		wrong("大环不能压在小环上面哦，换一根柱子放吧。")
		return
	held.pop_back()
	stack.append(ring)
	sel = -1
	moves += 1
	Audio.sfx("move")
	var goal: Array = pegs[2]
	if goal.size() == count:
		finish()


func paint(ci: Control) -> void:
	# stone base and pegs
	Art.shadow(ci, Vector2(450, BASE_Y + 34), 380, 14)
	for i in 3:
		var x: float = PEG_X[i]
		Art.box(ci, Rect2(x - 9, 196, 18, BASE_Y - 190), Color("b0895a"), 8, Art.INK, 3)
		Art.disc(ci, Vector2(x, 196), 13, Color("c9a25f"), Art.INK, 3)
	Art.box(ci, Rect2(80, BASE_Y, 740, 30), Color("c8b48e"), 10, Art.INK, 3)
	for i in 9:
		Art.line(ci, Vector2(120 + i * 82, BASE_Y + 8), Vector2(150 + i * 82, BASE_Y + 8), Color("a8946e"), 3)
	# rings
	for i in 3:
		var stack: Array = pegs[i]
		for k in stack.size():
			var lifted := i == sel and k == stack.size() - 1
			var y := 132.0 if lifted else BASE_Y - (k + 1) * RING_H
			_ring(ci, Vector2(PEG_X[i], y), int(stack[k]), lifted)
		zone(Rect2(PEG_X[i] - 120, TOP + 14, 240, 400), ["peg", i])
	# labels
	Art.ctext(ci, Vector2(PEG_X[0], BASE_Y + 54), "起点", 26, Color("7a6a8c"))
	Art.ctext(ci, Vector2(PEG_X[2] + 14, BASE_Y + 54), "终点", 26, Art.RED.darkened(0.15))
	Art.star(ci, Vector2(PEG_X[2] - 38, BASE_Y + 53), 13, Art.GOLD, Art.INK, 2.5)
	Art.ctext(ci, Vector2(PEG_X[1], BASE_Y + 54), "已搬 %d 步 · 最少 %d 步" % [moves, (1 << count) - 1], 24, Color("7a6a8c"))


func _ring(ci: CanvasItem, top_center: Vector2, ring: int, lifted: bool) -> void:
	var w := 76.0 + ring * 40.0
	var r := Rect2(top_center.x - w * 0.5, top_center.y + 2, w, RING_H - 4)
	if lifted:
		Art.glow(ci, r.get_center(), w * 0.75, Color(1, 0.95, 0.6, 0.7))
	var shade := 0.05 * (count - ring)
	Art.box(ci, r, Art.GOLD.darkened(0.18 - shade), 20, Art.INK, 3)
	Art.box(ci, Rect2(r.position + Vector2(8, 5), Vector2(w - 16, 12)), Color(1, 1, 0.85, 0.75), 6)
	Art.box(ci, Rect2(r.position + Vector2(14, RING_H - 17), Vector2(w - 28, 6)), Art.GOLD.darkened(0.38), 3)


## Rule check: the scripted solution is legal, minimal and really ends on the right peg.
static func selftest() -> Array:
	var errors: Array = []
	for n in [3, 4]:
		var first: Array = []
		for ring_size in range(n, 0, -1):
			first.append(ring_size)
		var state: Array = [first, [], []]
		var plan := solution(n)
		if plan.size() != (1 << n) - 1:
			errors.append("hanoi %d: solution has %d moves, expected %d" % [n, plan.size(), (1 << n) - 1])
		for index in plan.size():
			var move: Array = plan[index]
			var src: Array = state[move[0]]
			var dst: Array = state[move[1]]
			if src.is_empty():
				errors.append("hanoi %d: move %d lifts from an empty peg" % [n, index])
				break
			var ring: int = src.pop_back()
			if not dst.is_empty() and int(dst.back()) < ring:
				errors.append("hanoi %d: move %d puts a big ring on a small one" % [n, index])
				break
			dst.append(ring)
			var goal: Array = state[2]
			if goal.size() == n and index < plan.size() - 1:
				errors.append("hanoi %d: solved before the last move" % n)
		var last: Array = state[2]
		if last.size() != n:
			errors.append("hanoi %d: the solution does not finish on the right peg" % n)
	return errors
