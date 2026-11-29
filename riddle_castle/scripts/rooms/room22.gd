extends "res://scripts/room_kit.gd"
## Room 22 - the telegraph room (chapter four: ages 15 and up).
## Drawer -> patch cable. Cable in the switchboard -> relay circuit (logic gates, 4 switches
## with XOR) -> the telegraph prints a coded telegram: "AXF BNENW UJBC OXDA", key = "the day
## of the month it was sent", sent on "the second Friday of this month".
## Wall calendar: the 1st is a Thursday, so the second Friday is the 9th -> shift 9 on the
## decoder wheel -> "ROW SEVEN LAST FOUR".
## Code book (9 x 9 sudoku) -> row 7 of the solution is 9 3 1 8 7 6 4 2 5 -> door 6-4-2-5.

const Gates = preload("res://scripts/puzzles/gates.gd")
const Cipher = preload("res://scripts/puzzles/cipher.gd")
const Latin = preload("res://scripts/puzzles/latin.gd")

const RELAYS := {"inputs": 4, "title": "总机继电器", "outputs": ["g5"],
	"help": "拨动左边的四个开关，让右边的指示灯亮起来，电报机才会通电",
	"gates": [{"op": "NOT", "in": ["C"]}, {"op": "OR", "in": ["A", "D"]}, {"op": "XOR", "in": ["D", "g1"]},
		{"op": "XOR", "in": ["D", "B"]}, {"op": "AND", "in": ["g2", "g3"]}, {"op": "AND", "in": ["g0", "g4"]}]}
## The calendar on the wall: the month starts on a Thursday (0 = Monday ... 6 = Sunday).
const MONTH_FIRST := 3
const MONTH_DAYS := 31
const FRIDAY := 4
const NTH_FRIDAY := 2
const PLAIN := "ROW SEVEN LAST FOUR"
const WHEEL := {"text": "AXF BNENW UJBC OXDA", "shift": 9, "title": "密码轮",
	"clue": "纸带上写着：发报那天是几号，就转几格"}
const CODEBOOK := {"n": 9, "box": [3, 3], "variant": "sudoku", "title": "密码本",
	"help": "每一行、每一列、每个粗线小方块里，1 到 9 都只出现一次",
	"givens": ".....8..4...1..6.867...359.....8...3.......4...75.1..293...6.2..6....3..2...5.7..",
	"solution": "519768234423195678678423591142687953856932147397541862931876425765214389284359716"}
const DOOR_CODE := [6, 4, 2, 5]
const WEEKDAYS := ["一", "二", "三", "四", "五", "六", "日"]


func room_items() -> Dictionary:
	return {"cable": {"name": "插头线", "desc": "一根两头都有铜插头的电线，是总机上用的。"}}


func room_clues() -> Dictionary:
	return {"tape": "电报纸带", "calendar": "墙上的日历", "decoded": "译出来的电报", "codebook": "密码本"}


func intro() -> String:
	return "这是墨先生的电报室，到处是电线、插头和纸带。电报机一声不响——好像断电了。"


func setup() -> void:
	animated = true
	add_spot("board", Rect2(126, 104, 210, 352))
	add_spot("calendar", Rect2(372, 74, 136, 164))
	add_spot("clock", Rect2(552, 64, 108, 104))
	add_spot("key", Rect2(392, 300, 124, 66))
	add_spot("telegraph", Rect2(532, 232, 160, 132))
	add_spot("wheel", Rect2(694, 266, 108, 96))
	add_spot("codebook", Rect2(826, 84, 212, 176))
	add_spot("drawer", Rect2(836, 320, 178, 184))
	add_spot("radio", Rect2(850, 258, 120, 62))
	add_spot("door", Rect2(1062, 160, 108, 340))


