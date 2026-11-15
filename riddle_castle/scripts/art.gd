extends RefCounted
## Drawing toolkit shared by every screen: the whole game is drawn with code, in a flat
## cartoon style with dark outlines. Everything is static and takes the CanvasItem to
## draw on as its first argument (call these only from inside a _draw()).
##
##   const Art = preload("res://scripts/art.gd")
##   Art.box(self, Rect2(10, 10, 200, 80), Art.CREAM, 16, Art.INK, 3)

const INK := Color("2a2340")
const CREAM := Color("fff4dc")
const PAPER := Color("fbe9bd")
const GOLD := Color("ffc93c")
const ORANGE := Color("ff9f43")
const RED := Color("ef5b5b")
const PINK := Color("ff8fab")
const GREEN := Color("5cc46b")
const TEAL := Color("3fb6b2")
const BLUE := Color("4d8fe8")
const PURPLE := Color("8a6fd6")
const NAVY := Color("1b1733")
const WHITE := Color("ffffff")
const WOOD := Color("b9783f")
const WOOD_DARK := Color("8a5529")
const STONE := Color("b8ad9a")
const CLEAR := Color(0, 0, 0, 0)

## Chinese text uses the playful ZCOOL KuaiLe; digits, Latin letters and maths signs come
## from the engine's built-in Open Sans, because numbers must be instantly readable in a
## puzzle game (KuaiLe's 0, 3 and 6 are too fancy).
const CJK: FontFile = preload("res://assets/fonts/ZCOOLKuaiLe-Regular.ttf")
static var FONT: Font
const L := HORIZONTAL_ALIGNMENT_LEFT
const C := HORIZONTAL_ALIGNMENT_CENTER
const R := HORIZONTAL_ALIGNMENT_RIGHT

const NO_LINE_START := "，。！？、；：）》”’…—,.!?;:)%"

static var _boxes := {}
static var _wraps := {}
static var _glow: GradientTexture2D


static func _static_init() -> void:
	var mixed := FontVariation.new()
	mixed.base_font = ThemeDB.fallback_font
	mixed.variation_embolden = 0.55
	mixed.fallbacks = [CJK]
	FONT = mixed


# ----------------------------------------------------------------- basic shapes

## Rounded rectangle (anti-aliased), optional border and soft drop shadow.
static func box(ci: CanvasItem, r: Rect2, fill: Color, radius := 14.0, border := CLEAR,
		bw := 0.0, shadow := 0.0) -> void:
	var key := [fill, radius, border, bw, shadow]
	var sb: StyleBoxFlat = _boxes.get(key)
	if sb == null:
		sb = StyleBoxFlat.new()
		sb.bg_color = fill
		sb.set_corner_radius_all(int(radius))
		sb.corner_detail = 10
		sb.border_color = border
		sb.set_border_width_all(int(bw))
		if shadow > 0.0:
			sb.shadow_color = Color(0, 0, 0, 0.28)
			sb.shadow_size = int(shadow)
			sb.shadow_offset = Vector2(0, shadow * 0.5)
		_boxes[key] = sb
	sb.draw(ci.get_canvas_item(), r)


## A raised button face: darker lip underneath, used for anything "pressable" in drawings.
static func slab(ci: CanvasItem, r: Rect2, fill: Color, radius := 14.0, lip := 6.0,
		border := INK, bw := 3.0) -> void:
	box(ci, Rect2(r.position + Vector2(0, lip), r.size), fill.darkened(0.3), radius, border, bw)
	box(ci, r, fill, radius, border, bw)


## Vertical gradient rectangle.
static func grad(ci: CanvasItem, r: Rect2, top: Color, bottom: Color) -> void:
	ci.draw_polygon(
		PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([top, top, bottom, bottom]))


static func disc(ci: CanvasItem, c: Vector2, radius: float, fill: Color, border := INK, bw := 3.0) -> void:
	ci.draw_circle(c, radius, fill, true, -1.0, true)
	if bw > 0.0 and border.a > 0.0:
		ci.draw_circle(c, radius, border, false, bw, true)


