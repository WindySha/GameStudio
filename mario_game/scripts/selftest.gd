class_name SelfTest
extends Node
## Scripted checks of the game rules (developer tool):
##
##   godot --headless --fixed-fps 60 --path . -- --selftest --no-save
##
## It loads a few levels, puts the panda in the right spot and checks that the
## power-ups, bricks, rice balls, clouds, water, lava, bosses and bonus chests
## do what they should. Prints one line per check and exits with 1 on failure.

const T := 64

static var running := false

var _level: Level
var _p: Player
var _input := {"x": 0.0, "jump": false, "hold": false, "fire": false, "down": false}
var _failed := 0
var _count := 0


func _ready() -> void:
	running = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _check(what: String, ok: bool, detail := "") -> void:
	_count += 1
	if not ok:
		_failed += 1
	print("TEST %-4s %s%s" % ["ok" if ok else "FAIL", what, ("  (" + detail + ")") if detail != "" else ""])


func _wait(seconds: float) -> void:
	var ticks := int(ceil(seconds * Engine.physics_ticks_per_second))
	for i in ticks:
		await get_tree().physics_frame


func _load(level: int, power := 0) -> void:
	Game.current_level = level
	Game.carry_power = power
	get_tree().paused = false
	get_tree().change_scene_to_file(Game.SCENE_LEVEL)
	await get_tree().process_frame
	await get_tree().process_frame
	_level = get_tree().current_scene as Level
	_p = _level.player
	_p.bot_input = _input
	_input.x = 0.0
	_input.hold = false
	await _wait(0.2)


## First cell holding `ch`, searching from the left.
func _find(ch: String) -> Vector2i:
	for x in _level.cols:
		for y in _level.rows:
			if _level.cell(x, y) == ch:
				return Vector2i(x, y)
	return Vector2i(-1, -1)


func _stand_at(cell: Vector2i, dx := 0.0) -> void:
	_p.teleport(Vector2(cell.x * T + T * 0.5 + dx, (cell.y + 1) * T))


func _first_level(test: Callable) -> int:
	for i in Game.all_count():
		if test.call(LevelData.LEVELS[i]):
			return i
	return 0


