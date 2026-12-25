extends Node2D
## The picture of one field. It works in board units (one bubble = 1.0) and is placed on
## the screen by fit(): folding or turning the device only changes that one transform,
## never anything on the board.
##
## The picture decides nothing. It plays back the events its field wrote down (see
## field.gd) and keeps a Mirror of the board that the self-test compares with the real
## one.

const Art = preload("res://scripts/view/art.gd")
const Board = preload("res://scripts/sim/board.gd")
const Field = preload("res://scripts/sim/field.gd")
const Mirror = preload("res://scripts/sim/mirror.gd")
const Sparks = preload("res://scripts/view/sparks.gd")
const Aim = preload("res://scripts/view/aim.gd")

signal fired
signal landed(removed: int, bounces: int, at: Vector2)
signal sent(count: int, at: Vector2)
signal cancelled(count: int)
signal warned(count: int)
signal arrived(count: int)
signal row_came
signal helper_came
signal cleared
signal lost

const TEX := float(Art.BUBBLE_PX)
const POP_GAP := 0.055
const GRAVITY := 30.0
## Room under the launcher when the character sits below it, in board units ...
const FOOT_BELOW := 2.3
## ... and when it stands beside the board (wide screens), with the width it needs there.
const FOOT_BESIDE := 0.55
const HERO_COL := 3.1
const PAD := 0.22
const NEXT_SIZE := 0.62

var field: Field
var who := "pupu"
var is_player := true
var full_aim := true
var mirror := Mirror.new()
## Vector2i -> Sprite2D, exactly the bubbles the mirror knows.
var sprites := {}
var unit := 60.0
var mood := "happy"
## Where the character is: 0 under the launcher, -1 left of the board, 1 right of it.
var hero_side := 0

var _back: Node2D
var _grid: Node2D
var _fx: Node2D
var _front: Node2D
var _waiting := 0
var _aim: Node2D
var _sparks: Node2D
var _hero: Sprite2D
var _cur: Sprite2D
var _nxt: Sprite2D
var _nxt_ring: Sprite2D
var _fly: Sprite2D
var _fly_trace := {}
var _fly_time := 0.0
var _fly_total := 0.0
var _fly_leg := 0
var _falling: Array[Dictionary] = []
var _recoil := 0.0
var _cheer := 0.0
var _blink := 0.0
var _blink_in := 3.0
var _time := 0.0
var _shake := 0.0
var _origin := Vector2.ZERO
var _aim_shown := false
var _danger := 0.0
var _over := false
var _shown_mood := ""
var _pop_serial := 0


func setup(p_field: Field, p_who: String, p_is_player: bool, p_full_aim: bool) -> void:
	field = p_field
	who = p_who
	is_player = p_is_player
	full_aim = p_full_aim
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_back = Node2D.new()
	_back.draw.connect(_draw_back)
	add_child(_back)
	_grid = Node2D.new()
	add_child(_grid)
	_hero = Sprite2D.new()
	add_child(_hero)
	_nxt_ring = _sprite(Art.soap(), 0.92 / 128.0)
	add_child(_nxt_ring)
	_nxt = _bubble_sprite(field.nxt)
	add_child(_nxt)
	_cur = _bubble_sprite(field.cur)
	add_child(_cur)
	_aim = Aim.new()
	_aim.full = full_aim
	_aim.visible = false
	add_child(_aim)
	_fx = Node2D.new()
	add_child(_fx)
	_front = Node2D.new()
	_front.draw.connect(_draw_front)
	add_child(_front)
	_sparks = Sparks.new()
	add_child(_sparks)
	mirror.reset(field)
	for cell: Vector2i in mirror.grid:
		_add(cell, mirror.grid[cell])
	_place_launcher()
	_set_mood("happy")
	field.events.clear()


# ------------------------------------------------------------------ where things are

