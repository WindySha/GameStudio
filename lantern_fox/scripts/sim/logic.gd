extends RefCounted
## The rules of sim.gd once more, but on whole cells and settled states only, so that a
## level can be searched: is it solvable, in how few spirit moves, is there a shortcut the
## designer did not intend, can the player get stuck?
##
## A state is a small array of numbers:
##   [fox node, one rail position per stone, one quarter-turn per bridge, one bit per
##    mirror, one bit per toggle plate, one number per critter, water index, dew bits]
## "strict" only allows fox moves the test bot can perform every time (straight steps,
## one block up, straight leaps over a one-cell gap) and keeps the fox out of the lanes
## of walking critters. "loose" also allows everything a skilful player could do
## (diagonal steps and leaps, dashing through a lane), and is used to look for shortcuts.

const Sim = preload("res://scripts/sim/sim.gd")

var sim: Sim
var W := 0
var D := 0
var H := 0
var strict := true
var need_dew := true

var base := PackedByteArray()
var toggles: Array = []          # the toggle plates, in field order
var sweeps: Array = []           # [bridge][rot][0: turn -1, 1: turn +1] -> cells
var fields := 0
var F_STONE := 1
var F_BRIDGE := 0
var F_MIRROR := 0
var F_TOGGLE := 0
var F_CRITTER := 0
var F_WATER := 0
var F_DEW := 0
var radix := PackedInt64Array()
var mult := PackedInt64Array()

# Results of settle().
var _occ := PackedByteArray()
var _occ0 := PackedByteArray()
var _chan := PackedByteArray()
var _tops := PackedInt32Array()
var _danger := {}
var _lanes: Array = []
var _lit := PackedByteArray()
var _dead := false
var lane_y := PackedInt32Array()


func _init(level_sim: Sim) -> void:
	sim = level_sim
	for c in sim.critters:
		var gy := 0
		for cell in c.path:
			gy = maxi(gy, sim.height_at(cell.x, cell.y))
		lane_y.append(gy)
	W = sim.w
	D = sim.d
	var top := sim.top_y
	for s in sim.stones:
		for p in s.path:
			top = maxi(top, p.y + 1)
	for p in sim.pillars:
		top = maxi(top, maxi(p.y_off, p.y_on))
	for b in sim.bridges:
		top = maxi(top, b.y)
	H = top + 4
	base.resize(W * D * H)
	base.fill(0)
	for z in D:
		for x in W:
			for y in mini(sim.solid_h[x + z * W], H):
				base[(x + z * W) * H + y] = 1
	for b in sim.boxes:
		if b.kind == Sim.K_BLOCK:
			for y in range(roundi(b.lo.y), roundi(b.hi.y)):
				base[_i(roundi(b.lo.x), roundi(b.lo.z), y)] = 1
	for p in sim.plates:
		if p.toggle:
			toggles.append(p)
	for b in sim.bridges:
		var per_rot := []
		var keep := b.rot
		for r in 4:
			b.rot = r
			per_rot.append([sim.bridge_sweep(b, -1), sim.bridge_sweep(b, 1)])
		b.rot = keep
		sweeps.append(per_rot)

	radix.append(W * D * H)
	F_STONE = 1
	for s in sim.stones:
		radix.append(s.path.size())
	F_BRIDGE = radix.size()
	for b in sim.bridges:
		radix.append(4)
	F_MIRROR = radix.size()
	for m in sim.mirrors:
		radix.append(2)
	F_TOGGLE = radix.size()
	for t in toggles:
		radix.append(2)
	F_CRITTER = radix.size()
	for c in sim.critters:
		radix.append(c.path.size() * 2)
	F_WATER = radix.size()
	radix.append(2)
	F_DEW = radix.size()
	radix.append(1 << sim.dews.size())
	fields = radix.size()
	var m := 1
	var bits := 0.0
	for i in fields:
		mult.append(m)
		m *= radix[i]
		bits += log(float(radix[i])) / log(2.0)
	assert(bits < 62.0, "this level has too many states to pack into one number")


