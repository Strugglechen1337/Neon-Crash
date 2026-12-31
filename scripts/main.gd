extends Node
## Hauptsteuerung von Neon-Crash: Menüs, 3D-Fahrzeug-Bühne, LAN/Internet-Lobby (UPnP + Auto-Discovery),
## Chat, Streckenwahl, Einstellungen, Ergebnisse und In-Game Auto-Updater.

const CFG := "user://settings.cfg"

@onready var game: Node3D = $Game
var layer: CanvasLayer
var hud: Hud
var controls: Controls
var stage: Node3D
var vehicle_view: VehicleVisual
var stage_cam: Camera3D
var turn := 2.45
var screen: Control
var popup: Control
var loading: CanvasLayer  # Ladebild vom Start bis zum Ende des Vorzeichnens
var pause_note: Control  # "X hat pausiert", wenn das eigene Menü zu ist
var talk_box: Control
var pause_back := Callable()  # gesetzt, solange eine Unterseite des Pause-Menüs offen ist
var updater: ReleaseUpdater
var lobby_list: VBoxContainer
var ready_button: Button
var chat_text: RichTextLabel
var hosts_box: VBoxContainer
var hosts := {}
var status: Label
var invite: VBoxContainer
var flip_vehicle := Callable()
var page_back := Callable()
var leave_button: Button
var at_home := false
var vote_box: VBoxContainer
var pad: MenuPad


func _ready() -> void:
	if not UpdateInstall.target().is_empty():
		var install := UpdateInstall.new()
		add_child(install)
		install.apply(UpdateInstall.target())
		return
	get_tree().auto_accept_quit = true
	# Menüs und Steuerung laufen in der Pause weiter, Rennen und HUD stehen still.
	process_mode = Node.PROCESS_MODE_ALWAYS
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	_load()
	layer = CanvasLayer.new()
	add_child(layer)
	controls = Controls.new()
	controls.theme = Ui.theme()
	hud = Hud.new()
	hud.theme = Ui.theme()
	hud.game = game
	hud.controls = controls
	hud.process_mode = Node.PROCESS_MODE_PAUSABLE
	var speed_fx := SpeedFx.new()
	speed_fx.game = game
	layer.add_child(speed_fx)  # unter der Anzeige, damit die Schrift klar bleibt
	layer.add_child(hud)
	layer.add_child(controls)
	add_child(Preloader.new())
	pad = MenuPad.new()
	pad.main = self
	add_child(pad)
	hud.hide()
	controls.hide()
	game.controls = controls
	game.ended.connect(_ended)
	game.aborted.connect(_aborted)
	game.feed_event.connect(hud.push_feed)
	game.flash.connect(hud.flash)
	game.struck.connect(hud.push_hit)
	controls.pause_pressed.connect(_pause)
	Net.paused.connect(_paused)
	controls.chat_pressed.connect(_talk)
	controls.camera_pressed.connect(game.cycle_camera)
	Net.begin.connect(_begin)
	Net.left.connect(_net_left)
	Net.host_moved.connect(_host_moved)
	Net.votes_changed.connect(_fill_votes)
	Net.lobby_changed.connect(_fill_lobby)
	Net.internet.changed.connect(_fill_invite)
	Net.chatted.connect(_chatted)
	Net.found.connect(_found)
	multiplayer.peer_disconnected.connect(game.peer_left)
	_home()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			var sc: Node = load("res://tools/screenshots.gd").new()
			sc.main = self
			sc.out_dir = a.trim_prefix("--shots=")
			add_child(sc)
			return
	updater = ReleaseUpdater.new()
	add_child(updater)


func in_match() -> bool:
	return game.active


func _load() -> void:
	var c := ConfigFile.new()
	if c.load(CFG) == OK:
		Net.me.name = str(c.get_value("me", "name", "Racer"))
		Net.me.face = clampi(int(c.get_value("me", "face", Net.me.face)), 0, Data.FACES - 1)
		Net.me.vehicle = clampi(int(c.get_value("me", "vehicle", 0)), 0, Data.VEHICLES.size() - 1)
		var m := str(c.get_value("rules", "mode", "circuit"))
		Net.settings.mode = m if m in Data.MODES else "circuit"
		Net.settings.track = clampi(int(c.get_value("rules", "track", -1)), -1, Data.TRACKS.size() - 1)
		Net.settings.bots = clampi(int(c.get_value("rules", "bots", 7)), 0, 7)
		Net.settings.diff = clampi(int(c.get_value("rules", "diff", 1)), 0, 2)
		Net.settings.laps = int(c.get_value("rules", "laps", 3))
		Net.settings.minutes = int(c.get_value("rules", "minutes", 3))
		Net.settings.hacks = bool(c.get_value("rules", "hacks", true))
		Net.settings.obstacles = bool(c.get_value("rules", "obstacles", true))
		Sfx.volume = float(c.get_value("audio", "sfx", 0.8))
		Sfx.music = float(c.get_value("audio", "music", 0.40))
		Sfx.rumble = bool(c.get_value("audio", "rumble", true))
		if c.get_value("gfx", "fullscreen", false) and not OS.has_feature("mobile"):
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func _save() -> void:
	var c := ConfigFile.new()
	c.set_value("me", "name", Net.me.name)
	c.set_value("me", "face", Net.me.face)
	c.set_value("me", "vehicle", Net.me.vehicle)
	if not Net.online or Net.is_host():
		for k in ["mode", "track", "bots", "diff", "laps", "minutes", "hacks", "obstacles"]:
			c.set_value("rules", k, Net.settings.get(k))
	c.set_value("audio", "sfx", Sfx.volume)
	c.set_value("audio", "music", Sfx.music)
	c.set_value("audio", "rumble", Sfx.rumble)
	c.set_value("gfx", "fullscreen", DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN)
	c.save(CFG)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		back()


