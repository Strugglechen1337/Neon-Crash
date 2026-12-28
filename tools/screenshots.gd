extends Node
## Nimmt automatisch echte In-Game-Screenshots für das GitHub-README auf:
## godot --windowed --resolution 1280x720 --path . -- --shots=docs/screenshots

var main: Node
var out_dir := "docs/screenshots"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	call_deferred("_run")


func _wait_frames(n: int) -> void:
	for _i in n:
		await get_tree().process_frame


func _snap(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		push_error("Empty screenshot for " + filename)
		return
	var path := out_dir.path_join(filename)
	img.save_jpg(path, 0.90)
	print("SHOT SAVED: ", path)


func _run() -> void:
	# 1. Titelbild / 3D-Garage mit Kusanagi-X
	Net.me.vehicle = 0
	main._home()
	await _wait_frames(20)
	await _snap("titel.jpg")

	# 2. LAN / Online Lobby mit Hazard-99
	Net.me.vehicle = 1
	Net.me.name = "Marcel"
	Net.host()
	main._lobby()
	Net.note("Willkommen in der Neon-Lobby! LAN-Suche aktiv.")
	await _wait_frames(18)
	await _snap("lobby.jpg")
	Net.leave()

	# 3. City-Circuit: Neon-Markt Sektor 04 (mit Plasma-Drift & Quick-Hack)
	Net.me.vehicle = 0
	Net.settings.mode = "circuit"
	Net.settings.track = 0
	Net.settings.bots = 7
	Net.start_match()
	main.game.countdown = 0.0
	for _i in 85:
		if main.game.local_racer:
			var r: Racer = main.game.local_racer
			r.held_hack = "emp"
			r.vel = r.forward_vec() * 36.0
			r.speed = 36.0
			r.drift_tier = 2
			r.drift_charge = 1.65
			r.overclock = 0.72
			r.boost_t = 0.65
		await get_tree().physics_frame
	await _wait_frames(6)
	await _snap("rennen.jpg")

	# 4. Industrie-Docks 99 mit Hazard-99 & Firewall-Schild
	main.game.cleanup()
	Net.me.vehicle = 1
	Net.settings.mode = "circuit"
	Net.settings.track = 1
	Net.settings.bots = 7
	Net.start_match()
	main.game.countdown = 0.0
	for _i in 90:
		if main.game.local_racer:
			var r: Racer = main.game.local_racer
			r.held_hack = "drone"
			r.shield_hp = 1
			r.vel = r.forward_vec() * 38.0
			r.speed = 38.0
			r.drift_tier = 3
			r.drift_charge = 2.2
			r.overclock = 0.85
		await get_tree().physics_frame
	await _wait_frames(6)
	await _snap("docks.jpg")

	# 5. Scrap-Arena Null mit Ram-Bot & EMP-Schockwelle
	main.game.cleanup()
	Net.me.vehicle = 2
	Net.settings.mode = "arena"
	Net.settings.track = Data.arena_track()
	Net.settings.bots = 7
	Net.start_match()
	main.game.countdown = 0.0
	for _i in 65:
		if main.game.local_racer:
			var r: Racer = main.game.local_racer
			r.held_hack = "glitch"
			r.vel = r.forward_vec() * 28.0
			r.speed = 28.0
			r.arena_score = 125
		await get_tree().physics_frame
	if main.game.local_racer:
		main.game._spawn_emp_ring(main.game.local_racer.pos + Vector2(3, -3), 18.0)
	await _wait_frames(6)
	await _snap("arena.jpg")

	main.game.cleanup()
	print("ALL SCREENSHOTS DONE")
	get_tree().quit(0)
