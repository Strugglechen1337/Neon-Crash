class_name TrackBuilder
extends Node3D
## Hochwertige Cyberpunk-Strecken & Scrap-Arena im Stil von Chrome Protocol:
## Glatte Catmull-Rom-Spline-Fahrbahn mit Regenpfützen-Asphalt, Warn-Curbs, Beton-Barrieren,
## dichter Megacity-Straßenschlucht (3D-Parallax-Schaufenster, beleuchtete Hochhäuser,
## hängende Neon-Laternenketten, Holo-Checkpoints mit Label3D, Nacht-Graded 3D-Props & Hafenkräne).

var track_idx := 0
var cfg: Dictionary = {}
var is_arena := false
var road_half_w := 11.0
var arena_radius := 56.0
var waypoints: Array[Vector2] = []       # Grobe Stützpunkte aus Data
var spline_pts: Array[Vector2] = []      # Glatte Catmull-Rom-Unterteilung (80–120 Segmente)
var total_length := 1.0
var seg_lengths: Array[float] = []
var seg_cum: Array[float] = []

var boost_pads: Array[Dictionary] = []
var shutters: Array[Dictionary] = []
var drones: Array[Dictionary] = []
var hack_cubes: Array[Dictionary] = []
var pillars: Array[Dictionary] = []
var shortcut_pts: Array[Vector2] = []
const AMBIENT := 1.5

var _claimed: Array[PackedVector2Array] = []  # Grundflächen der Kulisse
var blackout_center := Vector2.ZERO
var blackout_radius := 0.0

var env_node: WorldEnvironment
var sun_light: DirectionalLight3D
var _t := 0.0
var _obstacles_on := true
var _hacks_on := true
var merge_off := false  # Prüfskripte: Teile einzeln lassen

static var _prop_cache := {}
static var _mat_cache := {}


func build(idx: int, enable_hacks := true, enable_obstacles := true) -> void:
	track_idx = clampi(idx, 0, Data.TRACKS.size() - 1)
	cfg = Data.track(track_idx)
	is_arena = bool(cfg.get("arena", false))
	road_half_w = float(cfg.get("road_w", 22.0)) * 0.5
	arena_radius = float(cfg.get("arena_radius", 56.0))
	_hacks_on = enable_hacks
	_obstacles_on = enable_obstacles

	waypoints.clear()
	_claimed.clear()
	for p: Vector2 in cfg.waypoints:
		waypoints.append(p)
	_build_smooth_spline(10 if not is_arena else 1)
	_precompute_segments()
	_build_environment()
	if is_arena:
		_build_arena()
	else:
		_build_circuit()
	_limit_detail(self)
	if not merge_off:
		_merge_static()
	# Erst nach dem Zusammenfassen, weil sich hier alles bewegt.
	var reach := arena_radius
	if not is_arena:
		reach = 0.0
		for p: Vector2 in waypoints:
			reach = maxf(reach, p.length())
	var life := CityLife.new()
	add_child(life)
	life.build(reach, cfg.accent_a, cfg.accent_b)


## Feine Modelle (Barrieren, Automaten, Laternen ...) nur in der Nähe zeichnen; auf dem
## Handheld kürzer. Spart die meisten Dreiecke, ohne dass man es im Nebel sieht.
func _limit_detail(node: Node) -> void:
	if node is MeshInstance3D and node.mesh is ArrayMesh and node.visibility_range_end == 0.0:
		var mesh: ArrayMesh = node.mesh
		var corners := 0
		for s in mesh.get_surface_count():
			corners += mesh.surface_get_array_index_len(s)
		var size: Vector3 = mesh.get_aabb().size * (node as Node3D).scale
		var mobile := OS.has_feature("mobile")
		if corners > 9000 and size.y < 4.0:
			node.visibility_range_end = 65.0 if mobile else 100.0
		elif corners > 9000 and size.y < 12.0:
			node.visibility_range_end = 110.0 if mobile else 180.0
		elif corners <= 9000 and size.y < 30.0 and mobile:
			node.visibility_range_end = 260.0
	for child in node.get_children():
		_limit_detail(child)


## Fasst die vielen kleinen festen Teile (Striche, Leisten, Rahmen ...) je Material und
## Geländekachel zu einem Netz zusammen; das spart die meisten Zeichenaufrufe.
func _merge_static() -> void:
	var moving := {}
	for list: Array in [shutters, drones, hack_cubes]:
		for item: Dictionary in list:
			moving[item.node] = true
	var groups := {}
	_collect_static(self, Transform3D.IDENTITY, moving, groups)
	for key: String in groups:
		var parts: Array = groups[key]
		if parts.size() < 2:
			continue
		var st := SurfaceTool.new()
		for part: Array in parts:
			st.append_from((part[0] as MeshInstance3D).mesh, 0, part[1])
		var merged := MeshInstance3D.new()
		merged.mesh = st.commit()
		var first: MeshInstance3D = parts[0][0]
		merged.material_override = first.material_override
		merged.visibility_range_end = first.visibility_range_end
		add_child(merged)
		for part: Array in parts:
			var old: MeshInstance3D = part[0]
			old.get_parent().remove_child(old)
			old.queue_free()


func _collect_static(node: Node, parent: Transform3D, moving: Dictionary, groups: Dictionary) -> void:
	for child in node.get_children():
		if moving.has(child) or not child is Node3D:
			continue
		var xf := parent * (child as Node3D).transform
		var mi := child as MeshInstance3D
		if mi and mi.mesh is PrimitiveMesh and mi.get_child_count() == 0 and mi.visible:
			var mat := mi.material_override as StandardMaterial3D
			# Texturierte Dreiseiten-Materialien hängen an der Eigenlage und bleiben einzeln.
			if mat and not mat.uv1_triplanar and mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
				var key := "%d_%d_%d_%d" % [mat.get_instance_id(), floori(xf.origin.x / 70.0), floori(xf.origin.z / 70.0), int(mi.visibility_range_end)]
				if not groups.has(key):
					groups[key] = []
				groups[key].append([mi, xf])
				continue
		_collect_static(child, xf, moving, groups)


func _build_smooth_spline(subdivs: int) -> void:
	spline_pts.clear()
	var n := waypoints.size()
	if n < 3 or subdivs <= 1:
		spline_pts = waypoints.duplicate()
		return
	for i in n:
		var p0 := waypoints[posmod(i - 1, n)]
		var p1 := waypoints[i]
		var p2 := waypoints[(i + 1) % n]
		var p3 := waypoints[(i + 2) % n]
		for s in subdivs:
			var t := float(s) / float(subdivs)
			var t2 := t * t
			var t3 := t2 * t
			var pt := 0.5 * (
				(2.0 * p1)
				+ (-p0 + p2) * t
				+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
				+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
			)
			spline_pts.append(pt)


func _precompute_segments() -> void:
	seg_lengths.clear()
	seg_cum.clear()
	total_length = 0.0
	var pts := spline_pts
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		var l := maxf(0.1, a.distance_to(b))
		seg_cum.append(total_length)
		seg_lengths.append(l)
		total_length += l


