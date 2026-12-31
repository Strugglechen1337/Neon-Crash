extends SceneTree
## Pause hält das Rennen wirklich an, Treffer werden angezeigt, Räder driften mit der Karosserie.

var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _assert(ok: bool, what: String) -> void:
	if ok:
		print("  ok  ", what)
	else:
		failed = true
		push_error("ASSERT: " + what)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _frames(5)
	var net: Node = root.get_node("Net")
	net.settings.mode = "circuit"
	net.settings.track = 0
	net.settings.bots = 7
	net.start_match()
	var game: Node = main.game
	await _frames(5)
	game.countdown = 0.0
	await _frames(60)

	var faces: Array = game.racers.map(func(r: Racer) -> int: return r.face)
	var unique := {}
	for f: int in faces:
		unique[f] = true
	_assert(unique.size() == game.racers.size(), "jeder Fahrer hat ein eigenes Bild")

	main._pause()
	_assert(paused, "Pause hält den Baum an")
	var before: Array = game.racers.map(func(r: Racer) -> Vector2: return r.pos)
	var time: float = game.elapsed
	await _frames(60)
	var still := true
	for i in game.racers.size():
		still = still and game.racers[i].pos == before[i]
	_assert(still, "Gegner stehen in der Pause")
	_assert(game.elapsed == time, "Rennzeit steht in der Pause")
	_assert(main.popup != null and main.popup.can_process(), "Pause-Menü bleibt bedienbar")

	main._pause()
	_assert(not paused, "Weiterfahren hebt die Pause auf")
	await _frames(30)
	_assert(game.elapsed > time, "Rennen läuft danach weiter")

	main._pause()
	game.leave_match()
	_assert(not paused, "Rennen beenden lässt nichts angehalten zurück")

	net.start_match()
	await _frames(5)
	game.countdown = 0.0
	var me: Racer = game.local_racer
	var other: Racer = game.racers[1] if game.racers[1] != me else game.racers[2]
	game._on_hit_event(other, me, "RAKETE")
	_assert(main.hud.hits.size() >= 1 and main.hud.banner.title == "GETROFFEN", "Treffer erscheint mit Schild")

	for i in 40:
		me.visual.drift_pose(1.0, 1.0 / 60.0)
	_assert(absf(me.visual.rotation.y) > 0.3 and me.visual.body_root.rotation.y == 0.0, "Räder drehen beim Driften mit")

	quit(1 if failed else 0)
