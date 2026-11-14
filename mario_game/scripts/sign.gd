class_name Sign
extends Item
## A wooden sign that pops up a speech bubble with a hint when the panda is near.

var text := ""
var _bubble: PanelContainer
var _shown := false
var _tween: Tween


func _ready() -> void:
	kind = Kind.SIGN
	sprite = Fx.sprite("items/sign.svg", true)
	add_child(sprite)
	_bubble = PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(1, 1, 1, 0.96)
	box.set_corner_radius_all(22)
	box.set_border_width_all(4)
	box.border_color = UI.INK
	box.set_content_margin_all(16)
	box.content_margin_left = 22
	box.content_margin_right = 22
	box.shadow_color = Color(0, 0, 0, 0.18)
	box.shadow_size = 6
	_bubble.add_theme_stylebox_override("panel", box)
	var label := UI.label(text, 26, UI.INK)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(minf(340.0, 30.0 + text.length() * 27.0), 0)
	_bubble.add_child(label)
	_bubble.z_index = 9
	_bubble.scale = Vector2.ZERO
	_bubble.visible = false
	add_child(_bubble)
	_bubble.resized.connect(_place)
	_place()


func _place() -> void:
	_bubble.pivot_offset = Vector2(_bubble.size.x * 0.5, _bubble.size.y)
	_bubble.position = Vector2(-_bubble.size.x * 0.5, -104.0 - _bubble.size.y)


func set_near(near: bool) -> void:
	if near == _shown:
		return
	_shown = near
	if _tween:
		_tween.kill()
	_tween = create_tween()
	if near:
		_bubble.visible = true
		_tween.tween_property(_bubble, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_tween.tween_property(_bubble, "scale", Vector2.ZERO, 0.15)
		_tween.tween_callback(_bubble.hide)