func back() -> void:
	if updater and is_instance_valid(updater.overlay):
		updater.go_back()
	elif is_instance_valid(talk_box):
		_talk_close()
	elif game.active:
		if is_instance_valid(popup) and pause_back.is_valid():
			pause_back.call()
		else:
			_pause()
	elif page_back.is_valid():
		page_back.call()
	elif Net.online:
		if is_instance_valid(leave_button) and not leave_button.has_focus():
			leave_button.grab_focus()
		else:
			Net.leave()
	elif not at_home:
		_home()


func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode == KEY_F11 and not OS.has_feature("mobile"):
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
		_save()


func _process(dt: float) -> void:
	if is_instance_valid(vehicle_view):
		turn += dt * 0.55
		vehicle_view.rotation.y = turn
		vehicle_view.update_fx(dt, 14.0, 0.0, 0, 0.0, 0, 0.0, 0.0, false)
	if is_instance_valid(stage_cam):
		var t := Time.get_ticks_msec() * 0.0003
		stage_cam.look_at_from_position(Vector3(1.2 + sin(t) * 0.35, 2.65, 6.6), Vector3(-0.7, 0.35, 0.0))
	_drop_hosts()
	if is_instance_valid(loading) and game.active and game.warming <= 0.0:
		_drop_loading()
	if is_instance_valid(vote_box) and Net.vote_left >= 0.0:
		vote_box.get_child(0).text = "Nächstes Rennen in %d s  ·  Welche Strecke?" % ceili(Net.vote_left)


# --- 3D Cyberpunk Garage / Showroom Stage ------------------------------------

func _stage() -> void:
	if is_instance_valid(stage):
		_show_vehicle()
		return
	stage = Node3D.new()
	add_child(stage)

	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	if ResourceLoader.exists("res://assets/textures/night_sky.hdr"):
		var pm_sky := PanoramaSkyMaterial.new()
		pm_sky.panorama = load("res://assets/textures/night_sky.hdr")
		pm_sky.energy_multiplier = 0.72
		sky.sky_material = pm_sky
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.55
	env.ambient_light_color = Color("1b273b")
	env.ambient_light_energy = 0.58
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.90
	var is_pc := not OS.has_feature("mobile")
	env.ssao_enabled = is_pc
	env.ssr_enabled = is_pc
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_bloom = 0.10
	env.glow_hdr_threshold = 1.15
	env_node.environment = env
	stage.add_child(env_node)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color("b6dcff")
	sun.light_energy = 0.72
	sun.rotation_degrees = Vector3(-35, -24, 0)
	sun.shadow_enabled = is_pc
	stage.add_child(sun)

	var key := SpotLight3D.new()
	key.light_color = Color("e8f6ff")
	key.light_energy = 3.2
	key.spot_range = 14.0
	key.spot_angle = 48.0
	stage.add_child(key)
	key.look_at_from_position(Vector3(2.4, 4.6, 3.0), Vector3(1.0, 0.7, 0.0))

	var rim_c := OmniLight3D.new()
	rim_c.light_color = Ui.CYAN
	rim_c.light_energy = 1.6
	rim_c.omni_range = 10.0
	rim_c.position = Vector3(3.2, 2.2, 2.0)
	stage.add_child(rim_c)

	var rim_m := OmniLight3D.new()
	rim_m.light_color = Ui.MAGENTA
	rim_m.light_energy = 1.5
	rim_m.omni_range = 10.0
	rim_m.position = Vector3(-1.4, 2.1, -2.4)
	stage.add_child(rim_m)

	# Nasser Regenpfützen-Asphalt-Drehteller + Cyberpunk-Garage
	var floor_m := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(36, 36)
	floor_m.mesh = pm
	floor_m.material_override = TrackBuilder.wet_asphalt_mat(Color(0.46, 0.50, 0.58), 0.88)
	stage.add_child(floor_m)

	var wall := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(18, 7.5, 0.8)
	wall.mesh = wm
	wall.material_override = TrackBuilder.pbr_mat("concrete_wall", Color("262d3a"), Vector3(0.22, 0.22, 0.22), false)
	wall.position = Vector3(1.5, 3.75, -5.2)
	stage.add_child(wall)

	# Leuchtende Neon-Röhrenleiste an der Garagenwand
	var tube := MeshInstance3D.new()
	var tbm := BoxMesh.new()
	tbm.size = Vector3(14.0, 0.12, 0.12)
	tube.mesh = tbm
	tube.material_override = TrackBuilder._mat(Ui.CYAN, 0.1, 0.1, Ui.CYAN, 3.2)
	tube.position = Vector3(1.5, 4.9, -4.72)
	stage.add_child(tube)

	if ResourceLoader.exists("res://assets/textures/billboard_racing.png"):
		var board := MeshInstance3D.new()
		var bm := PlaneMesh.new()
		bm.size = Vector2(5.2, 2.4)
		board.mesh = bm
		board.rotation_degrees = Vector3(90, 0, 0)
		board.position = Vector3(1.9, 2.75, -4.74)
		var bmat := StandardMaterial3D.new()
		var btx: Texture2D = load("res://assets/textures/billboard_racing.png")
		bmat.albedo_texture = btx
		bmat.emission_enabled = true
		bmat.emission_texture = btx
		bmat.emission_energy_multiplier = 1.75
		board.material_override = bmat
		stage.add_child(board)

	for pr_cfg in [["barrier", Vector3(3.6, 0, -2.6), -24.0, false], ["crate", Vector3(-1.3, 0, -2.5), 28.0, false], ["barrel", Vector3(3.1, 0, -1.2), 0.0, false], ["streetlamp", Vector3(4.2, 0, -3.5), 150.0, false], ["vending_machine", Vector3(-1.8, 0, -4.1), 16.0, true]]:
		var pr := TrackBuilder.load_prop(pr_cfg[0], pr_cfg[3])
		pr.position = pr_cfg[1]
		pr.rotation_degrees = Vector3(0, pr_cfg[2], 0)
		stage.add_child(pr)

	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 2.35
	tm.outer_radius = 2.52
	ring.mesh = tm
	ring.material_override = TrackBuilder._mat(Ui.CYAN, 0.15, 0.2, Ui.CYAN, 3.0)
	ring.position = Vector3(1.0, 0.04, 0.0)
	stage.add_child(ring)

	stage_cam = Camera3D.new()
	stage_cam.fov = 44.0
	stage.add_child(stage_cam)
	stage_cam.make_current()
	_show_vehicle()


