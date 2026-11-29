extends "res://scripts/puzzle_base.gd"
## Who is where? A logic-grid ("zebra") deduction: some things stand in a row of places,
## and a list of clues pins down exactly one arrangement.
## The table has one column per place and one row per category; tapping a cell cycles
## through that category's values. Tapping a clue strikes it through (a memo for the player).
## params:
##   positions  column labels from left to right, 2-5 of them, e.g. ["1号座", "2号座", "3号座"]
##   cats       [{"name": "名字", "values": ["阿明", "小雨", ...]}, ...] 1-4 categories, each with
##              one value per position; every value name must be unique across all categories
##   clues      [{"text": the sentence shown, "type": ..., "a": value, "b": value or place, "k": n}]
##              types (places count from 0 on the left):
##                at        a is at place b (b = index)        not_at    a is not at place b
##                same      a and b are in the same column      not_same  ...in different columns
##                left      a is immediately left of b          before    a is somewhere left of b
##                next      a and b are side by side            not_next  ...not side by side
##                ends      a is at the far left or far right   gap       a is exactly k places right of b
##   solution   one array per category: the value at each place, e.g. [["小雨", "阿明", ...], ...]
##   title, help
## actions: ["cell", row, column] cycles a cell, ["clue", i] strikes a clue, "check"

const UNKNOWN := "?"

var positions: Array = []
var cats: Array = []
var clues: Array = []
var solution: Array = []
var table: Array = []                # [category][place] = index into values, -1 = unknown
var struck: Array = []
var _misses := 0
var _cell := Vector2(92, 64)
var _label_w := 96.0
var _clue_size := 22


func setup() -> void:
	positions = params.get("positions", ["1", "2", "3"])
	cats = params.get("cats", [])
	clues = params.get("clues", [])
	solution = params.get("solution", [])
	title = params.get("title", "谁在哪里？")
	help = params.get("help", "读线索，把表格填好。点格子换内容，点线索可以划掉它")
	size_px = Vector2(1040, 566)
	can_reset = true
	_cell = Vector2(minf(110.0, 460.0 / maxi(1, positions.size())), minf(70.0, 300.0 / maxi(1, cats.size())))
	reset()


func reset() -> void:
	table.clear()
	for c in cats:
		var row: Array = []
		row.resize(positions.size())
		row.fill(-1)
		table.append(row)
	struck.clear()
	struck.resize(clues.size())
	struck.fill(false)


func auto_steps() -> Array:
	var steps: Array = []
	for r in cats.size():
		var values: Array = cats[r].values
		for c in positions.size():
			var target: int = values.find(solution[r][c])
			for k in target + 1:
				steps.append(["cell", r, c])
	steps.append("check")
	return steps


func act(action: Variant) -> void:
	if action is Array and action[0] == "cell":
		var r := int(action[1])
		var c := int(action[2])
		var count: int = cats[r].values.size()
		var v := int(table[r][c]) + 1
		table[r][c] = v if v < count else -1
		Audio.sfx("tap", 1.0 + 0.05 * v)
	elif action is Array and action[0] == "clue":
		var i := int(action[1])
		struck[i] = not struck[i]
		Audio.sfx("page")
	elif action == "check":
		for row: Array in table:
			if row.has(-1):
				say("还有问号没填完呢。填满了再检查吧！", "think")
				return
		var right := true
		for r in cats.size():
			for c in positions.size():
				if cats[r].values[int(table[r][c])] != solution[r][c]:
					right = false
		if right:
			Audio.sfx("unlock")
			finish()
			return
		_misses += 1
		var dup := false
		for row: Array in table:
			var seen := {}
			for v in row:
				if seen.has(v):
					dup = true
				seen[v] = true
		if dup:
			wrong("同一行里有两个格子填了一样的内容，每样东西只能出现一次哦。")
		else:
			wrong(["还不对。拿每一条线索对照一下你的表格。", "有的格子不对。先找最确定的线索，从它开始推。", "别急！试试“假设”：如果某样东西在这里，会和哪条线索矛盾？"][_misses % 3])


# ----------------------------------------------------------------------- drawing

