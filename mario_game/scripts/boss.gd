class_name Boss
extends Enemy
## The king of a world, waiting in the arena at the end of its fifth level.
## Bounce on its head (or hit it with rice balls) until it gives up.
##
## There are twenty of them, one tier per world, and every tier adds something:
##   1-2   hops towards the panda (tier 2 a little faster)
##   3+    also spits goo balls, and landings send out shock waves
##   5+    calls creatures to help           6+   charges across the arena
##   11+   spits twice as often              more health and less rest every tier
##   20    the final boss: more of everything, and for the last three hits it
##         takes to the air in a storm cloud, raining goo, and only comes down
##         to rest for a moment.
## Each action is announced (a crouch, a swell, a shake) so it can be read.

const BOSS_GRAVITY := 1500.0
const FLY_HEIGHT := 4.4 * 64.0

var tier := 1
var hp := 3
var max_hp := 3
var _plan: Array[String] = []
var _step := 0
var _state := "wait"
var _timer := 1.6
var _vy := 0.0
var _vx := 0.0
var _floor_y := 0.0
var _shield := 0.0
var _min_x := 0.0
var _max_x := 0.0
var _hop_speed := 150.0
var _hop_power := -640.0
var _rest := 1.0
var _shots := 0
var _waves := false
var _minions: Array[Enemy] = []
var _fly_shots := 0
var _cloud: Sprite2D
var _size := 1.0


static func hp_for(p_tier: int) -> int:
	return 12 if p_tier >= 20 else mini(3 + (p_tier - 1) / 3, 9)


func setup_boss(p_level: Level, p_tier := 1) -> void:
	level = p_level
	kind = "boss"
	tier = clampi(p_tier, 1, 20)
	z_index = 3
	stompable = true
	hp = hp_for(tier)
	max_hp = hp
	_size = 1.0 + tier * 0.01 + (0.12 if tier == 20 else 0.0)
	half_width = 74.0 * _size
	height = 112.0 * _size
	_base_scale = Vector2(0.5, 0.5) * _size
	_hop_speed = 160.0 + tier * 8.0
	_hop_power = -650.0 - tier * 6.0
	_rest = maxf(0.35, 0.95 - tier * 0.03)
	_shots = 0 if tier < 3 else (1 if tier < 8 else (2 if tier < 13 else 3))
	_waves = tier >= 3
	_plan = ["hop", "hop"]
	if _shots > 0:
		_plan.append("shoot")
	_plan.append("hop")
	if tier >= 6:
		_plan.append("dash")
	if tier >= 5:
		_plan.append("summon")
	if tier >= 11:
		_plan.append("shoot")
	var art := "enemies/boss_%02d.svg" % tier
	sprite = Fx.sprite(art if ResourceLoader.exists(Fx.SPR + art) else "enemies/boss.svg", true)
	sprite.scale = _base_scale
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


func get_rect() -> Rect2:
	return Rect2(global_position.x - half_width, global_position.y - height, half_width * 2.0, height)


func is_flying() -> bool:
	return _state == "fly" or _state == "rise" or _state == "dive"


