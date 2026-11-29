extends "res://scripts/room_kit.gd"
## Room 26 - the chess room (chapter five, adults). Layered: puzzles unlock instructions,
## instructions point at squares, squares hold the code.
## Tournament table: swap three pairs of knights on a 3 x 4 board (24 moves) -> clock key.
## Chess clock + key -> strict quiz (204 squares / 14 bishops / 6 knight jumps) -> a note:
## the runaway bishop stood at column = knight jumps (6), row = bishops - 10 (4).
## Trophy cabinet: gem code (every clue row has NO jewel in place) -> the score scroll:
## killer sudoku 6 x 6 -> the solved grid.
## Door plaque: the numbers under king, queen, rook, bishop (rows count from the BOTTOM, as on
## a chessboard) -> 2 3 2 6.

const Knights = preload("res://scripts/puzzles/knights.gd")
const Codebreak = preload("res://scripts/puzzles/codebreak.gd")
const Latin = preload("res://scripts/puzzles/latin.gd")
const Quiz = preload("res://scripts/puzzles/quiz.gd")

const KNIGHTS := {"title": "三对骑士", "min_moves": 24,
	"help": "马走“日”字，只能跳到空格上。让三匹浅色马和三匹深色马交换位置",
	"board": ["....", "....", "...."],
	"start": ["W..B", ".BW.", "BW.."],
	"goal": ["B..W", ".WB.", "WB.."]}
const GEMS := {"title": "奖杯柜的宝石锁", "length": 4, "symbols": 6, "distinct": false, "style": "gems",
	"secret": [2, 1, 2, 3],
	"rows": [[[0, 5, 5, 1], 0, 1], [[3, 4, 3, 1], 0, 2], [[4, 3, 1, 2], 0, 3], [[1, 2, 4, 5], 0, 2]]}
const SCORE := {"n": 6, "box": [3, 2], "killer": true, "title": "棋谱格",
	"help": "每行、每列、每个粗线宫都是 1 到 6。虚线框里的数加起来等于框角的数，而且不能重复",
	"givens": "....................................",
	"solution": "321645564231452316136524245163613452",
	"cages": [{"cells": [21, 22], "op": "+", "target": 7}, {"cells": [3, 4, 5], "op": "+", "target": 15},
		{"cells": [28, 34], "op": "+", "target": 11}, {"cells": [16, 17], "op": "+", "target": 7},
		{"cells": [30, 31], "op": "+", "target": 7}, {"cells": [8, 9, 10, 11], "op": "+", "target": 10},
		{"cells": [23, 29, 35], "op": "+", "target": 9}, {"cells": [32, 33], "op": "+", "target": 7},
		{"cells": [13, 19, 24, 25], "op": "+", "target": 14}, {"cells": [6, 7, 12, 18], "op": "+", "target": 16},
		{"cells": [20, 26, 27], "op": "+", "target": 12}, {"cells": [0, 1, 2], "op": "+", "target": 6},
		{"cells": [14, 15], "op": "+", "target": 5}]}
const QUIZ_PARAMS := {"title": "棋钟的考题", "strict": true,
	"help": "三道题都答对，棋钟才会打开。答错一道就要从头再来",
	"rounds": [
		{"q": "在 8×8 的国际象棋棋盘上，一共能数出多少个正方形？\n（1×1 的、2×2 的……一直到 8×8 的，都算）", "answer": 204},
		{"q": "象只能斜着走，走多远都行。在 8×8 的棋盘上，最多能放几个象，让它们谁也吃不到谁？", "answer": 14},
		{"q": "马走“日”字。一匹马从 8×8 棋盘的左下角出发，最少要跳几步才能到达右上角？", "answer": 6},
	]}
## Statues on the 6 x 6 stone board: [column, row], counted from the bottom-left like a chessboard.
const STATUES := {"king": [4, 5], "queen": [2, 3], "rook": [6, 1]}
const ORDER := ["king", "queen", "rook", "bishop"]
const NAMES := {"king": "国王", "queen": "王后", "rook": "城堡", "bishop": "主教"}
const CODE := [2, 3, 2, 6]


func room_items() -> Dictionary:
	return {"key": {"name": "棋钟钥匙", "desc": "一把小铜钥匙，柄上刻着一个钟面。"}}


