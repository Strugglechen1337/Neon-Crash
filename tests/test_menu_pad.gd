extends SceneTree
## Bedient das Hauptmenü nur mit dem Controller: A öffnet, B geht zurück.

var failed := false


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		failed = true
		push_error("ASSERT FAILED: " + msg)


func _press(button: JoyButton) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = button
		e.pressed = down
		Input.parse_input_event(e)
		for _i in 4:
			await process_frame


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	for _i in 8:
		await process_frame
	_assert(main.at_home, "starts in the main menu")
	var first := root.gui_get_focus_owner()
	_assert(first is Button, "a main menu button has focus")
	await _press(JOY_BUTTON_DPAD_DOWN)
	_assert(root.gui_get_focus_owner() != first, "d-pad moves the focus")
	await _press(JOY_BUTTON_DPAD_UP)
	await _press(JOY_BUTTON_A)
	_assert(not main.at_home, "A opens the focused entry")
	await _press(JOY_BUTTON_B)
	_assert(main.at_home, "B returns to the main menu")

	# Pause im Rennen: Einstellungen öffnen, mit B zurück, mit B weiterfahren.
	var net: Node = root.get_node("Net")
	net.settings.mode = "circuit"
	net.settings.bots = 1
	net.start_match()
	for _i in 20:
		await process_frame
	await _press(JOY_BUTTON_START)
	_assert(is_instance_valid(main.popup), "Start opens the pause menu")
	await _press(JOY_BUTTON_DPAD_DOWN)
	await _press(JOY_BUTTON_A)
	_assert(main.pause_back.is_valid(), "pause menu opens the settings")
	var focus := root.gui_get_focus_owner()
	_assert(focus != null and main.popup.is_ancestor_of(focus), "settings have focus")
	await _press(JOY_BUTTON_B)
	_assert(is_instance_valid(main.popup) and not main.pause_back.is_valid(), "B returns to the pause menu")
	await _press(JOY_BUTTON_B)
	_assert(not is_instance_valid(main.popup) and main.game.active, "B resumes the race")
	if not failed:
		print("PASS: test_menu_pad")
	quit(1 if failed else 0)
