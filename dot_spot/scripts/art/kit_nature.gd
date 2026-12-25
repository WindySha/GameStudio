extends RefCounted
## Sky things and plants. Plants stand on (0, 0); sky things are centred on (0, 0).

const Pen = preload("res://scripts/art/pen.gd")
const Pal = preload("res://scripts/art/pal.gd")


static func draw(pen: Pen, kind: String, p: Dictionary) -> bool:
	match kind:
		"sun": sun(pen, p)
		"moon": moon(pen, p)
		"cloud": cloud(pen, p)
		"star": star(pen, p)
		"rainbow": rainbow(pen, p)
		"planet": planet(pen, p)
		"comet": comet(pen, p)
		"tree": tree(pen, p)
		"pine": pine(pen, p)
		"palm": palm(pen, p)
		"bush": bush(pen, p)
		"flower": flower(pen, p)
		"mushroom": mushroom(pen, p)
		"reed": reed(pen, p)
		"lilypad": lilypad(pen, p)
		"seaweed": seaweed(pen, p)
		"coral": coral(pen, p)
		"pumpkin": pumpkin(pen, p)
		"log": wood_log(pen, p)
		"rock": rock(pen, p)
		_: return false
	return true


static func P(x: float, y: float) -> Vector2:
	return Vector2(x, y)


# ------------------------------------------------------------------ sky

static func sun(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.YELLOW)
	var n: int = p.get("n", 10)
	var sh: String = p.get("shape", "point")
	for i in n:
		var a := TAU * i / n
		pen.push(Vector2.ZERO, Vector2.ONE, a)
		if sh == "round":
			pen.circle(P(0, -74), 11, Pal.ORANGE)
		else:
			pen.poly([P(-11, -58), P(0, -90), P(11, -58)], Pal.ORANGE, 5)
		pen.pop()
	pen.circle(P(0, 0), 52, c)
	pen.gloss(P(-22, -28), 13, 7)
	pen.face(P(0, -4), 42, p.get("expr", "happy"))


static func moon(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.LEMON)
	if p.get("shape", "crescent") == "full":
		pen.circle(P(0, 0), 56, c)
		pen.spot(P(-24, -22), 9, Pal.dark(c, 0.12))
		pen.spot(P(26, 24), 7, Pal.dark(c, 0.12))
		pen.spot(P(30, -24), 5, Pal.dark(c, 0.12))
		pen.face(P(0, 0), 40, p.get("expr", "sleep"))
	else:
		var th := -0.7
		var big := 58.0
		var d := 30.0
		var small := 46.0
		var a := (big * big - small * small + d * d) / (2.0 * d)
		var o := acos(a / big)
		var i := atan2(sqrt(big * big - a * a), a - d)
		var pts := Pen.arc_pts(P(0, 0), big, th + o, th + TAU - o, 30)
		var inner := Pen.arc_pts(Vector2(cos(th), sin(th)) * d, small, th + TAU - i, th + i, 22)
		for k in range(1, inner.size() - 1):
			pts.append(inner[k])
		pen.shape(pts, c)
		pen.face(P(-29, 22), 17, p.get("expr", "sleep"), true, Vector2.ZERO, 0.5)


static func cloud(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.WHITE)
	var n: int = p.get("n", 3)
	var puffs := []
	for i in n:
		var mid := absf(i - (n - 1) * 0.5) < 0.6
		puffs.append([P((i - (n - 1) * 0.5) * 36.0, -14.0 if mid else -2.0), 31.0 if mid else 24.0])
	var half := (n - 1) * 18.0 + 30.0
	var base := Pen.rrect(Rect2(-half, -6, half * 2.0, 34), 17)
	# outlines first, then the white again on top: one cloud, not a row of balls
	for puff: Array in puffs:
		pen.circle(puff[0], puff[1], c, 1.0, false)
	pen.shape(base, c, 1.0, false)
	for puff: Array in puffs:
		pen.spot(puff[0], puff[1] - 1.0, c)
	pen.patch(Pen.rrect(Rect2(-half + 2, -4, half * 2.0 - 4, 30), 15), c)
	pen.patch(Pen.rrect(Rect2(-half + 12, 14, half * 2.0 - 24, 10), 5), Pal.dark(c, 0.07))
	if p.get("face", true):
		pen.face(P(0, 2), 24, p.get("expr", "calm"))


