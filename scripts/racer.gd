class_name Racer
extends Node3D
## Ein Fahrer (Mensch oder Cyber-Bot): Arcade-Fahrphysik, 3-Stufen Plasma-Drift,
## Overclock-Leiste (Near Miss), Quick-Hacks, Kollisionen und KI-Steuerung.

signal hack_used(racer: Racer, hack_id: String)
signal hit_event(attacker: Racer, victim: Racer, reason: String)
signal near_miss(racer: Racer)
signal boost_triggered(racer: Racer, tier: int)

var rid := 0
var peer_id := 0
var racer_name := "Racer"
var vehicle_idx := 0
var face := 0  # Fahrerbild
var stats: Dictionary = {}
var is_bot := false
var eliminated := false
var finished := false
var finish_time := 0.0

# Physik-Zustand (2D XZ + Yaw)
var pos := Vector2.ZERO
var vel := Vector2.ZERO
var yaw := 0.0
var steer_val := 0.0
var speed := 0.0

# Drift & Overclock
var drifting := false
var drift_dir := 0.0
var drift_charge := 0.0
var drift_tier := 0
var clean_drifts := 0  # sauber beendete Drifts mit Boost, für die Anzeige
var boost_tier := 0  # Stufe des letzten Drift-Boosts
var boost_t := 0.0
var boost_power := 0.0
var overclock := 0.0
var _near_miss_cd := 0.0

# Quick-Hacks & Status
var held_hack := ""
var shield_hp := 0
var emp_t := 0.0
var glitch_t := 0.0
var jammer_t := 0.0
var slick_t := 0.0  # auf Öl: kein Grip
var flat_t := 0.0   # platte Reifen vom Nagelband
var hit_flash := 0.0
var roll_t := 0.0  # Glücksrad läuft
var wheel := 0.0  # Lenkradstellung, folgt der Eingabe weich

# Zustand & Stöße
var hp := 100.0
var hp_max := 100.0
var wreck_t := 0.0
var safe_t := 0.0  # kurzer Schutz nach der Reparatur
var push := Vector2.ZERO  # Stoß-Geschwindigkeit, die die Reifen nicht sofort schlucken
var spin := 0.0
var _ram_cd := 0.0
var stun_t := 0.0  # ins Schleudern geraten: wenig Haftung, Lenkung schwach

# Beulen: Stelle im Fahrzeug (x rechts, y hinten), Wucht und laufende Nummer (geht übers Netz)
var dent_n := 0
var dent_at := Vector2.ZERO
var dent_power := 0.0
var _dent_shown := 0

# Fortschritt & Wertung
var lap := 1
var checkpoint_progress := 0.0
var max_progress := 0.0
var total_progress := 0.0
var race_rank := 1
var arena_score := 0
var rams := 0
var top_speed := 0.0
var draft := 0.0            # wie lange man schon im Windschatten hängt
var launch_ready := false   # Gas im richtigen Moment vor dem Start
var _launch_held := false
var wrong_way := false

# Netzwerk-Interpolation (nur Clients)
var net_pos := Vector2.ZERO
var net_yaw := 0.0

## Lenkrate je Einheit Handling (rad/s)
const TURN := 0.47
const DRIFT_TURN := 1.25
const DRAFT_TIME := 1.6
const DRIFT_GRIP := 6.5  # wie schnell das seitliche Rutschen abklingt

var visual: VehicleVisual
var _bot_hack_t := 2.0
var _bot_target_lane := 0.0


func setup(entry: Dictionary, spawn: Dictionary, with_visual := true) -> void:
	rid = int(entry.get("rid", 0))
	peer_id = int(entry.get("peer", 0))
	racer_name = str(entry.get("name", "Racer"))
	face = int(entry.get("face", rid))
	vehicle_idx = clampi(int(entry.get("vehicle", 0)), 0, Data.VEHICLES.size() - 1)
	stats = Data.vehicle(vehicle_idx)
	hp_max = 70.0 + 40.0 * float(stats.weight)
	hp = hp_max
	is_bot = peer_id == 0
	pos = spawn.pos
	net_pos = pos
	yaw = float(spawn.yaw)
	net_yaw = yaw
	position = Vector3(pos.x, 0.0, pos.y)
	rotation.y = yaw
	_bot_target_lane = randf_range(-4.5, 4.5)
	if with_visual:
		visual = VehicleVisual.create(vehicle_idx, true)
		add_child(visual)


