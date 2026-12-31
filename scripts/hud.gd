class_name Hud
extends Control
## Cyberpunk-Renn-HUD: Platzierung, Runde/Elimination/Punkte, Tacho, Plasma-Drift-Balken,
## Overclock-Leiste, Quick-Hack-Slot, Live-Minimap, Event-Feed & Scoreboard.

var game: Node3D
var controls: Controls
var feed: Array[Dictionary] = []
var hits: Array[Dictionary] = []   # Treffer-Karten rechts: {a, v, reason, age}
var banner: Dictionary = {}        # großer Hinweis, wenn man selbst beteiligt ist
var _row_y := {}                   # rid -> Höhe in der Rangliste, gleitet beim Überholen
var _clean_t := 0.0
var _clean_seen := 0

const HIT_LIFE := 4.0
const BANNER_LIFE := 1.9
const ROW := 44.0
const CLEAN_LIFE := 1.4
const REASONS := {"RAKETE": "rocket", "LASER": "laser", "MINE": "mine", "EMP": "emp", "ÖL": "oil", "SPIKES": "spikes"}


var _icons := {}
var _slot_step := -1


var _flash := Color(0, 0, 0, 0)


## Kurzer Farbblitz an den Bildrändern.
func flash(col: Color) -> void:
	_flash = Color(col, 1.0)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func push_feed(text: String, col: Color) -> void:
	feed.append({"text": text, "col": col, "life": 4.2})
	if feed.size() > 5:
		feed.pop_front()


func push_hit(attacker: Racer, victim: Racer, reason: String) -> void:
	var a := {"name": attacker.racer_name, "face": attacker.face}
	var v := {"name": victim.racer_name, "face": victim.face}
	hits.push_front({"a": a, "v": v, "reason": reason, "age": 0.0, "mine": attacker == game.local_racer, "me": victim == game.local_racer})
	if hits.size() > 4:
		hits.pop_back()
	if attacker != game.local_racer and victim != game.local_racer:
		return
	# Ein Rempler verdrängt keinen frischen Waffentreffer.
	if reason == "RAM" and not banner.is_empty() and banner.reason != "RAM" and float(banner.age) < 1.0:
		return
	var by_me: bool = attacker == game.local_racer
	var title := ("ZERLEGT!" if by_me else "SCHROTT!") if reason == "WRACK" else (("GERAMMT" if reason == "RAM" else "TREFFER!") if by_me else ("RAMMSTOSS" if reason == "RAM" else "GETROFFEN"))
	var other := v if by_me else a
	var how := "" if reason in ["RAM", "WRACK"] else "  ·  " + reason
	banner = {"title": title, "sub": ("%s erwischt" if by_me else "von %s") % other.name + how, "face": other.face, "col": Ui.CYAN if by_me else Ui.MAGENTA, "reason": reason, "age": 0.0}


func _process(dt: float) -> void:
	if not visible:
		return
	if game == null or not game.active:
		feed.clear()
		hits.clear()
		banner.clear()
		_row_y.clear()
		_clean_t = 0.0
		_clean_seen = 0
		return
	_clean_t = maxf(0.0, _clean_t - dt)
	if is_instance_valid(game.local_racer) and game.local_racer.clean_drifts > _clean_seen:
		_clean_seen = game.local_racer.clean_drifts
		_clean_t = CLEAN_LIFE
	for i in range(hits.size() - 1, -1, -1):
		hits[i].age += dt
		if hits[i].age > HIT_LIFE:
			hits.remove_at(i)
	if not banner.is_empty():
		banner.age += dt
		if banner.age > BANNER_LIFE:
			banner.clear()
	_slide_rows(dt)
	for i in range(feed.size() - 1, -1, -1):
		feed[i].life -= dt
		if feed[i].life <= 0.0:
			feed.remove_at(i)
	queue_redraw()


