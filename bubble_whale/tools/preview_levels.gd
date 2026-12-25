extends SceneTree
## Dev helper: all adventure levels on one sheet.
##   godot --headless --path . -s tools/preview_levels.gd -- <out dir>

const Art = preload("res://scripts/view/art.gd")
const Levels = preload("res://scripts/sim/levels.gd")


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "user://"
	var px := 36
	var bubbles: Array[Image] = []
	for i in 4:
		var image := Image.new()
		image.load_svg_from_string(Art.bubble_svg(i), px / 100.0)
		image.convert(Image.FORMAT_RGBA8)
		bubbles.append(image)
	var cell := Vector2i(px * 7 + 24, int(px * 0.866 * 7) + 40)
	var per_row := 6
	var sheet := Image.create(cell.x * per_row, cell.y * 3, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("#2a5fa8"))
	for n in range(1, Levels.count() + 1):
		var level := Levels.get_level(n)
		var origin := Vector2i(((n - 1) % per_row) * cell.x + 12, ((n - 1) / per_row) * cell.y + 12)
		sheet.fill_rect(Rect2i(origin - Vector2i(4, 4), Vector2i(px * 7 + 8, cell.y - 16)), Color("#1d4480"))
		var layout: Array = level.layout
		for r in layout.size():
			var line: Array = layout[r]
			for c in line.size():
				if int(line[c]) < 0:
					continue
				var x := c * px + (px / 2 if r % 2 == 1 else 0)
				var y := int(r * px * 0.866)
				sheet.blend_rect(bubbles[int(line[c])], Rect2i(0, 0, px, px), origin + Vector2i(x, y))
	sheet.save_png(out.path_join("levels_sheet.png"))
	print("saved")
	quit()
