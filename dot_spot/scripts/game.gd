extends Node
## Global game data (autoload "Game"): the save file, the language and the test switches.
##
## Test switches go after "--" on the command line, e.g.
##   godot --headless --path . -- --selftest --no-save
##   --selftest         check every level and the game rules, then quit (see scripts/selftest.gd)
##   --level N          start in picture N
##   --screen NAME      start on "map" or "win" (the celebration of --level N)
##   --found K          (with --level) the first K differences are already found
##   --hint             (with --level) show the strongest hint at once
##   --zones            (with --level) draw the tap zones
##   --rest             (with --level) show Dotty's "take your time" bubble
##   --lang zh|en       language, instead of the system's
##   --unlock           every picture is open
##   --done N           the first N pictures are finished (never saved; for screenshots)
##   --no-save          never touch the save file
##   --safe l,t,r,b     pretend the screen has these insets (in pixels), like a phone cut-out
##   --quiet            no text-to-speech

const SAVE_PATH := "user://save.json"
const Strings = preload("res://scripts/strings.gd")
const Levels = preload("res://scripts/levels.gd")

signal language_changed

var save := {"music": true, "sfx": true, "voice": true, "lang": "", "done": {}, "seen_demo": false}
var args: PackedStringArray
var no_save := false
var unlock_all := false
var lang := "zh"


func _ready() -> void:
	args = OS.get_cmdline_user_args()
	no_save = args.has("--no-save")
	unlock_all = args.has("--unlock")
	if not no_save:
		_load()
	var done_n := int(arg_value("--done"))
	if done_n > 0:
		no_save = true
		save.done = {}
		for n in range(1, mini(done_n, Levels.count()) + 1):
			save.done[str(n)] = true
	lang = save.lang if save.lang in ["zh", "en"] else system_lang()
	var forced := arg_value("--lang")
	if forced in ["zh", "en"]:
		lang = forced


static func system_lang() -> String:
	return "zh" if OS.get_locale_language().to_lower().begins_with("zh") else "en"


## Value that follows a switch such as "--level 3" ("" when the switch is absent).
func arg_value(switch: String) -> String:
	var i := args.find(switch)
	if i >= 0 and i + 1 < args.size():
		return args[i + 1]
	return ""


func t(key: String) -> String:
	return Strings.text(key, lang)


func set_lang(value: String) -> void:
	lang = value
	save.lang = value
	write()
	language_changed.emit()


func toggle(setting: String) -> bool:
	save[setting] = not save[setting]
	write()
	return save[setting]


func is_done(n: int) -> bool:
	return bool(save.done.get(str(n), false))


func is_unlocked(n: int) -> bool:
	return n == 1 or unlock_all or is_done(n - 1)


func done_count() -> int:
	var total := 0
	for n in range(1, Levels.count() + 1):
		if is_done(n):
			total += 1
	return total


## The picture the child most likely wants next: the first one not yet finished.
func next_level() -> int:
	for n in range(1, Levels.count() + 1):
		if not is_done(n):
			return n
	return Levels.count()


func complete(n: int) -> void:
	save.done[str(n)] = true
	write()


func write(path := SAVE_PATH) -> void:
	if no_save:
		return
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(save))


func _load() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	read_save(FileAccess.get_file_as_string(SAVE_PATH))


## Takes over what is valid in a saved text and ignores the rest.
func read_save(text: String) -> void:
	var json := JSON.new()
	if json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return
	var parsed: Dictionary = json.data
	for key: String in ["music", "sfx", "voice", "seen_demo"]:
		if typeof(parsed.get(key)) == TYPE_BOOL:
			save[key] = parsed[key]
	if parsed.get("lang") in ["zh", "en"]:
		save.lang = parsed.lang
	if typeof(parsed.get("done")) == TYPE_DICTIONARY:
		for key: Variant in parsed.done:
			var n := int(str(key))
			if n >= 1 and n <= Levels.count() and typeof(parsed.done[key]) == TYPE_BOOL and parsed.done[key]:
				save.done[str(n)] = true


## The part of the screen that is free of cut-outs, rounded corners and the gesture bar,
## in the coordinates the game draws in.
func safe_rect(vp: Viewport) -> Rect2:
	var size := vp.get_visible_rect().size
	var win := Vector2(DisplayServer.window_get_size())
	if win.x < 1.0 or win.y < 1.0:
		return Rect2(Vector2.ZERO, size)
	var inset := [0.0, 0.0, 0.0, 0.0]    # left, top, right, bottom, in real pixels
	var forced := arg_value("--safe")
	if forced != "":
		var parts := forced.split(",")
		for i in mini(4, parts.size()):
			inset[i] = float(parts[i])
	elif OS.has_feature("android") or OS.has_feature("ios"):
		var safe := DisplayServer.get_display_safe_area()
		if safe.size.x > 0 and safe.size.y > 0:
			inset = [float(safe.position.x), float(safe.position.y), win.x - float(safe.end.x), win.y - float(safe.end.y)]
	return inset_rect(size, win, inset)


## (Separate so that the tests can call it.) Insets that make no sense are ignored.
static func inset_rect(size: Vector2, win: Vector2, inset: Array) -> Rect2:
	var k := size.x / win.x
	var l := clampf(inset[0], 0.0, win.x * 0.2) * k
	var t := clampf(inset[1], 0.0, win.y * 0.2) * k
	var r := clampf(inset[2], 0.0, win.x * 0.2) * k
	var b := clampf(inset[3], 0.0, win.y * 0.2) * k
	return Rect2(l, t, size.x - l - r, size.y - t - b)
