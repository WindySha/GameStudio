extends Node3D
## Shows one island. Builds every model from a simulation (sim.gd) and then keeps them
## in step with it, frame by frame. Knows nothing about rules or input: the play screen
## runs the simulation and tells this view what the spirit is pointing at.

const Sim = preload("res://scripts/sim/sim.gd")
const Kit = preload("res://scripts/art/mesh_kit.gd")
const Pal = preload("res://scripts/art/palette.gd")
const Props = preload("res://scripts/view/props.gd")
const Fox = preload("res://scripts/view/fox_rig.gd")
const CritterRig = preload("res://scripts/view/critter_rig.gd")

## Extra "kinds" for things the spirit can touch (the others are Sim.K_STONE etc.).
const K_MIRROR := 10
const K_VALVE := 11
const K_FOX := 12

const PITCH := 0.72
const PITCH_MIN := 0.5
const PITCH_MAX := 1.2
const FOV := 30.0
## How quickly the view answers, as the rate of a critically damped spring (it never jumps
## and never swings past its goal): under a finger, gliding by itself, and the distance.
const FOLLOW_RATE := 52.0
const GLIDE_RATE := 7.0
const ZOOM_OUT_RATE := 11.0
const ZOOM_IN_RATE := 5.0
## Let go this close to a square view (radians), the island clicks into place.
const SETTLE_REACH := 0.26
## The painted sky slides sideways as the view turns: one full turn is this far in the
## sky's own units (a whole number of star cells, so the stars come round again).
const SKY_PERIOD := 540.0 / 46.0

var sim: Sim
var th: Dictionary
var camera: Camera3D
var fox: Node3D
## Where the spirit's light wants to be, and whether it is busy holding something.
var spirit_goal := Vector3.ZERO
var spirit_busy := false
## The thing under the pointer (kind, index), drawn brighter. -1 = nothing.
var hover_kind := -1
var hover_index := -1
## Screen area (in viewport fractions) the island must fit into: left, top, right, bottom.
var safe := Rect2(0.05, 0.12, 0.9, 0.8)
## True for the title screen: the camera drifts slowly round the island.
var showcase := false
## From where the player looks at the island. yaw 0 is the front (the side the island was
## drawn for); a quarter turn more looks from the right-hand side, and so on round.
## pitch is how steeply the view looks down.
var yaw := 0.0
var pitch := PITCH

var _stones: Array[Node3D] = []
var _plates: Array[Node3D] = []
var _pillars: Array[Node3D] = []
var _bridges: Array[Node3D] = []
var _mirrors: Array[Node3D] = []
var _receptors: Array[Node3D] = []
var _receptor_open := PackedFloat32Array()
var _critters: Array[Node3D] = []
var _critter_prev: Array[Vector2] = []
var _lilies: Array[Node3D] = []
var _valves: Array[Node3D] = []
var _valve_turn := 0.0
var _springs: Array[Node3D] = []
## Seconds since each mushroom last threw somebody up (large = long ago).
var _spring_time := PackedFloat32Array()
## The two flowers of every pair, one after the other, and how wide awake each pair is.
var _flowers: Array[Node3D] = []
var _flower_awake := PackedFloat32Array()
## Counts down while the fox comes out of a flower.
var _warp := 0.0
var _dews: Array[Node3D] = []
var _dew_gone := PackedFloat32Array()
var _goal: Node3D
var _goal_lit := 0.0
var _water: Node3D
var _beams: Array[MeshInstance3D] = []
var _beam_ends: Array[MeshInstance3D] = []
var _orb: Node3D
var _orb_glow: MeshInstance3D
var _orb_core: MeshInstance3D
var _orb_pos := Vector3.ZERO
var _bursts: Array[CPUParticles3D] = []
var _backdrop_mat: ShaderMaterial
var _cam_target := Vector3.ZERO
var _cam_dist := 20.0
var _cam_target_speed := Vector3.ZERO
var _cam_dist_speed := 0.0
## Where the camera has to go for the island to fill the safe area (see _fit).
var _fit_target := Vector3.ZERO
var _fit_dist := 20.0
var _fit_for := Vector4.ZERO
var _yaw_goal := 0.0
var _pitch_goal := PITCH
var _yaw_speed := 0.0
var _pitch_speed := 0.0
## A finger (or a held key) has hold of the island right now.
var _view_held := false
var _view_size := Vector2.ZERO
var _t := 0.0
var _ghost := 0.0


func setup(level_sim: Sim) -> void:
	sim = level_sim
	th = Pal.theme(int(sim.data.get("chapter", 0)))
	_build_sky()
	_build_terrain()
	_build_objects()
	fox = Fox.new()
	fox.lantern_power = th.lantern_light
	add_child(fox)
	_build_orb()
	# A soft dark rim over the 3D picture, under the menus.
	var layer := CanvasLayer.new()
	layer.layer = -1
	add_child(layer)
	var rim := ColorRect.new()
	rim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rim_mat := ShaderMaterial.new()
	rim_mat.shader = load("res://shaders/vignette.gdshader")
	var rim_col: Color = (th.sky_top as Color).darkened(0.72)
	rim_mat.set_shader_parameter("tint", Color(rim_col.r, rim_col.g, rim_col.b, 0.3 if float(th.stars) < 0.5 else 0.45))
	rim.material = rim_mat
	layer.add_child(rim)
	_sync(0.0, true)


# ----------------------------------------------------------------- sky, light, camera

