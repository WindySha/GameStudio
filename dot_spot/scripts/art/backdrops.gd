extends RefCounted
## The painted background of each picture (800 x 800): sky, ground, far-away shapes.
## Soft and without outlines, so the outlined things in front stand out.

const Pen = preload("res://scripts/art/pen.gd")
const Pal = preload("res://scripts/art/pal.gd")

const S := 800.0


static func draw(pen: Pen, bg: Dictionary) -> void:
	pen.tag = "bg"
	match bg.get("k", "meadow"):
		"meadow": meadow(pen, bg)
		"pond": pond(pen, bg)
		"room": room(pen, bg)
		"forest": forest(pen, bg)
		"beach": beach(pen, bg)
		"undersea": undersea(pen, bg)
		"snow": snow(pen, bg)
		"space": space(pen, bg)
		"night": night(pen, bg)
		"market": market(pen, bg)
		"fairy": fairy(pen, bg)


static func P(x: float, y: float) -> Vector2:
	return Vector2(x, y)


static func rnd(i: int, seed: float) -> float:
	return fposmod(sin(i * 12.9898 + seed * 78.233) * 43758.5453, 1.0)


## A band of rolling hills from the wavy line at height y down to the bottom.
static func hills(pen: Pen, y: float, amp: float, color: Color, seed: float, waves := 2.0, bottom := S) -> void:
	var pts := PackedVector2Array()
	for i in 41:
		var x := S * i / 40.0
		var t := x / S * TAU
		pts.append(P(x, y + sin(t * waves + seed) * amp + sin(t * waves * 2.3 + seed * 1.7) * amp * 0.35))
	pts.append(P(S, bottom))
	pts.append(P(0, bottom))
	pen.patch(pts, color)


static func tufts(pen: Pen, n: int, y0: float, y1: float, color: Color, seed: float) -> void:
	for i in n:
		var c := P(20.0 + rnd(i, seed) * 760.0, lerpf(y0, y1, rnd(i, seed + 3.0)))
		var k := 0.7 + (c.y - y0) / maxf(1.0, y1 - y0) * 0.6
		for a: float in [-0.5, 0.0, 0.5]:
			pen.patch(Pen.leaf(c, 17.0 * k, 6.5 * k, -PI / 2 + a), color)


static func blooms(pen: Pen, n: int, y0: float, y1: float, cols: Array, seed: float) -> void:
	for i in n:
		var c := P(16.0 + rnd(i, seed) * 768.0, lerpf(y0, y1, rnd(i, seed + 5.0)))
		var col: Color = cols[i % cols.size()]
		for k in 5:
			pen.spot(c + Vector2.UP.rotated(TAU * k / 5.0) * 4.6, 3.6, col)
		pen.spot(c, 2.8, Pal.LEMON)


static func far_trees(pen: Pen, y: float, color: Color, seed: float, n := 9) -> void:
	for i in n:
		var x := (i + 0.5) * S / n + (rnd(i, seed) - 0.5) * 40.0
		var r := 34.0 + rnd(i, seed + 1.0) * 26.0
		pen.patch(Pen.rrect(Rect2(x - 4, y - r * 0.6, 8, r * 0.8), 2), color.darkened(0.12))
		pen.spot(P(x, y - r * 1.1), r, color)
		pen.spot(P(x - r * 0.6, y - r * 0.7), r * 0.7, color)
		pen.spot(P(x + r * 0.6, y - r * 0.7), r * 0.7, color)


static func sparkles(pen: Pen, n: int, y0: float, y1: float, color: Color, seed: float, r := 2.4) -> void:
	for i in n:
		pen.spot(P(rnd(i, seed) * S, lerpf(y0, y1, rnd(i, seed + 2.0))), r * (0.6 + rnd(i, seed + 4.0)), color)


# ------------------------------------------------------------------ outdoors

