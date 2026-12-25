extends RefCounted
## Every picture of the game. Nothing is loaded from image files: each one is written
## here as a small SVG drawing and turned into a texture the first time it is needed.
##
##   const Art = preload("res://scripts/view/art.gd")
##   sprite.texture = Art.bubble(2)           # the blue bubble with its waves
##   sprite.texture = Art.character("pupu", "cheer")
##   button.icon = Art.icon("play")

## The six bubbles. Each colour always carries its own sign, so nobody has to tell
## them apart by colour alone: heart, star, waves, leaf, moon, flower.
const BUBBLES: Array[Dictionary] = [
	{"name": "heart", "base": "#ff5f72", "light": "#ffc0c6", "dark": "#c4264a", "sign": "#ffffff", "line": "#b01e40"},
	{"name": "star", "base": "#ffcb2e", "light": "#fff4b8", "dark": "#dc8f00", "sign": "#ffffff", "line": "#c97700"},
	{"name": "waves", "base": "#3da5ff", "light": "#bde4ff", "dark": "#1667c9", "sign": "#ffffff", "line": "#1158b3"},
	{"name": "leaf", "base": "#4ccf69", "light": "#cdf7c6", "dark": "#1b9347", "sign": "#ffffff", "line": "#15803b"},
	{"name": "moon", "base": "#a87cf6", "light": "#e6d8ff", "dark": "#6a3ccb", "sign": "#ffffff", "line": "#5a30b8"},
	{"name": "flower", "base": "#f1eeff", "light": "#ffffff", "dark": "#a59fd6", "sign": "#ff7fb2", "line": "#8f88c6"},
]
const BUBBLE_PX := 192

static var _cache := {}


static func bubble_color(index: int) -> Color:
	return Color(str(BUBBLES[clampi(index, 0, BUBBLES.size() - 1)].base))


static func bubble_dark(index: int) -> Color:
	return Color(str(BUBBLES[clampi(index, 0, BUBBLES.size() - 1)].dark))


## SVG text -> texture, `px` pixels wide, with mipmaps so it stays smooth when small.
static func make(svg: String, px: int) -> ImageTexture:
	var probe := Image.new()
	probe.load_svg_from_string(svg, 1.0)
	var image := Image.new()
	image.load_svg_from_string(svg, float(px) / maxf(1.0, probe.get_width()))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


static func _cached(key: String, svg_maker: Callable, px: int) -> Texture2D:
	if not _cache.has(key):
		_cache[key] = make(svg_maker.call(), px)
	return _cache[key]


static func _svg(w: float, h: float, body: String, defs := "") -> String:
	return '<svg xmlns="http://www.w3.org/2000/svg" width="%s" height="%s" viewBox="0 0 %s %s"><defs>%s</defs>%s</svg>' % [
		_n(w), _n(h), _n(w), _n(h), defs, body]


static func _n(v: float) -> String:
	return String.num(v, 2)


# ------------------------------------------------------------------ bubbles

static func bubble(index: int) -> Texture2D:
	var i := clampi(index, 0, BUBBLES.size() - 1)
	return _cached("bubble%d" % i, bubble_svg.bind(i), BUBBLE_PX)


static func sign_path(sign_name: String, fill: String, line: String) -> String:
	var style := 'fill="%s" stroke="%s" stroke-width="2.4" stroke-linejoin="round" stroke-opacity="0.55"' % [fill, line]
	match sign_name:
		"heart":
			return '<path d="M50 74 C 22 54 26 30 42 30 C 47 30 50 34 50 38 C 50 34 53 30 58 30 C 74 30 78 54 50 74 Z" %s/>' % style
		"star":
			var pts := ""
			for k in 10:
				var r := 25.0 if k % 2 == 0 else 11.0
				var a := -PI / 2.0 + TAU * k / 10.0
				pts += "%s,%s " % [_n(50.0 + cos(a) * r), _n(53.0 + sin(a) * r)]
			return '<polygon points="%s" %s/>' % [pts, style]
		"waves":
			var out := ""
			for y: float in [42.0, 56.0, 70.0]:
				out += '<path d="M27 %s q 5.75 -9 11.5 0 t 11.5 0 t 11.5 0 t 11.5 0" fill="none" stroke="%s" stroke-width="6.5" stroke-linecap="round" stroke-linejoin="round"/>' % [_n(y), fill]
			return out
		"leaf":
			return ('<path d="M50 28 C 74 36 76 62 50 78 C 24 62 26 36 50 28 Z" %s/>' % style
				+ '<path d="M50 36 L50 72 M50 48 L60 42 M50 58 L61 52 M50 48 L40 42 M50 58 L39 52" fill="none" stroke="%s" stroke-width="3" stroke-linecap="round" stroke-opacity="0.6"/>' % line)
		"moon":
			return '<path d="M60 28 A 25 25 0 1 0 74 66 A 20 20 0 1 1 60 28 Z" %s/>' % style
		"flower":
			var out := ""
			for k in 5:
				var a := -PI / 2.0 + TAU * k / 5.0
				out += '<circle cx="%s" cy="%s" r="10.5" %s/>' % [_n(50.0 + cos(a) * 14.0), _n(54.0 + sin(a) * 14.0), style]
			return out + '<circle cx="50" cy="54" r="8" fill="#ffd34d" stroke="#e09a00" stroke-width="1.5"/>'
	return ""


