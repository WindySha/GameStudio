extends Control
## The title screen: a little island turning slowly under the name of the game.

const Sim = preload("res://scripts/sim/sim.gd")
const Levels = preload("res://scripts/levels.gd")
const UI = preload("res://scripts/ui/ui.gd")
const LevelView = preload("res://scripts/view/level_view.gd")

var main: Node
var _sim: Sim
var _view: Node3D
var _story: Control
var _wave := 3.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UI.theme()
	_sim = Sim.new()
	_sim.load_level(Levels.showcase())
	_sim.won = true
	_sim.hero.heading = 0.5
	_view = LevelView.new()
	_view.showcase = true
	_view.safe = Rect2(0.44, 0.16, 0.52, 0.74)
	add_child(_view)
	_view.setup(_sim)
	Audio.music("title")

	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	col.grow_vertical = Control.GROW_DIRECTION_BOTH
	col.position.x = 90
	col.add_theme_constant_override("separation", 10)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(col)
	var name_label := UI.outlined("提灯小狐", 108, Color("fff3c9"))
	name_label.add_theme_color_override("font_outline_color", Color(0.1, 0.13, 0.3, 0.85))
	name_label.add_theme_constant_override("outline_size", 18)
	col.add_child(name_label)
	col.add_child(UI.outlined("和灯里的萤灵一起，点亮云海上的二十盏星灯", 27, Color(1, 1, 1, 0.95)))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 34)
	col.add_child(gap)
	var lit := Game.lit_count()
	var start_text := "开始旅程"
	if lit >= Levels.count():
		start_text = "再走一遍"
	elif lit > 0:
		start_text = "继续旅程"
	var start := UI.text_button(start_text, _start, "gold", 36, Vector2(330, 84))
	start.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(start)
	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(0, 6)
	col.add_child(gap2)
	var all := UI.text_button("所有的灯  %d / %d" % [lit, Levels.count()], func() -> void: main.show_map(), "glass", 27, Vector2(330, 64))
	all.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(all)

	var corner := HBoxContainer.new()
	corner.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	corner.offset_left = 26
	corner.offset_top = -84
	corner.offset_right = 200
	corner.offset_bottom = -24
	corner.add_theme_constant_override("separation", 14)
	add_child(corner)
	var music := UI.round_button("music", Callable(), 60)
	music.set_meta("off", not Game.save.music)
	music.pressed.connect(func() -> void:
		Game.save.music = not Game.save.music
		Game.write()
		Audio.refresh_music()
		music.set_meta("off", not Game.save.music)
		music.queue_redraw())
	corner.add_child(music)
	var sound := UI.round_button("sound", Callable(), 60)
	sound.set_meta("off", not Game.save.sfx)
	sound.pressed.connect(func() -> void:
		Game.save.sfx = not Game.save.sfx
		Game.write()
		sound.set_meta("off", not Game.save.sfx)
		sound.queue_redraw())
	corner.add_child(sound)
	var version := UI.outlined("v" + str(ProjectSettings.get_setting("application/config/version")), 18, Color(1, 1, 1, 0.7))
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	version.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	version.offset_left = -220
	version.offset_top = -44
	version.offset_right = -18
	version.offset_bottom = -12
	add_child(version)


func _physics_process(_delta: float) -> void:
	_sim.step(1.0 / 60.0, Vector2.ZERO, false)
	_sim.take_events()
	_wave -= 1.0 / 60.0
	if _wave < 0.0:
		_wave = randf_range(5.0, 9.0)
		_view.fox.wave()


func _start() -> void:
	if not Game.save.story:
		_show_story()
		return
	var n := Game.next_level()
	main.show_level(n if Game.lit_count() < Levels.count() else 1)


func _show_story() -> void:
	if _story != null:
		return
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.04, 0.1, 0.55)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	_story = shade
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(centre)
	var card := UI.panel()
	centre.add_child(card)
	var pad := MarginContainer.new()
	for side in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, 50)
	pad.add_theme_constant_override("margin_top", 34)
	pad.add_theme_constant_override("margin_bottom", 36)
	card.add_child(pad)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	pad.add_child(col)
	col.add_child(UI.label("很久很久以前……", 40, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	var lines := [
		"云海上漂着许多小岛，每座岛上都有一盏星灯，给夜里赶路的旅人照亮。",
		"一场大风吹过，星灯全灭了。只有小狐栗子手里的提灯还亮着。",
		"灯里住着一只萤灵——那就是你。栗子的脚去不了的地方，你的手够得着：",
		"刻着光纹的石头、木桥和镜子，都听你的话。",
		"一个走路，一个帮忙，把二十盏星灯一盏一盏点亮吧。",
	]
	for line: String in lines:
		col.add_child(UI.wrapped(line, 25, 720.0))
	var go := UI.text_button("出发！", func() -> void:
		Game.save.story = true
		Game.write()
		main.show_level(1), "gold", 34, Vector2(280, 78))
	go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(go)
	shade.modulate.a = 0.0
	create_tween().tween_property(shade, "modulate:a", 1.0, 0.2)


func on_back() -> void:
	if _story != null:
		_story.queue_free()
		_story = null
	else:
		get_tree().quit()
