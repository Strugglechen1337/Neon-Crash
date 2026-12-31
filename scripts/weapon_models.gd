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
			_metal(m, Color("34383d"), 0.9, 0.62)
		"steel":
			_metal(m, Color("8d939a"), 1.0, 0.46)
		"brass":
			_metal(m, Color("b08a46"), 1.0, 0.42)
		"copper":
			_metal(m, Color("b8663a"), 1.0, 0.45)
		"olive":
			_metal(m, Color("475030"), 0.45, 0.75)
		"white":
			_metal(m, Color("a9aca8"), 0.35, 0.6)
		"red":
			_metal(m, Color("7a1c14"), 0.35, 0.6)
		"yellow":
			_metal(m, Color("a8781a"), 0.35, 0.65)
		"black":
			_metal(m, Color("14161a"), 0.45, 0.85)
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
	# Abnutzung, Kratzer und Plattenfugen aus den Blech-Texturen (Poly Haven, CC0)
	m.albedo_texture = load("res://assets/textures/metal_wear.png")
	m.roughness = rough
	m.roughness_texture = load("res://assets/textures/metal_plate_arm.jpg")
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.normal_enabled = true
	m.normal_texture = load("res://assets/textures/metal_plate_normal.jpg")
	m.normal_scale = 0.9
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 1.7
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	# Schmale Lichtkante, damit sich die Umrisse auch nachts abheben
	m.rim_enabled = true
	m.rim = 0.25
	m.rim_tint = 0.5


static func _light(m: StandardMaterial3D, col: Color) -> void:
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 2.6


# --- Bausteine -----------------------------------------------------------

## Zylinder oder Kegel längs der Z-Achse; `r_front` ist der Radius vorne (-Z).
static func _tube(list: Array, mat: String, at: Vector3, r_front: float, r_back: float, length: float, sides := 24) -> void:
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
	c.radial_segments = 24
	c.rings = 1
	var basis := Basis() if axis == Vector3.UP else Basis(Vector3.UP.cross(axis).normalized(), Vector3.UP.angle_to(axis))
	list.append([mat, c, Transform3D(basis, at)])


## Kasten mit gefasten Kanten: die Fase fängt Licht, sonst wirkt alles wie Spielklötze.
static func _box(list: Array, mat: String, at: Vector3, size: Vector3, rot := Vector3.ZERO) -> void:
	var h := size * 0.5
	var c := minf(0.018, minf(h.x, minf(h.y, h.z)) * 0.45)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Je Ecke drei Punkte: einer auf jeder angrenzenden Fläche
	var corner := func(sg: Vector3, axis: int) -> Vector3:
		var v := Vector3(sg.x * (h.x - c), sg.y * (h.y - c), sg.z * (h.z - c))
		v[axis] = sg[axis] * h[axis]
		return v
	for axis in 3:
		var u := (axis + 1) % 3
		var w := (axis + 2) % 3
		for side: float in [-1.0, 1.0]:
			var quad: Array = []
			for d: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var sg := Vector3.ZERO
				sg[axis] = side
				sg[u] = d.x
				sg[w] = d.y
				quad.append(corner.call(sg, axis))
			var n := Vector3.ZERO
			n[axis] = side
			_face(st, quad, n)
		# Fasen längs dieser Achse
		for su: float in [-1.0, 1.0]:
			for sw: float in [-1.0, 1.0]:
				var a := Vector3.ZERO
				a[axis] = -1.0
				a[u] = su
				a[w] = sw
				var b := a
				b[axis] = 1.0
				var n := Vector3.ZERO
				n[u] = su
				n[w] = sw
				_face(st, [corner.call(a, u), corner.call(b, u), corner.call(b, w), corner.call(a, w)], n.normalized())
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var sg := Vector3(sx, sy, sz)
				_face(st, [corner.call(sg, 0), corner.call(sg, 1), corner.call(sg, 2)], sg.normalized())
	st.index()  # ohne Index gingen die Flächen beim Zusammenfassen mit Rundteilen verloren
	list.append([mat, st.commit(), Transform3D(Basis.from_euler(rot), at)])