static func meadow(pen: Pen, bg: Dictionary) -> void:
	var h: float = bg.get("h", 470.0)
	var grass := Pal.col(bg, "grass", Color("9ad86a"))
	pen.bands([[0.0, Pal.col(bg, "sky", Color("8fd3ff"))], [h * 0.7, Pal.col(bg, "sky2", Color("d8f3ff"))], [h + 20.0, Color("fff7dc")]])
	hills(pen, h - 46.0, 26.0, Pal.col(bg, "far", Color("b5e3c8")), 1.0, 1.5)
	hills(pen, h - 14.0, 20.0, Pal.col(bg, "far2", Color("a3dba0")), 4.2, 2.0)
	if bg.get("trees", false):
		far_trees(pen, h + 2.0, Color("9fd8a6"), 2.0)
	pen.bands([[h, grass.lightened(0.12)], [S, grass.darkened(0.06)]])
	hills(pen, h + 4.0, 12.0, grass.lightened(0.12), 2.3, 1.0, h + 60.0)
	hills(pen, h + 130.0, 16.0, grass.lightened(0.05), 5.1, 1.5)
	hills(pen, h + 250.0, 14.0, grass.darkened(0.04), 0.6, 2.0)
	if bg.get("path", false):
		pen.patch(Pen.smooth([P(340, h + 6), P(372, h + 6), P(430, h + 120), P(600, S + 10), P(300, S + 10), P(330, h + 120)], true), Color("f5e2b0"))
	if bg.has("blanket"):
		var b := Pal.col(bg, "blanket", Pal.RED)
		var quad := [P(150, 560), P(650, 560), P(740, 770), P(60, 770)]
		pen.patch(Pen.rpoly(quad, 14), Pal.WHITE)
		for i in 6:
			for j in 4:
				if (i + j) % 2 == 0:
					var u0 := i / 6.0
					var u1 := (i + 1) / 6.0
					var v0 := j / 4.0
					var v1 := (j + 1) / 4.0
					var a: Vector2 = quad[0].lerp(quad[1], u0).lerp(quad[3].lerp(quad[2], u0), v0)
					var b2: Vector2 = quad[0].lerp(quad[1], u1).lerp(quad[3].lerp(quad[2], u1), v0)
					var c: Vector2 = quad[0].lerp(quad[1], u1).lerp(quad[3].lerp(quad[2], u1), v1)
					var d: Vector2 = quad[0].lerp(quad[1], u0).lerp(quad[3].lerp(quad[2], u0), v1)
					pen.patch(PackedVector2Array([a, b2, c, d]), Color(b, 0.55))
	tufts(pen, 22, h + 30.0, S - 20.0, grass.darkened(0.16), bg.get("seed", 1.0))
	blooms(pen, 14, h + 40.0, S - 16.0, [Pal.WHITE, Pal.ROSE, Pal.LEMON], bg.get("seed", 1.0) + 7.0)


static func pond(pen: Pen, bg: Dictionary) -> void:
	var h: float = bg.get("h", 330.0)
	pen.bands([[0.0, Color("9bdcff")], [h, Color("e6f8ff")]])
	hills(pen, h - 60.0, 24.0, Color("b9e6cc"), 0.4, 1.5)
	far_trees(pen, h - 12.0, Color("8fd398"), 6.0, 8)
	hills(pen, h - 14.0, 10.0, Color("9ad86a"), 2.0, 2.0)
	pen.bands([[h + 6.0, Color("9fe3ee")], [S, Color("4fb6dc")]])
	for i in 9:
		var y := h + 40.0 + i * 52.0
		var x := 60.0 + rnd(i, 3.0) * 600.0
		pen.patch(Pen.rrect(Rect2(x, y, 90.0 + rnd(i, 5.0) * 80.0, 5), 2.5), Color(1, 1, 1, 0.3))
	# near bank at the bottom
	hills(pen, 742.0, 12.0, Color("9ad86a"), 1.0, 1.5)
	tufts(pen, 10, 750.0, 790.0, Color("6cbf58"), 9.0)
	blooms(pen, 6, 756.0, 790.0, [Pal.WHITE, Pal.LEMON], 12.0)