func forward_vec() -> Vector2:
	return Vector2(-sin(yaw), -cos(yaw))


func right_vec() -> Vector2:
	return Vector2(cos(yaw), -sin(yaw))


func step(dt: float, inp: Dictionary, track: TrackBuilder, racers: Array[Racer], can_move: bool) -> void:
	if eliminated:
		vel = vel.lerp(Vector2.ZERO, minf(1.0, dt * 4.0))
		pos += vel * dt
		_sync_transform(dt, track)
		return

	emp_t = maxf(0.0, emp_t - dt)
	glitch_t = maxf(0.0, glitch_t - dt)
	jammer_t = maxf(0.0, jammer_t - dt)
	slick_t = maxf(0.0, slick_t - dt)
	flat_t = maxf(0.0, flat_t - dt)
	boost_t = maxf(0.0, boost_t - dt)
	hit_flash = maxf(0.0, hit_flash - dt)
	_near_miss_cd = maxf(0.0, _near_miss_cd - dt)

	if not can_move:
		_sync_transform(dt, track)
		return

	roll_t = maxf(0.0, roll_t - dt)
	safe_t = maxf(0.0, safe_t - dt)
	_ram_cd = maxf(0.0, _ram_cd - dt)
	stun_t = maxf(0.0, stun_t - dt)

	var throttle := clampf(float(inp.get("throttle", 0.0)), -1.0, 1.0)
	var steer := clampf(float(inp.get("steer", 0.0)), -1.0, 1.0)
	var want_drift := bool(inp.get("drift", false))
	var want_hack := bool(inp.get("hack", false))
	var drift_key := clampi(int(inp.get("drift_dir", 0)), -1, 1)  # nur Bots geben die Seite vor
	if wreck_t > 0.0:
		wreck_t = maxf(0.0, wreck_t - dt)
		throttle = 0.0
		steer = 0.0
		want_drift = false
		want_hack = false
		if wreck_t <= 0.0:
			hp = hp_max
			dent_n = 0
			safe_t = 2.5

	# Glitch-Spur invertiert die Lenkung
	if glitch_t > 0.0:
		steer = -steer
		drift_key = -drift_key
	# Lenkrad braucht einen Moment bis zum Einschlag, zurück geht es schneller
	var rate := 30.0 if is_bot else 3.4 if absf(steer) > absf(wheel) and steer * wheel >= 0.0 else 7.0
	wheel = move_toward(wheel, steer, rate * dt)
	steer = wheel
	steer_val = steer
	if stun_t > 0.0:
		steer *= 0.35
	if slick_t > 0.0:
		steer *= 0.45
		want_drift = false
	if flat_t > 0.0:
		want_drift = false
		steer = clampf(steer + sin(flat_t * 21.0) * 0.14, -1.0, 1.0)  # der Wagen eiert

	# Quick-Hack auslösen
	if want_hack and not held_hack.is_empty() and roll_t <= 0.0:
		var used := held_hack
		held_hack = ""
		if used == "firewall":
			shield_hp = 1
		hack_used.emit(self, used)

	var fwd := forward_vec()
	var rgt := right_vec()
	var fwd_speed := vel.dot(fwd)
	var lat_speed := vel.dot(rgt)

	# Plasma-Drift-Logik (3 Stufen: Cyan -> Orange -> Magenta)
	# Seitenwechsel im Drift zündet erst den Boost und driftet dann anders herum.
	if drifting and drift_key != 0 and float(drift_key) != drift_dir:
		_end_drift()
	var fast_enough := fwd_speed > (8.0 if drifting else 13.0) * Data.TEMPO
	if want_drift and fast_enough and (drifting or drift_key != 0 or absf(steer) > 0.15):
		if not drifting:
			drifting = true
			drift_dir = float(drift_key) if drift_key != 0 else signf(steer)
		# Nur wer in die Kurve lenkt, lädt zügig; voll gegengelenkt lädt gar nichts.
		var into := steer * drift_dir
		if into > -0.6:
			drift_charge += dt * float(stats.drift) * clampf(0.7 + 0.4 * into, 0.3, 1.1)
		var new_tier := 0
		for i in Data.DRIFT_TIERS.size():
			if drift_charge >= float(Data.DRIFT_TIERS[i].time):
				new_tier = i + 1
		drift_tier = new_tier
	else:
		_end_drift()

	# Lenken (mit Drift-Einschlag)
	var speed_factor := clampf(absf(fwd_speed) / 10.0, 0.25, 1.0)
	var turn_rate := float(stats.handling) * TURN * speed_factor
	turn_rate *= lerpf(1.0, 0.66, clampf(absf(fwd_speed) / (46.0 * Data.TEMPO), 0.0, 1.0))  # schnell = ruhiger
	if drifting:
		# Die Seite steht fest, der Stick macht den Bogen enger oder weiter.
		# Geradeaus driften geht nicht: der Wagen dreht immer deutlich ein.
		var amount := clampf(1.0 + 0.55 * steer * drift_dir, 0.55, 1.5)
		yaw -= drift_dir * amount * turn_rate * DRIFT_TURN * dt
	else:
		var rev_sign := -1.0 if fwd_speed < -2.0 else 1.0
		yaw -= steer * turn_rate * rev_sign * dt

	fwd = forward_vec()
	rgt = right_vec()

	# Antrieb, EMP-Stottern & Signal-Jammer
	var max_spd := float(stats.speed) * Data.TEMPO
	var accel := float(stats.accel) * Data.ANZUG
	if wreck_t > 0.0:
		max_spd *= 0.0
	elif hp < hp_max * 0.35:
		max_spd *= 0.88  # angeschlagen
	if emp_t > 0.0:
		var stutter := 0.28 if int(emp_t * 14.0) % 2 == 0 else 0.55
		max_spd *= stutter
		accel *= 0.35
	if jammer_t > 0.0:
		max_spd *= 0.74
	if flat_t > 0.0:
		max_spd *= 0.6
	if drifting:
		max_spd *= 0.92  # quer fahren kostet Tempo, erst der Boost zahlt es zurück
	if boost_t > 0.0:
		max_spd += boost_power
		accel += boost_power * 1.4

	if throttle > 0.0:
		fwd_speed += accel * throttle * dt
	elif throttle < 0.0:
		fwd_speed += accel * 1.15 * throttle * dt
	else:
		fwd_speed = move_toward(fwd_speed, 0.0, 14.0 * dt)

	fwd_speed = clampf(fwd_speed, -14.0 * Data.TEMPO, max_spd)

	# Seitenhaftung (Grip beim normalen Fahren, kontrolliertes Rutschen beim Drift)
	if drifting and stun_t <= 0.0:
		# Leichtes Ausbrechen nach außen, ohne dass der Schwung verloren geht.
		lat_speed *= exp(-DRIFT_GRIP * dt)
		if throttle > 0.0:
			var carried := sqrt(maxf(0.0, vel.length_squared() - lat_speed * lat_speed))
			fwd_speed = maxf(fwd_speed, minf(carried, max_spd))
	else:
		var grip := 0.5 if slick_t > 0.0 else 0.9 if stun_t > 0.0 else 8.8
		lat_speed = move_toward(lat_speed, 0.0, grip * maxf(6.0, absf(lat_speed)) * dt)

	vel = fwd * fwd_speed + rgt * lat_speed
	pos += (vel + push) * dt
	push *= exp(-3.2 * dt)  # ein Stoß schiebt eine Weile, statt sofort zu verpuffen
	yaw += spin * dt
	spin *= exp((-2.6 if stun_t > 0.0 else -7.0) * dt)
	speed = vel.length()
	top_speed = maxf(top_speed, speed)

	# Strecken-Begrenzung, Wartungsschacht, Boost-Pads, Hindernisse & Near-Miss Overclock
	_handle_track_interactions(dt, track)
	_handle_racer_collisions(dt, racers, track.is_arena)
	_step_draft(dt, racers)
	_update_progress(track)
	_sync_transform(dt, track)


