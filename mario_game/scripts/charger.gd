class_name Charger
extends Enemy
## 冲冲猪: trots along slowly, but when it spots the panda on its own level it
## scrapes the ground for a moment and then charges. Stomp it, or jump over it -
## after a charge it has to catch its breath. The node origin is at the feet.

const CHARGE_SPEED := 390.0
const SIGHT := 360.0

var _state := "walk"
var _timer := 0.0


func setup(p_level: Level, _kind: String, _theme: String) -> void:
	level = p_level
	kind = "charger"
	z_index = 3
	stompable = true
	half_width = 30.0
	height = 46.0
	speed = 36.0 * speed_scale()
	sprite = Fx.sprite("enemies/charger.svg", true)
	add_child(sprite)
	_t = randf() * 6.0


func _physics_process(delta: float) -> void:
	if dead or not level.is_awake(global_position.x) or _tick_frozen(delta):
		return
	_t += delta
	var p := level.player
	match _state:
		"walk":
			_walk(delta, speed)
			var wobble := sin(_t * 9.0) * 0.05
			sprite.scale = _base_scale * Vector2(1.0 + wobble, 1.0 - wobble)
			sprite.position.x = 0.0
			var dx := p.global_position.x - global_position.x
			if absf(p.global_position.y - global_position.y) < 44.0 and absf(dx) < SIGHT and absf(dx) > 20.0 \
					and p.control and level.state == "play":
				dir = 1 if dx > 0.0 else -1
				_state = "warn"
				_timer = maxf(0.3, 0.6 - Game.world_of(Game.current_level) * 0.012)
				Audio.play_sfx("crumble", -10.0, 1.6)
		"warn":
			_timer -= delta
			sprite.position.x = sin(_t * 70.0) * 3.0
			sprite.scale = _base_scale * Vector2(1.1, 0.9)
			if fmod(_t, 0.12) < delta:
				Fx.dust(level.fx_layer, global_position - Vector2(dir * 20.0, 0), level.dust_color)
			if _timer <= 0.0:
				sprite.position.x = 0.0
				_state = "charge"
		"charge":
			sprite.scale = _base_scale * Vector2(1.15, 0.9)
			if fmod(_t, 0.07) < delta:
				Fx.dust(level.fx_layer, global_position, level.dust_color)
			if not _walk(delta, CHARGE_SPEED * (0.85 + speed_scale() * 0.15)):
				_state = "rest"
				_timer = 1.2
				Fx.puff(level.fx_layer, global_position + Vector2(0, -24), Color(1, 1, 1, 0.9), 6)
		"rest":
			_timer -= delta
			sprite.scale = _base_scale * Vector2(1.0, 0.92 + sin(_t * 12.0) * 0.04)
			if _timer <= 0.0:
				_state = "walk"
	sprite.flip_h = dir < 0
	_check_player()
