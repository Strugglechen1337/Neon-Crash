extends Node
## Netzwerk-Lobby wie in Chrome Protocol & Salzgrund:
## Host-autoritativer ENet-Multiplayer, LAN-Suche per UDP-Broadcast/Subnet-Scan,
## UPnP-Einladungscode fürs Internet, Lobby-Chat, Ping, Host-Migration, Streckenwahl & Cyber-Bot-Auffüllung.

signal lobby_changed
signal left(reason: String)
signal found(host: Dictionary)
signal begin(cfg: Dictionary)
signal paused(who: String)  # "" = Rennen läuft
signal chatted(who: String, text: String, id: int)
signal votes_changed
signal host_moved(ready_now: bool)

const PORT := 47840
const FIND_PORT := 47841
const MAX_PLAYERS := 8
const MAGIC := "NEONCRASH5"  # bei jeder Änderung am Netzwerkformat hochzählen
const VOTE_TIME := 20.0

var map_votes := {}
var vote_tracks: Array = []
var vote_left := -1.0
var players := {}  # peer_id -> {name, vehicle, ready, watch, sys}
var me := {"name": "Racer", "face": 8, "vehicle": 0, "ready": false, "watch": false, "sys": "pc"}
var chat_log: Array[Dictionary] = []
var _pausers := {}  # Peer-ID -> Name; führt nur der Gastgeber
var pause_name := ""
var _spoke := {}
var settings := {
	"mode": "circuit",
	"track": -1,
	"bots": 7,
	"diff": 1,
	"laps": 3,
	"minutes": 3,
	"hacks": true,
	"obstacles": true,
}
var _last_track := -1
var online := false
var in_match := false
var last_cfg := {}
var ping_ms := 0
var pings := {}
var _ping_t := 0.0
var _answer: PacketPeerUDP
var _probe: PacketPeerUDP
var _sweep := 0
var _my_id := randi() % 1000000000 + 1
var _others: Array = []
var _join_t := 0.0
var internet: Online
var _key := 0
var _wrong := {}
var _count := 1
var _line_id := 0
var _patient := 1
var _probe_t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	internet = Online.new()
	internet.game_port = PORT
	add_child(internet)
	me.sys = "handy" if OS.has_feature("mobile") else "pc"
	multiplayer.peer_connected.connect(_knock)
	multiplayer.peer_disconnected.connect(_gone)
	multiplayer.connected_to_server.connect(func() -> void:
		_line_id = multiplayer.get_unique_id()
		_hello.rpc_id(1, me.merged({"key": _key}), MAGIC))
	multiplayer.connection_failed.connect(_join_next)
	multiplayer.server_disconnected.connect(_host_lost)


## Echte Pause: allein steht das Spiel sofort, im Netzwerk hält es für alle an.
func set_pause(on: bool) -> void:
	if not online:
		_apply_pause(str(me.name) if on else "")
	elif multiplayer.is_server():
		_host_pause(1, on)
	elif multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		_ask_pause.rpc_id(1, on)


@rpc("any_peer", "call_remote", "reliable")
func _ask_pause(on: bool) -> void:
	if multiplayer.is_server() and players.has(multiplayer.get_remote_sender_id()):
		_host_pause(multiplayer.get_remote_sender_id(), on)


## Der Gastgeber darf jede Pause aufheben, alle anderen nur ihre eigene.
func _host_pause(id: int, on: bool) -> void:
	if on:
		if not in_match:
			return
		_pausers[id] = str((players.get(id, me) as Dictionary).get("name", "Racer"))
	elif id == 1:
		_pausers.clear()
	else:
		_pausers.erase(id)
	_apply_pause.rpc("" if _pausers.is_empty() else str(_pausers.values()[0]))


@rpc("authority", "call_local", "reliable")
func _apply_pause(who: String) -> void:
	pause_name = who
	get_tree().paused = not who.is_empty()
	if get_tree().paused:
		Sfx.stop_engine()
	paused.emit(who)


## Pause ohne Netzverkehr aufheben (Rennende, Abbruch, Verbindung weg).
func reset_pause() -> void:
	_pausers.clear()
	pause_name = ""
	get_tree().paused = false
	paused.emit("")


func is_host() -> bool:
	return not online or multiplayer.is_server()


func my_id() -> int:
	return multiplayer.get_unique_id() if online else 1


