extends "res://scripts/puzzle_base.gd"
## The night bridge: everybody must cross a rickety bridge, and there is only one lamp.
## At most "capacity" people walk together, at the speed of the slowest one, and nobody
## crosses in the dark - so someone has to bring the lamp back each time.
## params:
##   times      minutes each person needs to cross (3-6 people), e.g. [1, 2, 5, 10]
##   limit      the lamp's oil lasts this many minutes (check_params demands that it is
##              exactly the fastest possible total, so the puzzle is tight)
##   capacity   people on the bridge at once (default 2)
##   names      optional names, one per person (default: 小飞, 阿桃, 木木, 胖墩, 老钟, 豆豆)
##   title, help
## actions: ["p", i] (put person i on / off the bridge; only from the lamp's side), "go"

const NAMES := ["小飞", "阿桃", "木木", "胖墩", "老钟", "豆豆"]
const COLORS := [Color("ef5b5b"), Color("4d8fe8"), Color("5cc46b"), Color("ffb347"), Color("8a6fd6"), Color("3fb6b2")]
const SCENE := Rect2(24, 158, 992, 290)
const NEAR_X := 30.0
const FAR_X := 700.0
const BRIDGE_Y := 300.0

var times: Array = []
var limit := 17
var capacity := 2
var names: Array = []
var far: Array = []                 # true = on the far bank
var lamp := 0                       # 0 near bank, 1 far bank
var sel: Array = []                 # people standing on the bridge, ready to go
var elapsed := 0
var history: Array = []             # [people, minutes, direction]


func setup() -> void:
	times = params.get("times", [1, 2, 5, 10])
	limit = int(params.get("limit", 17))
	capacity = maxi(2, int(params.get("capacity", 2)))
	names = params.get("names", NAMES.slice(0, times.size()))
	title = params.get("title", "夜过吊桥")
	help = params.get("help", "桥上一次最多走 %d 个人，要拿着灯，按慢的人的速度走。灯油只够 %d 分钟！" % [capacity, limit])
	size_px = Vector2(1040, 570)
	can_reset = true
	live = true
	reset()


func reset() -> void:
	far = []
	far.resize(times.size())
	far.fill(false)
	lamp = 0
	sel = []
	elapsed = 0
	history = []


func auto_steps() -> Array:
	var steps: Array = []
	for group: Array in best_plan(times, capacity)[1]:
		for i in group:
			steps.append(["p", int(i)])
		steps.append("go")
	return steps


func act(action: Variant) -> void:
	if action is Array and action[0] == "p":
		var i: int = action[1]
		if int(far[i]) != lamp:
			say("灯在河的另一边，没有灯，%s可不敢摸黑过桥。" % names[i], "think")
			return
		if sel.has(i):
			sel.erase(i)
		elif sel.size() >= capacity:
			say("桥太旧了，一次最多只能走 %d 个人。" % capacity, "think")
			return
		else:
			sel.append(i)
		Audio.sfx("tap")
	elif action == "go":
		if sel.is_empty():
			say("先点一点要过桥的人，再按“过桥”。", "think")
			return
		var cost := 0
		for i in sel:
			cost = maxi(cost, int(times[i]))
			far[i] = not far[i]
		history.append([sel.duplicate(), cost, lamp])
		elapsed += cost
		lamp = 1 - lamp
		sel = []
		Audio.sfx("move")
		if elapsed > limit:
			wrong("一共走了 %d 分钟，可灯油只够 %d 分钟，灯灭啦！想想看：谁送灯回来最划算？" % [elapsed, limit])
			reset()
		elif not far.has(false):
			Audio.sfx("unlock")
			finish()


## [fewest minutes, groups crossing in order] by Dijkstra over (who is across, lamp side).
static func best_plan(t: Array, cap: int) -> Array:
	var n := t.size()
	var full := (1 << n) - 1
	var dist := {0: 0}
	var prev := {}
	var open := [0]
	while not open.is_empty():
		var best_i := 0
		for k in open.size():
			if int(dist[open[k]]) < int(dist[open[best_i]]):
				best_i = k
		var key: int = open[best_i]
		open.remove_at(best_i)
		var mask := key >> 1
		var side := key & 1
		if mask == full:
			var groups: Array = []
			var cur := key
			while prev.has(cur):
				groups.push_front(prev[cur][1])
				cur = prev[cur][0]
			return [int(dist[key]), groups]
		var here: Array = []
		for i in n:
			if ((mask >> i) & 1) == side:
				here.append(i)
		for group in _groups(here, cap):
			var m := 0
			var cost := 0
			for i in group:
				m |= 1 << i
				cost = maxi(cost, int(t[i]))
			var next := ((mask ^ m) << 1) | (1 - side)
			var d := int(dist[key]) + cost
			if not dist.has(next) or d < int(dist[next]):
				if not dist.has(next):
					open.append(next)
				dist[next] = d
				prev[next] = [key, group]
	return [-1, []]


