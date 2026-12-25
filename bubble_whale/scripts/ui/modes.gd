extends "res://scripts/ui/screen.gd"
## Two big picture buttons: the Little Adventure and the Bubble Battle.

var _back: Control
var _cards: Array[Control] = []
var _parts: Array[Dictionary] = []
var _time := 0.0
var _said := false


func build() -> void:
	add_child(Backdrop.new("shallows"))
	_back = Btn.make("aqua", "back", on_back)
	add_child(_back)
	_make_card("mode_adventure", "age_adventure", Color("4cc3f2"), func() -> void: main.show_map(),
		[Art.character("pupu", "happy"), Art.star(true), Art.bubble(0), Art.bubble(1), Art.bubble(2)])
	_make_card("mode_battle", "age_battle", Color("a98bf7"), func() -> void: main.show_friends(),
		[Art.character("pupu", "cheer"), Art.character("crab", "cheer"), Art.bubble(4), Art.bubble(3), Art.bubble(5)])
	Audio.music("title")


func _make_card(title_key: String, age_key: String, color: Color, action: Callable, pictures: Array) -> void:
	var card: Control = Btn.card(action, color)
	add_child(card)
	var parts := {"title_key": title_key, "age_key": age_key, "pictures": []}
	for tex: Texture2D in pictures:
		var t := UI.image(tex)
		card.add_child(t)
		parts.pictures.append(t)
	var title := UI.label(Game.t(title_key), Color.WHITE, UI.INK)
	card.add_child(title)
	parts["title"] = title
	var badge := Panel.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(badge)
	parts["badge"] = badge
	var age := UI.label(Game.t(age_key), UI.INK, Color(0, 0, 0, 0))
	card.add_child(age)
	parts["age"] = age
	_cards.append(card)
	_parts.append(parts)


func retext() -> void:
	for p in _parts:
		p.title.text = Game.t(p.title_key)
		p.age.text = Game.t(p.age_key)


func layout() -> void:
	var safe: Rect2 = m.safe
	var u: float = m.u
	var btn := 72.0 * u
	UI.place(_back, Rect2(safe.position, Vector2(btn, btn)))
	var area := Rect2(safe.position.x, safe.position.y + btn + 6.0 * u, safe.size.x, safe.size.y - btn - 6.0 * u)
	var gap := 26.0 * u
	var size: Vector2
	var origins: Array[Vector2] = []
	if m.landscape:
		size = Vector2(minf((area.size.x - gap) * 0.5, 520.0 * u), minf(area.size.y * 0.94, 520.0 * u))
		var x := area.get_center().x - size.x - gap * 0.5
		var y := area.get_center().y - size.y * 0.5
		origins = [Vector2(x, y), Vector2(x + size.x + gap, y)]
	else:
		size = Vector2(minf(area.size.x * 0.96, 640.0 * u), minf((area.size.y - gap) * 0.5, 520.0 * u))
		var x := area.get_center().x - size.x * 0.5
		var y := area.get_center().y - size.y - gap * 0.5
		origins = [Vector2(x, y), Vector2(x, y + size.y + gap)]
	for i in 2:
		UI.place(_cards[i], Rect2(origins[i], size))
		_layout_card(i, size, u)


func _layout_card(i: int, size: Vector2, u: float) -> void:
	var p: Dictionary = _parts[i]
	var pad := size.x * 0.05
	var title_h := size.y * 0.2
	var pic := Rect2(pad, pad, size.x - pad * 2.0, size.y - title_h - pad * 2.2)
	var pictures: Array = p.pictures
	var hero := minf(pic.size.y * 0.92, pic.size.x * 0.5)
	if i == 0:
		# Pupu with a star and three bubbles above.
		UI.place(pictures[0], Rect2(pic.get_center().x - hero * 0.62, pic.end.y - hero, hero, hero))
		var s := hero * 0.42
		UI.place(pictures[1], Rect2(pic.get_center().x + hero * 0.38, pic.end.y - hero * 0.62, s, s))
		for k in 3:
			var b := hero * 0.3
			UI.place(pictures[2 + k], Rect2(pic.get_center().x + hero * (-0.1 + 0.33 * k) - b * 0.5, pic.position.y + pic.size.y * (0.12 - 0.07 * (k % 2)) , b, b))
	else:
		# Pupu and a friend, face to face.
		UI.place(pictures[0], Rect2(pic.get_center().x - hero * 1.02, pic.end.y - hero, hero, hero))
		UI.place(pictures[1], Rect2(pic.get_center().x + hero * 0.02, pic.end.y - hero, hero, hero))
		for k in 3:
			var b := hero * 0.26
			UI.place(pictures[2 + k], Rect2(pic.get_center().x + hero * (-0.36 + 0.36 * k) - b * 0.5, pic.position.y + pic.size.y * (0.02 + 0.08 * (k % 2)), b, b))
	UI.place_label(p.title, Rect2(pad, size.y - title_h - pad * 0.7, size.x - pad * 2.0, title_h), title_h * 0.66, 0.2)
	var age: Label = p.age
	var bw := 150.0 * u
	var bh := 46.0 * u
	var badge: Panel = p.badge
	badge.add_theme_stylebox_override("panel", UI.box(Color("fff3b0"), bh * 0.5, Color.WHITE, 3.0 * u))
	UI.place(badge, Rect2(size.x - bw - pad * 0.6, pad * 0.6, bw, bh))
	UI.place_label(age, Rect2(size.x - bw - pad * 0.6, pad * 0.6, bw, bh), bh * 0.6, 0.0)


func _process(delta: float) -> void:
	_time += delta
	if not _said and _time > 0.6:
		_said = true
		Voice.say("say_modes")
	for i in 2:
		var pictures: Array = _parts[i].pictures
		for k in pictures.size():
			var t: TextureRect = pictures[k]
			t.pivot_offset = t.size * 0.5
			t.rotation = sin(_time * 1.7 + k * 1.3 + i) * (0.04 if k < 2 else 0.12)


func on_back() -> void:
	main.show_title()
