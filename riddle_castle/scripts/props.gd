extends RefCounted
## Furniture and room pieces shared by rooms 7-30, in the same flat cartoon style as
## art.gd (dark outlines, soft shadows). Everything is static and draws on the CanvasItem
## given first, so the same prop can appear in a room, in a notebook clue or in a puzzle.
##
##   const Props = preload("res://scripts/props.gd")
##   Props.chest(self, Rect2(500, 380, 180, 120), Color("a8693a"), on("chest_open"))
##
## Rectangles are the outer bounds of the prop (where it stands, top-left to bottom-right),
## so a hotspot can usually use the very same Rect2.

const Art = preload("res://scripts/art.gd")
const W := 1280.0
const EXT := 640.0              # backdrops reach this far past the stage for wide screens


# ------------------------------------------------------------------- backdrops

## Wall above the horizon, floor below it, drawn wider and taller than the stage.
## wall_style: plain, dots, bricks, stone, wood, stripes, diamond, panels, tiles, cave, night
## floor_style: wood, tiles, stone, metal, carpet, dirt, sand
static func backdrop(ci: CanvasItem, wall_style: String, wall: Color, floor_style: String, floor: Color,
		horizon := 500.0, seed_n := 1) -> void:
	var wall_r := Rect2(-EXT, -400, W + EXT * 2, horizon + 400)
	ci.draw_rect(wall_r, wall)
	match wall_style:
		"dots":
			Art.dots(ci, Rect2(-EXT, -40, W + EXT * 2, horizon + 40), wall.lightened(0.09), 84, 5)
		"bricks":
			Art.bricks(ci, wall_r, wall, 112, 50, seed_n)
		"stone":
			Art.bricks(ci, wall_r, wall, 168, 84, seed_n)
		"wood":
			Art.wood(ci, wall_r, wall, 74, true, seed_n)
		"stripes":
			var x := -EXT
			var i := 0
			while x < W + EXT:
				if i % 2 == 0:
					ci.draw_rect(Rect2(x, -400, 44, horizon + 400), wall.lightened(0.07))
				ci.draw_line(Vector2(x + 44, -400), Vector2(x + 44, horizon), wall.darkened(0.08), 2.0)
				x += 44
				i += 1
		"diamond":
			var col := wall.lightened(0.1)
			var step := 70.0
			var k := -EXT - horizon
			while k < W + EXT + horizon:
				ci.draw_line(Vector2(k, -400), Vector2(k + horizon + 400, horizon), col, 2.0)
				ci.draw_line(Vector2(k + horizon + 400, -400), Vector2(k, horizon), col, 2.0)
				k += step
			Art.dots(ci, Rect2(-EXT, -40, W + EXT * 2, horizon + 40), wall.lightened(0.16), step, 3)
		"panels":
			var pw := 160.0
			var ph := 124.0
			var y := -400.0 + fmod(horizon, ph)
			while y < horizon:
				var x2 := -EXT
				while x2 < W + EXT:
					var r := Rect2(x2 + 4, y + 4, pw - 8, ph - 8)
					Art.box(ci, r, wall.lightened(0.05), 6, wall.darkened(0.28), 2)
					for corner in [Vector2(10, 10), Vector2(pw - 18, 10), Vector2(10, ph - 18), Vector2(pw - 18, ph - 18)]:
						ci.draw_circle(Vector2(x2, y) + corner + Vector2(4, 4), 3.5, wall.darkened(0.3))
					x2 += pw
				y += ph
		"tiles":
			var ts := 52.0
			var y3 := horizon - ts
			while y3 > -400:
				ci.draw_line(Vector2(-EXT, y3), Vector2(W + EXT, y3), wall.darkened(0.12), 2.0)
				y3 -= ts
			var x3 := -EXT
			while x3 < W + EXT:
				ci.draw_line(Vector2(x3, -400), Vector2(x3, horizon), wall.darkened(0.12), 2.0)
				x3 += ts
		"cave":
			for i in 90:
				var p := Vector2(-EXT + Art.rnd(seed_n * 97 + i * 3) * (W + EXT * 2), -60 + Art.rnd(seed_n * 97 + i * 3 + 1) * (horizon + 40))
				var rx := 40.0 + Art.rnd(i * 5 + seed_n) * 70.0
				ci.draw_colored_polygon(Art.oval_pts(p, rx, rx * 0.6, 18), wall.lightened(0.07) if i % 3 else wall.darkened(0.1))
		"night":
			Art.grad(ci, wall_r, wall.darkened(0.35), wall)
			for i in 80:
				var sp := Vector2(-EXT + Art.rnd(i * 7 + seed_n) * (W + EXT * 2), -40 + Art.rnd(i * 7 + 3) * (horizon - 20))
				Art.sparkle(ci, sp, 2.5 + Art.rnd(i * 11) * 4.0, Color(1, 1, 0.9, 0.35 + Art.rnd(i * 13) * 0.5))
	# skirting board
	ci.draw_rect(Rect2(-EXT, horizon - 10, W + EXT * 2, 12), wall.darkened(0.4))
	var floor_r := Rect2(-EXT, horizon, W + EXT * 2, 640)
	match floor_style:
		"wood":
			Art.wood(ci, floor_r, floor, 58, false, seed_n + 1)
		"tiles":
			ci.draw_rect(floor_r, floor)
			var ts2 := 80.0
			for j in 9:
				var x4 := -EXT + (ts2 if j % 2 else 0.0)
				while x4 < W + EXT:
					ci.draw_rect(Rect2(x4, horizon + j * ts2, ts2, ts2), floor.darkened(0.12))
					x4 += ts2 * 2
		"stone":
			Art.bricks(ci, floor_r, floor, 140, 64, seed_n + 3)
		"metal":
			ci.draw_rect(floor_r, floor)
			var x5 := -EXT
			while x5 < W + EXT:
				ci.draw_line(Vector2(x5, horizon), Vector2(x5, horizon + 640), floor.darkened(0.22), 3.0)
				x5 += 96
			for j2 in 8:
				ci.draw_line(Vector2(-EXT, horizon + 30 + j2 * 70), Vector2(W + EXT, horizon + 30 + j2 * 70), floor.darkened(0.15), 2.0)
		"carpet":
			ci.draw_rect(floor_r, floor)
			Art.dots(ci, floor_r, floor.lightened(0.1), 56, 4)
		"dirt", "sand":
			ci.draw_rect(floor_r, floor)
			for i in 70:
				var pp := Vector2(-EXT + Art.rnd(i * 13 + seed_n) * (W + EXT * 2), horizon + 14 + Art.rnd(i * 13 + 5) * 230)
				ci.draw_colored_polygon(Art.oval_pts(pp, 6 + Art.rnd(i) * 9, 3 + Art.rnd(i + 1) * 4, 10), floor.darkened(0.14) if floor_style == "dirt" else floor.lightened(0.1))
		_:
			ci.draw_rect(floor_r, floor)
	ci.draw_rect(Rect2(-EXT, horizon, W + EXT * 2, 10), Color(0, 0, 0, 0.22))


