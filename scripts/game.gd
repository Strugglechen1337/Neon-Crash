extends Node3D
## Autoritative Renn- & Arena-Simulation: Multiplayer-Sync (ENet RPCs),
## Quick-Hack-Entitäten (Glitch-Spuren, Ziel-Drohnen, EMP-Wellen), Blackout-Elimination,
## Scrap-Arena-Wertung und dynamische isometrische 3D-Verfolgerkamera.

signal ended(results: Array[Dictionary], mode: String)
signal aborted
signal flash(col: Color)
signal feed_event(text: String, color: Color)

const ELIMINATION_INTERVAL := 20.0
const SNAPSHOT_RATE := 1.0 / 30.0

var active := false
var cfg: Dictionary = {}
var mode := "circuit"
var target_laps := 3
var time_limit := 180.0
var elapsed := 0.0
var countdown := 3.2
var elim_timer := ELIMINATION_INTERVAL

var track: TrackBuilder
var racers: Array[Racer] = []
var local_racer: Racer
var cam: Camera3D
var controls: Controls

# Aktive Quick-Hack-Welt-Objekte
var glitch_patches: Array[Dictionary] = []  # {pos: Vector2, owner: int, life: float, node: Node3D}
var homing_drones: Array[Dictionary] = []   # {pos: Vector2, owner: int, target: int, life: float, node: Node3D}
var emp_rings: Array[Dictionary] = []       # {node: MeshInstance3D, life: float, max_life: float}

var _peer_inputs := {}  # peer_id -> input dict
var _snap_acc := 0.0
var _shake := 0.0
var _finished_match := false
var _finish_wait := 0.0
var _last_count_int := 4
var cam_mode := 0  # 0 = 3rd-Person Mario-Kart, 1 = Nah, 2 = Isometrisch
var _cam_yaw := 0.0


func start(match_cfg: Dictionary) -> void:
	cleanup()
	cfg = match_cfg.duplicate(true)
	mode = str(cfg.get("mode", "circuit"))
	target_laps = int(cfg.get("laps", 3))
	time_limit = float(cfg.get("minutes", 3)) * 60.0
	elapsed = 0.0
	countdown = 3.2
	_last_count_int = 4
	elim_timer = ELIMINATION_INTERVAL
	_finished_match = false
	_finish_wait = 0.0
	_peer_inputs.clear()

	seed(int(cfg.get("seed", 42)))

	track = TrackBuilder.new()
	add_child(track)
	track.build(int(cfg.get("track", 0)), bool(cfg.get("hacks", true)), bool(cfg.get("obstacles", true)))

	var roster: Array = cfg.get("roster", [])
	var my_peer := Net.my_id()
	local_racer = null
	for i in roster.size():
		var entry: Dictionary = roster[i]
		var r := Racer.new()
		var sp := track.spawn_transform(i, roster.size())
		r.setup(entry, sp, true)
		r.hack_used.connect(_on_hack_used)
		r.hit_event.connect(_on_hit_event)
		r.boost_triggered.connect(_on_boost)
		r.near_miss.connect(_on_near_miss)
		add_child(r)
		racers.append(r)
		if int(entry.get("peer", 0)) == my_peer:
			local_racer = r

	if local_racer == null and not racers.is_empty():
		local_racer = racers[0]

	cam = Camera3D.new()
	cam.fov = 62.0
	cam.far = 420.0
	add_child(cam)
	cam.make_current()
	_attach_rain(cam)
	if is_instance_valid(local_racer):
		_cam_yaw = local_racer.yaw
		var fwd := local_racer.forward_vec()
		cam.position = Vector3(local_racer.pos.x - fwd.x * 7.6, 3.3, local_racer.pos.y - fwd.y * 7.6)
	_place_camera(1.0)

	active = true
	Sfx.start_race_music()


func _attach_rain(parent_cam: Camera3D) -> void:
	if OS.has_feature("mobile") or DisplayServer.get_name() == "headless":
		return
	var rain := GPUParticles3D.new()
	rain.amount = 360
	rain.lifetime = 0.85
	rain.preprocess = 0.6
	rain.position = Vector3(0, 12.0, -14.0)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(26.0, 4.0, 26.0)
	pm.direction = Vector3(0.06, -1.0, 0.0)
	pm.spread = 3.0
	pm.initial_velocity_min = 24.0
	pm.initial_velocity_max = 32.0
	pm.gravity = Vector3.ZERO
	rain.process_material = pm
	var drop := BoxMesh.new()
	drop.size = Vector3(0.025, 0.65, 0.025)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.albedo_color = Color(0.72, 0.88, 1.0, 0.24)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop.material = dm
	rain.draw_pass_1 = drop
	parent_cam.add_child(rain)


