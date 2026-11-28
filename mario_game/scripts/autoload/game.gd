extends Node
## Global game state (autoload "Game"): save data, settings, input bindings
## and the iris-wipe scene transition.

const TILE := 64
const SAVE_PATH := "user://save.json"
const LEVELS_PER_WORLD := 5
## Gems needed in a world (out of 15) to open its bonus stage.
const BONUS_GEMS := 8
## Things that can be kept in the pocket: index = kind - 1. Kinds 1-5 are the
## Player.Power values (they change the panda); 6 and 7 are short boosts.
const ITEM_KINDS: Array[String] = ["big", "shoot", "glide", "rocket", "ice", "candy", "magnet"]
const ITEM_NAMES: Array[String] = ["大力菇", "弹弹菇", "滑翔叶", "火箭靴", "雪花菇", "彩虹糖", "星星磁铁"]
const ITEM_ICONS: Array[String] = ["items/mushroom_big.svg", "items/mushroom_shoot.svg", "items/leaf.svg",
		"items/rocket.svg", "items/mushroom_ice.svg", "items/candy.svg", "items/magnet.svg"]
## What each one costs in the star shop.
const ITEM_PRICES: Array[int] = [30, 40, 40, 60, 60, 80, 50]
const KIND_CANDY := 6
const KIND_MAGNET := 7
const ITEM_MAX := 9
## After this many failed tries at a level, a robot block appears that lets a
## helper robot finish the level.
const ROBOT_AFTER := 3
## Where the five worlds of version 1.0 sit among the twenty worlds of version 2.
const V1_WORLDS: Array[int] = [0, 2, 4, 6, 10]

const SCENE_MENU := "res://scenes/main_menu.tscn"
const SCENE_SELECT := "res://scenes/level_select.tscn"
const SCENE_LEVEL := "res://scenes/level.tscn"
const SCENE_ENDING := "res://scenes/ending.tscn"

const IRIS_SHADER := "
shader_type canvas_item;
uniform float radius = 2.0;
uniform vec2 center = vec2(0.5, 0.5);
uniform float aspect = 1.777;
void fragment() {
	vec2 d = (UV - center) * vec2(aspect, 1.0);
	float a = smoothstep(radius, radius + 0.012, length(d));
	COLOR = vec4(0.09, 0.11, 0.24, a);
}
"

var current_level := 0
var select_world := 0
var save := {"version": 3, "unlocked": 1, "levels": {}, "music": true, "sfx": true,
		"items": {"big": 0, "shoot": 0, "glide": 0, "rocket": 0, "ice": 0, "candy": 0, "magnet": 0},
		"coins": 0, "fails": {}, "controls": "stick"}
## The power-up the panda carries from one level into the next (not saved).
var carry_power := 0
## Developer switches parsed from the command line (after `--`); empty in normal play.
var debug := {}

signal items_changed
## The touch controls were switched between the joystick and the arrow buttons.
signal controls_changed

var _fade_layer: CanvasLayer
var _fade_rect: ColorRect
var _fade_mat: ShaderMaterial
var _busy := false
var _rotate_layer: CanvasLayer
var _paused_before_rotate := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_parse_debug_args()
	_setup_input()
	_load_save()
	_build_fade()
	_match_refresh_rate()
	get_viewport().size_changed.connect(_on_resize)
	_on_resize()
	if not debug.is_empty():
		_debug_start.call_deferred()


# ------------------------------------------------------------------ levels --

## Story levels: 5 per world. The bonus stages come after them in LevelData.LEVELS.
func level_count() -> int:
	return world_count() * LEVELS_PER_WORLD


func all_count() -> int:
	return LevelData.LEVELS.size()


func world_count() -> int:
	return LevelData.WORLDS.size()


func is_bonus(level: int) -> bool:
	return level >= level_count()


func bonus_level(world: int) -> int:
	return level_count() + world


func world_of(level: int) -> int:
	if is_bonus(level):
		return clampi(level - level_count(), 0, world_count() - 1)
	return clampi(level / LEVELS_PER_WORLD, 0, world_count() - 1)


func world_name(world: int) -> String:
	return str(LevelData.WORLDS[world].name)


func world_theme(world: int) -> String:
	return str(LevelData.WORLDS[world].theme)


func level_label(level: int) -> String:
	if is_bonus(level):
		return "%d-★" % (world_of(level) + 1)
	return "%d-%d" % [world_of(level) + 1, level % LEVELS_PER_WORLD + 1]


func is_unlocked(level: int) -> bool:
	if debug.has("unlock-all"):
		return true
	if is_bonus(level):
		return world_gems(world_of(level)) >= BONUS_GEMS
	return level < int(save.unlocked)