## Ebene Fläche (Drei- oder Viereck) mit Blick in Richtung `n`.
static func _face(st: SurfaceTool, points: Array, n: Vector3) -> void:
	for k in range(1, points.size() - 1):
		var a: Vector3 = points[0]
		var b: Vector3 = points[k]
		var c: Vector3 = points[k + 1]
		if (b - a).cross(c - a).dot(n) > 0.0:  # Vorderseite läuft im Uhrzeigersinn
			var swap := b
			b = c
			c = swap
		for p: Vector3 in [a, b, c]:
			st.set_normal(n)
			st.set_tangent(Plane(1, 0, 0, 1))
			st.set_uv(Vector2.ZERO)
			st.add_vertex(p)


## Schraubenkranz um eine Achse.
static func _bolts(list: Array, mat: String, at: Vector3, radius: float, count: int, axis := Vector3.UP, size := 0.018) -> void:
	var side := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.UP).normalized()
	for i in count:
		_can(list, mat, at + side.rotated(axis.normalized(), TAU * i / count) * radius, size, size * 1.2, axis.normalized())


## Kabel oder Schlauch durch mehrere Punkte.
static func _hose(list: Array, mat: String, points: Array, radius: float) -> void:
	for i in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		_can(list, mat, (a + b) * 0.5, radius, a.distance_to(b) + radius, (b - a).normalized())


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
			"spikes":
				_spikes(body)
			"emp":
				_emp(body)
		var out: Array = [{"name": "body", "mesh": _merge(body), "at": Vector3.ZERO}]
		for part: Array in extra:
			out.append({"name": part[0], "mesh": _merge(part[1]), "at": part[2]})
		_cache[kind] = out
	return _cache[kind]


# --- Die Waffen ------------------------------------------------------------

static func _minigun(body: Array, extra: Array) -> void:
	# Lafette mit Drehkranz
	_can(body, "gun", Vector3(0, 0.04, 0.05), 0.22, 0.08, Vector3.UP, 0.19)
	_bolts(body, "steel", Vector3(0, 0.085, 0.05), 0.16, 8)
	_can(body, "steel", Vector3(0, 0.13, 0.05), 0.08, 0.1)
	_box(body, "gun", Vector3(0, 0.17, 0.05), Vector3(0.36, 0.05, 0.2))
	for sgn: float in [-1.0, 1.0]:
		_box(body, "gun", Vector3(sgn * 0.17, 0.3, 0.05), Vector3(0.045, 0.26, 0.2))
		_can(body, "steel", Vector3(sgn * 0.2, 0.34, 0.05), 0.055, 0.035, Vector3.RIGHT)
		_bolts(body, "black", Vector3(sgn * 0.222, 0.34, 0.05), 0.032, 4, Vector3.RIGHT, 0.01)
	# Antriebsgehäuse, Kühlrippen und Motor
	_box(body, "gun", Vector3(0, 0.34, 0.14), Vector3(0.26, 0.23, 0.42))
	_box(body, "black", Vector3(0, 0.465, 0.14), Vector3(0.18, 0.03, 0.34))
	for i in 6:
		_box(body, "steel", Vector3(0, 0.34, 0.01 + i * 0.05), Vector3(0.285, 0.19, 0.016))
	_tube(body, "gun", Vector3(0, 0.34, 0.41), 0.1, 0.1, 0.13)
	_tube(body, "black", Vector3(0, 0.34, 0.5), 0.07, 0.055, 0.07)
	_bolts(body, "steel", Vector3(0, 0.34, 0.477), 0.076, 6, Vector3.BACK, 0.012)
	_box(body, "glow_amber", Vector3(0.0, 0.487, 0.28), Vector3(0.03, 0.012, 0.03))
	# Munitionskiste und Gurt
	_box(body, "olive", Vector3(0.31, 0.22, 0.17), Vector3(0.19, 0.3, 0.34))
	_box(body, "black", Vector3(0.31, 0.375, 0.17), Vector3(0.2, 0.025, 0.35))
	for z: float in [0.06, 0.28]:
		_box(body, "gun", Vector3(0.412, 0.22, z), Vector3(0.012, 0.31, 0.035))
	for i in 15:
		var a := float(i) / 14.0
		var at := Vector3(lerpf(0.31, 0.11, a), 0.4 + sin(a * PI) * 0.11, 0.12)
		_tube(body, "brass", at, 0.009, 0.017, 0.12, 8)
		_box(body, "black", at + Vector3(0, -0.008, 0.02), Vector3(0.018, 0.012, 0.045))
	_hose(body, "black", [Vector3(-0.13, 0.3, 0.33), Vector3(-0.24, 0.26, 0.3), Vector3(-0.22, 0.12, 0.2), Vector3(-0.1, 0.09, 0.12)], 0.022)
	# Laufbündel (dreht sich um die eigene Achse)
	var drum: Array = []
	for i in 6:
		var a := TAU * i / 6.0
		var off := Vector3(cos(a) * 0.082, sin(a) * 0.082, 0.0)
		_tube(drum, "gun", off + Vector3(0, 0, -0.5), 0.023, 0.03, 1.0, 12)
		_tube(drum, "steel", off + Vector3(0, 0, -1.02), 0.03, 0.027, 0.07, 12)
		_tube(drum, "black", off + Vector3(0, 0, -1.058), 0.014, 0.014, 0.006, 10)
	_tube(drum, "steel", Vector3(0, 0, -0.04), 0.13, 0.135, 0.11)
	for z: float in [-0.46, -0.9]:
		_tube(drum, "gun", Vector3(0, 0, z), 0.122, 0.122, 0.045)
		_bolts(drum, "steel", Vector3(0, 0, z - 0.026), 0.082, 6, Vector3.FORWARD, 0.014)
	_tube(drum, "black", Vector3(0, 0, -0.5), 0.028, 0.028, 0.95, 10)
	extra.append(["drum", drum, Vector3(0, 0.34, -0.12)])


