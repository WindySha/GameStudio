extends "res://scripts/puzzle_base.gd"
## Number patterns on the machine's screen: three rows, each with one missing number.
## Pick a row, type the number on the keypad, then press "check".
## actions: ["sel", row], ["key", digit], "del", "check"

const ROWS := [[1, 4, 7, 10], [2, 4, 8, 16], [1, 2, 4, 7, 11]]
const ANSWERS := [13, 32, 16]

var sel := 0
var inputs: Array = ["", "", ""]
var marks: Array = [0, 0, 0]        # 0 = not checked, 1 = right, -1 = wrong
var tries := 0


func setup() -> void:
	title = "机器的启动密码"
	help = "每一行数字都有规律。找出问号是几"
	size_px = Vector2(1000, 560)
	can_reset = true
	live = true
	reset()


func reset() -> void:
	sel = 0
	inputs = ["", "", ""]
	marks = [0, 0, 0]


func auto_steps() -> Array:
	var steps: Array = []
	for i in ANSWERS.size():
		steps.append(["sel", i])
		for ch in str(ANSWERS[i]):
			steps.append(["key", int(ch)])
	steps.append("check")
	return steps


func act(action: Variant) -> void:
	if action is Array:
		var a: Array = action
		if a[0] == "sel":
			sel = int(a[1])
			Audio.sfx("tap")
		else:
			var typed: String = inputs[sel]
			if typed.length() >= 2:
				typed = ""
			inputs[sel] = typed + str(int(a[1]))
			marks[sel] = 0
			Audio.sfx("dial")
		return
	if action == "del":
		var typed2: String = inputs[sel]
		inputs[sel] = typed2.substr(0, maxi(0, typed2.length() - 1))
		marks[sel] = 0
		Audio.sfx("dial", 0.8)
	elif action == "check":
		for i in ANSWERS.size():
			if str(inputs[i]) == "":
				sel = i
				wrong("还有问号没填呢。先点那一行，再按数字。")
				return
		var all_right := true
		var first_wrong := -1
		for i in ANSWERS.size():
			if int(str(inputs[i])) == int(ANSWERS[i]):
				marks[i] = 1
			else:
				marks[i] = -1
				all_right = false
				if first_wrong < 0:
					first_wrong = i
		if all_right:
			finish()
		else:
			tries += 1
			sel = first_wrong
			wrong("打叉的那一行不对。看看相邻的两个数，每次变了多少？" if tries % 2 == 1 else "还不对。把相邻两个数的差写下来，看看差有什么规律。")


func paint(ci: Control) -> void:
	var screen_rect := Rect2(30, TOP + 6, 624, 366)
	Art.box(ci, screen_rect, Color("1d2b3f"), 22, Art.INK, 4)
	Art.box(ci, screen_rect.grow(-8), Color(0, 0, 0, 0), 16, Color("3a5273"), 2)
	for i in ROWS.size():
		var row: Array = ROWS[i]
		var cy := screen_rect.position.y + 66 + i * 117
		var chosen := i == sel and not done
		if chosen:
			Art.box(ci, Rect2(40, cy - 50, 604, 100), Color(1, 1, 1, 0.07), 16, Color(Art.GOLD, 0.55), 2)
		zone(Rect2(34, cy - 56, 616, 112), ["sel", i])
		for j in row.size() + 1:
			var chip := Rect2(52 + j * 90, cy - 35, 78, 70)
			if j < row.size():
				Art.box(ci, chip, Color("2f4466"), 14, Color("5b7aa8"), 2)
				Art.ctext(ci, chip.get_center(), str(row[j]), 36, Color("e6f2ff"))
			else:
				var typed: String = inputs[i]
				if chosen:
					Art.glow(ci, chip.get_center(), 70 + sin(t * 5.0) * 5.0, Color(Art.GOLD, 0.55))
				Art.box(ci, chip, Color("fff0a8"), 14, Art.GOLD if chosen else Art.INK, 5 if chosen else 3)
				Art.ctext(ci, chip.get_center(), typed if typed != "" else "?", 36, Art.INK if typed != "" else Color("b89a3a"))
		var mark_c := Vector2(618, cy)
		if int(marks[i]) == 1:
			Art.disc(ci, mark_c, 19, Art.GREEN, Art.INK, 3)
			Art.icon(ci, "check", mark_c, 0.7, Art.WHITE)
		elif int(marks[i]) == -1:
			Art.disc(ci, mark_c, 19, Art.RED, Art.INK, 3)
			Art.icon(ci, "close", mark_c, 0.6, Art.WHITE)
	Art.ctext(ci, Vector2(342, 508), "先点一行，再按右边的数字。三行都填好，按“检查”。", 22, Color("7a6a8c"))

	# keypad
	var kx := 686.0
	var ky := TOP + 8.0
	for n in range(1, 10):
		var col := (n - 1) % 3
		var line := int((n - 1) / 3.0)
		button(ci, Rect2(kx + col * 94, ky + line * 76, 84, 64), str(n), ["key", n], Art.CREAM, 34)
	button(ci, Rect2(kx, ky + 228, 178, 64), "0", ["key", 0], Art.CREAM, 34)
	button(ci, Rect2(kx + 188, ky + 228, 84, 64), "删除", "del", Art.PINK, 24)
	button(ci, Rect2(kx, ky + 316, 272, 68), "检查", "check", Art.GREEN, 34)


## The number that continues a pattern: equal steps, equal multiplier, or steps that grow evenly.
static func next_of(seq: Array) -> int:
	var n := seq.size()
	var last := int(seq[n - 1])
	var step := int(seq[1]) - int(seq[0])
	var equal_steps := true
	for i in range(1, n):
		if int(seq[i]) - int(seq[i - 1]) != step:
			equal_steps = false
	if equal_steps:
		return last + step
	for q in range(2, 6):
		var equal_ratio := true
		for i in range(1, n):
			if int(seq[i]) != int(seq[i - 1]) * q:
				equal_ratio = false
		if equal_ratio:
			return last * q
	var growth := (int(seq[2]) - int(seq[1])) - step
	var growing := true
	for i in range(2, n):
		if (int(seq[i]) - int(seq[i - 1])) - (int(seq[i - 1]) - int(seq[i - 2])) != growth:
			growing = false
	if growing:
		return last + (last - int(seq[n - 2])) + growth
	return -1


static func selftest() -> Array:
	var errors: Array = []
	for i in ROWS.size():
		var row: Array = ROWS[i]
		var expected := next_of(row)
		if expected != int(ANSWERS[i]):
			errors.append("row %d: the rule gives %d but the stored answer is %d" % [i + 1, expected, int(ANSWERS[i])])
		if int(ANSWERS[i]) < 0 or int(ANSWERS[i]) > 99:
			errors.append("row %d: the answer cannot be typed with two digits" % (i + 1))
	return errors
