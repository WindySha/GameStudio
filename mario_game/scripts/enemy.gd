class_name Enemy
extends Node2D
## A creature that walks back and forth on the ground. It turns around at walls,
## ledges and spikes, so it never leaves its patch of ground.
##   slime : can be stomped
##   spiky : hurts when stomped - jump over it instead
## The node origin is at the feet.

const T := 64

var level: Level
var kind := "slime"
var dir := -1
var speed := 52.0
var half_width := 24.0
var height := 42.0
var stompable := true
var dead := false
var sprite: Sprite2D
var _t := 0.0
var _base_scale := Vector2(0.5, 0.5)


func setup(p_level: Level, p_kind: String, theme: String) -> void:
	level = p_level
	kind = p_kind
	z_index = 3
	stompable = kind == "slime"
	if kind == "spiky":
		speed = 42.0
		half_width = 26.0
		height = 44.0
	# Creatures get a little quicker from world to world.
	speed *= 1.0 + Game.world_of(Game.current_level) * 0.025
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


func _physics_process(delta: float) -> void:
	if dead or not level.is_awake(global_position.x):
		return
	_t += delta
	var next_x := global_position.x + dir * speed * delta
	var probe_x := next_x + dir * half_width
	var cx := int(floor(probe_x / T))
	var cy := int(floor((global_position.y - 6.0) / T))
	var blocked := level.is_solid(cx, cy) or level.blocks_walkers(cx, cy) \
			or probe_x < 6.0 or probe_x > level.width_px - 6.0
	if blocked or not level.is_floor(cx, cy + 1):
		dir = -dir
	else:
		global_position.x = next_x
	# Wobbly walk.
	var wobble := sin(_t * 9.0) * 0.07
	sprite.scale = _base_scale * Vector2(1.0 + wobble, 1.0 - wobble)
	sprite.flip_h = dir < 0
	_check_player()


## Stomp / hurt logic shared by every kind of enemy.
func _check_player() -> void:
	var p := level.player
	if p == null or not p.control:
		return
	var mine := get_rect()
	if not p.get_rect().intersects(mine):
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


func die() -> void:
	if dead:
		return
	dead = true
	Audio.play_sfx("stomp", -2.0, 1.0, 0.08)
	Fx.puff(level.fx_layer, center())
	Fx.burst(level.fx_layer, center(), "fx/ministar.svg", 5, Color(1, 0.92, 0.45), 240.0, 0.5, 0.45, 520.0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(sprite, "scale", _base_scale * Vector2(1.5, 0.12), 0.12)
	tw.tween_property(sprite, "modulate:a", 0.0, 0.28).set_delay(0.1)
	tw.chain().tween_callback(queue_free)
