class_name AudioManager
extends Node

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_idx: int = 0
var muted: bool = false

func _ready() -> void:
	var files: Dictionary = {
		"dive": "res://assets/audio/splash_dive.ogg",
		"land": "res://assets/audio/splash_land.ogg",
		"skim": "res://assets/audio/splash_skim.ogg",
		"bubble1": "res://assets/audio/bubble_01.ogg",
		"bubble2": "res://assets/audio/bubble_02.ogg",
		"pop": "res://assets/audio/pop.ogg",
	}
	for k in files.keys():
		var path: String = str(files[k])
		if ResourceLoader.exists(path):
			_streams[k] = load(path)
	for i in range(10):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)

func play_sfx(key: String, volume_db: float = -4.0, pitch_min: float = 0.94, pitch_max: float = 1.08) -> void:
	if muted or not _streams.has(key):
		return
	var p: AudioStreamPlayer = _players[_next_idx]
	_next_idx = (_next_idx + 1) % _players.size()
	p.stream = _streams[key]
	p.volume_db = volume_db
	p.pitch_scale = randf_range(pitch_min, pitch_max)
	p.play()

func play_coin() -> void:
	play_sfx("pop", -6.0, 1.02, 1.24)

func play_ring() -> void:
	play_sfx("bubble1", -2.5, 1.08, 1.22)

func play_dive() -> void:
	play_sfx("dive", -4.0, 0.96, 1.06)

func play_land(perfect: bool) -> void:
	if perfect:
		play_sfx("land", -2.0, 1.06, 1.18)
		play_sfx("bubble2", -5.0, 1.15, 1.28)
	else:
		play_sfx("land", -6.0, 0.85, 0.98)

func play_skim() -> void:
	play_sfx("skim", -7.0, 0.98, 1.14)

func play_bounce() -> void:
	play_sfx("bubble2", -3.0, 1.0, 1.15)