static func _mat(col: Color, rough := 0.45, metal := 0.3, emit := Color.BLACK, emit_e := 0.0, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.roughness = rough
	m.metallic = metal
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = emit_e
	if alpha < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func pbr_mat(prefix: String, tint := Color.WHITE, uv_scale := Vector3(0.18, 0.18, 0.18), wet := false) -> StandardMaterial3D:
	var key := "%s_%s_%s_%s" % [prefix, tint.to_html(), str(uv_scale), str(wet)]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.uv1_triplanar = true
	m.uv1_scale = uv_scale
	var alb := "res://assets/textures/%s_albedo.jpg" % prefix
	var arm := "res://assets/textures/%s_arm.jpg" % prefix
	var nrm := "res://assets/textures/%s_normal.jpg" % prefix
	if ResourceLoader.exists(alb):
		m.albedo_texture = load(alb)
	if ResourceLoader.exists(arm):
		var arm_tx: Texture2D = load(arm)
		m.ao_enabled = true
		m.ao_texture = arm_tx
		m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.roughness_texture = arm_tx
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.metallic_texture = arm_tx
		m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	if ResourceLoader.exists(nrm):
		m.normal_enabled = true
		m.normal_texture = load(nrm)
		m.normal_scale = 1.05
	if wet:
		m.roughness = 0.28
		m.metallic = 0.24
		m.clearcoat_enabled = true
		m.clearcoat = 0.55
		m.clearcoat_roughness = 0.16
	_mat_cache[key] = m
	return m


static func wet_asphalt_mat(tint := Color(0.42, 0.46, 0.54), wetness := 0.88, arcade_surface := false) -> Material:
	if ResourceLoader.exists("res://shaders/wet_asphalt.gdshader"):
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/wet_asphalt.gdshader")
		if ResourceLoader.exists("res://assets/textures/asphalt_albedo.jpg"):
			sm.set_shader_parameter("albedo_tex", load("res://assets/textures/asphalt_albedo.jpg"))
		if ResourceLoader.exists("res://assets/textures/asphalt_normal.jpg"):
			sm.set_shader_parameter("normal_tex", load("res://assets/textures/asphalt_normal.jpg"))
		if ResourceLoader.exists("res://assets/textures/asphalt_arm.jpg"):
			sm.set_shader_parameter("arm_tex", load("res://assets/textures/asphalt_arm.jpg"))
		if arcade_surface:
			var base := "res://assets/textures/track_asphalt_"
			if ResourceLoader.exists(base + "albedo.jpg") and ResourceLoader.exists(base + "normal.jpg") and ResourceLoader.exists(base + "arm.jpg"):
				sm.set_shader_parameter("albedo_tex", load(base + "albedo.jpg"))
				sm.set_shader_parameter("normal_tex", load(base + "normal.jpg"))
				sm.set_shader_parameter("arm_tex", load(base + "arm.jpg"))
		sm.set_shader_parameter("tint", tint)
		sm.set_shader_parameter("wetness", wetness)
		sm.set_shader_parameter("uv_scale", 0.22)
		return sm
	return pbr_mat("asphalt", tint, Vector3(0.16, 0.16, 0.16), true)


static func skyscraper_window_mat() -> StandardMaterial3D:
	if _mat_cache.has("skyline_win"):
		return _mat_cache["skyline_win"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("1f2633")
	m.roughness = 0.42
	m.metallic = 0.48
	if ResourceLoader.exists("res://assets/textures/skyline_albedo.png"):
		m.albedo_texture = load("res://assets/textures/skyline_albedo.png")
	if ResourceLoader.exists("res://assets/textures/skyline_emis.png"):
		m.emission_enabled = true
		m.emission_texture = load("res://assets/textures/skyline_emis.png")
		m.emission_energy_multiplier = 1.65
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.055, 0.032, 0.055)
	_mat_cache["skyline_win"] = m
	return m


static func shop_window_mat(light_col: Color, accent_col: Color) -> Material:
	var key := "shop_%s_%s" % [light_col.to_html(), accent_col.to_html()]
	if _mat_cache.has(key):
		return _mat_cache[key]
	if ResourceLoader.exists("res://shaders/shop.gdshader"):
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/shop.gdshader")
		sm.set_shader_parameter("light", light_col)
		sm.set_shader_parameter("accent", accent_col)
		sm.set_shader_parameter("energy", 0.92)
		_mat_cache[key] = sm
		return sm
	return _mat(light_col, 0.2, 0.2, accent_col, 1.4)


static func load_prop(prop_name: String, night_grade := false) -> Node3D:
	var path := "res://assets/models/props/%s.glb" % prop_name
	if not _prop_cache.has(path):
		if ResourceLoader.exists(path):
			_prop_cache[path] = load(path)
		else:
			return Node3D.new()
	var sc: PackedScene = _prop_cache[path]
	var inst: Node3D = sc.instantiate() if sc else Node3D.new()
	if night_grade:
		_apply_night_grade(inst)
	return inst


## Passt helle/matte Fremdmodelle (z. B. Grab3D-Gebäude) an die dunkle, regenfeuchte Cyberpunk-Nacht an
static func _apply_night_grade(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node
		if mi.mesh:
			for s in mi.mesh.get_surface_count():
				var orig := mi.get_active_material(s)
				if orig is StandardMaterial3D:
					var dup: StandardMaterial3D = orig.duplicate()
					if not dup.emission_enabled or dup.emission_energy_multiplier < 0.2:
						dup.albedo_color = Color(
							dup.albedo_color.r * 0.34,
							dup.albedo_color.g * 0.38,
							dup.albedo_color.b * 0.46,
							dup.albedo_color.a
						)
						dup.roughness = clampf(dup.roughness * 0.78, 0.22, 0.85)
						dup.metallic = maxf(dup.metallic, 0.22)
					mi.set_surface_override_material(s, dup)
	for ch in node.get_children():
		_apply_night_grade(ch)


func _build_environment() -> void:
	env_node = WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var acc_a: Color = cfg.accent_a
	var acc_b: Color = cfg.accent_b
	if ResourceLoader.exists("res://assets/textures/night_city.hdr"):
		var night := ShaderMaterial.new()
		night.shader = load("res://shaders/night_sky.gdshader")
		night.set_shader_parameter("panorama", load("res://assets/textures/night_city.hdr"))
		night.set_shader_parameter("glow_a", acc_a)
		night.set_shader_parameter("glow_b", acc_b)
		sky.sky_material = night
	else:
		var sm := ProceduralSkyMaterial.new()
		sm.sky_top_color = Color("060812")
		sm.sky_horizon_color = Color("181228").lerp(acc_b, 0.14)
		sm.ground_bottom_color = Color("04060b")
		sm.ground_horizon_color = Color("0b101e")
		sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.50
	env.ambient_light_color = Color("1a2438")
	env.ambient_light_energy = AMBIENT
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# Cinematisches ACES Filmic Tonemapping + SSAO + SSR + atmosphärischer Nacht-Nebel (wie Chrome Protocol)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.96
	var is_pc := not OS.has_feature("mobile")
	env.ssao_enabled = is_pc
	env.ssao_radius = 1.7
	env.ssao_intensity = 2.0
	env.ssr_enabled = is_pc
	env.ssr_max_steps = 56
	env.ssr_fade_in = 0.10
	env.ssr_fade_out = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.48
	env.glow_bloom = 0.12
	env.glow_hdr_threshold = 1.12
	env.fog_enabled = true
	env.fog_light_color = Color("101628").lerp(acc_a, 0.10).lerp(acc_b, 0.10)
	env.fog_light_energy = 0.72
	env.fog_density = 0.0068
	env.fog_sky_affect = 0.45  # sonst verschluckt der Nebel den Himmel
	if str(cfg.get("id", "")) == "neon_markt":
		env.fog_light_color = Color("2a2016")
		env.fog_density = 0.0055
		env.ambient_light_color = Color("2b2a33")
		env.ambient_light_energy = 0.62
	env_node.environment = env
	add_child(env_node)

	sun_light = DirectionalLight3D.new()
	sun_light.light_color = Color("7ea8dc")
	sun_light.light_energy = 0.62
	sun_light.light_specular = 0.08  # sonst grelle Flecken auf nassem Asphalt
	sun_light.rotation_degrees = Vector3(-42, 32, 0)
	sun_light.shadow_enabled = is_pc
	add_child(sun_light)

	# Dunkler, nasser Stadt-Untergrund (keine hellgrauen Flächen!)
	var floor_m := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(620, 620)
	floor_m.mesh = pm
	floor_m.position.y = -0.10
	floor_m.material_override = pbr_mat("concrete_floor", Color("161c26"), Vector3(0.08, 0.08, 0.08), true)
	add_child(floor_m)

	_build_distant_skyline()


func _build_distant_skyline() -> void:
	var win_mat := skyscraper_window_mat()
	var dark_mat := pbr_mat("concrete_wall", Color("1a202c"), Vector3(0.12, 0.12, 0.12), false)
	var ring_r := 118.0
	if not is_arena:
		for p in waypoints:
			ring_r = maxf(ring_r, p.length() + 60.0)
	for i in 36:
		var ang := TAU * float(i) / 36.0
		var r := ring_r + float((i * 19) % 36)
		var h := 52.0 + float((i * 23) % 78)
		var w := 20.0 + float((i * 11) % 18)
		var tower := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(w, h, w)
		tower.mesh = bm
		tower.material_override = win_mat if i % 4 != 0 else dark_mat
		tower.position = Vector3(cos(ang) * r, h * 0.5 - 1.0, sin(ang) * r)
		tower.rotation.y = -ang
		add_child(tower)


## Baut ein nahtloses, glattes 3D-Ribbon-Mesh entlang der gesamten geschlossenen Spline-Strecke
func _build_spline_ribbon(r_inner: float, r_outer: float, y_lo: float, y_hi: float, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := spline_pts.size()
	var sides: Array[Vector2] = []
	for i in n:
		var prev := spline_pts[posmod(i - 1, n)]
		var nxt := spline_pts[(i + 1) % n]
		var tan := (nxt - prev).normalized()
		sides.append(Vector2(-tan.y, tan.x))

	var u_acc := 0.0
	for i in n:
		var j := (i + 1) % n
		var a := spline_pts[i]
		var b := spline_pts[j]
		var sa := sides[i]
		var sb := sides[j]
		# Erhabene Ränder öffnen sich, wo die Abkürzung sie kreuzt
		if y_hi > 0.3 and _shortcut_distance((a + b) * 0.5 + (sa + sb) * 0.25 * (r_inner + r_outer)) < 4.4 + a.distance_to(b) * 0.5:
			continue
		var seg_l := a.distance_to(b)
		var u0 := u_acc * 0.1
		var u1 := (u_acc + seg_l) * 0.1
		u_acc += seg_l

		var p00 := Vector3(a.x + sa.x * r_inner, y_hi, a.y + sa.y * r_inner)
		var p10 := Vector3(a.x + sa.x * r_outer, y_hi, a.y + sa.y * r_outer)
		var p01 := Vector3(b.x + sb.x * r_inner, y_hi, b.y + sb.y * r_inner)
		var p11 := Vector3(b.x + sb.x * r_outer, y_hi, b.y + sb.y * r_outer)

		# Oberseite (nach +Y)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.0, u0)); st.add_vertex(p00)
		st.set_uv(Vector2(1.0, u0)); st.add_vertex(p10)
		st.set_uv(Vector2(1.0, u1)); st.add_vertex(p11)
		st.set_uv(Vector2(0.0, u0)); st.add_vertex(p00)
		st.set_uv(Vector2(1.0, u1)); st.add_vertex(p11)
		st.set_uv(Vector2(0.0, u1)); st.add_vertex(p01)

		# Optional: Seitenwände für erhabene Barrieren / Bordsteine
		if y_hi - y_lo > 0.02:
			var b00 := Vector3(p00.x, y_lo, p00.z)
			var b01 := Vector3(p01.x, y_lo, p01.z)
			var b10 := Vector3(p10.x, y_lo, p10.z)
			var b11 := Vector3(p11.x, y_lo, p11.z)
			var n_in := Vector3(-sa.x, 0.0, -sa.y).normalized()
			var n_out := Vector3(sa.x, 0.0, sa.y).normalized()
			# Innenwand (zur Straße)
			st.set_normal(n_in)
			st.set_uv(Vector2(0.0, u0)); st.add_vertex(b00)
			st.set_uv(Vector2(1.0, u0)); st.add_vertex(p00)
			st.set_uv(Vector2(1.0, u1)); st.add_vertex(p01)
			st.set_uv(Vector2(0.0, u0)); st.add_vertex(b00)
			st.set_uv(Vector2(1.0, u1)); st.add_vertex(p01)
			st.set_uv(Vector2(0.0, u1)); st.add_vertex(b01)
			# Außenwand
			st.set_normal(n_out)
			st.set_uv(Vector2(0.0, u0)); st.add_vertex(p10)
			st.set_uv(Vector2(1.0, u0)); st.add_vertex(b10)
			st.set_uv(Vector2(1.0, u1)); st.add_vertex(b11)
			st.set_uv(Vector2(0.0, u0)); st.add_vertex(p10)
			st.set_uv(Vector2(1.0, u1)); st.add_vertex(b11)
			st.set_uv(Vector2(0.0, u1)); st.add_vertex(p11)

	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)


## Abstand zur Mittellinie der Abkürzung (unendlich, wenn es keine gibt).
func _shortcut_distance(p: Vector2) -> float:
	var best := INF
	for i in shortcut_pts.size() - 1:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, shortcut_pts[i], shortcut_pts[i + 1])))
	return best


