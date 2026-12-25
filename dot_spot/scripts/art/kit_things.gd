extends RefCounted
## Houses, toys, food and other made things. Things that stand on the ground are drawn
## upwards from (0, 0); things that fly or hang are centred on (0, 0).

const Pen = preload("res://scripts/art/pen.gd")
const Pal = preload("res://scripts/art/pal.gd")


static func draw(pen: Pen, kind: String, p: Dictionary) -> bool:
	match kind:
		"house": house(pen, p)
		"fence": fence(pen, p)
		"igloo": igloo(pen, p)
		"tent": tent(pen, p)
		"castle": castle(pen, p)
		"sandcastle": sandcastle(pen, p)
		"stall": stall(pen, p)
		"birdhouse": birdhouse(pen, p)
		"window": window(pen, p)
		"lamp": lamp(pen, p)
		"frame": frame(pen, p)
		"clock": clock(pen, p)
		"oven": oven(pen, p)
		"jars": jars(pen, p)
		"blocks": blocks(pen, p)
		"ball": ball(pen, p)
		"train": train(pen, p)
		"balloon": balloon(pen, p)
		"kite": kite(pen, p)
		"airballoon": airballoon(pen, p)
		"boat": boat(pen, p)
		"submarine": submarine(pen, p)
		"rocket": rocket(pen, p)
		"ufo": ufo(pen, p)
		"satellite": satellite(pen, p)
		"rover": rover(pen, p)
		"flag": flag(pen, p)
		"bucket": bucket(pen, p)
		"umbrella": umbrella(pen, p)
		"shell": shell(pen, p)
		"starfish": starfish(pen, p)
		"chest": chest(pen, p)
		"basket": basket(pen, p)
		"fruit": fruit(pen, p)
		"crate": crate(pen, p)
		"cake": cake(pen, p)
		"cupcake": cupcake(pen, p)
		"cup": cup(pen, p)
		"teapot": teapot(pen, p)
		"pot": pot(pen, p)
		"cookies": cookies(pen, p)
		"icecream": icecream(pen, p)
		"lollipop": lollipop(pen, p)
		"present": present(pen, p)
		"drum": drum(pen, p)
		"watering_can": watering_can(pen, p)
		"sled": sled(pen, p)
		"lantern": lantern(pen, p)
		"campfire": campfire(pen, p)
		"backpack": backpack(pen, p)
		"signpost": signpost(pen, p)
		"lamppost": lamppost(pen, p)
		"cart": cart(pen, p)
		_: return false
	return true


static func P(x: float, y: float) -> Vector2:
	return Vector2(x, y)


static func _pane(pen: Pen, c: Vector2, r: float, sh: String, fill: Color) -> void:
	match sh:
		"round":
			pen.circle(c, r, fill, 0.8, false)
			pen.line(c + P(-r, 0), c + P(r, 0), pen.ink, 3.4)
			pen.line(c + P(0, -r), c + P(0, r), pen.ink, 3.4)
		"arch":
			var pts := Pen.arc_pts(c + P(0, -r * 0.2), r * 0.85, PI, TAU, 12)
			pts.append(c + P(r * 0.85, r))
			pts.append(c + P(-r * 0.85, r))
			pen.shape(pts, fill, 0.8, false)
		"heart":
			pen.shape(Pen.heart(c, r * 1.1), fill, 0.8, false)
		_:
			pen.rect(Rect2(c - P(r, r), P(r * 2, r * 2)), 5, fill, 0.8, false)
			pen.line(c + P(-r, 0), c + P(r, 0), pen.ink, 3.4)
			pen.line(c + P(0, -r), c + P(0, r), pen.ink, 3.4)


# ------------------------------------------------------------------ buildings

static func house(pen: Pen, p: Dictionary) -> void:
	var wall := Pal.col(p, "c", Pal.CREAM)
	var roof := Pal.col(p, "c2", Pal.RED)
	var style: String = p.get("style", "cottage")
	var win: String = p.get("shape", "square")
	var n: int = p.get("n", 1)
	pen.ground_shadow(P(0, 0), 110)
	if p.get("chimney", false):
		pen.rect(Rect2(40, -216, 26, 60), 4, Pal.dark(wall, 0.2))
		if p.get("smoke", false):
			pen.circle(P(56, -234), 11, Pal.WHITE, 0.7)
			pen.circle(P(66, -258), 14, Pal.WHITE, 0.7)
	pen.rect(Rect2(-88, -124, 176, 124), 8, wall)
	if style == "barn":
		pen.poly([P(-102, -116), P(-70, -182), P(0, -216), P(70, -182), P(102, -116)], roof, 10)
		pen.rect(Rect2(-34, -74, 68, 74), 6, Pal.WHITE)
		pen.line(P(-28, -68), P(28, -6), wall, 6)
		pen.line(P(28, -68), P(-28, -6), wall, 6)
		_pane(pen, P(0, -150), 19, win, Pal.LEMON)
	else:
		pen.poly([P(-110, -112), P(0, -214), P(110, -112)], roof, 12)
		if p.get("snow", false):
			pen.patch(Pen.smooth([P(-60, -160), P(0, -212), P(60, -160), P(40, -150), P(20, -166), P(0, -154), P(-20, -166), P(-40, -150)], true), Pal.WHITE)
		var door := Pal.col(p, "door", Pal.BROWN)
		var dx := -44.0 if n >= 1 else 0.0
		var d := Pen.arc_pts(P(dx, -52), 22, PI, TAU, 12)
		d.append(P(dx + 22, 0))
		d.append(P(dx - 22, 0))
		pen.shape(d, door)
		pen.spot(P(dx + 12, -30), 3.4, Pal.GOLD)
		if n >= 1:
			_pane(pen, P(40, -62), 22, win, Pal.LEMON)
		if n >= 2:
			_pane(pen, P(0, -150), 15, win, Pal.LEMON)
	if p.get("face", false):
		pen.face(P(0, -96), 30, p.get("expr", "happy"))


static func fence(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.WHITE)
	var n: int = p.get("n", 5)
	var w := (n - 1) * 34.0
	pen.rect(Rect2(-w * 0.5 - 14, -52, w + 28, 11), 5, c)
	pen.rect(Rect2(-w * 0.5 - 14, -26, w + 28, 11), 5, c)
	for i in n:
		var x := -w * 0.5 + i * 34.0
		pen.poly([P(x - 10, 0), P(x - 10, -62), P(x, -76), P(x + 10, -62), P(x + 10, 0)], c, 4)


static func igloo(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.WHITE)
	pen.ground_shadow(P(0, 0), 104)
	pen.shape(Pen.arc_pts(P(0, 0), 96, PI, TAU, 24, 90), c)
	var line := Pal.dark(Pal.SKY, 0.05)
	pen.arc(P(0, 0), 96, PI + 0.42, TAU - 0.42, 3.4, line, 62)
	pen.arc(P(0, 0), 96, PI + 0.2, TAU - 0.2, 3.4, line, 32)
	for x: float in [-46.0, 0.0, 46.0]:
		pen.line(P(x, -84 + absf(x) * 0.36), P(x, -60 + absf(x) * 0.2), line, 3.4)
	for x: float in [-70.0, -24.0, 24.0, 70.0]:
		pen.line(P(x, -54 + absf(x) * 0.26), P(x, -32 + absf(x) * 0.08), line, 3.4)
	var d := Pen.arc_pts(P(0, -30), 30, PI, TAU, 12)
	d.append(P(30, 0))
	d.append(P(-30, 0))
	pen.shape(d, Pal.col(p, "c2", Pal.NAVY))
	if p.get("flag", false):
		pen.line(P(0, -90), P(0, -128), pen.ink, 4)
		pen.poly([P(2, -128), P(30, -119), P(2, -108)], Pal.RED, 3, 0.8)


