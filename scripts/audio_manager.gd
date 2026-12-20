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
var _bgm_tracks: Dictionary = {} # key -> { "player": AudioStreamPlayer, "weight": float }
var _active_bgm_key: String = "meadow"
var _wind_player: AudioStreamPlayer
var _skim_player: AudioStreamPlayer
var _river_player: AudioStreamPlayer
var _ice_player: AudioStreamPlayer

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
		"ui_bubble_pop": "res://assets/audio/ui_bubble_pop.ogg",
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

	# Biome-matched seamlessly looping soundtrack players with smooth ~1.8s crossfades!
	var bgm_paths: Dictionary = {
		"meadow": "res://assets/audio/bgm_frutiger_aero.ogg",
		"alpine": "res://assets/audio/bgm_alpine_crystal.ogg",
		"desert": "res://assets/audio/bgm_desert_journey.ogg",
	}
	for bkey in bgm_paths.keys():
		var bp := AudioStreamPlayer.new()
		bp.volume_db = -11.0 if bkey == "meadow" else -80.0
		add_child(bp)
		var bpath: String = str(bgm_paths[bkey])
		if ResourceLoader.exists(bpath):
			var bst := load(bpath) as AudioStreamOggVorbis
			if bst:
				bst.loop = true
				bp.stream = bst
				bp.play()
		_bgm_tracks[bkey] = {"player": bp, "weight": 1.0 if bkey == "meadow" else 0.0}
	if _bgm_tracks.has("meadow"):
		_bgm_player = _bgm_tracks["meadow"]["player"] as AudioStreamPlayer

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

	# Proximity & crossing rushing-river water flow loop!
	_river_player = AudioStreamPlayer.new()
	_river_player.volume_db = -60.0
	add_child(_river_player)
	if ResourceLoader.exists("res://assets/audio/river_flow.ogg"):
		var rst := load("res://assets/audio/river_flow.ogg") as AudioStreamOggVorbis
		if rst:
			rst.loop = true
			_river_player.stream = rst
			_river_player.play()

	# Crystalline ice-glide loop for frozen Crystal Alpine rivers!
	_ice_player = AudioStreamPlayer.new()
	_ice_player.volume_db = -60.0
	add_child(_ice_player)
	if ResourceLoader.exists("res://assets/audio/ice_glide.ogg"):
		var ist := load("res://assets/audio/ice_glide.ogg") as AudioStreamOggVorbis
		if ist:
			ist.loop = true
			_ice_player.stream = ist
			_ice_player.play()

func _process(dt: float) -> void:
	if _pop_streak_timer > 0.0:
		_pop_streak_timer = maxf(0.0, _pop_streak_timer - dt)
		if _pop_streak_timer <= 0.0:
			_pop_streak = 0

	# Smooth ~1.8s crossfade across biome music tracks
	var base_db: float = -11.0 - _bgm_duck * 7.0
	var xfade_rate: float = dt / 1.8
	for bkey in _bgm_tracks.keys():
		var entry: Dictionary = _bgm_tracks[bkey]
		var bp := entry["player"] as AudioStreamPlayer
		if bp == null or bp.stream == null:
			continue
		var w: float = float(entry["weight"])
		var tw: float = 1.0 if bkey == _active_bgm_key else 0.0
		w = move_toward(w, tw, xfade_rate)
		entry["weight"] = w
		if not music_enabled or muted or w <= 0.002:
			bp.volume_db = -80.0
		else:
			var gain_db: float = linear_to_db(clampf(w, 0.001, 1.0))
			bp.volume_db = clampf(base_db + gain_db, -80.0, -4.0)
			if not bp.playing:
				bp.play()

func set_biome_music(biome_idx: int) -> void:
	# 7-biome order: 0=Meadow, 1=Atoll, 2=Desert, 3=Alpine, 4=Coral Lagoon, 5=Sakura Springs, 6=Aqua Glass Metropolis
	var key: String = "meadow"
	var pitch: float = 1.0
	match biome_idx:
		0:
			key = "meadow"; pitch = 1.0
		1:
			key = "meadow"; pitch = 1.03
		2:
			key = "desert"; pitch = 1.0
		3:
			key = "alpine"; pitch = 1.0
		4:
			key = "meadow"; pitch = 0.94
		5:
			key = "desert"; pitch = 1.06
		6:
			key = "alpine"; pitch = 1.07
	if _bgm_tracks.has(key):
		_active_bgm_key = key
		var bp := (_bgm_tracks[key]["player"]) as AudioStreamPlayer
		if bp != null:
			bp.pitch_scale = pitch

