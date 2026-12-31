class_name Weapons
extends Node3D
## Raketen, Minigun, Laser, Minen, Öl und Nagelbänder. Jedes Gerät simuliert sie mit;
## Schaden vergibt nur der Gastgeber (`authority`).

signal hit(attacker: Racer, victim: Racer, reason: String)
signal blast(at: Vector3, strength: float)

const ROCKET_SPEED := 42.0
const GUN_TIME := 2.0
const GUN_RATE := 0.075
const GUN_RANGE := 48.0
const LASER_CHARGE := 0.3
const LASER_TIME := 0.7
const LASER_RANGE := 60.0
const MINE_LIFE := 18.0
const TRAP_LIFE := 20.0
const OIL_REACH := 3.2
const SPIKE_HALF := Vector2(3.7, 1.3)  # halbe Breite quer, halbe Tiefe längs (mit Auto)
const TRACER_SPEED := 130.0
const TRACER_LENGTH := 7.0
const TRACER_WIDTH := 0.55
# Montagepunkte auf dem Dach (x rechts, y über dem Dach, z hinten)
const GUN_MOUNT := 0.5
const GUN_SIZE := 0.8
const POD_AT := Vector3(0, -0.04, 0.3)
const CANNON_AT := Vector3(0, -0.04, 0.15)
const CANNON_SIZE := 0.95

var racers: Array[Racer] = []
var authority := true
var mode := "circuit"

var rockets: Array[Dictionary] = []
var racks: Array[Dictionary] = []
var guns: Array[Dictionary] = []
var lasers: Array[Dictionary] = []
var mines: Array[Dictionary] = []
var traps: Array[Dictionary] = []  # Ölpfützen und Nagelbänder
var tracers: Array[Dictionary] = []

static var _quad: PlaneMesh
static var _bolt_mats := {}


static func handles(id: String) -> bool:
	return id in ["rocket", "minigun", "laser", "mine", "oil", "spikes"]


func fire(shooter: Racer, id: String) -> void:
	match id:
		"rocket":
			var pod := WeaponModels.make("rocket_pod")
			pod.rotation.x = 0.07
			_attach(shooter, pod, POD_AT, 0.95)
			racks.append({"owner": shooter, "time": 1.0, "node": pod})
			for i in 3:
				rockets.append({"owner": shooter, "wait": 0.22 + 0.16 * i, "side": (i - 1) * 0.75, "node": null, "life": 3.5})
			Sfx.world("wheel", shooter.pos, -8.0)
		"minigun":
			var twin := _guns()
			for side in 2:
				_attach(shooter, twin[side], Vector3(-GUN_MOUNT if side == 0 else GUN_MOUNT, -0.12, 0.1), GUN_SIZE)
			var rattle := AudioStreamPlayer.new()
			rattle.name = "sound"
			if DisplayServer.get_name() != "headless" and Sfx.volume > 0.01:
				rattle.stream = Sfx.looped("minigun_loop")
				rattle.volume_db = -12.0 + linear_to_db(Sfx.volume)
				rattle.autoplay = true
			add_child(rattle)
			guns.append({"owner": shooter, "time": GUN_TIME, "next": 0.18, "shot": 0, "spin": 0.0, "node": twin[0], "twin": twin[1], "sound": rattle})
		"laser":
			var cannon := WeaponModels.make("laser_cannon")
			_attach(shooter, cannon, CANNON_AT, CANNON_SIZE)
			lasers.append({"owner": shooter, "time": 0.0, "node": _beam(), "cannon": cannon, "done": [], "sound": false})
			Sfx.world("charge", shooter.pos, -4.0)
		"mine":
			_drop_mine(shooter)
		"oil", "spikes":
			_drop_trap(shooter, id)


## Waffe aufs Autodach setzen und ausfahren lassen (ohne 3D-Auto bleibt sie bei uns).
func _attach(shooter: Racer, node: Node3D, at: Vector3, size: float) -> void:
	if shooter.visual:
		shooter.visual.mount(node, at)
	else:
		add_child(node)
		node.position = Vector3(shooter.pos.x, 1.0, shooter.pos.y)
	Fx.deploy(node, size)


