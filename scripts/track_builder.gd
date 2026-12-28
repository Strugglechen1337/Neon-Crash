class_name TrackBuilder
extends Node3D
## Baut Cyberpunk-Strecken & Scrap-Arena in 3D: nasser Asphalt, Neon-Banden, Holo-Checkpoints,
## Neon-Boost-Pads, Sicherheits-Schotts, Transportdrohnen, Stromausfall-Zonen & Quick-Hack-Würfel.

var track_idx := 0
var cfg: Dictionary = {}
var is_arena := false
var road_half_w := 11.0
var arena_radius := 56.0
var waypoints: Array[Vector2] = []
var total_length := 1.0
var seg_lengths: Array[float] = []
var seg_cum: Array[float] = []

var boost_pads: Array[Dictionary] = []  # {pos: Vector2, dir: Vector2, drift_only: bool, radius: float}
var shutters: Array[Dictionary] = []    # {pos: Vector2, dir: Vector2, side: Vector2, phase: float, period: float, closed: bool, node: Node3D}
var drones: Array[Dictionary] = []      # {center: Vector2, side: Vector2, speed: float, pos: Vector2, node: Node3D}
var hack_cubes: Array[Dictionary] = []  # {pos: Vector2, active: bool, respawn: float, node: Node3D}
var pillars: Array[Dictionary] = []     # {pos: Vector2, radius: float}
var shortcut_pts: Array[Vector2] = []
var blackout_center := Vector2.ZERO
var blackout_radius := 0.0

var env_node: WorldEnvironment
var sun_light: DirectionalLight3D
var _t := 0.0
var _obstacles_on := true
var _hacks_on := true


func build(idx: int, enable_hacks := true, enable_obstacles := true) -> void:
	track_idx = clampi(idx, 0, Data.TRACKS.size() - 1)
	cfg = Data.track(track_idx)
	is_arena = bool(cfg.get("arena", false))
	road_half_w = float(cfg.get("road_w", 22.0)) * 0.5
	arena_radius = float(cfg.get("arena_radius", 56.0))
	_hacks_on = enable_hacks
	_obstacles_on = enable_obstacles

	waypoints.clear()
	for p: Vector2 in cfg.waypoints:
		waypoints.append(p)
	_precompute_segments()
	_build_environment()
	if is_arena:
		_build_arena()
	else:
		_build_circuit()


func _precompute_segments() -> void:
	seg_lengths.clear()
	seg_cum.clear()
	total_length = 0.0
	for i in waypoints.size():
		var a := waypoints[i]
		var b := waypoints[(i + 1) % waypoints.size()]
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
		m.normal_scale = 0.85
	if wet:
		m.roughness = 0.24
		m.metallic = 0.28
		m.clearcoat_enabled = true
		m.clearcoat = 0.65
		m.clearcoat_roughness = 0.14
	return m


static func wet_asphalt_mat(tint := Color(0.46, 0.50, 0.58), wetness := 0.84) -> Material:
	if ResourceLoader.exists("res://shaders/wet_asphalt.gdshader"):
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/wet_asphalt.gdshader")
		if ResourceLoader.exists("res://assets/textures/asphalt_albedo.jpg"):
			sm.set_shader_parameter("albedo_tex", load("res://assets/textures/asphalt_albedo.jpg"))
		if ResourceLoader.exists("res://assets/textures/asphalt_normal.jpg"):
			sm.set_shader_parameter("normal_tex", load("res://assets/textures/asphalt_normal.jpg"))
		if ResourceLoader.exists("res://assets/textures/asphalt_arm.jpg"):
			sm.set_shader_parameter("arm_tex", load("res://assets/textures/asphalt_arm.jpg"))
		sm.set_shader_parameter("tint", tint)
		sm.set_shader_parameter("wetness", wetness)
		sm.set_shader_parameter("uv_scale", 0.20)
		return sm
	return pbr_mat("asphalt", tint, Vector3(0.14, 0.14, 0.14), true)


static func skyscraper_window_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("242b38")
	m.roughness = 0.42
	m.metallic = 0.45
	if ResourceLoader.exists("res://assets/textures/skyline_albedo.png"):
		m.albedo_texture = load("res://assets/textures/skyline_albedo.png")
	if ResourceLoader.exists("res://assets/textures/skyline_emis.png"):
		m.emission_enabled = true
		m.emission_texture = load("res://assets/textures/skyline_emis.png")
		m.emission_energy_multiplier = 1.55
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.055, 0.032, 0.055)
	return m


