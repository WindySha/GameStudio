extends "res://scripts/puzzle_base.gd"
## Mirrors: a sunbeam enters a chamber (seen from above). Tapping a mirror flips it between
## "/" and "\"; the beam is redrawn at once. Solved when the beam reaches the crystal.
## actions: ["flip", mirror index]

const COLS := 7
const ROWS := 5
const CELL := 78.0
## Mirror cells (column, row). The first five are on the solution path, the rest are decoys.
const MIRRORS := [Vector2i(1, 3), Vector2i(2, 3), Vector2i(2, 0), Vector2i(5, 0), Vector2i(5, 2),
	Vector2i(0, 3), Vector2i(4, 2), Vector2i(2, 4), Vector2i(6, 4)]
## Starting orientation of each mirror: 0 is "/", 1 is "\".
const START := [0, 1, 1, 0, 0, 0, 1, 0, 1]
const PILLARS := [Vector2i(3, 2), Vector2i(4, 3)]
const SOURCE := Vector2i(1, 0)          # the first cell the beam enters...
const SOURCE_DIR := Vector2i(0, 1)      # ...travelling this way (down from the top wall)
const TARGET := Vector2i(6, 2)          # the beam must leave the grid from this cell...
const TARGET_DIR := Vector2i(1, 0)      # ...travelling this way, into the crystal

var orient: Array = []


func setup() -> void:
	title = params.get("title", "镜子与阳光")
	help = params.get("help", "点一下镜子，它就会转个方向。让阳光一路反射，照到蓝水晶上！")
	size_px = Vector2(900, 566)
	can_reset = true
	reset()


func reset() -> void:
	orient = START.duplicate()


func auto_steps() -> Array:
	var steps: Array = []
	for m in plan():
		steps.append(["flip", m])
	return steps


func act(action: Variant) -> void:
	var i: int = action[1]
	orient[i] = 1 - int(orient[i])
	Audio.sfx("switch", 1.0 + 0.06 * (i % 4))
	var result: Dictionary = trace(orient)
	if result.hit:
		finish()


## Follows the beam through the chamber for one mirror setting. Returns
## {"hit": reached the crystal, "cells": cells crossed, "touched": mirror indexes in order,
##  "points": corner points of the beam in cell units}.
static func trace(o: Array) -> Dictionary:
	var pos := SOURCE
	var dir := SOURCE_DIR
	var cells: Array = []
	var touched: Array = []
	var half := Vector2(0.5, 0.5)
	var points := PackedVector2Array([Vector2(pos) + half - Vector2(dir) * 0.5])
	var hit := false
	for _i in 200:
		if pos.x < 0 or pos.y < 0 or pos.x >= COLS or pos.y >= ROWS:
			var last := pos - dir
			hit = last == TARGET and dir == TARGET_DIR
			points.append(Vector2(last) + half + Vector2(dir) * 0.5)
			break
		if PILLARS.has(pos):
			points.append(Vector2(pos) + half - Vector2(dir) * 0.36)
			break
		cells.append(pos)
		var m := MIRRORS.find(pos)
		if m >= 0:
			touched.append(m)
			points.append(Vector2(pos) + half)
			dir = Vector2i(-dir.y, -dir.x) if int(o[m]) == 0 else Vector2i(dir.y, dir.x)
		pos += dir
	return {"hit": hit, "cells": cells, "touched": touched, "points": points}


## Every mirror setting that lights the crystal (brute force).
static func all_solutions() -> Array:
	var found: Array = []
	var n := MIRRORS.size()
	for bits in 1 << n:
		var o: Array = []
		for i in n:
			o.append((bits >> i) & 1)
		var result: Dictionary = trace(o)
		if result.hit:
			found.append(o)
	return found


## Mirrors to flip, in the order the beam meets them, to solve from the start position.
static func plan() -> Array:
	var flips: Array = []
	var found := all_solutions()
	if found.is_empty():
		return flips
	var goal: Array = found[0]
	var result: Dictionary = trace(goal)
	for m in result.touched:
		if int(START[m]) != int(goal[m]):
			flips.append(m)
	return flips


