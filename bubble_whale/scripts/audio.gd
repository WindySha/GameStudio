extends Node
## Sound effects and music (autoload "Audio"). All of it is made by tools/gen_audio.py.
## Missing files are tolerated, so the game still runs without them.

const SFX_DIR := "res://assets/audio/sfx/"
const MUSIC_DIR := "res://assets/audio/music/"
const SFX_NAMES: Array[String] = [
	"tap", "locked", "shoot", "bounce", "snap", "pop", "drop", "splash", "swap", "send",
	"warn", "tick", "arrive", "cancel", "row", "helper", "star", "combo", "hint", "win", "again",
]
## Chain pops climb this scale (D major pentatonic over the pop's own D).
const POP_STEPS: Array[float] = [1.0, 1.125, 1.25, 1.5, 1.6667, 2.0, 2.25, 2.5]
const MUSIC_DB := -8.0
const SFX_DB := -3.0
const VOICES := 12

var _sfx := {}
var _voices: Array[AudioStreamPlayer] = []
var _last_played := {}
var _music: AudioStreamPlayer
var _track := ""
var _fade: Tween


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


func sfx(sfx_name: String, pitch := 1.0, volume_db := 0.0, min_gap_ms := 30) -> void:
	if not Game.save.sfx or not _sfx.has(sfx_name):
		return
	# The same sound fired several times within a few milliseconds only gets louder.
	var now := Time.get_ticks_msec()
	if now - int(_last_played.get(sfx_name, -1000)) < min_gap_ms:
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


## The n-th pop of a chain (0, 1, 2 ...): each one a step up the scale, and past the
## top of it a little higher still.
func pop(n: int, volume_db := 0.0) -> void:
	var lap := n / POP_STEPS.size()
	var pitch := POP_STEPS[n % POP_STEPS.size()] * (1.0 + 0.5 * lap)
	sfx("pop", minf(pitch, 2.6), -1.0 + volume_db, 18)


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


## The app went to the background (or came back): the music waits with the game.
func set_paused(paused: bool) -> void:
	_music.stream_paused = paused
	for voice in _voices:
		voice.stream_paused = paused


## Softer music under a jingle or behind the pause panel.
func duck(on: bool) -> void:
	if not _music.playing or not Game.save.music:
		return
	if _fade:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(_music, "volume_db", MUSIC_DB - (9.0 if on else 0.0), 0.25)
