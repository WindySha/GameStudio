extends "res://scripts/ui/screen.gd"
## The play screen: two pictures, a row of stars to fill, the back button and Dotty the
## hint button. Tapping a difference on EITHER picture finds it; both pictures get the ring.
## There is no clock, no way to lose, and a wrong tap costs nothing.

const Levels = preload("res://scripts/levels.gd")
const Scene = preload("res://scripts/scene.gd")
const Session = preload("res://scripts/session.gd")
const Picture = preload("res://scripts/picture.gd")
const Painter = preload("res://scripts/painter.gd")
const Amb = preload("res://scripts/amb.gd")
const Dotty = preload("res://scripts/art/dotty.gd")

const PAPER_TOP := Color("fff6dc")
const PAPER_BOTTOM := Color("ffe3c8")
const STAR := Color("ffc531")
const STAR_EDGE := Color("e8963a")

var number := 1
var level: Dictionary
var session := Session.new()
var pics: Array = []
var shared := {"rings": [], "bursts": [], "hint": {}, "demo": {}}
var lay := {}
var clock := 0.0
var celebrating := false
var party_shown := false

var _vps: Array = []
var _px := 0
var _sides: Array = []            # the things of the left and of the right picture
var _back: Node2D
var _hint: Node2D
var _top: Node2D
var _slots: Array = []            # centre of each star slot
var _slot_r := 16.0
var _slot_at: Array = []          # when each slot was filled (-1 = empty)
var _flying: Array = []           # stars on their way: {from, slot, t0}
var _rest: Node2D                 # Dotty asking for a little calm
var _rest_until := 0.0
var _party: Node2D
var _party_dotty: Node2D
var _party_btns: Array = []
var _party_t0 := 0.0
var _all_done_now := false
var _intro_said := false
var _demo_said := false
var _hint_spoken := false


func build() -> void:
	level = Levels.get_level(number)
	number = level.n
	session.setup(level, Time.get_ticks_msec())
	_sides = [Scene.objects(level, Scene.LEFT), Scene.objects(level, Scene.RIGHT)]
	for z in session.zones:
		_slot_at.append(-1.0)
	_px = _wanted_px()
	_vps = [Painter.make_viewport(level, "bg", 0, _px), Painter.make_viewport(level, "objs", 0, _px), Painter.make_viewport(level, "objs", 1, _px)]
	for vp: SubViewport in _vps:
		add_child(vp)
	for side in 2:
		var pic: Control = Picture.new()
		add_child(pic)
		pic.setup(level, side, _vps[0].get_texture(), _vps[1 + side].get_texture(), shared)
		pics.append(pic)
	_top = Node2D.new()
	_top.draw.connect(_draw_top)
	add_child(_top)
	_back = add_button("back", Color("ff8f6b"), on_back)
	_hint = add_button("dotty", Color("ffe48a"), _ask_hint)

	_rest = Node2D.new()
	_rest.visible = false
	_rest.draw.connect(func() -> void:
		_rest.draw_circle(Vector2(0, 6), 104, Color(0.3, 0.2, 0.35, 0.12), true, -1.0, true)
		_rest.draw_circle(Vector2.ZERO, 100, Color("fffaf0"), true, -1.0, true)
		_rest.draw_arc(Vector2.ZERO, 100, 0, TAU, 48, Color("ffd9a8"), 7, true))
	var rd: Node2D = Dotty.new()
	rd.name = "Dotty"
	rd.position = Vector2(0, 62)
	rd.scale = Vector2(1.05, 1.05)
	_rest.add_child(rd)
	add_child(_rest)

	_party = Node2D.new()
	_party.visible = false
	_party.draw.connect(_draw_party)
	add_child(_party)
	_party_dotty = Dotty.new()
	_party.add_child(_party_dotty)
	var next_btn := add_button("play", Color("5cc46e"), func() -> void: main.show_level(number + 1), _party)
	next_btn.pulse = true
	next_btn.set_process(true)
	_party_btns = [
		add_button("map", Color("ff9a3d"), func() -> void: main.show_map(), _party),
		add_button("replay", Color("4b9fe6"), func() -> void: main.show_level(number), _party),
		next_btn,
	]
	for b: Node2D in _party_btns:
		b.enabled = false
	Audio.music(level.get("music", "level_a"))
	_apply_switches()


