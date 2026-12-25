extends Node
## Global game data (autoload "Game"): the save file, the language and the test switches.
##
## Test switches go after "--" on the command line, e.g.
##   godot --headless --path . -- --selftest --no-save
##   --selftest [--fast]   every check that needs no screen (see scripts/test/selftest.gd)
##   --resizetest          fold and unfold the screen in the middle of a round
##   --level N             start on adventure level N
##   --battle N            start a battle against opponent N (1-3)
##   --screen NAME         title, modes, map, friends, win, again, levelwin
##   --lang zh|en          language for this run
##   --demo                the test bot plays the child's side
##   --aim DEG             hold the aim line at this angle
##   --incoming N          (battle) N bubbles are on their way to the child at once
##   --seed N              fixed bubbles
##   --speed X             run X times faster
##   --unlock              every level is open
##   --tutorial            show the first-time hints even with --no-save
##   --no-save             never touch the save file

const SAVE_PATH := "user://save.json"
const Strings = preload("res://scripts/strings.gd")
const UI = preload("res://scripts/ui/ui.gd")
const Levels = preload("res://scripts/sim/levels.gd")

signal language_changed

var save := {
	"music": true, "sfx": true, "voice": true, "lang": "",
	"stars": {}, "wins": {}, "seen": {},
}
var args: PackedStringArray
var no_save := false
var unlock_all := false
var lang := "zh"
var save_path := SAVE_PATH


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	args = OS.get_cmdline_user_args()
	no_save = args.has("--no-save")
	unlock_all = args.has("--unlock")
	if not no_save:
		load_save()
	var forced := arg_value("--lang")
	if forced == "zh" or forced == "en":
		lang = forced
	elif save.lang == "zh" or save.lang == "en":
		lang = save.lang
	else:
		lang = "zh" if OS.get_locale_language().to_lower().begins_with("zh") else "en"
	_set_font()
	if arg_value("--speed") != "":
		Engine.time_scale = clampf(float(arg_value("--speed")), 0.1, 20.0)


## Everything is written in the playful ZCOOL KuaiLe. It is set here and not in the
## project settings so that the engine's own plain font stays available for numbers
## (see UI.digits()).
func _set_font() -> void:
	UI.digits()
	ThemeDB.get_default_theme().default_font = load("res://assets/fonts/ZCOOLKuaiLe-Regular.ttf")


## Value that follows a switch such as "--level 3" ("" when the switch is absent).
func arg_value(switch: String) -> String:
	var i := args.find(switch)
	if i >= 0 and i + 1 < args.size():
		return args[i + 1]
	return ""


## The text for a key in the current language.
func t(key: String) -> String:
	return Strings.text(key, lang)


func set_lang(value: String) -> void:
	lang = value
	save.lang = value
	write()
	language_changed.emit()


func toggle(key: String) -> bool:
	save[key] = not bool(save[key])
	write()
	return save[key]


# ------------------------------------------------------------------ progress

func stars(level: int) -> int:
	return clampi(int(save.stars.get(str(level), 0)), 0, 3)


func total_stars() -> int:
	var total := 0
	for n in range(1, Levels.count() + 1):
		total += stars(n)
	return total


func is_unlocked(level: int) -> bool:
	return level <= 1 or unlock_all or stars(level - 1) > 0


## The level the child most likely wants next: the first one not finished yet.
func next_level() -> int:
	for n in range(1, Levels.count() + 1):
		if stars(n) == 0:
			return n
	return Levels.count()


## Stars are only ever gained.
func complete_level(level: int, earned: int) -> void:
	save.stars[str(level)] = maxi(stars(level), clampi(earned, 1, 3))
	write()


func wins(tier: int) -> int:
	return maxi(0, int(save.wins.get(str(tier), 0)))


func add_win(tier: int) -> void:
	save.wins[str(tier)] = wins(tier) + 1
	write()


func seen(key: String) -> bool:
	if args.has("--tutorial"):
		return false
	return bool(save.seen.get(key, false))


func mark_seen(key: String) -> void:
	if not seen(key):
		save.seen[key] = true
		write()


# ------------------------------------------------------------------ the file

func write() -> void:
	if no_save:
		return
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(save))


func load_save() -> void:
	if not FileAccess.file_exists(save_path):
		return
	# (JSON.new().parse() rather than JSON.parse_string(): a broken file is no reason
	# to print an error.)
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(save_path)) != OK:
		return
	var parsed: Variant = json.data
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	for key in ["music", "sfx", "voice"]:
		if typeof(parsed.get(key)) == TYPE_BOOL:
			save[key] = parsed[key]
	if typeof(parsed.get("lang")) == TYPE_STRING and parsed.lang in ["zh", "en", ""]:
		save.lang = parsed.lang
	if typeof(parsed.get("stars")) == TYPE_DICTIONARY:
		for key: Variant in parsed.stars:
			var n := int(str(key))
			if n >= 1 and n <= Levels.count():
				save.stars[str(n)] = clampi(int(parsed.stars[key]), 0, 3)
	if typeof(parsed.get("wins")) == TYPE_DICTIONARY:
		for key: Variant in parsed.wins:
			save.wins[str(int(str(key)))] = maxi(0, int(parsed.wins[key]))
	if typeof(parsed.get("seen")) == TYPE_DICTIONARY:
		for key: Variant in parsed.seen:
			save.seen[str(key)] = bool(parsed.seen[key])
