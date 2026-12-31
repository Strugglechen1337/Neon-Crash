extends Node3D
## Autoritative Renn- & Arena-Simulation: Multiplayer-Sync (ENet RPCs),
## Quick-Hack-Entitäten (Glitch-Spuren, Ziel-Drohnen, EMP-Wellen), Blackout-Elimination,
## Scrap-Arena-Wertung und dynamische isometrische 3D-Verfolgerkamera.

signal ended(results: Array[Dictionary], mode: String)
signal aborted
signal flash(col: Color)
signal feed_event(text: String, color: Color)
signal struck(attacker: Racer, victim: Racer, reason: String)

const ELIMINATION_INTERVAL := 20.0
const SNAPSHOT_RATE := 1.0 / 30.0

var active := false
var cfg: Dictionary = {}
var mode := "circuit"
var target_laps := 3
var time_limit := 180.0
var elapsed := 0.0
var countdown := 3.2
## Solange Waffen und Effekte vorgezeichnet werden, liegt das Ladebild darüber und der Countdown wartet.
var warming := 0.0
var elim_timer := ELIMINATION_INTERVAL

var track: TrackBuilder
var racers: Array[Racer] = []
var local_racer: Racer
var cam: Camera3D
var controls: Controls

# Aktive Quick-Hack-Welt-Objekte
var weapons: Weapons
var emp_rings: Array[Dictionary] = []       # {node: MeshInstance3D, life: float, max_life: float}

var _peer_inputs := {}  # peer_id -> input dict
var _snap_acc := 0.0
var _shake := 0.0
var _boost_seen := 0.0  # Mitspieler hören ihren Boost an der Meldung des Gastgebers
var _jolt := Vector3.ZERO
var _finished_match := false
var _finish_wait := 0.0
var _last_count_int := 4
var cam_mode := 0  # 0 = 3rd-Person Mario-Kart, 1 = Nah, 2 = Isometrisch
var _cam_yaw := 0.0
var _cam_roll := 0.0
var fx_root: Node3D  # Funken und Explosionen des laufenden Rennens
var _dents := {}     # rid -> zuletzt gesehene Beulen
var _wrecks := {}    # rid -> war beim letzten Bild schon Wrack
var _blast_at := Vector2.INF
var _blast_t := 0.0
var _finish_t := 0.0  # seit der eigenen Zieldurchfahrt, für Zielkamera und Feuerwerk
var _rocket_next := 0.0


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
	fx_root = Node3D.new()
	add_child(fx_root)
	_dents.clear()
	_wrecks.clear()
	_blast_t = 0.0
	_finish_t = 0.0
	_rocket_next = 0.0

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

	weapons = Weapons.new()
	weapons.racers = racers
	weapons.authority = Net.is_host()
	weapons.mode = mode
	weapons.hit.connect(_on_hit_event)
	weapons.blast.connect(_on_weapon_blast)
	add_child(weapons)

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
	Fx.warmup(cam)
	weapons.warmup(cam)
	warming = 0.0 if DisplayServer.get_name() == "headless" else 1.5

	active = true
	Sfx.start_race_music()