## Entfernt alles Feste, das auf der Fahrbahn oder in der Abkürzung auf Autohöhe steht.
## Bögen und Hochbahn (Meta "span") überspannen die Straße absichtlich.
func _clear_drivable() -> void:
	for node: Node in get_children():
		if node.has_meta("span"):
			continue
		if _blocks_road(node, Transform3D.IDENTITY):
			remove_child(node)
			node.queue_free()


func _blocks_road(node: Node, parent: Transform3D) -> bool:
	var xf := parent * (node as Node3D).transform if node is Node3D else parent
	if node is MeshInstance3D and node.mesh:
		var box: AABB = node.mesh.get_aabb()
		var world := xf * box
		# Flaches (Fahrbahn, Markierungen), Hohes und riesige Bänder zählen nicht.
		if world.end.y > 0.4 and world.position.y < 1.8 and maxf(world.size.x, world.size.z) < 60.0:
			var mid := Vector2(world.get_center().x, world.get_center().z)
			var reach := Vector2(world.size.x, world.size.z).length() * 0.5
			if _road_distance(mid) < road_half_w + reach or _shortcut_distance(mid) < 3.8 + reach:
				var nx := maxi(1, ceili(box.size.x * xf.basis.x.length()))
				var nz := maxi(1, ceili(box.size.z * xf.basis.z.length()))
				for i in nx + 1:
					for k in nz + 1:
						var q := xf * (box.position + Vector3(box.size.x * i / nx, 0.0, box.size.z * k / nz))
						var p := Vector2(q.x, q.z)
						if _road_distance(p) < road_half_w - 0.2 or _shortcut_distance(p) < 3.8:
							return true
	for child in node.get_children():
		if _blocks_road(child, xf):
			return true
	return false


func _build_circuit() -> void:
	var acc_a: Color = cfg.accent_a
	var acc_b: Color = cfg.accent_b
	var is_docks := str(cfg.get("id", "")) == "industrie_docks"
	var is_city := str(cfg.get("id", "")) == "neon_markt"
	if is_city:
		acc_a = Color("ffae3d")
		acc_b = Color("ff7a1a")
	# Abkürzung schon jetzt merken: Leitplanken lassen dort eine Lücke.
	shortcut_pts.clear()
	for sp: Vector2 in cfg.get("shortcut", []):
		shortcut_pts.append(sp)
	var road_mat := wet_asphalt_mat(Color(0.54, 0.58, 0.64), 0.88, true)
	var sidewalk_mat := pbr_mat("concrete_floor", Color("262d3a"), Vector3(0.24, 0.24, 0.24), true)
	var wall_mat := pbr_mat("concrete_wall", Color("343d4c"), Vector3(0.26, 0.26, 0.26), false)
	var curb_mat := _mat(Color("1e2532"), 0.5, 0.3)
	var led_a := _mat(acc_a, 0.15, 0.2, acc_a, 2.4)
	var led_b := _mat(acc_b, 0.15, 0.2, acc_b, 2.4)
	var stripe_mat := _mat(Color("9ab4cc"), 0.5, 0.05, Color("4a6e8c"), 0.16)
	if is_city:
		led_a = _mat(acc_a, 0.3, 0.2, acc_a, 0.9)
		led_b = led_a
		stripe_mat = _mat(Color("c9a44a"), 0.55, 0.05, Color("8a6a20"), 0.14)

	# 1. Nahtlose glatte Kurven-Asphaltbahn + dunkle nasse Gehwege + Beton-Leitplanken + dünne LED-Leisten
	_build_spline_ribbon(-road_half_w - 0.3, road_half_w + 0.3, 0.0, 0.0, road_mat)
	for sgn: float in [-1.0, 1.0]:
		var r0 := minf(sgn * road_half_w, sgn * (road_half_w + 0.55))
		var r1 := maxf(sgn * road_half_w, sgn * (road_half_w + 0.55))
		_build_spline_ribbon(r0, r1, 0.0, 0.22, curb_mat)
		var b0 := minf(sgn * (road_half_w + 0.35), sgn * (road_half_w + 1.05))
		var b1 := maxf(sgn * (road_half_w + 0.35), sgn * (road_half_w + 1.05))
		_build_spline_ribbon(b0, b1, 0.0, 1.08, wall_mat)
		var l0 := minf(sgn * (road_half_w + 0.30), sgn * (road_half_w + 0.44))
		var l1 := maxf(sgn * (road_half_w + 0.30), sgn * (road_half_w + 0.44))
		_build_spline_ribbon(l0, l1, 0.78, 0.86, led_a if sgn < 0.0 else led_b)
		var sw0 := minf(sgn * (road_half_w + 1.05), sgn * (road_half_w + 7.2))
		var sw1 := maxf(sgn * (road_half_w + 1.05), sgn * (road_half_w + 7.2))
		_build_spline_ribbon(sw0, sw1, 0.0, 0.20, sidewalk_mat)

	# 2. Fahrbahn-Mittelstreifen, Warn-Curb-Akzente, dichte Megacity-Schlucht, Laternenketten & Checkpoints
	var n := spline_pts.size()
	var step_dash := 2
	for i in range(0, n, step_dash):
		var a := spline_pts[i]
		var b := spline_pts[(i + 1) % n]
		var dir := (b - a).normalized()
		var mid := (a + b) * 0.5
		var yaw := atan2(-dir.x, -dir.y)
		var side := Vector2(-dir.y, dir.x)
		# Three lanes read as a city expressway while retaining the same road width.
		for lane_offset: float in [-road_half_w / 3.0, road_half_w / 3.0]:
			var dash := MeshInstance3D.new()
			var dm := BoxMesh.new()
			dm.size = Vector3(0.16, 0.02, minf(2.8, a.distance_to(b) * 0.7))
			dash.mesh = dm
			dash.material_override = stripe_mat
			var lane_pos := mid + side * lane_offset
			dash.position = Vector3(lane_pos.x, 0.025, lane_pos.y)
			dash.rotation.y = yaw
			add_child(dash)

	# Narrow solid edge lines and amber crash-barrier trim improve depth and
	# make the limits of the road visible in the rain and at speed.
	for sgn: float in [-1.0, 1.0]:
		var edge := sgn * (road_half_w - 0.65)
		_build_spline_ribbon(edge - 0.07, edge + 0.07, 0.025, 0.025, stripe_mat)
		var rail := sgn * (road_half_w + 0.55)  # außerhalb der Fahrbahn
		var rail_mat := _mat(Color("e9a23b"), 0.35, 0.55, Color("b66c20"), 0.25)
		_build_spline_ribbon(rail - 0.12, rail + 0.12, 1.08, 1.23, rail_mat)


	# Dichte Straßen-Kulisse alle 4 Spline-Punkte (~alle 18–22 m -> lückenlose Häuserschlucht!)
	var canyon_idx := 0
	for i in range(0, n, 4):
		var a := spline_pts[i]
		var b := spline_pts[(i + 1) % n]
		var dir := (b - a).normalized()
		var side := Vector2(-dir.y, dir.x)
		var yaw := atan2(-dir.x, -dir.y)

		_spawn_canyon_slice(a, side, yaw, canyon_idx, acc_a, acc_b, is_docks)

		# Hängende Straßen-Laternenketten & Neon-Ringe über der Straße (Chrome-Protocol-Nachtmarkt-Vibe!)
		if canyon_idx % 6 == 1 and not is_docks:
			_spawn_lantern_string(a, side, yaw, acc_a, acc_b, canyon_idx)
		canyon_idx += 1

	# Holo-Checkpoints & Hochbahn-Brücken an den Haupt-Waypoints
	for wi in waypoints.size():
		var si := wi * 10
		var a := spline_pts[si % n]
		var b := spline_pts[(si + 1) % n]
		var dir := (b - a).normalized()
		var yaw := atan2(-dir.x, -dir.y)
		if is_city and wi % 5 == 0:
			_spawn_hazard_zone(a, yaw)
		if wi % 5 == 0:
			var cp_label := "START / FINISH" if wi == 0 else "CHECKPOINT 0%d" % (wi / 5)
			_spawn_checkpoint_arch(a, yaw, wi == 0, acc_a if wi == 0 else acc_b, cp_label)
		elif wi == 1 or wi == waypoints.size() / 2 or wi == waypoints.size() * 4 / 5:
			_spawn_monorail(a, yaw, is_docks)
		elif wi == waypoints.size() * 2 / 5 and ResourceLoader.exists("res://assets/models/props/overpass.glb"):
			var ov := load_prop("overpass", true)
			ov.position = Vector3(a.x, 0.0, a.y)
			ov.rotation.y = yaw
			add_child(ov)

	# Elevated cross streets give the expressway a layered city silhouette.
	for wi: int in [2, waypoints.size() * 7 / 10]:
		var p := spline_pts[(wi * 10) % n]
		var d := (spline_pts[(wi * 10 + 1) % n] - p).normalized()
		_spawn_flyover(p, atan2(-d.x, -d.y), wall_mat, led_a)

	if is_city:
		_spawn_start_scene()

	# Risk/Reward Wartungsschacht-Abkürzung
	if shortcut_pts.size() >= 3:
		_build_shortcut(shortcut_pts)

	CityDressing.circuit(self, acc_a, acc_b, is_docks)

	_clear_drivable()

	# Neon-Boost-Pads
	for bp: Dictionary in cfg.get("boost_pads", []):
		var p := _point_on_seg(int(bp.wp), float(bp.t))
		var d := _dir_on_seg(int(bp.wp))
		var drift_only := bool(bp.get("drift_only", false))
		boost_pads.append({"pos": p, "dir": d, "drift_only": drift_only, "radius": 4.2})
		_spawn_boost_pad(p, d, drift_only)

	# Dynamische Hindernisse (Sicherheits-Schotts, Transportdrohnen, Stromausfall)
	if _obstacles_on:
		for sh: Dictionary in cfg.get("shutters", []):
			var p := _point_on_seg(int(sh.wp), float(sh.t))
			var d := _dir_on_seg(int(sh.wp))
			var side := Vector2(-d.y, d.x)
			var node := _spawn_shutter(p, d)
			shutters.append({
				"pos": p,
				"dir": d,
				"side": side,
				"phase": float(sh.phase),
				"period": float(sh.period),
				"closed": false,
				"node": node,
			})
		for dr: Dictionary in cfg.get("drones", []):
			var p := _point_on_seg(int(dr.wp), float(dr.t))
			var d := _dir_on_seg(int(dr.wp))
			var side := Vector2(-d.y, d.x)
			var node := _spawn_transport_drone(p)
			drones.append({
				"center": p,
				"side": side,
				"speed": float(dr.speed),
				"pos": p,
				"node": node,
			})
		var bwp := int(cfg.get("blackout_wp", -1))
		if bwp >= 0 and bwp < waypoints.size():
			blackout_center = waypoints[bwp]
			blackout_radius = 28.0
			_spawn_blackout_marker(blackout_center, blackout_radius)

	# Quick-Hack-Würfel
	if _hacks_on:
		for hwp: int in cfg.get("hack_wps", []):
			var center := _point_on_seg(hwp, 0.5)
			var d := _dir_on_seg(hwp)
			var side := Vector2(-d.y, d.x)
			for off: float in [-4.5, 0.0, 4.5]:
				var hp: Vector2 = center + side * off
				var node := _spawn_hack_cube(hp)
				hack_cubes.append({"pos": hp, "active": true, "respawn": 0.0, "node": node})


