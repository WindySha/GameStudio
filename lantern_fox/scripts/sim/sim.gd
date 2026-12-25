extends RefCounted
## The world of one island and all its rules, with no drawing at all: the screen only
## shows what happens here, and the test bot can run it thousands of times faster than
## real time.
##
## Space: cell (x, z) covers x..x+1 and z..z+1; z grows towards the camera; y is up and
## heights are whole numbers. The fox is a small cylinder that walks, jumps one block up
## and across one-cell gaps. The spirit (the player's hand) may move rune stones along
## their rails, turn bridges, flip mirrors, turn the water valve and hold critters still.
##
## Call step() at a fixed rate; afterwards "events" lists what happened in that tick
## (for sounds and effects).

# ----------------------------------------------------------------- tuning
const R := 0.27                 ## fox body radius
const HERO_H := 0.8
const STEP := 0.32              ## ledges this low are simply walked onto / snapped onto
const EDGE := 0.12              ## the fox may stand this far out over an edge
const SPEED := 3.0
const AIR_SPEED := 2.8
const ACCEL := 30.0
const AIR_ACCEL := 24.0             ## enough to clear a gap from a standing start at the edge
const JUMP_V := 8.8             ## apex 1.1: one block up, never two
const SPRING_V := 14.9          ## off a spring mushroom, apex 3.15: three blocks up
const GRAVITY := 35.2
const AIR_REACH := 1.3          ## furthest the fox travels sideways in one jump or fall
const COYOTE := 0.08
const JUMP_BUFFER := 0.12
const STONE_SPEED := 6.0
const PILLAR_SPEED := 6.0
const BRIDGE_TIME := 0.5
const WATER_SPEED := 1.3
const CRITTER_SPEED := 1.1
const CRITTER_DRAG := 4.5
const FREEZE_TIME := 3.0
const BEAM_H := 0.5
const DECK := 0.55              ## thickness of a bridge deck
const BLOCK_H := 2              ## mirrors, crystals and the like are too tall to climb
const VOID := -100.0
const CHANNELS := 5

enum { K_STONE, K_PILLAR, K_BRIDGE, K_BLOCK, K_CRITTER, K_LILY }
enum { ALIVE, GONE }

const DIRS := {
	"E": Vector3i(1, 0, 0), "W": Vector3i(-1, 0, 0), "S": Vector3i(0, 0, 1),
	"N": Vector3i(0, 0, -1), "U": Vector3i(0, 1, 0), "D": Vector3i(0, -1, 0),
}


class Box:
	var lo := Vector3.ZERO
	var hi := Vector3.ZERO
	var kind := 0
	## Which stone, pillar, bridge... of its kind this box belongs to.
	var index := -1
	var active := true
	## A soft box stops stones but not the fox (a critter that is walking about).
	var soft := false
	## How far it moved in this tick: whoever stands on it moves along.
	var delta := Vector3.ZERO


class Stone:
	var index := 0
	var path: Array[Vector3i] = []
	var t := 0.0
	var goal := 0.0
	var held := false
	var stuck := 0.0
	var moving := false
	var blocked := false
	var last_node := 0
	## The other half of a pair of twin stones (-1 = a stone on its own). Both always stand
	## at the same stop of their own rails; the one with the lower index does the thinking.
	var twin := -1
	var box: Box

	func pos_at(v: float) -> Vector3:
		var i := clampi(int(floor(v)), 0, path.size() - 1)
		var j := mini(i + 1, path.size() - 1)
		return Vector3(path[i]).lerp(Vector3(path[j]), v - i)

	func pos() -> Vector3:
		return pos_at(t)


class Plate:
	var index := 0
	var cell := Vector2i.ZERO
	var y := 0
	var channel := 0
	var toggle := false
	var pressed := false
	var on := false


class Pillar:
	var index := 0
	var cell := Vector2i.ZERO
	var y_off := 0
	var y_on := 0
	var channel := 0
	var top := 0.0
	var moving := false
	var box: Box


class Bridge:
	var index := 0
	var pivot := Vector2i.ZERO
	var y := 0
	var arms: Array[Vector2i] = []
	var rot := 0
	## -1 when at rest, otherwise 0..1 through the current quarter turn.
	var anim := -1.0
	var turn := 1
	var carries_hero := false
	var boxes: Array[Box] = []

	func arm_cells(r: int) -> Array[Vector2i]:
		var out: Array[Vector2i] = []
		for a in arms:
			out.append(pivot + rotated(a, r))
		return out

	static func rotated(a: Vector2i, r: int) -> Vector2i:
		match ((r % 4) + 4) % 4:
			1:
				return Vector2i(-a.y, a.x)
			2:
				return Vector2i(-a.x, -a.y)
			3:
				return Vector2i(a.y, -a.x)
		return a

	## Angle shown on screen, in quarter turns (fractional while turning).
	func shown_rot() -> float:
		if anim < 0.0:
			return float(rot)
		var k := anim * anim * (3.0 - 2.0 * anim)
		return float(rot) + turn * k


class Mirror:
	var index := 0
	var cell := Vector2i.ZERO
	var y := 0
	## 0 = "/" (east <-> north), 1 = "\" (east <-> south), seen from above.
	var state := 0
	var box: Box


class Emitter:
	var index := 0
	var cell := Vector2i.ZERO
	var y := 0
	var dir := Vector2i.RIGHT
	var box: Box


class Receptor:
	var index := 0
	var cell := Vector2i.ZERO
	var y := 0
	var channel := 0
	var lit := false
	var box: Box


class Critter:
	var index := 0
	var path: Array[Vector2i] = []
	var s := 0.0
	var dir := 1
	var goal := 0.0
	var held := false
	var frozen := 0.0
	var y := 0.0
	var box: Box

	func xz() -> Vector2:
		var i := clampi(int(floor(s)), 0, path.size() - 1)
		var j := mini(i + 1, path.size() - 1)
		return (Vector2(path[i]).lerp(Vector2(path[j]), s - i)) + Vector2(0.5, 0.5)

	func solid() -> bool:
		return held or frozen > 0.0


class Valve:
	var index := 0
	var cell := Vector2i.ZERO
	var y := 0
	var box: Box


class Lily:
	var cell := Vector2i.ZERO
	var floor_y := 0
	var box: Box


## A mushroom level with the ground: a jump that starts on it goes three blocks up.
class Spring:
	var index := 0
	var cell := Vector2i.ZERO
	var y := 0


## Two flowers. Whoever steps into the middle of one comes out of the other, and has to
## leave that one before it works again.
class Portal:
	var index := 0
	var cells: Array[Vector2i] = []
	var y: Array[int] = []
	var armed := true
	var refused := false