func room_clues() -> Dictionary:
	return {"plaque": "门上的铜牌", "board": "大理石棋台", "note": "棋钟里的字条", "score": "解开的棋谱格"}


func intro() -> String:
	return "一间安静的棋室。墨先生在门上留了话：“在这里，每一步都要想清楚再走。”"


func setup() -> void:
	animated = true
	add_spot("rug", Rect2(400, 540, 480, 90))
	add_spot("portrait", Rect2(140, 60, 170, 200))
	add_spot("fireplace", Rect2(540, 96, 200, 130))
	add_spot("clock", Rect2(340, 170, 140, 104))
	add_spot("board", Rect2(456, 240, 348, 270))
	add_spot("table", Rect2(146, 352, 264, 160))
	add_spot("cabinet", Rect2(828, 108, 194, 374))
	add_spot("door", Rect2(1048, 150, 122, 340))
	add_spot("plaque", Rect2(1072, 186, 76, 52))


func on_tap(id: String) -> void:
	match id:
		"rug":
			say("地毯上也织着黑白格子。墨先生真的很爱下棋。")
		"portrait":
			say("画上是墨先生，正对着镜子和自己下棋。下面写着：“最难的对手，是自己。”")
		"fireplace":
			say("壁炉里的火噼啪作响，暖烘烘的。炉台上什么也没有。")
		"plaque":
			show_clue("plaque")
		"board":
			show_clue("board")
		"table":
			if on("table_done"):
				say("棋桌的抽屉开着，里面空了。")
			else:
				open_puzzle("res://scripts/puzzles/knights.gd", KNIGHTS, func() -> void:
					turn_on("table_done")
					sfx("open")
					give("key")
					say("最后一匹马落定，棋桌的小抽屉弹了出来，里面有一把【棋钟钥匙】。", "happy"))
		"clock":
			if on("clock_done"):
				show_clue("note")
			elif not on("clock_open"):
				say("一台老棋钟，两个钟面都停了。背面有个小锁孔。", "think")
			else:
				open_puzzle("res://scripts/puzzles/quiz.gd", QUIZ_PARAMS, func() -> void:
					turn_on("clock_done")
					sfx("bell")
					say("叮！棋钟的小门打开了，掉出一张字条。", "wow")
					show_clue("note"))
		"cabinet":
			if on("score_done"):
				show_clue("score")
			elif on("cabinet_open"):
				open_puzzle("res://scripts/puzzles/latin.gd", SCORE, func() -> void:
					turn_on("score_done")
					sfx("page")
					say("棋谱格填满了！每个数都找到了自己的位置。", "happy")
					show_clue("score"))
			else:
				open_puzzle("res://scripts/puzzles/codebreak.gd", GEMS, func() -> void:
					turn_on("cabinet_open")
					sfx("open")
					say("奖杯柜的玻璃门打开了，奖杯后面藏着一卷“棋谱格”。点一下奖杯柜看看。", "happy"))
		"door":
			if on("door_open"):
				return
			if not clues.has("plaque"):
				say("门上有一把四位密码锁，锁上方钉着一块铜牌。", "think")
			lock(CODE, "棋室的门", _open_door, "四个转轮，没有任何标记")


func _open_door() -> void:
	turn_on("door_open")
	sfx("unlock")
	say("咔嗒。门开了——将军！", "happy")
	escape()


func on_use(item: String, id: String) -> bool:
	if item == "key" and id == "clock":
		drop("key")
		turn_on("clock_open")
		sfx("use")
		say("钥匙一转，棋钟“嘀嗒”走了起来，钟面上跳出一道道考题。点棋钟开始答题吧。", "happy")
		return true
	return false


