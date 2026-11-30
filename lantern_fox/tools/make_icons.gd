extends SceneTree
## Dev helper: renders the app icon SVGs to the PNG sizes the Android exporter wants.
##   python3 tools/make_icon_svg.py && godot --headless --path . -s tools/make_icons.gd

func _init() -> void:
	_render("res://icon.svg", "res://assets/icons/icon_192.png", 192)
	_render("res://icon.svg", "res://assets/icons/icon_512.png", 512)
	_render("res://assets/icons/adaptive_fg.svg", "res://assets/icons/adaptive_fg_432.png", 432)
	_render("res://assets/icons/adaptive_bg.svg", "res://assets/icons/adaptive_bg_432.png", 432)
	quit()


func _render(source: String, target: String, size: int) -> void:
	var svg := FileAccess.get_file_as_string(source)
	var probe := Image.new()
	probe.load_svg_from_string(svg, 1.0)
	var image := Image.new()
	image.load_svg_from_string(svg, float(size) / probe.get_width())
	image.save_png(target)
	print(target, " ", image.get_size())
