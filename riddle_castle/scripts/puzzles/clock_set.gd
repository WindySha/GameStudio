extends "res://scripts/puzzle_base.gd"
## Set an analogue clock to a target time (there is no digital read-out on purpose:
## reading the hands is part of the puzzle).
## params: target [hour, minute] (minute in steps of 5), start [hour, minute]
## actions: "h+", "h-", "m+", "m-", "ok"

var target: Array = [3, 30]
var start: Array = [12, 0]
var hour := 12
var minute := 0
var tries := 0


func setup() -> void:
	target = params.get("target", target)
	start = params.get("start", start)
	title = params.get("title", "拨动挂钟")
	help = params.get("help", "用按钮拨动时针和分针，拨好后按“确定”")
	size_px = Vector2(880, 560)
	can_reset = true
	reset()


func reset() -> void:
	hour = int(start[0])
	minute = int(start[1])


func auto_steps() -> Array:
	var steps: Array = []
	for i in posmod(int(target[0]) - int(start[0]), 12):
		steps.append("h+")
	for i in posmod(int(target[1]) - int(start[1]), 60) / 5:
		steps.append("m+")
	steps.append("ok")
	return steps


func act(action: Variant) -> void:
	match action:
		"h+":
			hour = posmod(hour, 12) + 1
			Audio.sfx("dial")
		"h-":
			hour = posmod(hour - 2, 12) + 1
			Audio.sfx("dial")
		"m+":
			minute = posmod(minute + 5, 60)
			Audio.sfx("dial", 1.2)
		"m-":
			minute = posmod(minute - 5, 60)
			Audio.sfx("dial", 1.2)
		"ok":
			if hour % 12 == int(target[0]) % 12 and minute == int(target[1]):
				Audio.sfx("bell")
				finish()
			else:
				tries += 1
				wrong("时间不对。再看看日记，仔细算一算。" if tries % 2 == 1 else "还不对。想一想：分针指着几？时针应该在哪两个数字之间？")


func paint(ci: Control) -> void:
	draw_face(ci, Vector2(250, 320), 190, hour, minute, true)
	var x := 500.0
	Art.text(ci, Vector2(x, TOP + 38), "时针（短针）", 28)
	button(ci, Rect2(x, TOP + 66, 150, 66), "往回", "h-", Art.CREAM)
	button(ci, Rect2(x + 174, TOP + 66, 150, 66), "往前", "h+", Art.GOLD)
	Art.text(ci, Vector2(x, TOP + 186), "分针（长针）", 28)
	button(ci, Rect2(x, TOP + 214, 150, 66), "往回", "m-", Art.CREAM)
	button(ci, Rect2(x + 174, TOP + 214, 150, 66), "往前", "m+", Art.GOLD)
	button(ci, Rect2(x + 22, TOP + 340, 280, 72), "确定", "ok", Art.GREEN, 34)


## Wall clock face, shared with the room drawing.
static func draw_face(ci: CanvasItem, c: Vector2, radius: float, h: int, m: int, minute_hand := true) -> void:
	var k := radius / 190.0
	Art.disc(ci, c, radius, Color("a8693a"), Art.INK, maxf(2.5, 4.0 * k))
	Art.disc(ci, c, radius * 0.86, Art.CREAM, Art.INK, maxf(2.0, 3.0 * k))
	for i in 60:
		var a := TAU * i / 60.0 - PI / 2
		var d := Vector2(cos(a), sin(a))
		if i % 5 == 0:
			Art.line(ci, c + d * radius * 0.78, c + d * radius * 0.84, Art.INK, maxf(2.0, 4.0 * k))
		elif radius > 120.0:
			Art.line(ci, c + d * radius * 0.81, c + d * radius * 0.84, Color(Art.INK, 0.5), 2.0)
	if radius > 90.0:
		for n in range(1, 13):
			var a2 := TAU * n / 12.0 - PI / 2
			Art.ctext(ci, c + Vector2(cos(a2), sin(a2)) * radius * 0.64, str(n), int(maxf(14.0, 34.0 * k)), Art.INK)
	var ha := TAU * (float(h % 12) + m / 60.0) / 12.0 - PI / 2
	var hd := Vector2(cos(ha), sin(ha))
	Art.line(ci, c - hd * radius * 0.08, c + hd * radius * 0.42, Art.INK, maxf(4.0, 12.0 * k))
	if minute_hand:
		var ma := TAU * m / 60.0 - PI / 2
		var md := Vector2(cos(ma), sin(ma))
		Art.line(ci, c - md * radius * 0.1, c + md * radius * 0.7, Art.RED.darkened(0.25), maxf(3.0, 7.0 * k))
	Art.disc(ci, c, maxf(4.0, 11.0 * k), Art.GOLD, Art.INK, maxf(2.0, 3.0 * k))
