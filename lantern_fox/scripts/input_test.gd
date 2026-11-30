extends Node
## Debug (--inputtest): plays with made-up fingers and a made-up mouse on the real play
## screen, to check what a test without a screen cannot: that two hands work at the same
## time, that every kind of thing answers to a touch, and that the fox minds the edge.

const Sim = preload("res://scripts/sim/sim.gd")

var main: Node
var fails := 0


func _ready() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _touch(index: int, pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = pos
	e.pressed = pressed
	Input.parse_input_event(e)


func _drag(index: int, from: Vector2, to: Vector2, steps := 14) -> void:
	var last := from
	for i in range(1, steps + 1):
		var e := InputEventScreenDrag.new()
		e.index = index
		e.position = from.lerp(to, float(i) / steps)
		e.relative = e.position - last
		last = e.position
		Input.parse_input_event(e)
		await _frames(1)


func _check(what: String, ok: bool) -> void:
	print("  %s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		fails += 1


## How many labels with some text there are under a node.
func _lines(root: Node) -> int:
	if root == null:
		return 0
	var n := 0
	for l in root.find_children("*", "Label", true, false):
		if (l as Label).text.strip_edges() != "":
			n += 1
	return n


## A place on the right-hand half of the screen with nothing under the finger.
func _empty_spot(play: Node, size: Vector2) -> Vector2:
	for cand: Vector2 in [Vector2(0.7, 0.94), Vector2(0.6, 0.95), Vector2(0.94, 0.5), Vector2(0.8, 0.2), Vector2(0.56, 0.2), Vector2(0.94, 0.3)]:
		var q: Vector2 = cand * size
		if play.view.pick(q, 64.0).is_empty() and q.distance_to(play._jump_centre()) > 110.0 and not play._over_hud(q):
			return q
	return Vector2.ZERO


func _open(number: int) -> Node:
	main.show_level(number)
	await _frames(50)
	return main.screen


func _run() -> void:
	await _frames(5)
	# --- island 1: stick, edge, two hands at once, jump
	var play: Node = await _open(1)
	var sim: Sim = play.sim
	var view: Node3D = play.view
	var size: Vector2 = play.get_viewport_rect().size
	print("input test, screen %s" % size)
	var stick := Vector2(170, size.y - 160)
	_touch(0, stick, true)
	await _drag(0, stick, stick + Vector2(120, 0))
	await _frames(100)
	_check("the stick walks the fox to the right (x = %.2f)" % sim.hero.pos.x, sim.hero.pos.x > 2.3)
	_check("the fox stops at the edge instead of walking off (falls = %d)" % sim.falls, sim.falls == 0 and sim.hero.pos.x < 3.2)
	var s: Sim.Stone = sim.stones[0]
	var from: Vector2 = view.screen_of(s.pos() + Vector3(0.5, 0.5, 0.5))
	var to: Vector2 = view.screen_of(Vector3(s.path[1]) + Vector3(0.5, 0.5, 0.5))
	_touch(1, from, true)
	await _drag(1, from, to)
	_check("a second finger holds the stone while the first keeps the stick", s.held and play._stick_id == 0 and play._spirit_id == 1)
	_touch(1, to, false)
	await _frames(30)
	_check("the stone was dragged to its middle stop (t = %.2f)" % s.t, absf(s.t - 1.0) < 0.01)
	_touch(0, stick + Vector2(120, 0), false)
	await _frames(5)
	var y0 := sim.hero.pos.y
	_touch(2, play._jump_centre(), true)
	await _frames(9)
	_check("the jump button makes the fox jump (y %.2f -> %.2f)" % [y0, sim.hero.pos.y], sim.hero.pos.y > y0 + 0.3)
	_touch(2, play._jump_centre(), false)
	await _frames(40)
	# The mouse drags the stone back.
	from = view.screen_of(s.pos() + Vector3(0.5, 0.5, 0.5))
	to = view.screen_of(Vector3(s.path[2]) + Vector3(0.5, 0.5, 0.5))
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = from
	click.pressed = true
	Input.parse_input_event(click)
	await _frames(2)
	for i in range(1, 13):
		var motion := InputEventMouseMotion.new()
		motion.position = from.lerp(to, i / 12.0)
		Input.parse_input_event(motion)
		await _frames(1)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.position = to
	up.pressed = false
	Input.parse_input_event(up)
	await _frames(30)
	_check("the mouse drags the stone back (t = %.2f)" % s.t, absf(s.t - 2.0) < 0.01)

	# --- island 1 again: turning the view
	play = await _open(1)
	sim = play.sim
	view = play.view
	s = sim.stones[0]
	var spot := _empty_spot(play, size)
	_check("there is empty space for a finger to turn the view", spot != Vector2.ZERO)
	_touch(0, spot, true)
	await _frames(2)
	_touch(0, spot, false)
	await _frames(5)
	_check("a tap on empty space leaves the view alone (yaw = %.3f)" % view.yaw, absf(view.yaw) < 0.001 and absf(view.pitch - view.PITCH) < 0.001)
	_touch(0, spot, true)
	await _drag(0, spot, spot + Vector2(-size.x * 0.2, 0), 16)
	_touch(0, spot + Vector2(-size.x * 0.2, 0), false)
	await _frames(20)
	_check("dragging over empty space turns the island (yaw = %.2f)" % view.yaw, view.yaw > 0.45 and view.yaw < 0.75)
	# Nearly square to the island, the view clicks into place when let go.
	var rest: float = (PI * 0.5 - 0.07 - view.yaw) * size.x / play.LOOK_TURN
	_touch(0, spot, true)
	await _drag(0, spot, spot + Vector2(-rest - 10.0, 0), 16)
	_touch(0, spot + Vector2(-rest - 10.0, 0), false)
	await _frames(60)
	_check("let go near a square view, it settles on it (yaw = %.3f)" % view.yaw, absf(view.yaw - PI * 0.5) < 0.005)
	# From the right-hand side, "up" on the stick still walks away from the player.
	var fox0: Vector2 = view.screen_of(sim.hero.pos)
	var x0 := sim.hero.pos.x
	var z0 := sim.hero.pos.z
	_touch(0, stick, true)
	await _drag(0, stick, stick + Vector2(0, -120))
	await _frames(25)
	var fox1: Vector2 = view.screen_of(sim.hero.pos)
	_check("in the turned view the stick pushed up walks up the screen (x %.2f -> %.2f, z %.2f -> %.2f)" % [x0, sim.hero.pos.x, z0, sim.hero.pos.z],
		sim.hero.pos.x < x0 - 0.5 and absf(sim.hero.pos.z - z0) < 0.2 and fox1.y < fox0.y - 20.0 and absf(fox1.x - fox0.x) < 30.0)
	_touch(0, stick + Vector2(0, -120), false)
	await _frames(5)
	# The round button turns a quarter at a time.
	var button: Vector2 = play._turn_btn.get_global_rect().get_center()
	_touch(0, button, true)
	await _frames(3)
	_touch(0, button, false)
	await _frames(70)
	_check("the turn button goes on to the next quarter (yaw = %.3f)" % view.yaw, absf(view.yaw - PI) < 0.005)
	# Seen from behind, the stone still follows the finger along its rail.
	from = view.screen_of(s.pos() + Vector3(0.5, 0.5, 0.5))
	to = view.screen_of(Vector3(s.path[0]) + Vector3(0.5, 0.5, 0.5))
	_touch(1, from, true)
	await _drag(1, from, to, 40)
	_touch(1, to, false)
	await _frames(30)
	_check("seen from behind, the stone is dragged to its first stop (t = %.2f)" % s.t, absf(s.t) < 0.01)
	# The right mouse button turns the view from anywhere.
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_RIGHT
	press.position = size * 0.5
	press.pressed = true
	Input.parse_input_event(press)
	await _frames(2)
	for i in range(1, 13):
		var motion2 := InputEventMouseMotion.new()
		motion2.position = size * 0.5 + Vector2(size.x * 0.1 * i / 12.0, size.y * 0.1 * i / 12.0)
		Input.parse_input_event(motion2)
		await _frames(1)
	var lift := InputEventMouseButton.new()
	lift.button_index = MOUSE_BUTTON_RIGHT
	lift.position = size * 0.6
	lift.pressed = false
	Input.parse_input_event(lift)
	await _frames(20)
	_check("the right mouse button turns and tips the view (yaw = %.2f, pitch = %.2f)" % [view.yaw, view.pitch], view.yaw < PI - 0.2 and view.pitch > view.PITCH + 0.08)
	# The left mouse button does the same on empty space, and C brings the front back.
	spot = _empty_spot(play, size)
	press = InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = spot
	press.pressed = true
	Input.parse_input_event(press)
	await _frames(2)
	var yaw_before: float = view.yaw
	for i in range(1, 9):
		var motion3 := InputEventMouseMotion.new()
		motion3.position = spot + Vector2(-60.0 * i / 8.0, 0)
		Input.parse_input_event(motion3)
		await _frames(1)
	lift = InputEventMouseButton.new()
	lift.button_index = MOUSE_BUTTON_LEFT
	lift.position = spot + Vector2(-60, 0)
	lift.pressed = false
	Input.parse_input_event(lift)
	await _frames(5)
	_check("the left mouse button turns the view on empty space (yaw %.2f -> %.2f)" % [yaw_before, view.yaw], view.yaw > yaw_before + 0.05)
	var key := InputEventKey.new()
	key.keycode = KEY_C
	key.pressed = true
	Input.parse_input_event(key)
	await _frames(2)
	key = InputEventKey.new()
	key.keycode = KEY_C
	key.pressed = false
	Input.parse_input_event(key)
	await _frames(90)
	_check("C brings back the front view (yaw = %.3f, pitch = %.3f)" % [view.yaw, view.pitch], absf(fposmod(view.yaw + PI, TAU) - PI) < 0.005 and absf(view.pitch - view.PITCH) < 0.005)

	# --- island 6: the bridge turns on a tap and follows a drag round its hub
	play = await _open(6)
	sim = play.sim
	view = play.view
	var b: Sim.Bridge = sim.bridges[0]
	var tip := b.arm_cells(b.rot)[1]
	var at: Vector2 = view.screen_of(Vector3(tip.x + 0.5, b.y, tip.y + 0.5))
	_touch(0, at, true)
	await _frames(3)
	_touch(0, at, false)
	await _frames(50)
	_check("a tap gives the bridge a quarter turn (rot = %d)" % b.rot, b.rot == 1)
	tip = b.arm_cells(b.rot)[1]
	var back := b.arm_cells(0)[1]
	from = view.screen_of(Vector3(tip.x + 0.5, b.y, tip.y + 0.5))
	to = view.screen_of(Vector3(back.x + 0.5, b.y, back.y + 0.5))
	_touch(0, from, true)
	await _drag(0, from, to, 20)
	_touch(0, to, false)
	await _frames(50)
	_check("dragging the bridge round its hub turns it back (rot = %d)" % b.rot, b.rot == 0)

	# --- island 7: the valve
	play = await _open(7)
	sim = play.sim
	view = play.view
	var v: Sim.Valve = sim.valves[0]
	at = view.screen_of(Vector3(v.cell.x + 0.5, v.y + 1.0, v.cell.y + 0.5))
	var before := sim.water_idx
	_touch(0, at, true)
	await _frames(3)
	_touch(0, at, false)
	await _frames(150)
	_check("a tap on the valve changes the water (level %.2f)" % sim.water, sim.water_idx != before and absf(sim.water - sim.water_levels[sim.water_idx]) < 0.01)

	# --- island 11: a critter is held, dragged and let go
	play = await _open(11)
	sim = play.sim
	view = play.view
	var c: Sim.Critter = sim.critters[0]
	at = view.screen_of(Vector3(c.xz().x, c.y + 0.4, c.xz().y))
	_touch(0, at, true)
	await _frames(20)
	_check("a finger on the critter puts it to sleep", c.held)
	var goal_cell := c.path[4]
	to = view.screen_of(Vector3(goal_cell.x + 0.5, c.y + 0.4, goal_cell.y + 0.5))
	await _drag(0, at, to, 30)
	await _frames(40)
	_check("the sleeping critter follows the finger along its lane (s = %.2f)" % c.s, absf(c.s - 4.0) < 0.3)
	_touch(0, to, false)
	await _frames(10)
	_check("let go, it stays asleep for a moment", not c.held and c.frozen > 0.0 and absf(c.goal - 4.0) < 0.01)
	await _frames(220)
	_check("and then wakes up and walks on", c.frozen <= 0.0 and c.box.soft)

	# --- island 16: a mirror
	play = await _open(16)
	sim = play.sim
	view = play.view
	var m: Sim.Mirror = sim.mirrors[0]
	at = view.screen_of(Vector3(m.cell.x + 0.5, m.y + 1.0, m.cell.y + 0.5))
	var state := m.state
	_touch(0, at, true)
	await _frames(3)
	_touch(0, at, false)
	await _frames(20)
	_check("a tap flips the mirror", m.state != state)

	# --- the panels: hints, pause, the story on the title, the ending
	play = await _open(13)
	play._open_hint()
	await _frames(5)
	_check("the hint panel shows the tip and the first hint (%d lines)" % _lines(play._modal), _lines(play._modal) >= 3)
	play._hints_shown = 3
	play._close_modal()
	play._open_hint()
	await _frames(5)
	_check("asked for more, it shows all three hints (%d lines)" % _lines(play._modal), _lines(play._modal) >= 5)
	play._close_modal()
	play._open_pause()
	await _frames(5)
	_check("the pause panel opens with its buttons", play._modal != null and play._modal.find_children("*", "Button", true, false).size() >= 5)
	play._close_modal()
	play._open_win(5, true)
	await _frames(5)
	_check("the win panel opens", play._modal != null and _lines(play._modal) >= 2)
	main.show_title()
	await _frames(50)
	main.screen._show_story()
	await _frames(5)
	_check("the story on the title has its lines (%d)" % _lines(main.screen._story), _lines(main.screen._story) >= 6)
	main.show_ending()
	await _frames(50)
	_check("the ending has its lines (%d)" % _lines(main.screen), _lines(main.screen) >= 5)
	main.show_map()
	await _frames(50)
	_check("the map shows twenty lanterns", main.screen.find_children("*", "Button", true, false).size() >= 21)

	print("input test: %s" % ("all good" if fails == 0 else "%d FAILED" % fails))
	get_tree().quit(1 if fails > 0 else 0)
