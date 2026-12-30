class_name WeaponModels
## Waffen aus vielen Einzelteilen (Läufe, Ringe, Flossen ...), je Material zu einem Netz
## zusammengefasst. Vorne ist -Z, der Fuß steht bei Y = 0.

static var _cache := {}
static var _mats := {}


static func make(kind: String) -> Node3D:
	var root := Node3D.new()
	root.name = kind
	for part: Dictionary in _parts(kind):
		var node := MeshInstance3D.new()
		node.name = part.name
		node.mesh = part.mesh
		node.position = part.at
		root.add_child(node)
	return root


static func material(id: String) -> StandardMaterial3D:
	if _mats.has(id):
		return _mats[id]
	var m := StandardMaterial3D.new()
	match id:
		"gun":
			_metal(m, Color("3a4049"), 0.85, 0.38)
		"steel":
			_metal(m, Color("aab4c2"), 1.0, 0.24)
		"brass":
			_metal(m, Color("d9a54a"), 1.0, 0.3)
		"white":
			_metal(m, Color("d8dde4"), 0.35, 0.35)
		"red":
			_metal(m, Color("c32222"), 0.4, 0.3)
		"yellow":
			_metal(m, Color("e8a915"), 0.3, 0.4)
		"black":
			_metal(m, Color("101216"), 0.5, 0.55)
		"glow_amber":
			_light(m, Color("ffa51e"))
		"glow_orange":
			_light(m, Color("ff5a14"))
		"glow_pink":
			_light(m, Color("ff1f6a"))
		"glow_cyan":
			_light(m, Color("22d8ff"))
		"glow_red":
			_light(m, Color("ff2222"))
	_mats[id] = m
	return m


static func _metal(m: StandardMaterial3D, col: Color, metal: float, rough: float) -> void:
	m.albedo_color = col
	m.metallic = metal
	m.roughness = rough
	# Lichtkante, damit sich die Umrisse auch nachts abheben
	m.rim_enabled = true
	m.rim = 0.45
	m.rim_tint = 0.3


static func _light(m: StandardMaterial3D, col: Color) -> void:
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 2.6


# --- Bausteine -----------------------------------------------------------

## Zylinder oder Kegel längs der Z-Achse; `r_front` ist der Radius vorne (-Z).
static func _tube(list: Array, mat: String, at: Vector3, r_front: float, r_back: float, length: float, sides := 14) -> void:
	var c := CylinderMesh.new()
	c.top_radius = r_front
	c.bottom_radius = r_back
	c.height = length
	c.radial_segments = sides
	c.rings = 1
	list.append([mat, c, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), at)])


## Stehender Zylinder (oder quer, wenn `axis` gesetzt ist).
static func _can(list: Array, mat: String, at: Vector3, radius: float, height: float, axis := Vector3.UP, top := -1.0) -> void:
	var c := CylinderMesh.new()
	c.bottom_radius = radius
	c.top_radius = radius if top < 0.0 else top
	c.height = height
	c.radial_segments = 14
	c.rings = 1
	var basis := Basis() if axis == Vector3.UP else Basis(Vector3.UP.cross(axis).normalized(), Vector3.UP.angle_to(axis))
	list.append([mat, c, Transform3D(basis, at)])


static func _box(list: Array, mat: String, at: Vector3, size: Vector3, rot := Vector3.ZERO) -> void:
	var b := BoxMesh.new()
	b.size = size
	list.append([mat, b, Transform3D(Basis.from_euler(rot), at)])


## Ring um die Z-Achse.
static func _ring(list: Array, mat: String, at: Vector3, inner: float, outer: float) -> void:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 20
	t.ring_segments = 8
	list.append([mat, t, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), at)])


static func _merge(list: Array) -> ArrayMesh:
	var tools := {}
	for item: Array in list:
		if not tools.has(item[0]):
			tools[item[0]] = SurfaceTool.new()
		(tools[item[0]] as SurfaceTool).append_from(item[1], 0, item[2])
	var mesh := ArrayMesh.new()
	for id: String in tools:
		(tools[id] as SurfaceTool).commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, material(id))
	return mesh


static func _parts(kind: String) -> Array:
	if not _cache.has(kind):
		var body: Array = []
		var extra: Array = []  # [Name, Teile, Lage] für bewegliche Stücke
		match kind:
			"minigun":
				_minigun(body, extra)
			"rocket_pod":
				_rocket_pod(body)
			"rocket":
				_rocket(body)
			"laser_cannon":
				_laser(body)
			"mine":
				_mine(body, extra)
			"emp":
				_emp(body)
		var out: Array = [{"name": "body", "mesh": _merge(body), "at": Vector3.ZERO}]
		for part: Array in extra:
			out.append({"name": part[0], "mesh": _merge(part[1]), "at": part[2]})
		_cache[kind] = out
	return _cache[kind]


