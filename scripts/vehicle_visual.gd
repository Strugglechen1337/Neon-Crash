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
var wheel_spins: Array[Node3D] = []
var wheel_steers: Array[Node3D] = []
var wheel_radii: Array[float] = []
var half_width := 0.78
var shield_mesh: MeshInstance3D
var emp_mesh: MeshInstance3D
var flame_l: MeshInstance3D
var flame_r: MeshInstance3D
var underglow_light: OmniLight3D
var headlight_spot: SpotLight3D
var flame_mat: StandardMaterial3D
var boost_particles: GPUParticles3D
var drift_particles: GPUParticles3D
var boost_particle_mat: ParticleProcessMaterial
var drift_particle_mat: ParticleProcessMaterial

# Schmale Doppel-Reifen-Driftspuren (links + rechts)
var trail_mesh_inst: MeshInstance3D
var trail_mesh: ImmediateMesh
var trail_mat: StandardMaterial3D
var trail_pts: Array[Dictionary] = []
var _trail_acc := 0.0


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

	# Schlanke Nachbrenner-Düsenflammen (additiv, nicht klobig)
	flame_mat = _mat(Color("00e5ff"), 0.1, 0.0, Color("00e5ff"), 3.6, 0.78)
	flame_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var fx := 0.18 if is_bike else 0.42
	var fz := 1.62 if is_bike else 1.98
	flame_l = _cyl(body_root, 0.02, 0.13, 0.85, Vector3(-fx, 0.44, fz), flame_mat, Vector3(90, 0, 0))
	flame_r = _cyl(body_root, 0.02, 0.13, 0.85, Vector3(fx, 0.44, fz), flame_mat, Vector3(90, 0, 0))
	flame_l.visible = false
	flame_r.visible = false

	# Short-lived sparks stay in world space as the vehicle moves past them.
	# Keep the particle count bounded for races with eight vehicles on mobile.
	if with_trail:
		boost_particles = _make_sparks(Vector3(0, 0.45, fz + 0.25), 20, 0.28, 4.5, 0.065)
		boost_particle_mat = boost_particles.process_material
		drift_particles = _make_sparks(Vector3(0, 0.13, 1.15 if is_bike else 1.38), 16, 0.42, 2.4, 0.045)
		drift_particle_mat = drift_particles.process_material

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
		trail_mesh = ImmediateMesh.new()
		trail_mat = StandardMaterial3D.new()
		trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		trail_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		trail_mat.vertex_color_use_as_albedo = true
		trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		trail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		trail_mesh_inst = MeshInstance3D.new()
		trail_mesh_inst.mesh = trail_mesh
		trail_mesh_inst.material_override = trail_mat
		trail_mesh_inst.top_level = true
		add_child(trail_mesh_inst)


func _make_sparks(pos: Vector3, count: int, lifetime: float, velocity: float, particle_size: float) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.position = pos
	particles.amount = count
	particles.lifetime = lifetime
	particles.local_coords = false
	particles.emitting = false
	particles.visibility_aabb = AABB(Vector3(-5, -2, -3), Vector3(10, 5, 12))
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3(0, 0.18, 1)
	process.spread = 22.0
	process.initial_velocity_min = velocity * 0.55
	process.initial_velocity_max = velocity
	process.gravity = Vector3(0, -3.0, 0)
	process.scale_min = 0.5
	process.scale_max = 1.2
	particles.process_material = process
	var mesh := QuadMesh.new()
	mesh.size = Vector2(particle_size * 3.0, particle_size * 3.0)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.vertex_color_use_as_albedo = true
	var spark_path := "res://assets/textures/arcade_fx_20261229/kenney_spark_01.png"
	if ResourceLoader.exists(spark_path):
		material.albedo_texture = load(spark_path)
	mesh.material = material
	particles.draw_pass_1 = mesh
	body_root.add_child(particles)
	return particles


