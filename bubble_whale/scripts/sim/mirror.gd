extends RefCounted
## What the screen knows about a board: a copy that is only ever changed by the events
## a field writes down. The picture keeps one of these; the self-test checks after every
## step that it is still equal to the real board.

var grid := {}  # Vector2i -> colour
var parity := 0


func reset(side: RefCounted) -> void:
	grid.clear()
	parity = side.board.parity
	for cell: Vector2i in side.board.occupied():
		grid[cell] = side.board.get_cell(cell)


func apply(e: Dictionary) -> void:
	match e.type:
		"land":
			grid[e.cell] = e.color
			for cell: Vector2i in e.popped:
				grid.erase(cell)
			for cell: Vector2i in e.dropped:
				grid.erase(cell)
		"row":
			var moved := {}
			for cell: Vector2i in grid:
				moved[cell + Vector2i(0, 1)] = grid[cell]
			grid = moved
			parity ^= 1
			var colors: Array = e.colors
			for c in colors.size():
				grid[Vector2i(c, 0)] = colors[c]
		"arrive":
			for g: Dictionary in e.bubbles:
				grid[g.cell] = g.color
		"helper":
			for cell: Vector2i in e.cells:
				grid.erase(cell)


func equals(board: RefCounted) -> bool:
	if parity != board.parity or grid.size() != board.count():
		return false
	for cell: Vector2i in grid:
		if not board.in_bounds(cell) or board.get_cell(cell) != grid[cell]:
			return false
	return true
