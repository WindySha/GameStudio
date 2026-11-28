class_name Player
extends CharacterBody2D
## The panda. Left, right and jump (press again in the air for a second jump),
## plus what the power-ups add:
##   BIG    grown: one free hit, and its head breaks bricks
##   SHOOT  big, and the fire button throws bouncing rice balls
##   GLIDE  big, and holding jump while falling floats down under a leaf
##   ROCKET big, and rocket boots give two more jumps in the air
##   ICE    big, and the fire button throws snowballs that freeze creatures
##          into ice blocks you can stand on
## Two short boosts sit on top of that: rainbow candy (nothing can hurt you and
## creatures you bump into are knocked out) and the star magnet.
## It also swims (jump = one stroke), rides updrafts, slides on ice and can fly
## around in a stolen cloud. Coyote time and jump buffering keep it fair.

signal hearts_changed(hearts: int)
signal power_changed(power: int)
signal died

enum Power { NONE, BIG, SHOOT, GLIDE, ROCKET, ICE }

const MAX_HEARTS := 3
const RUN_SPEED := 300.0
const ACCEL_GROUND := 2600.0
const ACCEL_AIR := 2000.0
const FRICTION_GROUND := 3000.0
const FRICTION_AIR := 1300.0
const GRAVITY_UP := 1700.0
const GRAVITY_DOWN := 2000.0
const MAX_FALL := 900.0
const JUMP_VELOCITY := -760.0
const DOUBLE_JUMP_VELOCITY := -660.0
const JUMP_CUT := 0.45
const COYOTE_TIME := 0.12
const JUMP_BUFFER := 0.15
const STOMP_BOUNCE := -540.0
const STOMP_BOUNCE_HELD := -790.0
const SPRING_BOUNCE := -1160.0
const HURT_INVINCIBLE := 1.4
const HALF_WIDTH := 19.0
const HEIGHT := 62.0
const BIG_SCALE := 1.28
const GLIDE_FALL := 115.0
const SWIM_SPEED := 215.0
const SWIM_GRAVITY := 560.0
const SWIM_SINK := 170.0
const SWIM_STROKE := -345.0
## Jumping right at the surface leaps out of the water.
const SWIM_LEAP := -700.0
const SURFACE_DEPTH := 46.0
const FLY_SPEED := 330.0
const FLY_UP := 290.0
const FLY_SINK := 105.0
const FLY_TIME := 9.0
const FIRE_COOLDOWN := 0.3
const MAX_BULLETS := 2
## Rocket boots: jumps in the air (the normal double jump included).
const ROCKET_AIR_JUMPS := 3
const ROCKET_VELOCITY := -700.0
const CANDY_TIME := 9.0
const MAGNET_TIME := 15.0
## On ice: how quickly the panda speeds up and slows down.
const ICE_ACCEL := 900.0
const ICE_FRICTION := 380.0
## Updrafts push up this hard (gravity is 1700-2000) up to this speed.
const WIND_LIFT := 3600.0
const WIND_MAX_UP := -560.0

var level: Level
var rig: PandaRig
var facing := 1
var hearts := MAX_HEARTS
var power: Power = Power.NONE
## False while cut-scenes (winning, dying) drive the panda.
var control := true
var invincible := 0.0
var air_jumps := 1
## Seconds of cloud flight left (0 = on foot).
var riding := 0.0
var swimming := false
var gliding := false
## Feet height at the start of the current physics tick (used for stomp checks).
var prev_feet_y := 0.0
## Set by the auto-play bot: {"x", "jump", "hold", "fire", "down"}. Null = real input.
var bot_input: Variant = null
## Seconds of rainbow candy / star magnet left.
var candy := 0.0
var magnet := 0.0
## Flying stages: the cloud never runs out, and a hit costs a heart instead.
var endless_cloud := false