func on_tap(id: String) -> void:
	match id:
		"drawer":
			if on("got_cable"):
				say("抽屉里只剩几颗螺丝和一卷胶布。")
			else:
				turn_on("got_cable")
				sfx("open")
				give("cable")
				say("拉开抽屉，里面有一根【插头线】。", "happy")
		"board":
			if on("board_done"):
				say("总机上的指示灯亮着，继电器咔哒咔哒地工作。")
			elif not on("cable_in"):
				say("总机上有一排插孔，中间缺了一根插头线，电路接不通。", "think")
			else:
				open_puzzle("res://scripts/puzzles/gates.gd", RELAYS, func() -> void:
					turn_on("board_done")
					sfx("switch")
					say("指示灯亮了！电报机滴滴答答响起来，吐出了一条长长的纸带。", "wow"))
		"telegraph":
			if on("board_done"):
				show_clue("tape")
			else:
				say("一台电报机，玻璃罩下面是小齿轮和一卷纸带。没有电，它一动不动。", "think")
		"key":
			sfx("tap", 1.6)
			say("滴——滴——答。按一下电键，就能发出长长短短的信号。")
		"calendar":
			show_clue("calendar")
		"clock":
			say("墙上的钟停在了九点零九分。墨先生大概很喜欢数字 9……不过别被它带偏了。", "think")
		"wheel":
			if on("wheel_done"):
				show_clue("decoded")
			elif not on("board_done"):
				say("桌上有一个密码轮，可是现在还没有要破译的东西。", "think")
			else:
				open_puzzle("res://scripts/puzzles/cipher.gd", WHEEL, func() -> void:
					turn_on("wheel_done")
					if not clues.has("decoded"):
						clues.append("decoded")
					changed()
					say("破译出来了：ROW SEVEN LAST FOUR——“第七行，最后四个”！", "wow"))
		"codebook":
			if on("book_done"):
				show_clue("codebook")
			else:
				open_puzzle("res://scripts/puzzles/latin.gd", CODEBOOK, func() -> void:
					turn_on("book_done")
					if not clues.has("codebook"):
						clues.append("codebook")
					changed()
					say("密码本的格子全填好了！整页都抄进线索本了。", "happy"))
		"radio":
			say("一台旧收音机，只能收到沙沙声。偶尔，好像有人在里面哼歌。")
		"door":
			if not on("door_open"):
				lock(DOOR_CODE, "电报室的门锁", _on_door, "四个转轮")


func _on_door() -> void:
	turn_on("door_open")
	sfx("unlock")
	say("咔嗒——门开了！电报、日历和密码本，缺一样都不行。", "happy")
	escape()


func on_use(item: String, id: String) -> bool:
	if item == "cable" and id == "board":
		drop("cable")
		turn_on("cable_in")
		sfx("use")
		say("插头线插好了！总机上的开关可以拨了，点一下总机。", "happy")
		return true
	return false


func hints() -> Array:
	return [
		{"done": on("cable_in"), "spot": "drawer", "tips": [
			"电报机为什么不响？看看总机上那排插孔，再找找房间里的抽屉。",
			"右边柜子的抽屉里有插头线。拿到以后：先点右边格子里的插头线，再点总机。"]},
		{"done": on("board_done"), "spot": "board", "puzzle": "gates", "auto": true, "tips": [
			"总机的继电器是一组逻辑门。从右边的灯倒着往回推：要它亮，前面每个门需要什么？",
			"看“异或”那一格：D 和“A 或 D”做异或。要是 D 开着，“A 或 D”也一定是 1，异或就成了 0——所以 D 必须关。",
			"A 开、B 开、C 关、D 关。"]},
		{"done": clues.has("tape"), "spot": "telegraph", "tips": ["电报机吐出了纸带，点一下电报机看看。"]},
		{"done": clues.has("calendar"), "spot": "calendar", "tips": ["纸带上提到了日子。墙上挂着一本日历，点开看看。"]},
		{"done": on("wheel_done"), "spot": "wheel", "puzzle": "cipher", "auto": true, "tips": [
			"纸带上的字母是密文，钥匙是“发报那天是几号”。发报那天是哪天，日历上能数出来。",
			"日历第一行，1 号在星期四下面。那么第一个星期五是 2 号，第二个星期五是几号？",
			"第二个星期五是 9 号，密码轮转 9 格，就读出 ROW SEVEN LAST FOUR。"]},
		{"done": on("book_done"), "spot": "codebook", "puzzle": "latin", "auto": true, "tips": [
			"书架上的红皮密码本是一道九宫数独。先找只缺一两个数的行、列和小方块。",
			"多用“这个数在这一块里只能放在哪儿”的办法：比如看哪个小方块还缺 5，再看哪些格子被同行同列的 5 挡住了。",
			"第七行是 9 3 1 8 7 6 4 2 5。其余各行从上往下：519768234、423195678、678423591、142687953、856932147、397541862、（第七行）、765214389、284359716。"]},
		{"done": on("door_open"), "spot": "door", "puzzle": "code_lock", "auto": true, "tips": [
			"译出来的电报只有四个英文词。它说的“行”，在哪一页上？",
			"ROW SEVEN LAST FOUR：密码本第七行，最后四个数字。",
			"第七行 9 3 1 8 7 6 4 2 5，最后四个是 6、4、2、5。"]},
	]