static func shop_window_mat(light_col: Color, accent_col: Color) -> Material:
	if ResourceLoader.exists("res://shaders/shop.gdshader"):
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/shop.gdshader")
		sm.set_shader_parameter("light", light_col)
		sm.set_shader_parameter("accent", accent_col)
		sm.set_shader_parameter("energy", 0.85)
		return sm
	return _mat(light_col, 0.2, 0.2, accent_col, 1.4)


static var _prop_cache := {}


static func load_prop(prop_name: String) -> Node3D:
	var path := "res://assets/models/props/%s.glb" % prop_name
	if not _prop_cache.has(path):
		if ResourceLoader.exists(path):
			_prop_cache[path] = load(path)
		else:
			return Node3D.new()
	var sc: PackedScene = _prop_cache[path]
	return sc.instantiate() if sc else Node3D.new()


func _build_environment() -> void:
	env_node = WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	if ResourceLoader.exists("res://assets/textures/night_sky.hdr"):
		var pm_sky := PanoramaSkyMaterial.new()
		pm_sky.panorama = load("res://assets/textures/night_sky.hdr")
		pm_sky.energy_multiplier = 0.78
		sky.sky_material = pm_sky
	else:
		var sm := ProceduralSkyMaterial.new()
		sm.sky_top_color = cfg.get("sky_top", Color("060914"))
		sm.sky_horizon_color = cfg.get("sky_horizon", Color("151329"))
		sm.ground_bottom_color = Color("04060b")
		sm.ground_horizon_color = Color("0a0f1c")
		sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.55
	env.ambient_light_color = Color("1b273b")
	env.ambient_light_energy = 0.52
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# Realistisches ACES Filmic Tonemapping + SSAO + SSR (Spiegelungen auf Regenpfützen!)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.98
	var is_pc := not OS.has_feature("mobile")
	env.ssao_enabled = is_pc
	env.ssao_radius = 1.8
	env.ssao_intensity = 1.9
	env.ssr_enabled = is_pc
	env.ssr_max_steps = 48
	env.ssr_fade_in = 0.12
	env.ssr_fade_out = 1.8
	env.glow_enabled = true
	env.glow_intensity = 0.44
	env.glow_bloom = 0.10
	env.glow_hdr_threshold = 1.15
	env.fog_enabled = true
	env.fog_light_color = Color("0e1626")
	env.fog_light_energy = 0.65
	env.fog_density = 0.0042
	env_node.environment = env
	add_child(env_node)

	sun_light = DirectionalLight3D.new()
	sun_light.light_color = Color("90bce8")
	sun_light.light_energy = 0.72
	sun_light.rotation_degrees = Vector3(-44, 34, 0)
	sun_light.shadow_enabled = is_pc
	add_child(sun_light)

	# Regenfeuchter Megacity-Untergrund (PBR)
	var floor_m := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(560, 560)
	floor_m.mesh = pm
	floor_m.position.y = -0.08
	floor_m.material_override = pbr_mat("concrete_floor", Color("242b38"), Vector3(0.08, 0.08, 0.08), true)
	add_child(floor_m)

	# Ferne 360°-Megacity-Skyline am Horizont (verhindert leeren Horizont in der 3rd-Person-Ansicht!)
	_build_distant_skyline()


func _build_distant_skyline() -> void:
	var win_mat := skyscraper_window_mat()
	var dark_mat := pbr_mat("concrete_wall", Color("232a36"), Vector3(0.12, 0.12, 0.12), false)
	var ring_r := 185.0 if not is_arena else 125.0
	for i in 28:
		var ang := TAU * float(i) / 28.0
		var r := ring_r + float((i * 19) % 38)
		var h := 48.0 + float((i * 23) % 68)
		var w := 18.0 + float((i * 11) % 18)
		var tower := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(w, h, w)
		tower.mesh = bm
		tower.material_override = win_mat if i % 3 != 0 else dark_mat
		tower.position = Vector3(cos(ang) * r, h * 0.5 - 1.0, sin(ang) * r)
		tower.rotation.y = -ang
		add_child(tower)


