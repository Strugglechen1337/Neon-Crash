extends SceneTree
## Automatische Tests für den In-Game Auto-Updater (Versionen, Release-JSON, Assets, SHA-256).

func _assert(cond: bool, msg: String) -> void:
	if not cond:
		push_error("ASSERT FAILED: " + msg)
		quit(1)


func _initialize() -> void:
	# 1. Versionsvergleich
	_assert(ReleaseUpdater.version_parts("v1.2.3") == [1, 2, 3], "version_parts v1.2.3")
	_assert(ReleaseUpdater.version_parts("0.1.0") == [0, 1, 0], "version_parts 0.1.0")
	_assert(ReleaseUpdater.version_parts("1.2").is_empty(), "invalid version rejected")
	_assert(ReleaseUpdater.is_newer("v0.2.0", "0.1.0"), "0.2.0 > 0.1.0")
	_assert(not ReleaseUpdater.is_newer("v0.1.0", "0.1.0"), "0.1.0 not newer than 0.1.0")
	_assert(not ReleaseUpdater.is_newer("v0.0.9", "0.1.0"), "0.0.9 not newer than 0.1.0")

	# 2. Release-Parsing & Asset-Zuordnung für Windows, Linux und Android
	var fake_hash := "sha256:" + "a".repeat(64)
	var sample_json := JSON.stringify({
		"tag_name": "v0.2.0",
		"html_url": "https://github.com/Strugglechen1337/Neon-Crash/releases/tag/v0.2.0",
		"body": "- Neue Strecke\n- Verbesserter Plasma-Drift",
		"assets": [
			{"name": "NeonCrash-windows-x86_64.zip", "size": 25000000, "digest": fake_hash, "browser_download_url": "https://github.com/Strugglechen1337/Neon-Crash/releases/download/v0.2.0/NeonCrash-windows-x86_64.zip"},
			{"name": "NeonCrash-linux-x86_64.zip", "size": 24000000, "digest": fake_hash, "browser_download_url": "https://github.com/Strugglechen1337/Neon-Crash/releases/download/v0.2.0/NeonCrash-linux-x86_64.zip"},
			{"name": "NeonCrash-android.apk", "size": 29000000, "digest": fake_hash, "browser_download_url": "https://github.com/Strugglechen1337/Neon-Crash/releases/download/v0.2.0/NeonCrash-android.apk"},
		]
	})
	var parsed := ReleaseUpdater.parse_release(sample_json)
	_assert(not parsed.is_empty(), "parse_release succeeded")
	_assert(parsed.tag_name == "v0.2.0", "tag_name matches")

	for plat in ["Windows", "Linux", "Android"]:
		var asset := UpdateInstall.asset_for(parsed, plat)
		_assert(not asset.is_empty(), "asset found for " + plat)
		_assert(ReleaseUpdater.usable(asset, ReleaseUpdater.FILES_URL), "asset usable for " + plat)
		_assert(UpdateDownload.hash_of(asset).length() == 64, "sha256 parsed for " + plat)

	# 3. Unsichere URLs ablehnen
	var bad := {"browser_download_url": "https://evil.example/a.zip", "size": 100, "digest": fake_hash}
	_assert(not ReleaseUpdater.usable(bad, ReleaseUpdater.FILES_URL), "foreign download URL rejected")

	# 4. Pack-Pfad & Release-Notizen
	_assert(UpdateInstall.pack_of("/tmp/NeonCrash.x86_64") == "/tmp/NeonCrash.pck", "pack_of linux")
	_assert(UpdateInstall.pack_of("C:/Games/NeonCrash.exe") == "C:/Games/NeonCrash.pck", "pack_of windows")
	_assert(ReleaseUpdater.plain_notes("- Punkt 1\n- Punkt 2").contains("Punkt 1"), "plain_notes keeps bullets")

	print("PASS: test_updater")
	quit(0)
