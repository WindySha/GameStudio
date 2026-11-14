class_name Level
extends Node2D
## Builds a playable level from its text map (see scripts/level_data.gd) and
## runs it: item pick-ups, respawning, the camera and winning.
##
## Map legend:
##   #  ground              =  thin platform (jump up through it)
##   ~  crumbling block     ^  spikes            S  bouncy mushroom
##   B  brick (a grown panda smashes it from below; hides a star)
##   o  star                G  big gem (3 per level)   H  heart
##   M  grow mushroom       F  throw mushroom    L  glide leaf
##   P  start               C  checkpoint flag   E  balloon (goal)
##   T  treasure chest (bonus stages)
##   s  slime               x  spiky (don't stomp)
##   b  flyer (sideways)    v  flyer (up/down)   K  boss
##   c  cloud rider         n  empty cloud to ride
##   f  fish                j  jellyfish         u  lava ember
##   1-9  hint signs (texts in "signs")
## A level may also have a "liquid": water (swim in it) or lava (don't touch),
## filling every empty cell below "liquid_y".

const T := 64
const AWAKE_RANGE := 1150.0
const POWER_OF := {"M": Player.Power.BIG, "F": Player.Power.SHOOT, "L": Player.Power.GLIDE}

var data: Dictionary
var theme_name := "meadow"
var cols := 0
var rows := 0
var width_px := 0.0
var height_px := 0.0
var dust_color := Color(1, 1, 1, 0.7)

var player: Player
var camera: Camera2D
var fx_layer: Node2D
var hud: Hud
## "play", "dying" or "win".
var state := "play"
var stars_total := 0
var stars_got := 0
## Bit mask of the gems collected in this run.
var gems := 0
var movers: Array[Mover] = []
var enemies: Array[Enemy] = []
var goal: Goal
## "", "water" or "lava", and the height of its surface.
var liquid := ""
var liquid_y := 0.0
## Sea caves have rock overhead: there is no surface to leap out of.
var has_ceiling := false
var is_bonus := false
## Rice balls currently in flight.
var bullets := 0
var bricks := {}
## What the treasure chest of a bonus stage gave (a Player.Power and how many).
var reward_kind := 0
var reward_amount := 0

var _map: Array[String] = []
var _cells := {}
var _star_cols := {}
var _gems: Array[Item] = []
var _signs: Array[Sign] = []
var _world: Node2D
var _spawn := Vector2.ZERO
var _checkpoint := Vector2.ZERO
var _safe := Vector2.ZERO
var _safe_timer := 0.0
var _cam_pos := Vector2.ZERO
var _look := 0.0
var _time := 0.0
var _combo := 0
var _combo_timer := 0.0
var _pause_menu: PauseMenu
var _boss_alive := false
var _boss: Boss
var _boss_shown := false
var _powers: Array[Item] = []
var _touch: TouchControls


