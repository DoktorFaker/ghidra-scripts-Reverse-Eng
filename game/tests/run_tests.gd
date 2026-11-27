extends Node
## Automated playtest. Drives the real game with simulated input and checks
## that every obstacle, puzzle and stalker behaviour in Chapter 1 works.
## Run:  godot --headless --path game res://tests/run_tests.tscn

var main
var player
var stalker
var chapter
var failures := 0
var passes := 0


func _ready() -> void:
	main = load("res://main.tscn").instantiate()
	add_child(main)
	player = main.player
	stalker = main.stalker
	chapter = main.chapter
	await _run()
	print("\n%d passed, %d failed" % [passes, failures])
	get_tree().quit(1 if failures > 0 else 0)


func _run() -> void:
	stalker.active = false
	await _frames(60)
	_check("player lands on the floor at spawn", player.is_on_floor() and absf(player.global_position.y) < 0.2)

	# --- Lift lobby ---------------------------------------------------------
	var x0: float = player.global_position.x
	await _hold(["move_right"], 60)
	_check("walking right moves the player", player.global_position.x > x0 + 1.5)
	_check("water slows the player", player.in_water)

	await _teleport(Vector3(6.2, 0.1, 0))
	await _hold(["move_right"], 40)
	_check("luggage blocks walking", player.global_position.x < 7.1)
	await _teleport(Vector3(6.0, 0.1, 0))
	Input.action_press("move_right")
	await _frames(8)
	await _tap("jump")
	await _frames(70)
	Input.action_release("move_right")
	_check("player can jump the luggage", player.global_position.x > 8.3)

	await _teleport(Vector3(11.8, 0.1, 0))
	await _hold(["move_right"], 90)
	_check("standing player is blocked by the collapsed ceiling", player.global_position.x < 12.5)
	await _hold(["move_right", "crouch"], 150)
	_check("crawling gets under the collapsed ceiling", player.global_position.x > 13.6)
	await _hold([], 20)
	_check("player stands up again after crawling", not player.crouching)

	# --- Laundry ------------------------------------------------------------
	var crate: RigidBody3D = chapter.crate
	await _teleport(Vector3(22.2, 0.1, 1.0))
	var cx := crate.global_position.x
	await _hold(["move_right"], 90)
	_check("player can push the crate", crate.global_position.x > cx + 1.0)

	_check("staff door starts locked", not chapter.staff_door.is_open)
	chapter.staff_door.interact(player)
	await _frames(40)
	_check("staff door stays shut without the key", not chapter.staff_door.is_open)

	await _teleport(Vector3(28.75, 0.1, -0.9))
	var max_y := 0.0
	for i in 3:
		Input.action_press("move_up")
		await _tap("jump")
		for f in 45:
			await get_tree().physics_frame
			max_y = maxf(max_y, player.global_position.y)
	Input.action_release("move_up")
	await _frames(40)
	_check("the key's cabinet is out of reach from the floor", max_y < 1.7 and player.global_position.y < 0.5)
	_check("the key can't be taken from the floor", main.nearest_interactable() != chapter.service_key)

	crate.global_position = Vector3(29.4, 0.5, -1.05)
	crate.linear_velocity = Vector3.ZERO
	await _frames(10)
	await _teleport(Vector3(29.4, 1.15, -0.95))
	await _frames(10)
	_check("player can stand on the crate", player.global_position.y > 0.9)
	Input.action_press("move_up")
	await _tap("jump")
	await _frames(50)
	Input.action_release("move_up")
	_check("from the crate the player climbs onto the cabinet", player.global_position.y > 2.0)
	await _hold(["move_right"], 10)
	_check("the key is in reach on top of the cabinet", main.nearest_interactable() == chapter.service_key)
	if main.nearest_interactable() == chapter.service_key:
		main.nearest_interactable().interact(player)
	await _frames(5)
	_check("picking up the key adds it to the inventory", Game.has_item("service_key"))

	await _teleport(Vector3(31.2, 0.1, 0))
	_check("the staff door is offered as the nearest interaction", main.nearest_interactable() == chapter.staff_door)
	chapter.staff_door.interact(player)
	await _frames(50)
	_check("the key opens the staff door", chapter.staff_door.is_open)
	await _hold(["move_right"], 60)
	_check("player walks through the opened staff door", player.global_position.x > 32.6)

	# --- Navigation -----------------------------------------------------------
	var map: RID = player.get_world_3d().navigation_map
	_check("the Bellhop cannot follow under the collapsed ceiling",
		_path_end(map, Vector3(2, 0, 0), Vector3(15, 0, 0)).distance_to(Vector3(15, 0, 0)) > 1.5)
	_check("the Bellhop can walk the whole corridor",
		_path_end(map, Vector3(36, 0, 0.5), Vector3(54, 0, 1.0)).distance_to(Vector3(54, 0, 1.0)) < 0.8)
	_check("the Bellhop can reach the far side of the kitchen (by the long way round)",
		_path_end(map, Vector3(57.5, 0, 0), Vector3(74, 0, 0)).distance_to(Vector3(74, 0, 0)) < 0.8)
	_check("the Bellhop's kitchen route detours round the pot rack",
		_path_length(map, Vector3(57.5, 0, 0), Vector3(74, 0, 0)) > 18.5)
	_check("the Bellhop cannot get under a table",
		_path_end(map, Vector3(40, 0, 1.5), Vector3(40, 0, -1.8)).distance_to(Vector3(40, 0, -1.8)) > 0.5)

	# --- Hearing ------------------------------------------------------------
	stalker.reset_to(Vector3(52, 0.1, 0))
	stalker.active = true
	await _teleport(Vector3(33.0, 0.1, 1.5))
	await _frames(5)
	Game.make_noise(Vector3(36, 0, 0), 3.0)
	_check("the Bellhop ignores far-off quiet sounds", stalker.state == stalker.State.PATROL)
	Game.make_noise(Vector3(47, 0, 1), 9.0)
	_check("the Bellhop hears a loud noise in range and investigates", stalker.state == stalker.State.INVESTIGATE)
	stalker.global_position = Vector3(50, 0.1, 0.5)
	await _frames(150)
	_check("the Bellhop reaches the noise and stops to listen", stalker.state == stalker.State.LISTEN)

	stalker.reset_to(Vector3(52, 0.1, 0))
	await _teleport(Vector3(34.5, 0.1, -1.2))
	await _frames(5)
	_check("the bell is in reach from the desk", main.nearest_interactable() == chapter.bell)
	chapter.bell.interact(player)
	_check("ringing the bell lures the Bellhop", stalker.state == stalker.State.INVESTIGATE)
	stalker.active = false

	# --- Hiding and getting caught -------------------------------------------
	await _teleport(Vector3(40.0, 0.1, 0.0))
	await _hold(["move_up", "crouch"], 70)
	Input.action_press("crouch")
	await _frames(5)
	_check("crawling under a table hides the player", player.hidden)
	stalker.reset_to(Vector3(40.0, 0.1, -0.35))
	stalker.active = true
	stalker.state = stalker.State.LISTEN
	stalker._listen_t = 5.0
	var caught := [false]
	var on_caught := func() -> void: caught[0] = true
	Game.player_caught.connect(on_caught)
	await _frames(30)
	_check("a hidden player is not caught, even right next to it", not caught[0])
	Input.action_release("crouch")
	stalker.active = false

	await _teleport(Vector3(46.0, 0.1, 1.0))
	stalker.reset_to(Vector3(46.8, 0.1, 1.0))
	stalker.state = stalker.State.LISTEN
	stalker._listen_t = 5.0
	await _frames(5)
	_check("the Bellhop catches a player it touches", caught[0])
	await _frames(150)
	_check("after being caught the player respawns at the last checkpoint",
		player.global_position.distance_to(Vector3(33.0, 0.1, 1.0)) < 0.6 and not player.frozen)
	Game.player_caught.disconnect(on_caught)

	# --- Kitchen chase --------------------------------------------------------
	stalker.active = true
	await _teleport(Vector3(56.9, 0.1, 0))
	await _hold(["move_right"], 30)
	_check("entering the kitchen starts the chase", main.chase_started and stalker.is_chasing())
	await _frames(30)
	_check("the Bellhop comes after the player", stalker.global_position.x > chapter.chase_spawn.x + 1.0)
	stalker.active = false

	await _teleport(Vector3(64.8, 0.1, 0.5))
	await _hold(["move_right"], 60)
	_check("standing player is blocked by the pot rack", player.global_position.x < 66.0)
	await _hold(["move_right", "crouch"], 150)
	_check("crawling gets under the pot rack", player.global_position.x > 67.1)

	await _teleport(Vector3(75.0, 0.1, 0))
	_check("the heavy exit door is offered", main.nearest_interactable() == chapter.exit_door)
	chapter.exit_door.interact(player)
	await _frames(20)
	_check("the heavy door takes time to open", not chapter.exit_door.is_open)
	await _frames(70)
	_check("the heavy door opens", chapter.exit_door.is_open)
	await _hold(["move_right"], 90)
	_check("walking down the service stairs ends the chapter", main.finished)


