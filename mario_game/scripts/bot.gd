class_name Bot
extends Node
## The auto-play bot. It runs to the right and reacts to what is in front of it:
## jumps pits, walls, spikes and creatures, waits for moving platforms, swims
## through water by following a flood-fill towards the goal, flies along a path
## in flying stages, throws rice balls when it can, and keeps bouncing on bosses.
##
## Two jobs:
##  * In the game it drives the panda while the helper robot is out (`assist`):
##    then the robot also zaps creatures ahead and, whenever the panda gets
##    stuck or falls, carries it along a path past the trouble - so the level
##    always gets finished.
##  * As a developer tool it smoke-tests the levels (`report`):
##      godot --headless --fixed-fps 60 --path . -- --autoplay [--from=N] [--to=N] --no-save
##      godot --headless --fixed-fps 60 --path . -- --robot [--from=N] [--to=N] --no-save
##    --autoplay plays on its own (a rough measure of difficulty), --robot calls
##    the helper robot at the start of every level (it must finish them all).
##    For every level it prints whether it reached the balloon, how long it took
##    and how often it got hurt, then exits with a summary.

const T := 64
const GIVE_UP_AFTER := 240.0
## Robot: seconds without progress before it carries the panda.
const STUCK_CARRY := 4.0

static var results: Array = []

var level: Level
## Helper-robot mode (zap, carry, never hurt).
var assist := false
## Print a result line when the level ends and move on to the next one (tests).
var report := true
var robot: RobotHelper
var _p: Player
var _input := {"x": 0.0, "jump": false, "hold": false, "fire": false, "down": false}
## Swimming: steps to the goal for every cell that can be swum through.
var _flow := {}
var _stroke := 0.0
var _fire_wait := 0.0
var _time := 0.0
var _best_x := 0.0
var _stuck := 0.0
var _panic := 0.0
var _panics := 0
var _hold := 0.0
var _hurts := 0
var _deaths := 0
var _last_hearts := 3
var _done := false
var _trace_t := 0.0
var _trace_hearts := 3
var _zap_cd := 0.5
var _carry_soon := false
var _carries := 0
var _path_t := 0.0
var _path: Array[Vector2i] = []


func _ready() -> void:
	process_physics_priority = -50          # decide before the player moves
	_p = level.player
	_p.bot_input = _input
	if level.liquid == "water":
		_build_flow()
	_p.hearts_changed.connect(func(h: int) -> void:
		if h < _last_hearts:
			_hurts += 1
		if h <= 0:
			_deaths += 1
		_last_hearts = h)


func _floorish(x: int, y: int) -> bool:
	var c := level.cell(x, y)
	return c == "#" or c == "=" or c == "~" or c == "B"


## Breadth-first distances from the goal over every cell that is not solid, so
## that in water "go to the neighbour with the smaller number" finds the way.
func _build_flow() -> void:
	if level.goal == null:
		return
	var start := Vector2i(int(level.goal.global_position.x / T), int((level.goal.global_position.y - 8.0) / T))
	var todo: Array[Vector2i] = [start]
	_flow[start] = 0
	var at := 0
	while at < todo.size():
		var c := todo[at]
		at += 1
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := c + d
			if n.x < 0 or n.y < 1 or n.x >= level.cols or n.y >= level.rows or _flow.has(n):
				continue
			if level.is_solid(n.x, n.y) or level.cell(n.x, n.y) == "^":
				continue
			# Only swim where there is water (or walk along the route above it).
			if not level.in_water(Vector2(n.x * T + 32.0, n.y * T + 32.0)) and not _floorish(n.x, n.y + 1) \
					and not level.in_water(Vector2(n.x * T + 32.0, (n.y + 1) * T + 32.0)):
				if not (d.y == 0 or d.y == 1):
					continue
			_flow[n] = int(_flow[c]) + 1
			todo.append(n)


