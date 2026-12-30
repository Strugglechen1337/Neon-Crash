class_name CityDressing
## Ausstattung am Streckenrand: Zuschauer, Läden, Reklame, Container, Startampel,
## Neon-Tunnel. Feste Reihenfolge (kein Zufall), damit alle Spieler dasselbe sehen.

const DIR := "res://assets/models/city/%s.glb"
const PEOPLE := ["man-in-hoodie", "woman-in-denim-jacket", "man-with-backpack", "woman-in-tracksuit"]
const SIGNS := ["billboard_night_sector", "billboard_ion_grid", "billboard_vector_lane"]

static var _graded := {}
static var _solid: Array = []  # Gebäude als [Kehrwert der Lage, Grundkörper]


## Merkt sich alles Hohe, das schon steht, damit nichts hineingebaut wird.
static func _remember_buildings(t: Node) -> void:
	_solid.clear()
	for c in t.get_children():
		var mi := c as MeshInstance3D
		if mi == null or mi.mesh == null or c.has_meta("span"):
			continue
		var box := mi.mesh.get_aabb()
		if box.size.y * mi.scale.y > 3.0 and maxf(box.size.x, box.size.z) * mi.scale.x < 60.0:
			_solid.append([mi.transform.affine_inverse(), box])


## Passt ein Rechteck (Breite quer zur Blickrichtung, Tiefe) hier hin?
static func fits(at: Vector2, yaw: float, width: float, depth: float) -> bool:
	var basis := Basis(Vector3.UP, yaw)
	for x in 5:
		for z in 4:
			var q := Vector3(at.x, 1.0, at.y) + basis * Vector3(width * (x / 4.0 - 0.5), 0.0, depth * (z / 3.0 - 0.5))
			for solid: Array in _solid:
				var local: Vector3 = (solid[0] as Transform3D) * q
				var box: AABB = solid[1]
				if local.x > box.position.x and local.x < box.end.x and local.z > box.position.z and local.z < box.end.z:
					return false
	return true


static func _mobile() -> bool:
	return OS.has_feature("mobile")


static func _far(node: Node, dist: float) -> void:
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = dist


## Dunkelt helle Modelle für die Nacht ab; Leuchtflächen bleiben. Material je Vorlage nur einmal.
static func _night(node: Node, shade: float) -> void:
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s) as StandardMaterial3D
			if m == null:
				continue
			var key := "%d_%.2f" % [m.get_instance_id(), shade]
			if not _graded.has(key):
				var d: StandardMaterial3D = m.duplicate()
				if not d.emission_enabled:
					d.albedo_color = Color(d.albedo_color.r * shade, d.albedo_color.g * shade, d.albedo_color.b * shade * 1.15, d.albedo_color.a)
				else:
					d.emission_energy_multiplier = maxf(d.emission_energy_multiplier, 1.8)
				_graded[key] = d
			mi.set_surface_override_material(s, _graded[key])


static func place(parent: Node, name: String, at: Vector2, yaw: float, scale := 1.0, y := 0.2, shade := 0.5, dist := 130.0) -> Node3D:
	var n: Node3D = (load(DIR % name) as PackedScene).instantiate()
	n.position = Vector3(at.x, y, at.y)
	n.rotation.y = yaw
	n.scale = Vector3.ONE * scale
	parent.add_child(n)
	if shade < 1.0:
		_night(n, shade)
	_far(n, dist)
	return n


## Zuschauer mit leicht versetzter Bewegung.
static func person(parent: Node, at: Vector2, yaw: float, idx: int, y := 0.2) -> void:
	var n := place(parent, PEOPLE[idx % PEOPLE.size()], at, yaw, 1.25, y, 1.0, 55.0 if _mobile() else 80.0)
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ap: AnimationPlayer in n.find_children("*", "AnimationPlayer", true, false):
		ap.get_animation("Idle").loop_mode = Animation.LOOP_LINEAR
		if ap.is_inside_tree():
			ap.play("Idle")
		else:
			ap.autoplay = "Idle"
		ap.speed_scale = 0.8 + float(idx % 5) * 0.12