static func ring(ci: CanvasItem, c: Vector2, radius: float, col: Color, w := 3.0) -> void:
	ci.draw_circle(c, radius, col, false, w, true)


static func oval_pts(c: Vector2, rx: float, ry: float, n := 36) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


static func oval(ci: CanvasItem, c: Vector2, rx: float, ry: float, fill: Color, border := INK, bw := 3.0) -> void:
	poly(ci, oval_pts(c, rx, ry), fill, border, bw)


## Filled polygon with an anti-aliased outline (the outline also hides jagged edges).
static func poly(ci: CanvasItem, pts: PackedVector2Array, fill: Color, border := INK, bw := 3.0) -> void:
	if fill.a > 0.0:
		ci.draw_colored_polygon(pts, fill)
	if bw > 0.0 and border.a > 0.0:
		var closed := PackedVector2Array(pts)
		closed.append(pts[0])
		ci.draw_polyline(closed, border, bw, true)


## Filled polygon cut off at the edges of a rectangle (no outline).
static func clipped(ci: CanvasItem, pts: PackedVector2Array, r: Rect2, fill: Color) -> void:
	var frame := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	for part in Geometry2D.intersect_polygons(pts, frame):
		if part.size() >= 3:
			ci.draw_colored_polygon(part, fill)


static func line(ci: CanvasItem, a: Vector2, b: Vector2, col := INK, w := 3.0) -> void:
	ci.draw_line(a, b, col, w, true)


static func path(ci: CanvasItem, pts: PackedVector2Array, col := INK, w := 3.0) -> void:
	ci.draw_polyline(pts, col, w, true)


static func arc(ci: CanvasItem, c: Vector2, radius: float, from: float, to: float, col := INK, w := 3.0) -> void:
	ci.draw_arc(c, radius, from, to, 24, col, w, true)


static func tri(ci: CanvasItem, a: Vector2, b: Vector2, c: Vector2, fill: Color, border := INK, bw := 3.0) -> void:
	poly(ci, PackedVector2Array([a, b, c]), fill, border, bw)


## Soft elliptical ground shadow.
static func shadow(ci: CanvasItem, c: Vector2, rx: float, ry: float, alpha := 0.22) -> void:
	ci.draw_colored_polygon(oval_pts(c, rx, ry, 24), Color(0, 0, 0, alpha))