## Is there anything to land on in this column, below row y?
func _ground_below(x: int, y: int) -> bool:
	for yy in range(y + 1, level.rows):
		if _floorish(x, yy):
			return level.cell(x, yy - 1) != "^"
	return false


func _mover_under() -> Mover:
	for m in level.movers:
		if absf(m.position.x - _p.global_position.x) < Mover.WIDTH * 0.5 + 16.0 \
				and absf(m.top_y() - _p.global_position.y) < 14.0:
			return m
	return null


## A platform that could catch us somewhere below / ahead.
func _mover_below(px: float, py: float) -> bool:
	for m in level.movers:
		if m.top_y() > py - 8.0 and px > m.position.x - Mover.WIDTH * 0.5 - 150.0 \
				and px < m.position.x + Mover.WIDTH * 0.5 + 40.0:
			return true
	return false


func _jump(hold_time := 0.5) -> void:
	_input.jump = true
	_input.hold = true
	_hold = hold_time


## The level put the panda back after a fall (robot mode): carry it next time round.
func on_fell() -> void:
	_carry_soon = true


func _physics_process(delta: float) -> void:
	if _done:
		return
	if level.state == "win":
		if report:
			_finish(true)
		return
	_time += delta
	if report and _time > GIVE_UP_AFTER:
		_finish(false)
		return
	if robot and robot.carrying:
		_input.x = 0.0
		_input.hold = false
		_input.jump = false
		_best_x = maxf(_best_x, _p.global_position.x)
		_stuck = 0.0
		return
	_hold -= delta
	_input.hold = _hold > 0.0
	if Game.debug.has("trace"):
		_trace_t -= delta
		if _trace_t <= 0.0 or _p.hearts != _trace_hearts:
			_trace_t = 0.25
			_trace_hearts = _p.hearts
			print("  t=%.2f pos=(%.0f,%.0f) cell=(%d,%d) floor=%s vel=(%.0f,%.0f) hearts=%d state=%s stuck=%.1f" % [
				_time, _p.global_position.x, _p.global_position.y, int(_p.global_position.x / T),
				int((_p.global_position.y - 2.0) / T), _p.is_on_floor(), _p.velocity.x, _p.velocity.y,
				_p.hearts, level.state, _stuck])
	_input.x = 0.0
	_input.down = false
	if level.state != "play":
		return
	_shoot_at_things(delta)
	var px := _p.global_position.x
	var py := _p.global_position.y
	var cx := int(floor(px / T))
	var cy := int(floor((py - 2.0) / T))

	if px > _best_x + 6.0:
		_best_x = px
		_stuck = 0.0
	else:
		_stuck += delta
	if assist and _assist(delta, px):
		return
	if _stuck > 9.0 and not _p.swimming:
		_stuck = 0.0
		_panic = 1.5
		_panics += 1
	if _panic > 0.0:
		# Unstick: back off a little, then come back with a big double jump.
		_panic -= delta
		_input.x = -1.0 if _panic > 0.9 else 1.0
		if _panic < 0.9 and (_p.is_on_floor() or (_p.velocity.y > -60.0 and _p.air_jumps > 0)):
			_jump(0.6)
		return

	var boss := _boss()
	if level.form == "fly":
		_fly_path(px, py, delta)
	elif _p.riding > 0.0:
		_fly(cx, cy)
	elif _p.swimming:
		_swim(cx, int(floor((py - 31.0) / T)), px, py, delta)
	elif boss:
		_fight(boss, px, py)
	elif _p.is_on_floor():
		_on_ground(cx, cy, px, py)
	else:
		_in_air(cx, cy, px, py)


