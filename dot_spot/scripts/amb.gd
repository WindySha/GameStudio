extends Node2D
## Gentle movement over a picture: drifting clouds, floating seeds, snow, bubbles,
## fireflies. Both pictures use the same clock and the same numbers, so the movement is
## exactly the same in both and never counts as a difference.
## Drawn in picture units (800 x 800).

const Icons = preload("res://scripts/ui/icons.gd")

## Seconds; set by the play screen once per frame for both pictures.
static var clock := 0.0

var kinds: Array = []
var front := false
var band := Vector2(330.0, 740.0)     # where the water is, for "glints"

const BACK := ["clouds", "twinkle", "glints"]


static func rnd(i: int, seed: float) -> float:
	return fposmod(sin(i * 12.9898 + seed * 78.233) * 43758.5453, 1.0)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var t := clock
	for kind: String in kinds:
		if (kind in BACK) == front:
			continue
		match kind:
			"clouds":
				for i in 3:
					var x := fposmod(rnd(i, 1.0) * 1100.0 + t * (5.0 + i * 2.5), 1100.0) - 150.0
					var y := 55.0 + i * 62.0 + sin(t * 0.25 + i) * 5.0
					var k := 0.8 + rnd(i, 2.0) * 0.5
					var c := Color(1, 1, 1, 0.5)
					draw_circle(Vector2(x - 34 * k, y + 6 * k), 24 * k, c, true, -1.0, true)
					draw_circle(Vector2(x, y - 6 * k), 32 * k, c, true, -1.0, true)
					draw_circle(Vector2(x + 36 * k, y + 6 * k), 22 * k, c, true, -1.0, true)
			"twinkle":
				for i in 16:
					var p := Vector2(30.0 + rnd(i, 3.0) * 740.0, 20.0 + rnd(i, 4.0) * 380.0)
					var a := 0.5 + 0.5 * sin(t * (1.2 + rnd(i, 5.0) * 1.6) + i * 1.7)
					_spark(p, 5.0 + 6.0 * a, Color(1.0, 1.0, 0.85, 0.25 + 0.6 * a))
			"glints":
				for i in 12:
					var p := Vector2(40.0 + rnd(i, 6.0) * 720.0, lerpf(band.x, band.y, rnd(i, 7.0)))
					var a := maxf(0.0, sin(t * (0.8 + rnd(i, 8.0)) + i * 2.1))
					draw_line(p - Vector2(14 * a, 0), p + Vector2(14 * a, 0), Color(1, 1, 1, 0.55 * a), 3.4, true)
			"motes":
				for i in 16:
					var p := Vector2(fposmod(rnd(i, 9.0) * 800.0 + sin(t * 0.4 + i) * 26.0, 800.0), fposmod(rnd(i, 10.0) * 800.0 - t * (7.0 + rnd(i, 11.0) * 8.0), 800.0))
					var a := 0.3 + 0.3 * sin(t * 1.3 + i * 2.0)
					draw_circle(p, 3.0 + rnd(i, 12.0) * 3.0, Color(1, 1, 0.85, a), true, -1.0, true)
			"petals":
				for i in 10:
					var fall := fposmod(rnd(i, 13.0) * 860.0 + t * (22.0 + rnd(i, 14.0) * 16.0), 860.0) - 30.0
					var p := Vector2(fposmod(rnd(i, 15.0) * 800.0 + sin(t * 0.8 + i * 1.3) * 40.0 + t * 6.0, 800.0), fall)
					draw_set_transform(p, t * (0.8 + rnd(i, 16.0)) + i, Vector2.ONE)
					Icons.fill(self, PackedVector2Array([Vector2(-8, 0), Vector2(0, -4.5), Vector2(8, 0), Vector2(0, 4.5)]), Color(1.0, 0.78, 0.86, 0.75))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			"snow":
				for i in 34:
					var fall := fposmod(rnd(i, 17.0) * 840.0 + t * (26.0 + rnd(i, 18.0) * 22.0), 840.0) - 20.0
					var p := Vector2(fposmod(rnd(i, 19.0) * 800.0 + sin(t * 0.7 + i) * 22.0, 800.0), fall)
					draw_circle(p, 2.6 + rnd(i, 20.0) * 3.2, Color(1, 1, 1, 0.85), true, -1.0, true)
			"bubbles":
				for i in 14:
					var rise := 820.0 - fposmod(rnd(i, 21.0) * 860.0 + t * (24.0 + rnd(i, 22.0) * 20.0), 860.0)
					var p := Vector2(fposmod(rnd(i, 23.0) * 800.0 + sin(t * 1.1 + i * 1.9) * 14.0, 800.0), rise)
					var r := 5.0 + rnd(i, 24.0) * 8.0
					draw_circle(p, r, Color(1, 1, 1, 0.16), true, -1.0, true)
					draw_circle(p, r, Color(1, 1, 1, 0.6), false, 2.0, true)
					draw_circle(p + Vector2(-r * 0.35, -r * 0.35), r * 0.22, Color(1, 1, 1, 0.8), true, -1.0, true)
			"fireflies":
				for i in 12:
					var p := Vector2(60.0 + rnd(i, 25.0) * 680.0 + sin(t * 0.5 + i * 2.3) * 40.0, 330.0 + rnd(i, 26.0) * 400.0 + cos(t * 0.6 + i * 1.1) * 30.0)
					var a := 0.5 + 0.5 * sin(t * 2.0 + i * 1.3)
					draw_circle(p, 11.0, Color(1.0, 0.95, 0.5, 0.14 * a), true, -1.0, true)
					draw_circle(p, 4.0, Color(1.0, 0.98, 0.6, 0.35 + 0.6 * a), true, -1.0, true)
			"confetti":
				var cols := [Color("ee5b5b"), Color("ffd34d"), Color("3fc1b0"), Color("ff8fb8"), Color("4b8fe6")]
				for i in 14:
					var fall := fposmod(rnd(i, 27.0) * 860.0 + t * (18.0 + rnd(i, 28.0) * 14.0), 860.0) - 30.0
					var p := Vector2(fposmod(rnd(i, 29.0) * 800.0 + sin(t * 0.9 + i) * 30.0, 800.0), fall)
					draw_set_transform(p, t * (1.0 + rnd(i, 30.0)) + i, Vector2(1.0, 0.4 + 0.6 * absf(sin(t * 2.0 + i))))
					draw_rect(Rect2(-5, -3, 10, 6), Color(cols[i % 5], 0.8))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			"sparkles":
				for i in 12:
					var cycle := t * (0.35 + rnd(i, 31.0) * 0.3) + rnd(i, 32.0)
					var n := floorf(cycle)
					var a := sin(fposmod(cycle, 1.0) * PI)
					var p := Vector2(40.0 + rnd(i + int(n) * 7, 33.0) * 720.0, 40.0 + rnd(i + int(n) * 7, 34.0) * 720.0)
					_spark(p, 4.0 + 9.0 * a, Color(1.0, 1.0, 0.9, 0.75 * a))


func _spark(p: Vector2, r: float, color: Color) -> void:
	Icons.fill(self, Icons.star(p, r, r * 0.3, 4), color)