static func tent(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.ORANGE)
	var c2 := Pal.col(p, "c2", Pal.light(c, 0.35))
	pen.ground_shadow(P(0, 0), 120)
	pen.poly([P(-112, 0), P(0, -150), P(112, 0)], c, 10)
	pen.patch(Pen.rpoly([P(-74, -6), P(-30, -104), P(-40, -6)], 3), c2)
	pen.patch(Pen.rpoly([P(74, -6), P(30, -104), P(40, -6)], 3), c2)
	pen.poly([P(-30, 0), P(0, -92), P(30, 0)], Pal.col(p, "door", Pal.NAVY), 5)
	pen.line(P(0, -90), P(0, -4), pen.ink, 3.4)
	if p.get("flag", false):
		pen.line(P(0, -148), P(0, -192), pen.ink, 4)
		pen.poly([P(2, -192), P(36, -181), P(2, -168)], Pal.col(p, "flag_c", Pal.YELLOW), 3, 0.8)


static func castle(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.ROSE)
	var roof := Pal.col(p, "c2", Pal.PURPLE)
	var towers: int = p.get("n", 3)
	var win: String = p.get("shape", "arch")
	pen.ground_shadow(P(0, 0), 130)
	var xs := [-84.0, 84.0, 0.0]
	var hs := [150.0, 150.0, 214.0]
	if towers >= 3:
		pen.rect(Rect2(-28, -214, 56, 110), 5, Pal.light(c, 0.15))
		pen.poly([P(-38, -208), P(0, -280), P(38, -208)], roof, 8)
		pen.line(P(0, -278), P(0, -304), pen.ink, 3.4)
		pen.poly([P(2, -304), P(28, -296), P(2, -287)], Pal.col(p, "flag_c", Pal.YELLOW), 3, 0.8)
		_pane(pen, P(0, -172), 12, win, Pal.LEMON)
	pen.rect(Rect2(-70, -112, 140, 112), 5, c)
	for i in 5:
		pen.rect(Rect2(-70 + i * 28, -128, 16, 22), 3, c)
	for i in mini(towers, 2):
		var x: float = xs[i]
		pen.rect(Rect2(x - 26, -hs[i], 52, hs[i]), 5, Pal.light(c, 0.15))
		pen.poly([P(x - 36, -hs[i] + 6), P(x, -hs[i] - 62), P(x + 36, -hs[i] + 6)], roof, 8)
		_pane(pen, P(x, -hs[i] + 46), 11, win, Pal.LEMON)
	var d := Pen.arc_pts(P(0, -44), 26, PI, TAU, 12)
	d.append(P(26, 0))
	d.append(P(-26, 0))
	pen.shape(d, Pal.BROWN)
	pen.line(P(0, -68), P(0, -2), pen.ink, 3.4)
	pen.shape(Pen.heart(P(0, -92), 11), Pal.RED, 0.7)


static func sandcastle(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.TAN)
	var n: int = p.get("n", 2)
	pen.ground_shadow(P(0, 0), 84)
	var xs := [-50.0, 50.0, 0.0]
	if n >= 3:
		pen.rect(Rect2(-20, -138, 40, 70), 5, Pal.light(c, 0.12))
		for i in 3:
			pen.rect(Rect2(-22 + i * 16, -150, 12, 16), 3, Pal.light(c, 0.12))
		pen.line(P(0, -150), P(0, -182), pen.ink, 3.4)
		pen.poly([P(2, -182), P(26, -174), P(2, -165)], Pal.col(p, "flag_c", Pal.RED), 3, 0.8)
	pen.rect(Rect2(-62, -66, 124, 66), 6, c)
	for i in mini(n, 2):
		var x: float = xs[i]
		pen.rect(Rect2(x - 22, -104, 44, 104), 5, Pal.light(c, 0.12))
		for k in 3:
			pen.rect(Rect2(x - 24 + k * 17, -116, 13, 16), 3, Pal.light(c, 0.12))
	var d := Pen.arc_pts(P(0, -22), 15, PI, TAU, 10)
	d.append(P(15, 0))
	d.append(P(-15, 0))
	pen.shape(d, Pal.dark(c, 0.3), 0.8)
	pen.face(P(0, -50), 15, p.get("expr", "happy"), false)


static func stall(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.RED)
	var c2 := Pal.col(p, "c2", Pal.WHITE)
	var n: int = p.get("n", 6)
	pen.ground_shadow(P(0, 0), 130)
	pen.rect(Rect2(-112, -190, 13, 190), 4, Pal.WOOD)
	pen.rect(Rect2(99, -190, 13, 190), 4, Pal.WOOD)
	pen.rect(Rect2(-118, -86, 236, 86), 7, Pal.col(p, "counter", Pal.WOOD))
	pen.line(P(-100, -56), P(100, -56), Pal.dark(Pal.WOOD, 0.25), 3.4)
	pen.line(P(-100, -28), P(100, -28), Pal.dark(Pal.WOOD, 0.25), 3.4)
	var w := 252.0 / n
	for i in n:
		var x := -126.0 + i * w
		var pts := PackedVector2Array([P(x, -230), P(x + w, -230), P(x + w, -180)])
		pts.append_array(Pen.arc_pts(P(x + w * 0.5, -180), w * 0.5, 0.0, PI, 8, w * 0.42))
		pen.shape(pts, c if i % 2 == 0 else c2, 0.9, false)
	pen.line(P(-126, -230), P(126, -230), pen.ink, pen.lw)


static func birdhouse(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.SKY)
	pen.ground_shadow(P(0, 0), 26)
	pen.rect(Rect2(-6, -110, 12, 110), 4, Pal.WOOD)
	pen.rect(Rect2(-36, -180, 72, 74), 7, c)
	pen.poly([P(-50, -172), P(0, -222), P(50, -172)], Pal.col(p, "c2", Pal.RED), 8)
	match p.get("shape", "round"):
		"heart": pen.shape(Pen.heart(P(0, -148), 15), Pal.DARK, 0.7, false)
		"square": pen.rect(Rect2(-13, -162, 26, 26), 4, Pal.DARK, 0.7, false)
		_: pen.circle(P(0, -150), 14, Pal.DARK, 0.7, false)
	pen.line(P(0, -122), P(0, -118), pen.ink, 3)
	pen.rect(Rect2(-14, -126, 28, 7), 3, Pal.WOOD, 0.8)


# ------------------------------------------------------------------ in the room

static func window(pen: Pen, p: Dictionary) -> void:
	var sh: String = p.get("shape", "square")
	var sky := Pal.col(p, "c", Pal.SKY)
	var frame_c := Pal.col(p, "c2", Pal.WHITE)
	if sh == "round":
		pen.circle(P(0, 0), 84, frame_c)
		pen.circle(P(0, 0), 68, sky, 0.8, false)
	else:
		pen.rect(Rect2(-84, -84, 168, 168), 12, frame_c)
		pen.rect(Rect2(-68, -68, 136, 136), 6, sky, 0.8, false)
	match p.get("view", "sun"):
		"sun":
			pen.circle(P(26, -22), 22, Pal.YELLOW, 0.7)
			pen.patch(Pen.smooth([P(-60, 30), P(-30, 6), P(0, 26), P(30, 14), P(60, 34), P(46, 50), P(-46, 50)], true), Pal.LIME)
		"moon":
			pen.circle(P(24, -22), 20, Pal.LEMON, 0.7)
			pen.spot(P(-30, -30), 3.4, Pal.WHITE)
			pen.spot(P(-14, 10), 2.6, Pal.WHITE)
			pen.spot(P(34, 28), 3, Pal.WHITE)
		"cloud":
			pen.circle(P(-18, -10), 17, Pal.WHITE, 0.0, false)
			pen.circle(P(6, -18), 21, Pal.WHITE, 0.0, false)
			pen.circle(P(28, -8), 15, Pal.WHITE, 0.0, false)
	if sh == "round":
		pen.line(P(-68, 0), P(68, 0), frame_c, 9)
		pen.line(P(0, -68), P(0, 68), frame_c, 9)
	else:
		pen.line(P(-68, 0), P(68, 0), frame_c, 9)
		pen.line(P(0, -68), P(0, 68), frame_c, 9)
	if p.get("curtain", "") is Color or str(p.get("curtain", "")) != "":
		var cc := Pal.col(p, "curtain", Pal.PINK)
		pen.blob([P(-96, -96), P(-50, -96), P(-62, -30), P(-78, 30), P(-96, 60)], cc)
		pen.blob([P(96, -96), P(50, -96), P(62, -30), P(78, 30), P(96, 60)], cc)
		pen.rect(Rect2(-106, -106, 212, 14), 7, Pal.WOOD)


