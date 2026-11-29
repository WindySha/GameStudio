extends Control
## Hosts one room: turns taps into hotspot actions and supplies everything around the
## room - inventory, the owl and its speech bubble, hints, the clue notebook, puzzle
## pop-ups, the pause menu and the "escaped!" panel.
##
## Screen layout (canvas units, the screen is at least 1280 x 720):
##   left column    pause button (top), owl (bottom)
##   right column   hint button, notebook button, inventory slots
##   bottom strip   the owl's speech bubble, only while it is talking
##   middle         the room stage, or a puzzle panel of at most 1040 x 570

const Art = preload("res://scripts/art.gd")
const UI = preload("res://scripts/ui.gd")
const SLOT := 80.0
const SLOTS := 5

var main: Control
var room_id := 1
var room: Node2D
var fast := false                    # bot mode: no waiting
var bot_demo := false                # bot: solve puzzles with the owl's demonstration
var selected := ""                   # inventory item picked up by the player
var puzzle: Control                  # the open puzzle pop-up, if any
var escaped := false

var _stage: Node2D
var _modal: Control
var _inv_box: Control
var _owl_box: Control
var _bubble: Control
var _overlay: Control
var _fx: Control
var _btn_pause: Button
var _btn_hint: Button
var _btn_book: Button
var _margins := Vector4(14, 12, 14, 12)
var _origin := Vector2.ZERO          # where the stage's (0, 0) is on screen
var _last_tap := Vector2(640, 360)
var _ripples: Array = []             # [position, age]
var _fly: Array = []                 # pickups flying to the inventory: {item, from, age}
var _say_text := ""
var _say_mood := "normal"
var _say_time := 0.0
var _last_say := ""
var _hint_spot := ""
var _hint_time := 0.0
var _clock := 0.0
var _book_index := 0
var _book_new := false
var _restart_armed := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var info: Dictionary = Game.room_info(room_id)
	_stage = Node2D.new()
	add_child(_stage)
	room = load(info.script).new()
	room.screen = self
	var saved: Dictionary = Game.room_data(room_id).state
	var resumed := not saved.is_empty()
	if resumed:
		room.st = Dictionary(saved.get("st", {})).duplicate(true)
		room.inv = Array(saved.get("inv", [])).duplicate()
		room.clues = Array(saved.get("clues", [])).duplicate()
	room.setup()
	_stage.add_child(room)

	_modal = _layer()
	_inv_box = Control.new()
	_inv_box.draw.connect(_draw_inventory)
	_inv_box.gui_input.connect(_inventory_input)
	add_child(_inv_box)
	_owl_box = Control.new()
	_owl_box.size = Vector2(100, 108)
	_owl_box.draw.connect(_draw_owl)
	_owl_box.gui_input.connect(func(event: InputEvent) -> void:
		if _is_tap(event) and _last_say != "":
			say(_last_say, _say_mood))
	add_child(_owl_box)
	_bubble = Control.new()
	_bubble.visible = false
	_bubble.draw.connect(_draw_bubble)
	_bubble.gui_input.connect(func(event: InputEvent) -> void:
		if _is_tap(event):
			_say_time = 0.0)
	add_child(_bubble)
	_btn_pause = UI.round_button("pause", 68)
	_btn_pause.pressed.connect(open_pause)
	add_child(_btn_pause)
	_btn_hint = UI.round_button("bulb", 78, Color("fff0a8"))
	_btn_hint.pressed.connect(give_hint)
	add_child(_btn_hint)
	_btn_book = UI.round_button("book", 68)
	_btn_book.pressed.connect(func() -> void: open_notebook())
	_btn_book.draw.connect(_draw_book_badge)
	add_child(_btn_book)
	_overlay = _layer()
	_fx = _layer()
	_fx.draw.connect(_draw_fx)

	resized.connect(_layout)
	_layout()
	Audio.music(info.music)
	if resumed:
		say("欢迎回来，小侦探！我们接着解谜吧。", "happy")
	else:
		say(room.intro(), "happy")


func _layer() -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c


func _is_tap(event: InputEvent) -> bool:
	return event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT


