extends "res://scripts/puzzle_base.gd"
## Measuring jugs, any 2-4 of them. Pouring always goes on until the source is empty or
## the target is full - there are no marks in between, so planning is everything.
## params:
##   caps    capacity of each jug in litres (2-4 jugs, 1-20 litres), e.g. [8, 5, 3]
##   start   litres in each jug at the start, e.g. [8, 0, 0]
##   goal    {"amount": x}  some jug holds exactly x litres, or
##           {"state": [4, 4, 0]}  exactly these contents (shown as red marks on the jugs)
##   tap     true: a jug can be filled from the tap ("装满" button)
##   sink    true: a jug can be poured away ("倒掉" button)
##   title, help
## How to play: tap a jug to pick it up, then tap another jug to pour into it (tap the
## same jug again to put it down). With a jug picked up, "装满" / "倒掉" act on it.
## actions: ["jug", i], "fill", "empty"

const FLOOR_Y := 404.0
const JUG_W := 116.0

var caps: Array = []
var start: Array = []
var goal := {}
var tap := false
var sink := false
var cur: Array = []
var sel := -1
var moves := 0
var _show: Array = []
var _last_t := 0.0


func setup() -> void:
	caps = params.get("caps", [8, 5, 3])
	start = params.get("start", [8, 0, 0])
	goal = params.get("goal", {"state": [4, 4, 0]})
	tap = bool(params.get("tap", false))
	sink = bool(params.get("sink", false))
	title = params.get("title", "分水")
	help = params.get("help", "点一个瓶子，再点另一个瓶子，就把水倒过去（倒到满或倒空为止）")
	size_px = Vector2(1040, 570)
	can_reset = true
	live = true
	reset()
	_show = cur.map(func(v: int) -> float: return float(v))


func reset() -> void:
	cur = start.map(func(v: Variant) -> int: return int(v))
	sel = -1
	moves = 0


static func reached(state: Array, g: Dictionary) -> bool:
	if g.has("amount"):
		return state.has(int(g.amount))
	var want: Array = g.get("state", [])
	if want.size() != state.size():
		return false
	for i in want.size():
		if int(want[i]) != int(state[i]):
			return false
	return true


## Every move from a state: [[move, next_state], ...]; move = ["pour", i, j] / ["fill", i] / ["empty", i].
static func next_moves(state: Array, c: Array, can_fill: bool, can_empty: bool) -> Array:
	var out: Array = []
	for i in c.size():
		for j in c.size():
			if i == j:
				continue
			var amt := mini(int(state[i]), int(c[j]) - int(state[j]))
			if amt > 0:
				var s := state.duplicate()
				s[i] -= amt
				s[j] += amt
				out.append([["pour", i, j], s])
		if can_fill and int(state[i]) < int(c[i]):
			var s2 := state.duplicate()
			s2[i] = int(c[i])
			out.append([["fill", i], s2])
		if can_empty and int(state[i]) > 0:
			var s3 := state.duplicate()
			s3[i] = 0
			out.append([["empty", i], s3])
	return out


## Shortest list of moves to the goal (breadth-first); [] when unreachable or already there.
static func shortest(p: Dictionary) -> Array:
	var c: Array = p.get("caps", [])
	var s0: Array = Array(p.get("start", [])).map(func(v: Variant) -> int: return int(v))
	var g: Dictionary = p.get("goal", {})
	var can_fill := bool(p.get("tap", false))
	var can_empty := bool(p.get("sink", false))
	var prev := {str(s0): null}
	var queue: Array = [s0]
	var head := 0
	while head < queue.size():
		var s: Array = queue[head]
		head += 1
		if reached(s, g):
			var path: Array = []
			var key := str(s)
			while prev[key] != null:
				path.push_front(prev[key][1])
				key = prev[key][0]
			return path
		for mv: Array in next_moves(s, c, can_fill, can_empty):
			var k: String = str(mv[1])
			if not prev.has(k):
				prev[k] = [str(s), mv[0]]
				queue.append(mv[1])
	return []


static func fewest_moves(p: Dictionary) -> int:
	if reached(Array(p.get("start", [])), p.get("goal", {})):
		return 0
	var path := shortest(p)
	return path.size() if not path.is_empty() else -1


func auto_steps() -> Array:
	var steps: Array = []
	for mv: Array in shortest(params if not params.is_empty() else {"caps": caps, "start": start, "goal": goal, "tap": tap, "sink": sink}):
		steps.append(["jug", int(mv[1])])
		match mv[0]:
			"pour":
				steps.append(["jug", int(mv[2])])
			"fill":
				steps.append("fill")
			"empty":
				steps.append("empty")
	return steps


