extends Control
## The castle hall: one page per chapter, six doors on each page, with the stars earned so
## far. The arrows next to the chapter name turn the pages.

const Art = preload("res://scripts/art.gd")
const UI = preload("res://scripts/ui.gd")
const CARD := Vector2(350, 240)
const GAP := Vector2(34, 18)
const DOOR_COLORS := [Color("c9773e"), Color("3fb6a0"), Color("e3b24c"), Color("4d8fe8"), Color("7a68d8"), Color("d9624f")]
const HALL_COLORS := [Color("4a4272"), Color("33585a"), Color("3d3452"), Color("2f4170"), Color("5a2f42")]
const NUMBERS := ["一", "二", "三", "四", "五"]

var main: Control
var chapter := -1                    # page shown (0-based); -1 = pick the one being played
var _t := 0.0
var _msg := ""
var _msg_mood := "happy"
var _shake_id := 0
var _shake := 0.0
var _back: Button
var _prev: Button
var _next: Button
var _finale: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Audio.music("title")
	if chapter < 0 or chapter >= Game.CHAPTERS.size():
		chapter = Game.chapter_of(Game.next_room())
	_back = UI.round_button("back", 68)
	_back.pressed.connect(func() -> void: main.show_title())
	add_child(_back)
	_prev = UI.round_button("back", 60, Art.GOLD)
	_prev.pressed.connect(func() -> void: _turn(-1))
	add_child(_prev)
	_next = UI.round_button("next", 60, Art.GOLD)
	_next.pressed.connect(func() -> void: _turn(1))
	add_child(_next)
	_finale = UI.button("", Vector2(220, 68), Art.GREEN, 30)
	_finale.pressed.connect(func() -> void: main.show_ending(1 if chapter == 0 else 2))
	add_child(_finale)
	resized.connect(_layout)
	_refresh()


func _turn(dir: int) -> void:
	chapter = posmod(chapter + dir, Game.CHAPTERS.size())
	Audio.sfx("page")
	_refresh()


func _refresh() -> void:
	_finale.visible = (chapter == 0 and Game.chapter_cleared(0)) or (chapter == Game.CHAPTERS.size() - 1 and Game.all_cleared())
	_finale.text = "去见教授" if chapter == 0 else "谜语之心"
	_msg_mood = "happy"
	var first: int = Game.chapter_rooms(chapter)[0].id
	if Game.all_cleared():
		_msg = "三十间密室全部闯过！你就是真正的谜语大师。"
	elif not Game.is_unlocked(first):
		_msg = "这一章还锁着。先闯过前面的密室，它才会打开哦！"
		_msg_mood = "think"
	elif Game.chapter_cleared(chapter):
		_msg = "这一章全部闯过啦！想拿满星星，可以再挑战一次。"
	elif chapter > 0 and not Game.room_data(first).cleared and Game.room_data(first).state.is_empty():
		_msg = "第%s章：%s。这里的谜题更难了，准备好了吗？" % [NUMBERS[chapter], Game.CHAPTERS[chapter].name]
	elif Game.chapter_stars(chapter) > 0:
		_msg = "干得漂亮！下一扇门已经打开了。"
	else:
		_msg = "选一扇门，开始解谜吧！"
	_layout()
	queue_redraw()


func _layout() -> void:
	var m := UI.safe_margins(get_viewport())
	_back.position = Vector2(m.x, m.y)
	_prev.position = Vector2(size.x * 0.5 - 330, 14 + _top_shift())
	_next.position = Vector2(size.x * 0.5 + 270, 14 + _top_shift())
	_finale.position = Vector2(size.x - m.z - 226, size.y - m.w - 80)


func _top_shift() -> float:
	return (size.y - 720.0) * 0.25


func _process(delta: float) -> void:
	_t += delta
	_shake = maxf(0.0, _shake - delta)
	queue_redraw()


func on_back() -> void:
	main.show_title()


