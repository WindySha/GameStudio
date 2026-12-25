extends RefCounted
## The colours the pictures are painted with, and two small helpers to read parameters.

const RED := Color("ee5b5b")
const ORANGE := Color("ff9a3d")
const YELLOW := Color("ffd34d")
const LEMON := Color("fff0a0")
const LIME := Color("a9db5c")
const GREEN := Color("5cbf6c")
const FOREST := Color("3f9a62")
const TEAL := Color("3fc1b0")
const SKY := Color("79cdfa")
const BLUE := Color("4b8fe6")
const NAVY := Color("34467d")
const PURPLE := Color("9a7be2")
const LILAC := Color("cbb5f5")
const PINK := Color("ff8fb8")
const ROSE := Color("ffc2d4")
const BROWN := Color("a9744b")
const WOOD := Color("c8925c")
const TAN := Color("ebc590")
const CREAM := Color("fff1d6")
const WHITE := Color("fffdf6")
const GREY := Color("b8bccb")
const STONE := Color("d9d5e0")
const DARK := Color("5b4a5c")
const GOLD := Color("ffc531")


## A colour parameter: given as a Color or as text such as "ff8800".
static func col(p: Dictionary, key: String, fallback: Color) -> Color:
	var v: Variant = p.get(key)
	if v is Color:
		return v
	if v is String and v != "":
		return Color(v)
	return fallback


static func light(c: Color, amount := 0.35) -> Color:
	return c.lerp(Color.WHITE, amount)


static func dark(c: Color, amount := 0.2) -> Color:
	return c.lerp(Color("3a2440"), amount)