func _show_vehicle() -> void:
	if is_instance_valid(vehicle_view):
		vehicle_view.queue_free()
	if not is_instance_valid(stage):
		return
	vehicle_view = VehicleVisual.create(Net.me.vehicle, false)
	vehicle_view.position = Vector3(1.0, 0.0, 0.0)
	vehicle_view.rotation.y = turn
	stage.add_child(vehicle_view)


# --- Page Layout -------------------------------------------------------------

## Steht, bevor das Laden das Bild für Sekunden anhält, und verdeckt danach das Vorzeichnen.
func _show_loading() -> void:
	_drop_loading()
	loading = CanvasLayer.new()
	loading.layer = 50
	var back_ := ColorRect.new()
	back_.color = Color(0.02, 0.03, 0.07)
	back_.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	loading.add_child(back_)
	var text := Ui.label("STRECKE WIRD GELADEN …", 32, Ui.CYAN)
	text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	back_.add_child(text)
	add_child(loading)
	get_viewport().gui_release_focus()


func _drop_loading() -> void:
	if is_instance_valid(loading):
		loading.free()
	loading = null


func _page(width := 470, vehicle_card := true) -> VBoxContainer:
	_drop_loading()
	if is_instance_valid(screen):
		screen.queue_free()
	if is_instance_valid(popup):
		popup.queue_free()
	lobby_list = null
	ready_button = null
	chat_text = null
	hosts_box = null
	status = null
	invite = null
	flip_vehicle = Callable()
	page_back = Callable()
	leave_button = null
	vote_box = null
	at_home = false
	Net.stop_search()
	Sfx.start_music()

	screen = Control.new()
	screen.theme = Ui.theme()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(screen)
	var inset := Ui.notch(screen)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	panel.offset_left = 24 + inset.x
	panel.offset_top = 20
	panel.offset_bottom = -20
	screen.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.x = width
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 10)
	scroll.add_child(box)

	_stage()
	if vehicle_card:
		_vehicle_card(inset.y)
	return box


func _vehicle_card(right: float) -> void:
	var p := PanelContainer.new()
	p.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.offset_right = -24 - right
	p.offset_bottom = -20
	screen.add_child(p)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 380
	box.add_theme_constant_override("separation", 6)
	p.add_child(box)
	var row := HBoxContainer.new()
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_l := Ui.label("", 24, Ui.CYAN)
	var klass_l := Ui.label("", 14, Ui.MUTED)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	klass_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(name_l)
	mid.add_child(klass_l)
	var desc_l := Ui.label("", 13, Ui.TEXT)
	desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var stats_box := VBoxContainer.new()
	stats_box.add_theme_constant_override("separation", 4)

	var refresh := func() -> void:
		var v := Data.vehicle(Net.me.vehicle)
		name_l.text = str(v.name).to_upper()
		name_l.add_theme_color_override("font_color", v.accent)
		klass_l.text = "%s  ·  [%s]" % [v.klass, v.tag]
		desc_l.text = str(v.desc)
		for ch in stats_box.get_children():
			ch.queue_free()
		for stat_pair in [["SPEED", "speed", Ui.CYAN], ["HANDLING", "handling", Ui.GREEN], ["WEIGHT", "weight", Ui.MAGENTA], ["BOOST", "boost", Ui.AMBER]]:
			var srow := HBoxContainer.new()
			var sl := Ui.label(stat_pair[0], 12, Ui.MUTED)
			sl.custom_minimum_size.x = 84
			srow.add_child(sl)
			var bar := ProgressBar.new()
			bar.show_percentage = false
			bar.max_value = 1.0
			bar.value = float(v.bars[stat_pair[1]])
			bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bar.custom_minimum_size.y = 10
			bar.add_theme_stylebox_override("fill", Ui.box_style(stat_pair[2], stat_pair[2], 0, 3, 1))
			srow.add_child(bar)
			stats_box.add_child(srow)

	var flip := func(by: int) -> void:
		Net.me.vehicle = posmod(Net.me.vehicle + by, Data.VEHICLES.size())
		refresh.call()
		_show_vehicle()
		_save()
		Net.changed_me()
	flip_vehicle = flip
	row.add_child(Ui.button("◀", flip.bind(-1), 50))
	row.add_child(mid)
	row.add_child(Ui.button("▶", flip.bind(1), 50))
	box.add_child(row)
	box.add_child(desc_l)
	box.add_child(stats_box)
	refresh.call()


func _head(box: Container, text: String, sz := 42) -> void:
	box.add_child(Ui.title(text, sz))
	box.add_child(Ui.neon_bar(Ui.CYAN, 3.0))


func _option(box: Container, title_txt: String, items: Array, idx: int, changed: Callable) -> OptionButton:
	var row := HBoxContainer.new()
	var l := Ui.label(title_txt, 17, Ui.MUTED)
	l.custom_minimum_size.x = 132
	row.add_child(l)
	var o := OptionButton.new()
	for it in items:
		o.add_item(str(it))
	o.select(clampi(idx, 0, max(0, items.size() - 1)))
	o.custom_minimum_size = Vector2(0, 38)
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o.item_selected.connect(changed)
	row.add_child(o)
	box.add_child(row)
	return o


