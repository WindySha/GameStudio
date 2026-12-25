extends RefCounted
## Every check that needs no screen. Run with
##   godot --headless --path . -- --selftest --no-save [--fast] [--only NAME]
## Prints one line per group of checks and "selftest: all good" at the end.

const Board = preload("res://scripts/sim/board.gd")
const Field = preload("res://scripts/sim/field.gd")
const Battle = preload("res://scripts/sim/battle.gd")
const AI = preload("res://scripts/sim/ai.gd")
const Levels = preload("res://scripts/sim/levels.gd")
const Mirror = preload("res://scripts/sim/mirror.gd")
const Strings = preload("res://scripts/strings.gd")

var fast := false
var failures := 0
var _problems: Array[String] = []
var _rng := RandomNumberGenerator.new()
var _grazes := 0


func run(game: Node) -> int:
	fast = game.args.has("--fast")
	var only: String = game.arg_value("--only")
	_rng.seed = 20261225
	var tests := {
		"geometry": _test_geometry,
		"shots": _test_shots,
		"matches": _test_matches,
		"rows": _test_rows,
		"sending": _test_sending,
		"warning": _test_warning,
		"field": _test_field,
		"levels": _test_levels,
		"fairness": _test_fairness,
		"battles": _test_battles,
		"idle": _test_idle,
		"save": _test_save.bind(game),
		"texts": _test_texts,
	}
	for name: String in tests:
		if only != "" and only != name:
			continue
		_problems.clear()
		var started := Time.get_ticks_msec()
		var note: String = tests[name].call()
		var ms := Time.get_ticks_msec() - started
		if _problems.is_empty():
			print("ok      %-9s %s  (%d ms)" % [name, note, ms])
		else:
			failures += 1
			print("FAILED  %-9s %s" % [name, note])
			for p in _problems.slice(0, 8):
				print("     ! ", p)
			if _problems.size() > 8:
				print("     ! ... and %d more" % (_problems.size() - 8))
	print("selftest: %s" % ("all good" if failures == 0 else "%d FAILED" % failures))
	return failures


func _check(ok: bool, what: String) -> bool:
	if not ok:
		_problems.append(what)
	return ok


# ------------------------------------------------------------------ helpers

## A random board in which every bubble hangs from the ceiling.
func _random_board(cols: int, rows: int, fill_rows: int, density: float, colors: int) -> Board:
	var b := Board.new()
	b.setup(cols, rows, rows + 0.6)
	b.parity = _rng.randi() % 2
	for r in fill_rows:
		for c in b.row_len(r):
			if _rng.randf() < density:
				b.set_cell(Vector2i(c, r), _rng.randi() % colors)
	b.remove(b.floating())
	return b