class Dew:
	var index := 0
	var pos := Vector3.ZERO
	var node := Vector3i.ZERO
	var taken := false


class Hero:
	var pos := Vector3.ZERO
	var vel := Vector3.ZERO
	var heading := 0.0
	var grounded := true
	var ground: Box
	var coyote := 0.0
	var jump_buffer := 0.0
	var air_travel := 0.0
	var state := ALIVE
	var timer := 0.0
	var invuln := 0.0
	var carrier: Bridge
	var landed := 0.0
	var safe: Array[Vector3] = []


# ----------------------------------------------------------------- the level
var data: Dictionary
var w := 0
var d := 0
var top_y := 0
## Walkable top of each cell (0 = nothing there).
var height := PackedInt32Array()
## Collision height (a tree or rock makes the cell taller than its ground).
var solid_h := PackedInt32Array()
## 1 = this cell holds water.
var basin := PackedByteArray()
var marks: Array[String] = []

var stones: Array[Stone] = []
var plates: Array[Plate] = []
var pillars: Array[Pillar] = []
var bridges: Array[Bridge] = []
var mirrors: Array[Mirror] = []
var emitters: Array[Emitter] = []
var receptors: Array[Receptor] = []
var critters: Array[Critter] = []
var valves: Array[Valve] = []
var lilies: Array[Lily] = []
var springs: Array[Spring] = []
var portals: Array[Portal] = []
var dews: Array[Dew] = []
var boxes: Array[Box] = []

var channel_on := PackedByteArray()
var channel_used := PackedByteArray()
var water_levels: Array[int] = [0, 0]
var water_idx := 0
## Current water level (the surface is drawn a little below it).
var water := 0.0
var has_water := false
## Light beams of this tick: [from, to, hit_kind] with hit_kind 0 = fades out,
## 1 = stopped by something, 2 = mirror, 3 = crystal.
var beams: Array = []

var start := Vector3i.ZERO
var goal := Vector3i.ZERO
var hero := Hero.new()
var time := 0.0
var won := false
var win_time := 0.0
var dew_count := 0
var falls := 0
## How often the fox has gone through a flower.
var warps := 0
var events: Array = []

var _held_kind := -1
var _held_index := -1
var _sup_top := VOID
var _sup_box: Box


func load_level(level: Dictionary) -> void:
	data = level
	var rows: Array = level.h
	d = rows.size()
	w = (rows[0] as String).length()
	height.resize(w * d)
	solid_h.resize(w * d)
	basin.resize(w * d)
	marks.clear()
	var mrows: Array = level.get("m", [])
	for z in d:
		var row: String = rows[z]
		assert(row.length() == w, "row %d of the height map has the wrong length" % z)
		var mrow: String = mrows[z] if z < mrows.size() else ""
		mrow = mrow.rpad(w, ".")
		assert(mrow.length() == w, "row %d of the marks has the wrong length" % z)
		marks.append(mrow)
		for x in w:
			var ch := row[x]
			var h := 0 if ch == "." else int(ch)
			height[x + z * w] = h
			solid_h[x + z * w] = h
			basin[x + z * w] = 0
			top_y = maxi(top_y, h)
	channel_on.resize(CHANNELS)
	channel_used.resize(CHANNELS)
	channel_on.fill(0)
	channel_used.fill(0)
	var water_spec: Array = level.get("water", [])
	if water_spec.size() >= 2:
		has_water = true
		water_levels = [int(water_spec[0]), int(water_spec[1])]
		water_idx = int(level.get("water_at", 0))
		water = float(water_levels[water_idx])

	for z in d:
		for x in w:
			var mark := marks[z][x]
			var h := height[x + z * w]
			match mark:
				"S":
					start = Vector3i(x, h, z)
				"L":
					goal = Vector3i(x, h, z)
				"d":
					_add_dew(Vector3i(x, h, z))
				"T", "R":
					# Nobody climbs a tree, not even off a mushroom.
					solid_h[x + z * w] = h + 12
				"w":
					basin[x + z * w] = 1
				"l":
					basin[x + z * w] = 1
					var lily := Lily.new()
					lily.cell = Vector2i(x, z)
					lily.floor_y = h
					lily.box = _new_box(K_LILY, lilies.size())
					lilies.append(lily)

	for spec: Dictionary in level.get("objects", []):
		match spec.t:
			"stone":
				var s := Stone.new()
				s.index = stones.size()
				var p := Vector3i(spec.from[0], spec.from[1], spec.from[2])
				s.path.append(p)
				for step in (spec.moves as String):
					p += DIRS[step]
					s.path.append(p)
				s.t = float(spec.get("at", 0))
				s.goal = s.t
				s.last_node = int(s.t)
				s.box = _new_box(K_STONE, s.index)
				stones.append(s)
				if spec.get("twin", false):
					s.twin = s.index - 1
					stones[s.index - 1].twin = s.index
			"plate":
				var pl := Plate.new()
				pl.index = plates.size()
				pl.cell = Vector2i(spec.x, spec.z)
				pl.y = height_at(spec.x, spec.z)
				pl.channel = spec.ch
				pl.toggle = spec.get("toggle", false)
				plates.append(pl)
				channel_used[pl.channel] = 1
			"pillar":
				var pi := Pillar.new()
				pi.index = pillars.size()
				pi.cell = Vector2i(spec.x, spec.z)
				var ground := height_at(spec.x, spec.z)
				# Over open sky a sunk pillar waits at the foot of the island: too low to
				# stand on or to be in anybody's way, but in plain sight.
				var low := ground if ground > 0 else 0
				if spec.mode == "gate":
					pi.y_on = low
					pi.y_off = ground + int(spec.get("rise", 2))
				else:
					pi.y_off = low
					pi.y_on = int(spec.to)
				pi.channel = spec.ch
				pi.top = float(pi.y_off)
				pi.box = _new_box(K_PILLAR, pi.index)
				pillars.append(pi)
				# The pillar is the ground of its cell.
				height[spec.x + spec.z * w] = 0
				solid_h[spec.x + spec.z * w] = 0
			"bridge":
				var b := Bridge.new()
				b.index = bridges.size()
				b.pivot = Vector2i(spec.x, spec.z)
				b.y = spec.y
				for a: Array in spec.arms:
					b.arms.append(Vector2i(a[0], a[1]))
				b.rot = spec.get("rot", 0)
				for i in b.arms.size() + 1:
					b.boxes.append(_new_box(K_BRIDGE, b.index))
				bridges.append(b)
			"mirror":
				var m := Mirror.new()
				m.index = mirrors.size()
				m.cell = Vector2i(spec.x, spec.z)
				m.y = height_at(spec.x, spec.z)
				m.state = spec.get("s", 0)
				m.box = _block_box(m.cell, m.y)
				mirrors.append(m)
			"emitter":
				var e := Emitter.new()
				e.index = emitters.size()
				e.cell = Vector2i(spec.x, spec.z)
				e.y = height_at(spec.x, spec.z)
				var dv: Vector3i = DIRS[spec.dir]
				e.dir = Vector2i(dv.x, dv.z)
				e.box = _block_box(e.cell, e.y)
				emitters.append(e)
			"receptor":
				var rc := Receptor.new()
				rc.index = receptors.size()
				rc.cell = Vector2i(spec.x, spec.z)
				rc.y = height_at(spec.x, spec.z)
				rc.channel = spec.ch
				rc.box = _block_box(rc.cell, rc.y)
				receptors.append(rc)
				channel_used[rc.channel] = 1
			"critter":
				var c := Critter.new()
				c.index = critters.size()
				var cp := Vector2i(spec.from[0], spec.from[1])
				c.path.append(cp)
				for step in (spec.moves as String):
					var dv2: Vector3i = DIRS[step]
					cp += Vector2i(dv2.x, dv2.z)
					c.path.append(cp)
				c.s = float(spec.get("at", 0))
				c.goal = c.s
				c.box = _new_box(K_CRITTER, c.index)
				c.box.soft = true
				critters.append(c)
			"valve":
				var v := Valve.new()
				v.index = valves.size()
				v.cell = Vector2i(spec.x, spec.z)
				v.y = height_at(spec.x, spec.z)
				v.box = _block_box(v.cell, v.y)
				valves.append(v)
			"spring":
				var sp := Spring.new()
				sp.index = springs.size()
				sp.cell = Vector2i(spec.x, spec.z)
				sp.y = height_at(spec.x, spec.z)
				springs.append(sp)
			"portal":
				var po := Portal.new()
				po.index = portals.size()
				for at: Array in [spec.a, spec.b]:
					po.cells.append(Vector2i(at[0], at[1]))
					po.y.append(height_at(at[0], at[1]))
				portals.append(po)
			"dew":
				_add_dew(Vector3i(spec.x, spec.y, spec.z))
			_:
				assert(false, "unknown object type " + str(spec.t))

	for s in stones:
		_place_stone_box(s)
	for b in bridges:
		_place_bridge_boxes(b)
	for c in critters:
		_place_critter(c)
	_place_lilies()
	hero.pos = Vector3(start.x + 0.5, start.y, start.z + 0.5)
	hero.safe.append(hero.pos)
	_update_signals(true)
	for p in pillars:
		p.top = float(p.y_on if channel_on[p.channel] else p.y_off)
		p.box.lo = Vector3(p.cell.x, VOID, p.cell.y)
		p.box.hi = Vector3(p.cell.x + 1, p.top, p.cell.y + 1)
	_update_signals(true)
	events.clear()