func _physics_process(delta: float) -> void:
	if dead or not level.is_awake(global_position.x):
		return
	_t += delta
	if _shield > 0.0:
		_shield -= delta
		sprite.modulate.a = 0.45 if fmod(_shield, 0.2) < 0.1 else 1.0
		if _shield <= 0.0:
			sprite.modulate.a = 1.0
	var p := level.player
	match _state:
		"wait":
			_timer -= delta
			var breathe := sin(_t * 5.0) * 0.03
			if _timer < 0.3:
				breathe = -0.14      # crouch just before acting, so nothing comes as a surprise
			sprite.scale = sprite.scale.lerp(_base_scale * Vector2(1.0 - breathe, 1.0 + breathe), 0.3)
			sprite.flip_h = p.global_position.x < global_position.x
			if _timer <= 0.0 and level.state == "play":
				_next_action(p)
		"hop":
			_vy += BOSS_GRAVITY * delta
			position.y += _vy * delta
			position.x = clampf(position.x + _vx * delta, _min_x, _max_x)
			sprite.scale = _base_scale * Vector2(0.92, 1.1)
			if position.y >= _floor_y:
				_land()
		"shoot":
			_timer -= delta
			var swell := 1.0 + sin(clampf(1.0 - _timer / 0.5, 0.0, 1.0) * PI) * 0.16
			sprite.scale = _base_scale * swell
			if _timer <= 0.0:
				_spit(p)
				_rest_for(_rest + 0.25)
		"dash_warn":
			_timer -= delta
			sprite.position.x = sin(_t * 60.0) * 4.0
			sprite.scale = _base_scale * Vector2(1.12, 0.9)
			if _timer <= 0.0:
				sprite.position.x = 0.0
				_state = "dash"
				_vx = (430.0 + tier * 5.0) * (-1.0 if sprite.flip_h else 1.0)
				Audio.play_sfx("whoosh", -3.0, 0.8)
		"dash":
			position.x += _vx * delta
			sprite.scale = _base_scale * Vector2(1.2, 0.84)
			if fmod(_t, 0.08) < delta:
				Fx.dust(level.fx_layer, global_position, level.dust_color)
			if position.x <= _min_x or position.x >= _max_x:
				position.x = clampf(position.x, _min_x, _max_x)
				_rest_for(_rest + 0.7)       # out of breath: the best moment to jump on it
		"summon":
			_timer -= delta
			sprite.scale = _base_scale * Vector2(1.0 + sin(_t * 30.0) * 0.05, 1.0 - sin(_t * 30.0) * 0.05)
			if _timer <= 0.0:
				_call_minions()
				_rest_for(_rest + 0.2)
		"rise":
			position.y = move_toward(position.y, _floor_y - FLY_HEIGHT, 260.0 * delta)
			if position.y <= _floor_y - FLY_HEIGHT + 1.0:
				_state = "fly"
				_timer = 1.0
				_fly_shots = 4
		"fly":
			position.x = clampf(move_toward(position.x, p.global_position.x, 150.0 * delta), _min_x, _max_x)
			position.y = _floor_y - FLY_HEIGHT + sin(_t * 2.6) * 10.0
			sprite.flip_h = p.global_position.x < global_position.x
			_timer -= delta
			if _timer <= 0.0:
				if _fly_shots > 0:
					_fly_shots -= 1
					_timer = 0.85
					_drop(p)
				else:
					_state = "dive"
		"dive":
			position.y = move_toward(position.y, _floor_y, 420.0 * delta)
			if position.y >= _floor_y:
				_thump()
				_state = "tired"
				_timer = 2.4
		"tired":
			_timer -= delta
			sprite.scale = sprite.scale.lerp(_base_scale * Vector2(1.1, 0.88), 0.2)
			sprite.rotation = sin(_t * 9.0) * 0.05
			if _timer <= 0.0:
				sprite.rotation = 0.0
				_state = "rise"
	if _cloud:
		_cloud.visible = is_flying() or _state == "tired"
	if _shield <= 0.0:
		_check_player()


func _next_action(p: Player) -> void:
	if tier == 20 and hp <= 3:
		_take_off()
		return
	var action := _plan[_step % _plan.size()]
	_step += 1
	match action:
		"hop":
			_state = "hop"
			_vy = _hop_power
			_vx = _hop_speed * signf(p.global_position.x - global_position.x)
		"shoot":
			_state = "shoot"
			_timer = 0.5
		"dash":
			_state = "dash_warn"
			_timer = 0.75
			Audio.play_sfx("crumble", -4.0, 0.7)
		"summon":
			var alive: Array[Enemy] = []
			for m in _minions:
				if is_instance_valid(m) and not m.dead:
					alive.append(m)
			_minions = alive
			if _minions.size() >= 2:
				_next_action(p)
				return
			_state = "summon"
			_timer = 0.6


func _rest_for(seconds: float) -> void:
	_state = "wait"
	_timer = seconds
	_vx = 0.0


func _land() -> void:
	position.y = _floor_y
	_rest_for(_rest * (0.75 + 0.5 * hp / float(max_hp)))
	_thump()
	if _waves:
		for side: int in [-1, 1]:
			var wave := Shot.new()
			wave.setup(level, global_position + Vector2(side * half_width, 0), Vector2(side * (230.0 + tier * 4.0), 0),
					"enemies/wave.svg", 0.0, true)
			level.fx_layer.add_child(wave)