# --- Die Waffen ------------------------------------------------------------

static func _minigun(body: Array, extra: Array) -> void:
	# Lafette
	_can(body, "gun", Vector3(0, 0.05, 0.05), 0.2, 0.1, Vector3.UP, 0.15)
	_can(body, "steel", Vector3(0, 0.16, 0.05), 0.07, 0.16)
	for sgn: float in [-1.0, 1.0]:
		_box(body, "gun", Vector3(sgn * 0.17, 0.3, 0.05), Vector3(0.05, 0.24, 0.26))
		_can(body, "steel", Vector3(sgn * 0.2, 0.34, 0.05), 0.05, 0.04, Vector3.RIGHT)
	# Antriebsgehäuse mit Kühlrippen
	_tube(body, "gun", Vector3(0, 0.34, 0.12), 0.15, 0.15, 0.5, 18)
	_tube(body, "black", Vector3(0, 0.34, 0.42), 0.11, 0.09, 0.14)
	for i in 5:
		_ring(body, "steel", Vector3(0, 0.34, -0.06 + i * 0.075), 0.14, 0.172)
	_box(body, "yellow", Vector3(0, 0.495, 0.14), Vector3(0.09, 0.03, 0.32))
	_box(body, "glow_amber", Vector3(0, 0.515, 0.3), Vector3(0.05, 0.02, 0.08))
	# Munitionstrommel und Gurt
	_can(body, "black", Vector3(0.3, 0.24, 0.18), 0.17, 0.2, Vector3.RIGHT)
	_can(body, "yellow", Vector3(0.405, 0.24, 0.18), 0.13, 0.02, Vector3.RIGHT)
	for i in 7:
		var a := float(i) / 6.0
		_box(body, "brass", Vector3(lerpf(0.3, 0.1, a), 0.4 + sin(a * PI) * 0.09, 0.12), Vector3(0.035, 0.028, 0.13), Vector3(0, 0, a * 1.4 - 0.7))
	# Laufbündel (dreht sich um die eigene Achse)
	var drum: Array = []
	for i in 6:
		var a := TAU * i / 6.0
		var off := Vector3(cos(a) * 0.085, sin(a) * 0.085, 0.0)
		_tube(drum, "steel", off + Vector3(0, 0, -0.45), 0.027, 0.032, 0.9, 10)
		_tube(drum, "black", off + Vector3(0, 0, -0.91), 0.036, 0.036, 0.07, 10)
	_tube(drum, "gun", Vector3(0, 0, -0.05), 0.13, 0.13, 0.1, 18)
	_tube(drum, "gun", Vector3(0, 0, -0.5), 0.125, 0.125, 0.05, 18)
	_tube(drum, "gun", Vector3(0, 0, -0.82), 0.125, 0.125, 0.06, 18)
	_tube(drum, "black", Vector3(0, 0, -0.45), 0.03, 0.03, 0.9, 8)
	extra.append(["drum", drum, Vector3(0, 0.34, -0.15)])


static func _rocket_pod(body: Array) -> void:
	_can(body, "gun", Vector3(0, 0.05, 0), 0.24, 0.1, Vector3.UP, 0.18)
	_box(body, "steel", Vector3(0, 0.14, 0), Vector3(0.12, 0.12, 0.3))
	var cells: Array[Vector2] = [Vector2.ZERO]
	for i in 6:
		cells.append(Vector2(cos(TAU * i / 6.0), sin(TAU * i / 6.0)) * 0.165)
	for cell in cells:
		var at := Vector3(cell.x, 0.44 + cell.y, 0.0)
		_tube(body, "gun", at, 0.082, 0.082, 0.8)
		_ring(body, "steel", at + Vector3(0, 0, -0.4), 0.062, 0.088)
		_tube(body, "red", at + Vector3(0, 0, -0.44), 0.0, 0.058, 0.13, 10)
		_tube(body, "glow_orange", at + Vector3(0, 0, 0.405), 0.045, 0.045, 0.015, 10)
	for z: float in [-0.27, 0.22]:
		_ring(body, "yellow", Vector3(0, 0.44, z), 0.235, 0.285)
	_box(body, "black", Vector3(0, 0.72, -0.02), Vector3(0.08, 0.06, 0.34))
	_box(body, "glow_orange", Vector3(0, 0.76, -0.17), Vector3(0.05, 0.035, 0.04))


