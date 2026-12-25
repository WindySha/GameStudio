extends RefCounted
## Animals. Every drawer paints around (0, 0) = the spot where the animal stands, about
## 100 to 160 units tall, looking to the right when it has a side. Parameters come in "p".

const Pen = preload("res://scripts/art/pen.gd")
const Pal = preload("res://scripts/art/pal.gd")

const SPECIES := {
	"bear": {"c": "b9824f", "c2": "f3d9b1", "ear": "round"},
	"panda": {"c": "fffdf6", "c2": "fffdf6", "ear": "round", "limb": "4b4250", "patch": true},
	"bunny": {"c": "fff4ec", "c2": "ffe3ea", "ear": "long", "tail": "puff"},
	"cat": {"c": "ffb45a", "c2": "fff1d6", "ear": "pointy", "tail": "long", "stripes": true},
	"fox": {"c": "f08a3c", "c2": "fff1d8", "ear": "pointy", "tail": "bushy", "tips": "5a3a2e"},
	"mouse": {"c": "c9c3d2", "c2": "f7eef0", "ear": "mouse", "tail": "thin"},
	"pig": {"c": "ffb3c4", "c2": "ffcfd9", "ear": "pointy", "snout": true},
	"dog": {"c": "ebc590", "c2": "fff4e0", "ear": "flop", "limb": "", "eyespot": true},
	"squirrel": {"c": "cf7c42", "c2": "ffe9cc", "ear": "pointy", "tail": "curl"},
	"frog": {"c": "7ccb5a", "c2": "dcf2a4", "ear": "none", "frog": true},
	"alien": {"c": "8fe06a", "c2": "c9f5a8", "ear": "antenna"},
	"lion": {"c": "ffc45a", "c2": "fff1d6", "ear": "round", "mane": "d9772e", "tail": "thin"},
}


static func draw(pen: Pen, kind: String, p: Dictionary) -> bool:
	match kind:
		"critter": critter(pen, p)
		"beast": beast(pen, p)
		"duck": duck(pen, p)
		"bird": bird(pen, p)
		"owl": owl(pen, p)
		"penguin": penguin(pen, p)
		"fish": fish(pen, p)
		"snail": snail(pen, p)
		"turtle": turtle(pen, p)
		"bee": bee(pen, p)
		"butterfly": butterfly(pen, p)
		"ladybug": ladybug(pen, p)
		"caterpillar": caterpillar(pen, p)
		"crab": crab(pen, p)
		"octopus": octopus(pen, p)
		"jellyfish": jellyfish(pen, p)
		"whale": whale(pen, p)
		"hedgehog": hedgehog(pen, p)
		"snowman": snowman(pen, p)
		"robot": robot(pen, p)
		_: return false
	return true


static func P(x: float, y: float) -> Vector2:
	return Vector2(x, y)


# ------------------------------------------------------------------ accessories

static func hat(pen: Pen, kind: String, c: Color, at: Vector2, s := 1.0) -> void:
	pen.push(at, Vector2(s, s))
	match kind:
		"party":
			pen.poly([P(-22, 0), P(0, -52), P(22, 0)], c, 5)
			pen.spot(P(-6, -12), 4.5, Pal.WHITE)
			pen.spot(P(6, -24), 4, Pal.WHITE)
			pen.spot(P(-1, -36), 3.2, Pal.WHITE)
			pen.circle(P(0, -54), 8, Pal.YELLOW)
		"crown":
			pen.poly([P(-24, 0), P(-28, -30), P(-13, -16), P(0, -36), P(13, -16), P(28, -30), P(24, 0)], Pal.GOLD, 3)
			pen.spot(P(0, -10), 4.5, c)
			pen.spot(P(-14, -8), 3.2, Pal.WHITE)
			pen.spot(P(14, -8), 3.2, Pal.WHITE)
		"top":
			pen.rect(Rect2(-18, -40, 36, 38), 5, c)
			pen.rect(Rect2(-30, -8, 60, 11), 5, c)
			pen.patch(Pen.rrect(Rect2(-17, -18, 34, 8), 2), Pal.RED)
		"cap":
			pen.shape(Pen.arc_pts(P(0, 0), 26, PI, TAU, 14), c)
			pen.ellipse(P(22, -2), 20, 6, Pal.dark(c, 0.15))
			pen.circle(P(0, -26), 5, Pal.light(c))
		"bow":
			pen.poly([P(0, 0), P(-22, -14), P(-22, 14)], c, 5)
			pen.poly([P(0, 0), P(22, -14), P(22, 14)], c, 5)
			pen.circle(P(0, 0), 7, Pal.light(c, 0.25))
		"chef":
			pen.circle(P(-14, -26), 14, Pal.WHITE)
			pen.circle(P(14, -26), 14, Pal.WHITE)
			pen.circle(P(0, -34), 16, Pal.WHITE)
			pen.rect(Rect2(-18, -22, 36, 24), 4, Pal.WHITE)
		"beanie":
			pen.shape(Pen.arc_pts(P(0, 0), 28, PI, TAU, 14), c)
			pen.rect(Rect2(-31, -8, 62, 13), 6, Pal.WHITE)
			pen.circle(P(0, -30), 9, Pal.WHITE)
	pen.pop()


static func scarf(pen: Pen, c: Color, at: Vector2, w: float) -> void:
	pen.rect(Rect2(at.x + w * 0.35, at.y, w * 0.34, w * 0.75), 5, c)
	pen.rect(Rect2(at.x - w, at.y - w * 0.2, w * 2.0, w * 0.4), w * 0.2, c)
	pen.line(at + P(w * 0.45, w * 0.5), at + P(w * 0.6, w * 0.5), Pal.light(c, 0.5), 3)