func _spawn_flyover(center: Vector2, yaw: float, concrete: Material, trim: Material) -> void:
	var root := Node3D.new()
	root.position = Vector3(center.x, 0.0, center.y)
	root.rotation.y = yaw
	add_child(root)
	# The deck runs across the race direction. Supports sit outside the barriers.
	for part: Dictionary in [
		{"size": Vector3(road_half_w * 2.0 + 16.0, 1.0, 9.0), "pos": Vector3(0, 10.0, 0), "mat": concrete},
		{"size": Vector3(road_half_w * 2.0 + 16.0, 0.10, 0.10), "pos": Vector3(0, 9.46, -4.25), "mat": trim},
		{"size": Vector3(road_half_w * 2.0 + 16.0, 0.10, 0.10), "pos": Vector3(0, 9.46, 4.25), "mat": trim},
		{"size": Vector3(1.5, 9.5, 2.2), "pos": Vector3(-road_half_w - 3.0, 4.75, 0), "mat": concrete},
		{"size": Vector3(1.5, 9.5, 2.2), "pos": Vector3(road_half_w + 3.0, 4.75, 0), "mat": concrete},
	]:
		var mesh := BoxMesh.new()
		mesh.size = part.size
		var instance := MeshInstance3D.new()
		instance.mesh = mesh
		instance.position = part.pos
		instance.material_override = part.mat
		root.add_child(instance)


func _spawn_lantern_string(center: Vector2, side: Vector2, yaw: float, acc_a: Color, acc_b: Color, idx: int) -> void:
	var root := Node3D.new()
	root.position = Vector3(center.x, 0.0, center.y)
	root.rotation.y = yaw
	add_child(root)
	# Dünnes Kabel quer über die Straße
	var cable := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(road_half_w * 2.3, 0.07, 0.07)
	cable.mesh = cm
	cable.material_override = _mat(Color("111622"), 0.8, 0.3)
	cable.position = Vector3(0, 7.8, 0)
	root.add_child(cable)
	# 5 warme / neon leuchtende Straßen-Laternen an der Kette (wie in Chrome Protocol Nachtmarkt!)
	var cols := [Color("ffaa44"), acc_b, Color("ffcc66"), acc_a, Color("ff8844")]
	for k in 5:
		var x := lerpf(-road_half_w * 0.85, road_half_w * 0.85, float(k) / 4.0)
		var sag := (1.0 - pow(absf(float(k) - 2.0) / 2.0, 2.0)) * 0.65
		var lan := MeshInstance3D.new()
		var lm := CylinderMesh.new()
		lm.top_radius = 0.24
		lm.bottom_radius = 0.24
		lm.height = 0.62
		lm.radial_segments = 10
		lan.mesh = lm
		var lc: Color = cols[(k + idx) % cols.size()]
		lan.material_override = _mat(lc, 0.2, 0.0, lc, 3.2)
		lan.position = Vector3(x, 7.45 - sag, 0)
		root.add_child(lan)
	# Schwebendes Neon-Banner / Schriftzug an jedem zweiten Bogen
	if idx % 2 == 1:
		var titles := ["NEON-MARKT", "SEKTOR 04", "OVERDRIVE", "NIGHT CITY", "CYBER DRIFT"]
		var lbl := Label3D.new()
		lbl.text = titles[idx % titles.size()]
		lbl.font_size = 76
		lbl.outline_size = 10
		lbl.modulate = acc_a if idx % 4 == 1 else Color("ffcf70")
		lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		lbl.position = Vector3(0, 9.1, 0)
		lbl.double_sided = false
		root.add_child(lbl)
		var back_lbl := lbl.duplicate()
		back_lbl.rotation_degrees.y = 180.0
		root.add_child(back_lbl)