func act(action: Variant) -> void:
	if action is Array and action[0] == "jug":
		var i: int = action[1]
		if sel < 0:
			sel = i
			Audio.sfx("tap")
		elif sel == i:
			sel = -1
			Audio.sfx("tap", 0.8)
		else:
			var amt := mini(int(cur[sel]), int(caps[i]) - int(cur[i]))
			if amt <= 0:
				say("%s，倒不进去。" % ("这个瓶子是空的" if int(cur[sel]) == 0 else "那个瓶子已经满了"), "think")
				sel = -1
				return
			cur[sel] -= amt
			cur[i] += amt
			_did_move()
	elif action == "fill" or action == "empty":
		if sel < 0:
			say("先点一个瓶子，再按“%s”。" % ("装满" if action == "fill" else "倒掉"), "think")
			return
		if action == "fill":
			if int(cur[sel]) >= int(caps[sel]):
				say("这个瓶子已经是满的了。", "think")
				return
			cur[sel] = int(caps[sel])
		else:
			if int(cur[sel]) == 0:
				say("这个瓶子本来就是空的。", "think")
				return
			cur[sel] = 0
		_did_move()


func _did_move() -> void:
	sel = -1
	moves += 1
	Audio.sfx("water")
	if reached(cur, goal):
		finish()


# ---------------------------------------------------------------------- drawing

func _jug_x(i: int) -> float:
	var n := caps.size()
	var area := 720.0
	return 60.0 + area * (i + 0.5) / n


func _unit() -> float:
	var biggest := 1
	for c in caps:
		biggest = maxi(biggest, int(c))
	return minf(30.0, 236.0 / biggest)


## Glass jug standing on pos (bottom centre), unit px per litre.
static func draw_jug(ci: CanvasItem, pos: Vector2, w: float, unit: float, capacity: int, amount: float, picked: bool) -> void:
	var h := capacity * unit + 18.0
	var body := Rect2(pos.x - w * 0.5, pos.y - h, w, h)
	if picked:
		Art.box(ci, body.grow(10), Color(Art.GOLD, 0.35), 18)
	Art.arc(ci, Vector2(body.end.x - 2, body.position.y + h * 0.4), minf(28.0, h * 0.25), -PI * 0.5, PI * 0.5, Art.INK, 14)
	Art.arc(ci, Vector2(body.end.x - 2, body.position.y + h * 0.4), minf(28.0, h * 0.25), -PI * 0.5, PI * 0.5, Color("dff1fb"), 7)
	Art.tri(ci, body.position + Vector2(2, 0), body.position + Vector2(-14, -2), body.position + Vector2(2, 18), Color("dff1fb"), Art.INK, 3)
	Art.box(ci, body, Color(0.88, 0.96, 1.0, 0.92), 12, Art.GOLD if picked else Art.INK, 5 if picked else 3)
	if amount > 0.03:
		var wh := amount * unit
		var water := Rect2(body.position.x + 5, pos.y - 5 - wh, w - 10, wh)
		Art.box(ci, water, Color("5bb8f0"), minf(8.0, wh * 0.5))
		ci.draw_rect(Rect2(water.position, Vector2(water.size.x, minf(wh, 4.0))), Color("a9dcfb"))
	for i in range(1, capacity + 1):
		var y := pos.y - 5 - i * unit
		Art.line(ci, Vector2(body.position.x + 4, y), Vector2(body.position.x + (22.0 if i % 5 == 0 else 14.0), y), Color(Art.INK, 0.8), 2)