static func _rocket_pod(body: Array) -> void:
	_can(body, "gun", Vector3(0, 0.04, 0), 0.24, 0.08, Vector3.UP, 0.2)
	_bolts(body, "steel", Vector3(0, 0.085, 0), 0.17, 8)
	_box(body, "gun", Vector3(0, 0.13, 0), Vector3(0.14, 0.12, 0.34))
	var cells: Array[Vector2] = [Vector2.ZERO]
	for i in 6:
		cells.append(Vector2(cos(TAU * i / 6.0), sin(TAU * i / 6.0)) * 0.165)
	for cell in cells:
		var at := Vector3(cell.x, 0.44 + cell.y, 0.0)
		_tube(body, "olive", at, 0.082, 0.082, 0.8)
		_ring(body, "steel", at + Vector3(0, 0, -0.4), 0.062, 0.086)
		_tube(body, "black", at + Vector3(0, 0, -0.402), 0.064, 0.064, 0.01)
		# Gefechtskopf mit gelbem Band und Zünderspitze
		_tube(body, "white", at + Vector3(0, 0, -0.45), 0.018, 0.052, 0.1)
		_tube(body, "yellow", at + Vector3(0, 0, -0.41), 0.054, 0.056, 0.016)
		_tube(body, "black", at + Vector3(0, 0, -0.51), 0.008, 0.018, 0.03, 10)
		_tube(body, "black", at + Vector3(0, 0, 0.405), 0.06, 0.06, 0.012)
		_tube(body, "glow_orange", at + Vector3(0, 0, 0.413), 0.014, 0.014, 0.006, 8)
	for z: float in [-0.25, 0.24]:
		_ring(body, "gun", Vector3(0, 0.44, z), 0.235, 0.29)
		_bolts(body, "steel", Vector3(0, 0.44, z - 0.03), 0.265, 12, Vector3.FORWARD, 0.013)
	_box(body, "gun", Vector3(0, 0.725, -0.02), Vector3(0.1, 0.05, 0.56))
	_box(body, "black", Vector3(0, 0.765, -0.14), Vector3(0.07, 0.05, 0.11))
	_box(body, "glow_orange", Vector3(0, 0.77, -0.2), Vector3(0.022, 0.02, 0.01))
	_hose(body, "black", [Vector3(0.1, 0.66, 0.38), Vector3(0.24, 0.5, 0.44), Vector3(0.19, 0.24, 0.3), Vector3(0.07, 0.13, 0.17)], 0.018)


