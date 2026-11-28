extends Node2D
## Title screen.

const GROUND_Y := Diorama.GROUND_Y


var _scene: Node2D
var _panda: PandaRig
var _balloon: Node2D
var _t := 0.0
var _music: Button
var _sound: Button
var _gear: Button
var _settings: SettingsPanel


func _ready() -> void:
	Audio.play_music("menu")
	_scene = Node2D.new()
	add_child(_scene)
	var background := Background.new()
	_scene.add_child(background)
	background.setup("meadow", 720.0, 46.0)

	var stage := Diorama.new()
	_scene.add_child(stage)
	stage.setup("meadow")

	_balloon = Node2D.new()
	_scene.add_child(_balloon)
	var envelope := Fx.sprite("items/balloon.svg", true, 0.42)
	envelope.position = Vector2(0, -34)
	_balloon.add_child(Fx.sprite("items/basket_back.svg", true, 0.42))
	_balloon.add_child(envelope)
	_balloon.add_child(Fx.sprite("items/basket_front.svg", true, 0.42))

	_panda = PandaRig.new()
	_panda.scale = Vector2(2.3, 2.3)
	_scene.add_child(_panda)
	_panda.set_pose(PandaRig.Pose.IDLE)

	var layer := CanvasLayer.new()
	add_child(layer)
	var ui := Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)

	var column := VBoxContainer.new()
	column.anchor_left = 0.46
	column.anchor_right = 0.97
	column.anchor_top = 0.04
	column.anchor_bottom = 0.93
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 2)
	ui.add_child(column)
	var title := UI.label("熊猫汤圆", 118, Color.WHITE, 26)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.25))
	title.add_theme_constant_override("shadow_offset_y", 10)
	title.add_theme_constant_override("shadow_outline_size", 26)
	column.add_child(title)
	var subtitle := UI.label("大 冒 险", 84, Color("#FFD93D"), 22)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.25))
	subtitle.add_theme_constant_override("shadow_offset_y", 8)
	subtitle.add_theme_constant_override("shadow_outline_size", 22)
	column.add_child(subtitle)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 30)
	column.add_child(gap)

	var fresh: bool = int(Game.save.unlocked) <= 1 and Game.save.levels.is_empty()
	var start := UI.button("开始冒险" if fresh else "继续冒险", UI.GREEN, "play", 46, Vector2(380, 112))
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start.pressed.connect(func() -> void:
		if fresh:
			Game.start_level(0)
		else:
			Game.goto_select(Game.world_of(mini(int(Game.save.unlocked), Game.level_count()) - 1)))
	column.add_child(start)
	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(0, 14)
	column.add_child(gap2)
	var pick := UI.button("选择关卡", UI.BLUE, "levels", 36, Vector2(320, 88))
	pick.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pick.pressed.connect(func() -> void: Game.goto_select())
	column.add_child(pick)
	start.grab_focus()

	# Corner buttons: settings / music / sound / fullscreen.
	var corner := HBoxContainer.new()
	corner.set_anchors_preset(Control.PRESET_TOP_LEFT)
	corner.position = Vector2(22, 18)
	corner.add_theme_constant_override("separation", 14)
	ui.add_child(corner)
	_gear = UI.icon_button("settings", UI.ORANGE, 70)
	_gear.pressed.connect(_open_settings)
	corner.add_child(_gear)
	_music = UI.icon_button("music_on" if Game.save.music else "music_off", UI.PURPLE, 70)
	_music.pressed.connect(func() -> void: UI.set_icon(_music, "music_on" if Game.toggle_music() else "music_off"))
	corner.add_child(_music)
	_sound = UI.icon_button("sound_on" if Game.save.sfx else "sound_off", UI.PURPLE, 70)
	_sound.pressed.connect(func() -> void: UI.set_icon(_sound, "sound_on" if Game.toggle_sfx() else "sound_off"))
	corner.add_child(_sound)
	if OS.has_feature("pc"):
		var full := UI.icon_button("fullscreen", UI.PURPLE, 70)
		full.pressed.connect(_toggle_fullscreen)
		corner.add_child(full)

	# Gems found so far.
	var tally := HBoxContainer.new()
	tally.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tally.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tally.position = Vector2(-24, 22)
	tally.add_theme_constant_override("separation", 6)
	ui.add_child(tally)
	tally.add_child(UI.texture_rect("items/gem_1.svg", 46))
	tally.add_child(UI.label("%d/%d" % [Game.total_gems(), Game.level_count() * 3], 34, Color.WHITE, 10))

	# Gentle bobbing of the title.
	var tw := title.create_tween().set_loops()
	tw.tween_property(title, "position:y", 6.0, 1.4).as_relative().set_trans(Tween.TRANS_SINE)
	tw.tween_property(title, "position:y", -6.0, 1.4).as_relative().set_trans(Tween.TRANS_SINE)

	get_viewport().size_changed.connect(_layout)
	_layout()
	if Game.debug.has("settings"):
		_open_settings.call_deferred()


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


func _layout() -> void:
	var view := get_viewport_rect().size
	_scene.position.y = view.y - 720.0
	_panda.position = Vector2(view.x * 0.25, GROUND_Y)


func _process(delta: float) -> void:
	_t += delta
	var view := get_viewport_rect().size
	_balloon.position = Vector2(fmod(60.0 + _t * 14.0, view.x + 300.0) - 150.0, 250.0 + sin(_t * 0.9) * 14.0)
	# The panda waves hello every few seconds.
	_panda.set_pose(PandaRig.Pose.CHEER if fmod(_t, 6.0) > 4.6 else PandaRig.Pose.IDLE)


func _toggle_fullscreen() -> void:
	var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _settings:
			_settings.queue_free()
			_settings = null
		else:
			get_tree().quit()