# ------------------------------------------------------------------ sitting animals, seen from the front

static func critter(pen: Pen, p: Dictionary) -> void:
	var sp: String = p.get("sp", "bear")
	var d: Dictionary = SPECIES[sp]
	var c := Pal.col(p, "c", Color(d.c))
	var c2 := Pal.col(p, "c2", Color(d.c2))
	var limb := c
	if d.get("limb", "") != "":
		limb = Color(d.limb)
	var expr: String = p.get("expr", "happy")
	pen.ground_shadow(P(0, 0), 50)

	match d.get("tail", ""):
		"bushy":
			pen.blob([P(26, -14), P(60, -20), P(80, -54), P(66, -92), P(48, -70), P(40, -40)], c)
			pen.patch(Pen.smooth([P(62, -66), P(72, -70), P(67, -90), P(56, -80)], true), Pal.WHITE)
		"curl":
			pen.blob([P(24, -10), P(62, -14), P(86, -50), P(80, -100), P(52, -118), P(40, -92), P(60, -76), P(52, -44), P(34, -34)], c)
		"long":
			pen.curve([P(26, -14), P(56, -12), P(70, -34), P(62, -58)], 13)
			pen.curve([P(26, -14), P(56, -12), P(70, -34), P(62, -58)], 7, c)
		"thin":
			pen.curve([P(26, -10), P(56, -6), P(66, -30), P(54, -44)], 5)
		"puff":
			pen.circle(P(34, -16), 14, Pal.WHITE)

	for side: float in [-1.0, 1.0]:
		pen.ellipse(P(side * 21, -7), 17, 11, limb)
	pen.ellipse(P(0, -46), 37, 41, c)
	pen.oval(P(0, -40), 23, 27, c2)
	for side: float in [-1.0, 1.0]:
		pen.ellipse(P(side * 34, -54), 10.5, 18, limb, side * 0.35)

	if d.has("mane"):
		var mane := []
		for i in 14:
			var a := TAU * i / 14.0
			mane.append(P(0, -104) + Vector2(cos(a), sin(a)) * (66.0 if i % 2 == 0 else 54.0))
		pen.blob(mane, Color(d.mane))

	var ear_in := Pal.ROSE
	match d.ear:
		"round":
			for side: float in [-1.0, 1.0]:
				pen.circle(P(side * 36, -134), 16, limb)
				if limb == c:
					pen.spot(P(side * 36, -133), 8, c2)
		"mouse":
			for side: float in [-1.0, 1.0]:
				pen.circle(P(side * 40, -136), 24, c)
				pen.spot(P(side * 40, -135), 14, ear_in)
		"pointy":
			var tip := Color(d.get("tips", "")) if d.has("tips") else c
			for side: float in [-1.0, 1.0]:
				pen.poly([P(side * 14, -134), P(side * 42, -166), P(side * 50, -114)], tip, 6)
				pen.patch(Pen.rpoly([P(side * 24, -134), P(side * 40, -152), P(side * 44, -124)], 4), ear_in if not d.has("tips") else c2)
		"long":
			for side: float in [-1.0, 1.0]:
				pen.ellipse(P(side * 20, -166), 12, 36, c, side * 0.13)
				pen.oval(P(side * 20, -164), 5.5, 25, ear_in, side * 0.13)
		"flop":
			for side: float in [-1.0, 1.0]:
				pen.ellipse(P(side * 47, -102), 13, 28, Pal.BROWN, side * 0.2)
		"antenna":
			for side: float in [-1.0, 1.0]:
				pen.curve([P(side * 16, -138), P(side * 24, -160), P(side * 30, -168)], 5)
				pen.circle(P(side * 30, -170), 8, Pal.YELLOW)

	pen.ellipse(P(0, -104), 50, 43, c)
	if d.get("stripes", false):
		for i in 3:
			pen.line(P(-10 + i * 10, -146), P(-9 + i * 9, -134), Pal.dark(c, 0.3), 4.5)
	if d.get("patch", false):
		for side: float in [-1.0, 1.0]:
			pen.oval(P(side * 18, -108), 12, 14, limb, side * 0.4)
	if d.get("eyespot", false):
		pen.oval(P(19, -110), 15, 16, Pal.BROWN)
	if d.get("frog", false):
		for side: float in [-1.0, 1.0]:
			pen.circle(P(side * 26, -140), 17, c)
			pen.spot(P(side * 26, -140), 11, Pal.WHITE)
			pen.spot(P(side * 26, -139), 6, Pen.EYE)
			pen.spot(P(side * 24, -142), 2.2, Pal.WHITE)
		for side: float in [-1.0, 1.0]:
			pen.oval(P(side * 34, -96), 9, 6, Color(Pen.BLUSH, 0.6))
		pen.arc(P(0, -108), 26, 0.35, PI - 0.35, 3.4, Pen.EYE)
	else:
		if d.ear != "antenna":
			pen.oval(P(0, -91), 23, 16, c2)
		if d.get("snout", false):
			pen.ellipse(P(0, -93), 15, 11, Pal.PINK, 0.0, 0.7)
			pen.spot(P(-5, -93), 2.6, Pen.EYE)
			pen.spot(P(5, -93), 2.6, Pen.EYE)
			pen.face(P(0, -110), 44, expr, true, Vector2.ZERO, 0.72)
		elif d.ear == "antenna":
			var eyes: int = p.get("n", 2)
			if eyes == 1:
				pen.circle(P(0, -112), 15, Pal.WHITE, 0.7)
				pen.spot(P(0, -111), 7, Pen.EYE)
				pen.spot(P(-2, -114), 2.4, Pal.WHITE)
			elif eyes == 3:
				for i in 3:
					pen.circle(P(-24 + i * 24, -114 - (6 if i == 1 else 0)), 10, Pal.WHITE, 0.7)
					pen.spot(P(-24 + i * 24, -113 - (6 if i == 1 else 0)), 4.6, Pen.EYE)
			else:
				for i in 2:
					pen.circle(P(-16 + i * 32, -112), 12, Pal.WHITE, 0.7)
					pen.spot(P(-16 + i * 32, -111), 5.5, Pen.EYE)
			pen.arc(P(0, -96), 13, 0.4, PI - 0.4, 3.2, Pen.EYE)
		else:
			pen.oval(P(0, -97), 7, 5, Pen.EYE)
			pen.face(P(0, -111), 44, "cat" if (sp == "cat" and expr == "happy") else expr, true, Vector2.ZERO, 0.5)

	var top := P(0, -144)
	if p.get("scarf", "") is Color or str(p.get("scarf", "")) != "":
		scarf(pen, Pal.col(p, "scarf", Pal.RED), P(0, -70), 34)
	if p.get("hat", "") != "":
		var hk: String = p.hat
		var hc := Pal.col(p, "hat_c", Pal.RED)
		if hk == "bow":
			hat(pen, hk, hc, P(30, -140), 0.85)
		else:
			hat(pen, hk, hc, top + (P(0, 2) if hk != "beanie" else P(0, 10)), 1.0 if hk != "beanie" else 1.5)
	if p.get("helmet", false):
		pen.circle(P(0, -106), 66, Color(1, 1, 1, 0.22), 0.8, false)
		pen.gloss(P(-30, -136), 16, 8, -0.7, 0.6)


