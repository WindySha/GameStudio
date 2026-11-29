extends Node
## Headless checks (never part of normal play):
##   godot --headless --path . -- --selftest --no-save     rule checks of every puzzle + font coverage
##   godot --headless --path . -- --autoplay --no-save     plays every room start to finish
##   add "--room N" to --autoplay to play just one room
##   --demo     (with --autoplay) solve every puzzle with the owl's demonstration instead
##   --resume   leave and re-enter every room at every step (save / restore check)
##   --fuzz     random taps everywhere: nothing may crash
##   --puzzles  every puzzle script's samples() parameters: check_params() must pass and
##              auto_steps() must solve each one through real taps (add "--only NAME" for
##              one puzzle file, e.g. --only lights)
## "--room N" limits every mode to room N; "--rooms A-B" to a range of rooms.
## Exit code 0 = everything passed.

const Art = preload("res://scripts/art.gd")

var main: Control


func _ready() -> void:
	await get_tree().process_frame
	var failures: Array = []
	if Game.args.has("--demo"):
		Engine.time_scale = 20.0
	if Game.args.has("--selftest"):
		failures.append_array(_selftest())
	if Game.args.has("--autoplay"):
		failures.append_array(await _autoplay())
	if Game.args.has("--resume"):
		failures.append_array(await _resume_test())
	if Game.args.has("--fuzz"):
		failures.append_array(await _fuzz())
	if Game.args.has("--puzzles"):
		failures.append_array(await _puzzles())
	if failures.is_empty():
		print("ALL OK")
	else:
		for line in failures:
			print("FAIL: ", line)
	get_tree().quit(0 if failures.is_empty() else 1)


## "" when the room script loads and can be instantiated, otherwise why not.
func _room_problem(info: Dictionary) -> String:
	if not ResourceLoader.exists(info.script):
		return "room %d: script missing" % info.id
	var script: Script = load(info.script)
	if script == null or not script.can_instantiate():
		return "room %d: script does not load (parse error?)" % info.id
	return ""


## The rooms the switches ask for ("--room N", "--rooms A-B", default all).
func _rooms() -> Array:
	var lo := 1
	var hi := Game.ROOMS.size()
	if Game.arg_value("--room") != "":
		lo = int(Game.arg_value("--room"))
		hi = lo
	elif Game.arg_value("--rooms") != "":
		var parts := Game.arg_value("--rooms").split("-")
		lo = int(parts[0])
		hi = int(parts[parts.size() - 1])
	return Game.ROOMS.filter(func(info: Dictionary) -> bool: return info.id >= lo and info.id <= hi)


func _autoplay() -> Array:
	var failures: Array = []
	for info in _rooms():
		var problem := _room_problem(info)
		if problem != "":
			failures.append(problem)
			continue
		Game.room_data(info.id).state = {}
		main.show_room(info.id)
		await get_tree().process_frame
		await get_tree().process_frame
		var screen: Control = main.screen
		if screen.room == null:
			failures.append("room %d: the room did not start" % info.id)
			continue
		var room: Node2D = screen.room
		var steps: Array = room.walkthrough()
		screen.bot_demo = Game.args.has("--demo")
		var error: String = await screen.bot_run(steps)
		if error != "":
			failures.append("room %d: %s" % [info.id, error])
		elif not screen.escaped:
			failures.append("room %d: walkthrough finished but the room is not escaped" % info.id)
		else:
			var open_hints := 0
			for step in room.hints():
				if not step.done:
					open_hints += 1
			if open_hints > 0:
				failures.append("room %d: %d hint steps are still not done after escaping" % [info.id, open_hints])
			if not room.inv.is_empty():
				failures.append("room %d: items left over at the end: %s" % [info.id, str(room.inv)])
			print("room %d escaped in %d steps, clues %s" % [info.id, steps.size(), str(room.clues)])
	return failures


