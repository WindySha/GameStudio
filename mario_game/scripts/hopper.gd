class_name Hopper
extends Enemy
## 跳跳蛙: waddles a little, crouches, then springs high into the air. It can be
## stomped like a slime - easiest right after it lands. The node origin is at the feet.

const GRAVITY := 1800.0

var _vy := 0.0
var _floor_y := 0.0
var _air := false
var _wait := 1.5


func setup(p_level: Level, _kind: String, _theme: String) -> void:
	level = p_level
	kind = "hopper"
	z_index = 3
	stompable = true
	half_width = 25.0
	height = 44.0
	speed = 34.0 * speed_scale()
	sprite = Fx.sprite("enemies/hopper.svg", true)
	add_child(sprite)
	_t = randf() * 6.0
	_wait = randf_range(0.6, 1.8)


func _ready() -> void:
	_floor_y = position.y


func _physics_process(delta: float) -> void:
	if dead or not level.is_awake(global_position.x) or _tick_frozen(delta):
		return
	_t += delta
	if _air:
		_vy += GRAVITY * delta
		position.y += _vy * delta
		_walk(delta, speed * 2.2, _floor_y)
		sprite.scale = _base_scale * Vector2(0.9, 1.12)
		if _vy > 0.0 and position.y >= _floor_y:
			position.y = _floor_y
			_air = false
			_wait = randf_range(0.9, 1.9) / speed_scale()
			sprite.scale = _base_scale * Vector2(1.25, 0.78)
	else:
		_wait -= delta
		if _wait < 0.35:
			sprite.scale = sprite.scale.lerp(_base_scale * Vector2(1.18, 0.8), 0.3)      # crouch: about to jump
		else:
			_walk(delta, speed)
			var wobble := sin(_t * 8.0) * 0.05
			sprite.scale = sprite.scale.lerp(_base_scale * Vector2(1.0 + wobble, 1.0 - wobble), 0.3)
		if _wait <= 0.0:
			_air = true
			_vy = -700.0 - randf() * 140.0
			if absf(level.player.global_position.x - global_position.x) < 400.0:
				Audio.play_sfx("spring", -14.0, 1.6, 0.1)
	sprite.flip_h = dir < 0
	_check_player()
