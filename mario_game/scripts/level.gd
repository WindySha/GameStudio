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
##   R  rocket boots        N  ice mushroom      I  rainbow candy   U  star magnet
##   Q  surprise block (bump it from below: a star and a prize)
##   Z  cannon block        O  fire bar (stone block with fireballs going round)
##   W  floor fan (an updraft lifts the panda)
##   s  slime               x  spiky (don't stomp)
##   h  hopper              r  charger (rushes at the panda)
##   b  flyer (sideways)    v  flyer (up/down)   K  boss
##   c  cloud rider         n  empty cloud to ride
##   f  fish                j  jellyfish         u  lava ember
##   1-9  hint signs (texts in "signs")
## A level may also have a "liquid": water (swim in it) or lava (don't touch),
## filling every empty cell below "liquid_y"; "icy" ground (slippery); and a
## "form": "fly" (the whole stage on a cloud, the screen scrolls by itself) or
## "chase" (a storm follows the panda from the left).
## The robot block (Y) is not in the maps: it is added after a few failed tries.

const T := 64
const AWAKE_RANGE := 1150.0
const POWER_OF := {"M": Player.Power.BIG, "F": Player.Power.SHOOT, "L": Player.Power.GLIDE,
		"R": Player.Power.ROCKET, "N": Player.Power.ICE, "I": Game.KIND_CANDY, "U": Game.KIND_MAGNET}
const SOLID := "#BQZOY"
const FLOOR := "#=BQZOY"
## Seconds in a level before giving up counts as a failed try.
const GIVE_UP_AFTER := 15.0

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
## Surprise blocks and the robot block, by cell.
var blocks := {}
var updrafts: Array[Updraft] = []
## Slippery ground (snow and ice worlds).
var icy := false
## "", "fly" or "chase".
var form := ""
## Scrolling stages: the left edge of the screen (fly) or of the storm (chase).
var scroll_x := 0.0
var scroll_speed := 0.0
## The helper robot is playing.
var robot_mode := false
var robot: RobotHelper
## Seconds of play so far (for the time trophy).
var run_time := 0.0
var timed := false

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
var _bot: Bot
var _robot_block: Block
var _gems_before_robot := 0
var _scrolling := false
var _storm: StormWall
var _flags: Array[Checkpoint] = []
var _prune := 0.0


func _ready() -> void:
	process_physics_priority = 100       # run after the player and enemies have moved
	data = LevelData.LEVELS[Game.current_level]
	theme_name = data.theme
	dust_color = Background.setting(theme_name, "dust", dust_color)
	liquid = str(data.get("liquid", ""))
	liquid_y = float(data.get("liquid_y", 0))
	has_ceiling = bool(data.get("ceiling", false))
	is_bonus = bool(data.get("bonus", false))
	icy = bool(data.get("icy", false))
	form = str(data.get("form", ""))
	scroll_speed = float(data.get("scroll", 0))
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
	if form == "fly":
		player.endless_cloud = true
		player.mount_cloud(INF)
	if scroll_speed > 0.0:
		scroll_x = _spawn.x - (640.0 if form == "fly" else 520.0)
	if form == "chase":
		_storm = StormWall.new()
		_storm.setup(height_px, theme_name)
		_world.add_child(_storm)
		_storm.position.x = scroll_x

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
	hud.stop_robot_pressed.connect(stop_robot)
	timed = not is_bonus and Game.is_completed(Game.current_level) and not Game.is_robot_cleared(Game.current_level)
	if timed:
		hud.show_timer(Game.par_time(Game.current_level), Game.best_time(Game.current_level))
	if is_bonus:
		hud.hide_gems()
		hud.show_banner("%s · 奖励关" % Game.world_name(Game.world_of(Game.current_level)))
	elif form == "fly":
		hud.show_banner("%s  %s · 飞行关" % [Game.level_label(Game.current_level), data.name])
	elif form == "chase":
		hud.show_banner("%s  %s · 快跑关" % [Game.level_label(Game.current_level), data.name])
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
	if Game.robot_offered(Game.current_level):
		_offer_robot(_spawn, false)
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
	return c != " " and SOLID.contains(c)


## Something a creature can stand on.
func is_floor(x: int, y: int) -> bool:
	var c := cell(x, y)
	return c != " " and FLOOR.contains(c)


## Things walking enemies should turn around at.
func blocks_walkers(x: int, y: int) -> bool:
	var c := cell(x, y)
	return c != " " and "^SCEMFLTRNIUW".contains(c)


