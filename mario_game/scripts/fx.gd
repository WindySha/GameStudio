class_name Fx
extends RefCounted
## Small helpers for one-shot particle effects and sprites.

const SPR := "res://assets/sprites/"

static var _fade: Gradient
static var _missing := {}
static var _blank: PlaceholderTexture2D


static func tex(path: String) -> Texture2D:
	if ResourceLoader.exists(SPR + path):
		return load(SPR + path) as Texture2D
	if not _missing.has(path):
		_missing[path] = true
		push_warning("missing sprite: " + path)
	if _blank == null:
		_blank = PlaceholderTexture2D.new()
		_blank.size = Vector2(96, 96)
	return _blank


## A per-theme sprite such as "tiles/%s_03_0.svg"; falls back to the meadow one.
static func themed(pattern: String, theme: String) -> Texture2D:
	if ResourceLoader.exists(SPR + pattern % theme):
		return load(SPR + pattern % theme) as Texture2D
	return tex(pattern % "meadow")


## Sprite2D shown at half size (art is authored at 2x). With `bottom` the origin is bottom-centre.
static func sprite(path: String, bottom := false, sprite_scale := 0.5) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex(path)
	s.scale = Vector2(sprite_scale, sprite_scale)
	if bottom:
		s.centered = false
		s.offset = Vector2(-s.texture.get_width() * 0.5, -s.texture.get_height())
	return s


static func _fade_ramp() -> Gradient:
	if _fade == null:
		_fade = Gradient.new()
		_fade.set_color(0, Color(1, 1, 1, 1))
		_fade.set_color(1, Color(1, 1, 1, 0))
		_fade.add_point(0.6, Color(1, 1, 1, 1))
	return _fade


## One-shot particle burst that frees itself when done.
static func burst(parent: Node, pos: Vector2, texture_path: String, amount: int, color: Color,
		speed := 220.0, life := 0.5, size := 0.5, gravity := 500.0, spread := 180.0,
		direction := Vector2.UP) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = tex(texture_path)
	p.amount = amount
	p.one_shot = true
	p.explosiveness = 0.95
	p.lifetime = life
	p.direction = direction
	p.spread = spread
	p.initial_velocity_min = speed * 0.45
	p.initial_velocity_max = speed
	p.gravity = Vector2(0, gravity)
	p.scale_amount_min = size * 0.6
	p.scale_amount_max = size
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.color = color
	p.color_ramp = _fade_ramp()
	p.position = pos
	p.z_index = 8
	parent.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)
	return p


static func sparkle(parent: Node, pos: Vector2, color := Color(1, 0.95, 0.5), amount := 7) -> void:
	burst(parent, pos, "fx/sparkle.svg", amount, color, 210.0, 0.45, 0.42, 260.0)


static func puff(parent: Node, pos: Vector2, color := Color(1, 1, 1, 0.9), amount := 8) -> void:
	burst(parent, pos, "fx/puff.svg", amount, color, 130.0, 0.4, 0.5, -30.0)


static func dust(parent: Node, pos: Vector2, color := Color(1, 1, 1, 0.7)) -> void:
	burst(parent, pos, "fx/puff.svg", 5, color, 70.0, 0.32, 0.3, -40.0, 60.0)


## Colourful confetti falling from above; used on the win screens. `parent` can be a Control or Node2D.
static func confetti(parent: Node, pos: Vector2, width: float, amount := 90) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = tex("fx/confetti.svg")
	p.amount = amount
	p.lifetime = 4.0
	p.preprocess = 0.6
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(width * 0.5, 8.0)
	p.direction = Vector2.DOWN
	p.spread = 25.0
	p.initial_velocity_min = 120.0
	p.initial_velocity_max = 260.0
	p.gravity = Vector2(0, 140.0)
	p.angular_velocity_min = -360.0
	p.angular_velocity_max = 360.0
	p.angle_max = 360.0
	p.scale_amount_min = 0.3
	p.scale_amount_max = 0.55
	var colors := Gradient.new()
	colors.set_color(0, Color("#FF6B6B"))
	colors.set_color(1, Color("#B79CFF"))
	colors.add_point(0.25, Color("#FFD93D"))
	colors.add_point(0.5, Color("#6FDB5C"))
	colors.add_point(0.75, Color("#3FB8FF"))
	p.color_initial_ramp = colors
	p.position = pos
	parent.add_child(p)
	return p
