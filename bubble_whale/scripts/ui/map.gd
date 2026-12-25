extends "res://scripts/ui/screen.gd"
## The map of the Little Adventure: eighteen bubbles on a winding path through three
## waters. A shiny one can be played; the stars under it are the ones already won.

const Levels = preload("res://scripts/sim/levels.gd")

const KINDS: Array[String] = ["aqua", "pink", "glass"]

var _back: Control
var _title: Label
var _star_icon: TextureRect
var _star_count: Label
var _path: Control
var _nodes: Array[Control] = []
var _stars: Array[Array] = []
var _chapter_labels: Array[Label] = []
var _bands: Array[Panel] = []
var _hero: TextureRect
var _points: Array[Vector2] = []
var _node_size := 80.0
var _time := 0.0
var _said := false
var _next := 1


func build() -> void:
	_next = Game.next_level()
	var theme: String = Levels.CHAPTERS[Levels.chapter_of(_next)].theme
	add_child(Backdrop.new(theme))
	for c in Levels.CHAPTERS.size():
		var band := Panel.new()
		band.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(band)
		_bands.append(band)
	_path = Control.new()
	_path.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_path.draw.connect(_draw_path)
	add_child(_path)
	for c in Levels.CHAPTERS.size():
		var l := UI.label("", Color("fff3b0"), UI.INK)
		add_child(l)
		_chapter_labels.append(l)
	for n in range(1, Levels.count() + 1):
		var open := Game.is_unlocked(n)
		var b: Control = Btn.make(KINDS[Levels.chapter_of(n)], "" if open else "lock", func() -> void: main.show_level(n), str(n) if open else "")
		b.locked = not open
		add_child(b)
		_nodes.append(b)
		var row: Array = []
		for k in 3:
			var s := UI.image(Art.star(k < Game.stars(n)))
			s.visible = open
			add_child(s)
			row.append(s)
		_stars.append(row)
	_hero = UI.image(Art.character("pupu", "happy"))
	add_child(_hero)
	_back = Btn.make("aqua", "back", on_back)
	add_child(_back)
	_title = UI.label("", Color.WHITE, UI.INK)
	add_child(_title)
	_star_icon = UI.image(Art.star(true))
	add_child(_star_icon)
	_star_count = UI.label("%d/%d" % [Game.total_stars(), Levels.count() * 3], Color("fff3b0"), UI.INK)
	_star_count.add_theme_font_override("font", UI.digits())
	add_child(_star_count)
	retext()
	Audio.music("title")


func retext() -> void:
	_title.text = Game.t("mode_adventure")
	for c in _chapter_labels.size():
		_chapter_labels[c].text = Game.t(str(Levels.CHAPTERS[c].key))


func layout() -> void:
	var safe: Rect2 = m.safe
	var u: float = m.u
	var btn := 72.0 * u
	UI.place(_back, Rect2(safe.position, Vector2(btn, btn)))
	var count_w := 120.0 * u
	UI.place(_star_icon, Rect2(safe.end.x - count_w - btn * 0.7, safe.position.y + btn * 0.15, btn * 0.7, btn * 0.7))
	UI.place_label(_star_count, Rect2(safe.end.x - count_w, safe.position.y, count_w, btn), 36.0 * u)
	UI.place_label(_title, Rect2(safe.position.x + btn + 10.0 * u, safe.position.y, safe.size.x - btn * 1.7 - count_w - 20.0 * u, btn), 46.0 * u)
	var area := Rect2(safe.position.x, safe.position.y + btn + 6.0 * u, safe.size.x, safe.size.y - btn - 6.0 * u - 8.0 * u)
	var n := _nodes.size()
	var chapters := Levels.CHAPTERS.size()
	# One band of water for each chapter: a row of six on a wide screen, two rows of
	# three on a tall one.
	var cols := 6 if area.size.x / area.size.y > 0.95 else 3
	var rows_each := 6 / cols
	var band_gap := 10.0 * u
	var band_h := (area.size.y - band_gap * (chapters - 1)) / chapters
	var header := 40.0 * u
	var cell := Vector2(area.size.x / cols, (band_h - header) / rows_each)
	_node_size = clampf(minf(cell.x * 0.6, cell.y * 0.62), 50.0 * u, 132.0 * u)
	_points.clear()
	var tints: Array[Color] = [Color(0.55, 0.9, 1.0, 0.2), Color(1.0, 0.7, 0.85, 0.2), Color(0.3, 0.3, 0.75, 0.26)]
	for c in chapters:
		var band := Rect2(area.position.x, area.position.y + (band_h + band_gap) * c, area.size.x, band_h)
		_bands[c].add_theme_stylebox_override("panel", UI.box(tints[c % tints.size()], 30.0 * u, Color(1, 1, 1, 0.4), 2.0 * u))
		UI.place(_bands[c], band)
		for k in 6:
			var r := k / cols
			var col := k % cols
			# The path winds: every other row runs from right to left.
			if (c * rows_each + r) % 2 == 1:
				col = cols - 1 - col
			var wave := sin(float(c * 6 + k) * 1.9) * cell.y * 0.05
			_points.append(band.position + Vector2((col + 0.5) * cell.x, header + (r + 0.5) * cell.y - _node_size * 0.14 + wave))
		var l := _chapter_labels[c]
		# The name sits in the corner Pupu is not in.
		var pupu_left := Levels.chapter_of(_next) == c and _points[_next - 1].x < band.get_center().x
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if pupu_left else HORIZONTAL_ALIGNMENT_LEFT
		UI.place_label(l, Rect2(band.position.x + 22.0 * u, band.position.y + 4.0 * u, band.size.x - 44.0 * u, header), 28.0 * u)
	for i in n:
		var s := _node_size
		UI.place(_nodes[i], Rect2(_points[i] - Vector2(s, s) * 0.5, Vector2(s, s)))
		var star := s * 0.34
		for k in 3:
			var lift := star * 0.18 if k == 1 else 0.0
			UI.place(_stars[i][k], Rect2(_points[i].x + (k - 1.5) * star * 0.95, _points[i].y + s * 0.5 + lift - star * 0.05, star, star))
	_path.position = Vector2.ZERO
	_path.size = m.size
	_path.queue_redraw()
	_animate(0.0)


func _draw_path() -> void:
	# A dotted line of little bubbles from one level to the next.
	var dot := Art.dot()
	for i in range(1, _points.size()):
		var a := _points[i - 1]
		var b := _points[i]
		var steps := maxi(2, int(a.distance_to(b) / (_node_size * 0.22)))
		var done := Game.stars(i) > 0
		for k in range(1, steps):
			var p := a.lerp(b, float(k) / steps)
			var r := _node_size * 0.055
			_path.draw_texture_rect(dot, Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(1, 1, 1, 0.85 if done else 0.3))


func _process(delta: float) -> void:
	_animate(delta)
	if not _said and _time > 0.6:
		_said = true
		Voice.say("say_map")


func _animate(delta: float) -> void:
	_time += delta
	if _points.is_empty():
		return
	var at := _points[clampi(_next - 1, 0, _points.size() - 1)]
	var s := _node_size * 0.9
	UI.place(_hero, Rect2(at.x - s * 0.5, at.y - _node_size * 0.5 - s * 0.74 + sin(_time * 3.0) * s * 0.05, s, s))
	_hero.visible = Game.stars(Levels.count()) == 0 or true
	var next_node := _nodes[clampi(_next - 1, 0, _nodes.size() - 1)]
	next_node.rotation = sin(_time * 3.2) * 0.06


func on_back() -> void:
	main.show_modes()
