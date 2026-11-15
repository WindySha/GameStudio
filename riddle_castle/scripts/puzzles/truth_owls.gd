extends "res://scripts/puzzle_base.gd"
## Truth-and-lie logic with three owl statues (gold, silver, bronze), two rounds.
## Each statue makes one statement about where the winding key is; the rule says how many
## statements are true. The player taps the statue that hides the key.
## actions: ["pick", index]   (0 = gold, 1 = silver, 2 = bronze)

const NAMES: Array[String] = ["金", "银", "铜"]
const METALS: Array[Color] = [Color("f2c230"), Color("c9d1dc"), Color("c98850")]
## says[i] = [is the key there?, which statue]: [true, 0] = "the key is with gold".
const ROUNDS := [
	{"rule": "三只猫头鹰里，只有一只说的是真话。", "true_count": 1,
		"says": [[true, 0], [false, 1], [false, 0]], "answer": 1},
	{"rule": "这一次，只有一只说的是假话。", "true_count": 2,
		"says": [[true, 1], [false, 2], [false, 2]], "answer": 0},
]
const NUDGES: Array[String] = [
	"不对哦。先假设发条在某一只那里，再看看三句话里有几句是真的。",
	"还不对。一只一只地试：假如发条在金猫头鹰那里，谁说了真话，谁说了假话？",
	"别急，把三种可能都检查一遍，只有一种符合上面的规则。",
]

var stage := 0                       # round being played
var last_wrong := -1
var misses := 0


func setup() -> void:
	title = "会说话的猫头鹰"
	help = "发条藏在谁那里？想清楚以后，点一下那只猫头鹰"
	size_px = Vector2(1000, 560)
	reset()


func reset() -> void:
	stage = 0
	last_wrong = -1


func auto_steps() -> Array:
	var steps: Array = []
	for r: Dictionary in ROUNDS:
		steps.append(["pick", r.answer])
	return steps


func act(action: Variant) -> void:
	if not (action is Array) or action[0] != "pick":
		return
	var pick: int = action[1]
	var answer: int = ROUNDS[stage].answer
	if pick != answer:
		last_wrong = pick
		wrong(NUDGES[misses % NUDGES.size()])
		misses += 1
		return
	last_wrong = -1
	if stage + 1 < ROUNDS.size():
		stage += 1
		Audio.sfx("unlock")
		say("答对了！%s猫头鹰的肚子打开了，里面……还有一道题！" % NAMES[pick], "happy")
	else:
		Audio.sfx("unlock")
		finish()


## The sentence a statue says, e.g. "发条不在我这里。"
## br is put in front of another statue's name, so a long sentence breaks at a good place.
static func sentence(speaker: int, claim: Array, br := "") -> String:
	var place := "我这里" if int(claim[1]) == speaker else "%s%s猫头鹰那里" % [br, NAMES[int(claim[1])]]
	return "发条%s%s。" % ["在" if claim[0] else "不在", place]


## How many of a round's statements are true if the key is hidden at "where".
static func true_statements(round_data: Dictionary, where: int) -> int:
	var count := 0
	for claim: Array in round_data.says:
		if (int(claim[1]) == where) == bool(claim[0]):
			count += 1
	return count