## Vor dem Start: Wer erst bei der „1“ aufs Gas geht und hält, schießt los.
func launch_input(gas: bool, left: float) -> void:
	if not gas:
		launch_ready = false
	elif not _launch_held:
		launch_ready = left <= 1.0
	_launch_held = gas


func launch() -> bool:
	if not launch_ready:
		return false
	launch_ready = false
	boost_tier = 2
	apply_boost(26.0 * float(stats.boost), 1.2)
	boost_triggered.emit(self, 2)
	return true


## Dicht hinter einem anderen her baut sich Schub auf.
func _step_draft(dt: float, racers: Array[Racer]) -> void:
	var tucked := false
	if boost_t <= 0.0 and wreck_t <= 0.0 and speed > 16.0 * Data.TEMPO:
		var fwd := forward_vec()
		for o in racers:
			if o == self or o.eliminated or o.wreck_t > 0.0 or o.speed < speed * 0.6:
				continue
			var to := o.pos - pos
			var d := to.length()
			if d > 3.0 and d < 17.0 and fwd.dot(to / d) > 0.94 and fwd.dot(o.forward_vec()) > 0.8:
				tucked = true
				break
	draft = clampf(draft + (dt if tucked else -2.0 * dt), 0.0, DRAFT_TIME)
	if draft >= DRAFT_TIME:
		draft = 0.0
		boost_tier = 1
		apply_boost(17.0 * float(stats.boost), 0.9)
		boost_triggered.emit(self, 1)


