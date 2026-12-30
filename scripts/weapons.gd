class_name Weapons
extends Node3D
## Raketen, Minigun, Laser und Minen. Jedes Gerät simuliert sie mit;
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

var racers: Array[Racer] = []
var authority := true
var mode := "circuit"

var rockets: Array[Dictionary] = []
var racks: Array[Dictionary] = []
var guns: Array[Dictionary] = []
var lasers: Array[Dictionary] = []
var mines: Array[Dictionary] = []


static func handles(id: String) -> bool:
	return id in ["rocket", "minigun", "laser", "mine"]


func fire(shooter: Racer, id: String) -> void:
	match id:
		"rocket":
			var rack := Fx.prop("rocket_pod", 0.85)
			add_child(rack)
			racks.append({"owner": shooter, "time": 0.9, "node": rack})
			for i in 3:
				rockets.append({"owner": shooter, "wait": 0.16 * i, "side": (i - 1) * 0.75, "node": null, "life": 3.5})
		"minigun":
			var barrel := _barrel()
			add_child(barrel)
			var rattle := AudioStreamPlayer.new()
			rattle.name = "sound"
			if DisplayServer.get_name() != "headless" and Sfx.volume > 0.01:
				rattle.stream = Sfx.looped("minigun_loop")
				rattle.volume_db = -12.0 + linear_to_db(Sfx.volume)
				rattle.autoplay = true
			barrel.add_child(rattle)
			guns.append({"owner": shooter, "time": GUN_TIME, "next": 0.0, "shot": 0, "node": barrel})
		"laser":
			lasers.append({"owner": shooter, "time": 0.0, "node": _beam(), "done": [], "sound": false})
			Sfx.world("charge", shooter.pos, -4.0)
		"mine":
			_drop_mine(shooter)


## Waffenteile einmal unsichtbar klein zeichnen (siehe Fx.warmup).
func warmup(cam: Camera3D) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var box := Node3D.new()
	box.position = Vector3(0, -0.6, -4.0)
	box.scale = Vector3.ONE * 0.02
	cam.add_child(box)
	for part: Node3D in [_barrel(), _rocket_model()]:
		box.add_child(part)
	for muzzle: Sprite3D in box.find_children("muzzle", "Sprite3D", true, false):
		muzzle.visible = true
	var beam := _beam()
	beam.reparent(box, false)
	Sfx.looped("minigun_loop")
	cam.get_tree().create_timer(1.2).timeout.connect(box.queue_free)


func clear() -> void:
	for list: Array in [rockets, racks, guns, lasers, mines]:
		for item: Dictionary in list:
			if is_instance_valid(item.node):
				item.node.queue_free()
		list.clear()


func step(dt: float) -> void:
	_follow(dt)
	# Frisch gesetzte Teile ohne Nachziehen vom Ursprung zeigen
	for list: Array in [racks, guns, lasers]:
		for item: Dictionary in list:
			if not item.get("placed", false):
				item.placed = true
				item.node.reset_physics_interpolation()


func _follow(dt: float) -> void:
	for i in range(racks.size() - 1, -1, -1):
		var k := racks[i]
		var car: Racer = k.owner
		k.time -= dt
		k.node.position = Vector3(car.pos.x, 1.25, car.pos.y)
		k.node.rotation.y = car.yaw
		if k.time <= 0.0:
			k.node.queue_free()
			racks.remove_at(i)
	_step_rockets(dt)
	_step_guns(dt)
	_step_lasers(dt)
	_step_mines(dt)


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
		if authority:
			var away := (r.pos - p).normalized() if d > 0.1 else -r.forward_vec()
			if r.shield_hp == 0:
				r.push += away * 9.0 * (1.0 - d / reach * 0.5)
				r.spin = (4.0 if randf() > 0.5 else -4.0) * (1.0 - d / reach * 0.5)
				r.stun_t = maxf(r.stun_t, 0.7)
			_damage(owner, r, amount * (1.0 - d / reach * 0.4), p, 15.0, reason)
	return caught


# --- Raketen -----------------------------------------------------------