func host() -> String:
	var p := ENetMultiplayerPeer.new()
	var err := p.create_server(PORT, MAX_PLAYERS - 1)
	if err != OK:
		return "Port %d ist belegt. Läuft schon ein Spiel?" % PORT
	multiplayer.multiplayer_peer = p
	online = true
	me.ready = false
	chat_log.clear()
	players = {1: _clean(me)}
	_wrong.clear()
	_answer = PacketPeerUDP.new()
	if _answer.bind(FIND_PORT) != OK:
		_answer = null
	lobby_changed.emit()
	return ""


func join(address: String, others := []) -> String:
	_key = 0
	var invite := Online.decode(address)
	if not invite.is_empty():
		address = invite.address
		_key = invite.key
	elif not address.contains(".") and not address.contains(":") and address.strip_edges().length() > 8:
		return "Der Einladungscode stimmt so nicht. Bitte noch einmal prüfen."
	var all := [address] + others.filter(func(a: String) -> bool: return a != address)
	_others = all.slice(1) + all
	_patient = all.size()
	return _connect_to(address)


func _connect_to(address: String) -> String:
	var p := ENetMultiplayerPeer.new()
	var bits := address.strip_edges().split(":")
	var port := PORT
	if bits.size() == 2:
		address = bits[0]
		port = clampi(int(bits[1]), 1, 65535)
	if p.create_client(address.strip_edges(), port) != OK:
		return "Ungültige Adresse."
	multiplayer.multiplayer_peer = p
	online = true
	_join_t = 2.5 if _others.size() >= _patient else 6.0
	me.ready = false
	chat_log.clear()
	players = {}
	stop_search()
	return ""


func _join_next() -> void:
	if not online or players.size() > 0:
		return
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	if _others.is_empty():
		leave("Keine Verbindung zum Gastgeber." if _key == 0 else "Unter diesem Code antwortet niemand. Ist die Lobby noch offen?")
	else:
		_connect_to(_others.pop_front())


func _host_lost() -> void:
	var rest := heirs()
	if rest.size() < 2 or not _line_id in rest:
		leave("Der Gastgeber hat das Spiel beendet.")
		return
	var next: int = rest[0]
	var mine := next == _line_id
	var where := str(players[next].ip)
	var rules := settings.duplicate()
	_drop_line()
	host_moved.emit(false)
	await get_tree().process_frame
	settings = rules
	if mine:
		var err := host()
		if not err.is_empty():
			left.emit(err)
			return
		note("Der Gastgeber ist weg. Du führst die Lobby jetzt weiter.")
	else:
		await get_tree().create_timer(1.2).timeout
		if online:
			return
		if not join(where).is_empty():
			left.emit("Der Gastgeber hat das Spiel beendet.")
			return
		_others = [where, where, where, where]
		note("Der Gastgeber ist weg. Verbinde mit dem neuen Gastgeber ...")
	host_moved.emit(true)


func heirs() -> Array:
	var out := players.keys().filter(func(id: int) -> bool: return id != 1 and not str(players[id].get("ip", "")).is_empty())
	out.sort_custom(func(a: int, b: int) -> bool: return int(players[a].get("nr", 0)) < int(players[b].get("nr", 0)))
	return out


func leave(reason := "") -> void:
	if not online:
		return
	_drop_line()
	left.emit(reason)


func _drop_line() -> void:
	online = false
	in_match = false
	vote_left = -1.0
	reset_pause()
	players = {}
	pings.clear()
	ping_ms = 0
	internet.close()
	if _answer:
		_answer.close()
		_answer = null
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


@rpc("any_peer", "call_remote", "reliable")
func _hello(info: Dictionary, magic: String) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if not _invited(id, int(info.get("key", 0)) if typeof(info.get("key", 0)) == TYPE_INT else -1):
		_deny.rpc_id(id, "Kein Zutritt ohne gültigen Einladungscode.")
		_kick_later(id, 1.0)
		return
	if magic != MAGIC or players.size() >= MAX_PLAYERS:
		_deny.rpc_id(id, "Die Lobby ist voll." if magic == MAGIC else "Andere Spielversion. Bitte auf beiden Geräten aktualisieren.")
		_kick_later(id, 1.0)
		return
	players[id] = _clean(info)
	_count += 1
	players[id].nr = _count
	var line: ENetPacketPeer = multiplayer.multiplayer_peer.get_peer(id)
	var from := line.get_remote_address() if line else ""
	players[id].ip = from.trim_prefix("::ffff:") if Online.private(from) else ""
	_push()
	if in_match and not last_cfg.is_empty():
		_chat.rpc(0, "", "%s schaut dem laufenden Rennen zu." % players[id].name)
		var drop_cfg: Dictionary = last_cfg.duplicate(true)
		drop_cfg["late"] = true
		_begin.rpc_id(id, drop_cfg)
	else:
		_chat.rpc(0, "", "%s ist der Lobby beigetreten." % players[id].name)


