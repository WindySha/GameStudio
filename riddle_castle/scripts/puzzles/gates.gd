extends "res://scripts/puzzle_base.gd"
## Logic-gate circuit: flip the switches on the left so that every lamp on the right ends up
## the way its sign asks (lit, or for some lamps, dark). Wires that carry current glow gold.
## params:
##   inputs    number of switches, 2-6, named A, B, C...
##   gates     [{"op": "AND" | "OR" | "XOR" | "NOT" | "NAND" | "NOR", "in": [refs]}, ...]
##             a ref is a switch letter ("A") or an earlier gate ("g0" = the first gate);
##             NOT takes one input, the others two (or more)
##   outputs   gate refs that drive the lamps, e.g. ["g4"]
##   targets   per lamp 1 = must be lit, 0 = must be dark (default all 1)
##   title, help
## actions: ["sw", i] flips switch i

const OPS := ["AND", "OR", "XOR", "NOT", "NAND", "NOR"]
const NAMES := {"AND": "与", "OR": "或", "XOR": "异或", "NOT": "非", "NAND": "与非", "NOR": "或非"}
const RULES := {
	"AND": "两边都亮，才亮",
	"OR": "有一边亮，就亮",
	"XOR": "一边亮一边灭，才亮",
	"NOT": "亮变灭，灭变亮",
	"NAND": "两边都亮时灭，否则亮",
	"NOR": "两边都灭时，才亮",
}
const COLORS := {"AND": Color("7fb8f0"), "OR": Color("8fd68a"), "XOR": Color("f5b36a"), "NOT": Color("f08a9a"),
	"NAND": Color("a99cf0"), "NOR": Color("6fd3c8")}
const LIT := Color("ffc93c")
const DARK := Color("5d5670")
const GATE := Vector2(92, 58)
const AREA := Rect2(24, 112, 992, 352)

var inputs := 3
var gates: Array = []
var outputs: Array = []
var targets: Array = []
var switches: Array = []
var _pos := {}                        # ref -> centre of its body
var _depth := {}
var _lamp_y: Array = []
var _lanes := {}                      # "column|source" -> x of that source's vertical run


func setup() -> void:
	inputs = clampi(int(params.get("inputs", 3)), 1, 6)
	gates = params.get("gates", [])
	outputs = params.get("outputs", [])
	targets = params.get("targets", [])
	if targets.size() != outputs.size():
		targets = []
		for o in outputs:
			targets.append(1)
	title = params.get("title", "逻辑电路")
	help = params.get("help", "拨动左边的开关，让右边的每盏灯都符合它的要求")
	size_px = Vector2(1040, 566)
	can_reset = true
	_layout_circuit()
	reset()


func reset() -> void:
	switches.clear()
	for i in inputs:
		switches.append(false)


func auto_steps() -> Array:
	var steps: Array = []
	var answer := solutions_of(params)
	if answer.size() == 1:
		for i in inputs:
			if answer[0][i]:
				steps.append(["sw", i])
	return steps


func act(action: Variant) -> void:
	if not (action is Array) or action[0] != "sw":
		return
	var i := int(action[1])
	switches[i] = not switches[i]
	Audio.sfx("switch", 1.1 if switches[i] else 0.9)
	if _satisfied(evaluate(inputs, gates, switches)):
		finish()


func _satisfied(values: Dictionary) -> bool:
	for k in outputs.size():
		if bool(values[str(outputs[k])]) != bool(int(targets[k])):
			return false
	return true


static func letter(i: int) -> String:
	return "ABCDEF"[i]


static func apply(op: String, ins: Array) -> bool:
	match op:
		"AND":
			return not ins.has(false)
		"OR":
			return ins.has(true)
		"XOR":
			return ins.count(true) % 2 == 1
		"NOT":
			return not ins[0]
		"NAND":
			return ins.has(false)
		"NOR":
			return not ins.has(true)
	return false


