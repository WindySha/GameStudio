extends SceneTree
## Dev helper: rasterises SVG files with Godot's own SVG loader and packs them
## into one PNG contact sheet.
##   godot --headless --path . -s tools/preview_sheet.gd -- out.png "#88aacc" 1.0 dir_or_file...

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	var bg := Color(args[1])
	var sc := float(args[2])
	var files: Array[String] = []
	for a in args.slice(3):
		if DirAccess.dir_exists_absolute(a):
			for fn in DirAccess.get_files_at(a):
				if fn.ends_with(".svg"):
					files.append(a.path_join(fn))
		else:
			files.append(a)
	files.sort()
	var imgs: Array[Image] = []
	for p in files:
		var img := Image.new()
		var err := img.load_svg_from_string(FileAccess.get_file_as_string(p), sc)
		if err != OK:
			print("FAILED to load ", p)
			continue
		img.convert(Image.FORMAT_RGBA8)
		imgs.append(img)
	var maxw := 1500
	var x := 8
	var y := 8
	var rowh := 0
	var pos: Array[Vector2i] = []
	for img in imgs:
		if x + img.get_width() + 8 > maxw:
			x = 8
			y += rowh + 8
			rowh = 0
		pos.append(Vector2i(x, y))
		x += img.get_width() + 8
		rowh = max(rowh, img.get_height())
	var sheet := Image.create(maxw, y + rowh + 8, false, Image.FORMAT_RGBA8)
	sheet.fill(bg)
	for i in imgs.size():
		sheet.blend_rect(imgs[i], Rect2i(Vector2i.ZERO, imgs[i].get_size()), pos[i])
	sheet.save_png(out)
	print("sheet: ", out, " ", sheet.get_size(), " files=", imgs.size())
	quit()