func _apply_switches() -> void:
	var pre := int(Game.arg_value("--found"))
	if Game.arg_value("--screen") == "win":
		pre = session.total()
	for i in mini(pre, session.total()):
		session.tap(session.zones[i].c, Time.get_ticks_msec() + (i + 1) * 1000)
		shared.rings.append({"zone": session.zones[i], "t0": -10.0})
		_slot_at[i] = -10.0
	if session.complete():
		_celebrate(0.2)
	if Game.args.has("--hint") and not session.complete():
		session.ask_hint(Time.get_ticks_msec())
		session.ask_hint(Time.get_ticks_msec())
		_show_hint()
	if Game.args.has("--zones"):
		shared["show_zones"] = session.zones
	if Game.args.has("--rest"):
		_show_rest(600.0)


## Pixels the pictures are painted in: a bit more than they take on the screen, so that
## scaling down smooths every edge.
func _wanted_px() -> int:
	var real := 1.0
	var win := DisplayServer.window_get_size()
	if win.x > 0 and size.x > 0.0:
		real = float(win.x) / size.x
	var want: float = Layout.play(size, safe).pic * real * 1.5
	return clampi(int(ceilf(want / 128.0)) * 128, 512, 1536)


func relayout() -> void:
	lay = Layout.play(size, safe)
	for side in 2:
		pics[side].place(lay.rects[side])
	var px := _wanted_px()
	if px != _px:
		_px = px
		for vp: SubViewport in _vps:
			Painter.resize_viewport(vp, px)
	var bar: Rect2 = lay.bar
	var r := 24.0 * u
	var n := session.total()
	_slots.clear()
	if lay.hud == Layout.TOP:
		_back.position = Vector2(bar.position.x + 12.0 * u + r, bar.get_center().y - 2.0 * u)
		_hint.position = Vector2(bar.end.x - 12.0 * u - r * 1.15, bar.get_center().y - 2.0 * u)
		var from := _back.position.x + r + 14.0 * u
		var to := _hint.position.x - r * 1.15 - 14.0 * u
		var pitch := minf(46.0 * u, (to - from) / n)
		_slot_r = pitch * 0.4
		for i in n:
			_slots.append(Vector2((from + to) * 0.5 + (i - (n - 1) * 0.5) * pitch, bar.get_center().y))
	else:
		_back.position = Vector2(bar.get_center().x, bar.position.y + 12.0 * u + r)
		_hint.position = Vector2(bar.get_center().x, bar.end.y - 14.0 * u - r * 1.15)
		var from := _back.position.y + r + 14.0 * u
		var to := _hint.position.y - r * 1.15 - 14.0 * u
		var pitch := minf(46.0 * u, (to - from) / n)
		_slot_r = pitch * 0.4
		for i in n:
			_slots.append(Vector2(bar.get_center().x, (from + to) * 0.5 + (i - (n - 1) * 0.5) * pitch))
	_back.set_radius(r)
	_hint.set_radius(r * 1.15)
	# the little "take your time" bubble sits between the two pictures
	_rest.position = (lay.rects[0].get_center() + lay.rects[1].get_center()) * 0.5
	_rest.scale = Vector2.ONE * u * 0.62
	_place_party()
	queue_redraw()
	_top.queue_redraw()


func _place_party() -> void:
	var mid := safe.get_center()
	var k := u * 0.82
	_party_dotty.scale = Vector2(k, k)
	_party_dotty.position = mid + Vector2(0, 18.0 * u)
	var radii := [27.0 * u, 27.0 * u, 37.0 * u]
	var shown := []
	for i in 3:
		if i == 2 and number >= Levels.count():
			_party_btns[i].visible = false
			continue
		shown.append(i)
	var gap := 22.0 * u
	var total := -gap
	for i: int in shown:
		total += radii[i] * 2.0 + gap
	var x := mid.x - total * 0.5
	for i: int in shown:
		_party_btns[i].set_radius(radii[i])
		_party_btns[i].position = Vector2(x + radii[i], mid.y + 84.0 * u)
		x += radii[i] * 2.0 + gap
	_party.queue_redraw()