static func bubble_svg(i: int) -> String:
	var b: Dictionary = BUBBLES[i]
	var defs := ('<radialGradient id="g" gradientUnits="userSpaceOnUse" cx="38" cy="32" r="62">'
		+ '<stop offset="0" stop-color="%s"/><stop offset="0.55" stop-color="%s"/><stop offset="1" stop-color="%s"/></radialGradient>' % [b.light, b.base, b.dark]
		+ '<linearGradient id="h" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffffff" stop-opacity="0.95"/><stop offset="1" stop-color="#ffffff" stop-opacity="0.15"/></linearGradient>')
	var body := ('<circle cx="50" cy="50" r="46.5" fill="url(#g)" stroke="%s" stroke-width="3"/>' % b.dark
		+ sign_path(b.name, b.sign, b.line)
		# The shine: a soft window top left, a tiny dot, and light creeping round the bottom.
		+ '<ellipse cx="34" cy="26" rx="17" ry="9.5" fill="url(#h)" transform="rotate(-32 34 26)"/>'
		+ '<circle cx="19.5" cy="43" r="3.6" fill="#ffffff" fill-opacity="0.7"/>'
		+ '<path d="M22 72 A 34 34 0 0 0 78 72" fill="none" stroke="#ffffff" stroke-opacity="0.32" stroke-width="4" stroke-linecap="round"/>')
	return _svg(100, 100, body, defs)


## A plain soap bubble (decoration, particles, locked map places).
static func soap() -> Texture2D:
	return _cached("soap", func() -> String:
		var defs := ('<radialGradient id="g" gradientUnits="userSpaceOnUse" cx="50" cy="50" r="48">'
			+ '<stop offset="0.62" stop-color="#ffffff" stop-opacity="0.04"/><stop offset="0.9" stop-color="#d8f4ff" stop-opacity="0.34"/><stop offset="1" stop-color="#ffffff" stop-opacity="0.75"/></radialGradient>')
		return _svg(100, 100, '<circle cx="50" cy="50" r="47" fill="url(#g)"/>'
			+ '<ellipse cx="34" cy="28" rx="13" ry="7" fill="#ffffff" fill-opacity="0.8" transform="rotate(-32 34 28)"/>'
			+ '<circle cx="70" cy="72" r="4" fill="#ffffff" fill-opacity="0.45"/>', defs), 128)


## A soft round dot (aim line, sparks).
static func dot() -> Texture2D:
	return _cached("dot", func() -> String:
		return _svg(64, 64, '<circle cx="32" cy="32" r="30" fill="#ffffff"/>'), 64)


static func glow() -> Texture2D:
	return _cached("glow", func() -> String:
		var defs := ('<radialGradient id="g" gradientUnits="userSpaceOnUse" cx="64" cy="64" r="64">'
			+ '<stop offset="0" stop-color="#ffffff" stop-opacity="0.9"/><stop offset="0.4" stop-color="#ffffff" stop-opacity="0.35"/><stop offset="1" stop-color="#ffffff" stop-opacity="0"/></radialGradient>')
		return _svg(128, 128, '<circle cx="64" cy="64" r="64" fill="url(#g)"/>', defs), 128)


static func _star_points(cx: float, cy: float, outer: float, inner: float, turn := -PI / 2.0) -> String:
	var pts := ""
	for k in 10:
		var r := outer if k % 2 == 0 else inner
		var a := turn + TAU * k / 10.0
		pts += "%s,%s " % [_n(cx + cos(a) * r), _n(cy + sin(a) * r)]
	return pts


## A gold star; `lit` false gives the empty place for one.
static func star(lit := true) -> Texture2D:
	return _cached("star%s" % lit, func() -> String:
		if not lit:
			return _svg(100, 100, '<polygon points="%s" fill="#1d3c6e" fill-opacity="0.35" stroke="#ffffff" stroke-opacity="0.55" stroke-width="5" stroke-linejoin="round"/>' % _star_points(50, 53, 40, 19))
		var defs := '<linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff39a"/><stop offset="1" stop-color="#ffb21f"/></linearGradient>'
		return _svg(100, 100, '<polygon points="%s" fill="url(#g)" stroke="#e58a00" stroke-width="5" stroke-linejoin="round"/>' % _star_points(50, 53, 40, 19)
			+ '<polygon points="%s" fill="#ffffff" fill-opacity="0.55"/>' % _star_points(41, 42, 11, 5), defs), 128)


static func sparkle() -> Texture2D:
	return _cached("sparkle", func() -> String:
		return _svg(64, 64, '<path d="M32 2 C 34 22 42 30 62 32 C 42 34 34 42 32 62 C 30 42 22 34 2 32 C 22 30 30 22 32 2 Z" fill="#ffffff"/>'), 64)


# ------------------------------------------------------------------ faces

