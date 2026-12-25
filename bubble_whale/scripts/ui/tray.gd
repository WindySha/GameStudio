extends Control
## The warning above a board in the battle: the bubbles that are on their way, shown
## for the three seconds before they arrive, with a ring that runs down. Pop a big
## bunch in time and they vanish from here instead.

const Art = preload("res://scripts/view/art.gd")
const UI = preload("res://scripts/ui/ui.gd")
const Field = preload("res://scripts/sim/field.gd")

var field: Field
var who := "pupu"
var _time := 0.0
var _shown := 0.0
var _flash := 0.0
var _last_total := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


## Where flying bubbles should head for.
func target() -> Vector2:
	if size.y > size.x * 0.6:
		return global_position + Vector2(size.x * 0.5, size.y * 0.7)
	return global_position + Vector2(size.y * 1.6, size.y * 0.5)


func flash() -> void:
	_flash = 1.0


func _process(delta: float) -> void:
	_time += delta
	var total := field.incoming_total() if field != null else 0
	_shown = move_toward(_shown, 1.0 if total > 0 else 0.0, delta * 6.0)
	_flash = maxf(0.0, _flash - delta * 2.0)
	_last_total = total
	queue_redraw()


func _draw() -> void:
	if field == null:
		return
	var total := _last_total
	var alarm := _shown
	var bg := Color(0.06, 0.2, 0.5, 0.3).lerp(Color(1.0, 0.45, 0.55, 0.85), alarm * (0.75 + 0.25 * sin(_time * 9.0)))
	bg = bg.lerp(Color(1.0, 0.95, 0.6, 0.95), _flash)
	var rim := Color(1, 1, 1, 0.55 + 0.45 * alarm)
	# Whose tray this is: the face, in a ring that runs down with the three seconds.
	var compact := size.y > size.x * 0.6
	var h := minf(size.y, size.x * 0.5) if compact else size.y
	var face := Rect2((size.x - h) * 0.5, 0, h, h) if compact else Rect2(0, 0, h, h)
	var slots: Rect2
	if compact:
		slots = Rect2(0, h * 1.12, size.x, size.y - h * 1.12)
		if total > 0 or _flash > 0.0:
			draw_style_box(UI.box(bg, minf(slots.size.x, slots.size.y) * 0.3, rim, maxf(2.0, h * 0.04)), slots)
	else:
		var pill := Rect2(h * 0.5, h * 0.12, size.x - h * 0.5, h * 0.76)
		draw_style_box(UI.box(bg, pill.size.y * 0.5, rim, maxf(2.0, h * 0.04)), pill)
		slots = Rect2(pill.position.x + h * 0.62, pill.position.y, pill.size.x - h * 0.75, pill.size.y)
	draw_texture_rect(Art.button("white"), face.grow(-h * 0.02), false)
	draw_texture_rect(Art.character(who, "nervous" if total > 0 else "happy"), face.grow(-h * 0.14), false)
	if total <= 0:
		return
	var left := clampf(float(field.incoming[0].t) / Field.WARN_TIME, 0.0, 1.0)
	var c := face.get_center()
	var pts := PackedVector2Array()
	var steps := 40
	for i in int(steps * left) + 1:
		var a := -PI / 2.0 + TAU * i / steps
		pts.append(c + Vector2(cos(a), sin(a)) * h * 0.52)
	if pts.size() >= 2:
		draw_polyline(pts, Color(1, 1, 1, 0.95), h * 0.13, true)
		draw_polyline(pts, Color(1.0, 0.35, 0.45), h * 0.075, true)
	# One little bubble for each on its way, in as many rows as it takes.
	var per_row := total
	var rows := 1
	var d := minf(slots.size.y, slots.size.x / maxf(1.0, total))
	while rows < 4 and d < minf(slots.size.y / (rows + 1), slots.size.x / 3.0) * 0.98:
		rows += 1
		per_row = int(ceil(float(total) / rows))
		d = minf(slots.size.y / rows, slots.size.x / per_row)
	d = minf(d, h * 0.62)
	var origin := slots.get_center() - Vector2(d * per_row, d * rows) * 0.5
	for i in total:
		var p := origin + Vector2((i % per_row + 0.5) * d, (i / per_row + 0.5) * d + sin(_time * 8.0 + i) * d * 0.07)
		var s := d * 0.94
		draw_texture_rect(Art.dot(), Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s)), false, Color(0.1, 0.25, 0.55, 0.9))
		draw_texture_rect(Art.dot(), Rect2(p - Vector2(s, s) * 0.42, Vector2(s, s) * 0.84), false, Color(1, 1, 1, 1))
		draw_texture_rect(Art.soap(), Rect2(p - Vector2(s, s) * 0.42, Vector2(s, s) * 0.84), false, Color(0.4, 0.7, 1.0, 1))
