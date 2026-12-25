extends RefCounted
## The fifteen pictures. Each level is ONE scene: a background, a list of things, and a
## list of differences. The left picture is the scene as written; the right picture is the
## same scene with each difference's "set" applied to the thing it names. Nothing else can
## differ, because both pictures are painted from this one description.
##
##   thing:       {"id", "k" (kind, see scripts/art/kit*.gd), "x", "y", "s" (size), "flip", ...}
##   difference:  {"id" (which thing), "t" (colour, count, presence, size, direction, shape), "set": {...}}
##
## Later things are painted over earlier ones. tools/check.sh checks every level: nothing
## covers a difference, differences are apart from each other and from the edge, colours
## also differ for colour-blind eyes, and so on (see scripts/validator.gd).

const Pal = preload("res://scripts/art/pal.gd")

const DEEP_BLUE := Color("2f6bd0")
const DEEP_PURPLE := Color("6a4fc0")

static var _all: Array = []


static func count() -> int:
	return all().size()


static func get_level(n: int) -> Dictionary:
	return all()[clampi(n, 1, count()) - 1]


## Ages 4 (levels 1-4), 5-6 (5-10), 7 and up (11-15).
static func tier(n: int) -> int:
	return 1 if n <= 4 else (2 if n <= 10 else 3)


static func all() -> Array:
	if _all.is_empty():
		_all = [_farm(), _pond(), _toys(), _picnic(), _forest(), _seaside(), _undersea(), _kitchen(),
			_garden(), _snow(), _space(), _birthday(), _market(), _camp(), _castle()]
		for i in _all.size():
			_all[i]["n"] = i + 1
	return _all


static func _farm() -> Dictionary:
	return {
		"key": "farm", "music": "level_a", "amb": ["clouds", "motes"],
		"bg": {"k": "meadow", "h": 470.0, "path": true, "seed": 1.0},
		"objs": [
			{"id": "sun", "k": "sun", "x": 120, "y": 120, "s": 0.95},
			{"id": "cloud", "k": "cloud", "x": 590, "y": 110, "s": 1.3},
			{"id": "barn", "k": "house", "style": "barn", "x": 210, "y": 545, "s": 1.05, "c": Pal.RED, "c2": Pal.BROWN},
			{"id": "tree", "k": "tree", "x": 630, "y": 525, "s": 1.2, "n": 3},
			{"id": "fence", "k": "fence", "x": 430, "y": 560, "s": 0.9, "n": 4},
			{"id": "cow", "k": "beast", "sp": "cow", "x": 590, "y": 735, "s": 1.3, "flip": true, "bell": true},
			{"id": "pig", "k": "beast", "sp": "pig", "x": 160, "y": 745, "s": 1.05},
			{"id": "chick", "k": "duck", "x": 370, "y": 730, "s": 0.95},
		],
		"diffs": [
			{"id": "barn", "t": "color", "set": {"c": Pal.YELLOW}},
			{"id": "tree", "t": "count", "set": {"n": 6}},
			{"id": "chick", "t": "presence", "set": {"hide": true}},
		],
	}


static func _pond() -> Dictionary:
	return {
		"key": "pond", "music": "level_a", "amb": ["clouds", "glints"],
		"bg": {"k": "pond", "h": 330.0},
		"objs": [
			{"id": "cloud", "k": "cloud", "x": 190, "y": 105, "s": 1.25},
			{"id": "butterfly", "k": "butterfly", "x": 560, "y": 230, "s": 1.0, "c": Pal.PINK},
			{"id": "reed", "k": "reed", "x": 90, "y": 600, "s": 1.25, "n": 3},
			{"id": "duck", "k": "duck", "x": 560, "y": 480, "s": 1.25, "water": true},
			{"id": "fish", "k": "fish", "x": 250, "y": 470, "s": 1.25, "c": Pal.ORANGE, "rot": -18.0},
			{"id": "pad", "k": "lilypad", "x": 330, "y": 660, "s": 1.5},
			{"id": "frog", "k": "critter", "sp": "frog", "x": 330, "y": 668, "s": 0.95},
			{"id": "lotus", "k": "flower", "sp": "lotus", "pad": true, "x": 610, "y": 660, "s": 1.2, "c": Pal.PINK},
			{"id": "turtle", "k": "turtle", "x": 640, "y": 782, "s": 1.0, "flip": true},
		],
		"diffs": [
			{"id": "duck", "t": "direction", "set": {"flip": true}},
			{"id": "fish", "t": "size", "set": {"s": 0.65}},
			{"id": "butterfly", "t": "presence", "set": {"hide": true}},
		],
	}


