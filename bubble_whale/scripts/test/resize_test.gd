extends Node
## Checks that need the real screens (still without a window):
##   godot --headless --fixed-fps 60 --path . -- --resizetest --no-save
##
##   1. every screen is laid out at eight window sizes (phones both ways, a folded
##      and an unfolded foldable, a tablet) and nothing leaves the window
##   2. made-up fingers: only the first one counts, no shot through a button, no
##      second shot while one is flying, the back button, pausing in the background
##   3. a level and a battle are folded and unfolded in the middle of play, and end up
##      exactly like a twin that was never disturbed

const Field = preload("res://scripts/sim/field.gd")
const Battle = preload("res://scripts/sim/battle.gd")
const AI = preload("res://scripts/sim/ai.gd")
const Levels = preload("res://scripts/sim/levels.gd")
const Btn = preload("res://scripts/ui/btn.gd")
const UI = preload("res://scripts/ui/ui.gd")

const SIZES: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(2400, 1080), Vector2i(1080, 2400), Vector2i(904, 2316),
	Vector2i(2208, 1840), Vector2i(1840, 2208), Vector2i(2076, 2152), Vector2i(2048, 1536),
]

var main: Node
var failures := 0
var _problems: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await _run("screens", _test_screens)
	await _run("fingers", _test_fingers)
	await _run("pausing", _test_pausing)
	await _run("folding a level", _test_fold_level)
	await _run("folding a battle", _test_fold_battle)
	print("resizetest: %s" % ("all good" if failures == 0 else "%d FAILED" % failures))
	get_tree().quit(1 if failures > 0 else 0)


func _run(title: String, test: Callable) -> void:
	_problems.clear()
	var note: String = await test.call()
	if _problems.is_empty():
		print("ok      %-16s %s" % [title, note])
	else:
		failures += 1
		print("FAILED  %-16s %s" % [title, note])
		for p in _problems.slice(0, 10):
			print("     ! ", p)


func _check(ok: bool, what: String) -> bool:
	if not ok and not _problems.has(what):
		_problems.append(what)
	return ok


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _resize(size: Vector2i) -> void:
	get_window().size = size
	await _frames(2)


## Waits until the fade between two screens is over.
func _settle() -> void:
	await _frames(3)
	var guard := 0
	while main._busy and guard < 600:
		guard += 1
		await get_tree().process_frame
	await _frames(2)


# ------------------------------------------------------------------ 1 screens

func _buttons(node: Node, out: Array) -> void:
	for child in node.get_children():
		if child is Control and child.get_script() == Btn and child.is_visible_in_tree():
			out.append(child)
		_buttons(child, out)


