extends "res://scripts/ui/screen.gd"
## The play screen, for both modes: a level of the Little Adventure (one board, no end
## but the happy one) or a round of Bubble Battle (two boards side by side, or the
## child's board with the friend's board as a small picture on a narrow phone).
##
## The rules live in scripts/sim. This screen turns a finger into an aim angle, moves
## the time forward, and shows what happened.

const Field = preload("res://scripts/sim/field.gd")
const Board = preload("res://scripts/sim/board.gd")
const Battle = preload("res://scripts/sim/battle.gd")
const AI = preload("res://scripts/sim/ai.gd")
const Levels = preload("res://scripts/sim/levels.gd")
const BoardView = preload("res://scripts/view/board_view.gd")
const Tray = preload("res://scripts/ui/tray.gd")

## Seconds without a shot before the hand shows a good one (adventure only).
const IDLE_HINT := 9.0

var is_battle := false
var level := 1
var tier := 0

var field: Field
var battle: Battle
var bot: AI
var views: Array[BoardView] = []
var trays: Array[Tray] = []
## "intro", "play", "done"
var state := "play"
var seed_value := 0
## For the tests: how often the rules were moved forward, and by how much last time.
var steps := 0
var last_delta := 0.0

var _boards: Node2D
var _menu: Control
var _badge: Control
var _badge_label: Label
var _swap_hit := Rect2()
var _hand: TextureRect
var _go: Label
var _fx: Control
var _panel: Control
var _panel_kind := ""
var _panel_parts := {}

var _touch := -1
var _mouse_down := false
var _aiming := false
var _hover := false
var _angle := 0.0
var _idle := 0.0
var _time := 0.0
var _intro := 0.0
var _hint_t := -1.0
var _hint_angle := 0.0
var _hint_kind := ""
var _hint_loops := 0
var _hint_wait := 0.0
var _player_shots := 0
var _demo: AI
var _forced_aim := NAN
var _tick_left := 0
var _done_t := 0.0
var _result := ""
var _stars := 0
var _test_incoming := 0


func build() -> void:
	seed_value = int(Game.arg_value("--seed")) if Game.arg_value("--seed") != "" else int(Time.get_ticks_usec() % 1000000) + 1
	var theme: String = "battle" if is_battle else str(Levels.CHAPTERS[Levels.chapter_of(level)].theme)
	add_child(Backdrop.new(theme, true))
	_boards = Node2D.new()
	add_child(_boards)
	if is_battle:
		battle = Battle.new()
		battle.setup(tier, seed_value)
		field = battle.sides[0]
		bot = AI.new()
		bot.setup(tier, hash([seed_value, "bot"]))
		var friend: String = AI.TIERS[tier].id
		_add_view(battle.sides[0], "pupu", true, false)
		_add_view(battle.sides[1], friend, false, false)
		for i in 2:
			var tray := Tray.new()
			tray.field = battle.sides[i]
			tray.who = "pupu" if i == 0 else friend
			add_child(tray)
			trays.append(tray)
		state = "intro"
		_intro = 1.7
		Audio.music("battle")
	else:
		field = Field.new()
		field.setup(Levels.side_config(level))
		_add_view(field, "pupu", true, true)
		Audio.music("adventure")
	_fx = Control.new()
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_fx)
	_hand = UI.image(Art.hand())
	_hand.visible = false
	add_child(_hand)
	_menu = Btn.make("aqua", "pause", open_menu)
	add_child(_menu)
	if not is_battle:
		_badge = Btn.make("gold", "", func() -> void: pass, str(level))
		_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_badge)
	_go = UI.label("", Color.WHITE, UI.INK)
	_go.visible = false
	add_child(_go)

	if Game.args.has("--demo"):
		_demo = AI.new()
		_demo.setup(2, 99)
		_demo.sigma = 0.6
		_demo.think_min = 0.9
		_demo.think_max = 1.4
	if Game.arg_value("--aim") != "":
		_forced_aim = deg_to_rad(float(Game.arg_value("--aim")))
	if is_battle and Game.arg_value("--incoming") != "":
		_test_incoming = int(Game.arg_value("--incoming"))
	var debug_screen := Game.arg_value("--screen")
	if debug_screen == "win" or debug_screen == "again" or debug_screen == "levelwin" or debug_screen == "pause":
		_debug_panel.call_deferred(debug_screen)

	if not is_battle:
		var hint: String = Levels.get_level(level).hint
		if hint != "" and not Game.seen("hint_" + hint) and _demo == null and is_nan(_forced_aim):
			_start_hint(hint, 0.9)
	else:
		Voice.say("say_battle_start", 2.0)


