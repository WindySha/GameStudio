extends Node2D
## Level list: one page per world - its five levels (the fifth is the boss) and
## the bonus stage, which opens once enough of the world's gems are found.
## Badges on a level: a robot (the helper robot finished it - try it yourself!)
## or a trophy (finished fast enough). Top right: gems, trophies, the stars in
## the money box and the star shop.

const WORLD_COLORS: Array[Color] = [UI.GREEN, UI.ORANGE, UI.BLUE, UI.PURPLE, UI.PINK]

var _world := 0
var _scene: Node2D
var _background: Background
var _stage: Diorama
var _panda: PandaRig
var _world_title: Label
var _row: HBoxContainer
var _dots: HBoxContainer
var _prev: Button
var _next: Button
var _coins: Label
var _shop: Shop


func _ready() -> void:
	Audio.play_music("menu")
	_world = clampi(Game.select_world, 0, Game.world_count() - 1)
	_scene = Node2D.new()
	add_child(_scene)

	var layer := CanvasLayer.new()
	add_child(layer)
	var ui := Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)

	var back := UI.icon_button("back", UI.ORANGE, 76)
	back.position = Vector2(22, 18)
	back.pressed.connect(Game.goto_menu)
	ui.add_child(back)

	var tally := HBoxContainer.new()
	tally.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tally.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tally.position = Vector2(-24, 24)
	tally.add_theme_constant_override("separation", 6)
	ui.add_child(tally)
	tally.add_child(UI.texture_rect("items/gem_1.svg", 46))
	tally.add_child(UI.label("%d/%d" % [Game.total_gems(), Game.level_count() * 3], 34, Color.WHITE, 10))
	tally.add_child(UI.texture_rect("ui/badge_trophy.svg", 46))
	tally.add_child(UI.label("%d" % Game.trophy_count(), 34, Color.WHITE, 10))
	tally.add_child(UI.texture_rect("items/star.svg", 46))
	_coins = UI.label("%d" % Game.coins(), 34, Color.WHITE, 10)
	tally.add_child(_coins)
	var shop := UI.button("商店", UI.PINK, "shop", 30, Vector2(170, 72))
	shop.focus_mode = Control.FOCUS_NONE
	shop.pressed.connect(_open_shop)
	tally.add_child(shop)

	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 26)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(column)
	_world_title = UI.label("", 64, Color.WHITE, 18)
	_world_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_world_title)

	var middle := HBoxContainer.new()
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	middle.add_theme_constant_override("separation", 22)
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(middle)
	_prev = UI.icon_button("left", UI.BLUE, 84)
	_prev.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_prev.pressed.connect(func() -> void: _show_world(_world - 1))
	middle.add_child(_prev)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 12)
	middle.add_child(_row)
	_next = UI.icon_button("right", UI.BLUE, 84)
	_next.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_next.pressed.connect(func() -> void: _show_world(_world + 1))
	middle.add_child(_next)

	_dots = HBoxContainer.new()
	_dots.alignment = BoxContainer.ALIGNMENT_CENTER
	_dots.add_theme_constant_override("separation", 9)
	column.add_child(_dots)

	get_viewport().size_changed.connect(_layout)
	_show_world(_world)
	if Game.debug.has("shop"):
		_open_shop.call_deferred()


func _open_shop() -> void:
	if _shop:
		return
	_shop = Shop.new()
	_shop.closed.connect(func() -> void:
		_shop = null
		_coins.text = "%d" % Game.coins()
		_show_world(_world))
	add_child(_shop)


func _layout() -> void:
	_scene.position.y = get_viewport_rect().size.y - 720.0