## Soft round glow (radial gradient to transparent).
static func glow(ci: CanvasItem, c: Vector2, radius: float, col: Color) -> void:
	if _glow == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		_glow = GradientTexture2D.new()
		_glow.gradient = g
		_glow.fill = GradientTexture2D.FILL_RADIAL
		_glow.fill_from = Vector2(0.5, 0.5)
		_glow.fill_to = Vector2(1.0, 0.5)
		_glow.width = 128
		_glow.height = 128
	ci.draw_texture_rect(_glow, Rect2(c - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false, col)


static func star_pts(c: Vector2, radius: float, inner := 0.46, points := 5, rot := -PI / 2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in points * 2:
		var rr := radius if i % 2 == 0 else radius * inner
		var a := rot + PI * i / points
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	return pts


static func star(ci: CanvasItem, c: Vector2, radius: float, fill := GOLD, border := INK, bw := 3.0) -> void:
	poly(ci, star_pts(c, radius), fill, border, bw)


## Four-pointed twinkle.
static func sparkle(ci: CanvasItem, c: Vector2, radius: float, col := WHITE) -> void:
	ci.draw_colored_polygon(star_pts(c, radius, 0.28, 4), col)


## Arrow from a to b with a triangular head.
static func arrow(ci: CanvasItem, a: Vector2, b: Vector2, col := INK, w := 5.0, head := 16.0) -> void:
	var d := (b - a).normalized()
	var n := Vector2(-d.y, d.x)
	line(ci, a, b - d * head * 0.8, col, w)
	ci.draw_colored_polygon(PackedVector2Array([b, b - d * head + n * head * 0.6, b - d * head - n * head * 0.6]), col)


# ------------------------------------------------------------------------- text

## Single line with its left edge at pos.x and vertically centred on pos.y.
static func text(ci: CanvasItem, pos: Vector2, s: String, size := 28, col := INK) -> void:
	ci.draw_string(FONT, Vector2(pos.x, pos.y + _mid(size)), s, L, -1, size, col)


## Single line centred on a point; optional outline for text over busy backgrounds.
static func ctext(ci: CanvasItem, c: Vector2, s: String, size := 28, col := INK, outline := CLEAR, ow := 6) -> void:
	var w := FONT.get_string_size(s, L, -1, size).x
	var pos := Vector2(c.x - w * 0.5, c.y + _mid(size))
	if outline.a > 0.0:
		ci.draw_string_outline(FONT, pos, s, L, -1, size, ow, outline)
	ci.draw_string(FONT, pos, s, L, -1, size, col)


## Wrapped paragraph inside a rectangle (vertically centred when vcenter). Returns its height.
## Lines are broken here, character by character, instead of by the engine: exported
## builds carry no line-breaking data for Chinese.
static func para(ci: CanvasItem, r: Rect2, s: String, size := 26, col := INK, align := L, vcenter := false) -> float:
	var lines := wrap_text(s, r.size.x, size)
	var lh := line_height(size)
	var h := lines.size() * lh
	var y := r.position.y + FONT.get_ascent(size) + (lh - FONT.get_height(size)) * 0.5
	if vcenter:
		y += maxf(0.0, (r.size.y - h) * 0.5)
	for text_line in lines:
		if text_line != "":
			var x := r.position.x
			if align != L:
				var w := FONT.get_string_size(text_line, L, -1, size).x
				x += (r.size.x - w) * (0.5 if align == C else 1.0)
			ci.draw_string(FONT, Vector2(x, y), text_line, L, -1, size, col)
		y += lh
	return h


static func line_height(size: int) -> float:
	return roundf(size * 1.42)


static func para_height(s: String, width: float, size: int) -> float:
	return wrap_text(s, width, size).size() * line_height(size)


## Splits text into lines no wider than width. Numbers and Latin words stay whole, and a
## line never starts with closing punctuation.
static func wrap_text(s: String, width: float, size: int) -> PackedStringArray:
	var key := [s, width, size]
	if _wraps.has(key):
		return _wraps[key]
	var lines := PackedStringArray()
	for paragraph in s.split("\n"):
		# cut into unbreakable pieces
		var pieces: Array = []
		var i := 0
		while i < paragraph.length():
			var j := i + 1
			if _is_word_char(paragraph.unicode_at(i)):
				while j < paragraph.length() and _is_word_char(paragraph.unicode_at(j)):
					j += 1
			while j < paragraph.length() and NO_LINE_START.contains(paragraph[j]):
				j += 1
			pieces.append(paragraph.substr(i, j - i))
			i = j
		var current := ""
		for piece in pieces:
			var candidate: String = current + piece
			if current != "" and FONT.get_string_size(candidate, L, -1, size).x > width:
				lines.append(current.strip_edges(false, true))
				current = piece.strip_edges(true, false)
			else:
				current = candidate
		lines.append(current)
	if _wraps.size() > 400:
		_wraps.clear()
	_wraps[key] = lines
	return lines


static func _is_word_char(code: int) -> bool:
	return (code >= 48 and code <= 57) or (code >= 65 and code <= 90) or (code >= 97 and code <= 122) \
		or code == 46 or code == 58 or code == 37


static func text_width(s: String, size: int) -> float:
	return FONT.get_string_size(s, L, -1, size).x


static func _mid(size: int) -> float:
	return (FONT.get_ascent(size) - FONT.get_descent(size)) * 0.5


# --------------------------------------------------------------------- textures

## Deterministic pseudo-random number in [0, 1) from an integer.
static func rnd(n: int) -> float:
	var x := sin(float(n) * 12.9898 + 78.233) * 43758.5453
	return x - floorf(x)


## Wooden boards: planks run along the long side unless told otherwise.
static func wood(ci: CanvasItem, r: Rect2, col := WOOD, plank := 60.0, vertical := false, seed_n := 1) -> void:
	ci.draw_rect(r, col)
	var dark := col.darkened(0.22)
	var light := col.lightened(0.12)
	var n := int(ceil((r.size.x if vertical else r.size.y) / plank))
	for i in n:
		var k := seed_n * 31 + i * 7
		if vertical:
			var x := r.position.x + i * plank
			if i > 0:
				ci.draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), dark, 3.0)
			for j in 3:
				var gx := x + plank * (0.2 + 0.3 * j) + rnd(k + j) * 6.0
				var gy := r.position.y + rnd(k + j + 50) * r.size.y * 0.7
				var gl := r.size.y * (0.12 + rnd(k + j + 90) * 0.18)
				if gx < r.end.x - 2.0:
					ci.draw_line(Vector2(gx, gy), Vector2(gx, minf(gy + gl, r.end.y)), light if j % 2 == 0 else dark, 2.0)
		else:
			var y := r.position.y + i * plank
			if i > 0:
				ci.draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), dark, 3.0)
			for j in 4:
				var gy2 := y + plank * (0.2 + 0.2 * j) + rnd(k + j) * 5.0
				var gx2 := r.position.x + rnd(k + j + 50) * r.size.x * 0.8
				var gl2 := r.size.x * (0.06 + rnd(k + j + 90) * 0.1)
				if gy2 < r.end.y - 2.0:
					ci.draw_line(Vector2(gx2, gy2), Vector2(minf(gx2 + gl2, r.end.x), gy2), light if j % 2 == 0 else dark, 2.0)
			# board ends
			var ex := r.position.x + rnd(k + 200) * r.size.x
			ci.draw_line(Vector2(ex, y), Vector2(ex, minf(y + plank, r.end.y)), dark, 3.0)