func paint(ci: Control) -> void:
	var origin := Vector2(24, 116)
	var cols := positions.size()
	var head_h := 44.0
	var tw := _label_w + cols * _cell.x
	var th := head_h + cats.size() * _cell.y
	Art.box(ci, Rect2(origin, Vector2(tw, th)).grow(4), Art.INK, 12)
	Art.box(ci, Rect2(origin, Vector2(tw, th)), Art.WHITE, 10)
	# header: the places
	for c in cols:
		var hr := Rect2(origin + Vector2(_label_w + c * _cell.x, 0), Vector2(_cell.x, head_h))
		ci.draw_rect(hr.grow(-1), Color("ffe9a0"))
		Art.ctext(ci, hr.get_center(), str(positions[c]), _font_fit(str(positions[c]), _cell.x - 8, 22), Art.INK)
	for r in cats.size():
		var y := origin.y + head_h + r * _cell.y
		var lr := Rect2(Vector2(origin.x, y), Vector2(_label_w, _cell.y))
		ci.draw_rect(lr.grow(-1), Color("f1e6cf"))
		Art.ctext(ci, lr.get_center(), str(cats[r].name), _font_fit(str(cats[r].name), _label_w - 8, 22), Color("6b5f7a"))
		var seen := {}
		for c in cols:
			var v := int(table[r][c])
			if v >= 0:
				seen[v] = int(seen.get(v, 0)) + 1
		for c in cols:
			var cr := Rect2(Vector2(origin.x + _label_w + c * _cell.x, y), _cell)
			var v2 := int(table[r][c])
			if v2 < 0:
				Art.ctext(ci, cr.get_center(), UNKNOWN, 28, Color("c8bfae"))
			else:
				var name := str(cats[r].values[v2])
				Art.ctext(ci, cr.get_center(), name, _font_fit(name, _cell.x - 8, 22), Art.RED if int(seen[v2]) > 1 else Color("2f62c0"))
			zone(cr, ["cell", r, c])
	# grid lines
	for c in cols + 1:
		var x := origin.x + _label_w + c * _cell.x
		Art.line(ci, Vector2(x, origin.y), Vector2(x, origin.y + th), Color("b8ad9a"), 2)
	for r in cats.size() + 1:
		var y2 := origin.y + head_h + r * _cell.y
		Art.line(ci, Vector2(origin.x, y2), Vector2(origin.x + tw, y2), Color("b8ad9a"), 2)
	button(ci, Rect2(origin.x + tw * 0.5 - 100, minf(origin.y + th + 24, 482), 200, 62), "检查", "check", Art.GREEN, 30)
	_paint_clues(ci, Rect2(origin.x + tw + 22, 112, size_px.x - origin.x - tw - 22 - 20, 440))


func _paint_clues(ci: Control, panel: Rect2) -> void:
	Art.box(ci, panel, Color("fffaf0"), 16, Art.INK, 3)
	Art.text(ci, panel.position + Vector2(16, 24), "线索", 24, Art.RED.darkened(0.2))
	var area := Rect2(panel.position + Vector2(12, 44), panel.size - Vector2(24, 52))
	# the largest font that fits every clue
	var fs := 22
	while fs > 16 and _clues_height(area.size.x - 30, fs) > area.size.y:
		fs -= 1
	var y := area.position.y
	for i in clues.size():
		var text := str(clues[i].text)
		var h := Art.para_height(text, area.size.x - 30, fs) + 6
		var col := Color("b0a898") if struck[i] else Art.INK
		Art.text(ci, Vector2(area.position.x, y + Art.line_height(fs) * 0.5), "%d" % (i + 1), fs - 2, Color("9a8aa8"))
		Art.para(ci, Rect2(area.position.x + 28, y, area.size.x - 30, h), text, fs, col)
		if struck[i]:
			var lines := Art.wrap_text(text, area.size.x - 30, fs)
			for k in lines.size():
				var ly := y + Art.line_height(fs) * (k + 0.55)
				Art.line(ci, Vector2(area.position.x + 26, ly), Vector2(area.position.x + 30 + Art.text_width(lines[k], fs), ly), Color(Art.RED, 0.6), 2.5)
		zone(Rect2(area.position.x - 4, y - 2, area.size.x + 8, maxf(h, 44.0)), ["clue", i])
		y += maxf(h, minf(44.0, area.size.y / maxf(1.0, clues.size())))


func _clues_height(width: float, fs: int) -> float:
	var total := 0.0
	for c: Dictionary in clues:
		total += Art.para_height(str(c.text), width, fs) + 6
	return total