func _run() -> void:
	await get_tree().process_frame
	_check("120 levels: 100 story + 20 bonus", Game.level_count() == 100 and Game.all_count() == 120,
			"%d + %d" % [Game.level_count(), Game.all_count() - Game.level_count()])
	var bosses := 0
	for i in Game.level_count():
		if int(LevelData.LEVELS[i].get("boss", 0)) > 0:
			bosses += 1
			if i % 5 != 4:
				bosses = -999
	_check("every 5th level is a boss level", bosses == 20, str(bosses))
	_check("boss health grows, the last boss has most", Boss.hp_for(1) == 3 and Boss.hp_for(20) > Boss.hp_for(19)
			and Boss.hp_for(19) >= Boss.hp_for(10), "%d .. %d .. %d" % [Boss.hp_for(1), Boss.hp_for(10), Boss.hp_for(20)])

	# --- save data from version 1.0 moves to the right worlds
	var keep: Dictionary = Game.save.duplicate(true)
	Game.save.levels = {"0": {"gems": 7, "stars": 9}, "7": {"gems": 1, "stars": 3}, "24": {"gems": 2, "stars": 1}}
	Game.save.unlocked = 25
	Game._migrate_v1()
	_check("old saves keep their progress", Game.save.levels.has("0") and Game.save.levels.has("12")
			and Game.save.levels.has("54") and int(Game.save.unlocked) == 56, str(Game.save.levels.keys()) + " unlocked " + str(Game.save.unlocked))
	Game.save = keep

	# --- grow mushroom, getting hurt
	await _load(1)
	_stand_at(_find("M"))
	await _wait(0.2)
	_check("mushroom makes the panda big", _p.power == Player.Power.BIG)
	_p.hurt(_p.global_position + Vector2(50, 0))
	_check("a hit shrinks instead of costing a heart", _p.power == Player.Power.NONE and _p.hearts == 3)
	_p.invincible = 0.0
	_p.hurt(_p.global_position + Vector2(50, 0))
	_check("the next hit costs a heart", _p.hearts == 2)
	_p.set_power(Player.Power.BIG)
	_p.collect_power(Player.Power.BIG)
	_check("a spare mushroom goes into the pocket", Game.item_count(Player.Power.BIG) == 1)
	_p.set_power(Player.Power.NONE)
	_p.use_item(Player.Power.BIG)
	_check("...and can be used later", _p.power == Player.Power.BIG and Game.item_count(Player.Power.BIG) == 0)

	# --- bricks
	await _load(2)
	var brick := _find("B")
	var before := _level.bricks.size()
	_stand_at(Vector2i(brick.x, brick.y + 3))
	await _wait(0.1)
	_input.jump = true
	_input.hold = true
	await _wait(0.7)
	_check("a small panda cannot break bricks", _level.bricks.size() == before)
	_p.set_power(Player.Power.BIG)
	_stand_at(Vector2i(brick.x, brick.y + 3))
	await _wait(0.1)
	_input.jump = true
	await _wait(0.7)
	_input.hold = false
	_check("a big panda smashes them and finds a star", _level.bricks.size() < before and _level.stars_got >= 1,
			"%d -> %d bricks" % [before, _level.bricks.size()])

	# --- rice balls
	await _load(0, Player.Power.SHOOT)
	var slime: Enemy = null
	for e in _level.enemies:
		if e.kind == "slime":
			slime = e
			break
	_p.teleport(slime.global_position + Vector2(-200, 0))
	_p.facing = 1
	await _wait(0.1)
	_input.fire = true
	await _wait(1.0)
	_check("rice balls knock out a slime", not is_instance_valid(slime) or slime.dead)
	_p.set_power(Player.Power.NONE)
	_input.fire = true
	await _wait(0.2)
	_check("no rice balls without the power-up", _level.bullets == 0)

	# --- gliding
	_p.set_power(Player.Power.GLIDE)
	_p.teleport(_p.global_position + Vector2(0, -400))
	_input.hold = true
	await _wait(0.6)
	_check("holding jump with the leaf floats down slowly", _p.gliding and _p.velocity.y <= Player.GLIDE_FALL + 1.0,
			"falling at %.0f" % _p.velocity.y)
	_input.hold = false
	await _wait(0.3)
	_check("letting go drops normally", _p.velocity.y > Player.GLIDE_FALL + 50.0 or _p.is_on_floor(), "falling at %.0f" % _p.velocity.y)

	# --- cloud riders
	await _load(_first_level(func(lv: Dictionary) -> bool: return "\n".join(lv.map).contains("c")))
	var rider: Rider = null
	for e in _level.enemies:
		if e is Rider:
			rider = e
			break
	_p.teleport(rider.origin + Vector2(-150, 220))
	var shots := 0
	for i in 40:
		await _wait(0.1)
		for node in _level.fx_layer.get_children():
			if node is Shot:
				shots += 1
		if shots > 0:
			break
	_check("a cloud rider throws things", shots > 0)
	rider.die()
	await _wait(0.1)
	var cloud: CloudRide = null
	for node in _level._world.get_children():
		if node is CloudRide:
			cloud = node
	_check("defeating it leaves its cloud behind", cloud != null)
	if cloud:
		_p.teleport(cloud.position + Vector2(0, 20), 3.0)
		await _wait(0.15)
		_check("touching the cloud climbs in", _p.riding > 0.0)
		var y0 := _p.global_position.y
		_input.hold = true
		await _wait(0.6)
		_input.hold = false
		_check("holding jump flies up", _p.global_position.y < y0 - 60.0, "%.0f px" % (y0 - _p.global_position.y))
		_check("the rider can throw rice balls", _p.can_shoot())
		_p.invincible = 0.0
		_p.hurt(_p.global_position + Vector2(40, 0))
		_check("a hit pops the cloud but spares the hearts", _p.riding <= 0.0 and _p.hearts == 3)

	# --- water
	await _load(_first_level(func(lv: Dictionary) -> bool: return lv.get("ceiling", false)))
	await _wait(0.3)
	_check("sea levels: the panda swims", _p.swimming)
	var depth := _p.global_position.y
	for i in 6:
		_input.jump = true
		await _wait(0.2)
	_check("strokes swim upwards", _p.global_position.y < depth - 80.0, "%.0f px" % (depth - _p.global_position.y))
	await _load(_first_level(func(lv: Dictionary) -> bool: return lv.get("liquid", "") == "water" and not lv.get("ceiling", false)))
	_check("pond levels: dry at the start", not _p.swimming)

	# --- lava
	await _load(_first_level(func(lv: Dictionary) -> bool: return lv.get("liquid", "") == "lava"))
	var ember := _find("u")
	_check("lava level has embers", ember.x >= 0)
	await _wait(0.5)
	var safe := _p.global_position
	_p.teleport(Vector2(ember.x * T + 32.0, _level.liquid_y - 20.0))
	await _wait(0.5)
	_check("lava costs a heart and puts the panda back", _p.hearts == 2 and _p.global_position.distance_to(safe) < 200.0,
			"hearts %d" % _p.hearts)

	# --- bosses
	await _load(4)
	var boss: Boss = _level._boss
	_check("world 1 boss needs 3 hits", boss != null and boss.hp == 3)
	await _load(99)
	boss = _level._boss
	_check("final boss needs 9 hits", boss != null and boss.hp == 9 and boss.tier == 20)
	_p.teleport(boss.global_position + Vector2(-400, 0), 999.0)
	for i in 6:
		boss._shield = 0.0
		boss.hit_by_bullet()
	await _wait(6.0)
	_check("with 3 hits left it takes to the air", boss.is_flying() or boss._state == "tired", boss._state)
	for i in 3:
		boss._shield = 0.0
		boss.hit_by_bullet()
	await _wait(1.5)
	_check("beating it brings the balloon", _level.goal.active)

	# --- bonus stage
	var bonus := Game.bonus_level(0)
	_check("bonus stage is locked without gems", not Game.is_unlocked(bonus) or Game.world_gems(0) >= Game.BONUS_GEMS)
	await _load(bonus)
	var had := Game.item_count(Player.Power.BIG) + Game.item_count(Player.Power.SHOOT) + Game.item_count(Player.Power.GLIDE)
	_stand_at(_find("T"))
	await _wait(0.3)
	var has := Game.item_count(Player.Power.BIG) + Game.item_count(Player.Power.SHOOT) + Game.item_count(Player.Power.GLIDE)
	_check("the treasure chest gives power-ups", has == had + 2, "%d -> %d" % [had, has])

	print("SELFTEST: %d of %d checks passed" % [_count - _failed, _count])
	get_tree().quit(1 if _failed > 0 else 0)
