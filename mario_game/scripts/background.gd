class_name Background
extends Node2D
## Sky gradient, sun or moon, drifting clouds and three parallax strips of
## hills for a theme, plus ambient particles (snow, fireflies...).

const BG := "res://assets/sprites/bg/"
const STRIP_W := 2048.0
const SETTINGS := {
	"meadow": {"orb": "sun", "cloud": Color(1, 1, 1, 0.95), "clouds": 6, "ambient": "petals"},
	"desert": {"orb": "sun", "cloud": Color(1, 1, 1, 0.85), "clouds": 3, "ambient": ""},
	"snow": {"orb": "sun", "cloud": Color(1, 1, 1, 0.9), "clouds": 7, "ambient": "snow"},
	"night": {"orb": "moon", "cloud": Color(0.5, 0.5, 0.9, 0.3), "clouds": 4, "ambient": "fireflies"},
	"candy": {"orb": "sun", "cloud": Color(1, 0.95, 0.98, 0.95), "clouds": 7, "ambient": "sparkles"},
}


## Twinkling stars for the night sky.
class StarField extends Control:
	var seed_value := 1
	var count := 40

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		for i in count:
			var p := Vector2(rng.randf() * size.x, rng.randf() * size.y * 0.7)
			var r := rng.randf_range(1.2, 3.0)
			draw_circle(p, r, Color(1, 1, 0.9, rng.randf_range(0.5, 1.0)))


## `bottom_y` is the world y of the bottom of the level. `drift` > 0 makes the
## layers scroll by themselves (used by menus, which have no moving camera).
## `height` is the height of the level, so tall levels get clouds all the way up.
func setup(theme: String, bottom_y: float, drift := 0.0, height := 720.0) -> void:
	var info: Dictionary = ThemeData.THEMES[theme]
	var cfg: Dictionary = SETTINGS[theme]
	z_index = -50

	var sky_layer := CanvasLayer.new()
	sky_layer.layer = -100
	add_child(sky_layer)
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	gradient.colors = PackedColorArray([Color(info.sky[0]), Color(info.sky[1]), Color(info.sky[2])])
	var sky_tex := GradientTexture2D.new()
	sky_tex.gradient = gradient
	sky_tex.fill_from = Vector2(0, 0)
	sky_tex.fill_to = Vector2(0, 1)
	sky_tex.width = 8
	sky_tex.height = 256
	var sky := TextureRect.new()
	sky.texture = sky_tex
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.stretch_mode = TextureRect.STRETCH_SCALE
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky_layer.add_child(sky)

	if theme == "night":
		for i in 2:
			var stars := StarField.new()
			stars.seed_value = 11 + i * 7
			stars.set_anchors_preset(Control.PRESET_FULL_RECT)
			sky_layer.add_child(stars)
			var tw := stars.create_tween().set_loops()
			tw.tween_property(stars, "modulate:a", 0.35, 1.3 + i * 0.9).set_trans(Tween.TRANS_SINE)
			tw.tween_property(stars, "modulate:a", 1.0, 1.3 + i * 0.9).set_trans(Tween.TRANS_SINE)

	var orb := TextureRect.new()
	orb.texture = load(BG + cfg.orb + ".svg")
	orb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	orb.anchor_left = 0.8
	orb.anchor_right = 0.8
	orb.anchor_top = 0.2
	orb.anchor_bottom = 0.2
	var orb_size := orb.texture.get_size() * 0.75
	orb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	orb.offset_left = -orb_size.x * 0.5
	orb.offset_right = orb_size.x * 0.5
	orb.offset_top = -orb_size.y * 0.5
	orb.offset_bottom = orb_size.y * 0.5
	sky_layer.add_child(orb)

	if theme == "candy":
		var bow_layer := _parallax(0.05, STRIP_W * 2.0, drift)
		var bow := Sprite2D.new()
		bow.texture = load(BG + "rainbow.svg")
		bow.centered = false
		bow.position = Vector2(300, bottom_y - 150.0 - bow.texture.get_height() * 0.9)
		bow.scale = Vector2(0.9, 0.9)
		bow_layer.add_child(bow)

	# Clouds drift slowly on their own.
	var clouds := _parallax(0.08, STRIP_W, drift)
	clouds.autoscroll.x -= 9.0
	var rng := RandomNumberGenerator.new()
	rng.seed = theme.hash()
	var bands := maxi(1, int(ceil((height - 300.0) / 420.0)))
	var count := int(cfg.clouds) * bands
	for i in count:
		var cloud := Sprite2D.new()
		cloud.texture = load(BG + "cloud_%d.svg" % (i % 3))
		var band := i % bands
		cloud.position = Vector2((i + rng.randf_range(0.1, 0.9)) * STRIP_W / float(count),
				bottom_y - 430.0 - band * 420.0 - rng.randf_range(0.0, 300.0))
		var s := rng.randf_range(0.45, 0.9)
		cloud.scale = Vector2(s, s)
		cloud.modulate = cfg.cloud
		clouds.add_child(cloud)

	_strip(theme, "far", 0.12, bottom_y - 130.0, Color(info.far), drift)
	_strip(theme, "mid", 0.28, bottom_y - 70.0, Color(info.mid), drift)
	_strip(theme, "near", 0.5, bottom_y - 16.0, Color(info.near), drift)
	_ambient(str(cfg.ambient))