var _coyote := 0.0
var _buffer := 0.0
var _can_cut := false
var _rel_vx := 0.0
var _carry_vx := 0.0
var _platform_vx := 0.0
var _was_on_floor := true
var _stun := 0.0
var _step_dust := 0.0
var _fire_cd := 0.0
var _bubble := 0.0
var _size := 1.0
var _size_tween: Tween
var _leaf: Sprite2D
var _cloud_back: Sprite2D
var _cloud_front: Sprite2D
var _flames: Array[Sprite2D] = []
var _flame_t := 0.0
var _hue := 0.0


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 10.0
	platform_on_leave = CharacterBody2D.PLATFORM_ON_LEAVE_DO_NOTHING
	z_index = 5
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(HALF_WIDTH * 2.0, HEIGHT)
	shape.shape = box
	shape.position = Vector2(0, -HEIGHT * 0.5)
	add_child(shape)
	_cloud_back = Fx.sprite("enemies/cloud_ride.svg")
	_cloud_back.position = Vector2(0, -14)
	_cloud_back.visible = false
	add_child(_cloud_back)
	rig = PandaRig.new()
	add_child(rig)
	_cloud_front = Fx.sprite("enemies/cloud_ride_front.svg")
	_cloud_front.position = Vector2(0, -14)
	_cloud_front.visible = false
	add_child(_cloud_front)
	_leaf = Fx.sprite("items/leaf_glide.svg")
	_leaf.visible = false
	add_child(_leaf)
	for side: int in [-1, 1]:
		var flame := Fx.sprite("fx/flame.svg")
		flame.position = Vector2(side * 9.0, 14.0)
		flame.visible = false
		flame.z_index = -1
		add_child(flame)
		_flames.append(flame)
	prev_feet_y = global_position.y


func get_rect() -> Rect2:
	return Rect2(global_position.x - HALF_WIDTH, global_position.y - HEIGHT, HALF_WIDTH * 2.0, HEIGHT)


func center() -> Vector2:
	return global_position + Vector2(0, -HEIGHT * 0.5)


func can_shoot() -> bool:
	return power == Power.SHOOT or power == Power.ICE or riding > 0.0


func max_air_jumps() -> int:
	return ROCKET_AIR_JUMPS if power == Power.ROCKET else 1


## Nothing can hurt the panda right now (rainbow candy, or the robot is driving).
func is_protected() -> bool:
	return candy > 0.0 or (level != null and level.robot_mode)