func _attach_rain(parent_cam: Camera3D) -> void:
	if OS.has_feature("mobile") or DisplayServer.get_name() == "headless":
		return
	var rain := GPUParticles3D.new()
	rain.amount = 360
	rain.lifetime = 0.85
	rain.preprocess = 0.6
	rain.position = Vector3(0, 12.0, -32.0)  # nie direkt vor der Linse
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(26.0, 4.0, 24.0)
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
	Net.reset_pause()
	active = false
	for r in racers:
		if is_instance_valid(r):
			r.queue_free()
	racers.clear()
	local_racer = null
	if is_instance_valid(weapons):
		weapons.clear()
		weapons.queue_free()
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
	if is_instance_valid(fx_root):
		fx_root.queue_free()
	fx_root = null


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

	if warming > 0.0:
		warming = maxf(0.0, warming - dt)
	elif countdown > 0.0:
		countdown = maxf(0.0, countdown - dt)
		var ci := ceili(countdown)
		if ci < _last_count_int and ci >= 0:
			_last_count_int = ci
			Sfx.play("go" if ci == 0 else "beep", -4.0)
			if ci == 0:
				feed_event.emit("GO!! PLASMA-DRIFT AKTIV", Ui.CYAN)
				if Net.is_host():
					for r in racers:
						if r.is_bot and randf() < 0.3:
							r.launch_ready = true
						r.launch()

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
				if countdown > 0.0:
					r.launch_input(bool(inp.get("launch", false)), countdown)
			r.step(dt, inp, track, racers, can_move)

		_step_emp_visuals(dt)
		weapons.step(dt)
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
		weapons.step(dt)

	_place_camera(dt)
	if is_instance_valid(local_racer):
		if not Net.is_host():
			if local_racer.boost_t > _boost_seen + 0.2:
				_on_boost(local_racer, maxi(1, local_racer.boost_tier))
			_boost_seen = local_racer.boost_t
		Sfx.listener = local_racer.pos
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
			r.hp, r.wreck_t, r.roll_t, r.dent_n, r.dent_at, r.dent_power, r.drift_dir,
			r.clean_drifts, r.boost_tier, r.slick_t, r.flat_t, r.draft,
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
		r.drift_dir = float(row[25])
		r.clean_drifts = int(row[26])
		r.boost_tier = int(row[27])
		r.slick_t = float(row[28])
		r.flat_t = float(row[29])
		if row.size() > 30:  # Gastgeber ab 0.13
			r.draft = float(row[30])


func _process(dt: float) -> void:
	_blast_t = maxf(0.0, _blast_t - dt)
	if not active or track == null or not is_instance_valid(fx_root):
		return
	for r in racers:
		if r.dent_n > int(_dents.get(r.rid, 0)):
			var at := r.pos + r.right_vec() * r.dent_at.x - r.forward_vec() * r.dent_at.y
			Fx.impact(fx_root, Vector3(at.x, 0.2, at.y), r.dent_power)
			if r == local_racer:
				_shake = maxf(_shake, clampf(r.dent_power / 26.0, 0.3, 0.85))
				_rumble(clampf(r.dent_power / 22.0, 0.35, 1.0), 0.16)
		_dents[r.rid] = r.dent_n
		var wrecked := r.wreck_t > 0.0
		if wrecked and not bool(_wrecks.get(r.rid, false)):
			# Raketen und Minen bringen ihre eigene Explosion schon mit.
			if _blast_t <= 0.0 or r.pos.distance_to(_blast_at) > 8.0:
				Fx.explosion(fx_root, Vector3(r.pos.x, 0.8, r.pos.y), 1.15)
				Sfx.world("boom_far" if r.pos.distance_to(Sfx.listener) > 30.0 else "boom", r.pos, 0.0)
				_on_weapon_blast(Vector3(r.pos.x, 0.8, r.pos.y), 0.9)
			if r == local_racer:
				_rumble(1.0, 0.45)
		_wrecks[r.rid] = wrecked
	_celebrate(dt)


## Nach der eigenen Zieldurchfahrt Feuerwerk über dem Auto.
func _celebrate(dt: float) -> void:
	if not is_instance_valid(local_racer) or not local_racer.finished or mode != "circuit":
		return
	_finish_t += dt
	_rocket_next -= dt
	if _rocket_next > 0.0 or _finish_t > 4.0:
		return
	_rocket_next = 0.3
	# Hinter dem Wagen aus Sicht der Kamera, damit man sie auch sieht
	var car := Vector3(local_racer.pos.x, 0.0, local_racer.pos.y)
	var ahead := Vector3(car.x - cam.position.x, 0.0, car.z - cam.position.z).normalized()
	var spot := car + ahead * randf_range(8.0, 20.0) + ahead.cross(Vector3.UP) * randf_range(-10.0, 10.0)
	spot.y = randf_range(4.0, 8.5)
	Fx.fireworks(fx_root, spot, [Ui.CYAN, Ui.MAGENTA, Ui.AMBER, Ui.GREEN].pick_random())