func walkthrough() -> Array:
	return [
		["tap", "board"], ["tap", "drawer"], ["use", "cable", "board"],
		["tap", "board"], ["solve"], ["tap", "telegraph"], ["tap", "calendar"],
		["tap", "wheel"], ["solve"],
		["tap", "codebook"], ["solve"],
		["tap", "door"], ["solve"],
	]


## The calendar gives the key, the key turns the telegram into the instruction, and the
## instruction picks the door code out of the code book.
static func selftest() -> Array:
	var errors: Array = []
	for line in Gates.check_params(RELAYS):
		errors.append("room22 relays: " + line)
	for line in Cipher.check_params(WHEEL):
		errors.append("room22 wheel: " + line)
	for line in Latin.check_params(CODEBOOK):
		errors.append("room22 codebook: " + line)
	# the second Friday of a month that starts on a Thursday
	var fridays: Array = []
	for day in range(1, MONTH_DAYS + 1):
		if (MONTH_FIRST + day - 1) % 7 == FRIDAY:
			fridays.append(day)
	var key: int = fridays[NTH_FRIDAY - 1]
	if key != int(WHEEL.shift):
		errors.append("room22: the second Friday is the %d, the wheel's key is %d" % [key, WHEEL.shift])
	# the telegram is the plain text shifted by the key
	var coded := ""
	for ch in PLAIN:
		coded += ch if ch == " " else char(65 + (ch.unicode_at(0) - 65 + key) % 26)
	if coded != str(WHEEL.text):
		errors.append("room22: the plain text encodes to %s, the tape shows %s" % [coded, WHEEL.text])
	# ROW SEVEN LAST FOUR
	var row := str(CODEBOOK.solution).substr(6 * 9, 9)
	var code: Array = []
	for i in range(5, 9):
		code.append(int(row[i]))
	if code != DOOR_CODE:
		errors.append("room22: row 7's last four digits are %s, the door code is %s" % [str(code), str(DOOR_CODE)])
	return errors


# --------------------------------------------------------------------- drawing

func draw_room() -> void:
	backdrop("panels", Color("5c6b3c"), "wood", Color("6b4a2e"), 500.0, 22)
	_switchboard()
	_calendar(self, Rect2(380, 82, 120, 148), false)
	glint(Vector2(494, 88), not clues.has("calendar"))
	_wall_clock()
	Props.table(self, Rect2(360, 360, 450, 140), Color("7a5232"))
	_key()
	_telegraph()
	_wheel()
	_shelf()
	_cabinet()
	Props.door(self, Rect2(1072, 170, 96, 320), on("door_open"), Color("6b5a3a"), "wood")


func _switchboard() -> void:
	var r := Rect2(134, 112, 194, 336)
	Art.shadow(self, Vector2(r.get_center().x, r.end.y + 4), 110, 10)
	Art.box(self, r, Color("6b4526"), 10, Art.INK, 3)
	var face := Rect2(r.position.x + 14, r.position.y + 14, r.size.x - 28, 170)
	Art.box(self, face, Color("2a2420"), 6, Art.INK, 2)
	for y in 4:
		for x in 5:
			var c := face.position + Vector2(18 + x * 31, 22 + y * 40)
			Art.disc(self, c + Vector2(0, -10), 5, Art.GOLD if on("board_done") and (x + y) % 2 == 0 else Color("4a3a30"), Art.INK, 1.5)
			Art.disc(self, c + Vector2(0, 6), 6, Color("111111"), Color("c9a25f"), 2)
	# cords hanging down
	var shelf := Rect2(r.position.x + 8, r.position.y + 196, r.size.x - 16, 30)
	Art.box(self, shelf, Color("8a5a36"), 6, Art.INK, 2)
	var cols := [Art.RED, Color("2a2a2a"), Art.RED, Color("2a2a2a"), Art.RED]
	for i in 5:
		var x := shelf.position.x + 20 + i * 34
		if i == 2 and not on("cable_in"):
			Art.disc(self, Vector2(x, shelf.position.y + 14), 7, Color("111111"), Color("c9a25f"), 2)
			continue
		Art.path(self, PackedVector2Array([Vector2(x, shelf.position.y + 10), Vector2(x - 6, shelf.position.y + 60), Vector2(x + 4, shelf.position.y + 100), Vector2(x, shelf.position.y + 120)]), cols[i], 4)
		Art.box(self, Rect2(x - 6, shelf.position.y + 2, 12, 16), Color("c9a25f"), 3, Art.INK, 1.5)
	if not on("cable_in") and on("got_cable"):
		glint(Vector2(shelf.position.x + 88, shelf.position.y + 2))
	if not on("board_done") and on("cable_in"):
		glint(r.position + Vector2(r.size.x - 6, 6))


