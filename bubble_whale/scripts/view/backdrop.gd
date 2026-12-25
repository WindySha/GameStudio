extends Control
## The sea behind every screen: coloured water with shafts of light (a small shader),
## sand, corals and seaweed along the bottom, shy fish passing by and bubbles rising.
## Everything is placed from the size of the window, so it fits any screen.

const Art = preload("res://scripts/view/art.gd")
const SEA = preload("res://shaders/sea.gdshader")

const THEMES := {
	"shallows": {
		"top": "8fe6f2", "mid": "45b9ea", "bottom": "2a72cc", "ray": "fffbe0", "rays": 0.22,
		"sand": "ffe9b8", "sand2": "f6d79a", "weeds": ["weed_a", "weed_b"], "corals": ["coral_a", "coral_b"], "sparkle": false,
	},
	"coral": {
		"top": "9ae8dc", "mid": "4fb0dc", "bottom": "7468cf", "ray": "ffe6f0", "rays": 0.2,
		"sand": "ffd9e4", "sand2": "f0b4d0", "weeds": ["weed_b", "weed_c"], "corals": ["coral_a", "coral_c", "coral_b"], "sparkle": false,
	},
	"deep": {
		"top": "4a78d8", "mid": "2f46a8", "bottom": "1d2270", "ray": "aee8ff", "rays": 0.16,
		"sand": "8f9be8", "sand2": "6f78d0", "weeds": ["weed_c", "weed_b"], "corals": ["coral_c", "coral_a"], "sparkle": true,
	},
	"battle": {
		"top": "a6e2ff", "mid": "6aa6f6", "bottom": "5b55cf", "ray": "fff3d0", "rays": 0.2,
		"sand": "ffe4c4", "sand2": "f4c0a8", "weeds": ["weed_a", "weed_c"], "corals": ["coral_b", "coral_a", "coral_c"], "sparkle": false,
	},
}

var theme_name := "shallows"
## Less decoration behind a board, so the bubbles stay easy to read.
var calm := false
var _sea: ColorRect
var _mat: ShaderMaterial
var _decor: Node2D
var _swayers: Array[Sprite2D] = []
var _floaters: Array[Dictionary] = []
var _fish: Array[Dictionary] = []
var _time := 0.0
var _size := Vector2(1280, 720)


func _init(p_theme := "shallows", p_calm := false) -> void:
	theme_name = p_theme if THEMES.has(p_theme) else "shallows"
	calm = p_calm


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var t: Dictionary = THEMES[theme_name]
	_sea = ColorRect.new()
	_sea.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = SEA
	_mat.set_shader_parameter("top_color", Color(str(t.top)))
	_mat.set_shader_parameter("mid_color", Color(str(t.mid)))
	_mat.set_shader_parameter("bottom_color", Color(str(t.bottom)))
	_mat.set_shader_parameter("ray_color", Color(str(t.ray)))
	_mat.set_shader_parameter("ray_strength", float(t.rays) * (0.7 if calm else 1.0))
	_sea.material = _mat
	add_child(_sea)
	_decor = Node2D.new()
	add_child(_decor)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(theme_name)
	for i in (10 if calm else 18):
		_floaters.append({"x": rng.randf(), "y": rng.randf(), "s": rng.randf_range(0.25, 1.0), "w": rng.randf() * TAU, "v": rng.randf_range(0.02, 0.05)})
	for i in (2 if calm else 4):
		_fish.append({"x": rng.randf(), "y": rng.randf_range(0.18, 0.7), "s": rng.randf_range(0.5, 1.0), "dir": 1.0 if i % 2 == 0 else -1.0, "v": rng.randf_range(0.012, 0.03)})
	get_viewport().size_changed.connect(_layout)
	_layout()


