extends "res://scripts/puzzle_base.gd"
## Combination lock with a row of digit wheels.
## params:
##   code   Array of digits, e.g. [5, 3, 4]
##   title, help   (optional) texts
##   label  (optional) Callable(ci: CanvasItem, index: int, center: Vector2) that draws a
##          picture above each wheel (a colour dot, a symbol...)
## actions: ["up", i], ["down", i], "open"

const DIAL_W := 112.0
const GAP := 28.0

var code: Array = []
var dials: Array = []
var tries := 0
var _label: Callable


func setup() -> void:
	code = params.get("code", [0, 0, 0])
	title = params.get("title", "密码锁")
	help = params.get("help", "点上下箭头转动数字，再按“开锁”")
	_label = params.get("label", Callable())
	size_px = Vector2(maxf(600.0, code.size() * (DIAL_W + GAP) + 150.0), 560)
	reset()


func reset() -> void:
	dials.clear()
	for i in code.size():
		dials.append(0)


func auto_steps() -> Array:
	var steps: Array = []
	for i in code.size():
		for k in int(code[i]):
			steps.append(["up", i])
	steps.append("open")
	return steps


func act(action: Variant) -> void:
	if action is Array:
		var i: int = action[1]
		dials[i] = posmod(int(dials[i]) + (1 if action[0] == "up" else -1), 10)
		Audio.sfx("dial", 1.0 + 0.03 * int(dials[i]))
	elif action == "open":
		var ok := true
		for i in code.size():
			if int(dials[i]) != int(code[i]):
				ok = false
		if ok:
			Audio.sfx("unlock")
			finish()
		else:
			tries += 1
			wrong("密码不对。别乱猜，线索就藏在房间里！" if tries % 3 == 0 else "密码不对，再想一想。")


func paint(ci: Control) -> void:
	var n := code.size()
	var total := n * DIAL_W + (n - 1) * GAP
	var x0 := (size_px.x - total) * 0.5
	var has_label := _label.is_valid()
	var label_h := 62.0 if has_label else 0.0
	var top := TOP + 20.0 + label_h
	# lock body
	Art.box(ci, Rect2(x0 - 34, top - 16 - label_h, total + 68, 276 + label_h), Color("c9a25f"), 26, Art.INK, 4)
	for i in n:
		var x := x0 + i * (DIAL_W + GAP)
		if has_label:
			_label.call(ci, i, Vector2(x + DIAL_W * 0.5, top - 36))
		var up := Rect2(x + 14, top, DIAL_W - 28, 48)
		Art.slab(ci, up, Art.CREAM, 14, 5)
		Art.tri(ci, up.get_center() + Vector2(-15, 9), up.get_center() + Vector2(15, 9), up.get_center() + Vector2(0, -12), Art.INK, Art.CLEAR, 0)
		zone(up.grow(8), ["up", i])
		var win := Rect2(x, top + 64, DIAL_W, 116)
		Art.box(ci, win, Art.WHITE, 14, Art.INK, 4)
		Art.grad(ci, Rect2(win.position + Vector2(4, 4), Vector2(DIAL_W - 8, 26)), Color(0, 0, 0, 0.22), Color(0, 0, 0, 0))
		Art.grad(ci, Rect2(win.position + Vector2(4, 86), Vector2(DIAL_W - 8, 26)), Color(0, 0, 0, 0), Color(0, 0, 0, 0.22))
		Art.ctext(ci, win.get_center(), str(dials[i]), 86, Art.INK)
		var down := Rect2(x + 14, top + 196, DIAL_W - 28, 48)
		Art.slab(ci, down, Art.CREAM, 14, 5)
		Art.tri(ci, down.get_center() + Vector2(-15, -9), down.get_center() + Vector2(15, -9), down.get_center() + Vector2(0, 12), Art.INK, Art.CLEAR, 0)
		zone(down.grow(8), ["down", i])
	button(ci, Rect2(size_px.x * 0.5 - 120, size_px.y - 104, 240, 68), "开锁", "open", Art.GREEN, 34)