## Leaves each room at every possible moment, restores it from the save data (through
## real JSON, as the save file does) and checks that it can still be finished.
func _resume_test() -> Array:
	var failures: Array = []
	var runs := 0
	for info in _rooms():
		var problem := _room_problem(info)
		if problem != "":
			failures.append(problem)
			continue
		var probe: Node2D = load(info.script).new()
		var steps: Array = probe.walkthrough()
		probe.free()
		for cut in range(1, steps.size()):
			if steps[cut][0] == "solve":
				continue
			Game.room_data(info.id).state = {}
			Game.room_data(info.id).cleared = false
			main.show_room(info.id)
			await get_tree().process_frame
			var error: String = await main.screen.bot_run(steps.slice(0, cut))
			if error == "":
				var state: Variant = JSON.parse_string(JSON.stringify(Game.room_data(info.id).state))
				Game.room_data(info.id).state = state
				main.show_room(info.id)
				await get_tree().process_frame
				await get_tree().process_frame
				error = await main.screen.bot_run(steps.slice(cut))
				if error == "" and not main.screen.escaped:
					error = "not escaped"
			if error != "":
				failures.append("room %d, resumed after step %d: %s" % [info.id, cut, error])
			runs += 1
	print("resume test: %d save-and-return runs" % runs)
	return failures


## Taps things in a random order, with random items, pressing random puzzle zones and
## asking for hints. Nothing may crash (watch the output for SCRIPT ERROR) and the
## inventory must never overflow.
func _fuzz() -> Array:
	var failures: Array = []
	var rng := RandomNumberGenerator.new()
	for info in _rooms():
		var problem := _room_problem(info)
		if problem != "":
			failures.append(problem)
			continue
		rng.seed = 1000 + info.id
		Game.room_data(info.id).state = {}
		main.show_room(info.id)
		await get_tree().process_frame
		var screen: Control = main.screen
		screen.fast = true
		var taps := 0
		for i in 400:
			if screen.escaped:
				break
			var room: Node2D = screen.room
			if screen._overlay.get_child_count() > 0:
				screen._close_overlay()
			if screen.puzzle != null:
				var pz: Control = screen.puzzle
				await get_tree().process_frame
				for k in rng.randi_range(0, 12):
					if not is_instance_valid(pz) or pz.done or pz.zones.is_empty():
						break
					pz.press(pz.zones[rng.randi_range(0, pz.zones.size() - 1)][1])
					await get_tree().process_frame
				if rng.randf() < 0.2:
					screen.give_hint()
				if is_instance_valid(pz) and not pz.is_queued_for_deletion():
					pz.close()
				await get_tree().process_frame
				continue
			var enabled: Array = room.spots.filter(func(spot: Dictionary) -> bool: return room.spot_enabled(spot))
			var spot: Dictionary = enabled[rng.randi_range(0, enabled.size() - 1)]
			var point: Vector2 = screen._bot_point(spot.id)
			if point == Vector2.INF:
				continue
			if not room.inv.is_empty() and rng.randf() < 0.6:
				screen.selected = room.inv[rng.randi_range(0, room.inv.size() - 1)]
			if rng.randf() < 0.05:
				screen.give_hint()
			screen._stage_tap(point + screen._origin)
			taps += 1
			if room.inv.size() > 5:
				failures.append("room %d: more than 5 items carried: %s" % [info.id, str(room.inv)])
				break
			await get_tree().process_frame
		print("fuzz room %d: %d taps, escaped=%s, flags=%d, items=%s" % [info.id, taps, str(screen.escaped), screen.room.st.size(), str(screen.room.inv)])
	return failures