static func forest(pen: Pen, bg: Dictionary) -> void:
	var h := 420.0
	pen.bands([[0.0, Color("bfe9c8")], [h, Color("f3f9d2")]])
	for i in 9:
		var x := 30.0 + i * 96.0 + (rnd(i, 2.0) - 0.5) * 40.0
		var w := 30.0 + rnd(i, 4.0) * 26.0
		pen.patch(Pen.rrect(Rect2(x - w * 0.5, -10, w, h + 30.0), 6), Color("a9d6a4") if i % 2 == 0 else Color("98cc9a"))
	for i in 7:
		pen.spot(P(60.0 + i * 120.0 + rnd(i, 7.0) * 30.0, 20.0 + rnd(i, 8.0) * 50.0), 90.0 + rnd(i, 9.0) * 40.0, Color("8ccf8f"))
	# shafts of light
	for i in 3:
		var x := 150.0 + i * 230.0
		pen.patch(PackedVector2Array([P(x, 0), P(x + 70, 0), P(x - 40, h + 60), P(x - 150, h + 60)]), Color(1, 1, 0.8, 0.16))
	pen.bands([[h, Color("a6dc74")], [S, Color("7fc763")]])
	hills(pen, h + 6.0, 14.0, Color("b2e27e"), 1.2, 1.5, h + 70.0)
	hills(pen, h + 190.0, 16.0, Color("8fd06c"), 3.0, 1.5)
	pen.patch(Pen.smooth([P(250, h + 40), P(560, h + 30), P(640, h + 110), P(760, S + 10), P(120, S + 10), P(180, h + 120)], true), Color("d9e9a0", 0.55))
	tufts(pen, 20, h + 30.0, S - 20.0, Color("5fae55"), 4.0)
	blooms(pen, 12, h + 40.0, S - 16.0, [Pal.WHITE, Pal.LILAC, Pal.LEMON], 5.0)


static func beach(pen: Pen, bg: Dictionary) -> void:
	var h := 300.0
	pen.bands([[0.0, Color("7fd0ff")], [h, Color("e2f7ff")]])
	pen.bands([[h, Color("4fb9e6")], [h + 150.0, Color("8fe3ee")]])
	for i in 6:
		var x := rnd(i, 1.0) * 640.0
		pen.patch(Pen.rrect(Rect2(x, h + 22.0 + i * 20.0, 70.0 + rnd(i, 2.0) * 90.0, 4.5), 2), Color(1, 1, 1, 0.4))
	var foam := PackedVector2Array()
	for i in 41:
		var x := S * i / 40.0
		foam.append(P(x, h + 150.0 + sin(x * 0.03) * 9.0 + sin(x * 0.011) * 7.0))
	foam.append(P(S, S))
	foam.append(P(0, S))
	pen.patch(Transform2D(0.0, P(0, -10)) * foam, Color(1, 1, 1, 0.85))
	pen.patch(foam, Color("ffe9ae"))
	pen.bands([[h + 190.0, Color("ffe9ae")], [S, Color("f8d48a")]])
	hills(pen, h + 330.0, 12.0, Color("ffe6a6", 0.8), 2.0, 1.5)
	sparkles(pen, 46, h + 190.0, S - 10.0, Color("e2b866", 0.7), 3.0, 2.2)