## Value of every switch and gate: ref -> bool.
static func evaluate(count: int, gate_list: Array, sw: Array) -> Dictionary:
	var values := {}
	for i in count:
		values[letter(i)] = bool(sw[i])
	for k in gate_list.size():
		var ins: Array = []
		for r in gate_list[k].in:
			ins.append(bool(values.get(str(r), false)))
		values["g%d" % k] = apply(str(gate_list[k].op), ins)
	return values


## Every switch setting that satisfies all lamps.
static func solutions_of(p: Dictionary) -> Array:
	var count := int(p.get("inputs", 3))
	var outs: Array = p.get("outputs", [])
	var tg: Array = p.get("targets", [])
	var found: Array = []
	for mask in 1 << count:
		var sw: Array = []
		for i in count:
			sw.append(bool(mask & (1 << i)))
		var values := evaluate(count, p.get("gates", []), sw)
		var ok := true
		for k in outs.size():
			var want := bool(int(tg[k])) if k < tg.size() else true
			if bool(values.get(str(outs[k]), false)) != want:
				ok = false
		if ok:
			found.append(sw)
	return found


# ----------------------------------------------------------------------- layout

func _layout_circuit() -> void:
	_pos.clear()
	_depth.clear()
	var max_depth := 0
	for i in inputs:
		_depth[letter(i)] = 0
		_pos[letter(i)] = Vector2(AREA.position.x + 62, AREA.position.y + AREA.size.y * (i + 0.5) / inputs)
	for k in gates.size():
		var d := 0
		for r in gates[k].in:
			d = maxi(d, int(_depth.get(str(r), 0)))
		_depth["g%d" % k] = d + 1
		max_depth = maxi(max_depth, d + 1)
	var x_first := AREA.position.x + 250.0
	var x_last := AREA.end.x - 190.0
	for d in range(1, max_depth + 1):
		var x := x_first if max_depth == 1 else lerpf(x_first, x_last, float(d - 1) / (max_depth - 1))
		var column: Array = []
		for k in gates.size():
			if int(_depth["g%d" % k]) == d:
				var ys := 0.0
				for r in gates[k].in:
					ys += _pos[str(r)].y
				column.append([ys / gates[k].in.size(), k])
		column.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		# keep the barycentre order but spread the gates out so they never touch
		var gap := 82.0
		var ys2: Array = []
		for c: Array in column:
			ys2.append(c[0])
		for j in range(1, ys2.size()):
			ys2[j] = maxf(ys2[j], ys2[j - 1] + gap)
		var top := AREA.position.y + GATE.y * 0.5 + 6
		var bottom := AREA.end.y - GATE.y * 0.5 - 6
		if not ys2.is_empty() and ys2[ys2.size() - 1] > bottom:
			var shift: float = ys2[ys2.size() - 1] - bottom
			for j in ys2.size():
				ys2[j] -= shift
		if not ys2.is_empty() and ys2[0] < top:
			for j in ys2.size():
				ys2[j] = maxf(ys2[j], top + j * gap)
		for j in column.size():
			_pos["g%d" % column[j][1]] = Vector2(x, ys2[j])
	# one vertical lane per source and column, so a wire that feeds two gates branches visibly
	_lanes.clear()
	for d in range(1, max_depth + 1):
		var srcs: Array = []
		var gx := 0.0
		for k in gates.size():
			if int(_depth["g%d" % k]) != d:
				continue
			gx = _pos["g%d" % k].x
			for r in gates[k].in:
				if not srcs.has(str(r)):
					srcs.append(str(r))
		srcs.sort_custom(func(a: String, b: String) -> bool: return _pos[a].y < _pos[b].y)
		var step := minf(14.0, 120.0 / maxf(1.0, srcs.size()))
		for j in srcs.size():
			_lanes["%d|%s" % [d, srcs[j]]] = gx - GATE.x * 0.5 - 20.0 - (srcs.size() - 1 - j) * step
	# lamps: in the order of their gates, at least 110 px apart
	var order: Array = []
	for k in outputs.size():
		order.append([_pos[str(outputs[k])].y, k])
	order.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	_lamp_y.resize(outputs.size())
	var prev := -1000.0
	for item: Array in order:
		var y: float = maxf(item[0], prev + 110.0)
		_lamp_y[item[1]] = y
		prev = y
	var over: float = prev - (AREA.end.y - 50.0)
	if over > 0.0:
		for k in outputs.size():
			_lamp_y[k] = float(_lamp_y[k]) - over