# ------------------------------------------------------------------ every frame

func _process(delta: float) -> void:
	clock += delta
	Amb.clock = clock
	for pic: Control in pics:
		pic.fx.clock = clock
	if not Audio.is_away() and not celebrating:
		if session.tick(Time.get_ticks_msec()):
			_show_hint()
	if not _intro_said and clock > 0.7:
		_intro_said = true
		Voice.say("say_intro", true, Game.t("lv_" + str(level.key)) + ("。" if Game.lang == "zh" else ". "))
	_run_demo()
	if _rest.visible and clock > _rest_until:
		_rest.visible = false
	# stars that have arrived
	for f: Dictionary in _flying.duplicate():
		if clock - float(f.t0) >= 0.6:
			_flying.erase(f)
			_slot_at[f.slot] = clock
			Audio.sfx("star", 1.0 + 0.05 * int(f.slot))
	shared.bursts = shared.bursts.filter(func(b: Dictionary) -> bool: return clock - float(b.t0) < 1.0)
	for pic: Control in pics:
		pic.fx.pops = pic.fx.pops.filter(func(p: Dictionary) -> bool: return clock - float(p.t0) < 1.0)
		pic.fx.puffs = pic.fx.puffs.filter(func(p: Dictionary) -> bool: return clock - float(p.t0) < 0.6)
	_top.queue_redraw()
	if party_shown:
		_party.queue_redraw()


## The first picture shows a hand tapping a difference until the child has found one.
func _run_demo() -> void:
	var wanted: bool = number == 1 and session.found_count == 0 and not Game.save.seen_demo and clock > 2.4 and not celebrating
	if wanted and shared.demo.is_empty():
		shared.demo = {"zone": session.zones[0], "t0": clock}
		if not _demo_said:
			_demo_said = true
			Voice.say("say_demo", false)
	elif not wanted and not shared.demo.is_empty():
		shared.demo = {}


# ------------------------------------------------------------------ taps

func tapped(pos: Vector2) -> void:
	if celebrating:
		return
	for side in 2:
		if pics[side].rect().has_point(pos):
			tap_picture(side, pics[side].to_scene(pos), Time.get_ticks_msec())
			return


## A tap on a picture, in picture units (also called by the tests, with their own clock).
func tap_picture(side: int, p: Vector2, now: int) -> String:
	var answer := session.tap(p, now)
	match answer.r:
		"found":
			_on_found(side, answer)
		"wrong":
			pics[side].shake()
			pics[side].fx.puffs.append({"c": p, "t0": clock})
			Audio.sfx("wrong")
		"rest":
			pics[side].shake()
			_show_rest(Session.REST_MS / 1000.0)
	return answer.r