func _build_sky() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = th.sky_low
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = th.ambient
	env.ambient_light_energy = th.ambient_energy
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_color = th.light
	sun.light_energy = th.light_energy
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.8
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 70.0
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 1.0
	add_child(sun)
	sun.look_at_from_position(-(th.light_dir as Vector3).normalized() * 30.0, Vector3.ZERO)

	camera = Camera3D.new()
	camera.fov = FOV
	camera.near = 1.0
	camera.far = 260.0
	add_child(camera)
	camera.make_current()

	# The painted sky rides along with the camera, far away.
	var quad := QuadMesh.new()
	var far_d := 220.0
	var half := tan(deg_to_rad(FOV * 0.5)) * far_d
	quad.size = Vector2(half * 2.0 * 2.6, half * 2.0)
	_backdrop_mat = ShaderMaterial.new()
	_backdrop_mat.shader = load("res://shaders/backdrop.gdshader")
	_backdrop_mat.set_shader_parameter("top_col", th.sky_top)
	_backdrop_mat.set_shader_parameter("mid_col", th.sky_mid)
	_backdrop_mat.set_shader_parameter("low_col", th.sky_low)
	_backdrop_mat.set_shader_parameter("sun_col", th.sun)
	_backdrop_mat.set_shader_parameter("sun_pos", Vector2((th.sun_pos as Vector2).x * 0.4 + 0.3, (th.sun_pos as Vector2).y))
	_backdrop_mat.set_shader_parameter("stars", th.stars)
	_backdrop_mat.set_shader_parameter("cloud_col", th.cloud_light)
	_backdrop_mat.set_shader_parameter("aspect", 2.6)
	var back := Kit.part(quad, _backdrop_mat, Vector3(0, 0, -far_d))
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	back.extra_cull_margin = 1000.0
	camera.add_child(back)

	# The sea of clouds below, in two drifting layers.
	var centre := Vector3(sim.w * 0.5, 0, sim.d * 0.5)
	for layer in 2:
		var plane := PlaneMesh.new()
		plane.size = Vector2(120, 120)
		var cm := ShaderMaterial.new()
		cm.shader = load("res://shaders/clouds.gdshader")
		cm.set_shader_parameter("light_col", th.cloud_light)
		cm.set_shader_parameter("shade_col", th.cloud_shade)
		cm.set_shader_parameter("cover", float(th.cloud_cover) + 0.07 * layer)
		cm.set_shader_parameter("scale", 0.13 + 0.07 * layer)
		cm.set_shader_parameter("speed", 0.018 + 0.014 * layer)
		cm.set_shader_parameter("radius", 58.0)
		cm.set_shader_parameter("opacity", 0.95 - 0.3 * layer)
		var sea := Kit.part(plane, cm, centre + Vector3(0, -5.2 + layer * 1.7, 0))
		sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(sea)

	# A few little islands far away give the place some depth.
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 + int(sim.data.get("number", 0)) * 13
	# They stay behind and below the island, small and hazy, so they never compete with it.
	for i in 7:
		var side := -1.0 if i % 2 == 0 else 1.0
		var far := rng.randf_range(0.0, 1.0)
		var isle := Props.islet(th, rng.randi() % 1000, 0.45 + far * 0.35)
		var x := centre.x + side * (sim.w * 0.5 + rng.randf_range(4.0, 11.0) + far * 8.0)
		if i >= 5:
			x = centre.x + rng.randf_range(-sim.w * 0.7, sim.w * 0.7)
		isle.position = Vector3(x, rng.randf_range(-5.0, -0.5) - far * 2.0, centre.z - sim.d * 0.5 - rng.randf_range(5.0, 12.0) - far * 16.0 - (10.0 if i >= 5 else 0.0))
		isle.scale = Vector3.ONE * rng.randf_range(1.0, 2.0)
		isle.rotation.y = rng.randf_range(0, TAU)
		add_child(isle)
	# A few more on the other sides, far out and low: from the front they hide below the
	# picture, and they come into view when the player turns the island round.
	var reach := maxf(sim.w, sim.d) * 0.5
	for i in 6:
		var far := rng.randf_range(0.0, 1.0)
		var angle := lerpf(-1.25, 1.25, (i + rng.randf_range(0.2, 0.8)) / 6.0)
		var radius := reach + rng.randf_range(18.0, 26.0) + far * 16.0
		var isle := Props.islet(th, rng.randi() % 1000, 0.5 + far * 0.3)
		isle.position = centre + Vector3(sin(angle) * radius, rng.randf_range(-8.0, -4.5) - far * 2.0, cos(angle) * radius)
		isle.scale = Vector3.ONE * rng.randf_range(0.9, 1.6)
		isle.rotation.y = rng.randf_range(0, TAU)
		add_child(isle)

	# Light motes in the air: pollen by day, fireflies at night.
	var motes := CPUParticles3D.new()
	motes.amount = 26
	motes.lifetime = 9.0
	motes.preprocess = 9.0
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(sim.w * 0.6, 1.6, sim.d * 0.6)
	motes.position = centre + Vector3(0, sim.top_y * 0.5 + 1.6, 0)
	motes.gravity = Vector3(0.03, 0.02, 0)
	motes.initial_velocity_min = 0.05
	motes.initial_velocity_max = 0.18
	motes.spread = 180.0
	motes.scale_amount_min = 0.5
	motes.scale_amount_max = 1.2
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.add_point(0.25, Color(1, 1, 1, 1))
	fade.add_point(0.75, Color(1, 1, 1, 1))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0))
	motes.color_ramp = fade
	var mote_quad := QuadMesh.new()
	mote_quad.size = Vector2(0.22, 0.22)
	var mote_mat := ShaderMaterial.new()
	mote_mat.shader = load("res://shaders/mote.gdshader")
	var mote_col: Color = Color("fff3b0") if float(th.stars) < 0.5 else Color("b9ffd8")
	mote_mat.set_shader_parameter("tint", Color(mote_col.r, mote_col.g, mote_col.b, 0.55 if float(th.stars) < 0.5 else 1.0))
	mote_quad.material = mote_mat
	motes.mesh = mote_quad
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(motes)


## Places the camera so that the whole island fits into the safe part of the screen.
func fit_camera(view_size: Vector2) -> void:
	_view_size = view_size
	_fit()
	_cam_target = _fit_target
	_cam_dist = _fit_dist
	_cam_target_speed = Vector3.ZERO
	_cam_dist_speed = 0.0
	_place_camera()


## The three directions of a view: towards the camera, to the right and up on the screen.
static func view_axes(a: float, p: float) -> Array[Vector3]:
	return [Vector3(sin(a) * cos(p), sin(p), cos(a) * cos(p)), Vector3(cos(a), 0, -sin(a)), Vector3(-sin(a) * sin(p), cos(p), -cos(a) * sin(p))]


## Works out how far away the camera has to be, and what it has to look at, so that the
## island fills the safe area when seen from the current yaw and pitch.
func _fit() -> void:
	var now := Vector4(yaw, pitch, _view_size.x, _view_size.y)
	if now == _fit_for:
		return
	_fit_for = now
	var fit := _fit_into(safe)
	# Seen along its length an island is narrow on the screen, well clear of the buttons
	# in the corners: then it may grow into the margins at the top and the bottom.
	var narrow := 1.0 - smoothstep(0.34, 0.5, float(fit[2]))
	if narrow > 0.0:
		var top := lerpf(safe.position.y, 0.05, narrow)
		var bottom := lerpf(safe.end.y, 0.95, narrow)
		fit = _fit_into(Rect2(safe.position.x, top, safe.size.x, bottom - top))
	_fit_target = fit[0]
	_fit_dist = clampf(float(fit[1]), 8.0, 90.0)


## [what to look at, from how far, how wide the island then is (1 = the whole screen)]
## to fill a part of the screen (in viewport fractions) with the island.
func _fit_into(area: Rect2) -> Array:
	var aspect := _view_size.x / maxf(_view_size.y, 1.0)
	var lo := Vector3(0, 0, 0)
	var hi := Vector3(sim.w, sim.top_y + 1.6, sim.d)
	var corners: Array[Vector3] = []
	for i in 8:
		corners.append(Vector3(hi.x if i & 1 else lo.x, hi.y if i & 2 else lo.y, hi.z if i & 4 else lo.z))
	var axes := view_axes(yaw, pitch)
	var dir := axes[0]
	var right := axes[1]
	var up := axes[2]
	var target := (lo + hi) * 0.5
	var tan_h := tan(deg_to_rad(FOV * 0.5))
	var dist := 20.0
	var width := 1.0
	# The area in normalised device coordinates (-1..1, y up).
	var sx0 := area.position.x * 2.0 - 1.0
	var sx1 := area.end.x * 2.0 - 1.0
	var sy1 := 1.0 - area.position.y * 2.0
	var sy0 := 1.0 - area.end.y * 2.0
	for _pass in 12:
		var cam := target + dir * dist
		var x0 := INF
		var x1 := -INF
		var y0 := INF
		var y1 := -INF
		for c in corners:
			var rel := c - cam
			var depth := -rel.dot(dir)
			var nx := rel.dot(right) / (depth * tan_h * aspect)
			var ny := rel.dot(up) / (depth * tan_h)
			x0 = minf(x0, nx)
			x1 = maxf(x1, nx)
			y0 = minf(y0, ny)
			y1 = maxf(y1, ny)
		var need := maxf((x1 - x0) / (sx1 - sx0), (y1 - y0) / (sy1 - sy0))
		dist *= lerpf(1.0, need, 0.9)
		width = (x1 - x0) * 0.5 / maxf(need, 0.001)
		# Slide the target so the island sits in the middle of the area.
		var off_x := ((x0 + x1) - (sx0 + sx1)) * 0.5
		var off_y := ((y0 + y1) - (sy0 + sy1)) * 0.5
		target += right * off_x * dist * tan_h * aspect + up * off_y * dist * tan_h
	return [target, dist, width]