func _add_dew(node: Vector3i) -> void:
	var dw := Dew.new()
	dw.index = dews.size()
	dw.node = node
	dw.pos = Vector3(node.x + 0.5, node.y + 0.5, node.z + 0.5)
	dews.append(dw)


func _new_box(kind: int, index: int) -> Box:
	var b := Box.new()
	b.kind = kind
	b.index = index
	boxes.append(b)
	return b


func _block_box(cell: Vector2i, y: int) -> Box:
	var b := _new_box(K_BLOCK, -1)
	b.lo = Vector3(cell.x, y, cell.y)
	b.hi = Vector3(cell.x + 1, y + BLOCK_H, cell.y + 1)
	return b


func in_map(x: int, z: int) -> bool:
	return x >= 0 and z >= 0 and x < w and z < d


func height_at(x: int, z: int) -> int:
	if not in_map(x, z):
		return 0
	return height[x + z * w]


func solid_at(x: int, z: int) -> float:
	if not in_map(x, z):
		return VOID
	var h := solid_h[x + z * w]
	return float(h) if h > 0 else VOID


func is_basin(x: int, z: int) -> bool:
	return in_map(x, z) and basin[x + z * w] == 1


func mark_at(x: int, z: int) -> String:
	if not in_map(x, z):
		return "."
	return marks[z][x]


func pillar_at(cell: Vector2i) -> Pillar:
	for p in pillars:
		if p.cell == cell:
			return p
	return null


func spring_at(cell: Vector2i) -> Spring:
	for sp in springs:
		if sp.cell == cell:
			return sp
	return null


## The flower on a node (x, y, z): [portal, which end] or [].
func portal_at(node: Vector3i) -> Array:
	for po in portals:
		for i in 2:
			if po.cells[i] == Vector2i(node.x, node.z) and po.y[i] == node.y:
				return [po, i]
	return []


## Height of the ground a critter walks on in this cell.
func floor_at(cell: Vector2i) -> float:
	var p := pillar_at(cell)
	if p != null:
		return p.top
	return float(height_at(cell.x, cell.y))


func water_surface() -> float:
	return water - 0.18


func is_settled() -> bool:
	for s in stones:
		if s.held or absf(s.t - s.goal) > 0.001:
			return false
	for p in pillars:
		if absf(p.top - float(p.y_on if channel_on[p.channel] else p.y_off)) > 0.001 and not _pillar_jammed(p):
			return false
	for b in bridges:
		if b.anim >= 0.0:
			return false
	if has_water and absf(water - water_levels[water_idx]) > 0.001:
		return false
	return true


# ----------------------------------------------------------------- the spirit's hand

func held_kind() -> int:
	return _held_kind


func held_index() -> int:
	return _held_index


## The stone itself and its twin, if it has one.
func _pair(i: int) -> Array[Stone]:
	var out: Array[Stone] = [stones[i]]
	if stones[i].twin >= 0:
		out.append(stones[stones[i].twin])
	return out


func grab_stone(i: int) -> void:
	release()
	for s in _pair(i):
		s.held = true
		s.goal = s.t
	_held_kind = K_STONE
	_held_index = i
	events.append(["grab", K_STONE, i])


func drag_stone(i: int, t: float) -> void:
	for s in _pair(i):
		if s.held:
			s.goal = clampf(t, 0.0, s.path.size() - 1.0)


func grab_critter(i: int) -> void:
	release()
	var c := critters[i]
	c.held = true
	c.goal = c.s
	c.frozen = 0.0
	_held_kind = K_CRITTER
	_held_index = i
	events.append(["freeze", i])


func drag_critter(i: int, s: float) -> void:
	var c := critters[i]
	if c.held:
		c.goal = clampf(s, 0.0, c.path.size() - 1.0)