func _calendar(ci: CanvasItem, r: Rect2, big: bool) -> void:
	Art.box(ci, r, Art.WHITE, 6, Art.INK, 3, 4 if not big else 6)
	var head := Rect2(r.position, Vector2(r.size.x, r.size.y * (0.16 if big else 0.2)))
	Art.box(ci, head, Art.RED, 6, Art.INK, 2)
	Art.ctext(ci, head.get_center(), "三月", int(head.size.y * 0.62), Art.WHITE)
	var top := head.end.y + (8.0 if big else 4.0)
	var cw := (r.size.x - (40.0 if big else 10.0)) / 7.0
	var x0 := r.position.x + (20.0 if big else 5.0)
	var ch := (r.end.y - top - (14.0 if big else 4.0)) / 7.0
	for d in 7:
		Art.ctext(ci, Vector2(x0 + (d + 0.5) * cw, top + ch * 0.5), WEEKDAYS[d], int(ch * 0.62), Art.RED if d >= 5 else Color("6b5f7a"))
	for day in range(1, MONTH_DAYS + 1):
		var slot := MONTH_FIRST + day - 1
		var c := Vector2(x0 + (slot % 7 + 0.5) * cw, top + (slot / 7 + 1.5) * ch)
		if big:
			Art.ctext(ci, c, str(day), int(ch * 0.55), Art.INK)
		else:
			Art.disc(ci, c, 2, Color(Art.INK, 0.55), Art.CLEAR, 0)
	Art.disc(ci, Vector2(r.get_center().x, r.position.y + 3), 5, Color("9aa3b5"), Art.INK, 1.5)


func _wall_clock() -> void:
	var c := Vector2(606, 116)
	Art.disc(self, c, 44, Color("8a5529"), Art.INK, 3)
	Art.disc(self, c, 36, Color("fff8e8"), Art.INK, 2)
	for i in 12:
		var a := TAU * i / 12.0
		Art.line(self, c + Vector2(cos(a), sin(a)) * 30, c + Vector2(cos(a), sin(a)) * 34, Art.INK, 2)
	var hour_a := TAU * (9.15 / 12.0) - PI / 2
	var min_a := TAU * (9.0 / 60.0) - PI / 2
	Art.line(self, c, c + Vector2(cos(hour_a), sin(hour_a)) * 18, Art.INK, 4)
	Art.line(self, c, c + Vector2(cos(min_a), sin(min_a)) * 28, Art.INK, 3)
	Art.disc(self, c, 4, Art.INK, Art.CLEAR, 0)


func _key() -> void:
	var b := Rect2(404, 334, 104, 22)
	Art.box(self, b, Color("5a3a24"), 4, Art.INK, 2)
	Art.line(self, Vector2(418, 330), Vector2(494, 322), Color("c9a25f"), 7)
	Art.line(self, Vector2(418, 330), Vector2(494, 322), Art.INK, 1.5)
	Art.disc(self, Vector2(496, 318), 10, Color("2a2a2a"), Art.INK, 2)
	Art.disc(self, Vector2(420, 332), 6, Color("c9a25f"), Art.INK, 2)


