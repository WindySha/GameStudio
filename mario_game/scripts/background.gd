class_name Background
extends Node2D
## Sky gradient, sun or moon, drifting clouds and three parallax strips of
## hills for a theme, plus ambient particles (snow, fireflies...).

const BG := "res://assets/sprites/bg/"
const STRIP_W := 2048.0
## Per theme: sun or moon ("" = none), cloud tint and count, drifting particles
## (and their colour), the dust the panda kicks up, and a few extras.
const SETTINGS := {
	"meadow": {"orb": "sun", "cloud": Color(1, 1, 1, 0.95), "clouds": 6, "ambient": "petals",
		"dust": Color(0.93, 0.88, 0.75, 0.75)},
	"beach": {"orb": "sun", "cloud": Color(1, 1, 1, 0.9), "clouds": 5, "ambient": "",
		"dust": Color(1.0, 0.93, 0.72, 0.8)},
	"desert": {"orb": "sun", "cloud": Color(1, 1, 1, 0.85), "clouds": 3, "ambient": "",
		"dust": Color(1.0, 0.9, 0.66, 0.8)},
	"jungle": {"orb": "sun", "cloud": Color(1, 1, 1, 0.8), "clouds": 4, "ambient": "petals",
		"tint": Color(0.62, 0.9, 0.45, 0.8), "dust": Color(0.8, 0.9, 0.7, 0.75)},
	"snow": {"orb": "sun", "cloud": Color(1, 1, 1, 0.9), "clouds": 7, "ambient": "snow",
		"dust": Color(1, 1, 1, 0.9)},
	"ocean": {"orb": "", "cloud": Color(1, 1, 1, 0.0), "clouds": 0, "ambient": "bubbles",
		"dust": Color(0.85, 0.95, 1.0, 0.5)},
	"night": {"orb": "moon", "cloud": Color(0.5, 0.5, 0.9, 0.3), "clouds": 4, "ambient": "fireflies",
		"stars": true, "dust": Color(0.8, 0.76, 1.0, 0.65)},
	"autumn": {"orb": "sun", "cloud": Color(1, 0.97, 0.9, 0.9), "clouds": 5, "ambient": "petals",
		"tint": Color(1.0, 0.6, 0.25, 0.85), "dust": Color(0.95, 0.82, 0.62, 0.8)},
	"cave": {"orb": "", "cloud": Color(1, 1, 1, 0.0), "clouds": 0, "ambient": "fireflies",
		"tint": Color(0.5, 1.0, 0.95, 0.9), "dust": Color(0.75, 0.8, 0.9, 0.65)},
	"volcano": {"orb": "sun", "cloud": Color(0.35, 0.25, 0.25, 0.55), "clouds": 5, "ambient": "embers",
		"dust": Color(0.6, 0.5, 0.48, 0.75)},
	"candy": {"orb": "sun", "cloud": Color(1, 0.95, 0.98, 0.95), "clouds": 7, "ambient": "sparkles",
		"rainbow": true, "dust": Color(1.0, 0.86, 0.93, 0.85)},
	"sakura": {"orb": "sun", "cloud": Color(1, 0.96, 0.98, 0.95), "clouds": 6, "ambient": "petals",
		"tint": Color(1.0, 0.72, 0.85, 0.9), "dust": Color(1.0, 0.9, 0.93, 0.8)},
	"deepsea": {"orb": "", "cloud": Color(1, 1, 1, 0.0), "clouds": 0, "ambient": "bubbles",
		"dust": Color(0.7, 0.85, 1.0, 0.5)},
	"storm": {"orb": "", "cloud": Color(0.45, 0.45, 0.6, 0.85), "clouds": 10, "ambient": "snow",
		"tint": Color(0.75, 0.82, 1.0, 0.6), "dust": Color(0.8, 0.8, 0.9, 0.7)},
	"temple": {"orb": "sun", "cloud": Color(1, 0.97, 0.85, 0.85), "clouds": 3, "ambient": "sparkles",
		"dust": Color(1.0, 0.9, 0.6, 0.8)},
	"aurora": {"orb": "moon", "cloud": Color(0.6, 0.8, 0.95, 0.3), "clouds": 3, "ambient": "snow",
		"stars": true, "dust": Color(0.95, 1, 1, 0.85)},
	"swamp": {"orb": "moon", "cloud": Color(0.5, 0.75, 0.55, 0.3), "clouds": 5, "ambient": "fireflies",
		"stars": true, "dust": Color(0.7, 0.85, 0.65, 0.65)},
	"castle": {"orb": "moon", "cloud": Color(0.3, 0.22, 0.3, 0.5), "clouds": 4, "ambient": "embers",
		"dust": Color(0.65, 0.6, 0.65, 0.7)},
	"rainbow": {"orb": "sun", "cloud": Color(1, 1, 1, 0.97), "clouds": 10, "ambient": "sparkles",
		"rainbow": true, "dust": Color(1, 1, 1, 0.85)},
	"space": {"orb": "moon", "cloud": Color(0.6, 0.5, 0.95, 0.25), "clouds": 3, "ambient": "sparkles",
		"stars": true, "dust": Color(0.8, 0.78, 1.0, 0.6)},
}


static func setting(theme: String, key: String, fallback: Variant = null) -> Variant:
	var cfg: Dictionary = SETTINGS.get(theme, SETTINGS.meadow)
	return cfg.get(key, fallback)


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
	var info: Dictionary = ThemeData.THEMES.get(theme, ThemeData.THEMES.meadow)
	var cfg: Dictionary = SETTINGS.get(theme, SETTINGS.meadow)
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

	if cfg.get("stars", false):
		for i in 2:
			var stars := StarField.new()
			stars.seed_value = 11 + i * 7
			stars.set_anchors_preset(Control.PRESET_FULL_RECT)
			sky_layer.add_child(stars)
			var tw := stars.create_tween().set_loops()
			tw.tween_property(stars, "modulate:a", 0.35, 1.3 + i * 0.9).set_trans(Tween.TRANS_SINE)
			tw.tween_property(stars, "modulate:a", 1.0, 1.3 + i * 0.9).set_trans(Tween.TRANS_SINE)

	if str(cfg.orb) != "":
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

	if cfg.get("rainbow", false):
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
	_ambient(str(cfg.ambient), cfg.get("tint", Color(0, 0, 0, 0)))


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
	sprite.texture = Fx.themed("bg/%s_" + strip + ".svg", theme)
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
func _ambient(kind: String, tint := Color(0, 0, 0, 0)) -> void:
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
		"bubbles", "embers":
			var bubbles := kind == "bubbles"
			p.texture = Fx.tex("fx/bubble.svg" if bubbles else "fx/dot.svg")
			p.amount = 22 if bubbles else 26
			p.lifetime = 8.0
			p.preprocess = 8.0
			p.position = Vector2(900, 760)
			p.emission_rect_extents = Vector2(1100, 10)
			p.direction = Vector2(0.1, -1)
			p.spread = 14.0
			p.gravity = Vector2.ZERO
			p.initial_velocity_min = 60.0
			p.initial_velocity_max = 130.0
			p.scale_amount_min = 0.3 if bubbles else 0.2
			p.scale_amount_max = 0.8 if bubbles else 0.45
			p.color = Color(1, 1, 1, 0.55) if bubbles else Color(1.0, 0.6, 0.2, 0.9)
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
	if tint.a > 0.0:
		p.color = tint
	layer.add_child(p)