var _damage_smoke: CPUParticles3D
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
	position.y = sin(air * PI) * 1.25 * _toss_power + sin(bounce * PI) * 0.22 * _toss_power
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
		_fire = Fx.flipbook("fire", 7, 0.9, 1.7, Color.WHITE, true, true)
		_fire.position = Vector3(0, 0.7, -1.0)
		_fire.direction = Vector3.UP
		_fire.spread = 30.0
		_fire.initial_velocity_min = 0.8
		_fire.initial_velocity_max = 2.4
		add_child(_fire)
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
	body_root.rotation.y = lerp_angle(body_root.rotation.y, -dir * 0.38, minf(1.0, dt * 9.0))
	_step_toss(dt)
	_hop = minf(1.0, _hop + dt / 0.22)
	body_root.position.y = sin(_hop * PI) * 0.16


func update_fx(dt: float, speed: float, steer: float, drift_tier: int, boost_t: float, shield_hp: int, emp_t: float, glitch_t: float, in_blackout: bool) -> void:
	var target_roll := clampf(-steer * (0.26 if not arcade_car and vehicle_id in ["kusanagi", "prowler"] else 0.08), -0.34, 0.34)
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

	var boosting := boost_t > 0.0 or drift_tier > 0
	flame_l.visible = boosting
	flame_r.visible = boosting
	if boosting:
		var pulse := 0.82 + 0.36 * sin(Time.get_ticks_msec() * 0.045)
		var sc := (1.35 if boost_t > 0.0 else 0.55 + drift_tier * 0.22) * pulse
		flame_l.scale = Vector3(1.0, sc, 1.0)
		flame_r.scale = Vector3(1.0, sc, 1.0)
		flame_mat.albedo_color = Color(active_col.r, active_col.g, active_col.b, 0.78)
		flame_mat.emission = active_col

	if boost_particles:
		boost_particles.emitting = boost_t > 0.0 and speed > 8.0
		boost_particle_mat.color = active_col
	if drift_particles:
		drift_particles.emitting = drift_tier > 0 and speed > 8.0
		drift_particle_mat.color = active_col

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

	if trail_mesh != null:
		_update_trail(dt, speed, drift_tier, boost_t, active_col)


func _update_trail(dt: float, speed: float, drift_tier: int, boost_t: float, col: Color) -> void:
	for p in trail_pts:
		p.life -= dt
	while not trail_pts.is_empty() and trail_pts[0].life <= 0.0:
		trail_pts.pop_front()

	_trail_acc += dt
	var is_bike := not arcade_car and vehicle_id in ["kusanagi", "prowler"]
	if (drift_tier > 0 or boost_t > 0.0) and speed > 8.0 and _trail_acc >= 0.025:
		_trail_acc = 0.0
		var basis := global_transform.basis
		var rgt := basis.x.normalized()
		var rear := global_position + basis.z.normalized() * (1.15 if is_bike else 1.38) + Vector3(0, 0.06, 0)
		var wheel_off := 0.0 if is_bike else 0.68
		trail_pts.append({"c": rear, "r": rgt, "off": wheel_off, "col": col, "life": 0.48})
		if trail_pts.size() > 26:
			trail_pts.pop_front()

	trail_mesh.clear_surfaces()
	if trail_pts.size() < 2:
		return
	var tracks: Array = [0.0] if is_bike else [-1.0, 1.0]
	for sgn: float in tracks:
		trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for p in trail_pts:
			var a := clampf(float(p.life) / 0.48, 0.0, 1.0) * 0.52
			var c: Color = p.col
			var vc := Color(c.r, c.g, c.b, a)
			var center: Vector3 = p.c + p.r * (float(p.off) * sgn)
			var half_w: Vector3 = p.r * 0.13
			trail_mesh.surface_set_color(vc)
			trail_mesh.surface_add_vertex(center - half_w)
			trail_mesh.surface_set_color(vc)
			trail_mesh.surface_add_vertex(center + half_w)
		trail_mesh.surface_end()
