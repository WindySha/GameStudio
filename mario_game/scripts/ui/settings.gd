class_name SettingsPanel
extends CanvasLayer
## Settings: music and sound on/off, and how the panda is moved on a phone or
## tablet - the joystick (default) or the two arrow buttons. Opened from the
## title screen and from the pause menu (it works while the game is paused).

signal closed

var _music: Button
var _sound: Button
var _stick: Button
var _buttons: Button
var _hint: Label
var _done: Button


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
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
	var title := UI.label("设置", 52, UI.INK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var sound_row := HBoxContainer.new()
	sound_row.alignment = BoxContainer.ALIGNMENT_CENTER
	sound_row.add_theme_constant_override("separation", 16)
	box.add_child(sound_row)
	sound_row.add_child(UI.label("音乐", 32, UI.INK))
	_music = UI.icon_button("music_on" if Game.save.music else "music_off", UI.PURPLE)
	_music.pressed.connect(func() -> void: UI.set_icon(_music, "music_on" if Game.toggle_music() else "music_off"))
	sound_row.add_child(_music)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(30, 0)
	sound_row.add_child(gap)
	sound_row.add_child(UI.label("音效", 32, UI.INK))
	_sound = UI.icon_button("sound_on" if Game.save.sfx else "sound_off", UI.PURPLE)
	_sound.pressed.connect(func() -> void: UI.set_icon(_sound, "sound_on" if Game.toggle_sfx() else "sound_off"))
	sound_row.add_child(_sound)

	var label := UI.label("手机、平板上怎么移动熊猫", 30, UI.INK)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(label)
	var choice := HBoxContainer.new()
	choice.alignment = BoxContainer.ALIGNMENT_CENTER
	choice.add_theme_constant_override("separation", 20)
	box.add_child(choice)
	_stick = UI.button("摇杆", UI.GREEN, "joystick", 34, Vector2(250, 92))
	_stick.pressed.connect(func() -> void: _pick("stick"))
	choice.add_child(_stick)
	_buttons = UI.button("左右按钮", UI.GREEN, "buttons", 34, Vector2(280, 92))
	_buttons.pressed.connect(func() -> void: _pick("buttons"))
	choice.add_child(_buttons)
	_hint = UI.label("", 24, Color("#6B7080"))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.custom_minimum_size = Vector2(600, 0)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_hint)

	_done = UI.button("好了", UI.BLUE, "play", 36, Vector2(260, 88))
	_done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_done.pressed.connect(_close)
	box.add_child(_done)
	_refresh()
	_done.grab_focus()


func _pick(mode: String) -> void:
	if mode != Game.controls_mode():
		Game.set_controls(mode)
	_refresh()


## The chosen way is shown in colour, the other one greyed.
func _refresh() -> void:
	var stick := Game.controls_mode() == "stick"
	for pair: Array in [[_stick, stick], [_buttons, not stick]]:
		var b: Button = pair[0]
		var on: bool = pair[1]
		var color := UI.GREEN if on else UI.GRAY
		b.add_theme_stylebox_override("normal", UI.box(color, 28))
		b.add_theme_stylebox_override("hover", UI.box(color.lightened(0.13), 28))
		b.add_theme_color_override("font_outline_color", color.darkened(0.45))
	_hint.text = "按住左下角的圆球，在圆圈里往左右拖就能走；坐在云上时往上下拖还能飞高飞低。" if stick \
			else "点左下角的左右箭头按钮来走。"


func _close() -> void:
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()
