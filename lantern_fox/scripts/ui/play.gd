extends Control
## One island on the screen. Runs the simulation, turns fingers, mouse, keys and gamepad
## into the fox's steps and the spirit's hand, plays the sounds and shows the HUD.
##
## Two hands, like the game is meant to be played:
##   fox    - left thumb on the stick (or arrow keys / WASD / left gamepad stick), jump button
##   spirit - any other finger (or the mouse, or the right gamepad stick + trigger) on
##            the glowing things: drag stones and critters, turn bridges, tap mirrors
##   view   - a finger (or the mouse) dragged over empty space turns the island round;
##            so do Q / E, the gamepad's d-pad and the round button at the top
## The stick only lives in its own corner of the screen: everywhere else, on the left as
## well as on the right, a finger on empty space turns the view and never moves the fox.

const Sim = preload("res://scripts/sim/sim.gd")
const Levels = preload("res://scripts/levels.gd")
const UI = preload("res://scripts/ui/ui.gd")
const Pal = preload("res://scripts/art/palette.gd")
const LevelView = preload("res://scripts/view/level_view.gd")
const Bot = preload("res://scripts/bot.gd")

const TICK := 1.0 / 60.0
const LIGHTHOUSE := 20
const STICK_R := 92.0
const JUMP_R := 66.0
## The corner at the bottom left in which a finger takes the stick (width, height).
const STICK_CORNER := Vector2(330, 326)
const NO_POINTER := -100
const MOUSE := -1
const PAD := -2
const MOUSE_ALT := -3
## How far the view turns when a finger travels the height of the screen (sideways, up and
## down). Measured by the height, so that a long phone turns no slower than a tablet.
const LOOK_TURN := 2.9
const LOOK_TILT := 1.5
## A finger has to move this far before it turns the view, and this far up or down before
## it also tips it: a sideways swipe is never perfectly level.
const LOOK_SLACK := 8.0
const TILT_SLACK := 22.0
const KEY_TURN_SPEED := 1.9
const TURN_TIP := "想换个方向看小岛？{用手指在空白的地方拖一拖|用鼠标在空白处拖一拖，或按 Q / E}；右上角的圆箭头一次转四分之一圈。"

var main: Node
var number := 1
var sim: Sim
var view: Node3D
var level: Dictionary

var _touch := false
var _stick_id := NO_POINTER
var _stick_origin := Vector2.ZERO
var _stick := Vector2.ZERO
var _jump_id := NO_POINTER
var _spirit_id := NO_POINTER
var _drag := {}
var _look_id := NO_POINTER
var _look_last := Vector2.ZERO
var _look_start := Vector2.ZERO
var _look_moved := false
## What a touch on empty space does if it turns out to be a tap: "", "jump" or "fox".
var _look_tap := ""
var _tilt_used := 0.0
var _key_turning := false
var _tip_next := ""
var _tip_is_turn := false
var _jump_queued := false
var _modal: Control
var _driven := false
var _hints_shown := 0
var _step_walk := 0.0
var _step_flip := false
var _pad_cursor := Vector2.ZERO
var _pad_shown := 0.0
var _pad_down := false
var _mouse_pos := Vector2(-1, -1)
var _mouse_seen := false
var _blocked_at := 0.0
var _tip_timer := 0.0
var _log_timer := -1.0

var _hud: Control
var _dew_box: Control
var _tip: PanelContainer
var _tip_label: Label
var _pause_btn: Button
var _hint_btn: Button
var _restart_btn: Button
var _turn_btn: Button
var _sticks: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UI.theme()
	_touch = Game.has_touch()
	level = Levels.get_level(number)
	sim = Sim.new()
	sim.load_level(level)
	view = LevelView.new()
	view.safe = Rect2(0.07, 0.15, 0.86, 0.74) if _touch else Rect2(0.05, 0.14, 0.9, 0.78)
	add_child(view)
	view.setup(sim)
	_build_hud()
	Audio.music("ch%d" % Levels.CHAPTER_MUSIC[int(level.chapter)])
	_pad_cursor = get_viewport_rect().size * 0.5
	_log_timer = 1.0 if Game.debug.get("log", false) or Game.args.has("--log") else -1.0
	# Debug: start with the island turned (degrees).
	if Game.arg_value("--yaw") != "" or Game.arg_value("--pitch") != "":
		var tilt := Game.arg_value("--pitch")
		view.set_view(deg_to_rad(float(Game.arg_value("--yaw"))), deg_to_rad(float(tilt)) if tilt != "" else LevelView.PITCH)
	if Game.arg_value("--demo") != "" and int(Game.arg_value("--demo")) == number:
		_run_demo.call_deferred()