## Ort eines Punkts am Auto in der Welt, auch wenn es gerade quer driftet.
func _on_car(car: Racer, local: Vector3) -> Vector3:
	var turn := car.yaw
	var roof := 1.0
	if car.visual:
		turn += car.visual.body_root.rotation.y
		roof = car.visual.roof()
	var right := Vector2(cos(turn), -sin(turn))
	var back := Vector2(sin(turn), cos(turn))
	var p := car.pos + right * local.x + back * local.z
	return Vector3(p.x, roof + local.y, p.y)


## Waffenteile einmal unsichtbar klein zeichnen (siehe Fx.warmup).
func warmup(cam: Camera3D) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var box := Node3D.new()
	box.position = Vector3(0, -0.6, -4.0)
	box.scale = Vector3.ONE * 0.02
	cam.add_child(box)
	for part: Node3D in _guns():
		box.add_child(part)
		part.get_node("muzzle").visible = true
		part.get_node("casings").emitting = true
	box.add_child(_oil_model())
	for kind: String in ["rocket_pod", "laser_cannon", "mine", "emp", "spikes"]:
		box.add_child(WeaponModels.make(kind))
	box.add_child(_rocket_model())
	var trail := Trail.new()
	trail.source = box
	box.add_child(trail)
	var beam := _beam()
	beam.reparent(box, false)
	beam.visible = true
	box.add_child(_bolt(Color("ffb020"), 0.3, 2.0))
	Sfx.looped("minigun_loop")
	cam.get_tree().create_timer(1.2).timeout.connect(box.queue_free)


func clear() -> void:
	for list: Array in [rockets, racks, guns, lasers, mines, traps, tracers]:
		for item: Dictionary in list:
			for key: String in ["node", "twin", "cannon", "sound"]:
				if is_instance_valid(item.get(key)):
					(item[key] as Node).queue_free()
		list.clear()


func step(dt: float) -> void:
	_follow(dt)
	# Frisch gesetzte Teile ohne Nachziehen vom Ursprung zeigen
	for list: Array in [racks, guns, lasers]:
		for item: Dictionary in list:
			if not item.get("placed", false):
				item.placed = true
				for key: String in ["node", "twin", "cannon"]:
					if is_instance_valid(item.get(key)):
						(item[key] as Node3D).reset_physics_interpolation()


func _follow(dt: float) -> void:
	for i in range(racks.size() - 1, -1, -1):
		var k := racks[i]
		var car: Racer = k.owner
		k.time -= dt
		if is_instance_valid(k.node) and car.visual == null:
			k.node.position = Vector3(car.pos.x, 1.0, car.pos.y)
			k.node.rotation.y = car.yaw
		if k.time <= 0.0:
			Fx.retract(k.node)
			racks.remove_at(i)
	_step_rockets(dt)
	_step_guns(dt)
	_step_tracers(dt)
	_step_lasers(dt)
	_step_mines(dt)
	_step_traps(dt)


## Nächster Gegner im Sichtkegel voraus (oder null).
func ahead(shooter: Racer, reach: float, cone: float, from := Vector2.INF, dir := Vector2.ZERO) -> Racer:
	var origin := shooter.pos if from == Vector2.INF else from
	var facing := shooter.forward_vec() if dir == Vector2.ZERO else dir
	var best: Racer = null
	var best_d := reach
	for r in racers:
		if r == shooter or r.eliminated or r.wreck_t > 0.0:
			continue
		var to := r.pos - origin
		var d := to.length()
		if d < best_d and absf(facing.angle_to(to)) < cone:
			best = r
			best_d = d
	return best


func _damage(attacker: Racer, victim: Racer, amount: float, at: Vector2, power: float, reason: String) -> void:
	if not authority:
		return
	if victim.shield_hp > 0:
		victim.shield_hp -= 1
		return
	var before := victim.hp
	victim.add_dent(at, power)
	var wrecked := victim.take_damage(amount)
	var dealt := before - victim.hp
	if dealt <= 0.0 or attacker == victim:
		return
	if mode == "arena":
		attacker.arena_score += int(dealt) + (75 if wrecked else 0)
	if wrecked:
		hit.emit(attacker, victim, "WRACK")
	elif not reason.is_empty():
		hit.emit(attacker, victim, reason)