## Every group of 1..cap people out of "people".
static func _groups(people: Array, cap: int) -> Array:
	var out: Array = []
	for mask in range(1, 1 << people.size()):
		var g: Array = []
		for k in people.size():
			if mask & (1 << k):
				g.append(people[k])
		if g.size() <= cap:
			out.append(g)
	return out


# ---------------------------------------------------------------------- drawing

## A small original character standing on feet (s = 1 is about 96 px tall).
static func draw_person(ci: CanvasItem, feet: Vector2, s: float, index: int, label: String) -> void:
	var col: Color = COLORS[index % COLORS.size()]
	Art.shadow(ci, feet + Vector2(0, 2), 24 * s, 6 * s)
	for side in [-1, 1]:
		Art.box(ci, Rect2(feet + Vector2(side * 10 - 6, -18) * s, Vector2(12, 18) * s), Color("4a3f5c"), 4 * s, Art.INK, 2)
	Art.box(ci, Rect2(feet + Vector2(-22, -56) * s, Vector2(44, 42) * s), col, 14 * s, Art.INK, 2.5)
	Art.disc(ci, feet + Vector2(0, -74) * s, 22 * s, Color("ffd9b0"), Art.INK, 2.5)
	match index % 3:
		0:
			Art.poly(ci, PackedVector2Array([feet + Vector2(-23, -80) * s, feet + Vector2(23, -80) * s, feet + Vector2(0, -112) * s]), col.darkened(0.15), Art.INK, 2.5)
			Art.disc(ci, feet + Vector2(0, -113) * s, 5 * s, Art.WHITE, Art.INK, 2)
		1:
			Art.arc(ci, feet + Vector2(0, -78) * s, 22 * s, PI, TAU, col.darkened(0.25), 10 * s)
			Art.disc(ci, feet + Vector2(20, -92) * s, 7 * s, col.lightened(0.3), Art.INK, 2)
		2:
			Art.box(ci, Rect2(feet + Vector2(-24, -98) * s, Vector2(48, 14) * s), col.darkened(0.2), 5 * s, Art.INK, 2.5)
			Art.box(ci, Rect2(feet + Vector2(-15, -112) * s, Vector2(30, 18) * s), col.darkened(0.2), 5 * s, Art.INK, 2.5)
	for side in [-1, 1]:
		Art.disc(ci, feet + Vector2(side * 8, -76) * s, 3 * s, Art.INK, Art.CLEAR, 0)
	Art.arc(ci, feet + Vector2(0, -70) * s, 6 * s, 0.4, PI - 0.4, Art.INK, 2)
	if label != "":
		Art.ctext(ci, feet + Vector2(0, 16) * s, label, int(18 * s), Art.CREAM, Art.INK, 5)


static func draw_lamp(ci: CanvasItem, c: Vector2, s: float, t: float) -> void:
	Art.glow(ci, c, 90 * s * (1.0 + sin(t * 6.0) * 0.04), Color(1, 0.85, 0.4, 0.55))
	Art.line(ci, c + Vector2(0, -26) * s, c + Vector2(0, -36) * s, Art.INK, 3)
	Art.arc(ci, c + Vector2(0, -38) * s, 8 * s, PI, TAU, Art.INK, 3)
	Art.box(ci, Rect2(c + Vector2(-14, -26) * s, Vector2(28, 44) * s), Color(1, 0.86, 0.45, 0.9), 6 * s, Art.INK, 2.5)
	Art.oval(ci, c + Vector2(0, -2) * s, 5 * s, 9 * s, Art.ORANGE, Art.CLEAR, 0)
	Art.box(ci, Rect2(c + Vector2(-17, 16) * s, Vector2(34, 8) * s), Color("6b6f7a"), 3, Art.INK, 2)


func _bank_slot(k: int, far_side: bool) -> Vector2:
	var x0 := FAR_X if far_side else NEAR_X
	var per_row := 3
	return Vector2(x0 + 48 + (k % per_row) * 96, 298 + (k / per_row) * 118)