func _i(x: int, z: int, y: int) -> int:
	return (x + z * W) * H + y


func node_index(n: Vector3i) -> int:
	return _i(n.x, n.z, n.y)


func node_of(index: int) -> Vector3i:
	var y := index % H
	@warning_ignore("integer_division")
	var c := index / H
	@warning_ignore("integer_division")
	return Vector3i(c % W, y, c / W)


func key(st: PackedInt32Array) -> int:
	var k := 0
	for i in fields:
		k += st[i] * mult[i]
	return k


func unkey(k: int) -> PackedInt32Array:
	var st := PackedInt32Array()
	st.resize(fields)
	for i in fields:
		st[i] = k % radix[i]
		@warning_ignore("integer_division")
		k = k / radix[i]
	return st


## The state the level starts in.
func start_state() -> PackedInt32Array:
	return state_of(sim)


## The settled state a (running) simulation is in right now.
func state_of(s: Sim) -> PackedInt32Array:
	var st := PackedInt32Array()
	st.resize(fields)
	var hp := s.hero.pos
	st[0] = _i(clampi(floori(hp.x), 0, W - 1), clampi(floori(hp.z), 0, D - 1), clampi(roundi(hp.y), 0, H - 1))
	for i in s.stones.size():
		st[F_STONE + i] = roundi(s.stones[i].t)
	for i in s.bridges.size():
		st[F_BRIDGE + i] = s.bridges[i].rot
	for i in s.mirrors.size():
		st[F_MIRROR + i] = s.mirrors[i].state
	for i in toggles.size():
		st[F_TOGGLE + i] = int(toggles[i].on)
	for i in s.critters.size():
		var c: Sim.Critter = s.critters[i]
		st[F_CRITTER + i] = roundi(c.s) + (c.path.size() if c.held else 0)
	st[F_WATER] = s.water_idx
	var mask := 0
	for dw in s.dews:
		if dw.taken:
			mask |= 1 << dw.index
	st[F_DEW] = mask
	return st


func hero_node(st: PackedInt32Array) -> Vector3i:
	return node_of(st[0])


func _o(x: int, z: int, y: int) -> int:
	if x < 0 or z < 0 or x >= W or z >= D or y < 0 or y >= H:
		return 0
	return _occ[(x + z * W) * H + y]


func _inside(x: int, z: int) -> bool:
	return x >= 0 and z >= 0 and x < W and z < D


func _surface(x: int, z: int, y: int) -> bool:
	return _inside(x, z) and y >= 1 and y < H and _occ[(x + z * W) * H + y - 1] == 1 and _occ[(x + z * W) * H + y] == 0