func _place_camera() -> void:
	var a := yaw
	if showcase:
		a += sin(_t * 0.12) * 0.22
	elif sim != null:
		# A tiny lean with the fox makes the island feel like a model on a table.
		var right := Vector3(cos(yaw), 0, -sin(yaw))
		var across := absf(right.x) * sim.w + absf(right.z) * sim.d
		var off := (sim.hero.pos - Vector3(sim.w * 0.5, 0, sim.d * 0.5)).dot(right)
		a += clampf(off / maxf(across, 1.0), -0.5, 0.5) * 0.05
	camera.position = _cam_target + view_axes(a, pitch)[0] * _cam_dist
	camera.look_at(_cam_target, Vector3.UP)
	if _backdrop_mat != null:
		_backdrop_mat.set_shader_parameter("turn", a * SKY_PERIOD / TAU)
		_backdrop_mat.set_shader_parameter("tilt", (pitch - PITCH) * 0.6)


# ----------------------------------------------------------------- turning the view

## One step of a critically damped spring: [where it is now, how fast it moves].
static func ease_to(at: float, speed: float, goal: float, rate: float, delta: float) -> Vector2:
	var off := at - goal
	var push := (speed + rate * off) * delta
	var fade := exp(-rate * delta)
	return Vector2(goal + (off + push) * fade, (speed - rate * push) * fade)


## Turns the view: a finger (or a held key) pulling the island round. Until let_go() the
## view stays right behind the finger.
func turn_by(d_yaw: float, d_pitch: float) -> void:
	_yaw_goal += d_yaw
	_pitch_goal = clampf(_pitch_goal + d_pitch, PITCH_MIN, PITCH_MAX)
	_view_held = true


## The finger takes hold of the island: whatever it was gliding to, it stops here.
func take_hold() -> void:
	_yaw_goal = yaw
	_pitch_goal = pitch
	_yaw_speed = 0.0
	_pitch_speed = 0.0
	_view_held = true


## Let go of the view. It runs on a little, as fast as the finger was moving, and comes to
## rest by itself; when that is nearly square to the island it clicks into place, so that
## "up" on the stick runs straight along the tiles.
func let_go() -> void:
	if not _view_held:
		return
	_view_held = false
	_yaw_goal = yaw + _yaw_speed / GLIDE_RATE
	_pitch_goal = clampf(pitch + _pitch_speed / GLIDE_RATE, PITCH_MIN, PITCH_MAX)
	var q := PI * 0.5
	var near := roundf(_yaw_goal / q) * q
	if absf(near - _yaw_goal) < SETTLE_REACH:
		_yaw_goal = near


## Glides on to the next square view of the island (way = 1 or -1) at the usual height.
func turn_quarter(way: int) -> void:
	var q := PI * 0.5
	var n: float
	if way > 0:
		n = floorf(_yaw_goal / q + 0.0001) + 1.0
		# Nearly there already: go one further, so that a press always turns a good bit.
		if n * q - _yaw_goal < 0.35:
			n += 1.0
	else:
		n = ceilf(_yaw_goal / q - 0.0001) - 1.0
		if _yaw_goal - n * q < 0.35:
			n -= 1.0
	_yaw_goal = n * q
	_pitch_goal = PITCH
	_view_held = false


## Glides back to the front view, the short way round.
func reset_view() -> void:
	_yaw_goal = roundf(_yaw_goal / TAU) * TAU
	_pitch_goal = PITCH
	_view_held = false


## Sets the view outright (for tests and pictures).
func set_view(to_yaw: float, to_pitch: float) -> void:
	_yaw_goal = to_yaw
	_pitch_goal = clampf(to_pitch, PITCH_MIN, PITCH_MAX)
	yaw = _yaw_goal
	pitch = _pitch_goal
	_yaw_speed = 0.0
	_pitch_speed = 0.0
	_view_held = false
	if _view_size != Vector2.ZERO:
		fit_camera(_view_size)


func is_turning() -> bool:
	return absf(yaw - _yaw_goal) > 0.001 or absf(pitch - _pitch_goal) > 0.001


## A push on the stick (x to the right, y down the screen) as a direction on the island
## (x, z): "up" always walks away from the player, wherever they look from.
func stick_to_world(v: Vector2) -> Vector2:
	return Vector2(v.x * cos(yaw) + v.y * sin(yaw), -v.x * sin(yaw) + v.y * cos(yaw))


# ----------------------------------------------------------------- terrain

func _vis_h(x: int, z: int) -> float:
	if not sim.in_map(x, z):
		return 0.0
	var h := sim.height[x + z * sim.w]
	if h > 0:
		return float(h)
	var p := sim.pillar_at(Vector2i(x, z))
	if p != null and mini(p.y_off, p.y_on) > 0:
		return float(mini(p.y_off, p.y_on)) - 0.04
	return 0.0