static func _rocket(body: Array) -> void:
	_tube(body, "white", Vector3(0, 0, 0.0), 0.095, 0.095, 0.62, 16)
	_tube(body, "red", Vector3(0, 0, -0.42), 0.012, 0.095, 0.24, 16)
	_tube(body, "yellow", Vector3(0, 0, -0.24), 0.098, 0.098, 0.05, 16)
	_tube(body, "black", Vector3(0, 0, 0.12), 0.098, 0.098, 0.04, 16)
	_tube(body, "gun", Vector3(0, 0, 0.35), 0.07, 0.085, 0.1, 16)
	_tube(body, "glow_orange", Vector3(0, 0, 0.405), 0.06, 0.06, 0.02, 12)
	for i in 4:
		var a := TAU * i / 4.0 + PI * 0.25
		_box(body, "red", Vector3(cos(a) * 0.14, sin(a) * 0.14, 0.24), Vector3(0.15, 0.015, 0.17), Vector3(0, 0, a))


static func _laser(body: Array) -> void:
	_can(body, "gun", Vector3(0, 0.05, 0.1), 0.24, 0.1, Vector3.UP, 0.18)
	_box(body, "steel", Vector3(0, 0.15, 0.1), Vector3(0.14, 0.12, 0.28))
	_box(body, "gun", Vector3(0, 0.34, 0.18), Vector3(0.34, 0.26, 0.52))
	_box(body, "white", Vector3(0, 0.485, 0.18), Vector3(0.24, 0.05, 0.42))
	for i in 5:
		_box(body, "black", Vector3(0, 0.34, 0.02 + i * 0.085), Vector3(0.4, 0.22, 0.025))
	for sgn: float in [-1.0, 1.0]:
		_tube(body, "steel", Vector3(sgn * 0.2, 0.26, 0.26), 0.055, 0.055, 0.36)
		_tube(body, "glow_pink", Vector3(sgn * 0.2, 0.26, 0.45), 0.04, 0.04, 0.02, 10)
		_box(body, "steel", Vector3(sgn * 0.11, 0.34, -0.38), Vector3(0.025, 0.05, 0.6))
	_tube(body, "steel", Vector3(0, 0.34, -0.42), 0.055, 0.075, 0.68)
	_tube(body, "gun", Vector3(0, 0.34, -0.12), 0.11, 0.13, 0.12)
	for i in 3:
		_ring(body, "glow_pink", Vector3(0, 0.34, -0.26 - i * 0.17), 0.075, 0.118)
	_tube(body, "gun", Vector3(0, 0.34, -0.76), 0.1, 0.08, 0.1)
	_tube(body, "glow_pink", Vector3(0, 0.34, -0.815), 0.062, 0.062, 0.02, 14)


static func _mine(body: Array, extra: Array) -> void:
	_can(body, "gun", Vector3(0, 0.07, 0), 0.5, 0.14, Vector3.UP, 0.4)
	_can(body, "yellow", Vector3(0, 0.155, 0), 0.34, 0.035, Vector3.UP, 0.31)
	_can(body, "black", Vector3(0, 0.19, 0), 0.23, 0.05, Vector3.UP, 0.2)
	for i in 8:
		var a := TAU * i / 8.0
		var out := Vector3(cos(a), 0.0, sin(a))
		_can(body, "steel", out * 0.53 + Vector3(0, 0.09, 0), 0.055, 0.19, out, 0.0)
		var b := a + PI / 8.0
		_can(body, "black", Vector3(cos(b) * 0.39, 0.15, sin(b) * 0.39), 0.035, 0.03)
	var lamp: Array = []
	_can(lamp, "glow_red", Vector3(0, 0.0, 0), 0.14, 0.07, Vector3.UP, 0.07)
	_can(lamp, "glow_red", Vector3(0, 0.06, 0), 0.07, 0.05, Vector3.UP, 0.02)
	extra.append(["lamp", lamp, Vector3(0, 0.245, 0)])


static func _emp(body: Array) -> void:
	_can(body, "gun", Vector3(0, 0.06, 0), 0.3, 0.12, Vector3.UP, 0.22)
	_can(body, "steel", Vector3(0, 0.3, 0), 0.07, 0.4)
	for i in 3:
		_can(body, "glow_cyan", Vector3(0, 0.19 + i * 0.12, 0), 0.19 - i * 0.03, 0.035)
		_can(body, "gun", Vector3(0, 0.235 + i * 0.12, 0), 0.15 - i * 0.025, 0.05)
	_can(body, "steel", Vector3(0, 0.55, 0), 0.09, 0.08, Vector3.UP, 0.04)
	_can(body, "glow_cyan", Vector3(0, 0.62, 0), 0.06, 0.07, Vector3.UP, 0.02)
	for sgn: float in [-1.0, 1.0]:
		_box(body, "yellow", Vector3(sgn * 0.25, 0.14, 0), Vector3(0.06, 0.16, 0.1), Vector3(0, 0, sgn * 0.4))