## Works out everything that follows from a state: where the solid cells are, which
## channels are on, how high the pillars stand. May correct the fox's height (a pillar
## under it moved) and the dew bits, so it changes "st".
func settle(st: PackedInt32Array) -> void:
	_dead = false
	_load_mirrors(st)
	var occ := base.duplicate()
	for i in sim.stones.size():
		occ[node_index(sim.stones[i].path[st[F_STONE + i]])] = 1
	for i in sim.bridges.size():
		var b: Sim.Bridge = sim.bridges[i]
		occ[_i(b.pivot.x, b.pivot.y, b.y - 1)] = 1
		for cell in b.arm_cells(st[F_BRIDGE + i]):
			if _inside(cell.x, cell.y):
				occ[_i(cell.x, cell.y, b.y - 1)] = 1
	for i in sim.critters.size():
		var c: Sim.Critter = sim.critters[i]
		var v := st[F_CRITTER + i]
		if v >= c.path.size():
			var cell := c.path[v - c.path.size()]
			occ[_i(cell.x, cell.y, lane_y[i])] = 1
	var level := 0
	if sim.has_water:
		level = sim.water_levels[st[F_WATER]]
		for z in D:
			for x in W:
				if sim.basin[x + z * W] == 1:
					var f := sim.height[x + z * W]
					for y in range(f, level):
						if occ[_i(x, z, y)] == 0:
							occ[_i(x, z, y)] = 2
		for l in sim.lilies:
			if l.floor_y < level:
				occ[_i(l.cell.x, l.cell.y, level - 1)] = 1
	_occ0 = occ

	var hero := node_of(st[0])
	# Plates.
	var down := PackedByteArray()
	down.resize(sim.plates.size())
	for p in sim.plates:
		var node := Vector3i(p.cell.x, p.y, p.cell.y)
		var hit := hero == node
		for i in sim.stones.size():
			if sim.stones[i].path[st[F_STONE + i]] == node:
				hit = true
		for i in sim.critters.size():
			var c: Sim.Critter = sim.critters[i]
			var v := st[F_CRITTER + i]
			if v >= c.path.size() and c.path[v - c.path.size()] == p.cell:
				hit = true
		down[p.index] = int(hit)

	_lit.resize(sim.receptors.size())
	_lit.fill(0)
	_chan.resize(Sim.CHANNELS)
	_tops.resize(sim.pillars.size())
	for round_no in 5:
		for ch in Sim.CHANNELS:
			var on := sim.channel_used[ch] == 1
			for p in sim.plates:
				if p.channel == ch:
					var active := (st[F_TOGGLE + toggles.find(p)] == 1) if p.toggle else (down[p.index] == 1)
					if not active:
						on = false
			for r in sim.receptors:
				if r.channel == ch and _lit[r.index] == 0:
					on = false
			_chan[ch] = int(on)
		_occ = occ.duplicate()
		for p in sim.pillars:
			var low := mini(p.y_off, p.y_on)
			var target := p.y_on if _chan[p.channel] == 1 else p.y_off
			var top := target
			for y in range(maxi(low, 0), target):
				if occ[_i(p.cell.x, p.cell.y, y)] == 1:
					top = y
					break
			_tops[p.index] = top
			for y in range(0, top):
				_occ[_i(p.cell.x, p.cell.y, y)] = 1
		var lit := _trace(hero)
		if lit == _lit:
			break
		_lit = lit

	# A pillar under the fox carries it.
	for p in sim.pillars:
		if p.cell.x == hero.x and p.cell.y == hero.z and hero.y >= 1:
			if occ[_i(hero.x, hero.z, hero.y - 1)] != 1 and hero.y <= maxi(p.y_off, p.y_on):
				if _tops[p.index] < 1:
					_dead = true
				else:
					hero.y = _tops[p.index]
					st[0] = node_index(hero)
	if _o(hero.x, hero.z, hero.y) != 0:
		_dead = true

	for dw in sim.dews:
		if dw.node == hero:
			st[F_DEW] |= 1 << dw.index

	# Lanes of the critters that are walking about.
	_danger.clear()
	_lanes.clear()
	for i in sim.critters.size():
		var c: Sim.Critter = sim.critters[i]
		var v := st[F_CRITTER + i]
		var n := c.path.size()
		if v >= n:
			_lanes.append([v - n, v - n])
			continue
		var gy := lane_y[i]
		# A gate that shuts right under a walking critter: nobody can tell on which side it
		# ends up, so no plan may count on that.
		if not _lane_level(c, v, gy):
			_dead = true
		var lo := v
		var hi := v
		while lo > 0 and _lane_open(c, lo - 1, gy):
			lo -= 1
		while hi < n - 1 and _lane_open(c, hi + 1, gy):
			hi += 1
		_lanes.append([lo, hi])
		for j in range(lo, hi + 1):
			_danger[_i(c.path[j].x, c.path[j].y, gy)] = true
	# Standing about where a critter walks only goes well for so long.
	if strict and _danger.has(st[0]):
		_dead = true