# ----------------------------------------------------------------- HUD

func _build_hud() -> void:
	_hud = Control.new()
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud)

	_pause_btn = UI.round_button("pause", _open_pause, 64)
	_pause_btn.position = Vector2(22, 18)
	_hud.add_child(_pause_btn)
	var chapter: String = Pal.theme(int(level.chapter)).name
	var title := UI.outlined("第 %d 盏  %s" % [number, level.name], 30)
	title.position = Vector2(102, 16)
	_hud.add_child(title)
	var sub := UI.outlined(chapter, 19, Color(1, 1, 1, 0.85))
	sub.position = Vector2(104, 54)
	_hud.add_child(sub)

	var right := HBoxContainer.new()
	right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right.offset_left = -400
	right.offset_top = 18
	right.offset_right = -22
	right.offset_bottom = 82
	right.alignment = BoxContainer.ALIGNMENT_END
	right.add_theme_constant_override("separation", 14)
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(right)
	_dew_box = Control.new()
	_dew_box.custom_minimum_size = Vector2(132, 64)
	_dew_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dew_box.draw.connect(_draw_dew)
	right.add_child(_dew_box)
	_turn_btn = UI.round_button("turn", _turn_quarter, 64)
	right.add_child(_turn_btn)
	_hint_btn = UI.round_button("hint", _open_hint, 64)
	right.add_child(_hint_btn)
	_restart_btn = UI.round_button("restart", _restart, 64)
	right.add_child(_restart_btn)

	# The line of story or advice at the bottom.
	var tip_holder := MarginContainer.new()
	tip_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tip_holder.add_theme_constant_override("margin_bottom", 20)
	tip_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(tip_holder)
	_tip = UI.panel(Color(0.09, 0.11, 0.22, 0.78), 24, 8)
	_tip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_tip.size_flags_vertical = Control.SIZE_SHRINK_END
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pad := MarginContainer.new()
	for side in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, 26)
	for side in ["top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 12)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.add_child(pad)
	_tip_label = UI.label("", 24, UI.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	pad.add_child(_tip_label)
	tip_holder.add_child(_tip)
	_show_tip(_control_words(str(level.get("tip", ""))), 14.0)
	# Until the player has turned the island once, the first islands also say how.
	if number <= 3 and not Game.save.get("turned", false):
		_tip_next = TURN_TIP
		if not _tip.visible:
			_tip_timer = 2.0

	_sticks = Control.new()
	_sticks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sticks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sticks.draw.connect(_draw_sticks)
	_hud.add_child(_sticks)


## Level texts name the controls of both worlds: "{touch|keys}" picks the right half.
func _control_words(text: String) -> String:
	var out := ""
	var i := 0
	while i < text.length():
		var open := text.find("{", i)
		if open < 0:
			out += text.substr(i)
			break
		var close := text.find("}", open)
		var parts := text.substr(open + 1, close - open - 1).split("|")
		out += text.substr(i, open - i) + (parts[0] if _touch or parts.size() < 2 else parts[1])
		i = close + 1
	return out


func _show_tip(text: String, seconds: float) -> void:
	_tip_label.text = UI.wrap_text(text, 24, 600.0)
	_tip.visible = text != ""
	_tip.modulate.a = 1.0
	_tip_timer = seconds


func _draw_dew() -> void:
	_dew_box.draw_style_box(UI.box(UI.GLASS, 32, Color(1, 1, 1, 0.5), 2), Rect2(Vector2.ZERO, _dew_box.size))
	for i in 3:
		UI.draw_dew(_dew_box, Vector2(24 + i * 42, 36), 14.0, sim.dews[i].taken if i < sim.dews.size() else false)


func _jump_centre() -> Vector2:
	var size := get_viewport_rect().size
	return Vector2(size.x - 150, size.y - 150)


func _stick_home() -> Vector2:
	return Vector2(170, get_viewport_rect().size.y - 160)


func _draw_sticks() -> void:
	if _pad_shown > 0.0:
		_sticks.draw_circle(_pad_cursor, 16, Color(Pal.SPIRIT.r, Pal.SPIRIT.g, Pal.SPIRIT.b, 0.35 * minf(_pad_shown, 1.0)))
		_sticks.draw_arc(_pad_cursor, 16, 0, TAU, 24, Color(1, 1, 1, 0.9 * minf(_pad_shown, 1.0)), 2.5, true)
	if not _touch or _modal != null or _driven:
		return
	var active := _stick_id != NO_POINTER
	var origin := _stick_origin if active else _stick_home()
	var ring := Color(1, 1, 1, 0.5 if active else 0.26)
	_sticks.draw_circle(origin, STICK_R, Color(0.08, 0.1, 0.2, 0.22 if active else 0.12))
	_sticks.draw_arc(origin, STICK_R, 0, TAU, 48, ring, 3.0, true)
	_sticks.draw_circle(origin + _stick * STICK_R, 40, Color(1, 1, 1, 0.75 if active else 0.36))
	var jc := _jump_centre()
	var down := _jump_id != NO_POINTER
	_sticks.draw_circle(jc, JUMP_R, Color(1.0, 0.82, 0.4, 0.75 if down else 0.42))
	_sticks.draw_arc(jc, JUMP_R, 0, TAU, 48, Color(1, 1, 1, 0.8), 3.0, true)
	UI.draw_icon(_sticks, "jump", jc, 24, Color(1, 1, 1, 0.95))


# ----------------------------------------------------------------- input

func _over_hud(pos: Vector2) -> bool:
	for b: Control in [_pause_btn, _hint_btn, _restart_btn, _turn_btn]:
		if b.get_global_rect().grow(8).has_point(pos):
			return true
	return false


func _input(event: InputEvent) -> void:
	if _modal != null or _driven:
		return
	if event is InputEventScreenTouch:
		_touch = true
		if event.pressed:
			_touch_down(event.index, event.position)
		else:
			_pointer_up(event.index, event.position)
	elif event is InputEventScreenDrag:
		_pointer_move(event.index, event.position)
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				# On a glowing thing the mouse is the spirit's hand; anywhere else it
				# takes hold of the whole island and turns it.
				if not _over_hud(event.position) and not _spirit_down(MOUSE, event.position, 26.0):
					_look_down(MOUSE, event.position)
			else:
				_pointer_up(MOUSE, event.position)
		elif event.button_index == MOUSE_BUTTON_RIGHT or event.button_index == MOUSE_BUTTON_MIDDLE:
			if event.pressed:
				_look_down(MOUSE_ALT, event.position)
			else:
				_pointer_up(MOUSE_ALT, event.position)
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		_mouse_pos = event.position
		_mouse_seen = true
		_pointer_move(MOUSE, event.position)
		_pointer_move(MOUSE_ALT, event.position)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE, KEY_J, KEY_K:
				_jump_queued = true
			KEY_R:
				_restart()
			KEY_H:
				_open_hint()
			KEY_C, KEY_HOME:
				view.reset_view()
				_turned()
	elif event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_A:
			_jump_queued = true
		elif event.button_index == JOY_BUTTON_START:
			_open_pause()
		elif event.button_index == JOY_BUTTON_Y:
			_open_hint()
		elif event.button_index == JOY_BUTTON_RIGHT_STICK:
			view.reset_view()
			_turned()


func _touch_down(id: int, pos: Vector2) -> void:
	if _over_hud(pos):
		return
	var to_jump := pos.distance_to(_jump_centre())
	if _jump_id == NO_POINTER and to_jump < JUMP_R * 1.2:
		_jump_id = id
		_jump_queued = true
		return
	var takes_stick := _stick_id == NO_POINTER and _in_stick_corner(pos)
	# In the stick's corner a finger must really land on a thing to take hold of it.
	if _spirit_id == NO_POINTER and _spirit_down(id, pos, 14.0 if takes_stick else 58.0):
		return
	if takes_stick:
		_stick_id = id
		_stick_origin = pos
		_stick = Vector2.ZERO
		return
	# A finger with nothing else to do takes hold of the island itself. If it does not move
	# but only taps, it may still have meant the jump button beside it.
	_look_down(id, pos, "jump" if to_jump < JUMP_R * 1.8 else "")


func _in_stick_corner(pos: Vector2) -> bool:
	return pos.x < STICK_CORNER.x and pos.y > get_viewport_rect().size.y - STICK_CORNER.y


## A finger or the mouse comes down on empty space: from here on it turns the view.
func _look_down(id: int, pos: Vector2, tap := "") -> void:
	if _look_id != NO_POINTER:
		return
	_look_id = id
	_look_start = pos
	_look_last = pos
	_look_moved = false
	_look_tap = tap
	_tilt_used = 0.0


func _look_move(pos: Vector2) -> void:
	# A small dead zone, so that a tap never nudges the view.
	if not _look_moved:
		if (pos - _look_start).length() < LOOK_SLACK:
			return
		_look_moved = true
		_look_last = pos
		view.take_hold()
		return
	var unit := get_viewport_rect().size.y
	var d := pos - _look_last
	_look_last = pos
	var rise := pos.y - _look_start.y
	var tilt := signf(rise) * maxf(0.0, absf(rise) - TILT_SLACK)
	# The island follows the finger: pull right and its near side comes right, pull down
	# and it tips towards the player.
	view.turn_by(-d.x * LOOK_TURN / unit, (tilt - _tilt_used) * LOOK_TILT / unit)
	_tilt_used = tilt
	_turned()


func _look_up() -> void:
	_look_id = NO_POINTER
	if _look_moved:
		view.let_go()
	elif _look_tap == "jump":
		_jump_queued = true
	elif _look_tap == "fox":
		view.fox.wave()
		Audio.sfx("hint", 1.5, -8.0)


## The player has found out how to turn the island: no need to tell them any more.
func _turned() -> void:
	_tip_next = ""
	if _tip_is_turn and _tip_timer > 1.5:
		_tip_timer = 1.5
	if not Game.save.get("turned", false):
		Game.save["turned"] = true
		Game.write()


func _turn_quarter() -> void:
	if _modal != null or _driven:
		return
	view.turn_quarter(1)
	_turned()


## The spirit's hand comes down at "pos". True if it found something to touch.
func _spirit_down(id: int, pos: Vector2, reach: float) -> bool:
	if _spirit_id != NO_POINTER:
		return false
	# A thumb looking for the stick must not pet the fox by accident.
	var hit: Array = view.pick(pos, reach, reach > 20.0)
	if not hit.is_empty() and hit[0] == LevelView.K_FOX:
		# The fox waves at a tap; a drag that begins on it turns the island as usual.
		_look_down(id, pos, "fox")
		return true
	if hit.is_empty():
		return false
	var kind: int = hit[0]
	var index: int = hit[1]
	match kind:
		Sim.K_STONE:
			sim.grab_stone(index)
			_drag = {"kind": kind, "index": index, "last": pos, "goal": sim.stones[index].t}
			_spirit_id = id
		Sim.K_CRITTER:
			sim.grab_critter(index)
			_drag = {"kind": kind, "index": index, "last": pos, "goal": sim.critters[index].s}
			_spirit_id = id
		Sim.K_BRIDGE:
			sim.release()
			_drag = {"kind": kind, "index": index, "start": pos, "angle": _bridge_angle(index, pos), "moved": false}
			_spirit_id = id
			Audio.sfx("grab", 1.0, -4.0)
		LevelView.K_MIRROR:
			sim.release()
			sim.flip_mirror(index)
		LevelView.K_VALVE:
			sim.release()
			sim.turn_valve()
	return true


func _bridge_angle(index: int, pos: Vector2) -> float:
	var b: Sim.Bridge = sim.bridges[index]
	var p: Vector3 = view.ground_point(pos, float(b.y))
	return atan2(p.z - (b.pivot.y + 0.5), p.x - (b.pivot.x + 0.5))


func _pointer_move(id: int, pos: Vector2) -> void:
	if id == _stick_id:
		_stick = ((pos - _stick_origin) / STICK_R).limit_length(1.0)
		# A stick pushed past its rim drags its base along, so the thumb never runs out.
		var over := (pos - _stick_origin).length() - STICK_R * 1.25
		if over > 0.0:
			_stick_origin += (pos - _stick_origin).normalized() * over
		return
	if id == _look_id:
		_look_move(pos)
		return
	if id != _spirit_id or _drag.is_empty():
		return
	match int(_drag.kind):
		Sim.K_STONE:
			var s: Sim.Stone = sim.stones[_drag.index]
			var points: Array[Vector3] = []
			for n in s.path:
				points.append(Vector3(n) + Vector3(0.5, 0.5, 0.5))
			var goal: float = view.drag_along(points, _drag.goal, pos - (_drag.last as Vector2))
			_drag.goal = clampf(goal, s.t - 1.25, s.t + 1.25)
			_drag.last = pos
			sim.drag_stone(_drag.index, _drag.goal)
		Sim.K_CRITTER:
			var c: Sim.Critter = sim.critters[_drag.index]
			var points2: Array[Vector3] = []
			for cell in c.path:
				points2.append(Vector3(cell.x + 0.5, c.y + 0.4, cell.y + 0.5))
			var goal2: float = view.drag_along(points2, _drag.goal, pos - (_drag.last as Vector2))
			_drag.goal = clampf(goal2, c.s - 1.25, c.s + 1.25)
			_drag.last = pos
			sim.drag_critter(_drag.index, _drag.goal)
		Sim.K_BRIDGE:
			if (pos - (_drag.start as Vector2)).length() < 16.0:
				return
			var angle := _bridge_angle(_drag.index, pos)
			var diff := wrapf(angle - float(_drag.angle), -PI, PI)
			if absf(diff) > 0.5:
				var turn := 1 if diff > 0.0 else -1
				_drag.moved = true
				if sim.turn_bridge(_drag.index, turn):
					_drag.angle = float(_drag.angle) + turn * PI * 0.5
				else:
					_drag.angle = angle


func _pointer_up(id: int, pos: Vector2) -> void:
	if id == _stick_id:
		_stick_id = NO_POINTER
		_stick = Vector2.ZERO
	if id == _jump_id:
		_jump_id = NO_POINTER
	if id == _look_id:
		_look_up()
	if id == _spirit_id:
		if not _drag.is_empty() and int(_drag.kind) == Sim.K_BRIDGE:
			# A plain tap gives the bridge one quarter turn.
			if not _drag.moved and (pos - (_drag.start as Vector2)).length() < 16.0:
				sim.turn_bridge(_drag.index, 1)
		else:
			sim.release()
		_drag = {}
		_spirit_id = NO_POINTER


func _move_vector() -> Vector2:
	var v := _stick
	var keys := Vector2(
		float(Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A)),
		float(Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W)))
	if keys != Vector2.ZERO:
		v = keys.normalized()
	for pad in Input.get_connected_joypads():
		var axis := Vector2(Input.get_joy_axis(pad, JOY_AXIS_LEFT_X), Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y))
		if axis.length() > 0.25:
			v = axis.limit_length(1.0)
	if v.length() < 0.18:
		return Vector2.ZERO
	# "Up" is away from the player, from wherever they are looking at the island.
	return view.stick_to_world(v)


