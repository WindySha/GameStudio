extends Node
## Sound effects and background music (autoload "Audio").
## Missing audio files are tolerated so the game still runs without them.

const SFX_DIR := "res://assets/audio/sfx/"
const MUSIC_DIR := "res://assets/audio/music/"
const SFX_NAMES: Array[String] = [
	"jump", "jump2", "star", "gem", "heart", "stomp", "hurt", "fall", "spring",
	"checkpoint", "crumble", "click", "whoosh", "win", "victory",
	"power", "bonk", "boom", "zap", "robot", "freeze", "rocket", "coin",
]
const MUSIC_DB := -9.0
## Effects are mixed a little below full scale so several at once (plus music) don't clip.
const SFX_DB := -4.0
const VOICES := 10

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


func play_sfx(sfx_name: String, volume_db := 0.0, pitch := 1.0, pitch_variation := 0.0) -> void:
	if not Game.save.sfx or not _sfx.has(sfx_name):
		return
	# The same sound fired many times within a few milliseconds just gets louder; skip repeats.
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
		# Everything is busy: steal the voice that has been playing the longest.
		for candidate in _voices:
			if candidate.get_playback_position() > voice.get_playback_position():
				voice = candidate
	voice.stream = _sfx[sfx_name]
	voice.volume_db = SFX_DB + volume_db
	voice.pitch_scale = pitch + randf_range(-pitch_variation, pitch_variation)
	voice.play()


## Starts a looping music track (cross-fading from the current one). "" stops the music.
func play_music(track: String) -> void:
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
		(stream as AudioStreamOggVorbis).loop = true
	_fade = create_tween()
	if _music.playing:
		_fade.tween_property(_music, "volume_db", -50.0, 0.3)
	_fade.tween_callback(func() -> void:
		_music.stream = stream
		_music.volume_db = MUSIC_DB - 14.0
		_music.play())
	_fade.tween_property(_music, "volume_db", MUSIC_DB, 0.6)


## Temporarily lowers the music (e.g. under the level-complete fanfare).
func duck_music(seconds: float) -> void:
	if not _music.playing:
		return
	if _fade:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(_music, "volume_db", MUSIC_DB - 16.0, 0.2)
	_fade.tween_interval(seconds)
	_fade.tween_property(_music, "volume_db", MUSIC_DB, 0.8)
