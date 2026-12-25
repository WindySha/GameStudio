extends Node
## Global game data (autoload "Game"): the save file and the debug switches.
##
## Debug switches go after "--" on the command line, e.g.
##   godot --headless --path . -- --selftest --no-save
##   --selftest [--level N] [--from N] [--fast] [--deadends]   solve every island and let
##                    the bot play it; --deadends also looks for ways to get stuck
##   --solve N [--loose] [--nodew] [--deadends]   print one solution step by step
##   --inputtest [PART]   made-up fingers and mouse on the real play screen; PART is one of
##                    fox, view, things, panels (default: all of them, one after the other)
##   --level N        start on island N
##   --demo N         start on island N and let the bot play it on screen
##   --tour           (with --demo) carry on with the next island, up to the ending
##   --log            print where everything is on the screen every two seconds
##   --screen NAME    start on "map" or "ending"
##   --touch          show the touch controls even without a touch screen
##   --unlock         every island is open
##   --no-save        never touch the save file
##
## A phone cannot be given switches, so the save file may carry them instead:
##   "debug": {"unlock": true, "demo": 5, "tour": true, "level": 3, "log": true}

const SAVE_PATH := "user://save.json"
const Levels = preload("res://scripts/levels.gd")

var save := {"music": true, "sfx": true, "levels": {}, "story": false, "turned": false}
var args: PackedStringArray
var no_save := false
var unlock_all := false
var debug := {}


func _ready() -> void:
	args = OS.get_cmdline_user_args()
	no_save = args.has("--no-save")
	unlock_all = args.has("--unlock")
	if not no_save:
		_load()
	if debug.get("unlock", false):
		unlock_all = true


## Value that follows a switch such as "--level 3" ("" when the switch is absent).
func arg_value(switch: String) -> String:
	var i := args.find(switch)
	if i >= 0 and i + 1 < args.size():
		return args[i + 1]
	return str(debug.get(switch.trim_prefix("--"), ""))


func has_touch() -> bool:
	return args.has("--touch") or DisplayServer.is_touchscreen_available()


func level_data(number: int) -> Dictionary:
	var key := str(number)
	if not save.levels.has(key):
		save.levels[key] = {"done": false, "dew": 0}
	return save.levels[key]


func is_done(number: int) -> bool:
	return bool(level_data(number).done)


func is_unlocked(number: int) -> bool:
	return number == 1 or unlock_all or is_done(number - 1)


## Bits 0..2 say which of the three dew drops of an island have ever been collected.
func dew_mask(number: int) -> int:
	return int(level_data(number).dew)


func dew_count(number: int) -> int:
	var mask := dew_mask(number)
	return (mask & 1) + ((mask >> 1) & 1) + ((mask >> 2) & 1)


func total_dew() -> int:
	var total := 0
	for n in range(1, Levels.count() + 1):
		total += dew_count(n)
	return total


func lit_count() -> int:
	var total := 0
	for n in range(1, Levels.count() + 1):
		if is_done(n):
			total += 1
	return total


## The island the player most likely wants next: the first one not yet finished.
func next_level() -> int:
	for n in range(1, Levels.count() + 1):
		if not is_done(n):
			return n
	return Levels.count()


func complete(number: int, mask: int) -> void:
	var data := level_data(number)
	data.done = true
	data.dew = int(data.dew) | mask
	write()


func write() -> void:
	if no_save:
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(save))


func _load() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	for key in ["music", "sfx", "story", "turned"]:
		if typeof(parsed.get(key)) == TYPE_BOOL:
			save[key] = parsed[key]
	if typeof(parsed.get("levels")) == TYPE_DICTIONARY:
		for key in parsed.levels:
			var entry: Variant = parsed.levels[key]
			if typeof(entry) == TYPE_DICTIONARY:
				save.levels[str(key)] = {"done": bool(entry.get("done", false)), "dew": clampi(int(entry.get("dew", 0)), 0, 7)}
	if typeof(parsed.get("debug")) == TYPE_DICTIONARY:
		debug = parsed.debug
		save["debug"] = debug