## Q / E and the gamepad's d-pad turn the view while they are held.
func _update_turn_keys(delta: float) -> void:
	var turn := 0.0
	var tilt := 0.0
	if _modal == null and not _driven:
		turn = float(Input.is_key_pressed(KEY_E)) - float(Input.is_key_pressed(KEY_Q))
		for pad in Input.get_connected_joypads():
			turn += float(Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_RIGHT)) - float(Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_LEFT))
			tilt += float(Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_DOWN)) - float(Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_UP))
	if turn != 0.0 or tilt != 0.0:
		view.turn_by(clampf(turn, -1.0, 1.0) * KEY_TURN_SPEED * delta, clampf(tilt, -1.0, 1.0) * KEY_TURN_SPEED * 0.5 * delta)
		_key_turning = true
		_turned()
	elif _key_turning:
		_key_turning = false
		view.let_go()


## Gamepad: the right stick moves a little light across the screen, a trigger is its hand.
func _update_pad(delta: float) -> void:
	_pad_shown = maxf(0.0, _pad_shown - delta)
	for pad in Input.get_connected_joypads():
		var axis := Vector2(Input.get_joy_axis(pad, JOY_AXIS_RIGHT_X), Input.get_joy_axis(pad, JOY_AXIS_RIGHT_Y))
		if axis.length() > 0.2:
			_pad_cursor += axis * 620.0 * delta
			var size := get_viewport_rect().size
			_pad_cursor = _pad_cursor.clamp(Vector2(20, 20), size - Vector2(20, 20))
			_pad_shown = 4.0
			_pointer_move(PAD, _pad_cursor)
		var down := Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_RIGHT) > 0.4 or Input.is_joy_button_pressed(pad, JOY_BUTTON_RIGHT_SHOULDER)
		if down and not _pad_down:
			_pad_shown = 4.0
			_spirit_down(PAD, _pad_cursor, 44.0)
		elif _pad_down and not down:
			_pointer_up(PAD, _pad_cursor)
		_pad_down = down