static func _toys() -> Dictionary:
	return {
		"key": "toys", "music": "level_b", "amb": ["motes"],
		"bg": {"k": "room", "h": 500.0, "wall": Color("cfe6ff"), "pattern": "stars", "floor": Color("e9b97c"), "rug": Pal.PINK},
		"objs": [
			{"id": "window", "k": "window", "x": 190, "y": 205, "s": 1.0, "view": "sun", "curtain": Pal.PINK},
			{"id": "frame", "k": "frame", "x": 480, "y": 150, "s": 1.1, "pic": "boat"},
			{"id": "lamp", "k": "lamp", "x": 705, "y": 545, "s": 1.15, "c": Pal.YELLOW},
			{"id": "bear", "k": "critter", "sp": "bear", "x": 420, "y": 650, "s": 1.3, "hat": "bow", "hat_c": Pal.RED},
			{"id": "blocks", "k": "blocks", "x": 150, "y": 690, "s": 1.0, "n": 2},
			{"id": "robot", "k": "robot", "x": 610, "y": 700, "s": 0.95, "c": Pal.BLUE},
			{"id": "train", "k": "train", "x": 330, "y": 782, "s": 0.8, "n": 1},
			{"id": "ball", "k": "ball", "x": 725, "y": 770, "s": 0.85, "c": Pal.RED},
		],
		"diffs": [
			{"id": "window", "t": "shape", "set": {"shape": "round"}},
			{"id": "blocks", "t": "count", "set": {"n": 4}},
			{"id": "robot", "t": "color", "set": {"c": Pal.YELLOW}},
		],
	}


static func _picnic() -> Dictionary:
	return {
		"key": "picnic", "music": "level_a", "amb": ["clouds", "petals"],
		"bg": {"k": "meadow", "h": 440.0, "trees": true, "blanket": Pal.RED, "seed": 4.0},
		"objs": [
			{"id": "tree", "k": "tree", "x": 130, "y": 520, "s": 1.15, "shape": "cloud"},
			{"id": "balloon", "k": "balloon", "x": 640, "y": 190, "s": 1.05, "c": Pal.PINK, "string": 170.0},
			{"id": "bird", "k": "bird", "x": 640, "y": 545, "s": 1.1, "c": Pal.BLUE},
			{"id": "bunny", "k": "critter", "sp": "bunny", "x": 400, "y": 615, "s": 1.2, "expr": "joy"},
			{"id": "basket", "k": "basket", "x": 190, "y": 710, "s": 1.1, "n": 3},
			{"id": "melon", "k": "fruit", "sp": "watermelon", "x": 570, "y": 725, "s": 1.15},
			{"id": "cupcake", "k": "cupcake", "x": 380, "y": 760, "s": 0.9},
			{"id": "flower", "k": "flower", "x": 735, "y": 700, "s": 1.0, "c": Pal.LILAC},
		],
		"diffs": [
			{"id": "balloon", "t": "color", "set": {"c": DEEP_BLUE}},
			{"id": "melon", "t": "size", "set": {"s": 0.62}},
			{"id": "bird", "t": "direction", "set": {"flip": true}},
		],
	}