func cleanup() -> void:
	active = false
	for r in racers:
		if is_instance_valid(r):
			r.queue_free()
	racers.clear()
	local_racer = null
	for g in glitch_patches:
		if is_instance_valid(g.node):
			g.node.queue_free()
	glitch_patches.clear()
	for d in homing_drones:
		if is_instance_valid(d.node):
			d.node.queue_free()
	homing_drones.clear()
	for e in emp_rings:
		if is_instance_valid(e.node):
			e.node.queue_free()
	emp_rings.clear()
	if is_instance_valid(track):
		track.queue_free()
	track = null
	if is_instance_valid(cam):
		cam.queue_free()
	cam = null


func leave_match() -> void:
	cleanup()
	Net.in_match = false
	aborted.emit()


func peer_left(id: int) -> void:
	if not active:
		return
	for r in racers:
		if r.peer_id == id:
			r.peer_id = 0
			r.is_bot = true
			feed_event.emit("%s getrennt – KI übernimmt" % r.racer_name, Ui.AMBER)


func _physics_process(dt: float) -> void:
	if not active or track == null:
		return

	var focus := local_racer.pos if is_instance_valid(local_racer) else Vector2.ZERO
	track.step(dt, focus)

	if countdown > 0.0:
		countdown = maxf(0.0, countdown - dt)
		var ci := ceili(countdown)
		if ci < _last_count_int and ci >= 0:
			_last_count_int = ci
			Sfx.play("go" if ci == 0 else "beep", -4.0)
			if ci == 0:
				feed_event.emit("GO!! PLASMA-DRIFT AKTIV", Ui.CYAN)

	var can_move := countdown <= 0.0 and not _finished_match
	if can_move:
		elapsed += dt

	# Lokalen Input lesen
	var my_inp := controls.sample() if controls else {"throttle": 0.0, "steer": 0.0, "drift": false, "hack": false}

	if Net.is_host():
		_peer_inputs[Net.my_id()] = my_inp
		var diff := int(cfg.get("diff", 1))
		for r in racers:
			var inp: Dictionary
			if r.is_bot:
				inp = r.compute_bot_input(dt, track, racers, diff)
			else:
				inp = _peer_inputs.get(r.peer_id, {"throttle": 0.0, "steer": 0.0, "drift": false, "hack": false})
				if r.peer_id != Net.my_id() and bool(inp.get("hack", false)):
					inp["hack"] = false
			r.step(dt, inp, track, racers, can_move)

		_step_world_hacks(dt)
		_update_rankings_and_rules(dt, can_move)

		if Net.online:
			_snap_acc += dt
			if _snap_acc >= SNAPSHOT_RATE:
				_snap_acc = 0.0
				_send_snapshot()
	else:
		# Client schickt Input an Host und interpoliert Snapshots
		if Net.online and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			_client_input.rpc_id(1, my_inp)
		for r in racers:
			r.interpolate_client(dt, track)
		_step_emp_visuals(dt)

	_place_camera(dt)
	if is_instance_valid(local_racer):
		Sfx.update_engine(local_racer.speed, local_racer.drift_tier, local_racer.boost_t > 0.0)


@rpc("any_peer", "call_remote", "unreliable")
func _client_input(inp: Dictionary) -> void:
	if not Net.is_host() or not active:
		return
	var sender := multiplayer.get_remote_sender_id()
	var prev: Dictionary = _peer_inputs.get(sender, {})
	if bool(prev.get("hack", false)):
		inp["hack"] = true
	_peer_inputs[sender] = inp


func _send_snapshot() -> void:
	var arr: Array = []
	for r in racers:
		arr.append([
			r.rid, r.pos.x, r.pos.y, r.yaw, r.speed, r.steer_val,
			r.drift_tier, r.boost_t, r.overclock, r.held_hack,
			r.shield_hp, r.emp_t, r.glitch_t, r.jammer_t,
			r.lap, r.race_rank, r.arena_score, r.eliminated, r.finished,
			r.hp, r.wreck_t, r.roll_t, r.dent_n, r.dent_at, r.dent_power,
		])
	_snapshot.rpc(elapsed, countdown, elim_timer, arr)


