extends RefCounted
## The bubble grid and everything that is decided about a shot: pure logic, no drawing.
##
## Units: one bubble is 1.0 wide. The board is `cols` wide; rows are H apart. Rows are
## staggered: an "offset" row is shifted half a bubble to the right and holds one bubble
## less. Row 0 hangs from the ceiling. Cells are Vector2i(column, row).
##
## The one function that matters is trace(): it follows a bubble from the launcher to
## the cell it will end up in. The aim line, the landing ghost, the computer player and
## the real shot all call it, so what the line shows is always what happens.

const H := 0.8660254037844386
## A flying bubble touches a resting one when their centres are this close. A little
## under 1.0 so a shot can slip through a real one-bubble gap (centres 2.0 apart), yet
## more than sqrt(3)/2 so it can never squeeze between two bubbles a real one would not
## fit between.
const HIT := 0.88
## Shots never go flatter than this (measured from straight up).
const MAX_ANGLE := 1.3264502315156905  # 76 degrees
const MAX_BOUNCES := 24
const EMPTY := -1
const NO_CELL := Vector2i(-1, -1)
const Board = preload("res://scripts/sim/board.gd")

var cols := 8
var rows := 14
## Rows where (row + parity) is odd are the offset ones. Flips when a row is pushed in.
var parity := 0
var cells := PackedInt32Array()
## Where shots start (centre of the bubble in the launcher).
var start := Vector2.ZERO


func setup(p_cols: int, p_rows: int, launcher_row: float) -> void:
	cols = p_cols
	rows = p_rows
	parity = 0
	cells.resize(cols * rows)
	cells.fill(EMPTY)
	start = Vector2(cols * 0.5, 0.5 + launcher_row * H)


func clone() -> Board:
	var b: Board = Board.new()
	b.cols = cols
	b.rows = rows
	b.parity = parity
	b.cells = cells.duplicate()
	b.start = start
	return b


# ------------------------------------------------------------------ geometry

func is_offset(row: int) -> bool:
	return ((row + parity) & 1) == 1


func row_len(row: int) -> int:
	return cols - 1 if is_offset(row) else cols


func in_bounds(cell: Vector2i) -> bool:
	return cell.y >= 0 and cell.y < rows and cell.x >= 0 and cell.x < row_len(cell.y)


func center(cell: Vector2i) -> Vector2:
	return Vector2(cell.x + (1.0 if is_offset(cell.y) else 0.5), 0.5 + cell.y * H)


func get_cell(cell: Vector2i) -> int:
	return cells[cell.y * cols + cell.x]


func set_cell(cell: Vector2i, color: int) -> void:
	cells[cell.y * cols + cell.x] = color


func is_free(cell: Vector2i) -> bool:
	return in_bounds(cell) and cells[cell.y * cols + cell.x] == EMPTY