func _cell_center(cell: Vector2i, origin: Vector2) -> Vector2:
	return origin + (Vector2(cell) + Vector2(0.5, 0.5)) * CELL


func paint(ci: Control) -> void:
	var g := Vector2((size_px.x - COLS * CELL) * 0.5, 138)
	var grid := Rect2(g, Vector2(COLS, ROWS) * CELL)
	var result: Dictionary = trace(orient)
	var lit: bool = result.hit
	var touched: Array = result.touched
	# stone walls and sandy floor
	Art.box(ci, grid.grow(22), Color("9c7b4a"), 14, Art.INK, 4)
	ci.draw_rect(grid, Color("ecd29a"))
	for y in ROWS:
		for x in COLS:
			if (x + y) % 2 == 0:
				ci.draw_rect(Rect2(g + Vector2(x, y) * CELL, Vector2(CELL, CELL)), Color("e2c283"))
	ci.draw_rect(grid, Art.INK, false, 3.0)
	# the hole where the sun shines in
	var sun := Vector2(g.x + (SOURCE.x + 0.5) * CELL, g.y - 12)
	ci.draw_rect(Rect2(sun.x - 27, g.y - 21, 54, 21), Color("fff3a8"))
	Art.glow(ci, sun, 46, Color(1, 0.95, 0.5, 0.8))
	Art.arrow(ci, Vector2(118, 150), Vector2(sun.x - 36, g.y - 12), Color("b98a2e"), 5, 15)
	_sun(ci, Vector2(70, 152), 26)
	Art.para(ci, Rect2(8, 190, 148, 110), "阳光从这里\n照进来", 24, Color("7a5a1e"), Art.C)
	# the crystal in the right wall
	var crystal := Vector2(grid.end.x + 40, g.y + (TARGET.y + 0.5) * CELL)
	ci.draw_rect(Rect2(grid.end.x, crystal.y - 24, 21, 48), Color("fff3a8") if lit else Color("6f5632"))
	if lit:
		Art.glow(ci, crystal, 90 + sin(t * 5.0) * 6.0, Color(0.6, 0.9, 1.0, 0.9))
	_crystal(ci, crystal, 30, lit)
	Art.para(ci, Rect2(crystal.x - 30, crystal.y + 50, 150, 80), "照到蓝水晶", 24, Color("2f6f9a"), Art.L)
	# pillars
	for cell in PILLARS:
		var pc := _cell_center(cell, g)
		Art.shadow(ci, pc + Vector2(4, 8), 32, 26, 0.2)
		Art.disc(ci, pc, 31, Color("a99a82"), Art.INK, 3)
		Art.disc(ci, pc, 21, Color("c9bca4"), Color("8c7d66"), 2.5)
		Art.disc(ci, pc + Vector2(-5, -6), 6, Color(1, 1, 1, 0.35), Art.CLEAR, 0)
	# the beam (under the mirrors so they stay readable)
	var raw: PackedVector2Array = result.points
	var pts := PackedVector2Array([Vector2(sun.x, g.y - 21)])
	for p in raw:
		pts.append(g + p * CELL)
	if lit:
		pts.append(crystal)
	for pass_spec in [[18.0, Color(1, 0.88, 0.35, 0.25)], [10.0, Color(1, 0.92, 0.45, 0.6)], [4.0, Color(1, 1, 0.88, 1)]]:
		ci.draw_polyline(pts, pass_spec[1], pass_spec[0], true)
	if not lit:
		var tip := pts[pts.size() - 1]
		Art.glow(ci, tip, 26, Color(1, 0.95, 0.6, 0.9))
		Art.disc(ci, tip, 6, Color(1, 1, 0.85), Art.CLEAR, 0)
	# mirrors
	for i in MIRRORS.size():
		var cell: Vector2i = MIRRORS[i]
		var c := _cell_center(cell, g)
		var active := touched.has(i)
		Art.shadow(ci, c + Vector2(3, 6), 28, 22, 0.18)
		Art.disc(ci, c, 27, Color("d8c7a2") if not active else Color("fff0b8"), Art.INK, 3)
		var d := Vector2(25, -25) if int(orient[i]) == 0 else Vector2(25, 25)
		Art.line(ci, c - d, c + d, Art.INK, 15)
		Art.line(ci, c - d * 0.92, c + d * 0.92, Color("d58a2a"), 9)
		Art.line(ci, c - d * 0.8, c + d * 0.8, Color("bfe9ff") if not active else Color("ffffff"), 4)
		zone(Rect2(g + Vector2(cell) * CELL, Vector2(CELL, CELL)), ["flip", i])


