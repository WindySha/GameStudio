extends RefCounted
## Drawing helpers shared by rooms 16-19 (alchemy workshop, hall of steles, mechanism
## core, watchmaker): little symbols, flames, torches, gears and bottles. Static, like art.gd.

const Art = preload("res://scripts/art.gd")


## Sun: a gold disc with rays. r is the disc radius.
static func sun(ci: CanvasItem, c: Vector2, r: float, col := Color("f2b632")) -> void:
	for i in 8:
		var a := TAU * i / 8.0
		Art.tri(ci, c + Vector2(cos(a - 0.22), sin(a - 0.22)) * r * 1.05, c + Vector2(cos(a + 0.22), sin(a + 0.22)) * r * 1.05,
			c + Vector2(cos(a), sin(a)) * r * 1.65, col, Art.INK, maxf(1.5, r * 0.12))
	Art.disc(ci, c, r, col, Art.INK, maxf(1.5, r * 0.14))


## Crescent moon (its horns point to the right).
static func moon(ci: CanvasItem, c: Vector2, r: float, col := Color("c9d6e8")) -> void:
	var parts := Geometry2D.clip_polygons(Art.oval_pts(c, r, r, 36), Art.oval_pts(c + Vector2(r * 0.52, -r * 0.08), r * 0.84, r * 0.84, 36))
	for part in parts:
		Art.poly(ci, part, col, Art.INK, maxf(1.5, r * 0.12))


static func star(ci: CanvasItem, c: Vector2, r: float, col := Color("ffe27a")) -> void:
	Art.star(ci, c, r, col, Art.INK, maxf(1.5, r * 0.12))


## One of the three alchemy marks: "sun", "moon", "star".
static func mark(ci: CanvasItem, kind: String, c: Vector2, r: float) -> void:
	match kind:
		"sun":
			sun(ci, c, r * 0.62)
		"moon":
			moon(ci, c, r)
		"star":
			star(ci, c, r)


## A flickering flame standing on base; s = 1 is about 40 px tall.
static func flame(ci: CanvasItem, base: Vector2, s: float, t: float, seed_n := 0) -> void:
	var f := 1.0 + sin(t * 9.0 + seed_n * 1.7) * 0.1 + sin(t * 13.0 + seed_n) * 0.06
	Art.glow(ci, base + Vector2(0, -18) * s, 60 * s, Color(1, 0.7, 0.3, 0.45))
	var outer := PackedVector2Array([base + Vector2(-14, 0) * s, base + Vector2(-12, -18) * s * f, base + Vector2(sin(t * 6.0 + seed_n) * 4, -42) * s * f,
		base + Vector2(12, -20) * s * f, base + Vector2(14, 0) * s])
	Art.poly(ci, outer, Color("ff8a3a"), Art.CLEAR, 0)
	var inner := PackedVector2Array([base + Vector2(-7, 0) * s, base + Vector2(-6, -12) * s * f, base + Vector2(sin(t * 7.0 + seed_n) * 2, -26) * s * f,
		base + Vector2(6, -12) * s * f, base + Vector2(7, 0) * s])
	Art.poly(ci, inner, Color("ffe066"), Art.CLEAR, 0)


## Wall torch in an iron sconce; lit or cold.
static func torch(ci: CanvasItem, base: Vector2, s: float, lit: bool, t: float, seed_n := 0) -> void:
	Art.box(ci, Rect2(base + Vector2(-5, -4) * s, Vector2(10, 30) * s), Color("4a4040"), 3, Art.INK, 2)
	Art.poly(ci, PackedVector2Array([base + Vector2(-16, -24) * s, base + Vector2(16, -24) * s, base + Vector2(8, -4) * s, base + Vector2(-8, -4) * s]), Color("5a5050"), Art.INK, 2.5)
	Art.oval(ci, base + Vector2(0, -24) * s, 15 * s, 5 * s, Color("3a2a22") if not lit else Color("7a3a1a"), Art.INK, 2)
	if lit:
		flame(ci, base + Vector2(0, -26) * s, s, t, seed_n)
	else:
		for k in 2:
			Art.line(ci, base + Vector2(-4 + k * 8, -30) * s, base + Vector2(-6 + k * 8 + sin(t + k) * 2, -44) * s, Color(0.6, 0.6, 0.65, 0.35), 3 * s)


## Toothed gear; rot in radians.
static func gear(ci: CanvasItem, c: Vector2, r: float, teeth: int, rot: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var steps := teeth * 4
	for i in steps:
		var a := rot + TAU * i / steps
		var rr := r if (i % 4) in [1, 2] else r * 0.84
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	Art.poly(ci, pts, col, Art.INK, 3)
	Art.disc(ci, c, r * 0.62, col.darkened(0.12), Art.INK, 2)
	for k in 4:
		var a2 := rot + TAU * k / 4.0
		Art.disc(ci, c + Vector2(cos(a2), sin(a2)) * r * 0.38, r * 0.1, col.darkened(0.35), Art.CLEAR, 0)
	Art.disc(ci, c, r * 0.18, Color("c9ced6"), Art.INK, 2)


## A potion bottle; shape 0 round flask, 1 tall bottle, 2 squat jar.
static func bottle(ci: CanvasItem, base: Vector2, s: float, col: Color, shape := 0) -> void:
	match shape:
		0:
			Art.disc(ci, base + Vector2(0, -16) * s, 16 * s, col, Art.INK, 2.5)
			Art.box(ci, Rect2(base + Vector2(-5, -42) * s, Vector2(10, 14) * s), Color(0.85, 0.9, 1.0, 0.8), 2, Art.INK, 2)
			Art.box(ci, Rect2(base + Vector2(-7, -46) * s, Vector2(14, 6) * s), Color("8a5529"), 2, Art.INK, 1.5)
		1:
			Art.box(ci, Rect2(base + Vector2(-9, -36) * s, Vector2(18, 36) * s), col, 4 * s, Art.INK, 2.5)
			Art.box(ci, Rect2(base + Vector2(-4, -48) * s, Vector2(8, 13) * s), Color(0.85, 0.9, 1.0, 0.8), 2, Art.INK, 2)
			Art.box(ci, Rect2(base + Vector2(-6, -52) * s, Vector2(12, 6) * s), Color("8a5529"), 2, Art.INK, 1.5)
		_:
			Art.box(ci, Rect2(base + Vector2(-14, -22) * s, Vector2(28, 22) * s), col, 6 * s, Art.INK, 2.5)
			Art.box(ci, Rect2(base + Vector2(-10, -28) * s, Vector2(20, 7) * s), Color("8a5529"), 2, Art.INK, 1.5)
	Art.disc(ci, base + Vector2(-5, -20) * s, 3 * s, Color(1, 1, 1, 0.6), Art.CLEAR, 0)


## A plain note card for notebook pages (no ruled lines under the writing).
static func note_card(ci: CanvasItem, r: Rect2, col := Color("f6ecd6")) -> void:
	Art.box(ci, r, col, 8, Art.INK, 3, 6)
	ci.draw_line(Vector2(r.position.x + 26, r.position.y + 8), Vector2(r.position.x + 26, r.end.y - 8), Color(Art.RED, 0.35), 2.0)
	Art.disc(ci, Vector2(r.get_center().x, r.position.y + 8), 7, Art.RED, Art.INK, 2)