## Neighbours found by measuring, not by the table in board.gd.
func _near(b: Board, cell: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var p: Vector2 = b.center(cell)
	for r in range(maxi(cell.y - 1, 0), mini(cell.y + 2, b.rows)):
		for c in b.row_len(r):
			var other := Vector2i(c, r)
			if other != cell and b.center(other).distance_to(p) < 1.01:
				out.append(other)
	return out


func _same_set(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	var seen := {}
	for v: Variant in a:
		seen[v] = true
	for v: Variant in b:
		if not seen.has(v):
			return false
	return true


# ------------------------------------------------------------------ geometry

func _test_geometry() -> String:
	var checked := 0
	for cols in [6, 7, 8, 9]:
		for parity in 2:
			var b := Board.new()
			b.setup(cols, 12, 12.6)
			b.parity = parity
			for r in b.rows:
				for c in b.row_len(r):
					var cell := Vector2i(c, r)
					var p: Vector2 = b.center(cell)
					_check(p.x >= 0.5 - 1e-9 and p.x <= cols - 0.5 + 1e-9, "centre outside the walls %s" % cell)
					var table: Array[Vector2i] = b.neighbors(cell)
					_check(_same_set(table, _near(b, cell)), "neighbour table wrong at %s (cols %d parity %d)" % [cell, cols, parity])
					for n in table:
						_check(absf(b.center(n).distance_to(p) - 1.0) < 1e-6, "neighbour not one bubble away %s %s" % [cell, n])
						_check(b.neighbors(n).has(cell), "neighbours not mutual %s %s" % [cell, n])
					checked += 1
	# A real one-bubble gap can be passed, two touching bubbles and the tightest
	# diagonal gap cannot.
	_check(Board.HIT < 1.0 and Board.HIT > Board.H, "HIT must lie between sqrt(3)/2 and 1")
	return "%d cells" % checked


# ------------------------------------------------------------------ shots

func _test_shots() -> String:
	var boards := 250 if fast else 1500
	var per_board := 8
	var shots := 0
	var bounced := 0
	var ceiling := 0
	var fallback := 0
	var far := 0.0
	for i in boards:
		var cols := 6 + _rng.randi() % 4
		var b := _random_board(cols, 14, 1 + _rng.randi() % 10, _rng.randf_range(0.25, 1.0), 2 + _rng.randi() % 5)
		var before: PackedInt32Array = b.cells.duplicate()
		for k in per_board:
			var origin := Vector2(_rng.randf_range(0.5, cols - 0.5) if _rng.randf() < 0.3 else cols * 0.5, b.start.y)
			var angle := _rng.randf_range(-1.6, 1.6)
			var tr: Dictionary = b.trace(origin, angle)
			shots += 1
			_check(b.cells == before, "trace changed the board")
			if not _check_trace(b, origin, angle, tr):
				if _problems.size() < 3:
					_problems.append(b.dump())
				continue
			bounced += 1 if int(tr.bounces) > 0 else 0
			if tr.hit == Board.NO_CELL:
				ceiling += 1
			else:
				var d: float = b.center(tr.cell).distance_to(tr.points[tr.points.size() - 1])
				far = maxf(far, d)
				if not b.neighbors(tr.hit).has(tr.cell):
					fallback += 1
			# The same call again gives the same answer: the aim line cannot lie.
			var again: Dictionary = b.trace(origin, angle)
			_check(again.cell == tr.cell and again.points == tr.points, "two traces of one shot differ")
	_check(fallback == 0, "%d shots did not end next to the bubble they touched" % fallback)
	_check(far < 0.75, "a bubble snapped %.2f away from where it touched" % far)
	return "%d shots on %d boards, %d bounced, %d reached the ceiling, %d grazes, furthest snap %.2f" % [shots, boards, bounced, ceiling, _grazes, far]


func _check_trace(b: Board, origin: Vector2, angle: float, tr: Dictionary) -> bool:
	var ok := true
	var cell: Vector2i = tr.cell
	var pts: PackedVector2Array = tr.points
	var eps := 1e-5
	ok = _check(absf(float(tr.angle)) <= Board.MAX_ANGLE + 1e-9, "angle not clamped") and ok
	ok = _check(float(tr.angle) == Board.clamp_angle(angle), "angle changed") and ok
	if not _check(cell != Board.NO_CELL, "no landing cell"):
		return false
	ok = _check(b.in_bounds(cell), "landing cell off the board %s" % cell) and ok
	if not ok:
		return false
	ok = _check(b.get_cell(cell) == Board.EMPTY, "landing cell %s is taken" % cell) and ok
	ok = _check(b.is_attached_spot(cell), "landing cell %s holds on to nothing" % cell) and ok
	ok = _check(pts[0] == origin, "path does not start at the launcher") and ok
	ok = _check(pts.size() == int(tr.bounces) + 2, "points and bounces disagree") and ok
	# Walls: every corner of the path lies on a wall, and the bounce mirrors the path.
	var left := 0.5
	var right: float = b.cols - 0.5
	var total := 0.0
	var first_dir := Vector2(sin(float(tr.angle)), -cos(float(tr.angle)))
	for i in range(1, pts.size()):
		var seg := pts[i] - pts[i - 1]
		total += seg.length()
		if seg.length() < 1e-7:
			continue
		var dir := seg.normalized()
		# Angle in = angle out: every leg has the first leg's direction, mirrored
		# once per wall.
		var expect := Vector2(first_dir.x * (1.0 if (i - 1) % 2 == 0 else -1.0), first_dir.y)
		ok = _check(dir.distance_to(expect) < 1e-4, "leg %d does not mirror the one before (%s, expected %s)" % [i, dir, expect]) and ok
		if i < pts.size() - 1:
			ok = _check(absf(pts[i].x - left) < eps or absf(pts[i].x - right) < eps, "corner %d is not on a wall" % i) and ok
	ok = _check(absf(total - float(tr.length)) < 1e-4, "length is wrong") and ok
	var end := pts[pts.size() - 1]
	if tr.hit == Board.NO_CELL:
		ok = _check(absf(end.y - 0.5) < eps and cell.y == 0, "ceiling shot did not end in the top row") and ok
		ok = _check(absf(b.center(cell).x - end.x) <= 0.5 + eps, "ceiling shot snapped sideways") and ok
	else:
		ok = _check(b.get_cell(tr.hit) != Board.EMPTY, "touched an empty cell") and ok
		ok = _check(absf(b.center(tr.hit).distance_to(end) - Board.HIT) < 1e-4 or pts.size() == 2 and b.center(tr.hit).distance_to(end) < Board.HIT,
			"contact point is not on the touched bubble") and ok
	# The path never enters a resting bubble and never leaves the board.
	var centers: Array[Vector2] = []
	for o: Vector2i in b.occupied():
		centers.append(b.center(o))
	var started_inside := false
	for c in centers:
		if c.distance_to(origin) < Board.HIT:
			started_inside = true
	for i in range(1, pts.size()):
		var a := pts[i - 1]
		var seg := pts[i] - a
		var steps := maxi(2, int(seg.length() / 0.04))
		for s in steps + 1:
			var q := a + seg * (float(s) / steps)
			if q.x < left - eps or q.x > right + eps or q.y < 0.5 - eps:
				ok = _check(false, "path leaves the board at %s" % q) and ok
				break
			if started_inside:
				continue
			for c in centers:
				if c.distance_to(q) < Board.HIT - 1e-4:
					ok = _check(false, "path passes through a bubble at %s" % q) and ok
					break
	# Walking the same shot in tiny steps must stop at the same place: nothing was
	# skipped over.
	if not started_inside:
		var walked := _walk(b, origin, float(tr.angle), centers)
		if walked.pos.distance_to(end) >= 0.03:
			# The one honest difference: a touch so light (a graze of less than a
			# hundredth of a bubble) that one of the two steps past it.
			var graze := false
			if tr.hit != Board.NO_CELL and pts.size() >= 2:
				var leg := (end - pts[pts.size() - 2]).normalized()
				graze = absf((b.center(tr.hit) - end).cross(leg)) > Board.HIT - 0.01
			if walked.touched:
				graze = graze or absf((walked.center - walked.pos).cross(walked.dir)) > Board.HIT - 0.01
			_grazes += 1 if graze else 0
			ok = _check(graze, "small steps stop at %s, the trace at %s" % [walked.pos, end]) and ok
	return ok


## The shot again, the slow way: tiny steps, mirror at the walls, stop at first touch.
func _walk(b: Board, origin: Vector2, angle: float, centers: Array[Vector2]) -> Dictionary:
	var dir := Vector2(sin(angle), -cos(angle))
	var p := origin
	var step := 0.004
	var left := 0.5
	var right: float = b.cols - 0.5
	for i in 200000:
		var q := p + dir * step
		if q.x > right:
			q.x = 2.0 * right - q.x
			dir.x = -dir.x
		elif q.x < left:
			q.x = 2.0 * left - q.x
			dir.x = -dir.x
		if q.y <= 0.5:
			return {"pos": Vector2(q.x, 0.5), "touched": false}
		for c in centers:
			if absf(c.y - q.y) < Board.HIT and c.distance_squared_to(q) < Board.HIT * Board.HIT:
				return {"pos": q, "touched": true, "center": c, "dir": dir}
		p = q
	return {"pos": p, "touched": false}


# ------------------------------------------------------------------ matches

func _test_matches() -> String:
	var rounds := 600 if fast else 4000
	var pops := 0
	var drops := 0
	for i in rounds:
		var b := _random_board(6 + _rng.randi() % 4, 13, 2 + _rng.randi() % 9, _rng.randf_range(0.35, 1.0), 2 + _rng.randi() % 4)
		var spots: Array[Vector2i] = []
		for r in b.rows:
			for c in b.row_len(r):
				var cell := Vector2i(c, r)
				if b.get_cell(cell) == Board.EMPTY and b.is_attached_spot(cell):
					spots.append(cell)
		if spots.is_empty():
			continue
		var cell: Vector2i = spots[_rng.randi() % spots.size()]
		var color := _rng.randi() % 4
		var expect := _reference(b, cell, color)
		var total_before: int = b.count()
		var result: Dictionary = b.place(cell, color)
		_check(_same_set(result.popped, expect.popped), "popped %s, expected %s" % [result.popped, expect.popped])
		_check(_same_set(result.dropped, expect.dropped), "dropped %s, expected %s" % [result.dropped, expect.dropped])
		_check(b.count() == total_before + 1 - result.popped.size() - result.dropped.size(), "bubble count is off")
		_check(b.floating().is_empty(), "something still floats after settling")
		_check(result.popped.is_empty() or result.popped.size() >= 3, "a group smaller than three popped")
		_check(result.popped.is_empty() or result.popped[0] == cell, "pops do not start at the new bubble")
		# One by one, each pop touches an earlier one.
		for k in range(1, result.popped.size()):
			var touches := false
			for j in k:
				if b.center(result.popped[k]).distance_to(b.center(result.popped[j])) < 1.01:
					touches = true
			_check(touches, "pop order jumps")
		for k in result.popped.size():
			_check(result.popped_colors[k] == color, "popped colour wrong")
		for o: Vector2i in b.occupied():
			_check(b.get_cell(o) == expect.left.get(o, -9), "a bubble changed colour")
		pops += result.popped.size()
		drops += result.dropped.size()
	return "%d boards, %d pops, %d drops, all equal to the slow reference" % [rounds, pops, drops]


## The result of a shot worked out the slow way on a plain dictionary.
func _reference(b: Board, cell: Vector2i, color: int) -> Dictionary:
	var grid := {}
	for o: Vector2i in b.occupied():
		grid[o] = b.get_cell(o)
	grid[cell] = color
	# Grow the group until nothing changes.
	var group := {cell: true}
	var grew := true
	while grew:
		grew = false
		for o: Vector2i in grid:
			if group.has(o) or grid[o] != color:
				continue
			for g: Vector2i in group.keys():
				if b.center(o).distance_to(b.center(g)) < 1.01:
					group[o] = true
					grew = true
					break
	var popped: Array = []
	var dropped: Array = []
	if group.size() >= 3:
		popped = group.keys()
		for g: Vector2i in popped:
			grid.erase(g)
		var held := {}
		for o: Vector2i in grid:
			if o.y == 0:
				held[o] = true
		grew = true
		while grew:
			grew = false
			for o: Vector2i in grid:
				if held.has(o):
					continue
				for h: Vector2i in held.keys():
					if b.center(o).distance_to(b.center(h)) < 1.01:
						held[o] = true
						grew = true
						break
		for o: Vector2i in grid.keys():
			if not held.has(o):
				dropped.append(o)
				grid.erase(o)
	return {"popped": popped, "dropped": dropped, "left": grid}


# ------------------------------------------------------------------ new rows

func _test_rows() -> String:
	var rounds := 300
	for i in rounds:
		var b := _random_board(8, 14, 1 + _rng.randi() % 8, 0.8, 5)
		var before := {}
		for o: Vector2i in b.occupied():
			before[b.center(o)] = b.get_cell(o)
		var colors: Array[int] = []
		for c in 8:
			colors.append(_rng.randi() % 5)
		b.push_row(colors)
		var after := {}
		for o: Vector2i in b.occupied():
			after[b.center(o)] = b.get_cell(o)
		_check(after.size() == before.size() + b.row_len(0), "row push lost or made bubbles")
		for p: Vector2 in before:
			var q := p + Vector2(0, Board.H)
			var found := false
			for a: Vector2 in after:
				if a.distance_to(q) < 1e-5 and after[a] == before[p]:
					found = true
			_check(found, "a bubble did not move straight down by one row")
		for c in b.row_len(0):
			_check(b.get_cell(Vector2i(c, 0)) == colors[c], "new row has the wrong colours")
		_check(b.floating().is_empty(), "a pushed row left something floating")
	return "%d pushes keep every bubble in place" % rounds


# ------------------------------------------------------------------ sending

## A field with a group of `n - 1` bubbles of colour 0 under the ceiling, ready to pop.
func _field_with_group(n: int) -> Field:
	var side := Field.new()
	side.setup({"battle": true, "cols": 8, "limit_row": 10, "seed": 5, "palette": [0, 1], "layout": []})
	var placed := 0
	for r in 3:
		for c in side.board.row_len(r):
			if placed < n - 1:
				side.board.set_cell(Vector2i(c, r), 0)
				placed += 1
	# Something else far away so the launcher has two colours to offer.
	side.cur = 0
	side.nxt = 0
	return side


## An angle from which the bubble in the launcher joins the group under the ceiling.
func _angle_into_group(side: Field) -> float:
	for step in 141:
		var angle := deg_to_rad(-70.0 + step)
		var cell: Vector2i = side.aim(angle).cell
		for near: Vector2i in side.board.neighbors(cell):
			if side.board.get_cell(near) == 0:
				return angle
	return 0.0


func _shoot_until_landed(side: Field, angle := NAN) -> Dictionary:
	if is_nan(angle):
		angle = _angle_into_group(side)
	side.events.clear()
	side.fire(angle)
	var guard := 0
	while side.phase == Field.FLYING and guard < 10000:
		side.advance(0.01)
		guard += 1
	for e: Dictionary in side.events:
		if e.type == "land":
			return e
	return {}


func _test_sending() -> String:
	var tried := 0
	for n in range(3, 16):
		var side := _field_with_group(n)
		var land := _shoot_until_landed(side)
		var removed: int = land.popped.size() + land.dropped.size()
		_check(removed == n, "expected to remove %d, removed %d" % [n, removed])
		var expect := 0
		if removed > 4:
			expect = mini(removed - 4, 6)
		_check(int(land.sent) == expect and side.outbox == expect, "removing %d sent %d, expected %d" % [removed, land.sent, expect])
		tried += 1
		# The same again with bubbles on their way: they are cancelled first.
		for waiting in [1, 2, 3, 5, 9]:
			var s2 := _field_with_group(n)
			s2.receive(waiting)
			var land2 := _shoot_until_landed(s2)
			var cancel := mini(expect, waiting)
			_check(int(land2.cancelled) == cancel, "removing %d with %d waiting cancelled %d, expected %d" % [n, waiting, land2.cancelled, cancel])
			_check(s2.outbox == expect - cancel, "removing %d with %d waiting sent on %d, expected %d" % [n, waiting, s2.outbox, expect - cancel])
			_check(s2.incoming_total() == waiting - cancel, "after cancelling %d of %d, %d are left" % [cancel, waiting, s2.incoming_total()])
			tried += 1
	# Cancelling eats the oldest batch first.
	var s3 := _field_with_group(9)
	s3.receive(2)
	s3.advance(1.0)
	s3.receive(6)
	_shoot_until_landed(s3)
	_check(s3.incoming.size() == 1 and int(s3.incoming[0].n) == 3 and s3.outbox == 0, "cancel order: %s" % [s3.incoming])
	# In the adventure nothing is ever sent.
	var calm := _field_with_group(12)
	calm.battle = false
	var land3 := _shoot_until_landed(calm)
	_check(int(land3.sent) == 0 and calm.outbox == 0, "the adventure sent bubbles")
	return "%d cases: over 4 sends the rest, at most 6, cancelling comes first" % tried


func _test_warning() -> String:
	var rounds := 200
	var late := 0.0
	for i in rounds:
		var side := Field.new()
		side.setup({"battle": true, "cols": 8, "limit_row": 10, "seed": i, "palette": [0, 1, 2, 3],
			"layout": Battle.start_layout(i, 4)})
		side.events.clear()
		var n := 1 + _rng.randi() % 6
		var count_before: int = side.board.count()
		side.receive(n)
		_check(side.events.size() == 1 and side.events[0].type == "warn" and int(side.events[0].n) == n, "no warning for incoming bubbles")
		var t := 0.0
		var dt := 1.0 / 60.0
		var arrived_at := -1.0
		var fired := false
		while t < 6.0 and arrived_at < 0.0:
			# Sometimes a shot is in the air when the warning runs out.
			if not fired and t > 2.9 and i % 2 == 0:
				side.cur = 99  # a colour that matches nothing
				fired = side.fire(_rng.randf_range(-1.0, 1.0))
			var was_flying: bool = side.phase == Field.FLYING
			side.advance(dt)
			t += dt
			for e: Dictionary in side.events:
				if e.type == "arrive":
					arrived_at = t
					_check(e.bubbles.size() == n, "%d bubbles arrived, %d were announced" % [e.bubbles.size(), n])
					for g: Dictionary in e.bubbles:
						_check(side.board.get_cell(g.cell) == g.color, "arrived bubble is not on the board")
					_check(not was_flying or side.phase != Field.FLYING, "bubbles arrived while a shot was flying")
			if arrived_at < 0.0:
				_check(side.board.count() <= count_before + 1, "bubbles arrived without the event")
		_check(arrived_at >= Field.WARN_TIME - 1e-6, "bubbles arrived after %.2f s, before the warning ran out" % arrived_at)
		_check(arrived_at >= 0.0 and arrived_at < Field.WARN_TIME + 1.2, "bubbles never arrived (%.2f)" % arrived_at)
		late = maxf(late, arrived_at - Field.WARN_TIME)
		_check(side.board.floating().is_empty(), "an arrived bubble floats")
		_check(side.board.count() == count_before + n + (1 if fired else 0), "wrong number of bubbles after arriving")
	return "%d warnings: never early, at most %.2f s late (a shot was in the air)" % [rounds, late]


# ------------------------------------------------------------------ a whole field

## Random play with everything happening at once. After every step the field must be
## sound, and a copy rebuilt only from the events must equal the board: the screen
## shows exactly what the rules decided.
func _test_field() -> String:
	var rounds := 40 if fast else 250
	var shots := 0
	var events := 0
	for i in rounds:
		var battle := i % 3 != 0
		var side := Field.new()
		if battle:
			var colors := 4 + i % 3
			var palette: Array[int] = []
			for c in colors:
				palette.append(c)
			side.setup({"battle": true, "cols": 8, "limit_row": 10, "seed": i, "palette": palette,
				"layout": Battle.start_layout(i, colors), "shots_per_row": 3 + i % 6})
		else:
			side.setup(Levels.side_config(1 + i % Levels.count(), i))
		var mirror := Mirror.new()
		mirror.reset(side)
		var guard := 0
		while side.phase != Field.OVER and side.phase != Field.CLEARED and guard < 6000:
			guard += 1
			if side.phase == Field.READY and _rng.randf() < 0.5:
				var angle := _rng.randf_range(-1.4, 1.4)
				var promise: Dictionary = side.aim(angle)
				if _rng.randf() < 0.1:
					side.swap()
				var color: int = side.cur
				_check(side.board.colors_present().has(side.cur) and side.board.colors_present().has(side.nxt) or side.board.count() == 0,
					"the launcher offers a colour that is not on the board")
				if side.fire(angle):
					shots += 1
					_check(side.flight.cell == promise.cell and side.flight.points == promise.points, "the shot differs from the aim line")
					_check(int(side.flight.color) == color, "the flying bubble changed colour")
					_check(not side.fire(angle), "a second shot was allowed while one was flying")
			if battle and _rng.randf() < 0.004:
				side.receive(1 + _rng.randi() % 6)
			var flying_before: bool = side.phase == Field.FLYING
			var cells_before: PackedInt32Array = side.board.cells.duplicate()
			side.advance(_rng.randf_range(0.005, 0.08))
			if flying_before and side.phase == Field.FLYING:
				_check(side.board.cells == cells_before, "the board changed while a shot was flying")
			var last_types: Array = []
			for e: Dictionary in side.events:
				events += 1
				last_types.append(e.type)
				mirror.apply(e)
				if e.type == "land":
					var promised: Vector2i = e.cell
					_check(promised.y >= 0, "landed nowhere")
			side.events.clear()
			_check(mirror.equals(side.board), "the events do not add up to the board\n" + side.board.dump())
			_check(side.board.floating().is_empty(), "a bubble floats (field %d, after %s)\n%s" % [i, last_types, side.board.dump()])
			if battle and side.phase != Field.OVER:
				_check(side.board.lowest_row() < side.limit_row, "a bubble is past the line but the round goes on")
			if _problems.size() > 4:
				return "stopped early"
		# (Random shots need not clear an adventure level; the bot does that below.)
		if battle:
			_check(side.phase == Field.OVER, "battle field %d never ended" % i)
	return "%d fields, %d shots, %d events replayed exactly" % [rounds, shots, events]


# ------------------------------------------------------------------ levels

## Plays one level with the steady-handed bot. Returns shots, bank shots, helper visits.
func play_level(number: int, allow_bounce := true, seed_value := 0) -> Dictionary:
	var side := Field.new()
	side.setup(Levels.side_config(number, seed_value))
	var shots := 0
	var banks := 0
	while side.phase != Field.CLEARED and shots < 300:
		if side.phase == Field.READY:
			var plan := AI.choose(side, true) if allow_bounce else _choose_direct(side)
			if plan.swap:
				side.swap()
			var tr: Dictionary = side.aim(plan.angle)
			if int(tr.bounces) > 0:
				banks += 1
			side.fire(plan.angle)
			shots += 1
		side.advance(0.05)
		side.events.clear()
	return {"shots": shots, "banks": banks, "helper": side.stats.helper, "cleared": side.phase == Field.CLEARED}


## Like AI.choose, but never off a wall.
func _choose_direct(side: Field) -> Dictionary:
	var best := {"angle": 0.0, "swap": false, "score": -INF}
	for k in 2:
		var color: int = side.cur if k == 0 else side.nxt
		for i in AI.SCAN_COUNT:
			var angle := deg_to_rad(AI.SCAN_FROM + AI.SCAN_STEP * i)
			var tr: Dictionary = side.board.trace(side.board.start, angle)
			if int(tr.bounces) > 0:
				continue
			var s: float = AI._score(side, tr, color, side.nxt if k == 0 else side.cur)
			if s > best.score:
				best = {"angle": angle, "swap": k == 1, "score": s}
	return best


func _test_levels() -> String:
	var total := 0
	var bank_levels := 0
	var lines: Array[String] = []
	_check(Levels.count() >= 15 and Levels.count() <= 20, "there should be 15 to 20 levels")
	for number in range(1, Levels.count() + 1):
		var src: Dictionary = Levels.LEVELS[number - 1]
		var rows: Array = src.rows
		for r in rows.size():
			var text: String = rows[r]
			_check(text.length() == 7, "level %d row %d must be 7 characters" % [number, r])
			if r % 2 == 1:
				_check(text[0] == " ", "level %d row %d must start with a space" % [number, r])
		_check(rows.size() <= Levels.LIMIT_ROW - 2, "level %d starts too close to the whale" % number)
		var level := Levels.get_level(number)
		var colors: int = level.palette.size()
		_check(colors >= 3 and colors <= 4, "level %d has %d colours" % [number, colors])
		var side := Field.new()
		side.setup(Levels.side_config(number))
		_check(side.board.floating().is_empty(), "level %d: bubbles %s hang on nothing" % [number, side.board.floating()])
		var bubbles: int = side.board.count()
		var worst := 0
		var first := play_level(number)
		_check(first.cleared, "level %d: the bot did not clear it" % number)
		# Other bubbles than the ones the level really brings: still always clearable.
		for s in (2 if fast else 6):
			var r := play_level(number, true, s + 1)
			_check(r.cleared, "level %d: the bot did not clear it (seed %d)" % [number, s + 1])
			worst = maxi(worst, r.shots)
		var direct := play_level(number, false)
		_check(first.shots == int(level.best), "level %d: the bot needs %d shots, the level says %d" % [number, first.shots, level.best])
		_check(first.helper == 0, "level %d: the bot needed the helper" % number)
		if direct.shots > first.shots:
			bank_levels += 1
		total += first.shots
		lines.append("%d:%d/%d%s" % [number, first.shots, direct.shots, "*" if first.banks > 0 else ""])
		if Engine.get_main_loop().root.get_node("Game").args.has("--verbose"):
			print("   level %2d  %2d bubbles %d colours  bot %2d shots (%d off the wall, worst %d), without walls %2d" % [
				number, bubbles, colors, first.shots, first.banks, worst, direct.shots])
	_check(bank_levels >= 4, "only %d levels are quicker off the wall" % bank_levels)
	return "%d levels cleared by the bot in %d shots; with/without the wall: %s" % [Levels.count(), total, " ".join(lines)]


# ------------------------------------------------------------------ the computer player

func _test_fairness() -> String:
	var rounds := 60 if fast else 300
	for i in rounds:
		var colors := 4 + i % 3
		var a := Field.new()
		var palette: Array[int] = []
		for c in colors:
			palette.append(c)
		a.setup({"battle": true, "cols": 8, "limit_row": 10, "seed": i, "palette": palette, "layout": Battle.start_layout(i, colors)})
		# The same things in plain sight, everything hidden different: other bubbles
		# to come, other luck.
		var b := Field.new()
		b.setup({"battle": true, "cols": 8, "limit_row": 10, "seed": i + 9999, "palette": palette, "layout": Battle.start_layout(i, colors)})
		b.cur = a.cur
		b.nxt = a.nxt
		b.draws = 500
		b._rng.seed = 123
		b.receive(4)
		var snapshot: Array = [a.board.cells.duplicate(), a.cur, a.nxt, a.draws, a.shots, a.phase, a._rng.state, a.events.size()]
		var pa := AI.choose(a)
		var pb := AI.choose(b)
		_check(pa.angle == pb.angle and pa.swap == pb.swap, "the choice depends on something a player cannot see")
		_check(snapshot == [a.board.cells, a.cur, a.nxt, a.draws, a.shots, a.phase, a._rng.state, a.events.size()], "choosing changed the field")
		# What it expects from its shot is what the shot does.
		var tr: Dictionary = a.aim(pa.angle)
		if pa.swap:
			a.swap()
		a.fire(pa.angle)
		_check(a.flight.cell == tr.cell, "the computer's shot is not the traced one")
	# The three opponents: same brain, only steadiness and thinking time differ.
	var keys := {}
	for t: Dictionary in AI.TIERS:
		for k: String in t:
			keys[k] = true
	_check(keys.keys() == ["id", "sigma", "think_min", "think_max"], "tiers may only differ in aim error and thinking time")
	for i in range(1, AI.TIERS.size()):
		_check(AI.TIERS[i].sigma < AI.TIERS[i - 1].sigma and AI.TIERS[i].think_max < AI.TIERS[i - 1].think_max, "tiers are not in order")
	return "%d choices: only from what is in plain sight, and nothing is touched" % rounds


## One whole round between two computer players. Returns {winner, time, shots, sent}.
func play_battle(tier_a: int, tier_b: int, board_tier: int, seed_value: int) -> Dictionary:
	var battle := Battle.new()
	battle.setup(board_tier, seed_value)
	var bots: Array[AI] = []
	for i in 2:
		var bot := AI.new()
		bot.setup(tier_a if i == 0 else tier_b, hash([seed_value, i, "bot"]))
		bots.append(bot)
	var dt := 0.05
	while not battle.over and battle.time < 900.0:
		for i in 2:
			bots[i].update(battle.sides[i], dt)
		battle.advance(dt)
		for side in battle.sides:
			side.events.clear()
	return {
		"winner": battle.winner, "time": battle.time, "ended": battle.over,
		"shots": battle.sides[0].shots + battle.sides[1].shots,
		"sent": battle.sides[0].stats.sent + battle.sides[1].stats.sent,
		"cancelled": battle.sides[0].stats.cancelled + battle.sides[1].stats.cancelled,
	}


func _series(tier_a: int, tier_b: int, board_tier: int, rounds: int, seed_base: int) -> Dictionary:
	var wins := 0
	var times: Array[float] = []
	var sent := 0
	var cancelled := 0
	for i in rounds:
		# Sides swap every other round so the seat cannot matter.
		var flip := i % 2 == 1
		var r := play_battle(tier_b if flip else tier_a, tier_a if flip else tier_b, board_tier, seed_base + i)
		_check(r.ended, "a round did not end within 15 minutes")
		if (r.winner == 0) != flip:
			wins += 1
		times.append(r.time)
		sent += r.sent
		cancelled += r.cancelled
	times.sort()
	return {
		"wins": wins, "rounds": rounds, "median": times[times.size() / 2],
		"min": times[0], "max": times[times.size() - 1],
		"p10": times[times.size() / 10], "p90": times[times.size() * 9 / 10],
		"sent": float(sent) / rounds, "cancelled": float(cancelled) / rounds,
	}


func _test_battles() -> String:
	var rounds := 10 if fast else 40
	var names := ["jelly", "octo", "crab"]
	var out: Array[String] = []
	# A round between equals on each opponent's own board: how long does it last?
	for tier in 3:
		var s := _series(tier, tier, tier, rounds, 1000 * (tier + 1))
		print("   %-5s vs itself: %3.0f s median (%.0f - %.0f, middle 80%% %.0f - %.0f), %.1f sent and %.1f cancelled a round" % [
			names[tier], s.median, s.min, s.max, s.p10, s.p90, s.sent, s.cancelled])
		_check(s.median >= 100.0 and s.median <= 200.0, "%s vs itself lasts %.0f s, should be two to three minutes" % [names[tier], s.median])
		_check(s.p10 >= 50.0 and s.p90 <= 260.0, "%s vs itself: rounds from %.0f to %.0f s" % [names[tier], s.p10, s.p90])
		_check(s.sent >= 3.0, "%s vs itself: hardly any bubbles are sent (%.1f a round)" % [names[tier], s.sent])
		out.append("%.0f s" % s.median)
	# The better opponent wins more, on the same board.
	for pair: Array in [[1, 0], [2, 1], [2, 0]]:
		var s := _series(pair[0], pair[1], 1, rounds, 7000 + 100 * pair[0] + pair[1])
		var share: float = float(s.wins) / float(s.rounds)
		print("   %-5s beats %-5s in %2d of %d rounds (median %.0f s)" % [names[pair[0]], names[pair[1]], s.wins, s.rounds, s.median])
		_check(share >= 0.6, "%s should beat %s more often (%d of %d)" % [names[pair[0]], names[pair[1]], s.wins, s.rounds])
		out.append("%d%%" % roundi(share * 100.0))
	return "rounds between equals %s; stronger wins %s" % [", ".join(out.slice(0, 3)), ", ".join(out.slice(3))]


## Nobody touching the screen must not make a round last for ever.
func _test_idle() -> String:
	var battle := Battle.new()
	battle.setup(0, 42)
	while not battle.over and battle.time < 1200.0:
		battle.advance(0.05)
		for side in battle.sides:
			side.events.clear()
	_check(battle.over, "two idle players never finish")
	var both := battle.time
	# A child who only watches while the computer plays.
	battle = Battle.new()
	battle.setup(2, 43)
	var bot := AI.new()
	bot.setup(2, 5)
	while not battle.over and battle.time < 1200.0:
		bot.update(battle.sides[1], 0.05)
		battle.advance(0.05)
		for side in battle.sides:
			side.events.clear()
	_check(battle.over, "an idle child against the computer never finishes")
	return "nobody playing ends after %.0f s, one idle side after %.0f s" % [both, battle.time]


# ------------------------------------------------------------------ save file and texts

func _test_save(game: Node) -> String:
	var keep_save: Dictionary = game.save.duplicate(true)
	var keep_path: String = game.save_path
	var keep_flag: bool = game.no_save
	var keep_lang: String = game.lang
	game.save_path = "user://selftest_save.json"
	game.no_save = false
	game.save = {"music": true, "sfx": true, "voice": true, "lang": "", "stars": {}, "wins": {}, "seen": {}}
	game.complete_level(1, 2)
	game.complete_level(1, 1)
	_check(game.stars(1) == 2, "stars went down")
	game.complete_level(1, 3)
	game.complete_level(2, 9)
	game.add_win(1)
	game.add_win(1)
	game.toggle("music")
	game.set_lang("en")
	game.mark_seen("aim")
	game.save = {"music": true, "sfx": true, "voice": true, "lang": "", "stars": {}, "wins": {}, "seen": {}}
	game.load_save()
	_check(game.stars(1) == 3 and game.stars(2) == 3 and game.stars(3) == 0, "stars not saved")
	_check(game.is_unlocked(3) and not game.is_unlocked(4), "unlocking is wrong")
	_check(game.next_level() == 3, "next level is wrong")
	_check(game.wins(1) == 2 and game.wins(0) == 0, "wins not saved")
	_check(game.save.music == false and game.save.lang == "en", "settings not saved")
	_check(game.seen("aim") and not game.seen("bank"), "hints not saved")
	# A broken file must not break the game.
	for junk: String in ["", "{", "[1,2]", "{\"stars\": 5, \"music\": \"loud\", \"wins\": [1]}", "{\"stars\": {\"99\": 3, \"x\": 2, \"1\": 77}}"]:
		var f := FileAccess.open(game.save_path, FileAccess.WRITE)
		f.store_string(junk)
		f.close()
		game.save = {"music": true, "sfx": true, "voice": true, "lang": "", "stars": {}, "wins": {}, "seen": {}}
		game.load_save()
		_check(typeof(game.save.music) == TYPE_BOOL and typeof(game.save.stars) == TYPE_DICTIONARY, "a broken save file got through")
		_check(game.stars(1) <= 3 and game.stars(99) == 0, "a broken save file gave strange stars")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path))
	game.save = keep_save
	game.save_path = keep_path
	game.no_save = keep_flag
	game.lang = keep_lang
	return "progress survives a restart, stars never go down, broken files are ignored"


func _test_texts() -> String:
	var n := 0
	for key: String in Strings.TABLE:
		var pair: Array = Strings.TABLE[key]
		_check(pair.size() == 2 and str(pair[0]) != "" and str(pair[1]) != "", "text \"%s\" is missing a language" % key)
		n += 1
	for chapter: Dictionary in Levels.CHAPTERS:
		_check(Strings.TABLE.has(chapter.key), "no text for %s" % chapter.key)
	for tier: Dictionary in AI.TIERS:
		_check(Strings.TABLE.has("name_" + str(tier.id)), "no name for %s" % tier.id)
	return "%d texts in Chinese and English" % n