## Is this point inside the wind of a floor fan?
func wind_at(pos: Vector2) -> bool:
	for u in updrafts:
		if u.rect.has_point(pos):
			return true
	return false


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
				"M", "F", "L", "R", "N", "I", "U":
					var kind: int = POWER_OF[ch]
					var power := _add_item(Item.new(), Item.Kind.POWER, base, Rect2(base.x - 26, base.y - 52, 52, 52))
					power.index = kind
					power.phase = x * 0.9
					power.sprite = Fx.sprite(Game.ITEM_ICONS[kind - 1], true)
					power.add_child(power.sprite)
					_powers.append(power)
				"Q":
					var block := Block.new()
					block.setup(self, Vector2i(x, y), Block.Type.SURPRISE)
					_world.add_child(block)
					blocks[Vector2i(x, y)] = block
					stars_total += 1
				"Z":
					var cannon := Cannon.new()
					cannon.setup(self, Vector2i(x, y))
					_world.add_child(cannon)
				"O":
					var bar := FireBar.new()
					var hard := Game.current_level / 100.0
					var length := 3 + int(hard > 0.35) + int(hard > 0.7)
					bar.setup(self, Vector2i(x, y), length, (1.3 + hard * 1.3) * (1.0 if (x + y) % 2 == 0 else -1.0))
					_world.add_child(bar)
				"W":
					var fan := Updraft.new()
					fan.setup(self, Vector2i(x, y))
					_world.add_child(fan)
					updrafts.append(fan)
				"h", "r":
					spawn_walker("hopper" if ch == "h" else "charger", base)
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
					var flag := _add_item(Checkpoint.new(), Item.Kind.CHECKPOINT, base,
							Rect2(base.x - 22, base.y - 150, 44, 150)) as Checkpoint
					_flags.append(flag)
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
	var enemy: Enemy
	if kind == "hopper":
		enemy = Hopper.new()
	elif kind == "charger":
		enemy = Charger.new()
	else:
		enemy = Enemy.new()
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
	if touch and Game.controls_mode() == "stick":
		text = text.replace("按 [移动]", "拖动左下角的圆球").replace("[移动]", "左下角的摇杆")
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
	for i in Game.ITEM_KINDS.size():
		if Input.is_action_just_pressed("item%d" % (i + 1)) and state == "play" and not robot_mode:
			player.use_item(i + 1)
	for sign_item in _signs:
		var d := player.global_position - sign_item.global_position
		sign_item.set_near(absf(d.x) < 120.0 and d.y > -170.0 and d.y < 40.0 and state == "play")


func _physics_process(delta: float) -> void:
	if state == "play":
		run_time += delta
		if timed:
			hud.set_time(run_time)
		_touch_items()
		_track_safe_spot(delta)
		if player.magnet > 0.0:
			_attract_stars(delta)
		if form == "fly":
			_flags_by_distance()
		if player.global_position.y > height_px + 140.0:
			_fell()
		elif in_lava(player.global_position) and player.riding <= 0.0:
			Fx.burst(fx_layer, Vector2(player.global_position.x, liquid_y), "fx/dot.svg", 12,
					Color(1.0, 0.7, 0.2, 0.95), 300.0, 0.6, 0.5, 700.0, 50.0)
			_fell()
		_combo_timer -= delta
		if _combo_timer <= 0.0:
			_combo = 0
		if scroll_speed > 0.0:
			_scroll(delta)
	_prune -= delta
	if _prune <= 0.0:
		_prune = 2.0
		var alive: Array[Enemy] = []
		for e in enemies:
			if is_instance_valid(e) and not e.dead:
				alive.append(e)
		enemies = alive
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
			if robot_mode:
				return                     # gems are for the panda to find by itself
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
			_raise_flag(item as Checkpoint)
		Item.Kind.GOAL:
			_win()


func _raise_flag(flag: Checkpoint) -> void:
	if flag.raised:
		return
	flag.raise()
	_checkpoint = flag.global_position
	player.refill()


## Flying stages: a flag counts as soon as the panda flies past it, at any height.
func _flags_by_distance() -> void:
	for flag in _flags:
		if not flag.raised and player.global_position.x > flag.global_position.x:
			_raise_flag(flag)
			_checkpoint = _air_spot(flag.global_position.x, flag.global_position.y - 2.0 * T)


