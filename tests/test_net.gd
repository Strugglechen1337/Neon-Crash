extends SceneTree
## Automatische Tests für LAN- & Internet-Multiplayer (Einladungscode, Prüfsumme, Privat-IPs, Bot-Auffüllung).

func _assert(cond: bool, msg: String) -> void:
	if not cond:
		push_error("ASSERT FAILED: " + msg)
		quit(1)


func _initialize() -> void:
	# 1. 15-stelliger Einladungscode (Encode + Decode + Prüfsumme)
	var code := Online.encode("203.0.113.42", 47840, 123456)
	_assert(code.length() == 17, "formatted invite code XXXXX-XXXXX-XXXXX")
	var decoded := Online.decode(code)
	_assert(not decoded.is_empty(), "valid invite code decodes")
	_assert(decoded.address == "203.0.113.42:47840", "decoded IP & port match")
	_assert(int(decoded.key) == 123456, "decoded secret key matches")

	# 2. Manipulierte Prüfsumme muss abgelehnt werden
	var bad_code := ("A" if code[0] != "A" else "B") + code.substr(1)
	_assert(Online.decode(bad_code).is_empty(), "tampered invite code rejected")
	_assert(Online.decode("NOT-VALID").is_empty(), "short invite code rejected")

	# 3. Private vs. öffentliche IPs
	_assert(Online.private("192.168.1.50"), "192.168.x.x is private")
	_assert(Online.private("10.0.0.1"), "10.x.x.x is private")
	_assert(Online.private("172.16.4.2"), "172.16.x.x is private")
	_assert(Online.private("127.0.0.1"), "loopback is private")
	_assert(Online.private("100.64.0.1"), "CGNAT is private")
	_assert(not Online.private("203.0.113.42"), "public IPv4 is not private")

	# 4. Roster & Cyber-Bot-Auffüllung
	var net_script: GDScript = load("res://scripts/net.gd")
	var net_node: Node = net_script.new()
	net_node.settings.bots = 7
	var roster: Array[Dictionary] = net_node.build_roster()
	_assert(roster.size() == 8, "auto-fills up to 8 racers with Cyber-Bots")
	var human_cnt := roster.filter(func(e: Dictionary) -> bool: return int(e.peer) != 0).size()
	var bot_cnt := roster.filter(func(e: Dictionary) -> bool: return int(e.peer) == 0).size()
	_assert(human_cnt == 1 and bot_cnt == 7, "1 human + 7 bots")
	net_node.free()

	print("PASS: test_net")
	quit(0)