func release() -> void:
	if _held_kind == K_STONE:
		for s in _pair(_held_index):
			s.held = false
			s.goal = roundf(s.t)
		events.append(["release", K_STONE, _held_index])
	elif _held_kind == K_CRITTER:
		var c := critters[_held_index]
		c.held = false
		c.frozen = FREEZE_TIME
		c.goal = roundf(c.s)
		events.append(["release", K_CRITTER, _held_index])
	_held_kind = -1
	_held_index = -1


## Quarter turn of a bridge: turn = +1 (clockwise seen from above) or -1.
func turn_bridge(i: int, turn: int) -> bool:
	var b := bridges[i]
	if b.anim >= 0.0:
		return false
	var rides := hero.state == ALIVE and hero.grounded and hero.ground != null and hero.ground.kind == K_BRIDGE and hero.ground.index == b.index
	if not _bridge_can_turn(b, turn, rides):
		events.append(["blocked", K_BRIDGE, i])
		return false
	b.anim = 0.0
	b.turn = turn
	b.carries_hero = rides
	for box in b.boxes:
		box.active = false
	if rides:
		hero.carrier = b
		hero.vel = Vector3.ZERO
	events.append(["bridge", i])
	return true


func flip_mirror(i: int) -> void:
	mirrors[i].state = 1 - mirrors[i].state
	events.append(["mirror", i])


func turn_valve() -> void:
	if not has_water:
		return
	water_idx = 1 - water_idx
	events.append(["water", water_idx])


# ----------------------------------------------------------------- one tick

## move: (x, z) direction the player pushes, length 0..1. jump: pressed in this tick.
func step(dt: float, move: Vector2, jump: bool) -> void:
	time += dt
	if won:
		win_time += dt
	_move_stones(dt)
	_move_bridges(dt)
	_update_signals(false)
	_move_pillars(dt)
	_move_water(dt)
	_move_critters(dt)
	_move_hero(dt, move, jump)


func take_events() -> Array:
	var out := events
	events = []
	return out


# ----------------------------------------------------------------- stones

func _place_stone_box(s: Stone) -> void:
	var p := s.pos()
	s.box.lo = p
	s.box.hi = p + Vector3.ONE


func _move_stones(dt: float) -> void:
	for s in stones:
		s.box.delta = Vector3.ZERO
		s.blocked = false
	for first in stones:
		if first.twin >= 0 and first.twin < first.index:
			continue
		_move_pair(_pair(first.index), dt)


## One stone, or two twins that only ever move together.
func _move_pair(pair: Array[Stone], dt: float) -> void:
	var s := pair[0]
	var gap := s.goal - s.t
	if absf(gap) < 0.0005:
		for one in pair:
			one.t = one.goal
			if one.moving and not one.held:
				one.moving = false
				events.append(["stone_stop", one.index])
			one.stuck = 0.0
		return
	var dir := 1 if gap > 0.0 else -1
	var next := (int(floor(s.t + 0.0001)) + 1) if dir > 0 else (int(ceil(s.t - 0.0001)) - 1)
	next = clampi(next, 0, s.path.size() - 1)
	var new_t := s.t + dir * minf(absf(gap), STONE_SPEED * dt)
	if dir > 0:
		new_t = minf(new_t, float(next))
	else:
		new_t = maxf(new_t, float(next))
	var ok := true
	for one in pair:
		var rides := hero.state == ALIVE and hero.ground == one.box and hero.grounded
		if not _stone_node_free(one, next, rides):
			ok = false
		elif rides and _hero_blocked(hero.pos + one.pos_at(new_t) - one.pos(), one.box):
			ok = false
	if not ok:
		s.stuck += dt
		for one in pair:
			one.blocked = true
			if not one.held and s.stuck > 0.2:
				# Cannot get there: settle on the node behind instead.
				one.goal = floorf(one.t + 0.0001) if dir > 0 else ceilf(one.t - 0.0001)
		if not s.held and s.stuck > 0.2:
			s.stuck = 0.0
		elif s.held and s.stuck > 0.05 and s.stuck - dt <= 0.05:
			events.append(["blocked", K_STONE, s.index])
		return
	s.stuck = 0.0
	for one in pair:
		var before := one.pos()
		one.t = new_t
		one.moving = true
		_place_stone_box(one)
		one.box.delta = one.pos() - before
		var near := int(roundf(one.t))
		if near != one.last_node and absf(one.t - near) < 0.1:
			one.last_node = near
			if one == s:
				events.append(["stone_tick", s.index])


func _stone_node_free(s: Stone, node: int, rides: bool) -> bool:
	var p := Vector3(s.path[node])
	var lo := p + Vector3(0.02, 0.02, 0.02)
	var hi := p + Vector3(0.98, 0.98, 0.98)
	if solid_at(s.path[node].x, s.path[node].z) > lo.y:
		return false
	for b in boxes:
		if b == s.box or not b.active:
			continue
		if b.lo.x < hi.x and b.hi.x > lo.x and b.lo.y < hi.y and b.hi.y > lo.y and b.lo.z < hi.z and b.hi.z > lo.z:
			return false
	if not rides and hero.state == ALIVE:
		if hero.pos.y < hi.y and hero.pos.y + HERO_H > lo.y and _circle_hits(hero.pos, lo.x, lo.z, hi.x, hi.z):
			return false
	return true


# ----------------------------------------------------------------- bridges

func _place_bridge_boxes(b: Bridge) -> void:
	var cells := b.arm_cells(b.rot)
	cells.append(b.pivot)
	for i in cells.size():
		var box := b.boxes[i]
		box.lo = Vector3(cells[i].x, b.y - DECK, cells[i].y)
		box.hi = Vector3(cells[i].x + 1, b.y, cells[i].y + 1)
		box.active = true


## Cells an arm passes over during a quarter turn (destination included).
func bridge_sweep(b: Bridge, turn: int) -> Array[Vector2i]:
	var seen := {}
	var out: Array[Vector2i] = []
	var own := b.arm_cells(b.rot)
	var c := Vector2(b.pivot) + Vector2(0.5, 0.5)
	for a in b.arms:
		var base := Vector2(Bridge.rotated(a, b.rot))
		for i in range(1, 9):
			var ang := turn * PI * 0.5 * i / 8.0
			for corner: Vector2 in [Vector2(0, 0), Vector2(0.4, 0.4), Vector2(-0.4, 0.4), Vector2(0.4, -0.4), Vector2(-0.4, -0.4)]:
				var p := c + (base + corner).rotated(ang)
				var cell := Vector2i(floori(p.x), floori(p.y))
				if cell == b.pivot or seen.has(cell) or own.has(cell):
					continue
				seen[cell] = true
				out.append(cell)
	return out


