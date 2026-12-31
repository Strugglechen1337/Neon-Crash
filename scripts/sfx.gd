extends Node
## Prozeduraler Synthwave-Audio-Synthesizer für Neon-Crash:
## UI-Klicks, Countdown, Nachbrenner, Ramm-Aufprall, Quick-Hacks, Schutzschild & dezenter Synth-Puls.

const RATE := 22050
const PACK_DIR := "res://assets/sfx/pack2/%s.wav"
## Drehzahlstufen Leerlauf, tief, mittel, hoch: bei welchem Tempoanteil jede allein klingt.
const ENGINE_CENTERS := [0.0, 0.3, 0.65, 1.0]
const PACK := {
	"beep": "countdown_beep", "go": "go", "tick": "wheel_click", "win": "wheel_win",
	"boost": "boost", "shield": "shield", "shield_hit": "shield_hit", "emp": "emp", "finish": "finish",
	"crash": "crash_heavy", "bump": "crash_medium", "spikes": "spikes_hit", "oil": "oil_splash", "scrape": "impact_light", "rail": "impact_guardrail",
	"boom": "explosion_close", "boom_far": "explosion_far", "rocket": "rocket_launch",
	"laser": "laser_fire", "charge": "laser_charge", "mine": "mine_armed",
}

var volume := 0.8
var music := 0.40
var rumble := true  # Vibration an Gamepad und Handheld

var _samples := {}
var _players: Array[AudioStreamPlayer] = []
var _music_player: AudioStreamPlayer
var _engines: Array[AudioStreamPlayer] = []  # Leerlauf, tief, mittel, hoch
var _skid_player: AudioStreamPlayer
var _headless := false
var listener := Vector2.INF  # Position des eigenen Autos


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
	# Aufnahmen aus dem Asset-Paket ersetzen die erzeugten Töne
	for id: String in PACK:
		var path := PACK_DIR % PACK[id]
		if ResourceLoader.exists(path):
			_samples[id] = load(path)
	_skid_player = _loop_player("tire_skid_loop")
	for name: String in ["engine_idle", "engine_low", "engine_mid", "engine_high"]:
		_engines.append(_loop_player(name))

	_music_player = AudioStreamPlayer.new()
	add_child(_music_player)



## Kopie mit eingeschalteter Endlosschleife.
func looped(name: String) -> AudioStreamWAV:
	var w: AudioStreamWAV = load(PACK_DIR % name).duplicate()
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	# Das Ende zählt mit: eins darüber liest Godot über die Daten hinaus, Android stürzt dann ab
	w.loop_end = roundi(w.get_length() * w.mix_rate) - 1
	return w


func _loop_player(name: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = looped(name)
	p.volume_db = -80.0
	add_child(p)
	return p


func _load_or(id: String, fallback: AudioStream) -> AudioStream:
	for ext in [".wav", ".ogg"]:
		var p := "res://assets/sfx/%s%s" % [id, ext]
		if ResourceLoader.exists(p):
			var st: AudioStream = load(p)
			if st:
				return st
	return fallback


func _music_stream(is_race: bool) -> AudioStream:
	var paths := ["res://assets/music/match1.ogg", "res://assets/music/match2.ogg", "res://assets/music/match3.ogg", "res://assets/music/match4.ogg"] if is_race else ["res://assets/music/menue.ogg"]
	var valid := paths.filter(func(p: String) -> bool: return ResourceLoader.exists(p))
	if not valid.is_empty():
		var st: AudioStream = load(valid.pick_random())
		if st:
			if st is AudioStreamOggVorbis:
				st.loop = true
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


## Geräusch an einem Ort der Strecke: weiter weg = leiser.
func world(kind: String, at: Vector2, db := -4.0) -> void:
	var far := at.distance_to(listener) if listener != Vector2.INF else 0.0
	if far < 80.0:
		play(kind, db - far * 0.3)


func start_music() -> void:
	if _headless or _music_player == null:
		return
	stop_engine()
	if music <= 0.01:
		_music_player.stop()
		return
	_music_player.volume_db = -10.0 + linear_to_db(music)
	if not _music_player.playing:
		_music_player.stream = _music_stream(false)
		_music_player.play()


func start_race_music() -> void:
	if _headless or _music_player == null:
		return
	if music > 0.01:
		_music_player.stream = _music_stream(true)
		_music_player.volume_db = -6.0 + linear_to_db(music)
		_music_player.play()
	else:
		_music_player.stop()
	if volume > 0.01:
		for p in _engines:
			p.play()
		_skid_player.play()


## Vier Motorschichten, weich nach Tempo überblendet; Reifen quietschen beim Drift.
func update_engine(speed: float, drift_tier: int, boosting: bool) -> void:
	if _headless or _engines.is_empty():
		return
	var norm := clampf(speed / (50.0 * Data.TEMPO), 0.0, 1.4)
	for i in ENGINE_CENTERS.size():
		var share := engine_share(i, norm)
		var p := _engines[i]
		# Echte Aufnahmen vertragen nur wenig Verstimmung
		p.pitch_scale = 1.0 + (minf(norm, 1.0) - float(ENGINE_CENTERS[i])) * 0.4 + norm * 0.18 + (0.12 if boosting else 0.0)
		p.volume_db = -80.0 if volume <= 0.01 or share <= 0.01 else -17.0 + norm * 4.0 + linear_to_db(volume * share)
	var skid := drift_tier > 0 and speed > 8.0 and volume > 0.01
	_skid_player.volume_db = -19.0 + linear_to_db(volume) if skid else -80.0


## Anteil einer Drehzahlstufe; Nachbarn überblenden leistungsgleich.
static func engine_share(i: int, norm: float) -> float:
	var x := clampf(norm, 0.0, 1.0)
	var c := float(ENGINE_CENTERS[i])
	var other := i - 1 if x < c else i + 1
	if other < 0 or other >= ENGINE_CENTERS.size():
		return 1.0
	return sqrt(clampf(1.0 - absf(x - c) / absf(float(ENGINE_CENTERS[other]) - c), 0.0, 1.0))


func stop_engine() -> void:
	for p in _engines:
		p.stop()
	if _skid_player:
		_skid_player.stop()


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


func _noise(dur: float, amp: float, soft := 0.35) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var lp := 0.0
	for i in n:
		var t := float(i) / float(maxi(1, n))
		var raw := randf_range(-1.0, 1.0)
		lp = lerpf(lp, raw, soft)
		var v := clampi(int(lp * amp * (1.0 - t) * 32000.0), -32767, 32767)
		data.encode_s16(i * 2, v)
	return _wav(data, false)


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
		w.loop_end = data.size() / 2 - 1
	return w