@rpc("authority", "call_remote", "unreliable")
func _snapshot(srv_elapsed: float, srv_cd: float, srv_elim: float, arr: Array) -> void:
	if not active:
		return
	elapsed = srv_elapsed
	countdown = srv_cd
	elim_timer = srv_elim
	for row: Array in arr:
		var idx := int(row[0])
		if idx < 0 or idx >= racers.size():
			continue
		var r := racers[idx]
		r.net_pos = Vector2(float(row[1]), float(row[2]))
		r.net_yaw = float(row[3])
		r.speed = float(row[4])
		r.steer_val = float(row[5])
		r.drift_tier = int(row[6])
		r.boost_t = float(row[7])
		r.overclock = float(row[8])
		r.held_hack = str(row[9])
		r.shield_hp = int(row[10])
		r.emp_t = float(row[11])
		r.glitch_t = float(row[12])
		r.jammer_t = float(row[13])
		r.lap = int(row[14])
		r.race_rank = int(row[15])
		r.arena_score = int(row[16])
		r.eliminated = bool(row[17])
		r.finished = bool(row[18])
		r.hp = float(row[19])
		r.wreck_t = float(row[20])
		r.roll_t = float(row[21])
		r.dent_n = int(row[22])
		r.dent_at = row[23]
		r.dent_power = float(row[24])


func _on_boost(r: Racer, tier: int) -> void:
	if r == local_racer:
		Sfx.play("boost", -3.0 + float(tier) * 1.2)
		_shake = maxf(_shake, 0.28 + float(tier) * 0.14)


func _on_near_miss(r: Racer) -> void:
	if r == local_racer:
		Sfx.play("tick", -9.0)


func _on_hit_event(attacker: Racer, victim: Racer, reason: String) -> void:
	if attacker == local_racer or victim == local_racer:
		Sfx.play("crash", -2.0 if reason != "RAM" else -6.0)
		_shake = maxf(_shake, 0.65)
	if reason == "WRACK":
		feed_event.emit("%s zerlegt %s!" % [attacker.racer_name, victim.racer_name], Ui.MAGENTA)
		return
	if reason == "RAM" and attacker != local_racer and victim != local_racer:
		return
	var msg := "%s rammt %s!" % [attacker.racer_name, victim.racer_name] if reason == "RAM" else "%s trifft %s (%s)" % [attacker.racer_name, victim.racer_name, reason]
	feed_event.emit(msg, Ui.AMBER if reason == "RAM" else Ui.MAGENTA)


func _on_hack_used(r: Racer, hack_id: String) -> void:
	var hdata: Dictionary = Data.HACKS.get(hack_id, {})
	_blast(r.pos, hdata.get("color", Color.WHITE), r == local_racer)
	if r == local_racer:
		Sfx.play("hack", -3.0)
	match hack_id:
		"emp":
			_spawn_emp_ring(r.pos, 18.0)
			for other in racers:
				if other != r and not other.eliminated and other.pos.distance_to(r.pos) < 18.0:
					if other.apply_emp(2.0):
						if mode == "arena":
							r.arena_score += 35
						_on_hit_event(r, other, "EMP")
		"glitch":
			var behind := r.pos - r.forward_vec() * 3.8
			_spawn_glitch_patch(behind, r.rid)
		"drone":
			var target_r := _find_ahead_target(r)
			if target_r:
				_spawn_homing_drone(r.pos + r.forward_vec() * 2.5, r.rid, target_r.rid)
		"firewall":
			if r == local_racer:
				Sfx.play("shield", -3.0)
		"jammer":
			for other in racers:
				if other != r and not other.eliminated and other.race_rank < r.race_rank:
					other.apply_jammer(2.3)
			feed_event.emit("%s zündet SIGNAL-JAMMER!" % r.racer_name, Color("c44dff"))
	if Net.online and Net.is_host():
		_broadcast_hack.rpc(r.rid, hack_id, r.pos.x, r.pos.y)
	if not hdata.is_empty() and r == local_racer:
		feed_event.emit("QUICK-HACK: %s" % hdata.name, hdata.color)


@rpc("authority", "call_remote", "reliable")
func _broadcast_hack(rid: int, hack_id: String, x: float, y: float) -> void:
	var hdata: Dictionary = Data.HACKS.get(hack_id, {})
	_blast(Vector2(x, y), hdata.get("color", Color.WHITE), is_instance_valid(local_racer) and local_racer.rid == rid)
	if hack_id == "emp":
		_spawn_emp_ring(Vector2(x, y), 18.0)
	Sfx.play("hack", -6.0)


