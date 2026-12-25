extends Node2D
## Everything that happens ON a picture: the ring around a found difference, the burst of
## stars, the found thing's little jump for joy, the wandering hint sparkle, the hand that
## shows how to tap. Drawn in picture units (800 x 800), the same on both pictures.

const Pen = preload("res://scripts/art/pen.gd")
const Scene = preload("res://scripts/scene.gd")
const Icons = preload("res://scripts/ui/icons.gd")

const RING := Color("ff5d4a")
const GOLD := Color("ffc531")

## Shared by both pictures (owned by the play screen):
##   rings:  [{zone: Dictionary, t0}]        bursts: [{c, r, t0}]
##   hint:   {zone: Dictionary, stage, t0} or {}      demo: {zone: Dictionary, t0} or {}
##   show_zones: Array of zones (test switch --zones)
var shared := {}
## Only this picture: the found thing jumping, and the soft puff of a wrong tap.
var pops: Array = []
var puffs: Array = []
var side := 0
var clock := 0.0
var _pen := Pen.new()


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var t := clock
	for z: Dictionary in shared.get("show_zones", []):
		draw_polyline(_ellipse(z.c, z.rx, z.ry, 0.0), Color(0.1, 0.4, 1.0, 0.9), 3.0, true)
		draw_rect(z.box, Color(1.0, 0.2, 0.6, 0.9), false, 2.0)
	_draw_pops(t)
	for ring: Dictionary in shared.get("rings", []):
		_draw_ring(ring.zone, t - float(ring.t0))
	for burst: Dictionary in shared.get("bursts", []):
		_draw_burst(burst, t - float(burst.t0))
	for puff: Dictionary in puffs:
		var p := (t - float(puff.t0)) / 0.45
		if p < 1.0:
			draw_circle(puff.c, 14.0 + 26.0 * p, Color(1, 1, 1, 0.55 * (1.0 - p)), false, 5.0, true)
	var hint: Dictionary = shared.get("hint", {})
	if not hint.is_empty():
		_draw_hint(hint, t)
	var demo: Dictionary = shared.get("demo", {})
	if not demo.is_empty() and side == 0:
		_draw_hand(demo.zone.c, t - float(demo.t0))


static func _ellipse(c: Vector2, rx: float, ry: float, wobble: float, from := 0.0, to := TAU, n := 56) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n + 1:
		var a := lerpf(from, to, float(i) / n)
		var k := 1.0 + wobble * sin(a * 3.0 + 1.0)
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry) * k)
	return pts


func _draw_ring(zone: Dictionary, age: float) -> void:
	var p := clampf(age / 0.5, 0.0, 1.0)
	p = 1.0 - pow(1.0 - p, 3.0)
	var grow := 1.0 + 0.12 * sin(clampf(age / 0.7, 0.0, 1.0) * PI)
	var rx: float = zone.rx * 0.94 * grow
	var ry: float = zone.ry * 0.94 * grow
	var pts := _ellipse(zone.c, rx, ry, 0.025, -PI * 0.6, -PI * 0.6 + (TAU + 0.35) * p, int(8 + 56 * p))
	if pts.size() < 2:
		return
	draw_polyline(pts, Color(1, 1, 1, 0.95), 15.0, true)
	draw_polyline(pts, RING, 8.5, true)
	draw_circle(pts[0], 4.2, RING, true, -1.0, true)
	draw_circle(pts[pts.size() - 1], 4.2, RING, true, -1.0, true)


func _draw_burst(burst: Dictionary, age: float) -> void:
	var p := age / 0.8
	if p >= 1.0 or p < 0.0:
		return
	var e := 1.0 - pow(1.0 - p, 2.5)
	var r: float = burst.r
	draw_circle(burst.c, r * (0.5 + 0.7 * e), Color(1, 1, 0.8, 0.5 * (1.0 - p)), false, 10.0 * (1.0 - p) + 1.0, true)
	for i in 10:
		var a := TAU * i / 10.0 + 0.3
		var d := (r * 0.5 + 70.0 + 30.0 * (i % 2)) * e
		var at: Vector2 = burst.c + Vector2(cos(a), sin(a)) * d + Vector2(0, 40.0 * p * p)
		var s := (20.0 if i % 2 == 0 else 13.0) * (1.0 - p * 0.8)
		Icons.fill(self, Icons.star(at, s, s * 0.46, 5, a + p * 3.0), GOLD if i % 2 == 0 else Color(1, 1, 1, 0.95))


func _draw_pops(t: float) -> void:
	for pop: Dictionary in pops:
		var p := (t - float(pop.t0)) / 0.75
		if p < 0.0 or p >= 1.0:
			continue
		var k := 1.0 + 0.16 * absf(sin(p * TAU)) * (1.0 - p * 0.4)
		_pen.ci = self
		_pen.reset()
		_pen.push(pop.c, Vector2(k, k), sin(p * TAU * 2.0) * 0.05 * (1.0 - p))
		_pen.push(-pop.c)
		Scene.paint_object(_pen, pop.obj)
		_pen.pop()
		_pen.pop()