func _add_view(f: Field, who: String, is_player: bool, full_aim: bool) -> void:
	var v := BoardView.new()
	_boards.add_child(v)
	v.setup(f, who, is_player, full_aim)
	views.append(v)
	if is_player:
		v.landed.connect(_on_landed)
		v.cleared.connect(_on_cleared)
		v.helper_came.connect(func() -> void: Voice.say("say_helper"))
		v.warned.connect(_on_warned)
		v.cancelled.connect(func(_n: int) -> void:
			Audio.sfx("cancel")
			Voice.say("say_cancel", 12.0)
			trays[0].flash())
		v.sent.connect(_on_sent.bind(0))
	else:
		v.sent.connect(_on_sent.bind(1))


# ------------------------------------------------------------------ layout

func layout() -> void:
	var safe: Rect2 = m.safe
	var u: float = m.u
	var btn := 72.0 * u
	UI.place(_menu, Rect2(safe.position, Vector2(btn, btn)))
	if not is_battle:
		_layout_adventure(safe, u, btn)
	elif m.wide:
		_layout_battle_wide(safe, u, btn)
	else:
		_layout_battle_tall(safe, u, btn)
	var v := views[0]
	var spot := v.to_screen(v.next_spot())
	_swap_hit = Rect2(spot - Vector2.ONE * v.unit * 0.8, Vector2.ONE * v.unit * 1.6)
	UI.place_label(_go, Rect2(safe.position.x, safe.get_center().y - 110.0 * u, safe.size.x, 220.0 * u), 150.0 * u, 0.16)
	_layout_panel()


func _layout_adventure(safe: Rect2, u: float, btn: float) -> void:
	var v := views[0]
	var menu := Rect2(safe.position, Vector2(btn, btn))
	var badge := Rect2(safe.end.x - btn, safe.position.y, btn, btn)
	UI.place(_badge, badge)
	# Pupu beside the board when that makes the bubbles bigger (a wide screen), under
	# it otherwise; under or beside the two round buttons, never behind them. Of all
	# the ways that fit, the one with the biggest bubbles.
	var lower := Rect2(safe.position.x, safe.position.y + btn + 8.0 * u, safe.size.x, safe.size.y - btn - 8.0 * u)
	var narrower := Rect2(safe.position.x, safe.position.y, safe.size.x - btn - 8.0 * u, safe.size.y)
	var between := Rect2(safe.position.x + btn + 8.0 * u, safe.position.y, safe.size.x - (btn + 8.0 * u) * 2.0, safe.size.y)
	var ways: Array = [[safe, -1], [safe, 0], [narrower, -1], [between, 0], [between, -1], [lower, -1], [lower, 0]]
	var best: Array = ways[ways.size() - 1]
	var best_unit := 0.0
	for way: Array in ways:
		v.fit(way[0], way[1])
		var frame := v.frame_rect().grow(4.0 * u)
		if frame.intersects(menu) or frame.intersects(badge):
			continue
		# Beside only when it is clearly better: under the board Pupu is nearer the thumb.
		var worth := v.unit * (1.0 if way[1] == 0 else 0.96)
		if worth > best_unit:
			best_unit = worth
			best = way
	v.fit(best[0], best[1])


