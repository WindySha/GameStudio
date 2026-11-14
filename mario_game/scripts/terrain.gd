class_name Terrain
extends Node2D
## Draws the ground of a level from its tile grid and builds the matching
## collision shapes. Tiles are picked by looking at the four neighbours, so
## edges get outlines and rounded corners automatically.

const T := 64
const CHUNK := 12
const DIR := "res://assets/sprites/tiles/"


class Chunk extends Node2D:
	var cmds: Array = []

	func _draw() -> void:
		for c: Array in cmds:
			draw_texture_rect(c[0], c[1], false, c[2])


func build(level: Level) -> void:
	var theme := level.theme_name
	var tiles: Array = []
	for mask in 16:
		tiles.append([Fx.themed("tiles/%%s_%02d_0.svg" % mask, theme), Fx.themed("tiles/%%s_%02d_1.svg" % mask, theme)])
	var planks := {}
	for piece: String in ["l", "m", "r", "s"]:
		planks[piece] = Fx.themed("tiles/%s_plank_" + piece + ".svg", theme)

	var chunks := {}
	var depth := PackedInt32Array()
	depth.resize(level.cols)
	for y in level.rows:
		for x in level.cols:
			var ch := level.cell(x, y)
			if ch != "#":
				depth[x] = 0
				if ch == "=":
					var left := level.cell(x - 1, y) == "="
					var right := level.cell(x + 1, y) == "="
					var piece := "m" if (left and right) else ("r" if left else ("l" if right else "s"))
					_chunk(chunks, x).cmds.append([planks[piece], Rect2(x * T, y * T, T, 24), Color.WHITE, 100])
				continue
			var mask := 0
			if level.is_ground(x, y - 1):
				mask |= 1
			if y == level.rows - 1 or level.is_ground(x, y + 1):
				mask |= 2
			if x == 0 or level.is_ground(x - 1, y):
				mask |= 4
			if x == level.cols - 1 or level.is_ground(x + 1, y):
				mask |= 8
			var variant := (x * 7 + y * 13 + (x * y) % 5) & 1
			var shade := 1.0 - minf(depth[x], 5) * 0.035
			_chunk(chunks, x).cmds.append([tiles[mask][variant], Rect2(x * T, y * T, T, T), Color(shade, shade, shade), mask * 2 + variant])
			depth[x] += 1
	for key: int in chunks:
		var chunk: Chunk = chunks[key]
		# Group draws by texture so the renderer can batch them.
		chunk.cmds.sort_custom(func(a: Array, b: Array) -> bool: return a[3] < b[3])
		add_child(chunk)
	_build_collision(level)


func _chunk(chunks: Dictionary, x: int) -> Chunk:
	var key := x / CHUNK
	if not chunks.has(key):
		chunks[key] = Chunk.new()
	return chunks[key]


## Merges solid cells into as few big rectangles as possible, so the panda never
## snags on the seams between tiles.
func _build_collision(level: Level) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var used := {}
	for y in level.rows:
		var x := 0
		while x < level.cols:
			if not level.is_ground(x, y) or used.has(Vector2i(x, y)):
				x += 1
				continue
			var x1 := x
			while x1 + 1 < level.cols and level.is_ground(x1 + 1, y) and not used.has(Vector2i(x1 + 1, y)):
				x1 += 1
			var y1 := y
			while y1 + 1 < level.rows:
				var whole_row := true
				for xx in range(x, x1 + 1):
					if not level.is_ground(xx, y1 + 1) or used.has(Vector2i(xx, y1 + 1)):
						whole_row = false
						break
				if not whole_row:
					break
				y1 += 1
			for yy in range(y, y1 + 1):
				for xx in range(x, x1 + 1):
					used[Vector2i(xx, yy)] = true
			var size := Vector2((x1 - x + 1) * T, (y1 - y + 1) * T)
			# Let the bottom row reach far below the screen so nothing can slip under it.
			if y1 == level.rows - 1:
				size.y += 4 * T
			_add_box(body, Vector2(x * T, y * T), size, false)
			x = x1 + 1
	# One-way planks: thin shapes that only block from above.
	for y in level.rows:
		var x := 0
		while x < level.cols:
			if level.cell(x, y) != "=":
				x += 1
				continue
			var x1 := x
			while level.cell(x1 + 1, y) == "=":
				x1 += 1
			_add_box(body, Vector2(x * T, y * T), Vector2((x1 - x + 1) * T, 22), true)
			x = x1 + 1


func _add_box(body: StaticBody2D, top_left: Vector2, size: Vector2, one_way: bool) -> void:
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = size
	shape.shape = box
	shape.position = top_left + size * 0.5
	if one_way:
		shape.one_way_collision = true
		shape.one_way_collision_margin = 8.0
	body.add_child(shape)
