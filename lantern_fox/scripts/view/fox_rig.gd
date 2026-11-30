extends Node3D
## 栗子, the fox cub: built from a handful of round shapes and animated by code.
## The model faces +Z; turn it with "heading" (0 = towards the camera).
##
## The owner sets the public fields every frame; the rig does the rest in _process.

const Kit = preload("res://scripts/art/mesh_kit.gd")
const Pal = preload("res://scripts/art/palette.gd")

## 0 = standing, 1 = running at full speed.
var speed_ratio := 0.0
var on_ground := true
var vertical_speed := 0.0
## Direction the fox faces, in radians around Y.
var heading := 0.0
## World position the fox glances at (the spirit), or null.
var look_at_point: Variant = null
## > 0 while celebrating.
var cheer := 0.0
## Strength of the lantern's light (the night chapter turns it up).
var lantern_power := 0.6
## Set by the owner when the fox has just landed, to squash it for a moment.
var land_squash := 0.0
## 0..1: the fox is fading out/in after a fall.
var ghost := 0.0

var _pivot: Node3D
var _body: Node3D
var _head: Node3D
var _tail: Array[Node3D] = []
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _ear_l: Node3D
var _ear_r: Node3D
var _eyes: Array[MeshInstance3D] = []
var _scarf_tail: Node3D
var _lantern: Node3D
var _lantern_glow: MeshInstance3D
var _lantern_light: OmniLight3D
var _flame: MeshInstance3D
var _t := 0.0
var _walk := 0.0
var _blink := 2.0
var _ear_twitch := 3.0
var _shown_heading := 0.0
var _look_yaw := 0.0
var _look_pitch := 0.0
var _wave := 0.0