func _layout_battle_wide(safe: Rect2, u: float, btn: float) -> void:
	# Two boards with the middle of the screen (where a foldable folds) between them.
	var strip := 78.0 * u
	var gap := maxf(28.0 * u, safe.size.x * 0.03)
	var center_x: float = m.size.x * 0.5
	var halves: Array[Rect2] = [
		Rect2(safe.position.x, safe.position.y, center_x - gap * 0.5 - safe.position.x, safe.size.y),
		Rect2(center_x + gap * 0.5, safe.position.y, safe.end.x - center_x - gap * 0.5, safe.size.y),
	]
	var under := Rect2(halves[0].position.x, halves[0].position.y + strip, halves[0].size.x, halves[0].size.y - strip)
	var beside := views[0].unit_for(halves[0], -1) > views[0].unit_for(under, 0) * 1.04
	var h := 60.0 * u
	for i in 2:
		if beside:
			# Friends on the outside, each with its warning above its head.
			views[i].fit(halves[i], -1 if i == 0 else 1)
			var col := views[i].hero_column()
			var top := safe.position.y + (btn + 12.0 * u if i == 0 else 8.0 * u)
			var w := minf(col.size.x * 0.92, 190.0 * u)
			var tall := minf(w * 1.25, col.size.y * 0.5 - (top - col.position.y))
			UI.place(trays[i], Rect2(col.get_center().x - w * 0.5, top, w, tall))
		else:
			var half := halves[i]
			views[i].fit(Rect2(half.position.x, half.position.y + strip, half.size.x, half.size.y - strip), 0)
			var r := views[i].frame_rect()
			var x0 := r.position.x + r.size.x * 0.06
			if i == 0:
				x0 = maxf(x0, safe.position.x + btn + 10.0 * u)
			var x1 := r.end.x - r.size.x * 0.06
			UI.place(trays[i], Rect2(x0, safe.position.y + (strip - h) * 0.5, maxf(h * 3.0, x1 - x0), h))


func _layout_battle_tall(safe: Rect2, u: float, btn: float) -> void:
	# A narrow phone held upright: the friend's board is a small live picture at the
	# top right, the child's own board gets the rest.
	var need := views[1].size_units(0)
	var inset_w := safe.size.x * 0.46
	var inset_h := inset_w * need.y / need.x
	var most := safe.size.y * 0.33
	if inset_h > most:
		inset_h = most
		inset_w = inset_h * need.x / need.y
	var tray_h := 58.0 * u
	views[1].fit(Rect2(safe.end.x - inset_w, safe.position.y + tray_h + 6.0 * u, inset_w, inset_h), 0)
	var inset := views[1].screen_rect()
	UI.place(trays[1], Rect2(inset.position.x, safe.position.y, inset.size.x, tray_h))
	var left_w := inset.position.x - safe.position.x - 12.0 * u
	var own_h := 70.0 * u
	UI.place(trays[0], Rect2(safe.position.x, safe.position.y + btn + 14.0 * u, left_w, own_h))
	var top := maxf(inset.end.y, trays[0].position.y + own_h) + 8.0 * u
	# The board may slide up beside the small one when that makes it bigger.
	var own_need := views[0].size_units(0)
	var full := Rect2(safe.position.x, top, safe.size.x, safe.end.y - top)
	var beside := Rect2(safe.position.x, trays[0].position.y + own_h + 8.0 * u, left_w, safe.end.y - trays[0].position.y - own_h - 8.0 * u)
	var unit_full := minf(full.size.x / own_need.x, full.size.y / own_need.y)
	var unit_beside := minf(beside.size.x / own_need.x, beside.size.y / own_need.y)
	views[0].fit(beside if unit_beside > unit_full else full, 0)


# ------------------------------------------------------------------ fingers

func _unhandled_input(event: InputEvent) -> void:
	if _panel != null:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			# Only the first finger counts.
			if _touch == -1 and not _mouse_down:
				_touch = event.index
				_press(event.position)
		elif event.index == _touch:
			_touch = -1
			_release(event.position)
	elif event is InputEventScreenDrag:
		if event.index == _touch:
			_drag(event.position)
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.button_index != MOUSE_BUTTON_LEFT or _touch != -1:
			return
		if event.pressed:
			_mouse_down = true
			_press(event.position)
		elif _mouse_down:
			_mouse_down = false
			_release(event.position)
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		if _mouse_down:
			_drag(event.position)
		elif _touch == -1:
			# A mouse shows the line without being held down.
			_hover = views[0].screen_rect().grow(views[0].unit).has_point(event.position)
			if _hover:
				_angle = views[0].angle_to(event.position)