func paint(ci: Control) -> void:
	var data: Dictionary = ROUNDS[stage]
	var banner := Rect2(50, 106, 900, 58)
	Art.box(ci, banner, Color("3a4a7a") if stage == 0 else Color("6a3f8a"), 20, Art.INK, 3)
	Art.box(ci, Rect2(banner.position + Vector2(10, 9), Vector2(118, 40)), Art.GOLD, 14, Art.INK, 2.5)
	Art.ctext(ci, banner.position + Vector2(69, 29), "第 %d 关" % (stage + 1), 26)
	Art.ctext(ci, Vector2(banner.position.x + 520, banner.get_center().y), str(data.rule), 30, Art.CREAM)
	for i in 3:
		var cx := 180.0 + i * 320.0
		var column := Rect2(cx - 150, 172, 300, 376)
		# statue on its pedestal
		Art.shadow(ci, Vector2(cx, 312), 62, 9, 0.18)
		draw_statue(ci, Vector2(cx, 244), 1.25, METALS[i])
		Art.box(ci, Rect2(cx - 78, 296, 156, 36), Color("b8ad9a"), 8, Art.INK, 3)
		Art.ctext(ci, Vector2(cx, 314), "%s猫头鹰" % NAMES[i], 24)
		# what it says
		var plaque := Rect2(cx - 142, 350, 284, 100)
		Art.tri(ci, Vector2(cx - 14, 352), Vector2(cx + 14, 352), Vector2(cx, 336), Art.WHITE, Art.INK, 3)
		Art.box(ci, plaque, Art.WHITE, 18, Art.INK, 3)
		ci.draw_rect(Rect2(cx - 11, 349, 22, 6), Art.WHITE)
		Art.para(ci, plaque.grow_individual(-14, -8, -14, -8), "“" + sentence(i, data.says[i], "\n") + "”", 27, Art.INK, Art.C, true)
		if i == last_wrong:
			Art.line(ci, plaque.position + Vector2(96, 14), plaque.end - Vector2(96, 14), Color(Art.RED, 0.85), 9)
			Art.line(ci, Vector2(plaque.end.x - 96, plaque.position.y + 14), Vector2(plaque.position.x + 96, plaque.end.y - 14), Color(Art.RED, 0.85), 9)
		var pick := Rect2(cx - 100, 464, 200, 60)
		Art.slab(ci, pick, Art.GOLD, 18)
		Art.ctext(ci, pick.get_center(), "发条在这里！", 26)
		zone(column, ["pick", i])


## Metal owl statue; s = 1 is about 100 px tall. Also used small on the room's shelf.
static func draw_statue(ci: CanvasItem, c: Vector2, s: float, col: Color) -> void:
	var dark := col.darkened(0.32)
	var light := col.lightened(0.4)
	var w := maxf(1.5, 3.0 * s)
	Art.tri(ci, c + Vector2(-32, -20) * s, c + Vector2(-28, -47) * s, c + Vector2(-9, -34) * s, dark, Art.INK, w)
	Art.tri(ci, c + Vector2(32, -20) * s, c + Vector2(28, -47) * s, c + Vector2(9, -34) * s, dark, Art.INK, w)
	Art.oval(ci, c, 35 * s, 41 * s, col, Art.INK, w)
	Art.arc(ci, c + Vector2(-13, 4) * s, 22 * s, PI * 0.55, PI * 1.15, dark, maxf(1.5, 2.5 * s))
	Art.arc(ci, c + Vector2(13, 4) * s, 22 * s, -PI * 0.15, PI * 0.45, dark, maxf(1.5, 2.5 * s))
	for i in 3:
		Art.arc(ci, c + Vector2(-11 + i * 11, 18) * s, 5.5 * s, 0.2, PI - 0.2, dark, maxf(1.2, 2.2 * s))
	for side: int in [-1, 1]:
		var e := c + Vector2(14.5 * side, -13) * s
		Art.disc(ci, e, 12.5 * s, light, Art.INK, maxf(1.5, 2.5 * s))
		Art.disc(ci, e, 5.0 * s, dark, Art.CLEAR, 0)
	Art.tri(ci, c + Vector2(-6, -3) * s, c + Vector2(6, -3) * s, c + Vector2(0, 8) * s, dark, Art.INK, maxf(1.2, 2.0 * s))
	Art.oval(ci, c + Vector2(-27, 2) * s, 3 * s, 9 * s, Color(1, 1, 1, 0.4), Art.CLEAR, 0)


static func selftest() -> Array:
	var errors: Array = []
	var expected_text := [
		["发条在我这里。", "发条不在我这里。", "发条不在金猫头鹰那里。"],
		["发条在银猫头鹰那里。", "发条不在铜猫头鹰那里。", "发条不在我这里。"],
	]
	for n in ROUNDS.size():
		var data: Dictionary = ROUNDS[n]
		var fitting: Array = []
		for where in 3:
			if true_statements(data, where) == int(data.true_count):
				fitting.append(where)
		if fitting != [int(data.answer)]:
			errors.append("truth_owls: round %d should have the single answer %d, the rule allows %s" % [n + 1, data.answer, str(fitting)])
		for i in 3:
			if sentence(i, data.says[i]) != expected_text[n][i]:
				errors.append("truth_owls: round %d statue %d says '%s'" % [n + 1, i, sentence(i, data.says[i])])
	return errors
