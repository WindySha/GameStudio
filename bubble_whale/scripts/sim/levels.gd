extends RefCounted
## The eighteen levels of the Little Adventure, drawn by hand.
##
## Each row of a layout is a text: R, Y, B, G are the four colours, a dot is an empty
## place. Rows take turns: seven places, then six shifted half a bubble to the right.
## "best" is how many shots the test bot needs (the self-test checks the number), and
## the stars are measured against it.
##
## Three chapters of six: the sunny shallows (three colours, learning to aim, to drop
## and to bounce), the coral garden (four colours, hanging bunches) and the starlit deep
## (things tucked behind ledges, where the wall is the way in).

const COLS := 7
## A bubble this low calls the helper.
const LIMIT_ROW := 8
const LETTERS := "RYBG"

const CHAPTERS: Array[Dictionary] = [
	{"key": "chapter1", "theme": "shallows"},
	{"key": "chapter2", "theme": "coral"},
	{"key": "chapter3", "theme": "deep"},
]

const LEVELS: Array[Dictionary] = [
	# ---------------------------------------------------------------- 1 sunny shallows
	{"best": 3, "hint": "aim", "gives": "YRB", "rows": [
		"RRYYYBB",
		" RRYYBB",
	]},
	{"best": 3, "rows": [
		"RRRBBYY",
		" RRBBYY",
		"..R.B.Y",
	]},
	# Pop the top and everything under it falls.
	{"best": 1, "gives": "Y", "rows": [
		"YYYYYYY",
		" RB..BR",
		"RB...BR",
	]},
	# The first ledge: the wall is the way in.
	{"best": 1, "hint": "bank", "gives": "YY", "rows": [
		"Y......",
		" Y.....",
		"BR.....",
		" RB....",
		"BR.....",
	]},
	{"best": 5, "rows": [
		"RR...BB",
		" R....B",
		"YYY.YYY",
		" BB..RR",
	]},
	# A ledge on each side.
	{"best": 4, "rows": [
		"YY.R.BB",
		" Y.RR.B",
		"RB...RY",
		" BR..YR",
	]},
	# ---------------------------------------------------------------- 2 coral garden
	{"best": 4, "rows": [
		"GG...RR",
		" G....R",
		"YBY.BYB",
		" BYB.YB",
		"R.....G",
	]},
	# The umbrella: its handle can only be reached from the side.
	{"best": 2, "gives": "Y", "rows": [
		"..YYY..",
		" ..YY..",
		".RGBGR.",
		" RGBBGR",
		".RG.GR.",
		" B...B.",
	]},
	{"best": 6, "rows": [
		"RR...GG",
		" R.B..G",
		"YGYBBRY",
		" GYB.YR",
		"BG...RB",
		" B....B",
	]},
	{"best": 7, "rows": [
		"RRGGBBY",
		" RGGBYY",
		"B.YY.R.",
		" B.Y.R.",
		"B....R.",
	]},
	# Lanterns on strings.
	{"best": 7, "rows": [
		"YYBBGGY",
		" Y.B.G.",
		"R.R.R..",
		" R.R.R.",
		"G.B.Y..",
	]},
	{"best": 9, "rows": [
		"BB.G.RR",
		" B.GG.R",
		"YYR.BYY",
		" YR..BY",
		"GG...GG",
		" R....B",
	]},
	# ---------------------------------------------------------------- 3 starlit deep
	# A big bunch on a small hook, tucked in the corner.
	{"best": 6, "gives": "R", "rows": [
		"RR.....",
		" R.....",
		"YGBYG..",
		" BGYBG.",
		".YBGY..",
	]},
	{"best": 7, "rows": [
		"R.....B",
		" RR.BB.",
		"GYBGYBG",
		" YBGGBY",
		".RGYYGR",
		" .RB.R.",
	]},
	{"best": 6, "rows": [
		".....BB",
		" ....B.",
		"..RGYRG",
		" .GYRGY",
		"..YRGYR",
		" ..GY..",
	]},
	{"best": 7, "rows": [
		"G..R..G",
		" G.RR.G",
		"BYB.BYB",
		" YBGGBY",
		"R.YGY.R",
		" R....R",
	]},
	{"best": 8, "rows": [
		"YY.B.GG",
		" Y.BB.G",
		"RGR.RGR",
		" GRYYRG",
		"B.GYG.B",
		" B.R..B",
	]},
	# The last one: a crown that comes down all at once.
	{"best": 4, "rows": [
		"..GYG..",
		" .GYYG.",
		"RBR.RBR",
		" BRBBRB",
		"YGB.BGY",
		" YG..GY",
	]},
]


static func count() -> int:
	return LEVELS.size()


static func chapter_of(number: int) -> int:
	return clampi((number - 1) / 6, 0, CHAPTERS.size() - 1)


static func get_level(number: int) -> Dictionary:
	var src: Dictionary = LEVELS[clampi(number, 1, LEVELS.size()) - 1]
	var layout: Array = []
	var seen := {}
	var rows: Array = src.rows
	for r in rows.size():
		var text: String = rows[r]
		if r % 2 == 1:
			text = text.substr(1)
		var line: Array[int] = []
		for i in text.length():
			var v := LETTERS.find(text[i])
			line.append(v)
			if v >= 0:
				seen[v] = true
		layout.append(line)
	var palette: Array[int] = []
	for v: int in seen:
		palette.append(v)
	palette.sort()
	var best: int = src.best
	var gives: Array[int] = []
	for ch: String in str(src.get("gives", "")):
		gives.append(LETTERS.find(ch))
	return {
		"number": number, "chapter": chapter_of(number), "layout": layout, "palette": palette, "gives": gives,
		"best": best, "hint": src.get("hint", ""),
		# Three stars with room to spare, two with a lot of room, one for finishing.
		"three": best + maxi(2, best / 2), "two": best * 2 + 4,
	}


## What the field needs to know to start this level.
static func side_config(number: int, seed_value := 0) -> Dictionary:
	# Every level always brings the same bubbles, so a child can learn it.
	if seed_value == 0:
		seed_value = 1000 + number
	var level := get_level(number)
	return {
		"battle": false, "cols": COLS, "limit_row": LIMIT_ROW, "launcher_gap": 1.5,
		"seed": seed_value, "palette": level.palette, "layout": level.layout, "gives": level.gives,
	}


static func stars_for(number: int, shots: int) -> int:
	var level := get_level(number)
	if shots <= int(level.three):
		return 3
	if shots <= int(level.two):
		return 2
	return 1