## The ground of a lane is where it should be (no gate stands in it, no lift).
func _lane_level(c: Sim.Critter, j: int, gy: int) -> bool:
	var cell := c.path[j]
	if sim.height_at(cell.x, cell.y) == gy:
		return true
	var p := sim.pillar_at(cell)
	return p != null and _tops[p.index] == gy


func _lane_open(c: Sim.Critter, j: int, gy: int) -> bool:
	return _lane_level(c, j, gy) and _o(c.path[j].x, c.path[j].y, gy) == 0


## Between which stops of its lane each critter can walk in a settled state.
func lanes_of(st: PackedInt32Array) -> Array:
	settle(st)
	return _lanes.duplicate(true)


func _trace(hero: Vector3i) -> PackedByteArray:
	var lit := PackedByteArray()
	lit.resize(sim.receptors.size())
	lit.fill(0)
	for e in sim.emitters:
		var cell := e.cell
		var dir := e.dir
		for n in 64:
			cell += dir
			if not _inside(cell.x, cell.y):
				break
			var turned := false
			for m in sim.mirrors:
				if m.cell == cell and m.y == e.y:
					var state := _mirror_state[m.index]
					dir = Vector2i(-dir.y, -dir.x) if state == 0 else Vector2i(dir.y, dir.x)
					turned = true
			if turned:
				continue
			var done := false
			for r in sim.receptors:
				if r.cell == cell and r.y == e.y:
					lit[r.index] = 1
					done = true
			if done:
				break
			if _occ[_i(cell.x, cell.y, e.y)] == 1:
				break
			if hero.x == cell.x and hero.z == cell.y and hero.y == e.y:
				break
	return lit


var _mirror_state := PackedByteArray()


## Everything that can happen next: [[state, cost, action], ...]. Call settle(st) first.
## Fox steps cost 0; every unit move of the spirit costs 1.
func moves(st: PackedInt32Array) -> Array:
	var out: Array = []
	if _dead:
		return out
	var h := node_of(st[0])
	_hero_moves(st, h, out)

	# Touching anything else bursts the bubble round a held critter: not while the fox is
	# standing on it.
	if _on_bubble(st, h):
		_critter_moves(st, h, out)
		return out

	# Stones.
	for i in sim.stones.size():
		if sim.stones[i].twin >= 0 and sim.stones[i].twin < i:
			continue
		for step: int in [-1, 1]:
			var next := st.duplicate()
			if _shift_stone(st, next, h, i, step) and (sim.stones[i].twin < 0 or _shift_stone(st, next, h, sim.stones[i].twin, step)):
				_drop_holds(next, -1)
				out.append([next, 1, ["stone", i, st[F_STONE + i] + step]])

	# Bridges.
	for i in sim.bridges.size():
		var b: Sim.Bridge = sim.bridges[i]
		var rot := st[F_BRIDGE + i]
		var on_deck := h.y == b.y and (Vector2i(h.x, h.z) == b.pivot or b.arm_cells(rot).has(Vector2i(h.x, h.z)))
		for turn: int in [-1, 1]:
			var ok := true
			for cell: Vector2i in sweeps[i][rot][0 if turn < 0 else 1]:
				if _o(cell.x, cell.y, b.y - 1) == 1:
					ok = false
				elif on_deck and _o(cell.x, cell.y, b.y) == 1:
					ok = false
				elif not on_deck and h.x == cell.x and h.z == cell.y and h.y == b.y - 1:
					ok = false
				if not ok:
					break
			if not ok:
				continue
			var next := st.duplicate()
			next[F_BRIDGE + i] = ((rot + turn) % 4 + 4) % 4
			if on_deck and Vector2i(h.x, h.z) != b.pivot:
				var off := Sim.Bridge.rotated(Vector2i(h.x, h.z) - b.pivot, turn)
				var cell2 := b.pivot + off
				if not _inside(cell2.x, cell2.y):
					continue
				next[0] = _i(cell2.x, cell2.y, h.y)
			_drop_holds(next, -1)
			out.append([next, 1, ["bridge", i, turn]])

	# Mirrors.
	for i in sim.mirrors.size():
		var next := st.duplicate()
		next[F_MIRROR + i] = 1 - st[F_MIRROR + i]
		_drop_holds(next, -1)
		out.append([next, 1, ["mirror", i]])

	# Water valve.
	if sim.has_water and not sim.valves.is_empty():
		var now: int = sim.water_levels[st[F_WATER]]
		var then: int = sim.water_levels[1 - st[F_WATER]]
		var ok := true
		var next := st.duplicate()
		next[F_WATER] = 1 - st[F_WATER]
		if sim.is_basin(h.x, h.z):
			var f := sim.height_at(h.x, h.z)
			var on_lily := false
			for l in sim.lilies:
				if l.cell == Vector2i(h.x, h.z) and h.y == maxi(now, f):
					on_lily = true
			if on_lily:
				next[0] = _i(h.x, h.z, maxi(then, f))
			elif h.y < then:
				ok = false
		if ok:
			_drop_holds(next, -1)
			out.append([next, 1, ["valve"]])

	_critter_moves(st, h, out)
	return out