## Explosion: Schaden, Stoß und Schleudern für alle in der Nähe.
func _explode(owner: Racer, p: Vector2, amount: float, reach: float, size: float, reason: String) -> Array[Racer]:
	var at := Vector3(p.x, 0.8, p.y)
	Fx.explosion(self, at, size)
	Sfx.world("boom_far" if p.distance_to(Sfx.listener) > 30.0 else "boom", p, 0.0)
	blast.emit(at, size)
	var caught: Array[Racer] = []
	for r in racers:
		var d := r.pos.distance_to(p)
		if r.eliminated or d > reach:
			continue
		caught.append(r)
		if r.visual and r.shield_hp == 0:
			r.visual.toss((1.0 - d / reach * 0.6) * size)
		if authority:
			var away := (r.pos - p).normalized() if d > 0.1 else -r.forward_vec()
			if r.shield_hp == 0:
				r.push += away * 9.0 * (1.0 - d / reach * 0.5)
				r.spin = (4.0 if randf() > 0.5 else -4.0) * (1.0 - d / reach * 0.5)
				r.stun_t = maxf(r.stun_t, 0.7)
			_damage(owner, r, amount * (1.0 - d / reach * 0.4), p, 15.0, reason)
	return caught


# --- Raketen -----------------------------------------------------------

## Leuchtstreifen entlang -Z/+Z (Leuchtspur, Flamme, Strahl); Breite und Länge über die Skalierung.
func _bolt(tint: Color, width: float, length: float, power := 2.6, flow := 0.0, core := 0.35, tail := 0.55) -> MeshInstance3D:
	if _quad == null:
		_quad = PlaneMesh.new()
		_quad.size = Vector2.ONE
	var key := [tint, power, flow, core, tail]
	if not _bolt_mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/bolt.gdshader")
		m.set_shader_parameter("tint", tint)
		m.set_shader_parameter("power", power)
		m.set_shader_parameter("flow", flow)
		m.set_shader_parameter("core", core)
		m.set_shader_parameter("tail", tail)
		_bolt_mats[key] = m
	var mi := MeshInstance3D.new()
	mi.mesh = _quad
	mi.material_override = _bolt_mats[key]
	mi.scale = Vector3(width, 1.0, length)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 2.0
	return mi


func _rocket_model() -> Node3D:
	var root := Node3D.new()
	var body := WeaponModels.make("rocket")
	body.scale = Vector3.ONE * 1.35
	root.add_child(body)
	var flame := _bolt(Color("ff7a18"), 0.55, 1.7, 3.2, 1.0, 0.55)
	flame.name = "flame"
	flame.position.z = 1.3
	root.add_child(flame)
	var glow := Fx.glow_sprite(Color("ffa040"), 1.5)
	glow.position.z = 0.62
	root.add_child(glow)
	var sparks := Fx.puffs("spark_01", 14, 0.28, 0.22, [Color(1.0, 0.85, 0.4, 1.0), Color(1.0, 0.35, 0.0, 0.0)], true)
	sparks.direction = Vector3(0, 0, 1)
	sparks.spread = 25.0
	sparks.initial_velocity_min = 2.0
	sparks.initial_velocity_max = 7.0
	sparks.position.z = 0.6
	root.add_child(sparks)
	var light := OmniLight3D.new()
	light.light_color = Color("ff8c2a")
	light.light_energy = 3.5
	light.omni_range = 8.0
	light.position.z = 0.8
	root.add_child(light)
	return root