## Drift beenden; geladene Stufen zünden den Nachbrenner.
func _end_drift() -> void:
	if drifting and drift_tier > 0:
		var tdata: Dictionary = Data.DRIFT_TIERS[drift_tier - 1]
		apply_boost(float(tdata.boost) * float(stats.boost), float(tdata.dur))
		boost_tier = drift_tier
		clean_drifts += 1
		boost_triggered.emit(self, drift_tier)
	drifting = false
	drift_charge = 0.0
	drift_tier = 0
	drift_dir = 0.0


## Ein Einschlag kostet die Ladung: Boost gibt es nur für sauberes Driften.
func _break_drift() -> void:
	drift_charge = 0.0
	drift_tier = 0


func apply_boost(power: float, duration: float) -> void:
	boost_power = maxf(boost_power, power * Data.BOOST)
	boost_t = maxf(boost_t, duration)
	vel += forward_vec() * minf(power * 0.55, 16.0)


func apply_emp(duration := 1.8) -> bool:
	if shield_hp > 0:
		shield_hp -= 1
		return false
	emp_t = maxf(emp_t, duration)
	hit_flash = 0.6
	return true


func apply_glitch(duration := 2.0) -> bool:
	if shield_hp > 0:
		shield_hp -= 1
		return false
	glitch_t = maxf(glitch_t, duration)
	hit_flash = 0.6
	return true


func apply_jammer(duration := 2.2) -> bool:
	if shield_hp > 0:
		shield_hp -= 1
		return false
	jammer_t = maxf(jammer_t, duration)
	hit_flash = 0.45
	return true


func apply_oil(turn: float) -> bool:
	if shield_hp > 0:
		shield_hp -= 1
		return false
	_break_drift()
	slick_t = 1.6
	stun_t = maxf(stun_t, 0.8)
	spin = turn
	return true


func apply_spikes() -> bool:
	if shield_hp > 0:
		shield_hp -= 1
		return false
	_break_drift()
	flat_t = 3.2
	hit_flash = 0.6
	return true


func apply_knockback(impulse: Vector2) -> bool:
	if shield_hp > 0:
		shield_hp -= 1
		return false
	vel += impulse / maxf(0.55, float(stats.weight))
	hit_flash = 0.5
	return true


