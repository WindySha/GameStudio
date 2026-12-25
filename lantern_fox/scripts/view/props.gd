extends RefCounted
## Models of everything that stands on an island: all built from code with mesh_kit.
## Every function returns a ready Node3D (or mesh) in "cell units": one cell = 1 x 1.

const Kit = preload("res://scripts/art/mesh_kit.gd")
const Pal = preload("res://scripts/art/palette.gd")

static var _mats := {}


## Bright, unlit colour: reads as "glowing" next to the lit world.
static func lit(color: Color) -> StandardMaterial3D:
	var key := ["lit", color]
	if not _mats.has(key):
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = color
		_mats[key] = mat
	return _mats[key]


static func see_through(color: Color, additive := false) -> StandardMaterial3D:
	var key := ["clear", color, additive]
	if not _mats.has(key):
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = color
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		if additive:
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_mats[key] = mat
	return _mats[key]


static func solid(color: Color) -> StandardMaterial3D:
	var key := ["solid", color]
	if not _mats.has(key):
		_mats[key] = Kit.flat_material(color)
	return _mats[key]


static func mesh_node(b: Kit.Builder, shadows := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = b.commit(Kit.world_material())
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func box_node(size: Vector3, mat: Material, pos := Vector3.ZERO, shadows := false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := Kit.part(mesh, mat, pos)
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


# ----------------------------------------------------------------- channel symbols

## The flat sign of a colour channel (so nobody depends on telling colours apart):
## 0 circle, 1 diamond, 2 triangle, 3 square, 4 cross. Lies in the XZ plane at y = 0.
static func symbol(channel: int, size: float, color: Color) -> MeshInstance3D:
	var b := Kit.Builder.new()
	var h := 0.02
	match channel % 5:
		0:
			b.cone(Vector3.ZERO, 0.0, h, size * 0.5, size * 0.5, 14, color, color)
		1:
			b.cone(Vector3.ZERO, 0.0, h, size * 0.58, size * 0.58, 4, color, color)
		2:
			b.cone(Vector3.ZERO, 0.0, h, size * 0.6, size * 0.6, 3, color, color, true, false, -PI / 2)
		3:
			b.cone(Vector3.ZERO, 0.0, h, size * 0.62, size * 0.62, 4, color, color, true, false, PI / 4)
		4:
			b.box(Vector3(-size * 0.5, 0, -size * 0.17), Vector3(size * 0.5, h, size * 0.17), color, color, color, false)
			b.box(Vector3(-size * 0.17, 0, -size * 0.5), Vector3(size * 0.17, h, size * 0.5), color, color, color, false)
	var mi := MeshInstance3D.new()
	mi.mesh = b.commit(lit(Color.WHITE))
	mi.material_override = lit(color)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


# ----------------------------------------------------------------- rune stone

## A floating stone the spirit can slide: origin at its lower corner, 1 x 1 x 1. Twin
## stones carry two pink dots on every side.
static func stone(th: Dictionary, twin := false) -> Node3D:
	var root := Node3D.new()
	var b := Kit.Builder.new()
	var a: Color = th.stone_a
	var lo: Color = th.stone_lo
	b.soft_box(Vector3(0.04, 0.04, 0.04), Vector3(0.96, 1.0, 0.96), 0.07, a, (th.stone_b as Color), lo)
	# A worn rim round the foot.
	b.box(Vector3(0.0, 0.0, 0.0), Vector3(1.0, 0.12, 1.0), a.darkened(0.08), a.darkened(0.12), lo.darkened(0.1))
	root.add_child(mesh_node(b))
	# Light runes: a frame on every side and a mark on top.
	var rune := lit(Pal.SPIRIT)
	for side in 4:
		var holder := Node3D.new()
		holder.position = Vector3(0.5, 0.55, 0.5)
		holder.rotation.y = side * PI / 2
		root.add_child(holder)
		holder.add_child(box_node(Vector3(0.46, 0.035, 0.02), rune, Vector3(0, 0.17, 0.468)))
		holder.add_child(box_node(Vector3(0.46, 0.035, 0.02), rune, Vector3(0, -0.17, 0.468)))
		if twin:
			for x: float in [-0.12, 0.12]:
				holder.add_child(box_node(Vector3(0.13, 0.13, 0.024), lit(Pal.TWIN), Vector3(x, 0, 0.468)))
		else:
			holder.add_child(box_node(Vector3(0.035, 0.2, 0.02), rune, Vector3(0, 0, 0.468)))
	if twin:
		for x: float in [-0.16, 0.16]:
			var dot := symbol(0, 0.26, Pal.TWIN)
			dot.position = Vector3(0.5 + x, 1.001, 0.5)
			root.add_child(dot)
	else:
		var mark := symbol(1, 0.34, Pal.SPIRIT)
		mark.position = Vector3(0.5, 1.001, 0.5)
		root.add_child(mark)
	var halo := Kit.glow(Pal.SPIRIT, 1.9, 0.22)
	halo.position = Vector3(0.5, 0.1, 0.5)
	halo.name = "Halo"
	root.add_child(halo)
	return root


## The light rail of a stone: thin beams between its stops and a spark on each stop.
static func rail(path: Array[Vector3i], twin := false) -> Node3D:
	var root := Node3D.new()
	var col := Pal.TWIN if twin else Pal.SPIRIT
	var mat := see_through(Color(col.r, col.g, col.b, 0.6), true)
	for i in path.size():
		var p := Vector3(path[i]) + Vector3(0.5, 0.5, 0.5)
		var dot := Kit.glow(col, 0.46, 0.7)
		dot.position = p
		root.add_child(dot)
		if i > 0:
			var q := Vector3(path[i - 1]) + Vector3(0.5, 0.5, 0.5)
			var d := p - q
			var size := Vector3(0.07, 0.07, 0.07)
			if absf(d.x) > 0.5:
				size.x = 1.0
			elif absf(d.y) > 0.5:
				size.y = 1.0
			else:
				size.z = 1.0
			root.add_child(box_node(size, mat, (p + q) * 0.5))
	return root


# ----------------------------------------------------------------- plates and pillars

static func plate(channel: int, toggle: bool, th: Dictionary) -> Node3D:
	var root := Node3D.new()
	var col: Color = Pal.CHANNELS[channel]
	var b := Kit.Builder.new()
	var rim: Color = th.stone_b
	b.box(Vector3(-0.42, 0.0, -0.42), Vector3(0.42, 0.05, 0.42), rim, rim.darkened(0.1), (th.stone_lo as Color), false)
	root.add_child(mesh_node(b, false))
	var top := Node3D.new()
	top.name = "Top"
	root.add_child(top)
	var b2 := Kit.Builder.new()
	if toggle:
		b2.cone(Vector3(0, 0, 0), 0.03, 0.1, 0.36, 0.33, 8, col.darkened(0.25), col, true, false, PI / 8)
	else:
		b2.soft_box(Vector3(-0.34, 0.03, -0.34), Vector3(0.34, 0.1, 0.34), 0.03, col, col.darkened(0.15), col.darkened(0.3), false)
	top.add_child(mesh_node(b2, false))
	var mark := symbol(channel, 0.3, Color(1, 1, 1, 1))
	mark.position.y = 0.102
	top.add_child(mark)
	if toggle:
		# A lamp in the middle shows whether the switch is on.
		var lamp := Kit.glow(col, 0.9, 0.0)
		lamp.position.y = 0.25
		lamp.name = "Lamp"
		root.add_child(lamp)
	return root


## A pillar (gate or lift): origin at the middle of its top face; the shaft hangs below.
static func pillar(channel: int, length: float, th: Dictionary) -> Node3D:
	var root := Node3D.new()
	var col: Color = Pal.CHANNELS[channel]
	var a: Color = th.stone_a
	var lo: Color = th.stone_lo
	var b := Kit.Builder.new()
	b.soft_box(Vector3(-0.47, -0.16, -0.47), Vector3(0.47, 0.0, 0.47), 0.05, a.lightened(0.06), a, a.darkened(0.08), false)
	var y := -0.16
	var band := 0
	while y > -length:
		var y2 := maxf(y - 1.0, -length)
		var shade := 0.0 if band % 2 == 0 else 0.06
		b.box(Vector3(-0.44, y2, -0.44), Vector3(0.44, y, 0.44), a, (th.stone_b as Color).darkened(shade), lo.lightened(0.1 - shade), y2 <= -length + 0.001, false)
		y = y2
		band += 1
	root.add_child(mesh_node(b))
	# A band in the channel's colour under the cap, and its sign on top.
	root.add_child(box_node(Vector3(0.9, 0.07, 0.9), lit(col), Vector3(0, -0.23, 0)))
	var mark := symbol(channel, 0.4, col)
	mark.position.y = 0.002
	root.add_child(mark)
	return root


# ----------------------------------------------------------------- bridge

## A turning bridge: origin at the centre of the hub, at deck height.
static func bridge(arms: Array[Vector2i], th: Dictionary) -> Node3D:
	var root := Node3D.new()
	var wood := Color("c9905a")
	var wood_dark := Color("8f5f3c")
	var b := Kit.Builder.new()
	for a in arms:
		var c := Vector3(a.x, 0, a.y)
		# Planks across the direction of the arm.
		var along_x := absi(a.x) >= absi(a.y)
		for i in 4:
			var k := -0.5 + 0.25 * i
			var tint := Kit.jitter(wood, 0.07, Kit.hash2(a.x * 7 + i, a.y * 3))
			if along_x:
				b.box(c + Vector3(k + 0.015, -0.2, -0.46), c + Vector3(k + 0.235, 0.0, 0.46), tint, wood_dark.lightened(0.1), wood_dark)
			else:
				b.box(c + Vector3(-0.46, -0.2, k + 0.015), c + Vector3(0.46, 0.0, k + 0.235), tint, wood_dark.lightened(0.1), wood_dark)
		# Two beams underneath hold the planks together.
		if along_x:
			b.box(c + Vector3(-0.5, -0.32, -0.36), c + Vector3(0.5, -0.2, -0.24), wood_dark, wood_dark, wood_dark.darkened(0.2))
			b.box(c + Vector3(-0.5, -0.32, 0.24), c + Vector3(0.5, -0.2, 0.36), wood_dark, wood_dark, wood_dark.darkened(0.2))
		else:
			b.box(c + Vector3(-0.36, -0.32, -0.5), c + Vector3(-0.24, -0.2, 0.5), wood_dark, wood_dark, wood_dark.darkened(0.2))
			b.box(c + Vector3(0.24, -0.32, -0.5), c + Vector3(0.36, -0.2, 0.5), wood_dark, wood_dark, wood_dark.darkened(0.2))
	# Hub: a round stone with a long root, like a tiny island of its own.
	var a2: Color = th.stone_a
	b.cone(Vector3.ZERO, -0.3, 0.0, 0.5, 0.47, 10, (th.stone_b as Color), a2, true)
	b.cone(Vector3.ZERO, -1.7, -0.3, 0.12, 0.42, 8, (th.root as Color), (th.stone_lo as Color), false, true)
	root.add_child(mesh_node(b))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.24
	ring.outer_radius = 0.3
	ring.rings = 20
	ring.ring_segments = 4
	var glow_ring := Kit.part(ring, lit(Pal.SPIRIT), Vector3(0, 0.012, 0), Vector3(1, 0.3, 1))
	glow_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(glow_ring)
	var mark := symbol(2, 0.2, Pal.SPIRIT)
	mark.position.y = 0.004
	root.add_child(mark)
	# Runes at the end of every arm, so it is clear the bridge can be touched.
	for a in arms:
		var tip := symbol(1, 0.22, Pal.SPIRIT)
		tip.position = Vector3(a.x, 0.004, a.y)
		root.add_child(tip)
	return root


# ----------------------------------------------------------------- light

static func mirror(th: Dictionary) -> Node3D:
	var root := Node3D.new()
	var b := Kit.Builder.new()
	var a: Color = th.stone_a
	b.cone(Vector3(0.5, 0, 0.5), 0.0, 0.22, 0.4, 0.3, 8, (th.stone_lo as Color), a, true)
	b.cone(Vector3(0.5, 0, 0.5), 0.22, 0.42, 0.12, 0.1, 6, a, a)
	root.add_child(mesh_node(b))
	var panel := Node3D.new()
	panel.name = "Panel"
	panel.position = Vector3(0.5, 0.42, 0.5)
	root.add_child(panel)
	var frame := Pal.SPIRIT_DEEP
	panel.add_child(box_node(Vector3(1.02, 1.36, 0.07), lit(frame), Vector3(0, 0.74, 0), true))
	panel.add_child(box_node(Vector3(0.9, 1.24, 0.085), lit(Color("e9fbff")), Vector3(0, 0.74, 0)))
	panel.add_child(box_node(Vector3(0.22, 1.24, 0.09), lit(Color("ffffff")), Vector3(-0.18, 0.74, 0)))
	var halo := Kit.glow(Pal.SPIRIT, 1.5, 0.16)
	halo.position = Vector3(0.5, 1.1, 0.5)
	halo.name = "Halo"
	root.add_child(halo)
	return root


static func emitter(dir: Vector2i, th: Dictionary) -> Node3D:
	var root := Node3D.new()
	var b := Kit.Builder.new()
	var a: Color = th.stone_a
	b.soft_box(Vector3(0.14, 0.0, 0.14), Vector3(0.86, 0.3, 0.86), 0.05, a, (th.stone_b as Color), (th.stone_lo as Color))
	b.cone(Vector3(0.5, 0, 0.5), 0.3, 1.25, 0.2, 0.16, 6, (th.stone_b as Color), a, true)
	b.cone(Vector3(0.5, 0, 0.5), 1.25, 1.42, 0.3, 0.34, 6, a, a.lightened(0.1), true)
	root.add_child(mesh_node(b))
	# A sun crystal looking the way the light goes.
	var head := Node3D.new()
	head.position = Vector3(0.5, 0.5, 0.5)
	head.rotation.y = atan2(dir.x, dir.y)
	root.add_child(head)
	var gem := Kit.Builder.new()
	var gold := Color("ffe9a0")
	gem.cone(Vector3.ZERO, 0.0, 0.3, 0.17, 0.0, 6, gold, Color.WHITE)
	gem.cone(Vector3.ZERO, -0.16, 0.0, 0.0, 0.17, 6, Color("ffc94d"), gold, false)
	var mi := MeshInstance3D.new()
	mi.mesh = gem.commit(lit(Color.WHITE))
	mi.material_override = _vertex_lit()
	mi.rotation.x = PI / 2
	mi.position.z = 0.2
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.add_child(mi)
	var halo := Kit.glow(Color("ffd880"), 1.2, 0.5)
	halo.position = Vector3(0.5, 0.5, 0.5)
	root.add_child(halo)
	return root


static func _vertex_lit() -> StandardMaterial3D:
	if not _mats.has("vertex_lit"):
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		_mats["vertex_lit"] = mat
	return _mats["vertex_lit"]


## A light crystal on a stem: the petals open when a beam reaches it.
static func receptor(channel: int, th: Dictionary) -> Node3D:
	var root := Node3D.new()
	var col: Color = Pal.CHANNELS[channel]
	var b := Kit.Builder.new()
	var a: Color = th.stone_a
	b.soft_box(Vector3(0.14, 0.0, 0.14), Vector3(0.86, 0.3, 0.86), 0.05, a, (th.stone_b as Color), (th.stone_lo as Color))
	b.cone(Vector3(0.5, 0, 0.5), 0.3, 1.2, 0.13, 0.09, 6, (th.stone_b as Color), a, true)
	root.add_child(mesh_node(b))
	root.add_child(box_node(Vector3(0.74, 0.06, 0.74), lit(col), Vector3(0.5, 0.2, 0.5)))
	var bud := Node3D.new()
	bud.name = "Bud"
	bud.position = Vector3(0.5, 1.2, 0.5)
	root.add_child(bud)
	var core := SphereMesh.new()
	core.radius = 0.16
	core.height = 0.4
	core.radial_segments = 10
	core.rings = 5
	var heart := Kit.part(core, lit(col.darkened(0.45)), Vector3(0, 0.25, 0))
	heart.name = "Heart"
	heart.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bud.add_child(heart)
	var petal := Kit.Builder.new()
	petal.cone(Vector3.ZERO, 0.0, 0.52, 0.13, 0.0, 4, col.darkened(0.1), col.lightened(0.5))
	var petal_mesh := petal.commit(_vertex_lit())
	for i in 5:
		var hinge := Node3D.new()
		hinge.rotation.y = TAU * i / 5.0
		hinge.name = "Petal%d" % i
		bud.add_child(hinge)
		var mi := MeshInstance3D.new()
		mi.mesh = petal_mesh
		mi.position = Vector3(0, 0.03, 0.1)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hinge.add_child(mi)
	var mark := symbol(channel, 0.26, Color.WHITE)
	mark.position = Vector3(0.5, 0.302, 0.5)
	mark.visible = false
	root.add_child(mark)
	var halo := Kit.glow(col, 2.2, 0.0)
	halo.position = Vector3(0.5, 1.45, 0.5)
	halo.name = "Halo"
	root.add_child(halo)
	return root


# ----------------------------------------------------------------- water things

static func lily() -> Node3D:
	var root := Node3D.new()
	var b := Kit.Builder.new()
	var green := Color("5fbf6a")
	b.cone(Vector3.ZERO, -0.09, 0.0, 0.4, 0.46, 12, green.darkened(0.3), green.darkened(0.1), false, true)
	# The leaf itself, with a notch.
	for i in 11:
		var a0 := TAU * (i + 0.5) / 12.0
		var a1 := TAU * (i + 1.5) / 12.0
		var tint := green.lightened(0.08 if i % 2 == 0 else 0.0)
		b.tri(Vector3.ZERO, Vector3(cos(a0), 0, sin(a0)) * 0.46, Vector3(cos(a1), 0, sin(a1)) * 0.46, Vector3.UP, tint.lightened(0.12), tint, tint)
	b.blob(Vector3(0.2, 0.07, -0.16), Vector3(0.09, 0.07, 0.09), Color("ff9fc4"), Color("ffe1ee"), 5, 0.1, 0)
	b.blob(Vector3(0.2, 0.12, -0.16), Vector3(0.04, 0.03, 0.04), Color("ffd35c"), Color("ffe9a0"), 6, 0.0, 0)
	root.add_child(mesh_node(b))
	return root


static func valve(th: Dictionary) -> Node3D:
	var root := Node3D.new()
	var b := Kit.Builder.new()
	var a: Color = th.stone_a
	b.soft_box(Vector3(0.12, 0.0, 0.12), Vector3(0.88, 0.28, 0.88), 0.05, a, (th.stone_b as Color), (th.stone_lo as Color))
	b.soft_box(Vector3(0.3, 0.28, 0.3), Vector3(0.7, 1.5, 0.7), 0.05, a.lightened(0.05), (th.stone_b as Color), (th.stone_lo as Color), false)
	root.add_child(mesh_node(b))
	var wheel := Node3D.new()
	wheel.name = "Wheel"
	wheel.position = Vector3(0.5, 1.0, 0.72)
	root.add_child(wheel)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.25
	ring.outer_radius = 0.33
	ring.rings = 18
	ring.ring_segments = 5
	var rim := Kit.part(ring, lit(Pal.SPIRIT), Vector3.ZERO, Vector3.ONE, Vector3(PI / 2, 0, 0))
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wheel.add_child(rim)
	for i in 3:
		var spoke := box_node(Vector3(0.56, 0.05, 0.04), lit(Pal.SPIRIT_DEEP))
		spoke.rotation.z = PI * i / 3.0
		wheel.add_child(spoke)
	# A blue drop on top says what it is for.
	var drop := Kit.Builder.new()
	drop.cone(Vector3.ZERO, 0.0, 0.26, 0.1, 0.0, 6, Color("7fdcff"), Color.WHITE)
	drop.cone(Vector3.ZERO, -0.09, 0.0, 0.04, 0.1, 6, Color("4bb8f0"), Color("7fdcff"), false, true)
	var mi := MeshInstance3D.new()
	mi.mesh = drop.commit(_vertex_lit())
	mi.position = Vector3(0.5, 1.64, 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	var halo := Kit.glow(Pal.SPIRIT, 1.3, 0.18)
	halo.position = Vector3(0.5, 1.0, 0.72)
	halo.name = "Halo"
	root.add_child(halo)
	return root


# ----------------------------------------------------------------- mushroom and flowers

## A springy mushroom, nearly level with the ground: origin at the middle of its cell.
## "Cap" is squashed and stretched by the view.
static func spring() -> Node3D:
	var root := Node3D.new()
	var cap := Node3D.new()
	cap.name = "Cap"
	root.add_child(cap)
	var red := Color("f2574f")
	var b := Kit.Builder.new()
	b.cone(Vector3.ZERO, 0.0, 0.03, 0.4, 0.46, 14, Color("fff0d8"), Color("fff0d8"), false)
	b.cone(Vector3.ZERO, 0.03, 0.09, 0.47, 0.4, 14, red.darkened(0.12), red, false)
	b.cone(Vector3.ZERO, 0.09, 0.13, 0.4, 0.22, 14, red, red.lightened(0.12))
	cap.add_child(mesh_node(b, false))
	# White dots: one in the middle, a ring of them round it.
	var white := lit(Color("fffaf0"))
	var disc := CylinderMesh.new()
	disc.top_radius = 0.5
	disc.bottom_radius = 0.5
	disc.height = 0.02
	disc.radial_segments = 12
	for i in 7:
		var ang := TAU * i / 6.0
		var middle := i == 6
		var at := Vector3(0, 0.131, 0) if middle else Vector3(cos(ang) * 0.31, 0.112, sin(ang) * 0.31)
		var size := 0.2 if middle else 0.13
		var dot := Kit.part(disc, white, at, Vector3(size, 1.0, size))
		if not middle:
			dot.rotation = Vector3(sin(ang) * 0.22, 0, -cos(ang) * 0.22)
		dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cap.add_child(dot)
	var halo := Kit.glow(Color("ffb08a"), 1.5, 0.2)
	halo.position.y = 0.2
	halo.name = "Halo"
	root.add_child(halo)
	return root


## One of two flowers that lead to each other: petals flat on the ground round a turning
## whirl of light. Origin at the middle of its cell. Each pair has a colour and a number
## of petals of its own.
static func portal(pair: int) -> Node3D:
	var root := Node3D.new()
	var col: Color = Pal.PETALS[pair % Pal.PETALS.size()]
	var petals: int = [6, 8, 5][pair % 3]
	var b := Kit.Builder.new()
	# Dark leaves underneath, so that the flower stands out from any ground.
	var leaf := Color("2f6b5a")
	for i in petals:
		var ang := TAU * (i + 0.5) / petals
		var out := Vector3(cos(ang), 0, sin(ang))
		var side := Vector3(-out.z, 0, out.x) * (1.1 / petals)
		b.tri(Vector3(0, 0.012, 0), out * 0.34 + side + Vector3(0, 0.02, 0), out * 0.5 + Vector3(0, 0.012, 0), Vector3.UP, leaf, leaf, leaf.lightened(0.25))
		b.tri(Vector3(0, 0.012, 0), out * 0.34 - side + Vector3(0, 0.02, 0), out * 0.5 + Vector3(0, 0.012, 0), Vector3.UP, leaf, leaf.darkened(0.15), leaf.lightened(0.25))
	b.cone(Vector3.ZERO, 0.02, 0.05, 0.3, 0.26, 14, col.darkened(0.45), col.darkened(0.35))
	for i in petals:
		var ang := TAU * i / petals
		var out := Vector3(cos(ang), 0, sin(ang))
		var side := Vector3(-out.z, 0, out.x)
		var wide := 1.05 / petals
		var tint := col.lightened(0.08 if i % 2 == 0 else 0.0)
		var tip := out * 0.49 + Vector3(0, 0.05, 0)
		var left := out * 0.33 + side * wide + Vector3(0, 0.07, 0)
		var right := out * 0.33 - side * wide + Vector3(0, 0.07, 0)
		var base := out * 0.12 + Vector3(0, 0.03, 0)
		b.tri(base, left, tip, Vector3.UP, tint.darkened(0.15), tint, tint.lightened(0.35))
		b.tri(base, right, tip, Vector3.UP, tint.darkened(0.15), tint, tint.lightened(0.35))
	var flower := MeshInstance3D.new()
	flower.mesh = b.commit(_vertex_lit())
	flower.material_override = _vertex_lit()
	flower.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(flower)
	var whirl := Node3D.new()
	whirl.name = "Whirl"
	whirl.position.y = 0.085
	root.add_child(whirl)
	var w := Kit.Builder.new()
	for arm in 3:
		var turn := TAU * arm / 3.0
		for i in 7:
			var a0 := turn + i * 0.42
			var a1 := turn + (i + 1) * 0.42
			var r0 := 0.27 - i * 0.034
			var r1 := 0.27 - (i + 1) * 0.034
			var p0 := Vector3(cos(a0), 0, sin(a0))
			var p1 := Vector3(cos(a1), 0, sin(a1))
			w.quad(p0 * r0, p1 * r1, p1 * maxf(r1 - 0.06, 0.0), p0 * maxf(r0 - 0.06, 0.0), Vector3.UP, Color.WHITE, Color.WHITE, col.lightened(0.5), col.lightened(0.5))
	var spiral := MeshInstance3D.new()
	spiral.mesh = w.commit(_vertex_lit())
	spiral.material_override = _vertex_lit()
	spiral.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	whirl.add_child(spiral)
	var halo := Kit.glow(col, 1.7, 0.5)
	halo.position.y = 0.3
	halo.name = "Halo"
	root.add_child(halo)
	return root


# ----------------------------------------------------------------- collectibles and goal

static func dew() -> Node3D:
	var root := Node3D.new()
	var b := Kit.Builder.new()
	b.cone(Vector3.ZERO, 0.0, 0.26, 0.105, 0.0, 8, Color("9fefff"), Color.WHITE)
	b.cone(Vector3.ZERO, -0.1, 0.0, 0.05, 0.105, 8, Color("5fd0ff"), Color("9fefff"), false, true)
	var mi := MeshInstance3D.new()
	mi.mesh = b.commit(_vertex_lit())
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "Drop"
	root.add_child(mi)
	var halo := Kit.glow(Color("9fefff"), 0.9, 0.55)
	halo.position.y = 0.05
	root.add_child(halo)
	return root


## The star lantern at the end of a level: origin at the middle of its cell, on the ground.
## The lamp hangs from a bent pole at the back of the cell, so the fox can walk under it.
static func star_lantern(th: Dictionary, big := false) -> Node3D:
	var root := Node3D.new()
	var b := Kit.Builder.new()
	var a: Color = th.stone_a
	var lo: Color = th.stone_lo
	b.cone(Vector3.ZERO, 0.0, 0.07, 0.48, 0.44, 8, lo, a, true, false, PI / 8)
	var pole := Color("5d5270")
	b.cone(Vector3(0, 0, -0.36), 0.0, 1.55, 0.06, 0.045, 6, pole, pole.lightened(0.1))
	b.box(Vector3(-0.035, 1.5, -0.38), Vector3(0.035, 1.57, 0.03), pole, pole, pole.darkened(0.1))
	b.cone(Vector3(0, 0, -0.36), 0.0, 0.16, 0.13, 0.08, 6, pole.darkened(0.1), pole)
	root.add_child(mesh_node(b))
	var lamp := Node3D.new()
	lamp.name = "Lamp"
	lamp.position = Vector3(0, 1.22, 0)
	if big:
		lamp.scale = Vector3.ONE * 1.5
	root.add_child(lamp)
	var cage := Kit.Builder.new()
	cage.cone(Vector3.ZERO, 0.14, 0.28, 0.17, 0.0, 6, pole, pole.lightened(0.15))
	cage.cone(Vector3.ZERO, -0.19, -0.14, 0.1, 0.13, 6, pole.darkened(0.1), pole, false, true)
	for i in 6:
		var ang := TAU * i / 6.0
		var p := Vector3(cos(ang), 0, sin(ang)) * 0.13
		cage.box(p + Vector3(-0.012, -0.14, -0.012), p + Vector3(0.012, 0.14, 0.012), pole, pole, pole)
	lamp.add_child(mesh_node(cage, false))
	# The glass: dull until the fox arrives.
	var glass := StandardMaterial3D.new()
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.albedo_color = Color("6f7fa6")
	var core := CylinderMesh.new()
	core.top_radius = 0.105
	core.bottom_radius = 0.105
	core.height = 0.26
	core.radial_segments = 6
	var body := Kit.part(core, glass)
	body.name = "Glass"
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp.add_child(body)
	var halo := Kit.glow(Color("ffd36b"), 3.2, 0.0)
	halo.name = "Halo"
	lamp.add_child(halo)
	var rays := Kit.glow(Color("fff1c0"), 1.2, 0.0)
	rays.name = "Core"
	lamp.add_child(rays)
	var light := OmniLight3D.new()
	light.name = "Light"
	light.light_color = Color("ffd58a")
	light.light_energy = 0.0
	light.omni_range = 6.0
	light.omni_attenuation = 1.2
	lamp.add_child(light)
	return root


# ----------------------------------------------------------------- scenery

## A tree for a "T" cell: origin at the middle of the cell, on the ground. Every place has
## its own kind (th.tree).
static func add_tree(b: Kit.Builder, at: Vector3, th: Dictionary, seed_value: int) -> void:
	match str(th.get("tree", "round")):
		"mushroom":
			_add_big_mushroom(b, at, th, seed_value)
		"pine":
			_add_pine(b, at, th, seed_value)
		"desert":
			if seed_value % 5 < 3:
				_add_cactus(b, at, th, seed_value)
			else:
				_add_palm(b, at, th, seed_value)
		"bamboo":
			_add_bamboo(b, at, th, seed_value)
		"crystal":
			_add_crystals(b, at, th, seed_value)
		"star":
			_add_star_tree(b, at, th, seed_value)
		_:
			_add_round_tree(b, at, th, seed_value)


static func _add_big_mushroom(b: Kit.Builder, at: Vector3, th: Dictionary, seed_value: int) -> void:
	var r1 := Kit.hash2(seed_value, 1)
	var r3 := Kit.hash2(seed_value, 3)
	var stem: Color = th.trunk
	var cap: Color = th.crown[seed_value % th.crown.size()]
	var hi: Color = th.crown_hi
	var height := 0.75 + r3 * 0.55
	var p := at + Vector3((r1 - 0.5) * 0.12, 0, (r3 - 0.5) * 0.12)
	b.cone(p, 0.0, height, 0.17, 0.11, 8, stem.darkened(0.16), stem)
	b.cone(p, height - 0.02, height + 0.12, 0.2, 0.5, 11, stem.darkened(0.1), stem.darkened(0.04), false)
	b.cone(p, height + 0.12, height + 0.34, 0.52, 0.38, 11, cap.darkened(0.14), cap, false)
	b.cone(p, height + 0.34, height + 0.52, 0.38, 0.12, 11, cap, cap.lightened(0.14))
	for i in 5:
		var ang := TAU * i / 5.0 + r1 * 2.0
		b.blob(p + Vector3(cos(ang) * 0.43, height + 0.27, sin(ang) * 0.43), Vector3(0.075, 0.075, 0.075), hi, hi.lightened(0.3), seed_value + i, 0.0, 0)
	b.blob(p + Vector3(0, height + 0.52, 0), Vector3(0.1, 0.05, 0.1), hi, hi.lightened(0.3), seed_value, 0.0, 0)
	# A little one at its foot.
	var q := p + Vector3(0.28, 0, 0.24)
	b.cone(q, 0.0, 0.2, 0.05, 0.04, 6, stem.darkened(0.1), stem)
	b.cone(q, 0.18, 0.33, 0.15, 0.0, 8, cap, cap.lightened(0.25))


static func _add_pine(b: Kit.Builder, at: Vector3, th: Dictionary, seed_value: int) -> void:
	var r1 := Kit.hash2(seed_value, 1)
	var r3 := Kit.hash2(seed_value, 3)
	var green: Color = th.crown[seed_value % th.crown.size()]
	var snow: Color = th.crown_hi
	var trunk: Color = th.trunk
	var p := at + Vector3((r1 - 0.5) * 0.12, 0, (r3 - 0.5) * 0.12)
	var k := 0.9 + r3 * 0.35
	b.cone(p, 0.0, 0.4, 0.1, 0.08, 6, trunk.darkened(0.15), trunk, false)
	for i in 3:
		var y0 := (0.3 + i * 0.42) * k
		var wide := 0.5 - i * 0.12
		b.cone(p, y0, y0 + 0.34 * k, wide, wide * 0.42, 8, Color(green.darkened(0.12), 0.25), Color(green.lerp(snow, 0.25), 0.3), false, true, r1 + i * 0.4)
		b.cone(p, y0 + 0.24 * k, y0 + 0.6 * k, wide * 0.62, 0.0, 8, Color(snow.darkened(0.05), 0.3), Color(snow, 0.35), true, false, r1 + i * 0.4)


static func _add_cactus(b: Kit.Builder, at: Vector3, th: Dictionary, seed_value: int) -> void:
	var r3 := Kit.hash2(seed_value, 3)
	var green: Color = th.crown[seed_value % th.crown.size()]
	var hi: Color = th.crown_hi
	var h := 0.95 + r3 * 0.4
	var lo := Color(green.darkened(0.15), 0.0)
	var top := Color(green.lerp(hi, 0.35), 0.0)
	b.cone(at, 0.0, h, 0.2, 0.18, 9, lo, top, false)
	b.cone(at, h, h + 0.13, 0.18, 0.06, 9, top, top.lightened(0.1))
	for side: float in [-1.0, 1.0]:
		var y := h * (0.42 if side < 0.0 else 0.58)
		var elbow := at + Vector3(side * 0.3, y, 0)
		b.box(at + Vector3(minf(side * 0.14, side * 0.36), y - 0.08, -0.08), at + Vector3(maxf(side * 0.14, side * 0.36), y + 0.08, 0.08), top, top, lo)
		b.cone(elbow, -0.08, 0.34, 0.1, 0.09, 8, lo, top, false)
		b.cone(elbow, 0.34, 0.42, 0.09, 0.03, 8, top, top.lightened(0.1))
	var bloom: Color = th.flowers[seed_value % th.flowers.size()]
	b.blob(at + Vector3(0.03, h + 0.16, 0), Vector3(0.1, 0.07, 0.1), Color(bloom, 0.0), Color(bloom.lightened(0.3), 0.0), seed_value, 0.1, 0)


static func _add_palm(b: Kit.Builder, at: Vector3, th: Dictionary, seed_value: int) -> void:
	var r1 := Kit.hash2(seed_value, 1)
	var trunk: Color = th.trunk
	var green: Color = th.crown[seed_value % th.crown.size()]
	var hi: Color = th.crown_hi
	var lean := Vector3(cos(r1 * TAU), 0, sin(r1 * TAU)) * 0.05
	var p := at - lean * 2.0
	for i in 5:
		b.cone(p, i * 0.27, (i + 1) * 0.27 + 0.02, 0.12 - i * 0.012, 0.085 - i * 0.008, 7, trunk.darkened(0.14), trunk, true)
		p += lean
	var top := p + Vector3(0, 1.36, 0)
	for i in 7:
		var ang := TAU * i / 7.0 + r1
		var out := Vector3(cos(ang), 0, sin(ang))
		var side := Vector3(-out.z, 0, out.x) * 0.13
		var mid := top + out * 0.32 + Vector3(0, 0.1, 0)
		var tip := top + out * 0.62 + Vector3(0, -0.2, 0)
		var c0 := Color(green.darkened(0.1), 0.2)
		var c1 := Color(green, 0.5)
		var c2 := Color(hi, 0.9)
		for face: float in [1.0, -1.0]:
			b.tri(top, mid + side, mid - side, Vector3.UP * face, c0, c1, c1)
			b.tri(mid + side, mid - side, tip, Vector3.UP * face, c1, c1, c2)
	for i in 3:
		var ang := TAU * i / 3.0 + r1
		b.blob(top + Vector3(cos(ang) * 0.1, -0.08, sin(ang) * 0.1), Vector3(0.07, 0.07, 0.07), Color("8a5a3c"), Color("b07a4c"), i, 0.0, 0)


static func _add_bamboo(b: Kit.Builder, at: Vector3, th: Dictionary, seed_value: int) -> void:
	var stalk: Color = th.trunk
	var hi: Color = th.crown_hi
	for i in 4:
		var r := Kit.hash2(seed_value, i + 1)
		var ang := TAU * i / 4.0 + Kit.hash2(seed_value, 9) * 2.0
		var p := at + Vector3(cos(ang), 0, sin(ang)) * (0.16 + 0.12 * r)
		var joint := 0.34 + r * 0.08
		var tint := stalk.lerp(hi, 0.3 * r)
		for k in 5:
			var y := k * joint
			b.cone(p, y, y + joint - 0.02, 0.055, 0.05, 6, Color(tint.darkened(0.12), k * 0.08), Color(tint, k * 0.08 + 0.08), false)
			b.cone(p, y + joint - 0.03, y + joint, 0.064, 0.064, 6, Color(tint.lightened(0.2), k * 0.08 + 0.08), Color(tint.lightened(0.2), k * 0.08 + 0.08))
		var leaf: Color = th.crown[(seed_value + i) % th.crown.size()]
		for k in 4:
			var a := ang + k * 1.7
			var y := joint * (2.6 + k * 0.7)
			b.blob(p + Vector3(cos(a) * 0.17, y, sin(a) * 0.17), Vector3(0.22, 0.09, 0.22), Color(leaf.darkened(0.08), 0.5), Color(leaf.lerp(hi, 0.45), 0.8), seed_value + i * 7 + k, 0.3, 0)


static func _add_crystals(b: Kit.Builder, at: Vector3, th: Dictionary, seed_value: int) -> void:
	var hi: Color = th.crown_hi
	for i in 5:
		var r := Kit.hash2(seed_value, i + 1)
		var ang := TAU * i / 4.0 + Kit.hash2(seed_value, 9) * 3.0
		var middle := i == 4
		var p := at if middle else at + Vector3(cos(ang), 0, sin(ang)) * 0.27
		var h := (1.25 + r * 0.5) if middle else (0.45 + r * 0.45)
		var wide := 0.2 if middle else 0.12
		var col: Color = th.crown[(seed_value + i) % th.crown.size()]
		b.cone(p, 0.0, h * 0.72, wide * 0.75, wide, 6, Color(col.darkened(0.3), 0.0), Color(col, 0.0), false, false, r * 2.0)
		b.cone(p, h * 0.72, h, wide, 0.0, 6, Color(col.lerp(hi, 0.35), 0.0), Color(hi, 0.0), true, false, r * 2.0)


static func _add_star_tree(b: Kit.Builder, at: Vector3, th: Dictionary, seed_value: int) -> void:
	var r1 := Kit.hash2(seed_value, 1)
	var trunk: Color = th.trunk
	var hi: Color = th.crown_hi
	b.cone(at, 0.0, 1.25, 0.1, 0.05, 6, trunk.darkened(0.1), trunk.lightened(0.1), false, false, r1 * 3.0)
	for i in 6:
		var r := Kit.hash2(seed_value, i + 3)
		var ang := i * 2.4 + r1 * 3.0
		var out := 0.0 if i == 5 else 0.3 - i * 0.02
		var p := at + Vector3(cos(ang) * out, 0.72 + i * 0.16, sin(ang) * out)
		var size := 0.17 + r * 0.06
		var col: Color = th.crown[(seed_value + i) % th.crown.size()]
		# A star is two pointed shapes stuck together at their wide ends.
		b.cone(p, 0.0, size, size * 0.85, 0.0, 5, Color(col, 0.6), Color(hi, 0.7), true, false, ang)
		b.cone(p, -size, 0.0, 0.0, size * 0.85, 5, Color(col.darkened(0.2), 0.5), Color(col, 0.6), false, false, ang)


static func _add_round_tree(b: Kit.Builder, at: Vector3, th: Dictionary, seed_value: int) -> void:
	var r1 := Kit.hash2(seed_value, 1)
	var r2 := Kit.hash2(seed_value, 2)
	var r3 := Kit.hash2(seed_value, 3)
	var crowns: Array = th.crown
	var trunk: Color = th.trunk
	var hi: Color = th.crown_hi
	var p := at + Vector3((r1 - 0.5) * 0.16, 0, (r2 - 0.5) * 0.16)
	var height := 0.85 + r3 * 0.5
	b.cone(p, 0.0, height, 0.12, 0.07, 6, trunk.darkened(0.15), trunk, false, false, r1 * 3.0)
	var sway := 0.5
	var c0: Color = crowns[seed_value % crowns.size()]
	var c1: Color = crowns[(seed_value + 1) % crowns.size()]
	b.blob(p + Vector3(0, height + 0.25, 0), Vector3(0.52, 0.42, 0.52) * (0.9 + r2 * 0.25), Color(c0.darkened(0.12), sway), Color(c0.lerp(hi, 0.45), sway), seed_value * 3 + 1)
	b.blob(p + Vector3(0.24 * (r1 - 0.3), height + 0.68, 0.1 * (r3 - 0.5)), Vector3(0.38, 0.32, 0.38), Color(c1.darkened(0.05), sway + 0.3), Color(hi, sway + 0.3), seed_value * 3 + 2)
	if r3 > 0.45:
		b.blob(p + Vector3(-0.3, height + 0.42, 0.14), Vector3(0.28, 0.24, 0.28), Color(c1.darkened(0.1), sway), Color(c1.lerp(hi, 0.6), sway), seed_value * 3 + 3)


static func add_rock(b: Kit.Builder, at: Vector3, th: Dictionary, seed_value: int, size := 1.0) -> void:
	var a: Color = th.stone_a
	var lo: Color = th.stone_lo
	var r := Kit.hash2(seed_value, 9)
	b.blob(at + Vector3(0, 0.34 * size, 0), Vector3(0.45, 0.42, 0.42) * size, lo, a.lightened(0.05), seed_value, 0.2)
	b.blob(at + Vector3(0.24 * size * (r - 0.3), 0.14 * size, 0.26 * size), Vector3(0.2, 0.16, 0.2) * size, lo, a, seed_value + 5, 0.2, 0)


## Small things that grow on an empty cell (no collision): grass, flowers, pebbles.
static func add_tuft(b: Kit.Builder, at: Vector3, th: Dictionary, seed_value: int) -> void:
	var edge: Color = th.grass_edge
	var light: Color = (th.grass_a as Color).lightened(0.18)
	var n := 3 + seed_value % 3
	for i in n:
		var ang := TAU * Kit.hash2(seed_value, i) + i
		var off := Vector3(cos(ang), 0, sin(ang)) * (0.05 + 0.05 * Kit.hash2(seed_value, i + 10))
		var tip := at + off * 2.4 + Vector3(0, 0.13 + 0.09 * Kit.hash2(seed_value, i + 20), 0)
		var side := Vector3(-sin(ang), 0, cos(ang)) * 0.03
		b.tri(at + off - side, at + off + side, tip, Vector3(cos(ang), 0.4, sin(ang)), Color(edge, 0.0), Color(edge, 0.0), Color(light, 1.0))
		b.tri(at + off - side, at + off + side, tip, Vector3(-cos(ang), 0.4, -sin(ang)), Color(edge, 0.0), Color(edge, 0.0), Color(light, 1.0))


static func add_flower(b: Kit.Builder, at: Vector3, th: Dictionary, seed_value: int) -> void:
	var colors: Array = th.flowers
	var col: Color = colors[seed_value % colors.size()]
	var h := 0.1 + 0.08 * Kit.hash2(seed_value, 4)
	var stem: Color = th.grass_edge
	b.box(at + Vector3(-0.008, 0, -0.008), at + Vector3(0.008, h, 0.008), Color(stem, 0.6), Color(stem, 0.6), Color(stem, 0.0), false)
	b.blob(at + Vector3(0, h + 0.02, 0), Vector3(0.05, 0.035, 0.05), Color(col.darkened(0.1), 0.8), Color(col.lightened(0.2), 0.8), seed_value, 0.1, 0)


static func add_mushroom(b: Kit.Builder, at: Vector3, seed_value: int) -> void:
	var cap := Color("ff8f7a") if seed_value % 2 == 0 else Color("ffd27a")
	b.cone(at, 0.0, 0.09, 0.03, 0.025, 5, Color("fff3df"), Color("fff3df"))
	b.cone(at, 0.08, 0.15, 0.085, 0.0, 6, cap, cap.lightened(0.25))


## A small rock island for the far background.
static func islet(th: Dictionary, seed_value: int, haze: float) -> MeshInstance3D:
	var b := Kit.Builder.new()
	var fog: Color = th.fog
	var grass: Color = (th.grass_a as Color).lerp(fog, haze)
	var soil: Color = (th.soil_hi as Color).lerp(fog, haze)
	var root_c: Color = (th.root as Color).lerp(fog, haze)
	var r := 0.7 + Kit.hash2(seed_value, 1) * 0.9
	b.blob(Vector3(0, -0.5 * r, 0), Vector3(r, r * 0.75, r * 0.9), root_c, soil, seed_value, 0.22)
	b.cone(Vector3.ZERO, -0.05, 0.12, r * 0.95, r * 0.8, 9, grass.darkened(0.12), grass, true)
	b.cone(Vector3(0, -r * 0.8, 0), -r * 0.9, 0.0, 0.05, r * 0.5, 6, root_c, root_c.lerp(soil, 0.4), false)
	if seed_value % 3 != 0:
		var hazy := th.duplicate()
		var crowns: Array = []
		for c: Color in th.crown:
			crowns.append(c.lerp(fog, haze))
		hazy["crown"] = crowns
		hazy["crown_hi"] = (th.crown_hi as Color).lerp(fog, haze)
		hazy["trunk"] = (th.trunk as Color).lerp(fog, haze)
		add_tree(b, Vector3(0.1, 0.1, 0), hazy, seed_value)
	var mi := mesh_node(b, false)
	return mi