func is_completed(level: int) -> bool:
	return save.levels.has(str(level))


func gems_mask(level: int) -> int:
	var rec: Variant = save.levels.get(str(level))
	return int(rec.gems) if rec != null else 0


func gem_count(level: int) -> int:
	var m := gems_mask(level)
	return (m & 1) + ((m >> 1) & 1) + ((m >> 2) & 1)


func world_gems(world: int) -> int:
	var n := 0
	for i in LEVELS_PER_WORLD:
		n += gem_count(world * LEVELS_PER_WORLD + i)
	return n


func total_gems() -> int:
	var n := 0
	for i in level_count():
		n += gem_count(i)
	return n


func best_stars(level: int) -> int:
	var rec: Variant = save.levels.get(str(level))
	return int(rec.stars) if rec != null else 0


## Records a finished level. Gems accumulate across attempts. `by_robot` marks a
## level the helper robot finished; finishing it yourself later clears the mark.
## `seconds` is how long the run took (0 = not timed). Returns true when that was
## a new best time under the level's target time (a trophy).
func complete_level(level: int, gems: int, stars: int, by_robot := false, seconds := 0.0) -> bool:
	var key := str(level)
	var existed: bool = save.levels.has(key)
	var rec: Dictionary = save.levels.get(key, {"gems": 0, "stars": 0})
	rec.gems = int(rec.gems) | gems
	rec.stars = maxi(int(rec.stars), stars)
	var trophy := false
	if by_robot:
		if not existed:
			rec["robot"] = true
	else:
		rec.erase("robot")
		save.fails.erase(key)
		if seconds > 0.0:
			var best := float(rec.get("time", 0.0))
			if best <= 0.0 or seconds < best:
				rec["time"] = snappedf(seconds, 0.1)
				trophy = seconds <= par_time(level) and not has_trophy(level)
			if seconds <= par_time(level):
				rec["trophy"] = true
	save.levels[key] = rec
	if not is_bonus(level):
		save.unlocked = clampi(maxi(int(save.unlocked), level + 2), 1, level_count())
	write_save()
	return trophy


func is_robot_cleared(level: int) -> bool:
	var rec: Variant = save.levels.get(str(level))
	return rec != null and bool(rec.get("robot", false))


func has_trophy(level: int) -> bool:
	var rec: Variant = save.levels.get(str(level))
	return rec != null and bool(rec.get("trophy", false))


func best_time(level: int) -> float:
	var rec: Variant = save.levels.get(str(level))
	return float(rec.get("time", 0.0)) if rec != null else 0.0


## Target time for the trophy (set by the level generator).
func par_time(level: int) -> float:
	return float(LevelData.LEVELS[level].get("par", 999))


func trophy_count() -> int:
	var n := 0
	for i in level_count():
		if has_trophy(i):
			n += 1
	return n


# ------------------------------------------------------------------- fails --

## Counts a failed try (out of hearts, or giving up) at a level.
func add_fail(level: int) -> void:
	if is_bonus(level):
		return
	save.fails[str(level)] = fails(level) + 1
	write_save()


func fails(level: int) -> int:
	return int(save.fails.get(str(level), 0))


func robot_offered(level: int) -> bool:
	return not is_bonus(level) and (fails(level) >= ROBOT_AFTER or debug.has("robot-block"))


# ------------------------------------------------------------------- coins --

## Stars brought home from a level go into the shop money box.
func add_coins(amount: int) -> void:
	save.coins = maxi(0, int(save.coins) + amount)
	write_save()


func coins() -> int:
	return int(save.coins)


func buy(kind: int) -> bool:
	var price := ITEM_PRICES[kind - 1]
	if coins() < price or item_count(kind) >= ITEM_MAX:
		return false
	save.coins = coins() - price
	add_item(kind)
	return true


func reset_progress() -> void:
	save.unlocked = 1
	save.levels = {}
	save.items = {}
	for kind: String in ITEM_KINDS:
		save.items[kind] = 0
	save.coins = 0
	save.fails = {}
	carry_power = 0
	write_save()


# ------------------------------------------------------------------- items --

## `kind` 1-5 is a Player.Power value (big, shoot, glide, rocket, ice); 6 candy, 7 magnet.
func item_count(kind: int) -> int:
	return int(save.items.get(ITEM_KINDS[kind - 1], 0))


func add_item(kind: int, amount := 1) -> void:
	var key := ITEM_KINDS[kind - 1]
	save.items[key] = clampi(item_count(kind) + amount, 0, ITEM_MAX)
	items_changed.emit()
	write_save()