## Brick or stone-block wall.
static func bricks(ci: CanvasItem, r: Rect2, col: Color, bw := 96.0, bh := 44.0, seed_n := 1) -> void:
	ci.draw_rect(r, col)
	var mortar := col.darkened(0.25)
	var rows := int(ceil(r.size.y / bh))
	for j in rows:
		var y := r.position.y + j * bh
		if j > 0:
			ci.draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), mortar, 3.0)
		var off := bw * 0.5 if j % 2 == 1 else 0.0
		var x := r.position.x + off
		var i := 0
		while x < r.end.x:
			if x > r.position.x:
				ci.draw_line(Vector2(x, y), Vector2(x, minf(y + bh, r.end.y)), mortar, 3.0)
			var k := seed_n * 17 + j * 131 + i * 7
			if rnd(k) > 0.72:
				var rr := Rect2(x + 4, y + 4, minf(bw - 8, r.end.x - x - 4), minf(bh - 8, r.end.y - y - 4))
				if rr.size.x > 8 and rr.size.y > 8:
					ci.draw_rect(rr, col.lightened(0.08) if rnd(k + 1) > 0.5 else col.darkened(0.07))
			x += bw
			i += 1


## Regular grid of small dots (wallpaper, riveted metal...).
static func dots(ci: CanvasItem, r: Rect2, col: Color, step := 64.0, radius := 4.0) -> void:
	var j := 0
	var y := r.position.y + step * 0.5
	while y < r.end.y:
		var x := r.position.x + (step * 0.5 if j % 2 == 0 else step)
		while x < r.end.x:
			ci.draw_circle(Vector2(x, y), radius, col)
			x += step
		y += step * 0.5
		j += 1


# ---------------------------------------------------------------- small objects

## A simple key lying flat, pointing right. s = 1 is about 70 px long.
static func key(ci: CanvasItem, c: Vector2, s := 1.0, col := GOLD) -> void:
	var shaft := Rect2(c + Vector2(-6, -5) * s, Vector2(40, 10) * s)
	ci.draw_rect(shaft, col)
	ci.draw_rect(shaft, INK, false, 3.0)
	poly(ci, PackedVector2Array([c + Vector2(20, 5) * s, c + Vector2(20, 18) * s, c + Vector2(26, 18) * s, c + Vector2(26, 5) * s]), col)
	poly(ci, PackedVector2Array([c + Vector2(29, 5) * s, c + Vector2(29, 14) * s, c + Vector2(34, 14) * s, c + Vector2(34, 5) * s]), col)
	disc(ci, c + Vector2(-20, 0) * s, 16.0 * s, col)
	disc(ci, c + Vector2(-20, 0) * s, 6.0 * s, col.darkened(0.35))