# ----------------------------------------------------------------- the loop

func _physics_process(_delta: float) -> void:
	if _modal != null or _driven:
		return
	_update_pad(TICK)
	sim.step(TICK, _move_vector(), _jump_queued)
	_jump_queued = false
	for e: Array in sim.take_events():
		_on_event(e)
	_after_tick()


func _after_tick() -> void:
	# Footsteps.
	var h := sim.hero
	if h.state == Sim.ALIVE and h.grounded and h.carrier == null:
		_step_walk += Vector2(h.vel.x, h.vel.z).length() * TICK
		if _step_walk > 0.62:
			_step_walk = 0.0
			_step_flip = not _step_flip
			Audio.sfx("step_a" if _step_flip else "step_b", randf_range(0.92, 1.1))
	# A stone that will not go on: one dull knock every now and then while pushed.
	if sim.held_kind() == Sim.K_STONE and sim.stones[sim.held_index()].blocked:
		if sim.time - _blocked_at > 0.45:
			_blocked_at = sim.time
			Audio.sfx("blocked", 1.0, -3.0)


func _process(delta: float) -> void:
	_update_turn_keys(delta)
	# Where the spirit's light floats.
	var goal: Vector3 = view.orb_home()
	var busy := false
	if not _drag.is_empty():
		busy = true
		match int(_drag.kind):
			Sim.K_STONE:
				goal = sim.stones[_drag.index].pos() + Vector3(0.5, 1.25, 0.5)
			Sim.K_CRITTER:
				var c: Sim.Critter = sim.critters[_drag.index]
				goal = Vector3(c.xz().x, c.y + 1.2, c.xz().y)
			Sim.K_BRIDGE:
				var b: Sim.Bridge = sim.bridges[_drag.index]
				goal = Vector3(b.pivot.x + 0.5, b.y + 0.7, b.pivot.y + 0.5)
	elif _pad_shown > 0.0:
		goal = _hover_point(_pad_cursor)
	elif _mouse_seen and not _touch and _modal == null:
		goal = _hover_point(_mouse_pos)
	view.spirit_goal = goal
	view.spirit_busy = busy
	# Light up what the pointer is over.
	view.hover_kind = -1
	view.hover_index = -1
	if _drag.is_empty() and _modal == null and (_pad_shown > 0.0 or (_mouse_seen and not _touch)):
		var hit: Array = view.pick(_pad_cursor if _pad_shown > 0.0 else _mouse_pos, 26.0)
		if not hit.is_empty() and hit[0] != LevelView.K_FOX:
			view.hover_kind = hit[0]
			view.hover_index = hit[1]
	if _tip_timer > 0.0:
		_tip_timer -= delta
		if _tip_timer <= 0.0:
			var tw := create_tween()
			tw.tween_property(_tip, "modulate:a", 0.0, 0.6)
			tw.tween_callback(func() -> void:
				_tip.visible = false
				_tip_is_turn = false
				if _tip_next != "" and _modal == null and not sim.won:
					var words := _tip_next
					_tip_next = ""
					_show_tip(_control_words(words), 11.0)
					_tip_is_turn = true)
	_dew_box.queue_redraw()
	_sticks.queue_redraw()
	# Debug: where things are on the real screen, for driving the game from outside.
	if _log_timer >= 0.0:
		_log_timer -= delta
		if _log_timer < 0.0:
			_log_timer = 2.0
			var scale := float(DisplayServer.window_get_size().x) / get_viewport_rect().size.x
			var words: Array = []
			for item: Array in view.touchables():
				var sp: Vector2 = view.screen_of(item[2]) * scale
				words.append("%d.%d@%d,%d" % [item[0], item[1], sp.x, sp.y])
			var h := sim.hero.pos
			var tb := _turn_btn.get_global_rect().get_center() * scale
			print("LOG level %d fps %d fox %.2f,%.2f,%.2f dew %d won %s yaw %d pitch %d stick %d,%d jump %d,%d turn %d,%d | %s" % [number, Engine.get_frames_per_second(), h.x, h.y, h.z, sim.dew_count, sim.won,
				roundi(rad_to_deg(view.yaw)), roundi(rad_to_deg(view.pitch)),
				_stick_home().x * scale, _stick_home().y * scale, _jump_centre().x * scale, _jump_centre().y * scale, tb.x, tb.y, " ".join(words)])