func size_units(side := 99) -> Vector2:
	if side == 99:
		side = hero_side
	return Vector2(
		field.board.cols + PAD * 2.0 + (HERO_COL if side != 0 else 0.0),
		field.board.start.y + 0.5 + (FOOT_BELOW if side == 0 else FOOT_BESIDE) + PAD)


## How large a bubble would be in this rectangle with the character at `side`.
func unit_for(rect: Rect2, side: int) -> float:
	var need := size_units(side)
	return minf(rect.size.x / need.x, rect.size.y / need.y)


## Puts the board into a rectangle of the screen, as large as it fits.
func fit(rect: Rect2, side := 0) -> void:
	hero_side = side
	var need := size_units()
	unit = minf(rect.size.x / need.x, rect.size.y / need.y)
	var corner := rect.position + (rect.size - need * unit) * 0.5
	_origin = corner + Vector2(PAD + (HERO_COL if side < 0 else 0.0), PAD) * unit
	scale = Vector2(unit, unit)
	position = _origin
	_place_launcher()
	_back.queue_redraw()


## The rectangle on the screen that board and character cover together.
func screen_rect() -> Rect2:
	return Rect2(_origin - Vector2(PAD + (HERO_COL if hero_side < 0 else 0.0), PAD) * unit, size_units() * unit)


## The rectangle of the glass frame alone.
func frame_rect() -> Rect2:
	return Rect2(_origin - Vector2(PAD, PAD) * unit, Vector2(field.board.cols + PAD * 2.0, _frame_bottom() + PAD) * unit)


## The strip beside the board where the character stands (wide screens only).
func hero_column() -> Rect2:
	var f := frame_rect()
	var w := HERO_COL * unit
	return Rect2(f.position.x - w if hero_side < 0 else f.end.x, f.position.y, w, f.size.y)


func _frame_bottom() -> float:
	return field.board.start.y + (0.62 if hero_side == 0 else 0.5 + FOOT_BESIDE)


func _hero_width() -> float:
	return 2.8 if hero_side == 0 else 2.85


func _hero_home() -> Vector2:
	if hero_side == 0:
		return launcher() + Vector2(0.0, 1.5)
	var x := -PAD - HERO_COL * 0.5 if hero_side < 0 else field.board.cols + PAD + HERO_COL * 0.5
	return Vector2(x, _frame_bottom() - 1.25)


func to_screen(p: Vector2) -> Vector2:
	return _origin + p * unit


func center(cell: Vector2i) -> Vector2:
	var offset := ((cell.y + mirror.parity) & 1) == 1
	return Vector2(cell.x + (1.0 if offset else 0.5), 0.5 + cell.y * Board.H)


func launcher() -> Vector2:
	return field.board.start


func next_spot() -> Vector2:
	return field.board.start + Vector2(-(field.board.cols * 0.5 - 0.8), 0.5 if hero_side != 0 else 0.02)


## The angle a finger at this place on the screen asks for.
func angle_to(screen_point: Vector2) -> float:
	var p := (screen_point - _origin) / unit
	var d := p - field.board.start
	if d.y > -0.15:
		d.y = -0.15
	return Board.clamp_angle(atan2(d.x, -d.y))


func _sprite(tex: Texture2D, k: float) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.scale = Vector2(k, k)
	return s


func _bubble_sprite(color: int) -> Sprite2D:
	return _sprite(Art.bubble(color), 1.0 / TEX)


func _add(cell: Vector2i, color: int) -> Sprite2D:
	var s := _bubble_sprite(color)
	s.position = center(cell)
	s.set_meta("color", color)
	_grid.add_child(s)
	sprites[cell] = s
	return s


func _place_launcher() -> void:
	_cur.position = launcher()
	_nxt.position = next_spot()
	_nxt.scale = Vector2.ONE * NEXT_SIZE / TEX
	_nxt_ring.position = next_spot()
	var tex := Art.character(who, "happy")
	_hero.scale = Vector2.ONE * (_hero_width() / tex.get_width())
	_hero.position = _hero_home()