# --- Screens -----------------------------------------------------------------

func _home() -> void:
	var box := _page()
	at_home = true
	var logo := TextureRect.new()
	logo.texture = load("res://assets/ui/logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	logo.custom_minimum_size = Vector2(340, 170)
	box.add_child(logo)
	box.add_child(Ui.neon_bar(Ui.CYAN, 3.0))
	var sub := Ui.label("Cyberpunk LAN-Fun-Racer · 6 Fahrzeuge · %d Quick-Hacks · 3 Modi" % Data.HACK_KEYS.size(), 15, Ui.MUTED)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(sub)
	var b_solo := Ui.button("Solo / Gegen Cyber-Bots", _solo, 0, true)
	box.add_child(b_solo)
	box.add_child(Ui.button("Netzwerkspiel (LAN / Internet)", _network, 0, true))
	box.add_child(Ui.button("Einstellungen & Updates", _options))
	box.add_child(Ui.button("Spiel beenden", _quit))
	box.add_child(Ui.neon_bar(Color(Ui.CYAN, 0.35), 1.0))
	box.add_child(Ui.label("Version %s  ·  Windows, Linux & Android" % ReleaseUpdater.version(), 14, Ui.MUTED))
	var hint := Ui.label("Tastatur: WASD/Pfeile · Shift/Space Drift · E/F Quick-Hack · C Kamera · Tab Rangliste · F11 Vollbild\nController: Stick Lenken · RT Gas · LB (L1) Drift in Lenkrichtung · X/Y/B Hack · R3 Kamera · LB/RB im Menü Fahrzeug", 13, Ui.MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(hint)
	_nickname()
	b_solo.grab_focus.call_deferred()


## Spitzname oben rechts im Hauptmenü, gilt für Anzeige und Mehrspieler
func _nickname() -> void:
	var p := PanelContainer.new()
	p.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.offset_right = -28 - Ui.notch(screen).y
	p.offset_top = 22
	screen.add_child(p)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	p.add_child(row)
	var pick := _face_button(Net.me.face, 56, _faces)
	pick.name = "Fahrerbild"
	pick.tooltip_text = "Fahrerbild wählen"
	row.add_child(pick)
	row.add_child(Ui.label("Spitzname", 17, Ui.MUTED))
	var name_edit := LineEdit.new()
	name_edit.name = "Spitzname"
	name_edit.text = "" if Net.me.name == "Racer" else str(Net.me.name)
	name_edit.placeholder_text = "Hier eintippen"
	name_edit.max_length = 16
	name_edit.custom_minimum_size.x = 220
	name_edit.text_changed.connect(func(t: String) -> void:
		Net.me.name = t.strip_edges() if not t.strip_edges().is_empty() else "Racer"
		_save())
	name_edit.text_submitted.connect(func(_t: String) -> void: name_edit.release_focus())
	row.add_child(name_edit)


func _face_button(face: int, size: int, pressed: Callable) -> Button:
	var b := Button.new()
	b.icon = Data.face(face)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(size, size)
	b.add_theme_constant_override("icon_max_width", size - 8)
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var picked: bool = face == Net.me.face and size > 60
		var edge := Ui.CYAN if state != "normal" else (Ui.AMBER if picked else Color(Ui.CYAN, 0.25))
		b.add_theme_stylebox_override(state, Ui.box_style(Color(0.04, 0.07, 0.12, 0.9), edge, 4, 10, 3 if state != "normal" or picked else 1))
	b.pressed.connect(func() -> void:
		Sfx.ui("click", -8.0)
		pressed.call())
	return b


## Auswahl des eigenen Fahrerbilds
func _faces() -> void:
	var box := _page(470, false)
	page_back = _home
	_head(box, "FAHRERBILD", 38)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	box.add_child(grid)
	var mine: Button
	for i in Data.FACES:
		var b := _face_button(i, 108, func() -> void:
			Net.me.face = i
			_save()
			Net.changed_me()
			_home())
		grid.add_child(b)
		if i == Net.me.face:
			mine = b
	box.add_child(Ui.button("Zurück", _home))
	mine.grab_focus.call_deferred()


## Kleines Fahrerbild für Listen
func _face_icon(face: int, size := 34) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Data.face(face)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.custom_minimum_size = Vector2(size, size)
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return t


func _match_options(box: Container) -> void:
	var modes := Data.MODES.keys()
	var about := Ui.label(Data.MODE_TEXT[Net.settings.mode], 14, Ui.CYAN)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_option(box, "Spielmodus", Data.MODES.values(), maxi(0, modes.find(Net.settings.mode)), func(i: int) -> void:
		Net.settings.mode = modes[i]
		about.text = Data.MODE_TEXT[Net.settings.mode]
		_keep_rules())
	box.add_child(about)
	_option(box, "Strecke", ["Zufall"] + Data.TRACKS.map(func(t: Dictionary) -> String: return t.name), Net.settings.track + 1, func(i: int) -> void:
		Net.settings.track = i - 1
		_keep_rules())
	_option(box, "Runden", Data.LAPS.map(func(l: int) -> String: return "%d Runden" % l), maxi(0, Data.LAPS.find(int(Net.settings.laps))), func(i: int) -> void:
		Net.settings.laps = Data.LAPS[i]
		_keep_rules())
	_option(box, "Arena-Zeit", Data.ARENA_MINUTES.map(func(m: int) -> String: return "%d Min" % m), maxi(0, Data.ARENA_MINUTES.find(int(Net.settings.minutes))), func(i: int) -> void:
		Net.settings.minutes = Data.ARENA_MINUTES[i]
		_keep_rules())
	_option(box, "Cyber-Bots", range(0, 8), int(Net.settings.bots), func(i: int) -> void:
		Net.settings.bots = i
		_keep_rules())
	_option(box, "KI-Stärke", ["Leicht", "Normal", "Hart"], int(Net.settings.diff), func(i: int) -> void:
		Net.settings.diff = i
		_keep_rules())
	_option(box, "Quick-Hacks", ["Aus", "An"], int(bool(Net.settings.hacks)), func(i: int) -> void:
		Net.settings.hacks = i == 1
		_keep_rules())
	_option(box, "Hindernisse", ["Aus", "An"], int(bool(Net.settings.obstacles)), func(i: int) -> void:
		Net.settings.obstacles = i == 1
		_keep_rules())


func _keep_rules() -> void:
	Net.push_settings()
	_save()


func _solo() -> void:
	var box := _page()
	box.add_theme_constant_override("separation", 7)
	_head(box, "SOLO / CYBER-BOTS")
	_match_options(box)
	var b := Ui.button("Rennen starten", Net.start_match, 0, true)
	box.add_child(b)
	box.add_child(Ui.button("Zurück", _home))
	page_back = _home
	b.grab_focus.call_deferred()


func _network() -> void:
	var box := _page()
	_head(box, "NETZWERKSPIEL")
	var sub := Ui.label("Windows, Linux und Android spielen gemeinsam – im WLAN (Zero-Config) oder per Einladungscode übers Internet.", 14, Ui.MUTED)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(sub)
	var row0 := HBoxContainer.new()
	var nl := Ui.label("Dein Name", 17, Ui.MUTED)
	nl.custom_minimum_size.x = 110
	row0.add_child(nl)
	var name_edit := LineEdit.new()
	name_edit.text = Net.me.name
	name_edit.max_length = 16
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit.text_changed.connect(func(t: String) -> void:
		Net.me.name = t if not t.strip_edges().is_empty() else "Racer"
		_save())
	row0.add_child(name_edit)
	box.add_child(row0)

	var b_host := Ui.button("Lobby eröffnen", func() -> void:
		var err := Net.host()
		if err.is_empty():
			_lobby()
		else:
			status.text = err, 0, true)
	box.add_child(b_host)

	box.add_child(Ui.label("Gefundene Spiele im LAN", 17, Ui.CYAN))
	hosts = {}
	hosts_box = VBoxContainer.new()
	hosts_box.custom_minimum_size.y = 54
	hosts_box.add_child(Ui.label("Suche im WLAN läuft ...", 15, Ui.MUTED))
	box.add_child(hosts_box)

	var row := HBoxContainer.new()
	var ip := LineEdit.new()
	ip.placeholder_text = "Einladungscode oder IP-Adresse"
	ip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ip.text_submitted.connect(func(t: String) -> void: _join(t))
	row.add_child(ip)
	row.add_child(Ui.button("Beitreten", func() -> void: _join(ip.text), 116, true))
	box.add_child(row)

	status = Ui.label("", 15, Ui.MAGENTA)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(status)
	box.add_child(Ui.button("Zurück", _home))
	page_back = _home
	Net.start_search()
	b_host.grab_focus.call_deferred()


func _join(addr: String, others := []) -> void:
	var err := Net.join(addr, others)
	if err.is_empty():
		_lobby()
	elif is_instance_valid(status):
		status.text = err


func _found(h: Dictionary) -> void:
	if not is_instance_valid(hosts_box):
		return
	var key: Variant = h.id if h.id else h.ip
	var m_lbl: String = Data.MODES.get(str(h.get("mode", "circuit")), "City-Circuit")
	var text := "%s  ·  %s  ·  %d/%d" % [h.name, m_lbl, h.n, Net.MAX_PLAYERS]
	if bool(h.get("live", false)):
		text += "  (läuft)"
	if hosts.has(key):
		var known: Dictionary = hosts[key]
		known.seen = Time.get_ticks_msec()
		if not h.ip in known.ips:
			known.ips.append(h.ip)
		known.btn.text = text
		return
	if hosts.is_empty():
		for ch in hosts_box.get_children():
			ch.queue_free()
	var ips := [h.ip]
	var btn := Ui.button(text, func() -> void: _join(ips[0], ips), 0, true)
	hosts_box.add_child(btn)
	hosts[key] = {"btn": btn, "ips": ips, "seen": Time.get_ticks_msec()}


func _drop_hosts() -> void:
	if not is_instance_valid(hosts_box) or hosts.is_empty():
		return
	var now := Time.get_ticks_msec()
	for k in hosts.keys():
		if now - int(hosts[k].seen) > 4500:
			hosts[k].btn.queue_free()
			hosts.erase(k)
	if hosts.is_empty():
		hosts_box.add_child(Ui.label("Suche im WLAN läuft ...", 15, Ui.MUTED))


func _lobby() -> void:
	var box := _page(520)
	_head(box, "NEON-LOBBY", 38)
	var addrs := Net.addresses()
	if Net.is_host() and not addrs.is_empty():
		box.add_child(Ui.label("LAN-Adresse:  %s:%d" % [addrs[0], Net.PORT], 15, Ui.CYAN))

	# Internet / UPnP Bereich (nur Host)
	if Net.is_host():
		invite = VBoxContainer.new()
		invite.add_theme_constant_override("separation", 6)
		box.add_child(invite)
		_fill_invite()

	box.add_child(Ui.label("Fahrer in der Lobby", 17, Ui.CYAN))
	lobby_list = VBoxContainer.new()
	lobby_list.add_theme_constant_override("separation", 5)
	box.add_child(lobby_list)

	vote_box = VBoxContainer.new()
	vote_box.add_theme_constant_override("separation", 6)
	box.add_child(vote_box)

	if Net.is_host():
		box.add_child(Ui.neon_bar(Color(Ui.CYAN, 0.35), 1.0))
		_match_options(box)
		var start_b := Ui.button("Rennen starten", Net.start_match, 0, true)
		box.add_child(start_b)
		start_b.grab_focus.call_deferred()
	else:
		ready_button = Ui.button("Bereit melden", func() -> void:
			Net.me.ready = not Net.me.ready
			Net.changed_me(), 0, true)
		box.add_child(ready_button)
		ready_button.grab_focus.call_deferred()

	# Lobby-Chat
	chat_text = RichTextLabel.new()
	chat_text.custom_minimum_size = Vector2(0, 95)
	chat_text.scroll_following = true
	box.add_child(chat_text)
	for entry in Net.chat_log:
		_append_chat(entry.who, entry.text, entry.id)

	var crow := HBoxContainer.new()
	var cedit := LineEdit.new()
	cedit.placeholder_text = "Nachricht schreiben ..."
	cedit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var send := func() -> void:
		Net.chat(cedit.text)
		cedit.text = ""
	cedit.text_submitted.connect(func(_t: String) -> void: send.call())
	crow.add_child(cedit)
	crow.add_child(Ui.button("Senden", send, 96))
	box.add_child(crow)

	leave_button = Ui.button("Lobby verlassen", func() -> void: Net.leave())
	box.add_child(leave_button)
	_fill_lobby()
	_fill_votes()


func _fill_invite() -> void:
	if not is_instance_valid(invite):
		return
	for ch in invite.get_children():
		ch.queue_free()
	match Net.internet.state:
		Online.OFF:
			invite.add_child(Ui.button("Internet öffnen (UPnP Einladungscode)", Net.internet.open))
		Online.ASKING:
			invite.add_child(Ui.label("Frage Router per UPnP nach Portfreigabe ...", 15, Ui.AMBER))
		Online.OPEN, Online.BY_HAND:
			var row := HBoxContainer.new()
			var code_l := Ui.label("CODE:  " + Net.internet.code, 18, Ui.GREEN)
			code_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(code_l)
			row.add_child(Ui.button("Kopieren", func() -> void:
				DisplayServer.clipboard_set(Net.internet.code)
				Net.note("Einladungscode kopiert."), 110, true))
			invite.add_child(row)
			if not Net.internet.note.is_empty():
				var n := Ui.label(Net.internet.note, 13, Ui.AMBER)
				n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				invite.add_child(n)
		Online.FAILED:
			var n := Ui.label(Net.internet.note, 14, Ui.MAGENTA)
			n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			invite.add_child(n)
			invite.add_child(Ui.button("Internet erneut versuchen", Net.internet.open))


func _fill_lobby() -> void:
	if not is_instance_valid(lobby_list):
		return
	for ch in lobby_list.get_children():
		ch.queue_free()
	if Net.players.is_empty():
		lobby_list.add_child(Ui.label("Verbinde mit Gastgeber ...", 15, Ui.MUTED))
		return
	for id in Net.players:
		var p: Dictionary = Net.players[id]
		var v := Data.vehicle(int(p.vehicle))
		var row := HBoxContainer.new()
		var badge := "HOST" if id == 1 else ("BEREIT" if p.ready else "WARTET")
		var ping_s := (" · %dms" % int(Net.pings[id])) if Net.pings.has(id) else ""
		row.add_child(_face_icon(int(p.get("face", 0))))
		var lbl := Ui.label("%s  ·  %s  ·  [%s]%s" % [p.name, v.name, badge, ping_s], 16, Ui.GREEN if p.ready or id == 1 else Ui.TEXT)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)
		if Net.is_host() and id != 1:
			row.add_child(Ui.button("Kick", Net.kick.bind(id), 72))
		lobby_list.add_child(row)
	if is_instance_valid(ready_button):
		ready_button.text = "Nicht bereit" if Net.me.ready else "Bereit melden"


func _fill_votes() -> void:
	if not is_instance_valid(vote_box):
		return
	for ch in vote_box.get_children():
		ch.queue_free()
	if Net.vote_left < 0.0 or Net.vote_tracks.is_empty():
		return
	vote_box.add_child(Ui.label("Nächstes Rennen in %d s  ·  Welche Strecke?" % ceili(Net.vote_left), 16, Ui.AMBER))
	var row := HBoxContainer.new()
	for idx: int in Net.vote_tracks:
		var t := Data.track(idx)
		var cnt := Net.votes_for(idx)
		var b := Ui.button("%s (%d)" % [t.name, cnt], Net.vote_for_track.bind(idx))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	vote_box.add_child(row)


func _chatted(who: String, text: String, id: int) -> void:
	_append_chat(who, text, id)
	if game.active:
		hud.push_feed(("%s: %s" % [who, text]) if not who.is_empty() else text, Ui.CYAN)


func _append_chat(who: String, text: String, id: int) -> void:
	if not is_instance_valid(chat_text):
		return
	if id == 0:
		chat_text.append_text("[color=#ffb833]%s[/color]\n" % text)
	else:
		chat_text.append_text("[color=#00f0ff]%s:[/color] %s\n" % [who, text])


func _options() -> void:
	var box := _page()
	_head(box, "EINSTELLUNGEN")
	_settings_controls(box)

	box.add_child(Ui.neon_bar(Ui.MAGENTA, 2.0))
	box.add_child(Ui.label("AUTO-UPDATER (GitHub Releases)", 16, Ui.CYAN))
	box.add_child(Ui.label("Aktuelle Version: %s" % ReleaseUpdater.version(), 15, Ui.MUTED))
	box.add_child(Ui.button("Jetzt nach Updates suchen", func() -> void:
		if updater:
			updater.check(true), 0, true))

	var b_back := Ui.button("Zurück", _home)
	box.add_child(b_back)
	page_back = _home
	b_back.grab_focus.call_deferred()


func _settings_controls(box: Container) -> void:
	box.add_child(Ui.label("Sound-Lautstärke", 16, Ui.MUTED))
	var s_sfx := HSlider.new()
	s_sfx.min_value = 0.0
	s_sfx.max_value = 1.0
	s_sfx.step = 0.05
	s_sfx.value = Sfx.volume
	s_sfx.value_changed.connect(func(v: float) -> void:
		Sfx.volume = v
		_save())
	box.add_child(s_sfx)

	box.add_child(Ui.label("Synthwave-Musik", 16, Ui.MUTED))
	var s_mus := HSlider.new()
	s_mus.min_value = 0.0
	s_mus.max_value = 1.0
	s_mus.step = 0.05
	s_mus.value = Sfx.music
	s_mus.value_changed.connect(func(v: float) -> void:
		Sfx.music = v
		Sfx.start_music()
		_save())
	box.add_child(s_mus)
	_option(box, "Vibration", ["Aus", "An"], int(Sfx.rumble), func(i: int) -> void:
		Sfx.rumble = i == 1
		if Sfx.rumble and OS.has_feature("mobile"):
			Input.vibrate_handheld(60)
		_save())
	# Namensnennung für CC BY; vollständige Liste in QUELLEN.md
	var credits := Ui.label("Musik: Kevin MacLeod (incompetech.com), CC BY 4.0\nFahrzeuge: Daniel Zhabotinsky (sketchfab.com), CC BY 4.0", 12, Ui.MUTED)
	credits.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(credits)

	if not OS.has_feature("mobile"):
		var fs := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		_option(box, "Anzeige", ["Fenster", "Vollbild"], 1 if fs else 0, func(i: int) -> void:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if i == 1 else DisplayServer.WINDOW_MODE_WINDOWED)
			_save())


