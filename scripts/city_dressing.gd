class_name CityDressing
## Ausstattung am Streckenrand: Zuschauer, Läden, Reklame, Container, Startampel,
## Neon-Tunnel. Feste Reihenfolge (kein Zufall), damit alle Spieler dasselbe sehen.

const DIR := "res://assets/models/city/%s.glb"
const PEOPLE := ["man-in-hoodie", "woman-in-denim-jacket", "man-with-backpack", "woman-in-tracksuit"]
const SIGNS := ["billboard_night_sector", "billboard_ion_grid", "billboard_vector_lane"]

static var _graded := {}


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
	var n := place(parent, PEOPLE[idx % PEOPLE.size()], at, yaw, 1.25, y, 1.0, 70.0 if _mobile() else 110.0)
	for ap: AnimationPlayer in n.find_children("*", "AnimationPlayer", true, false):
		ap.get_animation("Idle").loop_mode = Animation.LOOP_LINEAR
		if ap.is_inside_tree():
			ap.play("Idle")
		else:
			ap.autoplay = "Idle"
		ap.speed_scale = 0.8 + float(idx % 5) * 0.12


## Kleines Podest mit Neonkante, damit man die Leute über der Leitplanke sieht.
static func deck(parent: Node, at: Vector2, yaw: float, size: Vector3) -> void:
	for part: Array in [[size, 0.0, TrackBuilder._mat(Color("161b26"), 0.6, 0.3)], [Vector3(size.x + 0.08, 0.07, size.z + 0.08), size.y * 0.5, _glow(Color("ffae3d"), 1.2)]]:
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = part[0]
		mi.mesh = box
		mi.material_override = part[2]
		mi.position = Vector3(at.x, size.y * 0.5 + float(part[1]), at.y)
		mi.rotation.y = yaw
		mi.visibility_range_end = 130.0
		parent.add_child(mi)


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
	var slot := 0
	for i in range(1, n, 3):
		var p := pts[i]
		var d := (pts[(i + 1) % n] - p).normalized()
		var side := Vector2(-d.y, d.x)
		for sgn: float in [-1.0, 1.0]:
			slot += 1
			var out := side * sgn
			var face := atan2(-out.x, -out.y)  # Blick zur Straße
			var along := atan2(-d.x, -d.y)
			var spot := p + out * (half + 2.5)
			if t._road_distance(spot) < half + 1.6 or t._shortcut_distance(spot) < 6.0:
				continue
			match slot % 9:
				1, 5, 8:
					# Zuschauergruppe hinter der Leitplanke
					var crowd := 2 if _mobile() else 4
					deck(t, spot + out * 0.5, atan2(-d.x, -d.y), Vector3(2.6, 0.7, float(crowd) * 1.6))
					for k in crowd:
						var q := spot + d * (float(k) - 1.5) * 1.5 + out * float(k % 2) * 1.1
						if t._road_distance(q) > half + 1.6:
							person(t, q, face, slot + k, 0.7)
				3:
					if is_docks:
						place(t, "shipping-container-proz", p + out * (half + 4.4), along + PI * 0.5, 1.2, 0.2, 0.55)
					else:
						billboard(t, p + out * (half + 4.6), face, slot)
				7:
					var q := p + out * (half + 3.0)
					place(t, ["dumpster", "cardboard-box-stack", "utility-cabinet", "construction-barrier"][(slot / 9) % 4], q, face, 1.4)
		# Kamera-Drohnen über der Strecke
		if i % 24 == 1:
			var drone := place(t, "camera-drone", p + side * (half * 0.6), atan2(d.x, d.y), 6.0, 7.5, 0.9)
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
		var stand := start - dir * 8.0 + out * (half + 7.0)
		if t._road_distance(stand) > half + 6.0:
			var face := atan2(-out.x, -out.y)
			place(t, "grandstand", stand, face + PI, 1.0, 0.2, 0.6, 180.0)
			for k in (3 if _mobile() else 7):
				person(t, stand - out * 4.2 + dir * (float(k) - 3.0) * 1.6, face, k + int(sgn) + 2)

	# Neon-Tunnel auf zwei Abschnitten
	for wp: int in [3, 6]:
		neon_tunnel(t, pts, wp * 10 + 1, 7, half, acc_a, acc_b)


## Scrap-Arena: Ränge und Publikum hinter der Wand.
static func arena(t: TrackBuilder) -> void:
	var r := t.arena_radius
	for i in 12:
		var a := TAU * (float(i) + 0.5) / 12.0
		var out := Vector2(cos(a), sin(a))
		var face := atan2(-out.x, -out.y)
		if i % 2 == 0:
			place(t, "grandstand", out * (r + 9.0), face + PI, 1.3, 1.4, 0.6, 220.0)
			for k in (3 if _mobile() else 6):
				var tang := Vector2(-out.y, out.x)
				person(t, out * (r + 3.2) + tang * (float(k) - 2.5) * 1.8, face, i + k, 3.0)
		else:
			billboard(t, out * (r + 4.0), face, i / 2)