static func _rocket(body: Array) -> void:
	_tube(body, "white", Vector3(0, 0, -0.02), 0.085, 0.085, 0.66)
	_tube(body, "gun", Vector3(0, 0, -0.41), 0.055, 0.085, 0.13)
	_tube(body, "black", Vector3(0, 0, -0.5), 0.018, 0.055, 0.06)  # Suchkopf
	_tube(body, "yellow", Vector3(0, 0, -0.24), 0.0865, 0.0865, 0.03)
	_tube(body, "red", Vector3(0, 0, 0.14), 0.0865, 0.0865, 0.025)
	for z: float in [-0.33, 0.0, 0.29]:
		_tube(body, "gun", Vector3(0, 0, z), 0.089, 0.089, 0.012)
	_tube(body, "gun", Vector3(0, 0, 0.34), 0.085, 0.07, 0.07)
	_tube(body, "black", Vector3(0, 0, 0.395), 0.052, 0.065, 0.05)
	_tube(body, "glow_orange", Vector3(0, 0, 0.423), 0.045, 0.045, 0.008, 12)
	for i in 4:
		var a := TAU * i / 4.0 + PI * 0.25
		var out := Vector3(cos(a), sin(a), 0.0)
		_box(body, "gun", out * 0.14 + Vector3(0, 0, 0.25), Vector3(0.13, 0.012, 0.15), Vector3(0, 0, a))
		_box(body, "gun", out * 0.1 + Vector3(0, 0, -0.3), Vector3(0.06, 0.01, 0.06), Vector3(0, 0, a))


static func _laser(body: Array) -> void:
	_can(body, "gun", Vector3(0, 0.04, 0.1), 0.24, 0.08, Vector3.UP, 0.2)
	_bolts(body, "steel", Vector3(0, 0.085, 0.1), 0.17, 8)
	_box(body, "gun", Vector3(0, 0.15, 0.1), Vector3(0.14, 0.13, 0.3))
	_box(body, "gun", Vector3(0, 0.34, 0.2), Vector3(0.3, 0.25, 0.48))
	_box(body, "black", Vector3(0, 0.475, 0.2), Vector3(0.22, 0.035, 0.42))
	_bolts(body, "steel", Vector3(0, 0.497, 0.2), 0.08, 4, Vector3.UP, 0.014)
	for i in 8:
		_box(body, "steel", Vector3(0, 0.34, 0.03 + i * 0.048), Vector3(0.35, 0.2, 0.012))
	_tube(body, "black", Vector3(0, 0.34, 0.47), 0.08, 0.07, 0.07)
	for sgn: float in [-1.0, 1.0]:
		_tube(body, "gun", Vector3(sgn * 0.2, 0.25, 0.24), 0.058, 0.058, 0.38)
		for z: float in [0.09, 0.39]:
			_tube(body, "steel", Vector3(sgn * 0.2, 0.25, z), 0.064, 0.064, 0.035)
		_box(body, "glow_pink", Vector3(sgn * 0.152, 0.4, 0.2), Vector3(0.006, 0.014, 0.3))
		_box(body, "steel", Vector3(sgn * 0.11, 0.34, -0.38), Vector3(0.028, 0.05, 0.66))
		_hose(body, "black", [Vector3(sgn * 0.2, 0.25, 0.05), Vector3(sgn * 0.19, 0.16, -0.08), Vector3(sgn * 0.08, 0.27, -0.14)], 0.02)
	# Lauf mit Kupferspulen
	_tube(body, "steel", Vector3(0, 0.34, -0.42), 0.042, 0.055, 0.7)
	_tube(body, "gun", Vector3(0, 0.34, -0.09), 0.1, 0.12, 0.13)
	for i in 3:
		var z := -0.24 - i * 0.18
		for k in 6:
			_ring(body, "copper", Vector3(0, 0.34, z - k * 0.017), 0.052, 0.094 - absf(k - 2.5) * 0.004)
		_tube(body, "gun", Vector3(0, 0.34, z - 0.115), 0.1, 0.1, 0.018)
	_tube(body, "gun", Vector3(0, 0.34, -0.775), 0.085, 0.07, 0.09)
	_tube(body, "black", Vector3(0, 0.34, -0.823), 0.055, 0.055, 0.01)
	_tube(body, "glow_pink", Vector3(0, 0.34, -0.83), 0.028, 0.028, 0.008, 14)