## Eyes, cheeks and mouth for a face centred on (cx, cy); `gap` is half the distance
## between the eyes, `s` the size. Expressions: happy, nervous, cheer, blink.
static func face(expr: String, cx: float, cy: float, gap: float, s: float, ink := "#2b2540", cheek := "#ff8fa8") -> String:
	var out := ""
	var ex := [cx - gap, cx + gap]
	# Cheeks.
	var cheek_alpha := 0.75 if expr == "cheer" else (0.35 if expr == "nervous" else 0.6)
	for side in 2:
		var sx := -1.0 if side == 0 else 1.0
		out += '<ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="%s" fill-opacity="%s"/>' % [
			_n(ex[side] + sx * 7.0 * s), _n(cy + 13.0 * s), _n(8.5 * s), _n(5.5 * s), cheek, _n(cheek_alpha)]
	for side in 2:
		var x: float = ex[side]
		var sx := -1.0 if side == 0 else 1.0
		match expr:
			"cheer":
				# Eyes squeezed shut with joy.
				out += '<path d="M%s %s Q %s %s %s %s" fill="none" stroke="%s" stroke-width="%s" stroke-linecap="round"/>' % [
					_n(x - 8.0 * s), _n(cy + 2.0 * s), _n(x), _n(cy - 9.0 * s), _n(x + 8.0 * s), _n(cy + 2.0 * s), ink, _n(4.2 * s)]
			"blink":
				out += '<path d="M%s %s Q %s %s %s %s" fill="none" stroke="%s" stroke-width="%s" stroke-linecap="round"/>' % [
					_n(x - 7.5 * s), _n(cy - 1.0 * s), _n(x), _n(cy + 5.0 * s), _n(x + 7.5 * s), _n(cy - 1.0 * s), ink, _n(4.0 * s)]
			"nervous":
				# Wide eyes with small pupils and a worried brow.
				out += '<ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="#ffffff" stroke="%s" stroke-width="%s"/>' % [
					_n(x), _n(cy), _n(8.5 * s), _n(10.0 * s), ink, _n(2.6 * s)]
				out += '<circle cx="%s" cy="%s" r="%s" fill="%s"/>' % [_n(x - sx * 1.5 * s), _n(cy + 1.5 * s), _n(4.2 * s), ink]
				out += '<path d="M%s %s L %s %s" fill="none" stroke="%s" stroke-width="%s" stroke-linecap="round"/>' % [
					_n(x - sx * 8.0 * s), _n(cy - 17.0 * s), _n(x + sx * 6.0 * s), _n(cy - 13.0 * s), ink, _n(3.2 * s)]
			_:
				out += '<ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="%s"/>' % [_n(x), _n(cy), _n(7.2 * s), _n(9.4 * s), ink]
				out += '<circle cx="%s" cy="%s" r="%s" fill="#ffffff"/>' % [_n(x + 2.4 * s), _n(cy - 3.6 * s), _n(3.0 * s)]
				out += '<circle cx="%s" cy="%s" r="%s" fill="#ffffff" fill-opacity="0.8"/>' % [_n(x - 2.6 * s), _n(cy + 3.4 * s), _n(1.5 * s)]
	var my := cy + 13.0 * s
	match expr:
		"cheer":
			out += '<path d="M%s %s Q %s %s %s %s Q %s %s %s %s Z" fill="#8c2f45" stroke="%s" stroke-width="%s" stroke-linejoin="round"/>' % [
				_n(cx - 10.0 * s), _n(my - 4.0 * s), _n(cx), _n(my - 1.0 * s), _n(cx + 10.0 * s), _n(my - 4.0 * s),
				_n(cx + 8.0 * s), _n(my + 13.0 * s), _n(cx - 10.0 * s), _n(my - 4.0 * s), ink, _n(2.6 * s)]
			out += '<ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="#ff8fa8"/>' % [_n(cx + 1.0 * s), _n(my + 5.5 * s), _n(4.6 * s), _n(2.8 * s)]
		"nervous":
			out += '<path d="M%s %s q %s %s %s 0 t %s 0 t %s 0 t %s 0" fill="none" stroke="%s" stroke-width="%s" stroke-linecap="round" stroke-linejoin="round"/>' % [
				_n(cx - 9.0 * s), _n(my + 2.0 * s), _n(2.25 * s), _n(-4.5 * s), _n(4.5 * s), _n(4.5 * s), _n(4.5 * s), _n(4.5 * s), ink, _n(3.0 * s)]
		_:
			out += '<path d="M%s %s Q %s %s %s %s" fill="none" stroke="%s" stroke-width="%s" stroke-linecap="round"/>' % [
				_n(cx - 8.0 * s), _n(my - 2.0 * s), _n(cx), _n(my + 8.0 * s), _n(cx + 8.0 * s), _n(my - 2.0 * s), ink, _n(3.4 * s)]
	return out


static func _sweat(x: float, y: float, s: float) -> String:
	return '<path d="M%s %s C %s %s %s %s %s %s C %s %s %s %s %s %s Z" fill="#bfeaff" stroke="#6cc3f0" stroke-width="%s"/>' % [
		_n(x), _n(y - 9.0 * s), _n(x + 7.0 * s), _n(y), _n(x + 6.0 * s), _n(y + 8.0 * s), _n(x), _n(y + 8.0 * s),
		_n(x - 6.0 * s), _n(y + 8.0 * s), _n(x - 7.0 * s), _n(y), _n(x), _n(y - 9.0 * s), _n(1.5 * s)]


static func _twinkles(points: Array, color := "#fff6b0") -> String:
	var out := ""
	for p: Array in points:
		var x: float = p[0]
		var y: float = p[1]
		var r: float = p[2]
		out += '<path d="M%s %s Q %s %s %s %s Q %s %s %s %s Q %s %s %s %s Q %s %s %s %s Z" fill="%s"/>' % [
			_n(x), _n(y - r), _n(x), _n(y), _n(x + r), _n(y), _n(x), _n(y), _n(x), _n(y + r),
			_n(x), _n(y), _n(x - r), _n(y), _n(x), _n(y), _n(x), _n(y - r), color]
	return out