func _build_circuit() -> void:
	var acc_a: Color = cfg.accent_a
	var acc_b: Color = cfg.accent_b
	var road_mat := wet_asphalt_mat(Color(0.48, 0.52, 0.60), 0.86)
	var curb_a := _mat(acc_a, 0.2, 0.3, acc_a, 2.2)
	var curb_b := _mat(acc_b, 0.2, 0.3, acc_b, 2.2)
	var wall_mat := pbr_mat("concrete_wall", Color("505866"), Vector3(0.24, 0.24, 0.24), false)
	var sidewalk_mat := pbr_mat("concrete_floor", Color("485260"), Vector3(0.22, 0.22, 0.22), true)
	var stripe_mat := _mat(Color("b6c8dc"), 0.45, 0.05, Color("6688aa"), 0.22)

	# Fahrbahn-Segmente, Kurven-Verbindungen, Banden & Holo-Checkpoints
	for i in waypoints.size():
		var a := waypoints[i]
		var b := waypoints[(i + 1) % waypoints.size()]
		var diff := b - a
		var length := diff.length()
		var dir := diff / maxf(0.001, length)
		var side := Vector2(-dir.y, dir.x)
		var mid := (a + b) * 0.5
		var yaw := atan2(-dir.x, -dir.y)

		# Asphalt-Segment
		var seg := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(road_half_w * 2.0, 0.16, length + road_half_w * 0.4)
		seg.mesh = bm
		seg.material_override = road_mat
		seg.position = Vector3(mid.x, -0.02, mid.y)
		seg.rotation.y = yaw
		add_child(seg)

		# Kurvenscheibe an jedem Waypoint für glatte Übergänge
		var corner := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = road_half_w
		cm.bottom_radius = road_half_w
		cm.height = 0.16
		cm.radial_segments = 20
		corner.mesh = cm
		corner.material_override = road_mat
		corner.position = Vector3(a.x, -0.02, a.y)
		add_child(corner)

		# Mittellinie (gestrichelt)
		var dashes := maxi(2, int(length / 10.0))
		for d in dashes:
			var t := (float(d) + 0.5) / float(dashes)
			var dp := a.lerp(b, t)
			var dash := MeshInstance3D.new()
			var dm := BoxMesh.new()
			dm.size = Vector3(0.35, 0.04, 4.0)
			dash.mesh = dm
			dash.material_override = stripe_mat
			dash.position = Vector3(dp.x, 0.07, dp.y)
			dash.rotation.y = yaw
			add_child(dash)

		# Beton-Leitplanken + schmale LED-Leitlinie + Gehweg links & rechts
		for sgn: float in [-1.0, 1.0]:
			var wp: Vector2 = mid + side * (road_half_w + 0.65) * sgn
			var rail := MeshInstance3D.new()
			var rm := BoxMesh.new()
			rm.size = Vector3(0.85, 1.15, length * 0.94)
			rail.mesh = rm
			rail.material_override = wall_mat
			rail.position = Vector3(wp.x, 0.58, wp.y)
			rail.rotation.y = yaw
			add_child(rail)

			var glow := MeshInstance3D.new()
			var gm := BoxMesh.new()
			gm.size = Vector3(0.92, 0.10, length * 0.92)
			glow.mesh = gm
			glow.material_override = curb_a if sgn < 0.0 else curb_b
			glow.position = Vector3(wp.x, 0.92, wp.y)
			glow.rotation.y = yaw
			add_child(glow)

			var sw_p: Vector2 = mid + side * (road_half_w + 3.8) * sgn
			var sw := MeshInstance3D.new()
			var swm := BoxMesh.new()
			swm.size = Vector3(5.6, 0.24, length * 0.96)
			sw.mesh = swm
			sw.material_override = sidewalk_mat
			sw.position = Vector3(sw_p.x, 0.08, sw_p.y)
			sw.rotation.y = yaw
			add_child(sw)

		# Holo-Checkpoint-Bogen an ausgewählten Waypoints (Start/Ziel bei i == 0)
		if i == 0 or i % 3 == 0:
			_spawn_checkpoint_arch(a, yaw, i == 0, acc_a if i == 0 else acc_b)

		# Hochbahn-Überführung (Monorail) & Flyover-Brücke über ausgewählte Geraden
		if i in [1, 5, 8]:
			_spawn_monorail(mid, yaw)
		elif i == 4 and ResourceLoader.exists("res://assets/models/props/overpass.glb"):
			var ov := load_prop("overpass")
			ov.position = Vector3(mid.x, 0.0, mid.y)
			ov.rotation.y = yaw
			add_child(ov)

		# Megacity-Hochhäuser & Neon-Schilder entlang der Straße
		_spawn_city_blocks(mid, side, yaw, i, acc_a, acc_b)

	# Risk/Reward Wartungsschacht-Abkürzung
	shortcut_pts.clear()
	for sp: Vector2 in cfg.get("shortcut", []):
		shortcut_pts.append(sp)
	if shortcut_pts.size() >= 3:
		_build_shortcut(shortcut_pts)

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
	floor_m.material_override = wet_asphalt_mat(Color(0.44, 0.48, 0.56), 0.85)
	floor_m.position.y = -0.02
	add_child(floor_m)

	# Äußerer Industrie-Ringwall
	var ring_segs := 32
	var wall_mat := pbr_mat("metal_plate", Color("485264"), Vector3(0.22, 0.22, 0.22), false)
	var glow_a := _mat(acc_a, 0.2, 0.2, acc_a, 2.8)
	var glow_b := _mat(acc_b, 0.2, 0.2, acc_b, 2.8)
	for i in ring_segs:
		var ang := TAU * float(i) / float(ring_segs)
		var pos := Vector2(cos(ang), sin(ang)) * (arena_radius + 0.8)
		var seg_w := TAU * arena_radius / float(ring_segs) + 0.6
		var w := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(seg_w, 3.2, 1.4)
		w.mesh = bm
		w.material_override = wall_mat
		w.position = Vector3(pos.x, 1.6, pos.y)
		w.rotation.y = -ang + PI * 0.5
		add_child(w)
		var g := MeshInstance3D.new()
		var gm := BoxMesh.new()
		gm.size = Vector3(seg_w, 0.32, 1.55)
		g.mesh = gm
		g.material_override = glow_a if i % 2 == 0 else glow_b
		g.position = Vector3(pos.x, 2.5, pos.y)
		g.rotation.y = -ang + PI * 0.5
		add_child(g)
		# Flutlichter, Container, Hafenkräne & Gebäude rund um die Scrap-Arena
		if i % 4 == 0:
			var fl := load_prop("flood_lights")
			var fl_p := Vector2(cos(ang), sin(ang)) * (arena_radius + 3.5)
			fl.position = Vector3(fl_p.x, 0.0, fl_p.y)
			fl.rotation.y = atan2(-fl_p.x, -fl_p.y)
			add_child(fl)
			if i % 8 == 0 and ResourceLoader.exists("res://assets/models/props/container.glb"):
				var cont := load_prop("container")
				var cp := Vector2(cos(ang + 0.14), sin(ang + 0.14)) * (arena_radius + 5.0)
				cont.position = Vector3(cp.x, 0.0, cp.y)
				cont.rotation.y = -ang
				add_child(cont)
		elif i % 4 == 2:
			var bp2 := Vector2(cos(ang), sin(ang)) * (arena_radius + 14.0)
			if i % 8 == 2 and ResourceLoader.exists("res://assets/models/props/crane.glb"):
				var cr := load_prop("crane")
				cr.position = Vector3(bp2.x, 0.0, bp2.y)
				cr.rotation.y = atan2(-bp2.x, -bp2.y)
				add_child(cr)
			elif ResourceLoader.exists("res://assets/models/props/building_cyber_1.glb"):
				var cb := load_prop("building_cyber_1")
				cb.position = Vector3(bp2.x, 0.0, bp2.y)
				cb.rotation.y = atan2(-bp2.x, -bp2.y)
				add_child(cb)
			else:
				var tower := MeshInstance3D.new()
				var tbm := BoxMesh.new()
				var th := 28.0 + float((i * 7) % 24)
				tbm.size = Vector3(14.0, th, 14.0)
				tower.mesh = tbm
				tower.material_override = skyscraper_window_mat()
				tower.position = Vector3(bp2.x, th * 0.5, bp2.y)
				tower.rotation.y = -ang
				add_child(tower)

	# 4 Neon-Säulen als Deckung & Ramm-Hindernisse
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
		bcm.top_radius = 3.55
		bcm.bottom_radius = 3.55
		bcm.height = 0.5
		band.mesh = bcm
		band.material_override = glow_b
		band.position = Vector3(p.x, 2.0, p.y)
		add_child(band)

	# Zentrales Boost-Kreuz
	for dir: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var bp := dir * 13.0
		boost_pads.append({"pos": bp, "dir": dir, "drift_only": false, "radius": 4.4})
		_spawn_boost_pad(bp, dir, false)

	# 8 Quick-Hack-Würfel rund um die Arena
	if _hacks_on:
		for i in 8:
			var ang := TAU * float(i) / 8.0
			var hp := Vector2(cos(ang), sin(ang)) * (36.0 if i % 2 == 0 else 18.0)
			var node := _spawn_hack_cube(hp)
			hack_cubes.append({"pos": hp, "active": true, "respawn": 0.0, "node": node})