static func _forest() -> Dictionary:
	return {
		"key": "forest", "music": "level_a", "amb": ["motes"],
		"bg": {"k": "forest"},
		"objs": [
			{"id": "tree", "k": "tree", "x": 125, "y": 530, "s": 1.3, "shape": "cloud"},
			{"id": "owl", "k": "owl", "x": 125, "y": 345, "s": 0.8},
			{"id": "pine", "k": "pine", "x": 700, "y": 510, "s": 1.25},
			{"id": "bush", "k": "bush", "x": 480, "y": 525, "s": 1.05, "n": 3},
			{"id": "bird", "k": "bird", "x": 320, "y": 500, "s": 1.0, "c": Pal.BLUE},
			{"id": "squirrel", "k": "critter", "sp": "squirrel", "x": 330, "y": 660, "s": 0.85},
			{"id": "fox", "k": "critter", "sp": "fox", "x": 560, "y": 715, "s": 1.15},
			{"id": "hedgehog", "k": "hedgehog", "x": 160, "y": 725, "s": 1.05, "apple": true},
			{"id": "mush_a", "k": "mushroom", "x": 420, "y": 775, "s": 0.85, "c": Pal.RED},
			{"id": "mush_b", "k": "mushroom", "x": 735, "y": 640, "s": 0.7, "c": Pal.ORANGE, "n": 3},
			{"id": "flower", "k": "flower", "x": 60, "y": 780, "s": 0.85, "c": Pal.LILAC},
			{"id": "snail", "k": "snail", "x": 680, "y": 745, "s": 0.85},
		],
		"diffs": [
			{"id": "bush", "t": "count", "set": {"n": 6}},
			{"id": "hedgehog", "t": "presence", "set": {"apple": false}},
			{"id": "bird", "t": "color", "set": {"c": Pal.YELLOW}},
			{"id": "snail", "t": "direction", "set": {"flip": true}},
		],
	}


static func _seaside() -> Dictionary:
	return {
		"key": "seaside", "music": "level_a", "amb": ["clouds", "glints"],
		"bg": {"k": "beach"},
		"objs": [
			{"id": "sun", "k": "sun", "x": 115, "y": 115, "s": 0.9},
			{"id": "cloud", "k": "cloud", "x": 620, "y": 95, "s": 1.1},
			{"id": "boat", "k": "boat", "x": 420, "y": 400, "s": 0.85},
			{"id": "palm", "k": "palm", "x": 90, "y": 610, "s": 1.2},
			{"id": "umbrella", "k": "umbrella", "x": 650, "y": 660, "s": 0.95, "c": Pal.RED},
			{"id": "gull", "k": "bird", "x": 250, "y": 560, "s": 0.95, "c": Pal.WHITE, "c2": Pal.WHITE},
			{"id": "castle", "k": "sandcastle", "x": 400, "y": 700, "s": 1.15, "n": 2},
			{"id": "crab", "k": "crab", "x": 560, "y": 775, "s": 0.9},
			{"id": "bucket", "k": "bucket", "x": 205, "y": 725, "s": 0.9, "c": Pal.YELLOW},
			{"id": "ball", "k": "ball", "x": 700, "y": 715, "s": 1.05, "c": Pal.BLUE},
			{"id": "starfish", "k": "starfish", "x": 80, "y": 790, "s": 0.7},
			{"id": "shell", "k": "shell", "x": 500, "y": 785, "s": 0.8},
		],
		"diffs": [
			{"id": "boat", "t": "shape", "set": {"shape": "square"}},
			{"id": "castle", "t": "count", "set": {"n": 3}},
			{"id": "ball", "t": "size", "set": {"s": 0.6}},
			{"id": "bucket", "t": "color", "set": {"c": DEEP_BLUE}},
		],
	}


static func _undersea() -> Dictionary:
	return {
		"key": "undersea", "music": "level_c", "amb": ["bubbles"],
		"bg": {"k": "undersea"},
		"objs": [
			{"id": "whale", "k": "whale", "x": 210, "y": 190, "s": 1.0},
			{"id": "sub", "k": "submarine", "x": 610, "y": 150, "s": 0.8},
			{"id": "fish_a", "k": "fish", "x": 150, "y": 440, "s": 1.15, "c": Pal.ORANGE},
			{"id": "fish_b", "k": "fish", "x": 420, "y": 360, "s": 1.0, "c": Pal.YELLOW, "c2": Pal.BLUE, "n": 1, "flip": true},
			{"id": "jelly", "k": "jellyfish", "x": 680, "y": 440, "s": 1.2},
			{"id": "coral", "k": "coral", "x": 90, "y": 770, "s": 1.0, "c": Pal.RED},
			{"id": "weed_a", "k": "seaweed", "x": 270, "y": 790, "s": 1.0},
			{"id": "weed_b", "k": "seaweed", "x": 745, "y": 795, "s": 0.9, "n": 2, "c": Pal.TEAL},
			{"id": "octopus", "k": "octopus", "x": 370, "y": 610, "s": 1.05},
			{"id": "turtle", "k": "turtle", "x": 140, "y": 630, "s": 0.85},
			{"id": "chest", "k": "chest", "x": 610, "y": 745, "s": 1.0},
			{"id": "starfish", "k": "starfish", "x": 430, "y": 735, "s": 0.8},
		],
		"diffs": [
			{"id": "fish_a", "t": "direction", "set": {"flip": true}},
			{"id": "fish_b", "t": "count", "set": {"n": 3}},
			{"id": "jelly", "t": "size", "set": {"s": 0.7}},
			{"id": "chest", "t": "shape", "set": {"shape": "open"}},
			{"id": "starfish", "t": "presence", "set": {"hide": true}},
		],
	}