## Kleines Podest mit Neonkante, damit man die Leute über der Leitplanke sieht.
static func deck(parent: Node, at: Vector2, yaw: float, size: Vector3) -> void:
	var root := Node3D.new()
	root.position = Vector3(at.x, 0.0, at.y)
	root.rotation.y = yaw
	parent.add_child(root)
	# Lokales -Z zeigt zur Straße
	for part: Array in [[size, Vector3(0, size.y * 0.5, 0), TrackBuilder._mat(Color("161b26"), 0.6, 0.3)],
			[Vector3(size.x, 0.06, 0.06), Vector3(0, size.y - 0.04, -size.z * 0.5 - 0.02), _glow(Color("ffae3d"), 1.2)]]:
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = part[0]
		mi.mesh = box
		mi.material_override = part[2]
		mi.position = part[1]
		mi.visibility_range_end = 130.0
		root.add_child(mi)


static func billboard(parent: Node, at: Vector2, yaw: float, idx: int) -> void:
	var n := place(parent, "billboard", at, yaw, 2.0, 0.2, 0.4)
	var tex_path := "res://assets/textures/arcade_pack_20261229/%s.png" % SIGNS[idx % SIGNS.size()]
	var screen := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(3.5, 1.75)
	screen.mesh = quad
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = load(tex_path)
	m.albedo_color = Color(1.35, 1.35, 1.35)
	screen.material_override = m
	screen.position = Vector3(0, 3.85, 0.79)
	screen.visibility_range_end = 150.0
	n.add_child(screen)


static func _glow(col: Color, energy: float) -> StandardMaterial3D:
	return TrackBuilder._mat(col, 0.3, 0.1, col, energy)


## Leuchtende Rahmen quer über die Straße: Durchfahrt wie durch einen Tunnel.
static func neon_tunnel(parent: Node, pts: Array[Vector2], from: int, count: int, half_w: float, a: Color, b: Color) -> void:
	for i in count:
		var p := pts[(from + i) % pts.size()]
		var d := (pts[(from + i + 1) % pts.size()] - p).normalized()
		var root := Node3D.new()
		root.set_meta("span", true)
		root.position = Vector3(p.x, 0.0, p.y)
		root.rotation.y = atan2(-d.x, -d.y)
		parent.add_child(root)
		var mat := _glow(a if i % 2 == 0 else b, 2.2)
		var w := half_w + 1.4
		var parts := [
			[Vector3(0.35, 6.0, 0.35), Vector3(-w, 3.0, 0), 0.0],
			[Vector3(0.35, 6.0, 0.35), Vector3(w, 3.0, 0), 0.0],
			[Vector3(5.2, 0.35, 0.35), Vector3(-w + 1.9, 7.7, 0), 0.74],
			[Vector3(5.2, 0.35, 0.35), Vector3(w - 1.9, 7.7, 0), -0.74],
			[Vector3((w - 3.8) * 2.0, 0.35, 0.35), Vector3(0, 9.4, 0), 0.0],
		]
		for part: Array in parts:
			var mi := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = part[0]
			mi.mesh = box
			mi.material_override = mat
			mi.position = part[1]
			mi.rotation.z = part[2]
			root.add_child(mi)