static func lamp(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.YELLOW)
	pen.ground_shadow(P(0, 0), 36)
	pen.ellipse(P(0, -6), 30, 9, Pal.WOOD)
	pen.rect(Rect2(-5, -90, 10, 86), 4, Pal.WOOD)
	if p.get("shape", "cone") == "round":
		pen.circle(P(0, -118), 40, c)
	else:
		pen.poly([P(-26, -150), P(26, -150), P(46, -84), P(-46, -84)], c, 7)
	pen.face(P(0, -114), 24, p.get("expr", "happy"))


static func frame(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.WOOD)
	pen.rect(Rect2(-56, -46, 112, 92), 8, c)
	pen.rect(Rect2(-44, -34, 88, 68), 4, Pal.col(p, "c2", Pal.LEMON), 0.8, false)
	match p.get("pic", "heart"):
		"heart": pen.shape(Pen.heart(P(0, 2), 24), Pal.RED, 0.8)
		"star": pen.shape(Pen.star(P(0, 2), 26, 13), Pal.ORANGE, 0.8)
		"flower":
			for i in 5:
				pen.circle(P(0, 0) + Vector2.UP.rotated(TAU * i / 5.0) * 15.0, 10, Pal.PINK, 0.7)
			pen.circle(P(0, 0), 8, Pal.YELLOW, 0.7)
		"boat":
			pen.poly([P(-26, 8), P(26, 8), P(16, 24), P(-16, 24)], Pal.RED, 4, 0.8)
			pen.poly([P(-2, 4), P(-2, -26), P(20, 4)], Pal.WHITE, 3, 0.8)


static func clock(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.TEAL)
	if p.get("shape", "round") == "square":
		pen.rect(Rect2(-56, -56, 112, 112), 20, c)
		pen.rect(Rect2(-43, -43, 86, 86), 12, Pal.WHITE, 0.8, false)
	else:
		pen.circle(P(0, 0), 60, c)
		pen.circle(P(0, 0), 46, Pal.WHITE, 0.8, false)
	for i in 4:
		pen.spot(Vector2.UP.rotated(TAU * i / 4.0) * 36.0, 3.4, Pal.DARK)
	pen.face(P(0, 8), 30, p.get("expr", "happy"), true, Vector2.ZERO, 0.42)
	var h: float = p.get("hand", 0.9)
	pen.line(P(0, -6), P(0, -6) + Vector2.UP.rotated(h) * 26.0, pen.ink, 5)
	pen.line(P(0, -6), P(0, -6) + Vector2.UP.rotated(h * 4.0 + 2.2) * 17.0, pen.ink, 5)
	pen.spot(P(0, -6), 4.5, Pal.RED)


static func oven(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.STONE)
	pen.rect(Rect2(-74, -150, 148, 150), 10, c)
	pen.rect(Rect2(-56, -96, 112, 80), 10, Pal.DARK, 0.8, false)
	pen.rect(Rect2(-44, -84, 88, 56), 8, Pal.col(p, "glow", Pal.ORANGE), 0.0, false)
	pen.face(P(0, -58), 26, p.get("expr", "happy"), false)
	pen.rect(Rect2(-48, -112, 96, 9), 4, Pal.WHITE, 0.8, false)
	var n: int = p.get("n", 3)
	for i in n:
		pen.circle(P(-44 + i * (88.0 / maxi(1, n - 1)) if n > 1 else 0.0, -132), 8, Pal.RED, 0.8, false)


static func jars(pen: Pen, p: Dictionary) -> void:
	var n: int = p.get("n", 3)
	var cols := [Pal.RED, Pal.YELLOW, Pal.PURPLE, Pal.GREEN]
	var w := n * 54.0 + 20.0
	pen.rect(Rect2(-w * 0.5, -10, w, 14), 5, Pal.WOOD)
	for i in n:
		var x := -w * 0.5 + 37.0 + i * 54.0
		pen.rect(Rect2(x - 20, -64, 40, 54), 10, Color(1, 1, 1, 0.75), 1.0, false)
		pen.patch(Pen.rrect(Rect2(x - 15, -44, 30, 30), 7), cols[i % 4])
		pen.rect(Rect2(x - 16, -74, 32, 12), 4, Pal.col(p, "c", Pal.TEAL))


# ------------------------------------------------------------------ toys

static func blocks(pen: Pen, p: Dictionary) -> void:
	var n: int = p.get("n", 3)
	var cols := [Pal.RED, Pal.BLUE, Pal.YELLOW, Pal.GREEN, Pal.PURPLE]
	pen.ground_shadow(P(0, 0), 44)
	for i in n:
		var x := 7.0 * (1 if i % 2 == 0 else -1) if i > 0 else 0.0
		var y := -i * 50.0
		pen.rect(Rect2(x - 28, y - 52, 56, 52), 8, cols[i % 5])
		match i % 3:
			0: pen.shape(Pen.star(P(x, y - 26), 14, 7), Pal.WHITE, 0.0, false)
			1: pen.spot(P(x, y - 26), 11, Pal.WHITE)
			2: pen.shape(Pen.heart(P(x, y - 25), 13), Pal.WHITE, 0.0, false)


static func ball(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.RED)
	var c2 := Pal.col(p, "c2", Pal.WHITE)
	pen.ground_shadow(P(0, 0), 44)
	pen.circle(P(0, -44), 44, c)
	match p.get("style", "beach"):
		"star":
			pen.shape(Pen.star(P(0, -44), 24, 12), c2, 0.0, false)
		"dots":
			for a: float in [0.3, 1.5, 2.7, 3.9, 5.1]:
				pen.spot(P(0, -44) + Vector2(cos(a), sin(a)) * 26.0, 7.5, c2)
			pen.spot(P(0, -44), 7.5, c2)
		_:
			var a := Pen.arc_pts(P(0, -44), 44, -PI * 0.5, -PI * 0.1, 8)
			a.append(P(0, -44))
			pen.patch(a, c2)
			var b := Pen.arc_pts(P(0, -44), 44, PI * 0.3, PI * 0.7, 8)
			b.append(P(0, -44))
			pen.patch(b, c2)
			var d := Pen.arc_pts(P(0, -44), 44, PI * 1.1, PI * 1.5 - 0.4, 8)
			d.append(P(0, -44))
			pen.patch(d, Pal.col(p, "c3", Pal.YELLOW))
			pen.circle(P(0, -44), 44, Color(0, 0, 0, 0), 1.0, false)
			pen.spot(P(0, -44), 6, Pal.WHITE)
	pen.gloss(P(-18, -66), 10, 5)