## Stoß in die Hand: am Gamepad über die Motoren, auf dem Handheld über das Gerät.
func _rumble(strength: float, sec: float) -> void:
	if not Sfx.rumble or controls == null or controls.device == "kb":
		return
	var pads := Input.get_connected_joypads()
	if controls.device == "pad" and not pads.is_empty():
		Input.start_joy_vibration(pads[0], strength * 0.7, strength, sec)
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(int(sec * 1000.0), strength)


func _on_boost(r: Racer, tier: int) -> void:
	if r == local_racer:
		_rumble(0.25 + 0.1 * float(tier), 0.14)
		Sfx.play("boost", -3.0 + float(tier) * 1.2)
		_shake = maxf(_shake, 0.28 + float(tier) * 0.14)


func _on_near_miss(r: Racer) -> void:
	if r == local_racer:
		Sfx.play("tick", -9.0)


## Treffer entscheidet der Gastgeber; er meldet sie den Mitspielern für deren Anzeige.
func _on_hit_event(attacker: Racer, victim: Racer, reason: String) -> void:
	_show_hit(attacker, victim, reason)
	if Net.online and Net.is_host():
		_broadcast_hit.rpc(attacker.rid, victim.rid, reason)


@rpc("authority", "call_remote", "reliable")
func _broadcast_hit(from: int, to: int, reason: String) -> void:
	var attacker := _racer_by_id(from)
	var victim := _racer_by_id(to)
	if active and attacker and victim:
		_show_hit(attacker, victim, reason)


func _show_hit(attacker: Racer, victim: Racer, reason: String) -> void:
	if attacker == local_racer or victim == local_racer:
		Sfx.play("crash" if reason == "WRACK" else "bump", -4.0)
		_shake = maxf(_shake, 0.65)
	if victim == local_racer:
		flash.emit(Ui.MAGENTA)
	# Rempler unter anderen füllen sonst nur die Anzeige.
	if reason == "RAM" and attacker != local_racer and victim != local_racer:
		return
	struck.emit(attacker, victim, reason)


func _on_hack_used(r: Racer, hack_id: String) -> void:
	var hdata: Dictionary = Data.HACKS.get(hack_id, {})
	if Weapons.handles(hack_id):
		weapons.fire(r, hack_id)
	else:
		_blast(r.pos, hdata.get("color", Color.WHITE), r == local_racer)
		Sfx.world("emp" if hack_id == "emp" else "shield", r.pos, -3.0)
	match hack_id:
		"emp":
			if r.visual:
				r.visual.show_device()
			_spawn_emp_ring(r.pos, 18.0)
			Fx.sheet(self, Vector3(r.pos.x, 1.4, r.pos.y), "electric_sparks", 14.0, 0.9, true)
			for other in racers:
				if other != r and not other.eliminated and other.pos.distance_to(r.pos) < 18.0:
					if other.apply_emp(2.0):
						if mode == "arena":
							r.arena_score += 35
						_on_hit_event(r, other, "EMP")
	if Net.online and Net.is_host():
		_broadcast_hack.rpc(r.rid, hack_id, r.pos.x, r.pos.y)
	if not hdata.is_empty() and r == local_racer:
		feed_event.emit("QUICK-HACK: %s" % hdata.name, hdata.color)