func _physics_process(delta: float) -> void:
	prev_feet_y = global_position.y
	if invincible > 0.0:
		invincible -= delta
		rig.modulate.a = 0.35 if (invincible > 0.0 and fmod(invincible, 0.16) < 0.08) else 1.0
	_update_boosts(delta)
	if not control:
		gliding = false
		_leaf.visible = false
		return
	_stun -= delta
	_fire_cd -= delta

	var input_x := 0.0
	var jump_pressed := false
	var jump_held := false
	var fire := false
	var down := false
	if _stun <= 0.0:
		if bot_input != null:
			input_x = bot_input.x
			jump_pressed = bot_input.jump
			jump_held = bot_input.hold
			fire = bot_input.get("fire", false)
			down = bot_input.get("down", false)
			bot_input.jump = false
			bot_input.fire = false
		else:
			input_x = Input.get_axis("move_left", "move_right")
			jump_pressed = Input.is_action_just_pressed("jump")
			jump_held = Input.is_action_pressed("jump")
			fire = Input.is_action_just_pressed("fire")
			down = Input.is_action_pressed("move_down")
	if absf(input_x) < 0.3:
		input_x = 0.0
	if input_x != 0.0:
		facing = 1 if input_x > 0.0 else -1
	if fire and can_shoot() and _fire_cd <= 0.0 and level and level.bullets < MAX_BULLETS:
		_shoot()

	if riding > 0.0:
		_fly(delta, input_x, jump_held, down)
		return

	var was_swimming := swimming
	swimming = level != null and level.in_water(center())
	if swimming != was_swimming:
		_splash(swimming)
	var on_floor := is_on_floor()
	if on_floor:
		_coyote = COYOTE_TIME
		air_jumps = max_air_jumps()
		_carry_vx = 0.0
		_platform_vx = get_platform_velocity().x
	else:
		_coyote -= delta
		if _was_on_floor:
			# Keep the speed of the moving platform we just left, so a jump straight up lands back on it.
			_carry_vx = _platform_vx
	_buffer = JUMP_BUFFER if jump_pressed else _buffer - delta
	if Game.debug.has("no-double"):
		air_jumps = 0                     # test switch: prove levels need single jumps only

	# Horizontal movement, relative to whatever platform carried us.
	var target := input_x * (SWIM_SPEED if swimming else RUN_SPEED) * (1.15 if candy > 0.0 else 1.0)
	var rate: float
	var icy := on_floor and level != null and level.icy
	if swimming:
		rate = 1300.0
	elif target != 0.0:
		rate = (ICE_ACCEL if icy else ACCEL_GROUND) if on_floor else ACCEL_AIR
	else:
		rate = (ICE_FRICTION if icy else FRICTION_GROUND) if on_floor else FRICTION_AIR
	_rel_vx = move_toward(_rel_vx, target, rate * delta)

	gliding = false
	if swimming:
		# Floaty: sink slowly, every press of jump is a stroke upwards.
		velocity.y = minf(velocity.y + SWIM_GRAVITY * delta, SWIM_SINK)
		air_jumps = 1
		_coyote = 0.0
		_can_cut = false
		_carry_vx = 0.0
		if _buffer > 0.0:
			_buffer = 0.0
			var depth := center().y - level.liquid_y
			velocity.y = SWIM_LEAP if (depth < SURFACE_DEPTH and not level.has_ceiling) else SWIM_STROKE
			rig.squash(Vector2(0.86, 1.16))
			Audio.play_sfx("jump2", -9.0, 0.7, 0.05)
			Fx.burst(level.fx_layer, center(), "fx/bubble.svg", 3, Color(1, 1, 1, 0.8), 60.0, 0.6, 0.4, -120.0)
		_bubble -= delta
		if _bubble <= 0.0:
			_bubble = randf_range(0.5, 1.1)
			Fx.burst(level.fx_layer, center() + Vector2(facing * 12.0, -18.0), "fx/bubble.svg", 1, Color(1, 1, 1, 0.75), 30.0, 0.9, 0.3, -160.0, 20.0)
	else:
		# Gravity and jumping.
		if not on_floor:
			var g := GRAVITY_UP if velocity.y < 0.0 else GRAVITY_DOWN
			velocity.y = minf(velocity.y + g * delta, MAX_FALL)
		if _buffer > 0.0:
			if _coyote > 0.0:
				_jump(JUMP_VELOCITY, false)
			elif air_jumps > 0:
				air_jumps -= 1
				if power == Power.ROCKET and air_jumps < ROCKET_AIR_JUMPS - 1:
					_rocket_jump()
				else:
					_jump(DOUBLE_JUMP_VELOCITY, true)
		if _can_cut:
			if velocity.y >= 0.0:
				_can_cut = false
			elif not jump_held:
				velocity.y *= JUMP_CUT
				_can_cut = false
		if power == Power.GLIDE and not on_floor and velocity.y > 0.0 and jump_held:
			gliding = true
			velocity.y = minf(velocity.y, GLIDE_FALL)
		# Updrafts lift the panda (and keep the second jump ready for when it leaves them).
		if level and level.wind_at(global_position + Vector2(0, -HEIGHT * 0.5)):
			velocity.y = maxf(velocity.y - WIND_LIFT * delta, WIND_MAX_UP)
			air_jumps = max_air_jumps()
			_can_cut = false
			if fmod(Time.get_ticks_msec() * 0.001, 0.25) < delta:
				Fx.burst(level.fx_layer, global_position + Vector2(randf_range(-20, 20), 10), "fx/wind.svg", 1,
						Color(1, 1, 1, 0.7), 60.0, 0.5, 0.35, -400.0, 10.0)

	var fall_speed := velocity.y
	velocity.x = _rel_vx + _carry_vx
	move_and_slide()
	if is_on_wall():
		_rel_vx = velocity.x - _carry_vx
	if fall_speed < -60.0 and is_on_ceiling() and level:
		level.head_bump(self)
	_keep_inside()

	var now_on_floor := is_on_floor()
	if now_on_floor and not _was_on_floor and fall_speed > 260.0:
		rig.squash(Vector2(1.22, 0.8))
		if level:
			Fx.dust(level.fx_layer, global_position, level.dust_color)
	_was_on_floor = now_on_floor
	_leaf.visible = gliding
	if gliding:
		_leaf.position = Vector2(0, -(HEIGHT + 34.0) * _size)
		_leaf.rotation = sin(Time.get_ticks_msec() * 0.006) * 0.08
	_update_pose(now_on_floor, delta)


