extends Node
## Root of the game: shows one screen at a time (title, the map of lanterns, an island,
## the ending) with a short fade between them, and routes the Android back button.
## With a test switch (see game.gd) it runs the checks instead and quits.

const Bot = preload("res://scripts/bot.gd")
const Levels = preload("res://scripts/levels.gd")
const Pal = preload("res://scripts/art/palette.gd")

var screen: Node
var _fader: ColorRect
var _busy := false


func _ready() -> void:
	if Game.args.has("--solve"):
		_solve()
		return
	if Game.args.has("--selftest"):
		_selftest()
		return
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	_fader = ColorRect.new()
	_fader.color = Pal.NIGHT
	_fader.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fader.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fader)

	if Game.args.has("--inputtest"):
		var tester: Node = load("res://scripts/input_test.gd").new()
		tester.main = self
		add_child(tester)
		return
	var start := Game.arg_value("--demo")
	if start == "":
		start = Game.arg_value("--level")
	if start != "":
		show_level(clampi(int(start), 1, Levels.count()))
	elif Game.arg_value("--screen") == "map":
		show_map()
	elif Game.arg_value("--screen") == "ending":
		show_ending()
	else:
		show_title()


func show_title() -> void:
	_swap(load("res://scripts/ui/title.gd").new())


func show_map() -> void:
	_swap(load("res://scripts/ui/map.gd").new())


func show_level(number: int) -> void:
	var s: Node = load("res://scripts/ui/play.gd").new()
	s.number = number
	_swap(s)


func show_ending() -> void:
	_swap(load("res://scripts/ui/ending.gd").new())


func _swap(next: Node) -> void:
	if _busy:
		next.free()
		return
	next.set("main", self)
	if screen == null:
		_replace(next)
		create_tween().tween_property(_fader, "color:a", 0.0, 0.5)
		return
	_busy = true
	_fader.mouse_filter = Control.MOUSE_FILTER_STOP
	Audio.sfx("page", 1.0, -4.0)
	var tw := create_tween()
	tw.tween_property(_fader, "color:a", 1.0, 0.22)
	tw.tween_callback(_replace.bind(next))
	tw.tween_interval(0.08)
	tw.tween_property(_fader, "color:a", 0.0, 0.38)
	tw.tween_callback(func() -> void:
		_fader.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_busy = false)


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


# ----------------------------------------------------------------- checks

func _solve() -> void:
	# Prints one solution step by step: --solve N [--loose] [--nodew] [--deadends]
	var bot := Bot.new()
	bot.setup(Levels.get_level(int(Game.arg_value("--solve"))))
	bot.logic.strict = not Game.args.has("--loose")
	bot.logic.need_dew = not Game.args.has("--nodew")
	var sol: Dictionary = bot.logic.solve(600000)
	print("cost %d, %d states%s" % [sol.cost, sol.states, " CAPPED" if sol.capped else ""])
	for step: Array in sol.steps:
		print("  ", step)
	if Game.args.has("--deadends"):
		print(bot.logic.dead_ends())
	get_tree().quit(0)


func _selftest() -> void:
	var only := int(Game.arg_value("--level"))
	var from := int(Game.arg_value("--from"))
	var failed := 0
	for level: Dictionary in Levels.all():
		if (only > 0 and level.number != only) or level.number < from:
			continue
		var r: Dictionary = await Bot.check(level, not Game.args.has("--fast"), Game.args.has("--deadends"))
		print("%2d %s  %s" % [r.number, r.name, "OK" if r.ok else "FAILED"])
		for p: String in r.problems:
			print("     ! ", p)
		if r.has("cost"):
			print("     spirit moves %d (with dew %d, loose %s), searched %d states%s, bot %.0f s, %d ms" % [
				r.cost, r.full_cost, str(r.get("loose_cost", "-")), r.full_states, " CAPPED" if r.capped else "", r.get("seconds", 0.0), r.get("ms", 0)])
			print("     ", r.steps)
			if r.has("dead_ends"):
				print("     dead ends: %d of %d states" % [r.dead_ends.stuck, r.dead_ends.states])
			if r.has("loose_cost") and r.loose_cost < r.cost:
				print("     shortcut for a nimble player: ", r.loose_steps)
		if not r.ok:
			failed += 1
	print("selftest: %s" % ("all good" if failed == 0 else "%d FAILED" % failed))
	get_tree().quit(1 if failed > 0 else 0)