@rpc("authority", "call_remote", "reliable")
func _broadcast_hack(rid: int, hack_id: String, x: float, y: float) -> void:
	var hdata: Dictionary = Data.HACKS.get(hack_id, {})
	var shooter := _racer_by_id(rid)
	if Weapons.handles(hack_id):
		if shooter:
			weapons.fire(shooter, hack_id)
		return
	_blast(Vector2(x, y), hdata.get("color", Color.WHITE), is_instance_valid(local_racer) and local_racer.rid == rid)
	if hack_id == "emp":
		if shooter and shooter.visual:
			shooter.visual.show_device()
		_spawn_emp_ring(Vector2(x, y), 18.0)
	Sfx.world("emp" if hack_id == "emp" else "shield", Vector2(x, y), -6.0)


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
				_finish_wait = 3.8  # Zeit für Zielkamera und Feuerwerk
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
			"face": r.face,
			"score": r.arena_score,
			"rams": r.rams,
			"rid": r.rid,
			"drifts": r.clean_drifts,
			"top": r.top_speed,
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
	Net.reset_pause()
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
		desired += _shake_offset() * 0.85
		cam.position = cam.position.lerp(desired, minf(1.0, dt * 7.5))
		cam.look_at(target, Vector3.UP)
		return

	if r.finished and mode == "circuit":
		var turn := r.yaw + 0.5 + _finish_t * 0.9
		var spot := Vector3(r.pos.x + sin(turn) * 6.5, 2.4, r.pos.y + cos(turn) * 6.5)
		cam.position = cam.position.lerp(spot, minf(1.0, dt * 3.5))
		cam.look_at(Vector3(r.pos.x, 2.3, r.pos.y), Vector3.UP)
		cam.fov = lerpf(cam.fov, 66.0, minf(1.0, dt * 3.0))
		return

	# 3rd-Person Mario-Kart Chase-Kamera direkt hinter dem Fahrzeug (zeigt hohe Neon-Häuserschlucht!)
	var yaw_follow := 3.8 if r.drifting else 5.4
	_cam_yaw = lerp_angle(_cam_yaw, r.yaw, minf(1.0, dt * yaw_follow))
	var cam_fwd := Vector2(-sin(_cam_yaw), -cos(_cam_yaw))
	var dist := (4.3 if cam_mode == 1 else 5.3) + (0.9 if boosting else speed_norm * 0.35)
	var height := (1.8 if cam_mode == 1 else 2.15) + speed_norm * 0.15
	var desired := Vector3(r.pos.x - cam_fwd.x * dist, height, r.pos.y - cam_fwd.y * dist)
	var pos_lerp := 1.0 if dt >= 0.99 else minf(1.0, dt * 19.0)  # sonst hängt sie beim Boost weit zurück
	cam.position = cam.position.lerp(desired, pos_lerp)
	var jolt := _shake_offset() * 0.3
	cam.position += jolt - _jolt
	_jolt = jolt

	var look_dist := 13.0 if cam_mode == 1 else 15.5
	var target := Vector3(r.pos.x + cam_fwd.x * look_dist, 1.35, r.pos.y + cam_fwd.y * look_dist)
	cam.look_at(target, Vector3.UP)
	var lean := r.drift_dir * 0.05 if r.drifting or r.drift_tier > 0 else r.steer_val * speed_norm * 0.014
	_cam_roll = lerpf(_cam_roll, lean, minf(1.0, dt * 4.5))
	cam.rotate_object_local(Vector3.BACK, -_cam_roll)

	var target_fov := (70.0 if cam_mode == 1 else 66.0) + speed_norm * 9.0 + (13.0 if boosting else 0.0) + _shake * 5.0
	cam.fov = lerpf(cam.fov, target_fov, minf(1.0, dt * (11.0 if target_fov > cam.fov else 4.0)))


## Stößt die Kamera in weichen, überlagerten Schwingungen an.
func _shake_offset() -> Vector3:
	var t := Time.get_ticks_msec() * 0.001
	return Vector3(sin(t * 31.0) + sin(t * 53.0) * 0.5, sin(t * 41.0 + 2.0) * 0.8, sin(t * 27.0 + 4.0)) * (_shake * _shake * 0.7)


## Explosionen in der Nähe rütteln an der Kamera.
func _on_weapon_blast(at: Vector3, strength: float) -> void:
	_blast_at = Vector2(at.x, at.z)
	_blast_t = 0.3
	if is_instance_valid(local_racer):
		var near := 1.0 - local_racer.pos.distance_to(Vector2(at.x, at.z)) / 35.0
		_shake = maxf(_shake, clampf(near, 0.0, 1.0) * strength)
