extends Control
## The castle hall: six doors, one per room, with the stars earned so far.

const Art = preload("res://scripts/art.gd")
const UI = preload("res://scripts/ui.gd")
const CARD := Vector2(350, 250)
const GAP := Vector2(34, 20)
const DOOR_COLORS := [Color("c9773e"), Color("3fb6a0"), Color("e3b24c"), Color("4d8fe8"), Color("7a68d8"), Color("d9624f")]

var main: Control
var _t := 0.0
var _msg := "选一扇门，开始解谜吧！"
var _msg_mood := "happy"
var _shake_id := 0
var _shake := 0.0
var _back: Button
var _finale: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Audio.music("title")
	_back = UI.round_button("back", 68)
	_back.pressed.connect(func() -> void: main.show_title())
	add_child(_back)
	_finale = UI.button("去见教授", Vector2(200, 68), Art.GREEN, 30)
	_finale.visible = Game.all_cleared()
	_finale.pressed.connect(func() -> void: main.show_ending())
	add_child(_finale)
	if Game.all_cleared():
		_msg = "六间密室全部闯过啦！想拿满星星，可以再挑战一次。"
	elif Game.total_stars() > 0:
		_msg = "干得漂亮！下一扇门已经打开了。"
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	var m := UI.safe_margins(get_viewport())
	_back.position = Vector2(m.x, m.y)
	_finale.position = Vector2(size.x - m.z - 206, size.y - m.w - 80)


func _process(delta: float) -> void:
	_t += delta
	_shake = maxf(0.0, _shake - delta)
	queue_redraw()


func on_back() -> void:
	main.show_title()


func _card_rect(index: int) -> Rect2:
	var total := Vector2(CARD.x * 3 + GAP.x * 2, CARD.y * 2 + GAP.y)
	var origin := Vector2((size.x - total.x) * 0.5, 92 + (size.y - 720.0) * 0.4)
	return Rect2(origin + Vector2((index % 3) * (CARD.x + GAP.x), (index / 3) * (CARD.y + GAP.y)), CARD)


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	for i in Game.ROOMS.size():
		if _card_rect(i).has_point(event.position):
			var id: int = Game.ROOMS[i].id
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
	# stone hall with a carpet
	Art.bricks(self, Rect2(0, 0, w, h - 110), Color("4a4272"), 120, 56, 3)
	Art.grad(self, Rect2(0, 0, w, 180), Color(Art.NAVY, 0.75), Color(Art.NAVY, 0.0))
	draw_rect(Rect2(0, h - 110, w, 110), Color("3a2f5c"))
	draw_rect(Rect2(0, h - 110, w, 8), Color("2a2146"))
	draw_colored_polygon(PackedVector2Array([Vector2(w * 0.5 - 330, h), Vector2(w * 0.5 - 250, h - 106), Vector2(w * 0.5 + 250, h - 106), Vector2(w * 0.5 + 330, h)]), Color("a23b4a"))
	Art.ctext(self, Vector2(w * 0.5, 46), "城堡大厅", 46, Art.GOLD, Art.INK, 12)
	var star_text := "%d / %d" % [Game.total_stars(), Game.ROOMS.size() * 3]
	var m := UI.safe_margins(get_viewport())
	var sx := w - m.z - 150
	Art.box(self, Rect2(sx - 30, m.y + 8, 176, 52), Color(Art.NAVY, 0.6), 26, Art.GOLD, 3)
	Art.star(self, Vector2(sx, m.y + 34), 18, Art.GOLD, Art.INK, 2.5)
	Art.text(self, Vector2(sx + 28, m.y + 34), star_text, 30, Art.CREAM)

	for i in Game.ROOMS.size():
		_draw_card(i)

	# owl and its bubble
	var owl := Vector2(m.x + 62, h - m.w - 58)
	Art.shadow(self, owl + Vector2(0, 46), 34, 7)
	Art.owl(self, owl + Vector2(0, sin(_t * 2.2) * 3.0), 0.95, _msg_mood, fmod(_t, 3.7) < 0.14)
	var bw := Art.text_width(_msg, 26) + 44
	var bubble := Rect2(owl.x + 60, h - m.w - 84, bw, 60)
	Art.box(self, bubble, Art.WHITE, 22, Art.INK, 3, 6)
	Art.text(self, bubble.position + Vector2(22, 30), _msg, 26)


func _draw_card(index: int) -> void:
	var info: Dictionary = Game.ROOMS[index]
	var data: Dictionary = Game.room_data(info.id)
	var open := Game.is_unlocked(info.id)
	var r := _card_rect(index)
	if _shake > 0.0 and _shake_id == info.id:
		r.position.x += sin(_shake * 50.0) * 10.0 * _shake
	var col: Color = DOOR_COLORS[index] if open else Color("7d7890")
	Art.box(self, r, Color(Art.NAVY, 0.55), 26, Color(Art.INK, 0.9), 3, 8)
	# arched door on the left of the card
	var door := Rect2(r.position + Vector2(22, 24), Vector2(128, 202))
	Art.box(self, door.grow(8), Color("d9cfc0") if open else Color("9a96a8"), 70, Art.INK, 3)
	Art.box(self, door, col, 62, Art.INK, 3)
	Art.line(self, Vector2(door.get_center().x, door.position.y + 6), Vector2(door.get_center().x, door.end.y - 4), col.darkened(0.25), 3)
	for k in 2:
		Art.box(self, Rect2(door.position + Vector2(14 + k * 56, 96), Vector2(44, 84)), col.darkened(0.12), 8, col.darkened(0.3), 2)
	Art.disc(self, Vector2(door.get_center().x, door.position.y + 50), 27, Art.CREAM, Art.INK, 3)
	Art.ctext(self, Vector2(door.get_center().x, door.position.y + 50), str(info.id), 36)
	if open:
		Art.disc(self, door.position + Vector2(108, 134), 7, Art.GOLD, Art.INK, 2.5)
	else:
		Art.padlock(self, Vector2(door.get_center().x, door.position.y + 136), 1.0, Color("c9ced6"))
	# name, skills, stars
	var tx := r.position.x + 172
	Art.text(self, Vector2(tx, r.position.y + 50), "第 %d 间" % info.id, 24, Color(1, 1, 1, 0.7))
	Art.text(self, Vector2(tx, r.position.y + 90), info.name, 30, Art.CREAM if open else Color("b9b4c4"))
	var skills: PackedStringArray = str(info.skill).split(" · ")
	for k in skills.size():
		Art.text(self, Vector2(tx, r.position.y + 128 + k * 25), skills[k], 20, Color(1, 1, 1, 0.62) if open else Color(1, 1, 1, 0.35))
	if open:
		for k in 3:
			Art.star(self, Vector2(tx + 22 + k * 46, r.position.y + 216), 19,
				Art.GOLD if k < int(data.stars) else Color(1, 1, 1, 0.18), Art.INK if k < int(data.stars) else Color(Art.INK, 0.5), 2.5)
	else:
		Art.text(self, Vector2(tx, r.position.y + 216), "未解锁", 24, Color(1, 1, 1, 0.45))