func _telegraph() -> void:
	var base := Rect2(544, 330, 136, 30)
	Art.box(self, base, Color("3a2a20"), 6, Art.INK, 2.5)
	var dome := Rect2(556, 244, 112, 90)
	Art.box(self, dome, Color(0.8, 0.9, 1.0, 0.35), 40, Art.INK, 2.5)
	Art.disc(self, Vector2(590, 300), 16, Color("c9a25f"), Art.INK, 2)
	Art.disc(self, Vector2(632, 292), 12, Color("c9a25f"), Art.INK, 2)
	for i in 8:
		var a := TAU * i / 8.0 + (t * 3.0 if on("board_done") else 0.0)
		Art.line(self, Vector2(590, 300), Vector2(590, 300) + Vector2(cos(a), sin(a)) * 13, Color("8a6a2a"), 2)
	if on("board_done"):
		# tape spilling over the desk edge
		Art.path(self, PackedVector2Array([Vector2(668, 330), Vector2(700, 352), Vector2(712, 380), Vector2(690, 410), Vector2(706, 450)]), Color("fff4dc"), 12)
		for k in 6:
			Art.disc(self, Vector2(686 + k * 3.0, 342 + k * 18.0), 1.5, Art.INK, Art.CLEAR, 0)
		glint(Vector2(676, 244), not clues.has("tape"))


func _wheel() -> void:
	var c := Vector2(748, 318)
	Art.shadow(self, c + Vector2(0, 38), 40, 6)
	Art.disc(self, c, 40, Color("c9a25f"), Art.INK, 3)
	Art.disc(self, c, 28, Color("fff4dc"), Art.INK, 2)
	var spin := t * 0.3 if on("board_done") and not on("wheel_done") else 0.0
	for i in 12:
		var a := TAU * i / 12.0 + spin
		Art.line(self, c + Vector2(cos(a), sin(a)) * 30, c + Vector2(cos(a), sin(a)) * 38, Art.INK, 2)
		Art.disc(self, c + Vector2(cos(a), sin(a)) * 21, 2.5, Color(Art.INK, 0.6), Art.CLEAR, 0)
	Art.disc(self, c, 6, Art.INK, Art.CLEAR, 0)
	if on("board_done") and not on("wheel_done"):
		glint(c + Vector2(34, -36))


func _shelf() -> void:
	var r := Rect2(832, 196, 200, 14)
	Art.box(self, r, Color("6b4526"), 3, Art.INK, 2)
	var cols := [Color("4d8fe8"), Color("5cc46b"), Color("8a6fd6"), Color("ff9f43"), Color("3fb6b2"), Color("c9ced6")]
	var x := 842.0
	for i in 6:
		var w := 20.0 + Art.rnd(i * 5 + 22) * 10.0
		var h := 70.0 + Art.rnd(i * 7 + 3) * 30.0
		Art.box(self, Rect2(x, r.position.y - h, w, h), cols[i], 3, Art.INK, 2)
		x += w + 3
	# the red code book, sticking out
	var book := Rect2(x + 4, r.position.y - 96, 34, 96)
	Art.box(self, book, Color("c0392b"), 4, Art.INK, 2.5)
	Art.box(self, Rect2(book.position.x + 6, book.position.y + 14, 22, 10), Art.GOLD, 2, Art.INK, 1.5)
	glint(book.position + Vector2(30, 0), not on("book_done"))


func _cabinet() -> void:
	var r := Rect2(842, 326, 166, 172)
	Art.shadow(self, Vector2(r.get_center().x, r.end.y + 2), 92, 9)
	Art.box(self, r, Color("8a5a36"), 8, Art.INK, 3)
	var d := Rect2(r.position.x + 14, r.position.y + 70, r.size.x - 28, 40)
	if on("got_cable"):
		Art.box(self, Rect2(d.position.x - 6, d.position.y + 10, d.size.x + 12, 40), Color("6b4526"), 4, Art.INK, 2.5)
		Art.box(self, Rect2(d.position.x, d.position.y + 10, d.size.x, 14), Color("2a1b12"), 3)
	else:
		Art.box(self, d, Color("a8693a"), 5, Art.INK, 2.5)
		Art.box(self, Rect2(d.get_center() - Vector2(16, 4), Vector2(32, 8)), Art.GOLD, 3, Art.INK, 1.5)
		glint(d.end + Vector2(-6, -40))
	Art.box(self, Rect2(r.position.x + 14, r.position.y + 122, r.size.x - 28, 40), Color("a8693a"), 5, Art.INK, 2.5)
	# radio on top
	var radio := Rect2(862, 266, 100, 60)
	Art.box(self, radio, Color("6a3a2a"), 10, Art.INK, 3)
	Art.box(self, Rect2(radio.position.x + 10, radio.position.y + 10, 46, 40), Color("d9c48a"), 6, Art.INK, 2)
	for k in 4:
		Art.line(self, Vector2(radio.position.x + 14, radio.position.y + 18 + k * 8), Vector2(radio.position.x + 52, radio.position.y + 18 + k * 8), Color("8a6a3a"), 2)
	Art.disc(self, Vector2(radio.end.x - 22, radio.position.y + 22), 8, Color("c9a25f"), Art.INK, 2)
	Art.disc(self, Vector2(radio.end.x - 22, radio.position.y + 44), 6, Color("c9a25f"), Art.INK, 2)


