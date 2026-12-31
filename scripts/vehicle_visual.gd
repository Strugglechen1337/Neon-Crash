class_name VehicleVisual
extends Node3D
## Realistische 3D-Fahrzeugdarstellung: PBR-Klarlack, echte SpotLight3D-Scheinwerfer,
## Rücklichter, realistischer Unterboden-Lichtschein, Fresnel-Firewall-Schild & schmale Reifen-Driftspuren.

# Die Fahrzeug-IDs bleiben für Spielstände und Netzwerk gleich; die Modelle
# liegen als car_<id>.glb vor und werden von VehicleRig aufbereitet.
const MODEL_PATH := "res://assets/models/vehicles/car_%s.glb"
const STEER_ANGLE := 0.45
var vehicle_id := "kusanagi"
var arcade_car := false
var body_root: Node3D
var _drift_side := 0.0
var _toss := 1.0
var _toss_power := 0.0
var _toss_tilt := Vector2.ZERO
var _hop := 1.0
var _air := 0.0  # Flughöhe nach einem Treffer
var wheel_spins: Array[Node3D] = []
var wheel_steers: Array[Node3D] = []
var wheel_radii: Array[float] = []
var half_width := 0.78
var shield_mesh: MeshInstance3D
var emp_mesh: MeshInstance3D
var flames: Array[Flame] = []
var fire_trail: FireTrail
var _burn := 0.0  # aktuelle Flammenlänge
var _was_boosting := false
var _rear_wheels: Array[Vector3] = []
var _arches: Array[Vector4] = []  # Radmitte und Radius; dort gibt das Blech kaum nach
var underglow_light: OmniLight3D
var headlight_spot: SpotLight3D


static func create(vehicle_idx: int, with_trail := true) -> VehicleVisual:
	var v := VehicleVisual.new()
	var cfg := Data.vehicle(vehicle_idx)
	v.vehicle_id = str(cfg.id)
	v._build(cfg, with_trail)
	return v