func take_item(kind: int) -> bool:
	if item_count(kind) <= 0:
		return false
	add_item(kind, -1)
	return true


# -------------------------------------------------------------------- save --

func _load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	for key: String in save.keys():
		if key == "version":
			continue
		if parsed.has(key) and typeof(parsed[key]) == typeof(save[key]):
			save[key] = parsed[key]
		elif (key == "unlocked" or key == "coins") and parsed.has(key):
			save[key] = int(parsed[key])
	if not parsed.has("version"):
		_migrate_v1()
	for kind: String in ITEM_KINDS:
		save.items[kind] = clampi(int(save.items.get(kind, 0)), 0, ITEM_MAX)
	save.coins = maxi(0, int(save.coins))
	save.unlocked = clampi(int(save.unlocked), 1, maxi(1, level_count()))


## Version 1.0 had 5 worlds; they are now worlds 1, 3, 5, 7 and 11. Progress moves with them.
func _migrate_v1() -> void:
	var moved := {}
	for key: String in save.levels:
		var old := int(key)
		if old >= 0 and old < V1_WORLDS.size() * LEVELS_PER_WORLD:
			moved[str(_from_v1(old))] = save.levels[key]
	save.levels = moved
	var last := clampi(int(save.unlocked) - 1, 0, V1_WORLDS.size() * LEVELS_PER_WORLD - 1)
	save.unlocked = _from_v1(last) + 1
	if save.levels.has(str(_from_v1(last))):
		save.unlocked += 1
	write_save()


func _from_v1(old: int) -> int:
	return V1_WORLDS[old / LEVELS_PER_WORLD] * LEVELS_PER_WORLD + old % LEVELS_PER_WORLD


func write_save() -> void:
	if debug.has("no-save"):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(save))
		file.close()


func toggle_music() -> bool:
	save.music = not save.music
	write_save()
	Audio.refresh_music()
	return save.music


## How the panda is moved on a touch screen: "stick" (drag the ball inside the
## ring, the default) or "buttons" (the two arrow buttons of earlier versions).
func controls_mode() -> String:
	return "buttons" if str(save.get("controls", "stick")) == "buttons" else "stick"


func set_controls(mode: String) -> void:
	save.controls = "buttons" if mode == "buttons" else "stick"
	write_save()
	controls_changed.emit()


func toggle_sfx() -> bool:
	save.sfx = not save.sfx
	write_save()
	return save.sfx


# ------------------------------------------------------------------- input --

func _setup_input() -> void:
	_add_action("move_left", [KEY_LEFT, KEY_A], [JOY_BUTTON_DPAD_LEFT], JOY_AXIS_LEFT_X, -1.0)
	_add_action("move_right", [KEY_RIGHT, KEY_D], [JOY_BUTTON_DPAD_RIGHT], JOY_AXIS_LEFT_X, 1.0)
	_add_action("jump", [KEY_SPACE, KEY_UP, KEY_W, KEY_Z, KEY_J, KEY_K], [JOY_BUTTON_A, JOY_BUTTON_B])
	_add_action("move_down", [KEY_DOWN, KEY_S], [JOY_BUTTON_DPAD_DOWN], JOY_AXIS_LEFT_Y, 1.0)
	_add_action("fire", [KEY_X, KEY_F, KEY_L, KEY_SHIFT], [JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_RIGHT_SHOULDER])
	for i in ITEM_KINDS.size():
		_add_action("item%d" % (i + 1), [KEY_1 + i], [])
	_add_action("pause", [KEY_ESCAPE, KEY_P], [JOY_BUTTON_START])


func _add_action(action: String, keys: Array, pad_buttons: Array = [], axis := -1, axis_dir := 0.0) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.35)
	for key: int in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = key as Key
		InputMap.action_add_event(action, ev)
	for button: int in pad_buttons:
		var ev := InputEventJoypadButton.new()
		ev.button_index = button as JoyButton
		InputMap.action_add_event(action, ev)
	if axis >= 0:
		var ev := InputEventJoypadMotion.new()
		ev.axis = axis as JoyAxis
		ev.axis_value = axis_dir
		InputMap.action_add_event(action, ev)


func is_touch() -> bool:
	return DisplayServer.is_touchscreen_available() or debug.has("touch")


## Keeps motion smooth on 90/120 Hz screens by ticking physics once per display frame.
func _match_refresh_rate() -> void:
	if debug.has("ticks"):
		Engine.physics_ticks_per_second = int(debug.ticks)
		return
	var hz := DisplayServer.screen_get_refresh_rate()
	if hz < 61.0:
		return
	while hz > 145.0:
		hz *= 0.5
	Engine.physics_ticks_per_second = int(round(hz))