func _press(at: Vector2) -> void:
	if state != "play":
		return
	_stop_hint()
	_idle = 0.0
	if _swap_hit.has_point(at):
		if field.swap():
			Audio.sfx("swap")
		return
	_aiming = true
	_angle = views[0].angle_to(at)


func _drag(at: Vector2) -> void:
	if _aiming:
		_angle = views[0].angle_to(at)
		_idle = 0.0


func _release(at: Vector2) -> void:
	if not _aiming:
		return
	_aiming = false
	if state != "play":
		return
	_angle = views[0].angle_to(at)
	# Letting go on the whale itself takes the shot back.
	var v := views[0]
	if at.y > v.to_screen(v.launcher()).y + v.unit * 0.75:
		v.hide_aim()
		return
	shoot(_angle)


## The child's shot (also used by tests).
func shoot(angle: float) -> bool:
	if state != "play" or not field.fire(angle):
		return false
	_player_shots += 1
	_idle = 0.0
	if _hint_kind != "":
		Game.mark_seen("hint_" + _hint_kind)
	return true


# ------------------------------------------------------------------ time

func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_time += delta
	if state == "intro":
		_intro -= delta
		_go.visible = true
		_go.text = Game.t("ready") if _intro > 0.55 else Game.t("go")
		_go.scale = Vector2.ONE * (1.0 + 0.12 * sin(_time * 10.0))
		_go.pivot_offset = _go.size * 0.5
		if _intro <= 0.0:
			_go.visible = false
			state = "play"
	elif state == "play":
		_step(delta)
	elif state == "done":
		_done_t -= delta
		if _done_t <= 0.0 and _panel == null and _result != "":
			_show_result()
	_show_lines()
	_move_hint(delta)


func _step(delta: float) -> void:
	steps += 1
	last_delta = delta
	if _demo != null:
		_demo.update(field, delta)
	if is_battle:
		if _test_incoming > 0 and field.incoming.is_empty():
			field.receive(_test_incoming)
		bot.update(battle.sides[1], delta)
		battle.advance(delta)
		if battle.over:
			_finish_battle()
		# A soft tick for every second of the warning.
		var total := field.incoming_total()
		if total > 0:
			var secs := int(ceil(float(field.incoming[0].t)))
			if secs != _tick_left:
				_tick_left = secs
				Audio.sfx("tick")
		else:
			_tick_left = 0
	else:
		field.advance(delta)
		_idle += delta
		if _idle > IDLE_HINT and _hint_t < 0.0 and field.can_fire() and _demo == null and is_nan(_forced_aim):
			_start_hint("idle", 0.0)


func _show_lines() -> void:
	var v := views[0]
	if state != "play":
		v.hide_aim()
	elif not is_nan(_forced_aim):
		v.show_aim(_forced_aim)
	elif _aiming or _hover:
		v.show_aim(_angle)
	elif _demo != null and _demo.decided:
		v.show_aim(_demo.shown_angle)
	elif _hint_t >= 0.0 and _hint_showing():
		v.show_aim(_hint_now(), 0.9)
	else:
		v.hide_aim()
	if is_battle:
		if state == "play" and bot.decided:
			views[1].show_aim(bot.shown_angle)
		else:
			views[1].hide_aim()


# ------------------------------------------------------------------ what happened

func _on_landed(removed: int, bounces: int, _at: Vector2) -> void:
	if removed >= 3 and not Game.seen("three"):
		Game.mark_seen("three")
		Voice.say("say_three")
	elif removed > 0 and bounces > 0:
		Voice.say("say_bounce_pop", 20.0)
	elif removed >= 7:
		Voice.say("say_big", 20.0)


func _on_warned(_n: int) -> void:
	Audio.sfx("warn")
	Voice.say("say_warn", 25.0)