func _ready() -> void:
	process_physics_priority = 100       # run after the player and enemies have moved
	data = LevelData.LEVELS[Game.current_level]
	theme_name = data.theme
	dust_color = Background.setting(theme_name, "dust", dust_color)
	liquid = str(data.get("liquid", ""))
	liquid_y = float(data.get("liquid_y", 0))
	has_ceiling = bool(data.get("ceiling", false))
	is_bonus = bool(data.get("bonus", false))
	for row: String in data.map:
		cols = maxi(cols, row.length())
	for row: String in data.map:
		_map.append(row.rpad(cols, " "))
	rows = _map.size()
	width_px = cols * T
	height_px = rows * T

	var background := Background.new()
	add_child(background)
	background.setup(theme_name, height_px, 0.0, height_px)
	_world = Node2D.new()
	add_child(_world)
	var terrain := Terrain.new()
	_world.add_child(terrain)
	terrain.build(self)
	fx_layer = Node2D.new()
	fx_layer.z_index = 8
	_world.add_child(fx_layer)

	player = Player.new()
	player.level = self
	_spawn_objects()
	_decorate()
	_world.add_child(player)
	player.teleport(_spawn)
	player.hearts_changed.connect(_on_hearts_changed)
	player.died.connect(_die)
	if liquid != "":
		var pool := Liquid.new()
		_world.add_child(pool)
		pool.setup(self)
	_checkpoint = _spawn
	_safe = _spawn

	camera = Camera2D.new()
	camera.limit_left = 0
	camera.limit_right = int(width_px)
	camera.limit_bottom = int(height_px)
	if has_ceiling:
		camera.limit_top = 0
	add_child(camera)
	camera.make_current()
	_update_camera(0.0, true)

	hud = Hud.new()
	add_child(hud)
	hud.pause_pressed.connect(toggle_pause)
	hud.set_hearts(player.hearts)
	hud.set_stars(0, stars_total)
	hud.set_gems(0, Game.gems_mask(Game.current_level))
	hud.item_pressed.connect(func(kind: int) -> void:
		if state == "play":
			player.use_item(kind))
	if is_bonus:
		hud.hide_gems()
		hud.show_banner("%s · 奖励关" % Game.world_name(Game.world_of(Game.current_level)))
	else:
		hud.show_banner("%s  %s" % [Game.level_label(Game.current_level), data.name])
	_touch = TouchControls.new()
	add_child(_touch)
	player.power_changed.connect(func(power: int) -> void: hud.set_power(power))
	player.set_power(Game.carry_power, true)
	hud.set_power(player.power)
	_pause_menu = PauseMenu.new()
	add_child(_pause_menu)

	Audio.play_music(str(data.get("music", "world1")))
	if not Game.debug.is_empty():
		var tools := DebugTools.new()
		tools.level = self
		add_child(tools)


# ------------------------------------------------------------------- grid --

func cell(x: int, y: int) -> String:
	if x < 0 or y < 0 or x >= cols or y >= rows:
		return " "
	return _map[y][x]


## The ground itself (what the terrain draws).
func is_ground(x: int, y: int) -> bool:
	return cell(x, y) == "#"


func is_solid(x: int, y: int) -> bool:
	var c := cell(x, y)
	return c == "#" or c == "B"


## Something a creature can stand on.
func is_floor(x: int, y: int) -> bool:
	var c := cell(x, y)
	return c == "#" or c == "=" or c == "B"


## Things walking enemies should turn around at.
func blocks_walkers(x: int, y: int) -> bool:
	return "^SCEMFLT".contains(cell(x, y))


func in_water(pos: Vector2) -> bool:
	return liquid == "water" and pos.y > liquid_y


func in_lava(pos: Vector2) -> bool:
	return liquid == "lava" and pos.y > liquid_y + 8.0


## Enemies only move when they are close to the screen.
func is_awake(x: float) -> bool:
	return absf(x - _cam_pos.x) < AWAKE_RANGE


func cell_bottom(x: int, y: int) -> Vector2:
	return Vector2(x * T + T * 0.5, (y + 1) * T)


# ---------------------------------------------------------------- building --

