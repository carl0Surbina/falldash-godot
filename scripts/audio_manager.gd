class_name AudioManager
extends Node

var _streams: Dictionary = {}
var _pop_streams: Array[AudioStream] = []
var _last_pop_idx: int = -1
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
		"tree_bloop": "res://assets/audio/tree_bloop.ogg",
	}
	for k in files.keys():
		var path: String = str(files[k])
		if ResourceLoader.exists(path):
			_streams[k] = load(path)

	# Load 5 distinct non-repeating bubble pop sounds
	for i in range(1, 6):
		var ppath: String = "res://assets/audio/pop_%d.ogg" % i
		if ResourceLoader.exists(ppath):
			var st := load(ppath) as AudioStream
			if st:
				_pop_streams.append(st)

	for i in range(12):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)

func _play_stream(st: AudioStream, volume_db: float, pitch_min: float, pitch_max: float) -> void:
	if muted or st == null:
		return
	var p: AudioStreamPlayer = _players[_next_idx]
	_next_idx = (_next_idx + 1) % _players.size()
	p.stream = st
	p.volume_db = volume_db
	p.pitch_scale = randf_range(pitch_min, pitch_max)
	p.play()

func play_sfx(key: String, volume_db: float = -4.0, pitch_min: float = 0.94, pitch_max: float = 1.08) -> void:
	if _streams.has(key):
		_play_stream(_streams[key] as AudioStream, volume_db, pitch_min, pitch_max)

func play_coin() -> void:
	# 5 distinct bubble pop sounds, NEVER repeating the same pop back-to-back!
	if _pop_streams.is_empty():
		return
	var count: int = _pop_streams.size()
	var idx: int = randi() % count
	if count > 1 and idx == _last_pop_idx:
		idx = (idx + 1 + (randi() % (count - 1))) % count
	_last_pop_idx = idx
	_play_stream(_pop_streams[idx], -5.0, 0.96, 1.06)

func play_tree_bloop() -> void:
	play_sfx("tree_bloop", -1.5, 0.95, 1.06)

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