func _add_overclock(amount: float) -> void:
	overclock = clampf(overclock + amount, 0.0, 1.0)
	near_miss.emit(self)
	if overclock >= 1.0:
		overclock = 0.0
		apply_boost(18.0 * float(stats.boost), 0.95)
		boost_triggered.emit(self, 2)


func _handle_track_interactions(dt: float, track: TrackBuilder) -> void:
	var rad := float(stats.radius)
	var on_shortcut := track.in_shortcut(pos)
	var proj := track.project_on_track(pos)

	# Risk/Reward Wartungsschacht: ohne Schild & zu langsam -> Abbremsen durch Engstelle
	if on_shortcut and shield_hp == 0 and speed < 26.0 * Data.TEMPO:
		vel *= maxf(0.0, 1.0 - dt * 1.4)
	if track.is_arena:
		var limit := track.arena_radius - rad
		var d := pos.length()
		if d > limit:
			var nrm := -pos.normalized()
			pos = -nrm * limit
			_wall_bounce(nrm)
		# Arena-Säulen
		for pil in track.pillars:
			var diff := pos - Vector2(pil.pos)
			var min_d := float(pil.radius) + rad
			if diff.length() < min_d:
				var nrm := diff.normalized() if diff.length_squared() > 0.001 else Vector2(1, 0)
				pos = Vector2(pil.pos) + nrm * min_d
				_wall_bounce(nrm)
	else:
		var limit := track.road_half_w - rad
		var short := track.on_shortcut_line(pos)
		var short_limit := maxf(1.5, 3.9 - rad)
		if float(proj.dist) > limit and float(short.dist) > short_limit:
			# Zurück auf die nähere der beiden Fahrbahnen, nie quer durch die Stadt
			var fix: Vector2 = Vector2(proj.closest) - Vector2(proj.normal) * limit
			if float(short.dist) < INF:
				var other: Vector2 = Vector2(short.pt) + (pos - Vector2(short.pt)).normalized() * short_limit
				if pos.distance_to(other) < pos.distance_to(fix):
					fix = other
			var nrm := (fix - pos).normalized()
			pos = fix
			_wall_bounce(nrm)
		elif float(proj.wall_gap) < rad + 1.8 and speed > 28.0 * Data.TEMPO and _near_miss_cd <= 0.0:
			_near_miss_cd = 0.65
			_add_overclock(0.22)

	# Neon-Boost-Pads
	for bp in track.boost_pads:
		if pos.distance_to(bp.pos) < float(bp.radius):
			var ok := (not bool(bp.drift_only)) or drifting
			if ok and boost_t < 0.35:
				apply_boost(20.0 * float(stats.boost) if not bool(bp.drift_only) else 26.0 * float(stats.boost), 0.9)
				boost_triggered.emit(self, 2 if bool(bp.drift_only) else 1)

	# Sicherheits-Schotts: fest wie eine Wand, so breit wie sie aussehen
	for sh in track.shutters:
		if not bool(sh.closed):
			continue
		var rel: Vector2 = pos - Vector2(sh.pos)
		var deep := rel.dot(sh.dir)
		var reach := 0.55 + body_radius()
		if absf(deep) < reach and absf(rel.dot(sh.side)) < track.road_half_w * 0.575 + body_radius():
			var away: Vector2 = Vector2(sh.dir) * (1.0 if deep >= 0.0 else -1.0)
			pos += away * (reach - absf(deep))
			_wall_bounce(away)

	# Kreuzende Transportdrohnen
	for dr in track.drones:
		if pos.distance_to(dr.pos) < rad + 2.0:
			var away := (pos - Vector2(dr.pos)).normalized()
			if apply_knockback(away * 22.0 * Data.TEMPO):
				take_damage(18.0)

	# Quick-Hack-Würfel einsammeln
	for hc in track.hack_cubes:
		if bool(hc.active) and pos.distance_to(hc.pos) < rad + 1.85:
			hc.active = false
			hc.respawn = 6.0
			hc.node.visible = false
			if held_hack.is_empty():
				held_hack = _pick_hack()
				roll_t = Data.ROLL_TIME