## Dotty pops up between the pictures and shakes its head: slow down, look again.
func _show_rest(seconds: float) -> void:
	Audio.sfx("calm")
	Voice.say("say_calm")
	_rest.visible = true
	_rest_until = clock + seconds
	_rest.get_node("Dotty").play("no", 1.6)
	_rest.scale = Vector2.ONE * u * 0.3
	create_tween().tween_property(_rest, "scale", Vector2.ONE * u * 0.62, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_found(side: int, answer: Dictionary) -> void:
	var zone: Dictionary = session.zones[answer.zone]
	var nth: int = answer.nth
	shared.rings.append({"zone": zone, "t0": clock})
	shared.bursts.append({"c": zone.c, "r": maxf(zone.rx, zone.ry), "t0": clock})
	shared.hint = {}
	_hint_spoken = false
	for s in 2:
		for o: Dictionary in _sides[s]:
			if o.id == zone.id and not o.get("hide", false):
				pics[s].fx.pops.append({"obj": o, "c": zone.c, "t0": clock + 0.05})
	# The sounds climb a little staircase and always end on the top step.
	Audio.sfx("found_%d" % clampi(6 - session.total() + nth, 1, 6))
	Audio.sfx("boing", 1.0, -4.0)
	Audio.sfx("whoosh", 1.0, -3.0)
	_flying.append({"from": pics[side].to_screen(zone.c), "slot": nth - 1, "t0": clock})
	if _hint.dotty:
		_hint.dotty.play("happy", 1.2)
	if not Game.save.seen_demo:
		Game.save.seen_demo = true
		Game.write()
	if answer.last:
		_celebrate(1.5)
	elif session.total() - nth == 1:
		Voice.say("say_one_left")
	else:
		Voice.say("say_found")


func _ask_hint() -> void:
	if celebrating:
		return
	if session.ask_hint(Time.get_ticks_msec()) >= 0:
		_show_hint()


func _show_hint() -> void:
	if session.hint_zone < 0:
		return
	shared.hint = {"zone": session.zones[session.hint_zone], "stage": session.hint_stage, "t0": clock}
	Audio.sfx("hint")
	if _hint.dotty:
		_hint.dotty.play("wave", 1.6)
	if session.hint_stage >= 2 and not _hint_spoken:
		_hint_spoken = true
		Voice.say("say_hint")


# ------------------------------------------------------------------ all found

func _celebrate(delay: float) -> void:
	celebrating = true
	shared.hint = {}
	shared.demo = {}
	var first_time := not Game.is_done(number)
	Game.complete(number)
	_all_done_now = first_time and Game.done_count() == Levels.count()
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(_show_party)


func _show_party() -> void:
	party_shown = true
	_party_t0 = clock
	_party.visible = true
	_party.modulate.a = 0.0
	create_tween().tween_property(_party, "modulate:a", 1.0, 0.35)
	# the stars of the top row are on the party now
	create_tween().tween_property(_top, "modulate:a", 0.0, 0.35)
	_party_dotty.mood = "dance"
	for b: Node2D in _party_btns:
		b.enabled = b.visible
	Audio.duck(3.0)
	Audio.sfx("cheer" if _all_done_now else "win")
	Voice.say("say_all_done" if _all_done_now else "say_win")
	_place_party()


func _draw_party() -> void:
	var t := clock - _party_t0
	_party.draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.97, 0.88, 0.62))
	var mid := safe.get_center()
	# turning rays and a soft disc behind Dotty
	var c := mid + Vector2(0, -36.0 * u)
	for i in 12:
		var a := t * 0.35 + TAU * i / 12.0
		var r := 150.0 * u
		Icons.fill(_party, PackedVector2Array([c, c + Vector2(cos(a - 0.11), sin(a - 0.11)) * r, c + Vector2(cos(a + 0.11), sin(a + 0.11)) * r]), Color(1.0, 0.86, 0.4, 0.3))
	_party.draw_circle(c, 78.0 * u, Color(1.0, 0.95, 0.7, 0.9), true, -1.0, true)
	_party.draw_circle(c, 78.0 * u, Color("ffd27a"), false, 3.0 * u, true)
	# the stars that were collected, in an arc
	var n := session.total()
	for i in n:
		var a := -PI * 0.5 + (i - (n - 1) * 0.5) * 0.31
		var at := c + Vector2(cos(a), sin(a)) * 112.0 * u
		var pop := clampf((t - 0.2 - i * 0.12) / 0.3, 0.0, 1.0)
		if pop > 0.0:
			var s := 15.0 * u * (1.0 + 0.5 * sin(pop * PI)) * minf(1.0, pop * 2.0)
			_star(_party, at, s, a + PI * 0.5)
	# confetti
	var cols := [Color("ee5b5b"), Color("ffd34d"), Color("3fc1b0"), Color("ff8fb8"), Color("4b8fe6"), Color("a9db5c")]
	for i in 46:
		var fall := fposmod(Amb.rnd(i, 41.0) * (size.y + 80.0) + t * (90.0 + Amb.rnd(i, 42.0) * 110.0) * u * 0.5, size.y + 80.0) - 40.0
		var x := fposmod(Amb.rnd(i, 43.0) * size.x + sin(t * 1.4 + i) * 22.0 * u, size.x)
		_party.draw_set_transform(Vector2(x, fall), t * (1.5 + Amb.rnd(i, 44.0) * 2.0) + i, Vector2(1.0, 0.35 + 0.65 * absf(sin(t * 3.0 + i))))
		_party.draw_rect(Rect2(-5.0 * u, -3.0 * u, 10.0 * u, 6.0 * u), cols[i % 6])
	_party.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _all_done_now or (number >= Levels.count()):
		draw_text(_party, Game.t("all_done"), Vector2(mid.x, mid.y + 146.0 * u), int(22.0 * u), Color("e0566a"))


