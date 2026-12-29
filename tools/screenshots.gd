extends Node
## Nimmt frische, actionreiche 3rd-Person- & Showroom-Screenshots für das GitHub-README auf:
## godot --windowed --resolution 1280x720 --path . -- --shots=docs/screenshots

var main: Node
var out_dir := "docs/screenshots"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	call_deferred("_run")


func _wait_frames(n: int) -> void:
	for _i in n:
		await get_tree().process_frame


# Keep real network addresses out of screenshots published in the README.
func _mask_lan_address(node: Node) -> void:
	if node is Label and node.text.begins_with("LAN-Adresse:"):
		node.text = "LAN-Adresse:  Beispielanzeige"
	for child in node.get_children():
		_mask_lan_address(child)


func _snap(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		push_error("Empty screenshot for " + filename)
		return
	var path := out_dir.path_join(filename)
	img.save_jpg(path, 0.92)
	print("SHOT SAVED: ", path)


func _run() -> void:
	# 1. Titelbild / 3D-Garage: Kusanagi-X aus der 3/4-Frontperspektive
	Net.me.vehicle = 0
	main._home()
	main.turn = 0.62
	await _wait_frames(18)
	await _snap("titel.jpg")

	# 2. LAN / Online Lobby: Hazard-99 aus der 3/4-Frontperspektive
	Net.me.vehicle = 1
	Net.me.name = "Marcel"
	Net.host()
	main._lobby()
	main.turn = 0.58
	Net.note("Willkommen in der Neon-Lobby! LAN-Suche aktiv.")
	await _wait_frames(16)
	_mask_lan_address(main)
	await _wait_frames(2)
	await _snap("lobby.jpg")
	Net.leave()

	# 3. City-Circuit: Neon-Markt Sektor 04 – enges Mario-Kart-Duell im Fahrerfeld
	Net.me.vehicle = 0
	Net.settings.mode = "circuit"
	Net.settings.track = 0
	Net.settings.bots = 7
	Net.start_match()
	main.game.countdown = 0.0
	main.game.cam_mode = 0
	# Lokalen Spieler + Bots natürlich starten lassen, damit das Feld dicht zusammen bleibt
	for _i in 95:
		if main.game.local_racer:
			var r: Racer = main.game.local_racer
			r.lap = 1
			r.held_hack = "emp"
			var bot_inp := r.compute_bot_input(1.0 / 60.0, main.game.track, main.game.racers, 2)
			bot_inp["throttle"] = 0.92
			bot_inp["drift"] = _i > 65
			bot_inp["hack"] = false
			main.game._peer_inputs[Net.my_id()] = bot_inp
			if _i > 70:
				r.drift_tier = 2
				r.drift_charge = 1.65
				r.overclock = 0.76
				r.boost_t = 0.55
		await get_tree().physics_frame
	await _wait_frames(5)
	await _snap("rennen.jpg")

	# 4. Industrie-Docks 99: Hazard-99 mit Firewall-Schild & Plasma-Drift mitten im Feld
	main.game.cleanup()
	Net.me.vehicle = 1
	Net.settings.mode = "circuit"
	Net.settings.track = 1
	Net.settings.bots = 7
	Net.start_match()
	main.game.countdown = 0.0
	main.game.cam_mode = 0
	for _i in 105:
		if main.game.local_racer:
			var r: Racer = main.game.local_racer
			r.lap = 1
			r.held_hack = "drone"
			r.shield_hp = 1
			var bot_inp := r.compute_bot_input(1.0 / 60.0, main.game.track, main.game.racers, 2)
			bot_inp["throttle"] = 0.94
			bot_inp["drift"] = _i > 70
			bot_inp["hack"] = false
			main.game._peer_inputs[Net.my_id()] = bot_inp
			if _i > 78:
				r.drift_tier = 3
				r.drift_charge = 2.2
				r.overclock = 0.88
				r.boost_t = 0.75
		await get_tree().physics_frame
	await _wait_frames(5)
	await _snap("docks.jpg")

	# 5. Scrap-Arena Null: Ram-Bot im Nahkampf mit EMP-Schockwelle & Gegnern voraus
	main.game.cleanup()
	Net.me.vehicle = 2
	Net.settings.mode = "arena"
	Net.settings.track = Data.arena_track()
	Net.settings.bots = 7
	Net.start_match()
	main.game.countdown = 0.0
	main.game.cam_mode = 0
	for _i in 85:
		if main.game.local_racer:
			var r: Racer = main.game.local_racer
			r.held_hack = "glitch"
			r.arena_score = 150
			var bot_inp := r.compute_bot_input(1.0 / 60.0, main.game.track, main.game.racers, 2)
			bot_inp["hack"] = false
			main.game._peer_inputs[Net.my_id()] = bot_inp
		await get_tree().physics_frame
	if main.game.local_racer:
		main.game._spawn_emp_ring(main.game.local_racer.pos + main.game.local_racer.forward_vec() * 8.0, 18.0)
	await _wait_frames(5)
	await _snap("arena.jpg")

	main.game.cleanup()
	print("ALL SCREENSHOTS DONE")
	get_tree().quit(0)