func draw_item(ci: CanvasItem, id: String, r: Rect2) -> void:
	if id == "cable":
		var k := r.size.x / 70.0
		var pts := PackedVector2Array()
		for i in 20:
			var a := TAU * i / 12.0
			pts.append(r.get_center() + Vector2(cos(a) * (8 + i * 0.9), sin(a) * (8 + i * 0.9)) * k)
		Art.path(ci, pts, Art.RED, 4 * k)
		Art.box(ci, Rect2(r.position + Vector2(48, 6) * k, Vector2(14, 22) * k), Color("c9a25f"), 3, Art.INK, 2)
		Art.box(ci, Rect2(r.position + Vector2(8, 44) * k, Vector2(14, 22) * k), Color("c9a25f"), 3, Art.INK, 2)


func draw_clue(ci: CanvasItem, id: String, r: Rect2) -> void:
	match id:
		"tape":
			var tape := Rect2(r.position.x + 10, r.position.y + 70, 700, 96)
			Art.box(ci, tape, Color("fff4dc"), 4, Art.INK, 2.5, 4)
			for k in 40:
				Art.disc(ci, Vector2(tape.position.x + 10 + k * 17.5, tape.position.y + 10), 2, Color(Art.INK, 0.25), Art.CLEAR, 0)
			Art.ctext(ci, tape.get_center() + Vector2(0, 6), str(WHEEL.text), 44, Art.INK)
			Art.ctext(ci, Vector2(r.get_center().x, r.position.y + 34), "加急电报", 30, Art.RED.darkened(0.2))
			var note := Rect2(r.position.x + 110, r.position.y + 200, 500, 170)
			Art.box(ci, note, Art.WHITE, 8, Art.INK, 2.5)
			Art.para(ci, note.grow(-20), "密钥：发报那天是几号，密码轮就转几格。\n发报日：本月第二个星期五。", 26, Art.INK, Art.L, true)
		"calendar":
			_calendar(ci, Rect2(r.position + Vector2(150, 0), Vector2(420, 392)), true)
		"decoded":
			var p := Rect2(r.position + Vector2(90, 40), Vector2(540, 300))
			Art.box(ci, p, Color("fff4dc"), 8, Art.INK, 3, 6)
			Art.ctext(ci, Vector2(p.get_center().x, p.position.y + 50), str(WHEEL.text), 30, Color("8a7a9c"))
			Art.arrow(ci, Vector2(p.get_center().x, p.position.y + 82), Vector2(p.get_center().x, p.position.y + 128), Art.INK, 5, 16)
			Art.ctext(ci, Vector2(p.get_center().x, p.position.y + 166), PLAIN, 40, Art.INK)
			Art.ctext(ci, Vector2(p.get_center().x, p.position.y + 236), "密码轮转了 9 格", 24, Color("6b5f7a"))
		"codebook":
			var page := Rect2(r.position + Vector2(150, -6), Vector2(420, 404))
			Art.box(ci, page, Color("fffaf0"), 8, Art.INK, 3, 6)
			var cell := 40.0
			var o := page.position + Vector2(42, 22)
			var sol := str(CODEBOOK.solution)
			var giv := str(CODEBOOK.givens)
			for y in 9:
				Art.ctext(ci, Vector2(o.x - 22, o.y + (y + 0.5) * cell), str(y + 1), 18, Color("8a7a9c"))
				for x in 9:
					var c := o + Vector2((x + 0.5) * cell, (y + 0.5) * cell)
					Art.ctext(ci, c, sol[y * 9 + x], 24, Art.INK if giv[y * 9 + x] != "." else Color("3a6aa8"))
			for k in 10:
				var w := 3.0 if k % 3 == 0 else 1.0
				Art.line(ci, o + Vector2(k * cell, 0), o + Vector2(k * cell, 9 * cell), Art.INK, w)
				Art.line(ci, o + Vector2(0, k * cell), o + Vector2(9 * cell, k * cell), Art.INK, w)