func _knock(id: int) -> void:
	if multiplayer.is_server():
		_kick_later(id, 6.0)


func _kick_later(id: int, wait: float) -> void:
	await get_tree().create_timer(wait).timeout
	if online and multiplayer.is_server() and not players.has(id) and id in multiplayer.get_peers():
		multiplayer.multiplayer_peer.disconnect_peer(id)


func _invited(id: int, key: int) -> bool:
	var peer: ENetPacketPeer = multiplayer.multiplayer_peer.get_peer(id)
	var from := peer.get_remote_address() if peer else ""
	if Online.private(from) and Online.pretend == "":
		return true
	if _wrong.get(from, 0) > 12:
		return false
	if internet.state in [Online.OPEN, Online.BY_HAND] and key == internet.key:
		return true
	_wrong[from] = _wrong.get(from, 0) + 1
	return false


@rpc("authority", "call_remote", "reliable")
func _deny(reason: String) -> void:
	leave.call_deferred(reason)


@rpc("any_peer", "call_remote", "reliable")
func _update_me(info: Dictionary) -> void:
	var id := multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and players.has(id):
		players[id] = _clean(info).merged({"ip": players[id].get("ip", ""), "nr": players[id].get("nr", 0)})
		_push()


func kick(id: int) -> void:
	if not online or not multiplayer.is_server() or id == 1 or not players.has(id):
		return
	var who: String = players[id].name
	_deny.rpc_id(id, "Der Gastgeber hat dich aus der Lobby entfernt.")
	players.erase(id)
	pings.erase(id)
	_push()
	_chat.rpc(0, "", "%s wurde entfernt." % who)
	_kick_later(id, 0.4)


func _clean(info: Dictionary) -> Dictionary:
	return {
		"name": str(info.get("name", "Racer")).strip_escapes().strip_edges().substr(0, 16),
		"vehicle": clampi(int(info.get("vehicle", 0)), 0, Data.VEHICLES.size() - 1),
		"face": clampi(int(info.get("face", 0)), 0, Data.FACES - 1),
		"ready": bool(info.get("ready", false)),
		"watch": bool(info.get("watch", false)),
		"sys": "handy" if str(info.get("sys", "pc")) == "handy" else "pc",
	}


func changed_me() -> void:
	if not online:
		return
	if multiplayer.is_server():
		players[1] = _clean(me)
		_push()
	elif multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		_update_me.rpc_id(1, me)


func _push() -> void:
	_lobby.rpc(players, settings)
	lobby_changed.emit()


func push_settings() -> void:
	if online and multiplayer.is_server():
		_push()


@rpc("authority", "call_remote", "reliable")
func _lobby(p: Dictionary, s: Dictionary) -> void:
	players = p
	settings = s
	lobby_changed.emit()


func _gone(id: int) -> void:
	var was: Dictionary = players.get(id, {})
	players.erase(id)
	pings.erase(id)
	_spoke.erase(id)
	if online and multiplayer.is_server() and not was.is_empty():
		_push()
		_chat.rpc(0, "", "%s hat das Spiel verlassen." % was.name)
		if _pausers.has(id):
			_host_pause(id, false)


func chat(text: String) -> void:
	text = text.strip_escapes().strip_edges().substr(0, 120)
	if not online or text.is_empty():
		return
	if multiplayer.is_server():
		_chat.rpc(1, players[1].name, text)
	elif multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		_say.rpc_id(1, text)