func _spawn_objects() -> void:
	var gem_index := 0
	var signs: Array = data.get("signs", [])
	for x in cols:
		for y in rows:
			var ch := cell(x, y)
			if ch == " " or ch == "#" or ch == "=":
				continue
			var base := cell_bottom(x, y)
			match ch:
				"M", "F", "L":
					var kind: int = POWER_OF[ch]
					var power := _add_item(Item.new(), Item.Kind.POWER, base, Rect2(base.x - 26, base.y - 52, 52, 52))
					power.index = kind
					power.phase = x * 0.9
					power.sprite = Fx.sprite(Game.ITEM_ICONS[kind - 1], true)
					power.add_child(power.sprite)
					_powers.append(power)
				"B":
					var brick := Brick.new()
					brick.setup(self, Vector2i(x, y))
					_world.add_child(brick)
					bricks[Vector2i(x, y)] = brick
					stars_total += 1
				"T":
					var chest := _add_item(Item.new(), Item.Kind.CHEST, base, Rect2(base.x - 40, base.y - 60, 80, 60))
					chest.sprite = Fx.sprite("items/chest.svg", true)
					chest.add_child(chest.sprite)
				"c":
					var rider := Rider.new()
					rider.setup_rider(self, base + Vector2(0, -T * 0.5), Game.current_level / 100.0)
					_world.add_child(rider)
					enemies.append(rider)
				"n":
					var cloud := CloudRide.new()
					cloud.setup(self, base + Vector2(0, -T * 0.5), true)
					_world.add_child(cloud)
				"f", "j":
					var swimmer := Swimmer.new()
					swimmer.setup_swimmer(self, ch == "j")
					swimmer.origin = base + Vector2(0, -T * 0.5)
					swimmer.position = swimmer.origin
					_world.add_child(swimmer)
					enemies.append(swimmer)
				"u":
					var ember := Ember.new()
					ember.setup_ember(self, base.x, (y - 3) * T - 20.0)
					_world.add_child(ember)
					enemies.append(ember)
				"P":
					_spawn = base
				"o":
					_add_pickup(Item.Kind.STAR, "items/star.svg", x, y, 0)
					stars_total += 1
				"G":
					_add_pickup(Item.Kind.GEM, "items/gem_%d.svg" % (gem_index % 3), x, y, gem_index % 3)
					gem_index += 1
				"H":
					_add_pickup(Item.Kind.HEART, "items/heart.svg", x, y, 0)
				"S":
					var spring := _add_item(Item.new(), Item.Kind.SPRING, base,
							Rect2(base.x - 28, base.y - 44, 56, 44))
					spring.sprite = Fx.sprite("items/spring.svg", true)
					spring.add_child(spring.sprite)
				"^":
					var spikes := _add_item(Item.new(), Item.Kind.SPIKES, base,
							Rect2(base.x - 24, base.y - 26, 48, 26))
					spikes.sprite = Fx.sprite("items/spikes.svg", true)
					spikes.add_child(spikes.sprite)
				"C":
					_add_item(Checkpoint.new(), Item.Kind.CHECKPOINT, base,
							Rect2(base.x - 22, base.y - 150, 44, 150))
				"E":
					goal = _add_item(Goal.new(), Item.Kind.GOAL, base,
							Rect2(base.x - 40, base.y - 120, 80, 120)) as Goal
				"s", "x":
					spawn_walker("slime" if ch == "s" else "spiky", base)
				"b", "v":
					var flyer := Flyer.new()
					flyer.setup_flyer(self, theme_name, ch == "v")
					flyer.origin = base + Vector2(0, -T * 0.5)
					flyer.position = flyer.origin
					_world.add_child(flyer)
					enemies.append(flyer)
				"K":
					var boss := Boss.new()
					boss.setup_boss(self, int(data.get("boss", 1)))
					boss.position = base
					_world.add_child(boss)
					enemies.append(boss)
					_boss_alive = true
					_boss = boss
				"~":
					var block := Crumble.new()
					block.level = self
					block.setup(Vector2i(x, y))
					_world.add_child(block)
				_:
					if ch >= "1" and ch <= "9":
						var sign_item := Sign.new()
						var n := int(ch) - 1
						sign_item.text = _hint_text(str(signs[n])) if n < signs.size() else ""
						_add_item(sign_item, Item.Kind.SIGN, base, Rect2(base.x - 8, base.y - 8, 16, 8))
						sign_item.active = false
						_signs.append(sign_item)
	if _boss_alive and goal:
		goal.active = false
		goal.hide()
	for m: Array in data.get("movers", []):
		var mover := Mover.new()
		mover.setup(Vector2i(m[0], m[1]), Vector2i(m[2], m[3]), float(m[4]), float(m[5]) if m.size() > 5 else 0.0)
		_world.add_child(mover)
		movers.append(mover)


func spawn_walker(kind: String, at: Vector2) -> Enemy:
	var enemy := Enemy.new()
	enemy.setup(self, kind, theme_name)
	enemy.position = at
	_world.add_child(enemy)
	enemies.append(enemy)
	return enemy


## Adds something that runs itself (a loose cloud...) to the world.
func add_object(node: Node2D) -> void:
	_world.add_child(node)


