extends Control
## The endings. kind 1: the professor is free (end of chapter one) and the player gets a
## detective certificate, with a door on to the harder chapters. kind 2: all thirty rooms
## are done and the Heart of Riddles is open: the riddle-master certificate.

const Art = preload("res://scripts/art.gd")
const UI = preload("res://scripts/ui.gd")

var main: Control
var kind := 1
var _t := 0.0
var _home: Button
var _more: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Audio.music("ending")
	Audio.sfx("finale")
	_home = UI.button("回到大厅", Vector2(220, 76), Art.GOLD if kind == 2 else Art.CREAM, 32)
	_home.pressed.connect(func() -> void: main.show_map(0 if kind == 1 else Game.CHAPTERS.size() - 1))
	add_child(_home)
	if kind == 1:
		_more = UI.button("继续挑战", Vector2(220, 76), Art.GREEN, 32)
		_more.pressed.connect(func() -> void:
			if Game.is_unlocked(Game.ROOMS_PER_CHAPTER + 1):
				main.show_room(Game.ROOMS_PER_CHAPTER + 1)
			else:
				main.show_map(1))
		add_child(_more)
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	if kind == 1:
		_home.position = Vector2(size.x * 0.5 - 40, size.y * 0.5 + 196)
		_more.position = Vector2(size.x * 0.5 + 200, size.y * 0.5 + 196)
	else:
		_home.position = Vector2(size.x * 0.5 + 80, size.y * 0.5 + 196)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func on_back() -> void:
	main.show_map(0 if kind == 1 else Game.CHAPTERS.size() - 1)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var cx := w * 0.5
	var cy := h * 0.5
	Art.grad(self, Rect2(0, 0, w, h), Color("ffd98a"), Color("ff9f6b"))
	# sun rays
	for i in 16:
		var a := TAU * i / 16.0 + _t * 0.15
		draw_colored_polygon(PackedVector2Array([Vector2(cx, cy), Vector2(cx, cy) + Vector2(cos(a - 0.09), sin(a - 0.09)) * 1400.0,
			Vector2(cx, cy) + Vector2(cos(a + 0.09), sin(a + 0.09)) * 1400.0]), Color(1, 1, 1, 0.13))
	# confetti
	var colors := [Art.RED, Art.BLUE, Art.GREEN, Art.PURPLE, Art.PINK, Art.TEAL, Art.WHITE]
	for i in 60:
		var speed := 60.0 + Art.rnd(i * 5) * 90.0
		var x := Art.rnd(i * 3 + 1) * w + sin(_t * 1.5 + i) * 24.0
		var y := fmod(Art.rnd(i * 3 + 2) * h + _t * speed, h + 40.0) - 20.0
		draw_set_transform(Vector2(x, y), _t * (1.0 + Art.rnd(i)) + i, Vector2.ONE)
		draw_rect(Rect2(-7, -4, 14, 8), colors[i % colors.size()])
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if kind == 2:
		_draw_finale(cx, cy)
		return
	# the professor and the owl
	var px := cx - 430
	Art.shadow(self, Vector2(px, cy + 236), 90, 14)
	Art.professor(self, Vector2(px, cy - 20 + sin(_t * 2.0) * 4.0), 1.55, true)
	Art.owl(self, Vector2(px + 150, cy + 150 + sin(_t * 3.0) * 8.0), 1.0, "happy", fmod(_t, 3.1) < 0.14)

	# certificate
	var card := Rect2(cx - 230, cy - 300, 690, 480)
	Art.box(self, card, Art.CREAM, 26, Art.INK, 4, 18)
	Art.box(self, card.grow(-14), Color(0, 0, 0, 0), 16, Art.GOLD, 4)
	Art.ctext(self, Vector2(card.get_center().x, card.position.y + 66), "小侦探证书", 58, Art.RED, Art.INK, 10)
	Art.para(self, Rect2(card.position.x + 40, card.position.y + 116, card.size.x - 80, 120),
		"恭喜你闯过六间密室，救出了奇思教授！\n你观察仔细、爱动脑筋、从不放弃，\n是一位了不起的小侦探。", 26, Art.INK, Art.C)
	var stars := Game.chapter_stars(0)
	var most := Game.ROOMS_PER_CHAPTER * 3
	var rank := "铜牌小侦探"
	var rank_col := Color("c98b55")
	if stars >= most - 2:
		rank = "金牌大侦探"
		rank_col = Art.GOLD
	elif stars >= most - 7:
		rank = "银牌侦探"
		rank_col = Color("c9ced6")
	var medal := Vector2(card.position.x + 150, card.position.y + 322)
	Art.tri(self, medal + Vector2(-30, -6), medal + Vector2(-48, 76), medal + Vector2(-8, 60), Art.RED, Art.INK, 3)
	Art.tri(self, medal + Vector2(30, -6), medal + Vector2(48, 76), medal + Vector2(8, 60), Art.BLUE, Art.INK, 3)
	Art.disc(self, medal, 52, rank_col, Art.INK, 4)
	Art.star(self, medal, 30, Art.WHITE, Art.INK, 3)
	Art.text(self, Vector2(card.position.x + 240, card.position.y + 296), rank, 44, Art.INK)
	Art.star(self, Vector2(card.position.x + 262, card.position.y + 356), 22, Art.GOLD, Art.INK, 3)
	Art.text(self, Vector2(card.position.x + 296, card.position.y + 356), "%d / %d 颗星" % [stars, most], 32, Art.INK)
	Art.ctext(self, Vector2(card.get_center().x, card.end.y - 36), "教授说：城堡里还藏着 24 间更难的密室……", 22, Color("9a8aa8"))


