extends RefCounted
## Where things go on the screen, for any screen shape: phones upright or sideways, the
## narrow cover screen of a folding phone, the nearly square inner screen, tablets.
## Pure arithmetic, so the tests can try every size without a screen.

## Up to this long-side / short-side ratio a screen counts as "nearly square" (an unfolded
## folding phone or a tablet). There the gap between the two pictures is put exactly on
## the middle line of the screen, where the hinge is.
const NEAR_SQUARE := 1.36

const SIDE := "side"       # pictures next to each other
const STACK := "stack"     # one above the other
const TOP := "top"         # buttons in a strip above the pictures
const LEFT := "left"       # buttons in a strip left of the pictures


## One "unit": 1/360 of the short side, about one dp on a phone. Buttons are sized in units.
static func unit(size: Vector2) -> float:
	return minf(size.x, size.y) / 360.0


static func near_square(size: Vector2) -> bool:
	return maxf(size.x, size.y) / maxf(1.0, minf(size.x, size.y)) < NEAR_SQUARE


## The play screen: two square pictures as large as possible, and a strip for the buttons.
## Answers {u, arrange, hud, pic (side length), rects: [left, right], bar: Rect2}.
static func play(size: Vector2, safe: Rect2) -> Dictionary:
	var u := unit(size)
	var bar := 66.0 * u
	var gap := 10.0 * u
	var square := near_square(size)
	var options := []
	for arrange: String in [SIDE, STACK]:
		for hud: String in [TOP, LEFT]:
			if square and not ((arrange == SIDE and hud == TOP) or (arrange == STACK and hud == LEFT)):
				continue    # only these two keep the gap on the middle line
			var area := safe
			if hud == TOP:
				area = Rect2(safe.position + Vector2(0, bar), safe.size - Vector2(0, bar))
			else:
				area = Rect2(safe.position + Vector2(bar, 0), safe.size - Vector2(bar, 0))
			var pic := 0.0
			var mid := area.get_center()
			if arrange == SIDE:
				pic = minf((area.size.x - gap * 3.0) * 0.5, area.size.y - gap * 2.0)
				if square:
					mid.x = clampf(size.x * 0.5, area.position.x, area.end.x)
					pic = minf(pic, minf(mid.x - area.position.x, area.end.x - mid.x) - gap * 1.5)
			else:
				pic = minf(area.size.x - gap * 2.0, (area.size.y - gap * 3.0) * 0.5)
				if square:
					mid.y = clampf(size.y * 0.5, area.position.y, area.end.y)
					pic = minf(pic, minf(mid.y - area.position.y, area.end.y - mid.y) - gap * 1.5)
			pic = floorf(maxf(pic, 10.0))
			var rects := []
			if arrange == SIDE:
				rects = [Rect2(mid.x - gap * 0.5 - pic, mid.y - pic * 0.5, pic, pic), Rect2(mid.x + gap * 0.5, mid.y - pic * 0.5, pic, pic)]
			else:
				rects = [Rect2(mid.x - pic * 0.5, mid.y - gap * 0.5 - pic, pic, pic), Rect2(mid.x - pic * 0.5, mid.y + gap * 0.5, pic, pic)]
			var strip := Rect2(safe.position, Vector2(safe.size.x, bar)) if hud == TOP else Rect2(safe.position, Vector2(bar, safe.size.y))
			options.append({"u": u, "arrange": arrange, "hud": hud, "pic": pic, "rects": rects, "bar": strip})
	var best: Dictionary = options[0]
	for o: Dictionary in options:
		# On a nearly square screen side by side wins (left and right of the hinge of an
		# unfolded phone) unless stacking is far larger, as on a tablet held upright.
		if o.pic > best.pic * (1.3 if (square and best.arrange == SIDE) else 1.0):
			best = o
	return best


## A grid for n equal cells of the given shape (width / height) inside a rectangle:
## the number of columns that makes the cells largest. Answers {cols, rows, cell: Vector2, rects: [...]}.
static func grid(n: int, area: Rect2, gap: float, shape := 1.0, max_cell := 1.0e9) -> Dictionary:
	var best := {}
	for cols in range(1, n + 1):
		var rows := ceili(float(n) / cols)
		var w := (area.size.x - gap * (cols - 1)) / cols
		var h := (area.size.y - gap * (rows - 1)) / rows
		var cw := minf(minf(w, h * shape), max_cell)
		if best.is_empty() or cw > best.cell.x + 0.01:
			best = {"cols": cols, "rows": rows, "cell": Vector2(cw, cw / shape)}
	var cell: Vector2 = best.cell
	var total := Vector2(best.cols * cell.x + (best.cols - 1) * gap, best.rows * cell.y + (best.rows - 1) * gap)
	var origin := area.position + (area.size - total) * 0.5
	var rects := []
	for i in n:
		var col: int = i % int(best.cols)
		var row: int = i / int(best.cols)
		# a short last row is centred
		var in_row: int = mini(int(best.cols), n - row * int(best.cols))
		var shift := (int(best.cols) - in_row) * (cell.x + gap) * 0.5
		rects.append(Rect2(origin + Vector2(col * (cell.x + gap) + shift, row * (cell.y + gap)), cell))
	best["rects"] = rects
	return best
