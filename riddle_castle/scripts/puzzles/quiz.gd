extends "res://scripts/puzzle_base.gd"
## Questions answered one after another: brain-teasers, riddles, "who is lying", sums.
## A round either offers choices (tap one) or asks for a number (typed on a keypad), so
## nothing can be answered by typing words.
## params:
##   title, help      texts
##   rounds           Array of {
##                       "q": question text ("\n" for line breaks),
##                       "options": Array of strings -> choice round, "answer" = index
##                       (no options)             -> number round, "answer" = the number
##                       "figure": optional Callable(ci, rect) drawing a picture left of the text
##                       "note": optional small grey line under the question }
##   strict           true: a wrong answer sends the player back to the first round
##                    (for the hard chapters, so guessing does not pay)
## actions: ["opt", i], ["key", digit], "del", "ok"

const BOX := Rect2(40, 112, 920, 206)

var rounds: Array = []
var strict := false
var stage := 0
var entry := ""
var misses := 0


func setup() -> void:
	rounds = params.get("rounds", [])
	strict = bool(params.get("strict", false))
	title = params.get("title", "问答机关")
	help = params.get("help", "答对所有的题，机关就会打开")
	size_px = Vector2(1000, 560)
	live = true
	reset()


func reset() -> void:
	stage = 0
	entry = ""


func auto_steps() -> Array:
	var steps: Array = []
	for r: Dictionary in rounds:
		if r.has("options"):
			steps.append(["opt", int(r.answer)])
		else:
			for ch in str(int(r.answer)):
				steps.append(["key", int(ch)])
			steps.append("ok")
	return steps


func act(action: Variant) -> void:
	if stage >= rounds.size():
		return
	var r: Dictionary = rounds[stage]
	if action is Array and action[0] == "opt":
		_judge(int(action[1]) == int(r.answer))
	elif action is Array and action[0] == "key":
		if entry.length() < _digits(r):
			entry += str(int(action[1]))
			Audio.sfx("dial", 1.0 + 0.04 * int(action[1]))
	elif action == "del":
		entry = entry.left(maxi(0, entry.length() - 1))
		Audio.sfx("tap")
	elif action == "ok":
		if entry == "":
			say("先用下面的数字键输入答案，再按“确定”。", "think")
			return
		_judge(int(entry) == int(r.answer))


func _judge(right: bool) -> void:
	entry = ""
	if right:
		if stage + 1 < rounds.size():
			stage += 1
			Audio.sfx("unlock")
			say("答对了！下一题。", "happy")
		else:
			stage = rounds.size()
			Audio.sfx("unlock")
			finish()
		return
	misses += 1
	if strict and stage > 0:
		stage = 0
		wrong("答错了……机关咔哒一声，回到了第一题。慢慢想，别着急！")
	else:
		wrong(["不对哦，再想一想。", "还不对。把题目再读一遍，注意每一个字。", "别急，可以在纸上画一画、算一算。"][misses % 3])


## How many digits may be typed. Never fewer than 4, so the field does not give away
## how long the answer is.
func _digits(r: Dictionary) -> int:
	return maxi(maxi(str(int(r.answer)).length(), int(r.get("digits", 0))), 4)


func paint(ci: Control) -> void:
	var view := mini(stage, rounds.size() - 1)
	if view < 0:
		return
	var r: Dictionary = rounds[view]
	# question, with the progress dots in its top-right corner
	Art.box(ci, BOX, Art.WHITE, 20, Art.INK, 3)
	var text_r := BOX.grow_individual(-26, -16, -26, -16)
	if rounds.size() > 1:
		for i in rounds.size():
			var c := Vector2(BOX.end.x - 24 - (rounds.size() - 1 - i) * 26, BOX.position.y + 20)
			Art.disc(ci, c, 8, Art.GREEN if i < stage else (Art.GOLD if i == view else Color("d8d2c4")), Art.INK, 2.5)
		text_r = text_r.grow_individual(0, -12, 0, 0)
	var fig: Callable = r.get("figure", Callable())
	if fig.is_valid():
		var fr := Rect2(BOX.position + Vector2(14, 12), Vector2(300, BOX.size.y - 24))
		fig.call(ci, fr)
		text_r = Rect2(fr.end.x + 18, text_r.position.y, BOX.end.x - fr.end.x - 40, text_r.size.y)
	var note := str(r.get("note", ""))
	var q_size := 28
	while q_size > 20 and Art.para_height(str(r.q), text_r.size.x, q_size) > text_r.size.y - (30.0 if note != "" else 0.0):
		q_size -= 2
	Art.para(ci, Rect2(text_r.position, text_r.size - Vector2(0, 30.0 if note != "" else 0.0)), str(r.q), q_size, Art.INK, Art.L, true)
	if note != "":
		Art.text(ci, Vector2(text_r.position.x, text_r.end.y - 12), note, 20, Color("8a7a9c"))
	if r.has("options"):
		_paint_options(ci, r.options)
	else:
		_paint_keypad(ci, r)