func _font_fit(s: String, width: float, start: int) -> int:
	var fs := start
	while fs > 14 and Art.text_width(s, fs) > width:
		fs -= 1
	return fs


# ------------------------------------------------------------- rules and solver

const TYPES := ["at", "not_at", "same", "not_same", "left", "before", "next", "not_next", "ends", "gap"]


static func _refs(cl: Dictionary) -> Array:
	var out: Array = [str(cl.a)]
	if cl.has("b") and typeof(cl.b) == TYPE_STRING:
		out.append(str(cl.b))
	return out


## Does the clue hold for the places in pos (value name -> place)?
static func holds(cl: Dictionary, pos: Dictionary, count: int) -> bool:
	var a := int(pos[str(cl.a)])
	var b := -1
	if cl.has("b"):
		b = int(pos[str(cl.b)]) if typeof(cl.b) == TYPE_STRING else int(cl.b)
	match str(cl.type):
		"at", "same":
			return a == b
		"not_at", "not_same":
			return a != b
		"left":
			return a == b - 1
		"before":
			return a < b
		"next":
			return absi(a - b) == 1
		"not_next":
			return absi(a - b) != 1
		"ends":
			return a == 0 or a == count - 1
		"gap":
			return a == b + int(cl.get("k", 1))
	return false


static func _search(order: Array, cat_of: Dictionary, by_val: Dictionary, count: int, k: int,
		pos: Dictionary, used: Array, limit: int, found: Array) -> void:
	if k == order.size():
		found.append(pos.duplicate())
		return
	var v: String = order[k]
	var ci: int = cat_of[v]
	for p in count:
		if used[ci][p]:
			continue
		pos[v] = p
		var ok := true
		for cl: Dictionary in by_val[v]:
			var ready := true
			for r in _refs(cl):
				if not pos.has(r):
					ready = false
			if ready and not holds(cl, pos, count):
				ok = false
				break
		if ok:
			used[ci][p] = true
			_search(order, cat_of, by_val, count, k + 1, pos, used, limit, found)
			used[ci][p] = false
			if found.size() >= limit:
				pos.erase(v)
				return
		pos.erase(v)


## Up to limit arrangements that satisfy every clue (each as value name -> place).
static func solve(p: Dictionary, limit := 2) -> Array:
	var count: int = p.get("positions", []).size()
	var cat_of := {}
	var order: Array = []
	var used: Array = []
	for ci in p.cats.size():
		var flags: Array = []
		flags.resize(count)
		flags.fill(false)
		used.append(flags)
		for v in p.cats[ci].values:
			cat_of[str(v)] = ci
			order.append(str(v))
	var by_val := {}
	for v in order:
		by_val[v] = []
	for cl: Dictionary in p.get("clues", []):
		for r in _refs(cl):
			if by_val.has(r):
				by_val[r].append(cl)
	var found: Array = []
	_search(order, cat_of, by_val, count, 0, {}, used, limit, found)
	return found


static func check_params(p: Dictionary) -> Array:
	var errors: Array = []
	var count: int = p.get("positions", []).size()
	var cs: Array = p.get("cats", [])
	var sol: Array = p.get("solution", [])
	if count < 2 or count > 5:
		errors.append("2-5 positions please")
	if cs.is_empty() or cs.size() > 4:
		errors.append("1-4 categories please")
	var names := {}
	for c: Dictionary in cs:
		if c.values.size() != count:
			errors.append("category %s needs %d values" % [c.name, count])
		for v in c.values:
			if names.has(str(v)):
				errors.append("value name %s is used twice" % v)
			names[str(v)] = true
	if sol.size() != cs.size():
		errors.append("solution needs one row per category")
		return errors
	var pos := {}
	for ci in cs.size():
		var row: Array = sol[ci]
		var sorted_row := row.duplicate()
		sorted_row.sort()
		var sorted_vals: Array = cs[ci].values.duplicate()
		sorted_vals.sort()
		if sorted_row != sorted_vals:
			errors.append("solution row %d is not an arrangement of %s" % [ci, cs[ci].name])
			continue
		for k in row.size():
			pos[str(row[k])] = k
	if not errors.is_empty():
		return errors
	for i in p.get("clues", []).size():
		var cl: Dictionary = p.clues[i]
		if str(cl.get("text", "")) == "":
			errors.append("clue %d has no text" % (i + 1))
		if not TYPES.has(str(cl.get("type", ""))):
			errors.append("clue %d has an unknown type %s" % [i + 1, cl.get("type", "")])
			continue
		for r in _refs(cl):
			if not names.has(r):
				errors.append("clue %d mentions %s, which is not a value" % [i + 1, r])
		var t := str(cl.type)
		if t in ["at", "not_at"] and (typeof(cl.get("b")) == TYPE_STRING or int(cl.get("b", -1)) < 0 or int(cl.get("b", -1)) >= count):
			errors.append("clue %d needs a place index 0-%d as b" % [i + 1, count - 1])
		elif t in ["same", "not_same", "left", "before", "next", "not_next", "gap"] and typeof(cl.get("b")) != TYPE_STRING:
			errors.append("clue %d needs a value name as b" % (i + 1))
		if not errors.is_empty():
			continue
		if not holds(cl, pos, count):
			errors.append("clue %d (%s) is false for the solution" % [i + 1, cl.text])
	if not errors.is_empty():
		return errors
	var found := solve(p, 2)
	if found.size() != 1:
		errors.append("the clues allow %s arrangements, they must allow exactly one" % ("no" if found.is_empty() else "several"))
	return errors


