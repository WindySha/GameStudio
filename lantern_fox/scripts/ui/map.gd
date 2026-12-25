extends Control
## The map: sixty lanterns in twelve chapters, four chapters to a page. A finished island
## glows and shows how many of its three dew drops have been found; the next one waits; the
## rest are still dark. Pages turn with a swipe, the arrows, the numbers at the bottom, the
## arrow keys, the mouse wheel or a gamepad's shoulder buttons.

const Levels = preload("res://scripts/levels.gd")
const UI = preload("res://scripts/ui/ui.gd")
const Pal = preload("res://scripts/art/palette.gd")

const PER_PAGE := 4
const NUMERALS := ["一", "二", "三", "四", "五", "六", "七", "八", "九", "十", "十一", "十二"]
## A finger that travels this far sideways turns the page instead of pressing a button.
const SWIPE := 70.0

var main: Node
var page := 0

var _sheets: Array[Control] = []
var _tabs: Array[Button] = []
var _prev: Button
var _next: Button
var _waiting: Button
var _slide: Tween
var _press_at := Vector2.ZERO
var _pressed := false
## The finger that is down right now has turned the page: whatever it lets go of is no tap.
var _swiped := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme()
	var next := Game.next_level()
	var th: Dictionary = Pal.theme((next - 1) / 5)
	var sky := ColorRect.new()
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/sky2d.gdshader")
	mat.set_shader_parameter("top_col", th.sky_top)
	mat.set_shader_parameter("mid_col", th.sky_mid)
	mat.set_shader_parameter("low_col", th.sky_low)
	mat.set_shader_parameter("cloud_col", th.cloud_light)
	mat.set_shader_parameter("stars", th.stars)
	sky.material = mat
	add_child(sky)
	Audio.music("title")

	var back := UI.round_button("back", func() -> void: main.show_title(), 64)
	back.position = Vector2(22, 18)
	add_child(back)
	var title := UI.outlined("所有的灯", 40)
	title.position = Vector2(104, 20)
	add_child(title)
	var dew := Control.new()
	dew.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	dew.position = Vector2(-250, 18)
	dew.custom_minimum_size = Vector2(230, 64)
	dew.size = Vector2(230, 64)
	dew.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dew.draw.connect(func() -> void:
		dew.draw_style_box(UI.box(UI.GLASS, 32, Color(1, 1, 1, 0.45), 2), Rect2(Vector2.ZERO, dew.size))
		UI.draw_dew(dew, Vector2(40, 34), 15.0, true)
		dew.draw_string(UI.FONT, Vector2(68, 44), "%d / %d" % [Game.total_dew(), Levels.count() * 3], HORIZONTAL_ALIGNMENT_LEFT, -1, 32, UI.CREAM))
	add_child(dew)

	var chapters := Levels.count() / 5
	for first in range(0, chapters, PER_PAGE):
		var margin := MarginContainer.new()
		margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		margin.add_theme_constant_override("margin_left", 34)
		margin.add_theme_constant_override("margin_right", 34)
		margin.add_theme_constant_override("margin_top", 96)
		margin.add_theme_constant_override("margin_bottom", 82)
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(margin)
		_sheets.append(margin)
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 26)
		grid.add_theme_constant_override("v_separation", 18)
		grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		margin.add_child(grid)
		for chapter in range(first, mini(first + PER_PAGE, chapters)):
			grid.add_child(_chapter_card(chapter, next))
	_build_tabs()
	show_page((next - 1) / (PER_PAGE * 5), false)


## The row at the bottom: an arrow, one tab for each page, an arrow.
func _build_tabs() -> void:
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	row.offset_top = -72
	row.offset_bottom = -14
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	_prev = UI.round_button("back", func() -> void: show_page(page - 1), 58)
	row.add_child(_prev)
	for i in _sheets.size():
		var first := i * PER_PAGE * 5 + 1
		var tab := UI.text_button("%d – %d" % [first, mini(first + PER_PAGE * 5 - 1, Levels.count())], show_page.bind(i), "glass", 24, Vector2(170, 58))
		row.add_child(tab)
		_tabs.append(tab)
	_next = UI.round_button("next", func() -> void: show_page(page + 1), 58)
	row.add_child(_next)


func show_page(to: int, glide := true) -> void:
	to = clampi(to, 0, _sheets.size() - 1)
	var from := page
	page = to
	for i in _tabs.size():
		var here := i == page
		_tabs[i].add_theme_stylebox_override("normal", UI.box(UI.GOLD if here else Color(0.09, 0.11, 0.22, 0.55), 29, Color("fff0bf") if here else Color(1, 1, 1, 0.6), 2))
		_tabs[i].add_theme_stylebox_override("hover", UI.box(Color("ffdc86") if here else Color(0.14, 0.17, 0.32, 0.7), 29, Color(1, 1, 1, 0.85), 2))
		for state in ["font_color", "font_hover_color", "font_pressed_color"]:
			_tabs[i].add_theme_color_override(state, UI.INK if here else UI.CREAM)
	for b: Button in [_prev, _next]:
		var useless := page == 0 if b == _prev else page == _sheets.size() - 1
		b.disabled = useless
		b.add_theme_stylebox_override("disabled", b.get_theme_stylebox("normal"))
		b.modulate.a = 0.3 if useless else 1.0
	if _slide != null:
		_slide.kill()
		_slide = null
	var wide := maxf(get_viewport_rect().size.x, size.x)
	if not glide or from == page:
		for i in _sheets.size():
			_sheets[i].visible = i == page
			_place(0.0, _sheets[i])
		return
	var way := signf(page - from)
	for i in _sheets.size():
		_sheets[i].visible = i == page or i == from
	_slide = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_slide.tween_method(_place.bind(_sheets[from]), 0.0, -way * wide, 0.32)
	_slide.tween_method(_place.bind(_sheets[page]), way * wide, 0.0, 0.32)
	_slide.chain().tween_callback(func() -> void: _sheets[from].visible = from == page)


