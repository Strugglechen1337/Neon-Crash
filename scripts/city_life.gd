class_name CityLife
extends Node3D
## Leben über der Strecke: Suchscheinwerfer am Stadtrand und fliegender Verkehr.
## Alles aus einfachen Netzen ohne Licht und Schatten.

var _beams: Array[Dictionary] = []
var _cars: Array[Dictionary] = []
var _t := 0.0


static func _mat(col: Color, alpha: float) -> StandardMaterial3D:
	var m := Fx.glow_mat(col, alpha)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	return m


## `reach` ist die Entfernung des entferntesten Streckenpunkts von der Mitte.
func build(reach: float, a: Color, b: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var cone := CylinderMesh.new()
	cone.top_radius = 7.0
	cone.bottom_radius = 0.5
	cone.height = 150.0
	cone.radial_segments = 10
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	var tints := [a, b, a.lerp(Color.WHITE, 0.6), b]
	for i in 6:
		var angle := TAU * i / 6.0 + 0.4
		var pivot := Node3D.new()
		pivot.position = Vector3(cos(angle), 0.0, sin(angle)) * (reach + 55.0)
		var beam := MeshInstance3D.new()
		beam.mesh = cone
		beam.position.y = 75.0
		beam.material_override = _mat(tints[i % tints.size()], 0.055)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(beam)
		add_child(pivot)
		_beams.append({"node": pivot, "phase": rng.randf() * TAU, "rate": rng.randf_range(0.25, 0.55)})
	var hull := BoxMesh.new()
	hull.size = Vector3(1.1, 0.5, 2.8)
	var body := StandardMaterial3D.new()
	body.albedo_color = Color("141a26")
	body.metallic = 0.7
	body.roughness = 0.35
	var streak := BoxMesh.new()
	streak.size = Vector3(0.14, 0.1, 3.6)
	for i in 14:
		var craft := Node3D.new()
		var shell := MeshInstance3D.new()
		shell.mesh = hull
		shell.material_override = body
		shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		craft.add_child(shell)
		for side: float in [-0.5, 0.5]:
			var tail := MeshInstance3D.new()
			tail.mesh = streak
			tail.position = Vector3(side, 0.0, 3.0)  # zieht hinterher (vorne ist -z)
			tail.material_override = _mat(Color("ff3050"), 0.55)
			tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			craft.add_child(tail)
		var head := Fx.glow_sprite(Color("dff4ff"), 1.5)
		head.position.z = -1.6
		craft.add_child(head)
		var under := Fx.glow_sprite(a if i % 2 == 0 else b, 2.0)
		under.position.y = -0.4
		craft.add_child(under)
		add_child(craft)
		_cars.append({
			"node": craft,
			"rx": reach * rng.randf_range(0.45, 1.15), "rz": reach * rng.randf_range(0.45, 1.15),
			"y": rng.randf_range(17.0, 40.0), "phase": rng.randf() * TAU,
			"rate": rng.randf_range(10.0, 19.0) / maxf(20.0, reach) * (1.0 if i % 2 == 0 else -1.0),
		})


func _process(dt: float) -> void:
	_t += dt
	for s in _beams:
		var n: Node3D = s.node
		n.rotation = Vector3(sin(_t * float(s.rate) + float(s.phase)) * 0.45, 0.0, cos(_t * float(s.rate) * 0.7 + float(s.phase)) * 0.45)
	for c in _cars:
		var at := float(c.phase) + _t * float(c.rate)
		var n: Node3D = c.node
		n.position = Vector3(cos(at) * float(c.rx), float(c.y) + sin(at * 5.0) * 0.8, sin(at) * float(c.rz))
		var dir := Vector2(-sin(at) * float(c.rx), cos(at) * float(c.rz)) * signf(float(c.rate))
		n.rotation.y = atan2(-dir.x, -dir.y)