# ------------------------------------------------------------------ four-legged animals, seen from the side

static func beast(pen: Pen, p: Dictionary) -> void:
	var sp: String = p.get("sp", "cow")
	var base := {"cow": "fffdf6", "pig": "ffb3c4", "sheep": "fffdf6", "pony": "e6b37a", "unicorn": "fffdf6", "dog": "ebc590", "dragon": "6fcf74", "deer": "cf9256"}
	var c := Pal.col(p, "c", Color(base.get(sp, "fffdf6")))
	var c2 := Pal.col(p, "c2", Pal.DARK if sp == "cow" else Pal.PINK)
	var leg := c if sp != "sheep" else Pal.DARK
	pen.ground_shadow(P(0, 0), 64)
	# tail
	match sp:
		"pig": pen.curve([P(-54, -60), P(-66, -68), P(-62, -78), P(-70, -84)], 5, Pal.dark(c, 0.3))
		"cow":
			pen.curve([P(-52, -66), P(-68, -54), P(-66, -30)], 5)
			pen.circle(P(-66, -26), 7, c2)
		"pony", "unicorn": pen.blob([P(-50, -70), P(-76, -62), P(-84, -30), P(-70, -14), P(-64, -40)], c2)
		"dragon": pen.blob([P(-44, -50), P(-84, -40), P(-104, -58), P(-86, -52), P(-50, -72)], c)
		"dog", "deer": pen.ellipse(P(-56, -72), 7, 15, c, -0.7)
		"sheep": pen.circle(P(-56, -58), 10, c)
	for x: float in [-36.0, 22.0]:
		pen.rect(Rect2(x - 7, -38, 15, 38), 6, Pal.dark(leg, 0.16))
	for x: float in [-20.0, 38.0]:
		pen.rect(Rect2(x - 7, -36, 15, 38), 6, leg)
	if sp == "dragon":
		pen.blob([P(-10, -84), P(-44, -128), P(-12, -118), P(4, -134), P(14, -112), P(30, -122), P(22, -84)], Pal.col(p, "c2", Pal.ORANGE))
	if sp == "sheep":
		var wool := []
		for i in 12:
			var a := TAU * i / 12.0
			wool.append(P(-2, -60) + Vector2(cos(a) * 58, sin(a) * 38) * (1.0 if i % 2 == 0 else 0.84))
		pen.blob(wool, c)
	else:
		pen.ellipse(P(-2, -58), 56, 33, c)
	if sp == "cow":
		var spots: int = p.get("n", 3)
		var at := [P(-22, -66), P(12, -50), P(-40, -48), P(20, -74), P(-6, -40)]
		var rr := [14.0, 11.0, 9.0, 8.0, 7.0]
		for i in mini(spots, 5):
			pen.oval(at[i], rr[i], rr[i] * 0.8, c2, 0.4 * i)
		pen.ellipse(P(2, -28), 10, 6, Pal.ROSE, 0.0, 0.7)
	if sp == "dragon":
		pen.oval(P(0, -44), 34, 14, Pal.LEMON)
		for i in 4:
			pen.poly([P(-34 + i * 18, -88), P(-26 + i * 18, -104), P(-18 + i * 18, -88)], Pal.col(p, "c2", Pal.ORANGE), 3, 0.8)
	# neck and head
	var hc := c if sp != "sheep" else Pal.DARK
	if sp in ["pony", "unicorn", "deer", "dragon"]:
		pen.poly([P(24, -56), P(34, -100), P(64, -100), P(54, -50)], c, 10)
	var hp := P(56, -96) if sp in ["pony", "unicorn", "deer", "dragon"] else P(52, -78)
	# ears / horns behind the head
	match sp:
		"cow":
			pen.poly([hp + P(-20, -22), hp + P(-26, -40), hp + P(-10, -26)], Pal.CREAM, 3, 0.8)
			pen.poly([hp + P(20, -22), hp + P(26, -40), hp + P(10, -26)], Pal.CREAM, 3, 0.8)
			pen.ellipse(hp + P(-30, -10), 12, 7, c2, -0.3)
			pen.ellipse(hp + P(30, -10), 12, 7, c2, 0.3)
		"pig":
			pen.poly([hp + P(-24, -14), hp + P(-22, -38), hp + P(-4, -24)], c, 5)
			pen.poly([hp + P(24, -14), hp + P(22, -38), hp + P(4, -24)], c, 5)
		"sheep":
			pen.ellipse(hp + P(-28, -4), 12, 7, hc, 0.4)
			pen.ellipse(hp + P(28, -4), 12, 7, hc, -0.4)
		"dog":
			pen.ellipse(hp + P(-24, 0), 10, 20, Pal.BROWN, 0.25)
			pen.ellipse(hp + P(24, 0), 10, 20, Pal.BROWN, -0.25)
		"pony", "unicorn", "deer":
			pen.poly([hp + P(-20, -14), hp + P(-20, -38), hp + P(-4, -22)], c, 5)
			pen.poly([hp + P(20, -14), hp + P(20, -38), hp + P(4, -22)], c, 5)
		"dragon":
			pen.poly([hp + P(-18, -18), hp + P(-22, -40), hp + P(-6, -24)], Pal.LEMON, 4, 0.8)
			pen.poly([hp + P(18, -18), hp + P(22, -40), hp + P(6, -24)], Pal.LEMON, 4, 0.8)
	if sp == "deer":
		for side: float in [-1.0, 1.0]:
			pen.curve([hp + P(side * 10, -24), hp + P(side * 16, -44), hp + P(side * 28, -54)], 5, Pal.BROWN)
			pen.curve([hp + P(side * 15, -40), hp + P(side * 6, -54)], 5, Pal.BROWN)
	pen.ellipse(hp, 29, 26, hc)
	match sp:
		"cow":
			pen.ellipse(hp + P(0, 12), 19, 12, Pal.ROSE, 0.0, 0.7)
			pen.spot(hp + P(-6, 11), 2.4, Pen.EYE)
			pen.spot(hp + P(6, 11), 2.4, Pen.EYE)
			pen.face(hp + P(0, -6), 26, p.get("expr", "happy"), false, Vector2.ZERO, 0.95)
		"pig":
			pen.ellipse(hp + P(0, 8), 12, 9, Pal.PINK, 0.0, 0.7)
			pen.spot(hp + P(-4, 8), 2.2, Pen.EYE)
			pen.spot(hp + P(4, 8), 2.2, Pen.EYE)
			pen.face(hp + P(0, -6), 26, p.get("expr", "happy"), true, Vector2.ZERO, 0.92)
		"sheep":
			pen.circle(hp + P(0, -22), 12, c)
			pen.circle(hp + P(-12, -18), 9, c)
			pen.circle(hp + P(12, -18), 9, c)
			pen.face(hp + P(0, 0), 26, p.get("expr", "happy"), true)
		_:
			if sp in ["pony", "unicorn"]:
				pen.blob([hp + P(-8, -30), hp + P(-30, -18), hp + P(-38, 14), hp + P(-22, 30), hp + P(-22, 0)], c2)
				pen.blob([hp + P(-6, -28), hp + P(8, -34), hp + P(10, -18), hp + P(-2, -16)], c2)
			if sp == "unicorn":
				pen.poly([hp + P(-6, -24), hp + P(2, -56), hp + P(10, -24)], Pal.GOLD, 3, 0.8)
			pen.oval(hp + P(0, 9), 16, 11, Pal.light(hc, 0.45))
			pen.oval(hp + P(0, 5), 5, 3.6, Pen.EYE)
			pen.face(hp + P(0, -5), 26, p.get("expr", "happy"), true, Vector2.ZERO, 0.62)
	if p.get("bell", false):
		pen.circle(hp + P(-6, 30), 8, Pal.GOLD)
	if p.get("hat", "") != "":
		hat(pen, p.hat, Pal.col(p, "hat_c", Pal.RED), hp + P(0, -22), 0.8)