func _hover_point(screen: Vector2) -> Vector3:
	var p: Vector3 = view.ground_point(screen, sim.hero.pos.y + 0.7)
	p.x = clampf(p.x, -2.0, sim.w + 2.0)
	p.z = clampf(p.z, -2.0, sim.d + 2.0)
	return p


func _on_event(e: Array) -> void:
	view.on_event(e)
	match e[0]:
		"jump":
			Audio.sfx("jump", randf_range(0.96, 1.06))
		"spring":
			Audio.sfx("spring", randf_range(0.97, 1.05))
		"portal":
			Audio.sfx("portal")
		"land":
			Audio.sfx("land")
		"poof", "bonk":
			Audio.sfx("poof")
		"splash":
			Audio.sfx("splash")
		"grab":
			Audio.sfx("grab")
		"release":
			Audio.sfx("release")
		"stone_tick":
			Audio.sfx("stone_tick", randf_range(0.95, 1.08))
		"stone_stop":
			Audio.sfx("stone_stop")
		"blocked":
			Audio.sfx("blocked")
		"plate_on":
			Audio.sfx("plate_on")
		"plate_off":
			Audio.sfx("plate_off")
		"gate":
			Audio.sfx("gate")
		"bridge":
			Audio.sfx("bridge")
		"mirror":
			Audio.sfx("mirror")
		"beam_on":
			Audio.sfx("beam_on")
		"beam_off":
			Audio.sfx("beam_off")
		"water":
			Audio.sfx("water")
		"freeze":
			Audio.sfx("freeze")
		"thaw":
			Audio.sfx("thaw")
		"dew":
			Audio.sfx("dew", pow(2.0, (int(e[2]) - 1) * 2.0 / 12.0))
		"win":
			_on_win()


