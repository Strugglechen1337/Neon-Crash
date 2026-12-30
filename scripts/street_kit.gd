class_name StreetKit
extends RefCounted
## Bausteine für die Stadtstrecke: lädt Gebäude, Schilder und Läden aus
## assets/models/street, fasst sie je Material zusammen und stellt sie auf den Boden.

const DIR := "res://assets/models/street/"

static var _cache := {}


## Mesh mit Mittelpunkt in x/z und Unterkante bei y=0. `part` wählt einen
## benannten Teil eines Sammelmodells, `height` skaliert auf diese Höhe (0 = Originalmaß).
static func mesh(file: String, part := "", height := 0.0) -> ArrayMesh:
	var key := "%s|%s|%s" % [file, part, height]
	if not _cache.has(key):
		_cache[key] = _load(DIR + file + ".glb", part, height)
	return _cache[key]


static func place(parent: Node3D, m: ArrayMesh, pos: Vector3, yaw: float, scale := 1.0) -> MeshInstance3D:
	if m == null:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	mi.rotation.y = yaw
	mi.scale = Vector3.ONE * scale
	parent.add_child(mi)
	return mi


static func _load(path: String, part: String, height: float) -> ArrayMesh:
	if not ResourceLoader.exists(path):
		return null
	var root: Node = (load(path) as PackedScene).instantiate()
	var parts: Array = []
	var regex := RegEx.create_from_string("$^")
	if part.is_empty():
		VehicleRig._collect(root, Transform3D.IDENTITY, "", regex, parts, {})
	else:
		var node := root.find_child(part, true, false)
		if node:
			var xform := Transform3D.IDENTITY
			var up := node.get_parent()
			while up is Node3D:
				xform = (up as Node3D).transform * xform
				up = up.get_parent()
			VehicleRig._collect(node, xform, "", regex, parts, {})
	var out: ArrayMesh = null
	if not parts.is_empty():
		var box := VehicleRig._bounds(parts)
		var s := height / box.size.y if height > 0.0 else 1.0
		var c := box.get_center()
		var place_xf := Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3(-c.x, -box.position.y, -c.z) * s)
		out = VehicleRig._merge(parts, place_xf)
	root.free()
	if out != null and path.ends_with("downtown.glb"):
		_night_glow(out)
	return out


## Die Fassaden sind für Tageslicht gemalt; ein schwacher warmer Schein hält sie nachts lesbar.
static func _night_glow(m: ArrayMesh) -> void:
	for surface in m.get_surface_count():
		var mat := m.surface_get_material(surface) as StandardMaterial3D
		if mat == null or mat.albedo_texture == null:
			continue
		mat.emission_enabled = true
		mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		mat.emission = Color("ffc27a")
		mat.emission_texture = mat.albedo_texture
		mat.emission_energy_multiplier = 0.16
