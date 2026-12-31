class_name Fx
## Partikel und Explosionen: Bildfolgen (8x8) aus assets/textures/fx, Funken und Flecken von Kenney.

const DIR := "res://assets/textures/arcade_fx_20261229/kenney_%s.png"


const BOOK := "res://assets/textures/fx/%s.png"


static var _keep := {}  # hält geladene Bilder und Modelle im Speicher


static func _res(path: String) -> Resource:
	if not _keep.has(path):
		_keep[path] = load(path)
	return _keep[path]


static func book(name: String) -> Texture2D:
	return _res(BOOK % name)


## Alles einmal winzig vor die Kamera stellen, damit Laden und Shader-Übersetzen in den
## Countdown fallen und nicht mitten ins Rennen.
static func warmup(cam: Camera3D) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var box := Node3D.new()
	box.position = Vector3(0, -0.6, -4.0)
	box.scale = Vector3.ONE * 0.02
	cam.add_child(box)
	explosion(box, Vector3.ZERO, 1.0)
	for name: String in ["electric_arc", "electric_sparks", "muzzle_flash_energy"]:
		sheet(box, Vector3.ZERO, name, 1.0, 1.0, name != "muzzle_flash_energy")
	for p: CPUParticles3D in [flipbook("smoke", 4, 1.0, 1.0), flipbook("fire", 4, 1.0, 1.0, Color.WHITE, true, true),
			puffs("flame_03", 4, 0.5, 1.0, [Color.WHITE, Color.WHITE], true), puffs("spark_01", 4, 0.5, 1.0, [Color.WHITE, Color.WHITE], true)]:
		box.add_child(p)
	box.add_child(prop("shield_powerup", 0.3))
	box.add_child(glow_sprite(Color("ffc070"), 1.0))
	var beam := MeshInstance3D.new()
	beam.mesh = BoxMesh.new()
	beam.material_override = glow_mat(Color.RED, 0.5)
	box.add_child(beam)
	cam.get_tree().create_timer(1.2).timeout.connect(box.queue_free)


## Teilchen, die eine 8x8-Bildfolge abspielen (einmal je Lebenszeit, Feuer im Kreis).
static func flipbook(name: String, amount: int, lifetime: float, size: float, tint := Color.WHITE, additive := false, loop := false) -> CPUParticles3D:
	var p := puffs("circle_05", amount, lifetime, size, [Color(tint, 0.0), tint, Color(tint, 0.0)], additive)
	var m: StandardMaterial3D = (p.mesh as QuadMesh).material
	m.albedo_texture = book(name)
	m.particles_anim_h_frames = 8
	m.particles_anim_v_frames = 8
	m.particles_anim_loop = loop
	p.anim_speed_min = 1.0
	p.anim_speed_max = 1.0
	p.anim_offset_max = 1.0 if loop else 0.0
	p.angle_min = -15.0
	p.angle_max = 15.0
	p.angular_velocity_min = -15.0
	p.angular_velocity_max = 15.0
	return p


## Eine einzelne Bildfolge als Tafel, die sich nach dem letzten Bild entfernt.
static func sheet(parent: Node, at: Vector3, name: String, size: float, time: float, additive := false) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = book(name)
	s.hframes = 8
	s.vframes = 8
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.shaded = false
	s.pixel_size = size / 256.0
	s.position = at
	if additive:
		var m := glow_mat(Color.WHITE)
		m.albedo_texture = s.texture
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
		s.material_override = m
	parent.add_child(s)
	var t := s.create_tween()
	t.tween_property(s, "frame", 63, time)
	t.tween_callback(s.queue_free)
	return s


## Modell aus assets/models/weapons, mit laufender Zierbewegung falls vorhanden.
static func prop(name: String, size: float) -> Node3D:
	var n: Node3D = (_res("res://assets/models/weapons/%s.glb" % name) as PackedScene).instantiate()
	n.scale = Vector3.ONE * size
	for ap: AnimationPlayer in n.find_children("*", "AnimationPlayer", true, false):
		var list := ap.get_animation_list()
		if not list.is_empty():
			ap.get_animation(list[0]).loop_mode = Animation.LOOP_LINEAR
			ap.autoplay = list[0]
	return n


static func tex(name: String) -> Texture2D:
	return _res(DIR % name)


static func material(name: String, additive: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = tex(name)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.particles_anim_h_frames = 1
	m.particles_anim_v_frames = 1
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m


static func _ramp(colors: Array) -> Gradient:
	var g := Gradient.new()
	var offsets := PackedFloat32Array()
	for i in colors.size():
		offsets.append(float(i) / float(colors.size() - 1))
	g.offsets = offsets
	g.colors = PackedColorArray(colors)
	return g


## Teilchen, die wachsen, sich drehen und verblassen.
static func puffs(name: String, amount: int, lifetime: float, size: float, colors: Array, additive := false) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.local_coords = false
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = material(name, additive)
	p.mesh = quad
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.angular_velocity_min = -90.0
	p.angular_velocity_max = 90.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.25
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.35))
	grow.add_point(Vector2(0.4, 0.85))
	grow.add_point(Vector2(1.0, 1.35))
	p.scale_amount_curve = grow
	p.color_ramp = _ramp(colors)
	p.gravity = Vector3.ZERO
	return p


