class_name MenuPad
extends Node
## Controller-Steuerung in allen Menüs (z. B. AYN Thor): D-Pad/Stick navigiert, A wählt, B zurück, LB/RB wechselt Fahrzeug.

const DIRS := ["ui_up", "ui_down", "ui_left", "ui_right"]
const WAIT := 0.38
const STEP := 0.1

var main: Node
var last := Vector2.ZERO
var held := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_add_pad_buttons()
	get_viewport().gui_focus_changed.connect(func(c: Control) -> void:
		if is_instance_valid(c):
			last = c.get_global_rect().get_center())


## Godot belegt "Bestätigen" und "Zurück" von sich aus nur mit Tasten.
static func _add_pad_buttons() -> void:
	for pair: Array in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var e := InputEventJoypadButton.new()
		e.button_index = pair[1]
		e.device = -1
		if not InputMap.action_has_event(pair[0], e):
			InputMap.action_add_event(pair[0], e)


func root() -> Control:
	if main.updater and is_instance_valid(main.updater.overlay):
		return main.updater.overlay
	for c: Variant in [main.talk_box, main.popup]:
		if is_instance_valid(c) and not c.is_queued_for_deletion():
			return c
	if not main.game.active and is_instance_valid(main.screen):
		return main.screen
	return null


func _input(e: InputEvent) -> void:
	var r := root()
	if r == null:
		return
	var pad := e is InputEventJoypadButton or e is InputEventJoypadMotion
	var owner_now := get_viewport().gui_get_focus_owner()
	if e.is_action_pressed("ui_cancel"):
		if owner_now is LineEdit and owner_now.is_editing():
			owner_now.unedit()
		else:
			main.back()
		get_viewport().set_input_as_handled()
		return
	if not pad:
		return
	if e is InputEventJoypadButton and e.pressed:
		if e.button_index == JOY_BUTTON_START and main.game.active:
			main.back()
			get_viewport().set_input_as_handled()
			return
		if e.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER] and r == main.screen and main.flip_vehicle.is_valid():
			main.flip_vehicle.call(-1 if e.button_index == JOY_BUTTON_LEFT_SHOULDER else 1)
			Sfx.ui("click", -8.0)
			get_viewport().set_input_as_handled()
			return
	for a in DIRS + ["ui_accept"]:
		if e.is_action_pressed(a):
			if owner_now is LineEdit and owner_now.is_editing() and a in ["ui_up", "ui_down"]:
				owner_now.unedit()
			if owner_now == null or not r.is_ancestor_of(owner_now) or not owner_now.is_visible_in_tree():
				catch_up(r)
				get_viewport().set_input_as_handled()
			return


func catch_up(r: Control) -> void:
	var best: Control = null
	for c in choices(r):
		if best == null or c.get_global_rect().get_center().distance_to(last) < best.get_global_rect().get_center().distance_to(last):
			best = c
	if best:
		best.grab_focus()


static func choices(n: Node) -> Array[Control]:
	var out: Array[Control] = []
	for c in n.get_children():
		if c.is_queued_for_deletion():
			continue
		if c is Control and c.is_visible_in_tree() and c.focus_mode == Control.FOCUS_ALL and not (c is BaseButton and c.disabled):
			out.append(c)
		out.append_array(choices(c))
	return out


func _process(dt: float) -> void:
	if main.controls.device != "pad" or root() == null:
		held = 0.0
		return
	var dir := ""
	for d in DIRS:
		if Input.is_action_pressed(d):
			dir = d
	held = held + dt if dir != "" else 0.0
	if held > WAIT:
		held -= STEP
		var e := InputEventAction.new()
		e.action = dir
		e.pressed = true
		get_viewport().push_input(e)
