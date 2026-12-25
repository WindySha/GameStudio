extends Node
## Root of the game: shows one screen at a time (title, the two modes, the map, the
## friends, a level or a battle) with a short fade between them, routes the Android
## back button, and puts everything to sleep when the app is not in front.
## With a test switch (see game.gd) it runs the checks instead and quits.

var screen: Control
var _fader: ColorRect
var _busy := false
var _away := false
## The player opened the pause panel.
var user_paused := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Game.args.has("--selftest"):
		var test: RefCounted = load("res://scripts/test/selftest.gd").new()
		var failed: int = test.run(Game)
		get_tree().quit(1 if failed > 0 else 0)
		return
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	_fader = ColorRect.new()
	_fader.color = Color("2a72cc")
	_fader.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fader.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fader)

	if Game.args.has("--resizetest"):
		var tester: Node = load("res://scripts/test/resize_test.gd").new()
		tester.main = self
		add_child(tester)
		return
	var where := Game.arg_value("--screen")
	if Game.arg_value("--level") != "":
		show_level(int(Game.arg_value("--level")))
	elif Game.arg_value("--battle") != "":
		show_battle(int(Game.arg_value("--battle")) - 1)
	elif where == "modes":
		show_modes()
	elif where == "map":
		show_map()
	elif where == "friends":
		show_friends()
	elif where == "levelwin":
		show_level(maxi(1, int(Game.arg_value("--at"))))
	elif where == "win" or where == "again" or where == "pause":
		show_battle(maxi(1, int(Game.arg_value("--at"))) - 1)
	else:
		show_title()


func show_title() -> void:
	_swap(load("res://scripts/ui/title.gd").new())


func show_modes() -> void:
	_swap(load("res://scripts/ui/modes.gd").new())


func show_map() -> void:
	_swap(load("res://scripts/ui/map.gd").new())


func show_friends() -> void:
	_swap(load("res://scripts/ui/friends.gd").new())


func show_level(number: int) -> void:
	var s: Control = load("res://scripts/ui/play.gd").new()
	s.level = clampi(number, 1, Game.Levels.count())
	_swap(s)


func show_battle(tier: int) -> void:
	var s: Control = load("res://scripts/ui/play.gd").new()
	s.is_battle = true
	s.tier = clampi(tier, 0, 2)
	_swap(s)


func _swap(next: Control) -> void:
	if _busy:
		next.free()
		return
	next.set("main", self)
	set_user_paused(false)
	Voice.stop()
	if screen == null:
		_replace(next)
		create_tween().tween_property(_fader, "color:a", 0.0, 0.5)
		return
	_busy = true
	_fader.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(_fader, "color:a", 1.0, 0.2)
	tw.tween_callback(_replace.bind(next))
	tw.tween_interval(0.06)
	tw.tween_property(_fader, "color:a", 0.0, 0.32)
	tw.tween_callback(func() -> void:
		_fader.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_busy = false)


func _replace(next: Control) -> void:
	if screen != null:
		remove_child(screen)
		screen.queue_free()
	screen = next
	# Screens stop when the game is paused; this node and the sounds do not.
	next.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(next)
	move_child(next, 0)


func set_user_paused(on: bool) -> void:
	user_paused = on
	_apply_pause()


func _apply_pause() -> void:
	var stop := user_paused or _away
	get_tree().paused = stop
	# Music keeps playing softly behind the pause panel, but not behind another app.
	Audio.set_paused(_away)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_back()
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			if not Game.args.has("--keep-running"):
				_away = true
				Voice.stop()
				_apply_pause()
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED:
			_away = false
			_apply_pause()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and event is InputEventKey and event.keycode == KEY_ESCAPE:
		_back()


func _back() -> void:
	if screen != null and not _busy:
		screen.on_back()