func get_active_bgm_key() -> String:
	return _active_bgm_key

func set_music_enabled(enabled: bool) -> void:
	music_enabled = enabled
	for bkey in _bgm_tracks.keys():
		var bp := (_bgm_tracks[bkey]["player"]) as AudioStreamPlayer
		if bp == null:
			continue
		if not enabled:
			bp.volume_db = -80.0
		elif bkey == _active_bgm_key and not bp.playing and bp.stream:
			bp.play()

func set_bgm_ducked(ducked: bool) -> void:
	_bgm_duck = 1.0 if ducked else 0.0

func update_continuous_loops(dt: float, speed_kmh: float, slamming: bool, in_water: bool, active_play: bool, river_proximity: float = 0.0, on_frozen_ice: bool = false) -> void:
	var spd_01: float = clampf((speed_kmh - 55.0) / 165.0, 0.0, 1.0)
	var wind_target_db: float = -60.0
	if active_play and not muted:
		wind_target_db = lerpf(-30.0, -11.5, spd_01) + (2.5 if slamming else 0.0)
	if _wind_player:
		_wind_player.volume_db = lerpf(_wind_player.volume_db, wind_target_db, minf(1.0, dt * 7.0))
		_wind_player.pitch_scale = lerpf(0.86, 1.24, spd_01) + (0.10 if slamming else 0.0)

	var skim_target_db: float = -60.0
	if active_play and in_water and not on_frozen_ice and not muted:
		skim_target_db = lerpf(-15.0, -7.5, spd_01)
	if _skim_player:
		_skim_player.volume_db = lerpf(_skim_player.volume_db, skim_target_db, minf(1.0, dt * 10.0))
		_skim_player.pitch_scale = lerpf(0.95, 1.22, spd_01)

	# Smooth proximity & crossing rushing-river water flow on liquid rivers!
	var river_target_db: float = -60.0
	if active_play and not on_frozen_ice and not muted and (river_proximity > 0.02 or in_water):
		var prox: float = 1.0 if in_water else clampf(river_proximity, 0.0, 1.0)
		river_target_db = lerpf(-30.0, -11.0, prox)
	if _river_player:
		_river_player.volume_db = lerpf(_river_player.volume_db, river_target_db, minf(1.0, dt * 6.5))
		_river_player.pitch_scale = lerpf(0.92, 1.10, spd_01)

	# Crisp crystalline ice-glide sound on frozen Crystal Alpine rivers!
	var ice_target_db: float = -60.0
	if active_play and on_frozen_ice and not muted:
		ice_target_db = lerpf(-18.0, -9.5, spd_01)
	if _ice_player:
		_ice_player.volume_db = lerpf(_ice_player.volume_db, ice_target_db, minf(1.0, dt * 11.0))
		_ice_player.pitch_scale = lerpf(0.94, 1.24, spd_01)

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

func play_water_splash(intensity: float = 1.0) -> void:
	var s: float = clampf(intensity, 0.4, 1.35)
	play_sfx("land", lerpf(-8.0, -1.5, clampf(s / 1.35, 0.0, 1.0)), 1.02, 1.18)
	play_sfx("skim", lerpf(-11.0, -5.0, clampf(s / 1.35, 0.0, 1.0)), 0.96, 1.14)

func play_ice_sparkle() -> void:
	play_sfx("bubble2", -5.0, 1.35, 1.55)
	play_sfx("bubble1", -6.5, 1.48, 1.68)

func play_bubble_pop() -> void:
	play_sfx("ui_bubble_pop", -3.0, 0.96, 1.08)

func play_ui_bubble_pop() -> void:
	play_bubble_pop()

func play_crash_bubble_pop() -> void:
	# Crisp, punchy soap-bubble POP + lively fish-ejection whoosh (zero heavy water splatter!)
	play_sfx("ui_bubble_pop", 0.5, 1.12, 1.24)
	if not _pop_streams.is_empty():
		_play_stream(_pop_streams[randi() % _pop_streams.size()], -1.5, 1.18, 1.32)
	play_sfx("fish_leap", -3.0, 1.05, 1.18)

