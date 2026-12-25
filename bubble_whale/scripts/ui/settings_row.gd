extends Control
## The four switches, all pictures: music, sound effects, the talking voice, and the
## language (中 / EN).

const Btn = preload("res://scripts/ui/btn.gd")

var buttons: Array[Control] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	buttons = [
		Btn.make("aqua", "music", _toggle.bind("music")),
		Btn.make("aqua", "sound", _toggle.bind("sfx")),
		Btn.make("aqua", "voice", _toggle.bind("voice")),
		Btn.make("pink", "", _language),
	]
	for b in buttons:
		add_child(b)
	refresh()


func refresh() -> void:
	buttons[0].set_icon("music", not Game.save.music)
	buttons[1].set_icon("sound", not Game.save.sfx)
	buttons[2].set_icon("voice", not Game.save.voice)
	buttons[3].set_text("中" if Game.lang == "zh" else "EN")


## Lays the buttons out from `at`, in a row or a column.
func arrange(at: Vector2, button: float, gap: float, vertical := false) -> void:
	position = at
	for i in buttons.size():
		var step := (button + gap) * i
		buttons[i].position = Vector2(0.0, step) if vertical else Vector2(step, 0.0)
		buttons[i].size = Vector2(button, button)
	size = extent(button, gap, vertical)


static func extent(button: float, gap: float, vertical := false) -> Vector2:
	var long := button * 4.0 + gap * 3.0
	return Vector2(button, long) if vertical else Vector2(long, button)


func _toggle(key: String) -> void:
	var on := Game.toggle(key)
	if key == "music":
		Audio.refresh_music()
	elif key == "voice":
		if on:
			Voice.say("say_voice_on", 0.0)
		else:
			Voice.stop()
	refresh()


func _language() -> void:
	Game.set_lang("en" if Game.lang == "zh" else "zh")
	refresh()
	Voice.say("say_title", 0.0)
