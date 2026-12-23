extends Node

## Central runtime state and full Keyboard/Mouse + Gamepad InputMap setup for Solamar '99 — Cate Biani.

@warning_ignore("unused_signal")
signal flashlight_toggled(enabled: bool)
@warning_ignore("unused_signal")
signal vhs_mode_changed(mode: String)
@warning_ignore("unused_signal")
signal note_state_changed(is_open: bool, title: String, body: String)
@warning_ignore("unused_signal")
signal status_whisper_requested(text: String, duration: float)

var flashlight_on: bool = false
var vhs_mode: String = "play" # "play" | "pause" | "rec" | "tracking"
var is_reading_note: bool = false
var is_transitioning: bool = false
var pending_spawn_id: String = ""
var dread_level: float = 0.0
var flags: Dictionary = {}

var _fade_layer: CanvasLayer = null
var _fade_rect: ColorRect = null
var _fade_tween: Tween = null

func _ready() -> void:
	_setup_input_actions()
	_setup_fade_overlay()

func _setup_fade_overlay() -> void:
	_fade_layer = CanvasLayer.new()
	_fade_layer.name = "GlobalFadeLayer"
	_fade_layer.layer = 100
	add_child(_fade_layer)

	_fade_rect = ColorRect.new()
	_fade_rect.name = "FadeRect"
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_layer.add_child(_fade_rect)

func transition_to_scene(scene_path: String, spawn_id: String = "", fade_out_sec: float = 0.55, fade_in_sec: float = 0.75) -> void:
	if is_transitioning:
		return
	if not ResourceLoader.exists(scene_path):
		push_error("GameState.transition_to_scene: missing scene " + scene_path)
		return
	is_transitioning = true
	pending_spawn_id = spawn_id
	close_note()
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(_fade_rect, "color:a", 1.0, fade_out_sec)
	_fade_tween.tween_callback(_finish_scene_swap.bind(scene_path, fade_in_sec))

func _finish_scene_swap(scene_path: String, fade_in_sec: float) -> void:
	var err: Error = get_tree().change_scene_to_file(scene_path)
	if err != OK:
		push_error("Failed to change scene to " + scene_path + " err=" + str(err))
		is_transitioning = false
		return
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_interval(0.10)
	_fade_tween.tween_property(_fade_rect, "color:a", 0.0, fade_in_sec)
	_fade_tween.tween_callback(_clear_transition_flag)

func _clear_transition_flag() -> void:
	is_transitioning = false

func consume_pending_spawn_id() -> String:
	var sid: String = pending_spawn_id
	pending_spawn_id = ""
	return sid

func set_flag(flag_name: String, value: bool = true) -> void:
	flags[flag_name] = value

func has_flag(flag_name: String) -> bool:
	var val: Variant = flags.get(flag_name, false)
	return bool(val)

func toggle_flashlight() -> bool:
	flashlight_on = not flashlight_on
	flashlight_toggled.emit(flashlight_on)
	return flashlight_on

func open_note(title: String, body: String) -> void:
	is_reading_note = true
	note_state_changed.emit(true, title, body)

func close_note() -> void:
	if not is_reading_note:
		return
	is_reading_note = false
	note_state_changed.emit(false, "", "")

func request_whisper(text: String, duration: float = 3.2) -> void:
	status_whisper_requested.emit(text, duration)

func _setup_input_actions() -> void:
	_ensure_key_action("move_forward", [KEY_W, KEY_UP])
	_ensure_key_action("move_backward", [KEY_S, KEY_DOWN])
	_ensure_key_action("move_left", [KEY_A, KEY_LEFT])
	_ensure_key_action("move_right", [KEY_D, KEY_RIGHT])
	_ensure_key_action("sprint", [KEY_SHIFT])
	_ensure_key_action("jump", [KEY_SPACE])
	_ensure_key_action("interact", [KEY_E])
	_ensure_key_action("flashlight", [KEY_F])
	_ensure_key_action("cancel_ui", [KEY_ESCAPE, KEY_TAB, KEY_BACKSPACE])

	# Mouse button bindings (Left click interacts cleanly in addition to E)
	_add_mouse_button("interact", MOUSE_BUTTON_LEFT)
	_add_mouse_button("flashlight", MOUSE_BUTTON_RIGHT)

	# Full Gamepad Parity (Left Stick analog walk, Right Stick look, L3 sprint, A/R2 jump, X/A interact, Y/LB flashlight, B cancel)
	_add_joy_axis("move_forward", JOY_AXIS_LEFT_Y, -1.0, 0.16)
	_add_joy_axis("move_backward", JOY_AXIS_LEFT_Y, 1.0, 0.16)
	_add_joy_axis("move_left", JOY_AXIS_LEFT_X, -1.0, 0.16)
	_add_joy_axis("move_right", JOY_AXIS_LEFT_X, 1.0, 0.16)

	_ensure_action("look_left")
	_ensure_action("look_right")
	_ensure_action("look_up")
	_ensure_action("look_down")
	_add_joy_axis("look_left", JOY_AXIS_RIGHT_X, -1.0, 0.14)
	_add_joy_axis("look_right", JOY_AXIS_RIGHT_X, 1.0, 0.14)
	_add_joy_axis("look_up", JOY_AXIS_RIGHT_Y, -1.0, 0.14)
	_add_joy_axis("look_down", JOY_AXIS_RIGHT_Y, 1.0, 0.14)

	_add_joy_button("sprint", JOY_BUTTON_LEFT_STICK)
	_add_joy_button("jump", JOY_BUTTON_A)
	_add_joy_axis("jump", JOY_AXIS_TRIGGER_RIGHT, 1.0, 0.45)
	_add_joy_button("interact", JOY_BUTTON_X)
	_add_joy_button("flashlight", JOY_BUTTON_Y)
	_add_joy_button("flashlight", JOY_BUTTON_LEFT_SHOULDER)
	_add_joy_button("cancel_ui", JOY_BUTTON_B)

func _ensure_action(action_name: String) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)

func _ensure_key_action(action_name: String, keys: Array[int]) -> void:
	_ensure_action(action_name)
	for k: int in keys:
		var ev: InputEventKey = InputEventKey.new()
		ev.physical_keycode = k as Key
		if not InputMap.action_has_event(action_name, ev):
			InputMap.action_add_event(action_name, ev)

func _add_mouse_button(action_name: String, btn: MouseButton) -> void:
	_ensure_action(action_name)
	var ev: InputEventMouseButton = InputEventMouseButton.new()
	ev.button_index = btn
	if not InputMap.action_has_event(action_name, ev):
		InputMap.action_add_event(action_name, ev)

func _add_joy_axis(action_name: String, axis: JoyAxis, axis_val: float, deadzone: float) -> void:
	_ensure_action(action_name)
	InputMap.action_set_deadzone(action_name, deadzone)
	var ev: InputEventJoypadMotion = InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = axis_val
	if not InputMap.action_has_event(action_name, ev):
		InputMap.action_add_event(action_name, ev)

func _add_joy_button(action_name: String, btn: JoyButton) -> void:
	_ensure_action(action_name)
	var ev: InputEventJoypadButton = InputEventJoypadButton.new()
	ev.button_index = btn
	if not InputMap.action_has_event(action_name, ev):
		InputMap.action_add_event(action_name, ev)