func _card_rect(index: int) -> Rect2:
	var total := Vector2(CARD.x * 3 + GAP.x * 2, CARD.y * 2 + GAP.y)
	var origin := Vector2((size.x - total.x) * 0.5, 104 + (size.y - 720.0) * 0.4)
	return Rect2(origin + Vector2((index % 3) * (CARD.x + GAP.x), (index / 3) * (CARD.y + GAP.y)), CARD)


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var rooms: Array = Game.chapter_rooms(chapter)
	for i in rooms.size():
		if _card_rect(i).has_point(event.position):
			var id: int = rooms[i].id
			if Game.is_unlocked(id):
				Audio.sfx("open")
				main.show_room(id)
			else:
				Audio.sfx("wrong")
				_shake_id = id
				_shake = 0.4
				_msg = "这扇门还锁着。先逃出前一间密室，它才会打开哦！"
				_msg_mood = "think"
			return


func _draw() -> void:
	var w := size.x
	var h := size.y
	var info: Dictionary = Game.CHAPTERS[chapter]
	# stone hall with a carpet, a different stone for every chapter
	Art.bricks(self, Rect2(0, 0, w, h - 110), HALL_COLORS[chapter], 120, 56, 3 + chapter)
	Art.grad(self, Rect2(0, 0, w, 180), Color(Art.NAVY, 0.75), Color(Art.NAVY, 0.0))
	draw_rect(Rect2(0, h - 110, w, 110), Color("3a2f5c"))
	draw_rect(Rect2(0, h - 110, w, 8), Color("2a2146"))
	draw_colored_polygon(PackedVector2Array([Vector2(w * 0.5 - 330, h), Vector2(w * 0.5 - 250, h - 106), Vector2(w * 0.5 + 250, h - 106), Vector2(w * 0.5 + 330, h)]), Color("a23b4a"))
	# chapter heading
	var ty := _top_shift()
	Art.ctext(self, Vector2(w * 0.5, 38 + ty), "第%s章 · %s" % [NUMBERS[chapter], info.name], 42, Art.GOLD, Art.INK, 12)
	var sub := "%s · %s" % [info.level, info.age]
	var stars := "%d / %d" % [Game.chapter_stars(chapter), Game.ROOMS_PER_CHAPTER * 3]
	var sw := Art.text_width(sub, 22)
	var total_w := sw + 40 + 26 + Art.text_width(stars, 22)
	var sx0 := w * 0.5 - total_w * 0.5
	Art.ctext(self, Vector2(sx0 + sw * 0.5, 78 + ty), sub, 22, Art.CREAM, Art.INK, 6)
	Art.star(self, Vector2(sx0 + sw + 40, 78 + ty), 11, Art.GOLD, Art.INK, 2)
	Art.text(self, Vector2(sx0 + sw + 56, 78 + ty), stars, 22, Art.CREAM)
	# page dots
	for i in Game.CHAPTERS.size():
		var dc := Vector2(w * 0.5 + (i - 2) * 22, 100 + ty)
		Art.disc(self, dc, 6 if i == chapter else 4, Art.GOLD if i == chapter else Color(1, 1, 1, 0.4), Art.CLEAR, 0)
	# total stars
	var star_text := "%d / %d" % [Game.total_stars(), Game.ROOMS.size() * 3]
	var m := UI.safe_margins(get_viewport())
	var sx := w - m.z - 150
	Art.box(self, Rect2(sx - 30, m.y + 8, 176, 52), Color(Art.NAVY, 0.6), 26, Art.GOLD, 3)
	Art.star(self, Vector2(sx, m.y + 34), 18, Art.GOLD, Art.INK, 2.5)
	Art.text(self, Vector2(sx + 28, m.y + 34), star_text, 30, Art.CREAM)

	var rooms: Array = Game.chapter_rooms(chapter)
	for i in rooms.size():
		_draw_card(i, rooms[i])

	# owl and its bubble
	var owl := Vector2(m.x + 62, h - m.w - 58)
	Art.shadow(self, owl + Vector2(0, 46), 34, 7)
	Art.owl(self, owl + Vector2(0, sin(_t * 2.2) * 3.0), 0.95, _msg_mood, fmod(_t, 3.7) < 0.14)
	var room_for_bubble := w - owl.x - 60 - m.z - (240.0 if _finale.visible else 20.0)
	var bw := minf(Art.text_width(_msg, 26) + 44, room_for_bubble)
	var bh := maxf(60.0, Art.para_height(_msg, bw - 44, 26) + 18)
	var bubble := Rect2(owl.x + 60, h - m.w - 24 - bh, bw, bh)
	Art.box(self, bubble, Art.WHITE, 22, Art.INK, 3, 6)
	Art.para(self, bubble.grow_individual(-22, -9, -22, -9), _msg, 26, Art.INK, Art.L, true)