## Auslöse-Effekt: Lichtblitz, Funkenwolke, Druckwelle; beim eigenen Auto auch Wackler und Farbblitz.
func _blast(p: Vector2, col: Color, own: bool) -> void:
	var at := Vector3(p.x, 0.9, p.y)
	var light := OmniLight3D.new()
	light.light_color = col
	light.light_energy = 14.0
	light.omni_range = 16.0
	light.position = at + Vector3.UP
	add_child(light)
	var sparks := CPUParticles3D.new()
	sparks.position = at
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.amount = 90
	sparks.lifetime = 0.7
	sparks.spread = 180.0
	sparks.initial_velocity_min = 7.0
	sparks.initial_velocity_max = 19.0
	sparks.gravity = Vector3(0, -12, 0)
	var bit := BoxMesh.new()
	bit.size = Vector3(0.09, 0.09, 0.38)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col.lightened(0.35)
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 3.0
	bit.material = mat
	sparks.mesh = bit
	sparks.set_particle_flag(CPUParticles3D.PARTICLE_FLAG_ALIGN_Y_TO_VELOCITY, true)
	add_child(sparks)
	sparks.emitting = true
	var tween := create_tween()
	tween.tween_property(light, "light_energy", 0.0, 0.45)
	tween.tween_interval(0.5)
	tween.tween_callback(func() -> void:
		light.queue_free()
		sparks.queue_free())
	_spawn_emp_ring(p, 9.0)
	var ring: Dictionary = emp_rings[-1]
	var ring_mat: StandardMaterial3D = ring.node.material_override
	ring_mat.albedo_color = Color(col, 0.85)
	ring_mat.emission = col
	if own:
		_shake = maxf(_shake, 0.7)
		flash.emit(col)


func _find_ahead_target(shooter: Racer) -> Racer:
	var best: Racer = null
	var best_d := 1e9
	for other in racers:
		if other == shooter or other.eliminated:
			continue
		if mode != "arena" and other.race_rank == shooter.race_rank - 1:
			return other
		var d := shooter.pos.distance_to(other.pos)
		if d < best_d:
			best_d = d
			best = other
	return best


func _spawn_emp_ring(p: Vector2, _radius: float) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.8
	tm.outer_radius = 1.2
	mi.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.0, 0.94, 1.0, 0.85)
	mat.emission_enabled = true
	mat.emission = Color("00f0ff")
	mat.emission_energy_multiplier = 4.2
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = mat
	mi.position = Vector3(p.x, 0.6, p.y)
	add_child(mi)
	emp_rings.append({"node": mi, "life": 0.45, "max_life": 0.45})


func _spawn_glitch_patch(p: Vector2, owner_rid: int) -> void:
	var root := Node3D.new()
	root.position = Vector3(p.x, 0.12, p.y)
	add_child(root)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.16, 0.52, 0.78)
	mat.emission_enabled = true
	mat.emission = Color("ff2a85")
	mat.emission_energy_multiplier = 3.2
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in 4:
		var tile := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(randf_range(1.6, 3.0), 0.06, randf_range(1.4, 2.8))
		tile.mesh = bm
		tile.material_override = mat
		tile.position = Vector3(randf_range(-1.4, 1.4), 0.02 * i, randf_range(-1.4, 1.4))
		root.add_child(tile)
	glitch_patches.append({"pos": p, "owner": owner_rid, "life": 12.0, "node": root})


func _spawn_homing_drone(p: Vector2, owner_rid: int, target_rid: int) -> void:
	var root := Node3D.new()
	root.position = Vector3(p.x, 1.5, p.y)
	add_child(root)
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.65
	sm.height = 1.1
	mi.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("ffb833")
	mat.emission_enabled = true
	mat.emission = Color("ff8c1a")
	mat.emission_energy_multiplier = 4.0
	mi.material_override = mat
	root.add_child(mi)
	homing_drones.append({"pos": p, "owner": owner_rid, "target": target_rid, "life": 7.0, "node": root})


