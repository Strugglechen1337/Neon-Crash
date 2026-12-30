extends SceneTree
## Streckenform: keine Knicke, die Wände quer über die Fahrbahn legen, und kein
## Versetzen quer durch die Stadt neben der Abkürzung.

func _assert(cond: bool, msg: String) -> void:
	if not cond:
		push_error("ASSERT FAILED: " + msg)
		quit(1)


func _initialize() -> void:
	for idx in Data.race_tracks():
		var track := TrackBuilder.new()
		track.build(idx, false, false)
		root.add_child(track)
		var pts := track.spline_pts
		var n := pts.size()
		var tightest := INF
		for i in n:
			var a := pts[(i - 1 + n) % n]
			var b := pts[i]
			var c := pts[(i + 1) % n]
			var cross := absf((b - a).cross(c - a))
			if cross > 0.001:
				tightest = minf(tightest, a.distance_to(b) * b.distance_to(c) * c.distance_to(a) / (2.0 * cross))
		_assert(tightest > track.road_half_w + 1.1, "track %d: tightest curve %.1f m is narrower than the walls" % [idx, tightest])
		for i in track.waypoints.size():
			var gap := track.waypoints[i].distance_to(track.waypoints[(i + 1) % track.waypoints.size()])
			_assert(gap > 20.0, "track %d: waypoints %d and %d are only %.1f m apart" % [idx, i, i + 1, gap])

		var racer := Racer.new()
		racer.setup({"rid": 0, "peer": 1, "vehicle": 0, "name": "Tester"}, track.spawn_transform(0, 2), false)
		root.add_child(racer)
		for s in track.shortcut_pts.size() - 1:
			var from := track.shortcut_pts[s]
			var dir := (track.shortcut_pts[s + 1] - from).normalized()
			for side: float in [-1.0, 1.0]:
				var mid := from.lerp(track.shortcut_pts[s + 1], 0.5)
				var start := mid + Vector2(-dir.y, dir.x) * side * 6.0
				racer.pos = start
				racer._handle_track_interactions(1.0 / 60.0, track)
				_assert(racer.pos.distance_to(start) < 6.0, "track %d: leaving the shortcut moves the car %.1f m" % [idx, racer.pos.distance_to(start)])
		racer.free()
		track.free()
	print("PASS: test_tracks")
	quit(0)