func _build_terrain() -> void:
	var w := sim.w
	var d := sim.d
	# How far each cell is from the rim of the island: the middle hangs deepest.
	var rim := PackedInt32Array()
	rim.resize(w * d)
	for z in d:
		for x in w:
			var best := 4
			for dz in range(-3, 4):
				for dx in range(-3, 4):
					if _vis_h(x + dx, z + dz) <= 0.0:
						best = mini(best, maxi(absi(dx), absi(dz)))
			rim[x + z * w] = best
	var seed_base := int(sim.data.get("number", 0)) * 101
	var b := Kit.Builder.new()
	var deco := Kit.Builder.new()
	var soil_hi: Color = th.soil_hi
	var soil_lo: Color = th.soil_lo
	var root_c: Color = th.root
	var bottoms := PackedFloat32Array()
	bottoms.resize(w * d)
	for z in d:
		for x in w:
			bottoms[x + z * w] = -(0.45 + 0.75 * (rim[x + z * w] - 1) + 0.9 * Kit.hash2(x, z, seed_base + 3))
	var occupied := _occupied_cells()
	for z in d:
		for x in w:
			var h := _vis_h(x, z)
			if h <= 0.0:
				continue
			var r := Kit.hash2(x, z, seed_base)
			var is_socket := sim.height[x + z * w] == 0
			var is_basin := sim.basin[x + z * w] == 1
			var top: Color = th.grass_a if (x + z) % 2 == 0 else th.grass_b
			var edge: Color = th.grass_edge
			if is_basin:
				top = th.get("bed_a", Color("e8d9a8")) if (x + z) % 2 == 0 else th.get("bed_b", Color("dfcf9c"))
				edge = top.darkened(0.12)
			elif is_socket:
				top = (th.stone_lo as Color).darkened(0.15)
				edge = th.stone_lo
			top = Kit.jitter(top, 0.045, r)
			var bottom := bottoms[x + z * w]
			# Grass cap with a small chamfer, so every cell reads as one tile.
			b.soft_box(Vector3(x, h - 0.16, z), Vector3(x + 1, h, z + 1), 0.035, top, top.darkened(0.07), edge, false)
			# Earth walls wherever the neighbour is lower.
			var neighbours := [[1, 0, Vector3.RIGHT], [-1, 0, Vector3.LEFT], [0, 1, Vector3.BACK], [0, -1, Vector3.FORWARD]]
			for nb: Array in neighbours:
				var nx: int = x + nb[0]
				var nz: int = z + nb[1]
				var nh := _vis_h(nx, nz)
				var low := nh
				if nh <= 0.0:
					low = bottom
				elif nh >= h:
					# Below ground the deeper column still shows a bit of wall.
					var nbottom := bottoms[nx + nz * w]
					if bottom < nbottom - 0.01:
						_wall(b, x, z, nb[2], nbottom, bottom, h, soil_hi, soil_lo, root_c)
					continue
				_wall(b, x, z, nb[2], h - 0.16, low, h, soil_hi, soil_lo, root_c)
			b.quad(Vector3(x, bottom, z), Vector3(x + 1, bottom, z), Vector3(x + 1, bottom, z + 1), Vector3(x, bottom, z + 1), Vector3.DOWN, root_c.darkened(0.2))

			# What grows here.
			var mark := sim.mark_at(x, z)
			var centre := Vector3(x + 0.5, h, z + 0.5)
			if mark == "T":
				Props.add_tree(deco, centre, th, x * 31 + z * 17 + seed_base)
			elif mark == "R":
				Props.add_rock(deco, centre, th, x * 13 + z * 7 + seed_base, 1.15)
			elif not is_basin and not is_socket and not occupied.has(Vector2i(x, z)):
				var n := 1 + int(r * 3.0)
				for i in n:
					var kind := Kit.hash2(x * 5 + i, z * 3, seed_base + 8)
					var at := Vector3(x + 0.12 + 0.76 * Kit.hash2(x, z, seed_base + 20 + i), h, z + 0.12 + 0.76 * Kit.hash2(x, z, seed_base + 40 + i))
					if kind < 0.5:
						Props.add_tuft(deco, at, th, x * 7 + z * 11 + i + seed_base)
					elif kind < 0.72:
						Props.add_flower(deco, at, th, x * 3 + z * 5 + i + seed_base)
					elif kind < 0.78:
						Props.add_mushroom(deco, at, x + z + i + seed_base)
					elif kind < 0.82:
						Props.add_rock(deco, at, th, x + z * 3 + i, 0.16)
	add_child(Props.mesh_node(b))
	add_child(Props.mesh_node(deco))

	if sim.has_water:
		_build_water()


func _wall(b: Kit.Builder, x: int, z: int, out: Vector3, y_top: float, y_low: float, h: float, soil_hi: Color, soil_lo: Color, root_c: Color) -> void:
	# One strip per block of height: the faint bands make heights easy to count.
	var y := y_top
	while y > y_low + 0.001:
		var y2 := maxf(floorf(y - 0.001), y_low)
		var c_top := _soil(y, h, soil_hi, soil_lo, root_c)
		var c_low := _soil(y2, h, soil_hi, soil_lo, root_c)
		if int(floorf(y - 0.001)) % 2 == 0:
			c_top = c_top.lightened(0.05)
			c_low = c_low.lightened(0.05)
		var a: Vector3
		var c: Vector3
		if out == Vector3.RIGHT:
			a = Vector3(x + 1, y, z + 1)
			c = Vector3(x + 1, y, z)
		elif out == Vector3.LEFT:
			a = Vector3(x, y, z)
			c = Vector3(x, y, z + 1)
		elif out == Vector3.BACK:
			a = Vector3(x, y, z + 1)
			c = Vector3(x + 1, y, z + 1)
		else:
			a = Vector3(x + 1, y, z)
			c = Vector3(x, y, z)
		var drop := Vector3(0, y2 - y, 0)
		b.quad(a, c, c + drop, a + drop, out, c_top, c_top, c_low, c_low)
		y = y2


func _soil(y: float, h: float, hi: Color, lo: Color, root_c: Color) -> Color:
	if y >= 0.0:
		return hi.lerp(lo, clampf((h - y) / 3.2, 0.0, 1.0))
	var at_zero := hi.lerp(lo, clampf(h / 3.2, 0.0, 1.0))
	return at_zero.lerp(root_c, clampf(-y / 1.6, 0.0, 1.0))


## Cells that must stay free of flowers and grass (something stands or lands there).
func _occupied_cells() -> Dictionary:
	var out := {}
	out[Vector2i(sim.start.x, sim.start.z)] = true
	out[Vector2i(sim.goal.x, sim.goal.z)] = true
	for p in sim.plates:
		out[p.cell] = true
	for s in sim.stones:
		for n in s.path:
			if sim.height_at(n.x, n.z) == n.y:
				out[Vector2i(n.x, n.z)] = true
	for c in sim.critters:
		for cell in c.path:
			out[cell] = true
	for sp in sim.springs:
		out[sp.cell] = true
	for po in sim.portals:
		for cell in po.cells:
			out[cell] = true
	for bx in sim.boxes:
		if bx.kind == Sim.K_BLOCK:
			out[Vector2i(floori(bx.lo.x), floori(bx.lo.z))] = true
	return out