# ------------------------------------------------------------------ birds

static func duck(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.YELLOW)
	var beak := Pal.col(p, "c2", Pal.ORANGE)
	var water: bool = p.get("water", false)
	if not water:
		pen.ground_shadow(P(0, 0), 40)
		pen.line(P(-6, -8), P(-8, 0), beak, 5)
		pen.line(P(10, -8), P(12, 0), beak, 5)
	pen.blob([P(-46, -34), P(-56, -56), P(-30, -48), P(10, -52), P(36, -34), P(24, -8), P(-20, -6)], c)
	pen.blob([P(-22, -34), P(0, -40), P(12, -28), P(-4, -18), P(-22, -22)], Pal.dark(c, 0.12), 0.7)
	pen.circle(P(30, -62), 24, c)
	pen.blob([P(48, -66), P(70, -60), P(50, -50)], beak, 0.8)
	pen.spot(P(36, -68), 4.6, Pen.EYE)
	pen.spot(P(35, -70), 1.7, Pal.WHITE)
	pen.oval(P(28, -56), 6, 4, Color(Pen.BLUSH, 0.6))
	if p.get("hat", "") != "":
		hat(pen, p.hat, Pal.col(p, "hat_c", Pal.RED), P(28, -84), 0.7)
	if water:
		pen.arc(P(-4, -6), 50, 0.15, PI - 0.15, 4, Color(1, 1, 1, 0.85), 9)
		pen.arc(P(-4, 2), 66, 0.3, PI - 0.3, 3.5, Color(1, 1, 1, 0.6), 10)