static func _mine(body: Array, extra: Array) -> void:
	_can(body, "olive", Vector3(0, 0.07, 0), 0.5, 0.11, Vector3.UP, 0.47)
	_can(body, "gun", Vector3(0, 0.015, 0), 0.47, 0.03, Vector3.UP, 0.5)
	_can(body, "olive", Vector3(0, 0.145, 0), 0.4, 0.05, Vector3.UP, 0.33)
	_bolts(body, "steel", Vector3(0, 0.13, 0), 0.43, 16, Vector3.UP, 0.02)
	for i in 8:  # Versteifungsrippen
		var a := TAU * i / 8.0
		_box(body, "gun", Vector3(cos(a) * 0.27, 0.176, sin(a) * 0.27), Vector3(0.15, 0.022, 0.035), Vector3(0, -a, 0))
	_can(body, "steel", Vector3(0, 0.19, 0), 0.17, 0.05, Vector3.UP, 0.15)
	_can(body, "gun", Vector3(0, 0.222, 0), 0.11, 0.02)
	_bolts(body, "black", Vector3(0, 0.218, 0), 0.135, 6, Vector3.UP, 0.016)
	for sgn: float in [-1.0, 1.0]:  # Traggriffe
		_hose(body, "steel", [Vector3(sgn * 0.48, 0.07, -0.12), Vector3(sgn * 0.58, 0.07, -0.08), Vector3(sgn * 0.58, 0.07, 0.08), Vector3(sgn * 0.48, 0.07, 0.12)], 0.016)
	var lamp: Array = []
	_can(lamp, "glow_red", Vector3(0, 0.0, 0), 0.055, 0.04, Vector3.UP, 0.035)
	extra.append(["lamp", lamp, Vector3(0, 0.25, 0)])


## Nagelband quer zur Fahrbahn: Gummimatte, zwei Stahlschienen, zwei Reihen Dorne.
static func _spikes(body: Array) -> void:
	_box(body, "black", Vector3(0, 0.03, 0), Vector3(6.4, 0.05, 0.95))
	for sgn: float in [-1.0, 1.0]:
		_box(body, "gun", Vector3(0, 0.08, sgn * 0.27), Vector3(6.3, 0.07, 0.13))
		for i in 24:
			var x := -3.0 + 6.0 * (i + (0.25 if sgn > 0.0 else -0.25)) / 23.0
			var lean := Vector3(0, 1.0, sgn * 0.4).normalized()
			_can(body, "steel", Vector3(x, 0.11, sgn * 0.27) + lean * 0.16, 0.055, 0.34, lean, 0.0)
		# Endstücke mit Warnleuchte
		_box(body, "yellow", Vector3(sgn * 3.32, 0.09, 0), Vector3(0.26, 0.16, 1.05))
		_box(body, "black", Vector3(sgn * 3.32, 0.18, 0), Vector3(0.27, 0.02, 0.22))
		_can(body, "glow_red", Vector3(sgn * 3.32, 0.22, 0.3), 0.08, 0.08, Vector3.UP, 0.05)
		_can(body, "glow_red", Vector3(sgn * 3.32, 0.22, -0.3), 0.08, 0.08, Vector3.UP, 0.05)


static func _emp(body: Array) -> void:
	_can(body, "gun", Vector3(0, 0.05, 0), 0.3, 0.1, Vector3.UP, 0.25)
	_bolts(body, "steel", Vector3(0, 0.105, 0), 0.21, 10)
	_box(body, "olive", Vector3(0, 0.14, 0), Vector3(0.3, 0.09, 0.3))
	_can(body, "black", Vector3(0, 0.37, 0), 0.075, 0.4)
	for i in 11:  # Kupferwicklung
		_can(body, "copper", Vector3(0, 0.22 + i * 0.027, 0), 0.105, 0.017)
	for i in 3:  # Keramik-Isolatoren
		_can(body, "white", Vector3(0, 0.53 + i * 0.04, 0), 0.1 - i * 0.016, 0.016)
	_can(body, "steel", Vector3(0, 0.66, 0), 0.075, 0.04, Vector3.UP, 0.06)
	_can(body, "glow_cyan", Vector3(0, 0.695, 0), 0.04, 0.035, Vector3.UP, 0.015)
	for i in 4:
		var a := TAU * i / 4.0 + PI * 0.25
		var out := Vector3(cos(a), 0.0, sin(a))
		_hose(body, "steel", [out * 0.2 + Vector3(0, 0.16, 0), out * 0.17 + Vector3(0, 0.5, 0), out * 0.08 + Vector3(0, 0.63, 0)], 0.014)
		_box(body, "glow_cyan", out * 0.215 + Vector3(0, 0.14, 0), Vector3(0.012, 0.02, 0.04), Vector3(0, -a, 0))
