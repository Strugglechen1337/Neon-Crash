extends Node
## Prozeduraler Synthwave-Audio-Synthesizer für Neon-Crash:
## UI-Klicks, Countdown, Nachbrenner, Ramm-Aufprall, Quick-Hacks, Schutzschild & dezenter Synth-Puls.

const RATE := 22050

var volume := 0.8
var music := 0.40

var _samples := {}
var _players: Array[AudioStreamPlayer] = []
var _music_player: AudioStreamPlayer
var _engine_player: AudioStreamPlayer
var _headless := false
var _last_drift_tier := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_headless = DisplayServer.get_name() == "headless"
	if _headless:
		return
	for _i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_samples["tick"] = _load_or("tick", _tone(740.0, 740.0, 0.035, 0.25, "sine"))
	_samples["click"] = _load_or("click", _tone(520.0, 920.0, 0.065, 0.32, "tri"))
	_samples["beep"] = _load_or("beep", _tone(440.0, 440.0, 0.14, 0.42, "square"))
	_samples["go"] = _load_or("go", _tone(660.0, 990.0, 0.32, 0.48, "saw"))
	_samples["boost"] = _load_or("boost", _tone(160.0, 560.0, 0.36, 0.45, "saw"))
	_samples["hack"] = _load_or("hack", _tone(980.0, 260.0, 0.28, 0.45, "square"))
	_samples["shield"] = _load_or("shield", _tone(420.0, 840.0, 0.24, 0.38, "sine"))
	_samples["crash"] = _load_or("crash", _noise(0.24, 0.55))
	var drift_sound := "res://assets/sfx/arcade_pack_20261229/drift_squeal_short.ogg"
	if ResourceLoader.exists(drift_sound):
		_samples["drift_squeal"] = load(drift_sound)

	_music_player = AudioStreamPlayer.new()
	add_child(_music_player)

	_engine_player = AudioStreamPlayer.new()
	var engine_path := "res://assets/sfx/arcade_pack_20261229/engine_loop_0.wav"
	if ResourceLoader.exists(engine_path):
		var engine: AudioStreamWAV = load(engine_path).duplicate()
		engine.loop_mode = AudioStreamWAV.LOOP_FORWARD
		engine.loop_begin = 0
		engine.loop_end = roundi(engine.get_length() * engine.mix_rate)
		_engine_player.stream = engine
	else:
		_engine_player.stream = _engine_loop()
	_engine_player.volume_db = -80.0
	add_child(_engine_player)


func _load_or(id: String, fallback: AudioStream) -> AudioStream:
	for ext in [".wav", ".ogg"]:
		var p := "res://assets/sfx/%s%s" % [id, ext]
		if ResourceLoader.exists(p):
			var st: AudioStream = load(p)
			if st:
				return st
	return fallback


func _music_stream(is_race: bool) -> AudioStream:
	var paths := ["res://assets/music/match1.ogg", "res://assets/music/match2.ogg", "res://assets/music/match3.ogg"] if is_race else ["res://assets/music/menue.ogg"]
	var valid := paths.filter(func(p: String) -> bool: return ResourceLoader.exists(p))
	if not valid.is_empty():
		var st: AudioStream = load(valid.pick_random())
		if st:
			return st
	return _synth_loop(is_race)


func ui(kind: String, db := -8.0) -> void:
	play(kind, db)


func play(kind: String, db := -4.0) -> void:
	if _headless or volume <= 0.01 or not _samples.has(kind):
		return
	for p in _players:
		if not p.playing:
			p.stream = _samples[kind]
			p.volume_db = db + linear_to_db(maxf(0.01, volume))
			p.play()
			return


func start_music() -> void:
	if _headless or _music_player == null:
		return
	if _engine_player and _engine_player.playing:
		_engine_player.stop()
	if music <= 0.01:
		_music_player.stop()
		return
	_music_player.volume_db = -10.0 + linear_to_db(music)
	if not _music_player.playing:
		_music_player.stream = _music_stream(false)
		_music_player.play()