func _spawn_checkpoint_arch(pos: Vector2, yaw: float, is_finish: bool, col: Color) -> void:
	var arch := Node3D.new()
	arch.position = Vector3(pos.x, 0.0, pos.y)
	arch.rotation.y = yaw
	add_child(arch)
	var x_scale := (road_half_w * 2.0) / 22.0
	if ResourceLoader.exists("res://assets/models/props/checkpoint_arch.glb"):
		var model := load_prop("checkpoint_arch")
		model.scale = Vector3(x_scale, 1.0, 1.0)
		arch.add_child(model)
	else:
		var mat := _mat(col, 0.15, 0.2, col, 3.2)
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
	if is_finish:
		# Ziellinien-Muster auf Asphalt
		var line := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(road_half_w * 1.95, 0.06, 2.2)
		line.mesh = lm
		line.material_override = _mat(Color("f4f8ff"), 0.3, 0.1, Color("00f0ff"), 1.6)
		line.position = Vector3(0, 0.08, 0)
		arch.add_child(line)


func _spawn_monorail(pos: Vector2, yaw: float) -> void:
	if not ResourceLoader.exists("res://assets/models/props/monorail.glb"):
		return
	var bridge := load_prop("monorail")
	bridge.position = Vector3(pos.x, 0.0, pos.y)
	bridge.rotation.y = yaw
	bridge.scale = Vector3((road_half_w * 2.0) / 22.0, 1.0, 1.0)
	add_child(bridge)


