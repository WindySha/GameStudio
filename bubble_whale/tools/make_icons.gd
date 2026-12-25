extends SceneTree
## Dev helper: draws the app icon from the game's own art (Pupu blowing three bubbles)
## and renders the PNG sizes the Android exporter wants.
##   godot --headless --path . -s tools/make_icons.gd
##
## Writes icon.svg, assets/icons/adaptive_fg.svg, assets/icons/adaptive_bg.svg and
## icon_192.png, icon_512.png, adaptive_fg_432.png, adaptive_bg_432.png next to them.

const Art = preload("res://scripts/view/art.gd")

const SEA := ('<linearGradient id="sea" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#b9f3ff"/>'
	+ '<stop offset="0.45" stop-color="#55c3f2"/><stop offset="1" stop-color="#2a68c9"/></linearGradient>'
	+ '<radialGradient id="sun" gradientUnits="userSpaceOnUse" cx="256" cy="40" r="330"><stop offset="0" stop-color="#ffffff" stop-opacity="0.7"/>'
	+ '<stop offset="1" stop-color="#ffffff" stop-opacity="0"/></radialGradient>')


func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/icons")
	_write("res://icon.svg", _document(512, _sea(512) + _scene(256, 262, 1.0)))
	# Android cuts the adaptive icon to a circle or a rounded square: everything that
	# matters stays inside the middle two thirds.
	_write("res://assets/icons/adaptive_fg.svg", _document(432, _scene(216, 224, 0.66)))
	_write("res://assets/icons/adaptive_bg.svg", _document(432, _sea(432)))
	_render("res://icon.svg", "res://assets/icons/icon_192.png", 192)
	_render("res://icon.svg", "res://assets/icons/icon_512.png", 512)
	_render("res://assets/icons/adaptive_fg.svg", "res://assets/icons/adaptive_fg_432.png", 432)
	_render("res://assets/icons/adaptive_bg.svg", "res://assets/icons/adaptive_bg_432.png", 432)
	quit()


func _document(size: int, body: String) -> String:
	return '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">\n<defs>%s</defs>\n%s\n</svg>\n' % [size, size, size, size, SEA, body]


func _sea(size: int) -> String:
	var k := size / 512.0
	var out := '<rect width="%d" height="%d" fill="url(#sea)"/>' % [size, size]
	out += '<g transform="scale(%s)"><rect width="512" height="512" fill="url(#sun)"/>' % String.num(k, 4)
	# Rays of light from above and a sandy floor.
	for ray: Array in [[150, 60, -40], [250, 80, 20], [350, 50, 90]]:
		out += '<polygon points="%d,0 %d,0 %d,512 %d,512" fill="#ffffff" fill-opacity="0.09"/>' % [ray[0], ray[0] + ray[1], ray[0] + ray[1] + ray[2] + 60, ray[0] + ray[2] - 60]
	out += '<path d="M0 452 C 120 420 220 470 330 446 C 410 430 470 440 512 452 L 512 512 L 0 512 Z" fill="#ffe9c4" fill-opacity="0.9"/>'
	out += '<path d="M0 476 C 150 452 300 492 512 470 L 512 512 L 0 512 Z" fill="#fff6e0"/>'
	out += "</g>"
	return out


## Pupu in the middle, three bubbles going up from the blowhole. `s` is the size
## relative to the 512 icon; (cx, cy) the middle.
func _scene(cx: float, cy: float, s: float) -> String:
	var out := ""
	# Soap bubbles around.
	for b: Array in [[-176, 60, 26], [182, 20, 20], [-150, -120, 15], [168, 138, 30], [-196, -30, 11]]:
		out += _embed(_soap_svg(), "s%d" % int(b[2]), cx + b[0] * s, cy + b[1] * s, b[2] * 2.0 * s, 100.0)
	# The three bubbles: heart, star, leaf: each a little bigger and further up.
	out += _embed(Art.bubble_svg(0), "r", cx - 128 * s, cy - 118 * s, 92 * s, 100.0)
	out += _embed(Art.bubble_svg(1), "y", cx - 28 * s, cy - 196 * s, 112 * s, 100.0)
	out += _embed(Art.bubble_svg(3), "g", cx + 100 * s, cy - 136 * s, 98 * s, 100.0)
	# Pupu (210 x 200 drawing).
	var w := 330.0 * s
	out += '<ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="#1a4f9c" fill-opacity="0.22"/>' % [_n(cx - 6 * s), _n(cy + 196 * s), _n(130 * s), _n(20 * s)]
	out += _embed(Art.character_svg("pupu", "cheer"), "p", cx - w * 0.47, cy - 116 * s, w, 210.0)
	return out


func _soap_svg() -> String:
	return ('<svg><defs><radialGradient id="g" gradientUnits="userSpaceOnUse" cx="50" cy="50" r="48">'
		+ '<stop offset="0.62" stop-color="#ffffff" stop-opacity="0.06"/><stop offset="0.9" stop-color="#d8f4ff" stop-opacity="0.4"/><stop offset="1" stop-color="#ffffff" stop-opacity="0.8"/></radialGradient></defs>'
		+ '<circle cx="50" cy="50" r="47" fill="url(#g)"/><ellipse cx="34" cy="28" rx="13" ry="7" fill="#ffffff" fill-opacity="0.8" transform="rotate(-32 34 28)"/></svg>')


## Puts one of the game's drawings into the icon: without its <svg> wrapper, its
## gradient names made unique, moved and scaled into place.
func _embed(svg: String, prefix: String, x: float, y: float, width: float, source_width: float) -> String:
	var from := svg.find(">", svg.find("<svg")) + 1
	var inner := svg.substr(from, svg.rfind("</svg>") - from)
	inner = inner.replace('id="', 'id="%s_' % prefix).replace("url(#", "url(#%s_" % prefix)
	return '<g transform="translate(%s %s) scale(%s)">%s</g>\n' % [_n(x), _n(y), String.num(width / source_width, 4), inner]


func _n(v: float) -> String:
	return String.num(v, 1)


func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _render(source: String, target: String, size: int) -> void:
	var svg := FileAccess.get_file_as_string(source)
	var probe := Image.new()
	probe.load_svg_from_string(svg, 1.0)
	var image := Image.new()
	image.load_svg_from_string(svg, float(size) / probe.get_width())
	image.save_png(target)
	print(target, " ", image.get_size())