# ------------------------------------------------------------------- doors, windows

## The exit door. styles: wood, metal, arch (round top), vault (round safe door), stone.
## An open door shows warm light; frame is the opening itself (the frame is drawn around it).
static func door(ci: CanvasItem, frame: Rect2, open: bool, col: Color, style := "wood") -> void:
	if style == "vault":
		_vault_door(ci, frame, open, col)
		return
	var arch := style == "arch" or style == "stone"
	var outer := frame.grow(12)
	if arch:
		Art.poly(ci, _arch_pts(outer), Color("8a8072") if style == "stone" else col.darkened(0.35), Art.INK, 4)
	else:
		Art.box(ci, outer, col.darkened(0.35), 10, Art.INK, 4)
	var opening := _arch_pts(frame) if arch else PackedVector2Array([frame.position, Vector2(frame.end.x, frame.position.y), frame.end, Vector2(frame.position.x, frame.end.y)])
	if open:
		ci.draw_colored_polygon(opening, Color("fff2b8"))
		Art.glow(ci, frame.get_center(), frame.size.y * 0.7, Color(1, 0.95, 0.6, 0.5))
		var leaf := PackedVector2Array([Vector2(frame.end.x, frame.position.y + (frame.size.x * 0.5 if arch else 0.0)),
			Vector2(frame.end.x + frame.size.x * 0.3, frame.position.y + 20 + (frame.size.x * 0.5 if arch else 0.0)),
			Vector2(frame.end.x + frame.size.x * 0.3, frame.end.y + 18), frame.end])
		Art.poly(ci, leaf, col, Art.INK, 3)
		return
	Art.poly(ci, opening, col, Art.INK, 3)
	match style:
		"metal":
			for k in 4:
				ci.draw_line(Vector2(frame.position.x + 10, frame.position.y + 40 + k * frame.size.y / 4.5),
					Vector2(frame.end.x - 10, frame.position.y + 40 + k * frame.size.y / 4.5), col.darkened(0.25), 4.0)
			for p in [Vector2(14, 14), Vector2(frame.size.x - 14, 14), Vector2(14, frame.size.y - 14), Vector2(frame.size.x - 14, frame.size.y - 14)]:
				Art.disc(ci, frame.position + p, 5, col.lightened(0.2), Art.INK, 2)
		"stone":
			for k in 5:
				var y := frame.position.y + frame.size.x * 0.5 + k * (frame.size.y - frame.size.x * 0.5) / 5.0
				ci.draw_line(Vector2(frame.position.x + 4, y), Vector2(frame.end.x - 4, y), col.darkened(0.2), 3.0)
		_:
			var top := frame.position.y + (frame.size.x * 0.5 if arch else 0.0)
			var ph := (frame.end.y - top - 54) / 2.0
			for k in 2:
				Art.box(ci, Rect2(frame.position.x + 16, top + 18 + k * (ph + 18), frame.size.x - 32, ph), col.lightened(0.08), 8, col.darkened(0.25), 3)
	var knob := Vector2(frame.position.x + 26, frame.get_center().y + 20)
	Art.disc(ci, knob, 11, Art.GOLD, Art.INK, 3)
	Art.box(ci, Rect2(knob + Vector2(-6, 18), Vector2(12, 20)), Art.INK, 5)


