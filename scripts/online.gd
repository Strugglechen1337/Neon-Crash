class_name Online
extends Node
## Spielen übers Internet ohne Server (wie bei Chrome Protocol & Salzgrund):
## UPnP-Portfreigabe am Router + 15-stelliger Einladungscode mit IP, Port, Kennwort und Prüfsumme.

signal changed

enum { OFF, ASKING, OPEN, BY_HAND, FAILED }

const LETTERS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
const LEASE := 14400
const NO_ADDRESS := "Dein Anschluss hat keine eigene öffentliche IPv4-Adresse. Lass jemand anderen die Lobby eröffnen."

static var pretend := ""
static var ways: Array[String] = []

var state := OFF
var code := ""
var note := ""
var key := 0
var game_port := 47840
var _thread: Thread
var _router: UPNP
var _port := 0
var _ticket := 0


func open() -> void:
	if state == ASKING or state == OPEN:
		return
	_join_thread()
	state = ASKING
	code = ""
	note = ""
	key = randi() % (1 << 20)
	_ticket += 1
	_thread = Thread.new()
	_thread.start(_ask.bind(_ticket, _local_addresses(), game_port))
	changed.emit()


static func _local_addresses() -> Array[String]:
	var out: Array[String] = []
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and (a.begins_with("192.168.") or a.begins_with("10.") or (a.begins_with("172.") and int(a.split(".")[1]) in range(16, 32))):
			out.append(a)
	out.sort_custom(func(a: String, b: String) -> bool: return a.begins_with("192.168.") and not b.begins_with("192.168."))
	return out


func close(wait := false) -> void:
	_ticket += 1
	state = OFF
	code = ""
	note = ""
	_join_thread()
	if _router and _port > 0:
		_thread = Thread.new()
		_thread.start(_unmap.bind(_router, _port))
		if wait:
			_join_thread()
	_router = null
	_port = 0


func _exit_tree() -> void:
	close(true)


func _join_thread() -> void:
	if _thread and _thread.is_started():
		_thread.wait_to_finish()
	_thread = null


static func _unmap(router: UPNP, port: int) -> void:
	router.delete_port_mapping(port, "UDP")


func _ask(ticket: int, own: Array[String], target_port: int) -> void:
	var out := {"state": FAILED, "ip": "", "port": 0, "router": null, "note": ""}
	var router := UPNP.new()
	var found := false
	var seen := false
	for a: String in ([""] + own.slice(0, 3)) if ways.is_empty() else ways:
		router.discover_multicast_if = a
		if router.discover(2000, 2, "InternetGatewayDevice") != UPNP.UPNP_RESULT_SUCCESS:
			continue
		for i in router.get_device_count():
			var status := router.get_device(i).igd_status
			found = found or status == UPNPDevice.IGD_STATUS_OK
			seen = seen or status == UPNPDevice.IGD_STATUS_DISCONNECTED
		if found:
			break
	if not found:
		out.note = NO_ADDRESS if seen else "Kein Router mit automatischer Portfreigabe gefunden. Erlaube im Router UPnP oder „selbstständige Portfreigaben“."
		_done.call_deferred(ticket, out)
		return
	out.ip = router.query_external_address() if router.get_gateway() else ""
	if out.ip.count(".") != 3 or not out.ip.is_valid_ip_address() or private(out.ip):
		out.note = NO_ADDRESS
		_done.call_deferred(ticket, out)
		return
	for port: int in [target_port, target_port + 10, target_port + 20]:
		for lease in [LEASE, 0]:
			if router.add_port_mapping(port, target_port, "Neon-Crash", "UDP", lease) == UPNP.UPNP_RESULT_SUCCESS:
				out.state = OPEN
				out.port = port
				out.router = router
				_done.call_deferred(ticket, out)
				return
	out.state = BY_HAND
	out.port = target_port
	out.note = "Der Router lehnt die automatische Freigabe ab. Gib dort UDP-Port %d für dieses Gerät frei, dann gilt der Code." % target_port
	_done.call_deferred(ticket, out)


func _done(ticket: int, out: Dictionary) -> void:
	if ticket != _ticket:
		if out.router:
			_join_thread()
			_thread = Thread.new()
			_thread.start(_unmap.bind(out.router, out.port))
		return
	_join_thread()
	state = out.state
	note = out.note
	_router = out.router
	_port = out.port if out.router else 0
	if state != FAILED:
		if pretend != "":
			out.ip = pretend
		code = encode(out.ip, out.port, key)
	changed.emit()


static func private(ip: String) -> bool:
	ip = ip.trim_prefix("::ffff:").to_lower()
	if ip.contains(":"):
		return ip == "::1" or ip.begins_with("fe80") or ip.begins_with("fc") or ip.begins_with("fd")
	var b := ip.split(".")
	if b.size() != 4:
		return true
	var x := int(b[0])
	var y := int(b[1])
	return x in [0, 10, 127] or (x == 172 and y >= 16 and y < 32) or (x == 192 and y == 168) or (x == 169 and y == 254) or (x == 100 and y >= 64 and y < 128)


static func _check(bits: Array[int]) -> int:
	var sum := 41
	for i in bits.size():
		sum = (sum * 33 + bits[i] + i) % 8191
	return sum % 128


static func encode(ip: String, port: int, secret: int) -> String:
	var bits: Array[int] = []
	for part in ip.split("."):
		_push(bits, int(part), 8)
	_push(bits, port, 16)
	_push(bits, secret, 20)
	_push(bits, _check(bits), 7)
	var out := ""
	for i in 15:
		var n := 0
		for j in 5:
			n = n * 2 + bits[i * 5 + j]
		out += LETTERS[n]
		if i == 4 or i == 9:
			out += "-"
	return out


static func _push(bits: Array[int], value: int, count: int) -> void:
	for i in range(count - 1, -1, -1):
		bits.append(value >> i & 1)


static func decode(text: String) -> Dictionary:
	var clean := ""
	for c in text.to_upper():
		if LETTERS.contains(c):
			clean += c
		elif not c in ["-", " ", "\n", "\t"]:
			return {}
	if clean.length() != 15:
		return {}
	var bits: Array[int] = []
	for c in clean:
		_push(bits, LETTERS.find(c), 5)
	var read := func(at: int, count: int) -> int:
		var n := 0
		for i in count:
			n = n * 2 + bits[at + i]
		return n
	if read.call(68, 7) != _check(bits.slice(0, 68)):
		return {}
	return {
		"address": "%d.%d.%d.%d:%d" % [read.call(0, 8), read.call(8, 8), read.call(16, 8), read.call(24, 8), read.call(32, 16)],
		"key": read.call(48, 20),
	}