static func _mat(col: Color, rough := 0.35, metal := 0.45, emit := Color.BLACK, emit_e := 0.0, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.roughness = rough
	m.metallic = metal
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = emit_e
	if alpha < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _enhance_car_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if mi.mesh:
			for s in mi.mesh.get_surface_count():
				var orig := mi.get_active_material(s)
				if orig is StandardMaterial3D:
					var dup: StandardMaterial3D = orig.duplicate()
					# Preserve the artist's PBR textures and material values. A blanket
					# metallic clearcoat also makes rubber, glass and lamps look like paint.
					dup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
					mi.set_surface_override_material(s, dup)
	for ch in node.get_children():
		_enhance_car_materials(ch)


func _add_rig(rig: Dictionary) -> void:
	half_width = (rig.size as Vector3).x * 0.5
	var body := MeshInstance3D.new()
	body.mesh = rig.body
	body_root.add_child(body)
	_body = body
	_pristine = rig.body
	for wheel: Dictionary in rig.wheels:
		# Die Räder hängen am Fahrzeug, nicht am kippenden Aufbau.
		var steer := Node3D.new()
		steer.position = wheel.center
		add_child(steer)
		var spin := Node3D.new()
		steer.add_child(spin)
		var mi := MeshInstance3D.new()
		mi.mesh = wheel.mesh
		spin.add_child(mi)
		wheel_spins.append(spin)
		wheel_radii.append(wheel.radius)
		_arches.append(Vector4(wheel.center.x, wheel.center.y, wheel.center.z, wheel.radius))
		if not wheel.front:
			_rear_wheels.append(Vector3(wheel.center.x, 0.0, wheel.center.z + 0.12))
		if wheel.front:
			wheel_steers.append(steer)


func _cyl(parent: Node3D, r1: float, r2: float, h: float, pos: Vector3, mat: Material, rot_deg := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r1
	cm.bottom_radius = r2
	cm.height = h
	cm.radial_segments = 12
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _build(cfg: Dictionary, with_trail: bool) -> void:
	body_root = Node3D.new()
	add_child(body_root)
	var acc_col: Color = cfg.accent
	var rig := VehicleRig.get_data(MODEL_PATH % vehicle_id)
	arcade_car = not rig.is_empty()
	var is_bike := not arcade_car and vehicle_id in ["kusanagi", "prowler"]

	# The old assets remain a fallback if a replacement is absent.
	var glb_path := "res://assets/models/vehicles/%s.glb" % vehicle_id
	var loaded := false
	if arcade_car:
		_add_rig(rig)
		loaded = true
	elif ResourceLoader.exists(glb_path):
		var scene: PackedScene = load(glb_path)
		if scene:
			var inst := scene.instantiate()
			body_root.add_child(inst)
			_enhance_car_materials(inst)
			loaded = true

	if not loaded:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.5, 0.7, 2.8)
		mi.mesh = bm
		mi.material_override = _mat(cfg.color, 0.28, 0.6)
		mi.position = Vector3(0, 0.55, 0)
		body_root.add_child(mi)

	# Subtle illuminated rocker panels give each racer a consistent neon identity.
	if arcade_car and vehicle_id != "rebel":
		var neon := _mat(acc_col, 0.3, 0.15, acc_col, 2.2)
		for side in [-1.0, 1.0]:
			var strip := MeshInstance3D.new()
			var strip_mesh := BoxMesh.new()
			strip_mesh.size = Vector3(0.035, 0.035, 1.0)
			strip.mesh = strip_mesh
			strip.material_override = neon
			strip.position = Vector3(side * (half_width - 0.08), 0.23, 0.0)
			body_root.add_child(strip)

	# Weicher dunkler Kontaktschatten unter dem Fahrzeug (erdet das Modell auf dem Asphalt!)
	var shad := MeshInstance3D.new()
	var spm := PlaneMesh.new()
	spm.size = Vector2(1.45 if is_bike else 2.45, 3.35 if is_bike else 4.25)
	shad.mesh = spm
	shad.position = Vector3(0, 0.025, 0)
	if ResourceLoader.exists("res://shaders/contact_shadow.gdshader"):
		var s_mat := ShaderMaterial.new()
		s_mat.shader = load("res://shaders/contact_shadow.gdshader")
		s_mat.set_shader_parameter("strength", 0.82)
		shad.material_override = s_mat
	else:
		shad.material_override = _mat(Color("05070c"), 1.0, 0.0, Color.BLACK, 0.0, 0.65)
	body_root.add_child(shad)

	# Dezentes rotes Rücklicht-Glow-Licht hinter dem Heck (kein klobiger Kasten)
	var tail_light := OmniLight3D.new()
	tail_light.light_color = Color("ff1e3a")
	tail_light.light_energy = 0.75
	tail_light.omni_range = 3.8
	tail_light.omni_attenuation = 1.8
	tail_light.position = Vector3(0, 0.62, 1.55 if is_bike else 1.88)
	body_root.add_child(tail_light)

	# Echter SpotLight3D-Scheinwerfer (beleuchtet nassen Asphalt realistisch)
	if with_trail:
		headlight_spot = SpotLight3D.new()
		headlight_spot.light_color = Color("dff4ff")
		headlight_spot.light_energy = 4.2
		headlight_spot.spot_range = 32.0
		headlight_spot.spot_attenuation = 1.3
		headlight_spot.spot_angle = 36.0
		headlight_spot.position = Vector3(0, 0.78, -1.55)
		headlight_spot.rotation_degrees = Vector3(-9, 0, 0)
		body_root.add_child(headlight_spot)

	# Realistischer Unterboden-Lichtschein (echtes OmniLight3D auf dem nassen Asphalt statt flachem Rechteck!)
	underglow_light = OmniLight3D.new()
	underglow_light.light_color = acc_col
	underglow_light.light_energy = 1.6
	underglow_light.omni_range = 5.2
	underglow_light.omni_attenuation = 1.6
	underglow_light.position = Vector3(0, 0.38, 0.15)
	body_root.add_child(underglow_light)

	for pipe: Vector3 in cfg.exhaust:
		var flame := Flame.create(pipe, with_trail)
		body_root.add_child(flame)
		flames.append(flame)

	# Realistisches Fresnel-Firewall-Schild (durchsichtig, nur Kanten leuchten)
	shield_mesh = MeshInstance3D.new()
	var sh := SphereMesh.new()
	sh.radius = 2.25
	sh.height = 2.85
	sh.radial_segments = 28
	sh.rings = 14
	shield_mesh.mesh = sh
	if ResourceLoader.exists("res://shaders/shield.gdshader"):
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/shield.gdshader")
		sm.set_shader_parameter("shield_color", Color("00f0ff"))
		sm.set_shader_parameter("intensity", 1.75)
		shield_mesh.material_override = sm
	else:
		shield_mesh.material_override = _mat(Color("00f0ff"), 0.1, 0.2, Color("33ff99"), 1.6, 0.18)
	shield_mesh.position = Vector3(0, 0.88, 0)
	shield_mesh.visible = false
	add_child(shield_mesh)

	# EMP / Glitch Statusring
	emp_mesh = MeshInstance3D.new()
	var em := TorusMesh.new()
	em.inner_radius = 1.65
	em.outer_radius = 1.82
	emp_mesh.mesh = em
	emp_mesh.material_override = _mat(Color("ff2a85"), 0.1, 0.0, Color("ff2a85"), 3.2, 0.65)
	emp_mesh.position = Vector3(0, 0.42, 0)
	emp_mesh.visible = false
	add_child(emp_mesh)

	if with_trail:
		if _rear_wheels.is_empty():
			_rear_wheels = [Vector3(-0.6, 0.0, 1.2), Vector3(0.6, 0.0, 1.2)]
		fire_trail = FireTrail.new()
		fire_trail.source = self
		fire_trail.wheels = _rear_wheels
		add_child(fire_trail)


var _damage_smoke: CPUParticles3D
var _flat: Array[CPUParticles3D] = []
var _fire: CPUParticles3D
var _shield: Node3D
var _tires: Array[CPUParticles3D] = []
var _body: MeshInstance3D
var _pristine: Mesh
var _surfaces: Array = []  # Netzdaten dieses Autos, sobald es Beulen hat
var _queue: Array = []
var _task := -1
var _result: ArrayMesh

const DENT_REACH := 1.1
const DENT_MAX := 0.22  # tiefer würde Blech durch Innenraum und Gegenseite stoßen

var _dents: Array = []  # [Ort, Richtung nach innen, Tiefe]


## Verbeult die Karosserie an der Stelle `at` (x rechts, y hinten) und lässt Funken und Splitter fliegen.
## Gerechnet wird nebenher, damit ein Treffer nicht ruckelt.
func dent(at: Vector2, power: float) -> void:
	if _body == null:
		return
	var box := _pristine.get_aabb()
	var hit := Vector3(clampf(at.x, box.position.x, box.end.x), box.position.y + box.size.y * 0.45, clampf(at.y, box.position.z, box.end.z))
	var inward := Vector3(-hit.x, 0.0, -hit.z * 0.35).normalized()
	_debris(hit, -inward, Color("ffb347"), 16, Vector3(0.025, 0.025, 0.14), true)
	_debris(hit, -inward, Color("14161c"), 6, Vector3(0.09, 0.025, 0.06), false)
	var depth := clampf(power * 0.013, 0.07, 0.17)
	_queue.append([hit, inward, depth])
	_work()


## Höhe des Dachs, auf dem Waffen sitzen.
func roof() -> float:
	return _body.get_aabb().end.y if _body else 1.0


func mount(node: Node3D, at: Vector3) -> void:
	node.position = Vector3(at.x, roof() + at.y, at.z)
	body_root.add_child(node)


## Zeigt kurz den EMP-Sender auf dem Dach.
func show_device() -> void:
	var device := WeaponModels.make("emp")
	mount(device, Vector3(0, -0.04, 0.1))
	Fx.deploy(device, 1.0)
	Fx.retract(device, 1.0)


## Treffer schleudert den Wagen sichtbar in die Luft und lässt ihn wackelnd landen.
func toss(power: float) -> void:
	power = clampf(power, 0.0, 1.2)
	if _toss < 1.0 and power < _toss_power:
		return
	_toss = 0.0
	_toss_power = power
	_toss_tilt = Vector2(randf_range(0.12, 0.3) * (1.0 if randf() > 0.5 else -1.0), randf_range(-0.22, 0.22)) * power


func _step_toss(dt: float) -> void:
	if _toss >= 1.0:
		return
	_toss = minf(1.0, _toss + dt / 0.85)
	var air := minf(1.0, _toss / 0.65)
	var bounce := maxf(0.0, (_toss - 0.65) / 0.35)
	_air = sin(air * PI) * 1.25 * _toss_power + sin(bounce * PI) * 0.22 * _toss_power
	var settle := sin(_toss * PI * 3.0) * (1.0 - _toss)
	rotation.z = _toss_tilt.x * settle
	rotation.x = _toss_tilt.y * settle


func repair() -> void:
	_queue.clear()
	_finish_task()
	_dents.clear()
	_surfaces.clear()
	if _body:
		_body.mesh = _pristine


func _work() -> void:
	if _task >= 0 or _queue.is_empty():
		return
	if _surfaces.is_empty():
		for s in _pristine.get_surface_count():
			var source := _pristine.surface_get_arrays(s)
			# Zusatzkanäle braucht keine Fahrzeugtextur; ungesetzt lehnt Godot sie beim Neuaufbau ab.
			for extra in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
				source[extra] = null
			_surfaces.append(source)
	# Treffer an fast derselben Stelle vertiefen die vorhandene Beule.
	for job: Array in _queue:
		var merged := false
		for old: Array in _dents:
			if (old[0] as Vector3).distance_to(job[0]) < 0.5:
				old[2] = minf(DENT_MAX, float(old[2]) + float(job[2]) * 0.5)
				merged = true
				break
		if not merged:
			_dents.append(job)
			if _dents.size() > 10:
				_dents.pop_front()
	_queue.clear()
	_task = WorkerThreadPool.add_task(_deform.bind(_dents.duplicate(true)))
	set_process(true)


func _process(_dt: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		_finish_task()
		_body.mesh = _result
		_work()
	if _task < 0:
		set_process(false)


func _finish_task() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _exit_tree() -> void:
	_finish_task()


## Verschiebung an einem Punkt: hängt nur vom Ort ab und ändert sich sanft, damit
## Blech, Scheiben und Innenraum gemeinsam nachgeben und nichts aufreißt.
func _offset(v: Vector3, dents: Array) -> Vector3:
	var sum := Vector3.ZERO
	for dent_at: Array in dents:
		var d := v.distance_to(dent_at[0])
		if d >= DENT_REACH:
			continue
		var fall := smoothstep(0.0, 1.0, 1.0 - d / DENT_REACH)
		var crease := 1.0 + 0.6 * sin(v.x * 7.3 + v.y * 5.1) * sin(v.z * 6.4 + v.y * 3.0)
		sum += ((dent_at[1] as Vector3) + Vector3.DOWN * 0.25) * float(dent_at[2]) * fall * crease
	var length := sum.length()
	if length > 0.001:
		sum *= DENT_MAX * tanh(length / DENT_MAX) / length
	# Um die Räder bleibt der Kotflügel stehen, sonst ragen die Reifen aus dem Blech.
	for arch in _arches:
		if v.x * arch.x > 0.0:
			sum *= lerpf(0.12, 1.0, smoothstep(arch.w * 1.25, arch.w * 2.2, Vector2(v.y - arch.y, v.z - arch.z).length()))
	return sum


func _deform(dents: Array) -> void:
	var mesh := ArrayMesh.new()
	for s in _surfaces.size():
		var arrays: Array = (_surfaces[s] as Array).duplicate()
		var verts: PackedVector3Array = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
		var normals: PackedVector3Array = (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
		# Zerkratzter, angesengter Lack: Eckfarben dunkeln die Trefferstelle ab
		var colors := PackedColorArray()
		if arrays[Mesh.ARRAY_COLOR] != null:
			colors = (arrays[Mesh.ARRAY_COLOR] as PackedColorArray).duplicate()
		else:
			colors.resize(verts.size())
			colors.fill(Color.WHITE)
		for i in verts.size():
			var v := verts[i]
			var moved := _offset(v, dents)
			if moved == Vector3.ZERO:
				continue
			verts[i] = v + moved
			var grime := clampf(moved.length() / DENT_MAX * (1.25 + 0.7 * sin(v.x * 19.0 + v.z * 7.0) * sin(v.y * 23.0 + v.z * 13.0)), 0.0, 0.8)
			colors[i] = colors[i] * Color(1.0 - grime, 1.0 - grime * 1.04, 1.0 - grime * 1.08)
			# Licht folgt der Beule: Neigung der Verschiebung entlang der Fläche
			if moved.length_squared() < 0.0004:
				continue
			var n := normals[i]
			var here := moved.dot(n)
			var slope := Vector3(
					_offset(v + Vector3(0.03, 0, 0), dents).dot(n) - here,
					_offset(v + Vector3(0, 0.03, 0), dents).dot(n) - here,
					_offset(v + Vector3(0, 0, 0.03), dents).dot(n) - here) / 0.03
			normals[i] = (n - (slope - n * slope.dot(n)) * 2.2).normalized()
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(s, _pristine.surface_get_material(s))
	_result = mesh


func _debris(at: Vector3, out: Vector3, col: Color, count: int, size: Vector3, glow: bool) -> void:
	var p := CPUParticles3D.new()
	p.position = at
	p.local_coords = false
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = count
	p.lifetime = 0.55 if glow else 0.9
	p.direction = (out + Vector3.UP * 0.6).normalized()
	p.spread = 55.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 11.0
	p.gravity = Vector3(0, -14, 0)
	var bit := BoxMesh.new()
	bit.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	if glow:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 3.0
	bit.material = mat
	p.mesh = bit
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.4).timeout.connect(p.queue_free)


## Rauch ab halbem Zustand, Feuer beim Wrack.
func show_damage(health: float, wrecked: bool) -> void:
	var on := wrecked or health < 0.55
	if _damage_smoke == null:
		if not on:
			return
		_damage_smoke = Fx.flipbook("smoke", 16, 1.7, 2.1)
		_damage_smoke.position = Vector3(0, 0.85, -1.1)
		_damage_smoke.direction = Vector3.UP
		_damage_smoke.spread = 22.0
		_damage_smoke.gravity = Vector3(0, 2.2, 0)
		_damage_smoke.initial_velocity_min = 0.6
		_damage_smoke.initial_velocity_max = 1.7
		add_child(_damage_smoke)
		_fire = Fx.flipbook("fire", 9, 0.55, 0.95, Color.WHITE, true, true)
		_fire.local_coords = true  # brennt auf der Haube und zieht nicht hinterher
		_fire.position = Vector3(0, roof() * 0.68, -1.15)
		_fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		_fire.emission_box_extents = Vector3(0.35, 0.02, 0.2)
		_fire.direction = Vector3.UP
		_fire.spread = 12.0
		_fire.initial_velocity_min = 0.25
		_fire.initial_velocity_max = 0.8
		body_root.add_child(_fire)
	_damage_smoke.emitting = on
	_damage_smoke.color = Color("55504c") if wrecked else (Color("2a2b30") if health < 0.3 else Color("8d929c"))
	_fire.emitting = wrecked or health < 0.2


## Kristallkugel über dem Auto, solange der Schild hält.
func shield(on: bool) -> void:
	if _shield == null:
		if not on:
			return
		_shield = Fx.prop("shield_powerup", 0.55)
		_shield.position = Vector3(0, 2.25, 0)
		add_child(_shield)
	_shield.visible = on
	if on:
		_shield.rotation.y = fmod(Time.get_ticks_msec() / 400.0, TAU)


## Reifenqualm beim Driften.
## Funken an allen vier Felgen, solange die Reifen platt sind.
func flat_sparks(on: bool) -> void:
	if _flat.is_empty():
		if not on:
			return
		for side: float in [-1.0, 1.0]:
			for z: float in [-1.3, 1.3]:
				var p := Fx.puffs("spark_01", 10, 0.25, 0.22, [Color(1.0, 0.85, 0.5, 1.0), Color(1.0, 0.35, 0.0, 0.0)], true)
				p.position = Vector3(side * half_width * 0.9, 0.08, z)
				p.direction = Vector3(side * 0.4, 0.5, 1.0)
				p.spread = 30.0
				p.initial_velocity_min = 2.0
				p.initial_velocity_max = 6.0
				add_child(p)
				_flat.append(p)
	for p in _flat:
		p.emitting = on


func tire_smoke(on: bool) -> void:
	if _tires.is_empty():
		if not on:
			return
		for side: float in [-1.0, 1.0]:
			var p := Fx.flipbook("smoke", 14, 1.0, 1.5, Color(0.9, 0.92, 0.98, 0.5))
			p.position = Vector3(side * half_width * 0.85, 0.25, 1.35)
			p.direction = Vector3(0, 0.5, 1.0)
			p.spread = 35.0
			p.initial_velocity_min = 0.8
			p.initial_velocity_max = 2.6
			p.gravity = Vector3(0, 0.9, 0)
			add_child(p)
			_tires.append(p)
	for p in _tires:
		p.emitting = on


## Beim Driften stellt sich der Wagen quer und hüpft beim Ansetzen kurz an.
func drift_pose(dir: float, dt: float) -> void:
	if dir != 0.0 and _drift_side != dir:
		_hop = 0.0
	_drift_side = dir
	rotation.y = lerp_angle(rotation.y, -dir * 0.38, minf(1.0, dt * 9.0))
	_step_toss(dt)
	_hop = minf(1.0, _hop + dt / 0.22)
	position.y = _air + sin(_hop * PI) * 0.12


func update_fx(dt: float, speed: float, steer: float, drift_tier: int, boost_t: float, shield_hp: int, emp_t: float, glitch_t: float, in_blackout: bool) -> void:
	# Autos neigen sich nur wenig, sonst schauen die Räder durchs Blech.
	var target_roll := clampf(-steer * (0.26 if not arcade_car and vehicle_id in ["kusanagi", "prowler"] else 0.045), -0.34, 0.34)
	body_root.rotation.z = lerpf(body_root.rotation.z, target_roll, minf(1.0, dt * 10.0))

	for i in wheel_spins.size():
		wheel_spins[i].rotation.x = wrapf(wheel_spins[i].rotation.x - speed / wheel_radii[i] * dt, -PI, PI)
	for pivot in wheel_steers:
		pivot.rotation.y = lerpf(pivot.rotation.y, -clampf(steer, -1.0, 1.0) * STEER_ANGLE, minf(1.0, dt * 12.0))

	if headlight_spot:
		headlight_spot.light_energy = 10.5 if in_blackout else 4.2

	var active_col := Color("00e5ff")
	if drift_tier > 0:
		active_col = Data.DRIFT_TIERS[clampi(drift_tier - 1, 0, Data.DRIFT_TIERS.size() - 1)].color
		underglow_light.light_color = active_col
		underglow_light.light_energy = 2.6 + float(drift_tier) * 0.9
	elif boost_t > 0.0:
		active_col = Color("ff2a85") if boost_t > 0.8 else Color("ff9922")
		underglow_light.light_color = active_col
		underglow_light.light_energy = 3.8
	else:
		underglow_light.light_color = Color("00c8ff")
		underglow_light.light_energy = 1.15

	_update_fire(dt, speed, drift_tier, boost_t)

	shield_mesh.visible = shield_hp > 0
	if shield_hp > 0:
		shield_mesh.rotation.y += dt * 1.4

	emp_mesh.visible = emp_t > 0.0 or glitch_t > 0.0
	if emp_mesh.visible:
		emp_mesh.rotation.y += dt * 6.5
		var em_mat: StandardMaterial3D = emp_mesh.material_override
		var c := Color("00f0ff") if emp_t > 0.0 else Color("ff2a85")
		em_mat.albedo_color = Color(c.r, c.g, c.b, 0.65)
		em_mat.emission = c


## Auspuffflammen beim Boost und beim Aufladen im Drift, dazu die brennenden Reifenspuren.
func _update_fire(dt: float, speed: float, drift_tier: int, boost_t: float) -> void:
	var boosting := boost_t > 0.0
	var drifting := _drift_side != 0.0
	var tier_col: Color = Data.DRIFT_TIERS[clampi(drift_tier - 1, 0, Data.DRIFT_TIERS.size() - 1)].color
	var target := 0.0
	if boosting:
		target = 1.0
	elif drift_tier > 0:
		target = 0.28 + 0.13 * drift_tier
	if boosting and not _was_boosting:
		_burn = 1.6  # Stichflamme beim Zünden
	_was_boosting = boosting
	_burn = move_toward(_burn, target, dt * (2.2 if _burn > target else 6.0))

	var core := Color(1.0, 0.82, 0.45)
	var mid := Color(1.0, 0.42, 0.04)
	var tail := Color(0.8, 0.1, 0.02)
	if drift_tier > 0 and not boosting:
		core = Color.WHITE.lerp(tier_col, 0.45)
		mid = tier_col
		tail = tier_col.darkened(0.55)
	for flame in flames:
		flame.set_level(_burn, core, mid, tail)

	if fire_trail:
		fire_trail.burning = (drifting or boosting) and speed > 7.0 and position.y < 0.3
		fire_trail.color = tier_col if drift_tier > 0 else Color(1.0, 0.45, 0.07)
		fire_trail.power = 0.6 if boosting and not drifting else 0.45 + 0.2 * drift_tier
