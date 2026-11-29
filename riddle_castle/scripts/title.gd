extends Control
## Title screen (the castle at night) and the short opening story told by the owl.

const Art = preload("res://scripts/art.gd")
const UI = preload("res://scripts/ui.gd")

const STORY := [
	"你好，小侦探！我是机器猫头鹰——咕咕。",
	"我的主人奇思教授，在谜语城堡里造了六间密室。结果……他把自己也锁在最里面了！",
	"每间密室都藏着线索和机关。只要仔细观察、开动脑筋，就一定能找到出口。",
	"遇到困难，就点右上角的小灯泡，我会给你提示。不过，提示用得越少，星星拿得越多哦！",
	"准备好了吗？我们出发，去救教授！",
]

var main: Control
var _t := 0.0
var _page := -1                     # -1 = title, otherwise the story page
var _start: Button
var _toggles: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Audio.music("title")
	_start = UI.button("开始冒险" if Game.total_stars() == 0 and not Game.save.intro else "继续冒险", Vector2(300, 88), Art.GOLD, 40)
	_start.pressed.connect(_on_start)
	add_child(_start)
	for i in 2:
		var key: String = ["music", "sfx"][i]
		var b := UI.round_button("music" if i == 0 else "sound", 64)
		b.draw.connect(func() -> void:
			if not Game.save[key]:
				Art.icon(b, "off", b.size * 0.5, 1.0))
		b.pressed.connect(func() -> void:
			Game.save[key] = not Game.save[key]
			Game.write()
			Audio.refresh_music()
			b.queue_redraw())
		add_child(b)
		_toggles.append(b)
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	var m := UI.safe_margins(get_viewport())
	_start.position = Vector2(size.x * 0.5 - 150, size.y - m.w - 150)
	for i in _toggles.size():
		_toggles[i].position = Vector2(size.x - m.z - 72 - i * 76, m.y + 4)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _on_start() -> void:
	if Game.save.intro:
		main.show_map()
		return
	_page = 0
	_start.visible = false
	for b in _toggles:
		b.visible = false


func _gui_input(event: InputEvent) -> void:
	if _page >= 0 and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		Audio.sfx("tap")
		_page += 1
		if _page >= STORY.size():
			_page = STORY.size() - 1
			Game.save.intro = true
			Game.write()
			main.show_map()


func on_back() -> void:
	if _page >= 0:
		_page = -1
		_start.visible = true
		for b in _toggles:
			b.visible = true
	else:
		get_tree().quit()


func _draw() -> void:
	var w := size.x
	var h := size.y
	var cx := w * 0.5
	Art.grad(self, Rect2(0, 0, w, h), Color("151238"), Color("5a3f8f"))
	# stars
	for i in 70:
		var p := Vector2(Art.rnd(i * 3 + 1) * w, Art.rnd(i * 3 + 2) * h * 0.62)
		var tw := 0.55 + 0.45 * sin(_t * (1.0 + Art.rnd(i) * 2.0) + i)
		Art.sparkle(self, p, 3.0 + Art.rnd(i * 7) * 5.0, Color(1, 1, 0.85, 0.35 + 0.6 * tw))
	# moon
	var moon := Vector2(cx + 420, 120)
	Art.glow(self, moon, 190, Color(1, 0.95, 0.7, 0.35))
	Art.disc(self, moon, 70, Color("fff3c4"), Color("e8d48a"), 4)
	Art.disc(self, moon + Vector2(-20, -14), 12, Color("f1e2a6"), Art.CLEAR, 0)
	Art.disc(self, moon + Vector2(22, 20), 17, Color("f1e2a6"), Art.CLEAR, 0)
	# far hills
	draw_colored_polygon(Art.oval_pts(Vector2(cx - 380, h + 60), 620, 250, 40), Color("2c2259"))
	draw_colored_polygon(Art.oval_pts(Vector2(cx + 460, h + 80), 700, 270, 40), Color("32275f"))
	_draw_castle(Vector2(cx, h - 70))
	draw_colored_polygon(Art.oval_pts(Vector2(cx, h + 150), w * 0.8, 240, 48), Color("1c1640"))

	if _page < 0:
		var bob := sin(_t * 2.0) * 6.0
		Art.ctext(self, Vector2(cx, 132), "谜语城堡", 124, Art.GOLD, Art.INK, 22)
		Art.ctext(self, Vector2(cx, 232), "小侦探密室大逃脱", 44, Art.CREAM, Art.INK, 12)
		Art.owl(self, Vector2(cx - 370, 150 + bob), 1.5, "happy", fmod(_t, 3.4) < 0.14)
		Art.ctext(self, Vector2(cx, h - 36), "三十间密室 · 五个章节 · 从 8 岁玩到大人", 24, Color(1, 1, 1, 0.65))
	else:
		draw_rect(Rect2(0, 0, w, h), Color(Art.NAVY, 0.55))
		var panel := Rect2(cx - 440, h * 0.5 - 130, 880, 280)
		Art.box(self, panel, Art.CREAM, 32, Art.INK, 4, 16)
		Art.owl(self, Vector2(panel.position.x + 120, panel.position.y + 130 + sin(_t * 2.4) * 5.0), 1.7,
			"happy" if _page in [0, 4] else "normal", fmod(_t, 3.4) < 0.14)
		Art.para(self, Rect2(panel.position.x + 240, panel.position.y + 36, 600, 190), STORY[_page], 34, Art.INK, Art.L, true)
		var pulse := 0.6 + 0.4 * sin(_t * 4.0)
		Art.ctext(self, Vector2(panel.end.x - 150, panel.end.y - 30), "点一下继续", 24, Color(Art.INK, 0.35 + 0.5 * pulse))
		Art.tri(self, Vector2(panel.end.x - 78, panel.end.y - 40), Vector2(panel.end.x - 78, panel.end.y - 20), Vector2(panel.end.x - 62, panel.end.y - 30), Color(Art.INK, 0.35 + 0.5 * pulse), Art.CLEAR, 0)
		Art.ctext(self, Vector2(cx, panel.end.y + 34), "%d / %d" % [_page + 1, STORY.size()], 24, Color(1, 1, 1, 0.7))