func hints() -> Array:
	return [
		{"done": clues.has("plaque"), "spot": "plaque", "tips": ["门上钉着一块铜牌，先读一读。"]},
		{"done": clues.has("board"), "spot": "board", "tips": ["中间的大理石棋台上站着几尊雕像。点开看看它们站在哪里。"]},
		{"done": on("table_done"), "spot": "table", "puzzle": "knights", "auto": true, "tips": [
			"左边棋桌上的三对骑士要交换位置。马在这块小棋盘上的路线很少，先找出哪些格子之间能跳来跳去。",
			"把十二个格子按“马步”连起来，会发现它们连成几条弯弯的路。马在路上排着队，谁也越不过谁，只能借岔路口错开。",
			"最少 24 步。实在想不出，再点一次灯泡让咕咕演示。"]},
		{"done": on("clock_open"), "spot": "clock", "tips": ["棋钟背面有锁孔：先点右边格子里的钥匙，再点棋钟。"]},
		{"done": on("clock_done"), "spot": "clock", "puzzle": "quiz", "auto": true, "tips": [
			"第一题：别忘了大正方形。1×1 的有 64 个，2×2 的有 49 个……一直加到 8×8 的 1 个。",
			"第二题：同一条斜线上只能有一个象，再想想最长的两条斜线。第三题：可以在纸上画一画，马每跳一步最多前进多少？",
			"答案依次是 204、14、6。"]},
		{"done": on("cabinet_open"), "spot": "cabinet", "puzzle": "codebreak", "auto": true, "tips": [
			"奖杯柜的四行线索里，实心灯一个都没有：每一颗宝石都不在它原来的位置上。先用这一点排除。",
			"第三行亮了 3 个空心灯：它的四颗宝石里，有三颗的颜色在密码里，只是位置都不对。再拿它和第一、二、四行比较，想想哪种颜色可能出现两次。",
			"答案：黄、橙、黄、绿（第三种、第二种、第三种、第四种颜色）。"]},
		{"done": on("score_done"), "spot": "cabinet", "puzzle": "latin", "auto": true, "tips": [
			"奖杯柜里的棋谱格是杀手数独。先看小框：两格加起来 5 的只能是 1+4 或 2+3；三格加起来 6 的只能是 1、2、3。",
			"第一行左边三格是 1、2、3，右边三格加起来 15，就是 4、5、6。再看四格加起来 10 的框，只能是 1、2、3、4。",
			"答案（从上到下每一行）：321645、564231、452316、136524、245163、613452。"]},
		{"done": on("door_open"), "spot": "door", "puzzle": "code_lock", "auto": true, "tips": [
			"铜牌说：密码是国王、王后、城堡、主教脚下的数。棋台上少了主教，字条告诉你它原来站在哪。",
			"字条上说：列号是马跳的步数 6，行号是 14 − 10 = 4。注意棋台的行号是从下往上数的，和棋盘一样。",
			"国王在第 4 列第 5 行，是 2；王后在第 2 列第 3 行，是 3；城堡在第 6 列第 1 行，是 2；主教在第 6 列第 4 行，是 6。密码 2326。"]},
	]


func walkthrough() -> Array:
	return [
		["tap", "plaque"], ["tap", "board"], ["tap", "table"], ["solve"], ["use", "key", "clock"],
		["tap", "clock"], ["solve"], ["tap", "cabinet"], ["solve"], ["tap", "cabinet"], ["solve"],
		["tap", "door"], ["solve"],
	]


## The quiz answers, the bishop's square and the door code all follow from the data.
static func selftest() -> Array:
	var errors: Array = []
	var answers: Array = []
	var squares := 0
	for k in range(1, 9):
		squares += (9 - k) * (9 - k)
	answers.append(squares)
	answers.append(max_bishops(8))
	answers.append(knight_distance(8, Vector2i(0, 7), Vector2i(7, 0)))
	var want: Array = QUIZ_PARAMS.rounds.map(func(r: Dictionary) -> int: return int(r.answer))
	if answers != want:
		errors.append("room26: the quiz answers should be %s, not %s" % [str(answers), str(want)])
	var where := STATUES.duplicate()
	where["bishop"] = [answers[2], answers[1] - 10]
	var code: Array = []
	for who in ORDER:
		code.append(int(str(SCORE.solution)[cell_of(where[who])]))
	if code != CODE:
		errors.append("room26: the statues stand on %s, the door code is %s" % [str(code), str(CODE)])
	# counting rows from the top instead must give another code
	var wrong: Array = []
	for who in ORDER:
		var cr: Array = where[who]
		wrong.append(int(str(SCORE.solution)[(int(cr[1]) - 1) * 6 + int(cr[0]) - 1]))
	if wrong == CODE:
		errors.append("room26: counting rows from the top gives the same code")
	for line in Knights.check_params(KNIGHTS):
		errors.append("room26 knights: " + line)
	for line in Codebreak.check_params(GEMS):
		errors.append("room26 gems: " + line)
	for line in Latin.check_params(SCORE):
		errors.append("room26 score: " + line)
	for line in Quiz.check_params(QUIZ_PARAMS):
		errors.append("room26 quiz: " + line)
	return errors


