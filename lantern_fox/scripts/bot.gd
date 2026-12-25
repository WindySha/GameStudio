extends RefCounted
## The test player. It asks the solver (logic.gd) for a solution and then really plays
## it in the simulation (sim.gd): walking, jumping, dragging stones. After every step it
## compares the simulation with what the solver expected, so the two sets of rules can
## never drift apart unnoticed.
##
## Used by the command line switches (see game.gd) and by the on-screen demo.

const Sim = preload("res://scripts/sim/sim.gd")
const Logic = preload("res://scripts/sim/logic.gd")
const Levels = preload("res://scripts/levels.gd")

const DT := 1.0 / 60.0

var sim: Sim
var logic: Logic
var log: Array = []
var ticks := 0
## On screen: wait one physics frame per tick, so the play can be watched. "tree" must
## be set then. Off screen everything runs at once (awaiting never really waits).
var realtime := false
## The stretch of its lane [from, to] in which each critter has to be for the next step.
var lanes: Array = []
var tree: SceneTree
## Called with every event of the simulation, and once after every tick.
var on_event: Callable
var on_tick: Callable


func setup(level: Dictionary) -> void:
	sim = Sim.new()
	sim.load_level(level)
	logic = Logic.new(sim)


## Plays in a simulation somebody else made (the one on the screen).
func adopt(existing: Sim) -> void:
	sim = existing
	logic = Logic.new(sim)


func tick(move := Vector2.ZERO, jump := false) -> void:
	sim.step(DT, move, jump)
	ticks += 1
	for e in sim.take_events():
		if on_event.is_valid():
			on_event.call(e)
		else:
			log.append(e)
	if on_tick.is_valid():
		on_tick.call()
	if realtime:
		await tree.physics_frame


func wait_settled(limit := 8.0) -> bool:
	var t := 0.0
	# A few ticks first so that a change just made can start to show.
	for i in 3:
		await tick()
	while t < limit:
		if sim.is_settled() and sim.hero.state == Sim.ALIVE and sim.hero.grounded:
			return true
		await tick()
		t += DT
	return false


## Walks (or jumps) the fox to a neighbouring node. "" when it arrived.
func go(node: Vector3i) -> String:
	var target := Vector2(node.x + 0.5, node.z + 0.5)
	var hp := sim.hero.pos
	var cells := maxi(absi(node.x - floori(hp.x)), absi(node.z - floori(hp.z)))
	var up := node.y > roundi(hp.y)
	var t := 0.0
	var jumped := false
	var warps := sim.warps
	while t < 6.0:
		if sim.warps != warps:
			return ""
		hp = sim.hero.pos
		if sim.hero.state != Sim.ALIVE:
			return "the fox was lost on the way to %s" % node
		var to := target - Vector2(hp.x, hp.z)
		var dist := to.length()
		# Standing on a pillar counts whatever its height: it may be carrying the fox.
		var on_pillar := sim.hero.ground != null and sim.hero.ground.kind == Sim.K_PILLAR
		if sim.won or (sim.hero.grounded and dist < 0.1 and (on_pillar or absf(hp.y - node.y) < 0.05)):
			return ""
		var move := to / dist if dist > 0.04 else Vector2.ZERO
		if dist < 0.3:
			move *= maxf(0.25, dist / 0.3)
		var jump := false
		if sim.hero.grounded and not jumped:
			if cells >= 2 and dist <= 1.52 + (cells - 2):
				jump = true
			elif cells == 1 and up and dist < (0.9 if node.y - roundi(hp.y) < 2 else 1.05):
				jump = true
		if jump:
			jumped = true
		await tick(move, jump)
		t += DT
	return "the fox could not reach %s (it is at %s)" % [node, sim.hero.pos]


## Lets go of a held critter and waits until it walks again (its bubble lasts a few
## seconds) and has had time to leave whatever it was standing on.
func _let_go() -> void:
	var held := sim.held_index() if sim.held_kind() == Sim.K_CRITTER else -1
	sim.release()
	if held < 0:
		return
	var t := 0.0
	while sim.critters[held].frozen > 0.0 and t < 5.0:
		await tick()
		t += DT
	for i in 150:
		await tick()