# ----------------------------------------------------------------- winning, panels

func _on_win() -> void:
	# The lighthouse in the middle of the journey is nearly as grand as the very last lantern.
	var last := number == Levels.count()
	var grand := last or number == LIGHTHOUSE
	Audio.sfx("finale" if grand else "lantern")
	var mask := 0
	for dw in sim.dews:
		if dw.taken:
			mask |= 1 << dw.index
	var first_time := not Game.is_done(number)
	Game.complete(number, mask)
	_stick_id = NO_POINTER
	_stick = Vector2.ZERO
	_drag = {}
	_spirit_id = NO_POINTER
	_look_id = NO_POINTER
	view.let_go()
	_tip_next = ""
	_tip.visible = false
	if _driven:
		return
	await get_tree().create_timer(4.6 if grand else 2.2).timeout
	if not is_inside_tree():
		return
	if not grand:
		Audio.sfx("win")
	_open_win(mask, first_time)


func _modal_card(title_text: String, min_width := 520.0) -> VBoxContainer:
	_close_modal()
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.04, 0.1, 0.45)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	_modal = shade
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(centre)
	var card := UI.panel()
	centre.add_child(card)
	var pad := MarginContainer.new()
	for side in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, 44)
	pad.add_theme_constant_override("margin_top", 30)
	pad.add_theme_constant_override("margin_bottom", 34)
	card.add_child(pad)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(min_width, 0)
	col.add_theme_constant_override("separation", 18)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	pad.add_child(col)
	col.add_child(UI.label(title_text, 44, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	shade.modulate.a = 0.0
	create_tween().tween_property(shade, "modulate:a", 1.0, 0.18)
	_stick_id = NO_POINTER
	_stick = Vector2.ZERO
	_jump_id = NO_POINTER
	_look_id = NO_POINTER
	view.let_go()
	if not _drag.is_empty():
		sim.release()
		_drag = {}
		_spirit_id = NO_POINTER
	return col


func _close_modal() -> void:
	if _modal != null:
		_modal.queue_free()
		_modal = null


func _row(buttons: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	for b: Control in buttons:
		row.add_child(b)
	return row


func _open_win(mask: int, first_time: bool) -> void:
	var last := number == Levels.count()
	var col := _modal_card("最后一盏灯，亮了！" if last else ("灯塔亮了！" if number == LIGHTHOUSE else "星灯亮了！"))
	var drops := Control.new()
	drops.custom_minimum_size = Vector2(0, 86)
	drops.draw.connect(func() -> void:
		for i in 3:
			UI.draw_dew(drops, Vector2(drops.size.x * 0.5 + (i - 1) * 84, 50), 26.0, (mask >> i) & 1 == 1))
	col.add_child(drops)
	var count := (mask & 1) + ((mask >> 1) & 1) + ((mask >> 2) & 1)
	var words := ["灯亮了就好。露珠下次再来找。", "找到 1 颗露珠，还有 2 颗藏着呢。", "找到 2 颗露珠，只差 1 颗了！", "三颗露珠全找到了，太棒了！"]
	var line := UI.label(words[count], 24, UI.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	col.add_child(line)
	if number == LIGHTHOUSE:
		col.add_child(UI.wrapped("塔顶的光照得好远好远——看，云海那边还有四十座小岛，等着你们去点灯！", 24, 520.0, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	for i in count:
		get_tree().create_timer(0.25 + 0.22 * i).timeout.connect(func() -> void: Audio.sfx("star", pow(2.0, i * 2.0 / 12.0)))
	var next_text := "下一盏灯"
	var next_action := func() -> void: main.show_level(number + 1)
	if last:
		next_text = "看看云海"
		next_action = func() -> void: main.show_ending()
	elif first_time and number % 5 == 0:
		next_text = "去下一章"
	col.add_child(_row([UI.text_button(next_text, next_action, "gold", 32, Vector2(300, 76))]))
	col.add_child(_row([
		UI.text_button("再玩一次", _restart, "glass", 24, Vector2(180, 56)),
		UI.text_button("所有的灯", func() -> void: main.show_map(), "glass", 24, Vector2(180, 56)),
	]))


func _open_pause() -> void:
	if _modal != null or _driven or sim.won:
		return
	var col := _modal_card("歇一会儿", 420.0)
	col.add_child(_row([UI.text_button("继续", _close_modal, "gold", 32, Vector2(300, 72))]))
	col.add_child(_row([UI.text_button("重新开始这一关", _restart, "glass", 26, Vector2(300, 60))]))
	col.add_child(_row([UI.text_button("回到所有的灯", func() -> void: main.show_map(), "glass", 26, Vector2(300, 60))]))
	var music := UI.round_button("music", Callable(), 60)
	music.set_meta("off", not Game.save.music)
	music.pressed.connect(func() -> void:
		Game.save.music = not Game.save.music
		Game.write()
		Audio.refresh_music()
		music.set_meta("off", not Game.save.music)
		music.queue_redraw())
	var sound := UI.round_button("sound", Callable(), 60)
	sound.set_meta("off", not Game.save.sfx)
	sound.pressed.connect(func() -> void:
		Game.save.sfx = not Game.save.sfx
		Game.write()
		sound.set_meta("off", not Game.save.sfx)
		sound.queue_redraw())
	col.add_child(_row([music, sound]))


func _open_hint() -> void:
	if _modal != null or _driven or sim.won:
		return
	Audio.sfx("hint")
	var hints: Array = level.get("hints", [])
	_hints_shown = clampi(_hints_shown, 1, hints.size())
	var col := _modal_card("萤灵的悄悄话", 640.0)
	var tip := _control_words(str(level.get("tip", "")))
	if tip != "":
		col.add_child(UI.wrapped(tip, 22, 640.0, Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_CENTER))
	for i in _hints_shown:
		col.add_child(UI.wrapped("%d. %s" % [i + 1, _control_words(str(hints[i]))], 25, 640.0))
	var buttons: Array = []
	if _hints_shown < hints.size():
		buttons.append(UI.text_button("再多说一点", func() -> void:
			_hints_shown += 1
			_close_modal()
			_open_hint(), "glass", 26, Vector2(220, 60)))
	buttons.append(UI.text_button("我再想想", _close_modal, "gold", 26, Vector2(220, 60)))
	col.add_child(_row(buttons))


func _restart() -> void:
	main.show_level(number)


func on_back() -> void:
	if _modal != null:
		if not sim.won:
			_close_modal()
	else:
		_open_pause()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if is_inside_tree() and _modal == null and not _driven and sim != null and not sim.won:
			_open_pause()


# ----------------------------------------------------------------- the bot on screen

## Debug: the test bot plays this island for everybody to see.
func _run_demo() -> void:
	_driven = true
	var bot := Bot.new()
	bot.adopt(sim)
	bot.realtime = true
	bot.tree = get_tree()
	bot.on_event = func(e: Array) -> void:
		_on_event(e)
		_after_tick()
	bot.logic.need_dew = not Game.args.has("--nodew")
	var solution: Dictionary = bot.logic.solve(600000)
	print("demo %d: solved with %d spirit moves" % [number, solution.cost])
	var error: String = await bot.play(solution)
	print("demo %d: %s (dew %d, %d fps)" % [number, "the lantern is lit" if error == "" else error, sim.dew_count, Engine.get_frames_per_second()])
	if Game.debug.get("tour", false) or Game.args.has("--tour"):
		# Debug: on to the next island, all the way to the ending.
		await get_tree().create_timer(3.0).timeout
		if number < Levels.count():
			Game.debug["demo"] = number + 1
			main.show_level(number + 1)
		else:
			Game.debug.erase("demo")
			main.show_ending()
		return
	_driven = false