@rpc("any_peer", "call_remote", "reliable")
func _say(text: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or not players.has(id):
		return
	var now := Time.get_ticks_msec()
	var times: Array = _spoke.get(id, []).filter(func(t: int) -> bool: return now - t < 5000)
	if times.size() >= 4:
		return
	times.append(now)
	_spoke[id] = times
	text = text.strip_escapes().strip_edges().substr(0, 120)
	if not text.is_empty():
		_chat.rpc(id, players[id].name, text)


@rpc("authority", "call_local", "reliable")
func _chat(id: int, who: String, text: String) -> void:
	chat_log.append({"id": id, "who": who, "text": text})
	if chat_log.size() > 60:
		chat_log.pop_front()
	chatted.emit(who, text, id)


func note(text: String) -> void:
	_chat(0, "", text)


func begin_voting() -> void:
	if not is_host():
		return
	map_votes.clear()
	if str(settings.mode) == "arena":
		vote_tracks = [Data.arena_track()]
	else:
		vote_tracks = Data.race_tracks()
	vote_left = VOTE_TIME if online else -1.0
	_share_votes()


func stop_voting() -> void:
	if is_host() and vote_left >= 0.0:
		vote_left = -1.0
		_share_votes()


func _share_votes() -> void:
	if online:
		_vote_state.rpc(map_votes, vote_tracks, vote_left)
	votes_changed.emit()


func votes_for(track_i: int) -> int:
	return map_votes.values().count(track_i)


func vote_for_track(index: int) -> void:
	if index < 0 or index >= Data.TRACKS.size() or in_match:
		return
	if is_host():
		_accept_vote(my_id(), index)
	else:
		_vote.rpc_id(1, index)


@rpc("any_peer", "call_remote", "reliable")
func _vote(index: int) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if is_host() and players.has(sender) and not in_match and index >= 0 and index < Data.TRACKS.size():
		_accept_vote(sender, index)


func _accept_vote(sender: int, index: int) -> void:
	map_votes[sender] = index
	_share_votes()


@rpc("authority", "call_remote", "reliable")
func _vote_state(votes: Dictionary, choices: Array, left_s: float) -> void:
	map_votes = votes
	vote_tracks = choices
	vote_left = left_s
	votes_changed.emit()


func winning_vote() -> int:
	var counts := {}
	for voter in map_votes:
		if online and not players.has(voter):
			continue
		var choice := int(map_votes[voter])
		counts[choice] = int(counts.get(choice, 0)) + 1
	var best := -1
	var top := 0
	for choice in counts:
		if int(counts[choice]) > top or (int(counts[choice]) == top and int(choice) < best):
			best = int(choice)
			top = int(counts[choice])
	return best


func build_roster() -> Array[Dictionary]:
	var roster: Array[Dictionary] = []
	var names := Data.BOT_NAMES.duplicate()
	names.shuffle()
	var list := players if online else {1: _clean(me)}
	for id in list:
		if not (online and list[id].watch):
			roster.append({
				"rid": roster.size(),
				"peer": id,
				"vehicle": int(list[id].vehicle),
				"name": str(list[id].name),
				"face": int(list[id].get("face", 0)),
			})
	var people := roster.size()
	var bots := clampi(maxi(int(settings.bots), 2 - people), 0, MAX_PLAYERS - people)
	# Jeder Bot hat sein festes Bild; hat es schon jemand gewählt, bekommt er ein freies.
	var taken := roster.map(func(e: Dictionary) -> int: return e.face)
	for i in bots:
		var face := Data.BOT_NAMES.find(names[i % names.size()])
		if face in taken:
			for other in range(Data.FACES - 1, -1, -1):
				if not other in taken:
					face = other
					break
		taken.append(face)
		roster.append({
			"face": face,
			"rid": roster.size(),
			"peer": 0,
			"vehicle": (i + randi()) % Data.VEHICLES.size(),
			"name": names[i % names.size()],
		})
	return roster


func start_match() -> void:
	for id in players:
		players[id].ready = false
	var roster := build_roster()
	var mode := str(settings.mode)
	in_match = true
	vote_left = -1.0
	var where: int = winning_vote()
	if where < 0:
		where = int(settings.track)
	map_votes.clear()
	if mode == "arena":
		where = Data.arena_track()
	else:
		var rtracks := Data.race_tracks()
		if where < 0 or not where in rtracks:
			where = rtracks[(_last_track + 1) % rtracks.size()] if _last_track >= 0 else rtracks[0]
	_last_track = where
	last_cfg = {
		"track": where,
		"mode": mode,
		"diff": clampi(int(settings.diff), 0, 2),
		"laps": clampi(int(settings.get("laps", 3)), 1, 10),
		"minutes": clampi(int(settings.get("minutes", 3)), 1, 10),
		"hacks": bool(settings.get("hacks", true)),
		"obstacles": bool(settings.get("obstacles", true)),
		"seed": randi() % 100000,
		"roster": roster,
	}
	_begin.rpc(last_cfg)


@rpc("authority", "call_local", "reliable")
func _begin(cfg: Dictionary) -> void:
	reset_pause()
	in_match = true
	vote_left = -1.0
	me.ready = false
	begin.emit(cfg)


func start_search() -> void:
	stop_search()
	_probe = PacketPeerUDP.new()
	_probe.set_broadcast_enabled(true)
	_probe.bind(0)
	_probe_t = 0.0


func stop_search() -> void:
	if _probe:
		_probe.close()
	_probe = null


@rpc("any_peer", "call_remote", "unreliable")
func _ping(sent_at: int) -> void:
	if multiplayer.is_server():
		_pong.rpc_id(multiplayer.get_remote_sender_id(), sent_at)


@rpc("authority", "call_remote", "unreliable")
func _pong(sent_at: int) -> void:
	ping_ms = clampi(Time.get_ticks_msec() - sent_at, 0, 999)
	_report_ping.rpc_id(1, ping_ms)


@rpc("any_peer", "call_remote", "unreliable")
func _report_ping(ms: int) -> void:
	if multiplayer.is_server():
		pings[multiplayer.get_remote_sender_id()] = clampi(ms, 0, 999)


func _process(dt: float) -> void:
	if vote_left >= 0.0:
		vote_left = maxf(0.0, vote_left - dt)
		if vote_left <= 0.0 and is_host() and not in_match:
			vote_left = -1.0
			start_match()
			if not in_match:
				_share_votes()
	if online and not multiplayer.is_server() and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		_ping_t -= dt
		if _ping_t <= 0.0:
			_ping_t = 2.0
			_ping.rpc_id(1, Time.get_ticks_msec())
	if online and _join_t > 0.0 and players.is_empty():
		_join_t -= dt
		if _join_t <= 0.0:
			_join_next()
	if _answer:
		while _answer.get_available_packet_count() > 0:
			var msg := _answer.get_packet().get_string_from_utf8()
			if msg == MAGIC + "?" and players.size() < MAX_PLAYERS:
				_answer.set_dest_address(_answer.get_packet_ip(), _answer.get_packet_port())
				_answer.put_packet((MAGIC + "!" + JSON.stringify({"name": me.name, "n": players.size(), "id": _my_id, "mode": settings.mode, "live": in_match})).to_utf8_buffer())
	if _probe:
		_probe_t -= dt
		if _probe_t <= 0.0:
			_probe_t = 1.0
			for a in ["255.255.255.255", "127.0.0.1"] + _subnets():
				_probe.set_dest_address(a, FIND_PORT)
				_probe.put_packet((MAGIC + "?").to_utf8_buffer())
			for a: String in addresses().slice(0, 2):
				for i in 64:
					_probe.set_dest_address(a.substr(0, a.rfind(".") + 1) + str((_sweep + i) % 254 + 1), FIND_PORT)
					_probe.put_packet((MAGIC + "?").to_utf8_buffer())
			_sweep += 64
		while _probe and _probe.get_available_packet_count() > 0:
			var msg := _probe.get_packet().get_string_from_utf8()
			if msg.begins_with(MAGIC + "!"):
				var d: Variant = JSON.parse_string(msg.substr(MAGIC.length() + 1))
				if d is Dictionary:
					var ip := _probe.get_packet_ip()
					if not (ip.ends_with(".255") or ip.ends_with(".0")):
						found.emit({
							"ip": ip,
							"name": str(d.get("name", "?")).substr(0, 16),
							"n": int(d.get("n", 1)),
							"id": int(d.get("id", 0)),
							"mode": str(d.get("mode", "circuit")),
							"live": bool(d.get("live", false)),
						})


static func addresses() -> Array[String]:
	var out: Array[String] = []
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and (a.begins_with("192.168.") or a.begins_with("10.") or (a.begins_with("172.") and int(a.split(".")[1]) in range(16, 32))):
			out.append(a)
	out.sort_custom(func(a: String, b: String) -> bool: return a.begins_with("192.168.") and not b.begins_with("192.168."))
	return out


static func _subnets() -> Array[String]:
	var out: Array[String] = []
	for a in addresses():
		out.append(a.substr(0, a.rfind(".")) + ".255")
	return out
