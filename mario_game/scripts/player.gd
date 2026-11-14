class_name Player
extends CharacterBody2D
## The panda. Three inputs only: left, right, jump (press again in the air for a
## second jump). Tuned to be forgiving: coyote time, jump buffering, a small
## hit box and plenty of invincibility after getting hurt.

signal hearts_changed(hearts: int)
signal died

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
const HURT_INVINCIBLE := 1.8
const HALF_WIDTH := 19.0
const HEIGHT := 62.0

var level: Level
var rig: PandaRig
var facing := 1
var hearts := MAX_HEARTS
## False while cut-scenes (winning, dying) drive the panda.
var control := true
var invincible := 0.0
var air_jumps := 1
## Feet height at the start of the current physics tick (used for stomp checks).
var prev_feet_y := 0.0
## Set by the auto-play bot: {"x": float, "jump": bool, "hold": bool}. Null = real input.
var bot_input: Variant = null

var _coyote := 0.0
var _buffer := 0.0
var _can_cut := false
var _rel_vx := 0.0
var _carry_vx := 0.0
var _platform_vx := 0.0
var _was_on_floor := true
var _stun := 0.0
var _step_dust := 0.0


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
	rig = PandaRig.new()
	add_child(rig)
	prev_feet_y = global_position.y


func get_rect() -> Rect2:
	return Rect2(global_position.x - HALF_WIDTH, global_position.y - HEIGHT, HALF_WIDTH * 2.0, HEIGHT)


func _physics_process(delta: float) -> void:
	prev_feet_y = global_position.y
	if invincible > 0.0:
		invincible -= delta
		rig.modulate.a = 0.35 if (invincible > 0.0 and fmod(invincible, 0.16) < 0.08) else 1.0
	if not control:
		return
	_stun -= delta

	var input_x := 0.0
	var jump_pressed := false
	var jump_held := false
	if _stun <= 0.0:
		if bot_input != null:
			input_x = bot_input.x
			jump_pressed = bot_input.jump
			jump_held = bot_input.hold
			bot_input.jump = false
		else:
			input_x = Input.get_axis("move_left", "move_right")
			jump_pressed = Input.is_action_just_pressed("jump")
			jump_held = Input.is_action_pressed("jump")
	if absf(input_x) < 0.3:
		input_x = 0.0

	var on_floor := is_on_floor()
	if on_floor:
		_coyote = COYOTE_TIME
		air_jumps = 1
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
	var target := input_x * RUN_SPEED
	var rate: float
	if target != 0.0:
		rate = ACCEL_GROUND if on_floor else ACCEL_AIR
	else:
		rate = FRICTION_GROUND if on_floor else FRICTION_AIR
	_rel_vx = move_toward(_rel_vx, target, rate * delta)
	if input_x != 0.0:
		facing = 1 if input_x > 0.0 else -1

	# Gravity and jumping.
	if not on_floor:
		var g := GRAVITY_UP if velocity.y < 0.0 else GRAVITY_DOWN
		velocity.y = minf(velocity.y + g * delta, MAX_FALL)
	if _buffer > 0.0:
		if _coyote > 0.0:
			_jump(JUMP_VELOCITY, false)
		elif air_jumps > 0:
			air_jumps -= 1
			_jump(DOUBLE_JUMP_VELOCITY, true)
	if _can_cut:
		if velocity.y >= 0.0:
			_can_cut = false
		elif not jump_held:
			velocity.y *= JUMP_CUT
			_can_cut = false

	var fall_speed := velocity.y
	velocity.x = _rel_vx + _carry_vx
	move_and_slide()
	if is_on_wall():
		_rel_vx = velocity.x - _carry_vx

	# Keep inside the level horizontally.
	var max_x := level.width_px - HALF_WIDTH if level else 1.0e9
	if global_position.x < HALF_WIDTH or global_position.x > max_x:
		global_position.x = clampf(global_position.x, HALF_WIDTH, max_x)
		_rel_vx = 0.0

	var now_on_floor := is_on_floor()
	if now_on_floor and not _was_on_floor and fall_speed > 260.0:
		rig.squash(Vector2(1.22, 0.8))
		if level:
			Fx.dust(level.fx_layer, global_position, level.dust_color)
	_was_on_floor = now_on_floor
	_update_pose(now_on_floor, delta)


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
		if _step_dust <= 0.0 and level:
			_step_dust = 0.24
			Fx.burst(level.fx_layer, global_position, "fx/puff.svg", 2, level.dust_color, 40.0, 0.28, 0.2, -30.0, 40.0)
	else:
		rig.set_pose(PandaRig.Pose.IDLE)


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


## Bounce off a stomped enemy. Holding jump gives a higher bounce.
func bounce() -> void:
	var held := Input.is_action_pressed("jump") if bot_input == null else bool(bot_input.hold)
	velocity.y = STOMP_BOUNCE_HELD if held else STOMP_BOUNCE
	air_jumps = 1
	_can_cut = false
	_coyote = 0.0
	rig.squash(Vector2(0.82, 1.2))


func spring(power := SPRING_BOUNCE) -> void:
	velocity.y = power
	air_jumps = 1
	_can_cut = false
	_coyote = 0.0
	rig.squash(Vector2(0.75, 1.3), 0.35)


## Takes one heart away and knocks the panda back from `from`. Returns true if it actually hurt.
func hurt(from: Vector2) -> bool:
	if invincible > 0.0 or not control:
		return false
	hearts -= 1
	hearts_changed.emit(hearts)
	Audio.play_sfx("hurt", -2.0)
	rig.flash()
	if hearts <= 0:
		died.emit()
		return true
	invincible = HURT_INVINCIBLE
	_stun = 0.32
	var dir := signf(global_position.x - from.x)
	if dir == 0.0:
		dir = -float(facing)
	_rel_vx = dir * 200.0
	_carry_vx = 0.0
	velocity.y = -430.0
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
	rig.modulate.a = 1.0
	rig.rotation = 0.0
	rig.position = Vector2.ZERO
	rig.set_pose(PandaRig.Pose.IDLE)


func stop_motion() -> void:
	velocity = Vector2.ZERO
	_rel_vx = 0.0
	_carry_vx = 0.0