## Index into the 6 x 6 grid string of [column, row] counted from the bottom-left (1-based).
static func cell_of(cr: Array) -> int:
	return (6 - int(cr[1])) * 6 + int(cr[0]) - 1


static func knight_distance(n: int, a: Vector2i, b: Vector2i) -> int:
	var dist := {a: 0}
	var queue: Array = [a]
	while not queue.is_empty():
		var p: Vector2i = queue.pop_front()
		if p == b:
			return dist[p]
		for d in [Vector2i(1, 2), Vector2i(2, 1), Vector2i(-1, 2), Vector2i(-2, 1), Vector2i(1, -2), Vector2i(2, -1), Vector2i(-1, -2), Vector2i(-2, -1)]:
			var q: Vector2i = p + d
			if q.x >= 0 and q.y >= 0 and q.x < n and q.y < n and not dist.has(q):
				dist[q] = dist[p] + 1
				queue.append(q)
	return -1


## Most non-attacking bishops on an n x n board: a square joins one "/" and one "\" diagonal,
## no two bishops may share a diagonal, so it is a maximum bipartite matching.
static func max_bishops(n: int) -> int:
	var match_of := {}
	var count := 0
	for d1 in 2 * n - 1:
		var seen := {}
		if _augment(n, d1, seen, match_of):
			count += 1
	return count


static func _augment(n: int, d1: int, seen: Dictionary, match_of: Dictionary) -> bool:
	for x in n:
		var y := d1 - x
		if y < 0 or y >= n:
			continue
		var d2 := x - y + n - 1
		if seen.has(d2):
			continue
		seen[d2] = true
		if not match_of.has(d2) or _augment(n, int(match_of[d2]), seen, match_of):
			match_of[d2] = d1
			return true
	return false


# --------------------------------------------------------------------- drawing

func draw_room() -> void:
	backdrop("wood", Color("4a3226"), "tiles", Color("cdbb96"), 480, 26)
	Art.grad(self, Rect2(-640, 0, 2560, 120), Color(0, 0, 0, 0.3), Color(0, 0, 0, 0))
	_portrait(self, Rect2(150, 70, 150, 180))
	_fireplace()
	_shelf_clock()
	_rug()
	_stone_board()
	_table()
	_cabinet()
	Props.door(self, Rect2(1062, 162, 98, 318), on("door_open"), Color("6b3a2a"), "wood")
	if not on("door_open"):
		Art.box(self, Rect2(1076, 190, 70, 42), Color("d9a441"), 4, Art.INK, 2.5)
		for k in 3:
			Art.line(self, Vector2(1084, 200 + k * 10), Vector2(1138 - k * 8, 200 + k * 10), Color("8a6a2a"), 2)
		glint(Vector2(1148, 188), not clues.has("plaque"))


func _portrait(ci: CanvasItem, r: Rect2) -> void:
	Props.frame(ci, r, Color("b08a3a"), func(c: CanvasItem, inner: Rect2) -> void:
		Art.grad(c, inner, Color("5a4a6a"), Color("3a2e48"))
		var mid := inner.get_center().x
		c.draw_line(Vector2(mid, inner.position.y + 10), Vector2(mid, inner.end.y - 10), Color(1, 1, 1, 0.5), 2.0)
		for side in [-1, 1]:
			var hx: float = mid + side * 34
			Art.disc(c, Vector2(hx, inner.position.y + 52), 14, Color("ffd9b0"), Art.INK, 2)
			Art.box(c, Rect2(hx - 14, inner.position.y + 26, 28, 12), Art.INK, 3)
			Art.box(c, Rect2(hx - 20, inner.position.y + 68, 40, 50), Color("2a2340"), 8, Art.INK, 2)
		Art.box(c, Rect2(mid - 30, inner.end.y - 34, 60, 16), Color("d8c9a8"), 2, Art.INK, 2)
		for i in 4:
			c.draw_rect(Rect2(mid - 30 + i * 15, inner.end.y - 34, 7.5, 8), Art.INK))


