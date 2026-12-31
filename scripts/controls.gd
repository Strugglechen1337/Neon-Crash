class_name Controls
extends Control
## Eingabe für Tastatur, Controller/AYN Thor und Touch-Overlay (blendet bei Pad/Tastatur aus).

signal pause_pressed
signal chat_pressed
signal camera_pressed
signal device_changed(dev: String)

var device := "kb"  # "kb", "pad", "touch"
var scoreboard_held := false
var _hack_queued := false

# Touch-Zustand
var _touch_steer := 0.0
var _touch_brake := false
var _touch_drift := false
var _touch_ids := {}
var _steer_center := Vector2(150, 560)
var _touch_layer: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	device = "touch" if OS.has_feature("mobile") else "kb"
	_build_touch_ui()
	_sync_touch_vis()


func _build_touch_ui() -> void:
	_touch_layer = Control.new()
	_touch_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_touch_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_touch_layer)

	var make_pad_btn := func(txt: String, col: Color, rx: float, ry: float, on_down: Callable, on_up: Callable) -> Button:
		var b := Button.new()
		b.text = txt
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(108, 66)
		b.add_theme_stylebox_override("normal", Ui.box_style(Color(0.06, 0.10, 0.16, 0.72), col, 8, 12, 2))
		b.add_theme_stylebox_override("pressed", Ui.box_style(Color(col.r, col.g, col.b, 0.45), col, 8, 12, 3))
		b.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		b.offset_left = rx - 108
		b.offset_right = rx
		b.offset_top = ry - 66
		b.offset_bottom = ry
		b.button_down.connect(on_down)
		b.button_up.connect(on_up)
		_touch_layer.add_child(b)
		return b

	make_pad_btn.call("DRIFT", Ui.CYAN, -26, -110, func() -> void: _touch_drift = true, func() -> void: _touch_drift = false)
	make_pad_btn.call("HACK", Ui.MAGENTA, -148, -110, func() -> void: _hack_queued = true, func() -> void: pass)
	make_pad_btn.call("BREMS", Ui.AMBER, -26, -28, func() -> void: _touch_brake = true, func() -> void: _touch_brake = false)


func _set_device(d: String) -> void:
	if device != d:
		device = d
		_sync_touch_vis()
		device_changed.emit(device)


func _sync_touch_vis() -> void:
	if is_instance_valid(_touch_layer):
		_touch_layer.visible = visible and device == "touch"


func _input(e: InputEvent) -> void:
	if e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf(e.axis_value) > 0.35):
		_set_device("pad")
	elif e is InputEventKey:
		_set_device("kb")
	elif e is InputEventScreenTouch:
		_set_device("touch")

	if not visible:
		return

	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE:
				pause_pressed.emit()
				get_viewport().set_input_as_handled()
			KEY_T:
				chat_pressed.emit()
				get_viewport().set_input_as_handled()
			KEY_C:
				camera_pressed.emit()
				get_viewport().set_input_as_handled()
			KEY_E, KEY_F, KEY_ENTER:
				_hack_queued = true
	elif e is InputEventJoypadButton and e.pressed:
		match e.button_index:
			JOY_BUTTON_START:
				pause_pressed.emit()
				get_viewport().set_input_as_handled()
			JOY_BUTTON_DPAD_DOWN:
				chat_pressed.emit()
			JOY_BUTTON_RIGHT_STICK:
				camera_pressed.emit()
			JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_B:
				_hack_queued = true
	elif e is InputEventScreenTouch:
		if e.position.x < get_viewport_rect().size.x * 0.5:
			if e.pressed:
				_touch_ids[e.index] = e.position
				_steer_center = e.position
				_touch_steer = 0.0
			else:
				_touch_ids.erase(e.index)
				if _touch_ids.is_empty():
					_touch_steer = 0.0
	elif e is InputEventScreenDrag and _touch_ids.has(e.index):
		_touch_steer = clampf((e.position.x - _steer_center.x) / 130.0, -1.0, 1.0)


func sample() -> Dictionary:
	var throttle := 0.0
	var steer := 0.0
	var drift := false
	var drift_dir := 0  # -1 links, 1 rechts, 0 = in Lenkrichtung

	# Tastatur
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		throttle += 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		throttle -= 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		steer -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		steer += 1.0
	if Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_SPACE):
		drift = true
	scoreboard_held = Input.is_key_pressed(KEY_TAB)

	# Controller
	if Input.get_connected_joypads().size() > 0:
		var j := Input.get_connected_joypads()[0]
		var lx := Input.get_joy_axis(j, JOY_AXIS_LEFT_X)
		if absf(lx) > 0.14:
			# Feiner um die Mitte, voller Einschlag erst am Anschlag
			var amount := clampf((absf(lx) - 0.14) / 0.82, 0.0, 1.0)
			steer = signf(lx) * pow(amount, 1.9)
		if Input.is_joy_button_pressed(j, JOY_BUTTON_DPAD_LEFT):
			steer = -1.0
		elif Input.is_joy_button_pressed(j, JOY_BUTTON_DPAD_RIGHT):
			steer = 1.0
		var rt := Input.get_joy_axis(j, JOY_AXIS_TRIGGER_RIGHT)
		var lt := Input.get_joy_axis(j, JOY_AXIS_TRIGGER_LEFT)
		if rt > 0.1 or Input.is_joy_button_pressed(j, JOY_BUTTON_A):
			throttle = maxf(throttle, maxf(rt, 1.0 if Input.is_joy_button_pressed(j, JOY_BUTTON_A) else 0.0))
		if lt > 0.1:
			throttle -= lt
		# Eine Taste zum Driften, die Seite gibt die Lenkrichtung vor
		if Input.is_joy_button_pressed(j, JOY_BUTTON_LEFT_SHOULDER):
			drift = true
		if Input.is_joy_button_pressed(j, JOY_BUTTON_BACK):
			scoreboard_held = true

	# Touch (Auto-Gas, Bremse & Lenkzone links)
	if device == "touch":
		throttle = -0.8 if _touch_brake else 1.0
		steer = _touch_steer
		drift = _touch_drift
		drift_dir = 0

	var hack := _hack_queued
	_hack_queued = false
	return {
		"throttle": clampf(throttle, -1.0, 1.0),
		"steer": clampf(steer, -1.0, 1.0),
		"drift": drift,
		"drift_dir": drift_dir,
		"hack": hack,
		# Beim Touch läuft das Gas von selbst, dort startet man mit DRIFT.
		"launch": drift if device == "touch" else throttle > 0.5,
	}
