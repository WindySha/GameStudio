extends RefCounted
## The rules of one picture, without any drawing: which differences are found, what a tap
## means, when a hint is due. Time comes in from outside (milliseconds), so the tests can
## play hours in an instant.
##
## Nothing here can be lost: there is no score that goes down, no timer that runs out and
## no count of mistakes. A wrong tap is just "not here".

const Scene = preload("res://scripts/scene.gd")

## Taps closer together than this are one tap (a bouncing finger).
const DEBOUNCE_MS := 260
## This many wrong taps within SPAM_WINDOW_MS mean "tapping everywhere": a short rest.
const SPAM_TAPS := 4
const SPAM_WINDOW_MS := 2600
const REST_MS := 1700
## Hints: after this long without finding anything a sparkle starts to wander near a
## difference, and it gets closer step by step.
const HINT_AFTER_MS := 20000
const HINT_STEP_MS := 12000
const HINT_MAX := 3

var zones: Array = []
var found: Array[bool] = []
var found_count := 0
var hint_stage := 0        # 0 = none, 1 = wide area, 2 = closer, 3 = right on it
var hint_zone := -1
var rest_until := 0

var _last_tap := -100000
var _progress_at := 0
var _wrong: Array[int] = []


func setup(level: Dictionary, now: int) -> void:
	zones = Scene.zones(level)
	found.clear()
	for z in zones:
		found.append(false)
	found_count = 0
	hint_stage = 0
	hint_zone = -1
	rest_until = 0
	_last_tap = -100000
	_progress_at = now
	_wrong.clear()


func total() -> int:
	return zones.size()


func complete() -> bool:
	return found_count == zones.size()


func zone_at(p: Vector2) -> int:
	for i in zones.size():
		if not found[i] and Scene.in_zone(zones[i], p):
			return i
	return -1


## A finger touched a picture at p (picture units; the same for both pictures).
## Answers {"r": ...}: "found" (+ "zone", "nth", "last"), "wrong", "rest" (too many wild
## taps: a short pause begins) or "ignored" (bounce, pause, or already finished).
func tap(p: Vector2, now: int) -> Dictionary:
	if complete() or now < rest_until or now - _last_tap < DEBOUNCE_MS:
		return {"r": "ignored"}
	_last_tap = now
	var i := zone_at(p)
	if i >= 0:
		return _find(i, now)
	_wrong.append(now)
	while not _wrong.is_empty() and now - _wrong[0] > SPAM_WINDOW_MS:
		_wrong.pop_front()
	if _wrong.size() >= SPAM_TAPS:
		_wrong.clear()
		rest_until = now + REST_MS
		return {"r": "rest"}
	return {"r": "wrong"}


func _find(i: int, now: int) -> Dictionary:
	found[i] = true
	found_count += 1
	_progress_at = now
	_wrong.clear()
	hint_stage = 0
	hint_zone = -1
	return {"r": "found", "zone": i, "nth": found_count, "last": complete()}


## Call regularly. True when the hint just got stronger.
func tick(now: int) -> bool:
	if complete():
		return false
	var idle := now - _progress_at
	var due := 0
	if idle >= HINT_AFTER_MS:
		due = mini(HINT_MAX, 1 + (idle - HINT_AFTER_MS) / HINT_STEP_MS)
	if due > hint_stage:
		hint_stage = due
		if hint_zone < 0 or found[hint_zone]:
			hint_zone = _next_unfound()
		return true
	return false


## The hint button: always allowed, costs nothing, and goes straight to a clear hint.
func ask_hint(now: int) -> int:
	if complete():
		return -1
	if hint_zone < 0 or found[hint_zone]:
		hint_zone = _next_unfound()
	hint_stage = mini(HINT_MAX, maxi(2, hint_stage + 1))
	# The automatic hints carry on from here instead of starting over.
	_progress_at = mini(_progress_at, now - HINT_AFTER_MS - (hint_stage - 1) * HINT_STEP_MS)
	return hint_zone


func _next_unfound() -> int:
	for i in zones.size():
		if not found[i]:
			return i
	return -1


## For a screen that was rebuilt (or a test): the same state again.
func snapshot() -> Dictionary:
	return {"found": found.duplicate(), "hint_stage": hint_stage, "hint_zone": hint_zone}