static func bird(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.BLUE)
	var belly := Pal.col(p, "c2", Pal.CREAM)
	pen.line(P(-4, -6), P(-4, 2), Pal.ORANGE, 4)
	pen.line(P(8, -6), P(8, 2), Pal.ORANGE, 4)
	pen.poly([P(-22, -30), P(-52, -40), P(-48, -20)], Pal.dark(c, 0.18), 5)
	pen.ellipse(P(0, -32), 30, 27, c)
	pen.oval(P(8, -24), 17, 15, belly)
	pen.blob([P(-18, -40), P(4, -38), P(-2, -22), P(-20, -20)], Pal.dark(c, 0.18), 0.7)
	pen.poly([P(26, -40), P(44, -34), P(27, -28)], Pal.ORANGE, 3, 0.8)
	pen.spot(P(15, -41), 4.2, Pen.EYE)
	pen.spot(P(14, -43), 1.5, Pal.WHITE)
	pen.oval(P(12, -31), 5, 3.4, Color(Pen.BLUSH, 0.65))
	if p.get("crest", false):
		pen.blob([P(-2, -56), P(2, -74), P(10, -62), P(16, -72), P(14, -54)], Pal.YELLOW, 0.8)


static func owl(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.BROWN)
	var c2 := Pal.col(p, "c2", Pal.TAN)
	pen.poly([P(-30, -86), P(-36, -118), P(-10, -100)], c, 5)
	pen.poly([P(30, -86), P(36, -118), P(10, -100)], c, 5)
	pen.ellipse(P(0, -56), 44, 54, c)
	pen.oval(P(0, -36), 26, 30, c2)
	for i in 3:
		pen.arc(P(-12 + i * 12, -36 + (i % 2) * 10), 5, 0.2, PI - 0.2, 3, Pal.dark(c2, 0.3))
	pen.ellipse(P(-42, -50), 12, 28, Pal.dark(c, 0.15), 0.2)
	pen.ellipse(P(42, -50), 12, 28, Pal.dark(c, 0.15), -0.2)
	var asleep: bool = p.get("expr", "") == "sleep"
	for side: float in [-1.0, 1.0]:
		pen.circle(P(side * 18, -78), 17, Pal.WHITE, 0.7)
		if asleep:
			pen.arc(P(side * 18, -80), 9, 0.2, PI - 0.2, 3.4, Pen.EYE)
		else:
			pen.spot(P(side * 18, -77), 8.5, Pen.EYE)
			pen.spot(P(side * 18 - 3, -81), 3, Pal.WHITE)
	pen.poly([P(-7, -68), P(7, -68), P(0, -54)], Pal.ORANGE, 3, 0.8)
	pen.line(P(-14, -3), P(-14, 2), Pal.ORANGE, 5)
	pen.line(P(14, -3), P(14, 2), Pal.ORANGE, 5)


static func penguin(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.NAVY)
	pen.ground_shadow(P(0, 0), 42)
	pen.ellipse(P(-16, -4), 15, 8, Pal.ORANGE)
	pen.ellipse(P(16, -4), 15, 8, Pal.ORANGE)
	pen.ellipse(P(-40, -56), 11, 30, c, 0.35)
	pen.ellipse(P(40, -56), 11, 30, c, -0.35)
	pen.blob([P(0, -128), P(36, -108), P(42, -50), P(26, -8), P(-26, -8), P(-42, -50), P(-36, -108)], c)
	pen.patch(Pen.smooth([P(0, -104), P(24, -92), P(30, -48), P(18, -14), P(-18, -14), P(-30, -48), P(-24, -92)], true), Pal.WHITE)
	pen.face(P(0, -90), 32, p.get("expr", "happy"), true, Vector2.ZERO, 0.75)
	pen.poly([P(-8, -86), P(8, -86), P(0, -74)], Pal.ORANGE, 3, 0.8)
	if p.get("scarf", "") is Color or str(p.get("scarf", "")) != "":
		scarf(pen, Pal.col(p, "scarf", Pal.RED), P(0, -62), 32)
	if p.get("hat", "") != "":
		hat(pen, p.hat, Pal.col(p, "hat_c", Pal.RED), P(0, -118), 1.25)


# ------------------------------------------------------------------ water animals

static func fish(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.ORANGE)
	var c2 := Pal.col(p, "c2", Pal.WHITE)
	var stripes: int = p.get("n", 2)
	pen.poly([P(-30, -34), P(-66, -60), P(-58, -34), P(-66, -8)], Pal.dark(c, 0.12), 8)
	pen.blob([P(-8, -60), P(6, -78), P(24, -62)], Pal.dark(c, 0.12))
	pen.ellipse(P(0, -34), 44, 30, c)
	for i in stripes:
		var x := -22.0 + i * 17.0
		var h := sqrt(maxf(0.0, 1.0 - pow(x / 44.0, 2))) * 30.0 - 3.0
		pen.patch(Pen.rrect(Rect2(x - 5, -34 - h, 10, h * 2), 5), c2)
	pen.blob([P(-6, -30), P(-22, -20), P(-8, -14)], Pal.dark(c, 0.12), 0.7)
	pen.circle(P(24, -40), 9, Pal.WHITE, 0.6, false)
	pen.spot(P(26, -40), 4.6, Pen.EYE)
	pen.spot(P(25, -42), 1.6, Pal.WHITE)
	pen.arc(P(34, -28), 7, 0.5, PI - 0.3, 3, Pen.EYE)
	pen.oval(P(18, -26), 6, 4, Color(Pen.BLUSH, 0.6))