static func samples() -> Array:
	return [
		# 0. three little animals in three houses (age 10+)
		{"title": "谁住在哪里？", "positions": ["1号房", "2号房", "3号房"],
			"cats": [{"name": "动物", "values": ["小兔", "小熊", "小猫"]},
				{"name": "房子", "values": ["红房子", "黄房子", "蓝房子"]},
				{"name": "爱吃", "values": ["胡萝卜", "蜂蜜", "小鱼"]}],
			"clues": [
				{"text": "爱吃蜂蜜的住在黄房子里。", "type": "same", "a": "蜂蜜", "b": "黄房子"},
				{"text": "小兔不住在 1 号房。", "type": "not_at", "a": "小兔", "b": 0},
				{"text": "小熊住在红房子里。", "type": "same", "a": "红房子", "b": "小熊"},
				{"text": "1 号房是蓝房子。", "type": "at", "a": "蓝房子", "b": 0},
				{"text": "爱吃蜂蜜的，紧挨着住在爱吃胡萝卜的左边。", "type": "left", "a": "蜂蜜", "b": "胡萝卜"}],
			"solution": [["小猫", "小兔", "小熊"], ["蓝房子", "黄房子", "红房子"], ["小鱼", "蜂蜜", "胡萝卜"]]},
		# 1. four detectives on a bench, seats 1-4 from left to right (12+)
		{"title": "小侦探坐一排", "positions": ["1号座", "2号座", "3号座", "4号座"],
			"cats": [{"name": "名字", "values": ["阿明", "小雨", "乐乐", "东东"]},
				{"name": "帽子", "values": ["红帽子", "绿帽子", "黄帽子", "蓝帽子"]},
				{"name": "宠物", "values": ["小狗", "小猫", "鹦鹉", "乌龟"]}],
			"clues": [
				{"text": "带小狗的人紧挨着阿明。", "type": "next", "a": "小狗", "b": "阿明"},
				{"text": "带乌龟的人紧挨着戴蓝帽子的人。", "type": "next", "a": "乌龟", "b": "蓝帽子"},
				{"text": "戴黄帽子的人坐在最边上。", "type": "ends", "a": "黄帽子"},
				{"text": "带小狗的人紧挨在小雨的左边。", "type": "left", "a": "小狗", "b": "小雨"},
				{"text": "带小猫的人紧挨在戴红帽子的人左边。", "type": "left", "a": "小猫", "b": "红帽子"},
				{"text": "戴红帽子的人也坐在最边上。", "type": "ends", "a": "红帽子"},
				{"text": "东东戴着蓝帽子。", "type": "same", "a": "东东", "b": "蓝帽子"}],
			"solution": [["阿明", "东东", "小雨", "乐乐"], ["黄帽子", "蓝帽子", "绿帽子", "红帽子"], ["乌龟", "小狗", "小猫", "鹦鹉"]]},
		# 2. four ships at berths 1-4, from left to right (15+)
		{"title": "码头上的四艘船", "positions": ["1号泊位", "2号泊位", "3号泊位", "4号泊位"],
			"cats": [{"name": "船名", "values": ["海燕号", "白鲸号", "飞鱼号", "星辰号"]},
				{"name": "船长", "values": ["老周", "阿兰", "大卫", "小林"]},
				{"name": "货物", "values": ["香料", "丝绸", "茶叶", "瓷器"]},
				{"name": "旗帜", "values": ["红旗", "黄旗", "蓝旗", "绿旗"]}],
			"clues": [
				{"text": "从运茶叶的船往右数两个泊位，就是星辰号。", "type": "gap", "a": "星辰号", "b": "茶叶", "k": 2},
				{"text": "阿兰的船挂着黄旗。", "type": "same", "a": "阿兰", "b": "黄旗"},
				{"text": "挂红旗的船停在运茶叶的船左边（不一定紧挨着）。", "type": "before", "a": "红旗", "b": "茶叶"},
				{"text": "运香料的船停在 3 号泊位。", "type": "at", "a": "香料", "b": 2},
				{"text": "海燕号挂着黄旗。", "type": "same", "a": "黄旗", "b": "海燕号"},
				{"text": "海燕号紧挨着挂绿旗的船。", "type": "next", "a": "海燕号", "b": "绿旗"},
				{"text": "从老周的船往右数两个泊位，就是白鲸号。", "type": "gap", "a": "白鲸号", "b": "老周", "k": 2},
				{"text": "运丝绸的船紧挨着小林的船。", "type": "next", "a": "丝绸", "b": "小林"}],
			"solution": [["飞鱼号", "海燕号", "白鲸号", "星辰号"], ["老周", "阿兰", "小林", "大卫"], ["瓷器", "茶叶", "香料", "丝绸"], ["红旗", "黄旗", "绿旗", "蓝旗"]]},
		# 3. five towers 1-5 from left to right (adult)
		{"title": "五座塔楼", "positions": ["1号塔", "2号塔", "3号塔", "4号塔", "5号塔"],
			"cats": [{"name": "主人", "values": ["天文学家", "钟表匠", "画家", "炼金师", "诗人"]},
				{"name": "屋顶", "values": ["红顶", "白顶", "绿顶", "黄顶", "蓝顶"]},
				{"name": "宠物", "values": ["猫头鹰", "渡鸦", "狐狸", "白猫", "蜥蜴"]},
				{"name": "饮品", "values": ["红茶", "咖啡", "牛奶", "果汁", "清水"]}],
			"clues": [
				{"text": "养白猫的人爱喝牛奶。", "type": "same", "a": "白猫", "b": "牛奶"},
				{"text": "养猫头鹰的人住在天文学家隔壁。", "type": "next", "a": "猫头鹰", "b": "天文学家"},
				{"text": "从黄顶塔往右数四座，就是蓝顶塔。", "type": "gap", "a": "蓝顶", "b": "黄顶", "k": 4},
				{"text": "画家没有养渡鸦。", "type": "not_same", "a": "渡鸦", "b": "画家"},
				{"text": "2 号塔的主人爱喝清水。", "type": "at", "a": "清水", "b": 1},
				{"text": "诗人和钟表匠住在隔壁。", "type": "next", "a": "诗人", "b": "钟表匠"},
				{"text": "天文学家紧挨在爱喝清水的人左边。", "type": "left", "a": "天文学家", "b": "清水"},
				{"text": "从爱喝红茶的人往右数两座，就是绿顶塔。", "type": "gap", "a": "绿顶", "b": "红茶", "k": 2},
				{"text": "画家紧挨在养狐狸的人左边。", "type": "left", "a": "画家", "b": "狐狸"},
				{"text": "钟表匠紧挨在画家左边。", "type": "left", "a": "钟表匠", "b": "画家"},
				{"text": "爱喝咖啡的人住在最边上的塔里。", "type": "ends", "a": "咖啡"},
				{"text": "红顶塔紧挨在爱喝牛奶的人左边。", "type": "left", "a": "红顶", "b": "牛奶"}],
			"solution": [["天文学家", "诗人", "钟表匠", "画家", "炼金师"], ["黄顶", "红顶", "绿顶", "白顶", "蓝顶"], ["渡鸦", "猫头鹰", "白猫", "蜥蜴", "狐狸"], ["红茶", "清水", "牛奶", "果汁", "咖啡"]]},
	]