static func star(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.YELLOW)
	var n: int = p.get("n", 5)
	pen.shape(Pen.star(P(0, 0), 46, 24 if n >= 5 else 18, n, 0.0, 0.22), c)
	pen.gloss(P(-10, -16), 7, 4)
	if p.get("face", true):
		pen.face(P(0, 2), 22, p.get("expr", "happy"))


static func rainbow(pen: Pen, p: Dictionary) -> void:
	var n: int = p.get("n", 5)
	var cols := [Pal.RED, Pal.ORANGE, Pal.YELLOW, Pal.GREEN, Pal.BLUE, Pal.PURPLE]
	var r := 150.0
	var band := 15.0
	for i in n:
		var ro := r - i * band
		var pts := Pen.arc_pts(P(0, 0), ro, PI, TAU, 30)
		pts.append_array(Pen.arc_pts(P(0, 0), ro - band, TAU, PI, 30))
		pen.patch(pts, cols[i])
	pen.arc(P(0, 0), r, PI, TAU, pen.lw)
	pen.arc(P(0, 0), r - n * band, PI, TAU, pen.lw)
	for side: float in [-1.0, 1.0]:
		# a little cloud at each foot: outlines first, then the white again, so it is one puff
		var foot := P(side * (r - n * band * 0.5), 2)
		var puffs := [[P(-24, 6), 17.0], [P(24, 6), 17.0], [P(0, -6), 23.0]]
		for puff: Array in puffs:
			pen.circle(foot + puff[0], puff[1], Pal.WHITE, 1.0, false)
		for puff: Array in puffs:
			pen.spot(foot + puff[0], puff[1] - 1.0, Pal.WHITE)


static func planet(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.ORANGE)
	var c2 := Pal.col(p, "c2", Pal.light(c, 0.4))
	var ring: bool = p.get("ring", false)
	if ring:
		pen.shape(Pen.arc_pts(P(0, 0), 84, PI * 0.98, TAU + PI * 0.02, 24, 22), Pal.LEMON, 1.0, false)
	pen.circle(P(0, 0), 48, c)
	match p.get("style", "bands"):
		"bands":
			pen.patch(Pen.rrect(Rect2(-40, -24, 62, 11), 5), c2)
			pen.patch(Pen.rrect(Rect2(-30, 0, 72, 11), 5), c2)
			pen.patch(Pen.rrect(Rect2(-26, 24, 44, 9), 4), c2)
		"spots":
			pen.spot(P(-18, -16), 11, c2)
			pen.spot(P(18, 8), 8, c2)
			pen.spot(P(-8, 22), 6, c2)
			pen.spot(P(20, -24), 5, c2)
		"earth":
			pen.patch(Pen.smooth([P(-30, -20), P(-8, -34), P(8, -18), P(-6, -2), P(-26, 0)], true), c2)
			pen.patch(Pen.smooth([P(6, 8), P(28, 2), P(32, 22), P(12, 30)], true), c2)
	pen.gloss(P(-20, -28), 11, 6)
	if ring:
		var front := Pen.arc_pts(P(0, 0), 84, 0.0, PI, 24, 22)
		front.append_array(Pen.arc_pts(P(0, 0), 62, PI, 0.0, 24, 11))
		pen.shape(front, Pal.LEMON, 1.0, false)
	if p.get("face", true):
		pen.face(P(0, -2), 30, p.get("expr", "happy"))


static func comet(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.YELLOW)
	pen.blob([P(10, -20), P(-90, -8), P(-130, 4), P(-84, 10), P(-110, 26), P(10, 20)], Pal.col(p, "c2", Pal.SKY))
	pen.patch(Pen.smooth([P(6, -10), P(-60, -2), P(-84, 6), P(6, 10)], true), Pal.WHITE)
	pen.shape(Pen.star(P(14, 0), 32, 16, 5, 0.3, 0.22), c)
	pen.face(P(14, 2), 15, "joy", false)