static func whale(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.BLUE)
	pen.blob([P(-70, -50), P(-104, -84), P(-92, -50), P(-108, -30)], c)
	pen.blob([P(-78, -40), P(-50, -78), P(10, -92), P(64, -74), P(84, -40), P(60, -10), P(-20, -6)], c)
	pen.patch(Pen.smooth([P(-50, -22), P(0, -28), P(60, -30), P(70, -20), P(50, -12), P(-20, -9)], true), Pal.light(c, 0.6))
	pen.blob([P(-4, -24), P(-22, -4), P(4, -8)], Pal.dark(c, 0.14), 0.8)
	pen.spot(P(52, -52), 5.5, Pen.EYE)
	pen.spot(P(51, -54), 2, Pal.WHITE)
	pen.arc(P(66, -40), 12, 1.2, PI - 0.2, 3.4, Pen.EYE)
	pen.oval(P(42, -40), 8, 5, Color(Pen.BLUSH, 0.6))
	if p.get("spout", true):
		pen.curve([P(10, -94), P(8, -116), P(-6, -128)], 6, Pal.WHITE)
		pen.curve([P(10, -94), P(14, -118), P(28, -128)], 6, Pal.WHITE)


static func crab(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.RED)
	pen.ground_shadow(P(0, 0), 50, 8)
	for side: float in [-1.0, 1.0]:
		for i in 3:
			pen.curve([P(side * (24 + i * 8), -18), P(side * (44 + i * 8), -14 + i * 2), P(side * (50 + i * 9), -2)], 5)
		pen.curve([P(side * 34, -34), P(side * 54, -48), P(side * 52, -62)], 9)
		pen.curve([P(side * 34, -34), P(side * 54, -48), P(side * 52, -62)], 4, c)
		var big: float = 1.0 if not (p.get("big_claw", false) and side > 0.0) else 1.5
		pen.circle(P(side * 54, -72), 15 * big, c)
		pen.patch(Pen.rpoly([P(side * 54, -74), P(side * 48, -72 - 18 * big), P(side * 60, -72 - 18 * big)], 2), pen.ink)
	pen.ellipse(P(0, -30), 42, 28, c)
	for side: float in [-1.0, 1.0]:
		pen.line(P(side * 14, -54), P(side * 16, -68), pen.ink, 4)
		pen.circle(P(side * 16, -72), 9, Pal.WHITE, 0.7)
		pen.spot(P(side * 16, -71), 4.4, Pen.EYE)
	pen.face(P(0, -40), 34, p.get("expr", "happy"), true, Vector2.ZERO, 0.4, false)


static func octopus(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.PINK)
	var legs: int = p.get("n", 6)
	for i in legs:
		var t := (i + 0.5) / legs
		var x := lerpf(-52.0, 52.0, t)
		var sway := 12.0 * (1.0 if i % 2 == 0 else -1.0)
		var pts := [P(x * 0.6, -40), P(x * 0.85 + sway * 0.3, -22), P(x + sway, -6), P(x + sway * 0.2, 6)]
		pen.curve(pts, 16)
		pen.curve(pts, 10, c)
	pen.ellipse(P(0, -70), 50, 46, c)
	pen.gloss(P(-22, -96), 12, 6)
	pen.face(P(0, -62), 42, p.get("expr", "happy"))


static func jellyfish(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.LILAC)
	var n: int = p.get("n", 4)
	for i in n:
		var x := lerpf(-30.0, 30.0, (i + 0.5) / n)
		pen.curve([P(x, -40), P(x + 8, -24), P(x - 6, -8), P(x + 4, 6)], 6, Pal.dark(c, 0.12))
	var dome := Pen.arc_pts(P(0, -40), 46, PI, TAU, 18, 50)
	for i in 5:
		dome.append(P(46 - i * 23 - 11.5, -32))
		dome.append(P(46 - (i + 1) * 23, -40))
	pen.shape(dome, c)
	pen.gloss(P(-20, -70), 10, 5)
	pen.face(P(0, -58), 34, p.get("expr", "happy"))


static func turtle(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.GREEN)
	var shell := Pal.col(p, "c2", Pal.FOREST)
	pen.ground_shadow(P(0, 0), 56)
	pen.ellipse(P(-30, -8), 13, 9, c)
	pen.ellipse(P(26, -8), 13, 9, c)
	pen.poly([P(-48, -22), P(-66, -16), P(-50, -10)], c, 4)
	pen.circle(P(56, -42), 22, c)
	pen.shape(Pen.arc_pts(P(-4, -16), 52, PI, TAU, 18, 50), shell)
	var n: int = p.get("n", 3)
	for i in n:
		var x := lerpf(-34.0, 26.0, (i + 0.5) / n)
		pen.circle(P(x, -38 - (8 if i % 2 == 1 else 0)), 9.5, Pal.light(shell, 0.4), 0.6, false)
	pen.rect(Rect2(-58, -22, 108, 11), 5, Pal.light(shell, 0.3))
	pen.face(P(60, -44), 19, p.get("expr", "happy"))