# ------------------------------------------------------------------ aiming

func show_aim(angle: float, strength := 1.0) -> void:
	if not field.can_fire():
		hide_aim()
		return
	var tr: Dictionary = field.aim(angle)
	_aim.strength = strength
	_aim.show_trace(tr, field.cur, center(tr.cell) if tr.cell != Board.NO_CELL else Vector2.ZERO)
	_aim_shown = true
	# The launcher bubble leans the way it will go.
	_cur.position = launcher() + Vector2(sin(angle), -cos(angle)) * 0.12


func hide_aim() -> void:
	if _aim_shown:
		_aim.clear()
		_aim_shown = false
		_cur.position = launcher()


# ------------------------------------------------------------------ every frame

func _process(delta: float) -> void:
	if field == null:
		return
	_time += delta
	for e: Dictionary in field.events:
		mirror.apply(e)
		_play(e)
	field.events.clear()
	_move_fly(delta)
	_move_falling(delta)
	_recoil = move_toward(_recoil, 0.0, delta * 3.2)
	_cheer = maxf(0.0, _cheer - delta)
	_shake = maxf(0.0, _shake - delta * 2.6)
	var wobble := Vector2(sin(_time * 47.0), cos(_time * 39.0)) * _shake * 0.05 * unit
	position = _origin + wobble
	_update_hero(delta)
	var waiting := field.incoming_total()
	if waiting > 0 or _waiting > 0:
		_waiting = waiting
		_front.queue_redraw()
	# The line at the bottom glows when the pile comes close.
	var want := 0.0
	if field.battle and not _over:
		var gap: int = field.limit_row - 1 - field.board.lowest_row()
		want = 1.0 if gap <= 1 else (0.5 if gap <= 2 else 0.0)
	if absf(want - _danger) > 0.01 or want > 0.0:
		_danger = move_toward(_danger, want, delta * 2.0)
		_back.queue_redraw()


func _update_hero(delta: float) -> void:
	var next_mood := "happy"
	if _over:
		next_mood = "happy"
	elif _cheer > 0.0:
		next_mood = "cheer"
	elif is_worried():
		next_mood = "nervous"
	mood = next_mood
	_blink_in -= delta
	if _blink_in <= 0.0:
		_blink = 0.13
		_blink_in = randf_range(2.4, 5.0)
	_blink = maxf(0.0, _blink - delta)
	_set_mood("blink" if (mood == "happy" and _blink > 0.0) else mood)
	# Breathing, a jump of joy, a squash when a bubble is blown.
	var tex := _hero.texture
	var base := _hero_width() / tex.get_width()
	var bob := sin(_time * 2.2) * 0.035
	var squash := _recoil * 0.16
	var hop := absf(sin(_time * 9.0)) * 0.16 if _cheer > 0.0 else 0.0
	var tremble := sin(_time * 31.0) * 0.012 if mood == "nervous" else 0.0
	_hero.scale = Vector2(base * (1.0 + squash * 0.8), base * (1.0 - squash))
	_hero.position = _hero_home() + Vector2(tremble, bob + _recoil * 0.2 - hop)


func is_worried() -> bool:
	if not field.battle:
		return field.board.lowest_row() >= field.limit_row - 2
	return field.incoming_total() > 0 or field.board.lowest_row() >= field.limit_row - 3


func _set_mood(expr: String) -> void:
	if expr != _shown_mood:
		_shown_mood = expr
		_hero.texture = Art.character(who, expr)


func cheer(seconds := 1.4) -> void:
	_cheer = maxf(_cheer, seconds)


# ------------------------------------------------------------------ playing back events