## A grown panda's head breaks bricks; a small one only rattles them. Any panda
## can bump surprise blocks and the robot block.
func head_bump(p: Player) -> void:
	var cy := int(floor((p.global_position.y - Player.HEIGHT - 8.0) / T))
	var done := {}
	for dx: float in [-Player.HALF_WIDTH + 3.0, 0.0, Player.HALF_WIDTH - 3.0]:
		var key := Vector2i(int(floor((p.global_position.x + dx) / T)), cy)
		if done.has(key):
			continue
		if blocks.has(key):
			done[key] = true
			_bump_block(blocks[key])
			continue
		if not bricks.has(key):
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


func _bump_block(block: Block) -> void:
	if not block.bump():
		return
	if block.type == Block.Type.ROBOT:
		start_robot()
		return
	stars_got += 1
	hud.set_stars(stars_got, stars_total)
	Fx.sparkle(fx_layer, block.position + Vector2(0, -40), Color(1, 0.93, 0.45), 10)
	var prize := Prize.new()
	prize.setup(self, block.position + Vector2(0, -20), _prize_for(block.cell))
	_world.add_child(prize)


## What a surprise block holds: decided by where it is, so a level always gives
## the same prizes. 0 = a heart, otherwise a pocket kind.
func _prize_for(c: Vector2i) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = Game.current_level * 7919 + c.x * 31 + c.y * 17
	var world := Game.world_of(Game.current_level)
	var kinds := [Player.Power.BIG, Player.Power.SHOOT]
	if world >= 2:
		kinds.append(Player.Power.GLIDE)
	if world >= 3:
		kinds.append(Player.Power.ROCKET)
	if world >= 5:
		kinds.append(Player.Power.ICE)
	var roll := rng.randf()
	if roll < 0.2 and player.hearts < Player.MAX_HEARTS:
		return 0
	if roll < 0.35:
		return Game.KIND_CANDY
	if roll < 0.5:
		return Game.KIND_MAGNET
	return kinds[rng.randi() % kinds.size()]


## The star magnet pulls in every star close to the panda.
func _attract_stars(delta: float) -> void:
	var at := player.center()
	var c0 := int(floor((at.x - 300.0) / T))
	for cx in range(c0, c0 + int(600.0 / T) + 2):
		var list: Variant = _star_cols.get(cx)
		if list == null:
			continue
		for item: Item in list:
			if not item.active:
				continue
			var d := item.position.distance_to(at)
			if d < 40.0:
				_on_touch(item)
			elif d < 280.0:
				item.position = item.position.move_toward(at, (420.0 + (280.0 - d) * 3.0) * delta)
				item.rect.position = item.position - Vector2(26, 26)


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
	var back := _safe
	if form == "fly":
		back = _air_spot(maxf(scroll_x + 260.0, player.global_position.x - 128.0), height_px * 0.4)
	elif form == "chase" and _safe.x < scroll_x + 200.0:
		back = _ground_spot(scroll_x + 260.0)
	if robot_mode:
		player.teleport(back, 1.0)
		if _bot:
			_bot.on_fell()
		return
	player.hearts -= 1
	player.hearts_changed.emit(player.hearts)
	if player.hearts <= 0:
		_die()
		return
	player.teleport(back, 2.0)
	Fx.puff(fx_layer, back + Vector2(0, -30), Color(1, 1, 1, 0.9), 10)


## The first good place to stand at or after x (used when the storm catches up).
func _ground_spot(from_x: float) -> Vector2:
	var cx0 := clampi(int(floor(from_x / T)), 1, cols - 2)
	for cx in range(cx0, cols - 1):
		for cy in range(2, rows):
			if is_floor(cx, cy) and is_floor(cx - 1, cy) and is_floor(cx + 1, cy) \
					and not is_solid(cx, cy - 1) and not is_solid(cx, cy - 2) and cell(cx, cy - 1) != "^" \
					and not in_water(Vector2(cx * T + 32.0, cy * T - 32.0)) and not (liquid == "lava" and cy * T > liquid_y):
				return Vector2(cx * T + T * 0.5, cy * T)
	return _safe