static func undersea(pen: Pen, bg: Dictionary) -> void:
	pen.bands([[0.0, Color("7fe0f0")], [360.0, Color("3fa9dc")], [S, Color("2f6fc0")]])
	for i in 4:
		var x := 90.0 + i * 190.0
		pen.patch(PackedVector2Array([P(x, 0), P(x + 80, 0), P(x + 10, 640), P(x - 150, 640)]), Color(1, 1, 1, 0.09))
	hills(pen, 590.0, 30.0, Color("3d7fc8"), 2.0, 1.5)
	hills(pen, 640.0, 22.0, Color("4a90d0"), 5.0, 2.0)
	pen.bands([[690.0, Color("f6e3a8")], [S, Color("e8c880")]])
	hills(pen, 682.0, 10.0, Color("f6e3a8"), 1.0, 2.0, 720.0)
	sparkles(pen, 30, 700.0, 790.0, Color("d9b060", 0.7), 2.0, 2.4)
	sparkles(pen, 26, 40.0, 600.0, Color(1, 1, 1, 0.35), 9.0, 3.4)


static func snow(pen: Pen, bg: Dictionary) -> void:
	var h := 440.0
	pen.bands([[0.0, Color("a9c8f5")], [h, Color("f3e6f7")]])
	hills(pen, h - 80.0, 34.0, Color("c9daf5"), 0.8, 1.0)
	hills(pen, h - 30.0, 22.0, Color("dde8fa"), 3.0, 1.5)
	pen.bands([[h, Color("fbfdff")], [S, Color("dcebfa")]])
	hills(pen, h + 2.0, 14.0, Color("fbfdff"), 2.0, 1.5, h + 60.0)
	hills(pen, h + 150.0, 18.0, Color("eef5fd"), 4.4, 1.5)
	hills(pen, h + 280.0, 14.0, Color("e2eefb"), 1.5, 2.0)
	sparkles(pen, 40, 20.0, h, Color(1, 1, 1, 0.9), 6.0, 3.0)
	sparkles(pen, 30, h + 30.0, S - 10.0, Color("c2d6ee", 0.8), 8.0, 2.4)


static func night(pen: Pen, bg: Dictionary) -> void:
	var h := 450.0
	pen.bands([[0.0, Color("2a2d6e")], [h * 0.6, Color("4a4a9a")], [h, Color("8a6fb8")]])
	sparkles(pen, 70, 10.0, h - 40.0, Color(1, 1, 0.85, 0.9), 2.0, 2.0)
	hills(pen, h - 70.0, 40.0, Color("3d3f86"), 1.0, 1.0)
	hills(pen, h - 20.0, 22.0, Color("34407a"), 3.6, 1.5)
	pen.bands([[h, Color("3f8a72")], [S, Color("2f6a64")]])
	hills(pen, h + 2.0, 14.0, Color("4a9a7c"), 2.0, 1.5, h + 60.0)
	hills(pen, h + 190.0, 16.0, Color("3a8070"), 4.0, 1.5)
	tufts(pen, 16, h + 30.0, S - 20.0, Color("2a6a5c"), 3.0)


static func space(pen: Pen, bg: Dictionary) -> void:
	pen.bands([[0.0, Color("241c5c")], [420.0, Color("47328c")], [S, Color("6a3f96")]])
	for i in 5:
		pen.spot(P(rnd(i, 1.0) * S, rnd(i, 2.0) * 560.0), 80.0 + rnd(i, 3.0) * 80.0, Color(0.7, 0.5, 1.0, 0.07))
	sparkles(pen, 90, 10.0, 640.0, Color(1, 1, 0.9, 0.9), 5.0, 2.0)
	# the moon we are standing on
	var pts := Pen.arc_pts(P(400, 1040), 760, PI * 1.18, PI * 1.82, 30, 400)
	pts.append(P(S, S))
	pts.append(P(0, S))
	pen.patch(pts, Color("cfc6ea"))
	for i in 7:
		var c := P(60.0 + i * 110.0 + rnd(i, 4.0) * 30.0, 706.0 + rnd(i, 6.0) * 70.0)
		var r := 16.0 + rnd(i, 7.0) * 18.0
		pen.oval(c, r, r * 0.4, Color("b3a8d8"))
		pen.oval(c + P(0, r * 0.1), r * 0.8, r * 0.26, Color("a79bd0"))


