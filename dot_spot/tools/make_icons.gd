extends SceneTree
## Dev helper: draws the app icon with the game's own pen (so 点点 on the icon is exactly the
## ladybug in the game), writes it as SVG and renders the PNG sizes the Android exporter wants.
##
##   godot --headless --path . -s tools/make_icons.gd
##
## Writes icon.svg, assets/icons/adaptive_fg.svg, assets/icons/adaptive_bg.svg and
## assets/icons/icon_192.png, icon_512.png, adaptive_fg_432.png, adaptive_bg_432.png.

const Pen = preload("res://scripts/art/pen.gd")
const Dotty = preload("res://scripts/art/dotty.gd")
const Kit = preload("res://scripts/art/kit.gd")

const SKY_TOP := "#8fd6ff"
const SKY_LOW := "#e3f6ff"
const HILL := "#a5dc72"
const HILL_DARK := "#8ccf63"


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/icons"))
	# The full icon: rounded square, sky, hill, a red "found it" ring with a star, and 点点.
	var icon := _svg(512, _defs() + '<rect width="512" height="512" rx="112" fill="url(#sky)"/>'
		+ '<clipPath id="r"><rect width="512" height="512" rx="112"/></clipPath><g clip-path="url(#r)">'
		+ _ground(512) + _ring(Vector2(392, 132), 1.0) + _dotty(Vector2(232, 452), 2.55) + "</g>")
	_write("res://icon.svg", icon)
	# Adaptive icon: the launcher cuts its own shape out of the middle 66%, so the background
	# fills the whole square and the foreground keeps inside the safe circle.
	_write("res://assets/icons/adaptive_bg.svg", _svg(432, _defs() + '<rect width="432" height="432" fill="url(#sky)"/>' + _ground(432)))
	_write("res://assets/icons/adaptive_fg.svg", _svg(432, _ring(Vector2(280, 152), 0.55) + _dotty(Vector2(200, 314), 1.35)))
	_render("res://icon.svg", "res://assets/icons/icon_192.png", 192)
	_render("res://icon.svg", "res://assets/icons/icon_512.png", 512)
	_render("res://assets/icons/adaptive_fg.svg", "res://assets/icons/adaptive_fg_432.png", 432)
	_render("res://assets/icons/adaptive_bg.svg", "res://assets/icons/adaptive_bg_432.png", 432)
	quit()


func _svg(size: int, body: String) -> String:
	return '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">\n%s\n</svg>\n' % [size, size, size, size, body]


func _defs() -> String:
	return '<defs><linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient></defs>\n' % [SKY_TOP, SKY_LOW]


func _ground(size: float) -> String:
	var k := size / 512.0
	return ('<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" fill="%s"/>\n' % [150 * k, 560 * k, 430 * k, 190 * k, HILL_DARK]
		+ '<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" fill="%s"/>\n' % [400 * k, 590 * k, 430 * k, 190 * k, HILL])


## The ring the game draws round a difference, with a star in it.
func _ring(at: Vector2, k: float) -> String:
	var pen := Pen.new()
	pen.recording = true
	pen.push(at, Vector2(k, k), 0.0)
	Kit.draw(pen, "star", {"face": false})
	pen.pop()
	var star := _commands(pen.rec)
	return ('<circle cx="%.1f" cy="%.1f" r="%.1f" fill="#ffffff" fill-opacity="0.55"/>\n' % [at.x, at.y, 74 * k] + star
		+ '<circle cx="%.1f" cy="%.1f" r="%.1f" fill="none" stroke="#ffffff" stroke-width="%.1f"/>\n' % [at.x, at.y, 74 * k, 20 * k]
		+ '<circle cx="%.1f" cy="%.1f" r="%.1f" fill="none" stroke="#f0564f" stroke-width="%.1f"/>\n' % [at.x, at.y, 74 * k, 11 * k])


func _dotty(feet: Vector2, k: float) -> String:
	var pen := Pen.new()
	pen.recording = true
	pen.push(feet, Vector2(k, k), 0.0)
	Dotty.paint(pen, 0.72, "wave", Vector2.ZERO, false, 0.4)
	pen.pop()
	return _commands(pen.rec)


## Pen commands as SVG. [tag, kind, points, colour, width]
func _commands(rec: Array) -> String:
	var out := ""
	for cmd: Array in rec:
		var pts: PackedVector2Array = cmd[2]
		var color: Color = cmd[3]
		var paint := "#" + color.to_html(false)
		var alpha := "" if color.a > 0.995 else ' %s-opacity="%.2f"'
		match cmd[1]:
			"f":
				out += '<polygon points="%s" fill="%s"%s/>\n' % [_points(pts), paint, alpha % ["fill", color.a] if alpha != "" else ""]
			"l":
				out += '<polyline points="%s" fill="none" stroke="%s" stroke-width="%.2f" stroke-linecap="round" stroke-linejoin="round"%s/>\n' % [_points(pts), paint, float(cmd[4]), alpha % ["stroke", color.a] if alpha != "" else ""]
			"c":
				out += '<circle cx="%.1f" cy="%.1f" r="%.2f" fill="%s"%s/>\n' % [pts[0].x, pts[0].y, float(cmd[4]), paint, alpha % ["fill", color.a] if alpha != "" else ""]
	return out


func _points(pts: PackedVector2Array) -> String:
	var parts := PackedStringArray()
	for p in pts:
		parts.append("%.1f,%.1f" % [p.x, p.y])
	return " ".join(parts)


func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()
	print(path, " ", text.length(), " bytes")


func _render(source: String, target: String, size: int) -> void:
	var svg := FileAccess.get_file_as_string(source)
	var probe := Image.new()
	probe.load_svg_from_string(svg, 1.0)
	var image := Image.new()
	image.load_svg_from_string(svg, float(size) / probe.get_width())
	image.save_png(target)
	print(target, " ", image.get_size())