func _paint_options(ci: Control, options: Array) -> void:
	var n := options.size()
	var per_row := 3 if n > 4 or n == 3 else 2
	var bw := 280.0 if per_row == 3 else 400.0
	var rows := ceili(float(n) / per_row)
	for i in n:
		var row := i / per_row
		var in_row := mini(per_row, n - row * per_row)
		var col := i % per_row
		var x := size_px.x * 0.5 + (col - (in_row - 1) * 0.5) * (bw + 20) - bw * 0.5
		var y := 344.0 + row * 92.0 + (0.0 if rows > 1 else 46.0)
		var label := str(options[i])
		var fs := 26
		while fs > 18 and Art.text_width(label, fs) > bw - 24:
			fs -= 2
		button(ci, Rect2(x, y, bw, 74), label, ["opt", i], Art.CREAM, fs)


func _paint_keypad(ci: Control, r: Dictionary) -> void:
	var field := Rect2(size_px.x * 0.5 - 150, 332, 300, 64)
	Art.box(ci, field, Color("fffaf0"), 12, Art.INK, 3)
	var shown := entry
	if fmod(t, 1.0) < 0.6 and entry.length() < _digits(r):
		shown += "_"
	Art.ctext(ci, field.get_center(), shown if shown != "" else " ", 44, Art.INK)
	var kw := 86.0
	for d in 10:
		var digit := (d + 1) % 10
		var kx := size_px.x * 0.5 - 3 * (kw + 10) + (d % 5) * (kw + 10)
		var ky := 412.0 + (d / 5) * 72.0
		button(ci, Rect2(kx, ky, kw, 62), str(digit), ["key", digit], Art.CREAM, 34)
	var side := size_px.x * 0.5 + 2 * (kw + 10)
	button(ci, Rect2(side, 412, 150, 62), "删除", "del", Color("f3c6c6"), 28)
	button(ci, Rect2(side, 484, 150, 62), "确定", "ok", Art.GREEN, 30)


static func check_params(p: Dictionary) -> Array:
	var errors: Array = []
	var rs: Array = p.get("rounds", [])
	if rs.is_empty():
		errors.append("quiz has no rounds")
	for i in rs.size():
		var r: Dictionary = rs[i]
		if str(r.get("q", "")) == "":
			errors.append("round %d has no question" % (i + 1))
		if not r.has("answer"):
			errors.append("round %d has no answer" % (i + 1))
			continue
		if r.has("options"):
			var opts: Array = r.options
			if int(r.answer) < 0 or int(r.answer) >= opts.size():
				errors.append("round %d: answer index out of range" % (i + 1))
			var seen := {}
			for o in opts:
				if seen.has(str(o)):
					errors.append("round %d: option '%s' appears twice" % [i + 1, o])
				seen[str(o)] = true
			if opts.size() < 2 or opts.size() > 6:
				errors.append("round %d: 2-6 options please" % (i + 1))
		elif int(r.answer) < 0 or int(r.answer) > 999999:
			errors.append("round %d: number answers must be 0-999999" % (i + 1))
	return errors


static func samples() -> Array:
	return [
		{"title": "问答机关", "rounds": [
			{"q": "一根绳子对折，再对折，然后从正中间剪一刀。绳子变成了几段？", "answer": 5},
			{"q": "哪一个数和别的不一样？", "options": ["16", "25", "36", "48", "64"], "answer": 3,
				"note": "提示：想想它们是怎么来的"},
		]},
		{"title": "严格模式", "strict": true, "rounds": [
			{"q": "3 只猫 3 分钟抓 3 只老鼠。100 只猫抓 100 只老鼠要几分钟？", "answer": 3},
			{"q": "下一个数是几？\n1, 1, 2, 3, 5, 8, ?", "answer": 13},
			{"q": "谁在说谎？\n甲：乙在说谎。  乙：丙在说谎。  丙：甲和乙都在说谎。", "options": ["甲", "乙", "丙", "甲和丙"], "answer": 3},
		]},
	]
