extends "res://scripts/ui/screen.gd"
## Who shall we play against? Three sea friends, from gentle to quick.

const AI = preload("res://scripts/sim/ai.gd")

const CARD_COLORS: Array[Color] = [Color("ff9fcf"), Color("a98bf7"), Color("ff9a6c")]

var _back: Control
var _title: Label
var _cards: Array[Control] = []
var _parts: Array[Dictionary] = []
var _time := 0.0
var _said := false


func build() -> void:
	add_child(Backdrop.new("battle"))
	_back = Btn.make("aqua", "back", on_back)
	add_child(_back)
	_title = UI.label(Game.t("pick_friend"), Color.WHITE, UI.INK)
	add_child(_title)
	for i in AI.TIERS.size():
		var id: String = AI.TIERS[i].id
		var card: Control = Btn.card(func() -> void: main.show_battle(i), CARD_COLORS[i])
		add_child(card)
		var parts := {"id": id}
		var face := UI.image(Art.character(id, "cheer" if Game.wins(i) > 0 else "happy"))
		card.add_child(face)
		parts["face"] = face
		var name_label := UI.label("", Color.WHITE, UI.INK)
		card.add_child(name_label)
		parts["name"] = name_label
		# One, two or three bubbles: how quick this friend is.
		var dots: Array = []
		for k in 3:
			var d := UI.image(Art.bubble([1, 1, 1][k]) if k <= i else Art.soap())
			card.add_child(d)
			dots.append(d)
		parts["dots"] = dots
		var crown := UI.image(Art.star(true))
		crown.visible = Game.wins(i) > 0
		card.add_child(crown)
		parts["crown"] = crown
		var wins := UI.label("×%d" % Game.wins(i), Color("fff3b0"), UI.INK)
		wins.visible = Game.wins(i) > 0
		card.add_child(wins)
		parts["wins"] = wins
		_cards.append(card)
		_parts.append(parts)
	retext()
	Audio.music("title")


func retext() -> void:
	_title.text = Game.t("pick_friend")
	for p in _parts:
		p.name.text = Game.t("name_" + str(p.id))


func layout() -> void:
	var safe: Rect2 = m.safe
	var u: float = m.u
	var btn := 72.0 * u
	UI.place(_back, Rect2(safe.position, Vector2(btn, btn)))
	UI.place_label(_title, Rect2(safe.position.x + btn + 10.0 * u, safe.position.y, safe.size.x - (btn + 10.0 * u) * 2.0, btn), 46.0 * u)
	var area := Rect2(safe.position.x, safe.position.y + btn + 10.0 * u, safe.size.x, safe.size.y - btn - 10.0 * u)
	var gap := 20.0 * u
	var n := _cards.size()
	var size: Vector2
	var step: Vector2
	if m.landscape:
		size = Vector2(minf((area.size.x - gap * (n - 1)) / n, 380.0 * u), minf(area.size.y * 0.94, 480.0 * u))
		step = Vector2(size.x + gap, 0)
	else:
		size = Vector2(minf(area.size.x * 0.96, 620.0 * u), minf((area.size.y - gap * (n - 1)) / n, 330.0 * u))
		step = Vector2(0, size.y + gap)
	var total := step * (n - 1) + size
	var origin := area.get_center() - total * 0.5
	for i in n:
		UI.place(_cards[i], Rect2(origin + step * i, size))
		var p: Dictionary = _parts[i]
		var pad := minf(size.x, size.y) * 0.06
		if size.y >= size.x * 0.85:
			# Upright card: face on top, name and bubbles under it.
			var name_h := size.y * 0.16
			var dot := minf(size.y * 0.12, size.x * 0.2)
			var face_h := size.y - name_h - dot - pad * 3.0
			UI.place(p.face, Rect2(pad, pad, size.x - pad * 2.0, face_h))
			UI.place_label(p.name, Rect2(pad, pad + face_h, size.x - pad * 2.0, name_h), name_h * 0.72, 0.2)
			for k in 3:
				UI.place(p.dots[k], Rect2(size.x * 0.5 + (k - 1.5) * dot * 1.15 + dot * 0.075, size.y - dot - pad, dot, dot))
		else:
			# Lying card: face on the left, the rest on the right.
			var face_w := size.y - pad * 2.0
			UI.place(p.face, Rect2(pad, pad, face_w, face_w))
			var rx := pad * 2.0 + face_w
			var rw := size.x - rx - pad
			var name_h := size.y * 0.36
			UI.place_label(p.name, Rect2(rx, size.y * 0.14, rw, name_h), name_h * 0.72, 0.2)
			var dot := minf(size.y * 0.26, rw / 3.6)
			for k in 3:
				UI.place(p.dots[k], Rect2(rx + rw * 0.5 + (k - 1.5) * dot * 1.15 + dot * 0.075, size.y * 0.56, dot, dot))
		var c := minf(size.x, size.y) * 0.2
		UI.place(p.crown, Rect2(size.x - c - pad * 0.5, pad * 0.5, c, c))
		UI.place_label(p.wins, Rect2(size.x - c * 2.3 - pad * 0.5, pad * 0.5, c * 1.3, c), c * 0.6)


func _process(delta: float) -> void:
	_time += delta
	if not _said and _time > 0.6:
		_said = true
		Voice.say("say_friends")
	for i in _parts.size():
		var face: TextureRect = _parts[i].face
		face.pivot_offset = face.size * 0.5
		face.rotation = sin(_time * 1.8 + i * 1.1) * 0.05
		face.position.y += sin(_time * 2.4 + i) * 0.0


func on_back() -> void:
	main.show_modes()
