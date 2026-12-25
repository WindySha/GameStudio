extends RefCounted
## One player's field: the board, the bubbles waiting in the launcher, the shot that is
## in the air, the bubbles sent over by the other side and the slow supply of new rows.
## Pure logic, moved forward by advance(seconds). Everything that happened is written
## to `events`, which the picture on the screen plays back; it never decides anything.

const Board = preload("res://scripts/sim/board.gd")

enum { READY, FLYING, SETTLING, OVER, CLEARED }

## Board units per second of a shot.
const SHOT_SPEED := 26.0
## How long incoming bubbles are announced before they arrive.
const WARN_TIME := 3.0
## One shot that removes more than this many bubbles sends the rest to the other side.
const SEND_OVER := 4
const SEND_MAX := 6
## After landing the launcher rests this long, plus a little for every popped bubble.
const SETTLE_BASE := 0.16
const SETTLE_PER_POP := 0.035
const SETTLE_MAX := 0.55

var board: Board
## "adventure" (no end, a helper tidies up) or "battle".
var battle := false
var palette: Array[int] = []
## A bubble in this row or below means: battle over / time for the helper.
var limit_row := 11
var seed_value := 1
## The first bubbles of the launcher, when a level wants to choose them.
var gives: Array[int] = []

var phase := READY
var timer := 0.0
var cur := 0
var nxt := 0
var shots := 0
var draws := 0
var flight := {}

## Bubbles on their way to us: [{"n": 3, "t": 2.1}, ...], oldest first.
var incoming: Array[Dictionary] = []
## Bubbles we have earned for the other side; the battle carries them over.
var outbox := 0
var shots_since_row := 0
## A new row comes after this many shots (0 = never).
var shots_per_row := 0
var rows_pushed := 0
var pending_rows := 0

var events: Array[Dictionary] = []
## Numbers for the result screen and the tests.
var stats := {"popped": 0, "dropped": 0, "sent": 0, "cancelled": 0, "received": 0, "best": 0, "bank_pops": 0, "helper": 0}
var _rng := RandomNumberGenerator.new()


func setup(config: Dictionary) -> void:
	battle = config.get("battle", false)
	limit_row = config.get("limit_row", 11)
	seed_value = config.get("seed", 1)
	palette.assign(config.get("palette", [0, 1, 2]))
	gives.assign(config.get("gives", []))
	shots_per_row = config.get("shots_per_row", 0)
	board = Board.new()
	board.setup(config.get("cols", 8), limit_row + 3, limit_row + config.get("launcher_gap", 1.6))
	var layout: Array = config.get("layout", [])
	for r in layout.size():
		var line: Array = layout[r]
		for c in mini(line.size(), board.row_len(r)):
			if int(line[c]) >= 0:
				board.set_cell(Vector2i(c, r), int(line[c]))
	_rng.seed = hash([seed_value, 77])
	cur = _draw()
	nxt = _draw()


# ------------------------------------------------------------------ what the player does

func can_fire() -> bool:
	return phase == READY


## The path a shot at this angle would take, straight from the board.
func aim(angle: float) -> Dictionary:
	return board.trace(board.start, angle)


func fire(angle: float) -> bool:
	if phase != READY:
		return false
	flight = board.trace(board.start, angle)
	if flight.cell == Board.NO_CELL:
		return false
	flight["color"] = cur
	phase = FLYING
	timer = flight.length / SHOT_SPEED
	shots += 1
	events.append({"type": "fire", "trace": flight, "color": cur, "time": timer})
	# The next bubble moves into the launcher at once.
	cur = nxt
	nxt = _draw()
	return true


## Trade the bubble in the launcher for the next one.
func swap() -> bool:
	if phase != READY or cur == nxt:
		return false
	var t := cur
	cur = nxt
	nxt = t
	events.append({"type": "swap"})
	return true


## The other side sends bubbles; they arrive after the warning unless we cancel them.
func receive(n: int) -> void:
	if n <= 0 or phase == OVER:
		return
	incoming.append({"n": n, "t": WARN_TIME})
	stats.received += n
	events.append({"type": "warn", "n": n})


func incoming_total() -> int:
	var total := 0
	for batch in incoming:
		total += int(batch.n)
	return total


# ------------------------------------------------------------------ time

func advance(dt: float) -> void:
	if phase == OVER or phase == CLEARED:
		return
	for batch in incoming:
		batch.t = float(batch.t) - dt
	if phase == FLYING:
		timer -= dt
		if timer <= 0.0:
			_land()
	elif phase == SETTLING:
		timer -= dt
		if timer <= 0.0:
			phase = READY
	# Nothing may change the board while a shot is in the air: what the aim line
	# promised has to come true.
	if phase == READY or phase == SETTLING:
		_arrivals()


