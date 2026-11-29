extends "res://scripts/puzzle_base.gd"
## Decoder wheel (密码轮) for a shift cipher. The outer ring holds the letters of the
## secret message (密文), the inner ring the real letters (原文). Turning the inner ring
## changes which real letter sits beside each secret letter; the decoded text underneath
## updates at once, and only one turn makes it read as real English words.
## params:
##   text    the secret message: capital letters A-Z and spaces
##   shift   the answer: every real letter was moved this many places forward (1-25),
##           e.g. shift 3 turns SEVEN into VHYHQ
##   title, help
##   clue    optional short line shown on a note beside the wheel (a hint about the key)
## "就是它！" finishes the puzzle only at the right turn.
## actions: "left", "right" (turn the inner ring one letter), "ok"

const WHEEL_C := Vector2(250, 338)
const R_OUT := 194.0
const R_MID := 150.0
const R_IN := 106.0
const ADV := 23.0                    # letter advance in the message boxes
const PER_LINE := 18

var text := ""
var shift := 3
var clue := ""
var turn := 0                        # current turn of the inner ring, 0-25
var _shown := 0.0                    # the drawn turn (eases towards turn)
var tries := 0


func setup() -> void:
	text = str(params.get("text", "VHYHQ")).to_upper()
	shift = posmod(int(params.get("shift", 3)), 26)
	clue = str(params.get("clue", ""))
	title = params.get("title", "密码轮")
	help = params.get("help", "外圈是密文，内圈是原文。转动内圈，直到下面的破译结果变成有意义的话")
	size_px = Vector2(1000, 560)
	can_reset = true
	live = true
	reset()


func reset() -> void:
	turn = 0
	_shown = 0.0


func auto_steps() -> Array:
	var steps: Array = []
	if shift <= 13:
		for k in shift:
			steps.append("right")
	else:
		for k in 26 - shift:
			steps.append("left")
	steps.append("ok")
	return steps


func act(action: Variant) -> void:
	match action:
		"right":
			turn = posmod(turn + 1, 26)
			Audio.sfx("dial", 1.0 + 0.01 * turn)
		"left":
			turn = posmod(turn - 1, 26)
			Audio.sfx("dial", 1.0 + 0.01 * turn)
		"ok":
			if turn == shift:
				Audio.sfx("unlock")
				finish()
			else:
				tries += 1
				wrong("读一读破译结果：它还不是有意义的话。继续转！" if tries % 2 == 1 else "还不对。一格一格地转，每转一格都读一读下面的字。")


## The message decoded with a given turn.
static func decode(secret: String, k: int) -> String:
	var out := ""
	for ch in secret:
		if ch >= "A" and ch <= "Z":
			out += char(65 + posmod(ch.unicode_at(0) - 65 - k, 26))
		else:
			out += ch
	return out


## Breaks the message into lines of at most PER_LINE letters, at spaces.
static func lines_of(s: String) -> Array:
	var out: Array = []
	var cur := ""
	for word in s.split(" ", false):
		if cur == "":
			cur = word
		elif cur.length() + 1 + word.length() <= PER_LINE:
			cur += " " + word
		else:
			out.append(cur)
			cur = word
	if cur != "":
		out.append(cur)
	return out


func _process(delta: float) -> void:
	super._process(delta)
	var target := float(turn)
	var diff := fposmod(target - _shown + 13.0, 26.0) - 13.0
	_shown = fposmod(_shown + diff * minf(1.0, delta * 14.0), 26.0)


