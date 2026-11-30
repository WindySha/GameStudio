extends Control
## The map: twenty lanterns in four chapters. A finished island glows and shows how many
## of its three dew drops have been found; the next one waits; the rest are still dark.

const Levels = preload("res://scripts/levels.gd")
const UI = preload("res://scripts/ui/ui.gd")
const Pal = preload("res://scripts/art/palette.gd")

var main: Node


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme()
	var next := Game.next_level()
	var th: Dictionary = Pal.theme((next - 1) / 5 if Game.lit_count() < Levels.count() else 3)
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

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 34)
	margin.add_theme_constant_override("margin_right", 34)
	margin.add_theme_constant_override("margin_top", 100)
	margin.add_theme_constant_override("margin_bottom", 30)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 22)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(grid)
	for chapter in 4:
		grid.add_child(_chapter_card(chapter, next))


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
	pad.add_theme_constant_override("margin_top", 14)
	pad.add_theme_constant_override("margin_bottom", 14)
	card.add_child(pad)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	pad.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	col.add_child(head)
	head.add_child(UI.label("第%s章" % "一二三四"[chapter], 22, Color(1, 1, 1, 0.7)))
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
	b.pressed.connect(func() -> void:
		if open:
			Audio.sfx("tap")
			main.show_level(number)
		else:
			Audio.sfx("locked"))
	return b


func _process(_delta: float) -> void:
	# The lantern that waits for the player breathes.
	for b in find_children("*", "Button", true, false):
		if (b as Button).custom_minimum_size.y > 100:
			b.queue_redraw()


func on_back() -> void:
	main.show_title()
