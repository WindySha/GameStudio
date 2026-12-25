extends Node
## Sound effects and background music (autoload "Audio").
## Missing audio files are tolerated so the game still runs without them.
## Everything goes quiet while the app is in the background.

const SFX_DIR := "res://assets/audio/sfx/"
const MUSIC_DIR := "res://assets/audio/music/"
const SFX_NAMES: Array[String] = [
	"tap", "page", "locked", "toggle_on", "toggle_off", "found_1", "found_2", "found_3", "found_4",
	"found_5", "found_6", "wrong", "calm", "hint", "star", "whoosh", "pop", "boing", "win", "cheer",
	"unlock", "hello",
]
const MUSIC_DB := -8.0
const SFX_DB := -3.0
const VOICES := 8

var _sfx := {}
var _voices: Array[AudioStreamPlayer] = []
var _last_played := {}
var _music: AudioStreamPlayer
var _track := ""
var _fade: Tween
var _away := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for sfx_name in SFX_NAMES:
		var path := SFX_DIR + sfx_name + ".wav"
		if ResourceLoader.exists(path):
			_sfx[sfx_name] = load(path)
	for i in VOICES:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)
	_music = AudioStreamPlayer.new()
	_music.volume_db = MUSIC_DB
	add_child(_music)


func sfx(sfx_name: String, pitch := 1.0, volume_db := 0.0) -> void:
	if not Game.save.sfx or not _sfx.has(sfx_name) or _away:
		return
	# The same sound fired several times within a few milliseconds only gets louder.
	var now := Time.get_ticks_msec()
	if now - int(_last_played.get(sfx_name, -1000)) < 45:
		return
	_last_played[sfx_name] = now
	var voice := _voices[0]
	for candidate in _voices:
		if not candidate.playing:
			voice = candidate
			break
	if voice.playing:
		for candidate in _voices:
			if candidate.get_playback_position() > voice.get_playback_position():
				voice = candidate
	voice.stream = _sfx[sfx_name]
	voice.volume_db = SFX_DB + volume_db
	voice.pitch_scale = pitch
	voice.play()


## Starts a looping music track (fading out the current one). "" stops the music.
func music(track: String) -> void:
	if track == _track:
		return
	_track = track
	refresh_music()


func refresh_music() -> void:
	if _fade:
		_fade.kill()
	var path := MUSIC_DIR + _track + ".ogg"
	if not Game.save.music or _track == "" or not ResourceLoader.exists(path):
		_fade = create_tween()
		_fade.tween_property(_music, "volume_db", -50.0, 0.3)
		_fade.tween_callback(_music.stop)
		return
	var stream: AudioStream = load(path)
	if stream is AudioStreamOggVorbis:
		stream.loop = true
	if _music.playing and _music.stream == stream:
		_fade = create_tween()
		_fade.tween_property(_music, "volume_db", MUSIC_DB, 0.3)
		return
	_fade = create_tween()
	if _music.playing:
		_fade.tween_property(_music, "volume_db", -50.0, 0.4)
	_fade.tween_callback(func() -> void:
		_music.stream = stream
		_music.volume_db = -30.0
		_music.play())
	_fade.tween_property(_music, "volume_db", MUSIC_DB, 0.9)


## Softer music while a jingle plays.
func duck(seconds: float) -> void:
	if not _music.playing:
		return
	var tw := create_tween()
	tw.tween_property(_music, "volume_db", MUSIC_DB - 12.0, 0.2)
	tw.tween_interval(seconds)
	tw.tween_property(_music, "volume_db", MUSIC_DB, 0.8)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			_set_away(true)
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_WM_WINDOW_FOCUS_IN:
			_set_away(false)


func _set_away(away: bool) -> void:
	if away == _away or _music == null:
		return
	_away = away
	_music.stream_paused = away
	for voice in _voices:
		voice.stream_paused = away


func is_away() -> bool:
	return _away
