class_name Trail
extends MeshInstance3D
## Band, das einem Knoten folgt und sich zur Kamera dreht (Rauchschweif). Läuft aus und
## entfernt sich selbst, wenn die Quelle verschwunden ist.

var source: Node3D
var back := Vector3.ZERO  # Ansatzpunkt im Koordinatensystem der Quelle
var life := 0.7
var width := 0.18
var grow := 1.5          # zusätzliche Breite am Ende
var col_young := Color(1.0, 0.75, 0.45, 0.95)
var col_old := Color(0.35, 0.36, 0.4, 0.0)

var _points: Array[Array] = []  # [Ort, Alter, Weglänge]
var _run := 0.0
var _mesh := ImmediateMesh.new()

static var _mat: ShaderMaterial


func _ready() -> void:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/trail.gdshader")
	top_level = true
	mesh = _mesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	global_transform = Transform3D.IDENTITY


func _process(dt: float) -> void:
	for p in _points:
		p[1] += dt
	while not _points.is_empty() and float(_points[0][1]) > life:
		_points.pop_front()
	if is_instance_valid(source) and source.is_inside_tree():
		var at := source.get_global_transform_interpolated() * back
		if _points.is_empty():
			_points.append([at, 0.0, _run])
		elif (_points[-1][0] as Vector3).distance_to(at) > 0.45:
			_run += (_points[-1][0] as Vector3).distance_to(at)
			_points.append([at, 0.0, _run])
	elif _points.size() < 2:
		queue_free()
		return
	_draw_band()


func _draw_band() -> void:
	_mesh.clear_surfaces()
	var cam := get_viewport().get_camera_3d()
	if cam == null or _points.size() < 2:
		return
	var eye := cam.get_global_transform_interpolated().origin
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _mat)
	for i in _points.size():
		var here: Vector3 = _points[i][0]
		var next: Vector3 = _points[mini(i + 1, _points.size() - 1)][0]
		var prev: Vector3 = _points[maxi(i - 1, 0)][0]
		var side := (next - prev).cross(eye - here).normalized()
		var age := clampf(float(_points[i][1]) / life, 0.0, 1.0)
		var half := (width + grow * sqrt(age)) * 0.5
		var col := col_young.lerp(col_old, sqrt(age))
		# Kurz nach dem Kopf noch schmal, damit der Schweif aus der Düse kommt
		for s: float in [-1.0, 1.0]:
			_mesh.surface_set_color(col)
			_mesh.surface_set_uv(Vector2(0.5 + s * 0.5, float(_points[i][2])))
			_mesh.surface_add_vertex(here + side * half * s)
	_mesh.surface_end()