## Whatever comes next may cut a critter's lane in two (a gate shuts, a stone comes down):
## waits until every walking critter is in the part where the solver wants it.
func _wait_for_lanes() -> void:
	var t := 0.0
	while t < 30.0:
		var ready := true
		for c in sim.critters:
			if c.index < lanes.size() and not c.solid():
				var lane: Array = lanes[c.index]
				if c.s < lane[0] - 0.02 or c.s > lane[1] + 0.02:
					ready = false
		if ready:
			return
		await tick()
		t += DT


## Performs one solver action. "" when it worked.
func act(action: Array) -> String:
	# The spirit has one hand: touching anything else lets a held critter go.
	if sim.held_kind() == Sim.K_CRITTER and action[0] in ["stone", "bridge", "mirror", "valve", "hold", "drag", "release"]:
		if not (action[0] in ["hold", "drag"] and action[1] == sim.held_index()):
			await _let_go()
	await _wait_for_lanes()
	match action[0]:
		"bounce":
			await tick(Vector2.ZERO, true)
			var t0 := 0.0
			while not sim.hero.grounded and t0 < 3.0:
				await tick()
				t0 += DT
		"walk", "up", "down", "leap", "spring":
			var error := await go(action[1])
			if error != "" or sim.won:
				return error
			# A step may set things in motion (a plate, a pillar under the fox).
			for i in 2:
				await tick()
			if sim.is_settled():
				return ""
		"stone":
			var s: Sim.Stone = sim.stones[action[1]]
			sim.grab_stone(action[1])
			sim.drag_stone(action[1], float(action[2]))
			var t := 0.0
			while absf(s.t - action[2]) > 0.001 and t < 3.0:
				await tick()
				t += DT
			sim.release()
			if absf(s.t - action[2]) > 0.001:
				return "stone %d did not reach node %d (it is at %.2f)" % [action[1], action[2], s.t]
		"bridge":
			if not sim.turn_bridge(action[1], action[2]):
				return "bridge %d would not turn" % action[1]
		"mirror":
			sim.flip_mirror(action[1])
		"valve":
			sim.turn_valve()
		"hold", "drag":
			var c: Sim.Critter = sim.critters[action[1]]
			if not c.held:
				sim.grab_critter(action[1])
			sim.drag_critter(action[1], float(action[2]))
			var t2 := 0.0
			while absf(c.s - action[2]) > 0.01 and t2 < 5.0:
				await tick()
				t2 += DT
			if absf(c.s - action[2]) > 0.01:
				return "critter %d did not reach cell %d (it is at %.2f)" % [action[1], action[2], c.s]
		"release":
			pass
	if not await wait_settled():
		return "the island did not come to rest after %s" % str(action)
	return ""


## Plays a whole solution. Returns "" on success.
func play(solution: Dictionary, check_states := true) -> String:
	var steps: Array = solution.steps
	for i in steps.size():
		if not sim.critters.is_empty():
			lanes = logic.lanes_of(logic.unkey(solution.keys[i]))
		var error := await act(steps[i])
		if error != "":
			return "step %d %s: %s" % [i + 1, str(steps[i]), error]
		if check_states and not sim.won:
			var want := logic.unkey(solution.keys[i])
			logic.settle(want)
			var have := logic.state_of(sim)
			var diff := _differs(want, have)
			if diff != "":
				return "step %d %s: %s" % [i + 1, str(steps[i]), diff]
	for i in 90:
		await tick()
	if not sim.won:
		return "all steps played but the lantern is not lit"
	return ""


func _differs(want: PackedInt32Array, have: PackedInt32Array) -> String:
	for f in logic.fields:
		if f >= logic.F_CRITTER and f < logic.F_WATER:
			var n: int = sim.critters[f - logic.F_CRITTER].path.size()
			if want[f] < n and have[f] < n:
				continue
		# Dew caught in passing, in the middle of a jump, is no mistake.
		if f == logic.F_DEW and (want[f] & have[f]) == want[f]:
			continue
		if want[f] != have[f]:
			var what := "field %d" % f
			if f == 0:
				what = "the fox (expected at %s, is at %s)" % [logic.node_of(want[0]), sim.hero.pos]
			return "%s differs: expected %d, got %d" % [what, want[f], have[f]]
	return ""


