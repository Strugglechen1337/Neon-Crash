extends SceneTree
## Automatische Tests für Fahrzeuge, Plasma-Drift, Overclock, Quick-Hacks, Strecken & Spielmodi.

func _assert(cond: bool, msg: String) -> void:
	if not cond:
		push_error("ASSERT FAILED: " + msg)
		quit(1)


func _initialize() -> void:
	# 1. Roster-Vollständigkeit (alle 6 Fahrzeuge)
	_assert(Data.VEHICLES.size() == 6, "6 vehicles in roster")
	_assert(Data.HACKS.size() == 8 and Data.HACK_KEYS.size() == 8, "8 Quick-Hacks defined")
	_assert(Data.MODES.size() == 3, "3 game modes defined")
	_assert(Data.TRACKS.size() == 3, "3 tracks/arenas defined")

	# Ram-Bot muss deutlich schwerer sein als Kusanagi-X
	var kusanagi := Data.vehicle(0)
	var rambot := Data.vehicle(2)
	_assert(float(rambot.weight) > float(kusanagi.weight) * 2.0, "Ram-Bot significantly heavier than Kusanagi-X")

	# 2. Strecke & 3-Stufen Plasma-Drift testen
	var track := TrackBuilder.new()
	track.build(0, true, true)
	root.add_child(track)

	var racer := Racer.new()
	racer.setup({"rid": 0, "peer": 1, "vehicle": 5, "name": "Tester"}, track.spawn_transform(0, 2), false)
	root.add_child(racer)
	var list: Array[Racer] = [racer]

	# Beschleunigen + Driften bis Stufe 3 (Magenta)
	for _i in 45:
		racer.step(1.0 / 60.0, {"throttle": 1.0, "steer": 0.0, "drift": false, "hack": false}, track, list, true)
	_assert(racer.speed > 18.0 * Data.TEMPO, "racer accelerates cleanly")

	var reached_tier := 0
	var spot := racer.pos
	for _i in 120:
		racer.step(1.0 / 60.0, {"throttle": 1.0, "steer": 0.85, "drift": true, "hack": false}, track, list, true)
		racer.pos = spot  # nur die Ladung prüfen, ohne an der Wand zu landen
		reached_tier = maxi(reached_tier, racer.drift_tier)
		if reached_tier == 3:
			break
	_assert(reached_tier == 3, "Plasma-Drift reaches tier 3 (Magenta), got %d" % reached_tier)

	# Voll gegenlenken lädt nichts, und geradeaus lässt sich nicht driften.
	var charge := 0.0
	var heading := racer.yaw
	for i in 50:
		if i == 30:
			charge = racer.drift_charge  # das Lenkrad ist jetzt drüben
		racer.step(1.0 / 60.0, {"throttle": 1.0, "steer": -1.0, "drift": true, "drift_dir": 1, "hack": false}, track, list, true)
		racer.pos = spot
	_assert(racer.drifting and racer.drift_charge <= charge + 0.001, "counter-steering does not charge the drift")
	_assert(absf(angle_difference(heading, racer.yaw)) > deg_to_rad(8.0), "a drift keeps turning even against the stick")

	# Loslassen zündet Nachbrenner
	racer.step(1.0 / 60.0, {"throttle": 1.0, "steer": 0.0, "drift": false, "hack": false}, track, list, true)
	_assert(racer.boost_t > 0.5, "releasing Plasma-Drift triggers afterburner boost")
	_assert(racer.clean_drifts == 1, "a clean drift is counted and announced")
	racer.drifting = true
	racer.drift_tier = 2
	racer.drift_charge = 1.5
	racer.safe_t = 0.0
	racer.shield_hp = 0
	racer.take_damage(12.0)
	_assert(racer.drift_tier == 0 and racer.drift_charge == 0.0, "a hit costs the drift charge")
	racer._end_drift()
	_assert(racer.clean_drifts == 1, "a broken drift gives no boost")

	# 3. Quick-Hacks & Firewall-Schild testen
	racer.shield_hp = 1
	_assert(not racer.apply_emp(2.0), "Firewall-Schild blocks EMP")
	_assert(racer.shield_hp == 0 and racer.emp_t == 0.0, "Firewall-Schild consumed after block")
	_assert(racer.apply_glitch(2.0) and racer.glitch_t > 0.0, "Glitch-Spur applies when unshielded")
	_assert(racer.apply_jammer(2.0) and racer.jammer_t > 0.0, "Signal-Jammer applies when unshielded")

	# 4. Alle 6 3D-Fahrzeugmodelle + neue Street-Props + Audio-Assets verifizieren
	for i in Data.VEHICLES.size():
		var vis := VehicleVisual.create(i, false)
		_assert(vis != null and vis.body_root != null, "VehicleVisual builds for idx %d" % i)
		_assert(vis.arcade_car, "replacement arcade car is loaded for idx %d" % i)
		_assert(vis.wheel_spins.size() == 4 and vis.wheel_steers.size() == 2, "four wheels, two steering for idx %d" % i)
		vis.free()
	for prop_name in ["checkpoint_arch", "market_stall", "monorail", "transport_drone", "building_cyber_1", "building_cyber_2", "building_industrial", "crane", "container", "neon_sign_1", "neon_sign_2", "vending_machine", "overpass", "drone_cargo"]:
		var pnode := TrackBuilder.load_prop(prop_name)
		_assert(pnode != null and (pnode.get_child_count() > 0 or pnode is MeshInstance3D), "Prop %s loads cleanly" % prop_name)
		pnode.free()
	for sfx_name in ["boost", "crash", "hack", "shield", "beep", "go"]:
		_assert(ResourceLoader.exists("res://assets/sfx/%s.wav" % sfx_name), "SFX %s.wav exists" % sfx_name)
	var sfx: Node = root.get_node("Sfx")
	for id: String in sfx.PACK:
		_assert(ResourceLoader.exists(sfx.PACK_DIR % sfx.PACK[id]), "SFX pack file for %s exists" % id)
	for loop_name in ["engine_idle", "engine_low", "engine_mid", "engine_high", "tire_skid_loop", "minigun_loop"]:
		var wav: AudioStreamWAV = sfx.looped(loop_name)
		_assert(wav.loop_end > 0 and wav.loop_end < roundi(wav.get_length() * wav.mix_rate), "Loop %s stays inside its samples" % loop_name)
	for step in 21:
		var power := 0.0
		for layer in 4:
			power += pow(sfx.engine_share(layer, step / 20.0), 2.0)
		_assert(absf(power - 1.0) < 0.01, "engine layers blend evenly at %d %%" % (step * 5))
	for mus_name in ["menue", "match1", "match2", "match3", "match4"]:
		_assert(ResourceLoader.exists("res://assets/music/%s.ogg" % mus_name), "Music %s.ogg exists" % mus_name)

	# 5. Scrap-Arena lässt sich bauen & Bot-Steuerung liefert valide Inputs
	var arena := TrackBuilder.new()
	arena.build(Data.arena_track(), true, true)
	root.add_child(arena)
	var bot := Racer.new()
	bot.setup({"rid": 1, "peer": 0, "vehicle": 2, "name": "N3ON_01"}, arena.spawn_transform(0, 2), false)
	root.add_child(bot)
	var binp := bot.compute_bot_input(1.0 / 60.0, arena, [bot], 1)
	_assert(float(binp.throttle) > 0.5, "Bot produces forward throttle")

	# Startboost: nur wer erst bei der „1“ Gas gibt und hält
	var starter := Racer.new()
	starter.setup({"rid": 2, "peer": 1, "vehicle": 0, "name": "Start"}, arena.spawn_transform(1, 2), false)
	root.add_child(starter)
	starter.launch_input(true, 2.5)
	starter.launch_input(true, 0.6)
	_assert(not starter.launch(), "holding the throttle from the beginning gives no start boost")
	starter.launch_input(false, 0.9)
	starter.launch_input(true, 0.6)
	starter.launch_input(false, 0.3)
	_assert(not starter.launch(), "letting go again loses the start boost")
	starter.launch_input(true, 0.2)
	_assert(starter.launch() and starter.boost_t > 1.0, "throttle on the one launches the car")

	# Windschatten: dicht hinter einem anderen her gibt es Schub
	var leader := Racer.new()
	leader.setup({"rid": 3, "peer": 0, "vehicle": 0, "name": "Vorn"}, arena.spawn_transform(0, 2), false)
	root.add_child(leader)
	starter.boost_t = 0.0
	var line: Array[Racer] = [starter, leader]
	var tucked := 0.0
	for _i in 120:
		starter.pos = Vector2(0, 8)
		leader.pos = Vector2(0, -1)
		starter.yaw = 0.0
		leader.yaw = 0.0
		starter.speed = 20.0
		leader.speed = 20.0
		starter._step_draft(1.0 / 60.0, line)
		tucked = maxf(tucked, starter.boost_t)
	_assert(tucked > 0.5, "slipstream builds up into a boost")
	starter.queue_free()
	leader.queue_free()

	racer.queue_free()
	bot.queue_free()
	track.queue_free()
	arena.queue_free()

	print("PASS: test_race")
	quit(0)