func paint(ci: Control) -> void:
	# timer bar
	var bar := Rect2(220, 112, 600, 36)
	Art.box(ci, bar, Color("3a3350"), 14, Art.INK, 3)
	var k := clampf(float(elapsed) / maxf(1.0, limit), 0.0, 1.0)
	if k > 0.0:
		Art.box(ci, Rect2(bar.position + Vector2(4, 4), Vector2((bar.size.x - 8) * k, bar.size.y - 8)), Art.GOLD if k < 0.85 else Art.ORANGE, 10)
	Art.ctext(ci, bar.get_center(), "已经走了 %d 分钟 / 灯油够 %d 分钟" % [elapsed, limit], 22, Art.WHITE, Art.INK, 5)
	# night scene
	Art.grad(ci, SCENE, Color("1c1a3e"), Color("3b3570"))
	for i in 14:
		Art.sparkle(ci, SCENE.position + Vector2(Art.rnd(i * 5 + 2) * SCENE.size.x, 10 + Art.rnd(i * 5 + 3) * 70), 3 + Art.rnd(i) * 3, Color(1, 1, 0.85, 0.7))
	for side in 2:
		var x0 := SCENE.position.x if side == 0 else FAR_X - 10
		var w := (NEAR_X + 310 - SCENE.position.x) if side == 0 else SCENE.end.x - x0
		Art.box(ci, Rect2(x0, BRIDGE_Y - 22, w, SCENE.end.y - BRIDGE_Y + 22), Color("5a4a3a"), 6, Art.INK, 3)
		ci.draw_rect(Rect2(x0 + 3, BRIDGE_Y - 19, w - 6, 14), Color("4f8a4a"))
	# the bridge
	var b0 := Vector2(NEAR_X + 306, BRIDGE_Y - 16)
	var b1 := Vector2(FAR_X - 6, BRIDGE_Y - 16)
	for i in 21:
		var p := b0.lerp(b1, i / 20.0) + Vector2(0, sin(PI * i / 20.0) * 26)
		Art.box(ci, Rect2(p + Vector2(-9, -4), Vector2(18, 12)), Color("a8743f"), 3, Art.INK, 2)
	for dy in [-46, -8]:
		var pts := PackedVector2Array()
		for i in 21:
			pts.append(b0.lerp(b1, i / 20.0) + Vector2(0, sin(PI * i / 20.0) * 26 + dy))
		Art.path(ci, pts, Color("c9a25f"), 3)
	# lamp
	draw_lamp(ci, Vector2(NEAR_X + 290 if lamp == 0 else FAR_X + 12, BRIDGE_Y - 66), 1.0, t)
	# people
	var near_k := 0
	var far_k := 0
	for i in times.size():
		var feet: Vector2
		if sel.has(i):
			var slot := sel.find(i)
			var bx := b0.x + 56 + slot * 66 if lamp == 0 else b1.x - 56 - slot * 66
			feet = Vector2(bx, BRIDGE_Y - 8)
		elif far[i]:
			feet = _bank_slot(far_k, true)
			far_k += 1
		else:
			feet = _bank_slot(near_k, false)
			near_k += 1
		if sel.has(i):
			Art.glow(ci, feet + Vector2(0, -50), 60, Color(Art.GOLD, 0.6))
		draw_person(ci, feet, 0.72, i, "")
		var label := "%s %d 分" % [names[i], int(times[i])]
		var tw := minf(94.0, maxf(70.0, Art.text_width(label, 17) + 12))
		var tag := Rect2(feet + Vector2(-tw * 0.5, 6), Vector2(tw, 24))
		Art.box(ci, tag, Art.CREAM, 10, Art.INK, 2)
		Art.ctext(ci, tag.get_center(), label, 17, Art.INK)
		zone(Rect2(feet + Vector2(-38, -94), Vector2(76, 124)), ["p", i])
	# what happened so far
	var log_r := Rect2(40, 454, 960, 34)
	var parts: Array = []
	for h: Array in history.slice(maxi(0, history.size() - 4)):
		var who: Array = []
		for i in h[0]:
			who.append(str(names[i]))
		parts.append("%s%s(%d 分)" % ["、".join(who), "过去" if int(h[2]) == 0 else "回来", int(h[1])])
	var line := "  ·  ".join(parts) if not parts.is_empty() else "点人物让他们走上桥头，再按“过桥”。"
	var fs := 22
	while fs > 15 and Art.text_width(line, fs) > log_r.size.x:
		fs -= 1
	Art.ctext(ci, log_r.get_center(), line, fs, Color("6b5f7a"))
	button(ci, Rect2(size_px.x * 0.5 - 110, 494, 220, 62), "过桥" if lamp == 0 else "送灯回来", "go", Art.GREEN, 30)


static func check_params(p: Dictionary) -> Array:
	var errors: Array = []
	var t: Array = p.get("times", [])
	var cap := int(p.get("capacity", 2))
	if t.size() < 3 or t.size() > 6:
		errors.append("3-6 people please")
	for x in t:
		if int(x) < 1 or int(x) > 99:
			errors.append("crossing times must be 1-99 minutes")
	if cap < 2:
		errors.append("capacity must be at least 2 (someone must bring the lamp back)")
	if p.has("names") and Array(p.names).size() != t.size():
		errors.append("one name per person")
	if not errors.is_empty():
		return errors
	var best: int = best_plan(t, cap)[0]
	if best != int(p.get("limit", 0)):
		errors.append("the fastest crossing takes %d minutes, but limit is %d" % [best, int(p.get("limit", 0))])
	return errors


static func samples() -> Array:
	return [
		{"times": [1, 2, 5, 10], "limit": 17},
		{"times": [1, 3, 6, 8, 12], "limit": 29, "title": "五个人过桥"},
		{"times": [1, 3, 6], "limit": 10, "title": "三个人过桥"},
	]