func _on_sent(count: int, from: Vector2, who: int) -> void:
	# Little bubbles fly over to the other side's tray.
	var to := trays[1 - who].target()
	if who == 0:
		Audio.sfx("send")
		Voice.say("say_send", 25.0)
	for i in count:
		var b := UI.image(Art.soap())
		var s: float = 34.0 * float(m.u)
		b.size = Vector2(s, s)
		b.position = from - b.size * 0.5
		_fx.add_child(b)
		var tw := b.create_tween()
		tw.tween_interval(i * 0.05)
		tw.tween_property(b, "position", to - b.size * 0.5, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		tw.tween_callback(b.queue_free)
	trays[1 - who].flash()


func _on_cleared() -> void:
	if state == "done":
		return
	state = "done"
	_stop_hint()
	_stars = Levels.stars_for(level, field.shots)
	Game.complete_level(level, _stars)
	views[0].celebrate()
	_result = "levelwin"
	_done_t = 1.3
	Audio.duck(true)
	Audio.sfx("win")
	Voice.say("say_level_done", 0.0)


func _finish_battle() -> void:
	if state == "done":
		return
	state = "done"
	var won := battle.winner == 0
	_result = "win" if won else "again"
	_done_t = 1.5
	Audio.duck(true)
	if won:
		Game.add_win(tier)
		views[0].celebrate()
		Audio.sfx("win")
		Voice.say("say_win", 0.0)
	else:
		# Nobody is told off: the friend cheers, Pupu smiles, and we go again.
		views[1].cheer(3.0)
		Audio.sfx("again")
		Voice.say("say_again", 0.0)


# ------------------------------------------------------------------ the showing hand

func _start_hint(kind: String, delay: float) -> void:
	_hint_kind = kind if kind != "idle" else ""
	_hint_t = 0.0
	_hint_wait = delay
	_hint_loops = 0
	_hint_angle = float(AI.choose(field, false).angle)
	if kind == "aim":
		Voice.say("say_aim", 0.0)
	elif kind == "bank":
		Voice.say("say_bank", 0.0)
	else:
		Audio.sfx("hint")
		Voice.say("say_hint", 30.0)


const HINT_APPEAR := 0.45
const HINT_SWEEP := 1.3
const HINT_HOLD := 1.1
const HINT_LIFT := 0.45
const HINT_REST := 1.4


func _stop_hint() -> void:
	_hint_t = -1.0
	_hand.visible = false


func _hint_showing() -> bool:
	return _hint_wait <= 0.0 and _hint_t >= HINT_APPEAR * 0.5 and _hint_t < HINT_APPEAR + HINT_SWEEP + HINT_HOLD


## The angle the hand is showing at this moment: it starts on the other side and
## sweeps over to the good shot.
func _hint_now() -> float:
	var from := -signf(_hint_angle) * 0.35 if absf(_hint_angle) > 0.2 else -0.5
	var k := clampf((_hint_t - HINT_APPEAR) / HINT_SWEEP, 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	return lerpf(from, _hint_angle, k)


func _move_hint(delta: float) -> void:
	if _hint_t < 0.0 or state != "play":
		_hand.visible = false
		return
	if _hint_wait > 0.0:
		_hint_wait -= delta
		return
	_hint_t += delta
	var total := HINT_APPEAR + HINT_SWEEP + HINT_HOLD + HINT_LIFT + HINT_REST
	if _hint_t >= total:
		_hint_loops += 1
		if _hint_kind == "" and _hint_loops >= 2:
			# The idle hint shows twice and then waits for the next long pause.
			_stop_hint()
			_idle = 0.0
			return
		_hint_t = 0.0
		_hint_angle = float(AI.choose(field, false).angle)
	var v := views[0]
	var angle := _hint_now()
	var reach := minf(4.2, v.launcher().y - 1.5)
	var at := v.to_screen(v.launcher() + Vector2(sin(angle), -cos(angle)) * reach)
	var size := v.unit * 1.5
	var press_k := clampf(_hint_t / HINT_APPEAR, 0.0, 1.0)
	var lift_k := clampf((_hint_t - HINT_APPEAR - HINT_SWEEP - HINT_HOLD) / HINT_LIFT, 0.0, 1.0)
	_hand.visible = _hint_t < HINT_APPEAR + HINT_SWEEP + HINT_HOLD + HINT_LIFT
	_hand.size = Vector2(size, size)
	# The finger tip sits on the point; the hand comes down to press and lifts to let go.
	_hand.position = at + Vector2(-size * 0.38, -size * 0.1) + Vector2(0, size * 0.25) * (1.0 - press_k) + Vector2(0, -size * 0.3) * lift_k
	_hand.modulate.a = press_k * (1.0 - lift_k)
	_hand.scale = Vector2.ONE * (1.0 + 0.12 * (1.0 - press_k) + 0.15 * lift_k)


# ------------------------------------------------------------------ panels

func open_menu() -> void:
	if _panel != null or state == "done":
		return
	_stop_hint()
	_aiming = false
	_open_panel("pause")
	main.set_user_paused(true)
	Audio.duck(true)


func _close_menu() -> void:
	_close_panel()
	main.set_user_paused(false)
	Audio.duck(false)


func on_back() -> void:
	if _panel_kind == "pause":
		_leave()
	elif _panel != null:
		_leave()
	else:
		open_menu()


func _leave() -> void:
	main.set_user_paused(false)
	Audio.duck(false)
	if is_battle:
		main.show_friends()
	else:
		main.show_map()


func _restart() -> void:
	main.set_user_paused(false)
	Audio.duck(false)
	if is_battle:
		main.show_battle(tier)
	else:
		main.show_level(level)


func _debug_panel(kind: String) -> void:
	if kind == "pause":
		state = "play"
		open_menu()
		return
	state = "done"
	_go.visible = false
	_result = kind
	_stars = 3
	_show_result()


func _show_result() -> void:
	_open_panel(_result)


func _open_panel(kind: String) -> void:
	_close_panel()
	_panel_kind = kind
	_panel = Control.new()
	_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.12, 0.32, 0.5)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(dim)
	var card := Panel.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(card)
	var title := UI.label("", Color.WHITE, UI.INK)
	_panel.add_child(title)
	_panel_parts = {"dim": dim, "card": card, "title": title, "pictures": [], "stars": [], "buttons": [], "row": null}
	var friend: String = AI.TIERS[tier].id
	match kind:
		"pause":
			title.text = Game.t("paused")
			var row := SettingsRow.new()
			_panel.add_child(row)
			_panel_parts.row = row
			_panel_button("gold", "play", _close_menu, true)
			_panel_button("aqua", "again", _restart)
			_panel_button("aqua", "home", _leave)
		"levelwin":
			title.text = Game.t("great") if level < Levels.count() else Game.t("all_done")
			_panel_picture(Art.character("pupu", "cheer"))
			for i in 3:
				var star := UI.image(Art.star(i < _stars))
				_panel.add_child(star)
				_panel_parts.stars.append(star)
				if i < _stars:
					star.scale = Vector2.ZERO
					var tw := star.create_tween()
					tw.tween_interval(0.35 + i * 0.32)
					tw.tween_callback(func() -> void: Audio.sfx("star", [1.0, 1.12, 1.26][i]))
					tw.tween_property(star, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			if level < Levels.count():
				_panel_button("gold", "next", func() -> void: main.show_level(level + 1), true)
			_panel_button("aqua", "again", _restart, level >= Levels.count())
			_panel_button("aqua", "map", _leave)
		"win":
			title.text = Game.t("you_win")
			_panel_picture(Art.character("pupu", "cheer"))
			_panel_picture(Art.character(friend, "happy"))
			_panel_button("gold", "again", _restart, true)
			_panel_button("aqua", "home", _leave)
		"again":
			title.text = Game.t("again")
			_panel_picture(Art.character("pupu", "happy"))
			_panel_picture(Art.character(friend, "cheer"))
			_panel_button("gold", "again", _restart, true)
			_panel_button("aqua", "home", _leave)
	_layout_panel()
	# The card pops in.
	card.scale = Vector2(0.8, 0.8)
	card.modulate.a = 0.0
	var tw := card.create_tween()
	tw.tween_property(card, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(card, "modulate:a", 1.0, 0.15)


func _panel_button(kind: String, icon: String, action: Callable, big := false) -> void:
	var b: Control = Btn.make(kind, icon, action)
	b.set_meta("big", big)
	_panel.add_child(b)
	_panel_parts.buttons.append(b)


func _panel_picture(tex: Texture2D) -> void:
	var t := UI.image(tex)
	_panel.add_child(t)
	_panel_parts.pictures.append(t)


func _close_panel() -> void:
	if _panel != null:
		_panel.queue_free()
		_panel = null
		_panel_kind = ""
		_panel_parts = {}


func _layout_panel() -> void:
	if _panel == null:
		return
	var safe: Rect2 = m.safe
	var u: float = m.u
	var dim: ColorRect = _panel_parts.dim
	dim.position = Vector2.ZERO
	dim.size = m.size
	var pictures: Array = _panel_parts.pictures
	var stars: Array = _panel_parts.stars
	var buttons: Array = _panel_parts.buttons
	var w := minf(safe.size.x * 0.94, 600.0 * u)
	var title_h := 96.0 * u
	var pic_h := 190.0 * u if not pictures.is_empty() else 0.0
	var star_h := 100.0 * u if not stars.is_empty() else 0.0
	var row_h := 96.0 * u if _panel_parts.row != null else 0.0
	var btn_h := 150.0 * u
	var pad := 24.0 * u
	var h := pad * 2.0 + title_h + pic_h + star_h + row_h + btn_h
	if h > safe.size.y:
		# A low window: shrink everything by the same share.
		var k := safe.size.y / h
		title_h *= k
		pic_h *= k
		star_h *= k
		row_h *= k
		btn_h *= k
		pad *= k
		h = safe.size.y
	var card: Panel = _panel_parts.card
	var rect := Rect2(safe.get_center() - Vector2(w, h) * 0.5, Vector2(w, h))
	card.add_theme_stylebox_override("panel", UI.box(Color(0.2, 0.5, 0.86, 0.94), 44.0 * u, Color(1, 1, 1, 0.95), 5.0 * u, 26.0 * u))
	UI.place(card, rect)
	var y := rect.position.y + pad
	UI.place_label(_panel_parts.title, Rect2(rect.position.x + pad, y, w - pad * 2.0, title_h), title_h * 0.66, 0.2)
	y += title_h
	if not pictures.is_empty():
		var each := minf(pic_h, (w - pad * 2.0) / pictures.size())
		var x := rect.get_center().x - each * pictures.size() * 0.5
		for i in pictures.size():
			UI.place(pictures[i], Rect2(x + each * i, y, each, pic_h).grow(-6.0 * u))
		y += pic_h
	if not stars.is_empty():
		var each := minf(star_h, (w - pad * 2.0) / 3.0)
		var x := rect.get_center().x - each * 1.5
		for i in 3:
			var lift := each * 0.12 if i == 1 else 0.0
			UI.place(stars[i], Rect2(x + each * i, y - lift, each, each).grow(-4.0 * u))
		y += star_h
	if _panel_parts.row != null:
		var row: Control = _panel_parts.row
		var b := minf(row_h * 0.84, (w - pad * 2.0 - 30.0 * u) / 4.0)
		var ext := SettingsRow.extent(b, 10.0 * u)
		row.arrange(Vector2(rect.get_center().x - ext.x * 0.5, y + (row_h - b) * 0.5), b, 10.0 * u)
		y += row_h
	var big := btn_h * 0.86
	var small := btn_h * 0.6
	var total := 0.0
	for b: Control in buttons:
		total += (big if b.get_meta("big") else small) + 18.0 * u
	total -= 18.0 * u
	var x := rect.get_center().x - total * 0.5
	for b: Control in buttons:
		var s := big if b.get_meta("big") else small
		UI.place(b, Rect2(x, y + (btn_h - s) * 0.5, s, s))
		x += s + 18.0 * u


func retext() -> void:
	if _panel != null:
		var kind := _panel_kind
		if kind == "pause":
			_panel_parts.title.text = Game.t("paused")
			if _panel_parts.row != null:
				_panel_parts.row.refresh()