# ------------------------------------------------------------------ characters

const CHARACTERS: Array[String] = ["pupu", "jelly", "octo", "crab", "star"]
const EXPRESSIONS: Array[String] = ["happy", "nervous", "cheer", "blink"]
const CHARACTER_PX := 384


static func character(who: String, expr := "happy") -> Texture2D:
	return _cached("char_%s_%s" % [who, expr], character_svg.bind(who, expr), CHARACTER_PX)


static func character_svg(who: String, expr: String) -> String:
	match who:
		"jelly":
			return _jelly(expr)
		"octo":
			return _octo(expr)
		"crab":
			return _crab(expr)
		"star":
			return _starfish(expr)
	return _pupu(expr)


## 噗噗, the little whale: a round blue body, a pale tummy, a tail waving behind.
static func _pupu(expr: String) -> String:
	var defs := ('<linearGradient id="b" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#8ad8ff"/><stop offset="0.55" stop-color="#4fb0f7"/><stop offset="1" stop-color="#2f86e0"/></linearGradient>'
		+ '<linearGradient id="t" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#5fbaf8"/><stop offset="1" stop-color="#2f86e0"/></linearGradient>'
		+ '<linearGradient id="w" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffffff"/><stop offset="1" stop-color="#d7f1ff"/></linearGradient>')
	var o := ""
	# Tail, behind the body on the right.
	o += '<path d="M146 128 C 172 124 180 100 172 80 C 162 82 150 76 144 62 C 158 56 172 60 178 70 C 182 58 194 50 208 54 C 206 70 196 80 184 84 C 192 112 180 144 150 152 Z" fill="url(#t)" stroke="#1f6fc7" stroke-width="3.5" stroke-linejoin="round" transform="translate(-14 0)"/>'
	# Flippers.
	o += '<ellipse cx="34" cy="140" rx="20" ry="11" fill="#3f9bee" stroke="#1f6fc7" stroke-width="3.5" transform="rotate(%s 34 140)"/>' % ("-38" if expr == "cheer" else "24")
	o += '<ellipse cx="156" cy="146" rx="18" ry="10" fill="#3f9bee" stroke="#1f6fc7" stroke-width="3.5" transform="rotate(%s 156 146)"/>' % ("38" if expr == "cheer" else "-24")
	# Body and tummy.
	o += '<path d="M22 122 C 22 76 58 52 96 52 C 136 52 168 80 168 122 C 168 162 136 184 96 184 C 54 184 22 162 22 122 Z" fill="url(#b)" stroke="#1f6fc7" stroke-width="4"/>'
	o += '<path d="M34 142 C 52 160 138 160 156 142 C 152 170 124 180 96 180 C 66 180 38 170 34 142 Z" fill="url(#w)"/>'
	for k in 3:
		o += '<path d="M%s 166 q 6 5 12 0" fill="none" stroke="#a9d8f5" stroke-width="2.6" stroke-linecap="round"/>' % _n(70.0 + k * 20.0)
	# Shine on the head and the blowhole.
	o += '<ellipse cx="62" cy="76" rx="22" ry="9" fill="#ffffff" fill-opacity="0.5" transform="rotate(-24 62 76)"/>'
	o += '<ellipse cx="98" cy="58" rx="7" ry="2.6" fill="#1f6fc7" fill-opacity="0.7"/>'
	o += face(expr, 95, 116, 31, 1.18)
	if expr == "nervous":
		o += _sweat(150, 78, 1.0)
	if expr == "cheer":
		o += _twinkles([[30, 62, 9], [170, 96, 7], [150, 44, 6]])
	return _svg(210, 200, o, defs)


## 果冻 the jellyfish: a pink see-through bell and curly ribbons.
static func _jelly(expr: String) -> String:
	var defs := ('<linearGradient id="b" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffd9ee"/><stop offset="0.6" stop-color="#ff9fd0"/><stop offset="1" stop-color="#f271b6"/></linearGradient>')
	var o := ""
	var sway := 6.0 if expr == "cheer" else (-3.0 if expr == "nervous" else 0.0)
	for k in 5:
		var x := 52.0 + k * 24.0
		var bend := (k - 2) * 3.0 + sway
		o += '<path d="M%s 122 q %s 14 0 28 t 0 28 t %s 22" fill="none" stroke="%s" stroke-width="%s" stroke-linecap="round"/>' % [
			_n(x), _n(9.0 + bend), _n(bend), "#ff9fd0" if k % 2 == 0 else "#ffc4e2", "8" if k % 2 == 0 else "6.5"]
	o += '<path d="M24 118 C 20 60 62 26 100 26 C 138 26 180 60 176 118 C 168 132 158 132 150 120 C 142 134 128 134 120 120 C 112 134 88 134 80 120 C 72 134 58 134 50 120 C 42 132 32 132 24 118 Z" fill="url(#b)" stroke="#d9479a" stroke-width="4" stroke-linejoin="round"/>'
	o += '<ellipse cx="66" cy="54" rx="24" ry="10" fill="#ffffff" fill-opacity="0.55" transform="rotate(-28 66 54)"/>'
	for p: Array in [[132, 50, 5], [148, 68, 3.5], [118, 40, 3]]:
		o += '<circle cx="%s" cy="%s" r="%s" fill="#ffffff" fill-opacity="0.5"/>' % [_n(p[0]), _n(p[1]), _n(p[2])]
	o += face(expr, 100, 86, 30, 1.12, "#3a2440", "#ff6fa5")
	if expr == "nervous":
		o += _sweat(164, 54, 1.0)
	if expr == "cheer":
		o += _twinkles([[22, 44, 9], [182, 40, 8], [100, 10, 6]])
	return _svg(200, 205, o, defs)