func _add_item(item: Item, kind: Item.Kind, pos: Vector2, rect: Rect2) -> Item:
	item.kind = kind
	item.rect = rect
	item.position = pos
	item.z_index = 2
	_world.add_child(item)
	var c0 := Vector2i(int(floor(rect.position.x / T)), int(floor(rect.position.y / T)))
	var c1 := Vector2i(int(floor((rect.end.x - 0.01) / T)), int(floor((rect.end.y - 0.01) / T)))
	for cy in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			var key := Vector2i(cx, cy)
			if not _cells.has(key):
				_cells[key] = []
			_cells[key].append(item)
	return item


func _add_pickup(kind: Item.Kind, texture: String, x: int, y: int, index: int) -> void:
	var pos := Vector2(x * T + T * 0.5, y * T + T * 0.5)
	var item := _add_item(Item.new(), kind, pos, Rect2(pos.x - 26, pos.y - 26, 52, 52))
	item.index = index
	item.phase = x * 0.7 + y * 0.3
	if kind == Item.Kind.GEM:
		var glow := Fx.sprite("fx/glow.svg", false, 0.55)
		glow.modulate = Color(1, 1, 1, 0.55)
		item.add_child(glow)
		_gems.append(item)
		# A gem found on an earlier visit is shown faded.
		if Game.gems_mask(Game.current_level) & (1 << index):
			item.modulate.a = 0.55
	item.sprite = Fx.sprite(texture)
	item.add_child(item.sprite)
	if kind == Item.Kind.STAR:
		if not _star_cols.has(x):
			_star_cols[x] = []
		_star_cols[x].append(item)
	elif kind == Item.Kind.HEART:
		_gems.append(item)


## Sign texts can mention the controls; the wording depends on the device.
func _hint_text(text: String) -> String:
	var touch := Game.is_touch()
	return text.replace("[移动]", "左下角的方向按钮" if touch else "键盘上的左右方向键") \
			.replace("[跳]", "右下角的跳跃按钮" if touch else "空格键") \
			.replace("[发射]", "汤圆按钮" if touch else "X 键")


## Sprinkles flowers, bushes and trees over the ground. Purely decorative.
func _decorate() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242 + Game.current_level * 97
	var layer := Node2D.new()
	layer.z_index = -5
	_world.add_child(layer)
	_world.move_child(layer, 0)
	var last_big := -10
	for x in cols:
		for y in range(1, rows):
			if not is_ground(x, y) or cell(x, y - 1) != " " or (liquid == "lava" and y * T > liquid_y):
				continue
			var roll := rng.randf()
			var pos := Vector2(x * T + T * 0.5 + rng.randf_range(-14, 14), y * T + 6)
			var roomy := not is_solid(x, y - 2) and not is_solid(x, y - 3) and not is_solid(x, y - 4) \
					and is_ground(x - 1, y) and is_ground(x + 1, y) and cell(x, y - 2) == " "
			var sprite: Sprite2D = null
			if roll < 0.085 and roomy and x - last_big > 4:
				sprite = _deco("deco/%%s_b%d.svg" % rng.randi_range(0, 1))
				sprite.scale *= rng.randf_range(0.9, 1.15)
				last_big = x
			elif roll < 0.42:
				sprite = _deco("deco/%%s_s%d.svg" % rng.randi_range(0, 3))
				sprite.scale *= rng.randf_range(0.85, 1.1)
			if sprite:
				sprite.position = pos
				sprite.flip_h = rng.randf() < 0.5
				layer.add_child(sprite)


func _deco(pattern: String) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = Fx.themed(pattern, theme_name)
	s.scale = Vector2(0.5, 0.5)
	s.centered = false
	s.offset = Vector2(-s.texture.get_width() * 0.5, -s.texture.get_height())
	return s


# ----------------------------------------------------------------- running --