func _draw_card(index: int, info: Dictionary) -> void:
	var data: Dictionary = Game.room_data(info.id)
	var open := Game.is_unlocked(info.id)
	var r := _card_rect(index)
	if _shake > 0.0 and _shake_id == info.id:
		r.position.x += sin(_shake * 50.0) * 10.0 * _shake
	var col: Color = DOOR_COLORS[(index + chapter) % DOOR_COLORS.size()] if open else Color("7d7890")
	Art.box(self, r, Color(Art.NAVY, 0.55), 26, Color(Art.INK, 0.9), 3, 8)
	# arched door on the left of the card
	var door := Rect2(r.position + Vector2(22, 22), Vector2(128, 196))
	Art.box(self, door.grow(8), Color("d9cfc0") if open else Color("9a96a8"), 70, Art.INK, 3)
	Art.box(self, door, col, 62, Art.INK, 3)
	Art.line(self, Vector2(door.get_center().x, door.position.y + 6), Vector2(door.get_center().x, door.end.y - 4), col.darkened(0.25), 3)
	for k in 2:
		Art.box(self, Rect2(door.position + Vector2(14 + k * 56, 94), Vector2(44, 80)), col.darkened(0.12), 8, col.darkened(0.3), 2)
	Art.disc(self, Vector2(door.get_center().x, door.position.y + 50), 27, Art.CREAM, Art.INK, 3)
	Art.ctext(self, Vector2(door.get_center().x, door.position.y + 50), str(info.id), 34 if info.id < 10 else 30)
	if open:
		Art.disc(self, door.position + Vector2(108, 130), 7, Art.GOLD, Art.INK, 2.5)
	else:
		Art.padlock(self, Vector2(door.get_center().x, door.position.y + 132), 1.0, Color("c9ced6"))
	# name, skills, stars
	var tx := r.position.x + 172
	Art.text(self, Vector2(tx, r.position.y + 46), "第 %d 间" % info.id, 24, Color(1, 1, 1, 0.7))
	Art.text(self, Vector2(tx, r.position.y + 86), info.name, 30 if str(info.name).length() <= 5 else 26, Art.CREAM if open else Color("b9b4c4"))
	var skills: PackedStringArray = str(info.skill).split(" · ")
	for k in skills.size():
		Art.text(self, Vector2(tx, r.position.y + 122 + k * 25), skills[k], 20, Color(1, 1, 1, 0.62) if open else Color(1, 1, 1, 0.35))
	if open:
		for k in 3:
			Art.star(self, Vector2(tx + 22 + k * 46, r.position.y + 208), 19,
				Art.GOLD if k < int(data.stars) else Color(1, 1, 1, 0.18), Art.INK if k < int(data.stars) else Color(Art.INK, 0.5), 2.5)
	else:
		Art.text(self, Vector2(tx, r.position.y + 208), "未解锁", 24, Color(1, 1, 1, 0.45))