# ------------------------------------------------------------------ drawing

func _draw() -> void:
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]), PackedColorArray([PAPER_TOP, PAPER_TOP, PAPER_BOTTOM, PAPER_BOTTOM]))
	var step := 46.0 * u
	var row := 0
	var y := step * 0.5
	while y < size.y:
		var x := step * (0.5 if row % 2 == 0 else 1.0)
		while x < size.x:
			draw_circle(Vector2(x, y), 3.2 * u, Color(1, 1, 1, 0.5), true, -1.0, true)
			x += step
		y += step
		row += 1
	for side in 2:
		var r: Rect2 = lay.rects[side]
		var frame := r.grow(5.0 * u)
		draw_style_box(Icons._box(Color(0.35, 0.2, 0.3, 0.14), 13.0 * u), Rect2(frame.position + Vector2(0, 3.0 * u), frame.size))
		draw_style_box(Icons._box(Color("fffdf8"), 13.0 * u), frame)
	# Where the screen leaves room under the pictures (an unfolded phone), the name of the
	# picture for whoever reads along.
	var bottom: float = maxf(lay.rects[0].end.y, lay.rects[1].end.y)
	if safe.end.y - bottom > 50.0 * u and lay.hud == Layout.TOP:
		var at := Vector2(safe.get_center().x, bottom + minf(46.0 * u, (safe.end.y - bottom) * 0.5))
		draw_text(self, "%d · %s" % [number, Game.t("lv_" + str(level.key))], at, int(20.0 * u), Color("c9866a"), Color(1, 1, 1, 0.85))


func _draw_top() -> void:
	for i in _slots.size():
		var at: Vector2 = _slots[i]
		var filled: float = _slot_at[i]
		Icons.fill(_top, Icons.star(at, _slot_r * 1.06, _slot_r * 0.52), Color(0.45, 0.3, 0.3, 0.16))
		Icons.fill(_top, Icons.star(at, _slot_r * 0.86, _slot_r * 0.42), Color(1, 1, 1, 0.75))
		if filled > -100.0 and filled != -1.0:
			var p := clampf((clock - filled) / 0.4, 0.0, 1.0)
			_star(_top, at, _slot_r * (1.0 + 0.6 * sin(p * PI)), 0.0)
	for f: Dictionary in _flying:
		var p := clampf((clock - float(f.t0)) / 0.6, 0.0, 1.0)
		var e := p * p * (3.0 - 2.0 * p)
		var from: Vector2 = f.from
		var to: Vector2 = _slots[f.slot]
		var lift := Vector2(0, -sin(p * PI) * 60.0 * u)
		var at := from.lerp(to, e) + lift
		for k in 4:
			var q := maxf(0.0, p - 0.04 * (k + 1))
			var e2 := q * q * (3.0 - 2.0 * q)
			_top.draw_circle(from.lerp(to, e2) + Vector2(0, -sin(q * PI) * 60.0 * u), (7.0 - k * 1.4) * u, Color(1.0, 0.9, 0.5, 0.35 - k * 0.07), true, -1.0, true)
		_star(_top, at, lerpf(26.0 * u, _slot_r, e), p * TAU)


func _star(ci: CanvasItem, at: Vector2, r: float, rot: float) -> void:
	var pts := Icons.star(at, r, r * 0.5, 5, rot)
	var loop := pts.duplicate()
	loop.append(pts[0])
	loop.append(pts[1])
	ci.draw_polyline(loop, STAR_EDGE, maxf(2.0, r * 0.22), true)
	Icons.fill(ci, pts, STAR)
	ci.draw_circle(at + Vector2(-r * 0.2, -r * 0.22).rotated(rot), r * 0.13, Color(1, 1, 1, 0.8), true, -1.0, true)


func on_back() -> void:
	Audio.sfx("tap")
	main.show_map()