static func circuit(t: TrackBuilder, acc_a: Color, acc_b: Color, is_docks: bool) -> void:
	var pts := t.spline_pts
	var n := pts.size()
	var half := t.road_half_w
	_remember_buildings(t)
	var slot := 0
	var tunnels: Array[int] = [3, t.waypoints.size() * 3 / 5]
	for i in range(1, n, 3):
		var p := pts[i]
		var d := (pts[(i + 1) % n] - p).normalized()
		var side := Vector2(-d.y, d.x)
		# Unter den Neon-Rahmen und am Start bleibt der Gehweg frei.
		var reserved := i <= 12
		for wp in tunnels:
			reserved = reserved or (i >= wp * 10 and i <= wp * 10 + 9)
		for sgn: float in [-1.0, 1.0]:
			slot += 1
			var out := side * sgn
			var face := atan2(out.x, out.y)  # lokales -Z zeigt zur Straße
			var spot := p + out * (half + 2.5)
			if reserved or t._road_distance(spot) < half + 1.6 or t._shortcut_distance(spot) < 6.0:
				continue
			match slot % 9:
				1, 5, 8:
					# Zuschauergruppe auf einem Podest hinter der Leitplanke
					var crowd := 2 if _mobile() else 3
					var mid := p + out * (half + 3.0)
					var length := float(crowd) * 1.6
					if not fits(mid, face, length, 2.4):
						continue
					deck(t, mid, face, Vector3(length, 0.7, 2.2))
					for k in crowd:
						var q := mid + d * (float(k) - float(crowd - 1) * 0.5) * 1.4 + out * (float(k % 2) * 0.7 - 0.4)
						person(t, q, face + PI, slot + k, 0.7)
				3:
					var at := p + out * (half + 4.4)
					if is_docks:
						var along := atan2(-d.x, -d.y)
						if fits(at, along, 3.2, 7.6):
							place(t, "shipping-container-proz", at, along + PI * 0.5, 1.2, 0.2, 0.55)
					elif fits(at, face, 7.4, 3.0):
						billboard(t, at, face + PI, slot)
				7:
					var at := p + out * (half + 3.0)
					if fits(at, face, 3.6, 1.8):
						place(t, ["dumpster", "cardboard-box-stack", "utility-cabinet", "construction-barrier"][(slot / 9) % 4], at, face, 1.4)
		# Kamera-Drohnen über der Strecke
		if i % 24 == 1:
			var drone := place(t, "camera-drone", p + side * (half * 0.6), atan2(d.x, d.y), 3.5, 8.5, 0.9)
			drone.set_meta("span", true)

	# Start: Ampelbrücke und Tribüne voller Leute
	var start := pts[5]
	var dir := (pts[6] - start).normalized()
	var yaw := atan2(-dir.x, -dir.y)
	var gantry := place(t, "start-light-gantry", start, yaw, 1.0, 0.0, 0.7, 200.0)
	gantry.scale = Vector3((half + 1.6) / 5.0, 1.35, 1.35)
	gantry.set_meta("span", true)
	for sgn: float in [-1.0, 1.0]:
		var out := Vector2(-dir.y, dir.x) * sgn
		var stand := start - dir * 8.0 + out * (half + 4.6)
		var face := atan2(out.x, out.y)
		if t._road_distance(stand) > half + 3.5 and fits(stand, face, 8.6, 4.8):
			place(t, "grandstand", stand, face + PI, 0.65, 0.2, 0.6, 180.0)
			for k in (3 if _mobile() else 5):
				person(t, stand - out * 3.1 + dir * (float(k) - 2.0) * 1.5, face + PI, k + int(sgn) + 2)

	# Neon-Tunnel auf zwei Abschnitten
	for wp in tunnels:
		neon_tunnel(t, pts, wp * 10 + 1, 7, half, acc_a, acc_b)


## Scrap-Arena: Ränge und Publikum hinter der Wand.
static func arena(t: TrackBuilder) -> void:
	var r := t.arena_radius
	for i in 12:
		var a := TAU * (float(i) + 0.5) / 12.0
		var out := Vector2(cos(a), sin(a))
		var face := atan2(-out.x, -out.y)
		if i % 2 == 0:
			place(t, "grandstand", out * (r + 9.0), face, 1.3, 1.4, 0.6, 220.0)
			for k in (3 if _mobile() else 6):
				var tang := Vector2(-out.y, out.x)
				person(t, out * (r + 3.2) + tang * (float(k) - 2.5) * 1.8, face, i + k, 3.0)
		else:
			billboard(t, out * (r + 4.0), face, i / 2)