func _begin(cfg: Dictionary) -> void:
	if DisplayServer.get_name() != "headless":
		_show_loading()
		# Erst zeichnen lassen, sonst sieht man während des Ladens nur das stehende Menü
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		if not is_instance_valid(loading):
			return  # inzwischen abgebrochen
	if is_instance_valid(screen):
		screen.queue_free()
	if is_instance_valid(popup):
		popup.queue_free()
	if is_instance_valid(stage):
		stage.queue_free()
	stage = null
	vehicle_view = null
	stage_cam = null
	Net.stop_search()
	hud.reset()
	hud.show()
	controls.show()
	controls._sync_touch_vis()
	game.start(cfg)


func _ended(results: Array[Dictionary], match_mode: String) -> void:
	hud.hide()
	controls.hide()
	if is_instance_valid(talk_box):
		_talk_close()
	var mine: Dictionary = {}
	var my_rid: int = game.local_racer.rid if is_instance_valid(game.local_racer) else -1
	for row in results:
		if int(row.get("rid", -2)) == my_rid:
			mine = row
	var place := int(mine.get("rank", 99))
	var box := _page(600, false)
	_head(box, "SIEG!" if place == 1 else ("PODIUM!" if place <= 3 else "RENNERGEBNIS"), 42)
	box.add_child(Ui.label(Data.MODES.get(match_mode, match_mode), 16, Ui.MAGENTA))
	var metric := func(row: Dictionary) -> String:
		if match_mode == "arena":
			return "%d Pkt" % int(row.score)
		return "AUSGELOGGT" if bool(row.eliminated) else "%.2f s" % float(row.time)
	# Die ersten drei aufs Podest: Zweiter, Sieger, Dritter
	var podium := HBoxContainer.new()
	podium.add_theme_constant_override("separation", 8)
	podium.alignment = BoxContainer.ALIGNMENT_CENTER
	for i: int in [1, 0, 2]:
		if i >= results.size():
			continue
		podium.add_child(_podium_step(results[i], metric.call(results[i]), int(results[i].get("rid", -2)) == my_rid))
	box.add_child(podium)
	var rest := GridContainer.new()
	rest.columns = 2
	rest.add_theme_constant_override("h_separation", 18)
	for k in range(3, results.size()):
		var row: Dictionary = results[k]
		var line := HBoxContainer.new()
		line.custom_minimum_size.x = 280
		line.add_theme_constant_override("separation", 8)
		line.add_child(_face_icon(int(row.get("face", 0)), 26))
		line.add_child(Ui.label("#%d %s · %s" % [int(row.rank), row.name, metric.call(row)], 14, Ui.CYAN if int(row.get("rid", -2)) == my_rid else Ui.TEXT))
		rest.add_child(line)
	box.add_child(rest)
	if not mine.is_empty():
		var facts := "Deine Fahrt:  %d km/h Spitze  ·  %d Drift-Boosts  ·  %d Rammstöße" % [int(float(mine.get("top", 0.0)) * 4.6), int(mine.get("drifts", 0)), int(mine.get("rams", 0))]
		box.add_child(Ui.label(facts, 14, Ui.AMBER))
	box.add_child(Ui.neon_bar(Ui.CYAN, 2.0))
	if place <= 3:
		_confetti()
		Sfx.play("win", -4.0)
	if Net.online:
		if Net.is_host():
			Net.begin_voting()
		var b := Ui.button("Zurück in die Lobby", _lobby, 0, true)
		box.add_child(b)
		b.grab_focus.call_deferred()
	else:
		var b := Ui.button("Nochmal fahren", Net.start_match, 0, true)
		box.add_child(b)
		box.add_child(Ui.button("Hauptmenü", _home))
		b.grab_focus.call_deferred()


