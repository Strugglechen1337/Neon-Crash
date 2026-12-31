class_name FireTrail
extends MeshInstance3D
## Brennende Reifenspuren: liegende Glut und stehende Flammen dort, wo die Hinterräder waren.
## Die Spur bleibt in der Welt liegen, ihr Anfang hängt immer genau am Rad.

const LIFE := 1.15
const STEP := 0.4

var source: Node3D
var wheels: Array[Vector3] = []  # Aufstandspunkte im Koordinatensystem der Quelle
var burning := false
var color := Color(1.0, 0.45, 0.08)
var power := 1.0

var _runs: Array = []  # zusammenhängende Stücke: [{pts: [[Orte je Rad], Alter, Weg, Farbe, Stärke]}]
var _open := false
var _run := 0.0
var _mesh := ImmediateMesh.new()

static var _mat: ShaderMaterial


func _ready() -> void:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/fire_trail.gdshader")
	top_level = true
	mesh = _mesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	global_transform = Transform3D.IDENTITY


func _process(dt: float) -> void:
	for run: Array in _runs:
		for p: Array in run:
			p[1] += dt
		while not run.is_empty() and float(run[0][1]) > LIFE:
			run.pop_front()
	while _runs.size() > (1 if _open else 0) and (_runs[0] as Array).size() < 2:
		_runs.pop_front()
	if burning and is_instance_valid(source) and source.is_inside_tree():
		_lay()
	else:
		_open = false
	_draw_runs()


func _lay() -> void:
	var xf := source.get_global_transform_interpolated()
	var at: Array[Vector3] = []
	for w in wheels:
		var p := xf * w
		p.y = 0.05
		at.append(p)
	var here := [at, 0.0, _run, color, power]
	if not _open:
		_open = true
		_runs.append([here, here.duplicate()])
		return
	var run: Array = _runs[-1]
	if run.size() < 2:
		run.append(here)
		return
	var moved := (run[-2][0][0] as Vector3).distance_to(at[0])
	if moved > 6.0:  # Versetzt (Neustart, Korrektur): keinen Strich quer über die Strecke ziehen
		_open = false
		return
	here[2] = float(run[-2][2]) + moved
	_run = here[2]
	# Der letzte Punkt folgt dem Rad, bis er weit genug vom vorletzten entfernt ist.
	run[-1] = here
	if moved >= STEP:
		run.append(here.duplicate())


func _draw_runs() -> void:
	_mesh.clear_surfaces()
	for run: Array in _runs:
		if run.size() < 2:
			continue
		for w in wheels.size():
			_band(run, w, false)
			_band(run, w, true)


func _band(run: Array, wheel: int, standing: bool) -> void:
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _mat)
	for i in run.size():
		var here: Vector3 = run[i][0][wheel]
		var next: Vector3 = run[mini(i + 1, run.size() - 1)][0][wheel]
		var prev: Vector3 = run[maxi(i - 1, 0)][0][wheel]
		var side := (next - prev).cross(Vector3.UP).normalized()
		var left := 1.0 - clampf(float(run[i][1]) / LIFE, 0.0, 1.0)
		var strength := float(run[i][4])
		var col: Color = run[i][3]
		col.a = left * left * clampf(strength, 0.0, 1.0)
		for edge in 2:
			_mesh.surface_set_color(col)
			_mesh.surface_set_uv(Vector2(float(edge), float(run[i][2])))
			_mesh.surface_set_uv2(Vector2(1.0 if standing else 0.0, 0.0))
			if standing:
				var high := (0.16 + 0.34 * left) * (0.6 + 0.4 * strength)
				_mesh.surface_add_vertex(here + Vector3.UP * high * edge)
			else:
				var wide := 0.14 + 0.07 * strength
				_mesh.surface_add_vertex(here + side * wide * (float(edge) * 2.0 - 1.0))
	_mesh.surface_end()
