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
	if not failed:
		print("PASS: test_menu_pad")
	quit(1 if failed else 0)