static func train(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.RED)
	var n: int = p.get("n", 1)
	var cols := [Pal.YELLOW, Pal.BLUE, Pal.GREEN]
	pen.ground_shadow(P(-n * 34.0, 0), 70 + n * 40)
	for i in n:
		var x := -74.0 - i * 78.0
		pen.line(P(x + 34, -24), P(x + 46, -24), pen.ink, 5)
		pen.rect(Rect2(x - 34, -58, 68, 44), 8, cols[i % 3])
		pen.circle(P(x - 18, -12), 13, Pal.DARK)
		pen.circle(P(x + 18, -12), 13, Pal.DARK)
		pen.spot(P(x - 18, -12), 4.5, Pal.GREY)
		pen.spot(P(x + 18, -12), 4.5, Pal.GREY)
	pen.rect(Rect2(8, -116, 22, 34), 5, Pal.DARK)
	pen.rect(Rect2(2, -124, 34, 12), 5, Pal.DARK)
	pen.rect(Rect2(-40, -112, 44, 60), 8, Pal.light(c, 0.15))
	pen.rect(Rect2(-30, -100, 24, 24), 5, Pal.LEMON, 0.8, false)
	pen.rect(Rect2(-40, -72, 96, 56), 10, c)
	pen.poly([P(54, -30), P(74, -14), P(54, -14)], Pal.GREY, 3, 0.8)
	pen.face(P(26, -48), 20, p.get("expr", "happy"))
	pen.circle(P(-18, -14), 16, Pal.DARK)
	pen.circle(P(28, -14), 16, Pal.DARK)
	pen.spot(P(-18, -14), 5.5, Pal.GREY)
	pen.spot(P(28, -14), 5.5, Pal.GREY)
	if p.get("smoke", true):
		pen.circle(P(24, -144), 10, Pal.WHITE, 0.7)
		pen.circle(P(38, -166), 13, Pal.WHITE, 0.7)


static func drum(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.RED)
	pen.ground_shadow(P(0, 0), 50)
	pen.rect(Rect2(-44, -62, 88, 58), 10, c)
	for i in 4:
		pen.line(P(-33 + i * 22, -52), P(-22 + i * 22, -10), Pal.WHITE, 3.4)
	pen.ellipse(P(0, -62), 44, 13, Pal.CREAM)
	pen.rect(Rect2(-46, -14, 92, 12), 6, Pal.GOLD)
	pen.line(P(-10, -70), P(-34, -100), pen.ink, 5)
	pen.circle(P(-36, -103), 7, Pal.WOOD, 0.8)
	pen.line(P(12, -70), P(34, -98), pen.ink, 5)
	pen.circle(P(36, -101), 7, Pal.WOOD, 0.8)


# ------------------------------------------------------------------ in the air

static func balloon(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.RED)
	var string_len: float = p.get("string", 110.0)
	pen.curve([P(0, 46), P(8, 46 + string_len * 0.4), P(-6, 46 + string_len * 0.75), P(0, 46 + string_len)], 3.4)
	match p.get("shape", "round"):
		"heart":
			pen.shape(Pen.heart(P(0, 0), 52), c)
		"star":
			pen.shape(Pen.star(P(0, 0), 56, 30, 5, 0.0, 0.3), c)
		_:
			pen.blob([P(0, -52), P(38, -34), P(44, 4), P(22, 38), P(0, 48), P(-22, 38), P(-44, 4), P(-38, -34)], c)
	pen.poly([P(-7, 54), P(0, 44), P(7, 54)], c, 2, 0.8)
	pen.gloss(P(-16, -22), 10, 6)
	if p.get("face", true):
		pen.face(P(0, 0), 26, p.get("expr", "happy"))


static func kite(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.RED)
	var c2 := Pal.col(p, "c2", Pal.YELLOW)
	var n: int = p.get("n", 3)
	pen.curve([P(0, 62), P(-14, 96), P(8, 130), P(-8, 164), P(4, 196)], 3.4)
	for i in n:
		var at: Vector2 = [P(-11, 92), P(5, 128), P(-6, 162), P(3, 192)][i % 4]
		pen.poly([at, at + P(-13, -8), at + P(-13, 8)], c2, 2, 0.7)
		pen.poly([at, at + P(13, -8), at + P(13, 8)], c2, 2, 0.7)
	if p.get("shape", "diamond") == "round":
		pen.circle(P(0, 0), 54, c)
		pen.patch(Pen.arc_pts(P(0, 0), 51, PI * 0.5, PI * 1.5, 16), c2)
		pen.circle(P(0, 0), 54, Color(0, 0, 0, 0), 1.0, false)
	else:
		pen.poly([P(0, -66), P(48, -6), P(0, 62), P(-48, -6)], c, 7)
		pen.patch(Pen.rpoly([P(0, -60), P(0, 56), P(-43, -6)], 4), c2)
		pen.poly([P(0, -66), P(48, -6), P(0, 62), P(-48, -6)], Color(0, 0, 0, 0), 7, 1.0, false)
	pen.face(P(0, -8), 24, p.get("expr", "joy"))


static func airballoon(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.RED)
	var c2 := Pal.col(p, "c2", Pal.YELLOW)
	var n: int = p.get("n", 5)
	pen.line(P(-26, 62), P(-16, 96), pen.ink, 3.4)
	pen.line(P(26, 62), P(16, 96), pen.ink, 3.4)
	var outline := Pen.smooth([P(0, -84), P(52, -66), P(72, -14), P(52, 36), P(26, 66), P(-26, 66), P(-52, 36), P(-72, -14), P(-52, -66)], true)
	pen.shape(outline, c)
	for i in n:
		if i % 2 == 1:
			var strip := PackedVector2Array()
			for k in range(1, 12):
				strip.append(Vector2(lerpf(-74, 74, float(i) / n) * sin(PI * k / 12.0), lerpf(70, -88, k / 12.0)))
			for k in range(11, 0, -1):
				strip.append(Vector2(lerpf(-74, 74, float(i + 1) / n) * sin(PI * k / 12.0), lerpf(70, -88, k / 12.0)))
			for piece: PackedVector2Array in Geometry2D.intersect_polygons(strip, outline):
				pen.patch(piece, c2)
	pen.shape(outline, Color(0, 0, 0, 0), 1.0, false)
	pen.gloss(P(-34, -44), 12, 7)
	pen.rect(Rect2(-22, 94, 44, 30), 7, Pal.WOOD)
	pen.line(P(-14, 104), P(14, 104), Pal.dark(Pal.WOOD, 0.3), 3)
	pen.line(P(-14, 114), P(14, 114), Pal.dark(Pal.WOOD, 0.3), 3)


static func rocket(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.WHITE)
	var c2 := Pal.col(p, "c2", Pal.RED)
	pen.blob([P(-16, 62), P(0, 112), P(16, 62)], Pal.ORANGE)
	pen.patch(Pen.smooth([P(-8, 64), P(0, 92), P(8, 64)], true), Pal.YELLOW)
	pen.poly([P(-28, 20), P(-56, 70), P(-24, 60)], c2, 7)
	pen.poly([P(28, 20), P(56, 70), P(24, 60)], c2, 7)
	pen.blob([P(0, -104), P(30, -54), P(34, 10), P(26, 64), P(-26, 64), P(-34, 10), P(-30, -54)], c)
	pen.patch(Pen.smooth([P(0, -100), P(22, -64), P(-22, -64)], true), c2)
	pen.blob([P(0, -104), P(30, -54), P(34, 10), P(26, 64), P(-26, 64), P(-34, 10), P(-30, -54)], Color(0, 0, 0, 0), 1.0, false)
	if p.get("shape", "round") == "square":
		pen.rect(Rect2(-17, -42, 34, 34), 7, Pal.SKY, 0.8, false)
	else:
		pen.circle(P(0, -24), 19, Pal.SKY, 0.8, false)
	pen.gloss(P(-6, -30), 6, 3.4)
	pen.face(P(0, 24), 22, p.get("expr", "happy"))


