extends Node2D
## 点点 / Dotty, the little ladybug who guides the game. Drawn live so it can blink, bob,
## dance, point and shake its head. (0, 0) is between its feet; about 130 units tall.
##
##   var d := Dotty.new(); d.scale = Vector2(2, 2); d.mood = "dance"

const Pen = preload("res://scripts/art/pen.gd")
const Pal = preload("res://scripts/art/pal.gd")

const HEAD := Color("4b3346")

## idle, happy (a few hops), dance, no (gentle head shake), think, sleep, wave
var mood := "idle":
	set(value):
		if mood != value:
			mood = value
			_since = 0.0
var look := Vector2.ZERO
var bust := false       # head and shoulders only (inside a round button)
var _t := 0.0
var _since := 0.0
var _pen := Pen.new()


func _ready() -> void:
	_t = randf() * 10.0


func _process(delta: float) -> void:
	_t += delta
	_since += delta
	queue_redraw()


## Plays a mood for a while, then goes back to idle.
func play(m: String, seconds: float) -> void:
	mood = m
	_since = 0.0
	var tw := create_tween()
	tw.tween_interval(seconds)
	tw.tween_callback(func() -> void:
		if mood == m:
			mood = "idle")


func _draw() -> void:
	_pen.ci = self
	_pen.reset()
	paint(_pen, _t, mood, look, bust, _since)


static func paint(pen: Pen, t: float, m := "idle", look_at := Vector2.ZERO, bust_only := false, since := 0.0) -> void:
	var bob := sin(t * 2.2) * 2.0
	var hop := 0.0
	var tilt := 0.0
	var head_turn := 0.0
	var arms_up := 0.0
	var expr := "happy"
	match m:
		"happy":
			hop = absf(sin(since * 9.0)) * 16.0 * maxf(0.0, 1.0 - since * 0.5)
			arms_up = 1.0
			expr = "joy"
		"dance":
			hop = absf(sin(t * 7.0)) * 13.0
			tilt = sin(t * 7.0) * 0.16
			arms_up = 0.5 + 0.5 * sin(t * 14.0)
			expr = "joy"
		"no":
			head_turn = sin(since * 13.0) * 0.2 * maxf(0.0, 1.0 - since * 0.55)
			expr = "calm"
		"think":
			tilt = 0.08
			expr = "o"
		"wave":
			arms_up = 0.6 + 0.4 * sin(t * 9.0)
		"sleep":
			expr = "sleep"
	var blink := fmod(t, 3.7) < 0.13 and expr == "happy"
	pen.push(Vector2(0, bob - hop), Vector2.ONE, tilt)
	if not bust_only:
		if hop < 3.0:
			pen.ground_shadow(Vector2(0, -bob), 36)
		for side: float in [-1.0, 1.0]:
			pen.ellipse(Vector2(side * 16, -5), 11, 7, HEAD)
		# little wings when it hops
		if hop > 2.0:
			for side: float in [-1.0, 1.0]:
				pen.ellipse(Vector2(side * 44, -62), 22, 12, Color(1, 1, 1, 0.75), side * -0.5, 0.6, false)
	if not bust_only:
		# arms
		for side: float in [-1.0, 1.0]:
			var a := Vector2(side * 34, -52)
			var up: float = arms_up if (m != "wave" or side > 0.0) else 0.0
			var b := a + Vector2(side * 16, lerpf(12.0, -22.0, up))
			pen.line(a, b, pen.ink, 11)
			pen.line(a, b, HEAD, 6)
		# shell
		pen.ellipse(Vector2(0, -42), 40, 38, Pal.RED)
		pen.line(Vector2(0, -74), Vector2(0, -8), Pal.dark(Pal.RED, 0.45), 3.4)
		for at: Vector2 in [Vector2(-20, -52), Vector2(20, -52), Vector2(-24, -28), Vector2(24, -28), Vector2(-9, -14), Vector2(9, -14)]:
			pen.spot(at, 6.5, Pen.EYE)
		pen.gloss(Vector2(-18, -66), 9, 5)
	# head
	pen.push(Vector2(0, -92), Vector2.ONE, head_turn)
	for side: float in [-1.0, 1.0]:
		var sway := sin(t * 3.0 + side) * 3.0
		pen.curve([Vector2(side * 12, -24), Vector2(side * 20 + sway * 0.5, -44), Vector2(side * 28 + sway, -52)], 4.5)
		pen.circle(Vector2(side * 29 + sway, -55), 7, Pal.YELLOW, 0.8)
	pen.ellipse(Vector2.ZERO, 34, 30, HEAD)
	for side: float in [-1.0, 1.0]:
		var e := Vector2(side * 14, -2)
		pen.oval(e + Vector2(side * 9, 13), 7, 4.6, Color(Pen.BLUSH, 0.85))
		if blink or expr == "sleep" or expr == "calm":
			pen.arc(e, 8, 0.25, PI - 0.25, 3.6, Pal.WHITE)
		elif expr == "joy":
			pen.arc(e + Vector2(0, 5), 8, PI + 0.25, TAU - 0.25, 3.6, Pal.WHITE)
		else:
			pen.spot(e, 10.5, Pal.WHITE)
			pen.spot(e + look_at.limit_length(1.0) * 3.5, 6, Pen.EYE)
			pen.spot(e + look_at.limit_length(1.0) * 3.5 + Vector2(-2, -2.5), 2.2, Pal.WHITE)
	match expr:
		"joy":
			var mouth := Pen.arc_pts(Vector2(0, 12), 8, 0.0, PI, 10)
			pen.patch(mouth, Color("ff8a8a"))
		"o":
			pen.oval(Vector2(0, 15), 4, 5, Pal.WHITE)
		_:
			pen.arc(Vector2(0, 10), 8, 0.4, PI - 0.4, 3.2, Pal.WHITE)
	pen.pop()
	pen.pop()