func _layout() -> void:
	_margins = UI.safe_margins(get_viewport())
	var m := _margins
	_origin = Vector2((size.x - 1280.0) * 0.5, (size.y - 720.0) * 0.5).floor()
	_stage.position = _origin
	_btn_pause.position = Vector2(m.x, m.y)
	_btn_hint.position = Vector2(size.x - m.z - 80, m.y)
	_btn_book.position = Vector2(size.x - m.z - 75, m.y + 90)
	_inv_box.position = Vector2(size.x - m.z - 84, m.y + 172)
	_inv_box.size = Vector2(84, SLOTS * (SLOT + 6))
	_owl_box.position = Vector2(m.x, size.y - m.w - 110)
	_layout_bubble()


func _process(delta: float) -> void:
	_clock += delta
	_owl_box.queue_redraw()
	if _say_time > 0.0:
		_say_time -= delta
	_bubble.visible = _say_time > 0.0
	if _hint_time > 0.0:
		_hint_time -= delta
	var busy := not _ripples.is_empty() or not _fly.is_empty() or _hint_time > 0.0 or selected != ""
	for r in _ripples:
		r[1] += delta
	_ripples = _ripples.filter(func(r: Array) -> bool: return r[1] < 0.45)
	for f in _fly:
		f.age += delta
	_fly = _fly.filter(func(f: Dictionary) -> bool: return f.age < 0.55)
	if busy:
		_fx.queue_redraw()
		_inv_box.queue_redraw()


# ----------------------------------------------------------------- stage input

func _gui_input(event: InputEvent) -> void:
	if _is_tap(event):
		_stage_tap(event.position)


func _stage_tap(pos: Vector2) -> void:
	if escaped:
		return
	_last_tap = pos
	_ripples.append([pos, 0.0])
	_say_time = 0.0
	var id: String = room.spot_at(pos - _origin)
	if id == "":
		if selected != "":
			selected = ""
			_inv_box.queue_redraw()
		Audio.sfx("tap", 0.8, -6.0)
		return
	if selected != "":
		var item := selected
		selected = ""
		_inv_box.queue_redraw()
		if not room.on_use(item, id):
			Audio.sfx("wrong")
			say("【%s】用在这里好像不行，再想想别的地方。" % room.room_items()[item].name, "think")
		return
	Audio.sfx("tap")
	room.on_tap(id)


# ------------------------------------------------------- services for the room

func room_changed() -> void:
	if escaped:
		return
	Game.store_room_state(room_id, {"st": room.st, "inv": room.inv, "clues": room.clues})
	if selected != "" and not room.has(selected):
		selected = ""
	_inv_box.queue_redraw()
	_btn_book.queue_redraw()


func item_gained(item: String) -> void:
	Audio.sfx("pickup")
	_fly.append({"item": item, "from": _last_tap if puzzle == null else size * 0.5, "age": 0.0})


func say(text: String, mood := "normal") -> void:
	if text == "":
		return
	_say_text = text
	_say_mood = mood
	_last_say = text
	_say_time = clampf(5.0 + text.length() * 0.25, 7.0, 30.0)
	_layout_bubble()
	_bubble.visible = true
	_bubble.queue_redraw()


func open_puzzle(script_path: String, params := {}, on_solved := Callable()) -> void:
	if puzzle != null:
		return
	var p: Control = load(script_path).new()
	p.screen = self
	p.params = params
	if on_solved.is_valid():
		p.solved.connect(on_solved)
	p.closed.connect(func() -> void:
		if puzzle == p:
			puzzle = null
			_inv_box.visible = true)
	puzzle = p
	selected = ""
	_inv_box.visible = false
	_modal.add_child(p)


func room_escaped() -> void:
	if escaped:
		return
	var used := int(room.st.get("_hints", 0))
	var stars := stars_for(used)
	escaped = true
	Game.complete_room(room_id, stars)
	Audio.sfx("escape")
	if fast:
		return
	await get_tree().create_timer(1.2).timeout
	_open_win(stars, used)


static func stars_for(hints_used: int) -> int:
	if hints_used <= 2:
		return 3
	return 2 if hints_used <= 6 else 1


# ----------------------------------------------------------------------- hints