func _rocket_model() -> Node3D:
	var root := Node3D.new()
	var body := Fx.prop("rocket", 1.3)
	body.position.y = -0.2
	root.add_child(body)
	var flame := Fx.puffs("flame_03", 16, 0.16, 0.7, [Color(1.0, 0.9, 0.6, 1.0), Color(1.0, 0.4, 0.05, 0.0)], true)
	flame.position.z = 0.5
	root.add_child(flame)
	var smoke := Fx.puffs("smoke_04", 48, 0.9, 0.9, [Color(0.75, 0.75, 0.8, 0.7), Color(0.4, 0.4, 0.45, 0.0)])
	smoke.position.z = 0.6
	smoke.gravity = Vector3(0, 0.8, 0)
	root.add_child(smoke)
	var light := OmniLight3D.new()
	light.light_color = Color("ff8c2a")
	light.light_energy = 3.0
	light.omni_range = 7.0
	light.position.z = 0.6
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
			k.pos = owner.pos + owner.forward_vec() * 2.4 + owner.right_vec() * float(k.side)
			k.dir = owner.forward_vec().rotated(float(k.side) * 0.07)
			k.node = _rocket_model()
			k.node.position = Vector3(k.pos.x, 1.0, k.pos.y)
			add_child(k.node)
			Sfx.world("rocket", k.pos, -2.0)
		k.life -= dt
		# Sanfte Zielsuche nach vorn
		var target := ahead(owner, 45.0, 0.6, k.pos, k.dir)
		if target:
			var want: float = Vector2(k.dir).angle_to(target.pos - Vector2(k.pos))
			k.dir = Vector2(k.dir).rotated(clampf(want, -1.8 * dt, 1.8 * dt))
		k.pos = Vector2(k.pos) + Vector2(k.dir) * ROCKET_SPEED * dt
		k.node.position = Vector3(k.pos.x, 1.0, k.pos.y)
		k.node.rotation.y = atan2(-k.dir.x, -k.dir.y)
		var boom: bool = k.life <= 0.0
		for r in racers:
			if r != owner and not r.eliminated and r.pos.distance_to(k.pos) < 2.0:
				boom = true
		if boom:
			_explode(owner, k.pos, 24.0, 4.5, 0.9, "RAKETE")
			k.node.queue_free()
			rockets.remove_at(i)


# --- Minigun -----------------------------------------------------------

## Zwei Läufe an den Flanken, damit man Waffe und Leuchtspur von hinten sieht.
func _barrel() -> Node3D:
	var root := Node3D.new()
	for side: int in 2:
		var gun := Node3D.new()
		gun.name = "gun%d" % side
		gun.position = Vector3(-0.98 if side == 0 else 0.98, 0.0, 0.0)
		root.add_child(gun)
		var model := Fx.prop("minigun", 0.85)
		model.position.y = -0.45
		gun.add_child(model)
		# Das Laufbündel dreht sich um seine eigene Achse, nicht um den Modellboden.
		var barrels: MeshInstance3D = model.find_child("barrels", true, false)
		var drum := Node3D.new()
		drum.name = "drum"
		drum.position = barrels.get_aabb().get_center()
		model.add_child(drum)
		barrels.owner = null
		barrels.reparent(drum, false)
		barrels.position = -drum.position
		var muzzle := Sprite3D.new()
		muzzle.name = "muzzle"
		muzzle.texture = Fx.book("muzzle_flash_energy")
		muzzle.hframes = 8
		muzzle.vframes = 8
		muzzle.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		muzzle.shaded = false
		muzzle.pixel_size = 2.2 / 256.0
		muzzle.modulate = Color(1.6, 1.3, 1.0)
		muzzle.position.z = -0.85
		muzzle.visible = false
		gun.add_child(muzzle)
	return root


func _tracer(from: Vector3, to: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.13, 0.13, minf(7.0, from.distance_to(to)))
	mi.mesh = box
	mi.material_override = Fx.glow_mat(Color("ffd23f"))
	add_child(mi)
	mi.look_at_from_position(from.lerp(to, 0.15), to, Vector3.UP)
	mi.reset_physics_interpolation()
	var t := mi.create_tween()
	t.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	t.tween_property(mi, "position", from.lerp(to, 0.92), 0.11)
	t.tween_callback(mi.queue_free)


func _step_guns(dt: float) -> void:
	for i in range(guns.size() - 1, -1, -1):
		var g := guns[i]
		var owner: Racer = g.owner
		var node: Node3D = g.node
		g.time -= dt
		var far := owner.pos.distance_to(Sfx.listener) if Sfx.listener != Vector2.INF else 0.0
		node.get_node("sound").volume_db = -80.0 if far > 60.0 else -12.0 - far * 0.3 + linear_to_db(maxf(0.01, Sfx.volume))
		var fwd := owner.forward_vec()
		node.position = Vector3(owner.pos.x, 0.95, owner.pos.y)
		node.rotation.y = owner.yaw
		for side in 2:
			node.get_node("gun%d" % side).find_child("drum", true, false).rotation.z += dt * 40.0
			node.get_node("gun%d/muzzle" % side).visible = false
		g.next -= dt
		if g.next <= 0.0 and owner.wreck_t <= 0.0:
			g.next += GUN_RATE
			g.shot += 1
			var side := int(g.shot) % 2
			var muzzle: Sprite3D = node.get_node("gun%d/muzzle" % side)
			muzzle.visible = true
			muzzle.frame = randi_range(6, 26)
			muzzle.scale = Vector3.ONE * randf_range(0.7, 1.3)
			var tip := owner.pos + fwd * 1.3 + owner.right_vec() * (-1.05 if side == 0 else 1.05)
			var from := Vector3(tip.x, 0.95, tip.y)
			var dir := fwd.rotated(randf_range(-0.035, 0.035))
			var victim := ahead(owner, GUN_RANGE, 0.14)
			if victim:
				dir = (victim.pos - owner.pos).normalized().rotated(randf_range(-0.03, 0.03))
			var reach := owner.pos.distance_to(victim.pos) if victim else GUN_RANGE
			var end := Vector3(owner.pos.x + dir.x * reach, 0.8, owner.pos.y + dir.y * reach)
			_tracer(from, end)
			if victim:
				Fx.burst(self, end, Fx.puffs("spark_01", 7, 0.25, 0.6, [Color(1.0, 0.9, 0.5, 1.0), Color(1.0, 0.4, 0.0, 0.0)], true), 8.0)
				_damage(owner, victim, 2.6, victim.pos - dir * 1.6, 6.0 if randf() < 0.15 else 0.0, "")
				if authority and victim.shield_hp == 0:
					victim.apply_jammer(0.3)  # unter Beschuss wird man langsamer
		if g.time <= 0.0:
			node.queue_free()
			guns.remove_at(i)


