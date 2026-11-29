extends "res://scripts/puzzle_base.gd"
## A small piano: play the right tune and the lock opens. The keys are labelled with
## numbered musical notation (1 = do ... 7 = si, 8 = the high do, drawn as "1" with a dot).
## Like a real piano lock it listens to the last notes played, so a wrong note only means
## starting the tune again.
## params: notes (Array of 1-8), title, help, labels (bool, default true: numbers on keys)
## actions: ["key", 1-8]

const RATIOS := [1.0, 1.125, 1.25, 1.3333, 1.5, 1.6667, 1.875, 2.0]
const SOLFA := ["do", "re", "mi", "fa", "sol", "la", "si", "do"]
const KEY_W := 92.0

var notes: Array = []
var labels := true
var played: Array = []
var _pressed := -1
var _pressed_at := -10.0


func setup() -> void:
	notes = params.get("notes", [1, 2, 3])
	labels = bool(params.get("labels", true))
	title = params.get("title", "弹奏钢琴")
	help = params.get("help", "弹出正确的曲调，琴就会打开")
	size_px = Vector2(960, 560)
	can_reset = true
	live = true
	reset()


func reset() -> void:
	played.clear()


func auto_steps() -> Array:
	var steps: Array = []
	for k in notes:
		steps.append(["key", int(k)])
	return steps


func act(action: Variant) -> void:
	if not (action is Array) or action[0] != "key":
		return
	var k := int(action[1])
	played.append(k)
	if played.size() > 12:
		played.pop_front()
	_pressed = k
	_pressed_at = t
	Audio.sfx("bell", RATIOS[k - 1] * 0.8)
	if played.size() >= notes.size() and played.slice(played.size() - notes.size()) == notes:
		finish()


## The note number as it is written (8 is the high do).
static func note_text(k: int) -> String:
	return "1" if k == 8 else str(k)


static func draw_note(ci: CanvasItem, c: Vector2, k: int, size: int, col: Color) -> void:
	Art.ctext(ci, c, note_text(k), size, col)
	if k == 8:
		Art.disc(ci, c + Vector2(0, -size * 0.62), maxf(2.5, size * 0.09), col, Art.CLEAR, 0)


func paint(ci: Control) -> void:
	# the strip of notes just played
	var strip := Rect2(120, 116, 720, 76)
	Art.box(ci, strip, Color("fffaf0"), 16, Art.INK, 3)
	Art.text(ci, strip.position + Vector2(18, 38), "刚弹的：", 24, Color("8a7a9c"))
	var shown := played.slice(maxi(0, played.size() - 10))
	for i in shown.size():
		draw_note(ci, strip.position + Vector2(140 + i * 56, 40), int(shown[i]), 38, Art.INK)
	# the piano
	var body := Rect2(size_px.x * 0.5 - KEY_W * 4 - 30, 212, KEY_W * 8 + 60, 320)
	Art.box(ci, body, Color("3a2a2a"), 22, Art.INK, 4)
	Art.box(ci, Rect2(body.position.x + 16, body.position.y + 14, body.size.x - 32, 20), Color("6b4a3a"), 6, Art.INK, 2)
	var x0 := body.position.x + 30
	for i in 8:
		var k := i + 1
		var down := _pressed == k and t - _pressed_at < 0.25
		var key := Rect2(x0 + i * KEY_W, body.position.y + 48 + (6.0 if down else 0.0), KEY_W - 6, 252)
		Art.box(ci, key, Color("fff8e8") if not down else Color("ffe7a8"), 10, Art.INK, 3)
		if labels:
			draw_note(ci, Vector2(key.get_center().x, key.end.y - 66), k, 40, Art.INK)
			Art.ctext(ci, Vector2(key.get_center().x, key.end.y - 26), SOLFA[i], 20, Color("8a7a9c"))
		zone(Rect2(x0 + i * KEY_W, body.position.y + 48, KEY_W - 6, 252), ["key", k])
	# black keys (decoration only, they are not part of any tune)
	for i in 7:
		if i == 2 or i == 6:
			continue
		var bx := x0 + (i + 1) * KEY_W - 3 - 22
		Art.box(ci, Rect2(bx, body.position.y + 48, 44, 140), Color("2a2340"), 6, Art.INK, 2)


static func check_params(p: Dictionary) -> Array:
	var errors: Array = []
	var tune: Array = p.get("notes", [])
	if tune.size() < 3:
		errors.append("a tune needs at least 3 notes")
	for k in tune:
		if int(k) < 1 or int(k) > 8:
			errors.append("note %s is not on the keyboard (1-8)" % str(k))
	return errors


static func samples() -> Array:
	return [{"notes": [5, 3, 6, 1, 2]}, {"notes": [1, 1, 5, 5, 6, 6, 5], "labels": false}]