func _draw_castle(base: Vector2) -> void:
	var wall := Color("241c4f")
	var lit := Color("ffd76a")
	var flicker := 0.85 + 0.15 * sin(_t * 3.0)
	# main keep
	Art.poly(self, PackedVector2Array([base + Vector2(-230, 0), base + Vector2(-230, -170), base + Vector2(230, -170), base + Vector2(230, 0)]), wall, Art.NAVY, 4)
	for i in 9:
		draw_rect(Rect2(base + Vector2(-230 + i * 54, -192), Vector2(30, 24)), wall)
	# towers
	for spec in [[-290, 250, 96], [290, 280, 96], [0, 330, 130]]:
		var tx: float = spec[0]
		var th: float = spec[1]
		var tw: float = spec[2]
		Art.poly(self, PackedVector2Array([base + Vector2(tx - tw * 0.5, 0), base + Vector2(tx - tw * 0.5, -th),
			base + Vector2(tx + tw * 0.5, -th), base + Vector2(tx + tw * 0.5, 0)]), wall, Art.NAVY, 4)
		Art.tri(self, base + Vector2(tx - tw * 0.5 - 16, -th), base + Vector2(tx + tw * 0.5 + 16, -th), base + Vector2(tx, -th - tw * 0.95), Color("3b2c78"), Art.NAVY, 4)
		Art.line(self, base + Vector2(tx, -th - tw * 0.95), base + Vector2(tx, -th - tw * 0.95 - 30), Art.NAVY, 4)
		Art.tri(self, base + Vector2(tx, -th - tw * 0.95 - 30), base + Vector2(tx + 26, -th - tw * 0.95 - 21), base + Vector2(tx, -th - tw * 0.95 - 12), Art.RED, Art.NAVY, 3)
	# clock on the middle tower
	Art.disc(self, base + Vector2(0, -262), 38, Color("fff3c4"), Art.NAVY, 5)
	Art.line(self, base + Vector2(0, -262), base + Vector2(0, -288), Art.NAVY, 5)
	Art.line(self, base + Vector2(0, -262), base + Vector2(16, -254), Art.NAVY, 5)
	# windows
	for wpos in [Vector2(-290, -180), Vector2(290, -200), Vector2(-150, -110), Vector2(150, -110), Vector2(-290, -90), Vector2(290, -100), Vector2(0, -170)]:
		var r := Rect2(base + wpos - Vector2(15, 22), Vector2(30, 44))
		Art.glow(self, r.get_center(), 60, Color(1, 0.85, 0.4, 0.3 * flicker))
		Art.box(self, r, lit, 14, Art.NAVY, 3)
	# gate
	Art.box(self, Rect2(base + Vector2(-46, -100), Vector2(92, 104)), Color("120e2c"), 44, Art.NAVY, 4)