func _spawn_city_blocks(mid: Vector2, side: Vector2, yaw: float, seed_i: int, acc_a: Color, acc_b: Color) -> void:
	var win_mat := skyscraper_window_mat()
	var conc_mat := pbr_mat("concrete_wall", Color("3a4252"), Vector3(0.18, 0.18, 0.18), false)
	var corr_mat := pbr_mat("corrugated", Color("363e4c"), Vector3(0.18, 0.18, 0.18), false)
	var shop_warm := shop_window_mat(Color("ffb870"), acc_b)
	var shop_cool := shop_window_mat(Color("7ad8ff"), acc_a)
	var neon_cols := [acc_a, acc_b, Color("ffb833"), Color("33ff99")]
	var is_docks := str(cfg.get("id", "")) == "industrie_docks"

	for sgn: float in [-1.0, 1.0]:
		var face_road := atan2(side.x * sgn, side.y * sgn)
		var slot := (seed_i * 2 + int(sgn > 0.0))
		var dist := road_half_w + 13.5 + float((seed_i * 7 + int(sgn > 0.0) * 3) % 4)
		var pos: Vector2 = mid + side * dist * sgn
		var placed_real_building := false

		if is_docks:
			# Industrie-Docks 99: echte Lagerhallen, Hafenkräne & Schiffscontainer-Stapel
			if slot % 3 == 0 and ResourceLoader.exists("res://assets/models/props/building_industrial.glb"):
				var wh := load_prop("building_industrial")
				var wh_p: Vector2 = mid + side * (road_half_w + 16.5) * sgn
				wh.position = Vector3(wh_p.x, 0.0, wh_p.y)
				wh.rotation.y = face_road
				wh.scale = Vector3(0.46, 0.72, 0.46)
				add_child(wh)
				placed_real_building = true
			elif slot % 3 == 1 and ResourceLoader.exists("res://assets/models/props/crane.glb"):
				var crane := load_prop("crane")
				var cr_p: Vector2 = mid + side * (road_half_w + 18.0) * sgn
				crane.position = Vector3(cr_p.x, 0.0, cr_p.y)
				crane.rotation.y = face_road
				add_child(crane)
				if ResourceLoader.exists("res://assets/models/props/container.glb"):
					for lvl in 2:
						var cont := load_prop("container")
						var cp: Vector2 = mid + side * (road_half_w + 7.5) * sgn
						cont.position = Vector3(cp.x, float(lvl) * 2.6, cp.y)
						cont.rotation.y = yaw
						add_child(cont)
				placed_real_building = true
		else:
			# Neon-Markt Sektor 04: echte Cyberpunk-Hochhäuser & Retro-Ladenzeilen
			if slot % 3 == 0 and ResourceLoader.exists("res://assets/models/props/building_cyber_1.glb"):
				var cb1 := load_prop("building_cyber_1")
				cb1.position = Vector3(pos.x, 0.0, pos.y)
				cb1.rotation.y = face_road
				add_child(cb1)
				placed_real_building = true
			elif slot % 3 == 1 and ResourceLoader.exists("res://assets/models/props/building_cyber_2.glb"):
				var cb2 := load_prop("building_cyber_2")
				var p2: Vector2 = mid + side * (road_half_w + 12.2) * sgn
				cb2.position = Vector3(p2.x, 0.0, p2.y)
				cb2.rotation.y = face_road
				add_child(cb2)
				placed_real_building = true

		if not placed_real_building:
			var h := 24.0 + float((seed_i * 13 + int(sgn > 0.0) * 7) % 26)
			var w := 13.5 + float((seed_i * 3) % 6)
			var d := 16.0 + float((seed_i * 5) % 8)
			var b := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(w, h, d)
			b.mesh = bm
			b.material_override = win_mat if slot % 2 == 0 else (conc_mat if seed_i % 2 == 0 else corr_mat)
			b.position = Vector3(pos.x, h * 0.5, pos.y)
			b.rotation.y = yaw
			add_child(b)

			var shop_pos: Vector2 = pos - side * (w * 0.51) * sgn
			var shop := MeshInstance3D.new()
			var shm := BoxMesh.new()
			shm.size = Vector3(0.35, 3.6, d * 0.78)
			shop.mesh = shm
			shop.material_override = shop_warm if slot % 2 == 0 else shop_cool
			shop.position = Vector3(shop_pos.x, 1.9, shop_pos.y)
			shop.rotation.y = yaw
			add_child(shop)

			var hvac := load_prop("hvac")
			hvac.position = Vector3(pos.x, h, pos.y)
			hvac.rotation.y = yaw
			hvac.scale = Vector3(2.2, 2.2, 2.2)
			add_child(hvac)

			# Leuchtendes 2:1 Cyberpunk-Billboard an der Fassade (1024x512)
			var bb_path := "res://assets/textures/billboard_%d.png" % (slot % 3)
			var sign_m := MeshInstance3D.new()
			var sm := BoxMesh.new()
			sm.size = Vector3(0.30, 3.8, 7.6)
			sign_m.mesh = sm
			if ResourceLoader.exists(bb_path):
				var bmat := StandardMaterial3D.new()
				var btx: Texture2D = load(bb_path)
				bmat.albedo_texture = btx
				bmat.emission_enabled = true
				bmat.emission_texture = btx
				bmat.emission_energy_multiplier = 1.65
				sign_m.material_override = bmat
			else:
				var ncol: Color = neon_cols[slot % neon_cols.size()]
				sign_m.material_override = _mat(ncol, 0.15, 0.1, ncol, 2.4)
			var inward: Vector2 = pos - side * (w * 0.52) * sgn
			sign_m.position = Vector3(inward.x, 6.2 + float(seed_i % 3) * 1.8, inward.y)
			sign_m.rotation.y = yaw
			add_child(sign_m)

		# Realistische Straßenlaterne + echtes Licht auf dem nassen Asphalt
		var lamp_pos: Vector2 = mid + side * (road_half_w + 2.2) * sgn
		var lamp := load_prop("streetlamp")
		lamp.position = Vector3(lamp_pos.x, 0.0, lamp_pos.y)
		lamp.rotation.y = face_road
		add_child(lamp)
		if seed_i % 2 == 0 and sgn < 0.0:
			var sl := OmniLight3D.new()
			sl.light_color = Color("7ad8ff") if seed_i % 4 == 0 else Color("ff80b0")
			sl.light_energy = 5.5
			sl.omni_range = 22.0
			sl.omni_attenuation = 1.5
			sl.position = Vector3(lamp_pos.x, 6.2, lamp_pos.y)
			add_child(sl)

		# Street-Props am Gehweg (Neon-Schilder, Automaten, Marktstände, Container, Flutlichter, Hydranten)
		var prop_pos: Vector2 = mid + side * (road_half_w + 3.8) * sgn
		if slot % 5 == 0 and ResourceLoader.exists("res://assets/models/props/neon_sign_2.glb"):
			var ns2 := load_prop("neon_sign_2")
			ns2.position = Vector3(prop_pos.x, 0.0, prop_pos.y)
			ns2.rotation.y = face_road
			add_child(ns2)
		elif slot % 5 == 1 and ResourceLoader.exists("res://assets/models/props/vending_machine.glb"):
			var vm := load_prop("vending_machine")
			vm.position = Vector3(prop_pos.x, 0.0, prop_pos.y)
			vm.rotation.y = face_road
			add_child(vm)
			var vml := OmniLight3D.new()
			vml.light_color = Color("00e5ff")
			vml.light_energy = 1.6
			vml.omni_range = 5.5
			vml.position = Vector3(prop_pos.x, 1.4, prop_pos.y)
			add_child(vml)
		elif slot % 5 == 2 and ResourceLoader.exists("res://assets/models/props/market_stall.glb") and not is_docks:
			var stall := load_prop("market_stall")
			stall.position = Vector3(prop_pos.x, 0.0, prop_pos.y)
			stall.rotation.y = face_road
			add_child(stall)
		elif slot % 5 == 3 and ResourceLoader.exists("res://assets/models/props/neon_sign_1.glb"):
			var ns1 := load_prop("neon_sign_1")
			ns1.position = Vector3(prop_pos.x, 3.2, prop_pos.y)
			ns1.rotation.y = face_road
			ns1.scale = Vector3(3.6, 3.6, 3.6)
			add_child(ns1)
		else:
			var prop_kind: String = ["flood_lights", "container", "barrier", "fire_hydrant", "wet_sign", "crate", "barrel", "generator"][(seed_i * 3 + int(sgn > 0.0)) % 8]
			var prop := load_prop(prop_kind)
			prop.position = Vector3(prop_pos.x, 0.0, prop_pos.y)
			prop.rotation.y = face_road if prop_kind in ["flood_lights", "wet_sign", "fire_hydrant"] else yaw
			add_child(prop)


