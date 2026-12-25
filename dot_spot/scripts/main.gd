extends Node
## Root of the game: shows one screen at a time (title, map, a picture) with a short fade
## between them, and routes the Android back button one screen back.
## With --selftest it runs the checks instead and quits (see scripts/selftest.gd).

const Levels = preload("res://scripts/levels.gd")
const PAPER := Color("fff3d6")

var screen: Node
var _fader: ColorRect
var _busy := false


func _ready() -> void:
	if Game.args.has("--selftest"):
		var test: Node = load("res://scripts/selftest.gd").new()
		test.main = self
		add_child(test)
		return
	_make_fader()
	var start := Game.arg_value("--level")
	if start != "":
		show_level(clampi(int(start), 1, Levels.count()))
	elif Game.arg_value("--screen") == "map":
		show_map()
	else:
		show_title()


func _make_fader() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	_fader = ColorRect.new()
	_fader.color = PAPER
	_fader.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fader.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fader)


func show_title() -> void:
	_swap(load("res://scripts/ui/title.gd").new())


func show_map() -> void:
	_swap(load("res://scripts/ui/map.gd").new())


func show_level(number: int) -> void:
	if number > Levels.count():
		show_map()
		return
	var s: Node = load("res://scripts/ui/play.gd").new()
	s.number = number
	_swap(s)


func _swap(next: Node) -> void:
	if _busy:
		next.free()
		return
	next.set("main", self)
	if screen == null or _fader == null:
		_replace(next)
		if _fader:
			create_tween().tween_property(_fader, "color:a", 0.0, 0.4)
		return
	_busy = true
	Audio.sfx("page", 1.0, -4.0)
	Voice.hush()
	var tw := create_tween()
	tw.tween_property(_fader, "color:a", 1.0, 0.2)
	tw.tween_callback(_replace.bind(next))
	tw.tween_interval(0.08)
	tw.tween_property(_fader, "color:a", 0.0, 0.32)
	tw.tween_callback(func() -> void: _busy = false)


func _replace(next: Node) -> void:
	if screen != null:
		remove_child(screen)
		screen.queue_free()
	screen = next
	add_child(next)
	move_child(next, 0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and event is InputEventKey and event.keycode == KEY_ESCAPE:
		_back()


func _back() -> void:
	if screen != null and screen.has_method("on_back") and not _busy:
		screen.on_back()