func _fireplace() -> void:
	var r := Rect2(550, 104, 180, 120)
	Art.box(self, Rect2(r.position.x - 14, r.position.y - 14, r.size.x + 28, 20), Color("8a7a6a"), 4, Art.INK, 3)
	Art.box(self, r, Color("6a5a4e"), 6, Art.INK, 3)
	Art.box(self, Rect2(r.position.x + 30, r.position.y + 26, r.size.x - 60, r.size.y - 26), Color("1a120e"), 30, Art.INK, 2)
	var flick := sin(t * 8.0) * 4.0
	Art.glow(self, Vector2(640, 196), 70, Color(1, 0.6, 0.2, 0.5))
	Art.tri(self, Vector2(608, 222), Vector2(672, 222), Vector2(640 + flick, 160), Art.ORANGE, Art.CLEAR, 0)
	Art.tri(self, Vector2(620, 222), Vector2(660, 222), Vector2(640 - flick, 182), Art.GOLD, Art.CLEAR, 0)


func _shelf_clock() -> void:
	Art.box(self, Rect2(330, 256, 160, 14), Color("8a5a3a"), 3, Art.INK, 2.5)
	var r := Rect2(352, 190, 116, 66)
	Art.box(self, r, Color("6b3a2a"), 8, Art.INK, 3)
	for i in 2:
		var c := r.position + Vector2(30 + i * 56, 32)
		Art.disc(self, c, 22, Art.CREAM, Art.INK, 2.5)
		var a := -PI / 2 + (t * 0.8 if on("clock_open") and not on("clock_done") and i == 0 else (0.6 + i * 1.7))
		Art.line(self, c, c + Vector2(cos(a), sin(a)) * 16, Art.INK, 2.5)
		Art.box(self, Rect2(c.x - 8, r.position.y - 10, 16, 10), Art.RED if i == 0 else Color("c9ced6"), 3, Art.INK, 2)
	if not on("clock_open"):
		Art.disc(self, r.get_center() + Vector2(0, 26), 4, Art.INK, Art.CLEAR, 0)


func _rug() -> void:
	var r := Rect2(420, 556, 440, 64)
	Art.box(self, r, Color("7a2a3a"), 6, Art.INK, 3)
	for i in 11:
		for j in 2:
			if (i + j) % 2 == 0:
				draw_rect(Rect2(r.position.x + 10 + i * 38.2, r.position.y + 8 + j * 24, 38, 24), Color("e8d8b0"))


## The 6 x 6 marble board in perspective, with the statues standing on it.
func _board_point(col: float, row: float) -> Vector2:
	# col, row in board units (0..6 from the left, 0..6 from the FRONT edge)
	var front_y := 470.0
	var back_y := 336.0
	var y := lerpf(front_y, back_y, row / 6.0)
	var half := lerpf(170.0, 120.0, row / 6.0)
	return Vector2(630 - half + col / 6.0 * half * 2.0, y)


func _stone_board() -> void:
	Art.shadow(self, Vector2(630, 508), 190, 14)
	Art.box(self, Rect2(452, 470, 356, 36), Color("bdb4a6"), 4, Art.INK, 3)
	var quad := PackedVector2Array([_board_point(0, 0), _board_point(6, 0), _board_point(6, 6), _board_point(0, 6)])
	Art.poly(self, quad, Color("e8e2d6"), Art.INK, 3)
	for row in 6:
		for col in 6:
			if (row + col) % 2 == 0:
				draw_colored_polygon(PackedVector2Array([_board_point(col, row), _board_point(col + 1, row), _board_point(col + 1, row + 1), _board_point(col, row + 1)]), Color("6a6058"))
	Art.path(self, PackedVector2Array([_board_point(0, 0), _board_point(6, 0), _board_point(6, 6), _board_point(0, 6), _board_point(0, 0)]), Art.INK, 3)
	# statues from back to front
	var order := STATUES.keys()
	order.sort_custom(func(a: String, b: String) -> bool: return int(STATUES[a][1]) > int(STATUES[b][1]))
	for who: String in order:
		var cr: Array = STATUES[who]
		var p := _board_point(float(cr[0]) - 0.5, float(cr[1]) - 0.5)
		var s := lerpf(1.0, 0.75, (float(cr[1]) - 0.5) / 6.0)
		draw_piece(self, who, p, s)
	glint(_board_point(6, 6) + Vector2(10, -10), not clues.has("board"))