func _lamp_pos(k: int) -> Vector2:
	return Vector2(AREA.end.x - 70, float(_lamp_y[k]))


# ----------------------------------------------------------------------- drawing

func paint(ci: Control) -> void:
	var values := evaluate(inputs, gates, switches)
	Art.box(ci, AREA, Color("2e2a40"), 18, Art.INK, 3)
	# wires first, gates on top
	var joints := {}                  # lane key -> [ys where the lane meets a pin]
	for k in gates.size():
		var g: Dictionary = gates[k]
		var gp: Vector2 = _pos["g%d" % k]
		var ins: Array = g.in
		for j in ins.size():
			var src := str(ins[j])
			var a := _out_pin(src)
			var b := Vector2(gp.x - GATE.x * 0.5, gp.y + (j - (ins.size() - 1) * 0.5) * 22.0)
			var key := "%d|%s" % [int(_depth["g%d" % k]), src]
			var mx: float = _lanes.get(key, b.x - 22.0)
			_wire(ci, PackedVector2Array([a, Vector2(mx, a.y), Vector2(mx, b.y), b]), bool(values[src]))
			if not joints.has(key):
				joints[key] = [a.y]
			joints[key].append(b.y)
	for k in outputs.size():
		var src2 := str(outputs[k])
		var lp := _lamp_pos(k)
		var a2 := _out_pin(src2)
		var mx2 := lp.x - 58.0
		_wire(ci, PackedVector2Array([a2, Vector2(mx2, a2.y), Vector2(mx2, lp.y), lp - Vector2(26, 0)]), bool(values[src2]))
	# a dot wherever one wire splits into several: on the source's horizontal run...
	var turns := {}
	for key: String in joints:
		var src4 := key.get_slice("|", 1)
		if not turns.has(src4):
			turns[src4] = []
		turns[src4].append(float(_lanes[key]))
	for k in outputs.size():
		var src5 := str(outputs[k])
		if not turns.has(src5):
			turns[src5] = []
		turns[src5].append(_lamp_pos(k).x - 58.0)
	for src6: String in turns:
		var xs: Array = turns[src6]
		if xs.size() < 2:
			continue
		var far: float = xs.max()
		for x in xs:
			if x < far - 0.5:
				Art.disc(ci, Vector2(x, _out_pin(src6).y), 5, LIT if bool(values[src6]) else Color("8a84a0"), Art.INK, 1.5)
	# ...and along a vertical run that feeds several pins
	for key: String in joints:
		var ys: Array = joints[key]
		if ys.size() < 3:
			continue
		var src3 := key.get_slice("|", 1)
		var top: float = ys.min()
		var bottom: float = ys.max()
		for y in ys:
			if y > top + 0.5 and y < bottom - 0.5 or (ys.count(y) > 1):
				Art.disc(ci, Vector2(_lanes[key], y), 5, LIT if bool(values[src3]) else Color("8a84a0"), Art.INK, 1.5)
	for k in gates.size():
		_gate(ci, _pos["g%d" % k], str(gates[k].op), bool(values["g%d" % k]))
	for i in inputs:
		_switch(ci, i)
	for k in outputs.size():
		var lp2 := _lamp_pos(k)
		var on := bool(values[str(outputs[k])])
		var want := bool(int(targets[k]))
		if on:
			Art.glow(ci, lp2, 60, Color(LIT, 0.55))
		Art.disc(ci, lp2, 24, LIT if on else DARK, Art.INK, 3)
		Art.box(ci, Rect2(lp2 + Vector2(-12, 22), Vector2(24, 12)), Color("c9ced6"), 3, Art.INK, 2)
		var tag := Rect2(lp2 + Vector2(-34, 38), Vector2(68, 28))
		Art.box(ci, tag, Color("fff4dc") if want else Color("3a3550"), 8, Art.INK, 2)
		Art.ctext(ci, tag.get_center(), "要亮" if want else "要灭", 18, Art.INK if want else Art.CREAM)
		if on == want:
			Art.path(ci, PackedVector2Array([lp2 + Vector2(30, -6), lp2 + Vector2(38, 4), lp2 + Vector2(54, -16)]), Art.GREEN, 6)
	_legend(ci)


