extends RefCounted
## The computer player. It sees exactly what a child sees on its own board (the bubbles,
## the one in the launcher and the next one) and tries its shots with the same trace()
## the aim line uses. The three opponents share this brain: they differ only in how
## long they think and in how steady their aim is.

const Board = preload("res://scripts/sim/board.gd")
const Field = preload("res://scripts/sim/field.gd")

## name, aim error (standard deviation, degrees), thinking time (seconds, from - to)
const TIERS: Array[Dictionary] = [
	{"id": "jelly", "sigma": 5.0, "think_min": 2.6, "think_max": 3.8},
	{"id": "octo", "sigma": 2.6, "think_min": 1.7, "think_max": 2.5},
	{"id": "crab", "sigma": 1.1, "think_min": 1.0, "think_max": 1.5},
]
## The angles it tries, in degrees from straight up.
const SCAN_FROM := -75.0
const SCAN_STEP := 1.5
const SCAN_COUNT := 101
## It makes up its mind this long before it lets go (the launcher turns meanwhile).
const AIM_TIME := 0.45

var sigma := 0.0
var think_min := 1.0
var think_max := 1.5
var use_swap := true

## For the picture: where the launcher is pointing right now.
var shown_angle := 0.0
var target_angle := 0.0
var decided := false
var _wait := 1.5
var _want_swap := false
var _rng := RandomNumberGenerator.new()


func setup(tier: int, rng_seed: int) -> void:
	var t: Dictionary = TIERS[clampi(tier, 0, TIERS.size() - 1)]
	sigma = t.sigma
	think_min = t.think_min
	think_max = t.think_max
	_rng.seed = rng_seed
	_wait = _rng.randf_range(think_min, think_max) + 0.6


func update(side: Field, dt: float) -> void:
	if side.phase == Field.OVER or side.phase == Field.CLEARED:
		return
	if side.phase != Field.READY:
		return
	_wait -= dt
	if not decided and _wait <= AIM_TIME:
		var plan := choose(side, use_swap)
		_want_swap = plan.swap
		# The only place the tiers differ in skill: an unsteady hand.
		target_angle = Board.clamp_angle(float(plan.angle) + deg_to_rad(_rng.randfn(0.0, sigma)))
		decided = true
		if _want_swap:
			side.swap()
	if decided:
		shown_angle = lerp_angle(shown_angle, target_angle, clampf(dt / maxf(_wait, 0.03), 0.0, 1.0))
	if _wait <= 0.0 and decided:
		shown_angle = target_angle
		side.fire(target_angle)
		decided = false
		_wait = _rng.randf_range(think_min, think_max)


## The best shot it can find for the bubble in the launcher (or the next one, if
## swapping is allowed). Returns {"angle", "swap", "score"}.
static func choose(side: Field, may_swap := true) -> Dictionary:
	var board: Board = side.board
	var colors: Array[int] = [side.cur]
	if may_swap and side.nxt != side.cur:
		colors.append(side.nxt)
	var scores: Array[PackedFloat32Array] = []
	for k in colors.size():
		var row := PackedFloat32Array()
		row.resize(SCAN_COUNT)
		scores.append(row)
	for i in SCAN_COUNT:
		var angle := deg_to_rad(SCAN_FROM + SCAN_STEP * i)
		var tr: Dictionary = board.trace(board.start, angle)
		for k in colors.size():
			scores[k][i] = _score(side, tr, colors[k], colors[1 - k] if colors.size() > 1 else side.nxt)
	var best := {"angle": 0.0, "swap": false, "score": -INF}
	for k in colors.size():
		for i in SCAN_COUNT:
			# A shot that still works a little to the left and right is worth more
			# than one that needs a perfect hand.
			var a := scores[k][maxi(i - 1, 0)]
			var b := scores[k][mini(i + 1, SCAN_COUNT - 1)]
			var s := 0.6 * scores[k][i] + 0.2 * a + 0.2 * b
			if k == 1:
				s -= 4.0
			if s > best.score:
				best = {"angle": deg_to_rad(SCAN_FROM + SCAN_STEP * i), "swap": k == 1, "score": s}
	return best


static func _score(side: Field, tr: Dictionary, color: int, other: int) -> float:
	var board: Board = side.board
	var cell: Vector2i = tr.cell
	if cell == Board.NO_CELL:
		return -1000.0
	var same := 0
	var friends := 0
	for n: Vector2i in board.neighbors(cell):
		var v: int = board.get_cell(n)
		if v == color:
			same += 1
		elif v == other:
			friends += 1
	var score := -3.0 * int(tr.bounces)
	if same > 0:
		var copy: Board = board.clone()
		var result: Dictionary = copy.place(cell, color)
		var removed: int = result.popped.size() + result.dropped.size()
		if removed > 0:
			score += 300.0 + 60.0 * removed + 25.0 * result.dropped.size()
			if removed > Field.SEND_OVER:
				score += 80.0
			# Low bubbles are the dangerous ones.
			var lowest := 0
			for c: Vector2i in result.popped:
				lowest = maxi(lowest, c.y)
			for c: Vector2i in result.dropped:
				lowest = maxi(lowest, c.y)
			score += 6.0 * lowest
			return score
	score += 45.0 * same + 8.0 * friends - 7.0 * cell.y
	if cell.y >= side.limit_row - 2:
		score -= 250.0
	if cell.y >= side.limit_row:
		score -= 2000.0
	return score