func _on_bubble(st: PackedInt32Array, h: Vector3i) -> bool:
	for i in sim.critters.size():
		var path := sim.critters[i].path
		var v := st[F_CRITTER + i] - path.size()
		if v >= 0 and h == Vector3i(path[v].x, lane_y[i] + 1, path[v].y):
			return true
	return false


func _critter_moves(st: PackedInt32Array, h: Vector3i, out: Array) -> void:
	var on_bubble := _on_bubble(st, h)
	for i in sim.critters.size():
		var c: Sim.Critter = sim.critters[i]
		var n := c.path.size()
		var v := st[F_CRITTER + i]
		if v < n:
			if on_bubble:
				continue
			var gy := lane_y[i]
			for j in range(_lanes[i][0], _lanes[i][1] + 1):
				var cell := c.path[j]
				if h == Vector3i(cell.x, gy, cell.y):
					continue
				var next := st.duplicate()
				_drop_holds(next, -1)
				next[F_CRITTER + i] = n + j
				out.append([next, 1, ["hold", i, j]])
		else:
			var k := v - n
			var cell := c.path[k]
			var gy := lane_y[i]
			var rides := h == Vector3i(cell.x, gy + 1, cell.y)
			for step: int in [-1, 1]:
				var j := k + step
				if j < 0 or j >= n:
					continue
				var to := c.path[j]
				if not _lane_open(c, j, gy):
					continue
				var next := st.duplicate()
				if rides:
					if _o(to.x, to.y, gy + 1) != 0:
						continue
					next[0] = _i(to.x, to.y, gy + 1)
				elif h == Vector3i(to.x, gy, to.y):
					continue
				next[F_CRITTER + i] = n + j
				out.append([next, 1, ["drag", i, j]])
			if not rides:
				var next := st.duplicate()
				next[F_CRITTER + i] = k
				out.append([next, 1, ["release", i]])


## Moves one stone one stop on (from the state "st" into "next"), with the fox if it
## stands on it. False if something is in the way.
func _shift_stone(st: PackedInt32Array, next: PackedInt32Array, h: Vector3i, i: int, step: int) -> bool:
	var s: Sim.Stone = sim.stones[i]
	var k2 := st[F_STONE + i] + step
	if k2 < 0 or k2 >= s.path.size():
		return false
	var here := s.path[k2 - step]
	var to := s.path[k2]
	if _o(to.x, to.z, to.y) == 1:
		return false
	if h == here + Vector3i(0, 1, 0):
		var up := to + Vector3i(0, 1, 0)
		if up != here and _o(up.x, up.z, up.y) != 0:
			return false
		if up.y >= H:
			return false
		next[0] = node_index(up)
	elif h == to:
		return false
	next[F_STONE + i] = k2
	_press_toggle(next, Vector2i(to.x, to.z), to.y)
	return true