func _keep_inside() -> void:
	var max_x := level.width_px - HALF_WIDTH if level else 1.0e9
	if global_position.x < HALF_WIDTH or global_position.x > max_x:
		global_position.x = clampf(global_position.x, HALF_WIDTH, max_x)
		_rel_vx = 0.0
	if global_position.y < HEIGHT + 4.0 and (riding > 0.0 or swimming):
		global_position.y = HEIGHT + 4.0
		velocity.y = maxf(velocity.y, 0.0)


func _update_pose(on_floor: bool, delta: float) -> void:
	rig.facing = float(facing)
	if _stun > 0.0:
		rig.set_pose(PandaRig.Pose.HURT)
	elif not on_floor:
		rig.set_pose(PandaRig.Pose.JUMP if velocity.y < 0.0 else PandaRig.Pose.FALL)
	elif absf(_rel_vx) > 25.0:
		rig.set_pose(PandaRig.Pose.RUN)
		rig.speed_ratio = clampf(absf(_rel_vx) / RUN_SPEED, 0.0, 1.0)
		_step_dust -= delta
		if _step_dust <= 0.0 and level and not swimming:
			_step_dust = 0.24
			Fx.burst(level.fx_layer, global_position, "fx/puff.svg", 2, level.dust_color, 40.0, 0.28, 0.2, -30.0, 40.0)
	else:
		rig.set_pose(PandaRig.Pose.IDLE)


## A jump fired by the rocket boots: a strong push and a burst of flame.
func _rocket_jump() -> void:
	velocity.y = ROCKET_VELOCITY
	_buffer = 0.0
	_coyote = 0.0
	_can_cut = true
	_flame_t = 0.45
	rig.squash(Vector2(0.78, 1.25))
	Audio.play_sfx("rocket", -4.0, 1.0, 0.06)
	if level:
		Fx.burst(level.fx_layer, global_position, "fx/puff.svg", 6, Color(1.0, 0.75, 0.4, 0.9), 160.0, 0.35, 0.4, 300.0, 40.0, Vector2.DOWN)


## Ticks the rainbow candy and magnet timers and the rocket flames.
func _update_boosts(delta: float) -> void:
	if candy > 0.0:
		candy -= delta
		_hue = fmod(_hue + delta * 2.2, 1.0)
		var tint := Color.from_hsv(_hue, 0.45, 1.0)
		if candy < 2.0 and fmod(candy, 0.3) < 0.15:
			tint = Color.WHITE                       # about to wear off
		rig.modulate = Color(tint.r, tint.g, tint.b, rig.modulate.a)
		if candy <= 0.0:
			rig.modulate = Color(1, 1, 1, rig.modulate.a)
			if level and level.hud:
				level.hud.set_boost(Game.KIND_CANDY, 0.0)
		elif level and fmod(candy, 0.12) < delta:
			Fx.burst(level.fx_layer, center() + Vector2(randf_range(-20, 20), randf_range(-24, 24)), "fx/sparkle.svg", 1,
					Color.from_hsv(_hue, 0.6, 1.0), 40.0, 0.4, 0.35, 0.0)
	if magnet > 0.0:
		magnet -= delta
		if magnet <= 0.0 and level and level.hud:
			level.hud.set_boost(Game.KIND_MAGNET, 0.0)
	_flame_t -= delta
	for flame in _flames:
		flame.visible = _flame_t > 0.0 and power == Power.ROCKET
		if flame.visible:
			flame.scale = Vector2(0.5, 0.5 * (0.8 + randf() * 0.4))


func _jump(speed: float, is_double: bool) -> void:
	velocity.y = speed
	_buffer = 0.0
	_coyote = 0.0
	_can_cut = true
	rig.squash(Vector2(0.8, 1.22))
	if is_double:
		Audio.play_sfx("jump2", -4.0, 1.0, 0.04)
		if level:
			Fx.puff(level.fx_layer, global_position, Color(1, 1, 1, 0.85), 7)
	else:
		Audio.play_sfx("jump", -5.0, 1.0, 0.04)
		if level:
			Fx.dust(level.fx_layer, global_position, level.dust_color)


func _splash(entering: bool) -> void:
	if level == null:
		return
	if entering and velocity.y > 150.0:
		velocity.y *= 0.35
	if absf(center().y - level.liquid_y) < 60.0:
		Audio.play_sfx("fall", -10.0, 1.7, 0.1)
		Fx.burst(level.fx_layer, Vector2(global_position.x, level.liquid_y), "fx/dot.svg", 8,
				Color(0.75, 0.92, 1.0, 0.9), 220.0, 0.5, 0.4, 700.0, 50.0)


