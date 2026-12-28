class_name VehicleVisual
extends Node3D
## Lädt das 3D-Modell (.glb) aus assets/models/vehicles/<id>.glb (mit automatischem Fallback)
## und ergänzt Plasma-Drift-Glow, Firewall-Schild, Scheinwerfer und Neon-Reifenspuren.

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

# Neon-Drift-Spur (Weltkoordinaten)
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


func _build(cfg: Dictionary, with_trail: bool) -> void:
	body_root = Node3D.new()
	add_child(body_root)
	var acc_col: Color = cfg.accent

	# Primär: echtes Blender/Custom GLB laden (Drop-In unter res://assets/models/vehicles/<id>.glb)
	var glb_path := "res://assets/models/vehicles/%s.glb" % vehicle_id
	var loaded := false
	if ResourceLoader.exists(glb_path):
		var scene: PackedScene = load(glb_path)
		if scene:
			var inst := scene.instantiate()
			body_root.add_child(inst)
			loaded = true

	if not loaded:
		# Fallback falls kein GLB vorhanden (z. B. Minimal-Test)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.5, 0.7, 2.8)
		mi.mesh = bm
		mi.material_override = _mat(cfg.color, 0.3, 0.5)
		mi.position = Vector3(0, 0.55, 0)
		body_root.add_child(mi)

	# Boden-Lichtkegel für Stromausfall-Zonen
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
	# Dynamisches Neigen in der Kurve / beim Driften
	var target_roll := clampf(-steer * (0.26 if vehicle_id in ["kusanagi", "prowler"] else 0.10), -0.36, 0.36)
	body_root.rotation.z = lerpf(body_root.rotation.z, target_roll, minf(1.0, dt * 10.0))
	if vehicle_id == "hazard":
		body_root.position.y = sin(Time.get_ticks_msec() * 0.006) * 0.08

	headlight_beam.visible = in_blackout or speed > 4.0
	var bmat: StandardMaterial3D = headlight_beam.material_override
	bmat.albedo_color.a = 0.42 if in_blackout else 0.14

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