func _step_world_hacks(dt: float) -> void:
	_step_emp_visuals(dt)

	for i in range(glitch_patches.size() - 1, -1, -1):
		var g := glitch_patches[i]
		g.life = float(g.life) - dt
		var remove: bool = float(g.life) <= 0.0
		for r in racers:
			if r.eliminated or (r.rid == int(g.owner) and float(g.life) > 10.8):
				continue
			if r.pos.distance_to(g.pos) < 3.4:
				if r.apply_glitch(2.0):
					if mode == "arena":
						var atk := _racer_by_id(int(g.owner))
						if atk:
							atk.arena_score += 30
					feed_event.emit("%s fährt in GLITCH-SPUR!" % r.racer_name, Ui.MAGENTA)
				remove = true
				break
		if remove:
			if is_instance_valid(g.node):
				g.node.queue_free()
			glitch_patches.remove_at(i)

	for i in range(homing_drones.size() - 1, -1, -1):
		var d := homing_drones[i]
		d.life = float(d.life) - dt
		var tgt := _racer_by_id(int(d.target))
		var remove: bool = float(d.life) <= 0.0 or tgt == null or tgt.eliminated
		if not remove:
			var to_t := tgt.pos - Vector2(d.pos)
			var dist := to_t.length()
			if dist < 2.2:
				var side_push := tgt.right_vec() * (28.0 if randf() > 0.5 else -28.0)
				if tgt.apply_knockback(side_push * Data.TEMPO):
					tgt.spin = 4.5 if randf() > 0.5 else -4.5
					tgt.stun_t = 0.9
					tgt.take_damage(25.0)
					var atk := _racer_by_id(int(d.owner))
					if atk:
						if mode == "arena":
							atk.arena_score += 40
						_on_hit_event(atk, tgt, "ZIEL-DROHNE")
				remove = true
			else:
				var dir := to_t / maxf(0.01, dist)
				d.pos = Vector2(d.pos) + dir * 56.0 * dt
				d.node.position = Vector3(d.pos.x, 1.55 + sin(elapsed * 18.0) * 0.25, d.pos.y)
		if remove:
			if is_instance_valid(d.node):
				d.node.queue_free()
			homing_drones.remove_at(i)


func _step_emp_visuals(dt: float) -> void:
	for i in range(emp_rings.size() - 1, -1, -1):
		var e := emp_rings[i]
		e.life -= dt
		if e.life <= 0.0:
			if is_instance_valid(e.node):
				e.node.queue_free()
			emp_rings.remove_at(i)
		else:
			var t := 1.0 - float(e.life) / float(e.max_life)
			var s := 1.0 + t * 14.0
			e.node.scale = Vector3(s, 1.0, s)
			var m: StandardMaterial3D = e.node.material_override
			m.albedo_color.a = (1.0 - t) * 0.85


func _racer_by_id(id: int) -> Racer:
	for r in racers:
		if r.rid == id:
			return r
	return null


func _update_rankings_and_rules(dt: float, can_move: bool) -> void:
	var ordered := racers.duplicate()
	if mode == "arena":
		ordered.sort_custom(func(a: Racer, b: Racer) -> bool:
			if a.arena_score != b.arena_score:
				return a.arena_score > b.arena_score
			return a.rams > b.rams)
	else:
		ordered.sort_custom(func(a: Racer, b: Racer) -> bool:
			if a.eliminated != b.eliminated:
				return not a.eliminated
			if a.finished != b.finished:
				return a.finished
			if a.finished and b.finished:
				return a.finish_time < b.finish_time
			return a.total_progress > b.total_progress)
	for i in ordered.size():
		ordered[i].race_rank = i + 1

	if not can_move:
		if _finished_match:
			_finish_wait -= dt
			if _finish_wait <= 0.0:
				_conclude(ordered)
		return

	match mode:
		"circuit":
			var all_humans_done := true
			var any_finished := false
			for r in racers:
				if not r.finished and r.lap > target_laps:
					r.finished = true
					r.finish_time = elapsed
					any_finished = true
					feed_event.emit("%s im Ziel! (#%d)" % [r.racer_name, r.race_rank], Ui.GREEN)
				if not r.is_bot and not r.finished:
					all_humans_done = false
			if any_finished and (all_humans_done or elapsed > 300.0):
				_finished_match = true
				_finish_wait = 1.6
		"blackout":
			elim_timer -= dt
			if elim_timer <= 0.0:
				elim_timer = ELIMINATION_INTERVAL
				var alive := ordered.filter(func(r: Racer) -> bool: return not r.eliminated)
				if alive.size() > 1:
					var last_r: Racer = alive[-1]
					last_r.eliminated = true
					last_r.finish_time = elapsed
					Sfx.play("crash", -1.0)
					feed_event.emit("BLACKOUT! %s wurde ausgeloggt!" % last_r.racer_name, Ui.MAGENTA)
				if alive.size() <= 2:
					_finished_match = true
					_finish_wait = 1.8
		"arena":
			if elapsed >= time_limit:
				_finished_match = true
				_finish_wait = 1.2


