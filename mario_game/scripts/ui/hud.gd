class_name Hud
extends CanvasLayer
## In-game overlay: hearts, the current power-up and boosts, star counter, the
## three gems and the pause button; under the hearts the things kept for later
## (tap one to use it); the boss's health bar during a boss fight; the clock on
## replays (time trophy); the "I'll do it myself" button while the robot plays;
## and a red warning at the left edge when the storm of a chase stage is close.

signal pause_pressed
signal item_pressed(kind: int)
signal stop_robot_pressed

var _margin: MarginContainer
var _hearts: Array[TextureRect] = []
var _gem_icons: Array[TextureRect] = []
var _star_label: Label
var _banner: Label
var _shown_hearts := -1
var _power_icon: TextureRect
var _item_row: HBoxContainer
var _item_buttons: Array[Button] = []
var _item_counts: Array[Label] = []
var _boss_box: VBoxContainer
var _boss_fill: ColorRect
var _boss_back: Panel
var _boosts := {}
var _timer_box: HBoxContainer
var _timer_label: Label
var _par := 0.0
var _robot_box: VBoxContainer
var _storm_edge: ColorRect
var _storm_on := false


func _ready() -> void:
	layer = 10
	_margin = MarginContainer.new()
	_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_margin)
	var rows := VBoxContainer.new()
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_theme_constant_override("separation", 6)
	_margin.add_child(rows)
	var bar := HBoxContainer.new()
	bar.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_constant_override("separation", 6)
	rows.add_child(bar)

	for i in Player.MAX_HEARTS:
		var heart := UI.texture_rect("items/heart.svg", 50)
		bar.add_child(heart)
		_hearts.append(heart)
	_power_icon = UI.texture_rect("items/mushroom_big.svg", 50)
	_power_icon.visible = false
	bar.add_child(_power_icon)
	for kind: int in [Game.KIND_CANDY, Game.KIND_MAGNET]:
		var boost := UI.texture_rect(Game.ITEM_ICONS[kind - 1], 46)
		boost.visible = false
		bar.add_child(boost)
		_boosts[kind] = boost
	bar.add_child(_gap(18))
	bar.add_child(UI.texture_rect("items/star.svg", 48))
	_star_label = UI.label("0", 36, Color.WHITE, 10)
	bar.add_child(_star_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(spacer)

	for i in 3:
		var gem := UI.texture_rect("items/gem_empty.svg", 52)
		bar.add_child(gem)
		_gem_icons.append(gem)
	bar.add_child(_gap(14))
	var pause := UI.icon_button("pause", UI.BLUE, 72)
	pause.focus_mode = Control.FOCUS_NONE
	pause.pressed.connect(func() -> void: pause_pressed.emit())
	bar.add_child(pause)

	# The pocket: one button per kind of stored power-up.
	_item_row = HBoxContainer.new()
	_item_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_item_row.add_theme_constant_override("separation", 10)
	rows.add_child(_item_row)
	for i in Game.ITEM_KINDS.size():
		var b := UI.button("", UI.CREAM, "", 24, Vector2(92, 62))
		b.focus_mode = Control.FOCUS_NONE
		var icon := UI.texture_rect(Game.ITEM_ICONS[i], 44)
		icon.position = Vector2(8, 5)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(icon)
		var count := UI.label("×0", 26, UI.INK)
		count.position = Vector2(54, 12)
		count.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(count)
		var kind := i + 1
		b.pressed.connect(func() -> void: item_pressed.emit(kind))
		_item_row.add_child(b)
		_item_buttons.append(b)
		_item_counts.append(count)
	Game.items_changed.connect(_refresh_items)
	_refresh_items()

	# Boss health: a name and a bar, top centre, only during the fight.
	_boss_box = VBoxContainer.new()
	_boss_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_boss_box.offset_left = -190
	_boss_box.offset_right = 190
	_boss_box.offset_top = 96
	_boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_box.visible = false
	add_child(_boss_box)
	var boss_name := UI.label("", 30, Color.WHITE, 10)
	boss_name.name = "BossName"
	boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_box.add_child(boss_name)
	_boss_back = Panel.new()
	_boss_back.custom_minimum_size = Vector2(380, 26)
	var back_style := StyleBoxFlat.new()
	back_style.bg_color = Color(0.1, 0.1, 0.2, 0.55)
	back_style.set_corner_radius_all(13)
	back_style.set_border_width_all(3)
	back_style.border_color = UI.INK
	_boss_back.add_theme_stylebox_override("panel", back_style)
	_boss_box.add_child(_boss_back)
	_boss_fill = ColorRect.new()
	_boss_fill.color = Color("#FF5B6B")
	_boss_fill.position = Vector2(5, 5)
	_boss_fill.size = Vector2(370, 16)
	_boss_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_back.add_child(_boss_fill)

	# Time trial clock (only on replays of a finished level).
	_timer_box = HBoxContainer.new()
	_timer_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_timer_box.offset_left = -170
	_timer_box.offset_right = 170
	_timer_box.offset_top = 22
	_timer_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_timer_box.add_theme_constant_override("separation", 8)
	_timer_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timer_box.visible = false
	add_child(_timer_box)
	var clock := UI.texture_rect("ui/badge_trophy.svg", 44)
	_timer_box.add_child(clock)
	_timer_label = UI.label("0:00", 34, Color.WHITE, 10)
	_timer_box.add_child(_timer_label)

	# While the robot plays: a badge and the button to take over again.
	_robot_box = VBoxContainer.new()
	_robot_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_robot_box.offset_left = -170
	_robot_box.offset_right = 170
	_robot_box.offset_top = -150
	_robot_box.offset_bottom = -24
	_robot_box.alignment = BoxContainer.ALIGNMENT_END
	_robot_box.add_theme_constant_override("separation", 6)
	_robot_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_robot_box.visible = false
	add_child(_robot_box)
	var robot_label := UI.label("机器人帮你玩中…", 28, Color.WHITE, 10)
	robot_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_robot_box.add_child(robot_label)
	var take_over := UI.button("我自己来", UI.ORANGE, "play", 30, Vector2(260, 72))
	take_over.focus_mode = Control.FOCUS_NONE
	take_over.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	take_over.pressed.connect(func() -> void: stop_robot_pressed.emit())
	_robot_box.add_child(take_over)

	_storm_edge = ColorRect.new()
	_storm_edge.color = Color(1.0, 0.25, 0.2, 0.0)
	_storm_edge.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	_storm_edge.offset_right = 26
	_storm_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_storm_edge)

	_banner = UI.label("", 50, Color.WHITE, 16)
	_banner.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.offset_top = 184
	_banner.offset_bottom = 256
	_banner.modulate.a = 0.0
	add_child(_banner)

	get_viewport().size_changed.connect(_apply_margins)
	_apply_margins()