## Eine Stufe des Podests mit Bild, Name und Zeit.
func _podium_step(row: Dictionary, metric: String, own: bool) -> Control:
	var rnk := int(row.rank)
	var col := Ui.AMBER if rnk == 1 else (Color("b9d4ea") if rnk == 2 else Color("e09355"))
	var step := VBoxContainer.new()
	step.custom_minimum_size.x = 184
	step.size_flags_vertical = Control.SIZE_SHRINK_END
	step.add_theme_constant_override("separation", 2)
	var pic := _face_icon(int(row.get("face", 0)), 96 if rnk == 1 else 70)
	pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	step.add_child(pic)
	for part: Array in [[str(row.name), 18 if rnk == 1 else 16, Ui.CYAN if own else Color.WHITE], [str(row.vehicle), 12, Ui.MUTED], [metric, 14, col]]:
		var l := Ui.label(part[0], part[1], part[2])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.clip_text = true
		step.add_child(l)
	var block := PanelContainer.new()
	block.custom_minimum_size.y = 78 if rnk == 1 else (54 if rnk == 2 else 38)
	block.add_theme_stylebox_override("panel", Ui.box_style(Color(col, 0.2), col, 0, 6, 2))
	var number := Ui.label(str(rnk), 40 if rnk == 1 else 28, col)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	block.add_child(number)
	step.add_child(block)
	# Von unten hereinwachsen, der Sieger zuletzt
	step.modulate.a = 0.0
	var t := step.create_tween()
	t.tween_interval({3: 0.1, 2: 0.35, 1: 0.65}[rnk])
	t.tween_property(step, "modulate:a", 1.0, 0.3)
	return step