func _build_water() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := sim.w
	for z in sim.d:
		for x in w:
			if sim.basin[x + z * w] == 0:
				continue
			var corners := [Vector2i(x, z), Vector2i(x + 1, z), Vector2i(x + 1, z + 1), Vector2i(x, z + 1)]
			var shore := []
			for c: Vector2i in corners:
				# A corner is "shore" when one of the four cells around it is not water.
				var dry := false
				for dz in [-1, 0]:
					for dx in [-1, 0]:
						if not sim.is_basin(c.x + dx, c.y + dz):
							dry = true
				shore.append(1.0 if dry else 0.0)
			for i: int in [0, 1, 2, 0, 2, 3]:
				st.set_normal(Vector3.UP)
				st.set_uv2(Vector2(shore[i], 0))
				st.add_vertex(Vector3(corners[i].x, 0, corners[i].y))
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/water.gdshader")
	mat.set_shader_parameter("deep_col", th.water_deep)
	mat.set_shader_parameter("shallow_col", th.water_shallow)
	_water = Node3D.new()
	add_child(_water)
	var sheet := MeshInstance3D.new()
	sheet.mesh = st.commit()
	sheet.material_override = mat
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_water.add_child(sheet)

	# Where the lake reaches the rim of the island it spills over the edge.
	var falls := SurfaceTool.new()
	falls.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	var drop := 5.5
	for z in sim.d:
		for x in w:
			if sim.basin[x + z * w] == 0:
				continue
			var sides := [[1, 0, Vector3(x + 1, 0, z + 1), Vector3(x + 1, 0, z)], [-1, 0, Vector3(x, 0, z), Vector3(x, 0, z + 1)],
				[0, 1, Vector3(x, 0, z + 1), Vector3(x + 1, 0, z + 1)], [0, -1, Vector3(x + 1, 0, z), Vector3(x, 0, z)]]
			for side: Array in sides:
				var nx: int = x + side[0]
				var nz: int = z + side[1]
				if sim.is_basin(nx, nz) or _vis_h(nx, nz) > 0.0:
					continue
				any = true
				var a: Vector3 = side[2]
				var b: Vector3 = side[3]
				var out := Vector3(side[0], 0, side[1])
				var u0 := float(x + z)
				var pts := [a, b, b + Vector3(0, -drop, 0), a + Vector3(0, -drop, 0)]
				var uvs := [Vector2(u0, 0), Vector2(u0 + 1.0, 0), Vector2(u0 + 1.0, 1), Vector2(u0, 1)]
				for i: int in [0, 1, 2, 0, 2, 3]:
					falls.set_normal(out)
					falls.set_uv(uvs[i])
					falls.add_vertex(pts[i] + out * 0.02)
	if any:
		var fall_mat := ShaderMaterial.new()
		fall_mat.shader = load("res://shaders/waterfall.gdshader")
		fall_mat.set_shader_parameter("water_col", th.water_shallow)
		var curtain := MeshInstance3D.new()
		curtain.mesh = falls.commit()
		curtain.material_override = fall_mat
		curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_water.add_child(curtain)


# ----------------------------------------------------------------- things

func _build_objects() -> void:
	for s in sim.stones:
		add_child(Props.rail(s.path, s.twin >= 0))
		var node := Props.stone(th, s.twin >= 0)
		add_child(node)
		_stones.append(node)
	for p in sim.plates:
		var node := Props.plate(p.channel, p.toggle, th)
		node.position = Vector3(p.cell.x + 0.5, p.y, p.cell.y + 0.5)
		add_child(node)
		_plates.append(node)
	for p in sim.pillars:
		var low := mini(p.y_off, p.y_on)
		var high := maxi(p.y_off, p.y_on)
		var node := Props.pillar(p.channel, float(high - low) + (1.6 if low < 0 else 0.7), th)
		node.position = Vector3(p.cell.x + 0.5, p.top, p.cell.y + 0.5)
		add_child(node)
		_pillars.append(node)
	for b in sim.bridges:
		var node := Props.bridge(b.arms, th)
		node.position = Vector3(b.pivot.x + 0.5, b.y, b.pivot.y + 0.5)
		add_child(node)
		_bridges.append(node)
	for m in sim.mirrors:
		var node := Props.mirror(th)
		node.position = Vector3(m.cell.x, m.y, m.cell.y)
		node.get_node("Panel").rotation.y = PI / 4 if m.state == 0 else -PI / 4
		add_child(node)
		_mirrors.append(node)
	for e in sim.emitters:
		var node := Props.emitter(e.dir, th)
		node.position = Vector3(e.cell.x, e.y, e.cell.y)
		add_child(node)
	for r in sim.receptors:
		var node := Props.receptor(r.channel, th)
		node.position = Vector3(r.cell.x, r.y, r.cell.y)
		add_child(node)
		_receptors.append(node)
		_receptor_open.append(1.0 if r.lit else 0.0)
	for c in sim.critters:
		var node := CritterRig.new()
		add_child(node)
		_critters.append(node)
		_critter_prev.append(c.xz())
	for l in sim.lilies:
		var node := Props.lily()
		node.position = Vector3(l.cell.x + 0.5, 0, l.cell.y + 0.5)
		add_child(node)
		_lilies.append(node)
	for v in sim.valves:
		var node := Props.valve(th)
		node.position = Vector3(v.cell.x, v.y, v.cell.y)
		add_child(node)
		_valves.append(node)
	for sp in sim.springs:
		var node := Props.spring()
		node.position = Vector3(sp.cell.x + 0.5, sp.y, sp.cell.y + 0.5)
		add_child(node)
		_springs.append(node)
		_spring_time.append(100.0)
	for po in sim.portals:
		for i in 2:
			var node := Props.portal(po.index)
			node.position = Vector3(po.cells[i].x + 0.5, po.y[i], po.cells[i].y + 0.5)
			add_child(node)
			_flowers.append(node)
		_flower_awake.append(1.0 if sim.portal_awake(po.index) else 0.0)
	for dw in sim.dews:
		var node := Props.dew()
		node.position = dw.pos
		add_child(node)
		_dews.append(node)
		_dew_gone.append(0.0)
	_goal = Props.star_lantern(th, int(sim.data.get("number", 0)) in [20, 60])
	_goal.position = Vector3(sim.goal.x + 0.5, sim.goal.y, sim.goal.z + 0.5)
	add_child(_goal)
	# Light beams: a pool of thin glowing bars.
	var core := Props.see_through(Color(1.0, 0.96, 0.8, 0.9), true)
	var sheath := Props.see_through(Color(1.0, 0.82, 0.45, 0.22), true)
	for i in 14:
		var bar := Props.box_node(Vector3(1, 1, 1), core)
		bar.add_child(Props.box_node(Vector3(1, 3.2, 3.2), sheath))
		bar.visible = false
		add_child(bar)
		_beams.append(bar)
		var spark := Kit.glow(Color("ffe9b0"), 0.8, 0.9)
		spark.visible = false
		add_child(spark)
		_beam_ends.append(spark)


func _build_orb() -> void:
	_orb = Node3D.new()
	add_child(_orb)
	_orb_glow = Kit.glow(Pal.SPIRIT, 1.3, 0.55)
	_orb.add_child(_orb_glow)
	_orb_core = Kit.glow(Color.WHITE, 0.34, 0.9)
	_orb.add_child(_orb_core)
	var trail := CPUParticles3D.new()
	trail.amount = 18
	trail.lifetime = 0.9
	trail.local_coords = false
	trail.gravity = Vector3(0, -0.25, 0)
	trail.initial_velocity_min = 0.05
	trail.initial_velocity_max = 0.25
	trail.spread = 180.0
	trail.scale_amount_min = 0.35
	trail.scale_amount_max = 0.8
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	trail.color_ramp = fade
	var quad := QuadMesh.new()
	quad.size = Vector2(0.16, 0.16)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/mote.gdshader")
	mat.set_shader_parameter("tint", Color(Pal.SPIRIT.r, Pal.SPIRIT.g, Pal.SPIRIT.b, 0.9))
	quad.material = mat
	trail.mesh = quad
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_orb.add_child(trail)
	_orb_pos = Vector3(sim.start.x + 0.5, sim.start.y + 1.0, sim.start.z + 0.5)
	spirit_goal = _orb_pos


# ----------------------------------------------------------------- every frame

func _process(delta: float) -> void:
	if sim == null:
		return
	_t += delta
	_glide(delta)
	_sync(delta, false)
	_place_camera()