## 墨墨 the octopus: a round purple head and six curly arms.
static func _octo(expr: String) -> String:
	var defs := ('<linearGradient id="b" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#cdb1ff"/><stop offset="0.6" stop-color="#a07bf2"/><stop offset="1" stop-color="#7a4fd6"/></linearGradient>')
	var o := ""
	var lift := -18.0 if expr == "cheer" else (6.0 if expr == "nervous" else 0.0)
	# Arms: the outer pair waves.
	o += '<path d="M40 130 C 14 136 6 %s 20 %s" fill="none" stroke="#8a5fe0" stroke-width="15" stroke-linecap="round"/>' % [_n(112.0 + lift), _n(96.0 + lift)]
	o += '<path d="M160 130 C 186 136 194 %s 180 %s" fill="none" stroke="#8a5fe0" stroke-width="15" stroke-linecap="round"/>' % [_n(112.0 + lift), _n(96.0 + lift)]
	for k in 4:
		var x := 55.0 + k * 30.0
		var out_dir := -1.0 if k < 2 else 1.0
		o += '<path d="M%s 138 C %s 162 %s 172 %s 186" fill="none" stroke="%s" stroke-width="15" stroke-linecap="round"/>' % [
			_n(x), _n(x), _n(x + out_dir * 10.0), _n(x + out_dir * 14.0), "#8a5fe0" if k % 2 == 0 else "#9a6ee8"]
		o += '<circle cx="%s" cy="%s" r="3" fill="#e6d8ff"/>' % [_n(x + out_dir * 6.0), _n(170.0)]
	o += '<path d="M28 100 C 28 50 62 22 100 22 C 138 22 172 50 172 100 C 172 136 142 154 100 154 C 58 154 28 136 28 100 Z" fill="url(#b)" stroke="#5c36b8" stroke-width="4"/>'
	o += '<ellipse cx="64" cy="50" rx="24" ry="10" fill="#ffffff" fill-opacity="0.45" transform="rotate(-28 64 50)"/>'
	for p: Array in [[130, 44, 7], [148, 62, 4.5], [112, 34, 4]]:
		o += '<circle cx="%s" cy="%s" r="%s" fill="#e6d8ff" fill-opacity="0.75"/>' % [_n(p[0]), _n(p[1]), _n(p[2])]
	o += face(expr, 100, 98, 31, 1.18, "#2b2148", "#ff8fc0")
	if expr == "nervous":
		o += _sweat(166, 50, 1.0)
	if expr == "cheer":
		o += _twinkles([[16, 60, 8], [186, 62, 8], [100, 8, 6]])
	return _svg(200, 200, o, defs)


## 钳钳 the crab: a wide orange shell, two big claws, eyes on little stalks.
static func _crab(expr: String) -> String:
	var defs := ('<linearGradient id="b" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffb08a"/><stop offset="0.6" stop-color="#ff7d55"/><stop offset="1" stop-color="#e8502f"/></linearGradient>')
	var o := ""
	var up := -22.0 if expr == "cheer" else (10.0 if expr == "nervous" else 0.0)
	# Legs.
	for side in 2:
		var sx := -1.0 if side == 0 else 1.0
		for k in 3:
			var x := 110.0 + sx * (46.0 + k * 13.0)
			o += '<path d="M%s %s q %s 12 %s 28" fill="none" stroke="#e8502f" stroke-width="9" stroke-linecap="round"/>' % [
				_n(x), _n(150.0 - k * 6.0), _n(sx * 12.0), _n(sx * 8.0)]
	# Claws on arms.
	for side in 2:
		var sx := -1.0 if side == 0 else 1.0
		var cx := 110.0 + sx * 82.0
		var cy := 84.0 + up
		o += '<path d="M%s 124 Q %s 118 %s %s" fill="none" stroke="#e8502f" stroke-width="12" stroke-linecap="round"/>' % [
			_n(110.0 + sx * 56.0), _n(110.0 + sx * 84.0), _n(cx), _n(cy + 16.0)]
		o += '<path d="M%s %s C %s %s %s %s %s %s L %s %s L %s %s C %s %s %s %s %s %s Z" fill="url(#b)" stroke="#c23a20" stroke-width="3.5" stroke-linejoin="round"/>' % [
			_n(cx - sx * 20.0), _n(cy + 14.0),
			_n(cx - sx * 30.0), _n(cy - 16.0), _n(cx - sx * 8.0), _n(cy - 34.0), _n(cx + sx * 4.0), _n(cy - 34.0),
			_n(cx), _n(cy - 8.0), _n(cx + sx * 16.0), _n(cy - 28.0),
			_n(cx + sx * 30.0), _n(cy - 8.0), _n(cx + sx * 18.0), _n(cy + 22.0), _n(cx - sx * 20.0), _n(cy + 14.0)]
	# Eye stalks behind the shell.
	o += '<path d="M84 96 L 80 70 M136 96 L 140 70" fill="none" stroke="#e8502f" stroke-width="8" stroke-linecap="round"/>'
	o += '<path d="M40 128 C 40 96 70 82 110 82 C 150 82 180 96 180 128 C 180 160 150 174 110 174 C 70 174 40 160 40 128 Z" fill="url(#b)" stroke="#c23a20" stroke-width="4"/>'
	o += '<ellipse cx="80" cy="100" rx="22" ry="7" fill="#ffffff" fill-opacity="0.45" transform="rotate(-14 80 100)"/>'
	for p: Array in [[150, 108, 4.5], [160, 124, 3], [140, 98, 3]]:
		o += '<circle cx="%s" cy="%s" r="%s" fill="#ffd0b8" fill-opacity="0.8"/>' % [_n(p[0]), _n(p[1]), _n(p[2])]
	o += face(expr, 110, 122, 30, 1.12, "#3a1c1c", "#ffd0a0")
	if expr == "nervous":
		o += _sweat(172, 80, 1.0)
	if expr == "cheer":
		o += _twinkles([[110, 30, 8], [56, 28, 6], [164, 28, 6]])
	return _svg(220, 190, o, defs)