func _step_rockets(dt: float) -> void:
	for i in range(rockets.size() - 1, -1, -1):
		var k := rockets[i]
		var owner: Racer = k.owner
		if k.node == null:
			k.wait -= dt
			if k.wait > 0.0:
				continue
			var from := _on_car(owner, POD_AT + Vector3(float(k.side) * 0.22, 0.42, -0.55))
			k.pos = Vector2(from.x, from.z)
			k.h = from.y
			k.age = 0.0
			k.dir = owner.forward_vec().rotated(float(k.side) * 0.09)
			k.node = _rocket_model()
			k.node.position = from
			k.node.rotation.y = atan2(-k.dir.x, -k.dir.y)
			add_child(k.node)
			k.node.reset_physics_interpolation()
			var trail := Trail.new()
			trail.source = k.node
			trail.back = Vector3(0, 0, 0.75)
			add_child(trail)
			# Rückstoßwolke an der Werferrückseite
			var rear := _on_car(owner, POD_AT + Vector3(float(k.side) * 0.22, 0.42, 0.6))
			Fx.burst(self, rear, Fx.puffs("smoke_04", 9, 0.55, 0.8, [Color(0.85, 0.82, 0.8, 0.75), Color(0.4, 0.4, 0.45, 0.0)]), 5.0)
			Fx.flash(self, from, Color("ff9a3c"), 6.0, 7.0, 0.18)
			Sfx.world("rocket", k.pos, -2.0)
		k.life -= dt
		k.age += dt
		# Sanfte Zielsuche nach vorn
		var target := ahead(owner, 45.0, 0.6, k.pos, k.dir)
		if target:
			var want: float = Vector2(k.dir).angle_to(target.pos - Vector2(k.pos))
			k.dir = Vector2(k.dir).rotated(clampf(want, -1.8 * dt, 1.8 * dt))
		# Zündet, sackt kurz ab und zieht dann davon
		var speed := lerpf(28.0, ROCKET_SPEED * 1.2, clampf(float(k.age) * 2.2, 0.0, 1.0))
		k.pos = Vector2(k.pos) + Vector2(k.dir) * speed * dt
		k.h = lerpf(float(k.h), 1.0, minf(1.0, dt * 6.0))
		var side := Vector2(-k.dir.y, k.dir.x)
		var weave := sin(float(k.age) * 17.0 + float(k.side) * 4.0) * 0.14 * minf(1.0, float(k.age) * 4.0)
		var shown := Vector2(k.pos) + side * weave
		k.node.position = Vector3(shown.x, k.h, shown.y)
		k.node.rotation.y = atan2(-k.dir.x, -k.dir.y)
		(k.node.get_node("flame") as Node3D).scale.z = randf_range(1.3, 2.1)
		var boom: bool = k.life <= 0.0
		for r in racers:
			if r != owner and not r.eliminated and r.pos.distance_to(k.pos) < 2.0:
				boom = true
		if boom:
			_explode(owner, k.pos, 24.0, 4.5, 0.9, "RAKETE")
			k.node.queue_free()
			rockets.remove_at(i)


# --- Minigun -----------------------------------------------------------

## Zwei Gatlings mit Mündungsfeuer und ausgeworfenen Hülsen.
func _guns() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for side: int in 2:
		var gun := WeaponModels.make("minigun")
		var muzzle := Sprite3D.new()
		muzzle.name = "muzzle"
		muzzle.texture = Fx.book("muzzle_flash_energy")
		muzzle.hframes = 8
		muzzle.vframes = 8
		muzzle.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		muzzle.shaded = false
		muzzle.pixel_size = 2.4 / 256.0
		muzzle.modulate = Color(1.8, 1.35, 0.9)
		muzzle.position = Vector3(0, 0.34, -1.25)
		muzzle.visible = false
		gun.add_child(muzzle)
		var jet := _bolt(Color("ffb020"), 0.34, 0.9, 3.4, 0.6, 0.6)
		jet.name = "jet"
		jet.position = Vector3(0, 0.34, -1.5)
		jet.visible = false
		gun.add_child(jet)
		gun.add_child(_casings(-1.0 if side == 0 else 1.0))
		out.append(gun)
	var light := OmniLight3D.new()
	light.name = "light"
	light.light_color = Color("ffb347")
	light.omni_range = 8.0
	light.light_energy = 0.0
	light.position = Vector3(0, 0.6, -1.4)
	out[0].add_child(light)
	return out