## Moves the view towards its goals. Everything goes through the same kind of spring, so
## neither the turning nor the distance ever starts, stops or changes pace with a jerk.
func _glide(delta: float) -> void:
	var rate := FOLLOW_RATE if _view_held else GLIDE_RATE
	var y := ease_to(yaw, _yaw_speed, _yaw_goal, rate, delta)
	var p := ease_to(pitch, _pitch_speed, _pitch_goal, rate, delta)
	yaw = y.x
	_yaw_speed = y.y
	pitch = clampf(p.x, PITCH_MIN, PITCH_MAX)
	_pitch_speed = p.y
	if not _view_held and absf(yaw - _yaw_goal) < 0.0005 and absf(_yaw_speed) < 0.002:
		yaw = _yaw_goal
		_yaw_speed = 0.0
	if not _view_held and absf(pitch - _pitch_goal) < 0.0005 and absf(_pitch_speed) < 0.002:
		pitch = _pitch_goal
		_pitch_speed = 0.0
	var size := get_viewport().get_visible_rect().size
	if size != _view_size:
		fit_camera(size)
		return
	_fit()
	# Step back quickly (so the island never leaves the picture), come closer slowly.
	var zoom := ZOOM_OUT_RATE if _fit_dist > _cam_dist else ZOOM_IN_RATE
	var d := ease_to(_cam_dist, _cam_dist_speed, _fit_dist, zoom, delta)
	_cam_dist = d.x
	_cam_dist_speed = d.y
	for axis in 3:
		var t := ease_to(_cam_target[axis], _cam_target_speed[axis], _fit_target[axis], ZOOM_OUT_RATE, delta)
		_cam_target[axis] = t.x
		_cam_target_speed[axis] = t.y


func _glow_of(node: Node3D, kind: int, index: int, base: float) -> void:
	var halo: MeshInstance3D = node.get_node_or_null("Halo")
	if halo == null:
		return
	var level := base + 0.06 * sin(_t * 2.4 + index)
	if hover_kind == kind and hover_index == index:
		level = base + 0.42
	if sim.held_kind() == kind and sim.held_index() == index:
		level = base + 0.6
	# What happens to a stone happens to its twin.
	if kind == Sim.K_STONE and sim.stones[index].twin >= 0:
		var other: int = sim.stones[index].twin
		if sim.held_kind() == kind and sim.held_index() == other:
			level = base + 0.6
		elif hover_kind == kind and hover_index == other:
			level = maxf(level, base + 0.42)
	Kit.set_glow(halo, Pal.SPIRIT, level)