## The helper of the adventure: a smiling starfish.
static func _starfish(expr: String) -> String:
	var defs := '<linearGradient id="b" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffe27a"/><stop offset="1" stop-color="#ffa63d"/></linearGradient>'
	var o := '<polygon points="%s" fill="url(#b)" stroke="#e8871e" stroke-width="16" stroke-linejoin="round"/>' % _star_points(100, 104, 78, 40)
	o += '<polygon points="%s" fill="url(#b)"/>' % _star_points(100, 104, 78, 40)
	for p: Array in [[100, 44, 4], [52, 88, 4], [148, 88, 4], [70, 150, 4], [130, 150, 4], [100, 62, 3]]:
		o += '<circle cx="%s" cy="%s" r="%s" fill="#fff3c0"/>' % [_n(p[0]), _n(p[1]), _n(p[2])]
	o += face(expr, 100, 100, 20, 0.95, "#4a2c14", "#ff8f6a")
	return _svg(200, 200, o, defs)


# ------------------------------------------------------------------ the pointing hand

static func hand() -> Texture2D:
	return _cached("hand", func() -> String:
		var o := '<path d="M38 96 C 22 80 16 62 26 58 C 33 55 38 62 42 68 L 42 20 C 42 6 62 6 62 20 L 62 50 C 66 44 80 46 80 56 C 84 50 98 52 98 62 C 102 58 114 60 114 70 L 114 92 C 114 118 100 130 78 130 C 58 130 48 112 38 96 Z" fill="#ffffff" stroke="#3a4a78" stroke-width="5" stroke-linejoin="round"/>'
		o += '<path d="M62 50 L 62 70 M80 56 L 80 72 M98 62 L 98 76" fill="none" stroke="#3a4a78" stroke-width="3.5" stroke-linecap="round" stroke-opacity="0.5"/>'
		return _svg(130, 136, o), 192)


# ------------------------------------------------------------------ buttons and icons

## A round glossy button face. kinds: gold, aqua, pink, green, white, glass.
static func button(kind: String) -> Texture2D:
	return _cached("btn_" + kind, func() -> String:
		var c := {
			"gold": ["#ffe680", "#ffbe2e", "#e58a00"], "aqua": ["#9ae8ff", "#3fc1f0", "#1a86c4"],
			"pink": ["#ffc1dc", "#ff7fb4", "#d8448a"], "green": ["#bff5a8", "#5fd36a", "#22994a"],
			"white": ["#ffffff", "#e8f4ff", "#9db8d8"], "glass": ["#6fc0ee", "#3a8fd0", "#225f9e"],
		}
		var k: Array = c.get(kind, c.aqua)
		var defs := '<linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>' % [k[0], k[1]]
		var o := '<circle cx="64" cy="68" r="56" fill="%s" fill-opacity="0.55"/>' % k[2]
		o += '<circle cx="64" cy="62" r="56" fill="url(#g)" stroke="%s" stroke-width="4"/>' % k[2]
		o += '<path d="M22 50 C 28 24 100 24 106 50 C 92 36 36 36 22 50 Z" fill="#ffffff" fill-opacity="0.55"/>'
		return _svg(128, 132, o, defs), 256)


## White pictures for the buttons.
static func icon(icon_name: String) -> Texture2D:
	return _cached("icon_" + icon_name, icon_svg.bind(icon_name), 160)