func _drop_holds(st: PackedInt32Array, except: int) -> void:
	for i in sim.critters.size():
		var n := sim.critters[i].path.size()
		if i != except and st[F_CRITTER + i] >= n:
			st[F_CRITTER + i] -= n


func _press_toggle(st: PackedInt32Array, cell: Vector2i, y: int) -> void:
	for i in toggles.size():
		var p: Sim.Plate = toggles[i]
		if p.cell == cell and p.y == y:
			st[F_TOGGLE + i] = 1 - st[F_TOGGLE + i]


## Where the fox lands if it steps or drops into column (x, z) at level y.
func _drop(x: int, z: int, y: int) -> int:
	if not _inside(x, z) or _o(x, z, y) != 0:
		return -1
	var yy := y
	while yy > 0 and _o(x, z, yy - 1) == 0:
		yy -= 1
	if yy > 0 and _o(x, z, yy - 1) == 1:
		return yy
	return -1


func _add_hero(st: PackedInt32Array, x: int, z: int, y: int, out: Array, how: String) -> void:
	if y < 1 or y >= H:
		return
	var idx := _i(x, z, y)
	if strict and _danger.has(idx):
		return
	# Stepping onto the lantern's cell ends the level: when the dew matters, not before
	# all of it has been collected.
	if need_dew and Vector3i(x, y, z) == sim.goal and st[F_DEW] != (1 << sim.dews.size()) - 1:
		return
	var next := st.duplicate()
	next[0] = idx
	_press_toggle(next, Vector2i(x, z), y)
	# Into a flower and out of the other one, unless something covers that.
	var flower := sim.portal_at(Vector3i(x, y, z))
	if not flower.is_empty():
		var po: Sim.Portal = flower[0]
		var end: int = 1 - flower[1]
		if _o(po.cells[end].x, po.cells[end].y, po.y[end]) == 0:
			var there := _i(po.cells[end].x, po.cells[end].y, po.y[end])
			if strict and _danger.has(there):
				return
			next[0] = there
	out.append([next, 0, [how, Vector3i(x, y, z)]])


func _hero_moves(st: PackedInt32Array, h: Vector3i, out: Array) -> void:
	var head := _o(h.x, h.z, h.y + 1) == 0
	for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nx := h.x + dir.x
		var nz := h.z + dir.y
		if _inside(nx, nz):
			if head and _surface(nx, nz, h.y + 1):
				_add_hero(st, nx, nz, h.y + 1, out, "up")
			var land := _drop(nx, nz, h.y)
			if land > 0:
				_add_hero(st, nx, nz, land, out, "walk" if land == h.y else "down")
		# One-cell gap.
		var fx := h.x + dir.x * 2
		var fz := h.z + dir.y * 2
		if head and _inside(fx, fz) and _o(nx, nz, h.y) == 0 and _o(nx, nz, h.y + 1) == 0:
			if strict and _danger.has(_i(nx, nz, h.y)):
				continue
			# A gate that the fox itself holds open (it stands on a plate) shuts while the
			# fox is in the air: no leaping onto pillars from a plate.
			if _on_plate(h) and sim.pillar_at(Vector2i(fx, fz)) != null:
				continue
			var land2 := _drop(fx, fz, h.y)
			# Only worth a jump if the cell in between cannot simply be walked, or if
			# stepping on it does something (a flower, or a switch).
			var plain := _surface(nx, nz, h.y) and sim.portal_at(Vector3i(nx, h.y, nz)).is_empty() and not _on_toggle(nx, nz, h.y)
			if land2 > 0 and not plain:
				_add_hero(st, fx, fz, land2, out, "leap")
			if _surface(fx, fz, h.y + 1) and _o(nx, nz, h.y + 2) == 0:
				_add_hero(st, fx, fz, h.y + 1, out, "leap")
	if sim.springs.size() > 0:
		_spring_moves(st, h, out)
	if strict:
		return
	# Things only a nimble player does: diagonal steps and leaps.
	for dx: int in [-2, -1, 1, 2]:
		for dz: int in [-2, -1, 1, 2]:
			var tx := h.x + dx
			var tz := h.z + dz
			if not _inside(tx, tz):
				continue
			var sx := signi(dx)
			var sz := signi(dz)
			var open := _air_way(h, tx, tz, head)
			if not open:
				continue
			if head and _surface(tx, tz, h.y + 1):
				_add_hero(st, tx, tz, h.y + 1, out, "leap")
			var land := _drop(tx, tz, h.y)
			if land > 0:
				_add_hero(st, tx, tz, land, out, "leap")