func _on_ground(cx: int, cy: int, px: float, py: float) -> void:
	_input.x = 1.0
	# Creatures in the way: hop on them (or over them).
	for e in level.enemies:
		if not is_instance_valid(e) or e.dead:
			continue
		var r := e.get_rect()
		var ahead := r.position.x - (px + Player.HALF_WIDTH)
		if ahead < 105.0 and r.end.x > px - 24.0 and r.end.y > py - 66.0 and r.position.y < py + 8.0:
			_jump()
			return

	var m := _mover_under()
	if m:
		_ride(m, cy, px)
		return

	if level.cell(cx + 1, cy) == "^" or (level.cell(cx + 2, cy) == "^" and px > (cx + 1) * T - 20.0):
		_jump()
		return

	# A wall in front.
	if level.is_solid(cx + 1, cy):
		if level.cell(cx, cy) == "S" or level.cell(cx + 1, cy) == "S":
			return
		var height := 1
		while height < 8 and level.is_solid(cx + 1, cy - height):
			height += 1
		if height >= 3:
			# Too tall to jump: look for an elevator overhead.
			for lift in level.movers:
				if absf(lift.position.x - px) < Mover.WIDTH * 0.5 + 60.0 and lift.top_y() < py - 20.0:
					_input.x = 1.0 if px < lift.position.x - 30.0 else 0.0
					if absf(lift.position.x - px) < Mover.WIDTH * 0.5 - 12.0 and lift.top_y() > py - 150.0:
						_jump()
					return
		_jump()
		return

	# No floor ahead.
	if not _floorish(cx + 1, cy + 1):
		var at_edge := px > (cx + 1) * T - 22.0
		if _ground_below(cx + 1, cy) and not _is_pit_ahead(cx, cy):
			return                                    # just a step down
		# A moving platform to wait for?
		for lift in level.movers:
			var left := lift.position.x - Mover.WIDTH * 0.5
			var reach_x := lift.from_pos.x if lift.from_pos.x < lift.to_pos.x else lift.to_pos.x
			if absf(reach_x - Mover.WIDTH * 0.5 - (cx + 1) * T) < T * 1.5 and absf(lift.from_pos.y - 12.0 - py) < T * 1.2:
				if not at_edge:
					return
				_input.x = 0.0
				if left < px + 46.0 and absf(lift.top_y() - py) < 40.0:
					_input.x = 1.0
					if lift.top_y() < py - 10.0:
						_jump(0.2)
				return
		if at_edge:
			_jump()


## True when walking forward would end in a bottomless pit within the next few columns.
func _is_pit_ahead(cx: int, cy: int) -> bool:
	return not _ground_below(cx + 1, cy)


func _ride(m: Mover, cy: int, px: float) -> void:
	var right_end := m.position.x + Mover.WIDTH * 0.5 - 24.0
	_input.x = 1.0 if px < right_end - 4.0 else 0.0
	if px < right_end - 30.0:
		return
	var ax := int(floor((px + 34.0) / T))
	if level.is_solid(ax, cy):
		if not level.is_solid(ax, cy - 1) and m.from_pos.y == m.to_pos.y:
			_input.x = 1.0
			_jump()
		return
	if _floorish(ax, cy + 1) or _floorish(ax, cy + 2):
		_input.x = 1.0
		return
	# Another platform close by?
	for other in level.movers:
		if other != m and other.position.x > m.position.x:
			var gap := (other.position.x - Mover.WIDTH * 0.5) - px
			if gap < 150.0 and absf(other.top_y() - m.top_y()) < 100.0:
				_input.x = 1.0
				_jump()
				return
	# Ground a short jump away.
	for dx in range(2, 4):
		for dy in range(-1, 3):
			if _floorish(ax + dx - 1, cy + 1 + dy) and not level.is_solid(ax + dx - 1, cy + dy):
				_input.x = 1.0
				_jump()
				return


func _in_air(cx: int, cy: int, px: float, py: float) -> void:
	_input.x = 1.0
	# Stuck against a wall that one jump did not clear: use the second jump at the top.
	if _p.is_on_wall() and _p.velocity.y > -80.0 and _p.air_jumps > 0 and level.is_solid(cx + 1, cy):
		_jump(0.6)
		return
	var below := _ground_below(cx, cy) or _mover_below(px, py)
	var ahead := _ground_below(cx + 1, cy) or _ground_below(cx + 2, cy)
	if _p.velocity.y > 140.0 and _p.air_jumps > 0 and not below and not ahead:
		_jump(0.5)                                   # falling into a pit: use the second jump
	elif _p.velocity.y > 0.0 and below and not ahead and not _mover_below(px + 150.0, py):
		_input.x = 0.0                               # drop straight down onto the last bit of ground
	# Don't sail into a wall of spikes or a creature on landing - nothing clever, just hold jump.
	if _p.velocity.y < 0.0:
		_input.hold = true


