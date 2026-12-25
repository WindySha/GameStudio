extends RefCounted
## A round of Bubble Battle: two fields with the same starting bubbles and the same
## supply, the bubbles they send each other, and the gentle pressure that makes a round
## last two to three minutes. Pure logic.

const Field = preload("res://scripts/sim/field.gd")

const COLS := 8
const LIMIT_ROW := 10
const START_ROWS := 4
## Colours in play against each opponent.
const TIER_COLORS: Array[int] = [4, 5, 6]

## A new row every this many of your own shots ...
const ROW_SHOTS_START := 9
## ... slowly fewer once the round has lasted this long, down to the minimum.
const TIGHTEN_AFTER := 100.0
const TIGHTEN_EVERY := 14.0
const ROW_SHOTS_MIN := 3
## Waiting does not stop the rows: one also comes when none came for this long.
const IDLE_ROW_START := 26.0
const IDLE_ROW_MIN := 6.0

var sides: Array[Field] = []
var time := 0.0
var over := false
## 0 or 1; -1 while playing.
var winner := -1
var tier := 0
var _since_row: Array[float] = [0.0, 0.0]
var _rows_seen: Array[int] = [0, 0]


static func start_layout(seed_value: int, colors: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, "layout"])
	var layout: Array = []
	for r in START_ROWS:
		var line: Array[int] = []
		for c in COLS:
			# Neighbours often share a colour, so there are pairs to aim at.
			if c > 0 and rng.randf() < 0.42:
				line.append(line[c - 1])
			else:
				line.append(rng.randi() % colors)
		layout.append(line)
	return layout


func setup(p_tier: int, seed_value: int) -> void:
	tier = clampi(p_tier, 0, TIER_COLORS.size() - 1)
	var colors := TIER_COLORS[tier]
	var palette: Array[int] = []
	for i in colors:
		palette.append(i)
	var layout := start_layout(seed_value, colors)
	sides.clear()
	for i in 2:
		var side := Field.new()
		side.setup({
			"battle": true, "cols": COLS, "limit_row": LIMIT_ROW, "seed": seed_value,
			"palette": palette, "layout": layout, "shots_per_row": ROW_SHOTS_START, "launcher_gap": 1.5,
		})
		# Same bubbles for both; only where the sent ones land differs.
		side._rng.seed = hash([seed_value, "side", i])
		sides.append(side)


func shots_per_row() -> int:
	if time < TIGHTEN_AFTER:
		return ROW_SHOTS_START
	return maxi(ROW_SHOTS_MIN, ROW_SHOTS_START - 1 - int((time - TIGHTEN_AFTER) / TIGHTEN_EVERY))


func idle_row_time() -> float:
	if time < TIGHTEN_AFTER:
		return IDLE_ROW_START
	return maxf(IDLE_ROW_MIN, IDLE_ROW_START - (time - TIGHTEN_AFTER) * 0.25)


func advance(dt: float) -> void:
	if over:
		return
	time += dt
	var per_row := shots_per_row()
	var idle := idle_row_time()
	for i in 2:
		var side: Field = sides[i]
		side.shots_per_row = per_row
		if side.rows_pushed != _rows_seen[i]:
			_rows_seen[i] = side.rows_pushed
			_since_row[i] = 0.0
		_since_row[i] += dt
		if _since_row[i] >= idle and side.pending_rows == 0:
			side.pending_rows += 1
			side.shots_since_row = 0
			_since_row[i] = 0.0
		side.advance(dt)
	for i in 2:
		var side: Field = sides[i]
		if side.outbox > 0:
			var n: int = side.outbox
			side.outbox = 0
			side.events.append({"type": "send", "n": n})
			sides[1 - i].receive(n)
	var lost0: bool = sides[0].phase == Field.OVER
	var lost1: bool = sides[1].phase == Field.OVER
	if lost0 or lost1:
		over = true
		# Both at the very same moment: the child wins.
		winner = 0 if lost1 else 1