# ------------------------------------------------------------------ plants

static func _fruits(pen: Pen, n: int, c: Color, spots: Array, r := 11.0) -> void:
	for i in mini(n, spots.size()):
		pen.circle(spots[i], r, c, 0.8)
		pen.spot(spots[i] + P(-r * 0.3, -r * 0.35), r * 0.25, Color(1, 1, 1, 0.7))


static func tree(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.GREEN)
	pen.ground_shadow(P(0, 0), 60)
	pen.poly([P(-17, 0), P(-12, -90), P(12, -90), P(17, 0)], Pal.col(p, "trunk", Pal.BROWN), 6)
	pen.curve([P(-4, -30), P(-1, -50)], 3.4, Pal.dark(Pal.BROWN, 0.3))
	if p.get("shape", "round") == "cloud":
		pen.blob([P(-76, -110), P(-70, -160), P(-34, -196), P(0, -186), P(36, -198), P(72, -160), P(76, -110), P(40, -84), P(0, -92), P(-40, -84)], c)
	else:
		pen.ellipse(P(0, -146), 80, 72, c)
	pen.oval(P(-26, -176), 26, 15, Pal.light(c, 0.22), -0.4)
	_fruits(pen, p.get("n", 0), Pal.col(p, "c2", Pal.RED), [P(-38, -138), P(30, -160), P(4, -114), P(46, -116), P(-8, -182), P(-50, -100), P(52, -186)], 12.5)
	if p.get("face", false):
		pen.face(P(0, -142), 40, p.get("expr", "happy"))


static func pine(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.FOREST)
	var n: int = p.get("n", 3)
	var snow: bool = p.get("snow", false)
	pen.ground_shadow(P(0, 0), 46)
	pen.rect(Rect2(-10, -30, 20, 30), 4, Pal.BROWN)
	for i in n:
		var y := -24.0 - i * 40.0
		var w := 66.0 - i * (40.0 / maxi(1, n - 1)) if n > 1 else 60.0
		pen.poly([P(-w, y), P(0, y - 70), P(w, y)], c if i % 2 == 0 else Pal.light(c, 0.1), 9)
		if snow:
			pen.patch(Pen.smooth([P(-w * 0.34, y - 40), P(0, y - 68), P(w * 0.34, y - 40), P(w * 0.16, y - 34), P(0, y - 42), P(-w * 0.16, y - 34)], true), Pal.WHITE)
	if p.get("top", "") == "star":
		pen.shape(Pen.star(P(0, -24.0 - (n - 1) * 40.0 - 74.0), 17, 8), Pal.GOLD, 0.8)


static func palm(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.GREEN)
	pen.ground_shadow(P(0, 0), 40)
	pen.blob([P(-14, 0), P(-6, -70), P(14, -150), P(34, -150), P(22, -70), P(16, 0)], Pal.WOOD)
	for i in 4:
		pen.arc(P(8 + i * 3, -30 - i * 30), 12, 0.4, PI - 0.4, 3.4, Pal.dark(Pal.WOOD, 0.3))
	var top := P(24, -152)
	var rots := [-2.6, -2.0, -1.2, -0.5, 0.1, -3.3]
	for i in mini(p.get("leaves", 5), 6):
		pen.shape(Pen.leaf(top, 86, 34, rots[i], 0.5), c if i % 2 == 0 else Pal.dark(c, 0.1))
	_fruits(pen, p.get("n", 2), Pal.BROWN, [P(14, -146), P(36, -144), P(25, -132)], 11)


static func bush(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.FOREST)
	pen.ground_shadow(P(0, 0), 70)
	pen.blob([P(-70, 0), P(-74, -34), P(-44, -62), P(-10, -56), P(14, -76), P(50, -62), P(74, -32), P(70, 0)], c)
	pen.oval(P(-34, -40), 18, 10, Pal.light(c, 0.2), -0.3)
	_fruits(pen, p.get("n", 0), Pal.col(p, "c2", Pal.RED), [P(-40, -22), P(8, -44), P(42, -24), P(-10, -16), P(34, -50), P(-48, -44), P(18, -20)], 9.5)
	if p.get("face", false):
		pen.face(P(0, -30), 28, p.get("expr", "happy"))