func give_hint() -> void:
	if escaped or (puzzle != null and puzzle.locked):
		return
	var steps: Array = room.hints()
	# Which step to help with: the one belonging to the open puzzle, else the first unfinished one.
	var open_name := ""
	if puzzle != null:
		open_name = str(puzzle.get_script().resource_path).get_file().get_basename()
	var index := -1
	for i in steps.size():
		if not steps[i].done and open_name != "" and str(steps[i].get("puzzle", "")) == open_name:
			index = i
			break
	if index < 0:
		for i in steps.size():
			if not steps[i].done:
				index = i
				break
	if index < 0:
		say("谜题都解开啦，快去开门吧！", "happy")
		return
	var step: Dictionary = steps[index]
	var tips: Array = step.tips
	var key := "_tip%d" % index
	var level := int(room.st.get(key, 0))
	var mine := str(step.get("puzzle", "")) in ["", open_name]
	if level >= tips.size() and step.get("auto", false) and puzzle != null and mine:
		room.st["_hints"] = int(room.st.get("_hints", 0)) + 3
		room.changed()
		Audio.sfx("hint")
		say("看好了，咕咕来演示一遍！下次你一定能自己做出来。", "happy")
		puzzle.auto_play()
		return
	if level < tips.size():
		room.st[key] = level + 1
		room.st["_hints"] = int(room.st.get("_hints", 0)) + 1
		room.changed()
	var shown := mini(level, tips.size() - 1)
	Audio.sfx("hint")
	say(str(tips[shown]), "think")
	_hint_spot = str(step.get("spot", "")) if shown >= 1 or tips.size() == 1 else ""
	_hint_time = 9.0 if _hint_spot != "" else 0.0


# -------------------------------------------------------------------- notebook

func open_notebook(id := "", is_new := false) -> void:
	if room.clues.is_empty():
		say("线索本还是空的。到处点一点，找找线索吧！")
		return
	_close_overlay()
	_book_index = room.clues.size() - 1 if id == "" else maxi(0, room.clues.find(id))
	_book_new = is_new
	Audio.sfx("page")
	_dim(_close_overlay)
	var card := Control.new()
	card.size = Vector2(800, 548)
	card.position = ((size - card.size) * 0.5).floor()
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.draw.connect(_draw_book.bind(card))
	_overlay.add_child(card)
	var close := UI.round_button("close", 58, Art.PINK)
	close.position = Vector2(card.size.x - 70, 12)
	close.pressed.connect(_close_overlay)
	card.add_child(close)
	if room.clues.size() > 1:
		for dir in [-1, 1]:
			var b := UI.round_button("back" if dir < 0 else "next", 64, Art.GOLD)
			b.position = Vector2(-32 if dir < 0 else card.size.x - 32, card.size.y * 0.5 - 32)
			b.pressed.connect(func() -> void:
				_book_index = posmod(_book_index + dir, room.clues.size())
				_book_new = false
				Audio.sfx("page")
				card.queue_redraw())
			card.add_child(b)


func _draw_book(card: Control) -> void:
	var id: String = room.clues[_book_index]
	Art.box(card, Rect2(Vector2.ZERO, card.size), Color("e06a5a"), 30, Art.INK, 4, 16)
	Art.box(card, Rect2(14, 14, card.size.x - 28, card.size.y - 28), Art.CREAM, 20, Art.INK, 3)
	Art.ctext(card, Vector2(card.size.x * 0.5, 52), str(room.room_clues().get(id, "线索")), 36)
	if _book_new:
		Art.box(card, Rect2(34, 30, 132, 44), Art.GREEN, 14, Art.INK, 3)
		Art.ctext(card, Vector2(100, 52), "新线索！", 26, Art.WHITE)
	room.draw_clue(card, id, Rect2(40, 92, 720, 400))
	Art.ctext(card, Vector2(card.size.x * 0.5, 514), "线索本  %d / %d" % [_book_index + 1, room.clues.size()], 22, Color("9a8aa8"))


func _draw_book_badge() -> void:
	if room.clues.is_empty():
		return
	Art.disc(_btn_book, Vector2(58, 10), 14, Art.RED, Art.INK, 2.5)
	Art.ctext(_btn_book, Vector2(58, 10), str(room.clues.size()), 20, Art.WHITE)


# ------------------------------------------------------------- pause and win