func start_race_music() -> void:
	_last_drift_tier = 0
	if _headless or _music_player == null:
		return
	if music > 0.01:
		_music_player.stream = _music_stream(true)
		_music_player.volume_db = -9.0 + linear_to_db(music)
		_music_player.play()
	else:
		_music_player.stop()
	if _engine_player and volume > 0.01:
		_engine_player.play()


func update_engine(speed: float, drift_tier: int, boosting: bool) -> void:
	if _headless or _engine_player == null:
		return
	if volume <= 0.01:
		_engine_player.volume_db = -80.0
		return
	if drift_tier > 0 and _last_drift_tier == 0 and speed > 8.0:
		play("drift_squeal", -17.0)
	_last_drift_tier = drift_tier
	var norm := clampf(speed / (50.0 * Data.TEMPO), 0.0, 1.4)
	_engine_player.pitch_scale = 0.72 + norm * 0.95 + float(drift_tier) * 0.12 + (0.22 if boosting else 0.0)
	_engine_player.volume_db = (-29.0 + norm * 8.0) + linear_to_db(volume)


func _tone(f0: float, f1: float, dur: float, amp: float, wave: String) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	for i in n:
		var t := float(i) / float(maxi(1, n))
		var freq := lerpf(f0, f1, t)
		phase += TAU * freq / float(RATE)
		var env := (1.0 - t) * minf(1.0, t * 18.0)
		var s := 0.0
		match wave:
			"square": s = 1.0 if sin(phase) >= 0.0 else -1.0
			"saw": s = 2.0 * (fmod(phase / TAU, 1.0)) - 1.0
			"tri": s = asin(sin(phase)) * (2.0 / PI)
			_: s = sin(phase)
		var v := clampi(int(s * amp * env * 32000.0), -32767, 32767)
		data.encode_s16(i * 2, v)
	return _wav(data, false)


func _noise(dur: float, amp: float) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var lp := 0.0
	for i in n:
		var t := float(i) / float(maxi(1, n))
		var raw := randf_range(-1.0, 1.0)
		lp = lerpf(lp, raw, 0.35)
		var v := clampi(int(lp * amp * (1.0 - t) * 32000.0), -32767, 32767)
		data.encode_s16(i * 2, v)
	return _wav(data, false)


func _engine_loop() -> AudioStreamWAV:
	var dur := 0.5
	var n := int(RATE * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / float(RATE)
		var s := 0.55 * sin(TAU * 72.0 * t) + 0.30 * sin(TAU * 144.0 * t) + 0.15 * sin(TAU * 216.0 * t)
		data.encode_s16(i * 2, clampi(int(s * 9000.0), -32767, 32767))
	return _wav(data, true)


func _synth_loop(fast: bool) -> AudioStreamWAV:
	# 16-Step Synthwave Bassline (A-Moll / Cyberpunk)
	var bpm := 132.0 if fast else 104.0
	var step_s := 60.0 / bpm / 2.0
	var notes := [110.0, 110.0, 130.81, 110.0, 146.83, 146.83, 130.81, 98.0]
	var total := int(float(RATE) * step_s * float(notes.size()))
	var data := PackedByteArray()
	data.resize(total * 2)
	var phase := 0.0
	for i in total:
		var t := float(i) / float(RATE)
		var step_i := int(t / step_s) % notes.size()
		var local_t := fmod(t, step_s) / step_s
		var freq: float = notes[step_i]
		phase += TAU * freq / float(RATE)
		var env := exp(-local_t * 3.8)
		var saw := 2.0 * fmod(phase / TAU, 1.0) - 1.0
		var sub := sin(phase * 0.5)
		var s := (saw * 0.45 + sub * 0.55) * env * 0.35
		data.encode_s16(i * 2, clampi(int(s * 32000.0), -32767, 32767))
	return _wav(data, true)


func _wav(data: PackedByteArray, loop: bool) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = data.size() / 2
	return w