func _land() -> void:
	var cell: Vector2i = flight.cell
	var color: int = flight.color
	var result: Dictionary = board.place(cell, color)
	var removed: int = result.popped.size() + result.dropped.size()
	stats.popped += result.popped.size()
	stats.dropped += result.dropped.size()
	stats.best = maxi(stats.best, removed)
	if removed > 0 and int(flight.bounces) > 0:
		stats.bank_pops += 1
	var sent := 0
	var cancelled := 0
	if battle and removed > SEND_OVER:
		sent = mini(removed - SEND_OVER, SEND_MAX)
		# Our own bubbles first wipe out what is on its way to us, one for one.
		while sent > 0 and not incoming.is_empty():
			var batch: Dictionary = incoming[0]
			var take := mini(sent, int(batch.n))
			batch.n = int(batch.n) - take
			sent -= take
			cancelled += take
			if int(batch.n) <= 0:
				incoming.pop_front()
		outbox += sent
		stats.sent += sent
		stats.cancelled += cancelled
	events.append({
		"type": "land", "cell": cell, "color": color, "bounces": flight.bounces,
		"popped": result.popped, "popped_colors": result.popped_colors,
		"dropped": result.dropped, "dropped_colors": result.dropped_colors,
		"sent": sent, "cancelled": cancelled,
	})
	phase = SETTLING
	timer = minf(SETTLE_BASE + SETTLE_PER_POP * result.popped.size(), SETTLE_MAX)
	flight = {}

	if battle:
		if board.lowest_row() >= limit_row:
			_end()
			return
		shots_since_row += 1
		if shots_per_row > 0 and shots_since_row >= shots_per_row:
			shots_since_row = 0
			pending_rows += 1
		# A nearly empty board gets fresh rows right away, so there is always
		# something to aim at.
		while board.lowest_row() + pending_rows < 3:
			pending_rows += 1
	else:
		if board.count() == 0:
			phase = CLEARED
			events.append({"type": "cleared"})
			return
		if board.lowest_row() >= limit_row - 1:
			_helper()
	_refresh_launcher()


## Bubbles whose warning has run out arrive, and rows that are due come in.
func _arrivals() -> void:
	while pending_rows > 0 and phase != OVER:
		pending_rows -= 1
		var colors: Array[int] = []
		for c in board.cols:
			colors.append(palette[_pick(hash([seed_value, "row", rows_pushed, c]), palette.size())])
		rows_pushed += 1
		board.push_row(colors)
		events.append({"type": "row", "colors": colors.slice(0, board.row_len(0))})
		if board.lowest_row() >= limit_row:
			_end()
			return
	while not incoming.is_empty() and float(incoming[0].t) <= 0.0 and phase != OVER:
		var batch: Dictionary = incoming.pop_front()
		var list: Array[Dictionary] = []
		# Each one floats straight up from its own place along the bottom and sticks
		# where a shot from there would stick. Never two in one column, and the
		# emptiest columns first: a batch fills the hollows of the pile instead of
		# growing a tower under its lowest bubble.
		var slots: Array[int] = []
		for i in int(batch.n):
			if slots.is_empty():
				for c in board.cols:
					slots.append(c)
			var best: Array[int] = []
			var best_row := 1 << 20
			var traces := {}
			for slot in slots:
				var tr: Dictionary = board.trace(Vector2(slot + 0.5, board.start.y), 0.0)
				traces[slot] = tr
				var row: int = tr.cell.y if tr.cell != Board.NO_CELL else 1 << 19
				if row < best_row:
					best_row = row
					best = [slot]
				elif row == best_row:
					best.append(slot)
			var slot: int = best[_rng.randi() % best.size()]
			slots.erase(slot)
			var landing: Dictionary = traces[slot]
			var color: int = palette[_rng.randi() % palette.size()]
			if landing.cell == Board.NO_CELL:
				continue
			board.set_cell(landing.cell, color)
			list.append({"cell": landing.cell, "color": color, "x": slot + 0.5})
		events.append({"type": "arrive", "bubbles": list})
		if board.lowest_row() >= limit_row:
			_end()
			return
	if phase != OVER:
		_refresh_launcher()


func _helper() -> void:
	# Adventure only: the pile came too close to the whale, so a friend sweeps the
	# lowest rows away. Nothing is lost by it.
	var gone: Array[Vector2i] = []
	var colors: Array[int] = []
	for cell: Vector2i in board.occupied():
		if cell.y >= limit_row - 3:
			gone.append(cell)
			colors.append(board.get_cell(cell))
	board.remove(gone)
	# A bubble can hang on by a lower one: whatever lost its hold goes as well.
	for cell: Vector2i in board.floating():
		gone.append(cell)
		colors.append(board.get_cell(cell))
	board.remove(gone)
	stats.helper += 1
	events.append({"type": "helper", "cells": gone, "colors": colors})
	if board.count() == 0:
		phase = CLEARED
		events.append({"type": "cleared"})


func _end() -> void:
	phase = OVER
	events.append({"type": "over"})


## The launcher only ever offers colours that are still on the board.
func _refresh_launcher() -> void:
	var present: Array[int] = board.colors_present()
	if present.is_empty():
		return
	var changed := false
	if not present.has(cur):
		cur = _draw()
		changed = true
	if not present.has(nxt):
		nxt = _draw()
		changed = true
	if changed:
		events.append({"type": "reload"})


func _draw() -> int:
	var options: Array[int] = []
	if board != null:
		# In the adventure the whale only blows bubbles that can be put next to
		# their own colour right now; in the battle, any colour on the board.
		options = board.colors_present() if battle else reachable_colors()
		if options.is_empty():
			options = board.colors_present()
	if options.is_empty():
		options = palette
	draws += 1
	# A level may say which bubbles come first (the lessons do).
	if draws <= gives.size() and options.has(gives[draws - 1]):
		return gives[draws - 1]
	return options[_pick(hash([seed_value, "bubble", draws]), options.size())]


## The colours a shot could touch right now (found with the same trace as every shot).
func reachable_colors() -> Array[int]:
	var seen := {}
	var angle := -Board.MAX_ANGLE
	while angle <= Board.MAX_ANGLE:
		var tr: Dictionary = board.trace(board.start, angle)
		if tr.cell != Board.NO_CELL:
			for n in board.neighbors(tr.cell):
				var v := board.get_cell(n)
				if v != Board.EMPTY:
					seen[v] = true
		angle += 0.03
	var out: Array[int] = []
	for k: int in seen:
		out.append(k)
	out.sort()
	return out


static func _pick(h: int, n: int) -> int:
	return int(posmod(h, n))