func _check_layout(what: String, size: Vector2i) -> void:
	var screen: Control = main.screen
	var view := get_viewport().get_visible_rect()
	var u: float = screen.m.u
	var where := "%s at %dx%d" % [what, size.x, size.y]
	var list: Array = []
	_buttons(screen, list)
	_check(not list.is_empty(), "%s: no buttons" % where)
	# How many real pixels one canvas unit is on this window.
	var px := float(size.x) / view.size.x
	for b: Control in list:
		var r := b.get_global_rect()
		_check(view.grow(1.0).encloses(r), "%s: a button is outside the window %s" % [where, r])
		if b.mouse_filter == Control.MOUSE_FILTER_STOP:
			_check(minf(r.size.x, r.size.y) * px >= 64.0 * minf(1.0, float(mini(size.x, size.y)) / 720.0) - 0.5,
				"%s: a button is only %.0f px" % [where, minf(r.size.x, r.size.y) * px])
	for a: Control in list:
		for b: Control in list:
			if a != b and a.get_parent() == b.get_parent() and a.mouse_filter == Control.MOUSE_FILTER_STOP and b.mouse_filter == Control.MOUSE_FILTER_STOP:
				_check(not a.get_global_rect().grow(-2.0).intersects(b.get_global_rect().grow(-2.0)), "%s: two buttons overlap" % where)
	if screen.get("views") != null:
		var views: Array = screen.views
		for v: Node2D in views:
			var frame: Rect2 = v.frame_rect()
			_check(view.grow(1.0).encloses(frame), "%s: a board is outside the window %s" % [where, frame])
			_check(v.unit * px >= 30.0, "%s: bubbles are only %.0f px" % [where, v.unit * px])
		for b: Control in list:
			if b.get_parent() == screen:
				for v: Node2D in views:
					_check(not b.get_global_rect().grow(-2.0).intersects(v.frame_rect()), "%s: a button lies on a board" % where)
		if views.size() == 2:
			var a: Rect2 = views[0].frame_rect()
			var b: Rect2 = views[1].frame_rect()
			_check(not a.intersects(b), "%s: the two boards overlap" % where)
			if screen.m.wide:
				# The fold of an unfolded phone runs down the middle: no board on it.
				var mid := view.size.x * 0.5
				_check(a.end.x <= mid and b.position.x >= mid, "%s: a board lies across the middle" % where)
		for tray: Control in screen.trays:
			_check(view.grow(1.0).encloses(tray.get_global_rect()), "%s: a warning tray is outside the window" % where)
			for v: Node2D in views:
				_check(not tray.get_global_rect().grow(-2.0).intersects(v.frame_rect().grow(-2.0)), "%s: a warning tray covers a board" % where)
		# The whale's launcher keeps clear of the bottom edge.
		var launcher: Vector2 = views[0].to_screen(views[0].launcher())
		_check(launcher.y < view.size.y - 0.5 * views[0].unit, "%s: the launcher touches the bottom edge" % where)
	_check(u >= 1.0, "%s: unit is %.2f" % [where, u])


func _test_screens() -> String:
	var shows := {
		"title": func() -> void: main.show_title(),
		"modes": func() -> void: main.show_modes(),
		"map": func() -> void: main.show_map(),
		"friends": func() -> void: main.show_friends(),
		"level": func() -> void: main.show_level(9),
		"battle": func() -> void: main.show_battle(1),
	}
	var count := 0
	for what: String in shows:
		shows[what].call()
		await _settle()
		for size in SIZES:
			await _resize(size)
			_check_layout(what, size)
			count += 1
			if what == "level" or what == "battle":
				# The pause panel and the result panels on top.
				main.screen.open_menu()
				await _frames(2)
				_check_layout(what + " paused", size)
				main.screen._close_menu()
				await _frames(1)
		# With a camera hole and a gesture bar eating into the screen.
		UI.test_inset = PackedFloat32Array([60.0, 30.0, 0.0, 24.0])
		for size: Vector2i in [SIZES[1], SIZES[3]]:
			await _resize(size)
			main.screen.relayout()
			await _frames(1)
			_check_layout(what + " with cut-outs", size)
			var safe: Rect2 = main.screen.m.safe
			var list: Array = []
			_buttons(main.screen, list)
			for b: Control in list:
				if b.get_parent() == main.screen:
					_check(safe.grow(1.0).encloses(b.get_global_rect()), "%s: a button is under a cut-out" % what)
			count += 1
		UI.test_inset = PackedFloat32Array()
		await _resize(SIZES[0])
	for kind: String in ["levelwin", "win", "again"]:
		if kind == "levelwin":
			main.show_level(3)
		else:
			main.show_battle(0)
		await _settle()
		main.screen._debug_panel(kind)
		for size in SIZES:
			await _resize(size)
			_check_layout(kind, size)
			count += 1
	await _resize(SIZES[0])
	return "%d layouts at %d window sizes" % [count, SIZES.size()]


# ------------------------------------------------------------------ 2 fingers