func _gap(width: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(width, 0)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _apply_margins() -> void:
	var m := UI.safe_margins(get_viewport())
	_margin.add_theme_constant_override("margin_left", int(m.x))
	_margin.add_theme_constant_override("margin_top", int(m.y))
	_margin.add_theme_constant_override("margin_right", int(m.z))
	_margin.add_theme_constant_override("margin_bottom", int(m.w))


func set_hearts(count: int) -> void:
	for i in _hearts.size():
		var full := i < count
		_hearts[i].texture = load("res://assets/sprites/items/heart.svg" if full else "res://assets/sprites/items/heart_empty.svg")
		if _shown_hearts >= 0 and (i < count) != (i < _shown_hearts):
			_pop(_hearts[i])
	_shown_hearts = count


## Shows which power-up the panda has (a Player.Power value; 0 hides the icon).
func set_power(power: int) -> void:
	_power_icon.visible = power > 0
	if power > 0:
		_power_icon.texture = Fx.tex(Game.ITEM_ICONS[power - 1])
		_pop(_power_icon)


func _refresh_items() -> void:
	var any := false
	for i in _item_buttons.size():
		var n := Game.item_count(i + 1)
		_item_buttons[i].visible = n > 0
		_item_counts[i].text = "×%d" % n
		any = any or n > 0
	_item_row.visible = any


## A boost (candy / magnet) started (`seconds` > 0) or ran out (0).
func set_boost(kind: int, seconds: float) -> void:
	var icon: TextureRect = _boosts.get(kind)
	if icon == null:
		return
	icon.visible = seconds > 0.0
	if icon.visible:
		_pop(icon)


func show_timer(par: float, best: float) -> void:
	_par = par
	_timer_box.visible = true
	if best > 0.0:
		_timer_box.tooltip_text = "最好成绩 %s" % clock_text(best)


func set_time(seconds: float) -> void:
	_timer_label.text = "%s / %s" % [clock_text(seconds), clock_text(_par)]
	_timer_label.add_theme_color_override("font_color", Color.WHITE if seconds <= _par else Color("#FFB3B3"))


static func clock_text(seconds: float) -> String:
	var s := int(ceil(seconds))
	return "%d:%02d" % [s / 60, s % 60]


func set_robot(on: bool) -> void:
	_robot_box.visible = on


func set_storm_warning(on: bool) -> void:
	_storm_on = on


func _process(_delta: float) -> void:
	var a := (0.35 + 0.25 * sin(Time.get_ticks_msec() * 0.012)) if _storm_on else 0.0
	_storm_edge.color.a = move_toward(_storm_edge.color.a, a, 0.08)


func hide_gems() -> void:
	for icon in _gem_icons:
		icon.visible = false


## Boss health bar; `maximum` 0 hides it.
func set_boss(hp: int, maximum: int, boss_name := "") -> void:
	_boss_box.visible = maximum > 0 and hp > 0
	if maximum <= 0:
		return
	if boss_name != "":
		(_boss_box.get_node("BossName") as Label).text = boss_name
	var width := 370.0 * clampf(hp / float(maximum), 0.0, 1.0)
	create_tween().tween_property(_boss_fill, "size:x", width, 0.25)


func set_stars(got: int, total: int) -> void:
	_star_label.text = "%d/%d" % [got, total]


## `mask` = gems collected in this run, `before` = gems already owned from earlier runs.
func set_gems(mask: int, before := 0) -> void:
	for i in _gem_icons.size():
		var bit := 1 << i
		if mask & bit:
			if _gem_icons[i].modulate.a < 1.0 or _gem_icons[i].texture.resource_path.ends_with("gem_empty.svg"):
				_pop(_gem_icons[i])
			_gem_icons[i].texture = load("res://assets/sprites/items/gem_%d.svg" % i)
			_gem_icons[i].modulate.a = 1.0
		elif before & bit:
			_gem_icons[i].texture = load("res://assets/sprites/items/gem_%d.svg" % i)
			_gem_icons[i].modulate.a = 0.45
		else:
			_gem_icons[i].texture = load("res://assets/sprites/items/gem_empty.svg")
			_gem_icons[i].modulate.a = 1.0


func _pop(icon: Control) -> void:
	icon.pivot_offset = icon.size * 0.5
	icon.scale = Vector2(1.6, 1.6)
	icon.create_tween().tween_property(icon, "scale", Vector2.ONE, 0.35) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Shows the level name for a moment at the start.
func show_banner(text: String) -> void:
	_banner.text = text
	var tw := create_tween()
	_banner.modulate.a = 0.0
	tw.tween_property(_banner, "modulate:a", 1.0, 0.4).set_delay(0.3)
	tw.tween_interval(1.8)
	tw.tween_property(_banner, "modulate:a", 0.0, 0.6)