func _build_shortcut(pts: Array[Vector2]) -> void:
	var mat := _mat(Color("241e18"), 0.35, 0.35)
	var warn := _mat(Color("ffb833"), 0.2, 0.2, Color("ffb833"), 2.4)
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var diff := b - a
		var length := diff.length()
		var dir := diff / maxf(0.01, length)
		var mid := (a + b) * 0.5
		var yaw := atan2(-dir.x, -dir.y)
		var deck := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(7.2, 0.15, length)
		deck.mesh = bm
		deck.material_override = mat
		deck.position = Vector3(mid.x, -0.01, mid.y)
		deck.rotation.y = yaw
		add_child(deck)
		var stripe := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.5, 0.06, length * 0.9)
		stripe.mesh = sm
		stripe.material_override = warn
		stripe.position = Vector3(mid.x, 0.08, mid.y)
		stripe.rotation.y = yaw
		add_child(stripe)


func _spawn_boost_pad(pos: Vector2, dir: Vector2, drift_only: bool) -> void:
	var col := Color("ff2a85") if drift_only else Color("00f0ff")
	var pad := Node3D.new()
	pad.position = Vector3(pos.x, 0.09, pos.y)
	pad.rotation.y = atan2(-dir.x, -dir.y)
	add_child(pad)
	var mat := _mat(col, 0.1, 0.1, col, 3.6, 0.9)
	for i in 3:
		var z := -1.8 + float(i) * 1.8
		for sgn in [-1.0, 1.0]:
			var bar := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(2.2, 0.05, 0.45)
			bar.mesh = bm
			bar.material_override = mat
			bar.position = Vector3(sgn * 0.85, 0.0, z)
			bar.rotation_degrees.y = sgn * 28.0
			pad.add_child(bar)


