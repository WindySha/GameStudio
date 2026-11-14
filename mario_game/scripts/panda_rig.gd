class_name PandaRig
extends Node2D
## The hero's visuals: a little puppet built from sprites and animated entirely
## by code (no sprite sheets). The node origin is at the feet.

enum Pose { IDLE, RUN, JUMP, FALL, HURT, CHEER, SAD }

const DIR := "res://assets/sprites/player/"
const RIG_SCALE := 0.44

var pose: Pose = Pose.IDLE
## 1 = facing right, -1 = facing left.
var facing := 1.0
## 0..1, how fast the legs cycle while running.
var speed_ratio := 1.0

var _root: Node2D
var _tail: Sprite2D
var _leg_b: Sprite2D
var _leg_f: Sprite2D
var _body: Sprite2D
var _arm_b: Sprite2D
var _arm_f: Sprite2D
var _head: Node2D
var _eyes: Sprite2D
var _scarf: Sprite2D
var _eye_tex := {}

var _t := 0.0
var _phase := 0.0
var _face := 1.0
var _blink_in := 2.0
var _blink_left := 0.0
var _squash := Vector2.ONE
var _squash_tween: Tween
var _flash_tween: Tween


func _ready() -> void:
	_root = Node2D.new()
	add_child(_root)
	_tail = _part("scarf_tail", Vector2(-44, -66))
	_leg_b = _part("leg", Vector2(-17, -32))
	_leg_f = _part("leg", Vector2(17, -32))
	_body = _part("body", Vector2(0, -52))
	_head = Node2D.new()
	_head.position = Vector2(4, -114)
	_root.add_child(_head)
	var head_sprite := Sprite2D.new()
	head_sprite.texture = load(DIR + "head.svg")
	_head.add_child(head_sprite)
	for eye_name: String in ["open", "blink", "happy", "hurt"]:
		_eye_tex[eye_name] = load(DIR + "eyes_%s.svg" % eye_name)
	_eyes = Sprite2D.new()
	_eyes.texture = _eye_tex.open
	_head.add_child(_eyes)
	_scarf = _part("scarf", Vector2(2, -66))
	_arm_b = _part("arm", Vector2(-34, -62))
	_arm_f = _part("arm", Vector2(34, -62))
	_t = randf() * 10.0
	_apply_scale()


func _part(part_name: String, pos: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = load(DIR + part_name + ".svg")
	sprite.position = pos
	_root.add_child(sprite)
	return sprite


func set_pose(new_pose: Pose) -> void:
	pose = new_pose


## Quick squash-and-stretch that springs back to normal (e.g. on jump / landing).
func squash(amount: Vector2, time := 0.28) -> void:
	if _squash_tween:
		_squash_tween.kill()
	_squash = amount
	_squash_tween = create_tween()
	_squash_tween.tween_property(self, "_squash", Vector2.ONE, time) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Brief red flash when hurt.
func flash() -> void:
	if _flash_tween:
		_flash_tween.kill()
	_root.modulate = Color(1.0, 0.45, 0.45)
	_flash_tween = create_tween()
	_flash_tween.tween_property(_root, "modulate", Color.WHITE, 0.35)


func _apply_scale() -> void:
	_root.scale = Vector2(RIG_SCALE * _face * _squash.x, RIG_SCALE * _squash.y)


func _process(delta: float) -> void:
	_t += delta
	_face = move_toward(_face, facing, delta * 14.0)
	_apply_scale()

	var leg_f := 0.0
	var leg_b := 0.0
	var arm_f := 0.0
	var arm_b := 0.0
	var tail := -1.0
	var body_y := 0.0
	var head_y := 0.0
	var head_rot := 0.0
	var lean := 0.0
	var eyes := "open"

	match pose:
		Pose.IDLE:
			var breath := sin(_t * 2.6)
			head_y = breath * 1.8
			body_y = breath * 0.6
			arm_f = -0.14 + breath * 0.05
			arm_b = 0.14 - breath * 0.05
			tail = -1.05 + sin(_t * 2.1) * 0.08
		Pose.RUN:
			_phase += delta * (9.0 + 8.0 * speed_ratio)
			var swing := sin(_phase)
			leg_f = swing * 0.9
			leg_b = -swing * 0.9
			arm_f = -swing * 1.0
			arm_b = swing * 1.0
			body_y = -absf(cos(_phase)) * 6.0
			head_y = body_y * 0.5
			head_rot = 0.05
			lean = 0.1
			tail = 0.12 + sin(_t * 15.0) * 0.2
		Pose.JUMP:
			leg_f = -0.55
			leg_b = 0.4
			arm_f = -2.5
			arm_b = 2.5
			head_rot = -0.07
			tail = -1.15
		Pose.FALL:
			leg_f = 0.45
			leg_b = -0.5
			arm_f = -2.1 + sin(_t * 20.0) * 0.18
			arm_b = 2.1 - sin(_t * 20.0) * 0.18
			head_rot = 0.05
			tail = 0.95 + sin(_t * 17.0) * 0.2
		Pose.HURT:
			leg_f = -0.5
			leg_b = 0.5
			arm_f = -1.6
			arm_b = 1.6
			head_rot = -0.2
			tail = 0.5
			eyes = "hurt"
		Pose.CHEER:
			var hop := absf(sin(_t * 7.0))
			body_y = -hop * 16.0
			head_y = -hop * 4.0
			arm_f = -2.6 + sin(_t * 14.0) * 0.3
			arm_b = 2.6 - sin(_t * 14.0) * 0.3
			leg_f = -0.25 * hop
			leg_b = 0.25 * hop
			tail = -0.4 + sin(_t * 12.0) * 0.3
			eyes = "happy"
		Pose.SAD:
			head_y = 8.0
			head_rot = 0.16
			arm_f = -0.05
			arm_b = 0.05
			tail = -1.25
			eyes = "blink"

	# Blink now and then while the eyes are open.
	if eyes == "open":
		_blink_in -= delta
		if _blink_in <= 0.0:
			_blink_in = randf_range(1.8, 4.2)
			_blink_left = 0.13
		if _blink_left > 0.0:
			_blink_left -= delta
			eyes = "blink"
	_eyes.texture = _eye_tex[eyes]

	var k := 1.0 - exp(-20.0 * delta)
	_leg_f.rotation = lerp_angle(_leg_f.rotation, leg_f, k)
	_leg_b.rotation = lerp_angle(_leg_b.rotation, leg_b, k)
	_arm_f.rotation = lerp_angle(_arm_f.rotation, arm_f, k)
	_arm_b.rotation = lerp_angle(_arm_b.rotation, arm_b, k)
	_tail.rotation = lerp_angle(_tail.rotation, tail, 1.0 - exp(-10.0 * delta))
	_head.rotation = lerp_angle(_head.rotation, head_rot, k)
	_root.rotation = lerp_angle(_root.rotation, lean * _face, k)
	_root.position.y = lerpf(_root.position.y, body_y * RIG_SCALE, k)
	_head.position.y = lerpf(_head.position.y, -114.0 + head_y, k)
