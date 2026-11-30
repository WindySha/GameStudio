extends RefCounted
## Low-poly mesh toolkit: every model in the game is built from code with this.
##
##   const Kit = preload("res://scripts/art/mesh_kit.gd")
##   var b := Kit.Builder.new()
##   b.box(Vector3.ZERO, Vector3.ONE, Color.WHITE, Color.GRAY, Color.DIM_GRAY)
##   mesh_instance.mesh = b.commit()
##
## Colours are ordinary sRGB colours (the "world" shader converts them). The alpha of a
## vertex colour is not opacity: it says how much the vertex sways in the wind (0 = rigid).

static var _world_mat: ShaderMaterial
static var _glow_shader: Shader
static var _unit_quad: QuadMesh


## The one material shared by all opaque, vertex-coloured geometry.
static func world_material() -> ShaderMaterial:
	if _world_mat == null:
		_world_mat = ShaderMaterial.new()
		_world_mat.shader = load("res://shaders/world.gdshader")
	return _world_mat


## A soft additive light blob that always faces the camera.
static func glow(color: Color, size: float, strength := 1.0) -> MeshInstance3D:
	if _glow_shader == null:
		_glow_shader = load("res://shaders/glow.gdshader")
		_unit_quad = QuadMesh.new()
		_unit_quad.size = Vector2.ONE
	var mat := ShaderMaterial.new()
	mat.shader = _glow_shader
	mat.set_shader_parameter("tint", Color(color.r, color.g, color.b, strength))
	mat.set_shader_parameter("size", size)
	var mi := MeshInstance3D.new()
	mi.mesh = _unit_quad
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = size
	return mi


static func set_glow(mi: MeshInstance3D, color: Color, strength: float, size := -1.0) -> void:
	var mat: ShaderMaterial = mi.material_override
	mat.set_shader_parameter("tint", Color(color.r, color.g, color.b, strength))
	if size > 0.0:
		mat.set_shader_parameter("size", size)