func _sun(ci: CanvasItem, c: Vector2, r: float) -> void:
	for i in 8:
		var a := TAU * i / 8.0
		var d := Vector2(cos(a), sin(a))
		var n := Vector2(-d.y, d.x)
		Art.tri(ci, c + d * r * 0.66 + n * r * 0.2, c + d * r * 0.66 - n * r * 0.2, c + d * r * 1.08, Art.ORANGE, Art.INK, 2.5)
	Art.disc(ci, c, r * 0.6, Art.GOLD, Art.INK, 3)


func _crystal(ci: CanvasItem, c: Vector2, r: float, lit: bool) -> void:
	var body := Color("7fd4ff") if lit else Color("4d8fe8")
	var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.72, -r * 0.35), c + Vector2(r * 0.72, r * 0.35),
		c + Vector2(0, r), c + Vector2(-r * 0.72, r * 0.35), c + Vector2(-r * 0.72, -r * 0.35)])
	Art.poly(ci, pts, body, Art.INK, 3)
	Art.poly(ci, PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.72, -r * 0.35), c + Vector2(0, 0), c + Vector2(-r * 0.72, -r * 0.35)]),
		body.lightened(0.4), Art.INK, 2)
	Art.line(ci, c, c + Vector2(0, r), Art.INK, 2)
	if lit:
		Art.sparkle(ci, c + Vector2(r * 0.9, -r * 0.9), 12, Color(1, 1, 1, 0.95))
		Art.sparkle(ci, c + Vector2(-r * 0.8, r * 0.7), 8, Color(1, 1, 1, 0.9))


## Rule check by brute force over every mirror setting.
static func selftest() -> Array:
	var errors: Array = []
	var n := MIRRORS.size()
	if START.size() != n:
		errors.append("mirrors: START has the wrong length")
		return errors
	for i in n:
		var cell: Vector2i = MIRRORS[i]
		if cell.x < 0 or cell.y < 0 or cell.x >= COLS or cell.y >= ROWS:
			errors.append("mirrors: mirror %d is outside the grid" % i)
		if PILLARS.has(cell) or MIRRORS.find(cell) != i:
			errors.append("mirrors: mirror %d shares its cell with something else" % i)
	var found := all_solutions()
	if found.is_empty():
		errors.append("mirrors: no mirror setting reaches the crystal")
		return errors
	var first: Array = found[0]
	var ref: Dictionary = trace(first)
	var touched: Array = ref.touched
	if touched.size() < 4:
		errors.append("mirrors: the solution uses only %d mirrors (needs 4 or more)" % touched.size())
	if touched.size() >= n:
		errors.append("mirrors: there is no decoy mirror")
	for o in found:
		var other: Dictionary = trace(o)
		if other.cells != ref.cells:
			errors.append("mirrors: two different beam paths reach the crystal")
			break
		for m in touched:
			if int(o[m]) != int(first[m]):
				errors.append("mirrors: solutions disagree about mirror %d" % m)
	var begin: Dictionary = trace(START)
	if begin.hit:
		errors.append("mirrors: the start position is already solved")
	var flips := plan()
	if flips.size() < 4:
		errors.append("mirrors: only %d flips are needed from the start (wanted 4 or more)" % flips.size())
	var o2: Array = START.duplicate()
	for k in flips.size():
		var before: Dictionary = trace(o2)
		if before.hit:
			errors.append("mirrors: solved before the last scripted flip")
		var m2: int = flips[k]
		o2[m2] = 1 - int(o2[m2])
	var after: Dictionary = trace(o2)
	if not after.hit:
		errors.append("mirrors: the scripted flips do not light the crystal")
	return errors
