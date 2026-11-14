class_name Crumble
extends StaticBody2D
## A cracked stone block that shakes and drops away shortly after the panda
## steps on it, then grows back.

const T := 64
const SHAKE_TIME := 0.7
const RESPAWN_TIME := 2.6

var level: Level
var _sprite: Sprite2D
var _shape: CollisionShape2D
var _state := 0      # 0 idle, 1 shaking, 2 gone
var _timer := 0.0


func setup(cell: Vector2i) -> void:
	position = Vector2(cell.x * T + T * 0.5, cell.y * T)
	collision_layer = 1
	collision_mask = 0
	z_index = 1
	_shape = CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(T, 24.0)
	_shape.shape = box
	_shape.position = Vector2(0, 12)
	_shape.one_way_collision = true
	_shape.one_way_collision_margin = 8.0
	add_child(_shape)
	_sprite = Fx.sprite("items/crumble.svg")
	_sprite.position = Vector2(0, 14)
	add_child(_sprite)


func _physics_process(delta: float) -> void:
	match _state:
		0:
			var p := level.player
			if p.is_on_floor() and absf(p.global_position.y - global_position.y) < 6.0 \
					and absf(p.global_position.x - global_position.x) < T * 0.5 + Player.HALF_WIDTH - 2.0:
				_state = 1
				_timer = SHAKE_TIME
				Audio.play_sfx("crumble", -6.0)
		1:
			_timer -= delta
			_sprite.position.x = sin(_timer * 70.0) * 2.5
			if _timer <= 0.0:
				_state = 2
				_timer = RESPAWN_TIME
				_shape.set_deferred("disabled", true)
				_sprite.position.x = 0.0
				Fx.burst(level.fx_layer, global_position + Vector2(0, 14), "fx/puff.svg", 6, Color(0.85, 0.87, 0.92, 0.9), 90.0, 0.4, 0.35, 300.0)
				var tw := create_tween().set_parallel(true)
				tw.tween_property(_sprite, "position:y", 150.0, 0.45).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
				tw.tween_property(_sprite, "modulate:a", 0.0, 0.45)
		2:
			_timer -= delta
			if _timer <= 0.0:
				_state = 0
				_shape.set_deferred("disabled", false)
				_sprite.position = Vector2(0, 14)
				_sprite.scale = Vector2(0.1, 0.1)
				var tw := create_tween().set_parallel(true)
				tw.tween_property(_sprite, "scale", Vector2(0.5, 0.5), 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				tw.tween_property(_sprite, "modulate:a", 1.0, 0.2)