func _casings(side: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "casings"
	p.emitting = false
	p.amount = 6
	p.lifetime = 0.6
	p.local_coords = false
	var case_mesh := CylinderMesh.new()
	case_mesh.top_radius = 0.022
	case_mesh.bottom_radius = 0.022
	case_mesh.height = 0.11
	case_mesh.radial_segments = 6
	case_mesh.material = WeaponModels.material("brass")
	p.mesh = case_mesh
	p.position = Vector3(side * 0.3, 0.42, 0.15)
	p.direction = Vector3(side, 1.1, 0.4)
	p.spread = 18.0
	p.initial_velocity_min = 2.5
	p.initial_velocity_max = 4.5
	p.gravity = Vector3(0, -16, 0)
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.angular_velocity_min = -500.0
	p.angular_velocity_max = 500.0
	p.particle_flag_rotate_y = true
	return p


func _tracer(from: Vector3, to: Vector3, victim: bool) -> void:
	var dir := to - from
	var length := dir.length()
	if length < 0.5:
		return
	var node := Node3D.new()
	var bolt := _bolt(Color("ffa51e"), TRACER_WIDTH, 6.0, 4.5, 0.0, 0.6, 0.2)
	bolt.name = "bolt"
	node.add_child(bolt)
	# Runder Leuchtkopf: auch genau von hinten gut zu sehen
	var head := Fx.glow_sprite(Color("ffb436"), 0.85)
	head.name = "head"
	node.add_child(head)
	add_child(node)
	tracers.append({"node": node, "from": from, "dir": dir / length, "gone": 1.0, "end": length, "victim": victim})
	_place_tracer(tracers[-1])
	node.reset_physics_interpolation()
	bolt.reset_physics_interpolation()


func _place_tracer(t: Dictionary) -> void:
	var node: Node3D = t.node
	var head := minf(float(t.gone), float(t.end))
	var tail := maxf(0.0, float(t.gone) - TRACER_LENGTH)
	var dir: Vector3 = t.dir
	var mid: Vector3 = Vector3(t.from) + dir * ((head + tail) * 0.5)
	node.transform = Transform3D(Basis.looking_at(dir, Vector3.UP), mid)
	(node.get_node("bolt") as Node3D).scale = Vector3(TRACER_WIDTH, 1.0, maxf(0.2, head - tail))
	var tip: Node3D = node.get_node("head")
	tip.position.z = -(head - tail) * 0.5
	tip.visible = float(t.gone) < float(t.end)


func _step_tracers(dt: float) -> void:
	for i in range(tracers.size() - 1, -1, -1):
		var t := tracers[i]
		var before := float(t.gone)
		t.gone = before + TRACER_SPEED * dt
		# Einschlag, sobald die Spitze ankommt
		if before < float(t.end) and float(t.gone) >= float(t.end):
			var at: Vector3 = Vector3(t.from) + Vector3(t.dir) * float(t.end)
			var spark := Fx.puffs("spark_01", 8 if t.victim else 4, 0.22, 0.55, [Color(1.0, 0.92, 0.6, 1.0), Color(1.0, 0.4, 0.0, 0.0)], true)
			Fx.burst(self, at, spark, 9.0 if t.victim else 5.0)
			if t.victim:
				Fx.flash(self, at, Color("ffc060"), 3.0, 4.0, 0.12)
			else:
				Fx.burst(self, at, Fx.puffs("smoke_04", 3, 0.5, 0.7, [Color(0.6, 0.6, 0.65, 0.5), Color(0.3, 0.3, 0.35, 0.0)]), 2.0)
		if float(t.gone) - TRACER_LENGTH >= float(t.end):
			t.node.queue_free()
			tracers.remove_at(i)
		else:
			_place_tracer(t)


func _step_guns(dt: float) -> void:
	for i in range(guns.size() - 1, -1, -1):
		var g := guns[i]
		var owner: Racer = g.owner
		var twin: Array[Node3D] = [g.node, g.twin]
		if not is_instance_valid(twin[0]) or not is_instance_valid(twin[1]):
			guns.remove_at(i)
			continue
		g.time -= dt
		g.spin = minf(1.0, float(g.spin) + dt / 0.25)  # Läufe laufen erst an
		var far := owner.pos.distance_to(Sfx.listener) if Sfx.listener != Vector2.INF else 0.0
		(g.sound as AudioStreamPlayer).volume_db = -80.0 if far > 60.0 else -12.0 - far * 0.3 + linear_to_db(maxf(0.01, Sfx.volume))
		var fwd := owner.forward_vec()
		var light: OmniLight3D = twin[0].get_node("light")
		light.light_energy = maxf(0.0, light.light_energy - dt * 90.0)
		for side in 2:
			if owner.visual == null:
				twin[side].position = Vector3(owner.pos.x, 1.0, owner.pos.y)
				twin[side].rotation.y = owner.yaw
			(twin[side].get_node("drum") as Node3D).rotation.z += dt * 38.0 * float(g.spin)
			twin[side].get_node("muzzle").visible = false
			twin[side].get_node("jet").visible = false
		g.next -= dt
		var firing: bool = g.next <= 0.0 and owner.wreck_t <= 0.0
		for side in 2:
			(twin[side].get_node("casings") as CPUParticles3D).emitting = float(g.spin) >= 0.7 and owner.wreck_t <= 0.0
		if firing:
			g.next += GUN_RATE
			g.shot += 1
			var side := int(g.shot) % 2
			var muzzle: Sprite3D = twin[side].get_node("muzzle")
			muzzle.visible = true
			muzzle.frame = randi_range(6, 26)
			muzzle.scale = Vector3.ONE * randf_range(0.7, 1.3)
			var jet: Node3D = twin[side].get_node("jet")
			jet.visible = true
			jet.scale.z = randf_range(0.6, 1.4)
			light.light_energy = 6.0
			var from := _on_car(owner, Vector3(-GUN_MOUNT if side == 0 else GUN_MOUNT, 0.15, 0.1 - 1.1 * GUN_SIZE))
			var dir := fwd.rotated(randf_range(-0.035, 0.035))
			var victim := ahead(owner, GUN_RANGE, 0.14)
			if victim:
				dir = (victim.pos - owner.pos).normalized().rotated(randf_range(-0.03, 0.03))
			var reach := owner.pos.distance_to(victim.pos) - 1.0 if victim else GUN_RANGE * randf_range(0.55, 1.0)
			var end := Vector3(from.x + dir.x * reach, 0.75 if victim else 0.08, from.z + dir.y * reach)
			_tracer(from, end, victim != null)
			blast.emit(from, 0.1)
			if victim:
				_damage(owner, victim, 2.6, victim.pos - dir * 1.6, 6.0 if randf() < 0.15 else 0.0, "")
				if authority and victim.shield_hp == 0:
					victim.apply_jammer(0.3)  # unter Beschuss wird man langsamer
		if g.time <= 0.0:
			for node in twin:
				(node.get_node("casings") as CPUParticles3D).emitting = false
				Fx.retract(node, 0.35)
			(g.sound as Node).queue_free()
			guns.remove_at(i)


# --- Laser -------------------------------------------------------------

func _beam() -> Node3D:
	var root := Node3D.new()
	for layer: Array in [["core", Color("ff7aa8"), 0.9, 4.5, 0.85], ["glow", Color("ff1f6a"), 2.4, 2.4, 0.1], ["halo", Color(1.0, 0.1, 0.42, 0.4), 4.6, 1.4, 0.0]]:
		var mi := _bolt(layer[1], layer[2], 1.0, layer[3], 1.0, layer[4], 0.04)
		mi.name = layer[0]
		mi.set_meta("width", layer[2])
		root.add_child(mi)
	var flare := Fx.glow_sprite(Color("ff5a92"), 1.0)
	flare.name = "flare"
	root.add_child(flare)
	# Funken, die beim Aufladen in die Mündung gesogen werden
	var charge := Fx.puffs("spark_01", 24, 0.28, 0.2, [Color(1.0, 0.3, 0.6, 0.0), Color(1.0, 0.7, 0.85, 1.0)], true)
	charge.name = "charge"
	charge.local_coords = true
	charge.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	charge.emission_sphere_radius = 1.1
	charge.radial_accel_min = -28.0
	charge.radial_accel_max = -22.0
	charge.spread = 0.0
	root.add_child(charge)
	var light := OmniLight3D.new()
	light.name = "light"
	light.light_color = Color("ff1f5a")
	light.omni_range = 12.0
	root.add_child(light)
	add_child(root)
	return root


func _step_lasers(dt: float) -> void:
	for i in range(lasers.size() - 1, -1, -1):
		var z := lasers[i]
		var owner: Racer = z.owner
		var node: Node3D = z.node
		z.time += dt
		var fwd := owner.forward_vec()
		var nose := owner.pos + fwd * 2.1
		var muzzle := _on_car(owner, CANNON_AT + Vector3(0, 0.34, -0.83) * CANNON_SIZE)
		node.position = muzzle
		if owner.visual == null and is_instance_valid(z.cannon):
			z.cannon.position = Vector3(owner.pos.x, 1.0, owner.pos.y)
		var firing: bool = z.time >= LASER_CHARGE
		var end := Vector3(muzzle.x + fwd.x * LASER_RANGE, 0.9, muzzle.z + fwd.y * LASER_RANGE)
		var line := end - muzzle
		var flicker := 1.0 + 0.16 * sin(z.time * 90.0)
		# Strahl schießt heraus und wird am Ende dünn
		var reach := clampf((z.time - LASER_CHARGE) / 0.07, 0.0, 1.0)
		var thin := clampf((LASER_CHARGE + LASER_TIME - z.time) / 0.18, 0.0, 1.0)
		var turn := Basis.looking_at(line.normalized(), Vector3.UP)
		for part in ["core", "glow", "halo"]:
			var mi: MeshInstance3D = node.get_node(part)
			mi.visible = firing
			var length := maxf(0.1, line.length() * reach)
			mi.transform = Transform3D(turn * Basis.from_scale(Vector3(float(mi.get_meta("width")) * flicker * thin, 1.0, length)), line.normalized() * length * 0.5)
		var charge: float = clampf(z.time / LASER_CHARGE, 0.0, 1.0)
		(node.get_node("flare") as Node3D).scale = Vector3.ONE * maxf(0.05, charge * flicker * (2.6 if firing else 1.6) * thin)
		(node.get_node("charge") as CPUParticles3D).emitting = not firing
		node.get_node("light").light_energy = 7.0 * charge * flicker * thin
		if firing:
			if not z.sound:
				z.sound = true
				Sfx.world("laser", owner.pos, -1.0)
				blast.emit(muzzle, 0.55)
			for r in racers:
				if r == owner or r.eliminated or r in z.done:
					continue
				var to := r.pos - nose
				var along := to.dot(fwd)
				if along > -1.0 and along < LASER_RANGE and absf(to.dot(owner.right_vec())) < 1.9:
					z.done.append(r)
					Fx.explosion(self, Vector3(r.pos.x, 0.9, r.pos.y), 0.5)
					Fx.sheet(self, Vector3(r.pos.x, 1.3, r.pos.y), "electric_arc", 5.0, 1.0, true)
					if r.visual and r.shield_hp == 0:
						r.visual.toss(0.6)
					if authority and r.shield_hp == 0:
						r.apply_emp(0.9)
						r.spin = 3.5 if to.dot(owner.right_vec()) > 0.0 else -3.5
						r.stun_t = maxf(r.stun_t, 0.6)
					_damage(owner, r, 38.0, r.pos - fwd * 1.6, 13.0, "LASER")
		if z.time >= LASER_CHARGE + LASER_TIME or owner.wreck_t > 0.0:
			node.queue_free()
			Fx.retract(z.cannon)
			lasers.remove_at(i)


# --- Öl und Nagelband ----------------------------------------------------

func _oil_model() -> Node3D:
	var mi := MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE * (OIL_REACH * 2.3)
	mi.mesh = quad
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/oil.gdshader")
	mi.material_override = m
	mi.position.y = 0.035
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_instance_shader_parameter("seed", randf() * 40.0)
	return mi


func _drop_trap(owner: Racer, kind: String) -> void:
	var dir := owner.forward_vec()
	var p := owner.pos - dir * 4.2
	var root := Node3D.new()
	var body: Node3D = _oil_model() if kind == "oil" else WeaponModels.make("spikes")
	body.name = "body"
	root.add_child(body)
	root.position = Vector3(p.x, 0.0, p.y)
	root.rotation.y = atan2(-dir.x, -dir.y)
	add_child(root)
	root.reset_physics_interpolation()
	traps.append({"kind": kind, "owner": owner, "pos": p, "dir": dir, "age": 0.0, "node": root, "seen": {}})
	Sfx.world("mine", p, -6.0)


func _in_trap(t: Dictionary, at: Vector2) -> bool:
	var off := at - Vector2(t.pos)
	if t.kind == "oil":
		return off.length() < OIL_REACH
	var dir: Vector2 = t.dir
	return absf(off.dot(Vector2(-dir.y, dir.x))) < SPIKE_HALF.x and absf(off.dot(dir)) < SPIKE_HALF.y


func _step_traps(dt: float) -> void:
	for i in range(traps.size() - 1, -1, -1):
		var t := traps[i]
		t.age += dt
		var body: Node3D = t.node.get_node("body")
		var grown := clampf(float(t.age) / (0.55 if t.kind == "oil" else 0.22), 0.0, 1.0)
		var gone := clampf((TRAP_LIFE - float(t.age)) / 1.5, 0.0, 1.0)
		if t.kind == "oil":
			body.scale = Vector3.ONE * lerpf(0.3, 1.0, sqrt(grown))
			(body as MeshInstance3D).set_instance_shader_parameter("fade", gone)
		else:
			body.scale = Vector3(lerpf(0.12, 1.0, grown), maxf(0.05, gone), 1.0)
		if t.age > 0.25:
			for r in racers:
				_touch_trap(t, r)
		if t.age >= TRAP_LIFE:
			t.node.queue_free()
			traps.remove_at(i)


func _touch_trap(t: Dictionary, r: Racer) -> void:
	var owner: Racer = t.owner
	if r.eliminated or r.wreck_t > 0.0 or r.safe_t > 0.0 or (r == owner and t.age < 2.0):
		return
	if not _in_trap(t, r.pos):
		return
	# Jedes Nagelband sticht einmal je Auto, Öl wirkt nach einer Pause wieder.
	var seen: Dictionary = t.seen
	if seen.has(r.rid) and (t.kind == "spikes" or float(t.age) - float(seen[r.rid]) < 2.5):
		return
	seen[r.rid] = t.age
	var at := Vector3(r.pos.x, 0.25, r.pos.y)
	if t.kind == "oil":
		Fx.burst(self, at, Fx.puffs("circle_05", 10, 0.5, 0.45, [Color(0.02, 0.015, 0.01, 0.95), Color(0.02, 0.015, 0.01, 0.0)]), 6.0, 70.0)
		Sfx.world("oil", r.pos, -2.0)
		if authority and r.apply_oil(5.5 if randf() > 0.5 else -5.5) and r != owner:
			if mode == "arena":
				owner.arena_score += 20
			hit.emit(owner, r, "ÖL")
	else:
		Fx.burst(self, at, Fx.puffs("spark_01", 18, 0.35, 0.4, [Color(1.0, 0.9, 0.6, 1.0), Color(1.0, 0.4, 0.0, 0.0)], true), 10.0, 80.0)
		Sfx.world("spikes", r.pos, -1.0)
		if authority and r.apply_spikes():
			_damage(owner, r, 14.0, r.pos, 0.0, "SPIKES")


# --- Minen -------------------------------------------------------------

func _drop_mine(owner: Racer) -> void:
	var p := owner.pos - owner.forward_vec() * 3.6
	var root := Node3D.new()
	var body := WeaponModels.make("mine")
	body.name = "body"
	body.scale = Vector3.ONE * 1.5
	root.add_child(body)
	var light := OmniLight3D.new()
	light.name = "light"
	light.light_color = Color("ff2a2a")
	light.omni_range = 6.0
	light.position.y = 0.7
	root.add_child(light)
	add_child(root)
	# Fällt im Bogen aus dem Heck
	var from := owner.pos - owner.forward_vec() * 1.8
	root.position = Vector3(from.x, 0.7, from.y)
	mines.append({"owner": owner, "pos": p, "from": from, "age": 0.0, "node": root})
	root.reset_physics_interpolation()
	Sfx.world("mine", p, -4.0)


func _step_mines(dt: float) -> void:
	for i in range(mines.size() - 1, -1, -1):
		var m := mines[i]
		m.age += dt
		var fall := clampf(float(m.age) / 0.3, 0.0, 1.0)
		var at := Vector2(m.from).lerp(m.pos, fall)
		m.node.position = Vector3(at.x, lerpf(0.7, 0.02, fall) + sin(fall * PI) * 0.5, at.y)
		m.node.rotation.y = fall * TAU
		var on: bool = fmod(m.age, 0.5) < 0.22
		m.node.get_node("body/lamp").visible = on
		m.node.get_node("light").light_energy = 3.5 if on else 0.0
		var boom: bool = m.age > MINE_LIFE
		if m.age > 0.6:
			for r in racers:
				if not r.eliminated and r.wreck_t <= 0.0 and r.pos.distance_to(m.pos) < 2.6:
					boom = true
		if boom:
			for r in _explode(m.owner, m.pos, 36.0, 4.5, 1.2, "MINE"):
				if authority and r.shield_hp == 0:
					r.apply_glitch(0.7)
			m.node.queue_free()
			mines.remove_at(i)