func _table() -> void:
	Props.table(self, Rect2(160, 410, 240, 96), Color("7a4a2a"))
	Art.box(self, Rect2(214, 436, 132, 26), Color("6b3a22"), 4, Art.INK, 2.5)
	Art.disc(self, Vector2(280, 449), 5, Art.GOLD, Art.INK, 2)
	if on("table_done"):
		Art.box(self, Rect2(220, 460, 120, 18), Color("2a1b12"), 3, Art.INK, 2)
	# the little 3 x 4 board on top
	var b := Rect2(220, 372, 120, 40)
	for i in 12:
		var cx := i % 4
		var cy := i / 4
		var pts := PackedVector2Array([Vector2(b.position.x + 8 + cx * 26 - cy * 4, b.position.y + cy * 12),
			Vector2(b.position.x + 34 + cx * 26 - cy * 4, b.position.y + cy * 12),
			Vector2(b.position.x + 30 + cx * 26 - (cy + 1) * 4, b.position.y + (cy + 1) * 12),
			Vector2(b.position.x + 4 + cx * 26 - (cy + 1) * 4, b.position.y + (cy + 1) * 12)])
		draw_colored_polygon(pts, Color("e8d8b0") if (cx + cy) % 2 == 0 else Color("6a4a2a"))
	var start: Array = KNIGHTS.goal if on("table_done") else KNIGHTS.start
	for y in 3:
		for x in 4:
			var ch: String = str(start[y])[x]
			if ch == "W" or ch == "B":
				var p := Vector2(b.position.x + 19 + x * 26 - y * 4, b.position.y + 2 + y * 12)
				Knights.draw_knight(self, p, 0.22, ch == "W")
	glint(Vector2(352, 368), not on("table_done"))


func _cabinet() -> void:
	var r := Rect2(840, 120, 170, 356)
	Art.shadow(self, Vector2(r.get_center().x, r.end.y + 2), 100, 12)
	Art.box(self, r, Color("5a3422"), 10, Art.INK, 3)
	var glass := r.grow(-14)
	glass.size.y -= 60
	Art.box(self, glass, Color(0.75, 0.85, 0.95, 0.35) if not on("cabinet_open") else Color("3a2418"), 6, Art.INK, 2)
	# trophies
	for i in 2:
		var c := glass.position + Vector2(38 + i * 66, 70)
		Art.poly(self, PackedVector2Array([c + Vector2(-20, -24), c + Vector2(20, -24), c + Vector2(12, 4), c + Vector2(-12, 4)]), Art.GOLD, Art.INK, 2)
		Art.box(self, Rect2(c + Vector2(-5, 4), Vector2(10, 14)), Art.GOLD, 2, Art.INK, 2)
		Art.box(self, Rect2(c + Vector2(-14, 18), Vector2(28, 8)), Color("8a6a2a"), 2, Art.INK, 2)
	draw_piece(self, "knight", glass.position + Vector2(71, 200), 0.8)
	if not on("score_done"):
		Art.box(self, Rect2(glass.position.x + 30, glass.position.y + 226, 86, 22), Color("f6efe0"), 8, Art.INK, 2)
		Art.box(self, Rect2(glass.position.x + 24, glass.position.y + 224, 12, 26), Color("b08a3a"), 4, Art.INK, 2)
		Art.box(self, Rect2(glass.position.x + 110, glass.position.y + 224, 12, 26), Color("b08a3a"), 4, Art.INK, 2)
	if not on("cabinet_open"):
		Art.line(self, glass.position + Vector2(16, 20), glass.position + Vector2(50, -0), Color(1, 1, 1, 0.5), 3)
	# the gem lock below the glass
	var lk := Rect2(r.position.x + 20, r.end.y - 62, r.size.x - 40, 44)
	Art.box(self, lk, Color("3a2a22"), 6, Art.INK, 2)
	for i in 4:
		var col: Color = Codebreak.GEM_COLORS[int(GEMS.secret[i])] if on("cabinet_open") else Color("6a6070")
		Art.disc(self, lk.position + Vector2(18 + i * 29, 22), 9, col, Art.INK, 2)
	glint(Vector2(r.end.x - 8, r.position.y + 8), not on("score_done"))