func _selftest() -> Array:
	var failures: Array = []
	var rooms := _rooms()
	var files := _scripts("res://scripts")
	if rooms.size() < Game.ROOMS.size():
		# just these rooms and the puzzle scripts they mention
		var paths: Array = rooms.map(func(info: Dictionary) -> String: return info.script)
		var source := ""
		for path: String in paths:
			if ResourceLoader.exists(path):
				source += FileAccess.get_file_as_string(path)
		files = files.filter(func(path: String) -> bool:
			return paths.has(path) or (path.contains("/puzzles/") and source.contains(path)))
	# 1. every Chinese character and symbol used in the scripts exists in the game fonts
	var missing := {}
	for path in files:
		var text := FileAccess.get_file_as_string(path)
		for i in text.length():
			var code := text.unicode_at(i)
			if code > 126 and not Art.CJK.has_char(code) and not ThemeDB.fallback_font.has_char(code):
				missing[text[i]] = path.get_file()
	if not missing.is_empty():
		failures.append("characters missing from the font: %s" % str(missing))
	# 2. static rule checks supplied by puzzles and rooms (static func selftest() -> Array)
	for path in files:
		if not (path.contains("/puzzles/") or path.contains("/rooms/")):
			continue
		var script: Script = load(path)
		if script == null or not script.can_instantiate():
			failures.append("%s does not load (parse error?)" % path)
			continue
		for method in script.get_script_method_list():
			if method.name == "selftest":
				for line in script.call("selftest"):
					failures.append("%s: %s" % [path.get_file(), line])
				print("selftest ran: ", path.get_file())
	# 3. every room has usable hints and a walkthrough
	for info in rooms:
		var problem := _room_problem(info)
		if problem != "":
			failures.append(problem)
			continue
		var room: Node2D = load(info.script).new()
		room.setup()
		var items: Dictionary = room.room_items()
		for step in room.walkthrough():
			if step[0] == "use" and not items.has(step[1]):
				failures.append("room %d: walkthrough uses unknown item %s" % [info.id, step[1]])
			if step[0] in ["tap", "use"] and room.spot_rect(step[step.size() - 1]).size.x <= 0.0:
				failures.append("room %d: walkthrough taps unknown hotspot %s" % [info.id, step[step.size() - 1]])
		for step in room.hints():
			if step.tips.is_empty():
				failures.append("room %d: a hint step has no tips" % info.id)
			if step.has("spot") and room.spot_rect(step.spot).size.x <= 0.0:
				failures.append("room %d: hint points at unknown hotspot %s" % [info.id, step.spot])
		for spot in room.spots:
			var r: Rect2 = spot.rect
			if r.position.x < 100 or r.end.x > 1180 or r.position.y < 10 or r.end.y > 690:
				failures.append("room %d: hotspot %s reaches outside the safe area" % [info.id, spot.id])
		for clue in room.room_clues():
			if str(room.room_clues()[clue]) == "":
				failures.append("room %d: clue %s has no title" % [info.id, clue])
		room.free()
	return failures


## Every puzzle that offers samples() is opened with each sample in the sandbox room,
## its check_params() must report nothing, and auto_steps() must solve it through taps.
func _puzzles() -> Array:
	var failures: Array = []
	var only := Game.arg_value("--only")
	for path: String in _scripts("res://scripts/puzzles"):
		if only != "" and path.get_file().get_basename() != only:
			continue
		var script: Script = load(path)
		if script == null or not script.can_instantiate():
			failures.append("%s does not load (parse error?)" % path.get_file())
			continue
		var has_samples := false
		var has_check := false
		for method in script.get_script_method_list():
			has_samples = has_samples or method.name == "samples"
			has_check = has_check or method.name == "check_params"
		if not has_samples:
			continue
		var samples: Array = script.call("samples")
		for k in samples.size():
			var params: Dictionary = samples[k]
			var label := "%s sample %d" % [path.get_file(), k]
			if has_check:
				var started := Time.get_ticks_msec()
				for line in script.call("check_params", params):
					failures.append("%s: %s" % [label, line])
				var spent := Time.get_ticks_msec() - started
				if spent > 3000:
					print("  (check_params of %s took %d ms)" % [label, spent])
			Game.room_data(0).state = {}
			main.show_room(0)
			await get_tree().process_frame
			var screen: Control = main.screen
			screen.fast = true
			screen.open_puzzle(path, params)
			var error: String = await screen._bot_step(["solve"])
			if error != "":
				failures.append("%s: %s" % [label, error])
			else:
				print("puzzle ok: ", label)
	return failures


func _scripts(dir: String) -> Array:
	var found: Array = []
	for file in DirAccess.get_files_at(dir):
		if file.ends_with(".gd"):
			found.append(dir + "/" + file)
	for sub in DirAccess.get_directories_at(dir):
		found.append_array(_scripts(dir + "/" + sub))
	return found