func _show_world(world: int) -> void:
	_world = clampi(world, 0, Game.world_count() - 1)
	Game.select_world = _world
	if _background:
		_background.queue_free()
		_stage.queue_free()
	_background = Background.new()
	_scene.add_child(_background)
	_background.setup(Game.world_theme(_world), 720.0, 40.0)
	_stage = Diorama.new()
	_scene.add_child(_stage)
	_stage.setup(Game.world_theme(_world), 77 + _world)
	if _panda == null:
		_panda = PandaRig.new()
		_panda.scale = Vector2(1.5, 1.5)
		_panda.position = Vector2(150, Diorama.GROUND_Y)
		_scene.add_child(_panda)
	_scene.move_child(_panda, -1)
	_layout()

	_world_title.text = "世界 %d · %s" % [_world + 1, Game.world_name(_world)]
	_prev.disabled = _world == 0
	_prev.modulate.a = 0.35 if _prev.disabled else 1.0
	_next.disabled = _world >= Game.world_count() - 1
	_next.modulate.a = 0.35 if _next.disabled else 1.0

	for child in _row.get_children():
		child.queue_free()
	var focus: Button = null
	for i in Game.LEVELS_PER_WORLD:
		var level := _world * Game.LEVELS_PER_WORLD + i
		if level >= Game.level_count():
			break
		var button := _level_button(level)
		_row.add_child(button)
		if Game.is_unlocked(level):
			focus = button
	_row.add_child(_bonus_button())
	if focus:
		focus.grab_focus()
	elif not _prev.disabled:
		_prev.grab_focus()

	for child in _dots.get_children():
		child.queue_free()
	for i in Game.world_count():
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(18, 18)
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#FFD93D") if i == _world else Color(1, 1, 1, 0.45)
		style.set_corner_radius_all(11)
		style.set_border_width_all(3)
		style.border_color = UI.INK
		dot.add_theme_stylebox_override("panel", style)
		_dots.add_child(dot)


func _level_button(level: int) -> Button:
	var unlocked := Game.is_unlocked(level)
	var color := WORLD_COLORS[_world % WORLD_COLORS.size()] if unlocked else UI.GRAY
	var button := UI.button("", color, "", 30, Vector2(152, 214))
	button.disabled = not unlocked
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_top = 12
	box.offset_bottom = -22
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(box)
	var boss := level % Game.LEVELS_PER_WORLD == Game.LEVELS_PER_WORLD - 1
	var number := UI.label(Game.level_label(level), 48, Color("#FFE56B") if boss else Color.WHITE, 12, color.darkened(0.45))
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(number)
	if unlocked:
		var level_name := UI.label(str(LevelData.LEVELS[level].name), 22, Color.WHITE, 6, color.darkened(0.45))
		level_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(level_name)
		var gem_row := HBoxContainer.new()
		gem_row.alignment = BoxContainer.ALIGNMENT_CENTER
		gem_row.add_theme_constant_override("separation", 2)
		gem_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(gem_row)
		var mask := Game.gems_mask(level)
		for g in 3:
			gem_row.add_child(UI.texture_rect("items/gem_%d.svg" % g if mask & (1 << g) else "items/gem_empty.svg", 38))
		button.pressed.connect(func() -> void: Game.start_level(level))
		var badge := ""
		if Game.is_robot_cleared(level):
			badge = "ui/badge_robot.svg"
		elif Game.has_trophy(level):
			badge = "ui/badge_trophy.svg"
		if badge != "":
			var mark := UI.texture_rect(badge, 50)
			mark.position = Vector2(108, -12)
			button.add_child(mark)
	else:
		var lock := UI.texture_rect("ui/icon_lock.svg", 64)
		lock.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(lock)
	return button


## The sixth button: the world's bonus stage.
func _bonus_button() -> Button:
	var level := Game.bonus_level(_world)
	var unlocked := Game.is_unlocked(level)
	var color := Color("#F2B526") if unlocked else UI.GRAY
	var button := UI.button("", color, "", 30, Vector2(152, 214))
	button.disabled = not unlocked
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_top = 12
	box.offset_bottom = -22
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(box)
	var icon := UI.texture_rect("ui/icon_bonus.svg" if unlocked else "ui/icon_lock.svg", 64)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(icon)
	var title := UI.label("奖励关", 30, Color.WHITE, 8, color.darkened(0.45))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var need := HBoxContainer.new()
	need.alignment = BoxContainer.ALIGNMENT_CENTER
	need.add_theme_constant_override("separation", 2)
	need.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(need)
	if unlocked:
		need.add_child(UI.label("已通过" if Game.is_completed(level) else "来拿道具！", 22, Color.WHITE, 6, color.darkened(0.45)))
		button.pressed.connect(func() -> void: Game.start_level(level))
	else:
		need.add_child(UI.texture_rect("items/gem_1.svg", 34))
		need.add_child(UI.label("%d/%d" % [Game.world_gems(_world), Game.BONUS_GEMS], 26, Color.WHITE, 6, color.darkened(0.45)))
	return button


func _unhandled_input(event: InputEvent) -> void:
	if _shop:
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		Game.goto_menu()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		Game.goto_menu()