## Original chess-piece statues, s = 1 is about 90 px tall, p = the middle of the base.
static func draw_piece(ci: CanvasItem, who: String, p: Vector2, s := 1.0, col := Color("d8d0c0")) -> void:
	var dark := col.darkened(0.25)
	Art.oval(ci, p, 24 * s, 7 * s, dark, Art.INK, 2)
	Art.box(ci, Rect2(p + Vector2(-20, -14) * s, Vector2(40, 12) * s), col, 4 * s, Art.INK, 2)
	match who:
		"king":
			Art.poly(ci, PackedVector2Array([p + Vector2(-13, -14) * s, p + Vector2(-9, -62) * s, p + Vector2(9, -62) * s, p + Vector2(13, -14) * s]), col, Art.INK, 2)
			Art.box(ci, Rect2(p + Vector2(-16, -70) * s, Vector2(32, 10) * s), col, 3 * s, Art.INK, 2)
			Art.poly(ci, PackedVector2Array([p + Vector2(-14, -70) * s, p + Vector2(-12, -82) * s, p + Vector2(-5, -76) * s,
				p + Vector2(0, -86) * s, p + Vector2(5, -76) * s, p + Vector2(12, -82) * s, p + Vector2(14, -70) * s]), Art.GOLD, Art.INK, 2)
			Art.disc(ci, p + Vector2(0, -92) * s, 5 * s, Art.GOLD, Art.INK, 2)
		"queen":
			Art.poly(ci, PackedVector2Array([p + Vector2(-13, -14) * s, p + Vector2(-9, -60) * s, p + Vector2(9, -60) * s, p + Vector2(13, -14) * s]), col, Art.INK, 2)
			Art.poly(ci, PackedVector2Array([p + Vector2(-16, -60) * s, p + Vector2(-14, -80) * s, p + Vector2(-7, -68) * s, p + Vector2(0, -84) * s,
				p + Vector2(7, -68) * s, p + Vector2(14, -80) * s, p + Vector2(16, -60) * s]), Art.GOLD, Art.INK, 2)
		"rook":
			Art.box(ci, Rect2(p + Vector2(-14, -56) * s, Vector2(28, 44) * s), col, 3 * s, Art.INK, 2)
			for k in 3:
				Art.box(ci, Rect2(p + Vector2(-16 + k * 12, -68) * s, Vector2(8, 14) * s), col, 2 * s, Art.INK, 2)
		"bishop":
			Art.poly(ci, PackedVector2Array([p + Vector2(-12, -14) * s, p + Vector2(-8, -44) * s, p + Vector2(8, -44) * s, p + Vector2(12, -14) * s]), col, Art.INK, 2)
			Art.oval(ci, p + Vector2(0, -60) * s, 12 * s, 18 * s, col, Art.INK, 2)
			Art.line(ci, p + Vector2(-4, -68) * s, p + Vector2(5, -56) * s, Art.INK, 2)
			Art.disc(ci, p + Vector2(0, -80) * s, 4 * s, col, Art.INK, 2)
		"knight":
			Art.poly(ci, PackedVector2Array([p + Vector2(-12, -14) * s, p + Vector2(-10, -40) * s, p + Vector2(-16, -52) * s,
				p + Vector2(-2, -72) * s, p + Vector2(16, -62) * s, p + Vector2(20, -48) * s, p + Vector2(6, -48) * s,
				p + Vector2(12, -14) * s]), col, Art.INK, 2)
			Art.disc(ci, p + Vector2(2, -60) * s, 2.5 * s, Art.INK, Art.CLEAR, 0)


func draw_item(ci: CanvasItem, id: String, r: Rect2) -> void:
	var k := r.size.x / 70.0
	if id == "key":
		ci.draw_set_transform(r.get_center(), -0.6, Vector2.ONE)
		Art.key(ci, Vector2(4, 0) * k, 0.85 * k, Color("d9a441"))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Top-down 6 x 6 board with row numbers on the left (from the bottom) and columns below.