static func _kitchen() -> Dictionary:
	return {
		"key": "kitchen", "music": "level_b", "amb": ["motes"],
		"bg": {"k": "room", "h": 440.0, "wall": Color("fff0cf"), "pattern": "tiles", "floor": Color("f2cfa0"), "floor_k": "tiles", "table": Color("ffd9e6")},
		"objs": [
			{"id": "window", "k": "window", "x": 150, "y": 170, "s": 0.9, "view": "cloud"},
			{"id": "clock", "k": "clock", "x": 400, "y": 125, "s": 0.95},
			{"id": "jars", "k": "jars", "x": 640, "y": 200, "s": 1.0},
			{"id": "oven", "k": "oven", "x": 660, "y": 500, "s": 1.0},
			{"id": "pot", "k": "pot", "x": 660, "y": 352, "s": 0.7},
			{"id": "cat", "k": "critter", "sp": "cat", "x": 300, "y": 505, "s": 1.15, "hat": "chef"},
			{"id": "mouse", "k": "critter", "sp": "mouse", "x": 490, "y": 498, "s": 0.6},
			{"id": "cookies", "k": "cookies", "x": 590, "y": 625, "s": 0.85, "n": 4},
			{"id": "cupcake", "k": "cupcake", "x": 255, "y": 615, "s": 0.8},
			{"id": "cake", "k": "cake", "x": 400, "y": 720, "s": 1.1, "n": 3},
			{"id": "teapot", "k": "teapot", "x": 170, "y": 745, "s": 1.0},
			{"id": "cup", "k": "cup", "x": 630, "y": 742, "s": 1.1, "c": Pal.SKY},
		],
		"diffs": [
			{"id": "teapot", "t": "direction", "set": {"flip": true}},
			{"id": "cake", "t": "count", "set": {"n": 5}},
			{"id": "cup", "t": "color", "set": {"c": Pal.RED}},
			{"id": "clock", "t": "shape", "set": {"shape": "square"}},
			{"id": "pot", "t": "presence", "set": {"hide": true}},
		],
	}


static func _garden() -> Dictionary:
	return {
		"key": "garden", "music": "level_a", "amb": ["clouds", "petals"],
		"bg": {"k": "meadow", "h": 450.0, "trees": true, "grass": Color("a4dd70"), "seed": 9.0},
		"objs": [
			{"id": "sun", "k": "sun", "x": 690, "y": 110, "s": 0.85, "shape": "round"},
			{"id": "cloud", "k": "cloud", "x": 230, "y": 100, "s": 1.1},
			{"id": "birdhouse", "k": "birdhouse", "x": 100, "y": 560, "s": 1.0},
			{"id": "sunflower", "k": "flower", "sp": "sunflower", "x": 290, "y": 570, "s": 1.4, "h": 120.0, "n": 12, "c": Pal.YELLOW},
			{"id": "tulip", "k": "flower", "sp": "tulip", "x": 480, "y": 570, "s": 1.25, "c": Pal.PINK},
			{"id": "daisy", "k": "flower", "x": 650, "y": 600, "s": 1.1, "pot": true, "c": Pal.WHITE, "c2": Pal.ORANGE},
			{"id": "bee", "k": "bee", "x": 420, "y": 270, "s": 0.8},
			{"id": "butterfly", "k": "butterfly", "x": 580, "y": 330, "s": 0.85, "c": Pal.PURPLE},
			{"id": "caterpillar", "k": "caterpillar", "x": 300, "y": 722, "s": 0.9, "n": 4},
			{"id": "ladybug", "k": "ladybug", "x": 355, "y": 770, "s": 0.8},
			{"id": "can", "k": "watering_can", "x": 545, "y": 715, "s": 0.9, "c": Pal.SKY},
			{"id": "bunny", "k": "critter", "sp": "bunny", "x": 720, "y": 775, "s": 0.9, "hat": "cap", "hat_c": Pal.GREEN},
		],
		"diffs": [
			{"id": "sunflower", "t": "size", "set": {"s": 0.85}},
			{"id": "tulip", "t": "color", "set": {"c": DEEP_PURPLE}},
			{"id": "can", "t": "direction", "set": {"flip": true}},
			{"id": "butterfly", "t": "shape", "set": {"shape": "pointy"}},
			{"id": "caterpillar", "t": "count", "set": {"n": 6}},
		],
	}