# ------------------------------------------------------------- transitions --

func _build_fade() -> void:
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 100
	add_child(_fade_layer)
	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = IRIS_SHADER
	_fade_mat = ShaderMaterial.new()
	_fade_mat.shader = shader
	_fade_rect.material = _fade_mat
	_fade_rect.visible = false
	_fade_layer.add_child(_fade_rect)


func _on_resize() -> void:
	var size := get_viewport().get_visible_rect().size
	if _fade_mat and size.y > 0.0:
		_fade_mat.set_shader_parameter("aspect", size.x / size.y)
	_check_orientation(size)


## The game is made for landscape. In a tall (portrait) window - e.g. a phone browser
## held upright - show a "please turn your screen" card and hold the game.
func _check_orientation(size: Vector2) -> void:
	var portrait := size.y > size.x * 1.15
	if portrait == (_rotate_layer != null and _rotate_layer.visible):
		return
	if _rotate_layer == null:
		_rotate_layer = CanvasLayer.new()
		_rotate_layer.layer = 90
		add_child(_rotate_layer)
		var cover := ColorRect.new()
		cover.color = Color("#3A8DFF")
		cover.set_anchors_preset(Control.PRESET_FULL_RECT)
		_rotate_layer.add_child(cover)
		var message := UI.label("请把屏幕横过来玩哦！", 96, Color.WHITE, 24)
		message.set_anchors_preset(Control.PRESET_FULL_RECT)
		message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_rotate_layer.add_child(message)
	_rotate_layer.visible = portrait
	if portrait:
		_paused_before_rotate = get_tree().paused
		get_tree().paused = true
	else:
		get_tree().paused = _paused_before_rotate


func _set_iris(r: float) -> void:
	_fade_mat.set_shader_parameter("radius", r)


func is_transitioning() -> bool:
	return _busy


## Closes the iris, runs `midpoint` (if any) while the screen is covered, then opens it again.
func iris(midpoint: Callable = Callable(), center := Vector2(0.5, 0.5)) -> void:
	if _busy:
		return
	_busy = true
	_fade_rect.visible = true
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	_fade_mat.set_shader_parameter("center", center)
	Audio.play_sfx("whoosh", -8.0)
	var tw := create_tween()
	tw.tween_method(_set_iris, 1.5, 0.0, 0.38).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await tw.finished
	if midpoint.is_valid():
		midpoint.call()
	await get_tree().process_frame
	await get_tree().process_frame
	_fade_mat.set_shader_parameter("center", Vector2(0.5, 0.5))
	var tw2 := create_tween()
	tw2.tween_method(_set_iris, 0.0, 1.5, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await tw2.finished
	_fade_rect.visible = false
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false


func goto_scene(path: String) -> void:
	iris(func() -> void:
		get_tree().paused = false
		get_tree().change_scene_to_file(path))


func goto_menu() -> void:
	goto_scene(SCENE_MENU)


func goto_select(world := -1) -> void:
	if world >= 0:
		select_world = world
	goto_scene(SCENE_SELECT)


func start_level(level: int) -> void:
	current_level = clampi(level, 0, all_count() - 1)
	select_world = world_of(current_level)
	goto_scene(SCENE_LEVEL)


func next_level() -> void:
	if is_bonus(current_level):
		goto_select(world_of(current_level))
	elif current_level + 1 >= level_count():
		goto_scene(SCENE_ENDING)
	else:
		start_level(current_level + 1)


# ------------------------------------------------------------------- debug --

## Developer shortcuts: `-- --level=3`, `-- --scene=select|ending`, `-- --shot=out.png [--frames=60]`.
func _debug_start() -> void:
	if debug.has("level") or debug.has("autoplay") or debug.has("selftest") or debug.has("robot"):
		current_level = clampi(int(debug.get("level", debug.get("from", "1"))) - 1, 0, all_count() - 1)
		carry_power = int(debug.get("power", "0"))
		get_tree().change_scene_to_file(SCENE_LEVEL)
	elif debug.get("scene", "") == "select":
		select_world = int(debug.get("world", "1")) - 1
		get_tree().change_scene_to_file(SCENE_SELECT)
	elif debug.get("scene", "") == "ending":
		get_tree().change_scene_to_file(SCENE_ENDING)
	if debug.has("shot"):
		# "frames" are counted at 60 per second whatever the display's refresh rate is.
		await get_tree().create_timer(int(debug.get("frames", "45")) / 60.0).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(str(debug.shot))
		get_tree().quit()


func _parse_debug_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--"):
			continue
		var kv := arg.substr(2).split("=", true, 1)
		debug[kv[0]] = kv[1] if kv.size() > 1 else "1"
