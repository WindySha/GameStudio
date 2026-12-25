extends Node
## The checks that need no screen (run by tools/check.sh):
##   godot --headless --path . -- --selftest --no-save
##
##   1. every level passes the validator (scripts/validator.gd)
##   2. the rules: taps on either picture, bouncing fingers, wild tapping, second fingers,
##      hint timing, nothing that can be lost
##   3. the screens fit every supported screen shape, and folding a phone in the middle of
##      a picture loses nothing
##   4. saving and loading
##   5. a bot plays all fifteen pictures through on the real play screen
## Prints one line per check and ends with "selftest: all good" or "selftest: N FAILED".

const Levels = preload("res://scripts/levels.gd")
const Scene = preload("res://scripts/scene.gd")
const Session = preload("res://scripts/session.gd")
const Validator = preload("res://scripts/validator.gd")
const Layout = preload("res://scripts/layout.gd")
const Strings = preload("res://scripts/strings.gd")

var main: Node
var failed := 0
var checks := 0


func _ready() -> void:
	await get_tree().process_frame
	_levels()
	_rules()
	_layouts()
	_saving()
	_assets()
	await _play_everything()
	await _fold_while_playing()
	await _fingers()
	print("selftest: %s (%d checks)" % ["all good" if failed == 0 else "%d FAILED" % failed, checks])
	get_tree().quit(1 if failed > 0 else 0)


func ok(condition: bool, what: String) -> bool:
	checks += 1
	if not condition:
		failed += 1
		print("   ! FAILED: ", what)
	return condition


# ------------------------------------------------------------------ 1. levels

func _levels() -> void:
	print("== levels")
	var used := {}
	var only := int(Game.arg_value("--level"))
	ok(Levels.count() == 15, "there are 15 levels")
	for level: Dictionary in Levels.all():
		if only > 0 and level.n != only:
			continue
		var problems := Validator.check(level)
		var kinds := []
		for d: Dictionary in level.diffs:
			used[d.t] = int(used.get(d.t, 0)) + 1
			kinds.append(d.t)
		print("%2d %-9s %2d things, %d differences (%s)  %s" % [level.n, level.key, level.objs.size(), level.diffs.size(), ", ".join(kinds), "OK" if problems.is_empty() else "FAILED"])
		for p: String in problems:
			print("     ! ", p)
		ok(problems.is_empty(), "level %d is valid" % level.n)
		ok(Strings.T.has("lv_" + str(level.key)), "level %d has a name" % level.n)
		if Game.args.has("--verbose-zones"):
			for z: Dictionary in Scene.zones(level):
				print("       %-12s %-9s centre %4.0f,%4.0f  zone %3.0f x %3.0f  change %3.0f x %3.0f" % [z.id, z.type, z.c.x, z.c.y, z.rx * 2, z.ry * 2, z.box.size.x, z.box.size.y])
	if only == 0:
		for t: String in Validator.TYPES:
			ok(int(used.get(t, 0)) > 0, "the kind of difference '%s' is used" % t)
		print("   kinds used: ", used)
	var line := "   picture size on each screen:"
	for screen: Array in Validator.SCREENS:
		line += "  %dx%d %.0f dp" % [screen[0], screen[1], Validator.picture_dp(screen)]
	print(line)
	# the validator itself: it must notice what it is there to notice
	var a := Color("ee5b5b")
	var b := Color("5cbf6c")
	ok(not Validator._check_colours("x", {"c": a}, {"set": {"c": b}}).is_empty(), "red against green of the same brightness is rejected")
	ok(Validator._check_colours("x", {"c": a}, {"set": {"c": Color("ffd34d")}}).is_empty(), "red against yellow is accepted")
	var broken: Dictionary = Levels.get_level(1).duplicate(true)
	broken.n = 101
	broken.objs[0]["x"] = 700
	broken.diffs.append({"id": "pig", "t": "direction", "set": {"x": 600}})
	ok(not Validator.check(broken).is_empty(), "a broken copy of level 1 is rejected")


# ------------------------------------------------------------------ 2. rules

func _wrong_spot(s: Session) -> Vector2:
	for y in range(40, 800, 40):
		for x in range(40, 800, 40):
			if s.zone_at(Vector2(x, y)) < 0:
				return Vector2(x, y)
	return Vector2(-1, -1)