func _thump() -> void:
	sprite.scale = _base_scale * Vector2(1.25, 0.75)
	create_tween().tween_property(sprite, "scale", _base_scale, 0.3) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Fx.dust(level.fx_layer, global_position + Vector2(-50, 0), level.dust_color)
	Fx.dust(level.fx_layer, global_position + Vector2(50, 0), level.dust_color)
	Audio.play_sfx("stomp", -6.0, 0.6)


func _spit(p: Player) -> void:
	var from := global_position + Vector2(0, -height * 0.7)
	var dx := p.global_position.x - from.x
	for i in _shots:
		var shot := Shot.new()
		var reach := clampf(absf(dx) * (0.95 + i * 0.35), 160.0, 620.0)
		shot.setup(level, from, Vector2(signf(dx) * reach, -430.0 - i * 70.0), "enemies/shot_boss.svg", 900.0)
		shot.radius = 18.0
		level.fx_layer.add_child(shot)
	Audio.play_sfx("whoosh", -6.0, 1.5)


func _drop(p: Player) -> void:
	var shot := Shot.new()
	var dx := p.global_position.x - global_position.x
	shot.setup(level, global_position + Vector2(0, -20), Vector2(clampf(dx * 1.2, -300.0, 300.0), 60.0),
			"enemies/shot_boss.svg", 700.0)
	shot.radius = 18.0
	level.fx_layer.add_child(shot)
	Audio.play_sfx("whoosh", -8.0, 1.6)


func _call_minions() -> void:
	for side: int in [-1, 1]:
		if _minions.size() >= 2:
			break
		var x := _min_x + 30.0 if side < 0 else _max_x - 30.0
		if absf(x - level.player.global_position.x) < 150.0:
			continue
		var minion := level.spawn_walker("slime" if tier < 12 or side < 0 else "hopper", Vector2(x, _floor_y))
		_minions.append(minion)
		Fx.puff(level.fx_layer, Vector2(x, _floor_y - 20.0), Color(1, 1, 1, 0.9), 10)
	Audio.play_sfx("spring", -6.0, 0.7)


func _take_off() -> void:
	if _cloud == null:
		_cloud = Fx.sprite("enemies/boss_20_cloud.svg")
		_cloud.position = Vector2(0, -24)
		_cloud.z_index = 1
		add_child(_cloud)
		level.hud.show_banner("它飞起来了！用汤圆打它，或者等它下来！")
	_state = "rise"
	Audio.play_sfx("whoosh", -2.0, 0.6)


func _stomped(p: Player) -> void:
	p.bounce()
	p.velocity.y = minf(p.velocity.y, -760.0)
	_damage()


func hit_by_bullet() -> bool:
	if _shield <= 0.0:
		_damage()
	return true


## Snowballs sting a boss like rice balls do, but cannot freeze it.
func hit_by_snowball() -> bool:
	return hit_by_bullet()


func knocked_by_candy() -> bool:
	return false


func _damage() -> void:
	hp -= 1
	level.hud.set_boss(hp, max_hp)
	Audio.play_sfx("stomp", 0.0, 0.8)
	Fx.puff(level.fx_layer, center() + Vector2(0, -50))
	Fx.burst(level.fx_layer, center(), "fx/ministar.svg", 8, Color(1, 0.92, 0.45), 300.0, 0.6, 0.5, 520.0)
	if hp <= 0:
		_defeated()
		return
	_shield = 1.3
	var shrink := pow(0.7, 1.0 / max_hp)       # every boss ends up at 70 % of its size
	_base_scale *= shrink
	half_width *= shrink
	height *= shrink
	if _state == "dash" or _state == "dash_warn" or _state == "shoot" or _state == "summon":
		sprite.position.x = 0.0
		_rest_for(_rest)


func _defeated() -> void:
	dead = true
	for m in _minions:
		if is_instance_valid(m):
			m.die()
	for i in 4:
		Fx.puff(level.fx_layer, center() + Vector2(randf_range(-60, 60), randf_range(-50, 50)), Color(1, 0.8, 0.9, 0.9), 10)
	Fx.sparkle(level.fx_layer, center(), Color(1, 0.95, 0.5), 30)
	Audio.play_sfx("checkpoint")
	var tw := create_tween().set_parallel(true)
	tw.tween_property(sprite, "scale", Vector2.ZERO, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_property(sprite, "rotation", TAU, 0.5)
	if _cloud:
		tw.tween_property(_cloud, "modulate:a", 0.0, 0.4)
	tw.chain().tween_callback(queue_free)
	level.boss_defeated()
