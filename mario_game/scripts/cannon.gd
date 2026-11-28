class_name Cannon
extends StaticBody2D
## A cannon block. When the panda comes close it fires cannonballs at it, a
## little more often in later worlds. The block itself is solid ground.

const T := 64

var level: Level
var interval := 3.0
var _timer := 1.0
var _sprite: Sprite2D
var _difficulty := 0.0


func setup(p_level: Level, cell: Vector2i) -> void:
	level = p_level
	position = Vector2(cell.x * T + T * 0.5, cell.y * T + T * 0.5)
	collision_layer = 1
	collision_mask = 0
	z_index = 1
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(T, T)
	shape.shape = box
	add_child(shape)
	_sprite = Fx.sprite("items/cannon.svg")
	add_child(_sprite)
	_difficulty = Game.current_level / 100.0
	interval = lerpf(3.4, 1.6, clampf(_difficulty, 0.0, 1.0))
	_timer = 0.8 + fmod(cell.x * 0.37, 1.0)


func _physics_process(delta: float) -> void:
	if not level.is_awake(position.x):
		return
	var p := level.player
	var dx := p.global_position.x - position.x
	_sprite.flip_h = dx > 0.0
	_timer -= delta
	if _timer > 0.0 or level.state != "play" or not p.control:
		return
	if absf(dx) < 640.0 and absf(dx) > 80.0 and absf(p.center().y - position.y) < 300.0:
		_timer = interval
		_fire(1 if dx > 0.0 else -1)


func _fire(side: int) -> void:
	var cell := Vector2i(int(floor(position.x / T)) + side, int(floor(position.y / T)))
	if level.is_solid(cell.x, cell.y):
		return
	var ball := Cannonball.new()
	ball.setup_ball(level, position + Vector2(side * 40.0, -4.0), side, _difficulty)
	level.add_object(ball)
	level.enemies.append(ball)
	Audio.play_sfx("boom", -6.0, 1.0, 0.08)
	Fx.puff(level.fx_layer, position + Vector2(side * 44.0, -4.0), Color(0.9, 0.9, 0.92, 0.9), 7)
	_sprite.position.x = -side * 6.0
	create_tween().tween_property(_sprite, "position:x", 0.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