func _confetti() -> void:
	var p := CPUParticles2D.new()
	p.amount = 140
	p.lifetime = 3.2
	p.one_shot = true
	p.explosiveness = 0.35
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	var w := get_viewport().get_visible_rect().size.x
	p.position = Vector2(w * 0.5, -20.0)
	p.emission_rect_extents = Vector2(w * 0.5, 8.0)
	p.direction = Vector2.DOWN
	p.spread = 25.0
	p.initial_velocity_min = 90.0
	p.initial_velocity_max = 260.0
	p.gravity = Vector2(0, 150)
	p.angular_velocity_min = -320.0
	p.angular_velocity_max = 320.0
	p.scale_amount_min = 5.0
	p.scale_amount_max = 10.0
	var colors := Gradient.new()
	colors.offsets = PackedFloat32Array([0.0, 0.33, 0.66, 1.0])
	colors.colors = PackedColorArray([Ui.CYAN, Ui.MAGENTA, Ui.AMBER, Ui.GREEN])
	p.color_initial_ramp = colors
	screen.add_child(p)
	p.emitting = true


func _aborted() -> void:
	hud.hide()
	controls.hide()
	if Net.online:
		_lobby()
	else:
		_home()


func _pause() -> void:
	if is_instance_valid(popup):
		_resume()
		return
	if not game.active:
		return
	popup = Control.new()
	popup.theme = Ui.theme()
	popup.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(popup)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.06, 0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	popup.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	popup.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(380, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	_pause_menu(box)
	Net.set_pause(true)


func _resume() -> void:
	if is_instance_valid(popup):
		popup.queue_free()
	popup = null
	Net.set_pause(false)
	_paused(Net.pause_name)


## Hält jemand anderes das Rennen an, steht das groß auf dem Bildschirm.
func _paused(who: String) -> void:
	var others: bool = not who.is_empty() and game.active and not is_instance_valid(popup)
	if is_instance_valid(pause_note):
		pause_note.queue_free()
		pause_note = null
	if not others:
		return
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.06, 0.66)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var text := Ui.title("PAUSE\n%s hat angehalten" % who, 34)
	text.theme = Ui.theme()
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(text)
	pause_note = shade
	layer.add_child(pause_note)