static func _snow() -> Dictionary:
	return {
		"key": "snow", "music": "level_c", "amb": ["snow"],
		"bg": {"k": "snow"},
		"objs": [
			{"id": "cloud_a", "k": "cloud", "x": 600, "y": 100, "s": 1.2},
			{"id": "cloud_b", "k": "cloud", "x": 330, "y": 150, "s": 0.85, "n": 2},
			{"id": "cabin", "k": "house", "x": 170, "y": 530, "s": 0.95, "c": Pal.WOOD, "c2": Pal.RED, "snow": true, "chimney": true, "smoke": true, "n": 1},
			{"id": "pine_a", "k": "pine", "x": 420, "y": 500, "s": 1.0, "snow": true},
			{"id": "pine_b", "k": "pine", "x": 665, "y": 520, "s": 1.3, "snow": true},
			{"id": "igloo", "k": "igloo", "x": 560, "y": 610, "s": 0.8},
			{"id": "bird", "k": "bird", "x": 575, "y": 536, "s": 0.8, "c": Pal.RED},
			{"id": "snowman", "k": "snowman", "x": 310, "y": 710, "s": 1.1, "hat": "top", "scarf": Pal.RED},
			{"id": "bunny", "k": "critter", "sp": "bunny", "x": 110, "y": 760, "s": 0.9, "hat": "beanie", "hat_c": Pal.PURPLE},
			{"id": "penguin", "k": "penguin", "x": 500, "y": 750, "s": 1.0, "scarf": Pal.YELLOW},
			{"id": "sled", "k": "sled", "x": 680, "y": 730, "s": 1.0},
			{"id": "present", "k": "present", "x": 395, "y": 785, "s": 0.7, "c": Pal.GREEN, "c2": Pal.RED},
		],
		"diffs": [
			{"id": "snowman", "t": "presence", "set": {"hat": ""}},
			{"id": "penguin", "t": "color", "set": {"scarf": DEEP_BLUE}},
			{"id": "pine_b", "t": "size", "set": {"s": 0.8}},
			{"id": "sled", "t": "direction", "set": {"flip": true}},
			{"id": "cabin", "t": "count", "set": {"n": 2}},
		],
	}


