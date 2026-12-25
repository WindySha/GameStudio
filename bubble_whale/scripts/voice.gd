extends Node
## Spoken guidance (autoload "Voice") through the device's own text-to-speech, in the
## language the game is set to. No speech is shipped with the game. When the device has
## no voice for the language (or the browser has not been tapped yet) nothing is said,
## and the game is made so that it is understood without it.

## The same sentence is not repeated within this many seconds.
const REPEAT_GAP := 8.0

var _last := {}
var _voices := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func has_tts() -> bool:
	return DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH)


## Is there a voice for the current language on this device right now?
func available() -> bool:
	return _voice_for(Game.lang) != ""


## Says the text of a key from strings.gd. `gap`: seconds before the same key may be
## said again.
func say(key: String, gap := REPEAT_GAP) -> void:
	if not Game.save.voice or not has_tts():
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last.get(key, -1000.0)) < gap:
		return
	var voice := _voice_for(Game.lang)
	if voice == "":
		return
	_last[key] = now
	DisplayServer.tts_stop()
	DisplayServer.tts_speak(Game.t(key), voice, 80, 1.15, 0.95)


func stop() -> void:
	if has_tts():
		DisplayServer.tts_stop()


func _voice_for(lang: String) -> String:
	if _voices.has(lang):
		return _voices[lang]
	if not has_tts():
		return ""
	var want := "zh" if lang == "zh" else "en"
	var prefer := "CN" if lang == "zh" else "US"
	var best := ""
	var best_preferred := false
	for voice: Dictionary in DisplayServer.tts_get_voices():
		var code := str(voice.get("language", ""))
		var low := code.to_lower()
		if not (low.begins_with(want) or (want == "zh" and low.begins_with("cmn"))):
			continue
		var preferred := code.to_upper().contains(prefer)
		if best == "" or (preferred and not best_preferred):
			best = str(voice.get("id", ""))
			best_preferred = preferred
	# Voices can turn up late (browsers, Android), so only a hit is remembered.
	if best != "":
		_voices[lang] = best
	return best
