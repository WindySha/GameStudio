class_name Goal
extends Item
## The hot-air balloon that carries the panda off at the end of every level.

var _lift: Node2D
var _front: Sprite2D
var _t := 0.0
var _flying := false


func _ready() -> void:
	kind = Kind.GOAL
	_lift = Node2D.new()
	add_child(_lift)
	var back := Fx.sprite("items/basket_back.svg", true)
	_lift.add_child(back)
	var balloon := Fx.sprite("items/balloon.svg", true)
	balloon.position = Vector2(0, -44)
	_lift.add_child(balloon)
	_front = Fx.sprite("items/basket_front.svg", true)
	_front.z_index = 6      # in front of the panda (z 5) once it has climbed in
	_lift.add_child(_front)


func _process(delta: float) -> void:
	_t += delta
	if not _flying:
		_lift.position.y = -6.0 + sin(_t * 2.0) * 3.0
		_lift.rotation = sin(_t * 1.3) * 0.02


## Where the panda should stand inside the basket.
func seat() -> Vector2:
	return global_position + Vector2(0, -14)


## Lifts off, taking `passenger` along. Returns the tween so the caller can wait for it.
func take_off(passenger: Node2D) -> Tween:
	_flying = true
	var start := passenger.global_position
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_lift, "position:y", -620.0, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(passenger, "global_position:y", start.y - 614.0, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(_lift, "position:x", 90.0, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(passenger, "global_position:x", start.x + 90.0, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	return tw