func _pick_hack() -> String:
	# Comeback-Gewichtung: Signal-Jammer häufiger für hintere Plätze
	if race_rank >= 4 and randf() < 0.35:
		return "rocket"
	if race_rank == 1 and randf() < 0.4:
		return ["mine", "oil", "spikes", "firewall", "emp"].pick_random()
	return Data.HACK_KEYS.pick_random()


## Schaden anrichten; bei null ist das Auto ein Wrack und wird nach kurzer Zeit repariert.
func take_damage(amount: float) -> bool:
	if amount <= 0.0 or wreck_t > 0.0 or safe_t > 0.0:
		return false
	if shield_hp > 0:
		shield_hp -= 1
		return false
	hp = maxf(0.0, hp - amount)
	if amount >= 8.0:
		_break_drift()
	hit_flash = maxf(hit_flash, 0.3)
	if hp > 0.0:
		return false
	wreck_t = 3.0
	slick_t = 0.0
	flat_t = 0.0
	held_hack = ""
	boost_t = 0.0
	return true


func _wall_bounce(normal: Vector2) -> void:
	var impact := -(vel + push).dot(normal)
	# Die Nase dreht sanft in Fahrtrichtung an der Wand entlang.
	var fwd := forward_vec()
	var into := fwd.dot(normal)
	if into < 0.0:
		var along := fwd - normal * into
		if along.length() > 0.25:
			yaw = lerp_angle(yaw, atan2(-along.x, -along.y), 0.14)
	if impact <= 0.0:
		return
	if impact > 14.0:
		take_damage((impact - 14.0) * 1.6)
	if drifting and impact > 4.0:
		_break_drift()
	if impact > 9.0:
		var ends := body_ends()
		var nose := ends[0] if (ends[0] - pos).dot(normal) < (ends[1] - pos).dot(normal) else ends[1]
		add_dent(nose - normal * body_radius(), impact)
	vel -= normal * minf(0.0, vel.dot(normal))
	push -= normal * minf(0.0, push.dot(normal))
	# Tempo kostet nur ein richtiger Einschlag, Schleifen nicht.
	if impact > 7.0:
		vel *= 1.0 - clampf((impact - 7.0) / 40.0, 0.0, 0.2)
		_break_drift()


## Ein Auto ist eine Kapsel entlang seiner Längsachse (statt eines Kreises).
func body_radius() -> float:
	return clampf(float(stats.radius) * 0.75, 0.9, 1.2)


func body_ends() -> PackedVector2Array:
	var half := forward_vec() * (VehicleRig.LENGTH * 0.5 - body_radius())
	return PackedVector2Array([pos - half, pos + half])


func _add_impulse(dv: Vector2, contact: Vector2) -> void:
	# Zuerst verschwindet die eigene Bewegung in den anderen hinein. Liefe sie als Gegenschub
	# nebenher weiter, federte der Wagen nach dessen Abklingen zurück wie ein Gummiball.
	var dir := dv.normalized()
	var left := dv.length()
	var cancel := clampf(-push.dot(dir), 0.0, left)
	push += dir * cancel
	left -= cancel
	cancel = clampf(-vel.dot(dir), 0.0, left)
	vel += dir * cancel
	left -= cancel
	var fwd := forward_vec()
	var rest := dir * left
	var along := rest.dot(fwd)
	vel += fwd * along
	push += rest - fwd * along
	_twist(dv, contact)


## Treffer neben dem Schwerpunkt drehen das Auto und bringen es ins Schleudern.
func _twist(dv: Vector2, contact: Vector2) -> void:
	var force := dv.length()
	if force < 3.5:
		return  # Anlehnen und Schleifen bleibt ruhig
	spin = clampf(spin - (contact - pos).cross(dv) * 0.18, -3.5, 3.5)
	stun_t = maxf(stun_t, minf(0.6, force * 0.05))


## Merkt eine Beule an der Weltposition `at` vor; die Darstellung verformt dort das Blech.
func add_dent(at: Vector2, power: float) -> void:
	if safe_t > 0.0 or shield_hp > 0 or power < 5.0:
		return
	var rel := at - pos
	dent_at = Vector2(rel.dot(right_vec()), -rel.dot(forward_vec()))
	dent_power = power
	dent_n += 1