func paint(ci: Control) -> void:
	var dt := clampf(t - _last_t, 0.0, 0.1)
	_last_t = t
	for i in cur.size():
		_show[i] = move_toward(float(_show[i]), float(cur[i]), dt * 12.0)
	var unit := _unit()
	var w := minf(JUG_W, 700.0 / caps.size() - 60.0)
	Art.box(ci, Rect2(40, FLOOR_Y, 760, 12), Color("c9a25f"), 6, Art.INK, 3)
	var want: Array = goal.get("state", [])
	for i in caps.size():
		var pos := Vector2(_jug_x(i), FLOOR_Y)
		draw_jug(ci, pos, w, unit, int(caps[i]), float(_show[i]), sel == i)
		var h := int(caps[i]) * unit + 18.0
		Art.ctext(ci, Vector2(pos.x, pos.y - h - 30), "%d 升的瓶" % int(caps[i]), 22, Art.INK)
		Art.ctext(ci, Vector2(pos.x, FLOOR_Y + 36), "有 %d 升" % int(cur[i]), 26, Color("2f6fa8"))
		if not want.is_empty():
			var gy := FLOOR_Y - 5 - int(want[i]) * unit
			Art.line(ci, Vector2(pos.x - w * 0.5 - 18, gy), Vector2(pos.x + w * 0.5 + 6, gy), Color(Art.RED, 0.9), 4)
			Art.ctext(ci, Vector2(pos.x - w * 0.5 - 30, gy - 14), str(int(want[i])), 20, Art.RED)
		zone(Rect2(pos.x - w * 0.5 - 30, FLOOR_Y - h - 50, w + 60, h + 106), ["jug", i])
	if sel >= 0:
		Art.ctext(ci, Vector2(420, 474), "点另一个瓶子把水倒过去，或者再点一下放下", 20, Color("7a6a8c"))
	var bx := 230.0
	if tap:
		button(ci, Rect2(bx, 494, 160, 60), "装满", "fill", Color("8fd0ff"), 28)
		bx += 190
	if sink:
		button(ci, Rect2(bx, 494, 160, 60), "倒掉", "empty", Art.CREAM, 28)
	# goal card
	var card := Rect2(820, 128, 190, 330)
	Art.box(ci, card, Color(1, 1, 1, 0.7), 18, Color(Art.INK, 0.35), 2)
	Art.ctext(ci, Vector2(card.get_center().x, card.position.y + 32), "目标", 28, Art.RED)
	var gtext := ""
	if goal.has("amount"):
		gtext = "让某一个瓶子里正好有 %d 升水" % int(goal.amount)
	else:
		var parts: Array = []
		for i in want.size():
			parts.append("%d 升瓶：%d 升" % [int(caps[i]), int(want[i])])
		gtext = "\n".join(parts)
	Art.para(ci, Rect2(card.position + Vector2(14, 58), Vector2(card.size.x - 28, 140)), gtext, 22, Art.INK, Art.C)
	Art.line(ci, card.position + Vector2(20, 206), card.position + Vector2(card.size.x - 20, 206), Color(Art.INK, 0.25), 2)
	Art.ctext(ci, Vector2(card.get_center().x, card.position.y + 236), "已经倒了", 22, Color("7a6a8c"))
	Art.ctext(ci, Vector2(card.get_center().x, card.position.y + 280), "%d 次" % moves, 40, Art.INK)


static func check_params(p: Dictionary) -> Array:
	var errors: Array = []
	var c: Array = p.get("caps", [])
	var s0: Array = p.get("start", [])
	var g: Dictionary = p.get("goal", {})
	if c.size() < 2 or c.size() > 4:
		errors.append("2-4 jugs please")
	if s0.size() != c.size():
		errors.append("start needs one amount per jug")
	for i in mini(c.size(), s0.size()):
		if int(c[i]) < 1 or int(c[i]) > 20:
			errors.append("jug %d: capacity must be 1-20" % i)
		if int(s0[i]) < 0 or int(s0[i]) > int(c[i]):
			errors.append("jug %d starts with more than it holds" % i)
	if not g.has("amount") and not g.has("state"):
		errors.append("goal needs amount or state")
	if g.has("state") and Array(g.state).size() != c.size():
		errors.append("goal state needs one amount per jug")
	if not errors.is_empty():
		return errors
	if reached(s0, g):
		errors.append("the start already reaches the goal")
	elif shortest(p).is_empty():
		errors.append("the goal cannot be reached")
	return errors


static func samples() -> Array:
	return [
		{"caps": [8, 5, 3], "start": [8, 0, 0], "goal": {"state": [4, 4, 0]}, "title": "平分 8 升"},
		{"caps": [12, 8, 5], "start": [12, 0, 0], "goal": {"state": [6, 6, 0]}, "title": "平分 12 升"},
		{"caps": [10, 7, 3], "start": [10, 0, 0], "goal": {"state": [5, 5, 0]}, "title": "平分 10 升"},
		{"caps": [12, 10, 7, 5], "start": [12, 0, 0, 0], "goal": {"state": [6, 0, 6, 0]}, "title": "四个瓶子"},
		{"caps": [9, 4], "start": [0, 0], "goal": {"amount": 6}, "tap": true, "sink": true, "title": "量出 6 升"},
	]
