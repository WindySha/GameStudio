extends Node2D
## Paints one layer of a picture (its background, or its things) into the SubViewport it
## sits in. It is painted once and then kept as a texture, so a picture costs nothing per
## frame however many shapes it has.

const Pen = preload("res://scripts/art/pen.gd")
const Scene = preload("res://scripts/scene.gd")

var level: Dictionary
var layer := "bg"           # "bg", "objs" or "all"
var side := 0


func _draw() -> void:
	if level.is_empty():
		return
	var pen := Pen.new()
	pen.ci = self
	if layer == "bg" or layer == "all":
		Scene.paint_background(pen, level)
	if layer == "objs" or layer == "all":
		Scene.paint_objects(pen, level, side)


## A SubViewport that renders one layer once, "px" pixels wide and high.
static func make_viewport(level_: Dictionary, layer_: String, side_: int, px: int) -> SubViewport:
	var vp := SubViewport.new()
	vp.disable_3d = true
	vp.transparent_bg = layer_ == "objs"
	vp.msaa_2d = Viewport.MSAA_4X
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	var painter: Node2D = load("res://scripts/painter.gd").new()
	painter.name = "Painter"
	painter.level = level_
	painter.layer = layer_
	painter.side = side_
	vp.add_child(painter)
	resize_viewport(vp, px)
	return vp


static func resize_viewport(vp: SubViewport, px: int) -> void:
	vp.size = Vector2i(px, px)
	var painter: Node2D = vp.get_node("Painter")
	painter.scale = Vector2.ONE * px / Scene.SIZE
	painter.queue_redraw()
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