func _process(delta: float) -> void:
	_time += delta
	# Bob the stars that are on screen.
	var half_w := get_viewport_rect().size.x * 0.5 + T
	var c0 := int(floor((_cam_pos.x - half_w) / T))
	var c1 := int(floor((_cam_pos.x + half_w) / T))
	for cx in range(c0, c1 + 1):
		var list: Variant = _star_cols.get(cx)
		if list == null:
			continue
		for item: Item in list:
			if item.active:
				item.sprite.position.y = sin(_time * 3.2 + item.phase) * 4.0
				item.sprite.rotation = sin(_time * 2.3 + item.phase) * 0.16
	for item in _gems:
		if item.active:
			item.sprite.position.y = sin(_time * 2.4 + item.phase) * 6.0
			var pulse := 1.0 + sin(_time * 4.0 + item.phase) * 0.05
			item.sprite.scale = Vector2(0.5, 0.5) * pulse
	for item in _powers:
		if item.active:
			item.sprite.position.y = -3.0 + sin(_time * 3.0 + item.phase) * 3.0
	for i in 3:
		if Input.is_action_just_pressed("item%d" % (i + 1)) and state == "play":
			player.use_item(i + 1)
	for sign_item in _signs:
		var d := player.global_position - sign_item.global_position
		sign_item.set_near(absf(d.x) < 120.0 and d.y > -170.0 and d.y < 40.0 and state == "play")


func _physics_process(delta: float) -> void:
	if state == "play":
		_touch_items()
		_track_safe_spot(delta)
		if player.global_position.y > height_px + 140.0:
			_fell()
		elif in_lava(player.global_position) and player.riding <= 0.0:
			Fx.burst(fx_layer, Vector2(player.global_position.x, liquid_y), "fx/dot.svg", 12,
					Color(1.0, 0.7, 0.2, 0.95), 300.0, 0.6, 0.5, 700.0, 50.0)
			_fell()
		_combo_timer -= delta
		if _combo_timer <= 0.0:
			_combo = 0
	if state != "win":
		_update_camera(delta)
	_touch.set_fire(player.can_shoot() and state == "play")
	if _boss_alive and not _boss_shown and is_instance_valid(_boss) \
			and absf(_boss.global_position.x - player.global_position.x) < 760.0:
		_boss_shown = true
		hud.set_boss(_boss.hp, _boss.max_hp, str(LevelData.WORLDS[Game.world_of(Game.current_level)].boss))


func _touch_items() -> void:
	var r := player.get_rect()
	var c0 := Vector2i(int(floor(r.position.x / T)), int(floor(r.position.y / T)))
	var c1 := Vector2i(int(floor(r.end.x / T)), int(floor(r.end.y / T)))
	for cy in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			var list: Variant = _cells.get(Vector2i(cx, cy))
			if list == null:
				continue
			for item: Item in list:
				if item.active and r.intersects(item.rect):
					_on_touch(item)
					if state != "play":
						return


func _on_touch(item: Item) -> void:
	match item.kind:
		Item.Kind.STAR:
			item.active = false
			item.hide()
			stars_got += 1
			hud.set_stars(stars_got, stars_total)
			_combo = mini(_combo + 1, 10) if _combo_timer > 0.0 else 0
			_combo_timer = 0.7
			Audio.play_sfx("star", -7.0, 1.0 + _combo * 0.05)
			Fx.sparkle(fx_layer, item.global_position, Color(1, 0.93, 0.45), 5)
		Item.Kind.GEM:
			item.active = false
			item.hide()
			gems |= 1 << item.index
			hud.set_gems(gems, Game.gems_mask(Game.current_level))
			Audio.play_sfx("gem")
			var tint: Color = [Color("#FF8FB0"), Color("#7FD0FF"), Color("#A5F08A")][item.index]
			Fx.sparkle(fx_layer, item.global_position, tint, 16)
			Fx.sparkle(fx_layer, item.global_position, Color.WHITE, 8)
		Item.Kind.HEART:
			if player.hearts < Player.MAX_HEARTS:
				item.active = false
				item.hide()
				player.heal()
				Audio.play_sfx("heart")
				Fx.sparkle(fx_layer, item.global_position, Color(1, 0.55, 0.65), 10)
		Item.Kind.POWER:
			item.active = false
			item.hide()
			player.collect_power(item.index)
		Item.Kind.CHEST:
			item.active = false
			_open_chest(item)
		Item.Kind.SPRING:
			if player.velocity.y > -120.0:
				player.spring()
				Audio.play_sfx("spring", -3.0)
				item.sprite.scale = Vector2(0.62, 0.3)
				var tw := item.create_tween()
				tw.tween_property(item.sprite, "scale", Vector2(0.5, 0.5), 0.4) \
						.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		Item.Kind.SPIKES:
			player.hurt(item.rect.get_center() + Vector2(0, 30))
		Item.Kind.CHECKPOINT:
			var flag := item as Checkpoint
			if not flag.raised:
				flag.raise()
				_checkpoint = flag.global_position
				player.refill()
		Item.Kind.GOAL:
			_win()