func _conclude(ordered: Array) -> void:
	var results: Array[Dictionary] = []
	for i in ordered.size():
		var r: Racer = ordered[i]
		results.append({
			"rank": i + 1,
			"name": r.racer_name,
			"vehicle": str(r.stats.name),
			"score": r.arena_score,
			"rams": r.rams,
			"time": r.finish_time if r.finish_time > 0.0 else elapsed,
			"eliminated": r.eliminated,
			"bot": r.is_bot,
		})
	if Net.online and Net.is_host():
		_finish_match.rpc(results, mode)
	else:
		_finish_match(results, mode)


@rpc("authority", "call_local", "reliable")
func _finish_match(results: Array, match_mode: String) -> void:
	if not active:
		return
	var typed: Array[Dictionary] = []
	for item in results:
		typed.append(item)
	active = false
	Net.in_match = false
	ended.emit(typed, match_mode)


func cycle_camera() -> void:
	cam_mode = (cam_mode + 1) % 3
	var names := ["3RD-PERSON (MARIO-KART)", "3RD-PERSON NAH", "ISOMETRISCH"]
	feed_event.emit("KAMERA: " + names[cam_mode], Ui.CYAN)


func _place_camera(dt: float) -> void:
	if cam == null or not is_instance_valid(local_racer):
		return
	var r := local_racer
	var speed_norm := clampf(r.speed / (46.0 * Data.TEMPO), 0.0, 1.2)
	var boosting := r.boost_t > 0.0
	_shake = maxf(0.0, _shake - dt * 2.4)

	if cam_mode == 2:
		# Klassische isometrische Übersichtskamera
		cam.fov = lerpf(cam.fov, 48.0, minf(1.0, dt * 6.0))
		var look_ahead := r.forward_vec() * (6.5 + speed_norm * 4.5)
		var target := Vector3(r.pos.x + look_ahead.x, 0.6, r.pos.y + look_ahead.y)
		var desired := Vector3(r.pos.x, 26.0 + speed_norm * 5.0, r.pos.y + 22.0 + speed_norm * 4.0)
		if _shake > 0.0:
			desired += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * _shake * 0.85
		cam.position = cam.position.lerp(desired, minf(1.0, dt * 7.5))
		cam.look_at(target, Vector3.UP)
		return

	# 3rd-Person Mario-Kart Chase-Kamera direkt hinter dem Fahrzeug (zeigt hohe Neon-Häuserschlucht!)
	var yaw_follow := 3.8 if r.drifting else 5.4
	_cam_yaw = lerp_angle(_cam_yaw, r.yaw, minf(1.0, dt * yaw_follow))
	var cam_fwd := Vector2(-sin(_cam_yaw), -cos(_cam_yaw))
	var dist := (5.0 if cam_mode == 1 else 6.6) + (1.05 if boosting else speed_norm * 0.45)
	var height := (2.15 if cam_mode == 1 else 2.65) + speed_norm * 0.20
	var desired := Vector3(r.pos.x - cam_fwd.x * dist, height, r.pos.y - cam_fwd.y * dist)
	if _shake > 0.0:
		desired += Vector3(randf_range(-1, 1), randf_range(-0.6, 0.6), randf_range(-1, 1)) * _shake * 0.45
	var pos_lerp := 1.0 if dt >= 0.99 else minf(1.0, dt * 11.5)
	cam.position = cam.position.lerp(desired, pos_lerp)

	var look_dist := 13.0 if cam_mode == 1 else 15.5
	var target := Vector3(r.pos.x + cam_fwd.x * look_dist, 1.95, r.pos.y + cam_fwd.y * look_dist)
	cam.look_at(target, Vector3.UP)

	var target_fov := (68.0 if cam_mode == 1 else 64.0) + speed_norm * 6.0 + (8.0 if boosting else 0.0)
	cam.fov = lerpf(cam.fov, target_fov, minf(1.0, dt * 6.5))