static func icon_svg(icon_name: String) -> String:
	var w := 'fill="#ffffff"'
	var line := 'fill="none" stroke="#ffffff" stroke-width="10" stroke-linecap="round" stroke-linejoin="round"'
	var o := ""
	match icon_name:
		"play":
			o = '<path d="M36 22 L 82 50 L 36 78 Z" %s stroke="#ffffff" stroke-width="8" stroke-linejoin="round"/>' % w
		"back":
			o = '<path d="M58 22 L 30 50 L 58 78 M32 50 L 78 50" %s/>' % line
		"next":
			o = '<path d="M42 22 L 70 50 L 42 78 M68 50 L 22 50" %s/>' % line
		"home":
			o = '<path d="M18 52 L 50 22 L 82 52" %s/><path d="M28 50 L 28 80 L 44 80 L 44 62 L 56 62 L 56 80 L 72 80 L 72 50 L 50 30 Z" %s/>' % [line, w]
		"again":
			o = '<path d="M76 50 A 26 26 0 1 1 66 30" %s/><path d="M56 12 L 72 30 L 50 38 Z" %s stroke="#ffffff" stroke-width="5" stroke-linejoin="round"/>' % [line, w]
		"pause":
			o = '<rect x="28" y="24" width="15" height="52" rx="6" %s/><rect x="57" y="24" width="15" height="52" rx="6" %s/>' % [w, w]
		"music":
			o = '<path d="M40 70 L 40 28 L 74 20 L 74 62" %s/><ellipse cx="30" cy="70" rx="12" ry="9" %s/><ellipse cx="64" cy="62" rx="12" ry="9" %s/>' % [line, w, w]
		"sound":
			o = '<path d="M18 40 L 34 40 L 54 24 L 54 76 L 34 60 L 18 60 Z" %s stroke="#ffffff" stroke-width="5" stroke-linejoin="round"/><path d="M66 38 Q 76 50 66 62 M76 28 Q 92 50 76 72" %s stroke-width="7"/>' % [w, line]
		"voice":
			o = '<path d="M20 26 C 20 18 26 14 34 14 L 68 14 C 76 14 82 18 82 26 L 82 54 C 82 62 76 66 68 66 L 48 66 L 30 82 L 32 66 C 24 66 20 62 20 54 Z" %s/><circle cx="38" cy="40" r="5" fill="#3a8fd0"/><circle cx="51" cy="40" r="5" fill="#3a8fd0"/><circle cx="64" cy="40" r="5" fill="#3a8fd0"/>' % w
		"gear":
			var teeth := ""
			for k in 8:
				teeth += '<rect x="44" y="10" width="12" height="20" rx="4" %s transform="rotate(%d 50 50)"/>' % [w, k * 45]
			o = teeth + '<circle cx="50" cy="50" r="27" %s/><circle cx="50" cy="50" r="11" fill="#3a8fd0"/>' % w
		"lock":
			o = '<path d="M34 46 L 34 34 C 34 14 66 14 66 34 L 66 46" %s/><rect x="24" y="44" width="52" height="40" rx="10" %s/>' % [line, w]
		"swap":
			o = '<path d="M24 38 L 72 38 M58 22 L 74 38 L 58 52" %s stroke-width="9"/><path d="M76 64 L 28 64 M42 50 L 26 64 L 42 80" %s stroke-width="9"/>' % [line, line]
		"off":
			o = '<path d="M18 82 L 82 18" fill="none" stroke="#ff5f72" stroke-width="12" stroke-linecap="round"/><path d="M18 82 L 82 18" fill="none" stroke="#ffffff" stroke-width="4" stroke-linecap="round"/>'
		"check":
			o = '<path d="M22 52 L 42 72 L 80 28" %s stroke-width="12"/>' % line
		"map":
			o = '<path d="M50 86 C 30 60 22 48 22 36 C 22 6 78 6 78 36 C 78 48 70 60 50 86 Z" %s/><circle cx="50" cy="36" r="11" fill="#3a8fd0"/>' % w
		"wall":
			# A bubble bouncing off a wall (the bank-shot hint).
			o = '<path d="M84 10 L 84 90" %s stroke-width="8"/><path d="M26 86 L 76 46 L 40 14" fill="none" stroke="#ffffff" stroke-width="7" stroke-linecap="round" stroke-linejoin="round" stroke-dasharray="2 13"/><circle cx="34" cy="16" r="11" %s/>' % [line, w]
	return _svg(100, 100, o)


# ------------------------------------------------------------------ scenery

static func scenery(what: String) -> Texture2D:
	return _cached("scn_" + what, scenery_svg.bind(what), 512)


static func scenery_svg(what: String) -> String:
	match what:
		"weed_a":
			return _weed("#3fbf8f", "#2a9a78", "#8fe8b8")
		"weed_b":
			return _weed("#58c8d8", "#2f97b8", "#b8f0f4")
		"weed_c":
			return _weed("#9a8cf0", "#6a5cd0", "#d8d0ff")
		"coral_a":
			return _coral("#ff9fb8", "#f06f98", "#ffd0dc")
		"coral_b":
			return _coral("#ffc27a", "#f09a45", "#ffe6c0")
		"coral_c":
			return _coral("#c8a0ff", "#9a6ee8", "#ead8ff")
		"rock":
			var defs := '<linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#8fb4d8"/><stop offset="1" stop-color="#4f78aa"/></linearGradient>'
			return _svg(200, 120, '<path d="M6 118 C 0 70 30 30 74 26 C 96 4 150 10 164 48 C 192 60 200 96 194 118 Z" fill="url(#g)"/>'
				+ '<path d="M40 60 C 52 40 74 36 86 40" fill="none" stroke="#ffffff" stroke-opacity="0.35" stroke-width="6" stroke-linecap="round"/>', defs)
		"shell":
			return _scallop("#ffe6ee", "#ff9fbe", "#f07aa2")
		"cup":
			# The shell the next bubble waits in.
			var defs := '<linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffd3e2"/><stop offset="1" stop-color="#ff8fb6"/></linearGradient>'
			var o := '<path d="M14 26 C 14 70 44 92 85 92 C 126 92 156 70 156 26 C 140 44 118 52 85 52 C 52 52 30 44 14 26 Z" fill="url(#g)" stroke="#e0608e" stroke-width="5" stroke-linejoin="round"/>'
			for k in 5:
				var x := 45.0 + k * 20.0
				o += '<path d="M%s 56 Q %s 74 85 90" fill="none" stroke="#e0608e" stroke-width="3" stroke-linecap="round" stroke-opacity="0.55"/>' % [_n(x), _n(x + (85.0 - x) * 0.3)]
			o += '<path d="M30 46 C 46 56 60 58 76 58" fill="none" stroke="#ffffff" stroke-opacity="0.6" stroke-width="5" stroke-linecap="round"/>'
			return _svg(170, 100, o, defs)
		"fish":
			return _svg(120, 70, '<path d="M8 35 C 30 6 74 6 92 35 C 74 64 30 64 8 35 Z" fill="#ffffff"/><path d="M86 35 L 116 12 L 108 35 L 116 58 Z" fill="#ffffff"/>')
		"dune":
			var defs := '<linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffffff" stop-opacity="0.95"/><stop offset="1" stop-color="#ffffff" stop-opacity="0.7"/></linearGradient>'
			return _svg(400, 100, '<path d="M0 100 L 0 56 C 60 20 120 24 190 48 C 250 68 320 30 400 44 L 400 100 Z" fill="url(#g)"/>', defs)
		"cloud":
			return _svg(200, 90, '<path d="M30 80 C 2 80 2 46 30 46 C 30 20 70 12 86 34 C 100 12 150 16 152 46 C 190 44 196 80 164 80 Z" fill="#ffffff"/>')
	return _svg(10, 10, "")