## A grown panda's head breaks bricks; a small one only rattles them.
func head_bump(p: Player) -> void:
	var cy := int(floor((p.global_position.y - Player.HEIGHT - 8.0) / T))
	var done := {}
	for dx: float in [-Player.HALF_WIDTH + 3.0, 0.0, Player.HALF_WIDTH - 3.0]:
		var key := Vector2i(int(floor((p.global_position.x + dx) / T)), cy)
		if done.has(key) or not bricks.has(key):
			continue
		done[key] = true
		var brick: Brick = bricks[key]
		if p.power == Player.Power.NONE:
			brick.rattle()
			continue
		bricks.erase(key)
		_map[key.y] = _map[key.y].substr(0, key.x) + " " + _map[key.y].substr(key.x + 1)
		brick.smash()
		stars_got += 1
		hud.set_stars(stars_got, stars_total)
		Audio.play_sfx("star", -5.0, 1.2)
		Fx.sparkle(fx_layer, brick.position, Color(1, 0.93, 0.45), 6)


## The treasure of a bonus stage: power-ups for the pocket and full hearts.
func _open_chest(chest: Item) -> void:
	var kind: int = POWER_OF.get(str(data.get("reward", "M")), Player.Power.BIG)
	Audio.play_sfx("gem")
	Audio.play_sfx("checkpoint", -4.0)
	Fx.sparkle(fx_layer, chest.global_position + Vector2(0, -50), Color(1, 0.95, 0.5), 26)
	chest.sprite.scale = Vector2(0.62, 0.38)
	chest.create_tween().tween_property(chest.sprite, "scale", Vector2(0.5, 0.5), 0.5) \
			.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	reward_kind = kind
	reward_amount = 2
	Game.add_item(kind, reward_amount)
	player.refill()
	for i in reward_amount:
		var icon := Fx.sprite(Game.ITEM_ICONS[kind - 1])
		icon.position = chest.global_position + Vector2(0, -40)
		icon.z_index = 7
		_world.add_child(icon)
		var tw := icon.create_tween()
		tw.tween_property(icon, "position", icon.position + Vector2(-34 + i * 68, -120), 0.5) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.9)
		tw.tween_property(icon, "modulate:a", 0.0, 0.4)
		tw.tween_callback(icon.queue_free)
	hud.show_banner("得到 %s ×%d！" % [Game.ITEM_NAMES[kind - 1], reward_amount])


## Remembers the last bit of solid ground the panda stood on, to return there after a fall.
func _track_safe_spot(delta: float) -> void:
	if not player.is_on_floor():
		_safe_timer = 0.0
		return
	var cx := int(floor(player.global_position.x / T))
	var cy := int(floor((player.global_position.y + 6.0) / T))
	if is_floor(cx, cy) and cell(cx, cy - 1) != "^" and is_floor(cx - 1, cy) and is_floor(cx + 1, cy):
		_safe_timer += delta
		if _safe_timer > 0.2:
			_safe = Vector2(cx * T + T * 0.5, cy * T)
	else:
		_safe_timer = 0.0


func _on_hearts_changed(hearts: int) -> void:
	hud.set_hearts(hearts)


func _fell() -> void:
	Audio.play_sfx("fall", -3.0)
	player.hearts -= 1
	player.hearts_changed.emit(player.hearts)
	if player.hearts <= 0:
		_die()
		return
	player.teleport(_safe, 2.2)
	Fx.puff(fx_layer, _safe + Vector2(0, -30), Color(1, 1, 1, 0.9), 10)


