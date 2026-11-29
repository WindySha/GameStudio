extends "res://scripts/room_base.gd"
## Base class of rooms 7-30: room_base plus a few conveniences on top of the shared prop
## library (scripts/props.gd). Rooms still write their own on_tap / on_use / hints /
## walkthrough exactly as rooms 1-6 do; this only shortens the common parts.

const Props = preload("res://scripts/props.gd")
const CODE_LOCK := "res://scripts/puzzles/code_lock.gd"
const QUIZ := "res://scripts/puzzles/quiz.gd"


## Wall and floor across the whole stage (see Props.backdrop for the styles).
func backdrop(wall_style: String, wall: Color, floor_style: String, floor: Color, horizon := 500.0, seed_n := 1) -> void:
	Props.backdrop(self, wall_style, wall, floor_style, floor, horizon, seed_n)


## Twinkle on something the player has not looked at yet.
func glint(p: Vector2, show := true) -> void:
	if show:
		Props.glint(self, p, t)


## A combination lock; on_done runs once it opens.
func lock(code: Array, lock_title: String, on_done: Callable, lock_help := "", label := Callable()) -> void:
	var params := {"code": code, "title": lock_title}
	if lock_help != "":
		params["help"] = lock_help
	if label.is_valid():
		params["label"] = label
	open_puzzle(CODE_LOCK, params, on_done)
