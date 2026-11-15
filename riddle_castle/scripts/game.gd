extends Node
## Global game data (autoload "Game"): the save file, room list and debug switches.
##
## Debug switches go after "--" on the command line, e.g.
##   godot --headless --path . -- --selftest --no-save
##   godot --headless --path . -- --autoplay --no-save
##   --room N         jump straight into room N
##   --steps K        (with --room) play the first K walkthrough steps, then stop
##   --psteps M       (with --room/--steps) play M moves of the puzzle left open
##   --screen NAME    start on "map" or "ending"
##   --unlock         every room is open
##   --no-save        never touch the save file

const SAVE_PATH := "user://save.json"
const ROOMS := [
	{"id": 1, "name": "教授的书房", "skill": "观察 · 数数 · 时间", "script": "res://scripts/rooms/room1.gd", "music": "room_a"},
	{"id": 2, "name": "咕噜实验室", "skill": "称重 · 量水 · 找规律", "script": "res://scripts/rooms/room2.gd", "music": "room_a"},
	{"id": 3, "name": "法老的宝库", "skill": "图形算式 · 光线 · 搬圆盘", "script": "res://scripts/rooms/room3.gd", "music": "room_b"},
	{"id": 4, "name": "海盗船舱", "skill": "逻辑推理 · 方向 · 过河", "script": "res://scripts/rooms/room4.gd", "music": "room_b"},
	{"id": 5, "name": "星星号太空舱", "skill": "电路 · 数独 · 一笔画", "script": "res://scripts/rooms/room5.gd", "music": "room_c"},
	{"id": 6, "name": "钟楼顶的秘密", "skill": "幻方 · 真假话 · 齿轮", "script": "res://scripts/rooms/room6.gd", "music": "room_c"},
]

var save := {"music": true, "sfx": true, "intro": false, "rooms": {}}
var args: PackedStringArray
var no_save := false
var unlock_all := false


func _ready() -> void:
	args = OS.get_cmdline_user_args()
	no_save = args.has("--no-save")
	unlock_all = args.has("--unlock")
	if not no_save:
		_load()


## Value that follows a switch such as "--room 3" ("" when the switch is absent).
func arg_value(switch: String) -> String:
	var i := args.find(switch)
	if i >= 0 and i + 1 < args.size():
		return args[i + 1]
	return ""


func room_info(id: int) -> Dictionary:
	return ROOMS[id - 1]


## Saved data of one room: {"cleared": bool, "stars": int, "state": Dictionary}.
func room_data(id: int) -> Dictionary:
	var key := str(id)
	if not save.rooms.has(key):
		save.rooms[key] = {"cleared": false, "stars": 0, "state": {}}
	return save.rooms[key]


func is_unlocked(id: int) -> bool:
	return id == 1 or unlock_all or bool(room_data(id - 1).cleared)


func all_cleared() -> bool:
	for room in ROOMS:
		if not room_data(room.id).cleared:
			return false
	return true


func total_stars() -> int:
	var total := 0
	for room in ROOMS:
		total += int(room_data(room.id).stars)
	return total


## Remembers a room in progress so the player can come back to it later.
func store_room_state(id: int, state: Dictionary) -> void:
	room_data(id).state = state.duplicate(true)
	write()


func complete_room(id: int, stars: int) -> void:
	var data := room_data(id)
	data.cleared = true
	data.stars = maxi(int(data.stars), stars)
	data.state = {}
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
	for key in ["music", "sfx", "intro"]:
		if typeof(parsed.get(key)) == TYPE_BOOL:
			save[key] = parsed[key]
	if typeof(parsed.get("rooms")) == TYPE_DICTIONARY:
		for key in parsed.rooms:
			var entry: Variant = parsed.rooms[key]
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var state: Variant = entry.get("state", {})
			save.rooms[str(key)] = {
				"cleared": bool(entry.get("cleared", false)),
				"stars": clampi(int(entry.get("stars", 0)), 0, 3),
				"state": state if typeof(state) == TYPE_DICTIONARY else {},
			}