func _rules() -> void:
	print("== rules")
	var level := Levels.get_level(5)
	var s := Session.new()
	s.setup(level, 0)
	var miss := _wrong_spot(s)
	ok(s.total() == level.diffs.size(), "one zone per difference")
	ok(s.tap(miss, 1000).r == "wrong" and s.found_count == 0, "a wrong tap finds nothing and takes nothing")
	ok(s.tap(s.zones[0].c, 1100).r == "ignored" and s.found_count == 0, "a second tap 0.1 s later is a bounce")
	var hit := s.tap(s.zones[0].c, 2000)
	ok(hit.r == "found" and hit.zone == 0 and hit.nth == 1 and s.found_count == 1, "a tap in a zone finds it")
	ok(s.tap(s.zones[0].c, 3000).r == "wrong" and s.found_count == 1, "a found difference cannot be found twice")
	# every point of a zone counts, a point just outside does not
	var z: Dictionary = s.zones[1]
	ok(s.zone_at(z.c + Vector2(z.rx * 0.95, 0)) == 1 and s.zone_at(z.c - Vector2(0, z.ry * 0.95)) == 1, "the whole zone counts")
	ok(s.zone_at(z.c + Vector2(z.rx * 1.05, 0)) != 1, "just outside the zone does not")
	# wild tapping: a short rest, nothing lost
	s.setup(level, 0)
	var t := 10000
	var answers := []
	for i in 4:
		answers.append(s.tap(miss, t).r)
		t += 300
	ok(answers == ["wrong", "wrong", "wrong", "rest"], "four wild taps in a row start a short rest: " + str(answers))
	ok(s.tap(s.zones[0].c, t + 200).r == "ignored" and s.found_count == 0, "taps during the rest do nothing")
	ok(s.tap(s.zones[0].c, t + Session.REST_MS + 100).r == "found", "after the rest everything works again")
	ok(s.found_count == 1, "the rest took nothing away")
	# slow wrong taps never start a rest
	s.setup(level, 0)
	var rests := 0
	for i in 12:
		if s.tap(miss, 20000 + i * 1500).r == "rest":
			rests += 1
	ok(rests == 0, "calm wrong taps never start a rest")
	# hints
	s.setup(level, 0)
	ok(not s.tick(19900) and s.hint_stage == 0, "no hint before 20 s")
	ok(s.tick(20000) and s.hint_stage == 1 and s.hint_zone == 0, "a first hint after 20 s without progress")
	ok(not s.tick(25000), "the hint does not repeat while nothing changes")
	ok(s.tick(32000) and s.hint_stage == 2, "it gets clearer after 12 more seconds")
	ok(s.tick(44000) and s.hint_stage == 3, "and clearest after another 12")
	ok(not s.tick(200000) and s.hint_stage == 3, "then it stays")
	ok(s.tap(s.zones[0].c, 201000).r == "found" and s.hint_stage == 0 and s.hint_zone == -1, "finding something ends the hint")
	ok(not s.tick(220000) and s.tick(221000) and s.hint_zone == 1, "the next hint points at something not yet found")
	s.setup(level, 0)
	ok(s.ask_hint(500) == 0 and s.hint_stage == 2, "the hint button gives a clear hint at once")
	ok(s.ask_hint(900) == 0 and s.hint_stage == 3, "asking again gives the clearest one")
	ok(s.ask_hint(1300) == 0 and s.hint_stage == 3 and s.found_count == 0, "asking as often as you like costs nothing")
	# the whole level, alternating pictures does not matter to the rules; ends complete
	s.setup(level, 0)
	t = 1000
	for i in s.total():
		var r := s.tap(s.zones[i].c, t)
		ok(r.r == "found" and r.last == (i == s.total() - 1), "difference %d is found, last one says so" % i)
		t += 1000
	ok(s.complete() and s.tap(miss, t).r == "ignored" and not s.tick(t + 100000), "a finished picture needs nothing more")


# ------------------------------------------------------------------ 3. layouts

