extends SceneTree
## Rammen, Schaden, Wrack, Reparatur und Glücksrad.

var failed := false


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		failed = true
		push_error("ASSERT FAILED: " + msg)


func _car(rid: int, at: Vector2, yaw: float, track: TrackBuilder) -> Racer:
	var r := Racer.new()
	r.setup({"rid": rid, "peer": 0, "vehicle": 0, "name": "R%d" % rid}, {"pos": at, "yaw": yaw}, false)
	root.add_child(r)
	return r


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var track := TrackBuilder.new()
	root.add_child(track)
	track.build(3, false, false)
	# Frontal in die Seite: A fährt nach -y, B steht quer davor.
	var a := _car(0, Vector2(0, 8), 0.0, track)
	var b := _car(1, Vector2(0, 4.4), PI * 0.5, track)
	var cars: Array[Racer] = [a, b]
	a.vel = Vector2(0, -24)
	var idle := {"throttle": 0.0, "steer": 0.0, "drift": false, "hack": false}
	var start_y := b.pos.y
	var lowest := INF
	for i in 40:
		for c in cars:
			c.step(1.0 / 60.0, idle, track, cars, true)
		lowest = minf(lowest, (a.vel + a.push).dot(Vector2(0, -1)))
	_assert(lowest > -0.5, "rammer does not bounce back like a rubber ball, got %.1f" % lowest)
	_assert(b.hp < b.hp_max - 5.0, "victim takes damage")
	_assert(b.hp_max - b.hp > a.hp_max - a.hp, "rammer takes less damage than victim")
	_assert(b.pos.y < start_y - 1.0, "side hit really shoves the other car")
	_assert(a.rams == 1, "ram is counted once")
	_assert(a.dent_n == 1 and b.dent_n == 1, "both cars get a dent")
	_assert(absf(b.dent_at.x) > 0.3 or absf(b.dent_at.y) > 0.3, "dent sits at the hit side")
	_assert(a.pos.distance_to(b.pos) > 1.8, "cars do not stay inside each other")

	b.safe_t = 0.0
	_assert(b.take_damage(9999.0) and b.wreck_t > 0.0, "car wrecks at zero")
	for i in 200:
		b.step(1.0 / 60.0, {"throttle": 1.0, "steer": 0.0, "drift": false, "hack": false}, track, [b], true)
	_assert(b.wreck_t == 0.0 and b.hp == b.hp_max, "wreck is repaired after a moment")

	a.held_hack = "firewall"
	a.roll_t = Data.ROLL_TIME
	var use := {"throttle": 0.0, "steer": 0.0, "drift": false, "hack": true}
	a.step(1.0 / 60.0, use, track, [a], true)
	_assert(a.held_hack == "firewall", "item cannot be used while the roulette runs")
	for i in 110:
		a.step(1.0 / 60.0, idle, track, [a], true)
	a.step(1.0 / 60.0, use, track, [a], true)
	_assert(a.held_hack == "" and a.shield_hp == 1, "item works after the roulette")
	# Treffer am Heck dreht den Wagen.
	var hitter := _car(4, Vector2(40, 8), 0.0, track)
	var target := _car(5, Vector2(38.6, 4.6), PI * 0.5, track)
	var pair: Array[Racer] = [hitter, target]
	hitter.vel = Vector2(0, -22)
	var before := target.yaw
	for i in 40:
		for car in pair:
			car.step(1.0 / 60.0, idle, track, pair, true)
	_assert(absf(angle_difference(before, target.yaw)) > deg_to_rad(30.0), "off-centre hit spins the car")

	# Die Startlinie zählt beim Losfahren nicht als Runde.
	var city := TrackBuilder.new()
	root.add_child(city)
	city.build(0, false, false)
	var c := _car(2, Vector2.ZERO, 0.0, city)
	var spawn := city.spawn_transform(0, 2)
	c.pos = spawn.pos
	c.yaw = spawn.yaw
	for i in 120:
		c.step(1.0 / 60.0, {"throttle": 1.0, "steer": 0.0, "drift": false, "hack": false}, city, [c], true)
	_assert(c.lap == 1 and c.total_progress < 0.5, "crossing the start line at launch is no lap")

	if not failed:
		print("PASS: test_crash")
	quit(1 if failed else 0)