## Padlock, s = 1 is about 60 px tall.
static func padlock(ci: CanvasItem, c: Vector2, s := 1.0, col := GOLD) -> void:
	arc(ci, c + Vector2(0, -8) * s, 14.0 * s, PI, TAU, INK, 11.0 * s)
	arc(ci, c + Vector2(0, -8) * s, 14.0 * s, PI, TAU, Color("c9ced6"), 5.0 * s)
	box(ci, Rect2(c + Vector2(-22, -8) * s, Vector2(44, 36) * s), col, 8.0 * s, INK, 3.0)
	disc(ci, c + Vector2(0, 7) * s, 5.0 * s, INK, CLEAR, 0)
	ci.draw_rect(Rect2(c + Vector2(-2, 8) * s, Vector2(4, 10) * s), INK)


## 咕咕, the little mechanical owl. c is the middle of the body; s = 1 is about 100 px tall.
## mood: "normal", "happy", "think", "wow". look shifts the pupils (-1..1 on each axis).
static func owl(ci: CanvasItem, c: Vector2, s := 1.0, mood := "normal", blink := false, look := Vector2.ZERO) -> void:
	var body := Color("46b5bd")
	var body_dark := Color("2f8f9d")
	var belly := Color("fbeccb")
	var brass := Color("e8ac3a")
	# antenna with a little light
	line(ci, c + Vector2(0, -40) * s, c + Vector2(0, -56) * s, INK, 4.0 * s)
	disc(ci, c + Vector2(0, -59) * s, 6.0 * s, GOLD if mood != "think" else Color("fff3a8"), INK, 2.5 * s)
	# feet
	oval(ci, c + Vector2(-14, 43) * s, 10 * s, 6 * s, ORANGE, INK, 2.5 * s)
	oval(ci, c + Vector2(14, 43) * s, 10 * s, 6 * s, ORANGE, INK, 2.5 * s)
	# ear tufts
	tri(ci, c + Vector2(-34, -22) * s, c + Vector2(-30, -50) * s, c + Vector2(-10, -36) * s, body_dark, INK, 3.0 * s)
	tri(ci, c + Vector2(34, -22) * s, c + Vector2(30, -50) * s, c + Vector2(10, -36) * s, body_dark, INK, 3.0 * s)
	# wings
	oval(ci, c + Vector2(-37, 8) * s, 11 * s, 22 * s, body_dark, INK, 3.0 * s)
	oval(ci, c + Vector2(37, 8) * s, 11 * s, 22 * s, body_dark, INK, 3.0 * s)
	# body and belly plate
	oval(ci, c, 38 * s, 42 * s, body, INK, 3.0 * s)
	oval(ci, c + Vector2(0, 16) * s, 23 * s, 22 * s, belly, INK, 2.5 * s)
	for i in 3:
		arc(ci, c + Vector2(-10 + i * 10, 14) * s, 5 * s, 0.15, PI - 0.15, body_dark, 2.0 * s)
	# goggles
	for side in [-1, 1]:
		var e := c + Vector2(16 * side, -14) * s
		disc(ci, e, 17 * s, brass, INK, 3.0 * s)
		disc(ci, e, 12.5 * s, WHITE, INK, 2.0 * s)
		if blink:
			arc(ci, e, 8 * s, 0.2, PI - 0.2, INK, 3.0 * s)
		elif mood == "happy":
			arc(ci, e + Vector2(0, 3) * s, 7.5 * s, PI + 0.25, TAU - 0.25, INK, 3.5 * s)
		else:
			var shift := look * 4.0 * s
			if mood == "think":
				shift = Vector2(3, -4) * s
			var pr := 7.5 * s if mood == "wow" else 6.5 * s
			disc(ci, e + shift, pr, INK, CLEAR, 0)
			disc(ci, e + shift + Vector2(-2, -2.5) * s, 2.2 * s, WHITE, CLEAR, 0)
	line(ci, c + Vector2(-3, -14) * s, c + Vector2(3, -14) * s, INK, 3.0 * s)
	# beak
	if mood == "wow":
		oval(ci, c + Vector2(0, 3) * s, 5 * s, 6.5 * s, ORANGE, INK, 2.5 * s)
	else:
		tri(ci, c + Vector2(-6, -2) * s, c + Vector2(6, -2) * s, c + Vector2(0, 9) * s, ORANGE, INK, 2.5 * s)


