extends SceneTree
## Dev helper: draws every bubble, character and icon onto contact sheets, so the art
## can be looked at without starting the game.
##   godot --headless --path . -s tools/preview_art.gd -- <out dir>

const Art = preload("res://scripts/view/art.gd")


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "user://"
	_sheet(Art.preview_sheet(), 6, 200, out.path_join("art_sheet.png"), Color("#2f86c8"))
	var icons: Array = []
	for n: String in ["play", "back", "next", "home", "again", "pause", "music", "sound", "voice", "gear", "lock", "swap", "off", "check", "map", "wall"]:
		icons.append([n, Art.icon_svg(n)])
	_sheet(icons, 8, 110, out.path_join("icon_sheet.png"), Color("#3a8fd0"))
	var scenery: Array = []
	for n: String in ["weed_a", "weed_b", "weed_c", "coral_a", "coral_b", "coral_c", "rock", "shell", "cup", "fish", "dune", "cloud"]:
		scenery.append([n, Art.scenery_svg(n)])
	_sheet(scenery, 6, 200, out.path_join("scenery_sheet.png"), Color("#2f86c8"))
	quit()


func _sheet(list: Array, per_row: int, cell: int, path: String, bg: Color) -> void:
	var rows := int(ceil(float(list.size()) / per_row))
	var sheet := Image.create(per_row * cell, rows * cell, false, Image.FORMAT_RGBA8)
	sheet.fill(bg)
	for i in list.size():
		var probe := Image.new()
		var err := probe.load_svg_from_string(list[i][1], 1.0)
		if err != OK:
			print("BROKEN SVG: ", list[i][0])
			continue
		var scale := float(cell - 12) / maxf(probe.get_width(), probe.get_height())
		var image := Image.new()
		image.load_svg_from_string(list[i][1], scale)
		image.convert(Image.FORMAT_RGBA8)
		var at := Vector2i((i % per_row) * cell + (cell - image.get_width()) / 2, (i / per_row) * cell + (cell - image.get_height()) / 2)
		sheet.blend_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), at)
	sheet.save_png(path)
	print(path)