static func _space() -> Dictionary:
	return {
		"key": "space", "music": "level_c", "amb": ["twinkle"],
		"bg": {"k": "space"},
		"objs": [
			{"id": "saturn", "k": "planet", "x": 135, "y": 140, "s": 1.0, "ring": true, "c": Pal.ORANGE},
			{"id": "earth", "k": "planet", "x": 400, "y": 105, "s": 0.6, "c": Pal.BLUE, "c2": Pal.GREEN, "style": "earth", "face": false},
			{"id": "planet_b", "k": "planet", "x": 690, "y": 125, "s": 0.75, "c": Pal.TEAL, "style": "spots"},
			{"id": "comet", "k": "comet", "x": 300, "y": 290, "s": 0.7, "rot": -18.0},
			{"id": "star_a", "k": "star", "x": 545, "y": 215, "s": 0.6},
			{"id": "star_b", "k": "star", "x": 75, "y": 330, "s": 0.5},
			{"id": "star_c", "k": "star", "x": 745, "y": 300, "s": 0.5},
			{"id": "satellite", "k": "satellite", "x": 660, "y": 430, "s": 0.7, "rot": -12.0},
			{"id": "ufo", "k": "ufo", "x": 200, "y": 450, "s": 0.95, "n": 3},
			{"id": "rocket", "k": "rocket", "x": 470, "y": 480, "s": 1.1},
			{"id": "flag", "k": "flag", "x": 620, "y": 720, "s": 1.0, "c": Pal.RED},
			{"id": "robot", "k": "robot", "x": 735, "y": 740, "s": 0.7, "c": Pal.LILAC},
			{"id": "rover", "k": "rover", "x": 150, "y": 735, "s": 1.0},
			{"id": "cat", "k": "critter", "sp": "cat", "x": 330, "y": 760, "s": 0.95, "helmet": true},
			{"id": "alien", "k": "critter", "sp": "alien", "x": 490, "y": 780, "s": 0.85},
			{"id": "rock", "k": "rock", "x": 600, "y": 790, "s": 0.6, "face": true, "c": Color("b3a8d8")},
		],
		"diffs": [
			{"id": "saturn", "t": "presence", "set": {"ring": false}},
			{"id": "ufo", "t": "count", "set": {"n": 5}},
			{"id": "rocket", "t": "shape", "set": {"shape": "square"}},
			{"id": "rover", "t": "direction", "set": {"flip": true}},
			{"id": "flag", "t": "color", "set": {"c": Pal.YELLOW}},
		],
	}


static func _birthday() -> Dictionary:
	return {
		"key": "birthday", "music": "level_b", "amb": ["confetti"],
		"bg": {"k": "room", "h": 440.0, "wall": Color("ffe1ec"), "pattern": "dots", "bunting": true, "floor": Color("e9b97c"), "table": Color("fff3c4")},
		"objs": [
			{"id": "balloon_a", "k": "balloon", "x": 100, "y": 190, "s": 0.95, "c": Pal.RED, "string": 150.0},
			{"id": "balloon_b", "k": "balloon", "x": 700, "y": 180, "s": 0.95, "c": Pal.BLUE, "string": 150.0},
			{"id": "balloon_c", "k": "balloon", "x": 560, "y": 250, "s": 0.75, "c": Pal.YELLOW, "shape": "star", "string": 120.0},
			{"id": "frame", "k": "frame", "x": 390, "y": 215, "s": 1.0, "pic": "heart"},
			{"id": "bear", "k": "critter", "sp": "bear", "x": 230, "y": 520, "s": 1.2, "hat": "party", "hat_c": Pal.TEAL, "expr": "joy"},
			{"id": "bunny", "k": "critter", "sp": "bunny", "x": 545, "y": 520, "s": 1.1, "hat": "bow", "hat_c": Pal.PINK},
			{"id": "cat", "k": "critter", "sp": "cat", "x": 720, "y": 520, "s": 0.9, "hat": "party", "hat_c": Pal.PURPLE},
			{"id": "cookies", "k": "cookies", "x": 250, "y": 625, "s": 0.7},
			{"id": "cup", "k": "cup", "x": 590, "y": 630, "s": 0.8, "c": Pal.TEAL, "steam": false},
			{"id": "lollipop", "k": "lollipop", "x": 660, "y": 600, "s": 0.6, "c": Pal.PINK},
			{"id": "cake", "k": "cake", "x": 400, "y": 715, "s": 1.2, "n": 3, "c": Pal.ROSE},
			{"id": "present_a", "k": "present", "x": 125, "y": 730, "s": 1.0, "c": Pal.PINK, "c2": Pal.YELLOW, "style": "dots"},
			{"id": "present_b", "k": "present", "x": 700, "y": 745, "s": 0.95, "c": Pal.GREEN, "c2": Pal.RED},
			{"id": "cupcake_a", "k": "cupcake", "x": 250, "y": 770, "s": 0.8, "c": Pal.LILAC},
			{"id": "cupcake_b", "k": "cupcake", "x": 520, "y": 765, "s": 0.85},
			{"id": "berry", "k": "fruit", "sp": "strawberry", "x": 340, "y": 790, "s": 0.6},
		],
		"diffs": [
			{"id": "balloon_b", "t": "shape", "set": {"shape": "heart"}},
			{"id": "cake", "t": "count", "set": {"n": 5}},
			{"id": "present_a", "t": "color", "set": {"c": DEEP_BLUE}},
			{"id": "cupcake_b", "t": "presence", "set": {"cherry": false}},
			{"id": "present_b", "t": "size", "set": {"s": 0.58}},
		],
	}