func _bridge_can_turn(b: Bridge, turn: int, rides: bool) -> bool:
	for cell in bridge_sweep(b, turn):
		var lo := Vector3(cell.x + 0.02, b.y - 1.0 + 0.02, cell.y + 0.02)
		var hi := Vector3(cell.x + 0.98, b.y - 0.02, cell.y + 0.98)
		if rides:
			hi.y = b.y + HERO_H
		if solid_at(cell.x, cell.y) > lo.y:
			return false
		for box in boxes:
			if not box.active or (box.kind == K_BRIDGE and box.index == b.index):
				continue
			if box.lo.x < hi.x and box.hi.x > lo.x and box.lo.y < hi.y and box.hi.y > lo.y and box.lo.z < hi.z and box.hi.z > lo.z:
				return false
		if not rides and hero.state == ALIVE:
			if hero.pos.y < hi.y and hero.pos.y + HERO_H > lo.y and _circle_hits(hero.pos, lo.x, lo.z, hi.x, hi.z):
				return false
	return true


func _move_bridges(dt: float) -> void:
	for b in bridges:
		if b.anim < 0.0:
			continue
		var before := b.shown_rot()
		b.anim = minf(1.0, b.anim + dt / BRIDGE_TIME)
		var da := (b.shown_rot() - before) * PI * 0.5
		if b.carries_hero and hero.state == ALIVE:
			var c := Vector2(b.pivot) + Vector2(0.5, 0.5)
			var rel := (Vector2(hero.pos.x, hero.pos.z) - c).rotated(da)
			hero.pos.x = c.x + rel.x
			hero.pos.z = c.y + rel.y
			hero.heading -= da
		if b.anim >= 1.0:
			b.rot = ((b.rot + b.turn) % 4 + 4) % 4
			b.anim = -1.0
			_place_bridge_boxes(b)
			if b.carries_hero:
				b.carries_hero = false
				hero.carrier = null
				hero.ground = null
				hero.grounded = true
			events.append(["bridge_stop", b.index])


# ----------------------------------------------------------------- plates, beams, channels

func _plate_pressed(p: Plate) -> bool:
	var cx := p.cell.x + 0.5
	var cz := p.cell.y + 0.5
	if hero.state == ALIVE and hero.grounded and hero.carrier == null:
		# Well inside the cell: brushing its edge on the way past does not count.
		if absf(hero.pos.x - cx) < 0.36 and absf(hero.pos.z - cz) < 0.36 and absf(hero.pos.y - p.y) < 0.2:
			return true
	for s in stones:
		if s.box.lo.y > p.y - 0.06 and s.box.lo.y < p.y + 0.25:
			if absf(s.box.lo.x + 0.5 - cx) < 0.4 and absf(s.box.lo.z + 0.5 - cz) < 0.4:
				return true
	for c in critters:
		var q := c.xz()
		if absf(q.x - cx) < 0.4 and absf(q.y - cz) < 0.4 and absf(c.y - p.y) < 0.2:
			return true
	return false


func _update_signals(quiet: bool) -> void:
	for p in plates:
		var was := p.pressed
		p.pressed = _plate_pressed(p)
		if p.pressed and not was:
			if p.toggle and not quiet:
				p.on = not p.on
			if not quiet:
				events.append(["plate_on", p.index])
		elif was and not p.pressed and not quiet:
			events.append(["plate_off", p.index])
	_trace_beams(quiet)
	for ch in CHANNELS:
		if channel_used[ch] == 0:
			continue
		var on := true
		for p in plates:
			if p.channel == ch and not (p.on if p.toggle else p.pressed):
				on = false
		for r in receptors:
			if r.channel == ch and not r.lit:
				on = false
		if int(on) != channel_on[ch]:
			channel_on[ch] = int(on)
			if not quiet:
				events.append(["channel", ch, on])


func _trace_beams(quiet: bool) -> void:
	beams.clear()
	var lit_now := PackedByteArray()
	lit_now.resize(receptors.size())
	for e in emitters:
		var cell := e.cell
		var dir := e.dir
		var from := Vector3(cell.x + 0.5, e.y + BEAM_H, cell.y + 0.5)
		for n in 64:
			cell += dir
			var center := Vector3(cell.x + 0.5, e.y + BEAM_H, cell.y + 0.5)
			if cell.x < -2 or cell.y < -2 or cell.x > w + 1 or cell.y > d + 1:
				beams.append([from, center, 0])
				break
			var mirror: Mirror = null
			for m in mirrors:
				if m.cell == cell and m.y == e.y:
					mirror = m
			if mirror != null:
				beams.append([from, center, 2])
				from = center
				dir = Vector2i(-dir.y, -dir.x) if mirror.state == 0 else Vector2i(dir.y, dir.x)
				continue
			var hit_receptor := false
			for r in receptors:
				if r.cell == cell and r.y == e.y:
					lit_now[r.index] = 1
					hit_receptor = true
			if hit_receptor:
				beams.append([from, center, 3])
				break
			var stop := _beam_stop(center, Vector3(dir.x, 0, dir.y))
			if stop < 1.0:
				beams.append([from, center - Vector3(dir.x, 0, dir.y) * (0.5 - stop), 1])
				break
	for r in receptors:
		var now := lit_now[r.index] == 1
		if now != r.lit:
			r.lit = now
			if not quiet:
				events.append(["beam_on" if now else "beam_off", r.index])


## Where a beam is stopped inside the cell around "center": 0 = at the near face,
## 1 = not stopped at all.
func _beam_stop(center: Vector3, dir: Vector3) -> float:
	var x := floori(center.x)
	var z := floori(center.z)
	if solid_at(x, z) > center.y:
		return 0.0
	var best := 1.0
	for b in boxes:
		if not b.active or b.lo.y > center.y or b.hi.y < center.y:
			continue
		# How far along the beam (0..1 through this cell) the box begins.
		var along := _entry(center, dir, b.lo.x, b.lo.z, b.hi.x, b.hi.z)
		best = minf(best, along)
	if hero.state == ALIVE and hero.pos.y <= center.y and hero.pos.y + HERO_H >= center.y:
		var along2 := _entry(center, dir, hero.pos.x - R, hero.pos.z - R, hero.pos.x + R, hero.pos.z + R)
		best = minf(best, along2)
	return best