## In water: follow the flood-fill numbers downhill, one stroke at a time.
func _swim(cx: int, cy: int, px: float, py: float, delta: float) -> void:
	_stroke -= delta
	var here := Vector2i(cx, cy)
	var best := here
	var best_d: int = _flow.get(here, 1 << 30)
	for d: Vector2i in [Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0)]:
		var n := here + d
		if _flow.has(n) and int(_flow[n]) < best_d:
			best_d = int(_flow[n])
			best = n
	var want := Vector2(best.x * T + 32.0, best.y * T + 32.0)
	var centre := Vector2(px, py - 31.0)
	if best == here:
		want = Vector2(px + 64.0, centre.y)
	# Keep to the middle of the cell when squeezing through a gap.
	_input.x = signf(want.x - centre.x) if absf(want.x - centre.x) > 8.0 else 0.0
	var out_of_water := not level.in_water(want)
	if want.y < centre.y - 6.0 or (best.y == here.y and centre.y > here.y * T + 40.0) or out_of_water:
		if _stroke <= 0.0 and _p.velocity.y > -120.0:
			_jump(0.3)
			_stroke = 0.16
	# Something nasty right ahead: go over it.
	for e in level.enemies:
		if not is_instance_valid(e) or e.dead:
			continue
		var r := e.get_rect()
		if r.position.x - px < 110.0 and r.end.x > px - 20.0 and absf(r.get_center().y - centre.y) < 70.0:
			if r.get_center().y >= centre.y - 10.0 and not level.is_solid(cx, cy - 1) and _stroke <= 0.0:
				_jump(0.3)
				_stroke = 0.16


## In a cloud: keep going right, a few tiles above whatever is below.
func _fly(cx: int, cy: int) -> void:
	_input.x = 1.0
	var blocked := false
	for dx in range(0, 4):
		for dy in range(-1, 3):
			if level.is_solid(cx + dx, cy + dy):
				blocked = true
	var low := false
	for dy in range(1, 4):
		if _floorish(cx, cy + dy) or _floorish(cx + 1, cy + dy):
			low = true
	_input.hold = blocked or low or cy > level.rows - 5
	_hold = 0.1 if _input.hold else 0.0
	if level.goal and absf(level.goal.global_position.x - _p.global_position.x) < 200.0:
		_input.hold = false
		_hold = 0.0
		_input.down = true


## Throws rice balls at whatever is in front, when the panda is able to.
func _shoot_at_things(delta: float) -> void:
	_fire_wait -= delta
	if _fire_wait > 0.0 or not _p.can_shoot():
		return
	var pc := _p.center()
	for e in level.enemies:
		if not is_instance_valid(e) or e.dead or e is Ember:
			continue
		var c := e.center()
		var ahead := (c.x - pc.x) * _p.facing
		if ahead > 30.0 and ahead < 420.0 and absf(c.y - pc.y) < (260.0 if e is Boss else 70.0):
			_input.fire = true
			_fire_wait = 0.35
			return


func _boss() -> Boss:
	for e in level.enemies:
		if is_instance_valid(e) and e is Boss and not e.dead and absf(e.global_position.x - _p.global_position.x) < 900.0:
			return e
	return null