func _ready() -> void:
	var sphere := SphereMesh.new()
	sphere.radial_segments = 20
	sphere.rings = 10
	var fur := Kit.flat_material(Pal.FOX)
	var cream := Kit.flat_material(Pal.FOX_CREAM)
	var dark := Kit.flat_material(Pal.FOX_DARK)
	var black := Kit.flat_material(Color("2a2230"))
	var white := Kit.flat_material(Color.WHITE, Color.WHITE, 0.6)
	var scarf := Kit.flat_material(Pal.SCARF)
	var pink := Kit.flat_material(Color("ffb0a8"))

	_pivot = Node3D.new()
	add_child(_pivot)
	_body = Node3D.new()
	_pivot.add_child(_body)
	_body.add_child(Kit.part(sphere, fur, Vector3(0, 0.215, 0), Vector3(0.27, 0.3, 0.25)))
	_body.add_child(Kit.part(sphere, cream, Vector3(0, 0.195, 0.07), Vector3(0.19, 0.22, 0.14)))

	# Head: big and round, with cheek tufts, a short muzzle and tall ears.
	_head = Node3D.new()
	_head.position = Vector3(0, 0.39, 0.01)
	_body.add_child(_head)
	_head.add_child(Kit.part(sphere, fur, Vector3(0, 0.11, 0), Vector3(0.37, 0.32, 0.33)))
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.5
	cone.height = 1.0
	cone.radial_segments = 12
	cone.rings = 1
	for side: float in [-1.0, 1.0]:
		_head.add_child(Kit.part(sphere, cream, Vector3(0.1 * side, 0.055, 0.075), Vector3(0.17, 0.14, 0.15)))
		_head.add_child(Kit.part(cone, cream, Vector3(0.185 * side, 0.05, 0.03), Vector3(0.1, 0.12, 0.08), Vector3(0, 0, -1.25 * side)))
		var eye := Kit.part(sphere, black, Vector3(0.078 * side, 0.13, 0.137), Vector3(0.05, 0.064, 0.035))
		_head.add_child(eye)
		_eyes.append(eye)
		eye.add_child(Kit.part(sphere, white, Vector3(0.22 * side + 0.1, 0.24, 0.4), Vector3(0.34, 0.3, 0.3)))
		_head.add_child(Kit.part(sphere, pink, Vector3(0.125 * side, 0.075, 0.118), Vector3(0.055, 0.035, 0.03)))
		var ear := Node3D.new()
		ear.position = Vector3(0.105 * side, 0.225, -0.01)
		ear.rotation = Vector3(-0.1, 0, -0.3 * side)
		_head.add_child(ear)
		ear.add_child(Kit.part(cone, fur, Vector3(0, 0.085, 0), Vector3(0.15, 0.19, 0.11)))
		ear.add_child(Kit.part(cone, dark, Vector3(0, 0.137, 0), Vector3(0.08, 0.09, 0.062)))
		ear.add_child(Kit.part(cone, cream, Vector3(0, 0.07, 0.022), Vector3(0.085, 0.12, 0.06)))
		if side < 0.0:
			_ear_l = ear
		else:
			_ear_r = ear
	_head.add_child(Kit.part(sphere, cream, Vector3(0, 0.05, 0.14), Vector3(0.15, 0.11, 0.15)))
	_head.add_child(Kit.part(sphere, black, Vector3(0, 0.072, 0.212), Vector3(0.042, 0.032, 0.03)))

	# Scarf: a ring round the neck and a loose end that flutters behind.
	var ring := TorusMesh.new()
	ring.inner_radius = 0.085
	ring.outer_radius = 0.15
	ring.rings = 16
	ring.ring_segments = 8
	_body.add_child(Kit.part(ring, scarf, Vector3(0, 0.37, 0.005), Vector3(1, 0.75, 1)))
	_scarf_tail = Node3D.new()
	_scarf_tail.position = Vector3(0.06, 0.37, -0.11)
	_body.add_child(_scarf_tail)
	var strip := BoxMesh.new()
	strip.size = Vector3(0.07, 0.025, 0.2)
	_scarf_tail.add_child(Kit.part(strip, scarf, Vector3(0, 0, -0.09)))

	# Tail: three fluffy balls, the last one cream.
	var joint: Node3D = _body
	var tail_spec := [
		[Vector3(0, 0.15, -0.1), Vector3(0, 0.02, -0.06), Vector3(0.15, 0.15, 0.2), fur],
		[Vector3(0, 0.05, -0.1), Vector3(0, 0.03, -0.07), Vector3(0.2, 0.2, 0.24), fur],
		[Vector3(0, 0.06, -0.1), Vector3(0, 0.03, -0.05), Vector3(0.17, 0.17, 0.2), cream],
	]
	for spec in tail_spec:
		var seg := Node3D.new()
		seg.position = spec[0]
		joint.add_child(seg)
		seg.add_child(Kit.part(sphere, spec[3], spec[1], spec[2]))
		_tail.append(seg)
		joint = seg

	# Arms and legs hang from pivots so they can swing.
	var limb := CapsuleMesh.new()
	limb.radius = 0.5
	limb.height = 2.0
	limb.radial_segments = 10
	limb.rings = 4
	for side: float in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(0.125 * side, 0.315, 0.02)
		_body.add_child(arm)
		arm.add_child(Kit.part(limb, fur, Vector3(0, -0.06, 0), Vector3(0.062, 0.06, 0.062)))
		arm.add_child(Kit.part(sphere, dark, Vector3(0, -0.125, 0.005), Vector3(0.075, 0.07, 0.075)))
		var leg := Node3D.new()
		leg.position = Vector3(0.075 * side, 0.1, 0)
		_pivot.add_child(leg)
		leg.add_child(Kit.part(limb, dark, Vector3(0, -0.04, 0), Vector3(0.075, 0.05, 0.075)))
		leg.add_child(Kit.part(sphere, dark, Vector3(0, -0.078, 0.03), Vector3(0.1, 0.055, 0.15)))
		if side < 0.0:
			_arm_l = arm
			_leg_l = leg
		else:
			_arm_r = arm
			_leg_r = leg

	# The lantern hangs from the right paw.
	_lantern = Node3D.new()
	_lantern.position = Vector3(0, -0.14, 0.02)
	_arm_r.add_child(_lantern)
	var metal := Kit.flat_material(Color("4a4258"))
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.5
	cyl.bottom_radius = 0.5
	cyl.height = 1.0
	cyl.radial_segments = 10
	cyl.rings = 1
	var glass := Kit.flat_material(Color("ffe9a8"), Color("ffcf6a"), 2.4)
	_lantern.add_child(Kit.part(ring, metal, Vector3(0, -0.01, 0), Vector3(0.16, 0.16, 0.16), Vector3(PI / 2, 0, 0)))
	_lantern.add_child(Kit.part(cone, metal, Vector3(0, -0.045, 0), Vector3(0.12, 0.04, 0.12)))
	_flame = Kit.part(cyl, glass, Vector3(0, -0.105, 0), Vector3(0.09, 0.09, 0.09))
	_lantern.add_child(_flame)
	_lantern.add_child(Kit.part(cyl, metal, Vector3(0, -0.158, 0), Vector3(0.11, 0.018, 0.11)))
	_lantern_glow = Kit.glow(Color("ffc76a"), 0.75, 0.55)
	_lantern_glow.position = Vector3(0, -0.105, 0)
	_lantern.add_child(_lantern_glow)
	_lantern_light = OmniLight3D.new()
	_lantern_light.light_color = Color("ffc57a")
	_lantern_light.omni_range = 3.4
	_lantern_light.omni_attenuation = 1.3
	_lantern_light.shadow_enabled = false
	_lantern_light.position = Vector3(0, -0.02, 0.06)
	_lantern.add_child(_lantern_light)