## Einmaliger Ausbruch, der sich selbst wieder entfernt.
static func burst(parent: Node, at: Vector3, p: CPUParticles3D, speed: float, spread := 180.0) -> void:
	p.one_shot = true
	p.explosiveness = 0.95
	p.spread = spread
	p.direction = Vector3.UP
	p.initial_velocity_min = speed * 0.3
	p.initial_velocity_max = speed
	p.damping_min = speed * 0.6
	p.damping_max = speed * 1.1
	p.position = at
	parent.add_child(p)
	p.emitting = true
	parent.get_tree().create_timer(p.lifetime + 0.3).timeout.connect(p.queue_free)


## Waffe klappt federnd aus der Karosserie.
static func deploy(node: Node3D, size: float) -> void:
	node.scale = Vector3(size, 0.05, size) * 0.4
	var t := node.create_tween()
	t.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	t.tween_property(node, "scale", Vector3.ONE * size, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Fährt ein und entfernt sich (darf auch schon weg sein).
static func retract(node: Variant, delay := 0.0) -> void:
	if not is_instance_valid(node) or not (node as Node).is_inside_tree():
		return
	var t := (node as Node3D).create_tween()
	t.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	t.tween_interval(delay)
	t.tween_property(node, "scale", Vector3.ONE * 0.02, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.tween_callback((node as Node).queue_free)


static var _glows := {}


## Weicher Lichtpunkt, immer zur Kamera gedreht.
static func glow_sprite(col: Color, size: float) -> MeshInstance3D:
	if not _glows.has(col):
		var g := GradientTexture2D.new()
		g.gradient = _ramp([Color(1, 1, 1, 1), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0.0)])
		g.fill = GradientTexture2D.FILL_RADIAL
		g.fill_from = Vector2(0.5, 0.5)
		g.fill_to = Vector2(1.0, 0.5)
		g.width = 64
		g.height = 64
		var m := glow_mat(col)
		m.albedo_texture = g
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
		var q := QuadMesh.new()
		q.material = m
		_glows[col] = q
	var mi := MeshInstance3D.new()
	mi.mesh = _glows[col]
	mi.scale = Vector3.ONE * size
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func flash(parent: Node, at: Vector3, col: Color, energy: float, reach: float, time := 0.35) -> void:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = reach
	l.position = at
	parent.add_child(l)
	var t := l.create_tween()
	t.tween_property(l, "light_energy", 0.0, time)
	t.tween_callback(l.queue_free)


## Feuerball, Qualm, Funken, Druckwelle und Brandfleck.
static func explosion(parent: Node, at: Vector3, size := 1.0) -> void:
	flash(parent, at + Vector3.UP, Color("ff9a3c"), 16.0 * size, 18.0 * size, 0.5)
	sheet(parent, at + Vector3.UP * 0.9 * size, "explosion", 5.8 * size, 1.4)
	sheet(parent, at + Vector3.UP * 1.2 * size, "sparks", 4.5 * size, 0.7, true)
	var smoke := flipbook("smoke", int(9 * size), 2.4, 3.2 * size, Color(0.45, 0.44, 0.46, 0.8))
	smoke.gravity = Vector3(0, 1.4, 0)
	burst(parent, at, smoke, 4.0 * size)
	var sparks := puffs("spark_04", int(26 * size), 0.8, 0.7 * size, [Color(1.0, 0.95, 0.6, 1.0), Color(1.0, 0.4, 0.05, 0.0)], true)
	sparks.gravity = Vector3(0, -16, 0)
	burst(parent, at, sparks, 17.0)
	_shockwave(parent, at, 7.5 * size)
	# Trümmer, Glut und eine nachziehende Rauchsäule
	var chunks := CPUParticles3D.new()
	var bit := BoxMesh.new()
	bit.size = Vector3(0.22, 0.08, 0.3) * size
	bit.material = WeaponModels.material("gun")
	chunks.mesh = bit
	chunks.amount = int(16 * size) + 2
	chunks.lifetime = 1.2
	chunks.local_coords = false
	chunks.gravity = Vector3(0, -22, 0)
	chunks.angle_min = -180.0
	chunks.angle_max = 180.0
	chunks.angular_velocity_min = -700.0
	chunks.angular_velocity_max = 700.0
	chunks.particle_flag_rotate_y = true
	chunks.scale_amount_min = 0.5
	chunks.scale_amount_max = 1.5
	burst(parent, at, chunks, 13.0 * size, 70.0)
	var embers := puffs("spark_01", int(30 * size), 1.5, 0.22, [Color(1.0, 0.85, 0.4, 1.0), Color(1.0, 0.35, 0.05, 0.9), Color(0.6, 0.1, 0.0, 0.0)], true)
	embers.gravity = Vector3(0, -5, 0)
	burst(parent, at + Vector3.UP * 0.5, embers, 11.0 * size)
	var column := flipbook("smoke", 7, 2.8, 2.6 * size, Color(0.2, 0.19, 0.2, 0.75))
	column.gravity = Vector3(0, 2.2, 0)
	column.one_shot = true
	column.explosiveness = 0.2
	column.direction = Vector3.UP
	column.spread = 30.0
	column.initial_velocity_max = 2.0
	column.position = at
	parent.add_child(column)
	column.emitting = true
	parent.get_tree().create_timer(6.0).timeout.connect(column.queue_free)
	# Heller Kern, der sofort wieder zusammenfällt
	var core := glow_sprite(Color("ffc070"), 2.0 * size)
	core.position = at + Vector3.UP * 0.6
	parent.add_child(core)
	var pop := core.create_tween()
	pop.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	pop.tween_property(core, "scale", Vector3.ONE * 7.0 * size, 0.08)
	pop.tween_property(core, "scale", Vector3.ONE * 0.05, 0.22)
	pop.tween_callback(core.queue_free)
	var scorch := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(4.5, 4.5) * size
	scorch.mesh = plane
	var burn := StandardMaterial3D.new()
	burn.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	burn.albedo_texture = tex("scorch_01")
	burn.albedo_color = Color(0.02, 0.015, 0.01, 0.9)
	scorch.material_override = burn
	scorch.position = Vector3(at.x, 0.04, at.z)
	scorch.rotation.y = randf() * TAU
	parent.add_child(scorch)
	var fade := scorch.create_tween()
	fade.tween_interval(6.0)
	fade.tween_property(burn, "albedo_color:a", 0.0, 2.0)
	fade.tween_callback(scorch.queue_free)


static var _wave: PlaneMesh


static func _shockwave(parent: Node, at: Vector3, reach: float) -> void:
	if _wave == null:
		_wave = PlaneMesh.new()
		_wave.size = Vector2.ONE * 2.0
	var mat := ShaderMaterial.new()
	mat.shader = _res("res://shaders/shockwave.gdshader")
	var ring := MeshInstance3D.new()
	ring.mesh = _wave
	ring.material_override = mat
	ring.position = Vector3(at.x, 0.12, at.z)
	ring.scale = Vector3(reach, 1.0, reach)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ring)
	var t := ring.create_tween()
	t.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	t.tween_method(func(v: float) -> void: mat.set_shader_parameter("t", v), 0.0, 1.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_callback(ring.queue_free)


## Funkenschlag beim Aufprall; `power` ist die Stärke des Stoßes.
static func impact(parent: Node, at: Vector3, power: float) -> void:
	var k := clampf(power / 20.0, 0.25, 1.0)
	flash(parent, at + Vector3.UP * 0.5, Color("ffd08a"), 6.0 * k, 8.0 * k, 0.18)
	var sparks := puffs("spark_04", int(10 + 30 * k), 0.55, 0.45, [Color(1.0, 0.97, 0.75, 1.0), Color(1.0, 0.55, 0.1, 0.9), Color(1.0, 0.3, 0.0, 0.0)], true)
	sparks.gravity = Vector3(0, -18, 0)
	burst(parent, at + Vector3.UP * 0.6, sparks, 9.0 + 11.0 * k, 100.0)
	var core := glow_sprite(Color("ffd9a0"), 0.5)
	core.position = at + Vector3.UP * 0.6
	parent.add_child(core)
	var pop := core.create_tween()
	pop.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	pop.tween_property(core, "scale", Vector3.ONE * 3.2 * k, 0.06)
	pop.tween_property(core, "scale", Vector3.ONE * 0.05, 0.14)
	pop.tween_callback(core.queue_free)
	if k > 0.65:
		_shockwave(parent, at, 3.5 * k)


## Eine Feuerwerksrakete, die oben in Farbe zerplatzt.
static func fireworks(parent: Node, at: Vector3, col: Color) -> void:
	flash(parent, at, col, 5.0, 16.0, 0.5)
	var stars := puffs("spark_01", 90, 1.6, 0.95, [Color.WHITE, col, Color(col, 0.0)], true)
	stars.gravity = Vector3(0, -5.0, 0)
	burst(parent, at, stars, 13.0)
	var core := glow_sprite(col, 0.5)
	core.position = at
	parent.add_child(core)
	var pop := core.create_tween()
	pop.tween_property(core, "scale", Vector3.ONE * 5.0, 0.08)
	pop.tween_property(core, "scale", Vector3.ONE * 0.05, 0.35)
	pop.tween_callback(core.queue_free)


static func glow_mat(col: Color, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(col, alpha)
	return m