func _entry(center: Vector3, dir: Vector3, x0: float, z0: float, x1: float, z1: float) -> float:
	# The beam runs along one axis through the middle of the cell.
	if dir.x != 0.0:
		if center.z < z0 or center.z > z1:
			return 1.0
		var a := center.x - 0.5 * dir.x
		var near := x0 if dir.x > 0.0 else x1
		var far := x1 if dir.x > 0.0 else x0
		var t0 := (near - a) * dir.x
		var t1 := (far - a) * dir.x
		if t1 <= 0.0 or t0 >= 1.0:
			return 1.0
		return clampf(t0, 0.0, 1.0)
	if center.x < x0 or center.x > x1:
		return 1.0
	var a2 := center.z - 0.5 * dir.z
	var near2 := z0 if dir.z > 0.0 else z1
	var far2 := z1 if dir.z > 0.0 else z0
	var u0 := (near2 - a2) * dir.z
	var u1 := (far2 - a2) * dir.z
	if u1 <= 0.0 or u0 >= 1.0:
		return 1.0
	return clampf(u0, 0.0, 1.0)


# ----------------------------------------------------------------- pillars

func _pillar_limit(p: Pillar, want: float) -> float:
	# Rising stops under anything that cannot be lifted.
	var limit := want
	for b in boxes:
		if b == p.box or not b.active or b.soft or b.kind == K_PILLAR:
			continue
		if b.lo.x < p.cell.x + 0.98 and b.hi.x > p.cell.x + 0.02 and b.lo.z < p.cell.y + 0.98 and b.hi.z > p.cell.y + 0.02:
			if b.lo.y >= p.top - 0.01 and b.lo.y < limit:
				limit = b.lo.y
	return limit


func _pillar_jammed(p: Pillar) -> bool:
	var target := float(p.y_on if channel_on[p.channel] else p.y_off)
	return target > p.top and _pillar_limit(p, target) <= p.top + 0.001


func _move_pillars(dt: float) -> void:
	for p in pillars:
		p.box.delta = Vector3.ZERO
		var target := float(p.y_on if channel_on[p.channel] else p.y_off)
		if absf(target - p.top) < 0.001:
			if p.moving:
				p.moving = false
			continue
		var new_top := move_toward(p.top, target, PILLAR_SPEED * dt)
		if new_top > p.top:
			new_top = minf(new_top, _pillar_limit(p, new_top))
		if absf(new_top - p.top) < 0.00001:
			continue
		if not p.moving:
			p.moving = true
			events.append(["gate", p.index])
		p.box.delta = Vector3(0, new_top - p.top, 0)
		p.top = new_top
		p.box.hi.y = new_top


# ----------------------------------------------------------------- water

func _place_lilies() -> void:
	for l in lilies:
		var top := maxf(water, float(l.floor_y))
		var before := l.box.hi.y
		l.box.lo = Vector3(l.cell.x, top - 0.15, l.cell.y)
		l.box.hi = Vector3(l.cell.x + 1, top, l.cell.y + 1)
		l.box.delta = Vector3(0, top - before, 0) if l.box.active else Vector3.ZERO
		l.box.active = has_water and water > l.floor_y + 0.02


func _move_water(dt: float) -> void:
	if not has_water:
		return
	var target := float(water_levels[water_idx])
	if absf(water - target) > 0.0001:
		water = move_toward(water, target, WATER_SPEED * dt)
		_place_lilies()
	else:
		for l in lilies:
			l.box.delta = Vector3.ZERO


# ----------------------------------------------------------------- critters

func _place_critter(c: Critter) -> void:
	var q := c.xz()
	var cell := Vector2i(floori(q.x), floori(q.y))
	c.y = floor_at(cell)
	var before := c.box.lo
	c.box.lo = Vector3(q.x - 0.5, c.y, q.y - 0.5)
	c.box.hi = Vector3(q.x + 0.5, c.y + 1.0, q.y + 0.5)
	c.box.soft = not c.solid()
	c.box.delta = c.box.lo - before


func critter_cell_free(c: Critter, index: int, ignore_hero := false) -> bool:
	if index < 0 or index >= c.path.size():
		return false
	var cell := c.path[index]
	var ground := floor_at(cell)
	if ground < 0.5 or absf(ground - c.y) > 0.35:
		return false
	var lo := Vector3(cell.x + 0.05, ground + 0.05, cell.y + 0.05)
	var hi := Vector3(cell.x + 0.95, ground + 0.9, cell.y + 0.95)
	if solid_at(cell.x, cell.y) > lo.y:
		return false
	for b in boxes:
		if b == c.box or not b.active:
			continue
		if b.lo.x < hi.x and b.hi.x > lo.x and b.lo.y < hi.y and b.hi.y > lo.y and b.lo.z < hi.z and b.hi.z > lo.z:
			return false
	if not ignore_hero and hero.state == ALIVE and hero.ground != c.box:
		if hero.pos.y < hi.y and hero.pos.y + HERO_H > lo.y and _circle_hits(hero.pos, lo.x, lo.z, hi.x, hi.z):
			return false
	return true


func _move_critters(dt: float) -> void:
	for c in critters:
		var was_solid := not c.box.soft
		if c.solid():
			if not c.held:
				c.frozen -= dt
				if c.frozen <= 0.0:
					c.frozen = 0.0
					events.append(["thaw", c.index])
			var gap := c.goal - c.s
			if absf(gap) > 0.0005:
				var dir := 1 if gap > 0.0 else -1
				var next := (int(floor(c.s + 0.0001)) + 1) if dir > 0 else (int(ceil(c.s - 0.0001)) - 1)
				var new_s := c.s + dir * minf(absf(gap), CRITTER_DRAG * dt)
				new_s = minf(new_s, float(next)) if dir > 0 else maxf(new_s, float(next))
				var ok := critter_cell_free(c, next)
				if ok and hero.state == ALIVE and hero.ground == c.box and hero.grounded:
					var i := clampi(int(floor(c.s)), 0, c.path.size() - 2)
					var seg := Vector2(c.path[i + 1] - c.path[i]) * (new_s - c.s)
					ok = not _hero_blocked(hero.pos + Vector3(seg.x, 0, seg.y), c.box)
				if ok:
					c.s = new_s
				elif not c.held:
					c.goal = floorf(c.s + 0.0001) if dir > 0 else ceilf(c.s - 0.0001)
		else:
			var next2 := (int(floor(c.s + 0.0001)) + 1) if c.dir > 0 else (int(ceil(c.s - 0.0001)) - 1)
			if next2 < 0 or next2 >= c.path.size() or not critter_cell_free(c, next2, true):
				# At the end of the lane or facing something: wait at the cell centre, then turn.
				var rest := floorf(c.s + 0.0001) if c.dir > 0 else ceilf(c.s - 0.0001)
				if absf(c.s - rest) < 0.001:
					c.dir = -c.dir
				else:
					c.s = move_toward(c.s, rest, CRITTER_SPEED * dt)
			else:
				c.s += c.dir * CRITTER_SPEED * dt
				c.s = minf(c.s, float(next2)) if c.dir > 0 else maxf(c.s, float(next2))
		_place_critter(c)
		if not was_solid or not c.solid():
			c.box.delta = Vector3.ZERO


