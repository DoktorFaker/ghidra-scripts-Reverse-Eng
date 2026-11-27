extends Node
## Renders preview images of each area.
## Run (needs a display):  godot --path game res://tests/screenshots.tscn -- <output_dir>

const SHOTS := [
	["01_lift_lobby", Vector3(5.0, 0.1, 0.5), Vector3.ZERO],
	["02_laundry", Vector3(26.0, 0.1, 0.0), Vector3.ZERO],
	["03_corridor_bellhop", Vector3(41.5, 0.1, 1.2), Vector3(43.5, 0.1, 0.2)],
	["04_corridor_hiding", Vector3(49.0, 0.1, -1.8), Vector3(50.2, 0.1, 0.4)],
	["05_kitchen_chase", Vector3(64.5, 0.1, 0.5), Vector3(60.0, 0.1, 2.2)],
]

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "user://shots"
	DirAccess.make_dir_recursive_absolute(out)
	get_window().size = Vector2i(1280, 720)
	var main = load("res://main.tscn").instantiate()
	add_child(main)
	main.stalker.active = false
	main._elapsed = -1000.0  # No tutorial hints in the previews.
	main.chase_started = true  # Stage the chase by hand.
	for i in 200: await get_tree().process_frame
	for s in SHOTS:
		main.player.respawn(s[1])
		if s[0].contains("hiding"):
			main.player._set_crouch(true)
		else:
			main.player._set_crouch(false)
		if s[2] != Vector3.ZERO:
			main.stalker.reset_to(s[2])
			main.stalker.active = false
			main.stalker.state = main.stalker.State.CHASE if s[0].contains("chase") else main.stalker.State.LISTEN
		else:
			main.stalker.reset_to(Vector3(52, 0.1, 0))
		for i in 45: await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.save_png(out.path_join(s[0] + ".png"))
		print("saved ", s[0])
	get_tree().quit()
