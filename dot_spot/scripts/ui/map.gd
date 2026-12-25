extends "res://scripts/ui/screen.gd"
## The map: all fifteen pictures as small pictures. Finished ones wear a gold star, the next
## one to play breathes and has Dotty sitting on it, later ones sleep under a soft veil with
## a little lock. Nothing to read.

const Levels = preload("res://scripts/levels.gd")
const Painter = preload("res://scripts/painter.gd")
const Dotty = preload("res://scripts/art/dotty.gd")

const THUMB_PX := 320

var _back: Node2D
var _cells: Array = []            # Rect2 of each picture
var _thumbs: Array = []           # SubViewport per level (made one per frame)
var _dotty: Node2D
var _top: Node2D
var _next := 1
var _t := 0.0
var _shake := {}                  # level -> time of a tap on a locked picture
var _said := false


func build() -> void:
	_next = Game.next_level()
	_top = Node2D.new()
	_top.draw.connect(_draw_cells)
	add_child(_top)
	_dotty = Dotty.new()
	_dotty.mood = "wave"
	add_child(_dotty)
	_back = add_button("back", Color("ff8f6b"), on_back)
	Audio.music("title")


func relayout() -> void:
	var r := 22.0 * u
	_back.set_radius(r)
	_back.position = Vector2(safe.position.x + 12.0 * u + r, safe.position.y + 10.0 * u + r)
	var head := 62.0 * u
	var area := Rect2(safe.position + Vector2(14.0 * u, head), safe.size - Vector2(28.0 * u, head + 12.0 * u))
	var grid := Layout.grid(Levels.count(), area, 12.0 * u, 1.0, 150.0 * u)
	_cells = grid.rects
	var cell: Rect2 = _cells[_next - 1]
	_dotty.scale = Vector2.ONE * cell.size.x / 330.0
	_dotty.position = Vector2(cell.end.x - cell.size.x * 0.16, cell.position.y + cell.size.y * 0.2)
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	# one small picture per frame, so the screen opens at once
	if _thumbs.size() < Levels.count():
		var vp := Painter.make_viewport(Levels.get_level(_thumbs.size() + 1), "all", 0, THUMB_PX)
		add_child(vp)
		_thumbs.append(vp)
	if not _said and _t > 0.6:
		_said = true
		Voice.say("say_map")
	_top.queue_redraw()


func tapped(pos: Vector2) -> void:
	for i in _cells.size():
		if (_cells[i] as Rect2).grow(4.0 * u).has_point(pos):
			var n := i + 1
			if Game.is_unlocked(n):
				Audio.sfx("tap")
				main.show_level(n)
			else:
				Audio.sfx("locked")
				Voice.say("say_locked")
				_shake[n] = _t
				_dotty.play("no", 1.2)
			return


func _draw() -> void:
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]), PackedColorArray([Color("d9f1ff"), Color("d9f1ff"), Color("fff3d6"), Color("fff3d6")]))
	var step := 52.0 * u
	var row := 0
	var y := step * 0.4
	while y < size.y:
		var x := step * (0.5 if row % 2 == 0 else 1.0)
		while x < size.x:
			Icons.fill(self, Icons.star(Vector2(x, y), 5.0 * u, 2.3 * u), Color(1, 1, 1, 0.55))
			x += step
		y += step
		row += 1
	var title := Game.t("map_title")
	var fs := int(25.0 * u)
	draw_text(self, title, Vector2(safe.get_center().x, safe.position.y + 32.0 * u), fs, Color("e8505b"), Color("fffdf6"), maxi(5, fs / 3))
	# how many are done, as stars: no numbers to read
	var done := Game.done_count()
	if done > 0:
		var at := Vector2(safe.end.x - 16.0 * u, safe.position.y + 32.0 * u)
		draw_text(self, str(done), at - Vector2(14.0 * u, 0), int(17.0 * u), Color("c97a1e"), Color("fffdf6"))
		Icons.fill(self, Icons.star(at - Vector2(44.0 * u, 0), 13.0 * u, 6.5 * u), Color("ffc531"))


func _draw_cells() -> void:
	for i in _cells.size():
		var n := i + 1
		var r: Rect2 = _cells[i]
		var open := Game.is_unlocked(n)
		var done := Game.is_done(n)
		var k := 1.0
		if n == _next and open and not done:
			k = 1.0 + 0.025 * sin(_t * 3.0)
		var dx := 0.0
		if _shake.has(n):
			var age: float = _t - float(_shake[n])
			if age < 0.4:
				dx = sin(age * 40.0) * 4.0 * u * (1.0 - age / 0.4)
		var c := r.get_center() + Vector2(dx, 0)
		var half := r.size * 0.5 * k
		var frame := Rect2(c - half, half * 2.0)
		var rad := r.size.x * 0.1
		_top.draw_style_box(Icons._box(Color(0.3, 0.2, 0.35, 0.15), rad), Rect2(frame.position + Vector2(0, 3.0 * u), frame.size))
		var edge := Color("fffdf8")
		if n == _next and open and not done:
			edge = Color("ffd34d")
		elif done:
			edge = Color("fff0b8")
		_top.draw_style_box(Icons._box(edge, rad), frame)
		var inner := frame.grow(-r.size.x * 0.05)
		if i < _thumbs.size():
			_top.draw_texture_rect((_thumbs[i] as SubViewport).get_texture(), inner, false)
		else:
			_top.draw_rect(inner, Color("eef4f8"))
		if not open:
			_top.draw_rect(inner, Color(0.86, 0.88, 0.96, 0.72))
			var lc := inner.get_center()
			_top.draw_circle(lc, inner.size.x * 0.2, Color(1, 1, 1, 0.92), true, -1.0, true)
			_top.draw_set_transform(lc + Vector2(0, -inner.size.x * 0.015), 0.0, Vector2.ONE)
			Icons.draw(_top, "lock", inner.size.x * 0.1, Color("9aa3c2"))
			_top.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if done:
			var sc := frame.position + Vector2(frame.size.x * 0.86, frame.size.y * 0.14)
			var sr := r.size.x * 0.17
			var pts := Icons.star(sc, sr, sr * 0.5)
			var loop := pts.duplicate()
			loop.append(pts[0])
			loop.append(pts[1])
			_top.draw_polyline(loop, Color("fffdf8"), sr * 0.5, true)
			_top.draw_polyline(loop, Color("e8963a"), sr * 0.2, true)
			Icons.fill(_top, pts, Color("ffc531"))
		# the number of the picture, small, for grown-ups
		var bc := frame.position + Vector2(r.size.x * 0.15, r.size.y * 0.15)
		_top.draw_circle(bc, r.size.x * 0.105, Color("fffdf8"), true, -1.0, true)
		var fs := int(r.size.x * 0.13)
		draw_text(_top, str(n), bc, fs, Color("e8505b") if open else Color("9aa3c2"), Color(0, 0, 0, 0))
	_dotty.visible = Game.is_unlocked(_next) and not Game.is_done(_next)


func on_back() -> void:
	main.show_title()