func _out_pin(ref: String) -> Vector2:
	var p: Vector2 = _pos[ref]
	if ref.begins_with("g"):
		var op := str(gates[int(ref.substr(1))].op)
		return p + Vector2(GATE.x * 0.5 + (12.0 if op in ["NOT", "NAND", "NOR"] else 0.0), 0)
	return p + Vector2(46, 0)


func _wire(ci: CanvasItem, pts: PackedVector2Array, on: bool) -> void:
	ci.draw_polyline(pts, Art.INK, 7.0, true)
	ci.draw_polyline(pts, LIT if on else DARK, 4.0, true)


func _gate(ci: CanvasItem, c: Vector2, op: String, out: bool) -> void:
	var r := Rect2(c - GATE * 0.5, GATE)
	var col: Color = COLORS.get(op, Art.CREAM)
	Art.box(ci, r, col, 22 if op in ["OR", "NOR", "XOR"] else 10, Art.INK, 3)
	if op in ["NOT", "NAND", "NOR"]:
		Art.disc(ci, Vector2(r.end.x + 6, c.y), 6, Art.WHITE, Art.INK, 2.5)
	var label: String = NAMES.get(op, op)
	Art.ctext(ci, c, label, 26 if label.length() == 1 else 22, Art.INK)
	Art.disc(ci, Vector2(r.end.x - 9, r.position.y + 9), 4, LIT if out else DARK, Art.CLEAR, 0)


func _switch(ci: CanvasItem, i: int) -> void:
	var c: Vector2 = _pos[letter(i)]
	var on: bool = switches[i]
	var body := Rect2(c + Vector2(-50, -22), Vector2(92, 44))
	Art.box(ci, body, Color("4a4560"), 10, Art.INK, 3)
	Art.ctext(ci, body.position + Vector2(18, 22), letter(i), 26, Art.CREAM)
	var slot := Rect2(body.position + Vector2(38, 10), Vector2(46, 24))
	Art.box(ci, slot, Color("1e1b2c"), 12, Art.INK, 2)
	var knob := Vector2(slot.end.x - 12, slot.get_center().y) if on else Vector2(slot.position.x + 12, slot.get_center().y)
	Art.disc(ci, knob, 11, LIT if on else Color("c9ced6"), Art.INK, 2.5)
	zone(body.grow(6), ["sw", i])


func _legend(ci: CanvasItem) -> void:
	var used: Array = []
	for g: Dictionary in gates:
		if not used.has(str(g.op)):
			used.append(str(g.op))
	used.sort_custom(func(a: String, b: String) -> bool: return OPS.find(a) < OPS.find(b))
	var strip := Rect2(24, 474, 992, 80)
	Art.box(ci, strip, Art.WHITE, 14, Color("b8ad9a"), 2)
	var per_row := 3 if used.size() > 2 else used.size()
	var rows := ceili(float(used.size()) / maxi(1, per_row))
	var cw := strip.size.x / maxi(1, per_row)
	for k in used.size():
		var op: String = used[k]
		var cx := strip.position.x + (k % per_row) * cw + 16
		var cy := strip.position.y + (20.0 if rows > 1 else 40.0) + (k / per_row) * 38
		var tag := Rect2(Vector2(cx, cy - 14), Vector2(58, 28))
		Art.box(ci, tag, COLORS[op], 8, Art.INK, 2)
		Art.ctext(ci, tag.get_center(), NAMES[op], 18, Art.INK)
		Art.text(ci, Vector2(cx + 68, cy), RULES[op], 19, Color("5a4f6a"))