func _touch(index: int, at: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = at
	e.pressed = down
	Input.parse_input_event(e)
	await _frames(2)


func _drag(index: int, at: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = at
	Input.parse_input_event(e)
	await _frames(2)


func _wait_ready(field: Field) -> void:
	var guard := 0
	while field.phase != Field.READY and field.phase != Field.CLEARED and guard < 600:
		guard += 1
		await get_tree().process_frame


func _test_fingers() -> String:
	main.show_level(9)
	await _settle()
	var screen: Control = main.screen
	var field: Field = screen.field
	var v: Node2D = screen.views[0]
	var up: Vector2 = v.to_screen(v.launcher() + Vector2(-1.0, -4.0))
	var side: Vector2 = v.to_screen(v.launcher() + Vector2(2.5, -3.0))

	# One finger: press shows the line, drag moves it, letting go shoots once.
	await _touch(0, up, true)
	_check(screen._aiming and v._aim_shown, "a finger on the board does not show the aim line")
	var first: float = screen._angle
	await _drag(0, side)
	_check(absf(screen._angle - first) > 0.2, "dragging does not move the aim")
	_check(field.shots == 0, "a shot went off before the finger let go")
	# A second finger comes down, moves and goes: nothing changes.
	var held: float = screen._angle
	await _touch(1, up, true)
	await _drag(1, v.to_screen(v.launcher() + Vector2(-3.0, -2.0)))
	_check(is_equal_approx(screen._angle, held), "a second finger moved the aim")
	await _touch(1, up, false)
	_check(field.shots == 0 and screen._aiming, "lifting a second finger fired or stopped the aim")
	var promise: Dictionary = field.aim(screen._angle)
	await _touch(0, side, false)
	_check(field.shots == 1, "letting go did not shoot exactly once (%d)" % field.shots)
	_check(field.phase == Field.FLYING and field.flight.cell == promise.cell, "the shot is not the one the line showed")
	# Tapping again while it flies does nothing.
	await _touch(0, up, true)
	await _touch(0, up, false)
	_check(field.shots == 1, "a second shot went off while the first was flying")
	await _wait_ready(field)

	# Letting go on the whale takes the shot back.
	await _touch(0, up, true)
	var below: Vector2 = v.to_screen(v.launcher() + Vector2(0.2, 1.6))
	await _drag(0, below)
	await _touch(0, below, false)
	_check(field.shots == 1, "letting go on the whale still shot")

	# The next bubble: a tap swaps, and does not shoot.
	var cur := field.cur
	var nxt := field.nxt
	if cur != nxt:
		var spot: Vector2 = v.to_screen(v.next_spot())
		await _touch(0, spot, true)
		await _touch(0, spot, false)
		_check(field.cur == nxt and field.nxt == cur, "tapping the next bubble did not swap")
		_check(field.shots == 1, "tapping the next bubble shot")

	# A button: no shot through it.
	var menu: Control = screen._menu
	var at := menu.get_global_rect().get_center()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = at
	click.global_position = at
	click.pressed = true
	Input.parse_input_event(click)
	await _frames(2)
	var release: InputEventMouseButton = click.duplicate()
	release.pressed = false
	Input.parse_input_event(release)
	await _frames(3)
	_check(field.shots == 1, "pressing a button shot a bubble")
	_check(screen._panel != null and get_tree().paused, "the pause button did not open the pause panel")
	# With the panel open the board does not listen.
	await _touch(0, up, true)
	await _touch(0, up, false)
	_check(field.shots == 1, "a shot went off behind the pause panel")
	screen._close_menu()
	await _frames(2)
	_check(not get_tree().paused and screen._panel == null, "closing the pause panel did not carry on")

	# A real mouse works like one finger.
	var motion := InputEventMouseMotion.new()
	motion.position = up
	motion.global_position = up
	Input.parse_input_event(motion)
	await _frames(2)
	_check(v._aim_shown, "moving the mouse over the board does not show the line")
	click.position = up
	click.global_position = up
	click.pressed = true
	Input.parse_input_event(click)
	await _frames(2)
	release = click.duplicate()
	release.pressed = false
	Input.parse_input_event(release)
	await _frames(2)
	_check(field.shots == 2, "a mouse click did not shoot once (%d)" % field.shots)
	await _wait_ready(field)

	# The Android back button: first the pause panel, then back to the map.
	main.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(2)
	_check(main.screen == screen and screen._panel != null, "back did not open the pause panel")
	main.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _settle()
	_check(main.screen != screen and main.screen.get_script().resource_path.ends_with("map.gd"), "back did not lead to the map")
	_check(not get_tree().paused, "the game stayed paused after leaving")
	main.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _settle()
	_check(main.screen.get_script().resource_path.ends_with("modes.gd"), "back on the map did not lead to the two modes")
	main.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _settle()
	_check(main.screen.get_script().resource_path.ends_with("title.gd"), "back did not lead to the title")
	return "first finger only, one shot at a time, buttons do not shoot, back goes one screen back"


func _test_pausing() -> String:
	main.show_battle(1)
	await _settle()
	var screen: Control = main.screen
	var guard := 0
	while screen.state != "play" and guard < 600:
		guard += 1
		await get_tree().process_frame
	await _frames(20)
	main.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _frames(1)
	var t: float = screen.battle.time
	var steps: int = screen.steps
	_check(get_tree().paused, "the game does not pause when the app loses focus")
	await _frames(40)
	_check(screen.battle.time == t and screen.steps == steps, "the battle went on in the background")
	# Folding while paused still lays the screen out.
	var layouts: int = screen.layouts
	await _resize(SIZES[5])
	_check(screen.layouts > layouts, "no new layout while paused")
	_check_layout("paused battle", SIZES[5])
	main.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	await _frames(10)
	_check(not get_tree().paused and screen.battle.time > t, "the battle does not carry on when the app is back")
	# Android's own pause works the same way.
	main.notification(NOTIFICATION_APPLICATION_PAUSED)
	await _frames(1)
	_check(get_tree().paused, "the game does not pause when Android pauses the app")
	main.notification(NOTIFICATION_APPLICATION_RESUMED)
	await _frames(2)
	_check(not get_tree().paused, "the game does not resume")
	await _resize(SIZES[0])
	return "focus lost: the battle clock stands still; back in front: it goes on"


# ------------------------------------------------------------------ 3 folding in the middle of play

func _view_matches(what: String, screen: Control) -> void:
	for v: Node2D in screen.views:
		_check(v.mirror.equals(v.field.board), "%s: the picture and the board differ" % what)
		_check(v.sprites.size() == v.field.board.count(), "%s: %d bubbles drawn, %d on the board" % [what, v.sprites.size(), v.field.board.count()])
		for cell: Vector2i in v.sprites:
			var s: Sprite2D = v.sprites[cell]
			if not is_instance_valid(s):
				_check(false, "%s: a drawn bubble is gone" % what)
				continue
			_check(int(s.get_meta("color")) == v.field.board.get_cell(cell), "%s: a bubble has the wrong colour" % what)


func _test_fold_level() -> String:
	var stamp := _save_stamp()
	main.show_level(12)
	await _settle()
	var screen: Control = main.screen
	var field: Field = screen.field
	var twin := Field.new()
	twin.setup(Levels.side_config(12))
	var bot_seen := 0
	var shots := 0
	var folds := 0
	var seen_steps: int = screen.steps
	var frame := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	while field.phase != Field.CLEARED and frame < 6000:
		frame += 1
		if field.phase == Field.READY and twin.phase == Field.READY:
			var plan := AI.choose(field, false)
			# A slightly wild hand, so there is more to see.
			var angle := float(plan.angle) + rng.randf_range(-0.12, 0.12)
			_check(twin.fire(angle) == screen.shoot(angle), "one of the twins could not shoot")
			shots += 1
		# Fold, unfold, turn: while a bubble flies, while pops play, any time.
		if frame % 23 == 0:
			var cells: PackedInt32Array = field.board.cells.duplicate()
			var phase := field.phase
			var flight: Dictionary = field.flight.duplicate()
			get_window().size = SIZES[folds % SIZES.size()]
			folds += 1
			_check(field == screen.field and field.board.cells == cells and field.phase == phase and field.flight == flight,
				"folding changed the level")
		await get_tree().process_frame
		while seen_steps < screen.steps:
			seen_steps += 1
			twin.advance(screen.last_delta)
			twin.events.clear()
		if frame % 10 == 0:
			_check(twin.board.cells == field.board.cells and twin.phase == field.phase and twin.cur == field.cur and twin.nxt == field.nxt,
				"after %d folds the level differs from its undisturbed twin" % folds)
			_view_matches("level", screen)
	_check(field.phase == Field.CLEARED, "the level was not finished")
	await _frames(100)
	_check(screen._panel != null and screen._panel_kind == "levelwin", "no celebration after the last bubble")
	_check(Game.stars(12) >= 1, "the finished level earned no star")
	_check(not Game.no_save or _save_stamp() == stamp, "a --no-save run touched the save file")
	await _resize(SIZES[0])
	return "%d shots, folded %d times, identical to its twin all the way" % [shots, folds]


func _save_stamp() -> int:
	return FileAccess.get_modified_time(Game.SAVE_PATH) if FileAccess.file_exists(Game.SAVE_PATH) else -1


func _test_fold_battle() -> String:
	var seed_value := 4242
	main.show_battle(2)
	await _settle()
	# The screen picked its own bubbles; start again with known ones.
	var screen: Control = main.screen
	screen.seed_value = seed_value
	screen.battle = Battle.new()
	screen.battle.setup(2, seed_value)
	screen.field = screen.battle.sides[0]
	screen.bot = AI.new()
	screen.bot.setup(2, hash([seed_value, "bot"]))
	for i in 2:
		var old: Node2D = screen.views[i]
		var fresh: Node2D = load("res://scripts/view/board_view.gd").new()
		screen._boards.add_child(fresh)
		fresh.setup(screen.battle.sides[i], old.who, i == 0, false)
		screen.views[i] = fresh
		screen.trays[i].field = screen.battle.sides[i]
		old.queue_free()
	screen.relayout()
	var me := AI.new()
	me.setup(1, 77)
	screen._demo = me
	# The twins: the same round, never folded, never drawn.
	var twin := Battle.new()
	twin.setup(2, seed_value)
	var twin_bot := AI.new()
	twin_bot.setup(2, hash([seed_value, "bot"]))
	var twin_me := AI.new()
	twin_me.setup(1, 77)
	var seen_steps: int = screen.steps
	var folds := 0
	var frame := 0
	var warned := 0
	var cancelled_sum := 0
	while not screen.battle.over and frame < 30000:
		frame += 1
		if frame % 37 == 0 and screen.state == "play":
			var before: Array = _snapshot(screen.battle)
			get_window().size = SIZES[folds % SIZES.size()]
			folds += 1
			_check(_snapshot(screen.battle) == before, "folding changed the battle")
		await get_tree().process_frame
		while seen_steps < screen.steps:
			seen_steps += 1
			var dt: float = screen.last_delta
			twin_me.update(twin.sides[0], dt)
			twin_bot.update(twin.sides[1], dt)
			twin.advance(dt)
			for side in twin.sides:
				side.events.clear()
		if frame % 20 == 0:
			_check(_snapshot(screen.battle) == _snapshot(twin), "after %d folds the battle differs from its undisturbed twin (%.1f s)" % [folds, twin.time])
			_view_matches("battle", screen)
			if _problems.size() > 3:
				break
		warned = maxi(warned, screen.battle.sides[0].stats.received + screen.battle.sides[1].stats.received)
	cancelled_sum = screen.battle.sides[0].stats.cancelled + screen.battle.sides[1].stats.cancelled
	_check(screen.battle.over, "the battle did not end")
	_check(twin.over and twin.winner == screen.battle.winner, "the twin ended differently")
	await _frames(120)
	_check(screen._panel != null and (screen._panel_kind == "win" or screen._panel_kind == "again"), "no result panel after the battle")
	var note := "%.0f s round, folded %d times, %d bubbles sent, %d cancelled, identical to its twin all the way" % [twin.time, folds, warned, cancelled_sum]
	await _resize(SIZES[0])
	return note


func _snapshot(battle: Battle) -> Array:
	var out: Array = [snappedf(battle.time, 0.0001), battle.over, battle.winner]
	for side in battle.sides:
		var waiting: Array = []
		for batch: Dictionary in side.incoming:
			waiting.append([int(batch.n), snappedf(float(batch.t), 0.0001)])
		out.append([side.board.cells.duplicate(), side.board.parity, side.phase, side.cur, side.nxt, side.shots, waiting, side.pending_rows, side.rows_pushed, side.flight.get("cell", Vector2i(-9, -9))])
	return out
