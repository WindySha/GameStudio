class_name Enemy
extends Node2D
## A creature that walks back and forth on the ground. It turns around at walls,
## ledges and spikes, so it never leaves its patch of ground.
##   slime : can be stomped
##   spiky : hurts when stomped - jump over it instead
## The node origin is at the feet.
## Every creature can be frozen by a snowball: it turns into a block of ice the
## panda can stand on, and thaws again after a few seconds.

const T := 64
const FREEZE_TIME := 5.0

var level: Level
var kind := "slime"
var dir := -1
var speed := 52.0
var half_width := 24.0
var height := 42.0
var stompable := true
var dead := false
var sprite: Sprite2D
## Seconds left as a block of ice.
var frozen := 0.0
var _t := 0.0
var _base_scale := Vector2(0.5, 0.5)
var _ice: Sprite2D
var _ice_body: StaticBody2D
var _ice_shape: CollisionShape2D


func setup(p_level: Level, p_kind: String, theme: String) -> void:
	level = p_level
	kind = p_kind
	z_index = 3
	stompable = kind == "slime"
	if kind == "spiky":
		speed = 42.0
		half_width = 26.0
		height = 44.0
	# Creatures get quicker from world to world.
	speed *= speed_scale()
	sprite = Sprite2D.new()
	sprite.texture = Fx.themed("enemies/" + kind + "_%s.svg", theme)
	sprite.scale = _base_scale
	sprite.centered = false
	sprite.offset = Vector2(-sprite.texture.get_width() * 0.5, -sprite.texture.get_height())
	add_child(sprite)
	_t = randf() * 6.0


func get_rect() -> Rect2:
	return Rect2(global_position.x - half_width, global_position.y - height, half_width * 2.0, height)


func center() -> Vector2:
	return global_position + Vector2(0, -height * 0.5)


## How much faster than in world 1 creatures move in the current level.
static func speed_scale() -> float:
	return 1.1 + Game.world_of(Game.current_level) * 0.04 + (Game.current_level % 5) * 0.02


func _physics_process(delta: float) -> void:
	if dead or not level.is_awake(global_position.x) or _tick_frozen(delta):
		return
	_t += delta
	_walk(delta, speed)
	# Wobbly walk.
	var wobble := sin(_t * 9.0) * 0.07
	sprite.scale = _base_scale * Vector2(1.0 + wobble, 1.0 - wobble)
	sprite.flip_h = dir < 0
	_check_player()


## Steps along the ground, turning round at walls, ledges and hazards. `feet_y`
## is the height of the ground walked on (for creatures that are in the air).
## Returns false when it had to turn round instead.
func _walk(delta: float, spd: float, feet_y := INF) -> bool:
	var fy := global_position.y if feet_y == INF else feet_y
	var next_x := global_position.x + dir * spd * delta
	var probe_x := next_x + dir * half_width
	var cx := int(floor(probe_x / T))
	var cy := int(floor((fy - 6.0) / T))
	var blocked := level.is_solid(cx, cy) or level.blocks_walkers(cx, cy) \
			or probe_x < 6.0 or probe_x > level.width_px - 6.0
	if blocked or not level.is_floor(cx, cy + 1):
		dir = -dir
		return false
	global_position.x = next_x
	return true


## Stomp / hurt logic shared by every kind of enemy.
func _check_player() -> void:
	var p := level.player
	if p == null or not p.control:
		return
	var mine := get_rect()
	if not p.get_rect().intersects(mine):
		return
	if p.candy > 0.0 and knocked_by_candy():
		Audio.play_sfx("stomp", -1.0, 1.3)
		return
	var from_above := p.velocity.y > 30.0 and p.prev_feet_y <= mine.position.y + mine.size.y * 0.55
	if from_above and stompable:
		_stomped(p)
	elif from_above:
		# Landed on something prickly: ouch, but still bounce clear of it.
		if not p.hurt(center()) and p.invincible > 0.0:
			p.bounce()
	else:
		p.hurt(center())


func _stomped(p: Player) -> void:
	p.bounce()
	die()


## A rice ball thrown by the panda hit this creature. Returns true if the ball is used up.
func hit_by_bullet() -> bool:
	die()
	return true


## A snowball hit this creature. Returns true if the snowball is used up.
func hit_by_snowball() -> bool:
	freeze()
	return true


## The panda, full of rainbow candy, bumped into this creature. Returns true if it was knocked out.
func knocked_by_candy() -> bool:
	die()
	return true


## Turns the creature into a block of ice that can be stood on.
func freeze(seconds := FREEZE_TIME) -> void:
	if dead:
		return
	var r := get_rect()
	frozen = seconds
	Audio.play_sfx("freeze", -3.0)
	Fx.burst(level.fx_layer, r.get_center(), "fx/snowflake.svg", 8, Color(0.85, 0.95, 1.0), 180.0, 0.5, 0.45, 200.0)
	if _ice == null:
		_ice = Fx.sprite("fx/ice_cube.svg", false, 1.0)
		_ice.z_index = 2
		add_child(_ice)
		_ice_body = StaticBody2D.new()
		_ice_body.collision_layer = 1
		_ice_body.collision_mask = 0
		_ice_shape = CollisionShape2D.new()
		_ice_shape.shape = RectangleShape2D.new()
		_ice_shape.one_way_collision = true
		_ice_shape.one_way_collision_margin = 10.0
		_ice_body.add_child(_ice_shape)
		add_child(_ice_body)
	var size := Vector2(maxf(r.size.x + 16.0, 60.0), maxf(r.size.y + 10.0, 52.0))
	_ice.global_position = r.get_center()
	_ice.scale = size / _ice.texture.get_size()
	_ice.visible = true
	_ice.rotation = 0.0
	(_ice_shape.shape as RectangleShape2D).size = size
	_ice_body.global_position = r.get_center()
	_ice_shape.set_deferred("disabled", false)
	sprite.modulate = Color(0.62, 0.85, 1.0)


## Counts down a freeze. Returns true while the creature is still frozen.
func _tick_frozen(delta: float) -> bool:
	if frozen <= 0.0:
		return false
	frozen -= delta
	if frozen < 1.0:
		_ice.rotation = sin(frozen * 60.0) * 0.04          # cracking: about to thaw
	if frozen <= 0.0:
		_ice.visible = false
		_ice_shape.set_deferred("disabled", true)
		sprite.modulate = Color.WHITE
		Fx.burst(level.fx_layer, get_rect().get_center(), "fx/snowflake.svg", 6, Color(0.85, 0.95, 1.0), 140.0, 0.4, 0.4, 300.0)
		return false
	return true


func die() -> void:
	if dead:
		return
	dead = true
	if _ice:
		_ice.visible = false
		_ice_shape.set_deferred("disabled", true)
	Audio.play_sfx("stomp", -2.0, 1.0, 0.08)
	Fx.puff(level.fx_layer, center())
	Fx.burst(level.fx_layer, center(), "fx/ministar.svg", 5, Color(1, 0.92, 0.45), 240.0, 0.5, 0.45, 520.0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(sprite, "scale", _base_scale * Vector2(1.5, 0.12), 0.12)
	tw.tween_property(sprite, "modulate:a", 0.0, 0.28).set_delay(0.1)
	tw.chain().tween_callback(queue_free)
