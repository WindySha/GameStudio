class_name Shot
extends Node2D
## Something thrown at the panda: a cloud rider's hailstone, a boss's goo ball,
## or the shock wave a boss sends along the floor. Hurts on touch.

const T := 64

var level: Level
var speed := Vector2.ZERO
var gravity := 900.0
var radius := 15.0
var life := 4.0
## Shock waves slide along the floor instead of flying.
var slides := false
var _sprite: Sprite2D
var _t := 0.0


func setup(p_level: Level, pos: Vector2, p_speed: Vector2, texture := "enemies/shot_rider.svg",
		p_gravity := 900.0, p_slides := false) -> void:
	level = p_level
	position = pos
	speed = p_speed
	gravity = p_gravity
	slides = p_slides
	z_index = 4
	_sprite = Fx.sprite(texture, slides)
	if slides:
		radius = 20.0
		life = 2.2
		_sprite.flip_h = speed.x < 0.0
	add_child(_sprite)


func _physics_process(delta: float) -> void:
	_t += delta
	life -= delta
	if life <= 0.0:
		_pop()
		return
	if slides:
		position.x += speed.x * delta
		var cx := int(floor((position.x + signf(speed.x) * 18.0) / T))
		var cy := int(floor((position.y - 8.0) / T))
		if level.is_solid(cx, cy) or not level.is_floor(cx, cy + 1):
			_pop()
			return
		_sprite.scale = Vector2(0.5, 0.5) * (1.0 + sin(_t * 18.0) * 0.12)
		_sprite.modulate.a = clampf(life * 2.0, 0.0, 1.0)
	else:
		speed.y = minf(speed.y + gravity * delta, 700.0)
		position += speed * delta
		_sprite.rotation += 6.0 * delta
		if level.is_solid(int(floor(position.x / T)), int(floor(position.y / T))) or position.y > level.height_px + 80.0:
			_pop()
			return
	var p := level.player
	if p and p.control:
		var r := p.get_rect()
		var hit_at := position + (Vector2(0, -22.0) if slides else Vector2.ZERO)
		var nearest := Vector2(clampf(hit_at.x, r.position.x, r.end.x), clampf(hit_at.y, r.position.y, r.end.y))
		if nearest.distance_to(hit_at) < radius:
			if p.hurt(hit_at) and not slides:
				_pop()


func _pop() -> void:
	Fx.burst(level.fx_layer, position, "fx/puff.svg", 4, Color(1, 1, 1, 0.85), 80.0, 0.3, 0.3, -20.0)
	queue_free()
