extends Node
## Global game data (autoload "Game"): the save file, room list and debug switches.
##
## Debug switches go after "--" on the command line, e.g.
##   godot --headless --path . -- --selftest --no-save
##   godot --headless --path . -- --autoplay --no-save
##   --room N         jump straight into room N
##   --steps K        (with --room) play the first K walkthrough steps, then stop
##   --psteps M       (with --room/--steps) play M moves of the puzzle left open
##   --screen NAME    start on "map", "ending" (chapter one) or "finale" (the very end)
##   --chapter C      (with --screen map) show chapter C (1-5)
##   --puzzle PATH    open one puzzle in an empty room, e.g. --puzzle res://scripts/puzzles/lights.gd
##   --sample K       (with --puzzle) use the puzzle's K-th sample parameters (default 0)
##   --unlock         every room is open
##   --no-save        never touch the save file

const SAVE_PATH := "user://save.json"
## Five chapters of six rooms. Each chapter is harder than the one before: the first is
## for 8-year-olds, the last is a real challenge for grown-ups.
const CHAPTERS := [
	{"name": "救出教授", "level": "入门", "age": "8 岁+", "color": Color("c9773e")},
	{"name": "城堡东翼", "level": "进阶", "age": "10 岁+", "color": Color("3fb6a0")},
	{"name": "地下迷宫", "level": "挑战", "age": "12 岁+", "color": Color("7a68d8")},
	{"name": "观星塔", "level": "困难", "age": "15 岁+", "color": Color("4d8fe8")},
	{"name": "谜语之心", "level": "大师", "age": "成人挑战", "color": Color("d9624f")},
]
const ROOMS_PER_CHAPTER := 6
const ROOMS := [
	{"id": 1, "name": "教授的书房", "skill": "观察 · 数数 · 时间", "script": "res://scripts/rooms/room1.gd", "music": "room_a"},
	{"id": 2, "name": "咕噜实验室", "skill": "称重 · 量水 · 找规律", "script": "res://scripts/rooms/room2.gd", "music": "room_a"},
	{"id": 3, "name": "法老的宝库", "skill": "图形算式 · 光线 · 搬圆盘", "script": "res://scripts/rooms/room3.gd", "music": "room_b"},
	{"id": 4, "name": "海盗船舱", "skill": "逻辑推理 · 方向 · 过河", "script": "res://scripts/rooms/room4.gd", "music": "room_b"},
	{"id": 5, "name": "星星号太空舱", "skill": "电路 · 数独 · 一笔画", "script": "res://scripts/rooms/room5.gd", "music": "room_c"},
	{"id": 6, "name": "钟楼顶的秘密", "skill": "幻方 · 真假话 · 齿轮", "script": "res://scripts/rooms/room6.gd", "music": "room_c"},
	{"id": 7, "name": "月光音乐室", "skill": "灯阵 · 节拍 · 琴键", "script": "res://scripts/rooms/room7.gd", "music": "room_a"},
	{"id": 8, "name": "无声画廊", "skill": "数织 · 拼图 · 鉴定", "script": "res://scripts/rooms/room8.gd", "music": "room_b"},
	{"id": 9, "name": "城堡大厨房", "skill": "分汤 · 配方 · 火柴", "script": "res://scripts/rooms/room9.gd", "music": "room_a"},
	{"id": 10, "name": "玻璃温室", "skill": "水管 · 猜数 · 规律", "script": "res://scripts/rooms/room10.gd", "music": "room_c"},
	{"id": 11, "name": "旧图书馆", "skill": "棋盘密码 · 推理 · 推车", "script": "res://scripts/rooms/room11.gd", "music": "room_b"},
	{"id": 12, "name": "魔术师后台", "skill": "真假话 · 过桥 · 数独", "script": "res://scripts/rooms/room12.gd", "music": "room_c"},
	{"id": 13, "name": "地窖储藏室", "skill": "挪箱子 · 称硬币 · 算式方阵", "script": "res://scripts/rooms/room13.gd", "music": "room_b"},
	{"id": 14, "name": "废弃矿道", "skill": "跳格迷宫 · 灯阵 · 猜数", "script": "res://scripts/rooms/room14.gd", "music": "room_c"},
	{"id": 15, "name": "地下码头", "skill": "推箱子 · 转盘 · 潮汐", "script": "res://scripts/rooms/room15.gd", "music": "room_a"},
	{"id": 16, "name": "炼金工坊", "skill": "倒药水 · 逻辑门 · 不等式方阵", "script": "res://scripts/rooms/room16.gd", "music": "room_b"},
	{"id": 17, "name": "石碑大厅", "skill": "拼音密码 · 推理 · 火柴", "script": "res://scripts/rooms/room17.gd", "music": "room_c"},
	{"id": 18, "name": "机关中枢", "skill": "数织 · 数独 · 挪钢板", "script": "res://scripts/rooms/room18.gd", "music": "room_a"},
	{"id": 19, "name": "钟表匠工坊", "skill": "转盘 · 跳棋 · 钟面角度", "script": "res://scripts/rooms/room19.gd", "music": "room_b"},
	{"id": 20, "name": "地图室", "skill": "高楼 · 跳格 · 探险家推理", "script": "res://scripts/rooms/room20.gd", "music": "room_c"},
	{"id": 21, "name": "天文台", "skill": "星座数织 · 灯阵 · 猜数", "script": "res://scripts/rooms/room21.gd", "music": "room_a"},
	{"id": 22, "name": "电报室", "skill": "密码轮 · 逻辑门 · 九宫数独", "script": "res://scripts/rooms/room22.gd", "music": "room_b"},
	{"id": 23, "name": "发明家实验室", "skill": "假硬币 · 倒药水 · 电路", "script": "res://scripts/rooms/room23.gd", "music": "room_c"},
	{"id": 24, "name": "塔顶气象站", "skill": "铜马换位 · 挪货箱 · 算式方阵", "script": "res://scripts/rooms/room24.gd", "music": "room_a"},
	{"id": 25, "name": "镜之回廊", "skill": "碎镜拼图 · 火柴 · 镜匠推理", "script": "res://scripts/rooms/room25.gd", "music": "room_b"},
	{"id": 26, "name": "棋室", "skill": "骑士 · 宝石锁 · 杀手数独", "script": "res://scripts/rooms/room26.gd", "music": "room_c"},
	{"id": 27, "name": "沙漏密室", "skill": "分沙 · 过桥 · 宝珠跳棋", "script": "res://scripts/rooms/room27.gd", "music": "room_a"},
	{"id": 28, "name": "星图大殿", "skill": "数织 · 灯阵 · 高楼", "script": "res://scripts/rooms/room28.gd", "music": "room_b"},
	{"id": 29, "name": "机械之心", "skill": "转盘 · 推箱子 · 逻辑门", "script": "res://scripts/rooms/room29.gd", "music": "room_c"},
	{"id": 30, "name": "谜语之心", "skill": "终极推理 · 密码 · 全部本领", "script": "res://scripts/rooms/room30.gd", "music": "room_c"},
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


## Room 0 is the puzzle sandbox used by the "--puzzle" debug switch.
func room_info(id: int) -> Dictionary:
	if id == 0:
		return {"id": 0, "name": "谜题试玩", "skill": "", "script": "res://scripts/rooms/sandbox.gd", "music": "room_a"}
	return ROOMS[id - 1]


## Chapter index (0-based) of a room.
func chapter_of(id: int) -> int:
	return clampi((id - 1) / ROOMS_PER_CHAPTER, 0, CHAPTERS.size() - 1)


func chapter_rooms(chapter: int) -> Array:
	return ROOMS.slice(chapter * ROOMS_PER_CHAPTER, (chapter + 1) * ROOMS_PER_CHAPTER)


func chapter_cleared(chapter: int) -> bool:
	for room in chapter_rooms(chapter):
		if not room_data(room.id).cleared:
			return false
	return true


func chapter_stars(chapter: int) -> int:
	var total := 0
	for room in chapter_rooms(chapter):
		total += int(room_data(room.id).stars)
	return total


## The room the player is most likely to want next: the first one not yet cleared.
func next_room() -> int:
	for room in ROOMS:
		if not room_data(room.id).cleared:
			return room.id
	return ROOMS.size()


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