func _layouts() -> void:
	print("== screen shapes")
	for screen: Array in Validator.SCREENS:
		var px := Vector2(screen[0], screen[1])
		var size := Validator.logical_size(px)
		# no cut-outs; a camera hole and a gesture bar where a phone held this way has them;
		# and, to be hard on it, a thick rim all round
		var notch: Array = [110, 0, 0, 60] if px.x > px.y else [0, 120, 0, 60]
		for inset: Array in [[0, 0, 0, 0], notch, [90, 90, 90, 90]]:
			var safe: Rect2 = Game.inset_rect(size, px, inset)
			var lay := Layout.play(size, safe)
			var a: Rect2 = lay.rects[0]
			var b: Rect2 = lay.rects[1]
			var where := "%dx%d inset %s" % [screen[0], screen[1], str(inset)]
			ok(safe.encloses(a) and safe.encloses(b), where + ": both pictures inside the safe area")
			ok(not a.grow(1.0).intersects(b), where + ": the pictures do not overlap")
			ok(not lay.bar.intersects(a.grow(-1.0)) and not lay.bar.intersects(b.grow(-1.0)), where + ": the buttons do not cover a picture")
			ok(is_equal_approx(a.size.x, a.size.y) and a.size == b.size, where + ": two equal squares")
			var dp := float(lay.pic) * (px.x / size.x) / float(screen[2])
			var zone_dp := dp * 2.0 * Scene.MIN_R / Scene.SIZE
			ok(zone_dp >= (52.0 if inset == [90, 90, 90, 90] else 64.0), where + ": the smallest tap zone is %.0f dp" % zone_dp)
			if inset == [0, 0, 0, 0]:
				var wide := px.x > px.y
				if Layout.near_square(size):
					# the gap between the pictures is on the middle line, where the hinge is
					if lay.arrange == Layout.SIDE:
						ok(absf((a.end.x + b.position.x) * 0.5 - size.x * 0.5) < 0.6, where + ": the gap is on the hinge")
					else:
						ok(absf((a.end.y + b.position.y) * 0.5 - size.y * 0.5) < 0.6, where + ": the gap is on the hinge")
				else:
					ok(lay.arrange == (Layout.SIDE if wide else Layout.STACK), where + ": side by side when wide, stacked when tall")
				print("   %-38s %4dx%-4d  %s, buttons %s, picture %.0f dp" % [screen[3], screen[0], screen[1], lay.arrange, lay.hud, dp])
	var grid := Layout.grid(15, Rect2(0, 0, 1000, 500), 10.0)
	ok(grid.rects.size() == 15 and grid.cols * grid.rows >= 15, "the map grid has room for all pictures")
	for i in 15:
		for j in range(i + 1, 15):
			if (grid.rects[i] as Rect2).intersects(grid.rects[j]):
				ok(false, "map cells %d and %d overlap" % [i, j])
	ok(Rect2(0, 0, 1000, 500).grow(0.5).encloses(grid.rects[14]), "the map grid stays inside its area")
	ok(Game.inset_rect(Vector2(1280, 720), Vector2(1280, 720), [9000, -5, 0, 0]).size.x >= 1280 * 0.79, "nonsense insets are limited")


# ------------------------------------------------------------------ 4. saving