func _fight(boss: Boss, px: float, py: float) -> void:
	var dx := boss.global_position.x - px
	_input.x = signf(dx)
	if boss.is_flying() and boss.global_position.y < py - 200.0:
		# Out of reach: keep moving so the goo it drops misses, and wait for it to land.
		_input.x = 1.0 if fmod(_time, 2.4) < 1.2 else -1.0
		return
	# Shock waves and goo balls coming along the floor: hop over them.
	for node in level.fx_layer.get_children():
		if node is Shot and absf(node.position.x - px) < 110.0 and node.position.y > py - 90.0 and _p.is_on_floor():
			_jump(0.5)
			return
	if _p.is_on_floor():
		if absf(dx) < 190.0 + boss.half_width * 0.5:
			_jump(0.6)
	elif absf(dx) < 30.0:
		_input.x = 0.0
	elif _p.velocity.y > 100.0 and _p.air_jumps > 0 and absf(dx) < boss.half_width + 60.0 \
			and py > boss.global_position.y - boss.height:
		_jump(0.5)                                   # about to land beside it: jump again to get on top


# ------------------------------------------------------------------ robot --

## Robot extras: zap what is ahead, and carry the panda when it is stuck.
## Returns true when it took over this tick.
func _assist(delta: float, px: float) -> bool:
	_zap_cd -= delta
	if robot and _zap_cd <= 0.0:
		var target := _zap_target(px)
		if target:
			robot.zap(target)
			_zap_cd = 1.1 if target is Boss else 0.45
	var fighting := _boss() != null
	var limit := STUCK_CARRY * (3.0 if fighting else 1.0) * (0.75 if level.form == "fly" else 1.0)
	if _carry_soon or _stuck > limit:
		_carry_soon = false
		_stuck = 0.0
		_carry()
		return true
	return false


func _zap_target(px: float) -> Enemy:
	var pc := _p.center()
	var best: Enemy = null
	var best_d := INF
	for e in level.enemies:
		if not is_instance_valid(e) or e.dead or e is Ember or e.frozen > 0.0:
			continue
		var c := e.center()
		var ahead := c.x - px
		if e is Boss:
			if absf(ahead) < 700.0 and e._shield <= 0.0 and absf(c.y - pc.y) < 420.0:
				return e
			continue
		if ahead > -60.0 and ahead < 430.0 and absf(c.y - pc.y) < 230.0 and absf(ahead) < best_d:
			best = e
			best_d = absf(ahead)
	return best


## Picks the panda up and flies it along a path to the next good spot ahead.
func _carry() -> void:
	if robot == null:
		return
	_carries += 1
	var from := _cell_of(_p.global_position)
	var goal := _target_cell()
	var path := find_path(from, goal)
	var points := PackedVector2Array()
	if path.size() >= 2:
		var stop := _drop_index(path, from)
		for i in range(1, stop + 1):
			var c: Vector2i = path[i]
			points.append(Vector2(c.x * T + T * 0.5, (c.y + 1) * T - 1.0))
	else:
		# No way through the grid (should not happen): hop over to solid ground further on.
		var dest := level._air_spot(_p.global_position.x + 6 * T, _p.global_position.y) if level.form == "fly" \
				else level._ground_spot(_p.global_position.x + 6 * T)
		points.append(_p.global_position + Vector2(0, -3 * T))
		points.append(dest + Vector2(0, -3 * T))
		points.append(dest)
	robot.carry(points)


func _cell_of(feet: Vector2) -> Vector2i:
	return Vector2i(int(floor(feet.x / T)), int(floor((feet.y - 20.0) / T)))


## Where the robot is heading: the balloon, or the boss while it is still around.
func _target_cell() -> Vector2i:
	if level.goal and level.goal.active:
		return _cell_of(level.goal.global_position)
	var boss: Boss = null
	for e in level.enemies:
		if is_instance_valid(e) and e is Boss and not e.dead:
			boss = e
	if boss:
		return _cell_of(Vector2(boss._min_x, boss._floor_y))
	if level.goal:
		return _cell_of(level.goal.global_position)
	return Vector2i(level.cols - 2, 1)


