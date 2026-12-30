class_name VehicleRig
extends RefCounted
## Bereitet ein detailliertes Fahrzeugmodell auf: richtet es anhand der Räder aus
## (Front -Z, Boden y=0), fasst die Karosserie je Material zusammen (wenige
## Zeichenaufrufe) und liefert jedes Rad als eigenes, drehbares Teil.

const LENGTH := 3.7
const WHEEL_PATTERN := "(?i)(whe{1,2}l{1,2}(?!ing)[a-z0-9]*)_(fl|fr|rl|rr)$"

static var _cache := {}


## { body: ArrayMesh, wheels: [{mesh, center, radius, front}], size: Vector3 }
static func get_data(path: String) -> Dictionary:
	if not _cache.has(path):
		_cache[path] = _prepare(path)
	return _cache[path]


static func _prepare(path: String) -> Dictionary:
	if not ResourceLoader.exists(path):
		return {}
	var scene: PackedScene = load(path)
	if scene == null:
		return {}
	var root := scene.instantiate()
	var regex := RegEx.create_from_string(WHEEL_PATTERN)
	var body_parts: Array = []
	var wheel_parts := {}
	_collect(root, Transform3D.IDENTITY, "", regex, body_parts, wheel_parts)
	var result := {}
	if wheel_parts.size() == 4 and not body_parts.is_empty():
		result = _assemble(body_parts, wheel_parts)
	root.free()
	return result


static func _collect(node: Node, xform: Transform3D, wheel: String, regex: RegEx, body: Array, wheels: Dictionary) -> void:
	if node is Node3D:
		xform = xform * (node as Node3D).transform
	if wheel.is_empty():
		var hit := regex.search(str(node.name))
		if hit:
			wheel = hit.get_string(2).to_lower()
	if node is MeshInstance3D and (node as MeshInstance3D).mesh:
		var part := {"mi": node, "xform": xform}
		if wheel.is_empty():
			body.append(part)
		else:
			if not wheels.has(wheel):
				wheels[wheel] = []
			wheels[wheel].append(part)
	for child in node.get_children():
		_collect(child, xform, wheel, regex, body, wheels)


static func _bounds(parts: Array) -> AABB:
	var box := AABB()
	var first := true
	for part in parts:
		var b: AABB = part.xform * (part.mi as MeshInstance3D).get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


static func _assemble(body: Array, wheels: Dictionary) -> Dictionary:
	var centers := {}
	var all: Array = body.duplicate()
	for key in wheels:
		centers[key] = _bounds(wheels[key]).get_center()
		all.append_array(wheels[key])
	var forward: Vector3 = (centers.fl + centers.fr) * 0.5 - (centers.rl + centers.rr) * 0.5
	forward.y = 0.0
	var turn := Basis(Vector3.UP, atan2(forward.x, forward.z) * -1.0 + PI)
	# Erst drehen, dann Größe und Nullpunkt aus den gedrehten Maßen bestimmen.
	var rotated: Array = []
	for part in all:
		rotated.append({"mi": part.mi, "xform": Transform3D(turn) * part.xform})
	var box := _bounds(rotated)
	var s := LENGTH / box.size.z
	var c := box.get_center()
	var place := Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3(-c.x, -box.position.y, -c.z) * s) * Transform3D(turn)
	var out := {"body": _merge(body, place), "wheels": [], "size": box.size * s}
	# Eckfarben von Anfang an nutzen (weiß, solange heil): Schäden dunkeln sie später ab,
	# ohne dass beim ersten Treffer ein neuer Shader übersetzt werden muss.
	var shell: ArrayMesh = out.body
	for surface in shell.get_surface_count():
		var paint := shell.surface_get_material(surface) as StandardMaterial3D
		if paint:
			paint.vertex_color_use_as_albedo = true
	for key in ["fl", "fr", "rl", "rr"]:
		var center: Vector3 = place * (centers[key] as Vector3)
		var local := Transform3D(Basis.IDENTITY, -center) * place
		out.wheels.append({
			"mesh": _merge(wheels[key], local),
			"center": center,
			"radius": maxf(0.15, center.y),
			"front": key.begins_with("f"),
		})
	return out


static func _merge(parts: Array, outer: Transform3D) -> ArrayMesh:
	var tools := {}
	for part in parts:
		var mi: MeshInstance3D = part.mi
		var xform: Transform3D = outer * part.xform
		for surface in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(surface)
			if not tools.has(mat):
				tools[mat] = SurfaceTool.new()
			var source: Mesh = mi.mesh
			var index := surface
			if xform.basis.determinant() < 0.0:
				source = _flipped(mi.mesh, surface)
				index = 0
			(tools[mat] as SurfaceTool).append_from(source, index, xform)
	var mesh := ArrayMesh.new()
	for mat in tools:
		(tools[mat] as SurfaceTool).commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _finish(mat))
	return mesh


## Gespiegelte Teile brauchen die umgekehrte Dreiecksreihenfolge.
static func _flipped(source: Mesh, surface: int) -> ArrayMesh:
	var arrays := source.surface_get_arrays(surface)
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in range(0, indices.size() - 2, 3):
		var keep := indices[i]
		indices[i] = indices[i + 2]
		indices[i + 2] = keep
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _finish(mat: Material) -> Material:
	if not mat is StandardMaterial3D:
		return mat
	var out: StandardMaterial3D = mat.duplicate()
	out.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if "bodymat" in mat.resource_name.to_lower():
		out.clearcoat_enabled = true
		out.clearcoat = 0.6
		out.clearcoat_roughness = 0.15
	return out