func _saving() -> void:
	print("== saving")
	var before: Dictionary = Game.save.duplicate(true)
	var was_no_save: bool = Game.no_save
	var path := "user://selftest_save.json"
	Game.no_save = false
	Game.save = {"music": false, "sfx": true, "voice": false, "lang": "en", "done": {"1": true, "2": true}, "seen_demo": true}
	Game.write(path)
	Game.save = {"music": true, "sfx": true, "voice": true, "lang": "", "done": {}, "seen_demo": false}
	Game.read_save(FileAccess.get_file_as_string(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	ok(Game.save.music == false and Game.save.voice == false and Game.save.lang == "en" and Game.save.seen_demo == true, "settings survive saving and loading")
	ok(Game.is_done(1) and Game.is_done(2) and not Game.is_done(3), "finished pictures survive saving and loading")
	ok(Game.is_unlocked(3) and not Game.is_unlocked(4), "the next picture is open, the one after is not")
	ok(Game.next_level() == 3 and Game.done_count() == 2, "the game knows where to go on")
	Game.read_save("not json at all {{{")
	Game.read_save("[1, 2, 3]")
	Game.read_save('{"music": "loud", "lang": "xx", "done": {"99": true, "-1": true, "abc": true, "3": "yes"}}')
	ok(Game.save.music == false and Game.save.lang == "en" and Game.done_count() == 2, "a damaged save file is ignored")
	Game.save = before
	Game.no_save = was_no_save
	ok(Game.system_lang() in ["zh", "en"], "the language follows the system")
	for key: String in Strings.T:
		var entry: Array = Strings.T[key]
		var good := entry.size() == 2
		for v: Variant in entry:
			if v is Array:
				good = good and not v.is_empty()
			else:
				good = good and str(v) != ""
		ok(good, "text '%s' exists in both languages" % key)


func _assets() -> void:
	print("== sounds")
	for sfx_name: String in Audio.SFX_NAMES:
		ok(ResourceLoader.exists(Audio.SFX_DIR + sfx_name + ".wav"), "sound " + sfx_name)
	for track: String in ["title", "level_a", "level_b", "level_c"]:
		ok(ResourceLoader.exists(Audio.MUSIC_DIR + track + ".ogg"), "music " + track)
	for level: Dictionary in Levels.all():
		ok(ResourceLoader.exists(Audio.MUSIC_DIR + str(level.music) + ".ogg"), "level %d has its music" % level.n)


# ------------------------------------------------------------------ 5. the bot plays

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _open(n: int) -> Node:
	main.show_level(n)
	await _frames(3)
	return main.screen


func _play_everything() -> void:
	print("== a bot plays every picture")
	Game.save.done = {}
	Game.save.seen_demo = false
	for n in range(1, Levels.count() + 1):
		ok(Game.is_unlocked(n), "picture %d is open when the bot gets there" % n)
		ok(n == Levels.count() or not Game.is_unlocked(n + 1), "picture %d is still closed" % (n + 1))
		var play: Node = await _open(n)
		var s: Session = play.session
		var t := Time.get_ticks_msec() + 5000
		# a wrong tap first: nothing happens to the count
		var miss := _wrong_spot(s)
		ok(play.tap_picture(0, miss, t) == "wrong" and s.found_count == 0, "picture %d: a wrong tap changes nothing" % n)
		t += 1000
		for i in s.total():
			# taps go through the real screen: screen position -> picture -> rules
			var side := i % 2
			var pos: Vector2 = play.pics[side].to_screen(s.zones[i].c)
			var back: Vector2 = play.pics[side].to_scene(pos)
			ok(back.distance_to(s.zones[i].c) < 0.01, "picture %d: screen and picture positions agree" % n)
			var before := s.found_count
			var result: String = play.tap_picture(side, back, t)
			ok(result == "found" and s.found_count == before + 1, "picture %d: difference %d found on the %s picture" % [n, i + 1, "left" if side == 0 else "right"])
			ok(play.shared.rings.size() == s.found_count, "picture %d: one ring per found difference, on both pictures" % n)
			ok(play.pics[0].fx.shared == play.pics[1].fx.shared, "picture %d: both pictures show the same rings" % n)
			t += 1000
			await _frames(1)
		ok(s.complete() and play.celebrating, "picture %d: all found, the party starts" % n)
		ok(Game.is_done(n), "picture %d is marked as finished" % n)
		await _frames(2)
	ok(Game.done_count() == Levels.count(), "all fifteen pictures are finished")
	print("   %d pictures played to the end" % Game.done_count())


func _fold_while_playing() -> void:
	print("== folding the phone in the middle of a picture")
	var play: Node = await _open(13)
	var s: Session = play.session
	var t := Time.get_ticks_msec() + 5000
	play.tap_picture(0, s.zones[0].c, t)
	play.tap_picture(1, s.zones[2].c, t + 1000)
	s.ask_hint(t + 2000)
	play._show_hint()
	var state := s.snapshot()
	var rings: int = play.shared.rings.size()
	for screen: Array in Validator.SCREENS + Validator.SCREENS.slice(0, 3):
		var px := Vector2(screen[0], screen[1])
		var size := Validator.logical_size(px)
		var safe: Rect2 = Game.inset_rect(size, px, [0, 60, 0, 40])
		play.apply_size(size, safe)
		await _frames(1)
		var where := "%dx%d" % [screen[0], screen[1]]
		ok(s.snapshot() == state and play.shared.rings.size() == rings, where + ": found differences and the hint are kept")
		ok(not play.shared.hint.is_empty() and play.shared.hint.zone.id == s.zones[s.hint_zone].id, where + ": the hint still points at the same thing")
		var a: Rect2 = play.pics[0].rect()
		var b: Rect2 = play.pics[1].rect()
		ok(safe.encloses(a) and safe.encloses(b) and not a.intersects(b), where + ": pictures in place")
		for btn: Node2D in [play._back, play._hint]:
			var r: float = btn.radius
			ok(safe.grow(1.0).encloses(Rect2(btn.position - Vector2(r, r), Vector2(r, r) * 2.0)), where + ": buttons inside the safe area")
			ok(not a.intersects(Rect2(btn.position - Vector2(r, r), Vector2(r, r) * 2.0)) and not b.intersects(Rect2(btn.position - Vector2(r, r), Vector2(r, r) * 2.0)), where + ": buttons beside the pictures")
			ok(r * 2.0 * (px.x / size.x) / float(screen[2]) >= 48.0, where + ": buttons at least 48 dp")
		ok(play._slots.size() == s.total(), where + ": a star for every difference")
		for slot: Vector2 in play._slots:
			ok(safe.has_point(slot) and not a.has_point(slot) and not b.has_point(slot), where + ": stars beside the pictures")
		# and the game still works in the new shape: a tap on the same spot of the screen
		var pos: Vector2 = play.pics[1].to_screen(s.zones[1].c)
		ok(play.pics[1].to_scene(pos).distance_to(s.zones[1].c) < 0.01, where + ": taps still land where they should")
	ok(play.tap_picture(0, s.zones[1].c, t + 60000) == "found" and s.found_count == 3, "after all that folding the picture can be played on")


func _fingers() -> void:
	print("== fingers")
	var play: Node = await _open(2)
	var s: Session = play.session
	var miss: Vector2 = play.pics[0].to_screen(_wrong_spot(s))
	var z0: Vector2 = play.pics[0].to_screen(s.zones[0].c)
	var z1: Vector2 = play.pics[1].to_screen(s.zones[1].c)
	OS.delay_msec(300)
	# a palm rests on the screen (finger 0), then a second finger taps a difference: ignored
	play.touch(0, true, miss)
	ok(s.found_count == 0, "first finger: a wrong tap")
	OS.delay_msec(300)
	play.touch(1, true, z0)
	ok(s.found_count == 0, "a second finger does nothing while the first is down")
	play.touch(1, false, z0)
	play.touch(0, false, miss)
	OS.delay_msec(300)
	play.touch(1, true, z0)
	ok(s.found_count == 1, "once the first finger is up, any finger can tap (left picture)")
	play.touch(1, false, z0)
	# hammering the same spot: only the first tap counts
	OS.delay_msec(300)
	play.touch(0, true, z1)
	play.touch(0, false, z1)
	play.touch(0, true, z1)
	play.touch(0, false, z1)
	ok(s.found_count == 2, "a double tap is one tap (right picture)")
	# buttons take the touch, the picture under them does not get it
	var before := s.hint_stage
	OS.delay_msec(300)
	play.touch(0, true, play._hint.position)
	play.touch(0, false, play._hint.position)
	ok(s.hint_stage > before and s.found_count == 2, "the hint button gives a hint")
	await _frames(2)
	# the back button leads to the map, the map's to the title
	main._back()
	await get_tree().create_timer(0.8).timeout
	ok(main.screen.get_script().resource_path.ends_with("map.gd"), "back from a picture leads to the map")
	var map: Node = main.screen
	var cell: Rect2 = map._cells[0]
	ok(map._cells.size() == 15, "the map shows fifteen pictures")
	Game.save.done = {}
	map.touch(0, true, (map._cells[5] as Rect2).get_center())
	map.touch(0, false, (map._cells[5] as Rect2).get_center())
	await get_tree().create_timer(0.8).timeout
	ok(main.screen == map, "a closed picture does not open")
	map.touch(0, true, cell.get_center())
	map.touch(0, false, cell.get_center())
	await get_tree().create_timer(0.8).timeout
	ok(main.screen.get_script().resource_path.ends_with("play.gd") and main.screen.number == 1, "an open picture opens")
	main._back()
	await get_tree().create_timer(0.8).timeout
	main._back()
	await get_tree().create_timer(0.8).timeout
	ok(main.screen.get_script().resource_path.ends_with("title.gd"), "back from the map leads to the title")
	var title: Node = main.screen
	var lang: String = Game.lang
	title.touch(0, true, title._lang.position)
	title.touch(0, false, title._lang.position)
	ok(Game.lang != lang and Game.t("map_title") == Strings.T.map_title[0 if Game.lang == "zh" else 1], "the language button switches the language")
	title.touch(0, true, title._lang.position)
	title.touch(0, false, title._lang.position)
	ok(Game.lang == lang, "and back")
	var music: bool = Game.save.music
	title.touch(0, true, title._music.position)
	title.touch(0, false, title._music.position)
	ok(Game.save.music != music, "the music button switches the music")
	title.touch(0, true, title._music.position)
	title.touch(0, false, title._music.position)