## How far along the path to carry: to the furthest safe place to stand within
## a short hop (or to the end).
func _drop_index(path: Array[Vector2i], from: Vector2i) -> int:
	var last := path.size() - 1
	if level.form == "fly":
		return mini(last, 10)
	var best := -1
	for i in range(1, mini(last, 16) + 1):
		var c: Vector2i = path[i]
		if c.x >= from.x + 3 and _standable(c):
			best = i
	if best < 0:
		for i in range(mini(last, 28), 0, -1):
			if _standable(path[i]) and path[i].x > from.x:
				return i
		return mini(last, 16)
	return best


func _standable(c: Vector2i) -> bool:
	return level.is_floor(c.x, c.y + 1) and not level.is_solid(c.x, c.y) and level.cell(c.x, c.y) != "^" \
			and level.cell(c.x, c.y + 1) != "~" and level.is_floor(c.x - 1, c.y + 1) and level.is_floor(c.x + 1, c.y + 1) \
			and not level.in_water(Vector2(c.x * T + 32.0, c.y * T + 32.0)) \
			and not (level.liquid == "lava" and (c.y + 1) * T > level.liquid_y)


## Shortest way through open cells (no rock, spikes or lava) from a to b.
func find_path(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var came := {a: a}
	var todo: Array[Vector2i] = [a]
	var at := 0
	while at < todo.size():
		var c := todo[at]
		at += 1
		if c == b:
			break
		for d: Vector2i in [Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0)]:
			var n := c + d
			if came.has(n) or n.x < 0 or n.y < 0 or n.x >= level.cols or n.y >= level.rows:
				continue
			if level.is_solid(n.x, n.y) or level.cell(n.x, n.y) == "^" \
					or (level.liquid == "lava" and n.y * T + 40.0 > level.liquid_y):
				continue
			came[n] = c
			todo.append(n)
	if not came.has(b):
		return out
	var c := b
	while c != a:
		out.push_front(c)
		c = came[c]
	out.push_front(a)
	return out


## Flying stages: follow a path through the gaps towards the balloon.
func _fly_path(px: float, py: float, delta: float) -> void:
	_path_t -= delta
	var here := _cell_of(Vector2(px, py))
	if _path_t <= 0.0 or _path.is_empty():
		_path_t = 0.35
		_path = find_path(here, _target_cell())
	var centre := Vector2(px, py - Player.HEIGHT * 0.5)
	var want := Vector2(px + 200.0, centre.y)
	if _path.size() > 1:
		var k := mini(3, _path.size() - 1)
		var c: Vector2i = _path[k]
		want = Vector2(c.x * T + T * 0.5, c.y * T + T * 0.5)
	_input.x = signf(want.x - centre.x) if absf(want.x - centre.x) > 10.0 else 0.0
	_input.hold = want.y < centre.y - 12.0
	_hold = 0.05 if _input.hold else 0.0
	_input.down = want.y > centre.y + 12.0


func _finish(won: bool) -> void:
	_done = true
	var line := "BOT level %2d %s %-6s %s  time=%5.1fs  hurt=%d  out_of_hearts=%d  unstuck=%d  stars=%d/%d  gems=%d%s" % [
		Game.current_level + 1, Game.level_label(Game.current_level), level.data.name,
		("ROBOT-OK carried=%d " % _carries if assist else "OK  ") if won else "FAIL", _time, _hurts, _deaths, _panics, level.stars_got, level.stars_total,
		(level.gems & 1) + ((level.gems >> 1) & 1) + ((level.gems >> 2) & 1),
		"" if won else "  stopped at column %d" % int(_best_x / T)]
	print(line)
	results.append(won)
	var last := int(Game.debug.get("to", str(Game.all_count()))) - 1
	if Game.current_level >= mini(last, Game.all_count() - 1):
		var ok := results.count(true)
		print("BOT SUMMARY: %d of %d levels completed" % [ok, results.size()])
		get_tree().quit(0 if ok == results.size() else 1)
		return
	Game.current_level += 1
	get_tree().change_scene_to_file.call_deferred(Game.SCENE_LEVEL)