## Off a mushroom: up to three blocks high, onto the next cell; or straight up and down
## again, for the dew that hangs above it. A nimble player also clears a gap on the way or
## leaves cornerwise.
func _spring_moves(st: PackedInt32Array, h: Vector3i, out: Array) -> void:
	var spring := sim.spring_at(Vector2i(h.x, h.z))
	if spring == null or spring.y != h.y:
		return
	var room := 0
	while room < 3 and _o(h.x, h.z, h.y + room + 1) == 0:
		room += 1
	var bits := st[F_DEW]
	for dw in sim.dews:
		if dw.node.x == h.x and dw.node.z == h.z and dw.node.y > h.y and dw.node.y <= h.y + room:
			bits |= 1 << dw.index
	if bits != st[F_DEW]:
		var next := st.duplicate()
		next[F_DEW] = bits
		out.append([next, 0, ["bounce", h]])
	for up in range(2, room + 1):
		var y := h.y + up
		for dx in range(-2, 3):
			for dz in range(-2, 3):
				var far := absi(dx) + absi(dz)
				if far == 0 or (strict and far > 1):
					continue
				if not _surface(h.x + dx, h.z + dz, y):
					continue
				if far > 1 and not _air_way(Vector3i(h.x, y, h.z), h.x + dx, h.z + dz, true):
					continue
				_add_hero(st, h.x + dx, h.z + dz, y, out, "spring")


## Loose rules: can the fox get through the air from its cell to the cell (tx, tz), up
## to two cells away in each direction? It may bend its jump, but it cannot squeeze
## between two walls that only meet at a corner: so there must be a chain of free cells,
## each next to the one before, leading to a side of the target cell.
func _air_way(h: Vector3i, tx: int, tz: int, head: bool) -> bool:
	var sx := signi(tx - h.x)
	var sz := signi(tz - h.z)
	var nx := absi(tx - h.x)
	var nz := absi(tz - h.z)
	if nx + nz > 2 and not head:
		return false
	var reach := {}
	reach[Vector2i(0, 0)] = true
	for i in range(0, nx + 1):
		for j in range(0, nz + 1):
			if i == 0 and j == 0:
				continue
			var from_side: bool = reach.get(Vector2i(i - 1, j), false) or reach.get(Vector2i(i, j - 1), false)
			if i == nx and j == nz:
				return from_side
			var x := h.x + i * sx
			var z := h.z + j * sz
			reach[Vector2i(i, j)] = from_side and _o(x, z, h.y) == 0 and (_o(x, z, h.y + 1) == 0 or nx + nz <= 2)
	return false


func _on_toggle(x: int, z: int, y: int) -> bool:
	for p: Sim.Plate in toggles:
		if p.cell.x == x and p.cell.y == z and p.y == y:
			return true
	return false


func _on_plate(h: Vector3i) -> bool:
	for p in sim.plates:
		if p.cell.x == h.x and p.cell.y == h.z and p.y == h.y:
			return true
	return false


