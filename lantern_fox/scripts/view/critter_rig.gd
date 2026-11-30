extends Node3D
## 刺团: a round, prickly little walker. Grumpy while it patrols; fast asleep inside a
## light bubble while the spirit holds it. Origin: on the ground, in the middle.

const Kit = preload("res://scripts/art/mesh_kit.gd")
const Pal = preload("res://scripts/art/palette.gd")
const Props = preload("res://scripts/view/props.gd")

var heading := 0.0
var walking := true
## 0 = awake, 1 = asleep in its bubble.
var asleep := 0.0
## 1 just before it wakes up (the bubble flickers).
var waking := 0.0

var _body: Node3D
var _feet: Array[Node3D] = []
var _lids: Array[MeshInstance3D] = []
var _eyes: Array[MeshInstance3D] = []
var _bubble: MeshInstance3D
var _bubble_mat: StandardMaterial3D
var _glow: MeshInstance3D
var _t := 0.0
var _shown_heading := 0.0
var _sleep := 0.0


func _ready() -> void:
	_t = randf() * 10.0
	_body = Node3D.new()
	add_child(_body)
	var b := Kit.Builder.new()
	var shell := Color("8d5fa8")
	var dark := Color("5b3d78")
	b.blob(Vector3(0, 0.33, 0), Vector3(0.3, 0.27, 0.3), dark, shell.lightened(0.12), 3, 0.05, 1)
	# Prickles all over the back.
	var spikes := [
		Vector3(0, 1, 0), Vector3(0.6, 0.8, 0), Vector3(-0.6, 0.8, 0), Vector3(0, 0.8, -0.6),
		Vector3(0.5, 0.6, -0.6), Vector3(-0.5, 0.6, -0.6), Vector3(0.9, 0.35, -0.2), Vector3(-0.9, 0.35, -0.2),
		Vector3(0, 0.4, -0.95), Vector3(0.45, 0.9, 0.35), Vector3(-0.45, 0.9, 0.35),
	]
	for s: Vector3 in spikes:
		var n := s.normalized()
		var base := Vector3(0, 0.33, 0) + Vector3(n.x * 0.27, n.y * 0.24, n.z * 0.27)
		var tip := base + n * 0.17
		var side := n.cross(Vector3(0.3, 1, 0.2)).normalized() * 0.06
		var side2 := n.cross(side).normalized() * 0.06
		var col := Color("ffd9a0")
		b.tri(base + side, base - side, tip, side2, dark, dark, col)
		b.tri(base + side, base - side, tip, -side2, dark, dark, col)
		b.tri(base + side2, base - side2, tip, side, dark, dark, col)
		b.tri(base + side2, base - side2, tip, -side, dark, dark, col)
	_body.add_child(Props.mesh_node(b))
	var sphere := SphereMesh.new()
	sphere.radial_segments = 14
	sphere.rings = 7
	var white := Props.lit(Color("fffaf0"))
	var black := Props.solid(Color("2a2230"))
	var lid_mat := Props.solid(Color("7a5296"))
	for side: float in [-1.0, 1.0]:
		var eye := Kit.part(sphere, white, Vector3(0.11 * side, 0.36, 0.24), Vector3(0.13, 0.15, 0.08))
		eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_body.add_child(eye)
		_eyes.append(eye)
		eye.add_child(Kit.part(sphere, black, Vector3(0.05 * side, -0.05, 0.36), Vector3(0.5, 0.5, 0.5)))
		# A slanted lid makes it look cross; it closes fully in the bubble.
		var lid := Kit.part(sphere, lid_mat, Vector3(0.11 * side, 0.4, 0.245), Vector3(0.15, 0.1, 0.09), Vector3(0, 0, -0.45 * side))
		_body.add_child(lid)
		_lids.append(lid)
		var foot := Node3D.new()
		foot.position = Vector3(0.13 * side, 0.06, 0.02)
		add_child(foot)
		foot.add_child(Kit.part(sphere, Props.solid(Color("ff9f5a")), Vector3(0, 0, 0.04), Vector3(0.14, 0.09, 0.2)))
		_feet.append(foot)
	_bubble_mat = StandardMaterial3D.new()
	_bubble_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bubble_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_bubble_mat.albedo_color = Color(Pal.SPIRIT.r, Pal.SPIRIT.g, Pal.SPIRIT.b, 0.0)
	_bubble_mat.cull_mode = BaseMaterial3D.CULL_BACK
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 20
	ball.rings = 10
	_bubble = Kit.part(ball, _bubble_mat, Vector3(0, 0.5, 0), Vector3(1.0, 1.0, 1.0))
	_bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bubble.visible = false
	add_child(_bubble)
	_glow = Kit.glow(Pal.SPIRIT, 2.0, 0.0)
	_glow.position = Vector3(0, 0.5, 0)
	add_child(_glow)


func _process(delta: float) -> void:
	_t += delta
	_sleep = move_toward(_sleep, asleep, delta * 6.0)
	_shown_heading = lerp_angle(_shown_heading, heading, 1.0 - exp(-10.0 * delta))
	_body.rotation.y = _shown_heading
	var awake := 1.0 - _sleep
	var step := sin(_t * 9.0) * awake * (1.0 if walking else 0.0)
	_body.position.y = absf(step) * 0.035 + _sleep * 0.1 + sin(_t * 2.0) * 0.03 * _sleep
	_body.rotation.z = step * 0.1
	for i in _feet.size():
		var sgn := 1.0 if i == 0 else -1.0
		_feet[i].rotation.y = _shown_heading
		_feet[i].position = Vector3(0.13 * (-sgn), 0.06 + maxf(0.0, step * sgn) * 0.05 + _sleep * 0.1, 0.0).rotated(Vector3.UP, _shown_heading)
	for i in _lids.size():
		var sgn := -1.0 if i == 0 else 1.0
		_lids[i].position.y = lerpf(0.445, 0.365, _sleep)
		_lids[i].scale.y = lerpf(0.09, 0.17, _sleep)
		_lids[i].rotation.z = lerpf(-0.45 * sgn, 0.0, _sleep)
	_bubble.visible = _sleep > 0.02
	var flick := 1.0
	if waking > 0.0:
		flick = 0.55 + 0.45 * sin(_t * 26.0)
	_bubble_mat.albedo_color.a = 0.3 * _sleep * flick
	_bubble.scale = Vector3.ONE * (0.6 + 0.4 * _sleep) * (1.0 + sin(_t * 3.0) * 0.015)
	Kit.set_glow(_glow, Pal.SPIRIT, 0.3 * _sleep * flick)