static func ufo(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.LILAC)
	var n: int = p.get("n", 3)
	pen.shape(Pen.arc_pts(P(0, -10), 40, PI, TAU, 16, 44), Color(0.8, 0.95, 1.0, 0.75), 1.0, false)
	pen.gloss(P(-16, -36), 9, 5)
	pen.ellipse(P(0, 0), 88, 26, c)
	pen.ellipse(P(0, -8), 56, 12, Pal.light(c, 0.3), 0.0, 0.0, false)
	for i in n:
		var x := (i - (n - 1) * 0.5) * (130.0 / maxi(n - 1, 1)) if n > 1 else 0.0
		pen.circle(P(x, 8 - absf(x) * 0.07), 8, Pal.YELLOW, 0.7, false)
	if p.get("beam", false):
		pen.patch(PackedVector2Array([P(-30, 24), P(30, 24), P(60, 110), P(-60, 110)]), Color(1, 0.95, 0.6, 0.3))


static func satellite(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.GREY)
	for side: float in [-1.0, 1.0]:
		pen.rect(Rect2(side * 30 - (0 if side > 0 else 56), -16, 56, 32), 4, Pal.BLUE)
		pen.line(P(side * 58, -16), P(side * 58, 16), Pal.light(Pal.BLUE, 0.4), 3)
	pen.rect(Rect2(-30, -24, 60, 48), 10, c)
	pen.line(P(0, -24), P(0, -44), pen.ink, 3.4)
	pen.circle(P(0, -48), 7, Pal.RED, 0.7)
	pen.face(P(0, 0), 20, p.get("expr", "happy"))


static func flag(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.RED)
	pen.ground_shadow(P(0, 0), 18, 5)
	pen.rect(Rect2(-4, -130, 8, 130), 3, Pal.GREY)
	if p.get("shape", "tri") == "rect":
		pen.rect(Rect2(4, -128, 66, 44), 5, c)
	else:
		pen.poly([P(4, -130), P(76, -106), P(4, -82)], c, 5)
	pen.shape(Pen.star(P(26, -106), 11, 5.5), Pal.WHITE, 0.0, false)
	pen.circle(P(0, -134), 6, Pal.GOLD, 0.8)


# ------------------------------------------------------------------ on wheels, on water

static func boat(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.RED)
	var sail := Pal.col(p, "c2", Pal.WHITE)
	pen.rect(Rect2(-4, -150, 8, 120), 3, Pal.WOOD)
	if p.get("shape", "tri") == "square":
		pen.rect(Rect2(6, -140, 62, 82), 8, sail)
	else:
		pen.poly([P(8, -146), P(8, -52), P(78, -52)], sail, 7)
	pen.poly([P(-6, -128), P(-6, -56), P(-52, -56)], Pal.light(sail, 0.0) if sail != Pal.WHITE else Pal.LEMON, 7)
	pen.poly([P(-4, -150), P(-4, -170), P(-34, -160)], Pal.col(p, "flag_c", Pal.YELLOW), 3, 0.8)
	pen.blob([P(-84, -42), P(84, -42), P(60, -2), P(-60, -2)], c)
	pen.patch(Pen.rrect(Rect2(-76, -40, 152, 9), 4), Pal.WHITE)
	pen.face(P(0, -20), 16, p.get("expr", "happy"), false)
	pen.arc(P(0, 0), 84, 0.2, PI - 0.2, 4, Color(1, 1, 1, 0.85), 9)


static func submarine(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.YELLOW)
	var n: int = p.get("n", 3)
	pen.poly([P(-78, -8), P(-104, -30), P(-104, 26)], Pal.ORANGE, 6)
	pen.rect(Rect2(-22, -64, 40, 34), 8, Pal.dark(c, 0.1))
	pen.line(P(0, -64), P(0, -84), pen.ink, 5)
	pen.line(P(0, -84), P(18, -84), pen.ink, 5)
	pen.ellipse(P(0, 0), 86, 44, c)
	for i in n:
		var x := (i - (n - 1) * 0.5) * 44.0 + 8.0
		pen.circle(P(x, -4), 15, Pal.SKY, 0.8, false)
		pen.gloss(P(x - 4, -9), 4.5, 2.6)
	pen.arc(P(66, 10), 9, 0.4, PI - 0.4, 3, Pen.EYE)


static func rover(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.ORANGE)
	pen.ground_shadow(P(0, 0), 66)
	pen.line(P(-30, -74), P(-44, -112), pen.ink, 4)
	pen.circle(P(-46, -116), 9, Pal.RED, 0.8)
	pen.rect(Rect2(-60, -56, 120, 38), 12, c)
	pen.shape(Pen.arc_pts(P(18, -54), 30, PI, TAU, 14, 34), Color(0.8, 0.95, 1.0, 0.8), 1.0, false)
	pen.gloss(P(6, -74), 7, 4)
	pen.rect(Rect2(52, -46, 18, 12), 4, Pal.YELLOW, 0.8)
	for x: float in [-38.0, 0.0, 38.0]:
		pen.circle(P(x, -14), 16, Pal.DARK)
		pen.spot(P(x, -14), 6, Pal.GREY)
	pen.face(P(-22, -40), 12, p.get("expr", "happy"), false)


static func cart(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.TEAL)
	pen.ground_shadow(P(0, 0), 70)
	pen.line(P(48, -52), P(96, -70), pen.ink, 6)
	pen.line(P(30, -18), P(46, 0), pen.ink, 6)
	var n: int = p.get("n", 3)
	var at := [P(-30, -64), P(8, -66), P(-10, -84), P(34, -62)]
	var fc := Pal.col(p, "c2", Pal.ORANGE)
	for i in mini(n, 4):
		pen.circle(at[i], 19, fc)
	pen.poly([P(-66, -62), P(56, -62), P(40, -18), P(-48, -18)], c, 8)
	pen.circle(P(-22, -16), 20, Pal.DARK)
	pen.spot(P(-22, -16), 7, Pal.GREY)


static func sled(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.RED)
	pen.ground_shadow(P(0, 0), 70, 8)
	pen.curve([P(-64, -4), P(40, -4), P(66, -14), P(72, -34), P(60, -44)], 7, Pal.WOOD)
	pen.line(P(-40, -6), P(-40, -30), pen.ink, 5)
	pen.line(P(24, -6), P(24, -30), pen.ink, 5)
	pen.rect(Rect2(-66, -44, 108, 16), 7, c)
	pen.curve([P(60, -44), P(30, -60), P(10, -42)], 3.4, Pal.WOOD)


# ------------------------------------------------------------------ beach and sea

static func bucket(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.RED)
	pen.ground_shadow(P(0, 0), 40)
	if p.get("spade", true):
		pen.line(P(34, -70), P(50, -118), pen.ink, 6)
		pen.ellipse(P(54, -128), 12, 16, Pal.YELLOW, 0.3)
	pen.arc(P(0, -70), 34, PI, TAU, 4.5, pen.ink, 30)
	pen.poly([P(-38, -72), P(38, -72), P(27, 0), P(-27, 0)], c, 6)
	pen.rect(Rect2(-42, -80, 84, 14), 6, Pal.light(c, 0.2))
	pen.shape(Pen.star(P(0, -32), 15, 7.5), Pal.WHITE, 0.0, false)