# ----------------------------------------------------------------- checks

## Mistakes in the level data itself. Empty when the level is well formed.
static func lint(level: Dictionary) -> Array:
	var problems: Array = []
	var s := Sim.new()
	s.load_level(level)
	if s.height_at(s.start.x, s.start.z) == 0 or s.mark_at(s.start.x, s.start.z) != "S":
		problems.append("no start (S)")
	if s.mark_at(s.goal.x, s.goal.z) != "L":
		problems.append("no star lantern (L)")
	if s.dews.size() != 3:
		problems.append("%d dew drops instead of 3" % s.dews.size())
	if (level.get("hints", []) as Array).size() < 2:
		problems.append("fewer than two hints")
	for hint: String in level.get("hints", []):
		if hint.strip_edges() == "":
			problems.append("an empty hint")
	for st in s.stones:
		for i in st.path.size():
			var p := st.path[i]
			if not s.in_map(p.x, p.z) or p.y < 0:
				problems.append("stone %d leaves the map at node %d" % [st.index, i])
			elif s.solid_h[p.x + p.z * s.w] > p.y:
				problems.append("stone %d runs through the ground at node %d %s" % [st.index, i, p])
			if i > 0 and (p - st.path[i - 1]).length_squared() != 1:
				problems.append("stone %d: rail is broken at node %d" % [st.index, i])
	for c in s.critters:
		var gy := 0
		for cell in c.path:
			gy = maxi(gy, s.height_at(cell.x, cell.y))
		for cell in c.path:
			var gate := s.pillar_at(cell)
			if gate != null:
				if mini(gate.y_off, gate.y_on) != gy:
					problems.append("critter %d: the pillar in its lane at %s does not sink to the lane" % [c.index, cell])
				continue
			if s.height_at(cell.x, cell.y) != gy or gy == 0:
				problems.append("critter %d: its lane is not level ground at %s" % [c.index, cell])
			if s.solid_h[cell.x + cell.y * s.w] != gy:
				problems.append("critter %d: something stands in its lane at %s" % [c.index, cell])
			for p in s.plates:
				if p.toggle and p.cell == cell:
					problems.append("critter %d walks over a toggle plate" % c.index)
	for p in s.plates:
		if p.y == 0:
			problems.append("plate %d is not on the ground" % p.index)
	# Mushrooms and flowers need a cell of plain ground to themselves.
	var special: Array[Vector2i] = []
	for sp in s.springs:
		special.append(sp.cell)
	for po in s.portals:
		special.append_array(po.cells)
	for i in special.size():
		var cell := special[i]
		var what := "the mushroom or flower at %s" % cell
		if s.height_at(cell.x, cell.y) == 0 or s.solid_h[cell.x + cell.y * s.w] != s.height_at(cell.x, cell.y):
			problems.append(what + " has no free ground")
		if special.find(cell) != i:
			problems.append(what + " shares its cell")
		if cell == Vector2i(s.start.x, s.start.z) or cell == Vector2i(s.goal.x, s.goal.z):
			problems.append(what + " is on the start or the goal")
		for p in s.plates:
			if p.cell == cell:
				problems.append(what + " lies on a plate")
		for dw in s.dews:
			if Vector2i(dw.node.x, dw.node.z) == cell and dw.node.y == s.height_at(cell.x, cell.y):
				problems.append(what + " has dew on it")
		for c in s.critters:
			if c.path.has(cell):
				problems.append(what + " is in the lane of critter %d" % c.index)
	for st in s.stones:
		if st.twin < 0:
			continue
		var other := s.stones[st.twin]
		if other.path.size() != st.path.size() or other.t != st.t:
			problems.append("the twins %d and %d do not match" % [st.index, other.index])
		for p in st.path:
			if other.path.has(p):
				problems.append("the rails of the twins %d and %d touch" % [st.index, other.index])
				break
	var taken := {}
	for b in s.boxes:
		if b.kind == Sim.K_BLOCK:
			var cell := Vector2i(floori(b.lo.x), floori(b.lo.z))
			if taken.has(cell):
				problems.append("two fixed things share cell %s" % cell)
			taken[cell] = true
			if b.lo.y < 0.5:
				problems.append("a fixed thing at %s has no ground under it" % cell)
	for ch in Sim.CHANNELS:
		var users := 0
		for p in s.pillars:
			if p.channel == ch:
				users += 1
		if (users > 0) != (s.channel_used[ch] == 1):
			problems.append("colour %d has %s" % [ch, "pillars but nothing to switch them" if users > 0 else "switches but no pillar"])
	return problems