func _spawn_canyon_slice(pt: Vector2, side: Vector2, yaw: float, idx: int, acc_a: Color, acc_b: Color, is_docks: bool) -> void:
	var win_mat := skyscraper_window_mat()
	var conc_mat := pbr_mat("concrete_wall", Color("262d3a"), Vector3(0.20, 0.20, 0.20), false)
	var corr_mat := pbr_mat("corrugated", Color("242b38"), Vector3(0.20, 0.20, 0.20), false)
	var shop_warm := shop_window_mat(Color("ffb668"), acc_b)
	var shop_cool := shop_window_mat(Color("66d4ff"), acc_a)
	var trim_a := _mat(acc_a, 0.15, 0.1, acc_a, 2.6)
	var trim_b := _mat(acc_b, 0.15, 0.1, acc_b, 2.6)

	for sgn: float in [-1.0, 1.0]:
		var slot := idx * 2 + int(sgn > 0.0)
		var face_road := atan2(side.x * sgn, side.y * sgn)
		var b_dist := road_half_w + 13.8
		var pos: Vector2 = pt + side * b_dist * sgn

		# 1. Einheitliche dunkle Megacity-Häuserzeile / Industrie-Hafen-Kulisse
		if is_docks and slot % 4 == 0 and ResourceLoader.exists("res://assets/models/props/crane.glb"):
			var cr_p: Vector2 = pt + side * (road_half_w + 18.5) * sgn
			if not _claim(cr_p, face_road, Vector2(11.0, 33.0)):
				continue
			var crane := load_prop("crane", true)
			crane.position = Vector3(cr_p.x, 0.0, cr_p.y)
			crane.rotation.y = face_road
			add_child(crane)
			if ResourceLoader.exists("res://assets/models/props/container.glb"):
				for lvl in 2:
					var cont := load_prop("container", true)
					var cp: Vector2 = pt + side * (road_half_w + 7.2) * sgn
					cont.position = Vector3(cp.x, float(lvl) * 2.6, cp.y)
					cont.rotation.y = yaw
					add_child(cont)
		elif is_docks and slot % 4 == 2 and ResourceLoader.exists("res://assets/models/props/building_industrial.glb"):
			var wh_p: Vector2 = pt + side * (road_half_w + 17.5) * sgn
			if not _claim(wh_p, face_road, Vector2(20.2, 18.1)):
				continue
			var wh := load_prop("building_industrial", true)
			wh.position = Vector3(wh_p.x, 0.0, wh_p.y)
			wh.rotation.y = face_road
			wh.scale = Vector3(0.46, 0.72, 0.46)
			add_child(wh)
		elif not is_docks:
			_spawn_city_block(pt, side * sgn, yaw, slot)
		else:
			# Mehrstufiges dunkles Cyberpunk-Gebäude (wie Chrome Protocol Nachtmarkt!)
			if not _claim(pos, yaw, Vector2(13.0, 19.5), 3.0):
				continue
			var h := 22.0 + float((slot * 13) % 28)
			var w := 13.0
			var d := 19.5  # Breit genug, um eine dichte Häuserschlucht ohne Lücken zu bilden
			# Erdgeschoss-Sockel aus dunklem Beton + 3D-Parallax-Schaufenster + Neon-Vordach
			var podium := MeshInstance3D.new()
			var pbm := BoxMesh.new()
			pbm.size = Vector3(w, 4.4, d)
			podium.mesh = pbm
			podium.material_override = conc_mat if slot % 2 == 0 else corr_mat
			podium.position = Vector3(pos.x, 2.2, pos.y)
			podium.rotation.y = yaw
			add_child(podium)

			# Leuchtendes 3D-Schaufenster direkt zum Gehweg
			var shop_p: Vector2 = pos - side * (w * 0.505) * sgn
			var shop := MeshInstance3D.new()
			var shm := BoxMesh.new()
			shm.size = Vector3(0.25, 3.3, d * 0.82)
			shop.mesh = shm
			shop.material_override = shop_warm if slot % 2 == 0 else shop_cool
			shop.position = Vector3(shop_p.x, 1.85, shop_p.y)
			shop.rotation.y = yaw
			add_child(shop)

			# Markisen-/Vordach-Kante mit Neon-Röhre
			var awn_p: Vector2 = pos - side * (w * 0.58) * sgn
			var awn := MeshInstance3D.new()
			var am := BoxMesh.new()
			am.size = Vector3(1.8, 0.24, d * 0.92)
			awn.mesh = am
			awn.material_override = conc_mat
			awn.position = Vector3(awn_p.x, 4.25, awn_p.y)
			awn.rotation.y = yaw
			add_child(awn)
			var trim := MeshInstance3D.new()
			var tm := BoxMesh.new()
			tm.size = Vector3(0.14, 0.14, d * 0.90)
			trim.mesh = tm
			trim.material_override = trim_a if slot % 2 == 0 else trim_b
			var tr_p: Vector2 = pos - side * (w * 0.65) * sgn
			trim.position = Vector3(tr_p.x, 4.25, tr_p.y)
			trim.rotation.y = yaw
			add_child(trim)

			# Oberer Wolkenkratzer-Turm mit beleuchteten Fenstern (etwas zurückgesetzt = echte Architektur-Tiefe!)
			var tower := MeshInstance3D.new()
			var twm := BoxMesh.new()
			twm.size = Vector3(w * 0.92, h, d * 0.88)
			tower.mesh = twm
			tower.material_override = win_mat
			var tw_p: Vector2 = pos + side * 0.9 * sgn
			tower.position = Vector3(tw_p.x, 4.4 + h * 0.5, tw_p.y)
			tower.rotation.y = yaw
			add_child(tower)

			# Leuchtendes 2:1 Neon-Billboard an jedem zweiten Gebäude
			if slot % 2 == 0:
				var billboard_index := (slot / 2) % 3
				var signs := ["billboard_night_sector", "billboard_ion_grid", "billboard_vector_lane"]
				var bb_path := "res://assets/textures/arcade_pack_20261229/%s.png" % signs[billboard_index]
				if ResourceLoader.exists(bb_path):
					var sign_m := MeshInstance3D.new()
					var sm := BoxMesh.new()
					sm.size = Vector3(0.28, 3.8, 7.6)
					sign_m.mesh = sm
					var bmat := StandardMaterial3D.new()
					var btx: Texture2D = load(bb_path)
					bmat.albedo_texture = btx
					bmat.emission_enabled = true
					bmat.emission_texture = btx
					bmat.emission_energy_multiplier = 1.75
					sign_m.material_override = bmat
					var bb_p: Vector2 = pos - side * (w * 0.53) * sgn
					sign_m.position = Vector3(bb_p.x, 7.4 + float(idx % 3) * 1.4, bb_p.y)
					sign_m.rotation.y = yaw
					add_child(sign_m)

		# 2. Straßenlaternen + atmosphärische Licht-Pools auf dem Regenpfützen-Asphalt
		if idx % 2 == 0:
			var lamp_pos: Vector2 = pt + side * (road_half_w + 1.8) * sgn
			var lamp := load_prop("modern-led-streetlight" if ResourceLoader.exists("res://assets/models/props/modern-led-streetlight.glb") else "streetlamp")
			lamp.position = Vector3(lamp_pos.x, 0.0, lamp_pos.y)
			lamp.rotation.y = face_road
			add_child(lamp)
			if sgn < 0.0:
				var sl := OmniLight3D.new()
				sl.light_color = (Color("58d4ff") if idx % 4 == 0 else Color("ff66a8")) if is_docks else Color("ffa53d")
				sl.light_energy = 7.5
				sl.omni_range = 26.0
				sl.omni_attenuation = 1.35
				sl.position = Vector3(lamp_pos.x, 6.2, lamp_pos.y)
				add_child(sl)

		# A few distant landmark towers add depth without multiplying the asset
		# across every street segment. The original model is centred at the origin.
		var landmark_pos := pt + side * (road_half_w + 31.0)
		if not is_docks and sgn > 0.0 and idx % 12 == 2 and ResourceLoader.exists("res://assets/models/props/neon-skyline-tower.glb") and _claim(landmark_pos, yaw, Vector2(11.0, 11.0)):
			var landmark := load_prop("neon-skyline-tower")
			landmark.scale = Vector3.ONE * 20.0
			landmark.position = Vector3(landmark_pos.x, 19.03, landmark_pos.y)
			landmark.rotation.y = yaw
			add_child(landmark)

		# Traffic signals on occasional city corners, set back from the roadway.
		if idx % 6 == 2 and ResourceLoader.exists("res://assets/models/props/traffic-signal.glb"):
			var signal_pos := pt + side * (road_half_w + 2.4) * sgn
			var traffic_signal := load_prop("traffic-signal")
			traffic_signal.position = Vector3(signal_pos.x, 0.0, signal_pos.y)
			traffic_signal.rotation.y = face_road
			add_child(traffic_signal)

		# 3. Gehweg-Deko (Nacht-Graded Props: Neon-Pylone, Automaten, Marktstände, Container, Hydranten, Barrikaden)
		var prop_pos: Vector2 = pt + side * (road_half_w + 3.6) * sgn
		if not is_docks:
			_spawn_city_props(pt, side * sgn, yaw, slot)
			continue
		match slot % 6:
			0:
				if ResourceLoader.exists("res://assets/models/props/neon_sign_2.glb"):
					var ns2 := load_prop("neon_sign_2", true)
					ns2.position = Vector3(prop_pos.x, 0.0, prop_pos.y)
					ns2.rotation.y = face_road
					add_child(ns2)
			1:
				if not is_docks and ResourceLoader.exists("res://assets/models/props/market_stall.glb"):
					var st := load_prop("market_stall", false)
					st.position = Vector3(prop_pos.x, 0.0, prop_pos.y)
					st.rotation.y = face_road
					add_child(st)
				elif ResourceLoader.exists("res://assets/models/props/container.glb"):
					var c := load_prop("container", true)
					c.position = Vector3(prop_pos.x, 0.0, prop_pos.y)
					c.rotation.y = yaw
					add_child(c)
			2:
				if ResourceLoader.exists("res://assets/models/props/vending_machine.glb"):
					var vm := load_prop("vending_machine", true)
					vm.position = Vector3(prop_pos.x, 0.0, prop_pos.y)
					vm.rotation.y = face_road
					add_child(vm)
			3:
				var pr := load_prop("flood_lights" if is_docks else "barrier")
				pr.position = Vector3(prop_pos.x, 0.0, prop_pos.y)
				pr.rotation.y = face_road
				add_child(pr)
			4:
				var pr := load_prop("barrel" if is_docks else "fire_hydrant")
				pr.position = Vector3(prop_pos.x, 0.0, prop_pos.y)
				pr.rotation.y = face_road
				add_child(pr)
			_:
				var pr := load_prop("crate" if is_docks else "wet_sign")
				pr.position = Vector3(prop_pos.x, 0.0, prop_pos.y)
				pr.rotation.y = face_road
				add_child(pr)


