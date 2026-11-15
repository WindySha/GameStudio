extends Node2D
## One escape room. A room is a 1280 x 720 "stage" drawn entirely from its saved state.
## Subclasses (scripts/rooms/roomN.gd) list the hotspots, draw the room and react to taps;
## the RoomScreen that hosts the room supplies the inventory, the owl, hints and pop-ups.
##
## Keep everything the player must tap inside x 110..1170, y 20..640: the screen edges
## hold the buttons, and wide phones only show more wall on the left and right.

const Art = preload("res://scripts/art.gd")
const W := 1280.0
const H := 720.0

var screen: Control             # the RoomScreen hosting this room
var st := {}                    # saved state: flags and counters (JSON-friendly values only)
var inv: Array = []             # ids of the items being carried
var clues: Array = []           # ids of the clues already in the notebook
var spots: Array = []           # hotspots, later ones on top: {id, rect, when}
var t := 0.0                    # seconds in the room, for idle animation
var animated := false           # true = redraw every frame (rooms with moving things)


# ------------------------------------------------------------ for subclasses to override

## Items that can be carried: id -> {"name": ..., "desc": ...}.
func room_items() -> Dictionary:
	return {}


## Notebook clues: id -> title.
func room_clues() -> Dictionary:
	return {}


## Called once: add_spot() every hotspot here.
func setup() -> void:
	pass


## What the owl says when the room is entered for the first time.
func intro() -> String:
	return ""


## Draw the whole room from st / inv (stage coordinates, 0..1280 x 0..720).
func draw_room() -> void:
	pass


## Draw an item inside r (used for the inventory slots, r is about 70 x 70).
func draw_item(_ci: CanvasItem, _id: String, _r: Rect2) -> void:
	pass


## Draw a notebook clue inside r (about 720 x 400).
func draw_clue(_ci: CanvasItem, _id: String, _r: Rect2) -> void:
	pass


## A hotspot was tapped with no item selected.
func on_tap(_id: String) -> void:
	pass


## An item was used on a hotspot. Return true when that made sense.
func on_use(_item: String, _id: String) -> bool:
	return false


## Ordered steps of the solution, for the hint button:
## [{"done": bool, "tips": [gentle, clearer, answer], "spot": hotspot id (optional),
##   "puzzle": file name of the puzzle this step is about, e.g. "code_lock" (optional),
##   "auto": true when the owl may solve that open puzzle after the last tip (optional)}]
func hints() -> Array:
	return []


## Complete solution for the test bot: ["tap", id] / ["use", item, id] / ["solve"] / ["close"].
func walkthrough() -> Array:
	return []


# --------------------------------------------------------------------- helpers

func on(flag: String) -> bool:
	return bool(st.get(flag, false))


## Sets a flag (or any value) and saves / redraws.
func turn_on(flag: String, value: Variant = true) -> void:
	st[flag] = value
	changed()


func num(key: String) -> int:
	return int(st.get(key, 0))


## Call after changing st by hand.
func changed() -> void:
	queue_redraw()
	if screen:
		screen.room_changed()


## Hotspot. "when" is an optional Callable returning whether it can be tapped right now.
func add_spot(id: String, rect: Rect2, when := Callable()) -> void:
	spots.append({"id": id, "rect": rect, "when": when})


func spot_rect(id: String) -> Rect2:
	for spot in spots:
		if spot.id == id:
			return spot.rect
	return Rect2()


func spot_enabled(spot: Dictionary) -> bool:
	return not spot.when.is_valid() or bool(spot.when.call())


## Topmost enabled hotspot under a stage position ("" when there is none).
func spot_at(p: Vector2) -> String:
	for i in range(spots.size() - 1, -1, -1):
		var spot: Dictionary = spots[i]
		if spot.rect.has_point(p) and spot_enabled(spot):
			return spot.id
	return ""


func has(item: String) -> bool:
	return inv.has(item)


## Puts an item in the inventory (with a little fly-in from the last tapped place).
func give(item: String) -> void:
	if not inv.has(item):
		inv.append(item)
		if screen:
			screen.item_gained(item)
	changed()


## Removes an item that has been used up.
func drop(item: String) -> void:
	inv.erase(item)
	changed()


## The owl speaks. mood: "normal", "happy", "think", "wow".
func say(text: String, mood := "normal") -> void:
	if screen:
		screen.say(text, mood)


## Adds a clue to the notebook (first time) and opens it.
func show_clue(id: String) -> void:
	var is_new := not clues.has(id)
	if is_new:
		clues.append(id)
		changed()
	if screen:
		screen.open_notebook(id, is_new)


## Opens a puzzle pop-up. on_solved is called the moment it is solved.
func open_puzzle(script_path: String, params := {}, on_solved := Callable()) -> void:
	if screen:
		screen.open_puzzle(script_path, params, on_solved)


func sfx(sound: String, pitch := 1.0) -> void:
	Audio.sfx(sound, pitch)


## The door is open: the room is finished.
func escape() -> void:
	if screen:
		screen.room_escaped()


# ------------------------------------------------------------------- internals

func _process(delta: float) -> void:
	t += delta
	if animated:
		queue_redraw()


func _draw() -> void:
	draw_room()