## The up to six cells around one cell (only those on the board).
func neighbors(cell: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var shift := 0 if is_offset(cell.y) else -1
	for d: Vector2i in [
		Vector2i(-1, 0), Vector2i(1, 0),
		Vector2i(shift, -1), Vector2i(shift + 1, -1),
		Vector2i(shift, 1), Vector2i(shift + 1, 1),
	]:
		var n := cell + d
		if in_bounds(n):
			out.append(n)
	return out


func count() -> int:
	var n := 0
	for v in cells:
		if v != EMPTY:
			n += 1
	return n


func occupied() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for r in rows:
		for c in row_len(r):
			if cells[r * cols + c] != EMPTY:
				out.append(Vector2i(c, r))
	return out


## Row of the lowest bubble, -1 when the board is empty.
func lowest_row() -> int:
	for r in range(rows - 1, -1, -1):
		for c in row_len(r):
			if cells[r * cols + c] != EMPTY:
				return r
	return -1


## The colours that are on the board right now, sorted.
func colors_present() -> Array[int]:
	var seen := {}
	for v in cells:
		if v != EMPTY:
			seen[v] = true
	var out: Array[int] = []
	for k: int in seen:
		out.append(k)
	out.sort()
	return out


func is_attached_spot(cell: Vector2i) -> bool:
	if cell.y == 0:
		return true
	for n in neighbors(cell):
		if cells[n.y * cols + n.x] != EMPTY:
			return true
	return false


# ------------------------------------------------------------------ the shot

static func clamp_angle(angle: float) -> float:
	return clampf(angle, -MAX_ANGLE, MAX_ANGLE)


## Follows a bubble fired from `origin` at `angle` (0 = straight up, positive = right).
## Returns
##   points   the path of its centre: origin, every wall contact, the contact point
##   cell     the cell it ends up in (NO_CELL only when the board has no room at all)
##   hit      the bubble it touched, NO_CELL when it reached the ceiling
##   bounces  how many walls it touched
##   length   how far it flies
##   angle    the angle actually used (clamped)
func trace(origin: Vector2, angle: float) -> Dictionary:
	angle = clamp_angle(angle)
	var dir := Vector2(sin(angle), -cos(angle))
	var p := origin
	var points := PackedVector2Array([p])
	var left := 0.5
	var right := cols - 0.5
	var top := 0.5
	var hit2 := HIT * HIT
	var length := 0.0
	var bounces := 0
	# Collect the resting bubbles once.
	var centers := PackedVector2Array()
	var where: Array[Vector2i] = []
	for r in rows:
		for c in row_len(r):
			if cells[r * cols + c] != EMPTY:
				var cell := Vector2i(c, r)
				centers.append(center(cell))
				where.append(cell)

	while true:
		var t_wall := INF
		if dir.x > 1e-12:
			t_wall = (right - p.x) / dir.x
		elif dir.x < -1e-12:
			t_wall = (left - p.x) / dir.x
		var t_top := (top - p.y) / dir.y
		var t_end := minf(t_wall, t_top)
		var best_t := t_end
		var best := -1
		# Swept circle against every resting bubble: the first contact on this leg.
		for i in centers.size():
			var m := centers[i] - p
			var along := m.dot(dir)
			var perp2 := m.length_squared() - along * along
			if perp2 >= hit2:
				continue
			var half := sqrt(hit2 - perp2)
			if along + half < 0.0:
				continue  # entirely behind
			var t := maxf(along - half, 0.0)
			if t < best_t or (best < 0 and t <= best_t):
				best_t = t
				best = i
		if best >= 0:
			p += dir * best_t
			length += best_t
			points.append(p)
			return {
				"points": points, "cell": _snap(p, where[best]), "hit": where[best],
				"bounces": bounces, "length": length, "angle": angle,
			}
		if t_top <= t_wall:
			p += dir * t_top
			p.y = top
			length += t_top
			points.append(p)
			return {
				"points": points, "cell": _snap_ceiling(p), "hit": NO_CELL,
				"bounces": bounces, "length": length, "angle": angle,
			}
		p += dir * t_wall
		p.x = right if dir.x > 0.0 else left
		length += t_wall
		points.append(p)
		dir.x = -dir.x  # angle in = angle out
		bounces += 1
		if bounces > MAX_BOUNCES:
			break
	return {
		"points": points, "cell": _nearest_free(p), "hit": NO_CELL,
		"bounces": bounces, "length": length, "angle": angle,
	}


## The free cell next to the touched bubble that is closest to the contact point.
func _snap(p: Vector2, hit: Vector2i) -> Vector2i:
	var best := NO_CELL
	var best_d := INF
	for n in neighbors(hit):
		if cells[n.y * cols + n.x] != EMPTY:
			continue
		var d := center(n).distance_squared_to(p)
		if d < best_d:
			best_d = d
			best = n
	if best == NO_CELL:
		return _nearest_free(p)
	return best


func _snap_ceiling(p: Vector2) -> Vector2i:
	var n := row_len(0)
	var c := clampi(int(floor(p.x - (0.5 if is_offset(0) else 0.0))), 0, n - 1)
	var cell := Vector2i(c, 0)
	if cells[c] == EMPTY:
		return cell
	return _nearest_free(p)


## Last resort: the closest free cell that would hold on to something.
func _nearest_free(p: Vector2) -> Vector2i:
	var best := NO_CELL
	var best_d := INF
	for r in rows:
		for c in row_len(r):
			if cells[r * cols + c] != EMPTY:
				continue
			var cell := Vector2i(c, r)
			if not is_attached_spot(cell):
				continue
			var d := center(cell).distance_squared_to(p)
			if d < best_d:
				best_d = d
				best = cell
	return best


# ------------------------------------------------------------------ matching

## Bubbles of one colour connected to `cell`, in the order the colour spreads from it.
func group_at(cell: Vector2i) -> Array[Vector2i]:
	var color := get_cell(cell)
	var out: Array[Vector2i] = []
	if color == EMPTY:
		return out
	var seen := {cell: true}
	out.append(cell)
	var head := 0
	while head < out.size():
		var cur := out[head]
		head += 1
		for n in neighbors(cur):
			if not seen.has(n) and cells[n.y * cols + n.x] == color:
				seen[n] = true
				out.append(n)
	return out


## Every bubble that is no longer connected to the ceiling, top to bottom.
func floating() -> Array[Vector2i]:
	var held := {}
	var queue: Array[Vector2i] = []
	for c in row_len(0):
		if cells[c] != EMPTY:
			var cell := Vector2i(c, 0)
			held[cell] = true
			queue.append(cell)
	var head := 0
	while head < queue.size():
		var cur := queue[head]
		head += 1
		for n in neighbors(cur):
			if not held.has(n) and cells[n.y * cols + n.x] != EMPTY:
				held[n] = true
				queue.append(n)
	var out: Array[Vector2i] = []
	for r in rows:
		for c in row_len(r):
			var cell := Vector2i(c, r)
			if cells[r * cols + c] != EMPTY and not held.has(cell):
				out.append(cell)
	return out


## Puts a bubble into a free cell and settles the board: a group of three or more of its
## colour pops, then whatever lost its hold on the ceiling falls.
## Returns {popped, popped_colors, dropped, dropped_colors} (cells in pop order).
func place(cell: Vector2i, color: int) -> Dictionary:
	set_cell(cell, color)
	var popped: Array[Vector2i] = []
	var popped_colors: Array[int] = []
	var dropped: Array[Vector2i] = []
	var dropped_colors: Array[int] = []
	var group := group_at(cell)
	if group.size() >= 3:
		for g in group:
			popped.append(g)
			popped_colors.append(color)
			set_cell(g, EMPTY)
		for f in floating():
			dropped.append(f)
			dropped_colors.append(get_cell(f))
		for f in dropped:
			set_cell(f, EMPTY)
	return {"popped": popped, "popped_colors": popped_colors, "dropped": dropped, "dropped_colors": dropped_colors}


## Removes cells without any matching (the helper in the adventure).
func remove(list: Array[Vector2i]) -> void:
	for cell in list:
		set_cell(cell, EMPTY)


## A new row comes in under the ceiling and everything else moves one row down. Bubbles
## pushed out of the bottom of the grid are lost (the round is long over by then).
func push_row(colors: Array[int]) -> void:
	for r in range(rows - 1, 0, -1):
		for c in cols:
			cells[r * cols + c] = cells[(r - 1) * cols + c]
	parity ^= 1
	for c in cols:
		cells[c] = EMPTY
	for c in mini(row_len(0), colors.size()):
		cells[c] = colors[c]


## Text picture of the board, for test reports.
func dump() -> String:
	var out := ""
	for r in rows:
		var line := " " if is_offset(r) else ""
		for c in row_len(r):
			var v := cells[r * cols + c]
			line += (". " if v == EMPTY else str(v) + " ")
		out += line + "\n"
	return out