## Moves a page sideways without changing its size.
func _place(x: float, sheet: Control) -> void:
	sheet.offset_left = x
	sheet.offset_right = x


func _input(event: InputEvent) -> void:
	# Fingers arrive here as a made-up mouse as well, so one piece of code is enough.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_pressed = event.pressed
		if event.pressed:
			_press_at = event.position
			_swiped = false
	elif event is InputEventMouseMotion and _pressed and not _swiped:
		var d: Vector2 = event.position - _press_at
		if absf(d.x) > SWIPE and absf(d.x) > absf(d.y) * 1.5:
			_swiped = true
			_turn(-1 if d.x > 0.0 else 1)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN or event.button_index == MOUSE_BUTTON_WHEEL_RIGHT:
			_turn_by_wheel(1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_LEFT:
			_turn_by_wheel(-1)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_RIGHT or event.keycode == KEY_PAGEDOWN:
			_turn(1)
		elif event.keycode == KEY_LEFT or event.keycode == KEY_PAGEUP:
			_turn(-1)
	elif event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_RIGHT_SHOULDER or event.button_index == JOY_BUTTON_DPAD_RIGHT:
			_turn(1)
		elif event.button_index == JOY_BUTTON_LEFT_SHOULDER or event.button_index == JOY_BUTTON_DPAD_LEFT:
			_turn(-1)


func _turn(way: int) -> void:
	var to := clampi(page + way, 0, _sheets.size() - 1)
	if to != page:
		Audio.sfx("page", 1.0, -4.0)
		show_page(to)


## One flick of a wheel sends many events: only the first one turns the page.
func _turn_by_wheel(way: int) -> void:
	if _slide == null or not _slide.is_running():
		_turn(way)


func _chapter_card(chapter: int, next: int) -> Control:
	var th: Dictionary = Pal.theme(chapter)
	var open := Game.is_unlocked(chapter * 5 + 1)
	var tint: Color = (th.sky_top as Color).lerp(Color("141a36"), 0.55)
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UI.box(Color(tint.r, tint.g, tint.b, 0.8 if open else 0.55), 28, Color(1, 1, 1, 0.3), 2, 10))
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 26)
	pad.add_theme_constant_override("margin_right", 26)
	pad.add_theme_constant_override("margin_top", 10)
	pad.add_theme_constant_override("margin_bottom", 8)
	card.add_child(pad)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	pad.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	col.add_child(head)
	head.add_child(UI.label("第%s章" % NUMERALS[chapter], 22, Color(1, 1, 1, 0.7)))
	head.add_child(UI.label(th.name, 32, UI.GOLD if open else Color(1, 1, 1, 0.6)))
	var line := UI.label(Levels.CHAPTER_LINES[chapter] if open else "点亮前一章的星灯，就能来到这里。", 19, Color(1, 1, 1, 0.78))
	line.clip_text = true
	col.add_child(line)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 10)
	col.add_child(row)
	for i in 5:
		row.add_child(_level_button(chapter * 5 + i + 1, next))
	return card


func _level_button(number: int, next: int) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(98, 132)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_NONE
	var open := Game.is_unlocked(number)
	var done := Game.is_done(number)
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(state, empty)
	b.draw.connect(func() -> void:
		var c := Vector2(b.size.x * 0.5, 50)
		var hover := b.is_hovered() and open
		var disc := Color(1, 1, 1, 0.2 if hover else 0.12)
		if number == next and not done:
			disc = Color(1.0, 0.82, 0.4, 0.34 + 0.1 * sin(Time.get_ticks_msec() * 0.005))
		b.draw_circle(c, 46, disc)
		b.draw_arc(c, 46, 0, TAU, 48, Color(1, 1, 1, 0.75 if open else 0.25), 2.5, true)
		if open:
			UI.draw_lantern(b, c + Vector2(0, -6), 16.0, done)
			b.draw_string(UI.FONT, Vector2(0, c.y + 40), str(number), HORIZONTAL_ALIGNMENT_CENTER, b.size.x, 22, UI.CREAM)
			for i in 3:
				UI.draw_dew(b, Vector2(b.size.x * 0.5 + (i - 1) * 26, 116), 8.0, (Game.dew_mask(number) >> i) & 1 == 1)
		else:
			# A small padlock.
			b.draw_arc(c + Vector2(0, -8), 11, PI, TAU, 14, Color(1, 1, 1, 0.45), 4.0, true)
			b.draw_style_box(UI.box(Color(1, 1, 1, 0.4), 5), Rect2(c + Vector2(-15, -8), Vector2(30, 24))))
	if number == next and not done:
		_waiting = b
	b.pressed.connect(func() -> void:
		if _swiped:
			return
		if open:
			Audio.sfx("tap")
			main.show_level(number)
		else:
			Audio.sfx("locked"))
	return b


func _process(_delta: float) -> void:
	# The lantern that waits for the player breathes.
	if _waiting != null:
		_waiting.queue_redraw()


func on_back() -> void:
	main.show_title()