static func fairy(pen: Pen, bg: Dictionary) -> void:
	var h := 470.0
	pen.bands([[0.0, Color("ffc9e0")], [h * 0.55, Color("ffe3c4")], [h, Color("fff6d8")]])
	hills(pen, h - 90.0, 44.0, Color("d9c7f2"), 0.6, 1.0)
	hills(pen, h - 40.0, 26.0, Color("bfe3d0"), 3.0, 1.5)
	pen.bands([[h, Color("b4e68a")], [S, Color("8fd47a")]])
	hills(pen, h + 2.0, 12.0, Color("c0ec96"), 2.0, 1.5, h + 60.0)
	hills(pen, h + 160.0, 16.0, Color("a4de86"), 4.6, 1.5)
	# a little river winding to the front
	pen.patch(Pen.smooth([P(470, h + 8), P(500, h + 8), P(470, h + 90), P(560, h + 190), P(520, S + 10), P(330, S + 10), P(430, h + 190), P(400, h + 90)], true), Color("9fdcf5"))
	pen.patch(Pen.smooth([P(478, h + 30), P(456, h + 100), P(520, h + 200), P(470, S + 10), P(440, S + 10), P(486, h + 200), P(430, h + 100)], true), Color(1, 1, 1, 0.3))
	tufts(pen, 18, h + 30.0, S - 20.0, Color("6fc06a"), 6.0)
	blooms(pen, 18, h + 30.0, S - 14.0, [Pal.WHITE, Pal.ROSE, Pal.LILAC, Pal.LEMON], 2.0)


static func market(pen: Pen, bg: Dictionary) -> void:
	var h := 440.0
	pen.bands([[0.0, Color("9bdcff")], [h, Color("fff3d6")]])
	# a row of houses far away
	var cols := [Color("ffd9c2"), Color("d6ecc8"), Color("ffe9a8"), Color("d9d4f2"), Color("c6e6f2"), Color("ffd0dc")]
	for i in 6:
		var x := i * 136.0 - 8.0
		var top := h - 150.0 - rnd(i, 3.0) * 70.0
		pen.patch(Pen.rrect(Rect2(x, top, 130, h - top + 10.0), 4), cols[i])
		pen.patch(Pen.rpoly([P(x - 8, top + 6), P(x + 65, top - 54), P(x + 138, top + 6)], 6), cols[i].darkened(0.14))
		for j in 2:
			pen.patch(Pen.rrect(Rect2(x + 24 + j * 52, top + 40, 30, 36), 6), Color(1, 1, 1, 0.6))
	pen.bands([[h, Color("f3e0b8")], [S, Color("e6cc98")]])
	for i in 7:
		var y := h + 20.0 + i * i * 7.0 + i * 16.0
		pen.patch(Pen.rrect(Rect2(0, y, S, 3), 1), Color("d9bc84", 0.6))
	for i in 12:
		var x := -200.0 + i * 110.0
		pen.patch(PackedVector2Array([P(400 + (x - 400) * 0.5, h + 20), P(400 + (x - 400) * 0.5 + 3, h + 20), P(x + 6, S), P(x, S)]), Color("d9bc84", 0.5))


# ------------------------------------------------------------------ indoors

