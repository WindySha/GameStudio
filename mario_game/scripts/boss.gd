class_name Boss
extends Enemy
## The Jelly King guards the balloon in the very last level. It hops towards the
## panda; bounce on its head three times to send it packing.

const HOP_SPEED := 150.0
const HOP_POWER := -640.0
const BOSS_GRAVITY := 1500.0

var hp := 3
var _vy := 0.0
var _vx := 0.0
var _floor_y := 0.0
var _wait := 1.6
var _shield := 0.0
var _airborne := false
var _min_x := 0.0
var _max_x := 0.0


func setup_boss(p_level: Level) -> void:
	level = p_level
	kind = "boss"
	z_index = 3
	half_width = 74.0
	height = 112.0
	stompable = true
	sprite = Fx.sprite("enemies/boss.svg", true)
	add_child(sprite)


func _ready() -> void:
	_floor_y = position.y
	# The arena is the stretch of flat ground around the starting spot.
	var cx := int(floor(position.x / T))
	var cy := int(floor((position.y + 6.0) / T))
	var left := cx
	var right := cx
	while level.is_solid(left - 1, cy) and not level.is_solid(left - 1, cy - 1):
		left -= 1
	while level.is_solid(right + 1, cy) and not level.is_solid(right + 1, cy - 1):
		right += 1
	_min_x = left * T + half_width
	_max_x = (right + 1) * T - half_width


func _physics_process(delta: float) -> void:
	if dead or not level.is_awake(global_position.x):
		return
	_t += delta
	if _shield > 0.0:
		_shield -= delta
		sprite.modulate.a = 0.45 if fmod(_shield, 0.2) < 0.1 else 1.0
		if _shield <= 0.0:
			sprite.modulate.a = 1.0
	if _airborne:
		_vy += BOSS_GRAVITY * delta
		position.y += _vy * delta
		position.x = clampf(position.x + _vx * delta, _min_x, _max_x)
		sprite.scale = _base_scale * Vector2(0.92, 1.1)
		if position.y >= _floor_y:
			position.y = _floor_y
			_airborne = false
			_wait = 0.55 + hp * 0.3
			sprite.scale = _base_scale * Vector2(1.25, 0.75)
			create_tween().tween_property(sprite, "scale", _base_scale, 0.3) \
					.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			Fx.dust(level.fx_layer, global_position + Vector2(-50, 0), level.dust_color)
			Fx.dust(level.fx_layer, global_position + Vector2(50, 0), level.dust_color)
	else:
		_wait -= delta
		var breathe := sin(_t * 5.0) * 0.03
		if _wait < 0.3:
			breathe = -0.14      # crouch just before hopping, so the hop never comes as a surprise
		sprite.scale = sprite.scale.lerp(_base_scale * Vector2(1.0 - breathe, 1.0 + breathe), 0.3)
		var p := level.player
		if p:
			sprite.flip_h = p.global_position.x < global_position.x
		if _wait <= 0.0 and p:
			_airborne = true
			_vy = HOP_POWER
			_vx = HOP_SPEED * signf(p.global_position.x - global_position.x)
	if _shield <= 0.0:
		_check_player()


func _stomped(p: Player) -> void:
	p.bounce()
	p.velocity.y = minf(p.velocity.y, -760.0)
	hp -= 1
	Audio.play_sfx("stomp", 0.0, 0.8)
	Fx.puff(level.fx_layer, center() + Vector2(0, -50))
	Fx.burst(level.fx_layer, center(), "fx/ministar.svg", 8, Color(1, 0.92, 0.45), 300.0, 0.6, 0.5, 520.0)
	if hp <= 0:
		_defeated()
		return
	_shield = 1.3
	_base_scale *= 0.88
	half_width *= 0.9
	height *= 0.9


func _defeated() -> void:
	dead = true
	for i in 4:
		Fx.puff(level.fx_layer, center() + Vector2(randf_range(-60, 60), randf_range(-50, 50)), Color(1, 0.8, 0.9, 0.9), 10)
	Fx.sparkle(level.fx_layer, center(), Color(1, 0.95, 0.5), 30)
	Audio.play_sfx("checkpoint")
	var tw := create_tween().set_parallel(true)
	tw.tween_property(sprite, "scale", Vector2.ZERO, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_property(sprite, "rotation", TAU, 0.5)
	tw.chain().tween_callback(queue_free)
	level.boss_defeated()