func _play(e: Dictionary) -> void:
	match e.type:
		"fire":
			_on_fire(e)
		"land":
			_on_land(e)
		"row":
			_on_row(e)
		"arrive":
			_on_arrive(e)
		"helper":
			_on_helper(e)
		"swap", "reload":
			_refresh_launcher(true)
		"warn":
			warned.emit(int(e.n))
		"send":
			pass
		"over":
			_over = true
			var tw := create_tween()
			tw.tween_property(_grid, "modulate", Color(0.78, 0.84, 0.95, 0.8), 0.6)
			lost.emit()
		"cleared":
			cleared.emit()


func _refresh_launcher(pop_in: bool) -> void:
	_cur.texture = Art.bubble(field.cur)
	_nxt.texture = Art.bubble(field.nxt)
	if pop_in:
		_cur.scale = Vector2.ONE * 0.5 / TEX
		var tw := create_tween()
		tw.tween_property(_cur, "scale", Vector2.ONE / TEX, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_nxt.scale = Vector2.ONE * 0.3 / TEX
		var tw2 := create_tween()
		tw2.tween_property(_nxt, "scale", Vector2.ONE * NEXT_SIZE / TEX, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_fire(e: Dictionary) -> void:
	hide_aim()
	if _fly != null:
		_fly.queue_free()
	_fly = _bubble_sprite(int(e.color))
	_fly.position = launcher()
	_fx.add_child(_fly)
	_fly_trace = e.trace
	_fly_total = maxf(float(e.time), 0.001)
	_fly_time = 0.0
	_fly_leg = 1
	_recoil = 1.0
	_sparks.burst(launcher() + Vector2(0, 0.3), Color(1, 1, 1, 0.7), 5, 2.0, 0.09)
	if is_player:
		Audio.sfx("shoot")
	else:
		Audio.sfx("shoot", 0.84, -9.0)
	_refresh_launcher(true)
	fired.emit()


func _move_fly(delta: float) -> void:
	if _fly == null:
		return
	_fly_time += delta
	var pts: PackedVector2Array = _fly_trace.points
	var want := clampf(_fly_time / _fly_total, 0.0, 1.0) * float(_fly_trace.length)
	var run := 0.0
	for i in range(1, pts.size()):
		var seg := pts[i - 1].distance_to(pts[i])
		if want <= run + seg or i == pts.size() - 1:
			_fly.position = pts[i - 1].lerp(pts[i], clampf((want - run) / maxf(seg, 1e-6), 0.0, 1.0))
			if i > _fly_leg:
				# It just went round a corner: that was a wall.
				_fly_leg = i
				_sparks.ring(pts[i - 1], Color(1, 1, 1, 0.9), 0.35)
				_sparks.twinkle(pts[i - 1], Color(1, 0.95, 0.6), 3, 0.5)
				Audio.sfx("bounce", 1.0, 0.0 if is_player else -9.0)
			break
		run += seg
	_fly.rotation += delta * 5.0


func _on_land(e: Dictionary) -> void:
	if _fly != null:
		_fly.queue_free()
		_fly = null
	var cell: Vector2i = e.cell
	var at := center(cell)
	var s := _add(cell, int(e.color))
	var popped: Array = e.popped
	var dropped: Array = e.dropped
	var quiet := 0.0 if is_player else -9.0
	if popped.is_empty():
		Audio.sfx("snap", 1.0, quiet)
		# It sticks with a little bounce, and its neighbours give way and come back.
		s.scale = Vector2.ONE * 1.18 / TEX
		create_tween().tween_property(s, "scale", Vector2.ONE / TEX, 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	for other: Vector2i in sprites:
		if other == cell:
			continue
		var d: Vector2 = center(other) - at
		var dist := d.length()
		if dist < 2.1:
			var push := d.normalized() * (0.11 if dist < 1.1 else 0.04) * TEX
			var n: Sprite2D = sprites[other]
			n.offset = push
			create_tween().tween_property(n, "offset", Vector2.ZERO, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	# Pops, one after the other, each a note higher.
	_pop_serial += 1
	for k in popped.size():
		var pc: Vector2i = popped[k]
		var ps: Sprite2D = sprites.get(pc)
		if ps == null:
			continue
		sprites.erase(pc)
		_pop_later(ps, k * POP_GAP, k, int(e.popped_colors[k]), quiet)
	var after := popped.size() * POP_GAP + 0.04
	for k in dropped.size():
		var dc: Vector2i = dropped[k]
		var ds: Sprite2D = sprites.get(dc)
		if ds == null:
			continue
		sprites.erase(dc)
		_fall_later(ds, after + k * 0.025, k, quiet)
	var removed := popped.size() + dropped.size()
	if removed > 0:
		if removed >= 5:
			_shake = minf(1.0, 0.35 + removed * 0.05)
			cheer(1.5)
		elif not field.battle:
			cheer(0.8)
		if removed >= 6 and is_player:
			get_tree().create_timer(after + 0.1).timeout.connect(func() -> void: Audio.sfx("combo"))
	if int(e.cancelled) > 0:
		cancelled.emit(int(e.cancelled))
	if int(e.sent) > 0:
		sent.emit(int(e.sent), to_screen(at))
	landed.emit(removed, int(e.bounces), to_screen(at))


func _pop_later(s: Sprite2D, delay: float, index: int, color: int, quiet: float) -> void:
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(func() -> void:
		if not is_instance_valid(s):
			return
		Audio.pop(index, quiet)
		_sparks.ring(s.position, Color(1, 1, 1, 0.95), 0.5)
		_sparks.burst(s.position, Art.bubble_color(color).lightened(0.25), 6, 3.4, 0.12)
		if index % 3 == 0:
			_sparks.twinkle(s.position, Color(1, 1, 0.85), 2, 0.6))
	tw.tween_property(s, "scale", Vector2.ONE * 1.35 / TEX, 0.09)
	tw.parallel().tween_property(s, "modulate:a", 0.0, 0.09)
	tw.tween_callback(s.queue_free)


func _fall_later(s: Sprite2D, delay: float, index: int, quiet: float) -> void:
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(func() -> void:
		if not is_instance_valid(s):
			return
		s.reparent(_fx)
		_falling.append({"s": s, "v": Vector2(randf_range(-1.6, 1.6), randf_range(-4.5, -2.0)), "spin": randf_range(-6.0, 6.0), "bounced": false})
		if index % 2 == 0:
			Audio.sfx("drop", randf_range(0.85, 1.4), -4.0 + quiet, 40))


func _move_falling(delta: float) -> void:
	if _falling.is_empty():
		return
	var floor_y: float = _frame_bottom() + 0.6
	var right: float = field.board.cols - 0.5
	var i := _falling.size() - 1
	while i >= 0:
		var f: Dictionary = _falling[i]
		var s: Sprite2D = f.s
		var v: Vector2 = f.v
		v.y += GRAVITY * delta
		s.position += v * delta
		s.rotation += float(f.spin) * delta
		if s.position.x < 0.5 or s.position.x > right:
			s.position.x = clampf(s.position.x, 0.5, right)
			v.x = -v.x * 0.6
		f.v = v
		var k := clampf((floor_y - s.position.y) / 1.6, 0.0, 1.0)
		s.modulate.a = k
		if s.position.y >= floor_y:
			_sparks.burst(Vector2(s.position.x, floor_y - 0.3), Color(1, 1, 1, 0.8), 4, 2.4, 0.1)
			if i % 3 == 0:
				Audio.sfx("splash", randf_range(0.9, 1.2), -8.0 if is_player else -16.0, 120)
			s.queue_free()
			_falling.remove_at(i)
		i -= 1


func _on_row(e: Dictionary) -> void:
	# Everything is one row lower now. The mirror has already moved its keys.
	var moved := {}
	for cell: Vector2i in sprites:
		moved[cell + Vector2i(0, 1)] = sprites[cell]
	sprites = moved
	for child in _grid.get_children():
		(child as Node2D).position.y += Board.H
	# Offset rows swapped sides, so every bubble is put on its exact new place.
	for cell: Vector2i in sprites:
		(sprites[cell] as Sprite2D).position = center(cell)
	var colors: Array = e.colors
	for c in colors.size():
		_add(Vector2i(c, 0), int(colors[c]))
	_grid.position.y = -Board.H
	create_tween().tween_property(_grid, "position:y", 0.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Audio.sfx("row", 1.0, 0.0 if is_player else -9.0)
	row_came.emit()


func _on_arrive(e: Dictionary) -> void:
	var list: Array = e.bubbles
	var from_y: float = field.board.start.y + 1.0
	for i in list.size():
		var g: Dictionary = list[i]
		var s := _add(g.cell, int(g.color))
		var to := s.position
		s.position = Vector2(float(g.x), from_y)
		s.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_interval(i * 0.06)
		tw.tween_property(s, "modulate:a", 1.0, 0.05)
		tw.parallel().tween_property(s, "position", to, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if not list.is_empty():
		Audio.sfx("arrive", 1.0, 0.0 if is_player else -9.0)
		_shake = maxf(_shake, 0.3)
	arrived.emit(list.size())


func _on_helper(e: Dictionary) -> void:
	var cells: Array = e.cells
	var y := 0.0
	for cell: Vector2i in cells:
		y = maxf(y, center(cell).y)
	var width: float = field.board.cols
	# The starfish spins across and the bubbles pop as it passes.
	var star := _sprite(Art.character("star", "cheer"), 1.7 / Art.CHARACTER_PX)
	star.position = Vector2(-1.2, y - 0.6)
	_fx.add_child(star)
	var tw := create_tween()
	tw.tween_property(star, "position:x", width + 1.2, 0.9)
	tw.parallel().tween_property(star, "rotation", TAU * 2.0, 0.9)
	tw.tween_callback(star.queue_free)
	for k in cells.size():
		var cell: Vector2i = cells[k]
		var s: Sprite2D = sprites.get(cell)
		if s == null:
			continue
		sprites.erase(cell)
		var delay := clampf((s.position.x + 1.2) / (width + 2.4), 0.0, 1.0) * 0.9
		var s_ref := s
		var tw2 := create_tween()
		tw2.tween_interval(delay)
		tw2.tween_callback(func() -> void:
			if is_instance_valid(s_ref):
				_sparks.twinkle(s_ref.position, Color(1, 0.95, 0.6), 3, 0.7)
				_sparks.ring(s_ref.position, Color(1, 1, 1, 0.9), 0.5))
		tw2.tween_property(s, "scale", Vector2.ONE * 1.3 / TEX, 0.1)
		tw2.parallel().tween_property(s, "modulate:a", 0.0, 0.1)
		tw2.tween_callback(s.queue_free)
	Audio.sfx("helper")
	helper_came.emit()


## Sparkles all over the board (a level is cleared, a round is won).
func celebrate() -> void:
	cheer(4.0)
	for i in 10:
		var p := Vector2(randf_range(0.5, field.board.cols - 0.5), randf_range(0.5, field.board.start.y))
		get_tree().create_timer(i * 0.12).timeout.connect(func() -> void:
			_sparks.twinkle(p, Color(1, 0.95, 0.6), 5, 1.4)
			_sparks.ring(p, Color(1, 1, 1, 0.8), 0.6))


# ------------------------------------------------------------------ the frame

## Bubbles that are on their way wait along the bottom of the board, more and more
## restless as their three seconds run out; from there they will float up.
func _draw_front() -> void:
	if _waiting <= 0 or field.incoming.is_empty():
		return
	var board := field.board
	var w: float = board.cols
	var left := clampf(float(field.incoming[0].t) / Field.WARN_TIME, 0.0, 1.0)
	var y: float = _frame_bottom() - 0.42
	var soap := Art.soap()
	var dot := Art.dot()
	var n := mini(_waiting, 14)
	for i in n:
		# Spread over the width, leaving the launcher free.
		var k := (i + 0.5) / n
		var x := 0.55 + k * (w - 1.1)
		if absf(x - board.start.x) < 0.95:
			x = board.start.x + (0.95 if x >= board.start.x else -0.95)
		var jitter := (1.0 - left) * 0.09
		var p := Vector2(x + sin(_time * 23.0 + i * 1.7) * jitter, y + sin(_time * 6.0 + i) * 0.06 - (1.0 - left) * 0.1)
		var r := 0.3
		_front.draw_texture_rect(dot, Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(1.0, 0.5, 0.6, 0.55 + 0.3 * (1.0 - left)))
		_front.draw_texture_rect(soap, Rect2(p - Vector2(r, r) * 1.05, Vector2(r, r) * 2.1), false, Color.WHITE)
	# The rim of the board glows.
	var glow := 0.35 + 0.35 * sin(_time * 9.0)
	var rect := Rect2(-PAD, -PAD, w + PAD * 2.0, _frame_bottom() + PAD)
	var rim := rounded(rect, 0.55)
	rim.append(rim[0])
	_front.draw_polyline(rim, Color(1.0, 0.45, 0.55, glow), 0.11, true)


static func rounded(rect: Rect2, r: float, steps := 8) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var corners := [
		[rect.position + Vector2(r, r), PI], [Vector2(rect.end.x - r, rect.position.y + r), -PI / 2.0],
		[rect.end - Vector2(r, r), 0.0], [Vector2(rect.position.x + r, rect.end.y - r), PI / 2.0],
	]
	for c: Array in corners:
		for i in steps + 1:
			var a: float = float(c[1]) + (PI / 2.0) * i / steps
			pts.append(Vector2(c[0]) + Vector2(cos(a), sin(a)) * r)
	return pts


func _draw_back() -> void:
	var board := field.board
	var w: float = board.cols
	var bottom: float = _frame_bottom()
	var rect := Rect2(-PAD, -PAD, w + PAD * 2.0, bottom + PAD)
	# A soft shadow, the glass, a bright rim: the two long sides are the walls.
	_back.draw_colored_polygon(rounded(rect.grow(0.07), 0.62), Color(0.02, 0.1, 0.3, 0.22))
	_back.draw_colored_polygon(rounded(rect, 0.55), Color(0.06, 0.2, 0.5, 0.36))
	var inner := rect.grow(-0.1)
	_back.draw_colored_polygon(rounded(inner, 0.46), Color(0.75, 0.92, 1.0, 0.1))
	var rim := rounded(rect, 0.55)
	rim.append(rim[0])
	_back.draw_polyline(rim, Color(1, 1, 1, 0.75), 0.07, true)
	if hero_side != 0:
		# With the character beside the board, the bubble waits in a shell.
		var cup := Art.scenery("cup")
		var cw := 1.7
		var ch := cw * cup.get_height() / cup.get_width()
		_back.draw_texture_rect(cup, Rect2(board.start.x - cw * 0.5, board.start.y + 0.5 - ch * 0.62, cw, ch), false)
	if field.battle:
		# The line no bubble may cross.
		var y: float = (field.limit_row - 1) * Board.H + 1.04
		var c := Color(1.0, 0.62, 0.72, 0.75).lerp(Color(1.0, 0.4, 0.5, 1.0), _danger * (0.6 + 0.4 * sin(_time * 7.0)))
		var x := 0.1
		while x < w - 0.1:
			_back.draw_line(Vector2(x, y), Vector2(minf(x + 0.3, w - 0.1), y), c, 0.07 + 0.03 * _danger, true)
			x += 0.52
