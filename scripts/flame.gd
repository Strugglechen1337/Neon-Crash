class_name Flame
extends Node3D
## Flamme an einem Auspuffrohr. Der Ursprung sitzt im Rohr, sie wächst nur nach hinten
## und bleibt damit immer an der Karosserie.

const LENGTH := 1.2
const RADIUS := 0.105

static var _tube: ArrayMesh
static var _shader: Shader

var _outer: ShaderMaterial
var _inner: ShaderMaterial
var _outer_mi: MeshInstance3D
var _inner_mi: MeshInstance3D
var _glow: MeshInstance3D
var _sparks: CPUParticles3D
var _phase := randf() * 20.0


static func create(at: Vector3, sparks := true) -> Flame:
	var f := Flame.new()
	f.position = at
	f._build(sparks)
	return f


## Tropfenförmiger Schlauch entlang +Z, Länge und Radius 1.
static func _make_tube() -> ArrayMesh:
	const RINGS := 18
	const SIDES := 14
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in RINGS + 1:
		var t := float(i) / RINGS
		var r := (0.42 + 0.58 * sin(minf(t * 3.4, 1.0) * PI * 0.5)) * (1.0 - 0.93 * smoothstep(0.25, 1.0, t))
		for k in SIDES + 1:
			var a := TAU * float(k) / SIDES
			st.set_uv(Vector2(float(k) / SIDES, t))
			st.set_normal(Vector3(cos(a), sin(a), 0.0))
			st.add_vertex(Vector3(cos(a) * r, sin(a) * r, t))
	for i in RINGS:
		for k in SIDES:
			var p := i * (SIDES + 1) + k
			var q := p + SIDES + 1
			for v in [p, q, p + 1, p + 1, q, q + 1]:
				st.add_index(v)
	return st.commit()


func _layer(diamonds: float) -> Array:
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	mat.set_shader_parameter("seed", _phase + diamonds * 7.0)
	mat.set_shader_parameter("diamonds", diamonds)
	var mi := MeshInstance3D.new()
	mi.mesh = _tube
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return [mi, mat]


func _build(sparks: bool) -> void:
	if _tube == null:
		_tube = _make_tube()
		_shader = load("res://shaders/flame.gdshader")
	var outer := _layer(0.0)
	_outer_mi = outer[0]
	_outer = outer[1]
	var inner := _layer(1.0)
	_inner_mi = inner[0]
	_inner = inner[1]
	_glow = Fx.glow_sprite(Color("ffa040"), 0.36).duplicate()
	_glow.material_override = (_glow.mesh as QuadMesh).material.duplicate()
	_glow.position = Vector3(0, 0, 0.1)
	add_child(_glow)
	if sparks:
		_sparks = CPUParticles3D.new()
		_sparks.local_coords = true  # fliegen mit dem Auto, nichts reißt ab
		_sparks.amount = 7
		_sparks.set_particle_flag(CPUParticles3D.PARTICLE_FLAG_ALIGN_Y_TO_VELOCITY, true)
		_sparks.lifetime = 0.22
		_sparks.direction = Vector3(0, 0, 1)
		_sparks.spread = 11.0
		_sparks.initial_velocity_min = 3.5
		_sparks.initial_velocity_max = 7.5
		_sparks.gravity = Vector3(0, -3.0, 0)
		_sparks.scale_amount_min = 0.5
		_sparks.scale_amount_max = 1.3
		var bit := BoxMesh.new()
		bit.size = Vector3(0.009, 0.075, 0.009)
		var m := Fx.glow_mat(Color.WHITE)
		m.vertex_color_use_as_albedo = true
		bit.material = m
		_sparks.mesh = bit
		_sparks.emitting = false
		add_child(_sparks)
	set_level(0.0, Color.WHITE, Color.WHITE, Color.WHITE)


## level 0 aus, 1 voller Schub, darüber der Stoß beim Zünden.
func set_level(level: float, core: Color, mid: Color, tail: Color) -> void:
	visible = level > 0.02
	if _sparks:
		_sparks.emitting = level > 0.75
	if not visible:
		return
	var t := Time.get_ticks_msec() * 0.001 + _phase
	var flicker := 1.0 + 0.09 * sin(t * 47.0) + 0.06 * sin(t * 83.0)
	var long := LENGTH * level * flicker
	var wide := RADIUS * clampf(0.55 + level * 0.5, 0.0, 1.2)
	_outer_mi.scale = Vector3(wide, wide, long)
	_inner_mi.scale = Vector3(wide * 0.5, wide * 0.5, long * 0.55)
	for m: ShaderMaterial in [_outer, _inner]:
		m.set_shader_parameter("mid_col", mid)
		m.set_shader_parameter("tail_col", tail)
		m.set_shader_parameter("power", clampf(level * 1.6, 0.0, 1.0))
	_outer.set_shader_parameter("core_col", core)
	_inner.set_shader_parameter("core_col", Color(0.75, 0.88, 1.0))
	_inner.set_shader_parameter("mid_col", Color(0.35, 0.55, 1.0).lerp(mid, 0.35))
	_inner.set_shader_parameter("tail_col", mid)
	_glow.scale = Vector3.ONE * (0.45 + level * 0.55) * flicker
	(_glow.material_override as StandardMaterial3D).albedo_color = Color(mid, clampf(level, 0.0, 1.0) * 0.22)
	if _sparks:
		_sparks.color = mid.lerp(Color.WHITE, 0.35)