static func flower(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.PINK)
	var mid := Pal.col(p, "c2", Pal.YELLOW)
	var n: int = p.get("n", 6)
	var h: float = p.get("h", 90.0)
	var sp: String = p.get("sp", "daisy")
	var pot: bool = p.get("pot", false)
	var base := 0.0
	if pot:
		base = -38.0
		pen.ground_shadow(P(0, 0), 34)
		pen.poly([P(-26, -40), P(26, -40), P(19, 0), P(-19, 0)], Pal.col(p, "pot_c", Pal.ORANGE), 5)
		pen.rect(Rect2(-31, -48, 62, 13), 5, Pal.light(Pal.col(p, "pot_c", Pal.ORANGE), 0.2))
	if sp != "lotus":
		pen.curve([P(0, base), P(3, base - h * 0.5), P(0, base - h)], 7.5)
		pen.curve([P(0, base), P(3, base - h * 0.5), P(0, base - h)], 3.5, Pal.GREEN)
		pen.shape(Pen.leaf(P(2, base - h * 0.3), 34, 17, -0.5), Pal.GREEN, 0.8)
		pen.shape(Pen.leaf(P(2, base - h * 0.45), 32, 16, PI + 0.5), Pal.GREEN, 0.8)
	var top := P(0, base - h)
	match sp:
		"tulip":
			pen.blob([top + P(-22, -34), top + P(-11, -24), top + P(0, -40), top + P(11, -24), top + P(22, -34), top + P(22, -4), top + P(0, 10), top + P(-22, -4)], c)
		"lotus":
			if p.get("pad", false):
				pen.ellipse(P(0, 4), 56, 17, Pal.GREEN, 0.0, 1.0, false)
			for a: float in [-1.15, 1.15, -0.6, 0.6, 0.0]:
				pen.shape(Pen.leaf(P(0, 0), 46, 24, -PI / 2 + a, 0.8), c if absf(a) > 0.3 else Pal.light(c, 0.3))
			pen.spot(P(0, -8), 6, mid)
		"sunflower":
			for i in n:
				pen.shape(Pen.leaf(top, 46, 20, TAU * i / n, 0.8), c, 0.8)
			pen.circle(top, 25, Pal.col(p, "c2", Pal.BROWN))
			pen.face(top + P(0, -2), 20, p.get("expr", "happy"))
		_:
			var r: float = 15.0 + 30.0 / n
			for i in n:
				var a := TAU * i / n - PI / 2
				pen.circle(top + Vector2(cos(a), sin(a)) * 23.0, r, c, 0.8)
			pen.circle(top, 16, mid, 0.8)
			if p.get("face", true):
				pen.face(top, 13, p.get("expr", "happy"), false)


static func mushroom(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.RED)
	var n: int = p.get("n", 4)
	pen.ground_shadow(P(0, 0), 44)
	pen.blob([P(-20, 0), P(-17, -50), P(17, -50), P(20, 0), P(0, 4)], Pal.CREAM)
	if p.get("door", false):
		pen.shape(Pen.arc_pts(P(0, 0), 11, PI, TAU, 10, 26), Pal.BROWN, 0.8)
		pen.spot(P(5, -10), 2.2, Pal.GOLD)
	else:
		pen.face(P(0, -22), 20, p.get("expr", "happy"))
	if p.get("shape", "round") == "pointy":
		pen.blob([P(-58, -44), P(-30, -84), P(0, -122), P(30, -84), P(58, -44), P(0, -38)], c)
	else:
		var cap := Pen.arc_pts(P(0, -46), 60, PI, TAU, 20, 52)
		cap.append(P(40, -38))
		cap.append(P(-40, -38))
		pen.shape(cap, c)
	var at := [P(-28, -62), P(22, -66), P(-4, -84), P(40, -52), P(-44, -50), P(6, -54)]
	for i in mini(n, 6):
		pen.spot(at[i], 9.0 - (i % 2) * 2.0, Pal.WHITE)


