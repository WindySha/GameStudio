extends Node2D
## Little things that fly about for a moment: pop rings, sparkles, splashes. One node
## draws them all, so a big chain of pops costs next to nothing.

const Art = preload("res://scripts/view/art.gd")

## Each: {p, v, life, age, size, color, kind, grow, gravity}
var _items: Array[Dictionary] = []


func burst(at: Vector2, color: Color, count := 7, speed := 3.2, size := 0.13) -> void:
	for i in count:
		var a := TAU * (i + randf() * 0.6) / count
		_items.append({
			"p": at, "v": Vector2(cos(a), sin(a)) * speed * randf_range(0.6, 1.1), "life": randf_range(0.3, 0.5), "age": 0.0,
			"size": size * randf_range(0.7, 1.2), "color": color, "kind": 0, "grow": -0.6, "gravity": 3.0,
		})
	queue_redraw()


## A ring that opens up and fades (a popped bubble's last breath).
func ring(at: Vector2, color: Color, size := 0.5) -> void:
	_items.append({"p": at, "v": Vector2.ZERO, "life": 0.3, "age": 0.0, "size": size * 0.8, "color": color, "kind": 1, "grow": 0.9, "gravity": 0.0})
	queue_redraw()


func twinkle(at: Vector2, color := Color(1, 0.97, 0.7), count := 5, spread := 0.8) -> void:
	for i in count:
		var a := randf() * TAU
		_items.append({
			"p": at + Vector2(cos(a), sin(a)) * randf() * spread * 0.4, "v": Vector2(cos(a), sin(a) - 0.6) * spread * 1.6,
			"life": randf_range(0.45, 0.8), "age": 0.0, "size": randf_range(0.14, 0.26), "color": color, "kind": 2, "grow": -0.2, "gravity": 1.2,
		})
	queue_redraw()


func _process(delta: float) -> void:
	if _items.is_empty():
		return
	var i := _items.size() - 1
	while i >= 0:
		var it: Dictionary = _items[i]
		it.age = float(it.age) + delta
		if float(it.age) >= float(it.life):
			_items.remove_at(i)
		else:
			var v: Vector2 = it.v
			v.y += float(it.gravity) * delta
			v *= 1.0 - minf(1.0, 2.2 * delta)
			it.v = v
			it.p = Vector2(it.p) + v * delta
		i -= 1
	queue_redraw()


func _draw() -> void:
	var dot := Art.dot()
	var soap := Art.soap()
	var sparkle := Art.sparkle()
	for it: Dictionary in _items:
		var k := float(it.age) / float(it.life)
		var s := float(it.size) * (1.0 + float(it.grow) * k)
		var c: Color = it.color
		c.a *= 1.0 - k * k
		var tex: Texture2D = dot
		if int(it.kind) == 1:
			tex = soap
		elif int(it.kind) == 2:
			tex = sparkle
		draw_texture_rect(tex, Rect2(Vector2(it.p) - Vector2(s, s), Vector2(s, s) * 2.0), false, c)