# ----------------------------------------------------------------- the fox

func _circle_hits(p: Vector3, x0: float, z0: float, x1: float, z1: float) -> bool:
	var dx := p.x - clampf(p.x, x0, x1)
	var dz := p.z - clampf(p.z, z0, z1)
	return dx * dx + dz * dz < R * R


func _circle_out(p: Vector3, x0: float, z0: float, x1: float, z1: float) -> Vector3:
	var dx := p.x - clampf(p.x, x0, x1)
	var dz := p.z - clampf(p.z, z0, z1)
	var d2 := dx * dx + dz * dz
	if d2 >= R * R:
		return p
	if d2 > 0.0000001:
		var dist := sqrt(d2)
		var k := (R - dist) / dist
		p.x += dx * k
		p.z += dz * k
		return p
	var l := p.x - x0
	var r := x1 - p.x
	var t := p.z - z0
	var b := z1 - p.z
	var m := minf(minf(l, r), minf(t, b))
	if m == l:
		p.x = x0 - R
	elif m == r:
		p.x = x1 + R
	elif m == t:
		p.z = z0 - R
	else:
		p.z = z1 + R
	return p


## True if the fox standing at p would be inside a wall (ignore = the thing it rides).
func _hero_blocked(p: Vector3, ignore: Box) -> bool:
	var cx := floori(p.x)
	var cz := floori(p.z)
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var x := cx + dx
			var z := cz + dz
			if solid_at(x, z) > p.y + STEP and _circle_hits(p, x + 0.03, z + 0.03, x + 0.97, z + 0.97):
				return true
	for b in boxes:
		if b == ignore or not b.active or b.soft:
			continue
		if b.hi.y > p.y + STEP and b.lo.y < p.y + HERO_H and _circle_hits(p, b.lo.x + 0.03, b.lo.z + 0.03, b.hi.x - 0.03, b.hi.z - 0.03):
			return true
	return false


func _push_out(p: Vector3) -> Vector3:
	for _iter in 2:
		var cx := floori(p.x)
		var cz := floori(p.z)
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				var x := cx + dx
				var z := cz + dz
				if solid_at(x, z) > p.y + STEP:
					p = _circle_out(p, x, z, x + 1.0, z + 1.0)
		for b in boxes:
			if not b.active or b.soft:
				continue
			if b.hi.y > p.y + STEP and b.lo.y < p.y + HERO_H:
				p = _circle_out(p, b.lo.x, b.lo.z, b.hi.x, b.hi.z)
	return p


## Highest surface under (x, z) that is not above feet + tol. Result in _sup_top/_sup_box.
func _support(x: float, z: float, feet: float, tol: float) -> void:
	_sup_top = VOID
	_sup_box = null
	var limit := feet + tol
	for i in 5:
		var sx := x + (EDGE if i == 1 else (-EDGE if i == 2 else 0.0))
		var sz := z + (EDGE if i == 3 else (-EDGE if i == 4 else 0.0))
		var t := solid_at(floori(sx), floori(sz))
		if t <= limit and t > _sup_top:
			_sup_top = t
			_sup_box = null
	for b in boxes:
		if not b.active or b.soft:
			continue
		if x > b.lo.x - EDGE and x < b.hi.x + EDGE and z > b.lo.z - EDGE and z < b.hi.z + EDGE:
			if b.hi.y <= limit and b.hi.y > _sup_top and b.hi.y >= 0.5:
				_sup_top = b.hi.y
				_sup_box = b


## True if a walking fox may be at p: there is ground there, or a lower place to drop
## onto that is not under water.
func _can_stand_or_drop(p: Vector3) -> bool:
	_support(p.x, p.z, p.y, STEP)
	if _sup_top <= VOID + 1.0:
		return false
	if _sup_top >= p.y - 0.5:
		return true
	return not (has_water and is_basin(floori(p.x), floori(p.z)) and _sup_top < water_surface() - 0.22 and _sup_box == null)


func _kill(kind: String) -> void:
	hero.state = GONE
	hero.timer = 0.8
	hero.vel = Vector3.ZERO
	hero.ground = null
	hero.carrier = null
	falls += 1
	events.append([kind, hero.pos])


func _safe_ok(p: Vector3) -> bool:
	var x := floori(p.x)
	var z := floori(p.z)
	if absf(solid_at(x, z) - p.y) > 0.01:
		return false
	if is_basin(x, z) and p.y < water - 0.05:
		return false
	if _hero_blocked(p, null):
		return false
	for c in critters:
		if not c.solid():
			var q := c.xz()
			if Vector2(q.x - p.x, q.y - p.z).length() < 1.3 and absf(c.y - p.y) < 0.9:
				return false
	return true


func _respawn() -> void:
	var spot := Vector3(start.x + 0.5, start.y, start.z + 0.5)
	for i in range(hero.safe.size() - 1, -1, -1):
		if _safe_ok(hero.safe[i]):
			spot = hero.safe[i]
			break
	hero.pos = spot
	hero.vel = Vector3.ZERO
	hero.grounded = true
	hero.ground = null
	hero.state = ALIVE
	hero.invuln = 1.2
	# Coming back onto a flower must not send the fox away again at once.
	for po in portals:
		for i in 2:
			if absf(spot.x - po.cells[i].x - 0.5) < 0.5 and absf(spot.z - po.cells[i].y - 0.5) < 0.5:
				po.armed = false
	events.append(["respawn", spot])


## Steps through a flower: the fox has to stand in its middle, and the other end must be
## free. Afterwards both ends rest until the fox has left the cell it came out on.
func _use_portals() -> void:
	var h := hero
	for po in portals:
		var near := -1
		var inside := false
		for i in 2:
			var dx := absf(h.pos.x - po.cells[i].x - 0.5)
			var dz := absf(h.pos.z - po.cells[i].y - 0.5)
			if dx < 0.5 and dz < 0.5:
				inside = true
				if dx < 0.3 and dz < 0.3 and h.grounded and h.ground == null and absf(h.pos.y - po.y[i]) < 0.05:
					near = i
		if not inside:
			po.armed = true
			po.refused = false
		if near < 0 or not po.armed:
			continue
		var out := po.cells[1 - near]
		var spot := Vector3(out.x + 0.5, po.y[1 - near], out.y + 0.5)
		if _hero_blocked(spot, null) or _covered(spot):
			if not po.refused:
				po.refused = true
				events.append(["blocked", K_BLOCK, po.index])
			continue
		po.armed = false
		warps += 1
		events.append(["portal", h.pos, spot])
		h.pos = spot
		h.vel = Vector3.ZERO
		h.ground = null
		return