## A plain lit material in one colour (for the smooth, rounded character parts).
static func flat_material(color: Color, emission := Color.BLACK, emission_energy := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	mat.metallic_specular = 0.0
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = emission_energy
	return mat


static func part(mesh: Mesh, mat: Material, pos := Vector3.ZERO, scale := Vector3.ONE, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = scale
	mi.rotation = rot
	return mi


static func hash2(x: int, z: int, salt := 0) -> float:
	var n := (x * 374761393 + z * 668265263 + salt * 1274126177) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
	return float((n ^ (n >> 16)) & 0xffff) / 65535.0


static func jitter(c: Color, amount: float, r: float) -> Color:
	var k := 1.0 + (r - 0.5) * 2.0 * amount
	return Color(clampf(c.r * k, 0.0, 1.0), clampf(c.g * k, 0.0, 1.0), clampf(c.b * k, 0.0, 1.0), c.a)


class Builder:
	var st: SurfaceTool
	var xf := Transform3D.IDENTITY
	var count := 0

	func _init() -> void:
		st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	func _v(p: Vector3, c: Color, n: Vector3) -> void:
		st.set_color(c)
		st.set_normal(n)
		st.add_vertex(xf * p)

	## Flat triangle; the corners may come in any order, "out" says which way it faces.
	func tri(a: Vector3, b: Vector3, c: Vector3, out: Vector3, ca: Color, cb := Color(-1, 0, 0), cc := Color(-1, 0, 0)) -> void:
		if cb.r < 0.0:
			cb = ca
		if cc.r < 0.0:
			cc = ca
		var n := (c - a).cross(b - a)
		if n.dot(out) < 0.0:
			var t := b
			b = c
			c = t
			var tc := cb
			cb = cc
			cc = tc
			n = -n
		n = (xf.basis * n).normalized()
		_v(a, ca, n)
		_v(b, cb, n)
		_v(c, cc, n)
		count += 1

	## Flat quad a-b-c-d (corners in order around the edge, either direction).
	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3, ca: Color, cb := Color(-1, 0, 0), cc := Color(-1, 0, 0), cd := Color(-1, 0, 0)) -> void:
		if cb.r < 0.0:
			cb = ca
		if cc.r < 0.0:
			cc = ca
		if cd.r < 0.0:
			cd = ca
		tri(a, b, c, out, ca, cb, cc)
		tri(a, c, d, out, ca, cc, cd)

	## Axis-aligned box from p0 to p1. Sides fade from side_hi (top edge) to side_lo.
	func box(p0: Vector3, p1: Vector3, top: Color, side_hi: Color, side_lo: Color, with_bottom := true, with_top := true) -> void:
		var a := Vector3(p0.x, p1.y, p0.z)
		var b := Vector3(p1.x, p1.y, p0.z)
		var c := Vector3(p1.x, p1.y, p1.z)
		var d := Vector3(p0.x, p1.y, p1.z)
		var e := Vector3(p0.x, p0.y, p0.z)
		var f := Vector3(p1.x, p0.y, p0.z)
		var g := Vector3(p1.x, p0.y, p1.z)
		var h := Vector3(p0.x, p0.y, p1.z)
		if with_top:
			quad(a, b, c, d, Vector3.UP, top)
		quad(d, c, g, h, Vector3.BACK, side_hi, side_hi, side_lo, side_lo)
		quad(b, a, e, f, Vector3.FORWARD, side_hi, side_hi, side_lo, side_lo)
		quad(c, b, f, g, Vector3.RIGHT, side_hi, side_hi, side_lo, side_lo)
		quad(a, d, h, e, Vector3.LEFT, side_hi, side_hi, side_lo, side_lo)
		if with_bottom:
			quad(e, f, g, h, Vector3.DOWN, side_lo)

	## Box with a chamfered top edge: reads much softer than a plain cube.
	func soft_box(p0: Vector3, p1: Vector3, bevel: float, top: Color, side_hi: Color, side_lo: Color, with_bottom := true) -> void:
		var y1 := p1.y - bevel
		box(p0, Vector3(p1.x, y1, p1.z), top, side_hi, side_lo, with_bottom, false)
		var a := Vector3(p0.x, y1, p0.z)
		var b := Vector3(p1.x, y1, p0.z)
		var c := Vector3(p1.x, y1, p1.z)
		var d := Vector3(p0.x, y1, p1.z)
		var a2 := Vector3(p0.x + bevel, p1.y, p0.z + bevel)
		var b2 := Vector3(p1.x - bevel, p1.y, p0.z + bevel)
		var c2 := Vector3(p1.x - bevel, p1.y, p1.z - bevel)
		var d2 := Vector3(p0.x + bevel, p1.y, p1.z - bevel)
		var edge := top.lerp(side_hi, 0.45)
		quad(a2, b2, c2, d2, Vector3.UP, top)
		quad(d, c, c2, d2, Vector3(0, 1, 1), edge)
		quad(b, a, a2, b2, Vector3(0, 1, -1), edge)
		quad(c, b, b2, c2, Vector3(1, 1, 0), edge)
		quad(a, d, d2, a2, Vector3(-1, 1, 0), edge)

	## Prism / cone around the Y axis: "sides" faces, radius r0 at y0 and r1 at y1.
	func cone(center: Vector3, y0: float, y1: float, r0: float, r1: float, sides: int, c0: Color, c1: Color, cap_top := true, cap_bottom := false, twist := 0.0) -> void:
		for i in sides:
			var a0 := TAU * float(i) / sides + twist
			var a1 := TAU * float(i + 1) / sides + twist
			var p00 := center + Vector3(cos(a0) * r0, y0, sin(a0) * r0)
			var p01 := center + Vector3(cos(a1) * r0, y0, sin(a1) * r0)
			var p10 := center + Vector3(cos(a0) * r1, y1, sin(a0) * r1)
			var p11 := center + Vector3(cos(a1) * r1, y1, sin(a1) * r1)
			var am := (a0 + a1) * 0.5
			var out := Vector3(cos(am), 0.3, sin(am))
			var shade := 0.9 + 0.1 * cos(am - 0.9)
			var k0 := Color(c0.r * shade, c0.g * shade, c0.b * shade, c0.a)
			var k1 := Color(c1.r * shade, c1.g * shade, c1.b * shade, c1.a)
			if r1 > 0.0001:
				quad(p00, p01, p11, p10, out, k0, k0, k1, k1)
			else:
				tri(p00, p01, center + Vector3(0, y1, 0), out, k0, k0, k1)
			if cap_top and r1 > 0.0001:
				tri(center + Vector3(0, y1, 0), p10, p11, Vector3.UP, c1)
			if cap_bottom:
				tri(center + Vector3(0, y0, 0), p00, p01, Vector3.DOWN, c0)

	## Faceted blob (a jittered icosphere): tree crowns, bushes, rocks, clouds.
	## c_lo is the colour at the bottom, c_hi at the top; "noise" pushes corners in and out.
	func blob(center: Vector3, radius: Vector3, c_lo: Color, c_hi: Color, seed_value := 0, noise := 0.14, detail := 1) -> void:
		var t := (1.0 + sqrt(5.0)) / 2.0
		var verts: Array[Vector3] = [
			Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
			Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
			Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1),
		]
		var faces: Array = [
			[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11],
			[1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
			[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9],
			[4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1],
		]
		for i in verts.size():
			verts[i] = verts[i].normalized()
		for _d in detail:
			var next: Array = []
			var cache := {}
			for f in faces:
				var m := [0, 0, 0]
				for e in 3:
					var i0: int = f[e]
					var i1: int = f[(e + 1) % 3]
					var key := Vector2i(mini(i0, i1), maxi(i0, i1))
					if not cache.has(key):
						verts.append(((verts[i0] + verts[i1]) * 0.5).normalized())
						cache[key] = verts.size() - 1
					m[e] = cache[key]
				next.append([f[0], m[0], m[2]])
				next.append([f[1], m[1], m[0]])
				next.append([f[2], m[2], m[1]])
				next.append([m[0], m[1], m[2]])
			faces = next
		var pts: Array[Vector3] = []
		for i in verts.size():
			var k := 1.0 + (Kit_hash(i, seed_value) - 0.5) * 2.0 * noise
			pts.append(Vector3(verts[i].x * radius.x, verts[i].y * radius.y, verts[i].z * radius.z) * k)
		for fi in faces.size():
			var f: Array = faces[fi]
			var a := pts[f[0]]
			var b := pts[f[1]]
			var c := pts[f[2]]
			var mid := (a + b + c) / 3.0
			var h := clampf(mid.y / maxf(radius.y, 0.001) * 0.5 + 0.5, 0.0, 1.0)
			var col := c_lo.lerp(c_hi, h)
			var j := 1.0 + (Kit_hash(fi, seed_value + 77) - 0.5) * 0.12
			col = Color(clampf(col.r * j, 0, 1), clampf(col.g * j, 0, 1), clampf(col.b * j, 0, 1), c_lo.a + (c_hi.a - c_lo.a) * h)
			tri(center + a, center + b, center + c, mid, col)

	static func Kit_hash(i: int, salt: int) -> float:
		var n := (i * 374761393 + salt * 668265263 + 1013904223) & 0x7fffffff
		n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
		return float((n ^ (n >> 16)) & 0xffff) / 65535.0

	func commit(material: Material = null) -> ArrayMesh:
		var mesh := st.commit()
		if mesh == null:
			mesh = ArrayMesh.new()
		if mesh.get_surface_count() > 0:
			mesh.surface_set_material(0, material)
		return mesh