func paint(ci: Control) -> void:
	# the wheel
	Art.shadow(ci, WHEEL_C + Vector2(0, 10), R_OUT, 20, 0.15)
	Art.disc(ci, WHEEL_C, R_OUT, Color("f6e7c1"), Art.INK, 4)
	Art.disc(ci, WHEEL_C, R_MID, Color("6fa8dc"), Art.INK, 3)
	Art.disc(ci, WHEEL_C, R_IN - 26, Color("3d6fa8"), Art.INK, 3)
	for i in 26:
		var a := -PI / 2 + TAU * i / 26.0
		var d := Vector2(cos(a), sin(a))
		Art.line(ci, WHEEL_C + d * R_MID, WHEEL_C + d * (R_MID + 10), Color(Art.INK, 0.5), 2)
		Art.ctext(ci, WHEEL_C + d * (R_OUT - 22), char(65 + i), 24, Art.INK)
		# the inner letter i stands beside outer letter i + turn
		var b := -PI / 2 + TAU * (i + _shown) / 26.0
		var e := Vector2(cos(b), sin(b))
		Art.ctext(ci, WHEEL_C + e * (R_MID - 22), char(65 + i), 22, Art.WHITE)
	# pointer at the top: which real letter is beside the secret A
	Art.tri(ci, WHEEL_C + Vector2(-12, -R_OUT - 16), WHEEL_C + Vector2(12, -R_OUT - 16), WHEEL_C + Vector2(0, -R_OUT + 2), Art.RED, Art.INK, 2.5)
	Art.ctext(ci, WHEEL_C + Vector2(0, -16), "外圈 密文", 20, Art.CREAM)
	Art.ctext(ci, WHEEL_C + Vector2(0, 14), "内圈 原文", 20, Art.GOLD)
	Art.ctext(ci, WHEEL_C + Vector2(0, 46), "转了 %d 格" % turn, 18, Color(1, 1, 1, 0.8))
	# the message
	var x0 := 486.0
	Art.text(ci, Vector2(x0, 126), "密文", 24, Color("6b5f7a"))
	_message_box(ci, Rect2(x0, 142, 470, 92), text, Art.INK)
	Art.text(ci, Vector2(x0, 256), "破译结果", 24, Color("6b5f7a"))
	_message_box(ci, Rect2(x0, 272, 470, 92), decode(text, turn), Color("2f6f2f"))
	if clue != "":
		var note := Rect2(x0, 374, 470, 36)
		Art.box(ci, note, Color("fff7d6"), 8, Color("d9c48a"), 2)
		Art.para(ci, note.grow_individual(-12, -2, -12, -2), clue, 20, Color("6b5f7a"), Art.L, true)
	# buttons
	_turn_button(ci, Rect2(x0, 420, 224, 60), "left")
	_turn_button(ci, Rect2(x0 + 246, 420, 224, 60), "right")
	button(ci, Rect2(x0 + 85, 490, 300, 60), "就是它！", "ok", Art.GREEN, 30)


func _message_box(ci: Control, r: Rect2, msg: String, col: Color) -> void:
	Art.box(ci, r, Art.WHITE, 12, Art.INK, 3)
	var rows := lines_of(msg)
	var lh := 36.0
	var y0 := r.get_center().y - (rows.size() - 1) * lh * 0.5
	for k in rows.size():
		var line: String = rows[k]
		var x := r.position.x + (r.size.x - line.length() * ADV) * 0.5
		for i in line.length():
			if line[i] != " ":
				Art.ctext(ci, Vector2(x + (i + 0.5) * ADV, y0 + k * lh), line[i], 28, col)


func _turn_button(ci: Control, r: Rect2, dir: String) -> void:
	Art.slab(ci, r, Art.CREAM, 18)
	var c := Vector2(r.position.x + 40, r.get_center().y)
	var s := -1.0 if dir == "left" else 1.0
	# a curved arrow around a small dot
	Art.arc(ci, c, 14, PI * 0.9 if dir == "right" else PI * 0.1, PI * 2.1 if dir == "right" else -PI * 1.1, Art.INK, 4)
	var tip := c + Vector2(cos(PI * 2.1), sin(PI * 2.1)) * 14 if dir == "right" else c + Vector2(cos(-PI * 1.1), sin(-PI * 1.1)) * 14
	Art.tri(ci, tip + Vector2(-7, -6 * s), tip + Vector2(7, -6 * s), tip + Vector2(0, 7 * s), Art.INK, Art.CLEAR, 0)
	Art.ctext(ci, Vector2(r.position.x + 132, r.get_center().y), "往左转" if dir == "left" else "往右转", 26)
	zone(r.grow(4), dir)


static func check_params(p: Dictionary) -> Array:
	var errors: Array = []
	var secret := str(p.get("text", ""))
	var k := int(p.get("shift", 0))
	if k < 1 or k > 25:
		errors.append("cipher: shift must be 1-25")
	var letters := 0
	for ch in secret:
		if ch >= "A" and ch <= "Z":
			letters += 1
		elif ch != " ":
			errors.append("cipher: only capital A-Z and spaces, found '%s'" % ch)
			return errors
	if letters == 0:
		errors.append("cipher: the message has no letters")
		return errors
	var right := decode(secret, k)
	for other in 26:
		if other != k and decode(secret, other) == right:
			errors.append("cipher: turn %d reads the same as the answer" % other)
	for line in lines_of(secret):
		if str(line).length() > PER_LINE:
			errors.append("cipher: the word '%s' is too long for one line" % line)
	if lines_of(secret).size() > 2:
		errors.append("cipher: the message needs more than two lines, keep it shorter (36 letters)")
	return errors


static func samples() -> Array:
	return [
		# 12+: one word, small turn
		{"text": "VHYHQ", "shift": 3, "title": "密码轮", "clue": "纸条背面写着：钥匙比 A 多走了三步"},
		# 15+: a sentence
		{"text": "AOL RLF PZ PU AOL WPHUV", "shift": 7, "title": "旧信上的密文"},
		# adults: a long turn, no clue about the key
		{"text": "EHHD NGWXK MAX MABKW LMTBK", "shift": 19, "title": "电报密文"},
	]
