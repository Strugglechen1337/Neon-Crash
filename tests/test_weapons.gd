extends SceneTree
## Jede Waffe trifft ein Ziel voraus (Mine: ein Ziel dahinter).

var failed := false


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		failed = true
		push_error("ASSERT FAILED: " + msg)


func _car(rid: int, at: Vector2) -> Racer:
	var r := Racer.new()
	r.setup({"rid": rid, "peer": 0, "vehicle": 1, "name": "R%d" % rid}, {"pos": at, "yaw": 0.0}, false)
	root.add_child(r)
	return r


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var idle := {"throttle": 0.0, "steer": 0.0, "drift": false, "hack": false}
	var track := TrackBuilder.new()
	root.add_child(track)
	track.build(3, false, false)
	for id: String in ["rocket", "minigun", "laser", "mine"]:
		var a := _car(0, Vector2(7, 10))
		var b := _car(1, Vector2(7, 20 if id == "mine" else -14))  # x=7: neben den Boost-Feldern der Arena
		var cars: Array[Racer] = [a, b]
		var w: Node = load("res://scripts/weapons.gd").new()  # zur Laufzeit: braucht das Autoload Sfx
		w.racers = cars
		root.add_child(w)
		w.fire(a, id)
		if id == "mine":
			b.pos = a.pos + Vector2(0, 3.6)
			a.pos = Vector2(7, -20)
		for i in 180:
			w.step(1.0 / 60.0)
			for c in cars:
				c.step(1.0 / 60.0, idle, track, cars, true)
		_assert(b.hp < b.hp_max - 10.0, "%s damages the target (hp %d of %d)" % [id, b.hp, b.hp_max])
		_assert(a.hp == a.hp_max, "%s spares the shooter" % id)
		_assert(w.rockets.is_empty() and w.racks.is_empty() and w.guns.is_empty() and w.lasers.is_empty() and w.mines.is_empty(), "%s cleans up" % id)
		for n: Node in [w, a, b]:
			n.free()
	for id: String in ["oil", "spikes"]:
		var a := _car(0, Vector2(7, 10))
		var b := _car(1, Vector2(7, 20))
		var cars: Array[Racer] = [a, b]
		var w: Node = load("res://scripts/weapons.gd").new()
		w.racers = cars
		root.add_child(w)
		w.fire(a, id)
		b.pos = w.traps[0].pos
		a.pos = Vector2(7, -20)
		var slick := false
		var flat := false
		for i in 60:
			w.step(1.0 / 60.0)
			slick = slick or b.slick_t > 0.0
			flat = flat or b.flat_t > 0.0
		if id == "oil":
			_assert(slick and b.hp == b.hp_max, "oil takes the grip without damage")
		else:
			_assert(flat and is_equal_approx(b.hp, b.hp_max - 14.0), "spikes hurt once and flatten the tyres (hp %d)" % b.hp)
		_assert(a.slick_t == 0.0 and a.flat_t == 0.0, "%s spares the shooter" % id)
		for i in 1200:
			w.step(1.0 / 60.0)
		_assert(w.traps.is_empty(), "%s disappears again" % id)
		for n: Node in [w, a, b]:
			n.free()
	if not failed:
		print("PASS: test_weapons")
	quit(1 if failed else 0)