func play_aero_bounce() -> void:
	# Springy crystal Frutiger Aero dome bounce!
	play_sfx("bubble2", -1.5, 1.18, 1.32)
	play_sfx("bubble1", -4.5, 1.36, 1.50)

func play_glass_ramp() -> void:
	# Sleek glassy aqua ramp launch whoosh!
	play_sfx("bubble1", -2.5, 1.12, 1.24)
	play_sfx("skim", -6.5, 1.16, 1.28)


# ==============================================================================
# v0.14.1: SANCTUARY MUSICAL GLASS WATER-CHIMES & INTERACTIVE HUB SFX
# ==============================================================================
var _chime_streams: Array[AudioStreamWAV] = []
var _unlock_stream: AudioStreamWAV = null

func _ensure_chime_streams() -> void:
	if not _chime_streams.is_empty():
		return
	# Lush Frutiger Aero major-9th pentatonic glass marimba/harp chords (C5..E6)
	var base_freqs: Array[float] = [523.25, 587.33, 659.25, 783.99, 880.00, 1046.50, 1174.66, 1318.51]
	var sr: int = 22050
	var dur: float = 0.95
	var n_samples: int = int(sr * dur)
	for f0 in base_freqs:
		var wav := AudioStreamWAV.new()
		wav.mix_rate = sr
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.stereo = false
		var buf := PackedByteArray()
		buf.resize(n_samples * 2)
		var f_fifth: float = f0 * 1.4983
		var f_oct: float = f0 * 2.0
		for i in range(n_samples):
			var t: float = float(i) / float(sr)
			var attack: float = minf(1.0, t / 0.008)
			var env1: float = exp(-t * 3.8)
			var env2: float = exp(-t * 5.4)
			var env3: float = exp(-t * 7.8)
			var s: float = (
				sin(TAU * f0 * t) * 0.52 * env1 +
				sin(TAU * f_fifth * t) * 0.24 * env2 +
				sin(TAU * f_oct * t) * 0.16 * env3 +
				sin(TAU * (f0 * 3.0) * t) * 0.06 * exp(-t * 14.0)
			) * attack * 0.62
			var v: int = clampi(int(round(s * 32767.0)), -32768, 32767)
			buf.encode_s16(i * 2, v)
		wav.data = buf
		_chime_streams.append(wav)

	# Sparkling ascending 4-note fish discovery arpeggio!
	var u_dur: float = 0.85
	var u_n: int = int(sr * u_dur)
	var u_wav := AudioStreamWAV.new()
	u_wav.mix_rate = sr
	u_wav.format = AudioStreamWAV.FORMAT_16_BITS
	u_wav.stereo = false
	var u_buf := PackedByteArray()
	u_buf.resize(u_n * 2)
	var arp: Array[float] = [523.25, 659.25, 783.99, 1046.50]
	for i in range(u_n):
		var t: float = float(i) / float(sr)
		var s: float = 0.0
		for k in range(arp.size()):
			var tk: float = t - float(k) * 0.085
			if tk > 0.0:
				var atk: float = minf(1.0, tk / 0.006)
				s += (sin(TAU * arp[k] * tk) * 0.36 + sin(TAU * arp[k] * 2.0 * tk) * 0.12) * exp(-tk * 5.2) * atk
		var v: int = clampi(int(round(clampf(s * 0.72, -1.0, 1.0) * 32767.0)), -32768, 32767)
		u_buf.encode_s16(i * 2, v)
	u_wav.data = u_buf
	_unlock_stream = u_wav

func play_water_chime(note_idx: int) -> void:
	_ensure_chime_streams()
	if _chime_streams.is_empty():
		return
	var idx: int = absi(note_idx) % _chime_streams.size()
	_play_stream(_chime_streams[idx], -5.0, 0.995, 1.005)

func play_fish_unlock() -> void:
	_ensure_chime_streams()
	if _unlock_stream != null:
		_play_stream(_unlock_stream, -4.0, 1.0, 1.0)
	play_sfx("ui_bubble_pop", -6.0, 1.05, 1.15)

func play_geyser_launch() -> void:
	play_sfx("fish_leap", -3.5, 0.96, 1.10)
	play_sfx("bubble1", -4.5, 1.08, 1.24)

func play_beachball_boop() -> void:
	play_sfx("tree_bloop", -3.0, 1.12, 1.32)
