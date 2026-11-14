class_name Bot
extends Node
## Auto-play bot used to smoke-test the levels (developer tool, never active in
## normal play). It runs to the right and reacts to what is in front of it:
## jumps pits, walls, spikes and creatures, waits for moving platforms.
##
##   godot --headless --fixed-fps 60 --path . -- --autoplay [--from=N] [--to=N] --no-save
##
## For every level it prints whether it reached the balloon, how long it took
## and how often it got hurt, then exits with a summary.

const T := 64
const GIVE_UP_AFTER := 240.0

static var results: Array = []

var level: Level
var _p: Player
var _input := {"x": 0.0, "jump": false, "hold": false}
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


func _ready() -> void:
	process_physics_priority = -50          # decide before the player moves
	_p = level.player
	_p.bot_input = _input
	_p.hearts_changed.connect(func(h: int) -> void:
		if h < _last_hearts:
			_hurts += 1
		if h <= 0:
			_deaths += 1
		_last_hearts = h)


func _floorish(x: int, y: int) -> bool:
	var c := level.cell(x, y)
	return c == "#" or c == "=" or c == "~"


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


func _physics_process(delta: float) -> void:
	if _done:
		return
	if level.state == "win":
		_finish(true)
		return
	_time += delta
	if _time > GIVE_UP_AFTER:
		_finish(false)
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
	if level.state != "play":
		return
	var px := _p.global_position.x
	var py := _p.global_position.y
	var cx := int(floor(px / T))
	var cy := int(floor((py - 2.0) / T))

	if px > _best_x + 6.0:
		_best_x = px
		_stuck = 0.0
	else:
		_stuck += delta
	if _stuck > 9.0:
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
	if boss:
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
	var below := _ground_below(cx, cy) or _mover_below(px, py)
	var ahead := _ground_below(cx + 1, cy) or _ground_below(cx + 2, cy)
	if _p.velocity.y > 140.0 and _p.air_jumps > 0 and not below and not ahead:
		_jump(0.5)                                   # falling into a pit: use the second jump
	elif _p.velocity.y > 0.0 and below and not ahead and not _mover_below(px + 150.0, py):
		_input.x = 0.0                               # drop straight down onto the last bit of ground
	# Don't sail into a wall of spikes or a creature on landing - nothing clever, just hold jump.
	if _p.velocity.y < 0.0:
		_input.hold = true


func _boss() -> Boss:
	for e in level.enemies:
		if is_instance_valid(e) and e is Boss and not e.dead and absf(e.global_position.x - _p.global_position.x) < 900.0:
			return e
	return null


func _fight(boss: Boss, px: float, _py: float) -> void:
	var dx := boss.global_position.x - px
	_input.x = signf(dx)
	if _p.is_on_floor():
		if absf(dx) < 190.0:
			_jump(0.6)
	elif absf(dx) < 30.0:
		_input.x = 0.0


func _finish(won: bool) -> void:
	_done = true
	var line := "BOT level %2d %s %-6s %s  time=%5.1fs  hurt=%d  out_of_hearts=%d  unstuck=%d  stars=%d/%d  gems=%d%s" % [
		Game.current_level + 1, Game.level_label(Game.current_level), level.data.name,
		"OK  " if won else "FAIL", _time, _hurts, _deaths, _panics, level.stars_got, level.stars_total,
		(level.gems & 1) + ((level.gems >> 1) & 1) + ((level.gems >> 2) & 1),
		"" if won else "  stopped at column %d" % int(_best_x / T)]
	print(line)
	results.append(won)
	var last := int(Game.debug.get("to", str(Game.level_count()))) - 1
	if Game.current_level >= mini(last, Game.level_count() - 1):
		var ok := results.count(true)
		print("BOT SUMMARY: %d of %d levels completed" % [ok, results.size()])
		get_tree().quit(0 if ok == results.size() else 1)
		return
	Game.current_level += 1
	get_tree().change_scene_to_file.call_deferred(Game.SCENE_LEVEL)
