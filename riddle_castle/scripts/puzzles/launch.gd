extends "res://scripts/puzzle_base.gd"
## Launch sequence: six buttons carry little sums; press them from the smallest result
## to the largest. A wrong press clears the sequence.
## actions: ["press", button index]

## [text on the button, its value], in the mixed-up order they appear on the panel.
const BUTTONS := [["30 − 9", 21], ["3 × 4", 12], ["2 × 9", 18], ["45 − 20", 25], ["6 + 8", 14], ["4 × 4", 16]]
const COLORS := [Color("ff8a65"), Color("ffd54f"), Color("4fc3f7"), Color("ba68c8"), Color("ff8fab"), Color("4dd0c4")]

var pressed: Array = []


func setup() -> void:
	title = "发射顺序"
	help = "算出每个按钮的得数，从最小的按到最大的"
	size_px = Vector2(880, 560)
	reset()


func reset() -> void:
	pressed = []


func auto_steps() -> Array:
	var steps: Array = []
	for index in order():
		steps.append(["press", int(index)])
	return steps


func act(action: Variant) -> void:
	if not (action is Array) or action[0] != "press":
		return
	var index: int = int(action[1])
	if pressed.has(index):
		return
	if index == int(order()[pressed.size()]):
		pressed.append(index)
		Audio.sfx("switch", 0.9 + 0.08 * pressed.size())
		if pressed.size() == BUTTONS.size():
			Audio.sfx("gear")
			finish()
	else:
		pressed = []
		wrong("顺序不对，全部熄灭了。先把每个算式都算出来，再从得数最小的开始按。")


# ------------------------------------------------------------------------ rules

## Button indices from the smallest value to the largest.
static func order() -> Array:
	var indices: Array = []
	for i in BUTTONS.size():
		indices.append(i)
	indices.sort_custom(func(a: int, b: int) -> bool: return int(BUTTONS[a][1]) < int(BUTTONS[b][1]))
	return indices


static func selftest() -> Array:
	var errors: Array = []
	var seen := {}
	for button_def in BUTTONS:
		var parts: PackedStringArray = str(button_def[0]).split(" ")
		var value := 0
		if parts.size() == 3:
			var a := int(parts[0])
			var b := int(parts[2])
			match parts[1]:
				"+":
					value = a + b
				"−":
					value = a - b
				"×":
					value = a * b
				_:
					errors.append("unknown sign in '%s'" % str(button_def[0]))
		else:
			errors.append("cannot read '%s'" % str(button_def[0]))
		if value != int(button_def[1]):
			errors.append("'%s' is %d, not %d" % [str(button_def[0]), value, int(button_def[1])])
		if seen.has(value):
			errors.append("two buttons have the same result %d" % value)
		seen[value] = true
	var sorted := order()
	for i in range(1, sorted.size()):
		if int(BUTTONS[int(sorted[i - 1])][1]) >= int(BUTTONS[int(sorted[i])][1]):
			errors.append("the press order is not strictly rising")
	if sorted == [0, 1, 2, 3, 4, 5]:
		errors.append("the buttons are already laid out in rising order")
	return errors


# --------------------------------------------------------------------- drawing

func paint(ci: Control) -> void:
	var total := BUTTONS.size()
	# progress lamps
	var lamp_y := TOP + 30.0
	for i in total:
		var c := Vector2(size_px.x * 0.5 + (i - (total - 1) * 0.5) * 58.0, lamp_y)
		var on := i < pressed.size()
		if on:
			Art.glow(ci, c, 34, Color(0.4, 1, 0.5, 0.6))
		Art.disc(ci, c, 16, Art.GREEN if on else Color("cfc8d8"), Art.INK, 3)
	var bw := 236.0
	var bh := 126.0
	var gap := 26.0
	var x0 := (size_px.x - bw * 3 - gap * 2) * 0.5
	var y0 := TOP + 70.0
	for i in total:
		var r := Rect2(x0 + (i % 3) * (bw + gap), y0 + int(i / 3.0) * (bh + gap + 6), bw, bh)
		var place := pressed.find(i)
		if place >= 0:
			Art.box(ci, Rect2(r.position + Vector2(0, 6), r.size), Art.GREEN, 24, Art.INK, 4)
			Art.ctext(ci, r.get_center() + Vector2(0, 6), str(BUTTONS[i][0]), 46, Art.WHITE, Art.INK, 8)
			var badge := r.position + Vector2(30, 34)
			Art.disc(ci, badge, 19, Art.GOLD, Art.INK, 3)
			Art.ctext(ci, badge, str(place + 1), 24, Art.INK)
		else:
			var fill: Color = COLORS[i]
			Art.slab(ci, r, fill, 24, 8, Art.INK, 4)
			Art.ctext(ci, r.get_center(), str(BUTTONS[i][0]), 46, Art.INK)
		zone(r, ["press", i])
	Art.ctext(ci, Vector2(size_px.x * 0.5, size_px.y - 40), "按错了会全部熄灭，要从头再来", 22, Color("7a6a8c"))
