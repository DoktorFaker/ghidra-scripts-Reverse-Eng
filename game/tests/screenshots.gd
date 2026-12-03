extends Node
## Renders preview images of each area.
## Run (needs a display):  godot --path game res://tests/screenshots.tscn -- <output_dir>

const M := 64.0
const SHOTS := [
	["01_garden", 9.0, 0.0],
	["02_service_yard", 29.0, 0.0],
	["03_loading_dock", 50.0, 0.0],
	["04_courtyard", 69.2, 0.0],
	["05_chase", 103.5, 100.6],
	["06_basement", 136.0, 0.0],
	["07_garden", 186.5, 0.0],
	["08_bike", 216.0, 0.0],
	["09_boathouse", 251.0, 0.0],
]

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "user://shots"
	var only := args[1] if args.size() > 1 else ""
	DirAccess.make_dir_recursive_absolute(out)
	get_window().size = Vector2i(1280, 720)
	var main = load("res://main.tscn").instantiate()
	add_child(main)
	main.hud.skip_intro()
	Game.player_died.disconnect(main._on_died)  # Nobody dies in the photos.
	main.chapter.searchlight.player = null
	for i in 30: await get_tree().process_frame
	for s in SHOTS:
		if only != "" and not s[0].begins_with(only):
			continue
		main.chapter.searchlight.paused = true
		main.chapter.searchlight.aim_x = 74.0 * M
		main.checkpoint_i = 0
		main.finished = false
		main.hud.skip_intro()
		main.bike_chase_started = true
		main.player.respawn(Vector2(s[1] * M, -0.1 * M))
		if s[0] == "08_bike":
			main.chapter.bike.position = Vector2((s[1] - 0.3) * M, 0)
			main.player.mount(main.chapter.bike)
		if s[2] > 0.0:
			main.chase_started = true
			main.bellhop.wait_at(Vector2(s[2] * M, 0))
			main.bellhop.set_physics_process(false)  # Posed by hand below.
		else:
			main.bellhop.hide_at(main.chapter.bellhop_door)
			main.chase_started = true
		Input.action_press("move_right")
		for i in (12 if s[2] > 0.0 else 50): await get_tree().process_frame
		Input.action_release("move_right")
		if s[2] > 0.0:
			main.bellhop.facing = 1.0
			for f in 20:
				main.bellhop._moving = true
				main.bellhop._animate(1.0 / 60.0)
		main._update_camera(0.0, true)
		for i in 3: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(out.path_join(s[0] + ".png"))
		print("saved ", s[0])
		main.bellhop.set_physics_process(true)
	get_tree().quit()