static func umbrella(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.RED)
	var c2 := Pal.col(p, "c2", Pal.WHITE)
	var n: int = p.get("n", 4)
	pen.ground_shadow(P(0, 0), 30, 6)
	pen.rect(Rect2(-4, -170, 8, 170), 3, Pal.WOOD)
	var w := 220.0 / n
	for i in n:
		var a0 := PI + PI * i / n
		var a1 := PI + PI * (i + 1) / n
		var pts := Pen.arc_pts(P(0, -150), 110, a0, a1, 6, 78)
		pts.append(P(0, -150))
		pen.patch(pts, c if i % 2 == 0 else c2)
	var dome := Pen.arc_pts(P(0, -150), 110, PI, TAU, 24, 78)
	for i in n:
		var x := 110.0 - (i + 0.5) * w
		dome.append(P(x, -138))
		if i < n - 1:
			dome.append(P(110.0 - (i + 1) * w, -150))
	pen.shape(dome, Color(0, 0, 0, 0), 1.0, false)
	pen.circle(P(0, -230), 7, Pal.YELLOW, 0.8)


static func shell(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.ROSE)
	pen.ground_shadow(P(0, 0), 40, 7)
	var pts := Pen.arc_pts(P(0, -16), 42, PI * 0.92, PI * 2.08, 16, 44)
	pts.append(P(12, 0))
	pts.append(P(-12, 0))
	pen.shape(pts, c)
	for a: float in [-0.9, -0.45, 0.0, 0.45, 0.9]:
		pen.line(P(0, -4), P(0, -4) + Vector2.UP.rotated(a) * 44.0, Pal.dark(c, 0.25), 3)


static func starfish(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.ORANGE)
	pen.shape(Pen.star(P(0, -40), 48, 22, p.get("n", 5), p.get("turn", 0.0), 0.3), c)
	pen.face(P(0, -40), 17, p.get("expr", "happy"))


static func chest(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.WOOD)
	pen.ground_shadow(P(0, 0), 64)
	if p.get("shape", "closed") == "open":
		var lid := Pen.arc_pts(P(0, -112), 56, PI, TAU, 14, 34)
		pen.shape(lid, Pal.dark(c, 0.15))
		pen.rect(Rect2(-56, -114, 112, 12), 3, Pal.GOLD)
		for at: Vector2 in [P(-30, -72), P(-6, -80), P(20, -74), P(38, -66), P(-44, -64)]:
			pen.circle(at, 13, Pal.GOLD, 0.8)
		pen.shape(Pen.star(P(4, -98), 13, 6.5), Pal.WHITE, 0.7)
	else:
		var lid := Pen.arc_pts(P(0, -60), 56, PI, TAU, 14, 36)
		pen.shape(lid, Pal.dark(c, 0.15))
		pen.rect(Rect2(-7, -98, 14, 40), 3, Pal.GOLD, 0.8)
	pen.rect(Rect2(-56, -62, 112, 62), 7, c)
	pen.rect(Rect2(-56, -62, 112, 12), 3, Pal.GOLD, 0.8)
	pen.rect(Rect2(-11, -56, 22, 26), 6, Pal.GOLD, 0.8)
	pen.spot(P(0, -44), 4, Pal.DARK)


# ------------------------------------------------------------------ food

static func fruit_at(pen: Pen, sp: String, c: Color, at: Vector2, s: float, with_face: bool, expr := "happy") -> void:
	pen.push(at, Vector2(s, s))
	match sp:
		"pear":
			pen.line(P(0, -78), P(4, -92), pen.ink, 4)
			pen.blob([P(0, -80), P(16, -62), P(30, -30), P(22, -4), P(0, 0), P(-22, -4), P(-30, -30), P(-16, -62)], c)
		"orange":
			pen.circle(P(0, -32), 32, c)
			pen.shape(Pen.leaf(P(0, -62), 22, 12, -0.6), Pal.GREEN, 0.7)
		"strawberry":
			pen.blob([P(-30, -52), P(0, -62), P(30, -52), P(22, -20), P(0, 0), P(-22, -20)], c)
			for at2: Vector2 in [P(-12, -40), P(12, -40), P(0, -24), P(-14, -22), P(14, -22)]:
				pen.spot(at2 + P(0, 8), 2.2, Pal.LEMON)
			pen.shape(Pen.star(P(0, -60), 18, 8, 5, PI, 0.2), Pal.GREEN, 0.7)
		"lemon":
			pen.blob([P(-38, -30), P(-24, -50), P(0, -56), P(24, -50), P(38, -30), P(24, -10), P(0, -4), P(-24, -10)], c)
		_:
			pen.line(P(0, -56), P(4, -72), pen.ink, 4)
			pen.shape(Pen.leaf(P(4, -68), 22, 12, -0.4), Pal.GREEN, 0.7)
			pen.blob([P(0, -54), P(18, -62), P(34, -42), P(28, -12), P(10, 0), P(-10, 0), P(-28, -12), P(-34, -42), P(-18, -62)], c)
	if with_face:
		pen.face(P(0, -30 if sp != "pear" else -28), 20, expr)
	else:
		pen.gloss(P(-12, -42 if sp != "pear" else -30), 6, 3.4)
	pen.pop()


static func fruit(pen: Pen, p: Dictionary) -> void:
	var sp: String = p.get("sp", "apple")
	var base := {"apple": Pal.RED, "pear": Pal.LIME, "orange": Pal.ORANGE, "strawberry": Pal.RED, "lemon": Pal.YELLOW}
	if sp == "watermelon":
		pen.ground_shadow(P(0, 0), 70, 9)
		var rind := Pen.arc_pts(P(0, -66), 76, 0.0, PI, 20, 66)
		pen.shape(rind, Pal.col(p, "c2", Pal.GREEN))
		var flesh := Pen.arc_pts(P(0, -66), 62, 0.0, PI, 20, 54)
		pen.patch(flesh, Pal.col(p, "c", Pal.RED))
		pen.line(P(-76, -66), P(76, -66), pen.ink, pen.lw)
		for i in int(p.get("n", 5)):
			pen.oval([P(-34, -50), P(30, -52), P(-2, -34), P(-22, -28), P(22, -30), P(0, -54)][i % 6], 3.4, 5, Pen.EYE)
		return
	if sp == "carrot":
		pen.ground_shadow(P(0, 0), 26, 6)
		for a: float in [-0.5, 0.0, 0.5]:
			pen.shape(Pen.leaf(P(0, -66), 36, 14, -PI / 2 + a), Pal.GREEN, 0.7)
		pen.blob([P(-18, -62), P(0, -72), P(18, -62), P(10, -24), P(0, 2), P(-10, -24)], Pal.col(p, "c", Pal.ORANGE))
		pen.face(P(0, -48), 13, p.get("expr", "happy"), false)
		return
	pen.ground_shadow(P(0, 0), 32, 7)
	fruit_at(pen, sp, Pal.col(p, "c", base.get(sp, Pal.RED)), P(0, 0), 1.0, p.get("face", true), p.get("expr", "happy"))


static func basket(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.WOOD)
	var n: int = p.get("n", 3)
	var sp: String = p.get("sp", "apple")
	var fc := Pal.col(p, "c2", Pal.RED)
	pen.ground_shadow(P(0, 0), 60)
	pen.arc(P(0, -62), 46, PI, TAU, 7, pen.ink, 56)
	pen.arc(P(0, -62), 46, PI, TAU, 3, c, 56)
	var at := [P(-26, -52), P(22, -54), P(-2, -62), P(-40, -48), P(40, -48)]
	for i in mini(n, 5):
		fruit_at(pen, sp, fc, at[i], 0.42, false)
	pen.poly([P(-58, -58), P(58, -58), P(44, 0), P(-44, 0)], c, 8)
	for i in 3:
		pen.line(P(-46 + i * 4, -42 + i * 15), P(46 - i * 4, -42 + i * 15), Pal.dark(c, 0.25), 3.4)
	pen.rect(Rect2(-62, -66, 124, 13), 6, Pal.light(c, 0.2))