## 奇思教授, the absent-minded inventor. c is the middle of his face; s = 1 is about 220 px tall.
static func professor(ci: CanvasItem, c: Vector2, s := 1.0, happy := true) -> void:
	var coat := Color("f4f1ea")
	var skin := Color("ffd9b0")
	var hair := Color("e9e6f2")
	# body: lab coat with a bow tie
	poly(ci, PackedVector2Array([c + Vector2(-52, 150) * s, c + Vector2(-46, 62) * s, c + Vector2(-20, 44) * s,
		c + Vector2(20, 44) * s, c + Vector2(46, 62) * s, c + Vector2(52, 150) * s]), coat, INK, 3.0 * s)
	line(ci, c + Vector2(0, 62) * s, c + Vector2(0, 150) * s, INK, 2.5 * s)
	for i in 3:
		disc(ci, c + Vector2(9, 84 + i * 22) * s, 3.5 * s, PURPLE, INK, 1.5 * s)
	tri(ci, c + Vector2(0, 54) * s, c + Vector2(-20, 44) * s, c + Vector2(-20, 66) * s, RED, INK, 2.5 * s)
	tri(ci, c + Vector2(0, 54) * s, c + Vector2(20, 44) * s, c + Vector2(20, 66) * s, RED, INK, 2.5 * s)
	disc(ci, c + Vector2(0, 54) * s, 5 * s, RED.darkened(0.2), INK, 2.0 * s)
	# wild hair behind the head
	for a in [-150, -120, -90, -60, -30]:
		var d := Vector2(cos(deg_to_rad(a)), sin(deg_to_rad(a)))
		disc(ci, c + d * 44 * s + Vector2(0, -4) * s, 17 * s, hair, INK, 2.5 * s)
	disc(ci, c + Vector2(-46, 4) * s, 14 * s, hair, INK, 2.5 * s)
	disc(ci, c + Vector2(46, 4) * s, 14 * s, hair, INK, 2.5 * s)
	# head
	oval(ci, c, 40 * s, 44 * s, skin, INK, 3.0 * s)
	# glasses
	for side in [-1, 1]:
		disc(ci, c + Vector2(17 * side, -4) * s, 13 * s, Color(1, 1, 1, 0.75), INK, 3.0 * s)
		if happy:
			arc(ci, c + Vector2(17 * side, -1) * s, 6 * s, PI + 0.3, TAU - 0.3, INK, 3.0 * s)
		else:
			disc(ci, c + Vector2(17 * side, -4) * s, 4 * s, INK, CLEAR, 0)
	line(ci, c + Vector2(-4, -4) * s, c + Vector2(4, -4) * s, INK, 3.0 * s)
	# moustache and smile
	oval(ci, c + Vector2(-11, 17) * s, 12 * s, 6 * s, hair, INK, 2.0 * s)
	oval(ci, c + Vector2(11, 17) * s, 12 * s, 6 * s, hair, INK, 2.0 * s)
	arc(ci, c + Vector2(0, 22) * s, 9 * s, 0.3, PI - 0.3, INK, 3.0 * s)


