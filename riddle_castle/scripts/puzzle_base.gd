extends Control
## A puzzle pop-up: a cream panel in the middle of the screen, drawn by code and played
## with taps only. Subclasses (scripts/puzzles/*.gd) override setup(), paint(), act(),
## auto_steps() and reset().
##
## Immediate-mode input: while painting, call zone(rect, action) for everything that can
## be tapped; a tap on that rectangle then calls act(action). The test bot and the owl's
## "let me show you" play auto_steps() through the very same act().
##
## The panel is size_px big (at most 1040 x 570 so it fits every phone); its top 104 px
## hold the title and the one-line help text, so content starts at y = TOP.

signal solved
signal closed

const Art = preload("res://scripts/art.gd")
const UI = preload("res://scripts/ui.gd")
const TOP := 104.0

var screen: Control                 # the RoomScreen
var params := {}                    # whatever the room passed to open_puzzle()
var title := ""
var help := ""
var size_px := Vector2(900, 560)
var can_reset := false              # show the "start over" button
var live := false                   # true = repaint every frame (animated puzzles)
var locked := false                 # taps are ignored (during demonstrations)
var done := false
var board: Control
var zones: Array = []               # [Rect2, action] pairs from the last paint
var t := 0.0

var _btn_close: Button
var _btn_reset: Button
var _shake := 0.0


# ------------------------------------------------------------ for subclasses to override

## Read params and prepare the starting position. Set title / help / size_px / can_reset here.
func setup() -> void:
	pass


## Draw the content on ci (the panel, origin at its top-left corner) and register zones.
func paint(_ci: Control) -> void:
	pass


## Apply one action. Call finish() when the puzzle is solved, wrong() for a wrong answer.
func act(_action: Variant) -> void:
	pass


## The list of actions that solves the puzzle from its starting position.
func auto_steps() -> Array:
	return []


## Back to the starting position.
func reset() -> void:
	pass


# --------------------------------------------------------------------- helpers

func zone(rect: Rect2, action: Variant) -> void:
	zones.append([rect, action])


func has_zone(action: Variant) -> bool:
	for z in zones:
		if typeof(z[1]) == typeof(action) and z[1] == action:
			return true
	return false


## A drawn push button that is also a zone. Returns nothing; taps arrive in act(action).
func button(ci: CanvasItem, rect: Rect2, label: String, action: Variant, fill := Art.GOLD, font_size := 30) -> void:
	Art.slab(ci, rect, fill, minf(18.0, rect.size.y * 0.3))
	Art.ctext(ci, rect.get_center(), label, font_size, Art.INK)
	zone(rect.grow(4), action)


## Friendly "not quite": the panel shakes and the owl may comment.
func wrong(message := "") -> void:
	Audio.sfx("wrong")
	_shake = 0.35
	if message != "" and screen:
		screen.say(message, "think")


func say(message: String, mood := "normal") -> void:
	if screen:
		screen.say(message, mood)


## The puzzle is solved: tell the room at once, celebrate, then close.
func finish() -> void:
	if done:
		return
	done = true
	locked = false
	Audio.sfx("solve")
	board.queue_redraw()
	solved.emit()
	if screen == null or screen.fast or not is_inside_tree():
		close()
		return
	await get_tree().create_timer(1.3).timeout
	close()


func close() -> void:
	if is_queued_for_deletion():
		return
	closed.emit()
	queue_free()


## Handles a tap that hit a zone (also used by the bot).
func press(action: Variant) -> void:
	if locked or done:
		return
	act(action)
	board.queue_redraw()


## The owl demonstrates the solution, one move at a time.
func auto_play() -> void:
	if done or locked:
		return
	reset()
	locked = true
	board.queue_redraw()
	var steps := auto_steps()
	# long solutions are shown faster, so a demonstration never takes much over half a minute
	var pause := clampf(30.0 / maxf(1.0, steps.size()), 0.2, 0.6)
	for action in steps:
		await get_tree().create_timer(pause).timeout
		if not is_inside_tree() or done:
			return
		Audio.sfx("move")
		act(action)
		board.queue_redraw()
	locked = false


# ------------------------------------------------------------------- internals

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	setup()
	board = Control.new()
	board.size = size_px
	board.pivot_offset = size_px * 0.5
	board.draw.connect(_paint_board)
	board.gui_input.connect(_board_input)
	add_child(board)
	_btn_close = UI.round_button("close", 58, Art.PINK)
	_btn_close.position = Vector2(size_px.x - 72, 14)
	_btn_close.pressed.connect(close)
	board.add_child(_btn_close)
	if can_reset:
		_btn_reset = UI.round_button("reset", 58, Art.CREAM.darkened(0.06))
		_btn_reset.position = Vector2(14, 14)
		_btn_reset.pressed.connect(func() -> void:
			if not locked and not done:
				reset()
				board.queue_redraw())
		board.add_child(_btn_reset)
	resized.connect(_layout)
	_layout()
	if screen and not screen.fast:
		board.scale = Vector2(0.9, 0.9)
		board.modulate.a = 0.0
		var tw := create_tween().set_parallel()
		tw.tween_property(board, "scale", Vector2.ONE * _fit(), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(board, "modulate:a", 1.0, 0.12)


## Room left for the panel: the screen minus the button columns and the owl's strip.
func _area() -> Rect2:
	return Rect2(108, 12, size.x - 216, size.y - 12 - 132)


func _fit() -> float:
	var area := _area()
	return minf(1.0, minf(area.size.x / size_px.x, area.size.y / size_px.y))


func _layout() -> void:
	var area := _area()
	board.scale = Vector2.ONE * _fit()
	board.position = area.position + (area.size - size_px) * 0.5
	queue_redraw()


func _process(delta: float) -> void:
	t += delta
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta)
		var area := _area()
		board.position.x = area.position.x + (area.size.x - size_px.x) * 0.5 + sin(_shake * 60.0) * 14.0 * _shake
	if live or _shake > 0.0:
		board.queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(Art.NAVY, 0.74))


func _paint_board() -> void:
	zones.clear()
	Art.box(board, Rect2(Vector2.ZERO, size_px), Art.CREAM, 30, Art.INK, 4, 16)
	Art.ctext(board, Vector2(size_px.x * 0.5, 42), title, 38, Art.INK)
	if help != "":
		Art.ctext(board, Vector2(size_px.x * 0.5, 84), help, 24, Color("7a6a8c"))
	paint(board)
	if done:
		var band := Rect2(size_px.x * 0.5 - 190, size_px.y * 0.5 - 46, 380, 92)
		Art.box(board, band, Art.GREEN, 26, Art.INK, 4, 10)
		Art.ctext(board, band.get_center(), "解开啦！", 46, Art.WHITE, Art.INK, 8)


func _board_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i in range(zones.size() - 1, -1, -1):
			if zones[i][0].has_point(event.position):
				press(zones[i][1])
				return