static func _market() -> Dictionary:
	return {
		"key": "market", "music": "level_a", "amb": ["clouds", "motes"],
		"bg": {"k": "market"},
		"objs": [
			{"id": "sun", "k": "sun", "x": 700, "y": 100, "s": 0.7},
			{"id": "cloud", "k": "cloud", "x": 400, "y": 85, "s": 1.0},
			{"id": "lamp", "k": "lamppost", "x": 405, "y": 545, "s": 0.95},
			{"id": "bear", "k": "critter", "sp": "bear", "x": 220, "y": 545, "s": 0.95},
			{"id": "stall_a", "k": "stall", "x": 220, "y": 560, "s": 1.0, "c": Pal.ORANGE},
			{"id": "pig", "k": "critter", "sp": "pig", "x": 595, "y": 530, "s": 0.9},
			{"id": "stall_b", "k": "stall", "x": 595, "y": 545, "s": 0.95, "c": Pal.TEAL, "c2": Pal.LEMON},
			{"id": "bird", "k": "bird", "x": 600, "y": 330, "s": 0.8, "c": Pal.RED},
			{"id": "crate_a", "k": "crate", "x": 120, "y": 650, "s": 1.0, "sp": "orange", "n": 3},
			{"id": "crate_b", "k": "crate", "x": 320, "y": 665, "s": 1.0, "sp": "apple", "c": Pal.RED, "n": 5},
			{"id": "pumpkin", "k": "pumpkin", "x": 540, "y": 650, "s": 0.95},
			{"id": "melon", "k": "fruit", "sp": "watermelon", "x": 220, "y": 780, "s": 0.7},
			{"id": "pot", "k": "flower", "x": 60, "y": 790, "s": 0.8, "pot": true, "c": Pal.PINK},
			{"id": "bunny", "k": "critter", "sp": "bunny", "x": 420, "y": 785, "s": 1.0, "hat": "bow", "hat_c": Pal.RED},
			{"id": "basket", "k": "basket", "x": 520, "y": 790, "s": 0.65, "sp": "pear", "c2": Pal.LIME},
			{"id": "dog", "k": "beast", "sp": "dog", "x": 685, "y": 742, "s": 0.75},
		],
		"diffs": [
			{"id": "stall_a", "t": "color", "set": {"c": DEEP_PURPLE}},
			{"id": "crate_a", "t": "count", "set": {"n": 5}},
			{"id": "crate_b", "t": "shape", "set": {"sp": "pear"}},
			{"id": "pumpkin", "t": "size", "set": {"s": 0.58}},
			{"id": "dog", "t": "direction", "set": {"flip": true}},
			{"id": "bird", "t": "presence", "set": {"hide": true}},
		],
	}


