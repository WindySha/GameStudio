extends Node2D
## Shown after the last level: the stars are back in the sky.

var _scene: Node2D
var _panda: PandaRig


func _ready() -> void:
	Audio.play_music("menu")
	Audio.duck_music(4.5)
	Audio.play_sfx("victory")
	_scene = Node2D.new()
	add_child(_scene)
	var background := Background.new()
	_scene.add_child(background)
	background.setup("night", 720.0, 30.0)
	var stage := Diorama.new()
	_scene.add_child(stage)
	stage.setup("night", 5)
	_panda = PandaRig.new()
	_panda.scale = Vector2(2.4, 2.4)
	_scene.add_child(_panda)
	_panda.set_pose(PandaRig.Pose.CHEER)

	var layer := CanvasLayer.new()
	add_child(layer)
	var ui := Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	var view := get_viewport_rect().size
	Fx.confetti(ui, Vector2(view.x * 0.5, -30), view.x, 120)
	# Stars drifting back up into the sky.
	var rising := CPUParticles2D.new()
	rising.texture = Fx.tex("items/star.svg")
	rising.amount = 26
	rising.lifetime = 5.0
	rising.preprocess = 3.0
	rising.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	rising.emission_rect_extents = Vector2(view.x * 0.5, 10)
	rising.position = Vector2(view.x * 0.5, view.y + 30)
	rising.direction = Vector2.UP
	rising.spread = 12.0
	rising.gravity = Vector2.ZERO
	rising.initial_velocity_min = 110.0
	rising.initial_velocity_max = 190.0
	rising.scale_amount_min = 0.3
	rising.scale_amount_max = 0.6
	rising.angular_velocity_min = -90.0
	rising.angular_velocity_max = 90.0
	ui.add_child(rising)

	var column := VBoxContainer.new()
	column.anchor_left = 0.4
	column.anchor_right = 0.97
	column.anchor_top = 0.06
	column.anchor_bottom = 0.94
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 18)
	ui.add_child(column)
	var title := UI.label("恭喜通关！", 104, Color("#FFD93D"), 24)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var story := UI.label("星星都回到了天上，\n夜空又亮晶晶的啦！\n谢谢你帮助汤圆！", 38, Color.WHITE, 12)
	story.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(story)
	var tally := HBoxContainer.new()
	tally.alignment = BoxContainer.ALIGNMENT_CENTER
	tally.add_theme_constant_override("separation", 8)
	column.add_child(tally)
	tally.add_child(UI.texture_rect("items/gem_1.svg", 56))
	tally.add_child(UI.label("%d / %d" % [Game.total_gems(), Game.level_count() * 3], 44, Color.WHITE, 12))
	if Game.total_gems() < Game.level_count() * 3:
		var hint := UI.label("还有宝石藏在关卡里，再去找找吧！", 28, Color("#CFE8FF"), 8)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(hint)
	var home := UI.button("回到主页", UI.GREEN, "home", 40, Vector2(340, 100))
	home.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	home.pressed.connect(Game.goto_menu)
	column.add_child(home)
	home.grab_focus()

	get_viewport().size_changed.connect(_layout)
	_layout()


func _layout() -> void:
	var view := get_viewport_rect().size
	_scene.position.y = view.y - 720.0
	_panda.position = Vector2(view.x * 0.2, Diorama.GROUND_Y)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		Game.goto_menu()