func open_pause() -> void:
	if escaped:
		return
	_close_overlay()
	_restart_armed = false
	_dim(_close_overlay)
	var panel := _panel(Vector2(520, 500), "休息一下")
	var used := int(room.st.get("_hints", 0))
	var note := UI.label("已用提示 %d 次 · 现在逃脱可得 %d 颗星" % [used, stars_for(used)], 24, Color("7a6a8c"))
	note.position = Vector2(0, 86)
	note.size = Vector2(520, 30)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(note)
	var resume := UI.button("继续解谜", Vector2(340, 74), Art.GREEN)
	resume.position = Vector2(90, 134)
	resume.pressed.connect(_close_overlay)
	panel.add_child(resume)
	var restart := UI.button("重新开始这一间", Vector2(340, 74), Art.CREAM)
	restart.position = Vector2(90, 222)
	restart.pressed.connect(func() -> void:
		if not _restart_armed:
			_restart_armed = true
			restart.text = "真的要重来？再点一次"
			return
		Game.store_room_state(room_id, {})
		main.show_room(room_id))
	panel.add_child(restart)
	var home := UI.button("回到城堡大厅", Vector2(340, 74), Art.CREAM)
	home.position = Vector2(90, 310)
	home.pressed.connect(func() -> void: main.show_map(Game.chapter_of(room_id)))
	panel.add_child(home)
	_add_toggles(panel, Vector2(260, 440))


## Music and sound switches, centred on c.
func _add_toggles(panel: Control, c: Vector2) -> void:
	for i in 2:
		var key: String = ["music", "sfx"][i]
		var b := UI.round_button("music" if i == 0 else "sound", 68)
		b.position = c + Vector2(-78 + i * 88, -34)
		b.draw.connect(func() -> void:
			if not Game.save[key]:
				Art.icon(b, "off", b.size * 0.5, 68.0 / 64.0))
		b.pressed.connect(func() -> void:
			Game.save[key] = not Game.save[key]
			Game.write()
			Audio.refresh_music()
			b.queue_redraw())
		panel.add_child(b)


func _open_win(stars: int, used: int) -> void:
	_close_overlay()
	_dim(Callable())
	var ending := 0
	if room_id == Game.ROOMS_PER_CHAPTER:
		ending = 1
	elif room_id >= Game.ROOMS.size():
		ending = 2
	var chapter_end := room_id % Game.ROOMS_PER_CHAPTER == 0 and ending == 0
	var panel := _panel(Vector2(640, 470), "第%s章完成！" % ["一", "二", "三", "四", "五"][Game.chapter_of(room_id)] if chapter_end else "逃脱成功！")
	panel.draw.connect(func() -> void:
		for i in 3:
			var c := Vector2(320 + (i - 1) * 120, 160 - (18 if i == 1 else 0))
			Art.star(panel, c, 50, Art.GOLD if i < stars else Color("d8d2c4"), Art.INK, 4)
		var line := "一次提示都没用，太厉害了！" if used == 0 else "用了 %d 次提示。少用提示可以拿到更多星星！" % used
		if stars == 3 and used > 0:
			line = "只用了 %d 次提示，真棒！" % used
		Art.ctext(panel, Vector2(320, 258), line, 26, Color("6b5f7a"))
		Art.owl(panel, Vector2(70, 300), 0.9, "happy"))
	var home := UI.button("回到大厅", Vector2(230, 78), Art.CREAM)
	home.position = Vector2(70, 350)
	home.pressed.connect(func() -> void: main.show_map(Game.chapter_of(room_id)))
	panel.add_child(home)
	var label := "下一间密室"
	if ending == 1:
		label = "去见教授"
	elif ending == 2:
		label = "打开谜语之心"
	elif chapter_end:
		label = "进入下一章"
	var next := UI.button(label, Vector2(250, 78), Art.GREEN)
	next.position = Vector2(330, 350)
	next.pressed.connect(func() -> void:
		if ending > 0:
			main.show_ending(ending)
		else:
			main.show_room(room_id + 1))
	panel.add_child(next)
	Audio.sfx("star")


