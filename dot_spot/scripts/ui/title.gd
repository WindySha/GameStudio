extends "res://scripts/ui/screen.gd"
## The title screen: Dotty in a meadow, one big green button to start, and four small
## picture switches (music, sounds, voice, language).

const Pen = preload("res://scripts/art/pen.gd")
const Kit = preload("res://scripts/art/kit.gd")
const Backdrops = preload("res://scripts/art/backdrops.gd")
const Dotty = preload("res://scripts/art/dotty.gd")
const Amb = preload("res://scripts/amb.gd")

var _bg: Node2D
var _deco: Node2D
var _amb: Node2D
var _dotty: Node2D
var _play: Node2D
var _music: Node2D
var _sound: Node2D
var _voice: Node2D
var _lang: Node2D
var _dotty_at := Vector2.ZERO
var _title_at := Vector2.ZERO
var _wide := true
var _t := 0.0
var _greeted := false


func build() -> void:
	_bg = Node2D.new()
	_bg.draw.connect(func() -> void:
		var pen := Pen.new()
		pen.ci = _bg
		Backdrops.draw(pen, {"k": "meadow", "h": 470.0, "seed": 3.0, "trees": true}))
	add_child(_bg)
	_amb = Amb.new()
	_amb.kinds = ["clouds", "motes"]
	add_child(_amb)
	var amb_front: Node2D = Amb.new()
	amb_front.kinds = ["motes", "petals"]
	amb_front.front = true
	_amb.add_child(amb_front)
	_deco = Node2D.new()
	_deco.draw.connect(_draw_deco)
	add_child(_deco)
	_dotty = Dotty.new()
	add_child(_dotty)
	_play = add_button("play", Color("5cc46e"), func() -> void: main.show_map())
	_play.pulse = true
	_play.set_process(true)
	_music = add_button("music", Color("ff9a6b"), func() -> void:
		_flip("music", _music)
		Audio.refresh_music())
	_sound = add_button("sound", Color("f7b733"), func() -> void: _flip("sfx", _sound))
	_voice = add_button("voice", Color("5bb8e8"), func() -> void:
		_flip("voice", _voice)
		if Game.save.voice:
			Voice.say("say_voice_on")
		else:
			Voice.hush())
	_lang = add_button(Game.lang, Color("a98be8"), _switch_lang)
	_music.off = not Game.save.music
	_sound.off = not Game.save.sfx
	_voice.off = not Game.save.voice
	Audio.music("title")


func _flip(setting: String, button: Node2D) -> void:
	var on := Game.toggle(setting)
	button.off = not on
	button.queue_redraw()
	Audio.sfx("toggle_on" if on else "toggle_off")


func _switch_lang() -> void:
	Game.set_lang("en" if Game.lang == "zh" else "zh")
	_lang.icon = Game.lang
	_lang.queue_redraw()
	Audio.sfx("toggle_on")
	Voice.say("say_lang")
	queue_redraw()
	_deco.queue_redraw()


func relayout() -> void:
	# the meadow covers the screen, its horizon a little below the middle
	var k := maxf(size.x, size.y) / 800.0
	var oy := clampf(size.y * 0.6 - 470.0 * k, size.y - 800.0 * k, 0.0)
	_bg.scale = Vector2(k, k)
	_bg.position = Vector2((size.x - 800.0 * k) * 0.5, oy)
	_amb.scale = _bg.scale
	_amb.position = _bg.position
	_wide = size.x > size.y * 1.25
	var r := 19.0 * u
	var x := safe.end.x - 12.0 * u - r
	for b: Node2D in [_lang, _voice, _sound, _music]:
		b.set_radius(r)
		b.position = Vector2(x, safe.position.y + 12.0 * u + r)
		x -= r * 2.0 + 9.0 * u
	if _wide:
		_title_at = Vector2(safe.get_center().x, safe.position.y + safe.size.y * 0.25)
		_dotty_at = Vector2(safe.position.x + safe.size.x * 0.31, safe.position.y + safe.size.y * 0.88)
		_play.position = Vector2(safe.position.x + safe.size.x * 0.71, safe.position.y + safe.size.y * 0.64)
	else:
		_title_at = Vector2(safe.get_center().x, safe.position.y + safe.size.y * 0.24)
		_dotty_at = Vector2(safe.get_center().x, safe.position.y + safe.size.y * 0.62)
		_play.position = Vector2(safe.get_center().x, safe.position.y + safe.size.y * 0.79)
	_dotty.position = _dotty_at
	_dotty.scale = Vector2.ONE * u * 1.0
	_play.set_radius(46.0 * u)
	_deco.queue_redraw()
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	Amb.clock = _t
	if not _greeted and _t > 0.9:
		_greeted = true
		Voice.say("say_hello")


func tapped(pos: Vector2) -> void:
	if pos.distance_to(_dotty_at + Vector2(0, -70.0 * u)) < 90.0 * u:
		Audio.sfx("hello")
		_dotty.play("happy", 1.3)
		Voice.say("say_hello")


func _draw_deco() -> void:
	var pen := Pen.new()
	pen.ci = _deco
	var k := u * 1.15
	# a ring of flowers and friends around Dotty
	var things := [
		[{"k": "sun", "n": 12}, Vector2(safe.position.x + 58.0 * u, safe.position.y + 60.0 * u), 0.5],
		[{"k": "flower", "sp": "sunflower", "h": 120.0, "n": 12, "c": Pal.YELLOW}, _dotty_at + Vector2(-98.0 * u, 2.0 * u), 0.72],
		[{"k": "flower", "c": Pal.PINK, "h": 60.0}, _dotty_at + Vector2(-58.0 * u, 12.0 * u), 0.6],
		[{"k": "mushroom", "c": Pal.RED}, _dotty_at + Vector2(74.0 * u, 6.0 * u), 0.62],
		[{"k": "flower", "sp": "tulip", "c": Pal.PURPLE, "h": 60.0}, _dotty_at + Vector2(122.0 * u, 12.0 * u), 0.6],
		[{"k": "butterfly", "c": Pal.SKY}, _dotty_at + Vector2(84.0 * u, -112.0 * u), 0.42],
	]
	for thing: Array in things:
		pen.push(thing[1], Vector2.ONE * k * float(thing[2]))
		Kit.draw(pen, thing[0].k, thing[0])
		pen.pop()
	var title := Game.t("title")
	var fs := int((50.0 if Game.lang == "zh" else 33.0) * u)
	var width := text_size(title, fs).x
	if width > safe.size.x * 0.9:
		fs = int(fs * safe.size.x * 0.9 / width)
	draw_text(_deco, title, _title_at + Vector2(0, 3.0 * u), fs, Color(0.45, 0.2, 0.25, 0.25), Color(0.45, 0.2, 0.25, 0.25), maxi(6, fs / 3))
	draw_text(_deco, title, _title_at, fs, Color("e8505b"), Color("fffdf6"), maxi(6, fs / 3))
	var note := Game.t("for_parents")
	var ns := int(10.5 * u)
	draw_text(_deco, note, Vector2(safe.get_center().x, safe.end.y - 14.0 * u), ns, Color("5b6a4a"), Color(1, 1, 1, 0.7), maxi(3, ns / 3))


func on_back() -> void:
	get_tree().quit()