static func crate(pen: Pen, p: Dictionary) -> void:
	var n: int = p.get("n", 4)
	var sp: String = p.get("sp", "apple")
	var base := {"apple": Pal.RED, "pear": Pal.LIME, "orange": Pal.ORANGE, "strawberry": Pal.RED, "lemon": Pal.YELLOW}
	var fc := Pal.col(p, "c", base.get(sp, Pal.RED))
	pen.ground_shadow(P(0, 0), 66)
	var at := [P(-36, -46), P(0, -48), P(36, -46), P(-18, -66), P(18, -66), P(0, -84)]
	for i in mini(n, 6):
		fruit_at(pen, sp, fc, at[i], 0.52, false)
	pen.rect(Rect2(-60, -50, 120, 50), 6, Pal.col(p, "c2", Pal.WOOD))
	pen.line(P(-52, -33), P(52, -33), Pal.dark(Pal.WOOD, 0.25), 3.4)
	pen.line(P(-52, -16), P(52, -16), Pal.dark(Pal.WOOD, 0.25), 3.4)


static func cake(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.ROSE)
	var icing := Pal.col(p, "c2", Pal.WHITE)
	var layers: int = p.get("layers", 2)
	var n: int = p.get("n", 3)
	pen.ground_shadow(P(0, 0), 84)
	pen.ellipse(P(0, -6), 84, 13, Pal.WHITE)
	var top := 0.0
	for i in layers:
		var w := 66.0 - i * 16.0
		var y := -8.0 - i * 46.0
		pen.rect(Rect2(-w, y - 48, w * 2, 48), 10, c if i % 2 == 0 else Pal.light(c, 0.3))
		var drip := [P(-w, y - 48), P(w, y - 48), P(w, y - 30)]
		var k := 5
		for j in k:
			var x := w - (j + 0.5) * (w * 2 / k)
			drip.append(P(x + w / k * 0.5, y - 26))
			drip.append(P(x, y - 16 + (j % 2) * 5))
		drip.append(P(-w, y - 30))
		pen.shape(Pen.rpoly(drip, 7), icing, 0.9, false)
		top = y - 48
	if layers == 1:
		pen.face(P(0, -18), 20, p.get("expr", "happy"))
	for i in n:
		var x := (i - (n - 1) * 0.5) * 20.0
		pen.rect(Rect2(x - 4.5, top - 30, 9, 30), 3, [Pal.SKY, Pal.YELLOW, Pal.LIME][i % 3], 0.7)
		pen.shape(Pen.leaf(P(x, top - 30), 17, 11, -PI / 2), Pal.ORANGE, 0.6)
	if p.get("cherry", false):
		pen.circle(P(0, top - 12), 12, Pal.RED, 0.8)


static func cupcake(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.PINK)
	pen.ground_shadow(P(0, 0), 38)
	if p.get("cherry", true):
		pen.curve([P(0, -92), P(6, -106), P(14, -110)], 3.4)
		pen.circle(P(0, -88), 11, Pal.RED, 0.8)
	pen.blob([P(-40, -46), P(-34, -70), P(-12, -84), P(12, -84), P(34, -70), P(40, -46), P(0, -38)], c)
	pen.arc(P(-2, -60), 18, PI + 0.5, TAU - 0.3, 3, Pal.light(c, 0.45), 9)
	pen.poly([P(-34, -46), P(34, -46), P(25, 0), P(-25, 0)], Pal.col(p, "c2", Pal.LEMON), 5)
	for x: float in [-14.0, 0.0, 14.0]:
		pen.line(P(x * 1.15, -40), P(x * 0.9, -6), Pal.dark(Pal.LEMON, 0.25), 3)
	if p.get("face", true):
		pen.face(P(0, -24), 16, p.get("expr", "happy"), false)


static func cup(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.SKY)
	pen.ground_shadow(P(0, 0), 40)
	pen.arc(P(34, -34), 17, -PI * 0.5, PI * 0.5, 13, pen.ink)
	pen.arc(P(34, -34), 17, -PI * 0.5, PI * 0.5, 6, c)
	pen.blob([P(-36, -66), P(36, -66), P(32, -20), P(18, 0), P(-18, 0), P(-32, -20)], c)
	pen.ellipse(P(0, -66), 36, 9, Pal.light(c, 0.5), 0.0, 0.9, false)
	pen.face(P(0, -34), 20, p.get("expr", "happy"))
	if p.get("steam", true):
		pen.curve([P(-10, -80), P(-16, -94), P(-8, -106), P(-14, -118)], 4, Pal.WHITE)
		pen.curve([P(10, -80), P(4, -94), P(12, -106), P(6, -118)], 4, Pal.WHITE)


static func teapot(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.TEAL)
	pen.ground_shadow(P(0, 0), 60)
	pen.arc(P(-50, -48), 24, PI * 0.5, PI * 1.5, 14, pen.ink)
	pen.arc(P(-50, -48), 24, PI * 0.5, PI * 1.5, 6.5, c)
	pen.blob([P(40, -34), P(66, -56), P(74, -86), P(88, -84), P(82, -50), P(52, -16)], c)
	pen.ellipse(P(0, -46), 54, 46, c)
	pen.ellipse(P(0, -88), 32, 9, Pal.light(c, 0.3))
	pen.circle(P(0, -102), 9, Pal.col(p, "c2", Pal.YELLOW))
	pen.face(P(0, -44), 28, p.get("expr", "happy"))
	if p.get("steam", false):
		pen.curve([P(84, -96), P(78, -110), P(88, -122), P(82, -136)], 4, Pal.WHITE)


static func pot(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.RED)
	pen.ground_shadow(P(0, 0), 60)
	pen.rect(Rect2(-78, -58, 28, 13), 6, Pal.DARK)
	pen.rect(Rect2(50, -58, 28, 13), 6, Pal.DARK)
	pen.rect(Rect2(-56, -70, 112, 70), 16, c)
	pen.face(P(0, -36), 26, p.get("expr", "happy"))
	pen.rect(Rect2(-62, -82, 124, 16), 8, Pal.light(c, 0.25))
	pen.circle(P(0, -90), 9, Pal.DARK)
	if p.get("steam", true):
		pen.curve([P(-22, -100), P(-30, -116), P(-18, -130), P(-26, -146)], 4.5, Pal.WHITE)
		pen.curve([P(22, -100), P(14, -116), P(26, -130), P(18, -146)], 4.5, Pal.WHITE)


static func cookies(pen: Pen, p: Dictionary) -> void:
	var n: int = p.get("n", 3)
	var sh: String = p.get("shape", "round")
	var c := Pal.col(p, "c", Pal.TAN)
	pen.ground_shadow(P(0, 0), 84, 10)
	pen.ellipse(P(0, -8), 86, 17, Pal.col(p, "c2", Pal.SKY))
	pen.ellipse(P(0, -11), 66, 11, Pal.light(Pal.col(p, "c2", Pal.SKY), 0.5), 0.0, 0.0, false)
	var at := [P(-44, -24), P(0, -20), P(44, -24), P(-22, -46), P(22, -46), P(0, -70)]
	for i in mini(n, 6):
		match sh:
			"star": pen.shape(Pen.star(at[i] + P(0, -4), 25, 12.5), c, 0.9)
			"heart": pen.shape(Pen.heart(at[i] + P(0, -4), 22), c, 0.9)
			_: pen.circle(at[i] + P(0, -4), 21, c, 0.9)
		for d: Vector2 in [P(-7, -8), P(6, -2), P(-2, 4)]:
			pen.spot(at[i] + d + P(0, -2), 2.8, Pal.BROWN)