static func room(pen: Pen, bg: Dictionary) -> void:
	var h: float = bg.get("h", 500.0)
	var wall := Pal.col(bg, "wall", Color("ffe6c7"))
	var floor_c := Pal.col(bg, "floor", Color("e9b97c"))
	pen.bands([[0.0, wall.lightened(0.1)], [h, wall]])
	match bg.get("pattern", "dots"):
		"dots":
			for i in 9:
				for j in 6:
					pen.spot(P(44.0 + i * 90.0 + (j % 2) * 45.0, 40.0 + j * 84.0), 9, Color(1, 1, 1, 0.38))
		"stripes":
			for i in 10:
				pen.patch(Pen.rrect(Rect2(20.0 + i * 80.0, 0, 34, h), 0), Color(1, 1, 1, 0.22))
		"tiles":
			for i in 11:
				pen.patch(Pen.rrect(Rect2(i * 80.0 - 2, 0, 4, h), 0), Color(1, 1, 1, 0.45))
			for j in 7:
				pen.patch(Pen.rrect(Rect2(0, j * 80.0 - 12, S, 4), 0), Color(1, 1, 1, 0.45))
		"stars":
			for i in 8:
				for j in 5:
					pen.patch(Pen.star(P(50.0 + i * 100.0 + (j % 2) * 50.0, 50.0 + j * 96.0), 13, 6), Color(1, 1, 1, 0.42))
	if bg.get("bunting", false):
		var cols := [Pal.RED, Pal.YELLOW, Pal.TEAL, Pal.PINK, Pal.BLUE, Pal.LIME]
		var prev := P(-10, 30)
		for i in 13:
			var x := i * 68.0 - 8.0
			var y := 30.0 + sin(i / 12.0 * PI) * 46.0
			if i > 0:
				pen.patch(Pen.rpoly([prev, P(x, y), P((prev.x + x) * 0.5, (prev.y + y) * 0.5 + 50.0)], 5), cols[i % 6])
			prev = P(x, y)
	pen.patch(Pen.rrect(Rect2(0, h - 16, S, 22), 0), Color("fff6e6"))
	pen.bands([[h + 6.0, floor_c.lightened(0.08)], [S, floor_c.darkened(0.05)]])
	if bg.get("floor_k", "wood") == "wood":
		for i in 5:
			pen.patch(Pen.rrect(Rect2(0, h + 34.0 + i * i * 10.0 + i * 22.0, S, 3), 1), floor_c.darkened(0.14))
		for i in 13:
			var x := -300.0 + i * 116.0
			pen.patch(PackedVector2Array([P(400 + (x - 400) * 0.62, h + 6), P(400 + (x - 400) * 0.62 + 3, h + 6), P(x + 5, S), P(x, S)]), floor_c.darkened(0.12))
	else:
		for i in 8:
			for j in 4:
				if (i + j) % 2 == 0:
					pen.patch(Pen.rrect(Rect2(i * 100.0, h + 6.0 + j * 76.0, 100, 76), 0), Color(1, 1, 1, 0.3))
	if bg.has("rug"):
		var rc := Pal.col(bg, "rug", Pal.PINK)
		pen.oval(P(400, 690), 330, 86, rc)
		pen.oval(P(400, 690), 286, 68, rc.lightened(0.25))
		pen.oval(P(400, 690), 220, 46, rc.lightened(0.08))
	if bg.has("counter"):
		var cc := Pal.col(bg, "counter", Color("c9a0e0"))
		pen.patch(Pen.rrect(Rect2(0, h - 20.0, S, 44), 0), Color("fff9ee"))
		pen.patch(Pen.rrect(Rect2(0, h + 24.0, S, S - h), 0), cc)
		for i in 4:
			pen.patch(Pen.rrect(Rect2(20.0 + i * 196.0, h + 46.0, 172, S - h - 66.0), 14), cc.lightened(0.14))
			pen.spot(P(106.0 + i * 196.0, h + 74.0), 8, Color("fff9ee"))
	if bg.has("table"):
		var tc := Pal.col(bg, "table", Color("ffd9e6"))
		pen.patch(Pen.rrect(Rect2(40, h + 60.0, 720, S), 30), tc)
		pen.patch(Pen.rrect(Rect2(40, h + 60.0, 720, 26), 13), tc.lightened(0.3))
		for i in 12:
			pen.patch(Pen.arc_pts(P(100.0 + i * 55.0, h + 118.0), 27, 0.0, PI, 8), Color(1, 1, 1, 0.35))
