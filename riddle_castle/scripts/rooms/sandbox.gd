extends "res://scripts/room_kit.gd"
## Room 0, never reached in normal play: an empty room that opens one puzzle, so a puzzle
## can be tried or photographed on its own:
##   godot --path . -- --puzzle res://scripts/puzzles/lights.gd --sample 1 --no-save
## The puzzle's samples()[K] are used as its parameters; tap the box to open it again.

var _path := ""
var _params := {}


func intro() -> String:
	return "谜题试玩间：点一下箱子打开谜题。"


func setup() -> void:
	add_spot("box", Rect2(500, 260, 280, 220))


func preview(path: String, sample: int) -> void:
	_path = path
	var script: Script = load(path)
	_params = {}
	for method in script.get_script_method_list():
		if method.name == "samples":
			var samples: Array = script.call("samples")
			if not samples.is_empty():
				_params = samples[clampi(sample, 0, samples.size() - 1)]
	on_tap("box")


func on_tap(id: String) -> void:
	if id == "box" and _path != "":
		open_puzzle(_path, _params, func() -> void: say("解开了！", "happy"))


func draw_room() -> void:
	backdrop("dots", Color("4a5a7a"), "wood", Color("b98a57"))
	Props.chest(self, Rect2(500, 300, 280, 200), Color("a8693a"), false)