## Out of hearts: go back to the last flag with full hearts. There is no "game over".
func _die() -> void:
	if state != "play":
		return
	state = "dying"
	player.control = false
	player.stop_motion()
	player.rig.set_pose(PandaRig.Pose.HURT)
	player.rig.modulate.a = 1.0
	if player.global_position.y < height_px + 60.0:
		var tw := create_tween()
		tw.tween_property(player, "global_position:y", player.global_position.y - 90.0, 0.3) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(player, "global_position:y", player.global_position.y + 500.0, 0.6) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		create_tween().tween_property(player.rig, "rotation", TAU, 0.9)
	await get_tree().create_timer(0.95).timeout
	var screen := (player.get_global_transform_with_canvas().origin / get_viewport_rect().size).clamp(Vector2(0.1, 0.1), Vector2(0.9, 0.9))
	if Game.is_transitioning():
		_respawn()
	else:
		Game.iris(_respawn, screen)


func _respawn() -> void:
	player.teleport(_checkpoint, 1.5)
	player.set_power(Player.Power.NONE, true)
	player.refill()
	player.control = true
	_safe = _checkpoint
	state = "play"
	_update_camera(0.0, true)


## Called by the boss when it is beaten: the balloon appears.
func boss_defeated() -> void:
	_boss_alive = false
	hud.set_boss(0, 0)
	if goal == null:
		return
	await get_tree().create_timer(0.8).timeout
	goal.show()
	goal.active = true
	goal.scale = Vector2.ZERO
	create_tween().tween_property(goal, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Fx.sparkle(fx_layer, goal.global_position + Vector2(0, -120), Color(1, 0.95, 0.5), 30)
	Audio.play_sfx("gem")


func _win() -> void:
	if state != "play":
		return
	state = "win"
	player.control = false
	player.stop_motion()
	player.invincible = 0.0
	player.dismount()
	Game.carry_power = player.power
	player.rig.modulate.a = 1.0
	player.rig.set_pose(PandaRig.Pose.CHEER)
	Audio.duck_music(3.2)
	Audio.play_sfx("win")
	Game.complete_level(Game.current_level, gems, stars_got)
	var hop := create_tween()
	hop.tween_property(player, "global_position", goal.seat(), 0.35).set_trans(Tween.TRANS_SINE)
	await hop.finished
	Fx.sparkle(fx_layer, goal.global_position + Vector2(0, -150), Color(1, 0.95, 0.5), 24)
	goal.take_off(player)
	await get_tree().create_timer(1.7).timeout
	var panel := LevelComplete.new()
	panel.setup(Game.current_level, gems, stars_got, stars_total)
	panel.reward_kind = reward_kind
	panel.reward_amount = reward_amount
	add_child(panel)


# ------------------------------------------------------------------ camera --

func _update_camera(delta: float, snap := false) -> void:
	var view := get_viewport_rect().size
	var target := player.global_position + Vector2(0, -100.0)
	var want_y := _cam_pos.y
	var dy := target.y - _cam_pos.y
	if absf(dy) > 120.0:
		want_y = target.y - signf(dy) * 120.0
	elif player.is_on_floor():
		want_y = target.y
	if snap:
		_look = player.facing * 110.0
		_cam_pos = Vector2(target.x + _look, target.y)
	else:
		_look = lerpf(_look, player.facing * 110.0, 1.0 - exp(-2.2 * delta))
		_cam_pos.x = lerpf(_cam_pos.x, target.x + _look, 1.0 - exp(-9.0 * delta))
		_cam_pos.y = lerpf(_cam_pos.y, want_y, 1.0 - exp(-7.0 * delta))
	var half := view * 0.5
	_cam_pos.x = clampf(_cam_pos.x, half.x, maxf(half.x, width_px - half.x))
	_cam_pos.y = minf(_cam_pos.y, height_px - half.y)
	camera.global_position = _cam_pos


# ------------------------------------------------------------------- pause --

func toggle_pause() -> void:
	if state == "win" or Game.is_transitioning():
		return
	_pause_menu.toggle()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		toggle_pause()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		toggle_pause()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if is_inside_tree() and state == "play" and not get_tree().paused and _pause_menu \
				and OS.has_feature("mobile"):
			_pause_menu.toggle()