func _draw_hint(hint: Dictionary, t: float) -> void:
	var zone: Dictionary = hint.zone
	var stage: int = hint.stage
	var age := t - float(hint.t0)
	var fade := clampf(age / 0.6, 0.0, 1.0)
	var c: Vector2 = zone.c
	var big := maxf(zone.rx, zone.ry)
	if stage >= 3:
		# right on it: a breathing halo with sparkles running round
		var pulse := 0.5 + 0.5 * sin(t * 4.0)
		draw_polyline(_ellipse(c, zone.rx * (1.0 + 0.05 * pulse), zone.ry * (1.0 + 0.05 * pulse), 0.0), Color(1.0, 0.95, 0.5, (0.35 + 0.4 * pulse) * fade), 16.0, true)
		draw_polyline(_ellipse(c, zone.rx * (1.0 + 0.05 * pulse), zone.ry * (1.0 + 0.05 * pulse), 0.0), Color(1, 1, 1, (0.5 + 0.4 * pulse) * fade), 5.0, true)
		for i in 5:
			var a := t * 1.6 + TAU * i / 5.0
			_twinkle(c + Vector2(cos(a) * zone.rx, sin(a) * zone.ry), 15.0 + 5.0 * sin(t * 5.0 + i), fade)
		return
	# a sparkle that wanders around the area; the area gets smaller with each step
	var reach := clampf(big * 1.5, 110.0, 190.0) if stage == 1 else clampf(big * 0.85, 70.0, 120.0)
	var off := Vector2(cos(float(zone.c.x) * 0.37), sin(float(zone.c.y) * 0.53)) * reach * (0.35 if stage == 1 else 0.1)
	var mid := (c + off).clamp(Vector2(reach * 0.6 + 30.0, reach * 0.6 + 30.0), Vector2(770.0 - reach * 0.6, 770.0 - reach * 0.6))
	var at := mid + Vector2(sin(t * 0.9) * reach * 0.8, sin(t * 1.37 + 1.0) * reach * 0.7)
	at = at.clamp(Vector2(30, 30), Vector2(770, 770))
	for k in 5:
		var back := t - k * 0.09
		var trail := mid + Vector2(sin(back * 0.9) * reach * 0.8, sin(back * 1.37 + 1.0) * reach * 0.7)
		draw_circle(trail.clamp(Vector2(30, 30), Vector2(770, 770)), 30.0 - k * 4.0, Color(1.0, 0.97, 0.6, 0.1 * fade), true, -1.0, true)
	_twinkle(at, 26.0 + 6.0 * sin(t * 6.0), fade)
	_twinkle(at + Vector2(cos(t * 3.0), sin(t * 3.0)) * 34.0, 11.0, fade * 0.9)
	_twinkle(at + Vector2(cos(t * 3.0 + 2.4), sin(t * 3.0 + 2.4)) * 40.0, 8.0, fade * 0.8)


func _twinkle(at: Vector2, r: float, alpha: float) -> void:
	Icons.fill(self, Icons.star(at, r * 1.25, r * 0.42, 4), Color(1, 1, 1, 0.9 * alpha))
	Icons.fill(self, Icons.star(at, r, r * 0.3, 4), Color(1.0, 0.9, 0.35, alpha))


## The hand that shows a first-time player what to do: it comes, taps, a ripple, it leaves.
func _draw_hand(c: Vector2, age: float) -> void:
	var p := fmod(age, 2.4) / 2.4
	var away := Vector2(120, 150)
	var pos := c + away
	var press := 0.0
	var alpha := 1.0
	if p < 0.35:
		pos = c + away * (1.0 - _ease(p / 0.35)) + Vector2(18, 26)
		alpha = clampf(p / 0.12, 0.0, 1.0)
	elif p < 0.62:
		pos = c + Vector2(18, 26)
		press = sin((p - 0.35) / 0.27 * PI)
	else:
		pos = c + away * _ease((p - 0.62) / 0.38) * 0.6 + Vector2(18, 26)
		alpha = 1.0 - clampf((p - 0.8) / 0.2, 0.0, 1.0)
	if p >= 0.42 and p < 0.95:
		var q := (p - 0.42) / 0.5
		if q < 1.0:
			draw_circle(c, 16.0 + 60.0 * q, Color(1, 1, 1, 0.8 * (1.0 - q)), false, 7.0, true)
			draw_circle(c, 8.0 + 34.0 * q, Color(1.0, 0.85, 0.3, 0.8 * (1.0 - q)), false, 5.0, true)
	var k := 1.5 - 0.12 * press
	draw_set_transform(pos, -0.35, Vector2(k, k))
	var ink := Color(Pen.INK, alpha)
	var skin := Color(1.0, 0.96, 0.9, alpha)
	var shapes := [
		Pen.rrect(Rect2(-13, -62, 25, 64), 12),           # pointing finger
		Pen.rrect(Rect2(-16, -14, 62, 60), 20),           # palm
		Pen.rrect(Rect2(-34, 2, 30, 22), 11),             # thumb
	]
	for s: PackedVector2Array in shapes:
		var loop := s.duplicate()
		loop.append(s[0])
		loop.append(s[1])
		draw_polyline(loop, ink, 9.0, true)
	for s: PackedVector2Array in shapes:
		Icons.fill(self, s, skin)
	for x: float in [14.0, 28.0]:
		draw_line(Vector2(x, -10), Vector2(x, 8), Color(Pen.INK, alpha * 0.5), 3.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _ease(x: float) -> float:
	var c := clampf(x, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)