static func _camp() -> Dictionary:
	return {
		"key": "camp", "music": "level_c", "amb": ["twinkle", "fireflies"],
		"bg": {"k": "night"},
		"objs": [
			{"id": "moon", "k": "moon", "x": 130, "y": 125, "s": 1.0},
			{"id": "star_a", "k": "star", "x": 400, "y": 100, "s": 0.6},
			{"id": "star_b", "k": "star", "x": 640, "y": 170, "s": 0.7},
			{"id": "pine_a", "k": "pine", "x": 105, "y": 545, "s": 1.25, "c": Color("2f7a5c")},
			{"id": "pine_b", "k": "pine", "x": 715, "y": 520, "s": 1.05, "c": Color("2f7a5c")},
			{"id": "owl", "k": "owl", "x": 735, "y": 430, "s": 0.6},
			{"id": "bush", "k": "bush", "x": 560, "y": 525, "s": 0.9, "c": Color("2f7a5c")},
			{"id": "tent", "k": "tent", "x": 300, "y": 600, "s": 1.1, "c": Pal.ORANGE, "flag": true},
			{"id": "lantern", "k": "lantern", "x": 455, "y": 610, "s": 0.85},
			{"id": "bear", "k": "critter", "sp": "bear", "x": 575, "y": 600, "s": 0.75, "expr": "joy"},
			{"id": "mushroom", "k": "mushroom", "x": 705, "y": 655, "s": 0.95},
			{"id": "backpack", "k": "backpack", "x": 100, "y": 700, "s": 1.0, "c": Pal.YELLOW},
			{"id": "fire", "k": "campfire", "x": 505, "y": 700, "s": 1.0, "n": 3},
			{"id": "teapot", "k": "teapot", "x": 300, "y": 745, "s": 0.75, "c": Pal.SKY, "steam": true},
			{"id": "fox", "k": "critter", "sp": "fox", "x": 610, "y": 790, "s": 0.95},
			{"id": "rock", "k": "rock", "x": 420, "y": 792, "s": 0.7, "face": true},
		],
		"diffs": [
			{"id": "moon", "t": "shape", "set": {"shape": "full"}},
			{"id": "tent", "t": "presence", "set": {"flag": false}},
			{"id": "fire", "t": "count", "set": {"n": 1}},
			{"id": "mushroom", "t": "size", "set": {"s": 0.55}},
			{"id": "backpack", "t": "color", "set": {"c": DEEP_BLUE}},
			{"id": "teapot", "t": "direction", "set": {"flip": true}},
		],
	}


static func _castle() -> Dictionary:
	return {
		"key": "castle", "music": "level_a", "amb": ["clouds", "sparkles"],
		"bg": {"k": "fairy"},
		"objs": [
			{"id": "sun", "k": "sun", "x": 700, "y": 100, "s": 0.75},
			{"id": "cloud_a", "k": "cloud", "x": 110, "y": 105, "s": 1.0},
			{"id": "cloud_b", "k": "cloud", "x": 500, "y": 70, "s": 0.8, "n": 2},
			{"id": "rainbow", "k": "rainbow", "x": 420, "y": 470, "s": 1.45},
			{"id": "tree", "k": "tree", "x": 715, "y": 520, "s": 0.85, "n": 4, "c2": Pal.PINK},
			{"id": "castle", "k": "castle", "x": 225, "y": 565, "s": 1.0, "n": 3},
			{"id": "kite", "k": "kite", "x": 430, "y": 215, "s": 0.7},
			{"id": "airballoon", "k": "airballoon", "x": 620, "y": 280, "s": 0.9, "c": Pal.RED, "c2": Pal.LEMON},
			{"id": "butterfly", "k": "butterfly", "x": 500, "y": 470, "s": 0.55, "c": Pal.SKY},
			{"id": "dragon", "k": "beast", "sp": "dragon", "x": 615, "y": 655, "s": 1.0},
			{"id": "mushroom", "k": "mushroom", "x": 120, "y": 705, "s": 1.2, "door": true, "c": Pal.PURPLE},
			{"id": "bunny", "k": "critter", "sp": "bunny", "x": 330, "y": 745, "s": 1.0, "hat": "crown", "hat_c": Pal.RED},
			{"id": "unicorn", "k": "beast", "sp": "unicorn", "x": 480, "y": 785, "s": 0.8, "c2": Pal.PINK},
			{"id": "frog", "k": "critter", "sp": "frog", "x": 705, "y": 790, "s": 0.65},
			{"id": "flower_a", "k": "flower", "x": 600, "y": 790, "s": 0.8, "c": Pal.ROSE},
			{"id": "flower_b", "k": "flower", "sp": "tulip", "x": 225, "y": 790, "s": 0.8, "c": Pal.ORANGE},
		],
		"diffs": [
			{"id": "castle", "t": "count", "set": {"n": 2}},
			{"id": "kite", "t": "shape", "set": {"shape": "round"}},
			{"id": "airballoon", "t": "color", "set": {"c2": DEEP_BLUE}},
			{"id": "dragon", "t": "direction", "set": {"flip": true}},
			{"id": "bunny", "t": "presence", "set": {"hat": ""}},
			{"id": "mushroom", "t": "size", "set": {"s": 0.7}},
		],
	}
