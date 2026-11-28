class_name Shop
extends CanvasLayer
## The star shop: stars brought home from levels buy things for the pocket,
## to use in any level. Opened from the level list.

signal closed

var _coins: Label
var _rows: Array[Dictionary] = []


func _ready() -> void:
	layer = 30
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
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	box.add_child(head)
	head.add_child(UI.label("星星商店", 50, UI.ORANGE, 10, Color.WHITE))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	head.add_child(UI.texture_rect("items/star.svg", 48))
	_coins = UI.label("", 40, UI.INK)
	head.add_child(_coins)
	var close := UI.icon_button("back", UI.BLUE, 72)
	close.pressed.connect(_close)
	head.add_child(close)

	var tip := UI.label("过关时带回来的星星可以在这里买道具，放进口袋，闯关时随时拿出来用！", 22, UI.INK)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size = Vector2(760, 0)
	box.add_child(tip)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 10)
	box.add_child(grid)
	for i in Game.ITEM_KINDS.size():
		var kind := i + 1
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.custom_minimum_size = Vector2(380, 0)
		grid.add_child(row)
		row.add_child(UI.texture_rect(Game.ITEM_ICONS[i], 60))
		var words := VBoxContainer.new()
		words.add_theme_constant_override("separation", 0)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(words)
		words.add_child(UI.label(Game.ITEM_NAMES[i], 28, UI.INK))
		var have := UI.label("", 20, Color("#6B7080"))
		words.add_child(have)
		var buy := UI.button("%d" % Game.ITEM_PRICES[i], UI.GREEN, "", 28, Vector2(120, 62))
		buy.icon = Fx.tex("items/star.svg")
		buy.expand_icon = true
		buy.add_theme_constant_override("icon_max_width", 30)
		buy.pressed.connect(func() -> void: _buy(kind))
		row.add_child(buy)
		_rows.append({"have": have, "buy": buy})
	_refresh()
	_rows[0].buy.grab_focus()


func _buy(kind: int) -> void:
	if Game.buy(kind):
		Audio.play_sfx("coin", -2.0)
	else:
		Audio.play_sfx("click", -2.0, 0.6)
	_refresh()


func _refresh() -> void:
	_coins.text = str(Game.coins())
	for i in _rows.size():
		var kind := i + 1
		var full := Game.item_count(kind) >= Game.ITEM_MAX
		(_rows[i].have as Label).text = "口袋里 %d 个%s" % [Game.item_count(kind), "（满了）" if full else ""]
		(_rows[i].buy as Button).disabled = full or Game.coins() < Game.ITEM_PRICES[i]


func _close() -> void:
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()