## A little wave to the player.
func wave() -> void:
	_wave = 1.4


func _process(delta: float) -> void:
	_t += delta
	var run := clampf(speed_ratio, 0.0, 1.0)
	_walk += delta * (5.0 + 9.0 * run) * (1.0 if run > 0.02 else 0.0)

	# Turn smoothly towards the heading.
	_shown_heading = lerp_angle(_shown_heading, heading, 1.0 - exp(-14.0 * delta))
	rotation.y = _shown_heading

	land_squash = maxf(0.0, land_squash - delta * 5.0)
	cheer = maxf(0.0, cheer - delta)
	_wave = maxf(0.0, _wave - delta)

	var stride := sin(_walk)
	var bob := absf(sin(_walk)) * 0.035 * run
	var breath := sin(_t * 2.2) * 0.012
	var stretch := 1.0
	var hop := 0.0
	if not on_ground:
		stretch = 1.0 + clampf(vertical_speed * 0.02, -0.12, 0.16)
	elif land_squash > 0.0:
		stretch = 1.0 - land_squash * 0.22
	if cheer > 0.0:
		hop = absf(sin(cheer * 9.0)) * 0.16
	_pivot.position.y = bob + hop
	_pivot.scale = Vector3(1.0 / sqrt(stretch), stretch, 1.0 / sqrt(stretch))
	_body.rotation.x = 0.16 * run + (0.0 if on_ground else clampf(-vertical_speed * 0.02, -0.2, 0.25))
	_body.position.y = breath * (1.0 - run)
	_body.rotation.z = sin(_walk) * 0.05 * run

	# Legs and arms.
	var swing := 0.9 * run
	if on_ground:
		_leg_l.rotation.x = stride * swing
		_leg_r.rotation.x = -stride * swing
		_leg_l.position.y = 0.1 + maxf(0.0, -stride) * 0.03 * run
		_leg_r.position.y = 0.1 + maxf(0.0, stride) * 0.03 * run
	else:
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.7, 0.3)
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, -0.5, 0.3)
	var arm_l_x := -stride * swing * 0.8
	var arm_l_z := -0.12
	var arm_r_x := -0.5 - 0.15 * run + stride * 0.12 * run
	var arm_r_z := 0.25
	if cheer > 0.0:
		arm_l_x = -2.6 + sin(cheer * 18.0) * 0.25
		arm_l_z = -0.5
		arm_r_x = -2.4
	elif _wave > 0.0:
		arm_l_x = -2.5
		arm_l_z = -0.6 + sin(_wave * 14.0) * 0.45
	elif not on_ground:
		arm_l_x = -1.4
		arm_l_z = -0.7
	_arm_l.rotation.x = lerpf(_arm_l.rotation.x, arm_l_x, 0.35)
	_arm_l.rotation.z = lerpf(_arm_l.rotation.z, arm_l_z, 0.35)
	_arm_r.rotation.x = lerpf(_arm_r.rotation.x, arm_r_x, 0.35)
	_arm_r.rotation.z = lerpf(_arm_r.rotation.z, arm_r_z, 0.35)
	# The lantern stays upright and swings a little behind the motion.
	_lantern.rotation.x = -_arm_r.rotation.x - _body.rotation.x + sin(_walk + 0.6) * 0.22 * run + sin(_t * 1.7) * 0.04
	_lantern.rotation.z = -_arm_r.rotation.z

	# Tail: a slow wave when standing, a quick wag when running.
	for i in _tail.size():
		var phase := _t * (2.2 + 5.0 * run) - i * 0.7
		_tail[i].rotation.y = sin(phase) * (0.22 + 0.12 * i) * (1.0 + 0.6 * float(cheer > 0.0))
		_tail[i].rotation.x = 0.28 - 0.3 * run + sin(phase * 0.5) * 0.06 + (0.35 if not on_ground else 0.0)
	_scarf_tail.rotation.y = sin(_t * 5.0) * 0.25
	_scarf_tail.rotation.x = -0.5 * run - 0.25 + sin(_t * 6.3) * 0.12 * (0.4 + run)

	# Head: follows the spirit a little, nods with the steps.
	var want_yaw := 0.0
	var want_pitch := 0.0
	if look_at_point != null and run < 0.3 and cheer <= 0.0:
		var to: Vector3 = (look_at_point as Vector3) - (global_position + Vector3(0, 0.5, 0))
		if to.length() > 0.2:
			want_yaw = clampf(wrapf(atan2(to.x, to.z) - _shown_heading, -PI, PI), -1.0, 1.0)
			want_pitch = clampf(-atan2(to.y, Vector2(to.x, to.z).length()), -0.5, 0.35)
	_look_yaw = lerpf(_look_yaw, want_yaw, 1.0 - exp(-6.0 * delta))
	_look_pitch = lerpf(_look_pitch, want_pitch, 1.0 - exp(-6.0 * delta))
	_head.rotation.y = _look_yaw
	_head.rotation.x = _look_pitch + sin(_walk * 2.0) * 0.04 * run - (0.25 if cheer > 0.0 else 0.0)
	_head.rotation.z = sin(_t * 0.9) * 0.03

	# Ears twitch now and then; eyes blink.
	_ear_twitch -= delta
	var twitch := 0.0
	if _ear_twitch < 0.0:
		twitch = sin(-_ear_twitch * 30.0) * 0.18
		if _ear_twitch < -0.3:
			_ear_twitch = randf_range(2.0, 5.0)
	_ear_l.rotation.x = -0.1 + twitch - 0.15 * run
	_ear_r.rotation.x = -0.1 - 0.15 * run
	_blink -= delta
	var open := 1.0
	if _blink < 0.0:
		open = 0.12
		if _blink < -0.11:
			_blink = randf_range(1.6, 4.5)
	if cheer > 0.0:
		open = 0.3
	for eye in _eyes:
		eye.scale.y = 0.064 * open

	# Lantern light: a slow, living flicker.
	var flick := 1.0 + sin(_t * 7.0) * 0.05 + sin(_t * 12.7) * 0.04
	_lantern_light.light_energy = lantern_power * flick * (1.0 - ghost)
	Kit.set_glow(_lantern_glow, Color("ffc76a"), (0.35 + 0.25 * minf(lantern_power, 1.5)) * flick * (1.0 - ghost))
	visible = ghost < 0.98
	if ghost > 0.0:
		_pivot.scale *= (1.0 - ghost * 0.85)