# ------------------------------------------------------------------ powers --

func set_power(new_power: int, quiet := false) -> void:
	if new_power == power:
		return
	var grew := new_power != Power.NONE
	power = new_power as Power
	if _size_tween:
		_size_tween.kill()
	_size_tween = create_tween()
	_size_tween.tween_method(_set_size, _size, BIG_SCALE if grew else 1.0, 0.35) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if not quiet and level:
		if grew:
			Audio.play_sfx("heart", -1.0, 0.75)
			Fx.sparkle(level.fx_layer, center(), Color(1, 0.95, 0.6), 14)
		else:
			Fx.puff(level.fx_layer, center(), Color(1, 1, 1, 0.9), 8)
	power_changed.emit(power)


func _set_size(s: float) -> void:
	_size = s
	rig.scale = Vector2(s, s)


## Picking up a power-up or boost. A power-up the panda already has is kept for later instead.
func collect_power(kind: int) -> void:
	if kind == Game.KIND_CANDY or kind == Game.KIND_MAGNET:
		start_boost(kind)
		return
	if kind == power or (kind == Power.BIG and power != Power.NONE):
		Game.add_item(kind)
		Audio.play_sfx("star", -3.0, 0.8)
		return
	if power > Power.BIG:
		Game.add_item(power)
	set_power(kind)
	Audio.play_sfx("power", -4.0)


## Rainbow candy or the star magnet.
func start_boost(kind: int) -> void:
	if kind == Game.KIND_CANDY:
		candy = CANDY_TIME
	else:
		magnet = MAGNET_TIME
	Audio.play_sfx("power", -3.0, 1.15)
	if level:
		Fx.sparkle(level.fx_layer, center(), Color(1, 0.95, 0.6), 16)
		if level.hud:
			level.hud.set_boost(kind, CANDY_TIME if kind == Game.KIND_CANDY else MAGNET_TIME)


## Using something from the pocket (the buttons under the hearts).
func use_item(kind: int) -> void:
	if not control:
		return
	if kind == Game.KIND_CANDY or kind == Game.KIND_MAGNET:
		if Game.take_item(kind):
			start_boost(kind)
		return
	if kind == power or (kind == Power.BIG and power != Power.NONE):
		return
	if not Game.take_item(kind):
		return
	if power > Power.BIG:
		Game.add_item(power)
	set_power(kind)


func _shoot() -> void:
	_fire_cd = FIRE_COOLDOWN
	var bullet := Bullet.new()
	var from := center() + Vector2(facing * 22.0, -4.0)
	var speed := Vector2(facing * 540.0 + _rel_vx * 0.3, -110.0)
	if riding > 0.0:
		speed = Vector2(facing * 360.0 + _rel_vx * 0.3, 60.0)
	bullet.setup(level, from, speed, power == Power.ICE and riding <= 0.0)
	level.fx_layer.add_child(bullet)
	Audio.play_sfx("jump2", -7.0, 1.7, 0.08)
	rig.squash(Vector2(1.12, 0.92), 0.16)


# -------------------------------------------------------------- cloud ride --

func mount_cloud(seconds := FLY_TIME) -> void:
	riding = seconds
	swimming = false
	gliding = false
	velocity = Vector2.ZERO
	_carry_vx = 0.0
	_cloud_back.visible = true
	_cloud_front.visible = true
	Audio.play_sfx("spring", -5.0, 1.3)
	if level:
		Fx.puff(level.fx_layer, global_position, Color(1, 1, 1, 0.9), 10)


func dismount(popped := false) -> void:
	if riding <= 0.0 and not _cloud_back.visible:
		return
	riding = 0.0
	air_jumps = max_air_jumps()
	_cloud_back.visible = false
	_cloud_front.visible = false
	_cloud_back.modulate.a = 1.0
	_cloud_front.modulate.a = 1.0
	if popped:
		velocity.y = -320.0
	if level:
		Fx.puff(level.fx_layer, global_position + Vector2(0, -10), Color(1, 1, 1, 0.95), 14)
	Audio.play_sfx("whoosh", -8.0, 1.4)


