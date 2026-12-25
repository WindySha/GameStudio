extends Control
## After the last lantern: the island of the title at night, every light burning.

const Sim = preload("res://scripts/sim/sim.gd")
const Levels = preload("res://scripts/levels.gd")
const UI = preload("res://scripts/ui/ui.gd")
const LevelView = preload("res://scripts/view/level_view.gd")

var main: Node
var _sim: Sim
var _view: Node3D
var _cheer := 0.5


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UI.theme()
	var island := Levels.showcase().duplicate(true)
	island["chapter"] = 11
	_sim = Sim.new()
	_sim.load_level(island)
	_sim.won = true
	_sim.hero.heading = 0.4
	_view = LevelView.new()
	_view.showcase = true
	_view.safe = Rect2(0.04, 0.16, 0.5, 0.74)
	add_child(_view)
	_view.setup(_sim)
	Audio.music("ending")

	var card := UI.panel(Color(0.09, 0.11, 0.22, 0.8))
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	card.position.x = -70
	add_child(card)
	var pad := MarginContainer.new()
	for side in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, 46)
	pad.add_theme_constant_override("margin_top", 34)
	pad.add_theme_constant_override("margin_bottom", 36)
	card.add_child(pad)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	pad.add_child(col)
	col.add_child(UI.label("六十盏星灯，都亮了", 46, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	var dew := Game.total_dew()
	var total := Levels.count() * 3
	var lines := [
		"云海又有了光。夜里赶路的旅人，再也不会迷路。",
		"栗子说，要是没有你这只看不见的手，他连第一道深谷都过不去。",
		"你们一共找到了 %d 颗露珠（一共 %d 颗）。" % [dew, total],
		"一百八十颗全找齐了——你是真正的点灯人！" if dew >= total else "还有露珠藏在岛上。回去找找看？",
	]
	for line: String in lines:
		col.add_child(UI.wrapped(line, 25, 520.0))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	col.add_child(gap)
	var all := UI.text_button("所有的灯", func() -> void: main.show_map(), "gold", 32, Vector2(300, 76))
	all.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(all)
	var home := UI.text_button("回到开头", func() -> void: main.show_title(), "glass", 25, Vector2(220, 56))
	home.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(home)


func _physics_process(_delta: float) -> void:
	_sim.step(1.0 / 60.0, Vector2.ZERO, false)
	_sim.take_events()
	_cheer -= 1.0 / 60.0
	if _cheer < 0.0:
		_cheer = randf_range(3.5, 6.0)
		_view.fox.cheer = 1.6
		_view.burst(_view.fox.position + Vector3(0, 1.4, 0), Color("ffe08a"), 24, 2.4, 1.2, -1.0)


func on_back() -> void:
	main.show_map()
