class_name PauseMenu
extends CanvasLayer
## Pause overlay: resume, restart, back to the level list, sound switches and
## the settings (touch controls).

var _resume: Button
var _music: Button
var _sound: Button
var _gear: Button
var _settings: SettingsPanel


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.1, 0.25, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := UI.panel()
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	panel.add_child(box)
	var title := UI.label("休息一下", 52, UI.INK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	_resume = UI.button("继续游戏", UI.GREEN, "play", 36, Vector2(340, 88))
	_resume.pressed.connect(toggle)
	box.add_child(_resume)
	var restart := UI.button("重新开始", UI.ORANGE, "retry", 36, Vector2(340, 88))
	restart.pressed.connect(func() -> void:
		_give_up()
		Game.start_level(Game.current_level))
	box.add_child(restart)
	var levels := UI.button("选择关卡", UI.BLUE, "levels", 36, Vector2(340, 88))
	levels.pressed.connect(func() -> void:
		_give_up()
		Game.goto_select(Game.world_of(Game.current_level)))
	box.add_child(levels)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
	_music = UI.icon_button("music_on" if Game.save.music else "music_off", UI.PURPLE)
	_music.pressed.connect(func() -> void: UI.set_icon(_music, "music_on" if Game.toggle_music() else "music_off"))
	row.add_child(_music)
	_sound = UI.icon_button("sound_on" if Game.save.sfx else "sound_off", UI.PURPLE)
	_sound.pressed.connect(func() -> void: UI.set_icon(_sound, "sound_on" if Game.toggle_sfx() else "sound_off"))
	row.add_child(_sound)
	_gear = UI.icon_button("settings", UI.ORANGE)
	_gear.pressed.connect(_open_settings)
	row.add_child(_gear)


func _open_settings() -> void:
	if _settings:
		return
	_settings = SettingsPanel.new()
	_settings.closed.connect(func() -> void:
		_settings = null
		UI.set_icon(_music, "music_on" if Game.save.music else "music_off")
		UI.set_icon(_sound, "sound_on" if Game.save.sfx else "sound_off")
		_gear.grab_focus())
	add_child(_settings)


## Leaving a level counts as a failed try (the robot block comes after a few).
func _give_up() -> void:
	var level := get_parent() as Level
	if level:
		level.give_up()


func toggle() -> void:
	if _settings:
		return                          # close the settings first
	var pausing := not get_tree().paused
	get_tree().paused = pausing
	visible = pausing
	if pausing:
		_resume.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		toggle()
		get_viewport().set_input_as_handled()