## Full check of one level. Returns a dictionary with everything worth knowing.
static func check(level: Dictionary, with_loose := true, with_dead_ends := false, max_states := 400000) -> Dictionary:
	var out := {"number": level.get("number", 0), "name": level.name, "problems": lint(level)}
	if not (out.problems as Array).is_empty():
		out["ok"] = false
		return out
	var t0 := Time.get_ticks_msec()
	# 1. Strict solution that also collects every dew drop, played for real.
	var bot := new()
	bot.setup(level)
	bot.logic.need_dew = true
	var full: Dictionary = bot.logic.solve(max_states)
	out["full_cost"] = full.cost
	out["full_states"] = full.states
	out["capped"] = full.capped
	if not full.ok:
		out["ok"] = false
		(out.problems as Array).append("no solution that collects all the dew" + (" (search capped)" if full.capped else ""))
		return out
	var error: String = await bot.play(full)
	out["play"] = error
	out["seconds"] = bot.ticks * DT
	out["falls"] = bot.sim.falls
	out["dew"] = bot.sim.dew_count
	if error != "":
		(out.problems as Array).append("bot: " + error)
	elif bot.sim.dew_count != 3:
		(out.problems as Array).append("bot finished with %d dew" % bot.sim.dew_count)
	# 2. Strict solution without dew: the real length of the puzzle.
	var b2 := new()
	b2.setup(level)
	b2.logic.need_dew = false
	var plain: Dictionary = b2.logic.solve(max_states)
	out["cost"] = plain.cost
	out["steps"] = _summary(plain.steps)
	var error2: String = await b2.play(plain)
	if error2 != "":
		(out.problems as Array).append("bot (no dew): " + error2)
	# 3. Loose rules: would a nimble player find a shorter way?
	if with_loose:
		var b3 := new()
		b3.setup(level)
		b3.logic.need_dew = false
		b3.logic.strict = false
		var loose: Dictionary = b3.logic.solve(max_states)
		out["loose_cost"] = loose.cost
		out["loose_steps"] = _summary(loose.steps)
	# 4. Can the player get stuck for good?
	if with_dead_ends:
		var b4 := new()
		b4.setup(level)
		var dead: Dictionary = b4.logic.dead_ends(max_states)
		out["dead_ends"] = dead
		if dead.stuck > 0:
			(out.problems as Array).append("%d of %d states are dead ends, e.g. %s" % [dead.stuck, dead.states, b4.logic.unkey(dead.example)])
		elif dead.capped:
			(out.problems as Array).append("too many states to look for dead ends")
	out["ms"] = Time.get_ticks_msec() - t0
	out["ok"] = (out.problems as Array).is_empty()
	return out


## The spirit's part of a solution, with repeated unit moves folded together.
static func _summary(steps: Array) -> String:
	var parts: Array = []
	var last := ""
	for a: Array in steps:
		var word := ""
		match a[0]:
			"stone":
				word = "石%d→%d" % [a[1], a[2]]
				if last.begins_with("石%d→" % a[1]):
					parts.pop_back()
			"bridge":
				word = "桥%d%s" % [a[1], "顺" if a[2] > 0 else "逆"]
			"mirror":
				word = "镜%d" % a[1]
			"valve":
				word = "水阀"
			"hold":
				word = "抓%d@%d" % [a[1], a[2]]
			"drag":
				word = "抓%d@%d" % [a[1], a[2]]
				if last.begins_with("抓%d@" % a[1]):
					parts.pop_back()
			"release":
				word = "放%d" % a[1]
			_:
				if last != "走":
					word = "走"
		if word != "":
			parts.append(word)
			last = word
	return " ".join(parts)