## A roomy patch of open air at or after x, as close to height `near_y` as possible (flying stages).
func _air_spot(from_x: float, near_y: float) -> Vector2:
	var cx0 := clampi(int(floor(from_x / T)), 1, cols - 2)
	var want := clampi(int(floor(near_y / T)), 1, rows - 2)
	for cx in range(cx0, cols - 1):
		for k in rows:
			for cy: int in [want - k, want + k]:
				if cy < 1 or cy > rows - 3:
					continue
				var roomy := true
				for dx in [-1, 0, 1]:
					for dy in [-1, 0, 1]:
						if is_solid(cx + dx, cy + dy):
							roomy = false
				if roomy:
					return Vector2(cx * T + T * 0.5, (cy + 1) * T - 2.0)
	return _checkpoint


# ------------------------------------------------------------- scrolling --

## Flying stages scroll by themselves; in chase stages a storm follows the panda.
func _scroll(delta: float) -> void:
	var view := get_viewport_rect().size
	if not _scrolling:
		# Start once the panda sets off (or after a moment).
		_scrolling = player.global_position.x > _spawn.x + T * 1.5 or run_time > 4.0
		if not _scrolling:
			return
	var end_x := width_px - (view.x if form == "fly" else T * 12.0)
	scroll_x = minf(scroll_x + scroll_speed * delta, end_x)
	var carried := robot != null and robot.carrying
	if form == "chase":
		_storm.position.x = scroll_x
		var off := _cam_pos.x - view.x * 0.5 - scroll_x
		hud.set_storm_warning(off > 0.0 and off < 520.0)
		if player.global_position.x < scroll_x + 10.0 and not carried:
			_caught()
		return
	# Flying: the panda has to stay on the moving screen.
	var left := scroll_x + 30.0
	var right := scroll_x + view.x - 60.0
	if player.global_position.x > right:
		player.global_position.x = right
	if player.global_position.x < left and not carried:
		if _room_at(Vector2(left + 2.0, player.global_position.y)):
			player.global_position.x = left + 2.0
		else:
			_caught()                                  # squeezed against a wall


## Would the panda fit with its feet at `feet`?
func _room_at(feet: Vector2) -> bool:
	for x: float in [feet.x - Player.HALF_WIDTH + 2.0, feet.x + Player.HALF_WIDTH - 2.0]:
		for y: float in [feet.y - 2.0, feet.y - Player.HEIGHT * 0.5, feet.y - Player.HEIGHT + 2.0]:
			if is_solid(int(floor(x / T)), int(floor(y / T))):
				return false
	return true


func _caught() -> void:
	Audio.play_sfx("hurt", -2.0, 0.8)
	var back := _air_spot(scroll_x + 300.0, player.global_position.y) if form == "fly" else _ground_spot(scroll_x + 300.0)
	if not robot_mode:
		player.hearts -= 1
		player.hearts_changed.emit(player.hearts)
		if player.hearts <= 0:
			_die()
			return
	player.teleport(back, 2.0)
	Fx.puff(fx_layer, back + Vector2(0, -30), Color(1, 1, 1, 0.9), 12)
	hud.show_banner("被追上了！快往前跑！" if form == "chase" else "别被挤出画面哦！")


## Out of hearts: go back to the last flag with full hearts. There is no "game over".
## Every time counts as a failed try; after a few the robot block is offered.
func _die() -> void:
	if state != "play":
		return
	state = "dying"
	Game.add_fail(Game.current_level)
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
	if scroll_speed > 0.0:
		scroll_x = _checkpoint.x - (640.0 if form == "fly" else 760.0)
		_scrolling = false
		run_time = maxf(run_time, 4.0)
	_update_camera(0.0, true)
	if Game.robot_offered(Game.current_level) and not robot_mode:
		if _robot_block == null:
			_offer_robot(_checkpoint, true)
		elif absf(_robot_block.position.x - _checkpoint.x) > 6.0 * T and not _robot_block.used:
			_robot_block.queue_free()
			blocks.erase(_robot_block.cell)
			_set_cell(_robot_block.cell, " ")
			_robot_block = null
			_offer_robot(_checkpoint, true)


# ------------------------------------------------------------------- robot --

func _set_cell(c: Vector2i, ch: String) -> void:
	_map[c.y] = _map[c.y].substr(0, c.x) + ch + _map[c.y].substr(c.x + 1)