static func reed(pen: Pen, p: Dictionary) -> void:
	var n: int = p.get("n", 3)
	var xs := [0.0, -26.0, 24.0, -46.0, 44.0]
	var hs := [150.0, 118.0, 128.0, 92.0, 100.0]
	for i in mini(n, 5):
		pen.shape(Pen.leaf(P(xs[i] + 12, 0), hs[i] * 0.7, 16, -PI / 2 + 0.3 * (1 if i % 2 == 0 else -1)), Pal.GREEN, 0.8)
	for i in mini(n, 5):
		pen.curve([P(xs[i], 0), P(xs[i] + 3, -hs[i] * 0.5), P(xs[i], -hs[i])], 5, Pal.FOREST)
		pen.rect(Rect2(xs[i] - 9, -hs[i] - 6, 18, 44), 9, Pal.BROWN)


static func lilypad(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.GREEN)
	var pts := Pen.arc_pts(P(0, 0), 62, 0.35, TAU - 0.1, 30, 24)
	pts.append(P(0, 0))
	pen.shape(pts, c, 1.0, false)
	pen.arc(P(0, 0), 40, PI * 0.6, PI * 1.5, 3.4, Pal.light(c, 0.3), 14)


static func seaweed(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.GREEN)
	var n: int = p.get("n", 3)
	for i in n:
		var x := (i - (n - 1) * 0.5) * 26.0
		var h := 120.0 + (i % 2) * 40.0
		var s := 1.0 if i % 2 == 0 else -1.0
		var pts := [P(x, 0), P(x + 12 * s, -h * 0.25), P(x - 10 * s, -h * 0.5), P(x + 10 * s, -h * 0.75), P(x, -h)]
		pen.curve(pts, 18)
		pen.curve(pts, 11, c if i % 2 == 0 else Pal.light(c, 0.18))


static func coral(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.PINK)
	var n: int = p.get("n", 3)
	var arms := [[P(0, 0), P(-2, -50), P(0, -104)], [P(0, -30), P(-34, -54), P(-40, -90)], [P(0, -40), P(32, -60), P(40, -100)], [P(0, -14), P(-50, -24), P(-64, -50)], [P(0, -18), P(52, -26), P(66, -56)]]
	for i in range(mini(n, 5) - 1, -1, -1):
		pen.curve(arms[i], 25)
	for i in range(mini(n, 5) - 1, -1, -1):
		pen.curve(arms[i], 17, c)
	pen.face(P(0, -30), 13, p.get("expr", "happy"), false)


static func pumpkin(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.ORANGE)
	pen.ground_shadow(P(0, 0), 56)
	pen.poly([P(-6, -78), P(-2, -100), P(10, -98), P(8, -78)], Pal.FOREST, 3, 0.8)
	pen.ellipse(P(-28, -42), 30, 40, Pal.dark(c, 0.08))
	pen.ellipse(P(28, -42), 30, 40, Pal.dark(c, 0.08))
	pen.ellipse(P(0, -42), 34, 43, c)
	pen.face(P(0, -42), 30, p.get("expr", "happy"))


static func wood_log(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.WOOD)
	pen.ground_shadow(P(0, 0), 70)
	pen.rect(Rect2(-64, -40, 128, 40), 18, c)
	pen.ellipse(P(58, -20), 14, 20, Pal.TAN)
	pen.arc(P(58, -20), 7, 0.0, TAU, 2.6, Pal.dark(Pal.TAN, 0.3), 10)
	pen.line(P(-40, -26), P(-10, -26), Pal.dark(c, 0.25), 3.4)
	pen.line(P(-24, -12), P(14, -12), Pal.dark(c, 0.25), 3.4)


static func rock(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.STONE)
	pen.ground_shadow(P(0, 0), 50)
	pen.blob([P(-48, 0), P(-44, -36), P(-12, -58), P(28, -50), P(50, -20), P(46, 0)], c)
	pen.oval(P(-14, -38), 13, 7, Pal.light(c, 0.4), -0.3)
	if p.get("face", false):
		pen.face(P(2, -22), 22, p.get("expr", "sleep"))