func _handle_racer_collisions(_dt: float, racers: Array[Racer], is_arena: bool) -> void:
	var my_w := float(stats.weight)
	for other in racers:
		if other == self or other.eliminated or other.rid < rid:
			continue
		var gap := pos.distance_to(other.pos)
		if gap > VehicleRig.LENGTH + 2.4:
			continue
		var a := body_ends()
		var b := other.body_ends()
		var near := Geometry2D.get_closest_points_between_segments(a[0], a[1], b[0], b[1])
		var diff := near[0] - near[1]
		var dist := diff.length()
		var min_d := body_radius() + other.body_radius()
		if dist >= min_d:
			if dist < min_d + 1.6 and speed > 28.0 * Data.TEMPO and _near_miss_cd <= 0.0:
				_near_miss_cd = 0.75
				_add_overclock(0.28)
			continue
		var nrm := diff / dist if dist > 0.001 else (pos - other.pos).normalized()
		if nrm.length_squared() < 0.5:
			nrm = right_vec()
		var other_w := float(other.stats.weight)
		var w_sum := my_w + other_w
		var overlap := min_d - dist
		pos += nrm * overlap * (other_w / w_sum)
		other.pos -= nrm * overlap * (my_w / w_sum)

		var mine := vel + push
		var theirs := other.vel + other.push
		var closing := -(mine - theirs).dot(nrm)
		if closing <= 0.0:
			continue
		var j := 1.05 * closing / (1.0 / my_w + 1.0 / other_w)  # kaum Abprall
		var contact := (near[0] + near[1]) * 0.5
		if closing >= 5.0 and _ram_cd <= 0.0:
			add_dent(contact, closing)
			other.add_dent(contact, closing)
		# Wer in den anderen hineinfährt, ist der Rammer: er schiebt durch und steckt weniger ein.
		var i_hit := maxf(0.0, -mine.dot(nrm)) >= maxf(0.0, theirs.dot(nrm))
		var soft := 0.55 if closing >= 5.0 else 1.0
		_add_impulse(nrm * j / my_w * (soft if i_hit else 1.0), contact)
		other._add_impulse(-nrm * j / other_w * (1.0 if i_hit else soft), contact)

		if closing < 5.0 or _ram_cd > 0.0:
			continue
		_ram_cd = 0.4
		_break_drift()
		other._break_drift()
		var hitter: Racer = self if i_hit else other
		var victim: Racer = other if i_hit else self
		var mass := clampf(float(hitter.stats.weight) / float(victim.stats.weight), 0.5, 2.0)
		var dmg := (closing - 5.0) * 2.2 * mass
		var victim_hp := victim.hp
		var wrecked := victim.take_damage(dmg)
		hitter.take_damage((closing - 5.0) * 0.7 / mass)
		var dealt := victim_hp - victim.hp
		if dealt > 3.0 or wrecked:
			hitter.rams += 1
			if is_arena:
				hitter.arena_score += int(dealt) + (75 if wrecked else 0)
			hit_event.emit(hitter, victim, "WRACK" if wrecked else "RAM")


func _update_progress(track: TrackBuilder) -> void:
	if track.is_arena:
		wrong_way = false
		return
	var proj := track.project_on_track(pos)
	var p := float(proj.progress)
	wrong_way = speed > 6.0 and forward_vec().dot(Vector2(proj.dir)) < -0.35
	# Rundenübergang erkennen (nur wenn mindestens 72 % der Runde gefahren wurden)
	if checkpoint_progress > 0.82 and p < 0.18 and max_progress > 0.72:
		lap += 1
		max_progress = p
	# Hinter der Startlinie (vor der ersten Runde) zählt noch nichts
	elif p > checkpoint_progress and p - checkpoint_progress < 0.45 and not (lap == 1 and max_progress < 0.25 and p > 0.72):
		max_progress = maxf(max_progress, p)
	checkpoint_progress = p
	total_progress = float(lap - 1) + p
	if lap == 1 and max_progress < 0.25 and p > 0.72:
		total_progress = p - 1.0