## Small pictograms used on round buttons. s = 1 fits a 64 px button.
static func icon(ci: CanvasItem, kind: String, c: Vector2, s := 1.0, col := INK) -> void:
	match kind:
		"close":
			line(ci, c + Vector2(-12, -12) * s, c + Vector2(12, 12) * s, col, 7.0 * s)
			line(ci, c + Vector2(12, -12) * s, c + Vector2(-12, 12) * s, col, 7.0 * s)
		"pause":
			box(ci, Rect2(c + Vector2(-13, -14) * s, Vector2(9, 28) * s), col, 3 * s)
			box(ci, Rect2(c + Vector2(4, -14) * s, Vector2(9, 28) * s), col, 3 * s)
		"back":
			path(ci, PackedVector2Array([c + Vector2(6, -14) * s, c + Vector2(-9, 0) * s, c + Vector2(6, 14) * s]), col, 7.0 * s)
		"next":
			path(ci, PackedVector2Array([c + Vector2(-6, -14) * s, c + Vector2(9, 0) * s, c + Vector2(-6, 14) * s]), col, 7.0 * s)
		"reset":
			arc(ci, c, 13 * s, -PI * 0.35, PI * 1.25, col, 6.0 * s)
			var tip := c + Vector2(cos(-PI * 0.35), sin(-PI * 0.35)) * 13 * s
			ci.draw_colored_polygon(PackedVector2Array([tip + Vector2(-11, -3) * s, tip + Vector2(5, -9) * s, tip + Vector2(3, 8) * s]), col)
		"bulb":
			disc(ci, c + Vector2(0, -5) * s, 13 * s, GOLD, col, 3.0 * s)
			box(ci, Rect2(c + Vector2(-7, 7) * s, Vector2(14, 10) * s), Color("c9ced6"), 3 * s, col, 2.5 * s)
			line(ci, c + Vector2(-4, -2) * s, c + Vector2(0, -8) * s, col, 2.5 * s)
			line(ci, c + Vector2(4, -2) * s, c + Vector2(0, -8) * s, col, 2.5 * s)
		"book":
			box(ci, Rect2(c + Vector2(-16, -15) * s, Vector2(32, 30) * s), Color("e06a5a"), 4 * s, col, 3.0 * s)
			box(ci, Rect2(c + Vector2(-10, -15) * s, Vector2(26, 26) * s), CREAM, 3 * s, col, 2.5 * s)
			line(ci, c + Vector2(-4, -7) * s, c + Vector2(10, -7) * s, col, 2.5 * s)
			line(ci, c + Vector2(-4, 0) * s, c + Vector2(10, 0) * s, col, 2.5 * s)
		"music":
			line(ci, c + Vector2(-6, 10) * s, c + Vector2(-6, -12) * s, col, 4.0 * s)
			line(ci, c + Vector2(12, 6) * s, c + Vector2(12, -16) * s, col, 4.0 * s)
			line(ci, c + Vector2(-6, -12) * s, c + Vector2(12, -16) * s, col, 6.0 * s)
			oval(ci, c + Vector2(-11, 10) * s, 7 * s, 5 * s, col, CLEAR, 0)
			oval(ci, c + Vector2(7, 6) * s, 7 * s, 5 * s, col, CLEAR, 0)
		"sound":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-15, -6) * s, c + Vector2(-7, -6) * s, c + Vector2(3, -15) * s,
				c + Vector2(3, 15) * s, c + Vector2(-7, 6) * s, c + Vector2(-15, 6) * s]), col)
			arc(ci, c + Vector2(3, 0) * s, 9 * s, -0.9, 0.9, col, 3.5 * s)
			arc(ci, c + Vector2(3, 0) * s, 15 * s, -0.9, 0.9, col, 3.5 * s)
		"home":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-17, -1) * s, c + Vector2(0, -16) * s, c + Vector2(17, -1) * s]), col)
			box(ci, Rect2(c + Vector2(-11, -2) * s, Vector2(22, 16) * s), col, 2 * s)
		"check":
			path(ci, PackedVector2Array([c + Vector2(-13, 1) * s, c + Vector2(-4, 11) * s, c + Vector2(14, -11) * s]), col, 7.0 * s)
		"lock":
			padlock(ci, c + Vector2(0, 2) * s, 0.62 * s)
		"star":
			star(ci, c, 16 * s, GOLD, col, 2.5 * s)
		"off":
			line(ci, c + Vector2(-16, -16) * s, c + Vector2(16, 16) * s, RED, 6.0 * s)