func _parallax(scroll: float, repeat: float, drift: float) -> Parallax2D:
	var layer := Parallax2D.new()
	layer.scroll_scale = Vector2(scroll, 1.0)
	layer.repeat_size = Vector2(repeat, 0)
	layer.repeat_times = 3
	if drift != 0.0:
		layer.autoscroll = Vector2(-drift * scroll, 0)
	add_child(layer)
	return layer


func _strip(theme: String, strip: String, scroll: float, strip_bottom: float, fill: Color, drift: float) -> void:
	var layer := _parallax(scroll, STRIP_W, drift)
	var sprite := Sprite2D.new()
	sprite.texture = load(BG + "%s_%s.svg" % [theme, strip])
	sprite.centered = false
	sprite.position = Vector2(0, strip_bottom - sprite.texture.get_height())
	layer.add_child(sprite)
	# Solid colour under the strip so nothing shows through below it.
	var under := Polygon2D.new()
	under.color = fill
	under.polygon = PackedVector2Array([
		Vector2(0, strip_bottom - 1), Vector2(STRIP_W, strip_bottom - 1),
		Vector2(STRIP_W, strip_bottom + 1400), Vector2(0, strip_bottom + 1400)])
	layer.add_child(under)


## Gentle screen-space particles in front of the scenery.
func _ambient(kind: String) -> void:
	if kind == "":
		return
	var layer := CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	var p := CPUParticles2D.new()
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.local_coords = false
	match kind:
		"snow":
			p.texture = Fx.tex("fx/snowflake.svg")
			p.amount = 70
			p.lifetime = 9.0
			p.preprocess = 9.0
			p.position = Vector2(900, -30)
			p.emission_rect_extents = Vector2(1100, 10)
			p.direction = Vector2(-0.25, 1)
			p.spread = 12.0
			p.gravity = Vector2.ZERO
			p.initial_velocity_min = 70.0
			p.initial_velocity_max = 130.0
			p.angular_velocity_min = -60.0
			p.angular_velocity_max = 60.0
			p.scale_amount_min = 0.25
			p.scale_amount_max = 0.6
			p.color = Color(1, 1, 1, 0.85)
		"petals":
			p.texture = Fx.tex("fx/dot.svg")
			p.amount = 14
			p.lifetime = 12.0
			p.preprocess = 12.0
			p.position = Vector2(1000, -20)
			p.emission_rect_extents = Vector2(1100, 10)
			p.direction = Vector2(-0.6, 1)
			p.spread = 20.0
			p.gravity = Vector2.ZERO
			p.initial_velocity_min = 50.0
			p.initial_velocity_max = 90.0
			p.scale_amount_min = 0.35
			p.scale_amount_max = 0.6
			p.color = Color(1.0, 0.8, 0.88, 0.8)
		"fireflies", "sparkles":
			var firefly := kind == "fireflies"
			p.texture = Fx.tex("fx/dot.svg" if firefly else "fx/sparkle.svg")
			p.amount = 26 if firefly else 16
			p.lifetime = 6.0
			p.preprocess = 6.0
			p.position = Vector2(850, 380)
			p.emission_rect_extents = Vector2(1000, 330)
			p.direction = Vector2(0, -1)
			p.spread = 180.0
			p.gravity = Vector2.ZERO
			p.initial_velocity_min = 8.0
			p.initial_velocity_max = 26.0
			p.scale_amount_min = 0.3
			p.scale_amount_max = 0.7 if firefly else 0.45
			p.color = Color(0.8, 1.0, 0.55, 0.9) if firefly else Color(1, 1, 1, 0.8)
			var ramp := Gradient.new()
			ramp.offsets = PackedFloat32Array([0.0, 0.3, 0.7, 1.0])
			ramp.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
			p.color_ramp = ramp
	layer.add_child(p)