# --- Laser -------------------------------------------------------------

func _beam() -> Node3D:
	var root := Node3D.new()
	for layer: Array in [["core", 0.17, Color(1.0, 0.92, 0.95), 1.0], ["glow", 0.55, Color("ff1f5a"), 0.55], ["halo", 1.15, Color("ff1f5a"), 0.18]]:
		var mi := MeshInstance3D.new()
		mi.name = layer[0]
		var c := CylinderMesh.new()
		c.top_radius = layer[1]
		c.bottom_radius = layer[1]
		c.height = 1.0
		c.cap_top = false
		c.cap_bottom = false
		mi.mesh = c
		mi.material_override = Fx.glow_mat(layer[2], layer[3])
		mi.rotation.x = -PI * 0.5
		root.add_child(mi)
	var cannon := Fx.prop("laser_cannon", 0.8)
	cannon.position = Vector3(0, -0.28, 0.6)
	root.add_child(cannon)
	var flare := MeshInstance3D.new()
	flare.name = "flare"
	var quad := QuadMesh.new()
	quad.size = Vector2(2.6, 2.6)
	flare.mesh = quad
	var fm := Fx.glow_mat(Color("ff5a86"))
	fm.albedo_texture = Fx.tex("flare_01")
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	flare.material_override = fm
	root.add_child(flare)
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
		node.position = Vector3(nose.x, 1.2, nose.y)
		node.rotation.y = owner.yaw
		var firing: bool = z.time >= LASER_CHARGE
		var length := LASER_RANGE if firing else 0.01
		var flicker := 1.0 + 0.18 * sin(z.time * 90.0)
		for part in ["core", "glow", "halo"]:
			var mi: MeshInstance3D = node.get_node(part)
			mi.visible = firing
			mi.scale = Vector3(flicker, length, flicker)  # Zylinderachse liegt nach vorn
			mi.position.z = -length * 0.5
		var charge: float = clampf(z.time / LASER_CHARGE, 0.0, 1.0)
		node.get_node("flare").scale = Vector3.ONE * (charge * flicker)
		node.get_node("light").light_energy = 7.0 * charge * flicker
		if firing:
			if not z.sound:
				z.sound = true
				Sfx.world("laser", owner.pos, -1.0)
				blast.emit(node.position, 0.4)
			for r in racers:
				if r == owner or r.eliminated or r in z.done:
					continue
				var to := r.pos - nose
				var along := to.dot(fwd)
				if along > -1.0 and along < LASER_RANGE and absf(to.dot(owner.right_vec())) < 1.9:
					z.done.append(r)
					Fx.explosion(self, Vector3(r.pos.x, 0.9, r.pos.y), 0.5)
					Fx.sheet(self, Vector3(r.pos.x, 1.3, r.pos.y), "electric_arc", 5.0, 1.0, true)
					if authority and r.shield_hp == 0:
						r.apply_emp(0.9)
						r.spin = 3.5 if to.dot(owner.right_vec()) > 0.0 else -3.5
						r.stun_t = maxf(r.stun_t, 0.6)
					_damage(owner, r, 38.0, r.pos - fwd * 1.6, 13.0, "LASER")
		if z.time >= LASER_CHARGE + LASER_TIME or owner.wreck_t > 0.0:
			node.queue_free()
			lasers.remove_at(i)


# --- Minen -------------------------------------------------------------

func _drop_mine(owner: Racer) -> void:
	var p := owner.pos - owner.forward_vec() * 3.6
	var root := Node3D.new()
	root.position = Vector3(p.x, 0.22, p.y)
	root.position.y = 0.02
	var body := Fx.prop("mine", 1.6)
	body.name = "body"
	root.add_child(body)
	(body.find_child("lamp", true, false) as MeshInstance3D).material_override = Fx.glow_mat(Color("ff2a2a"))
	var light := OmniLight3D.new()
	light.name = "light"
	light.light_color = Color("ff2a2a")
	light.omni_range = 6.0
	light.position.y = 0.5
	root.add_child(light)
	add_child(root)
	mines.append({"owner": owner, "pos": p, "age": 0.0, "node": root})
	Sfx.world("mine", p, -4.0)


func _step_mines(dt: float) -> void:
	for i in range(mines.size() - 1, -1, -1):
		var m := mines[i]
		m.age += dt
		var on: bool = fmod(m.age, 0.5) < 0.22
		m.node.get_node("body").find_child("lamp", true, false).visible = on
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
