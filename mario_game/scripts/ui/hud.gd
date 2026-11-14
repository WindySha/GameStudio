class_name Hud
extends CanvasLayer
## In-game overlay: hearts, star counter, the three gems and the pause button.

signal pause_pressed

var _margin: MarginContainer
var _hearts: Array[TextureRect] = []
var _gem_icons: Array[TextureRect] = []
var _star_label: Label
var _banner: Label
var _shown_hearts := -1


func _ready() -> void:
	layer = 10
	_margin = MarginContainer.new()
	_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_margin)
	var bar := HBoxContainer.new()
	bar.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_constant_override("separation", 6)
	_margin.add_child(bar)

	for i in Player.MAX_HEARTS:
		var heart := UI.texture_rect("items/heart.svg", 50)
		bar.add_child(heart)
		_hearts.append(heart)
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

	_banner = UI.label("", 50, Color.WHITE, 16)
	_banner.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.offset_top = 118
	_banner.offset_bottom = 190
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
	tw.tween_property(_banner, "modulate:a", 1.0, 0.4).set_delay(0.5)
	tw.tween_interval(1.8)
	tw.tween_property(_banner, "modulate:a", 0.0, 0.6)
