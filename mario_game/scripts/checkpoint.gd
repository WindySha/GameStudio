class_name Checkpoint
extends Item
## A flag pole. Touching it raises the flag, refills hearts and becomes the respawn point.

const WAVE_SHADER := "
shader_type canvas_item;
void fragment() {
	vec2 uv = UV;
	uv.y += sin(TIME * 6.0 - UV.x * 7.0) * 0.055 * UV.x;
	COLOR = texture(TEXTURE, uv);
}
"

var raised := false
var _flag: Sprite2D


func _ready() -> void:
	kind = Kind.CHECKPOINT
	sprite = Fx.sprite("items/pole.svg", true)
	add_child(sprite)
	_flag = Sprite2D.new()
	_flag.texture = Fx.tex("items/flag_off.svg")
	_flag.centered = false
	_flag.offset = Vector2(0, -_flag.texture.get_height() * 0.5)
	_flag.scale = Vector2(0.5, 0.5)
	_flag.position = Vector2(5, -44)
	var shader := Shader.new()
	shader.code = WAVE_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	_flag.material = mat
	add_child(_flag)


func raise(silent := false) -> void:
	if raised:
		return
	raised = true
	_flag.texture = Fx.tex("items/flag_on.svg")
	if silent:
		_flag.position.y = -88
		return
	var tw := create_tween()
	tw.tween_property(_flag, "position:y", -88.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Audio.play_sfx("checkpoint")
	Fx.sparkle(get_parent(), global_position + Vector2(0, -90), Color(1, 0.9, 0.4), 12)
