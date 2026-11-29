extends Control
## Root of the game: shows one screen at a time (title, castle hall, a room, the ending)
## with a short fade between them, and routes the Android back button.

const Art = preload("res://scripts/art.gd")

var screen: Control
var _holder: Control
var _fader: ColorRect
var _instant := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var look := Theme.new()
	look.default_font = Art.FONT
	theme = look
	_holder = Control.new()
	_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_holder)
	_fader = ColorRect.new()
	_fader.color = Art.NAVY
	_fader.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fader.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fader)

	if Game.args.has("--selftest") or Game.args.has("--autoplay") or Game.args.has("--resume") or Game.args.has("--fuzz") or Game.args.has("--puzzles"):
		_instant = true
		var bot: Node = load("res://scripts/bot.gd").new()
		bot.main = self
		add_child(bot)
		return
	var puzzle_arg := Game.arg_value("--puzzle")
	if puzzle_arg != "":
		_instant = true
		show_room(0)
		_instant = false
		screen.room.preview(puzzle_arg, int(Game.arg_value("--sample")))
		return
	var room_arg := Game.arg_value("--room")
	if room_arg != "":
		_instant = true
		show_room(int(room_arg))
		_instant = false
		var steps := Game.arg_value("--steps")
		if steps != "":
			var error: String = await screen.bot_run(screen.room.walkthrough(), int(steps), int(Game.arg_value("--psteps")))
			if error != "":
				push_error(error)
			elif screen.escaped:
				screen._open_win(3, 0)
		return
	match Game.arg_value("--screen"):
		"map":
			show_map(int(Game.arg_value("--chapter")) - 1)
		"ending":
			show_ending(1)
		"finale":
			show_ending(2)
		_:
			show_title()


func show_title() -> void:
	_swap(load("res://scripts/title.gd").new())


## chapter: which chapter page to open (0-based); -1 = the one the player is working on.
func show_map(chapter := -1) -> void:
	var m: Control = load("res://scripts/map.gd").new()
	m.chapter = chapter
	_swap(m)


func show_room(id: int) -> void:
	var s: Control = load("res://scripts/room_screen.gd").new()
	s.room_id = id
	_swap(s)


## kind 1 = the professor is free (end of chapter one), 2 = the Heart of Riddles (the end).
func show_ending(kind := 1) -> void:
	var e: Control = load("res://scripts/ending.gd").new()
	e.kind = kind
	_swap(e)


func _swap(next: Control) -> void:
	next.set("main", self)
	if _instant or screen == null:
		_replace(next)
		var tw0 := create_tween()
		tw0.tween_property(_fader, "color:a", 0.0, 0.3)
		return
	_fader.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(_fader, "color:a", 1.0, 0.2)
	tw.tween_callback(_replace.bind(next))
	tw.tween_property(_fader, "color:a", 0.0, 0.3)
	tw.tween_callback(func() -> void: _fader.mouse_filter = Control.MOUSE_FILTER_IGNORE)


func _replace(next: Control) -> void:
	if screen != null:
		_holder.remove_child(screen)
		screen.queue_free()
	screen = next
	_holder.add_child(next)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and event is InputEventKey and event.keycode == KEY_ESCAPE:
		_back()


func _back() -> void:
	if screen != null and screen.has_method("on_back") and _fader.mouse_filter == Control.MOUSE_FILTER_IGNORE:
		screen.on_back()