# --- Helpers --------------------------------------------------------------

func _check(name: String, ok: bool) -> void:
	if ok:
		passes += 1
		print("  PASS  ", name)
	else:
		failures += 1
		print("  FAIL  ", name, "   (player at ", player.global_position, ")")


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _hold(actions: Array, n: int) -> void:
	for a in actions:
		Input.action_press(a)
	await _frames(n)
	for a in actions:
		Input.action_release(a)


func _tap(action: String) -> void:
	Input.action_press(action)
	await _frames(2)
	Input.action_release(action)


func _teleport(pos: Vector3) -> void:
	for a in ["move_left", "move_right", "move_up", "move_down", "run", "crouch", "jump"]:
		Input.action_release(a)
	player.respawn(pos)
	await _frames(15)


func _path(map: RID, a: Vector3, b: Vector3) -> PackedVector3Array:
	return NavigationServer3D.map_get_path(map, a, b, true)


func _path_end(map: RID, a: Vector3, b: Vector3) -> Vector3:
	var p := _path(map, a, b)
	return p[p.size() - 1] if p.size() > 0 else a


func _path_length(map: RID, a: Vector3, b: Vector3) -> float:
	var p := _path(map, a, b)
	var total := 0.0
	for i in range(1, p.size()):
		total += p[i - 1].distance_to(p[i])
	return total
