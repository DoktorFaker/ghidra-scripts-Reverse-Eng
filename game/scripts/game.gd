extends Node
## Global game state (autoload "Game"): input map, noise events,
## inventory, sounds and pausing.

## A sound that carries `radius` metres. Stalkers that hear it react.
signal noise_made(position: Vector3, radius: float)
## A sound effect to play (purely audio, no gameplay effect).
signal sound(sound_name: String, position: Vector3)
signal player_caught
signal item_collected(item_label: String)
signal message(text: String)
signal pause_changed(paused: bool)

var items: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()


func make_noise(pos: Vector3, radius: float) -> void:
	if radius > 0.0:
		noise_made.emit(pos, radius)


func give_item(id: String, label: String) -> void:
	items[id] = true
	item_collected.emit(label)


func has_item(id: String) -> bool:
	return items.has(id)


func reset() -> void:
	items.clear()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_tree().paused = not get_tree().paused
		pause_changed.emit(get_tree().paused)


func _setup_input() -> void:
	_add("move_left", [KEY_A, KEY_LEFT], [JOY_BUTTON_DPAD_LEFT], [[JOY_AXIS_LEFT_X, -1.0]])
	_add("move_right", [KEY_D, KEY_RIGHT], [JOY_BUTTON_DPAD_RIGHT], [[JOY_AXIS_LEFT_X, 1.0]])
	_add("move_up", [KEY_W, KEY_UP], [JOY_BUTTON_DPAD_UP], [[JOY_AXIS_LEFT_Y, -1.0]])
	_add("move_down", [KEY_S, KEY_DOWN], [JOY_BUTTON_DPAD_DOWN], [[JOY_AXIS_LEFT_Y, 1.0]])
	_add("run", [KEY_SHIFT], [JOY_BUTTON_RIGHT_SHOULDER], [])
	_add("crouch", [KEY_CTRL, KEY_C], [JOY_BUTTON_B], [])
	_add("jump", [KEY_SPACE], [JOY_BUTTON_A], [])
	_add("interact", [KEY_E], [JOY_BUTTON_X], [])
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