func _flat_board(ci: CanvasItem, g: Rect2, digits := "") -> void:
	var cell := g.size.x / 6.0
	for row in 6:
		for col in 6:
			var cr := Rect2(g.position + Vector2(col * cell, row * cell), Vector2(cell, cell))
			if digits == "":
				ci.draw_rect(cr, Color("e8e2d6") if (row + col) % 2 == 1 else Color("8a8078"))
			else:
				Art.box(ci, cr.grow(-1.5), Art.WHITE, 4, Color("9a8aa8"), 1.5)
				Art.ctext(ci, cr.get_center(), digits[row * 6 + col], int(cell * 0.55), Art.INK)
		Art.ctext(ci, Vector2(g.position.x - 22, g.position.y + (row + 0.5) * cell), str(6 - row), 22, Art.RED.darkened(0.2))
	for col in 6:
		Art.ctext(ci, Vector2(g.position.x + (col + 0.5) * cell, g.end.y + 18), str(col + 1), 22, Art.RED.darkened(0.2))
	ci.draw_rect(g, Art.INK, false, 3.0)
	Art.text(ci, Vector2(g.position.x - 34, g.position.y - 22), "行", 20, Color("7a6a8c"))
	Art.text(ci, Vector2(g.end.x + 8, g.end.y + 18), "列", 20, Color("7a6a8c"))


func draw_clue(ci: CanvasItem, id: String, r: Rect2) -> void:
	match id:
		"plaque":
			var p := Rect2(r.position + Vector2(80, 60), Vector2(560, 270))
			Art.box(ci, p, Color("d9a441"), 14, Art.INK, 4, 8)
			Art.box(ci, p.grow(-14), Color(0, 0, 0, 0), 10, Color("8a6a2a"), 3)
			Art.para(ci, Rect2(p.position + Vector2(40, 40), Vector2(480, 190)),
				"四尊雕像脚下的数，\n按国王、王后、城堡、主教的顺序排好，\n就是这扇门的密码。", 30, Art.INK, Art.C, true)
		"board":
			var g := Rect2(r.position + Vector2(70, 40), Vector2(300, 300))
			_flat_board(ci, g)
			var cell := g.size.x / 6.0
			for who: String in STATUES:
				var cr: Array = STATUES[who]
				var c := g.position + Vector2((float(cr[0]) - 0.5) * cell, (6.0 - float(cr[1]) + 0.5) * cell)
				draw_piece(ci, who, c + Vector2(0, cell * 0.36), 0.5, Color("f4ead0"))
			var lx := g.end.x + 70
			Art.text(ci, Vector2(lx, g.position.y + 10), "棋台上的雕像：", 26)
			var row := 0
			for who in ORDER:
				var y := g.position.y + 66 + row * 64
				draw_piece(ci, who, Vector2(lx + 24, y + 26), 0.45, Color("f4ead0"))
				var txt: String = NAMES[who]
				if who == "bishop":
					txt += "  —— 不见了！"
				Art.text(ci, Vector2(lx + 62, y), txt, 26, Art.RED.darkened(0.15) if who == "bishop" else Art.INK)
				row += 1
		"note":
			var p2 := Rect2(r.position + Vector2(70, 10), Vector2(580, 380))
			Art.box(ci, p2, Color("fffaf0"), 8, Art.INK, 3, 6)
			Art.text(ci, p2.position + Vector2(36, 40), "主教溜走了！", 32)
			Art.para(ci, Rect2(p2.position + Vector2(36, 80), Vector2(510, 240)),
				"它原来站的格子：\n列号 = 马从 8×8 棋盘的左下角跳到右上角，最少要跳的步数；\n行号 = 8×8 棋盘上最多能放的、互不相吃的象的个数，再减去 10。", 26, Art.INK)
			Art.text(ci, p2.position + Vector2(400, 344), "——墨", 26, Color("7a6a8c"))
		"score":
			var g2 := Rect2(r.position + Vector2(210, 30), Vector2(300, 300))
			_flat_board(ci, g2, str(SCORE.solution))
			Art.text(ci, Vector2(r.position.x + 10, r.position.y + 60), "棋谱格", 30)
			Art.para(ci, Rect2(r.position.x + 10, r.position.y + 110, 140, 200), "和棋台一样，行号从下往上数。", 22, Color("6b5f7a"))
