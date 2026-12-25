extends Control
## One of the two pictures on the play screen: the painted background, movement behind the
## things, the painted things, movement in front, and the effects on top. Anything that
## drifts out of the picture is cut off at its edge.

const Scene = preload("res://scripts/scene.gd")
const Amb = preload("res://scripts/amb.gd")
const Fx = preload("res://scripts/fx.gd")

var side := 0
var fx: Node2D
var _bg: TextureRect
var _objs: TextureRect
var _layers: Array = []
var _base := Vector2.ZERO
var _shake: Tween


func setup(level: Dictionary, side_: int, bg_tex: Texture2D, obj_tex: Texture2D, shared: Dictionary) -> void:
	side = side_
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg = _texture_rect(bg_tex)
	var back: Node2D = Amb.new()
	back.kinds = level.get("amb", [])
	if level.has("band"):
		back.band = Vector2(level.band[0], level.band[1])
	add_child(back)
	_objs = _texture_rect(obj_tex)
	var premult := CanvasItemMaterial.new()
	premult.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	_objs.material = premult
	var front: Node2D = Amb.new()
	front.kinds = level.get("amb", [])
	front.front = true
	add_child(front)
	fx = Fx.new()
	fx.shared = shared
	fx.side = side_
	add_child(fx)
	_layers = [back, front, fx]


func _texture_rect(tex: Texture2D) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tr)
	return tr


func place(rect: Rect2) -> void:
	if _shake:
		_shake.kill()
	_base = rect.position
	position = rect.position
	size = rect.size
	_bg.size = rect.size
	_objs.size = rect.size
	for layer: Node2D in _layers:
		layer.scale = rect.size / Scene.SIZE


## Screen position -> picture units.
func to_scene(pos: Vector2) -> Vector2:
	return (pos - _base) / size * Scene.SIZE


func to_screen(p: Vector2) -> Vector2:
	return _base + p / Scene.SIZE * size


func rect() -> Rect2:
	return Rect2(_base, size)


## "Not here": the picture wobbles a tiny bit. No sound of failure, nothing lost.
func shake() -> void:
	if _shake:
		_shake.kill()
	var d := size.x * 0.008
	_shake = create_tween()
	for dx: float in [-d, d, -d * 0.6, d * 0.4, 0.0]:
		_shake.tween_property(self, "position:x", _base.x + dx, 0.05)
