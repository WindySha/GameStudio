extends "res://scripts/puzzle_base.gd"
## Draw a constellation in one stroke: walk along every line exactly once.
## The figure has two stars with an odd number of lines (the bottom corners), so a full
## stroke has to start at one of them and ends at the other.
## actions: ["star", index]  (the first tap chooses the start, later taps walk a line)

## Stars: 0 top, 1 left shoulder, 2 right shoulder, 3 bottom left, 4 bottom right, 5 centre.
const STARS := [Vector2(290, 166), Vector2(150, 286), Vector2(430, 286), Vector2(150, 494), Vector2(430, 494), Vector2(290, 390)]
const LINES := [[0, 1], [0, 2], [1, 2], [1, 3], [2, 4], [3, 4], [1, 5], [2, 5], [3, 5], [4, 5]]
## One complete stroke (the stars to tap, start included).
const DEMO := [3, 1, 0, 2, 1, 5, 2, 4, 5, 3, 4]

var cur := -1
var used: Array = []
var trail: Array = []


func setup() -> void:
	title = "一笔画星座"
	help = "一笔画完所有的线：每条线都要走到，而且只能走一次"
	size_px = Vector2(900, 560)
	can_reset = true
	live = true
	reset()


func reset() -> void:
	cur = -1
	trail = []
	used = []
	used.resize(LINES.size())
	used.fill(false)


func auto_steps() -> Array:
	var steps: Array = []
	for index in DEMO:
		steps.append(["star", int(index)])
	return steps


func act(action: Variant) -> void:
	if not (action is Array) or action[0] != "star":
		return
	var index: int = int(action[1])
	if cur < 0:
		cur = index
		trail = [index]
		Audio.sfx("switch")
		return
	if index == cur:
		return
	var line := line_between(cur, index)
	if line < 0:
		wrong("这两颗星星之间没有线，要沿着线走。")
		return
	if used[line]:
		wrong("这条线已经画过了，每条线只能走一次。")
		return
	used[line] = true
	cur = index
	trail.append(index)
	Audio.sfx("switch", 1.0 + 0.05 * trail.size())
	if not used.has(false):
		finish()
	elif _stuck():
		say("走不下去了，可是还有线没画到。点左上角的圆箭头重来，换一颗星星出发试试！", "think")


func _stuck() -> bool:
	for i in LINES.size():
		if not used[i] and (int(LINES[i][0]) == cur or int(LINES[i][1]) == cur):
			return false
	return true


# ------------------------------------------------------------------------ rules

## Index of the line joining two stars, or -1.
static func line_between(a: int, b: int) -> int:
	for i in LINES.size():
		var l: Array = LINES[i]
		if (int(l[0]) == a and int(l[1]) == b) or (int(l[0]) == b and int(l[1]) == a):
			return i
	return -1


## Counts, per start star, the strokes that cover every line (depth-first search).
static func _count_strokes(at: int, done: Array, left: int) -> int:
	if left == 0:
		return 1
	var total := 0
	for i in LINES.size():
		if done[i]:
			continue
		var l: Array = LINES[i]
		var next := -1
		if int(l[0]) == at:
			next = int(l[1])
		elif int(l[1]) == at:
			next = int(l[0])
		if next >= 0:
			done[i] = true
			total += _count_strokes(next, done, left - 1)
			done[i] = false
	return total


static func selftest() -> Array:
	var errors: Array = []
	var good_starts: Array = []
	for start in STARS.size():
		var done: Array = []
		done.resize(LINES.size())
		done.fill(false)
		if _count_strokes(start, done, LINES.size()) > 0:
			good_starts.append(start)
	if good_starts != [3, 4]:
		errors.append("a full stroke should be possible only from stars 3 and 4, found %s" % str(good_starts))
	# the stored demonstration is a real stroke
	var seen := {}
	for i in range(1, DEMO.size()):
		var line := line_between(int(DEMO[i - 1]), int(DEMO[i]))
		if line < 0:
			errors.append("demo step %d walks where there is no line" % i)
		elif seen.has(line):
			errors.append("demo step %d repeats a line" % i)
		seen[line] = true
	if seen.size() != LINES.size():
		errors.append("the demo covers %d of %d lines" % [seen.size(), LINES.size()])
	return errors


# --------------------------------------------------------------------- drawing

func paint(ci: Control) -> void:
	var sky := Rect2(36, TOP + 6, 508, 436)
	Art.box(ci, sky, Color("141a3c"), 24, Art.INK, 4)
	for i in 46:
		var p := sky.position + Vector2(20 + Art.rnd(i * 3 + 5) * (sky.size.x - 40), 20 + Art.rnd(i * 3 + 6) * (sky.size.y - 40))
		ci.draw_circle(p, 1.2 + Art.rnd(i * 9) * 1.8, Color(1, 1, 1, 0.25 + 0.4 * Art.rnd(i * 11)))
	for i in LINES.size():
		var a: Vector2 = STARS[int(LINES[i][0])]
		var b: Vector2 = STARS[int(LINES[i][1])]
		if used[i]:
			Art.line(ci, a, b, Color(1, 0.8, 0.25, 0.3), 20)
			Art.line(ci, a, b, Art.GOLD, 8)
		else:
			Art.line(ci, a, b, Color(1, 1, 1, 0.32), 5)
	for i in STARS.size():
		var c: Vector2 = STARS[i]
		var here := i == cur
		if here:
			Art.glow(ci, c, 70 + sin(t * 5.0) * 8.0, Color(1, 0.85, 0.3, 0.7))
			Art.ring(ci, c, 40 + sin(t * 5.0) * 3.0, Color(1, 1, 1, 0.85), 4)
		Art.star(ci, c, 31 if here else 25, Art.GOLD if here or trail.has(i) else Art.CREAM, Art.INK, 3)
		zone(Rect2(c - Vector2(44, 44), Vector2(88, 88)), ["star", i])
	var left := used.count(false)
	var tx := 574.0
	Art.para(ci, Rect2(tx, TOP + 12, 292, 180), "从一颗星星出发，沿着线走到下一颗星星。\n走过的线会变成金色，不能再走第二次。", 24, Art.INK)
	Art.box(ci, Rect2(tx, TOP + 206, 292, 92), Color("fff0a8"), 20, Art.INK, 3)
	Art.ctext(ci, Vector2(tx + 146, TOP + 252), "还剩 %d 条线" % left, 36, Art.INK)
	var status := "点一颗星星，从它出发" if cur < 0 else "点一颗连着线的星星"
	if cur >= 0 and left > 0 and _stuck():
		status = "走不下去了，重来试试"
	Art.para(ci, Rect2(tx, TOP + 322, 292, 90), status, 26, Color("7a6a8c"), Art.C)