static func _weed(base: String, dark: String, light: String) -> String:
	# Ribbons that wave their way up: a dark wide stroke with a lighter one inside.
	var o := ""
	var blades := [[52.0, 250.0, 20.0, -1.0], [92.0, 300.0, 24.0, 1.0], [130.0, 205.0, 18.0, -1.0], [72.0, 150.0, 15.0, 1.0]]
	for b: Array in blades:
		var x: float = b[0]
		var h: float = b[1]
		var w: float = b[2]
		var s: float = b[3]
		var q := h / 4.0
		var d := "M%s 318 q %s %s 0 %s t 0 %s t 0 %s t 0 %s" % [_n(x), _n(s * 26.0), _n(-q * 0.5), _n(-q), _n(-q), _n(-q), _n(-q)]
		o += '<path d="%s" fill="none" stroke="%s" stroke-width="%s" stroke-linecap="round"/>' % [d, dark, _n(w)]
		o += '<path d="%s" fill="none" stroke="%s" stroke-width="%s" stroke-linecap="round"/>' % [d, base, _n(w * 0.62)]
		o += '<path d="%s" fill="none" stroke="%s" stroke-width="%s" stroke-linecap="round" stroke-opacity="0.55"/>' % [d, light, _n(w * 0.16)]
	return _svg(180, 320, o)


static func _scallop(fill: String, mid: String, line: String) -> String:
	var defs := '<linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>' % [fill, mid]
	var o := '<path d="M50 88 L 12 52 C 4 22 30 8 50 8 C 70 8 96 22 88 52 Z" fill="url(#g)" stroke="%s" stroke-width="4.5" stroke-linejoin="round"/>' % line
	for k in 5:
		var x := 20.0 + k * 15.0
		o += '<path d="M50 84 L %s %s" fill="none" stroke="%s" stroke-width="3" stroke-linecap="round" stroke-opacity="0.6"/>' % [_n(x), _n(24.0 + absf(k - 2.0) * 7.0), line]
	o += '<path d="M40 88 L 60 88 L 56 96 L 44 96 Z" fill="%s" stroke="%s" stroke-width="3" stroke-linejoin="round"/>' % [mid, line]
	return _svg(100, 100, o, defs)


static func _coral(base: String, dark: String, light: String) -> String:
	var o := ""
	var branches := [
		"M100 200 C 100 150 96 120 70 96 C 56 84 54 64 60 44", "M100 200 C 102 150 112 124 134 104 C 150 90 152 66 146 50",
		"M100 200 C 100 160 100 120 100 30", "M72 98 C 50 96 36 86 30 66", "M132 106 C 154 106 168 96 174 78",
		"M100 110 C 84 96 80 80 82 64", "M100 86 C 114 76 118 62 116 46",
	]
	for d: String in branches:
		o += '<path d="%s" fill="none" stroke="%s" stroke-width="24" stroke-linecap="round"/>' % [d, dark]
	for d: String in branches:
		o += '<path d="%s" fill="none" stroke="%s" stroke-width="17" stroke-linecap="round"/>' % [d, base]
	for p: Array in [[60, 46], [146, 52], [100, 34], [30, 68], [174, 80], [82, 66], [116, 48]]:
		o += '<circle cx="%s" cy="%s" r="4.5" fill="%s"/>' % [_n(p[0]), _n(p[1]), light]
	return _svg(204, 204, o)


## A badge with rounded corners for cards and panels is done with StyleBoxFlat; this
## is the one ribbon-like picture: the little flag that carries an age.
static func preview_sheet() -> Array:
	var list: Array = []
	for i in BUBBLES.size():
		list.append(["bubble%d" % i, bubble_svg(i)])
	for who in CHARACTERS:
		for expr in EXPRESSIONS:
			list.append(["%s_%s" % [who, expr], character_svg(who, expr)])
	return list