static func check_params(p: Dictionary) -> Array:
	var errors: Array = []
	var count := int(p.get("inputs", 0))
	var gl: Array = p.get("gates", [])
	var outs: Array = p.get("outputs", [])
	var tg: Array = p.get("targets", [])
	if count < 1 or count > 6:
		errors.append("inputs must be 1-6")
	var known := {}
	var used := {}
	for i in count:
		known[letter(i)] = true
	for k in gl.size():
		var g: Dictionary = gl[k]
		var op := str(g.get("op", ""))
		if not OPS.has(op):
			errors.append("gate %d has an unknown op %s" % [k, op])
		var ins: Array = g.get("in", [])
		if op == "NOT" and ins.size() != 1:
			errors.append("NOT gate %d needs exactly one input" % k)
		elif op != "NOT" and ins.size() < 2:
			errors.append("gate %d needs at least two inputs" % k)
		for r in ins:
			if not known.has(str(r)):
				errors.append("gate %d uses %s before it exists" % [k, r])
			used[str(r)] = true
		known["g%d" % k] = true
	for o in outs:
		if not known.has(str(o)) or not str(o).begins_with("g"):
			errors.append("output %s is not a gate" % o)
		used[str(o)] = true
	if outs.is_empty():
		errors.append("no output lamps")
	if not tg.is_empty() and tg.size() != outs.size():
		errors.append("targets must list one value per output")
	for i in count:
		if not used.has(letter(i)):
			errors.append("switch %s is not connected" % letter(i))
	for k in gl.size():
		if not used.has("g%d" % k):
			errors.append("gate g%d drives nothing" % k)
	if not errors.is_empty():
		return errors
	var found := solutions_of(p)
	if found.size() != 1:
		errors.append("%d switch settings light the lamps correctly, there must be exactly one" % found.size())
	elif not found[0].has(true):
		errors.append("the answer is 'all switches off', which is where the puzzle starts")
	return errors


static func samples() -> Array:
	return [
		# 0. three switches, OR / NOT / AND (age 12+): A on, B off, C on
		{"inputs": 3, "gates": [
			{"op": "OR", "in": ["A", "B"]}, {"op": "NOT", "in": ["B"]},
			{"op": "AND", "in": ["g0", "g1"]}, {"op": "AND", "in": ["g2", "C"]}],
			"outputs": ["g3"]},
		# 1. four switches with XOR (15+): A, B, C on, D off
		{"inputs": 4, "gates": [
			{"op": "XOR", "in": ["A", "D"]}, {"op": "OR", "in": ["D", "C"]}, {"op": "XOR", "in": ["g1", "D"]},
			{"op": "AND", "in": ["g0", "B"]}, {"op": "AND", "in": ["g3", "g2"]}],
			"outputs": ["g4"]},
		# 2. six switches, two lamps, one of them must stay dark (adult): A, C, D on
		{"inputs": 6, "gates": [
			{"op": "OR", "in": ["E", "F"]}, {"op": "NOT", "in": ["A"]}, {"op": "OR", "in": ["B", "g1"]},
			{"op": "NAND", "in": ["C", "D"]}, {"op": "OR", "in": ["g0", "g3"]}, {"op": "NOR", "in": ["g2", "B"]},
			{"op": "AND", "in": ["g5", "g4"]}],
			"outputs": ["g5", "g6"], "targets": [1, 0]},
	]
