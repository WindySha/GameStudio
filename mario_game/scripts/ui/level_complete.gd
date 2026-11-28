class_name LevelComplete
extends CanvasLayer
## The "well done!" panel shown after the balloon takes off.

var _level := 0
var _gems := 0
var _stars := 0
var _stars_total := 0
## Set for bonus stages: what the treasure chest gave.
var reward_kind := 0
var reward_amount := 0
## The helper robot finished the level.
var by_robot := false
## Stars that went into the shop money box.
var coins := 0
## A new time trophy, and how long the run took (0 = not timed).
var trophy := false
var seconds := 0.0


func setup(level: int, gems: int, stars: int, stars_total: int) -> void:
	_level = level
	_gems = gems
	_stars = stars
	_stars_total = stars_total


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.1, 0.25, 0.0)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	create_tween().tween_property(dim, "color:a", 0.45, 0.4)

	var holder := Control.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	var view := get_viewport().get_visible_rect().size
	Fx.confetti(holder, Vector2(view.x * 0.5, -30), view.x)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := UI.panel()
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)

	var bonus := Game.is_bonus(_level)
	var all_gems := _gems == 7
	var title_text := "奖励到手！" if bonus else ("太棒了！全部找到！" if all_gems else "过关啦！")
	if by_robot:
		title_text = "机器人帮你过关啦！"
	var title := UI.label(title_text, 60, UI.BLUE if by_robot else UI.ORANGE, 12, Color.WHITE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var sub := UI.label("%s · 奖励关" % Game.world_name(Game.world_of(_level)) if bonus
			else "%s  %s" % [Game.level_label(_level), LevelData.LEVELS[_level].name], 30, UI.INK)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)

	var gem_row := HBoxContainer.new()
	gem_row.alignment = BoxContainer.ALIGNMENT_CENTER
	gem_row.add_theme_constant_override("separation", 18)
	box.add_child(gem_row)
	var icons: Array[TextureRect] = []
	for i in 3:
		var got := (_gems & (1 << i)) != 0
		var icon := UI.texture_rect("items/gem_%d.svg" % i if got else "items/gem_empty.svg", 96)
		if not got:
			icon.modulate = Color(0.55, 0.6, 0.7, 0.9)
		gem_row.add_child(icon)
		icons.append(icon)
	if bonus:
		for icon in icons:
			icon.queue_free()
		icons.clear()
		if reward_kind > 0:
			gem_row.add_child(UI.texture_rect(Game.ITEM_ICONS[reward_kind - 1], 96))
			gem_row.add_child(UI.label("%s ×%d" % [Game.ITEM_NAMES[reward_kind - 1], reward_amount], 44, UI.INK))
		else:
			gem_row.add_child(UI.label("别忘了打开宝箱哦！", 34, UI.INK))

	var star_row := HBoxContainer.new()
	star_row.alignment = BoxContainer.ALIGNMENT_CENTER
	star_row.add_theme_constant_override("separation", 8)
	box.add_child(star_row)
	star_row.add_child(UI.texture_rect("items/star.svg", 52))
	star_row.add_child(UI.label("%d / %d" % [_stars, _stars_total], 40, UI.INK))
	if coins > 0:
		star_row.add_child(UI.label("  存进小金库 +%d" % coins, 30, UI.GREEN))

	if by_robot:
		var tip := UI.label("下一关已经打开了。等你准备好，再回来自己闯一闯！", 26, UI.INK)
		tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(tip)
	elif seconds > 0.0:
		var time_row := HBoxContainer.new()
		time_row.alignment = BoxContainer.ALIGNMENT_CENTER
		time_row.add_theme_constant_override("separation", 8)
		box.add_child(time_row)
		var par := Game.par_time(_level)
		if trophy:
			time_row.add_child(UI.texture_rect("ui/badge_trophy.svg", 52))
		var text := "用时 %s（奖杯目标 %s）" % [Hud.clock_text(seconds), Hud.clock_text(par)]
		if trophy:
			text = "用时 %s，得到奖杯！" % Hud.clock_text(seconds)
		time_row.add_child(UI.label(text, 30, UI.ORANGE if trophy else UI.INK))

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 18)
	box.add_child(buttons)
	var levels := UI.icon_button("levels", UI.BLUE, 88)
	levels.pressed.connect(func() -> void: Game.goto_select(Game.world_of(_level)))
	buttons.add_child(levels)
	var retry := UI.icon_button("retry", UI.ORANGE, 88)
	retry.pressed.connect(func() -> void: Game.start_level(_level))
	buttons.add_child(retry)
	var last := _level + 1 == Game.level_count()
	var next := UI.button("继续" if bonus else ("大结局" if last else "下一关"), UI.GREEN, "next", 38, Vector2(250, 88))
	next.pressed.connect(func() -> void: Game.next_level())
	buttons.add_child(next)

	# Pop the panel in, then the gems one by one.
	panel.scale = Vector2(0.6, 0.6)
	panel.modulate.a = 0.0
	await get_tree().process_frame
	panel.pivot_offset = panel.size * 0.5
	var tw := create_tween().set_parallel(true)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "modulate:a", 1.0, 0.25)
	# Wait a moment before a key press can trigger "next", so a child who is still
	# mashing the jump key does not skip the results by accident.
	for b: Button in [levels, retry, next]:
		b.focus_mode = Control.FOCUS_NONE
	get_tree().create_timer(1.0).timeout.connect(func() -> void:
		for b: Button in [levels, retry, next]:
			b.focus_mode = Control.FOCUS_ALL
		next.grab_focus())
	for i in icons.size():
		if _gems & (1 << i):
			var icon := icons[i]
			icon.pivot_offset = icon.size * 0.5
			icon.scale = Vector2.ZERO
			var pop := create_tween()
			pop.tween_interval(0.45 + i * 0.3)
			pop.tween_callback(func() -> void: Audio.play_sfx("gem", -4.0, 1.0 + i * 0.12))
			pop.tween_property(icon, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
