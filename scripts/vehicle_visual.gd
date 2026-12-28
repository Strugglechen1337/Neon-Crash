class_name VehicleVisual
extends Node3D
## Stilisiertes 3D-Fahrzeugmodell für alle 6 Fahrzeuge aus dem Roster,
## inklusive Plasma-Drift-Glow, Firewall-Schild, Scheinwerfer und Neon-Reifenspuren.

var vehicle_id := "kusanagi"
var body_root: Node3D
var shield_mesh: MeshInstance3D
var emp_mesh: MeshInstance3D
var flame_l: MeshInstance3D
var flame_r: MeshInstance3D
var underglow: MeshInstance3D
var underglow_mat: StandardMaterial3D
var flame_mat: StandardMaterial3D
var headlight_beam: MeshInstance3D
var wheels: Array[Node3D] = []

# Neon-Drift-Spur (Weltkoordinaten)
var trail_mesh_inst: MeshInstance3D
var trail_mesh: ImmediateMesh
var trail_mat: StandardMaterial3D
var trail_pts: Array[Dictionary] = []
var _trail_acc := 0.0
var _spin := 0.0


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


func _box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, rot_deg := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _cyl(parent: Node3D, r: float, h: float, pos: Vector3, mat: Material, rot_deg := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 14
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _wheel(parent: Node3D, pos: Vector3, radius: float, width: float, rim_col: Color) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pos
	parent.add_child(pivot)
	var tire_mat := _mat(Color("151922"), 0.85, 0.1)
	var rim_mat := _mat(rim_col, 0.2, 0.6, rim_col, 2.6)
	_cyl(pivot, radius, width, Vector3.ZERO, tire_mat, Vector3(0, 0, 90))
	_cyl(pivot, radius * 0.68, width + 0.04, Vector3.ZERO, rim_mat, Vector3(0, 0, 90))
	wheels.append(pivot)
	return pivot


func _build(cfg: Dictionary, with_trail: bool) -> void:
	body_root = Node3D.new()
	add_child(body_root)
	var main_col: Color = cfg.color
	var acc_col: Color = cfg.accent
	var paint := _mat(main_col, 0.28, 0.62)
	var dark := _mat(Color("161c28"), 0.55, 0.55)
	var chrome := _mat(Color("8fa2b8"), 0.22, 0.85)
	var neon := _mat(acc_col, 0.15, 0.2, acc_col, 3.2)
	var warn := _mat(Color("ffb833"), 0.35, 0.3, Color("ffb833"), 1.6)
	var glass := _mat(Color("10263b"), 0.12, 0.8, Color("00f0ff"), 0.55)

	match vehicle_id:
		"kusanagi":
			# Cyber-Motorcycle: schlanke Rennsilhouette + Fahrer + Neon-Felgen
			_wheel(body_root, Vector3(0, 0.42, -1.12), 0.42, 0.28, acc_col)
			_wheel(body_root, Vector3(0, 0.42, 1.05), 0.44, 0.36, acc_col)
			_box(body_root, Vector3(0.56, 0.52, 1.95), Vector3(0, 0.72, -0.05), paint)
			_box(body_root, Vector3(0.52, 0.34, 0.85), Vector3(0, 0.96, -0.78), paint, Vector3(22, 0, 0))
			_box(body_root, Vector3(0.42, 0.22, 0.52), Vector3(0, 1.15, -0.72), glass, Vector3(32, 0, 0))
			_box(body_root, Vector3(0.62, 0.10, 1.55), Vector3(0, 0.78, -0.05), neon)
			# Fahrer
			_box(body_root, Vector3(0.48, 0.52, 0.58), Vector3(0, 1.24, 0.18), dark, Vector3(-28, 0, 0))
			var helm := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.24
			sm.height = 0.46
			helm.mesh = sm
			helm.material_override = _mat(Color("1a1f2e"), 0.2, 0.6, Color("ff2a85"), 0.8)
			helm.position = Vector3(0, 1.56, -0.05)
			body_root.add_child(helm)
		"hazard":
			# Cyber Hover-Taxi: gelbes Retro-Taxi, 4 Hover-Triebwerke, Turbo-Haube, Dachschild
			_box(body_root, Vector3(1.85, 0.58, 3.35), Vector3(0, 0.66, 0.0), paint)
			_box(body_root, Vector3(1.56, 0.52, 1.65), Vector3(0, 1.18, 0.15), paint)
			_box(body_root, Vector3(1.50, 0.38, 1.48), Vector3(0, 1.18, 0.15), glass)
			_box(body_root, Vector3(0.62, 0.22, 0.28), Vector3(0, 1.54, 0.10), warn)
			# Boost-Injektoren auf Motorhaube
			_cyl(body_root, 0.16, 0.62, Vector3(-0.34, 1.05, -0.95), chrome, Vector3(90, 0, 0))
			_cyl(body_root, 0.16, 0.62, Vector3(0.34, 1.05, -0.95), chrome, Vector3(90, 0, 0))
			_box(body_root, Vector3(1.92, 0.10, 3.10), Vector3(0, 0.52, 0.0), dark)
			# 4 Hover-Triebwerke
			for hp in [Vector3(-0.92, 0.26, -1.05), Vector3(0.92, 0.26, -1.05), Vector3(-0.92, 0.26, 1.05), Vector3(0.92, 0.26, 1.05)]:
				_cyl(body_root, 0.36, 0.24, hp, dark)
				_cyl(body_root, 0.28, 0.08, hp - Vector3(0, 0.14, 0), neon)
		"rambot":
			# Heavy Industrial Forklift: schwerer Gabelstapler mit Mast, Gabeln & Käfig
			_wheel(body_root, Vector3(-1.02, 0.46, -0.92), 0.46, 0.42, Color("ffb833"))
			_wheel(body_root, Vector3(1.02, 0.46, -0.92), 0.46, 0.42, Color("ffb833"))
			_wheel(body_root, Vector3(-0.96, 0.42, 0.96), 0.42, 0.38, Color("ffb833"))
			_wheel(body_root, Vector3(0.96, 0.42, 0.96), 0.42, 0.38, Color("ffb833"))
			_box(body_root, Vector3(1.92, 0.85, 2.35), Vector3(0, 0.78, 0.25), paint)
			_box(body_root, Vector3(1.75, 0.30, 0.55), Vector3(0, 0.60, 1.38), dark)
			# Roll-Käfig
			_box(body_root, Vector3(1.58, 0.10, 1.55), Vector3(0, 2.02, 0.22), dark)
			for p in [Vector3(-0.74, 1.52, -0.46), Vector3(0.74, 1.52, -0.46), Vector3(-0.74, 1.52, 0.92), Vector3(0.74, 1.52, 0.92)]:
				_box(body_root, Vector3(0.10, 0.95, 0.10), p, dark)
			# Front-Mast & Ramm-Gabeln
			_box(body_root, Vector3(0.16, 1.85, 0.18), Vector3(-0.56, 1.15, -1.06), warn)
			_box(body_root, Vector3(0.16, 1.85, 0.18), Vector3(0.56, 1.15, -1.06), warn)
			_box(body_root, Vector3(1.32, 0.24, 0.16), Vector3(0, 0.48, -1.16), dark)
			_box(body_root, Vector3(0.16, 0.08, 1.25), Vector3(-0.46, 0.30, -1.78), chrome)
			_box(body_root, Vector3(0.16, 0.08, 1.25), Vector3(0.46, 0.30, -1.78), chrome)
			# Auspuffrohre hinten
			_cyl(body_root, 0.09, 0.85, Vector3(-0.68, 1.52, 1.28), chrome)
			_cyl(body_root, 0.09, 0.85, Vector3(0.68, 1.52, 1.28), chrome)
		"prowler":
			# Cyber-Chopper: gestreckter Cruiser mit Magenta-Felgen & Twin-Pipes
			_wheel(body_root, Vector3(0, 0.44, -1.35), 0.44, 0.28, acc_col)
			_wheel(body_root, Vector3(0, 0.46, 1.18), 0.46, 0.44, acc_col)
			_box(body_root, Vector3(0.64, 0.48, 2.15), Vector3(0, 0.68, 0.02), paint)
			_box(body_root, Vector3(0.56, 0.32, 0.85), Vector3(0, 0.94, -0.45), _mat(Color("454e66"), 0.25, 0.75))
			# Lange Gabel & Lenker
			_cyl(body_root, 0.07, 1.15, Vector3(-0.22, 0.95, -0.98), chrome, Vector3(-34, 0, 0))
			_cyl(body_root, 0.07, 1.15, Vector3(0.22, 0.95, -0.98), chrome, Vector3(-34, 0, 0))
			_box(body_root, Vector3(1.05, 0.08, 0.10), Vector3(0, 1.32, -0.68), chrome)
			# Twin-Pipes + Neon-Akzente
			_cyl(body_root, 0.08, 1.45, Vector3(-0.42, 0.50, 0.62), chrome, Vector3(90, 0, 0))
			_cyl(body_root, 0.08, 1.45, Vector3(0.42, 0.50, 0.62), chrome, Vector3(90, 0, 0))
			_box(body_root, Vector3(0.72, 0.10, 1.45), Vector3(0, 0.72, 0.0), neon)
		"express":
			# Rocket Delivery Trike: 3 Räder, Paketbox mit Neon-Bändern & Raketen-Düsen
			_wheel(body_root, Vector3(0, 0.42, -1.25), 0.42, 0.28, acc_col)
			_wheel(body_root, Vector3(-0.88, 0.44, 0.88), 0.44, 0.34, acc_col)
			_wheel(body_root, Vector3(0.88, 0.44, 0.88), 0.44, 0.34, acc_col)
			_box(body_root, Vector3(0.72, 0.48, 1.95), Vector3(0, 0.64, -0.15), paint)
			_box(body_root, Vector3(1.52, 0.24, 1.15), Vector3(0, 0.56, 0.75), dark)
			# Liefer-Kiste hinten
			_box(body_root, Vector3(1.22, 0.92, 1.12), Vector3(0, 1.12, 0.78), _mat(Color("b68a52"), 0.75, 0.1))
			_box(body_root, Vector3(1.26, 0.12, 1.16), Vector3(0, 1.14, 0.78), neon)
			# Zwei Raketen-Triebwerke seitlich
			_cyl(body_root, 0.20, 0.92, Vector3(-0.82, 0.82, 1.05), chrome, Vector3(90, 0, 0))
			_cyl(body_root, 0.20, 0.92, Vector3(0.82, 0.82, 1.05), chrome, Vector3(90, 0, 0))
		_:
			# Neon-Rebel: Cyber-Buggy / Kart mit Neon-Käfig & Spoiler
			_wheel(body_root, Vector3(-0.96, 0.38, -0.96), 0.38, 0.34, acc_col)
			_wheel(body_root, Vector3(0.96, 0.38, -0.96), 0.38, 0.34, acc_col)
			_wheel(body_root, Vector3(-1.02, 0.44, 0.92), 0.44, 0.40, Color("00f0ff"))
			_wheel(body_root, Vector3(1.02, 0.44, 0.92), 0.44, 0.40, Color("00f0ff"))
			_box(body_root, Vector3(1.42, 0.46, 2.48), Vector3(0, 0.56, 0.0), paint)
			_box(body_root, Vector3(1.18, 0.12, 0.55), Vector3(0, 0.48, -1.28), neon)
			# Neon-Überrollkäfig
			_box(body_root, Vector3(1.10, 0.08, 1.05), Vector3(0, 1.24, 0.10), neon)
			_box(body_root, Vector3(0.08, 0.62, 0.08), Vector3(-0.52, 0.94, -0.36), neon, Vector3(22, 0, 0))
			_box(body_root, Vector3(0.08, 0.62, 0.08), Vector3(0.52, 0.94, -0.36), neon, Vector3(22, 0, 0))
			_box(body_root, Vector3(0.08, 0.62, 0.08), Vector3(-0.52, 0.94, 0.58), neon)
			_box(body_root, Vector3(0.08, 0.62, 0.08), Vector3(0.52, 0.94, 0.58), neon)
			# Heckspoiler
			_box(body_root, Vector3(1.62, 0.10, 0.42), Vector3(0, 1.28, 1.22), _mat(Color("00f0ff"), 0.2, 0.5, Color("00f0ff"), 2.2), Vector3(-12, 0, 0))

	# Frontscheinwerfer + Boden-Lichtkegel (für Stromausfall-Zonen)
	var hl_mat := _mat(Color("e8fbff"), 0.1, 0.1, Color("b8f4ff"), 4.2)
	_box(body_root, Vector3(0.24, 0.14, 0.10), Vector3(-0.42, 0.68, -1.52), hl_mat)
	_box(body_root, Vector3(0.24, 0.14, 0.10), Vector3(0.42, 0.68, -1.52), hl_mat)
	var beam_mat := _mat(Color("88f4ff"), 0.5, 0.0, Color("66e8ff"), 1.3, 0.18)
	headlight_beam = MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.45
	cone.bottom_radius = 2.65
	cone.height = 9.5
	headlight_beam.mesh = cone
	headlight_beam.material_override = beam_mat
	headlight_beam.position = Vector3(0, 0.22, -6.2)
	headlight_beam.rotation_degrees = Vector3(90, 0, 0)
	body_root.add_child(headlight_beam)

	# Unterboden-Neon-Glow (reagiert auf Plasma-Drift-Stufe)
	underglow_mat = _mat(acc_col, 0.2, 0.0, acc_col, 2.2, 0.42)
	underglow = MeshInstance3D.new()
	var ug := PlaneMesh.new()
	ug.size = Vector2(2.15, 3.4)
	underglow.mesh = ug
	underglow.material_override = underglow_mat
	underglow.position = Vector3(0, 0.06, 0.0)
	body_root.add_child(underglow)

	# Nachbrenner-Flammen hinten
	flame_mat = _mat(Color("00f0ff"), 0.1, 0.0, Color("00f0ff"), 4.5, 0.85)
	flame_l = _cyl(body_root, 0.18, 1.15, Vector3(-0.45, 0.56, 1.88), flame_mat, Vector3(90, 0, 0))
	flame_r = _cyl(body_root, 0.18, 1.15, Vector3(0.45, 0.56, 1.88), flame_mat, Vector3(90, 0, 0))
	flame_l.visible = false
	flame_r.visible = false

	# Firewall-Schild-Kuppel
	shield_mesh = MeshInstance3D.new()
	var sh := SphereMesh.new()
	sh.radius = 2.35
	sh.height = 3.1
	sh.radial_segments = 20
	sh.rings = 10
	shield_mesh.mesh = sh
	shield_mesh.material_override = _mat(Color("00f0ff"), 0.1, 0.2, Color("33ff99"), 2.4, 0.24)
	shield_mesh.position = Vector3(0, 0.9, 0)
	shield_mesh.visible = false
	add_child(shield_mesh)

	# EMP / Glitch Statusring
	emp_mesh = MeshInstance3D.new()
	var em := TorusMesh.new()
	em.inner_radius = 1.65
	em.outer_radius = 2.05
	emp_mesh.mesh = em
	emp_mesh.material_override = _mat(Color("ff2a85"), 0.1, 0.0, Color("ff2a85"), 3.8, 0.72)
	emp_mesh.position = Vector3(0, 0.45, 0)
	emp_mesh.visible = false
	add_child(emp_mesh)

	if with_trail:
		trail_mesh = ImmediateMesh.new()
		trail_mat = StandardMaterial3D.new()
		trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		trail_mat.vertex_color_use_as_albedo = true
		trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		trail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		trail_mesh_inst = MeshInstance3D.new()
		trail_mesh_inst.mesh = trail_mesh
		trail_mesh_inst.material_override = trail_mat
		trail_mesh_inst.top_level = true
		add_child(trail_mesh_inst)


func update_fx(dt: float, speed: float, steer: float, drift_tier: int, boost_t: float, shield_hp: int, emp_t: float, glitch_t: float, in_blackout: bool) -> void:
	_spin += dt * speed * 0.65
	for w in wheels:
		w.rotation.x = -_spin
	# Dynamisches Neigen in der Kurve / beim Driften
	var target_roll := clampf(-steer * (0.24 if vehicle_id in ["kusanagi", "prowler"] else 0.10), -0.35, 0.35)
	body_root.rotation.z = lerpf(body_root.rotation.z, target_roll, minf(1.0, dt * 10.0))
	if vehicle_id == "hazard":
		body_root.position.y = sin(Time.get_ticks_msec() * 0.006) * 0.08

	# Scheinwerfer heller in Stromausfall-Zonen
	headlight_beam.visible = in_blackout or speed > 4.0
	var bmat: StandardMaterial3D = headlight_beam.material_override
	bmat.albedo_color.a = 0.42 if in_blackout else 0.14

	# Plasma-Drift-Farbe & Nachbrenner
	var active_col := Color("00f0ff")
	if drift_tier > 0:
		active_col = Data.DRIFT_TIERS[clampi(drift_tier - 1, 0, Data.DRIFT_TIERS.size() - 1)].color
		underglow_mat.albedo_color = Color(active_col.r, active_col.g, active_col.b, 0.72)
		underglow_mat.emission = active_col
		underglow_mat.emission_energy_multiplier = 3.2 + drift_tier * 1.1
	elif boost_t > 0.0:
		active_col = Color("ff2a85") if boost_t > 0.8 else Color("ffb833")
		underglow_mat.albedo_color = Color(active_col.r, active_col.g, active_col.b, 0.65)
		underglow_mat.emission = active_col
		underglow_mat.emission_energy_multiplier = 4.2
	else:
		underglow_mat.albedo_color = Color(0.0, 0.94, 1.0, 0.25)
		underglow_mat.emission = Color("00f0ff")
		underglow_mat.emission_energy_multiplier = 1.6

	var boosting := boost_t > 0.0 or drift_tier > 0
	flame_l.visible = boosting
	flame_r.visible = boosting
	if boosting:
		var pulse := 0.85 + 0.35 * sin(Time.get_ticks_msec() * 0.04)
		var sc := (1.45 if boost_t > 0.0 else 0.65 + drift_tier * 0.25) * pulse
		flame_l.scale = Vector3(1.0, sc, 1.0)
		flame_r.scale = Vector3(1.0, sc, 1.0)
		flame_mat.albedo_color = Color(active_col.r, active_col.g, active_col.b, 0.88)
		flame_mat.emission = active_col

	shield_mesh.visible = shield_hp > 0
	if shield_hp > 0:
		shield_mesh.rotation.y += dt * 1.8

	emp_mesh.visible = emp_t > 0.0 or glitch_t > 0.0
	if emp_mesh.visible:
		emp_mesh.rotation.y += dt * 6.5
		var em_mat: StandardMaterial3D = emp_mesh.material_override
		var c := Color("00f0ff") if emp_t > 0.0 else Color("ff2a85")
		em_mat.albedo_color = Color(c.r, c.g, c.b, 0.72)
		em_mat.emission = c

	if trail_mesh != null:
		_update_trail(dt, speed, drift_tier, boost_t, active_col)


func _update_trail(dt: float, speed: float, drift_tier: int, boost_t: float, col: Color) -> void:
	for p in trail_pts:
		p.life -= dt
	while not trail_pts.is_empty() and trail_pts[0].life <= 0.0:
		trail_pts.pop_front()

	_trail_acc += dt
	if (drift_tier > 0 or boost_t > 0.0) and speed > 8.0 and _trail_acc >= 0.03:
		_trail_acc = 0.0
		var basis := global_transform.basis
		var right := basis.x.normalized() * (0.55 if vehicle_id in ["kusanagi", "prowler"] else 0.82)
		var rear := global_position + basis.z.normalized() * 1.25 + Vector3(0, 0.12, 0)
		trail_pts.append({"l": rear - right, "r": rear + right, "col": col, "life": 0.55})
		if trail_pts.size() > 28:
			trail_pts.pop_front()

	trail_mesh.clear_surfaces()
	if trail_pts.size() < 2:
		return
	trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for p in trail_pts:
		var a := clampf(float(p.life) / 0.55, 0.0, 1.0) * 0.72
		var c: Color = p.col
		var vc := Color(c.r, c.g, c.b, a)
		trail_mesh.surface_set_color(vc)
		trail_mesh.surface_add_vertex(p.l)
		trail_mesh.surface_set_color(vc)
		trail_mesh.surface_add_vertex(p.r)
	trail_mesh.surface_end()