func _pause_menu(box: VBoxContainer, from_settings := false) -> void:
	_clear(box)
	pause_back = Callable()
	box.add_child(Ui.title("PAUSE", 36))
	var b_cont := Ui.button("Weiterfahren", func() -> void: _resume(), 0, true)
	box.add_child(b_cont)
	var b_set := Ui.button("Einstellungen", _pause_settings.bind(box))
	box.add_child(b_set)
	box.add_child(Ui.button("Rennen beenden", func() -> void:
		_resume()
		game.leave_match()))
	(b_set if from_settings else b_cont).grab_focus.call_deferred()


func _pause_settings(box: VBoxContainer) -> void:
	_clear(box)
	pause_back = _pause_menu.bind(box, true)
	box.add_child(Ui.title("EINSTELLUNGEN", 30))
	_settings_controls(box)
	var b_back := Ui.button("Zurück", pause_back, 0, true)
	box.add_child(b_back)
	b_back.grab_focus.call_deferred()


func _clear(box: Container) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


func _talk() -> void:
	if not Net.online or is_instance_valid(talk_box):
		return
	talk_box = PanelContainer.new()
	talk_box.theme = Ui.theme()
	talk_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	talk_box.offset_left = -220
	talk_box.offset_right = 220
	talk_box.offset_top = -90
	talk_box.offset_bottom = -24
	layer.add_child(talk_box)
	var e := LineEdit.new()
	e.placeholder_text = "Chat-Nachricht (Enter zum Senden, Esc Abbrechen)"
	e.text_submitted.connect(func(t: String) -> void:
		Net.chat(t)
		_talk_close())
	talk_box.add_child(e)
	e.grab_focus()


func _talk_close() -> void:
	if is_instance_valid(talk_box):
		talk_box.queue_free()
	talk_box = null


func _net_left(reason: String) -> void:
	if game.active:
		game.cleanup()
		hud.hide()
		controls.hide()
	_network()
	if is_instance_valid(status) and not reason.is_empty():
		status.text = reason


func _host_moved(ready_now: bool) -> void:
	if not ready_now and game.active:
		game.cleanup()
		hud.hide()
		controls.hide()
	if ready_now:
		_lobby()


func _quit() -> void:
	_save()
	if game.active:
		game.leave_match()
	if Net.online:
		await get_tree().create_timer(0.15).timeout
		Net.leave()
	get_tree().quit()