## The very end: the Heart of Riddles glows in the middle, the riddle-master certificate.
func _draw_finale(cx: float, cy: float) -> void:
	var heart := Vector2(cx - 400, cy - 40)
	Art.glow(self, heart, 260 + sin(_t * 2.0) * 16.0, Color(1, 0.4, 0.5, 0.45))
	var pts := PackedVector2Array()
	for i in 48:
		var a := TAU * i / 48.0
		var x := 16.0 * pow(sin(a), 3)
		var y := -(13.0 * cos(a) - 5.0 * cos(2 * a) - 2.0 * cos(3 * a) - cos(4 * a))
		pts.append(heart + Vector2(x, y) * (7.5 + sin(_t * 3.0) * 0.3))
	Art.poly(self, pts, Color("e8455d"), Art.INK, 5)
	Art.ctext(self, heart + Vector2(0, -6), "?", 96, Art.GOLD, Art.INK, 12)
	for i in 6:
		var a := _t * 0.6 + TAU * i / 6.0
		Art.star(self, heart + Vector2(cos(a), sin(a)) * 190, 16, Art.GOLD, Art.INK, 2.5)
	Art.shadow(self, Vector2(cx - 300, cy + 236), 90, 14)
	Art.professor(self, Vector2(cx - 300, cy + 40 + sin(_t * 2.0) * 4.0), 1.0, true)
	Art.owl(self, Vector2(cx - 470, cy + 170 + sin(_t * 3.0) * 8.0), 1.0, "happy", fmod(_t, 3.1) < 0.14)

	var card := Rect2(cx - 160, cy - 300, 640, 480)
	Art.box(self, card, Art.CREAM, 26, Art.INK, 4, 18)
	Art.box(self, card.grow(-14), Color(0, 0, 0, 0), 16, Art.GOLD, 4)
	Art.ctext(self, Vector2(card.get_center().x, card.position.y + 66), "谜语大师证书", 56, Art.RED, Art.INK, 10)
	Art.para(self, Rect2(card.position.x + 40, card.position.y + 116, card.size.x - 80, 120),
		"三十间密室，一间不落！\n你解开了谜语大师留下的每一道难题，\n打开了城堡最深处的“谜语之心”。", 26, Art.INK, Art.C)
	var stars := Game.total_stars()
	var most := Game.ROOMS.size() * 3
	var rank := "谜语大师"
	var rank_col := Color("c98b55")
	if stars >= most - 4:
		rank = "传奇谜语大师"
		rank_col = Art.GOLD
	elif stars >= most - 15:
		rank = "金牌谜语大师"
		rank_col = Color("c9ced6")
	var medal := Vector2(card.position.x + 130, card.position.y + 322)
	Art.tri(self, medal + Vector2(-30, -6), medal + Vector2(-48, 76), medal + Vector2(-8, 60), Art.RED, Art.INK, 3)
	Art.tri(self, medal + Vector2(30, -6), medal + Vector2(48, 76), medal + Vector2(8, 60), Art.PURPLE, Art.INK, 3)
	Art.disc(self, medal, 52, rank_col, Art.INK, 4)
	Art.star(self, medal, 30, Art.WHITE, Art.INK, 3)
	Art.text(self, Vector2(card.position.x + 214, card.position.y + 296), rank, 40, Art.INK)
	Art.star(self, Vector2(card.position.x + 236, card.position.y + 356), 22, Art.GOLD, Art.INK, 3)
	Art.text(self, Vector2(card.position.x + 270, card.position.y + 356), "%d / %d 颗星" % [stars, most], 32, Art.INK)
	if stars < most:
		Art.ctext(self, Vector2(card.get_center().x, card.end.y - 36), "少用提示再闯一次，可以拿到更多星星！", 22, Color("9a8aa8"))