func _fly(delta: float, input_x: float, jump_held: bool, down: bool) -> void:
	if not endless_cloud:
		riding -= delta
	_rel_vx = move_toward(_rel_vx, input_x * FLY_SPEED, 1800.0 * delta)
	var want := -FLY_UP if jump_held else (FLY_UP if down else FLY_SINK)
	velocity.y = move_toward(velocity.y, want, 1500.0 * delta)
	velocity.x = _rel_vx
	var rise := velocity.y
	move_and_slide()
	if is_on_wall():
		_rel_vx = 0.0
	if rise < -60.0 and is_on_ceiling() and level:
		level.head_bump(self)
	_keep_inside()
	air_jumps = max_air_jumps()
	_was_on_floor = false
	_leaf.visible = false
	var blink := 1.0
	if riding < 2.5 and not endless_cloud:
		blink = 0.4 if fmod(riding, 0.3) < 0.15 else 1.0     # about to vanish
	_cloud_back.modulate.a = blink
	_cloud_front.modulate.a = blink
	rig.facing = float(facing)
	rig.set_pose(PandaRig.Pose.IDLE)
	if riding <= 0.0:
		dismount()


# -------------------------------------------------------------------- hits --

## Bounce off a stomped enemy. Holding jump gives a higher bounce.
func bounce() -> void:
	if riding > 0.0:
		velocity.y = -260.0
		return
	var held := Input.is_action_pressed("jump") if bot_input == null else bool(bot_input.hold)
	velocity.y = STOMP_BOUNCE_HELD if held else STOMP_BOUNCE
	air_jumps = max_air_jumps()
	_can_cut = false
	_coyote = 0.0
	rig.squash(Vector2(0.82, 1.2))


func spring(power_y := SPRING_BOUNCE) -> void:
	velocity.y = power_y
	air_jumps = max_air_jumps()
	_can_cut = false
	_coyote = 0.0
	rig.squash(Vector2(0.75, 1.3), 0.35)


## Something hurt the panda (from the direction `from`). A cloud or a power-up
## absorbs the hit; otherwise it costs a heart. Returns true if it counted.
func hurt(from: Vector2) -> bool:
	if invincible > 0.0 or not control or is_protected():
		return false
	var dir := signf(global_position.x - from.x)
	if dir == 0.0:
		dir = -float(facing)
	if riding > 0.0 and not endless_cloud:
		dismount(true)
		invincible = 1.2
		Audio.play_sfx("hurt", -6.0, 1.4)
		return true
	rig.flash()
	if power != Power.NONE:
		set_power(Power.NONE)
		Audio.play_sfx("hurt", -4.0, 1.35)
		if riding > 0.0:
			invincible = HURT_INVINCIBLE
			return true
	else:
		hearts -= 1
		hearts_changed.emit(hearts)
		Audio.play_sfx("hurt", -2.0)
		if hearts <= 0:
			died.emit()
			return true
	invincible = HURT_INVINCIBLE
	if riding > 0.0:
		return true                            # flying stages: no knock-back off the cloud
	_stun = 0.32
	_rel_vx = dir * 200.0
	_carry_vx = 0.0
	velocity.y = -200.0 if swimming else -430.0
	_can_cut = false
	return true


func heal(amount := 1) -> void:
	hearts = mini(MAX_HEARTS, hearts + amount)
	hearts_changed.emit(hearts)


func refill() -> void:
	hearts = MAX_HEARTS
	hearts_changed.emit(hearts)


## Puts the panda somewhere and clears all motion (respawn).
func teleport(pos: Vector2, invincible_time := 0.0) -> void:
	global_position = pos
	velocity = Vector2.ZERO
	_rel_vx = 0.0
	_carry_vx = 0.0
	_stun = 0.0
	_buffer = 0.0
	_was_on_floor = true
	prev_feet_y = pos.y
	invincible = invincible_time
	if (riding > 0.0 or _cloud_back.visible) and not endless_cloud:
		riding = 0.0
		_cloud_back.visible = false
		_cloud_front.visible = false
	rig.modulate.a = 1.0
	rig.rotation = 0.0
	rig.position = Vector2.ZERO
	rig.set_pose(PandaRig.Pose.IDLE)


func stop_motion() -> void:
	velocity = Vector2.ZERO
	_rel_vx = 0.0
	_carry_vx = 0.0