func _sync_transform(dt: float, track: TrackBuilder) -> void:
	position = Vector3(pos.x, 0.0, pos.y)
	rotation.y = yaw
	if visual:
		visual.update_fx(dt, speed, steer_val, drift_tier, boost_t, shield_hp, emp_t, glitch_t, track.in_blackout(pos))
		visual.show_damage(hp / hp_max, wreck_t > 0.0)
		visual.shield(shield_hp > 0)
		visual.flat_sparks(flat_t > 0.0 and speed > 4.0)
		visual.drift_pose(drift_dir, dt)
		visual.tire_smoke((drifting or drift_tier > 0 or stun_t > 0.0) and speed > 7.0)
		if dent_n != _dent_shown:
			if dent_n == 0:
				visual.repair()
			else:
				visual.dent(dent_at, dent_power)
			_dent_shown = dent_n


func interpolate_client(dt: float, track: TrackBuilder) -> void:
	pos = pos.lerp(net_pos, minf(1.0, dt * 16.0))
	yaw = lerp_angle(yaw, net_yaw, minf(1.0, dt * 16.0))
	_sync_transform(dt, track)


func compute_bot_input(dt: float, track: TrackBuilder, racers: Array[Racer], diff: int) -> Dictionary:
	if eliminated:
		return {"throttle": 0.0, "steer": 0.0, "drift": false, "hack": false}
	_bot_hack_t -= dt
	var target := Vector2.ZERO
	var bend := 0.0  # wie stark die Strecke ein Stück voraus die Richtung ändert
	if track.is_arena:
		# Nächsten Gegner anvisieren und rammen!
		var best_d := 1e9
		for r in racers:
			if r != self and not r.eliminated:
				var d := pos.distance_to(r.pos)
				if d < best_d:
					best_d = d
					target = r.pos + r.vel * 0.35
		if best_d > 500.0:
			target = Vector2.ZERO
	else:
		# Ein Stück voraus auf der Linie zielen; je schneller, desto weiter.
		var proj := track.project_on_track(pos)
		var here := float(proj.progress) * track.total_length
		var ahead: Dictionary = track.point_at(here + 9.0 + speed * 0.45)
		var dir: Vector2 = ahead.dir
		var lane := clampf(_bot_target_lane, -track.road_half_w + 3.0, track.road_half_w - 3.0)
		target = Vector2(ahead.pos) + Vector2(-dir.y, dir.x) * lane
		bend = Vector2(proj.dir).angle_to(Vector2(track.point_at(here + 30.0).dir))
	var to_t := (target - pos).normalized()
	var fwd := forward_vec()
	var rgt := right_vec()
	var angle_err := atan2(rgt.dot(to_t), fwd.dot(to_t))
	var steer := clampf(angle_err * 2.1, -1.0, 1.0)
	var throttle := 0.84 + float(diff) * 0.08
	if absf(angle_err) > 1.2 or (absf(bend) > 1.25 and speed > 30.0 * Data.TEMPO and not drifting):
		throttle = 0.45
	# In Kurven driften, solange das Lenkziel auf derselben Seite liegt.
	var side := signf(bend)
	var drift := diff >= 1 and side != 0.0 and angle_err * side > (-0.05 if drifting else 0.2) and absf(bend) > (0.3 if drifting else 0.6)

	var use_hack := false
	if not held_hack.is_empty() and _bot_hack_t <= 0.0:
		# Zielwaffen erst abfeuern, wenn jemand vor der Haube ist
		use_hack = not held_hack in ["rocket", "minigun", "laser"] or _has_target(racers)
		_bot_hack_t = randf_range(2.0, 4.5)

	return {
		"throttle": throttle,
		"steer": steer,
		"drift": drift,
		"drift_dir": int(side) if drift else 0,
		"hack": use_hack,
	}


func _has_target(racers: Array[Racer]) -> bool:
	for other in racers:
		if other != self and not other.eliminated:
			var to := other.pos - pos
			if to.length() < 40.0 and absf(forward_vec().angle_to(to)) < 0.3:
				return true
	return false