func _spawn_shutter(pos: Vector2, dir: Vector2) -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(pos.x, 0.0, pos.y)
	root.rotation.y = atan2(-dir.x, -dir.y)
	add_child(root)
	var gate := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(road_half_w * 1.15, 2.4, 1.1)
	gate.mesh = bm
	gate.material_override = _mat(Color("ff3b30"), 0.25, 0.5, Color("ff3b30"), 2.4)
	gate.position = Vector3(0, 1.2, 0)
	root.add_child(gate)
	return root


func _spawn_transport_drone(pos: Vector2) -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(pos.x, 1.55, pos.y)
	add_child(root)
	if ResourceLoader.exists("res://assets/models/props/drone_cargo.glb"):
		root.add_child(load_prop("drone_cargo"))
		var dl := OmniLight3D.new()
		dl.light_color = Color("ffb833")
		dl.light_energy = 2.6
		dl.omni_range = 8.0
		dl.position = Vector3(0, -0.5, 0)
		root.add_child(dl)
	elif ResourceLoader.exists("res://assets/models/props/transport_drone.glb"):
		root.add_child(load_prop("transport_drone"))
	else:
		var body := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(3.2, 1.2, 2.4)
		body.mesh = bm
		body.material_override = _mat(Color("222a3a"), 0.4, 0.6)
		root.add_child(body)
		var ring := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(3.4, 0.24, 2.6)
		ring.mesh = rm
		ring.material_override = _mat(Color("ffb833"), 0.2, 0.2, Color("ffb833"), 3.2)
		root.add_child(ring)
	return root


