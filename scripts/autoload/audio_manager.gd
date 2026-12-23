extends Node

## Layered acoustic ambience, randomized-pitch physical foley SFX pool, and voice ducking.
## Strictly uses node-bound Tweens (never freed SceneTree timer lambdas).

const SFX_POOL_SIZE: int = 8

var _ambience_a: AudioStreamPlayer = null
var _ambience_b: AudioStreamPlayer = null
var _music_player: AudioStreamPlayer = null
var _voice_player: AudioStreamPlayer = null
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0
var _played_voices: Dictionary = {}
var _ambience_base_db: float = -10.0
var _music_base_db: float = -14.0
var _duck_tween: Tween = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	_ambience_a = _make_player("AmbienceA", -10.0)
	_ambience_b = _make_player("AmbienceB", -12.0)
	_music_player = _make_player("MusicPlayer", -14.0)
	_voice_player = _make_player("VoicePlayer", -2.0)
	_voice_player.finished.connect(_on_voice_finished)

	for i: int in range(SFX_POOL_SIZE):
		_sfx_pool.append(_make_player("SFX_%d" % i, -6.0))

func _make_player(pname: String, vol_db: float) -> AudioStreamPlayer:
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	p.name = pname
	p.volume_db = vol_db
	add_child(p)
	return p

func start_atrium_soundscape() -> void:
	_play_loop(_ambience_a, "res://assets/audio/amb_atrium_baths.wav", _ambience_base_db)
	_play_loop(_music_player, "res://assets/audio/ost_cate_biani_atrium.wav", _music_base_db)

func _play_loop(player: AudioStreamPlayer, path: String, target_db: float) -> void:
	if not ResourceLoader.exists(path):
		return
	var stream_res: Resource = load(path)
	if not (stream_res is AudioStream):
		return
	var st: AudioStream = stream_res as AudioStream
	if st is AudioStreamWAV:
		var wav: AudioStreamWAV = st as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		var bytes_per_sample: int = 2 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 1
		var channels: int = 2 if wav.stereo else 1
		var frame_bytes: int = bytes_per_sample * channels
		if frame_bytes > 0:
			wav.loop_end = int(float(wav.data.size()) / float(frame_bytes))
	if player.stream == st and player.playing:
		return
	player.stream = st
	player.volume_db = -36.0
	player.play()
	var tw: Tween = create_tween()
	tw.tween_property(player, "volume_db", target_db, 2.2)

func play_sfx(path: String, vol_db: float = -6.0, pitch_min: float = 0.94, pitch_max: float = 1.06) -> void:
	if not ResourceLoader.exists(path):
		return
	var stream_res: Resource = load(path)
	if not (stream_res is AudioStream):
		return
	var p: AudioStreamPlayer = _sfx_pool[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % SFX_POOL_SIZE
	p.stream = stream_res as AudioStream
	p.volume_db = vol_db
	p.pitch_scale = _rng.randf_range(pitch_min, pitch_max)
	p.play()

func play_voice_once(clip_name: String, delay_sec: float = 0.0) -> void:
	if _played_voices.has(clip_name):
		return
	var path: String = "res://assets/audio/voice/%s.mp3" % clip_name
	if not ResourceLoader.exists(path):
		return
	_played_voices[clip_name] = true
	if delay_sec > 0.01:
		var tw: Tween = create_tween()
		tw.tween_interval(delay_sec)
		tw.tween_callback(_start_voice_path.bind(path))
	else:
		_start_voice_path(path)

func _start_voice_path(path: String) -> void:
	var stream_res: Resource = load(path)
	if not (stream_res is AudioStream):
		return
	_duck_for_voice(true)
	_voice_player.stream = stream_res as AudioStream
	_voice_player.play()

func _on_voice_finished() -> void:
	_duck_for_voice(false)

func _duck_for_voice(duck: bool) -> void:
	if _duck_tween != null and _duck_tween.is_valid():
		_duck_tween.kill()
	_duck_tween = create_tween()
	_duck_tween.set_parallel(true)
	var target_music: float = _music_base_db - 7.5 if duck else _music_base_db
	var target_amb: float = _ambience_base_db - 4.0 if duck else _ambience_base_db
	_duck_tween.tween_property(_music_player, "volume_db", target_music, 0.55)
	_duck_tween.tween_property(_ambience_a, "volume_db", target_amb, 0.55)