func is_goal(st: PackedInt32Array) -> bool:
	if node_of(st[0]) != sim.goal:
		return false
	return not need_dew or st[F_DEW] == (1 << sim.dews.size()) - 1


## Shortest solution by number of spirit moves. Returns
## {ok, cost, steps: [action...], keys: [state key after each step], states, capped}.
## Every step is an action as produced by moves(); fox steps carry the node to walk to.
func solve(max_states := 400000) -> Dictionary:
	var first := start_state()
	var dist := {}
	var parent := {}
	var done := {}
	var k0 := key(first)
	dist[k0] = 0
	var layer: Array = [k0]
	var cost := 0
	var found := -1
	var count := 0
	var capped := false
	while not layer.is_empty() and found < 0 and not capped:
		var next_layer: Array = []
		var i := 0
		while i < layer.size():
			var k: int = layer[i]
			i += 1
			if done.has(k):
				continue
			done[k] = true
			count += 1
			if count > max_states:
				capped = true
				break
			var st := unkey(k)
			_load_mirrors(st)
			settle(st)
			if is_goal(st) and not _dead:
				found = k
				break
			for mv: Array in moves(st):
				var nk := key(mv[0])
				var nd: int = cost + mv[1]
				if not dist.has(nk) or nd < dist[nk]:
					dist[nk] = nd
					parent[nk] = [k, mv[2]]
					if mv[1] == 0:
						layer.append(nk)
					else:
						next_layer.append(nk)
		if found < 0:
			layer = next_layer
			cost += 1
	var steps: Array = []
	var keys: Array = []
	if found >= 0:
		var k := found
		while parent.has(k) and k != k0:
			steps.append(parent[k][1])
			keys.append(k)
			k = parent[k][0]
		steps.reverse()
		keys.reverse()
	return {"ok": found >= 0, "cost": cost if found >= 0 else -1, "steps": steps, "keys": keys, "states": count, "capped": capped}


func _load_mirrors(st: PackedInt32Array) -> void:
	_mirror_state.resize(sim.mirrors.size())
	for i in sim.mirrors.size():
		_mirror_state[i] = st[F_MIRROR + i]


## Counts the reachable states from which the goal can no longer be reached (ignoring
## dew). Returns {states, stuck, capped, example}.
func dead_ends(max_states := 150000) -> Dictionary:
	var keep := need_dew
	need_dew = false
	var first := key(start_state())
	var seen := {first: true}
	var queue: Array = [first]
	var back := {}
	var goals: Array = []
	var i := 0
	var capped := false
	while i < queue.size():
		var k: int = queue[i]
		i += 1
		if i > max_states:
			capped = true
			break
		var st := unkey(k)
		_load_mirrors(st)
		settle(st)
		if _dead:
			continue
		if is_goal(st):
			goals.append(k)
		# A corrected state (fox lifted by a pillar) is the same place as its raw key.
		var real := key(st)
		if real != k:
			if not back.has(real):
				back[real] = []
			back[real].append(k)
			if not back.has(k):
				back[k] = []
			back[k].append(real)
		for mv: Array in moves(st):
			var nk := key(mv[0])
			if not back.has(nk):
				back[nk] = []
			back[nk].append(k)
			if not seen.has(nk):
				seen[nk] = true
				queue.append(nk)
	need_dew = keep
	var good := {}
	var stack: Array = goals.duplicate()
	for g in goals:
		good[g] = true
	while not stack.is_empty():
		var k: int = stack.pop_back()
		for prev: int in back.get(k, []):
			if not good.has(prev):
				good[prev] = true
				stack.append(prev)
	var stuck := 0
	var example := -1
	if not capped:
		for k: int in seen:
			if not good.has(k):
				var st := unkey(k)
				_load_mirrors(st)
				settle(st)
				if not _dead:
					stuck += 1
					if example < 0:
						example = k
	return {"states": seen.size(), "stuck": stuck, "capped": capped, "example": example}
