extends Node
## Global game state (autoload "Game"): input map, sound events, deaths, pause.

## A sound effect to play.
signal sound(sound_name: String, position: Vector2)
## The player died. `cause` is "caught", "spotted", "drowned" or "fell".
signal player_died(cause: String)
signal pause_changed(paused: bool)
## A loud noise at `position` that monsters within `radius` pixels may come to check.
signal noise(position: Vector2, radius: float)


## Phones and tablets get lighter versions of the heavy screen effects.
var low_quality := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	low_quality = OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_feature("mobile") \
		or OS.get_cmdline_user_args().has("--low")
	_setup_input()


func reset() -> void:
	pass


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_tree().paused = not get_tree().paused
		pause_changed.emit(get_tree().paused)


func _setup_input() -> void:
	_add("move_left", [KEY_A, KEY_LEFT], [JOY_BUTTON_DPAD_LEFT], [[JOY_AXIS_LEFT_X, -1.0]])
	_add("move_right", [KEY_D, KEY_RIGHT], [JOY_BUTTON_DPAD_RIGHT], [[JOY_AXIS_LEFT_X, 1.0]])
	_add("jump", [KEY_SPACE, KEY_W, KEY_UP], [JOY_BUTTON_A], [])
	_add("grab", [KEY_E, KEY_SHIFT, KEY_CTRL], [JOY_BUTTON_X, JOY_BUTTON_RIGHT_SHOULDER], [])
	_add("hide", [KEY_S, KEY_DOWN], [JOY_BUTTON_DPAD_DOWN], [[JOY_AXIS_LEFT_Y, 1.0]])
	_add("pause", [KEY_ESCAPE, KEY_P], [JOY_BUTTON_START], [])


func _add(action: String, keys: Array, buttons: Array, axes: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, 0.25)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)
	for b in buttons:
		var jb := InputEventJoypadButton.new()
		jb.button_index = b
		InputMap.action_add_event(action, jb)
	for a in axes:
		var jm := InputEventJoypadMotion.new()
		jm.axis = a[0]
		jm.axis_value = a[1]
		InputMap.action_add_event(action, jm)