func _sync(delta: float, instant: bool) -> void:
	var k := 1.0 if instant else 1.0 - exp(-14.0 * delta)
	for i in _stones.size():
		var s: Sim.Stone = sim.stones[i]
		_stones[i].position = s.pos() + Vector3(0, sin(_t * 1.7 + i * 2.1) * 0.012, 0)
		_glow_of(_stones[i], Sim.K_STONE, i, 0.2)
	for i in _plates.size():
		var p: Sim.Plate = sim.plates[i]
		var top: Node3D = _plates[i].get_node("Top")
		top.position.y = lerpf(top.position.y, -0.055 if p.pressed else 0.0, k)
		if p.toggle:
			var lamp: MeshInstance3D = _plates[i].get_node("Lamp")
			Kit.set_glow(lamp, Pal.CHANNELS[p.channel], 0.7 if p.on else 0.0)
	for i in _pillars.size():
		_pillars[i].position.y = sim.pillars[i].top
	for i in _bridges.size():
		var b: Sim.Bridge = sim.bridges[i]
		_bridges[i].rotation.y = -b.shown_rot() * PI * 0.5
	for i in _mirrors.size():
		var m: Sim.Mirror = sim.mirrors[i]
		var panel: Node3D = _mirrors[i].get_node("Panel")
		panel.rotation.y = lerp_angle(panel.rotation.y, PI / 4 if m.state == 0 else -PI / 4, k)
		_glow_of(_mirrors[i], K_MIRROR, i, 0.14)
	for i in _receptors.size():
		var r: Sim.Receptor = sim.receptors[i]
		_receptor_open[i] = move_toward(_receptor_open[i], 1.0 if r.lit else 0.0, 1.0 if instant else delta * 3.0)
		var open := _receptor_open[i]
		var bud: Node3D = _receptors[i].get_node("Bud")
		for j in 5:
			(bud.get_node("Petal%d" % j) as Node3D).rotation.x = lerpf(0.12, 1.15, open) + sin(_t * 2.0 + j) * 0.03 * open
		var col: Color = Pal.CHANNELS[r.channel]
		((bud.get_node("Heart") as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = col.darkened(0.45).lerp(Color.WHITE.lerp(col, 0.35), open)
		Kit.set_glow(_receptors[i].get_node("Halo"), col, 0.75 * open)
	for i in _critters.size():
		var c: Sim.Critter = sim.critters[i]
		var q := c.xz()
		var rig := _critters[i]
		rig.position = Vector3(q.x, c.y, q.y)
		var moved := q - _critter_prev[i]
		if moved.length() > 0.0005:
			rig.heading = atan2(moved.x, moved.y)
		_critter_prev[i] = q
		rig.asleep = 1.0 if c.solid() else 0.0
		rig.waking = 1.0 if (not c.held and c.frozen > 0.0 and c.frozen < 0.9) else 0.0
		rig.walking = not c.solid()
	for i in _lilies.size():
		var l: Sim.Lily = sim.lilies[i]
		# A little above the lake bed when the water is gone, so the leaf does not flicker.
		_lilies[i].position.y = maxf(sim.water, float(l.floor_y) + 0.03) + sin(_t * 1.4 + i) * 0.008
	if _water != null:
		_water.position.y = sim.water_surface()
	for i in _valves.size():
		_valve_turn = lerpf(_valve_turn, float(sim.water_idx) * PI * 1.5, k * 0.35)
		(_valves[i].get_node("Wheel") as Node3D).rotation.z = _valve_turn
		_glow_of(_valves[i], K_VALVE, i, 0.16)
	_sync_springs(delta, k)
	_sync_flowers(delta, instant)
	for i in _dews.size():
		var dw: Sim.Dew = sim.dews[i]
		var node := _dews[i]
		if dw.taken:
			_dew_gone[i] = minf(1.0, _dew_gone[i] + (1.0 if instant else delta * 3.0))
			node.scale = Vector3.ONE * maxf(0.0, 1.0 - _dew_gone[i])
			node.position = dw.pos + Vector3(0, _dew_gone[i] * 0.8, 0)
			node.visible = _dew_gone[i] < 1.0
		else:
			node.position = dw.pos + Vector3(0, sin(_t * 2.0 + i * 1.3) * 0.06, 0)
			node.rotation.y = _t * 1.5 + i
	_sync_goal(delta)
	_sync_fox(delta)
	_sync_beams()
	_sync_orb(delta, instant)


func _sync_springs(delta: float, k: float) -> void:
	for i in _springs.size():
		var sp: Sim.Spring = sim.springs[i]
		_spring_time[i] += delta
		var t := _spring_time[i]
		var cap: Node3D = _springs[i].get_node("Cap")
		var h := sim.hero
		var pressed := h.grounded and h.ground == null and Vector2i(floori(h.pos.x), floori(h.pos.z)) == sp.cell and absf(h.pos.y - sp.y) < 0.1
		var tall := 0.55 if pressed else 1.0
		if t < 1.2:
			# Just thrown somebody up: it wobbles for a moment.
			tall = 1.0 + 1.6 * exp(-4.5 * t) * cos(t * 24.0)
			cap.scale.y = maxf(tall, 0.3)
		else:
			cap.scale.y = lerpf(cap.scale.y, tall + 0.05 * sin(_t * 2.2 + i), k)
		var wide := 1.0 + (1.0 - clampf(cap.scale.y, 0.4, 1.6)) * 0.12
		cap.scale.x = wide
		cap.scale.z = wide


func _sync_flowers(delta: float, instant: bool) -> void:
	for i in _flower_awake.size():
		var awake := 1.0 if sim.portal_awake(i) else 0.0
		_flower_awake[i] = awake if instant else move_toward(_flower_awake[i], awake, delta * 4.0)
		var e := _flower_awake[i]
		for j in 2:
			var node := _flowers[i * 2 + j]
			# Asleep, a flower draws in its petals and its light goes out.
			node.scale = Vector3.ONE * lerpf(0.86, 1.0 + 0.03 * sin(_t * 2.4 + j), e)
			var whirl: Node3D = node.get_node("Whirl")
			whirl.rotation.y -= delta * 2.6 * e
			whirl.visible = e > 0.05
			whirl.scale = Vector3.ONE * maxf(e, 0.05)
			Kit.set_glow(node.get_node("Halo"), Pal.PETALS[i % Pal.PETALS.size()], (0.42 + 0.1 * sin(_t * 2.0 + j)) * e)


func _sync_goal(delta: float) -> void:
	_goal_lit = move_toward(_goal_lit, 1.0 if sim.won else 0.0, delta * 1.2)
	var lamp: Node3D = _goal.get_node("Lamp")
	var e := _goal_lit * _goal_lit * (3.0 - 2.0 * _goal_lit)
	lamp.rotation.z = sin(_t * 1.3) * 0.05
	((lamp.get_node("Glass") as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = Color("6f7fa6").lerp(Color("fff3c4"), e)
	var pulse := 1.0 + sin(_t * 3.0) * 0.06
	Kit.set_glow(lamp.get_node("Halo"), Color("ffd36b"), 0.75 * e * pulse + 0.06 + 0.04 * sin(_t * 1.5))
	Kit.set_glow(lamp.get_node("Core"), Color("fff1c0"), 0.9 * e)
	(lamp.get_node("Light") as OmniLight3D).light_energy = 1.6 * e


func _sync_fox(delta: float) -> void:
	var h := sim.hero
	fox.position = h.pos
	fox.heading = h.heading
	var flat := Vector2(h.vel.x, h.vel.z).length()
	fox.speed_ratio = flat / Sim.SPEED if h.carrier == null else 0.0
	fox.on_ground = h.grounded or h.carrier != null
	fox.vertical_speed = h.vel.y
	if h.landed > 0.15:
		fox.land_squash = 1.0
	_ghost = move_toward(_ghost, 1.0 if h.state == Sim.GONE else 0.0, delta * 5.0)
	fox.ghost = _ghost
	# Just back on its feet: blink for a moment.
	if h.state == Sim.ALIVE and h.invuln > 0.0 and _ghost < 0.05:
		fox.visible = fmod(_t, 0.16) < 0.11
	# Out of a flower the fox grows from a spark to its full size, a little too far at first.
	_warp = maxf(0.0, _warp - delta)
	var grown := 1.0 - _warp / 0.35
	fox.scale = Vector3.ONE * (1.0 if _warp <= 0.0 else maxf(0.05, 1.0 - pow(1.0 - grown, 3.0) + 0.22 * sin(grown * PI) * grown))
	fox.look_at_point = _orb_pos if spirit_busy or not _is_touch_idle() else null
	if sim.won and fox.cheer <= 0.0 and sim.win_time < 2.4:
		fox.cheer = 2.4


func _is_touch_idle() -> bool:
	return _orb_pos.distance_to(fox.position + Vector3(0, 0.75, 0)) < 0.8


func _sync_beams() -> void:
	var n := sim.beams.size()
	for i in _beams.size():
		var bar := _beams[i]
		var spark := _beam_ends[i]
		if i >= n:
			bar.visible = false
			spark.visible = false
			continue
		var from: Vector3 = sim.beams[i][0]
		var to: Vector3 = sim.beams[i][1]
		var d := to - from
		var length := d.length()
		bar.visible = length > 0.02
		spark.visible = bar.visible and int(sim.beams[i][2]) != 0
		if not bar.visible:
			continue
		var thick := 0.055 * (1.0 + sin(_t * 9.0 + i) * 0.12)
		# The bar is modelled along X; a beam that runs along Z is the same bar turned.
		bar.position = (from + to) * 0.5
		bar.scale = Vector3(length, thick, thick)
		bar.rotation.y = 0.0 if absf(d.x) > absf(d.z) else PI * 0.5
		spark.position = to
		Kit.set_glow(spark, Color("ffe9b0"), 0.7 + 0.2 * sin(_t * 11.0 + i), 0.75)


func _sync_orb(delta: float, instant: bool) -> void:
	var k := 1.0 if instant else 1.0 - exp(-11.0 * delta)
	_orb_pos = _orb_pos.lerp(spirit_goal, k)
	_orb.position = _orb_pos + Vector3(0, sin(_t * 2.6) * 0.035, 0)
	var strong := 0.85 if spirit_busy else 0.5
	Kit.set_glow(_orb_glow, Pal.SPIRIT, strong + sin(_t * 5.0) * 0.06, 1.5 if spirit_busy else 1.1)
	_orb.visible = not showcase


## Where the spirit rests when the player touches nothing: beside the fox's lantern.
func orb_home() -> Vector3:
	var h := sim.hero
	var side := Vector3(cos(h.heading), 0, -sin(h.heading)) * 0.34
	return h.pos + Vector3(0, 0.78, 0) + side


# ----------------------------------------------------------------- effects

## A puff of light motes at a place in the world.
func burst(at: Vector3, color: Color, amount := 16, speed := 1.6, life := 0.8, gravity := -2.5) -> void:
	var p: CPUParticles3D = null
	for b in _bursts:
		if not b.emitting:
			p = b
			break
	if p == null:
		if _bursts.size() >= 10:
			return
		p = CPUParticles3D.new()
		p.one_shot = true
		p.explosiveness = 0.92
		p.emitting = false
		p.spread = 180.0
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.2
		var fade := Gradient.new()
		fade.set_color(0, Color(1, 1, 1, 1))
		fade.set_color(1, Color(1, 1, 1, 0))
		p.color_ramp = fade
		var quad := QuadMesh.new()
		quad.size = Vector2(0.2, 0.2)
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/mote.gdshader")
		quad.material = mat
		p.mesh = quad
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		_bursts.append(p)
	((p.mesh as QuadMesh).material as ShaderMaterial).set_shader_parameter("tint", Color(color.r, color.g, color.b, 1.0))
	p.position = at
	p.amount = amount
	p.lifetime = life
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, gravity, 0)
	p.restart()
	p.emitting = true


## Lets the view react to what happened in the simulation (see Sim.events).
func on_event(e: Array) -> void:
	match e[0]:
		"dew":
			burst(sim.dews[e[1]].pos, Color("9fefff"), 18, 1.8, 0.7)
		"poof", "bonk":
			burst(e[1] + Vector3(0, 0.3, 0), Color.WHITE, 16, 1.4, 0.6, 0.6)
		"splash":
			var at: Vector3 = e[1]
			burst(Vector3(at.x, sim.water_surface() + 0.1, at.z), Color("bfeeff"), 22, 2.6, 0.7, -6.0)
		"respawn":
			burst(e[1] + Vector3(0, 0.4, 0), Color("ffe6a8"), 14, 1.2, 0.6, 0.5)
		"win":
			burst(_goal.position + Vector3(0, 1.25, 0), Color("ffe08a"), 40, 3.2, 1.4, -1.0)
		"land":
			burst(sim.hero.pos + Vector3(0, 0.05, 0), Color(1, 1, 1, 1).lerp(th.grass_a, 0.4), 6, 0.9, 0.35, 0.0)
		"beam_on":
			var r: Sim.Receptor = sim.receptors[e[1]]
			burst(Vector3(r.cell.x + 0.5, r.y + 1.45, r.cell.y + 0.5), Pal.CHANNELS[r.channel], 16, 1.6, 0.8, 0.2)
		"spring":
			_spring_time[e[1]] = 0.0
			var sp: Sim.Spring = sim.springs[e[1]]
			burst(Vector3(sp.cell.x + 0.5, sp.y + 0.15, sp.cell.y + 0.5), Color("ffd0b0"), 14, 2.4, 0.5, -2.0)
		"portal":
			_warp = 0.35
			var petal: Color = Pal.PETALS[_flower_at(e[2]) % Pal.PETALS.size()]
			burst(e[1] + Vector3(0, 0.4, 0), petal, 20, 1.8, 0.6, 1.5)
			burst(e[2] + Vector3(0, 0.4, 0), petal, 26, 2.4, 0.8, 0.5)
		"freeze":
			var c: Sim.Critter = sim.critters[e[1]]
			var q := c.xz()
			burst(Vector3(q.x, c.y + 0.5, q.y), Pal.SPIRIT, 12, 1.5, 0.5, 0.0)
		"thaw":
			var c2: Sim.Critter = sim.critters[e[1]]
			var q2 := c2.xz()
			burst(Vector3(q2.x, c2.y + 0.5, q2.y), Color.WHITE, 10, 1.6, 0.4, 0.0)
		"stone_stop":
			var s: Sim.Stone = sim.stones[e[1]]
			burst(s.pos() + Vector3(0.5, 0.05, 0.5), Pal.SPIRIT, 6, 0.8, 0.4, 0.0)


## Which pair of flowers a place in the world belongs to.
func _flower_at(at: Vector3) -> int:
	for po in sim.portals:
		for cell in po.cells:
			if cell == Vector2i(floori(at.x), floori(at.z)):
				return po.index
	return 0


# ----------------------------------------------------------------- pointing

## World positions the player can touch: [[kind, index, position, radius], ...].
func touchables() -> Array:
	var out: Array = []
	for i in sim.stones.size():
		out.append([Sim.K_STONE, i, sim.stones[i].pos() + Vector3(0.5, 0.5, 0.5), 0.75])
	for i in sim.critters.size():
		var c: Sim.Critter = sim.critters[i]
		var q := c.xz()
		out.append([Sim.K_CRITTER, i, Vector3(q.x, c.y + 0.4, q.y), 0.7])
	for i in sim.bridges.size():
		var b: Sim.Bridge = sim.bridges[i]
		if b.anim >= 0.0:
			continue
		out.append([Sim.K_BRIDGE, i, Vector3(b.pivot.x + 0.5, b.y, b.pivot.y + 0.5), 0.6])
		for cell in b.arm_cells(b.rot):
			out.append([Sim.K_BRIDGE, i, Vector3(cell.x + 0.5, b.y, cell.y + 0.5), 0.65])
	for i in sim.mirrors.size():
		var m: Sim.Mirror = sim.mirrors[i]
		out.append([K_MIRROR, i, Vector3(m.cell.x + 0.5, m.y + 1.0, m.cell.y + 0.5), 0.8])
	for i in sim.valves.size():
		var v: Sim.Valve = sim.valves[i]
		out.append([K_VALVE, i, Vector3(v.cell.x + 0.5, v.y + 1.0, v.cell.y + 0.5), 0.8])
	out.append([K_FOX, 0, sim.hero.pos + Vector3(0, 0.35, 0), 0.4])
	return out


## The touchable thing nearest to a point on the screen: [kind, index, position] or [].
## "reach" is how far (in pixels) a finger may miss.
func pick(screen: Vector2, reach: float, with_fox := true) -> Array:
	var best: Array = []
	var best_score := 1.0
	for item: Array in touchables():
		var at: Vector3 = item[2]
		if camera.is_position_behind(at) or (item[0] == K_FOX and not with_fox):
			continue
		var sp := camera.unproject_position(at)
		# The size of one cell on screen at that depth.
		var px := (camera.unproject_position(at + camera.global_transform.basis.x) - sp).length()
		var radius := maxf(float(item[3]) * px, reach)
		var score := sp.distance_to(screen) / radius
		# The fox is only meant to be tapped on purpose: it never wins over a machine.
		if item[0] == K_FOX:
			score *= 1.6
		if score < best_score:
			best_score = score
			best = [item[0], item[1], at]
	return best


func screen_of(world: Vector3) -> Vector2:
	return camera.unproject_position(world)


## The point of the horizontal plane at height y under a point on the screen.
func ground_point(screen: Vector2, y: float) -> Vector3:
	var from := camera.project_ray_origin(screen)
	var dir := camera.project_ray_normal(screen)
	if absf(dir.y) < 0.0001:
		return from
	return from + dir * ((y - from.y) / dir.y)


## Turns a drag on the screen into movement along a rail. "points" are the stops of the
## rail in the world, "at" the current position along it (0 .. stops - 1).
func drag_along(points: Array[Vector3], at: float, drag: Vector2) -> float:
	var n := points.size()
	var left := drag
	for _i in 4:
		if left.length() < 0.05:
			break
		var k := clampi(int(floor(at + 0.0001)), 0, n - 1)
		var inside := at - k > 0.001
		var seg := -1
		var amount := 0.0
		if inside:
			seg = k
		else:
			# At a stop: follow whichever of the two rails the finger moves along.
			var best := 0.0
			if k < n - 1:
				var dir_f := screen_of(points[k + 1]) - screen_of(points[k])
				var s := left.dot(dir_f) / maxf(dir_f.length_squared(), 1.0)
				if s > best:
					best = s
					seg = k
			if k > 0:
				var dir_b := screen_of(points[k]) - screen_of(points[k - 1])
				var s2 := -left.dot(dir_b) / maxf(dir_b.length_squared(), 1.0)
				if s2 > best:
					best = s2
					seg = k - 1
			if seg < 0:
				break
		var dir := screen_of(points[seg + 1]) - screen_of(points[seg])
		amount = left.dot(dir) / maxf(dir.length_squared(), 1.0)
		var next := clampf(at + amount, float(seg), float(seg + 1))
		left -= dir * (next - at)
		if absf(next - at) < 0.0005:
			break
		at = next
	return at