func _build_arena() -> void:
	var acc_a: Color = cfg.accent_a
	var acc_b: Color = cfg.accent_b
	var floor_m := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = arena_radius
	cm.bottom_radius = arena_radius
	cm.height = 0.2
	cm.radial_segments = 48
	floor_m.mesh = cm
	floor_m.material_override = wet_asphalt_mat(Color(0.40, 0.44, 0.52), 0.88)
	floor_m.position.y = -0.02
	add_child(floor_m)

	var ring_segs := 32
	var wall_mat := pbr_mat("metal_plate", Color("323b4a"), Vector3(0.22, 0.22, 0.22), false)
	var glow_a := _mat(acc_a, 0.2, 0.2, acc_a, 2.6)
	var glow_b := _mat(acc_b, 0.2, 0.2, acc_b, 2.6)
	for i in ring_segs:
		var ang := TAU * float(i) / float(ring_segs)
		var pos := Vector2(cos(ang), sin(ang)) * (arena_radius + 0.8)
		var seg_w := TAU * arena_radius / float(ring_segs) + 0.6
		var w := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(seg_w, 3.0, 1.4)
		w.mesh = bm
		w.material_override = wall_mat
		w.position = Vector3(pos.x, 1.5, pos.y)
		w.rotation.y = -ang + PI * 0.5
		add_child(w)
		var g := MeshInstance3D.new()
		var gm := BoxMesh.new()
		gm.size = Vector3(seg_w, 0.16, 1.52)
		g.mesh = gm
		g.material_override = glow_a if i % 2 == 0 else glow_b
		g.position = Vector3(pos.x, 2.3, pos.y)
		g.rotation.y = -ang + PI * 0.5
		add_child(g)
		if i % 4 == 0:
			var fl := load_prop("flood_lights")
			var fl_p := Vector2(cos(ang), sin(ang)) * (arena_radius + 3.5)
			fl.position = Vector3(fl_p.x, 0.0, fl_p.y)
			fl.rotation.y = atan2(-fl_p.x, -fl_p.y)
			add_child(fl)
			if i % 8 == 0:
				var sl := OmniLight3D.new()
				sl.light_color = acc_a if i % 16 == 0 else acc_b
				sl.light_energy = 10.0
				sl.omni_range = 42.0
				sl.position = Vector3(fl_p.x * 0.88, 10.0, fl_p.y * 0.88)
				add_child(sl)
		elif i % 4 == 2:
			var bp2 := Vector2(cos(ang), sin(ang)) * (arena_radius + 14.0)
			if i % 8 == 2 and ResourceLoader.exists("res://assets/models/props/crane.glb"):
				var cr := load_prop("crane", true)
				cr.position = Vector3(bp2.x, 0.0, bp2.y)
				cr.rotation.y = atan2(-bp2.x, -bp2.y)
				add_child(cr)
			else:
				var tower := MeshInstance3D.new()
				var tbm := BoxMesh.new()
				var th := 32.0 + float((i * 7) % 28)
				tbm.size = Vector3(15.0, th, 15.0)
				tower.mesh = tbm
				tower.material_override = skyscraper_window_mat()
				tower.position = Vector3(bp2.x, th * 0.5, bp2.y)
				tower.rotation.y = -ang
				add_child(tower)

	# 4 Industrie-Säulen mit schmaler Neon-Binde & schwebendem Holo-Ring über der Mitte
	pillars.clear()
	for ang_deg in [45.0, 135.0, 225.0, 315.0]:
		var ang := deg_to_rad(ang_deg)
		var p := Vector2(cos(ang), sin(ang)) * 26.0
		pillars.append({"pos": p, "radius": 3.4})
		var pm := MeshInstance3D.new()
		var pcm := CylinderMesh.new()
		pcm.top_radius = 3.2
		pcm.bottom_radius = 3.4
		pcm.height = 8.5
		pcm.radial_segments = 16
		pm.mesh = pcm
		pm.material_override = wall_mat
		pm.position = Vector3(p.x, 4.25, p.y)
		add_child(pm)
		var band := MeshInstance3D.new()
		var bcm := CylinderMesh.new()
		bcm.top_radius = 3.48
		bcm.bottom_radius = 3.48
		bcm.height = 0.24
		band.mesh = bcm
		band.material_override = glow_b
		band.position = Vector3(p.x, 2.0, p.y)
		add_child(band)

	# Schwebende Neon-Ringe über dem Arena-Zentrum (wie Chrome Protocol)
	for ri in 2:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 9.0 + float(ri) * 3.0
		tm.outer_radius = 9.25 + float(ri) * 3.0
		ring.mesh = tm
		ring.material_override = glow_a if ri == 0 else glow_b
		ring.position = Vector3(0, 14.0 + float(ri) * 2.2, 0)
		ring.rotation_degrees = Vector3(12 if ri == 0 else -14, 0, 8 if ri == 0 else -10)
		add_child(ring)

	# Zentrales Boost-Kreuz
	for dir: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var bp := dir * 13.0
		boost_pads.append({"pos": bp, "dir": dir, "drift_only": false, "radius": 4.4})
		_spawn_boost_pad(bp, dir, false)

	if _hacks_on:
		for i in 8:
			var ang := TAU * float(i) / 8.0
			var hp := Vector2(cos(ang), sin(ang)) * (36.0 if i % 2 == 0 else 18.0)
			var node := _spawn_hack_cube(hp)
			hack_cubes.append({"pos": hp, "active": true, "respawn": 0.0, "node": node})

	CityDressing.arena(self)


const CITY_BUILDINGS := [
	"Downtown_BrownstoneOffice_2", "Downtown_ModernOffice_3", "Downtown_ArtDeco_1",
	"Downtown_Mall_1", "Downtown_ModernOffice_2", "Downtown_BrownstoneOffice_1",
	"Downtown_Residential_3", "Downtown_ModernOffice_1",
]
const CITY_FRONTAGE := 19.0


## Abstand eines Punkts zur Fahrbahnmitte, damit nichts auf die Straße ragt.
func _road_distance(p: Vector2) -> float:
	var best := INF
	for i in spline_pts.size():
		var c := Geometry2D.get_closest_point_to_segment(p, spline_pts[i], spline_pts[(i + 1) % spline_pts.size()])
		best = minf(best, p.distance_to(c))
	return best


## Belegt ein Rechteck am Boden (size: quer und längs zur Drehung `yaw`). Falsch, wenn dort
## schon Kulisse steht oder das Rechteck näher als `road_gap` an die Fahrbahn reicht.
func _claim(center: Vector2, yaw: float, size: Vector2, road_gap := 1.4) -> bool:
	var ax := Vector2(cos(yaw), -sin(yaw)) * maxf(0.5, size.x - 1.0) * 0.5
	var az := Vector2(sin(yaw), cos(yaw)) * maxf(0.5, size.y - 1.0) * 0.5
	var rect := PackedVector2Array([center - ax - az, center + ax - az, center + ax + az, center - ax + az])
	for other in _claimed:
		if not Geometry2D.intersect_polygons(rect, other).is_empty():
			return false
	for i in 4:
		for k in 4:
			var q := rect[i].lerp(rect[(i + 1) % 4], k / 4.0)
			if _road_distance(q) < road_half_w + road_gap or _shortcut_distance(q) < 4.6:
				return false
	_claimed.append(rect)
	return true


## Ein Häuserblock neben der Straße; `out` zeigt von der Fahrbahn weg.
func _spawn_city_block(pt: Vector2, out: Vector2, yaw: float, slot: int) -> void:
	# Ab und zu steht statt eines Blocks ein Neon-Laden in der Häuserzeile.
	if slot % 14 == 5:
		var front := pt + out * (road_half_w + 7.6 + 4.8)
		if _road_distance(front) >= road_half_w + 11.0 and _claim(front, atan2(-out.x, -out.y), Vector2(12.0, 9.0)):
			CityDressing.place(self, ["record-store-front", "retro-video-store-front"][(slot / 14) % 2], front,
					atan2(-out.x, -out.y), 0.8, 0.2, 0.45, 110.0 if OS.has_feature("mobile") else 180.0)
			return
	var m := StreetKit.mesh("downtown", CITY_BUILDINGS[(slot * 5) % CITY_BUILDINGS.size()])
	if m == null:
		return
	var size := m.get_aabb().size
	# Die längere Seite liegt an der Straße.
	var turned := size.x > size.z
	var along := maxf(size.x, size.z)
	var deep := minf(size.x, size.z)
	var s := clampf(CITY_FRONTAGE / along, 0.4, 1.3)
	var turn := yaw + (PI * 0.5 if turned else 0.0)
	var half_deep := 0.0
	var pos := Vector2.ZERO
	var placed := false
	# In engen Kurven passt oft nur eine schmalere Ausgabe des Hauses.
	for shrink: float in [1.0, 0.65]:
		half_deep = deep * s * shrink * 0.5
		pos = pt + out * (road_half_w + 7.6 + half_deep)
		if _road_distance(pos) >= road_half_w + 6.0 + half_deep and _claim(pos, turn, Vector2(size.x, size.z) * s * shrink, 4.0):
			StreetKit.place(self, m, Vector3(pos.x, 0.0, pos.y), turn, s * shrink)
			placed = true
			break
	if not placed:
		return
	# Beleuchtete Hochhäuser dahinter füllen den Nachthimmel.
	var back := pos + out * (half_deep + 11.0)
	if slot % 10 == 3 and _road_distance(back) > road_half_w + 16.0 and _claim(back, yaw, Vector2(18.6, 19.0)):
		CityDressing.place(self, "cyberpunk-building", back, yaw, 1.5, 0.0, 0.6, 320.0)
		return
	if slot % 2 == 0 and _road_distance(back) > road_half_w + 16.0 and _claim(back, yaw, Vector2(14.0, 16.0)):
		var tower := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(14.0, 34.0 + float((slot * 13) % 30), 16.0)
		tower.mesh = box
		tower.material_override = skyscraper_window_mat()
		tower.position = Vector3(back.x, box.size.y * 0.5, back.y)
		tower.rotation.y = yaw
		add_child(tower)


## Läden, Schilder, parkende Autos und Kleinkram auf dem Gehweg.
func _spawn_city_props(pt: Vector2, out: Vector2, yaw: float, slot: int) -> void:
	var face := atan2(out.x, out.y) + PI
	var walk := pt + out * (road_half_w + 4.6)
	if _road_distance(walk) < road_half_w + 3.0:
		return
	var at := Vector3(walk.x, 0.2, walk.y)
	match slot % 8:
		0, 4:
			var sign_at := pt + out * (road_half_w + 7.0)
			StreetKit.place(self, StreetKit.mesh("neon_vertical", "", 8.5), Vector3(sign_at.x, 2.8, sign_at.y), yaw)
		1:
			var shop_at := pt + out * (road_half_w + 5.0)
			StreetKit.place(self, StreetKit.mesh("noodle-shop-front", "", 5.4), Vector3(shop_at.x, 0.2, shop_at.y), face)
		3:
			_spawn_parked_car(["taxi", "police", "armored"][(slot / 8) % 3], walk, yaw + (PI if slot % 2 == 0 else 0.0))
		5:
			if slot % 16 == 5:
				StreetKit.place(self, StreetKit.mesh("motel", "motel_1_01_2", 10.0), at, yaw)
		_:
			var prop := load_prop("vending_machine" if slot % 8 == 6 else "barrier", true)
			prop.position = at
			prop.rotation.y = face
			add_child(prop)


func _spawn_parked_car(id: String, at: Vector2, yaw: float) -> void:
	var rig := VehicleRig.get_data(VehicleVisual.MODEL_PATH % id)
	if rig.is_empty():
		return
	var car := Node3D.new()
	car.position = Vector3(at.x, 0.2, at.y)
	car.rotation.y = yaw
	add_child(car)
	StreetKit.place(car, rig.body, Vector3.ZERO, 0.0)
	for wheel: Dictionary in rig.wheels:
		StreetKit.place(car, wheel.mesh, wheel.center, 0.0)