## True while a pair of flowers would let somebody through: nothing covers either of them.
func portal_awake(i: int) -> bool:
	for end in 2:
		var cell := portals[i].cells[end]
		if _covered(Vector3(cell.x + 0.5, portals[i].y[end], cell.y + 0.5)):
			return false
	return true


## True if something solid stands in the middle of a cell (low enough to step over, so
## that it is no wall), or if the cell is under water.
func _covered(p: Vector3) -> bool:
	if has_water and is_basin(floori(p.x), floori(p.z)) and p.y < water_surface() - 0.22:
		return true
	for b in boxes:
		if b.active and not b.soft and b.hi.y > p.y + 0.05 and b.lo.y < p.y + HERO_H and p.x > b.lo.x and p.x < b.hi.x and p.z > b.lo.z and p.z < b.hi.z:
			return true
	return false


func _move_hero(dt: float, move: Vector2, jump: bool) -> void:
	var h := hero
	h.landed = maxf(0.0, h.landed - dt)
	if h.state == GONE:
		h.timer -= dt
		if h.timer <= 0.0:
			_respawn()
		return
	h.invuln = maxf(0.0, h.invuln - dt)
	if h.carrier != null:
		return
	if won:
		move = Vector2.ZERO
		jump = false
	if move.length() > 1.0:
		move = move.normalized()

	# Whatever the fox stands on carries it along.
	if h.grounded and h.ground != null:
		if h.ground.active and not h.ground.soft:
			h.pos += h.ground.delta
		else:
			h.ground = null

	var want := move * (SPEED if h.grounded else AIR_SPEED)
	var acc := (ACCEL if h.grounded else AIR_ACCEL) * dt
	h.vel.x = move_toward(h.vel.x, want.x, acc)
	h.vel.z = move_toward(h.vel.z, want.y, acc)
	if move.length() > 0.15:
		h.heading = atan2(move.x, move.y)

	if jump:
		h.jump_buffer = JUMP_BUFFER
	else:
		h.jump_buffer -= dt
	h.coyote -= dt
	if h.jump_buffer > 0.0 and (h.grounded or h.coyote > 0.0):
		var spring := spring_at(Vector2i(floori(h.pos.x), floori(h.pos.z)))
		if spring != null and h.ground == null and absf(h.pos.y - spring.y) < 0.3:
			h.vel.y = SPRING_V
			events.append(["spring", spring.index])
		else:
			h.vel.y = JUMP_V
		h.grounded = false
		h.ground = null
		h.coyote = 0.0
		h.jump_buffer = 0.0
		h.air_travel = 0.0
		events.append(["jump"])
	if not h.grounded:
		h.vel.y = maxf(h.vel.y - GRAVITY * dt, -22.0)

	var hx := h.vel.x * dt
	var hz := h.vel.z * dt
	if not h.grounded:
		var room := maxf(0.0, AIR_REACH - h.air_travel)
		var len := sqrt(hx * hx + hz * hz)
		if len > room:
			var k := room / maxf(len, 0.00001)
			hx *= k
			hz *= k
			h.vel.x *= 0.6
			h.vel.z *= 0.6
			len = room
		h.air_travel += len

	var p := _push_out(Vector3(h.pos.x + hx, h.pos.y, h.pos.z + hz))

	if h.grounded:
		# The fox does not walk off into the sky or into deep water by itself (it may
		# still jump there): slide along the edge instead.
		if not _can_stand_or_drop(p):
			var along_x := _push_out(Vector3(h.pos.x + hx, h.pos.y, h.pos.z))
			var along_z := _push_out(Vector3(h.pos.x, h.pos.y, h.pos.z + hz))
			if absf(hx) > 0.0001 and _can_stand_or_drop(along_x):
				p = along_x
				h.vel.z = 0.0
			elif absf(hz) > 0.0001 and _can_stand_or_drop(along_z):
				p = along_z
				h.vel.x = 0.0
			else:
				p = h.pos
				h.vel.x = 0.0
				h.vel.z = 0.0
		_support(p.x, p.z, p.y, STEP)
		if _sup_top > VOID + 1.0 and _sup_top >= p.y - 0.5:
			p.y = _sup_top
			h.ground = _sup_box
		else:
			h.grounded = false
			h.ground = null
			h.coyote = COYOTE
			h.air_travel = 0.0
			h.vel.y = 0.0
	else:
		var ny := p.y + h.vel.y * dt
		if h.vel.y > 0.0:
			for b in boxes:
				if not b.active or b.soft:
					continue
				if b.lo.y >= p.y + HERO_H - 0.05 and b.lo.y < ny + HERO_H and _circle_hits(p, b.lo.x, b.lo.z, b.hi.x, b.hi.z):
					ny = b.lo.y - HERO_H
					h.vel.y = 0.0
			p.y = ny
		else:
			_support(p.x, p.z, p.y, STEP)
			if _sup_top > VOID + 1.0 and _sup_top >= ny - 0.001:
				p.y = _sup_top
				if h.vel.y < -4.0:
					events.append(["land"])
					h.landed = 0.2
				h.grounded = true
				h.ground = _sup_box
				h.vel.y = 0.0
			else:
				p.y = ny
	h.pos = p

	var cx := floori(p.x)
	var cz := floori(p.z)
	if p.y < -3.5:
		_kill("poof")
		return
	if has_water and is_basin(cx, cz) and p.y < water_surface() - 0.22:
		_kill("splash")
		return
	if h.invuln <= 0.0 and not won:
		for c in critters:
			if c.solid():
				continue
			var q := c.xz()
			if Vector2(q.x - p.x, q.y - p.z).length() < 0.52 and p.y < c.y + 0.75 and p.y + HERO_H > c.y:
				_kill("bonk")
				return

	if h.grounded and h.ground == null:
		var centre := Vector3(cx + 0.5, p.y, cz + 0.5)
		if absf(p.x - centre.x) < 0.3 and absf(p.z - centre.z) < 0.3 and absf(solid_at(cx, cz) - p.y) < 0.01:
			if h.safe.is_empty() or h.safe[-1] != centre:
				if _safe_ok(centre):
					h.safe.append(centre)
					if h.safe.size() > 10:
						h.safe.remove_at(0)

	_use_portals()

	var body := h.pos + Vector3(0, 0.4, 0)
	for dw in dews:
		if not dw.taken and dw.pos.distance_to(body) < 0.6:
			dw.taken = true
			dew_count += 1
			events.append(["dew", dw.index, dew_count])

	if not won and h.grounded and cx == goal.x and cz == goal.z and absf(p.y - goal.y) < 0.2:
		if absf(p.x - goal.x - 0.5) < 0.42 and absf(p.z - goal.z - 0.5) < 0.42:
			won = true
			release()
			events.append(["win"])