static func icecream(pen: Pen, p: Dictionary) -> void:
	var n: int = p.get("n", 2)
	var cols := [Pal.col(p, "c", Pal.PINK), Pal.col(p, "c2", Pal.LEMON), Pal.TEAL]
	pen.poly([P(-26, -72), P(26, -72), P(0, 0)], Pal.TAN, 5)
	pen.line(P(-14, -56), P(8, -30), Pal.dark(Pal.TAN, 0.25), 3)
	pen.line(P(14, -56), P(-8, -30), Pal.dark(Pal.TAN, 0.25), 3)
	for i in n:
		pen.circle(P(0, -92 - i * 38), 29 - i * 2.0, cols[i % 3])
	pen.face(P(0, -90), 18, p.get("expr", "happy"))
	if p.get("cherry", false):
		pen.circle(P(0, -92 - (n - 1) * 38 - 32), 10, Pal.RED, 0.8)


static func lollipop(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.RED)
	pen.rect(Rect2(-4, -80, 8, 80), 3, Pal.WHITE)
	match p.get("shape", "round"):
		"heart": pen.shape(Pen.heart(P(0, -106), 40), c)
		"star": pen.shape(Pen.star(P(0, -110), 44, 23), c)
		_:
			pen.circle(P(0, -110), 38, c)
			pen.arc(P(0, -110), 25, 0.0, PI * 1.6, 5, Pal.WHITE)
			pen.arc(P(2, -108), 11, PI * 0.4, PI * 2.1, 5, Pal.WHITE)
	pen.gloss(P(-16, -128), 8, 4.5)


static func present(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.BLUE)
	var c2 := Pal.col(p, "c2", Pal.YELLOW)
	pen.ground_shadow(P(0, 0), 54)
	pen.rect(Rect2(-46, -70, 92, 70), 7, c)
	if p.get("style", "plain") == "dots":
		for at: Vector2 in [P(-30, -52), P(-28, -18), P(28, -50), P(30, -16)]:
			pen.spot(at, 5.5, Pal.light(c, 0.5))
	pen.patch(Pen.rrect(Rect2(-9, -68, 18, 66), 2), c2)
	pen.rect(Rect2(-52, -86, 104, 22), 7, Pal.light(c, 0.15))
	pen.patch(Pen.rrect(Rect2(-9, -84, 18, 18), 2), c2)
	if p.get("bow", true):
		pen.blob([P(0, -86), P(-26, -112), P(-36, -90)], c2)
		pen.blob([P(0, -86), P(26, -112), P(36, -90)], c2)
		pen.circle(P(0, -88), 8, Pal.light(c2, 0.3), 0.8)


# ------------------------------------------------------------------ garden, camp, street

static func watering_can(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.SKY)
	pen.ground_shadow(P(0, 0), 56)
	pen.arc(P(-42, -44), 26, PI * 0.5, PI * 1.5, 13, pen.ink)
	pen.arc(P(-42, -44), 26, PI * 0.5, PI * 1.5, 6, c)
	pen.poly([P(34, -30), P(80, -78), P(90, -68), P(44, -12)], c, 5)
	pen.ellipse(P(88, -78), 9, 17, Pal.light(c, 0.3), -0.75)
	pen.rect(Rect2(-42, -78, 84, 78), 12, c)
	pen.ellipse(P(0, -78), 42, 9, Pal.light(c, 0.4), 0.0, 0.9, false)
	pen.face(P(0, -38), 24, p.get("expr", "happy"))
	if p.get("drops", false):
		for at: Vector2 in [P(102, -58), P(112, -40), P(98, -30)]:
			pen.shape(Pen.leaf(at, 14, 9, PI / 2), Pal.SKY, 0.6)


static func lantern(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.RED)
	pen.ground_shadow(P(0, 0), 32)
	pen.patch(Pen.ell(P(0, -44), 64, 64), Color(1.0, 0.9, 0.5, 0.2))
	pen.arc(P(0, -88), 16, PI, TAU, 4.5, pen.ink)
	pen.rect(Rect2(-24, -12, 48, 12), 5, c)
	pen.rect(Rect2(-20, -76, 40, 66), 10, Pal.LEMON)
	pen.shape(Pen.leaf(P(0, -22), 34, 18, -PI / 2), Pal.ORANGE, 0.7)
	pen.rect(Rect2(-24, -88, 48, 14), 5, c)


static func campfire(pen: Pen, p: Dictionary) -> void:
	var n: int = p.get("n", 3)
	pen.patch(Pen.ell(P(0, -40), 96, 80), Color(1.0, 0.8, 0.4, 0.16))
	pen.ground_shadow(P(0, 0), 66)
	var flames := [[P(0, -8), 104.0, 52.0, Pal.ORANGE], [P(-26, -8), 70.0, 36.0, Pal.ORANGE], [P(26, -8), 74.0, 36.0, Pal.ORANGE]]
	for i in range(mini(n, 3) - 1, -1, -1):
		var f: Array = flames[i]
		pen.shape(Pen.leaf(f[0], f[1], f[2], -PI / 2, 0.75), f[3])
	pen.shape(Pen.leaf(P(0, -8), 60, 30, -PI / 2, 0.75), Pal.YELLOW, 0.0, false)
	pen.face(P(0, -30), 13, p.get("expr", "joy"), false)
	pen.push(P(0, -6), Vector2.ONE, 0.22)
	pen.rect(Rect2(-56, -11, 112, 21), 10, Pal.WOOD)
	pen.pop()
	pen.push(P(0, -6), Vector2.ONE, -0.22)
	pen.rect(Rect2(-56, -11, 112, 21), 10, Pal.BROWN)
	pen.pop()


static func backpack(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.BLUE)
	pen.ground_shadow(P(0, 0), 50)
	pen.arc(P(0, -100), 18, PI, TAU, 9, pen.ink)
	pen.arc(P(0, -100), 18, PI, TAU, 3.4, Pal.light(c, 0.2))
	pen.rect(Rect2(-44, -104, 88, 104), 26, c)
	pen.rect(Rect2(-30, -52, 60, 40), 12, Pal.light(c, 0.25))
	pen.rect(Rect2(-8, -58, 16, 16), 4, Pal.col(p, "c2", Pal.YELLOW), 0.8)
	pen.face(P(0, -76), 20, p.get("expr", "happy"))


static func signpost(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.WOOD)
	pen.ground_shadow(P(0, 0), 24, 6)
	pen.rect(Rect2(-7, -140, 14, 140), 4, Pal.BROWN)
	pen.poly([P(-48, -134), P(34, -134), P(64, -108), P(34, -82), P(-48, -82)], c, 6)
	pen.shape(Pen.star(P(-8, -108), 14, 7), Pal.col(p, "c2", Pal.YELLOW), 0.7)


static func lamppost(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.DARK)
	pen.ground_shadow(P(0, 0), 26, 6)
	pen.rect(Rect2(-6, -190, 12, 190), 4, c)
	pen.rect(Rect2(-16, -10, 32, 10), 4, c)
	if p.get("lit", true):
		pen.patch(Pen.ell(P(0, -214), 46, 46), Color(1.0, 0.92, 0.5, 0.28))
	pen.poly([P(-18, -234), P(18, -234), P(24, -194), P(-24, -194)], Pal.LEMON if p.get("lit", true) else Pal.GREY, 5)
	pen.poly([P(-26, -236), P(0, -258), P(26, -236)], c, 4)
