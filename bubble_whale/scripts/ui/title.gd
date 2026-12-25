extends "res://scripts/ui/screen.gd"
## The first screen: Pupu, the name of the game and one big button.

var _hero: TextureRect
var _title: Label
var _sub: Label
var _play: Control
var _row: Control
var _bubbles: Array[TextureRect] = []
var _time := 0.0
var _hero_rect := Rect2()
var _said := false


func build() -> void:
	add_child(Backdrop.new("shallows"))
	for i in 6:
		var b := UI.image(Art.bubble(i))
		add_child(b)
		_bubbles.append(b)
	_hero = UI.image(Art.character("pupu", "happy"))
	add_child(_hero)
	_title = UI.label("", Color.WHITE, UI.INK)
	_title.add_theme_color_override("font_shadow_color", Color(0.05, 0.15, 0.4, 0.35))
	add_child(_title)
	_sub = UI.label("", Color("fff3b0"), UI.INK)
	add_child(_sub)
	_play = Btn.make("gold", "play", func() -> void: main.show_modes())
	add_child(_play)
	_row = SettingsRow.new()
	add_child(_row)
	retext()
	Audio.music("title")


func retext() -> void:
	_title.text = Game.t("title")
	_sub.text = Game.t("subtitle")


func layout() -> void:
	var safe: Rect2 = m.safe
	var u: float = m.u
	var small := 68.0 * u
	_row.arrange(Vector2(safe.end.x - SettingsRow.extent(small, 10.0 * u).x, safe.position.y), small, 10.0 * u)
	if m.landscape:
		var hero := minf(safe.size.y * 0.62, safe.size.x * 0.4)
		_hero_rect = Rect2(safe.position.x + safe.size.x * 0.26 - hero * 0.5, safe.position.y + safe.size.y * 0.54 - hero * 0.5, hero, hero)
		var right := Rect2(safe.position.x + safe.size.x * 0.5, safe.position.y, safe.size.x * 0.46, safe.size.y)
		UI.place_label(_title, Rect2(right.position.x, right.position.y + right.size.y * 0.2, right.size.x, 150.0 * u), 128.0 * u, 0.16)
		UI.place_label(_sub, Rect2(right.position.x, right.position.y + right.size.y * 0.2 + 150.0 * u, right.size.x, 50.0 * u), 38.0 * u)
		var p := 170.0 * u
		UI.place(_play, Rect2(right.get_center().x - p * 0.5, right.position.y + right.size.y * 0.57, p, p))
	else:
		var top := safe.position.y + small + 20.0 * u
		var room := safe.end.y - top
		UI.place_label(_title, Rect2(safe.position.x, top + room * 0.03, safe.size.x, 150.0 * u), 132.0 * u, 0.16)
		UI.place_label(_sub, Rect2(safe.position.x, top + room * 0.03 + 150.0 * u, safe.size.x, 50.0 * u), 40.0 * u)
		var hero := minf(safe.size.x * 0.7, room * 0.4)
		_hero_rect = Rect2(safe.get_center().x - hero * 0.5, top + room * 0.5 - hero * 0.5, hero, hero)
		var p := 180.0 * u
		UI.place(_play, Rect2(safe.get_center().x - p * 0.5, top + room * 0.8 - p * 0.5, p, p))
	_title.add_theme_constant_override("shadow_offset_y", int(8.0 * u))
	_title.add_theme_constant_override("shadow_outline_size", int(20.0 * u))
	_animate(0.0)


func _process(delta: float) -> void:
	_animate(delta)
	if not _said and _time > 0.8:
		_said = true
		Voice.say("say_title")


func _animate(delta: float) -> void:
	_time += delta
	var bob := sin(_time * 1.6) * _hero_rect.size.y * 0.03
	UI.place(_hero, Rect2(_hero_rect.position + Vector2(0, bob), _hero_rect.size))
	_hero.rotation = sin(_time * 0.9) * 0.04
	# Blink now and then.
	var phase := fmod(_time, 4.2)
	_hero.texture = Art.character("pupu", "blink" if phase > 4.05 else ("cheer" if fmod(_time, 9.0) > 7.6 else "happy"))
	# Bubbles circle slowly round Pupu.
	var c := _hero_rect.get_center()
	var r := _hero_rect.size.x * 0.66
	for i in _bubbles.size():
		var a := _time * 0.35 + TAU * i / _bubbles.size()
		var s := _hero_rect.size.x * (0.2 + 0.03 * sin(_time * 1.3 + i))
		var p := c + Vector2(cos(a) * r * 1.05, sin(a) * r * 0.72 - _hero_rect.size.y * 0.06)
		UI.place(_bubbles[i], Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s)))
		_bubbles[i].z_index = 0
	_play.rotation = sin(_time * 2.4) * 0.03


func on_back() -> void:
	get_tree().quit()
