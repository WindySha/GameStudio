class_name RobotHelper
extends Node2D
## 小铁, the helper robot that comes out of the robot block. While it is around,
## the bot (scripts/bot.gd) plays for the panda: the robot hovers alongside,
## keeps a shield round the panda, zaps creatures in the way and, when the
## panda gets stuck, picks it up and flies it past the trouble.

const T := 64
const CARRY_SPEED := 440.0
const LOOK := 0.42

var level: Level
var carrying := false
var _body: Node2D
var _prop: Sprite2D
var _shield: Sprite2D
var _t := 0.0
var _path := PackedVector2Array()
var _path_i := 0
var _leaving := false


func setup(p_level: Level, from: Vector2) -> void:
	level = p_level
	position = from
	z_index = 7
	_body = Node2D.new()
	add_child(_body)
	_body.add_child(Fx.sprite("robot/robot.svg", false, LOOK))
	_prop = Fx.sprite("robot/propeller.svg", false, LOOK)
	_prop.position = Vector2(0, -80.0 * LOOK)
	_body.add_child(_prop)
	_shield = Fx.sprite("fx/shield.svg", false, 0.5)
	_shield.z_index = 6
	_shield.modulate = Color(1, 1, 1, 0.0)
	level.add_object(_shield)
	scale = Vector2(0.2, 0.2)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position:y", from.y - 60.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_shield, "modulate:a", 0.85, 0.6)
	Fx.sparkle(level.fx_layer, from, Color(0.6, 0.95, 1.0), 18)


func _process(delta: float) -> void:
	_t += delta
	_prop.scale.x = LOOK * cos(_t * 30.0)
	var p := level.player
	_shield.global_position = p.center()
	_shield.scale = Vector2.ONE * 0.5 * (1.0 + sin(_t * 5.0) * 0.04) * (1.15 if p.power != Player.Power.NONE else 1.0)
	_shield.rotation = sin(_t * 1.3) * 0.2
	if carrying or _leaving:
		return
	var want := p.center() + Vector2(-p.facing * 62.0, -84.0 + sin(_t * 3.0) * 8.0)
	position = position.lerp(want, 1.0 - exp(-6.0 * delta))
	_body.scale.x = 1.0 if p.facing > 0 else -1.0
	_body.rotation = clampf((want.x - position.x) * 0.002, -0.25, 0.25)


func _physics_process(delta: float) -> void:
	if not carrying:
		return
	var p := level.player
	if level.state != "play" or _path_i >= _path.size():
		_drop()
		return
	var target := _path[_path_i]
	p.global_position = p.global_position.move_toward(target, CARRY_SPEED * delta)
	p.facing = 1 if target.x >= p.global_position.x - 1.0 else -1
	if p.global_position.distance_to(target) < 0.5:
		_path_i += 1
	position = p.global_position + Vector2(0, -Player.HEIGHT - 40.0)
	_body.rotation = sin(_t * 8.0) * 0.08


## Fires a little laser at a creature: knocks it out (a boss loses one health).
func zap(target: Enemy) -> void:
	if not is_instance_valid(target) or target.dead:
		return
	var from := global_position + Vector2(0, 12)
	var to := target.center()
	var beam := Fx.sprite("fx/beam.svg", false, 1.0)
	beam.centered = false
	beam.offset = Vector2(0, -beam.texture.get_height() * 0.5)
	beam.position = from
	beam.rotation = (to - from).angle()
	beam.scale = Vector2(from.distance_to(to) / beam.texture.get_width(), 0.6)
	beam.z_index = 8
	level.add_object(beam)
	var tw := beam.create_tween()
	tw.tween_property(beam, "modulate:a", 0.0, 0.25)
	tw.tween_callback(beam.queue_free)
	Audio.play_sfx("zap", -5.0, 1.0, 0.05)
	Fx.sparkle(level.fx_layer, to, Color(0.6, 0.95, 1.0), 8)
	if target is Boss:
		target.hit_by_bullet()
	else:
		target.die()


## Lifts the panda and flies it along `path` (feet positions), then puts it down.
func carry(path: PackedVector2Array) -> void:
	if path.is_empty() or carrying:
		return
	var p := level.player
	_path = path
	_path_i = 0
	carrying = true
	p.control = false
	p.stop_motion()
	p.rig.set_pose(PandaRig.Pose.FALL)
	Audio.play_sfx("robot", -5.0)


func _drop() -> void:
	carrying = false
	var p := level.player
	p.stop_motion()
	if level.state == "play":
		p.control = true
		p.teleport(p.global_position, maxf(p.invincible, 0.5))


## The job is done (or the player wants to play again): fly away.
func leave() -> void:
	if carrying:
		_drop()
	_leaving = true
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "position", position + Vector2(260, -420), 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(_shield, "modulate:a", 0.0, 0.4)
	tw.chain().tween_callback(func() -> void:
		_shield.queue_free()
		queue_free())