## Puts the robot block over a good spot near `near` (where the panda starts).
func _offer_robot(near: Vector2, announce: bool) -> void:
	var cx := int(floor(near.x / T))
	var g := int(floor((near.y + 6.0) / T))       # the row the panda stands on
	for dx: int in [1, 2, -1, 3, 0, -2, 4]:
		var x := cx + dx
		for gy in range(g - 1, mini(g + 4, rows)):
			if not is_floor(x, gy) or cell(x, gy) == "~":
				continue
			var ok := gy - 3 >= 0
			for k in range(1, 5):
				if cell(x, gy - k) != " ":
					ok = false
			if ok and form != "fly" and in_water(Vector2(x * T + 32.0, (gy - 1) * T + 32.0)):
				ok = false
			if not ok:
				break
			var at := Vector2i(x, gy - 3)
			_robot_block = Block.new()
			_robot_block.setup(self, at, Block.Type.ROBOT)
			_world.add_child(_robot_block)
			blocks[at] = _robot_block
			_set_cell(at, "Y")
			if announce:
				hud.show_banner("太难了吗？顶一顶机器人砖块！")
			return


## The robot block was bumped: the helper robot plays for the panda.
func start_robot() -> void:
	if robot_mode or state != "play":
		return
	robot_mode = true
	_gems_before_robot = gems
	robot = RobotHelper.new()
	var from := _robot_block.position if _robot_block else player.center() + Vector2(0, -120)
	robot.setup(self, from)
	_world.add_child(robot)
	if _bot == null:
		_bot = Bot.new()
		_bot.level = self
		_bot.report = Game.debug.has("robot")
		add_child(_bot)
	_bot.assist = true
	_bot.robot = robot
	player.invincible = 0.0
	player.rig.modulate.a = 1.0
	Audio.play_sfx("robot", -2.0)
	hud.show_banner("机器人小铁来帮忙啦！看它怎么过关～")
	hud.set_robot(true)
	for item in _gems:
		if item.kind == Item.Kind.GEM and item.active:
			item.modulate.a = 0.3


## "I'll do it myself": the robot flies off and the controls come back.
func stop_robot() -> void:
	if not robot_mode or state != "play":
		return
	robot_mode = false
	if _bot:
		_bot.queue_free()
		_bot = null
	player.bot_input = null
	if robot:
		robot.leave()
		robot = null
	player.invincible = 1.5
	hud.set_robot(false)
	for item in _gems:
		if item.kind == Item.Kind.GEM and item.active:
			item.modulate.a = 0.55 if Game.gems_mask(Game.current_level) & (1 << item.index) else 1.0


## Leaving a level from the pause menu after trying for a while counts as a failed try.
func give_up() -> void:
	if state == "play" and not robot_mode and run_time > GIVE_UP_AFTER:
		Game.add_fail(Game.current_level)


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
	player.endless_cloud = false
	player.dismount()
	Game.carry_power = player.power
	player.rig.modulate.a = 1.0
	player.rig.set_pose(PandaRig.Pose.CHEER)
	Audio.duck_music(3.2)
	Audio.play_sfx("win")
	var by_robot := robot_mode
	if robot:
		robot.leave()
		hud.set_robot(false)
	var trophy := Game.complete_level(Game.current_level, _gems_before_robot if by_robot else gems, stars_got,
			by_robot, 0.0 if by_robot or is_bonus else run_time)
	# Bonus stages can be replayed for ever, so they pay a little less into the money box.
	var coins := 0 if by_robot else (mini(stars_got, 30) if is_bonus else stars_got)
	Game.add_coins(coins)
	var hop := create_tween()
	hop.tween_property(player, "global_position", goal.seat(), 0.35).set_trans(Tween.TRANS_SINE)
	await hop.finished
	Fx.sparkle(fx_layer, goal.global_position + Vector2(0, -150), Color(1, 0.95, 0.5), 24)
	goal.take_off(player)
	await get_tree().create_timer(1.7).timeout
	var panel := LevelComplete.new()
	panel.setup(Game.current_level, _gems_before_robot if by_robot else gems, stars_got, stars_total)
	panel.reward_kind = reward_kind
	panel.reward_amount = reward_amount
	panel.by_robot = by_robot
	panel.coins = coins
	panel.trophy = trophy
	panel.seconds = 0.0 if by_robot or is_bonus else run_time
	add_child(panel)


# ------------------------------------------------------------------ camera --

func _update_camera(delta: float, snap := false) -> void:
	var view := get_viewport_rect().size
	var target := player.global_position + Vector2(0, -100.0)
	if form == "fly":
		target.y = player.global_position.y - 30.0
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
	if form == "fly" and scroll_speed > 0.0:
		_cam_pos.x = scroll_x + half.x                 # the screen moves by itself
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