func _spawn_blackout_marker(center: Vector2, radius: float) -> void:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius - 0.5
	tm.outer_radius = radius
	ring.mesh = tm
	ring.material_override = _mat(Color("6a1fff"), 0.2, 0.0, Color("6a1fff"), 1.6, 0.32)
	ring.position = Vector3(center.x, 0.14, center.y)
	add_child(ring)


func _spawn_hack_cube(pos: Vector2) -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(pos.x, 1.15, pos.y)
	add_child(root)
	var cube := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.45, 1.45, 1.45)
	cube.mesh = bm
	cube.material_override = _mat(Color("ffe044"), 0.1, 0.2, Color("00f0ff"), 2.8, 0.85)
	root.add_child(cube)
	return root


func _point_on_seg(wp: int, t: float) -> Vector2:
	var i := posmod(wp, waypoints.size())
	var a := waypoints[i]
	var b := waypoints[(i + 1) % waypoints.size()]
	return a.lerp(b, clampf(t, 0.0, 1.0))


func _dir_on_seg(wp: int) -> Vector2:
	var i := posmod(wp, waypoints.size())
	var a := waypoints[i]
	var b := waypoints[(i + 1) % waypoints.size()]
	return (b - a).normalized()


func spawn_transform(slot: int, total: int) -> Dictionary:
	if is_arena:
		var ang := TAU * float(slot) / float(maxi(1, total))
		var p := Vector2(cos(ang), sin(ang)) * (arena_radius * 0.65)
		var inward := (-p).normalized()
		return {"pos": p, "yaw": atan2(-inward.x, -inward.y)}
	var a := waypoints[0]
	var dir := _dir_on_seg(0)
	var side := Vector2(-dir.y, dir.x)
	var row := slot / 2
	var col := -1.0 if slot % 2 == 0 else 1.0
	var p := a - dir * (6.0 + float(row) * 5.2) + side * (col * 3.8)
	return {"pos": p, "yaw": atan2(-dir.x, -dir.y)}


func step(dt: float, focus_pos: Vector2) -> void:
	_t += dt
	# Sicherheits-Schotts zyklisch öffnen/schließen
	for sh in shutters:
		var cyc := fmod(_t + float(sh.phase), float(sh.period)) / float(sh.period)
		var closed := cyc > 0.52
		sh.closed = closed
		var target_y := 0.0 if closed else -2.5
		sh.node.position.y = lerpf(sh.node.position.y, target_y, minf(1.0, dt * 8.0))

	# Kreuzende Transportdrohnen
	for dr in drones:
		var offset := sin(_t * float(dr.speed) * 0.14) * (road_half_w - 2.6)
		var p: Vector2 = dr.center + dr.side * offset
		dr.pos = p
		dr.node.position = Vector3(p.x, 1.35 + sin(_t * 4.5) * 0.18, p.y)

	# Quick-Hack-Würfel rotieren & respawnen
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

	# Dynamischer Stromausfall-Effekt wenn Fokus-Fahrer in Blackout-Zone ist
	if sun_light and env_node and env_node.environment:
		var dim := in_blackout(focus_pos)
		sun_light.light_energy = lerpf(sun_light.light_energy, 0.10 if dim else 1.15, minf(1.0, dt * 5.0))
		env_node.environment.ambient_light_energy = lerpf(env_node.environment.ambient_light_energy, 0.12 if dim else 0.95, minf(1.0, dt * 5.0))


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
	var best_wp := 0
	var best_t := 0.0
	var best_dir := Vector2(0, -1)
	for i in waypoints.size():
		var a := waypoints[i]
		var b := waypoints[(i + 1) % waypoints.size()]
		var res := _dist_to_segment(pos, a, b)
		if res.dist < best_d:
			best_d = res.dist
			best_pt = res.pt
			best_wp = i
			best_t = res.t
			best_dir = (b - a).normalized()
	var prog := (seg_cum[best_wp] + seg_lengths[best_wp] * best_t) / maxf(0.01, total_length)
	var wall_gap := maxf(0.0, road_half_w - best_d)
	var to_center := (best_pt - pos)
	var normal := to_center.normalized() if to_center.length_squared() > 0.0001 else Vector2.ZERO
	return {
		"closest": best_pt,
		"dist": best_d,
		"wall_gap": wall_gap,
		"normal": normal,
		"progress": prog,
		"wp": best_wp,
		"dir": best_dir,
	}


static func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> Dictionary:
	var ab := b - a
	var l2 := ab.length_squared()
	var t := clampf((p - a).dot(ab) / maxf(0.0001, l2), 0.0, 1.0)
	var pt := a + ab * t
	return {"pt": pt, "dist": p.distance_to(pt), "t": t}