# ------------------------------------------------------------------ small creatures

static func snail(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.ORANGE)
	var body := Pal.col(p, "c2", Pal.LEMON)
	pen.ground_shadow(P(0, 0), 54, 8)
	pen.blob([P(-54, -6), P(-30, -18), P(30, -18), P(46, -52), P(66, -56), P(70, -34), P(58, -4), P(0, 0)], body)
	pen.line(P(52, -56), P(46, -76), pen.ink, 4)
	pen.line(P(64, -58), P(70, -78), pen.ink, 4)
	pen.circle(P(46, -79), 5.5, body, 0.7)
	pen.circle(P(70, -81), 5.5, body, 0.7)
	pen.circle(P(-8, -48), 38, c)
	pen.arc(P(-8, -48), 24, -0.5, PI * 1.3, 4.5, Pal.dark(c, 0.35))
	pen.arc(P(-6, -46), 11, 0.5, PI * 1.9, 4.5, Pal.dark(c, 0.35))
	pen.spot(P(58, -42), 3.6, Pen.EYE)
	pen.arc(P(60, -32), 6, 0.3, PI - 0.6, 2.8, Pen.EYE)
	pen.oval(P(50, -32), 5, 3.4, Color(Pen.BLUSH, 0.6))


static func bee(pen: Pen, p: Dictionary) -> void:
	var stripes: int = p.get("n", 2)
	pen.ellipse(P(-10, -62), 15, 24, Color(1, 1, 1, 0.8), -0.5, 0.7, false)
	pen.ellipse(P(10, -64), 15, 24, Color(1, 1, 1, 0.8), 0.3, 0.7, false)
	pen.poly([P(-36, -34), P(-50, -30), P(-36, -26)], Pen.EYE, 2, 0.0)
	pen.ellipse(P(0, -32), 36, 26, Pal.col(p, "c", Pal.YELLOW))
	for i in stripes:
		var x := -20.0 + i * 16.0
		var h := sqrt(maxf(0.0, 1.0 - pow(x / 36.0, 2))) * 26.0 - 3.0
		pen.patch(Pen.rrect(Rect2(x - 5, -32 - h, 10, h * 2), 4), Pen.EYE)
	pen.curve([P(22, -54), P(28, -68), P(36, -70)], 3.4)
	pen.curve([P(14, -56), P(16, -70), P(22, -74)], 3.4)
	pen.spot(P(20, -38), 4.4, Pen.EYE)
	pen.spot(P(19, -40), 1.5, Pal.WHITE)
	pen.arc(P(24, -28), 6, 0.4, PI - 0.5, 2.8, Pen.EYE)
	pen.oval(P(12, -28), 5, 3.4, Color(Pen.BLUSH, 0.7))


static func butterfly(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.PINK)
	var c2 := Pal.col(p, "c2", Pal.YELLOW)
	var sh: String = p.get("shape", "round")
	for side: float in [-1.0, 1.0]:
		if sh == "pointy":
			pen.poly([P(side * 4, -44), P(side * 30, -92), P(side * 58, -70), P(side * 40, -40)], c, 9)
			pen.poly([P(side * 4, -40), P(side * 44, -34), P(side * 44, -6), P(side * 18, -10)], Pal.dark(c, 0.1), 8)
		else:
			pen.ellipse(P(side * 30, -62), 27, 25, c, side * 0.5)
			pen.ellipse(P(side * 24, -26), 20, 18, Pal.dark(c, 0.1), -side * 0.4)
		pen.spot(P(side * 32, -62), 9, c2)
		pen.spot(P(side * 24, -26), 6, c2)
	pen.curve([P(-3, -78), P(-10, -96), P(-18, -100)], 3.4)
	pen.curve([P(3, -78), P(10, -96), P(18, -100)], 3.4)
	pen.ellipse(P(0, -44), 9, 34, Pal.DARK)
	pen.circle(P(0, -78), 12, Pal.TAN)
	pen.spot(P(-4, -80), 2.4, Pen.EYE)
	pen.spot(P(4, -80), 2.4, Pen.EYE)
	pen.arc(P(0, -76), 4, 0.3, PI - 0.3, 2.2, Pen.EYE)


static func ladybug(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.RED)
	var n: int = p.get("n", 4)
	pen.ground_shadow(P(0, 0), 42, 7)
	for i in 3:
		pen.line(P(-22 + i * 18, -8), P(-26 + i * 18, 1), pen.ink, 4)
	pen.circle(P(36, -30), 20, Pal.DARK)
	pen.curve([P(40, -48), P(46, -62), P(54, -62)], 3.4)
	pen.curve([P(30, -48), P(30, -64), P(38, -68)], 3.4)
	pen.shape(Pen.arc_pts(P(-4, -6), 44, PI, TAU, 18, 46), c)
	pen.line(P(-4, -52), P(-4, -8), Pal.dark(c, 0.4), 3)
	var at := [P(-24, -28), P(14, -28), P(-12, -42), P(22, -14), P(-30, -12), P(2, -16)]
	for i in mini(n, 6):
		pen.spot(at[i], 6.5, Pen.EYE)
	pen.spot(P(42, -34), 4.2, Pal.WHITE)
	pen.spot(P(43, -33), 2.2, Pen.EYE)
	pen.arc(P(46, -24), 5, 0.4, PI - 0.6, 2.4, Pal.WHITE)
	pen.oval(P(36, -22), 4.4, 3, Color(Pen.BLUSH, 0.8))