static func _arch_pts(r: Rect2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var rad := r.size.x * 0.5
	var c := Vector2(r.get_center().x, r.position.y + rad)
	pts.append(Vector2(r.position.x, r.end.y))
	for i in 17:
		var a := PI + PI * i / 16.0
		pts.append(c + Vector2(cos(a), sin(a)) * rad)
	pts.append(r.end)
	return pts


static func _vault_door(ci: CanvasItem, frame: Rect2, open: bool, col: Color) -> void:
	var c := frame.get_center()
	var rad := minf(frame.size.x, frame.size.y) * 0.5
	Art.box(ci, frame.grow(10), Color("5a6070"), 18, Art.INK, 4)
	Art.disc(ci, c, rad + 4, Color("2a2a36"), Art.INK, 4)
	if open:
		Art.disc(ci, c, rad - 6, Color("fff2b8"), Art.CLEAR, 0)
		Art.glow(ci, c, rad * 1.6, Color(1, 0.95, 0.6, 0.5))
		Art.oval(ci, c + Vector2(rad + 20, 0), rad * 0.3, rad, col, Art.INK, 4)
		return
	Art.disc(ci, c, rad - 6, col, Art.INK, 4)
	Art.disc(ci, c, rad * 0.62, col.lightened(0.1), Art.INK, 3)
	for i in 6:
		var a := TAU * i / 6.0
		Art.line(ci, c, c + Vector2(cos(a), sin(a)) * rad * 0.5, Art.INK, 7)
		Art.line(ci, c, c + Vector2(cos(a), sin(a)) * rad * 0.5, Color("c9ced6"), 4)
	Art.disc(ci, c, rad * 0.16, Color("c9ced6"), Art.INK, 3)


## A window with a sky; night = true adds the moon and stars.
static func window(ci: CanvasItem, r: Rect2, sky_top: Color, sky_bottom: Color, night := false) -> void:
	Art.box(ci, r.grow(10), Color("8a5529"), 8, Art.INK, 4)
	Art.grad(ci, r, sky_top, sky_bottom)
	if night:
		for i in 9:
			Art.sparkle(ci, r.position + Vector2(Art.rnd(i * 3) * r.size.x, Art.rnd(i * 3 + 1) * r.size.y * 0.7), 3 + Art.rnd(i) * 3, Color(1, 1, 0.85, 0.85))
		Art.disc(ci, r.position + Vector2(r.size.x * 0.72, r.size.y * 0.3), minf(r.size.x, r.size.y) * 0.14, Color("fff3c4"), Color("e8d48a"), 2)
	ci.draw_line(Vector2(r.get_center().x, r.position.y), Vector2(r.get_center().x, r.end.y), Color("8a5529"), 8.0)
	ci.draw_line(Vector2(r.position.x, r.get_center().y), Vector2(r.end.x, r.get_center().y), Color("8a5529"), 8.0)
	ci.draw_rect(r, Art.INK, false, 3.0)
	Art.box(ci, Rect2(r.position.x - 18, r.end.y + 8, r.size.x + 36, 14), Color("a8693a"), 4, Art.INK, 3)


# --------------------------------------------------------------------- furniture

## Bookshelf full of books (colours chosen by seed_n).
static func shelf(ci: CanvasItem, r: Rect2, col := Color("8a5529"), seed_n := 1, rows := 3) -> void:
	Art.box(ci, r, col, 8, Art.INK, 3)
	var inner := r.grow(-12)
	ci.draw_rect(inner, col.darkened(0.4))
	var palette := [Color("4d8fe8"), Color("ef5b5b"), Color("ffc93c"), Color("5cc46b"), Color("8a6fd6"), Color("ff9f43"), Color("3fb6b2")]
	var row_h := inner.size.y / rows
	for row in rows:
		var floor_y := inner.position.y + (row + 1) * row_h - 8
		var x := inner.position.x + 6
		var i := 0
		while true:
			var k := seed_n * 53 + row * 17 + i * 5
			var bw := 16.0 + Art.rnd(k) * 14.0
			if x + bw > inner.end.x - 6:
				break
			var bh := (row_h - 16) * (0.62 + Art.rnd(k + 1) * 0.3)
			var bc: Color = palette[int(Art.rnd(k + 2) * palette.size()) % palette.size()]
			Art.box(ci, Rect2(x, floor_y - bh, bw, bh), bc, 3, Art.INK, 2)
			ci.draw_rect(Rect2(x + 3, floor_y - bh * 0.8, bw - 6, 5), bc.lightened(0.4))
			x += bw + 3
			i += 1
		Art.box(ci, Rect2(inner.position.x - 2, floor_y, inner.size.x + 4, 9), col.lightened(0.1), 3, Art.INK, 2)


## Table: a thick top along r's top edge and two legs down to r's bottom.
static func table(ci: CanvasItem, r: Rect2, col := Color("a8693a")) -> void:
	Art.shadow(ci, Vector2(r.get_center().x, r.end.y + 2), r.size.x * 0.5, 10)
	for x in [r.position.x + 16, r.end.x - 36]:
		Art.box(ci, Rect2(x, r.position.y + 20, 20, r.size.y - 20), col.darkened(0.25), 4, Art.INK, 3)
	Art.box(ci, Rect2(r.position.x, r.position.y, r.size.x, 26), col, 8, Art.INK, 3)


## Two-door cupboard; open shows the dark inside (draw what is inside on top yourself).
static func cabinet(ci: CanvasItem, r: Rect2, col: Color, open: bool) -> void:
	Art.shadow(ci, Vector2(r.get_center().x, r.end.y + 2), r.size.x * 0.55, 10)
	Art.box(ci, r, col, 8, Art.INK, 3)
	var inner := r.grow(-10)
	if open:
		Art.box(ci, inner, col.darkened(0.55), 4, Art.INK, 2)
		ci.draw_line(Vector2(inner.position.x, inner.get_center().y), Vector2(inner.end.x, inner.get_center().y), col.darkened(0.2), 5.0)
		Art.poly(ci, PackedVector2Array([inner.position, inner.position + Vector2(-inner.size.x * 0.3, 14), Vector2(inner.position.x - inner.size.x * 0.3, inner.end.y - 14), Vector2(inner.position.x, inner.end.y)]), col.lightened(0.08), Art.INK, 3)
		Art.poly(ci, PackedVector2Array([Vector2(inner.end.x, inner.position.y), Vector2(inner.end.x + inner.size.x * 0.3, inner.position.y + 14), Vector2(inner.end.x + inner.size.x * 0.3, inner.end.y - 14), inner.end]), col.lightened(0.08), Art.INK, 3)
		return
	var half := inner.size.x * 0.5
	for k in 2:
		var d := Rect2(inner.position.x + k * half, inner.position.y, half, inner.size.y)
		Art.box(ci, d.grow(-2), col.lightened(0.06), 6, col.darkened(0.3), 2)
		Art.box(ci, d.grow(-12), col, 6, col.darkened(0.2), 2)
	Art.disc(ci, Vector2(inner.get_center().x - 10, inner.get_center().y), 6, Art.GOLD, Art.INK, 2)
	Art.disc(ci, Vector2(inner.get_center().x + 10, inner.get_center().y), 6, Art.GOLD, Art.INK, 2)


## Treasure chest; when open the lid stands up behind it.
static func chest(ci: CanvasItem, r: Rect2, col: Color, open: bool) -> void:
	Art.shadow(ci, Vector2(r.get_center().x, r.end.y + 2), r.size.x * 0.55, 10)
	var body := Rect2(r.position.x, r.position.y + r.size.y * 0.38, r.size.x, r.size.y * 0.62)
	if open:
		var lid := Rect2(r.position.x + 6, r.position.y - r.size.y * 0.1, r.size.x - 12, r.size.y * 0.48)
		Art.box(ci, lid, col.darkened(0.15), 14, Art.INK, 3)
		Art.box(ci, Rect2(body.position.x + 8, body.position.y - 8, body.size.x - 16, 22), Color("2a1b12"), 6, Art.INK, 3)
	else:
		Art.box(ci, Rect2(r.position.x, r.position.y + r.size.y * 0.08, r.size.x, r.size.y * 0.42), col.lightened(0.05), 18, Art.INK, 3)
	Art.box(ci, body, col, 8, Art.INK, 3)
	for x in [body.position.x + body.size.x * 0.2, body.end.x - body.size.x * 0.2 - 12]:
		ci.draw_rect(Rect2(x, (r.position.y + r.size.y * 0.08) if not open else body.position.y, 12, body.end.y - ((r.position.y + r.size.y * 0.08) if not open else body.position.y)), Color("c9a25f"))
	if not open:
		Art.box(ci, Rect2(body.get_center().x - 16, body.position.y - 12, 32, 34), Art.GOLD, 6, Art.INK, 3)
		Art.disc(ci, Vector2(body.get_center().x, body.position.y + 2), 4, Art.INK, Art.CLEAR, 0)


## Metal safe with a round dial; open shows the door swung to the right.
static func safe(ci: CanvasItem, r: Rect2, open: bool, col := Color("7d8796")) -> void:
	Art.shadow(ci, Vector2(r.get_center().x, r.end.y + 2), r.size.x * 0.55, 10)
	Art.box(ci, r, col, 12, Art.INK, 4)
	var inner := r.grow(-14)
	if open:
		Art.box(ci, inner, Color("2b2d38"), 6, Art.INK, 3)
		Art.poly(ci, PackedVector2Array([Vector2(inner.end.x, inner.position.y), Vector2(inner.end.x + inner.size.x * 0.4, inner.position.y + 12),
			Vector2(inner.end.x + inner.size.x * 0.4, inner.end.y - 12), inner.end]), col.lightened(0.12), Art.INK, 3)
		return
	Art.box(ci, inner, col.lightened(0.08), 8, Art.INK, 3)
	var c := inner.get_center()
	var rad := minf(inner.size.x, inner.size.y) * 0.24
	Art.disc(ci, c, rad, Color("c9ced6"), Art.INK, 3)
	for i in 12:
		var a := TAU * i / 12.0
		Art.line(ci, c + Vector2(cos(a), sin(a)) * rad * 0.7, c + Vector2(cos(a), sin(a)) * rad * 0.92, Art.INK, 2)
	Art.disc(ci, c, rad * 0.3, Color("5a6070"), Art.INK, 2)
	Art.box(ci, Rect2(inner.end.x - 20, c.y - 22, 10, 44), Color("c9ced6"), 4, Art.INK, 2)


static func crate(ci: CanvasItem, r: Rect2, col := Color("c58f4f")) -> void:
	Art.shadow(ci, Vector2(r.get_center().x, r.end.y + 2), r.size.x * 0.55, 8)
	Art.box(ci, r, col, 4, Art.INK, 3)
	var inner := r.grow(-10)
	ci.draw_rect(inner, col.lightened(0.06))
	ci.draw_rect(inner, col.darkened(0.3), false, 3.0)
	Art.line(ci, inner.position, inner.end, col.darkened(0.3), 6)
	for k in 3:
		ci.draw_line(Vector2(inner.position.x, inner.position.y + inner.size.y * (k + 1) / 4.0), Vector2(inner.end.x, inner.position.y + inner.size.y * (k + 1) / 4.0), col.darkened(0.15), 2.0)


static func barrel(ci: CanvasItem, r: Rect2, col := Color("a8693a")) -> void:
	Art.shadow(ci, Vector2(r.get_center().x, r.end.y + 2), r.size.x * 0.55, 8)
	var pts := PackedVector2Array()
	for i in 13:
		var y := r.position.y + r.size.y * i / 12.0
		pts.append(Vector2(r.position.x + r.size.x * 0.08 * (1.0 - sin(PI * i / 12.0)), y))
	for i in 13:
		var y2 := r.end.y - r.size.y * i / 12.0
		pts.append(Vector2(r.end.x - r.size.x * 0.08 * (1.0 - sin(PI * (12 - i) / 12.0)), y2))
	Art.poly(ci, pts, col, Art.INK, 3)
	for k in 5:
		var x := r.position.x + r.size.x * (k + 1) / 6.0
		ci.draw_line(Vector2(x, r.position.y + 4), Vector2(x, r.end.y - 4), col.darkened(0.2), 2.0)
	for fy in [0.2, 0.8]:
		Art.box(ci, Rect2(r.position.x + 2, r.position.y + r.size.y * fy - 6, r.size.x - 4, 12), Color("6b6f7a"), 3, Art.INK, 2)
	Art.oval(ci, Vector2(r.get_center().x, r.position.y + 4), r.size.x * 0.42, 8, col.darkened(0.3), Art.INK, 2)


## Picture frame; content(ci, inner_rect) paints the picture.
static func frame(ci: CanvasItem, r: Rect2, col: Color, content := Callable()) -> void:
	Art.box(ci, r, col, 8, Art.INK, 3)
	var inner := r.grow(-maxf(8.0, r.size.x * 0.06))
	ci.draw_rect(inner, Color("f6efe0"))
	if content.is_valid():
		content.call(ci, inner)
	ci.draw_rect(inner, Art.INK, false, 2.0)


## A sheet of paper with a few written lines, rotated by rot (radians) around c.
static func paper(ci: CanvasItem, c: Vector2, size: Vector2, rot := 0.0, col := Art.WHITE) -> void:
	ci.draw_set_transform(c, rot, Vector2.ONE)
	Art.box(ci, Rect2(-size * 0.5, size), col, 4, Art.INK, 2.5)
	var lines := int(maxf(1.0, (size.y - 16) / 11.0))
	for k in lines:
		var y := -size.y * 0.5 + 12 + k * 11
		Art.line(ci, Vector2(-size.x * 0.5 + 10, y), Vector2(size.x * 0.5 - 10 - (k % 3) * 10, y), Color("9aa3b5"), 2.5)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A pinned poster or notice board with a heading.
static func poster(ci: CanvasItem, r: Rect2, col: Color, heading := "", text_col := Art.INK) -> void:
	Art.box(ci, r, col, 6, Art.INK, 3, 4)
	if heading != "":
		Art.ctext(ci, Vector2(r.get_center().x, r.position.y + 24), heading, 22 if r.size.x < 150 else 26, text_col)
	var top := r.position.y + (46.0 if heading != "" else 16.0)
	var k := 0
	while top + k * 14 < r.end.y - 12:
		Art.line(ci, Vector2(r.position.x + 14, top + k * 14), Vector2(r.end.x - 14 - (k % 3) * 12, top + k * 14), Color(text_col, 0.35), 3)
		k += 1
	Art.disc(ci, Vector2(r.get_center().x, r.position.y + 6), 6, Art.RED, Art.INK, 2)


## Chalkboard; returns the writing area.
static func chalkboard(ci: CanvasItem, r: Rect2) -> Rect2:
	Art.box(ci, r, Color("8a5529"), 8, Art.INK, 3)
	var inner := r.grow(-10)
	ci.draw_rect(inner, Color("2f4a3c"))
	Art.box(ci, Rect2(r.position.x + 20, r.end.y - 4, r.size.x - 40, 10), Color("a8693a"), 3, Art.INK, 2)
	Art.box(ci, Rect2(r.position.x + 40, r.end.y - 12, 26, 8), Art.WHITE, 2)
	return inner


## Monitor or glowing screen; returns the screen area to draw on.
static func screen(ci: CanvasItem, r: Rect2, on: bool, glow := Color("7cf2c8")) -> Rect2:
	Art.box(ci, r, Color("4a5060"), 12, Art.INK, 3)
	var inner := r.grow(-12)
	Art.box(ci, inner, Color("13202a") if on else Color("1a1c24"), 6, Art.INK, 2)
	if on:
		Art.glow(ci, inner.get_center(), inner.size.x * 0.7, Color(glow, 0.25))
		for k in 3:
			ci.draw_line(inner.position + Vector2(6, 8 + k * inner.size.y / 3.0), inner.position + Vector2(inner.size.x - 6, 8 + k * inner.size.y / 3.0), Color(glow, 0.08), 3.0)
	return inner


## Decorative control panel with lamps and knobs; lit = which lamps glow.
static func control_panel(ci: CanvasItem, r: Rect2, col: Color, lit := 0, t := 0.0) -> void:
	Art.box(ci, r, col, 10, Art.INK, 3)
	var cols := [Art.RED, Art.GOLD, Art.GREEN, Art.BLUE]
	for i in 4:
		var c := Vector2(r.position.x + r.size.x * (i + 1) / 5.0, r.position.y + 22)
		var on := i < lit or (lit < 0 and int(t * 3.0 + i) % 2 == 0)
		if on:
			Art.glow(ci, c, 20, Color(cols[i], 0.6))
		Art.disc(ci, c, 8, cols[i] if on else Color(cols[i], 0.35).darkened(0.4), Art.INK, 2)
	for i in 3:
		var kc := Vector2(r.position.x + r.size.x * (i + 1) / 4.0, r.end.y - 26)
		Art.disc(ci, kc, 12, Color("c9ced6"), Art.INK, 3)
		Art.line(ci, kc, kc + Vector2(cos(i * 1.7), sin(i * 1.7)) * 9, Art.INK, 3)


# --------------------------------------------------------------- small objects

static func lamp(ci: CanvasItem, base: Vector2, s := 1.0, on := true, col := Color("ffb347")) -> void:
	if on:
		Art.glow(ci, base + Vector2(0, -70) * s, 120 * s, Color(1, 0.9, 0.5, 0.45))
	Art.box(ci, Rect2(base + Vector2(-22, -14) * s, Vector2(44, 14) * s), Color("5a6578"), 6 * s, Art.INK, 3)
	Art.line(ci, base + Vector2(0, -14) * s, base + Vector2(0, -56) * s, Art.INK, 6 * s)
	Art.poly(ci, PackedVector2Array([base + Vector2(-28, -50) * s, base + Vector2(28, -50) * s, base + Vector2(16, -94) * s, base + Vector2(-16, -94) * s]),
		col if on else col.darkened(0.4), Art.INK, 3)


static func candle(ci: CanvasItem, base: Vector2, s := 1.0, t := 0.0, lit := true) -> void:
	Art.box(ci, Rect2(base + Vector2(-9, -44) * s, Vector2(18, 44) * s), Color("fff4dc"), 4 * s, Art.INK, 2.5)
	Art.line(ci, base + Vector2(0, -44) * s, base + Vector2(0, -52) * s, Art.INK, 2)
	if lit:
		var f := 1.0 + sin(t * 9.0 + base.x) * 0.12
		Art.glow(ci, base + Vector2(0, -60) * s, 46 * s, Color(1, 0.8, 0.4, 0.5))
		Art.oval(ci, base + Vector2(0, -62) * s, 6 * s, 11 * s * f, Art.GOLD, Art.ORANGE, 2)


static func plant(ci: CanvasItem, base: Vector2, s := 1.0, leaf := Color("4fae5f"), pot := Color("d9773e")) -> void:
	Art.shadow(ci, base + Vector2(0, 4) * s, 46 * s, 8 * s)
	for spec in [[-30, -84, -0.5], [28, -92, 0.45], [-6, -118, -0.08], [-42, -42, -0.9], [42, -46, 0.9]]:
		ci.draw_set_transform(base + Vector2(spec[0], spec[1] + 20) * s, spec[2], Vector2.ONE * s)
		Art.oval(ci, Vector2.ZERO, 18, 38, leaf, Art.INK, 3)
		Art.line(ci, Vector2(0, -28), Vector2(0, 32), leaf.darkened(0.3), 2.5)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	Art.poly(ci, PackedVector2Array([base + Vector2(-34, -56) * s, base + Vector2(34, -56) * s, base + Vector2(26, 0) * s, base + Vector2(-26, 0) * s]), pot, Art.INK, 3)
	Art.box(ci, Rect2(base + Vector2(-40, -66) * s, Vector2(80, 16) * s), pot.lightened(0.12), 6 * s, Art.INK, 3)


static func rug(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color, trim := Color("f5c26b")) -> void:
	Art.oval(ci, c, rx, ry, col, Art.INK, 3)
	Art.oval(ci, c, rx * 0.84, ry * 0.76, col.lightened(0.12), trim, 4)
	Art.oval(ci, c, rx * 0.5, ry * 0.4, col, trim, 3)


static func pedestal(ci: CanvasItem, r: Rect2, col := Color("d8d0c0")) -> void:
	Art.shadow(ci, Vector2(r.get_center().x, r.end.y + 2), r.size.x * 0.6, 8)
	Art.box(ci, Rect2(r.position.x - 8, r.position.y, r.size.x + 16, 18), col.lightened(0.08), 4, Art.INK, 3)
	Art.box(ci, Rect2(r.position.x + 6, r.position.y + 16, r.size.x - 12, r.size.y - 32), col, 2, Art.INK, 3)
	Art.box(ci, Rect2(r.position.x - 8, r.end.y - 18, r.size.x + 16, 18), col.darkened(0.08), 4, Art.INK, 3)


## A stone or bronze bust on top of base.
static func bust(ci: CanvasItem, base: Vector2, s := 1.0, col := Color("d8d0c0")) -> void:
	Art.poly(ci, PackedVector2Array([base + Vector2(-46, 0) * s, base + Vector2(-38, -34) * s, base + Vector2(38, -34) * s, base + Vector2(46, 0) * s]), col.darkened(0.08), Art.INK, 3)
	Art.box(ci, Rect2(base + Vector2(-12, -50) * s, Vector2(24, 20) * s), col, 4, Art.INK, 3)
	Art.oval(ci, base + Vector2(0, -78) * s, 28 * s, 34 * s, col, Art.INK, 3)
	Art.arc(ci, base + Vector2(-10, -82) * s, 5 * s, PI + 0.3, TAU - 0.3, Art.INK, 2.5)
	Art.arc(ci, base + Vector2(10, -82) * s, 5 * s, PI + 0.3, TAU - 0.3, Art.INK, 2.5)
	Art.arc(ci, base + Vector2(0, -64) * s, 8 * s, 0.4, PI - 0.4, Art.INK, 2.5)


## Small box closed with a padlock.
static func lockbox(ci: CanvasItem, r: Rect2, col: Color, open: bool) -> void:
	Art.shadow(ci, Vector2(r.get_center().x, r.end.y + 2), r.size.x * 0.55, 6)
	if open:
		Art.box(ci, Rect2(r.position.x + 4, r.position.y - r.size.y * 0.25, r.size.x - 8, r.size.y * 0.4), col.darkened(0.15), 8, Art.INK, 3)
		Art.box(ci, Rect2(r.position.x, r.position.y + r.size.y * 0.25, r.size.x, r.size.y * 0.75), col, 6, Art.INK, 3)
		Art.box(ci, Rect2(r.position.x + 8, r.position.y + r.size.y * 0.25 - 6, r.size.x - 16, 14), Color("2a1b12"), 4, Art.INK, 2)
		return
	Art.box(ci, r, col, 8, Art.INK, 3)
	ci.draw_line(Vector2(r.position.x + 4, r.position.y + r.size.y * 0.32), Vector2(r.end.x - 4, r.position.y + r.size.y * 0.32), col.darkened(0.3), 3.0)
	Art.padlock(ci, Vector2(r.get_center().x, r.position.y + r.size.y * 0.55), minf(r.size.x, r.size.y) / 110.0)


## A thick pipe along a polyline.
static func pipe(ci: CanvasItem, pts: PackedVector2Array, w := 18.0, col := Color("9aa3b5")) -> void:
	ci.draw_polyline(pts, Art.INK, w + 6, true)
	ci.draw_polyline(pts, col, w, true)
	ci.draw_polyline(pts, col.lightened(0.3), w * 0.25, true)
	for p in pts:
		Art.disc(ci, p, w * 0.7, col.darkened(0.12), Art.INK, 3)


## Round gauge; value 0..1 sweeps the needle from left to right.
static func gauge(ci: CanvasItem, c: Vector2, rad: float, value: float) -> void:
	Art.disc(ci, c, rad, Art.WHITE, Art.INK, 3)
	Art.arc(ci, c, rad * 0.78, PI * 0.8, PI * 1.6, Art.GREEN, 5)
	Art.arc(ci, c, rad * 0.78, PI * 1.6, PI * 2.2, Art.RED, 5)
	var a := PI * 0.8 + PI * 1.4 * clampf(value, 0.0, 1.0)
	Art.line(ci, c, c + Vector2(cos(a), sin(a)) * rad * 0.72, Art.INK, 3)
	Art.disc(ci, c, 4, Art.INK, Art.CLEAR, 0)


static func lever(ci: CanvasItem, base: Vector2, up: bool, s := 1.0) -> void:
	Art.box(ci, Rect2(base + Vector2(-22, -10) * s, Vector2(44, 20) * s), Color("5a6070"), 6, Art.INK, 3)
	var tip := base + (Vector2(-16, -46) if up else Vector2(16, -46)) * s
	Art.line(ci, base, tip, Art.INK, 9 * s)
	Art.line(ci, base, tip, Color("c9ced6"), 5 * s)
	Art.disc(ci, tip, 10 * s, Art.RED, Art.INK, 3)


static func bulb(ci: CanvasItem, c: Vector2, rad: float, on: bool, col := Art.GOLD) -> void:
	if on:
		Art.glow(ci, c, rad * 3.0, Color(col, 0.55))
	Art.disc(ci, c, rad, col if on else Color("55515f"), Art.INK, 3)
	if on:
		Art.disc(ci, c + Vector2(-rad, -rad) * 0.35, rad * 0.25, Color(1, 1, 1, 0.8), Art.CLEAR, 0)


static func vase(ci: CanvasItem, base: Vector2, s := 1.0, col := Color("4d8fe8")) -> void:
	Art.shadow(ci, base + Vector2(0, 2), 30 * s, 6 * s)
	var pts := PackedVector2Array()
	for i in 13:
		var y := -i * 7.0 * s
		var w := (18.0 + sin(i / 12.0 * PI * 1.3) * 16.0) * s
		pts.append(base + Vector2(-w, y))
	for i in range(12, -1, -1):
		var y2 := -i * 7.0 * s
		var w2 := (18.0 + sin(i / 12.0 * PI * 1.3) * 16.0) * s
		pts.append(base + Vector2(w2, y2))
	Art.poly(ci, pts, col, Art.INK, 3)
	Art.line(ci, base + Vector2(-26, -40) * s, base + Vector2(26, -40) * s, col.lightened(0.35), 4 * s)


## Hanging banner with a short text.
static func banner(ci: CanvasItem, r: Rect2, col: Color, text := "", text_col := Art.CREAM) -> void:
	Art.line(ci, Vector2(r.position.x - 10, r.position.y), Vector2(r.end.x + 10, r.position.y), Color("6b4526"), 6)
	Art.poly(ci, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.get_center().x, r.end.y - r.size.x * 0.25), Vector2(r.position.x, r.end.y)]), col, Art.INK, 3)
	if text != "":
		Art.para(ci, Rect2(r.position.x + 6, r.position.y + 10, r.size.x - 12, r.size.y * 0.6), text, int(minf(28.0, r.size.x * 0.4)), text_col, Art.C)


## Animated twinkle that marks something not yet looked at (t = room time).
static func glint(ci: CanvasItem, p: Vector2, t: float) -> void:
	Art.sparkle(ci, p + Vector2(0, sin(t * 4.0) * 2.0), 10 + sin(t * 4.0) * 2.0, Color(1, 1, 1, 0.95))