func _panel(panel_size: Vector2, heading: String) -> Control:
	var panel := Control.new()
	panel.size = panel_size
	panel.position = ((size - panel_size) * 0.5).floor()
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.draw.connect(func() -> void:
		Art.box(panel, Rect2(Vector2.ZERO, panel_size), Art.CREAM, 30, Art.INK, 4, 16)
		Art.ctext(panel, Vector2(panel_size.x * 0.5, 50), heading, 42))
	_overlay.add_child(panel)
	return panel


func _dim(on_tap: Callable) -> void:
	var dim := ColorRect.new()
	dim.color = Color(Art.NAVY, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	if on_tap.is_valid():
		dim.gui_input.connect(func(event: InputEvent) -> void:
			if _is_tap(event):
				on_tap.call())
	_overlay.add_child(dim)


func _close_overlay() -> void:
	for child in _overlay.get_children():
		_overlay.remove_child(child)
		child.queue_free()


## Android back button / Escape key.
func on_back() -> void:
	if escaped:
		if _overlay.get_child_count() > 0:
			main.show_map(Game.chapter_of(room_id))
		return
	if _overlay.get_child_count() > 0:
		_close_overlay()
	elif puzzle != null:
		puzzle.close()
	else:
		open_pause()


# --------------------------------------------------------------------- drawing

func _slot_rect(i: int) -> Rect2:
	return Rect2(2, i * (SLOT + 6), SLOT, SLOT)


func _draw_inventory() -> void:
	for i in SLOTS:
		var r := _slot_rect(i)
		var item: String = room.inv[i] if i < room.inv.size() else ""
		var chosen := item != "" and item == selected
		if chosen:
			Art.glow(_inv_box, r.get_center(), 62 + sin(_clock * 6.0) * 4.0, Color(Art.GOLD, 0.9))
		Art.box(_inv_box, r, Color(Art.CREAM, 0.94 if item != "" else 0.5), 18,
			Art.GOLD if chosen else Color(Art.INK, 1.0 if item != "" else 0.45), 5 if chosen else 3)
		if item != "":
			room.draw_item(_inv_box, item, r.grow(-6))


func _inventory_input(event: InputEvent) -> void:
	if not _is_tap(event) or escaped:
		return
	for i in room.inv.size():
		if _slot_rect(i).has_point(event.position):
			var item: String = room.inv[i]
			if selected == item:
				selected = ""
				_say_time = 0.0
			else:
				selected = item
				var info: Dictionary = room.room_items()[item]
				say("【%s】%s 选好后，点一下想用它的地方。" % [info.name, info.desc])
			Audio.sfx("tap", 1.2)
			_inv_box.queue_redraw()
			return


func _draw_owl() -> void:
	var talking := _say_time > 0.0
	var bob := sin(_clock * 2.2) * 2.5
	var blink := fmod(_clock, 3.7) < 0.14
	Art.shadow(_owl_box, Vector2(50, 102), 32, 7)
	Art.owl(_owl_box, Vector2(50, 60 + bob), 0.92, _say_mood if talking else "normal", blink)


func _layout_bubble() -> void:
	var m := _margins
	var avail := minf(size.x - m.x - 108 - m.z - 100, 900.0)
	var text_w := minf(avail - 44, Art.text_width(_say_text, 26) + 4)
	var text_h := Art.para_height(_say_text, text_w, 26)
	_bubble.size = Vector2(text_w + 44, maxf(text_h + 26, 62))
	_bubble.position = Vector2(m.x + 108, size.y - m.w - 8 - _bubble.size.y)


func _draw_bubble() -> void:
	var r := Rect2(Vector2.ZERO, _bubble.size)
	Art.box(_bubble, r, Art.WHITE, 22, Art.INK, 3, 8)
	var ty := r.size.y - 34
	_bubble.draw_colored_polygon(PackedVector2Array([Vector2(2, ty - 12), Vector2(-16, ty + 2), Vector2(2, ty + 10)]), Art.WHITE)
	Art.path(_bubble, PackedVector2Array([Vector2(1, ty - 12), Vector2(-16, ty + 2), Vector2(1, ty + 10)]), Art.INK, 3)
	Art.para(_bubble, Rect2(22, 11, r.size.x - 44, r.size.y - 22), _say_text, 26, Art.INK, Art.L, true)


func _draw_fx() -> void:
	for r in _ripples:
		var k: float = r[1] / 0.45
		Art.ring(_fx, r[0], 10 + 34 * k, Color(1, 1, 1, 0.8 * (1.0 - k)), 4)
	if _hint_time > 0.0 and _hint_spot != "" and puzzle == null and _overlay.get_child_count() == 0:
		var rect: Rect2 = room.spot_rect(_hint_spot)
		if rect.size.x > 0.0:
			rect.position += _origin
			var pulse := 6.0 + sin(_clock * 6.0) * 5.0
			Art.box(_fx, rect.grow(pulse), Color(1, 1, 1, 0.0), 22, Color(Art.GOLD, 0.95), 6)
	for f in _fly:
		var k2: float = clampf(f.age / 0.5, 0.0, 1.0)
		var e := 1.0 - pow(1.0 - k2, 3.0)
		var index: int = room.inv.find(f.item)
		var target := _inv_box.position + _slot_rect(maxi(index, 0)).get_center()
		var pos: Vector2 = f.from.lerp(target, e) + Vector2(0, -70.0 * sin(k2 * PI))
		var half := lerpf(56.0, 34.0, e)
		Art.glow(_fx, pos, half * 1.9, Color(Art.GOLD, 0.8))
		room.draw_item(_fx, f.item, Rect2(pos - Vector2(half, half), Vector2(half, half) * 2.0))


# ------------------------------------------------------------------- test bot

## Plays walkthrough steps the way a player would (same hit tests, same handlers).
## Returns "" or a description of what went wrong. limit < 0 plays everything.
func bot_run(steps: Array, limit := -1, puzzle_moves := 0) -> String:
	fast = true
	var count := 0
	var error := ""
	for step in steps:
		if limit >= 0 and count >= limit:
			break
		error = await _bot_step(step)
		if error != "":
			error = "step %d %s: %s" % [count + 1, str(step), error]
			break
		count += 1
	if error == "" and puzzle_moves > 0 and puzzle != null:
		await get_tree().process_frame
		var moves: Array = puzzle.auto_steps()
		for i in mini(puzzle_moves, moves.size()):
			if not is_instance_valid(puzzle) or puzzle.done:
				break
			puzzle.press(moves[i])
			await get_tree().process_frame
	fast = false
	return error


func _bot_step(step: Array) -> String:
	if _overlay.get_child_count() > 0:
		_close_overlay()
	match step[0]:
		"tap", "use":
			if puzzle != null:
				return "a puzzle is still open"
			var id: String = step[step.size() - 1]
			var p := _bot_point(id)
			if p == Vector2.INF:
				return "hotspot '%s' is missing, disabled or covered" % id
			if step[0] == "use":
				if not room.has(step[1]):
					return "item '%s' is not in the inventory" % step[1]
				selected = step[1]
			_stage_tap(p + _origin)
		"solve":
			if puzzle == null:
				return "no puzzle is open"
			var pz := puzzle
			var result := [false]
			pz.solved.connect(func() -> void: result[0] = true)
			await get_tree().process_frame
			if bot_demo:
				# let the owl's own demonstration solve it (what the last hint does)
				pz.auto_play()
				var waited := 0.0
				while not result[0] and waited < 90.0:
					await get_tree().process_frame
					waited += get_process_delta_time()
				return "" if result[0] else "the owl's demonstration did not solve the puzzle"
			for action in pz.auto_steps():
				if result[0]:
					return "solved before all auto_steps were played"
				if not pz.has_zone(action):
					return "nothing to tap for action %s" % str(action)
				pz.press(action)
				await get_tree().process_frame
			if not result[0]:
				return "auto_steps did not solve the puzzle"
		"close":
			if puzzle != null:
				puzzle.close()
		_:
			return "unknown step"
	return ""


## A point of the hotspot that really reaches it (it may be partly covered by others).
func _bot_point(id: String) -> Vector2:
	var rect: Rect2 = room.spot_rect(id)
	if rect.size.x <= 0.0:
		return Vector2.INF
	for fy in [0.5, 0.3, 0.7, 0.15, 0.85]:
		for fx in [0.5, 0.3, 0.7, 0.15, 0.85]:
			var p := rect.position + rect.size * Vector2(fx, fy)
			if room.spot_at(p) == id:
				return p
	return Vector2.INF