func _draw() -> void:
	if game == null or not game.active or not is_instance_valid(game.local_racer):
		return
	var r: Racer = game.local_racer
	var f := Ui.font()
	var sz := size

	# Glitch-Interferenz bei invertierter Lenkung
	if r.glitch_t > 0.0:
		draw_rect(Rect2(Vector2.ZERO, sz), Color(1.0, 0.16, 0.52, 0.12))
		for i in 5:
			var gy := fmod(Time.get_ticks_msec() * 0.4 + float(i) * 140.0, sz.y)
			draw_rect(Rect2(0, gy, sz.x, 4.0), Color(0.0, 0.94, 1.0, 0.35))

	# Top-Left: Platzierung + Modus-Info
	var tl_rect := Rect2(22, 18, 280, 96)
	_panel(tl_rect, Ui.CYAN)
	draw_string(f, Vector2(38, 62), "#%d / %d" % [r.race_rank, game.racers.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Ui.CYAN)
	var mode_line := ""
	match game.mode:
		"circuit":
			mode_line = "RUNDE %d / %d  ·  %.1f s" % [mini(r.lap, game.target_laps), game.target_laps, game.elapsed]
		"blackout":
			mode_line = "BLACKOUT IN %d s" % ceili(game.elim_timer)
		"arena":
			var left := maxf(0.0, game.time_limit - game.elapsed)
			mode_line = "%d PKT  ·  %d:%02d" % [r.arena_score, int(left) / 60, int(left) % 60]
	draw_string(f, Vector2(38, 96), mode_line, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Ui.AMBER if game.mode == "blackout" and game.elim_timer < 5.0 else Ui.TEXT)

	# Top-Right: Minimap + Ping
	_draw_minimap(Rect2(sz.x - 196, 18, 174, 152))
	if Net.online and not Net.is_host():
		draw_string(f, Vector2(sz.x - 196, 190), "PING %d ms" % Net.ping_ms, HORIZONTAL_ALIGNMENT_RIGHT, 174, 14, Ui.MUTED)

	# Bottom-Left: Quick-Hack-Slot + Schild
	var bl := Rect2(22, sz.y - 122, 246, 98)
	var hack_col := Ui.MUTED
	var hack_title := "KEIN QUICK-HACK"
	var hack_sub := "Würfel auf der Strecke sammeln"
	if not r.held_hack.is_empty():
		var hd: Dictionary = Data.HACKS[r.held_hack]
		hack_col = hd.color
		hack_title = str(hd.name)
		hack_sub = "[E / F / X] Auslösen"
		if r.roll_t > 0.0:
			hack_col = Ui.AMBER
			hack_title = "..."
			hack_sub = "Glücksrad läuft"
	_panel(bl, hack_col)
	draw_string(f, Vector2(38, sz.y - 84), hack_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, hack_col)
	draw_string(f, Vector2(38, sz.y - 54), hack_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Ui.TEXT)
	var health := clampf(r.hp / r.hp_max, 0.0, 1.0)
	var h_col := Ui.GREEN if health > 0.55 else (Ui.AMBER if health > 0.3 else Ui.MAGENTA)
	var h_text := "WRACK – Reparatur %d" % ceili(r.wreck_t) if r.wreck_t > 0.0 else ("ZUSTAND  ◆ SCHILD" if r.shield_hp > 0 else "ZUSTAND")
	draw_string(f, Vector2(38, sz.y - 34), h_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, h_col)
	draw_rect(Rect2(38, sz.y - 29, 214, 8), Color("0a1220"))
	draw_rect(Rect2(38, sz.y - 29, 214 * health, 8), h_col)
	_draw_slot(sz, r)
	_draw_flash(sz)

	# Bottom-Right: Tacho + Plasma-Drift + Overclock
	var br := Rect2(sz.x - 284, sz.y - 134, 262, 110)
	var d_col := Ui.CYAN
	if r.drift_tier > 0:
		d_col = Data.DRIFT_TIERS[clampi(r.drift_tier - 1, 0, Data.DRIFT_TIERS.size() - 1)].color
	_panel(br, d_col)
	var kmh := int(r.speed * 4.6)
	draw_string(f, Vector2(br.position.x + 16, br.position.y + 42), "%d KM/H" % kmh, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color.WHITE)
	# Plasma-Drift Bar
	draw_string(f, Vector2(br.position.x + 16, br.position.y + 62), "LOSLASSEN = BOOST" if r.drift_tier > 0 else "PLASMA-DRIFT", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, d_col)
	if _clean_t > 0.0:
		var c: Color = Data.DRIFT_TIERS[clampi(r.boost_tier - 1, 0, Data.DRIFT_TIERS.size() - 1)].color
		var a := clampf(_clean_t / 0.3, 0.0, 1.0)
		var at := Vector2(br.position.x, br.position.y - 14 - (1.0 - clampf((CLEAN_LIFE - _clean_t) / 0.15, 0.0, 1.0)) * -10.0)
		draw_string_outline(f, at, "SAUBERER DRIFT!  BOOST", HORIZONTAL_ALIGNMENT_RIGHT, br.size.x, 22, 8, Color(0, 0, 0, a * 0.8))
		draw_string(f, at, "SAUBERER DRIFT!  BOOST", HORIZONTAL_ALIGNMENT_RIGHT, br.size.x, 22, Color(c.r, c.g, c.b, a))
	var d_fill := clampf(r.drift_charge / 2.2, 0.0, 1.0)
	draw_rect(Rect2(br.position.x + 16, br.position.y + 68, 228, 10), Color("0a1220"))
	draw_rect(Rect2(br.position.x + 16, br.position.y + 68, 228 * d_fill, 10), d_col)
	for i in range(1, 6):
		draw_rect(Rect2(br.position.x + 16 + 38 * i, br.position.y + 68, 2, 10), Color(0.02, 0.04, 0.07, 0.8))
	# Overclock Bar
	draw_string(f, Vector2(br.position.x + 16, br.position.y + 92), "OVERCLOCK (NEAR MISS)", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Ui.AMBER)
	draw_rect(Rect2(br.position.x + 16, br.position.y + 96, 228, 8), Color("0a1220"))
	draw_rect(Rect2(br.position.x + 16, br.position.y + 96, 228 * clampf(r.overclock, 0.0, 1.0), 8), Ui.AMBER)

	# Meldungen (unten Mitte)
	var fy := sz.y - 30.0
	for i in range(feed.size() - 1, -1, -1):
		var alpha := clampf(float(feed[i].life), 0.0, 1.0)
		var c: Color = feed[i].col
		draw_string_outline(f, Vector2(sz.x * 0.5 - 240, fy), str(feed[i].text), HORIZONTAL_ALIGNMENT_CENTER, 480, 18, 6, Color(0.0, 0.0, 0.0, alpha * 0.8))
		draw_string(f, Vector2(sz.x * 0.5 - 240, fy), str(feed[i].text), HORIZONTAL_ALIGNMENT_CENTER, 480, 18, Color(c.r, c.g, c.b, alpha))
		fy -= 24.0

	_draw_standings(f)
	_draw_hits(f, sz)
	_draw_banner(f, sz)

	# Zentrale Warnhinweise & Countdown
	if game.countdown > 0.0:
		var txt := str(ceili(game.countdown))
		draw_string(f, Vector2(0, sz.y * 0.46), txt, HORIZONTAL_ALIGNMENT_CENTER, sz.x, 86, Ui.CYAN)
	elif r.eliminated:
		draw_string(f, Vector2(0, sz.y * 0.40), "AUSGELOGGT – ZUSCHAUERMODUS", HORIZONTAL_ALIGNMENT_CENTER, sz.x, 34, Ui.MAGENTA)
	elif r.wrong_way:
		draw_string(f, Vector2(0, sz.y * 0.36), "⚠ FALSCHE RICHTUNG!", HORIZONTAL_ALIGNMENT_CENTER, sz.x, 34, Ui.MAGENTA)
	elif r.glitch_t > 0.0:
		draw_string(f, Vector2(0, sz.y * 0.40), "GLITCH! LENKUNG INVERTIERT", HORIZONTAL_ALIGNMENT_CENTER, sz.x, 26, Ui.MAGENTA)
	elif r.slick_t > 0.0:
		draw_string(f, Vector2(0, sz.y * 0.40), "ÖL! KEIN GRIP", HORIZONTAL_ALIGNMENT_CENTER, sz.x, 26, Data.HACKS.oil.color)
	elif r.flat_t > 0.0:
		draw_string(f, Vector2(0, sz.y * 0.40), "REIFEN PLATT!", HORIZONTAL_ALIGNMENT_CENTER, sz.x, 26, Data.HACKS.spikes.color)
	elif r.emp_t > 0.0:
		draw_string(f, Vector2(0, sz.y * 0.40), "EMP-TREFFER! ANTRIEB GESTÖRT", HORIZONTAL_ALIGNMENT_CENTER, sz.x, 26, Ui.CYAN)
	elif game.track.in_blackout(r.pos):
		draw_string(f, Vector2(0, sz.y * 0.37), "STROMAUSFALL-SEKTOR", HORIZONTAL_ALIGNMENT_CENTER, sz.x, 20, Ui.AMBER)

	# Scoreboard bei gedrücktem Tab / Select
	if controls and controls.scoreboard_held:
		_draw_scoreboard()


# Layered glass panels and a short luminous edge keep the HUD legible without
# covering the race with a heavy neon outline.
func _panel(rect: Rect2, accent: Color) -> void:
	draw_rect(rect, Color(0.018, 0.035, 0.065, 0.88))
	draw_rect(Rect2(rect.position, Vector2(rect.size.x, 3)), Color(accent.r, accent.g, accent.b, 0.20))
	draw_rect(Rect2(rect.position, Vector2(4, rect.size.y)), accent)
	draw_line(rect.position + Vector2(4, rect.size.y), rect.end, Color(accent.r, accent.g, accent.b, 0.30), 1.0)


func _draw_minimap(rect: Rect2) -> void:
	_panel(rect, Color("3886a1"))
	var track: TrackBuilder = game.track
	if track == null:
		return
	var center := rect.get_center()
	var scale_f := 1.05
	if not track.is_arena:
		var reach := Vector2.ONE
		for p in track.waypoints:
			reach = reach.max(p.abs())
		scale_f = minf((rect.size.x * 0.5 - 10.0) / reach.x, (rect.size.y * 0.5 - 10.0) / reach.y)
	if track.is_arena:
		draw_arc(center, track.arena_radius * scale_f, 0.0, TAU, 32, Ui.MAGENTA, 2.0)
	else:
		var pts := PackedVector2Array()
		for p in track.spline_pts:
			pts.append(center + p * scale_f)
		if pts.size() >= 2:
			pts.append(pts[0])
			draw_polyline(pts, Color("2e607a"), 5.0)
	for r: Racer in game.racers:
		if r.eliminated:
			continue
		var p: Vector2 = center + r.pos * scale_f
		var col := Ui.CYAN if r == game.local_racer else (Ui.GREEN if not r.is_bot else Ui.MAGENTA)
		draw_circle(p, 4.5 if r == game.local_racer else 3.2, col)


func _draw_scoreboard() -> void:
	var f := Ui.font()
	var w := 560.0
	var h := 70.0 + float(game.racers.size()) * 32.0
	var rect := Rect2((size.x - w) * 0.5, (size.y - h) * 0.5, w, h)
	draw_style_box(Ui.box_style(Color(0.03, 0.06, 0.11, 0.94), Ui.CYAN, 0, 12, 2), rect)
	draw_string(f, Vector2(rect.position.x + 20, rect.position.y + 34), "RANGLISTE · %s" % Data.MODES.get(game.mode, ""), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Ui.CYAN)
	var sorted: Array = game.racers.duplicate()
	sorted.sort_custom(func(a: Racer, b: Racer) -> bool: return a.race_rank < b.race_rank)
	var y := rect.position.y + 72.0
	for r: Racer in sorted:
		var col := Ui.CYAN if r == game.local_racer else (Ui.MUTED if r.eliminated else Ui.TEXT)
		var right_txt := "%d Pkt" % r.arena_score if game.mode == "arena" else ("AUS" if r.eliminated else "Runde %d" % mini(r.lap, game.target_laps))
		draw_texture_rect(Data.face(r.face), Rect2(rect.position.x + 18, y - 20, 28, 28), false)
		draw_string(f, Vector2(rect.position.x + 56, y), "#%d  %s  (%s)" % [r.race_rank, r.racer_name, r.stats.name], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, col)
		draw_string(f, Vector2(rect.position.x + w - 160, y), right_txt, HORIZONTAL_ALIGNMENT_RIGHT, 140, 17, col)
		y += 30.0


func _slide_rows(dt: float) -> void:
	for r: Racer in game.racers:
		var goal := 126.0 + ROW * float(r.race_rank - 1)
		_row_y[r.rid] = lerpf(_row_y.get(r.rid, goal), goal, minf(1.0, dt * 9.0))


## Linke Spalte: wer gerade wo liegt, mit Fahrerbild.
func _draw_standings(f: Font) -> void:
	var last := 0
	for r: Racer in game.racers:
		if not r.eliminated:
			last = maxi(last, r.race_rank)
	for r: Racer in game.racers:
		var y: float = _row_y.get(r.rid, 126.0)
		var mine: bool = r == game.local_racer
		var col := Ui.CYAN if mine else (Ui.GREEN if not r.is_bot else Ui.MAGENTA)
		var dead := r.eliminated or r.wreck_t > 0.0
		draw_rect(Rect2(22, y, 204, ROW - 4), Color(0.02, 0.05, 0.09, 0.9) if mine else Color(0.018, 0.035, 0.065, 0.66))
		if mine:
			draw_rect(Rect2(22, y, 204, ROW - 4), Color(col, 0.16))
			draw_rect(Rect2(22, y, 204, ROW - 4), col, false, 1.5)
		draw_rect(Rect2(22, y, 3, ROW - 4), col)
		var place := Ui.AMBER if r.race_rank == 1 else (Ui.TEXT if not dead else Ui.MUTED)
		draw_string(f, Vector2(29, y + 27), str(r.race_rank), HORIZONTAL_ALIGNMENT_CENTER, 22, 19, place)
		var pic := Rect2(54, y + 2, 36, 36)
		draw_texture_rect(Data.face(r.face), pic, false, Color(0.32, 0.32, 0.36) if dead else Color.WHITE)
		draw_rect(pic, Color(col, 0.85), false, 1.5)
		draw_string(f, Vector2(97, y + 18), r.racer_name, HORIZONTAL_ALIGNMENT_LEFT, 124, 14, Ui.MUTED if dead else (col if mine else Ui.TEXT))
		var note := ""
		var note_col := Ui.MUTED
		if r.eliminated:
			note = "AUSGELOGGT"
			note_col = Ui.MAGENTA
		elif r.wreck_t > 0.0:
			note = "WRACK"
			note_col = Ui.AMBER
		elif r.finished:
			note = "IM ZIEL"
			note_col = Ui.GREEN
		elif game.mode == "arena":
			note = "%d PKT" % r.arena_score
			note_col = Ui.AMBER
		elif game.mode == "blackout" and r.race_rank == last and fmod(float(Time.get_ticks_msec()), 700.0) < 450.0:
			note = "FLIEGT GLEICH RAUS"
			note_col = Ui.MAGENTA
		if note.is_empty():
			var health := clampf(r.hp / r.hp_max, 0.0, 1.0)
			draw_rect(Rect2(97, y + 26, 118, 5), Color("0a1220"))
			draw_rect(Rect2(97, y + 26, 118 * health, 5), Ui.GREEN if health > 0.55 else (Ui.AMBER if health > 0.3 else Ui.MAGENTA))
		else:
			draw_string(f, Vector2(97, y + 34), note, HORIZONTAL_ALIGNMENT_LEFT, 124, 11, note_col)


## Zeichen zwischen den beiden Bildern: Waffe, Rammstoß oder Wrack.
func _hit_icon(reason: String, at: Vector2, col: Color) -> void:
	if REASONS.has(reason):
		draw_texture_rect(_icon(REASONS[reason]), Rect2(at - Vector2(13, 13), Vector2(26, 26)), false)
	elif reason == "WRACK":
		for i in 10:
			var a := TAU * i / 10.0
			draw_line(at + Vector2.from_angle(a) * 3.0, at + Vector2.from_angle(a) * (13.0 if i % 2 == 0 else 8.0), Ui.AMBER, 3.0, true)
	else:
		for k in 2:
			var x := at.x - 9.0 + 10.0 * k
			draw_polyline(PackedVector2Array([Vector2(x, at.y - 9), Vector2(x + 8, at.y), Vector2(x, at.y + 9)]), col, 4.0, true)


func _draw_hits(f: Font, sz: Vector2) -> void:
	var y := 202.0
	for h in hits:
		var age := float(h.age)
		var fade := clampf((HIT_LIFE - age) / 0.5, 0.0, 1.0)
		var slide := pow(1.0 - clampf(age / 0.22, 0.0, 1.0), 3.0) * 120.0
		var col: Color = Ui.CYAN if h.mine else (Ui.MAGENTA if h.me else Color("5c7f9c"))
		var box := Rect2(sz.x - 270 + slide, y, 248, 52)
		draw_rect(box, Color(0.018, 0.035, 0.065, 0.82 * fade))
		draw_rect(Rect2(box.position.x, box.position.y, box.size.x, 2), Color(col, fade))
		for side in 2:
			var who: Dictionary = h.a if side == 0 else h.v
			var pic := Rect2(box.position.x + (6.0 if side == 0 else 206.0), y + 9, 36, 36)
			draw_texture_rect(Data.face(int(who.face)), pic, false, Color(1, 1, 1, fade))
			draw_rect(pic, Color(col, fade), false, 1.5)
		_hit_icon(str(h.reason), Vector2(box.position.x + 124, y + 21), Color(col, fade))
		draw_string(f, Vector2(box.position.x + 46, y + 47), str(h.a.name), HORIZONTAL_ALIGNMENT_LEFT, 76, 11, Color(Ui.TEXT, fade))
		draw_string(f, Vector2(box.position.x + 126, y + 47), str(h.v.name), HORIZONTAL_ALIGNMENT_RIGHT, 76, 11, Color(Ui.TEXT, fade))
		y += 58.0


## Schräges Schild in der oberen Mitte mit dem Gegner im Bild.
func _draw_banner(f: Font, sz: Vector2) -> void:
	if banner.is_empty():
		return
	var age := float(banner.age)
	var fade := clampf((BANNER_LIFE - age) / 0.3, 0.0, 1.0)
	var pop := 1.0 + 0.45 * pow(1.0 - clampf(age / 0.18, 0.0, 1.0), 2.0)
	var col: Color = banner.col
	draw_set_transform(Vector2(sz.x * 0.5, 200.0), 0.0, Vector2(pop, pop))
	var plate := PackedVector2Array([Vector2(-206, -38), Vector2(226, -38), Vector2(206, 38), Vector2(-226, 38)])
	draw_colored_polygon(plate, Color(0.015, 0.025, 0.05, 0.84 * fade))
	draw_line(plate[0], plate[1], Color(col, fade), 3.0, true)
	draw_line(plate[3], plate[2], Color(col, fade * 0.5), 2.0, true)
	for i in 3:
		draw_line(Vector2(178 + 13 * i, -22), Vector2(166 + 13 * i, 22), Color(col, fade * (0.55 - 0.15 * i)), 5.0, true)
	var pic := Rect2(-196, -46, 92, 92)
	draw_rect(pic.grow(3.0), Color(col, fade))
	draw_texture_rect(Data.face(int(banner.face)), pic, false, Color(1, 1, 1, fade))
	# Kurzes Bildstören beim Aufspringen
	var jitter := 7.0 * (1.0 - clampf(age / 0.3, 0.0, 1.0))
	if jitter > 0.0:
		draw_string(f, Vector2(-88 - jitter, 2), str(banner.title), HORIZONTAL_ALIGNMENT_LEFT, -1, 38, Color(1.0, 0.1, 0.5, 0.7 * fade))
		draw_string(f, Vector2(-88 + jitter, 2), str(banner.title), HORIZONTAL_ALIGNMENT_LEFT, -1, 38, Color(0.0, 0.95, 1.0, 0.7 * fade))
	draw_string_outline(f, Vector2(-88, 2), str(banner.title), HORIZONTAL_ALIGNMENT_LEFT, -1, 38, 6, Color(0, 0, 0, fade))
	draw_string(f, Vector2(-88, 2), str(banner.title), HORIZONTAL_ALIGNMENT_LEFT, -1, 38, Color(col.lightened(0.35), fade))
	draw_string(f, Vector2(-86, 27), str(banner.sub), HORIZONTAL_ALIGNMENT_LEFT, 260, 16, Color(Ui.TEXT, fade))
	draw_set_transform(Vector2.ZERO)


## Item-Fenster oben in der Mitte: Beim Einsammeln laufen die Symbole durch und bremsen aus.
func _draw_flash(sz: Vector2) -> void:
	if _flash.a <= 0.0:
		return
	_flash.a = maxf(0.0, _flash.a - get_process_delta_time() * 2.6)
	for i in 6:
		draw_rect(Rect2(Vector2.ZERO, sz).grow(-9.0 - 18.0 * i), Color(_flash, _flash.a * 0.34 * (1.0 - i / 6.0)), false, 18.0)


func _draw_slot(sz: Vector2, r: Racer) -> void:
	if r.held_hack.is_empty():
		_slot_step = -1
		return
	var box := Rect2(sz.x * 0.5 - 52, 44, 104, 104)
	var keys: Array = Data.HACK_KEYS
	var target := keys.find(r.held_hack)
	var rolling := r.roll_t > 0.0
	var col: Color = Ui.AMBER if rolling else Data.HACKS[r.held_hack].color
	_panel(box, col)
	# Position auf der Walze: endet exakt auf dem gezogenen Item
	var left := clampf(r.roll_t / Data.ROLL_TIME, 0.0, 1.0)
	var at := float(target) - 18.0 * left * left
	var first := floori(at)
	var shift := at - float(first)
	var inner := box.grow(-12.0)
	for k in 2:
		var tex := _icon(str(keys[posmod(first + k, keys.size())]))
		var y := inner.position.y + (float(k) - shift) * inner.size.y
		var top := maxf(y, inner.position.y)
		var bottom := minf(y + inner.size.y, inner.end.y)
		if bottom <= top:
			continue
		var scale_y := tex.get_height() / inner.size.y
		draw_texture_rect_region(tex, Rect2(inner.position.x, top, inner.size.x, bottom - top), Rect2(0, (top - y) * scale_y, tex.get_width(), (bottom - top) * scale_y))
	if rolling:
		if first != _slot_step:
			_slot_step = first
			Sfx.play("tick", -12.0)
	elif _slot_step != -1:
		_slot_step = -1
		Sfx.play("win", -6.0)


func _icon(id: String) -> Texture2D:
	if not _icons.has(id):
		_icons[id] = load("res://assets/textures/items/%s.png" % id)
	return _icons[id]
