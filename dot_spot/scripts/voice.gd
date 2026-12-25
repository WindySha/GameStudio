extends Node
## Spoken guidance (autoload "Voice") with the device's own text-to-speech, in the game's
## language. Purely an extra: when the device has no voice for the language (or the browser
## has not been touched yet) nothing is said and the pictures, icons and sounds carry on.

var _ids := {}          # language -> voice id ("" = looked, found none)
var _looked_at := {}
var _last_key := ""
var _last_ms := -100000


func available() -> bool:
	return DisplayServer.get_name() != "headless" and DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH) \
		and not Game.args.has("--quiet")


func _voice_for(lang: String) -> String:
	# Voices can arrive a moment after the app starts, so an empty answer is asked again later.
	var now := Time.get_ticks_msec()
	if _ids.get(lang, "") != "" or now - int(_looked_at.get(lang, -100000)) < 3000:
		return _ids.get(lang, "")
	_looked_at[lang] = now
	var found := DisplayServer.tts_get_voices_for_language(lang)
	if found.is_empty() and lang == "zh":
		for code: String in ["zh-CN", "zh_CN", "cmn", "zh-Hans", "zh-TW"]:
			found = DisplayServer.tts_get_voices_for_language(code)
			if not found.is_empty():
				break
	_ids[lang] = found[0] if not found.is_empty() else ""
	return _ids[lang]


## Says the text of a key from scripts/strings.gd. Returns true when something is spoken.
func say(key: String, interrupt := true, before := "") -> bool:
	if not Game.save.voice or not available():
		return false
	var now := Time.get_ticks_msec()
	if key == _last_key and now - _last_ms < 2500:
		return false
	var id := _voice_for(Game.lang)
	if id == "":
		return false
	_last_key = key
	_last_ms = now
	DisplayServer.tts_speak(before + Game.t(key), id, 80, 1.15, 0.95, 0, interrupt)
	return true


func hush() -> void:
	if available():
		DisplayServer.tts_stop()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		hush()