## Gelb-schwarze Warnfläche quer über die Fahrbahn.
func _spawn_hazard_zone(pos: Vector2, yaw: float) -> void:
	var plane := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(road_half_w * 2.0, 6.5)
	plane.mesh = pm
	var shader := Shader.new()
	shader.code = """shader_type spatial;
varying vec3 world;
void vertex() { world = VERTEX; }
void fragment() {
	float band = step(0.5, fract((world.x + world.z) / 2.6));
	float edge = step(2.6, abs(world.z));
	float wear = fract(sin(dot(floor(world.xz * 9.0), vec2(12.9898, 78.233))) * 43758.5453);
	vec3 paint = mix(vec3(0.035), vec3(0.85, 0.55, 0.04), mix(band, 1.0, edge));
	ALBEDO = paint * (0.82 + 0.18 * wear);
	ROUGHNESS = 0.28;
	EMISSION = paint * 0.07;
}"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	plane.material_override = mat
	plane.position = Vector3(pos.x, 0.018, pos.y)
	plane.rotation.y = yaw
	add_child(plane)


## Am Start stehen Polizei und gepanzerte Wagen quer am Streckenrand.
func _spawn_start_scene() -> void:
	var a := spline_pts[0]
	var dir := (spline_pts[1] - a).normalized()
	var side := Vector2(-dir.y, dir.x)
	var yaw := atan2(-dir.x, -dir.y)
	var cars := [["police", -1.0, -6.0], ["armored", 1.0, -3.0], ["police", 1.0, 5.0], ["taxi", -1.0, 6.0]]
	for c: Array in cars:
		_spawn_parked_car(c[0], a + side * (road_half_w + 3.4) * float(c[1]) + dir * float(c[2]), yaw + PI * 0.3 * float(c[1]))


func _spawn_checkpoint_arch(pos: Vector2, yaw: float, is_finish: bool, col: Color, title_txt := "CHECKPOINT") -> void:
	var arch := Node3D.new()
	arch.position = Vector3(pos.x, 0.0, pos.y)
	arch.rotation.y = yaw
	add_child(arch)
	arch.set_meta("span", true)
	var x_scale := (road_half_w * 2.0 + 3.0) / 22.0
	var has_model := ResourceLoader.exists("res://assets/models/props/checkpoint_arch.glb")
	if has_model:
		var model := load_prop("checkpoint_arch")
		model.scale = Vector3(x_scale, 1.0, 1.0)
		arch.add_child(model)
	else:
		var mat := _mat(col, 0.15, 0.2, col, 2.8)
		var dark := _mat(Color("141b2b"), 0.5, 0.6)
		var span := road_half_w * 2.05
		for sgn in [-1.0, 1.0]:
			var post := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.9, 6.2, 0.9)
			post.mesh = pm
			post.material_override = dark
			post.position = Vector3(sgn * span * 0.5, 3.1, 0)
			arch.add_child(post)
		var top := MeshInstance3D.new()
		var tm := BoxMesh.new()
		tm.size = Vector3(span + 1.0, 0.85, 0.85)
		top.mesh = tm
		top.material_override = mat
		top.position = Vector3(0, 6.0, 0)
		arch.add_child(top)
	# Leuchtende Holo-Beschriftung direkt am Torbogen (wie im Konzeptbild!)
	var lbl := Label3D.new()
	lbl.text = title_txt
	lbl.font_size = 72
	lbl.outline_size = 10
	lbl.modulate = col
	lbl.position = Vector3(0, 6.1, 0.95)
	lbl.double_sided = false
	arch.add_child(lbl)
	var back_lbl := lbl.duplicate()
	back_lbl.position = Vector3(0, 6.1, -0.95)
	back_lbl.rotation_degrees.y = 180.0
	arch.add_child(back_lbl)
	if has_model:
		# Nur am Ziel ein eigener Schriftzug, unterhalb des Balkens
		for text: Label3D in [lbl, back_lbl]:
			text.position.y = 5.0
			text.visible = is_finish

	if is_finish:
		var white := _mat(Color("aeb9c6"), 0.55, 0.05, Color("55606e"), 0.2)
		var black := _mat(Color("0c0f16"), 0.55, 0.05)
		var cell := road_half_w * 2.0 / 16.0
		for column in 16:
			for row in 2:
				var tile := MeshInstance3D.new()
				var lm := BoxMesh.new()
				lm.size = Vector3(cell, 0.02, 0.9)
				tile.mesh = lm
				tile.material_override = white if (column + row) % 2 == 0 else black
				tile.position = Vector3(-road_half_w + (column + 0.5) * cell, 0.03, (row - 0.5) * 0.9)
				arch.add_child(tile)


func _spawn_monorail(pos: Vector2, yaw: float, _is_docks := false) -> void:
	if not ResourceLoader.exists("res://assets/models/props/monorail.glb"):
		return
	if _shortcut_distance(pos) < road_half_w + 16.0:
		return  # die Pfeiler stünden in der Abkürzung
	var bridge := load_prop("monorail")
	bridge.position = Vector3(pos.x, 0.0, pos.y)
	bridge.rotation.y = yaw
	bridge.scale = Vector3((road_half_w + 0.8) / 8.4, 1.0, 1.0)  # Pfeiler neben die Fahrbahn
	bridge.set_meta("span", true)
	add_child(bridge)


func _build_shortcut(pts: Array[Vector2]) -> void:
	var mat := pbr_mat("metal_plate", Color("2c241c"), Vector3(0.24, 0.24, 0.24), true)
	var warn := _mat(Color("ffb833"), 0.2, 0.2, Color("ffb833"), 2.0)
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var diff := b - a
		var length := diff.length()
		var dir := diff / maxf(0.01, length)
		var yaw := atan2(-dir.x, -dir.y)
		_spawn_shortcut_rails(a, dir, length)
		# Belag nur außerhalb der Hauptstraße, sonst liegt eine Platte quer auf der Fahrbahn.
		var from := 0.0
		var to := length
		while from < length and _road_distance(a + dir * from) < road_half_w + 0.3:
			from += 0.5
		while to > from and _road_distance(a + dir * to) < road_half_w + 0.3:
			to -= 0.5
		if i < pts.size() - 2:
			to = length
		if i > 0:
			from = 0.0
		if to - from < 1.0:
			continue
		var mid := a + dir * (from + to) * 0.5
		length = to - from
		var deck := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(7.2, 0.12, length)
		deck.mesh = bm
		deck.material_override = mat
		deck.position = Vector3(mid.x, -0.02, mid.y)
		deck.rotation.y = yaw
		add_child(deck)
		var stripe := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.45, 0.04, length * 0.9)
		stripe.mesh = sm
		stripe.material_override = warn
		stripe.position = Vector3(mid.x, 0.05, mid.y)
		stripe.rotation.y = yaw
		add_child(stripe)


## Niedrige Leitplanken mit Leuchtkante beidseits der Abkürzung.
func _spawn_shortcut_rails(a: Vector2, dir: Vector2, length: float) -> void:
	var side := Vector2(-dir.y, dir.x)
	var yaw := atan2(-dir.x, -dir.y)
	var wall := pbr_mat("concrete_wall", Color("343d4c"), Vector3(0.26, 0.26, 0.26), false)
	var light := _mat(Color("ffb833"), 0.2, 0.2, Color("ffb833"), 1.6)
	var count := maxi(1, ceili(length / 2.0))
	var piece := length / count
	for k in count:
		for sgn: float in [-1.0, 1.0]:
			var p := a + dir * (k + 0.5) * piece + side * sgn * 4.25
			if _road_distance(p) < road_half_w + 1.3 + piece * 0.5:
				continue
			for part: Array in [[Vector3(0.4, 0.8, piece + 0.05), 0.4, wall], [Vector3(0.12, 0.1, piece + 0.05), 0.84, light]]:
				var mi := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = part[0]
				mi.mesh = bm
				mi.material_override = part[2]
				mi.position = Vector3(p.x, float(part[1]), p.y)
				mi.rotation.y = yaw
				add_child(mi)


func _spawn_boost_pad(pos: Vector2, dir: Vector2, drift_only: bool) -> void:
	var col := Color("ff2a85") if drift_only else Color("00e5ff")
	var pad := Node3D.new()
	pad.position = Vector3(pos.x, 0.04, pos.y)
	pad.rotation.y = atan2(-dir.x, -dir.y)
	add_child(pad)
	var mat := _mat(col, 0.1, 0.1, col, 3.0, 0.85)
	for i in 3:
		var z := -1.8 + float(i) * 1.8
		for sgn in [-1.0, 1.0]:
			var bar := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(2.1, 0.04, 0.42)
			bar.mesh = bm
			bar.material_override = mat
			bar.position = Vector3(sgn * 0.82, 0.0, z)
			bar.rotation_degrees.y = -sgn * 28.0  # Spitze zeigt in Fahrtrichtung
			pad.add_child(bar)


func _spawn_shutter(pos: Vector2, dir: Vector2) -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(pos.x, 0.0, pos.y)
	root.rotation.y = atan2(-dir.x, -dir.y)
	add_child(root)
	var width := road_half_w * 1.15
	var steel := _mat(Color("2a303c"), 0.4, 0.8)
	var red := _mat(Color("ff3b30"), 0.3, 0.3, Color("ff3b30"), 1.6)
	var amber := _mat(Color("ffb020"), 0.3, 0.3, Color("ff9a00"), 1.2)
	# [Größe, Ort, Drehung um z, Material]
	var parts := [
		[Vector3(width, 1.9, 0.7), Vector3(0, 1.25, 0), 0.0, steel],
		[Vector3(width + 0.1, 0.22, 0.85), Vector3(0, 2.3, 0), 0.0, red],
		[Vector3(width + 0.1, 0.18, 0.85), Vector3(0, 0.22, 0), 0.0, red],
		[Vector3(0.45, 2.6, 0.95), Vector3(-width * 0.5, 1.3, 0), 0.0, steel],
		[Vector3(0.45, 2.6, 0.95), Vector3(width * 0.5, 1.3, 0), 0.0, steel],
	]
	var stripes := int(width / 1.6)
	for i in stripes:
		parts.append([Vector3(0.45, 2.0, 0.76), Vector3(-width * 0.5 + (i + 0.5) * width / stripes, 1.25, 0), -0.6, amber])
	for part: Array in parts:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = part[0]
		mi.mesh = bm
		mi.position = part[1]
		mi.rotation.z = part[2]
		mi.material_override = part[3]
		root.add_child(mi)
	return root


func _spawn_transport_drone(pos: Vector2) -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(pos.x, 1.55, pos.y)
	add_child(root)
	if ResourceLoader.exists("res://assets/models/props/drone_cargo.glb"):
		root.add_child(load_prop("drone_cargo", true))
		var dl := OmniLight3D.new()
		dl.light_color = Color("ffb833")
		dl.light_energy = 2.6
		dl.omni_range = 8.0
		dl.position = Vector3(0, -0.5, 0)
		root.add_child(dl)
	elif ResourceLoader.exists("res://assets/models/props/transport_drone.glb"):
		root.add_child(load_prop("transport_drone"))
	return root


func _spawn_blackout_marker(center: Vector2, radius: float) -> void:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius - 0.35
	tm.outer_radius = radius
	ring.mesh = tm
	ring.material_override = _mat(Color("6a1fff"), 0.2, 0.0, Color("6a1fff"), 1.6, 0.28)
	ring.position = Vector3(center.x, 0.02, center.y)
	ring.scale = Vector3(1.0, 0.08, 1.0)
	add_child(ring)


func _spawn_hack_cube(pos: Vector2) -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(pos.x, 1.15, pos.y)
	add_child(root)
	var cube := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.25, 1.25, 1.25)
	cube.mesh = bm
	cube.material_override = _mat(Color("123a66"), 0.05, 0.4, Color("00a8ff"), 0.35, 0.24)
	root.add_child(cube)
	# Leuchtende Kanten
	var edge := _mat(Color("ffe044"), 0.2, 0.3, Color("ffd21f"), 1.3)
	for axis in 3:
		for a: float in [-0.625, 0.625]:
			for b: float in [-0.625, 0.625]:
				var bar := MeshInstance3D.new()
				var box := BoxMesh.new()
				var size := Vector3(0.09, 0.09, 0.09)
				size[axis] = 1.34
				box.size = size
				bar.mesh = box
				bar.material_override = edge
				var at := Vector3.ZERO
				at[(axis + 1) % 3] = a
				at[(axis + 2) % 3] = b
				bar.position = at
				cube.add_child(bar)
	var mark := Sprite3D.new()
	mark.texture = load("res://assets/textures/items/mystery.png")
	mark.pixel_size = 0.0054
	mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	mark.shaded = false
	mark.no_depth_test = false
	mark.render_priority = 2
	root.add_child(mark)
	return root


func _point_on_seg(wp: int, t: float) -> Vector2:
	var n := spline_pts.size()
	if n == waypoints.size():
		var i := posmod(wp, n)
		return spline_pts[i].lerp(spline_pts[(i + 1) % n], clampf(t, 0.0, 1.0))
	var subdivs := n / maxi(1, waypoints.size())
	var fidx := (float(posmod(wp, waypoints.size())) + clampf(t, 0.0, 0.999)) * float(subdivs)
	var i0 := int(floor(fidx)) % n
	var i1 := (i0 + 1) % n
	return spline_pts[i0].lerp(spline_pts[i1], fidx - floor(fidx))


func _dir_on_seg(wp: int) -> Vector2:
	var p0 := _point_on_seg(wp, 0.45)
	var p1 := _point_on_seg(wp, 0.55)
	return (p1 - p0).normalized()


## Punkt und Fahrtrichtung `dist` Meter nach der Startlinie (läuft rundherum).
func point_at(dist: float) -> Dictionary:
	var d := fposmod(dist, total_length)
	var i := clampi(seg_cum.bsearch(d, false) - 1, 0, spline_pts.size() - 1)
	var a := spline_pts[i]
	var b := spline_pts[(i + 1) % spline_pts.size()]
	return {"pos": a.lerp(b, clampf((d - seg_cum[i]) / seg_lengths[i], 0.0, 1.0)), "dir": (b - a).normalized()}


func spawn_transform(slot: int, total: int) -> Dictionary:
	if is_arena:
		var ang := TAU * float(slot) / float(maxi(1, total))
		var p := Vector2(cos(ang), sin(ang)) * (arena_radius * 0.65)
		var inward := (-p).normalized()
		return {"pos": p, "yaw": atan2(-inward.x, -inward.y)}
	var a := spline_pts[0]
	var dir := (spline_pts[1] - a).normalized()
	var side := Vector2(-dir.y, dir.x)
	var row := slot / 2
	var col := -1.0 if slot % 2 == 0 else 1.0
	var p := a - dir * (6.0 + float(row) * 5.2) + side * (col * 3.8)
	return {"pos": p, "yaw": atan2(-dir.x, -dir.y)}


func step(dt: float, focus_pos: Vector2) -> void:
	_t += dt
	for sh in shutters:
		var cyc := fmod(_t + float(sh.phase), float(sh.period)) / float(sh.period)
		var closed := cyc > 0.52
		sh.closed = closed
		var target_y := 0.0 if closed else -2.5
		sh.node.position.y = lerpf(sh.node.position.y, target_y, minf(1.0, dt * 8.0))

	for dr in drones:
		var offset := sin(_t * float(dr.speed) * 0.14) * (road_half_w - 2.6)
		var p: Vector2 = dr.center + dr.side * offset
		dr.pos = p
		dr.node.position = Vector3(p.x, 1.55 + sin(_t * 4.5) * 0.18, p.y)

	for hc in hack_cubes:
		if not hc.active:
			hc.respawn -= dt
			if hc.respawn <= 0.0:
				hc.active = true
				hc.node.visible = true
		if hc.active:
			hc.node.rotation.y += dt * 2.2
			hc.node.rotation.x += dt * 1.1
			hc.node.position.y = 1.15 + sin(_t * 3.5 + hc.pos.x) * 0.22

	if sun_light and env_node and env_node.environment:
		var dim := in_blackout(focus_pos)
		sun_light.light_energy = lerpf(sun_light.light_energy, 0.08 if dim else 0.62, minf(1.0, dt * 5.0))
		env_node.environment.ambient_light_energy = lerpf(env_node.environment.ambient_light_energy, 0.14 if dim else AMBIENT, minf(1.0, dt * 5.0))


func in_blackout(pos: Vector2) -> bool:
	return blackout_radius > 0.0 and pos.distance_to(blackout_center) < blackout_radius


func in_shortcut(pos: Vector2) -> bool:
	if shortcut_pts.size() < 3:
		return false
	for i in shortcut_pts.size() - 1:
		var d: float = float(_dist_to_segment(pos, shortcut_pts[i], shortcut_pts[i + 1]).dist)
		if d < 3.6:
			return true
	return false


## Nächster Punkt auf der Abkürzung: {pt, dist}; dist = unendlich ohne Abkürzung.
func on_shortcut_line(pos: Vector2) -> Dictionary:
	var best := {"pt": pos, "dist": INF}
	for i in shortcut_pts.size() - 1:
		var res := _dist_to_segment(pos, shortcut_pts[i], shortcut_pts[i + 1])
		if float(res.dist) < float(best.dist):
			best = res
	return best


func project_on_track(pos: Vector2) -> Dictionary:
	if is_arena:
		var dist := pos.length()
		var nrm := -pos.normalized() if dist > 0.01 else Vector2(0, 1)
		return {
			"closest": pos,
			"dist": dist,
			"wall_gap": maxf(0.0, arena_radius - dist),
			"normal": nrm,
			"progress": 0.0,
			"wp": 0,
			"dir": Vector2(0, -1),
		}
	var best_d := 1e9
	var best_pt := pos
	var best_i := 0
	var best_t := 0.0
	var best_dir := Vector2(0, -1)
	var n := spline_pts.size()
	for i in n:
		var a := spline_pts[i]
		var b := spline_pts[(i + 1) % n]
		var res := _dist_to_segment(pos, a, b)
		if float(res.dist) < best_d:
			best_d = float(res.dist)
			best_pt = res.pt
			best_i = i
			best_t = float(res.t)
			best_dir = (b - a).normalized()
	var prog := (seg_cum[best_i] + seg_lengths[best_i] * best_t) / maxf(0.01, total_length)
	var wall_gap := maxf(0.0, road_half_w - best_d)
	var to_center := best_pt - pos
	var normal := to_center.normalized() if to_center.length_squared() > 0.0001 else Vector2.ZERO
	var subdivs := maxi(1, n / maxi(1, waypoints.size()))
	return {
		"closest": best_pt,
		"dist": best_d,
		"wall_gap": wall_gap,
		"normal": normal,
		"progress": prog,
		"wp": (best_i / subdivs) % waypoints.size(),
		"dir": best_dir,
	}


static func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> Dictionary:
	var ab := b - a
	var l2 := ab.length_squared()
	var t := clampf((p - a).dot(ab) / maxf(0.0001, l2), 0.0, 1.0)
	var pt := a + ab * t
	return {"pt": pt, "dist": p.distance_to(pt), "t": t}