static func caterpillar(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.LIME)
	var n: int = p.get("n", 4)
	pen.ground_shadow(P(-n * 10 + 14, 0), 24 + n * 14, 8)
	for i in range(n, 0, -1):
		var x := -i * 28.0 + 8.0
		pen.line(P(x - 6, -6), P(x - 7, 2), pen.ink, 4)
		pen.line(P(x + 6, -6), P(x + 7, 2), pen.ink, 4)
		pen.circle(P(x, -22 - (4 if i % 2 == 0 else 0)), 19, c if i % 2 == 1 else Pal.dark(c, 0.12))
	pen.curve([P(14, -52), P(10, -70), P(2, -74)], 3.4)
	pen.curve([P(26, -52), P(34, -68), P(42, -68)], 3.4)
	pen.circle(P(20, -30), 25, c)
	pen.face(P(22, -32), 21, p.get("expr", "happy"))


static func hedgehog(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.BROWN)
	pen.ground_shadow(P(0, 0), 56)
	var spikes := []
	for i in 13:
		var a := PI + PI * i / 12.0
		var r := 58.0 if i % 2 == 0 else 44.0
		spikes.append(P(-8, -14) + Vector2(cos(a) * r * 1.02, sin(a) * r))
	spikes.append(P(46, -8))
	spikes.append(P(-60, -8))
	pen.poly(spikes, c, 5)
	pen.blob([P(-4, -8), P(4, -42), P(40, -44), P(74, -26), P(60, -8)], Pal.TAN)
	pen.circle(P(74, -27), 6, Pen.EYE, 0.0, false)
	pen.spot(P(46, -32), 4.2, Pen.EYE)
	pen.spot(P(45, -34), 1.5, Pal.WHITE)
	pen.arc(P(56, -20), 6, 0.3, PI - 0.5, 2.6, Pen.EYE)
	pen.oval(P(40, -20), 6, 4, Color(Pen.BLUSH, 0.65))
	pen.ellipse(P(-20, -5), 11, 6, Pal.TAN)
	pen.ellipse(P(30, -5), 11, 6, Pal.TAN)
	if p.get("apple", false):
		pen.circle(P(-12, -66), 13, Pal.RED)
		pen.line(P(-12, -78), P(-9, -86), pen.ink, 3.4)


# ------------------------------------------------------------------ made things with a face

static func snowman(pen: Pen, p: Dictionary) -> void:
	var balls: int = p.get("balls", 3)
	var buttons: int = p.get("n", 3)
	pen.ground_shadow(P(0, 0), 58)
	var head_y := -150.0 if balls == 3 else -108.0
	pen.curve([P(-34, -86), P(-62, -104), P(-74, -120)], 5, Pal.BROWN)
	pen.curve([P(34, -86), P(62, -104), P(74, -120)], 5, Pal.BROWN)
	pen.circle(P(0, -42), 46, Pal.WHITE)
	if balls == 3:
		pen.circle(P(0, -100), 35, Pal.WHITE)
	pen.circle(P(0, head_y), 29, Pal.WHITE)
	for i in buttons:
		pen.spot(P(0, -30 - i * 20 if balls == 2 else -52 - i * 22), 5, Pen.EYE)
	pen.face(P(0, head_y - 4), 26, p.get("expr", "happy"), true, Vector2.ZERO, 0.6)
	pen.poly([P(0, head_y - 2), P(26, head_y + 4), P(0, head_y + 7)], Pal.ORANGE, 2.5, 0.8)
	if p.get("scarf", "") is Color or str(p.get("scarf", "")) != "":
		scarf(pen, Pal.col(p, "scarf", Pal.RED), P(0, head_y + 30), 30)
	if p.get("hat", "") != "":
		hat(pen, p.hat, Pal.col(p, "hat_c", Pal.DARK), P(0, head_y - 24), 1.05)


static func robot(pen: Pen, p: Dictionary) -> void:
	var c := Pal.col(p, "c", Pal.SKY)
	var c2 := Pal.col(p, "c2", Pal.YELLOW)
	pen.ground_shadow(P(0, 0), 46)
	pen.rect(Rect2(-26, -20, 18, 20), 5, Pal.GREY)
	pen.rect(Rect2(8, -20, 18, 20), 5, Pal.GREY)
	pen.rect(Rect2(-52, -72, 16, 36), 7, Pal.GREY)
	pen.rect(Rect2(36, -72, 16, 36), 7, Pal.GREY)
	pen.rect(Rect2(-36, -78, 72, 60), 12, c)
	var n: int = p.get("n", 3)
	for i in n:
		pen.circle(P(-18 + i * 18, -40), 6.5, [Pal.RED, c2, Pal.GREEN][i % 3], 0.6, false)
	pen.line(P(0, -128), P(0, -146), pen.ink, 4)
	if p.get("shape", "round") == "star":
		pen.shape(Pen.star(P(0, -152), 12, 6), c2, 0.7)
	else:
		pen.circle(P(0, -152), 8, c2, 0.7)
	pen.rect(Rect2(-40, -130, 80, 56), 14, Pal.light(c, 0.25))
	pen.rect(Rect2(-30, -120, 60, 32), 9, Pal.WHITE, 0.6, false)
	pen.face(P(0, -108), 26, p.get("expr", "happy"), false, Vector2.ZERO, 0.4)
