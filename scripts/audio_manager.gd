class_name AudioManager
extends Node

var _streams: Dictionary = {}
var _pop_streams: Array[AudioStream] = []
var _last_pop_idx: int = -1
var _pop_streak: int = 0
var _pop_streak_timer: float = 0.0

var _players: Array[AudioStreamPlayer] = []
var _next_idx: int = 0

var _bgm_player: AudioStreamPlayer
var _wind_player: AudioStreamPlayer
var _skim_player: AudioStreamPlayer

var muted: bool = false
var music_enabled: bool = true
var _bgm_duck: float = 0.0

func _ready() -> void:
	var files: Dictionary = {
		"dive": "res://assets/audio/splash_dive.ogg",
		"land": "res://assets/audio/splash_land.ogg",
		"skim": "res://assets/audio/splash_skim.ogg",
		"bubble1": "res://assets/audio/bubble_01.ogg",
		"bubble2": "res://assets/audio/bubble_02.ogg",
		"tree_bloop": "res://assets/audio/tree_bloop.ogg",
		"fish_leap": "res://assets/audio/fish_leap.ogg",
		"fish_reentry": "res://assets/audio/fish_reentry.ogg",
		"biome_gate": "res://assets/audio/biome_gate.ogg",
	}
	for k in files.keys():
		var path: String = str(files[k])
		if ResourceLoader.exists(path):
			_streams[k] = load(path)

	for i in range(1, 6):
		var ppath: String = "res://assets/audio/pop_%d.ogg" % i
		if ResourceLoader.exists(ppath):
			var st := load(ppath) as AudioStream
			if st:
				_pop_streams.append(st)

	for i in range(14):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)

	# Continuous Frutiger Aero soundtrack player (seamlessly looping 48s track!)
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.volume_db = -11.0
	add_child(_bgm_player)
	if ResourceLoader.exists("res://assets/audio/bgm_frutiger_aero.ogg"):
		var bgm := load("res://assets/audio/bgm_frutiger_aero.ogg") as AudioStreamOggVorbis
		if bgm:
			bgm.loop = true
			_bgm_player.stream = bgm
			_bgm_player.play()

	# Continuous speed-reactive airy wind loop
	_wind_player = AudioStreamPlayer.new()
	_wind_player.volume_db = -60.0
	add_child(_wind_player)
	if ResourceLoader.exists("res://assets/audio/wind_glide.ogg"):
		var wst := load("res://assets/audio/wind_glide.ogg") as AudioStreamOggVorbis
		if wst:
			wst.loop = true
			_wind_player.stream = wst
			_wind_player.play()

	# Continuous bubbly water-skim loop
	_skim_player = AudioStreamPlayer.new()
	_skim_player.volume_db = -60.0
	add_child(_skim_player)
	if ResourceLoader.exists("res://assets/audio/water_skim.ogg"):
		var sst := load("res://assets/audio/water_skim.ogg") as AudioStreamOggVorbis
		if sst:
			sst.loop = true
			_skim_player.stream = sst
			_skim_player.play()

func _process(dt: float) -> void:
	if _pop_streak_timer > 0.0:
		_pop_streak_timer = maxf(0.0, _pop_streak_timer - dt)
		if _pop_streak_timer <= 0.0:
			_pop_streak = 0

	if _bgm_player and _bgm_player.stream:
		var target_db: float = -11.0 - _bgm_duck * 7.0
		if not music_enabled or muted:
			target_db = -80.0
		_bgm_player.volume_db = lerpf(_bgm_player.volume_db, target_db, minf(1.0, dt * 6.0))
		if music_enabled and not muted and not _bgm_player.playing:
			_bgm_player.play()

func set_music_enabled(enabled: bool) -> void:
	music_enabled = enabled
	if _bgm_player:
		if not enabled:
			_bgm_player.volume_db = -80.0
		elif not _bgm_player.playing and _bgm_player.stream:
			_bgm_player.play()

func set_bgm_ducked(ducked: bool) -> void:
	_bgm_duck = 1.0 if ducked else 0.0

func update_continuous_loops(dt: float, speed_kmh: float, slamming: bool, in_water: bool, active_play: bool) -> void:
	var spd_01: float = clampf((speed_kmh - 55.0) / 165.0, 0.0, 1.0)
	var wind_target_db: float = -60.0
	if active_play and not muted:
		wind_target_db = lerpf(-30.0, -11.5, spd_01) + (2.5 if slamming else 0.0)
	if _wind_player:
		_wind_player.volume_db = lerpf(_wind_player.volume_db, wind_target_db, minf(1.0, dt * 7.0))
		_wind_player.pitch_scale = lerpf(0.86, 1.24, spd_01) + (0.10 if slamming else 0.0)

	var skim_target_db: float = -60.0
	if active_play and in_water and not muted:
		skim_target_db = lerpf(-16.0, -9.0, spd_01)
	if _skim_player:
		_skim_player.volume_db = lerpf(_skim_player.volume_db, skim_target_db, minf(1.0, dt * 10.0))
		_skim_player.pitch_scale = lerpf(0.95, 1.18, spd_01)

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
	if _pop_streams.is_empty():
		return
	var count: int = _pop_streams.size()
	var idx: int = randi() % count
	if count > 1 and idx == _last_pop_idx:
		idx = (idx + 1 + (randi() % (count - 1))) % count
	_last_pop_idx = idx
	var climb: float = minf(float(_pop_streak) * 0.032, 0.24)
	_pop_streak = mini(_pop_streak + 1, 8)
	_pop_streak_timer = 1.6
	_play_stream(_pop_streams[idx], -5.5, 0.97 + climb, 1.03 + climb)

func play_tree_bloop() -> void:
	play_sfx("tree_bloop", -2.0, 0.94, 1.06)

func play_ring() -> void:
	play_sfx("bubble1", -3.0, 1.08, 1.22)

func play_biome_gate() -> void:
	play_sfx("biome_gate", -2.0, 0.99, 1.01)

func play_fish_leap() -> void:
	play_sfx("fish_leap", -3.5, 0.96, 1.06)

func play_fish_reentry() -> void:
	play_sfx("fish_reentry", -3.0, 0.96, 1.05)

func play_dive() -> void:
	play_sfx("dive", -5.0, 0.95, 1.05)

func play_land(perfect: bool, impact_01: float = 0.65) -> void:
	var vol_boost: float = lerpf(-6.0, 1.5, clampf(impact_01, 0.0, 1.0))
	if perfect:
		play_sfx("land", -3.0 + vol_boost, 1.06, 1.16)
		play_sfx("bubble2", -6.0, 1.15, 1.26)
	else:
		play_sfx("land", -5.5 + vol_boost, 0.88, 1.00)

func play_skim() -> void:
	play_sfx("skim", -9.0, 0.98, 1.12)

func play_bounce() -> void:
	play_sfx("bubble2", -3.5, 1.0, 1.14)