func _layout() -> void:
	_size = get_viewport_rect().size
	_sea.position = Vector2.ZERO
	_sea.size = _size
	_mat.set_shader_parameter("aspect", _size.x / _size.y)
	for child in _decor.get_children():
		child.queue_free()
	_swayers.clear()
	var t: Dictionary = THEMES[theme_name]
	var u := clampf(minf(_size.x, _size.y) / 720.0, 1.0, 2.2)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([theme_name, "decor"])
	var w := _size.x
	var h := _size.y
	var dim := 0.6 if calm else 1.0
	# Two dunes of sand.
	var dune_back := _put(Art.scenery("dune"), Vector2(w * 0.5, h - 30.0 * u), w * 1.1, true)
	dune_back.scale.y = (120.0 * u) / dune_back.texture.get_height()
	dune_back.flip_h = true
	dune_back.modulate = Color(str(t.sand2))
	# Plants on both sides (the middle stays free for the game).
	var spots: Array[float] = [0.03, 0.1, 0.17, 0.83, 0.9, 0.97]
	if w > h * 1.5:
		spots.append_array([0.24, 0.76])
	var weeds: Array = t.weeds
	var corals: Array = t.corals
	for i in spots.size():
		var x := w * spots[i] + rng.randf_range(-12.0, 12.0) * u
		if i % 2 == 0:
			var weed := _put(Art.scenery(str(weeds[i % weeds.size()])), Vector2(x, h - 8.0 * u), 110.0 * u * rng.randf_range(0.8, 1.25) * dim, true)
			weed.set_meta("phase", rng.randf() * TAU)
			_swayers.append(weed)
		else:
			_put(Art.scenery(str(corals[i % corals.size()])), Vector2(x, h - 14.0 * u), 130.0 * u * rng.randf_range(0.75, 1.15) * dim, true)
	var dune := _put(Art.scenery("dune"), Vector2(w * 0.5, h + 8.0 * u), w * 1.1, true)
	dune.scale.y = (70.0 * u) / dune.texture.get_height()
	dune.modulate = Color(str(t.sand))
	if not calm:
		var shell := _put(Art.scenery("shell"), Vector2(w * 0.22, h - 18.0 * u), 44.0 * u, true)
		shell.rotation = -0.3
	# Fish and bubbles are made once per layout and moved every frame.
	for f in _fish:
		var s := _put(Art.scenery("fish"), Vector2.ZERO, 70.0 * u * float(f.s))
		s.modulate = Color(1, 1, 1, 0.16)
		s.flip_h = float(f.dir) < 0.0
		f["node"] = s
	for b in _floaters:
		var tex := Art.sparkle() if (bool(t.sparkle) and float(b.s) < 0.55) else Art.soap()
		var s := _put(tex, Vector2.ZERO, (12.0 + 26.0 * float(b.s)) * u)
		s.modulate = Color(1, 1, 1, 0.35 + 0.35 * float(b.s))
		b["node"] = s
	_move(0.0)


## Adds a picture `width` wide; with `on_ground` its bottom edge sits on the point.
func _put(tex: Texture2D, at: Vector2, width: float, on_ground := false) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	var k := width / tex.get_width()
	s.scale = Vector2(k, k)
	if on_ground:
		s.offset = Vector2(0, -tex.get_height() * 0.5)
	s.position = at
	_decor.add_child(s)
	return s


func _process(delta: float) -> void:
	_time += delta
	_move(delta)


func _move(delta: float) -> void:
	for weed in _swayers:
		weed.skew = sin(_time * 0.9 + float(weed.get_meta("phase"))) * 0.1
	for b in _floaters:
		b.y = float(b.y) - float(b.v) * delta
		if float(b.y) < -0.05:
			b.y = 1.05
		var node: Sprite2D = b.node
		if is_instance_valid(node):
			node.position = Vector2((float(b.x) + sin(_time * 0.7 + float(b.w)) * 0.012) * _size.x, float(b.y) * _size.y)
	for f in _fish:
		f.x = float(f.x) + float(f.v) * float(f.dir) * delta
		if float(f.x) > 1.15:
			f.x = -0.15
		elif float(f.x) < -0.15:
			f.x = 1.15
		var node: Sprite2D = f.node
		if is_instance_valid(node):
			node.position = Vector2(float(f.x) * _size.x, (float(f.y) + sin(_time * 0.5 + float(f.x) * 9.0) * 0.01) * _size.y)
