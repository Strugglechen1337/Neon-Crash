extends SceneTree
## Automatische Tests für Fahrzeuge, Plasma-Drift, Overclock, Quick-Hacks, Strecken & Spielmodi.

func _assert(cond: bool, msg: String) -> void:
	if not cond:
		push_error("ASSERT FAILED: " + msg)
		quit(1)


func _initialize() -> void:
	# 1. Roster-Vollständigkeit (alle 6 Fahrzeuge)
	_assert(Data.VEHICLES.size() == 6, "6 vehicles in roster")
	_assert(Data.HACKS.size() == 6, "6 Quick-Hacks defined")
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
	for _i in 120:
		racer.step(1.0 / 60.0, {"throttle": 1.0, "steer": 0.85, "drift": true, "hack": false}, track, list, true)
		reached_tier = maxi(reached_tier, racer.drift_tier)
	_assert(reached_tier == 3, "Plasma-Drift reaches tier 3 (Magenta), got %d" % reached_tier)

	# Loslassen zündet Nachbrenner
	racer.step(1.0 / 60.0, {"throttle": 1.0, "steer": 0.0, "drift": false, "hack": false}, track, list, true)
	_assert(racer.boost_t > 0.5, "releasing Plasma-Drift triggers afterburner boost")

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
	for mus_name in ["menue", "match1", "match2", "match3"]:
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

	racer.queue_free()
	bot.queue_free()
	track.queue_free()
	arena.queue_free()

	print("PASS: test_race")
	quit(0)
