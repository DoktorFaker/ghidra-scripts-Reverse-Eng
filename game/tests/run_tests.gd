extends Node
## Automated playtest. Drives the real game with simulated input and checks
## that every obstacle, puzzle and danger in Chapter 1 works.
## Run:  godot --headless --path game res://tests/run_tests.tscn

const M := 64.0

var main
var player
var bellhop
var chapter
var failures := 0
var passes := 0
var deaths: Array[String] = []


func _ready() -> void:
	main = load("res://main.tscn").instantiate()
	add_child(main)
	player = main.player
	bellhop = main.bellhop
	chapter = main.chapter
	main.hud.skip_intro()
	Game.player_died.connect(func(cause: String) -> void: deaths.append(cause))
	await _run()
	print("\n%d passed, %d failed" % [passes, failures])
	get_tree().quit(1 if failures > 0 else 0)


func _run() -> void:
	chapter.searchlight.paused = true
	chapter.searchlight.aim_x = 89.5 * M  # Parked at the far end until its test.
	await _frames(30)
	_check("Pell lands on the ground at the start", player.is_on_floor() and absf(_y()) < 0.1)

	# --- Garden path ----------------------------------------------------------------
	var x0 := _x()
	await _hold(["move_right"], 60)
	_check("walking right moves Pell", _x() > x0 + 2.0)
	await _teleport(4.6, 0.0)
	await _hold(["move_right"], 40)
	_check("the low step blocks walking", _x() < 6.0)
	await _jump_right(4.6, 0.0, 6, 40)
	_check("Pell can jump onto the low step", _y() > 0.85 and _x() > 6.0)
	await _teleport(9.5, 0.0)
	await _hold(["move_right"], 40)
	_check("the garden wall blocks walking", _x() < 11.0)
	await _jump_right(9.5, 0.0, 15, 40)
	_check("Pell grabs the wall's edge and climbs up", _y() > 1.7 and _x() > 11.0)

	# --- Service yard: crate onto the plate -------------------------------------------
	var crate: RigidBody2D = chapter.crate_yard
	await _teleport(33.8, 0.0)
	await _hold(["move_right"], 60)
	_check("the closed shutter blocks the way", _x() < 35.0)
	await _teleport(23.2, 0.0)
	var cx := crate.global_position.x
	await _hold(["move_right"], 60)
	_check("without grabbing, Pell can't shove the crate", absf(crate.global_position.x - cx) < 0.15 * M)
	await _hold(["grab", "move_left"], 1)
	await _hold(["grab", "move_right"], 2)
	Input.action_press("grab")
	Input.action_press("move_right")
	var n := 0
	while crate.global_position.x < 31.6 * M and n < 600:
		await get_tree().physics_frame
		n += 1
	Input.action_release("move_right")
	await _frames(10)
	Input.action_press("move_left")
	await _frames(20)
	Input.action_release("move_left")
	Input.action_release("grab")
	_check("holding grab, Pell can pull the crate back", crate.global_position.x < 31.6 * M - 0.2 * M)
	Input.action_press("grab")
	Input.action_press("move_right")
	n = 0
	while crate.global_position.x < 31.8 * M and n < 300:
		await get_tree().physics_frame
		n += 1
	Input.action_release("move_right")
	Input.action_release("grab")
	await _frames(30)
	_check("holding grab, Pell pushes the crate onto the plate", chapter.plate.pressed)
	await _frames(100)
	_check("the plate lifts the shutter", chapter.shutter.is_open())
	await _teleport(34.0, 0.0)
	await _hold(["move_right"], 60)
	_check("Pell walks under the open shutter", _x() > 36.0)

	# --- Loading dock: crate off the dock, climb the high wall --------------------------
	await _jump_right(53.0, 0.0, 10, 90)
	_check("the high wall is out of reach from the ground", _y() < 0.5)
	var dock: RigidBody2D = chapter.crate_dock
	await _teleport(43.5, 1.65)
	await _frames(10)
	_check("Pell stands on the dock", _y() > 1.5)
	Input.action_press("grab")
	Input.action_press("move_right")
	n = 0
	while dock.global_position.y < -0.9 * M and n < 400:
		await get_tree().physics_frame
		n += 1
	Input.action_release("move_right")
	Input.action_release("grab")
	await _frames(60)
	_check("Pell pushes the crate off the dock", dock.global_position.y > -0.6 * M)
	dock.global_position = Vector2(54.45 * M, -0.5 * M)
	dock.linear_velocity = Vector2.ZERO
	await _frames(15)
	await _jump_right(53.2, 0.0, 6, 60)
	_check("Pell climbs onto the crate", _y() > 0.95)
	await _jump_right(-1.0, 0.0, 6, 90)
	_check("from the crate Pell climbs the high wall", _y() > 3.1)

	# --- Courtyard: the searchlight ------------------------------------------------------
	var sl = chapter.searchlight
	sl.aim_x = 67.6 * M
	await _teleport(67.6, 0.0)
	await _frames(3)
	_check("standing in the open, the beam finds Pell", sl.is_lit(player.global_position + Vector2(0, -0.75 * M)))
	await _frames(60)
	_check("being spotted kills Pell", deaths.has("spotted"))
	await _frames(120)
	_check("after dying Pell respawns at the courtyard checkpoint",
		absf(_x() - 59.5) < 0.6 and not player.dead)
	sl.aim_x = 69.0 * M
	await _teleport(69.4, 0.0)
	await _frames(3)
	_check("hiding behind a cart, the beam can't see Pell",
		not sl.is_lit(player.global_position + Vector2(0, -0.75 * M)))
	deaths.clear()
	await _frames(30)
	_check("Pell survives the beam behind cover", deaths.is_empty())
	sl.aim_x = 89.5 * M

	# --- Kitchen yard: the chase --------------------------------------------------------
	await _teleport(97.4, 0.0)
	await _hold(["move_right"], 30)
	_check("passing the door releases the Bellhop", main.chase_started and bellhop.is_chasing())
	deaths.clear()
	await _frames(150)
	_check("standing still, the Bellhop catches Pell", deaths.has("caught"))
	await _frames(120)
	_check("after being caught Pell restarts before the door", absf(_x() - 92.5) < 0.6 and not bellhop.visible)

	bellhop.wait_at(Vector2(112.0 * M, 0.0))
	await _teleport(121.0, 0.0)
	await _frames(150)
	_check("the Bellhop stops at the flooded gap", bellhop.global_position.x < 116.0 * M)
	bellhop.hide_at(chapter.bellhop_door)

	await _teleport(112.0, 0.0)
	Input.action_press("move_right")
	n = 0
	while _x() < 115.5 and n < 200:
		await get_tree().physics_frame
		n += 1
	await _tap("jump")
	await _frames(70)
	Input.action_release("move_right")
	deaths.clear()
	_check("Pell can jump the flooded gap", _x() > 119.2 and not player.dead)
	await _teleport(117.5, 0.5)
	await _frames(60)
	_check("falling into the gap drowns Pell", deaths.has("drowned"))
	await _frames(120)
	_check("after drowning Pell respawns past the gap", _x() > 119.5 and not player.dead)
	if player.dead or _x() < 119.5:
		print("    debug: deaths=", deaths, " dead=", player.dead, " cp=", main.checkpoint_i, " dying=", main.dying)

	# --- Basement: wade through and climb out ------------------------------------------------
	await _teleport(146.0, -1.15)
	await _frames(5)
	_check("the cellar floor counts as water for footsteps", player.surface() == "water")
	await _hold(["move_right"], 150)
	_check("Pell climbs the cellar steps up into the garden", _x() > 155.0 and _y() > -0.1)

	# --- Hedge garden: the Gardener, bushes, the lever and gate ---------------------------------
	var g = chapter.gardener
	_check("the garden gate starts shut", not chapter.gate.is_open())
	await _teleport(197.5, 0.0)
	await _hold(["move_right"], 40)
	_check("the shut gate blocks the way", _x() < 199.0)
	g.reset()
	g.active = false
	await _teleport(167.0, 0.0)
	Input.action_press("hide")
	await _frames(10)
	_check("holding down inside a bush hides Pell", player.is_hidden)
	g.global_position = Vector2(170.0 * M, 0.0)
	g.facing = -1.0
	g.state = g.State.WAIT
	g._timer = 5.0
	g.active = true
	deaths.clear()
	await _frames(40)
	_check("the Gardener's light passes over a hidden Pell", g.state == g.State.WAIT and deaths.is_empty())
	Input.action_release("hide")
	await _frames(10)
	_check("letting go of down, Pell stands up", not player.is_hidden)
	await _frames(40)
	_check("standing in his light, the Gardener spots Pell", g.is_chasing() or deaths.has("caught"))
	await _frames(90)
	_check("the Gardener runs Pell down", deaths.has("caught"))
	await _frames(120)
	_check("after being caught Pell restarts at the garden entrance", absf(_x() - 155.5) < 0.6 and not player.dead)

	g.reset()
	g.global_position = Vector2(176.0 * M, 0.0)
	g.state = g.State.PATROL
	g._goal_x = 162.0 * M
	await _teleport(194.0, 0.0)
	await _tap("grab")
	await _frames(5)
	_check("Pell pulls the lever", chapter.lever.done)
	_check("the screech of the lever brings the Gardener over", g.state == g.State.INVESTIGATE)
	g.active = false
	await _frames(120)
	_check("the lever lifts the gate", chapter.gate.is_open())
	await _hold(["move_right"], 90)
	_check("Pell walks through the open gate", _x() > 200.0)

	# --- Orchard road: the bike, the Bellhop and the ravine --------------------------------------
	await _teleport(206.7, 0.0)
	await _frames(5)
	await _tap("grab")
	await _frames(5)
	_check("grab next to the bike gets Pell on it", player.bike != null)
	await _frames(5)
	_check("getting on the bike wakes the Bellhop", main.bike_chase_started and bellhop.is_chasing())
	bellhop.hide_at(chapter.bellhop_door)
	var bx := _x()
	await _hold(["move_right"], 60)
	_check("the bike is much faster than running", _x() - bx > 5.0)
	_check("a log blocks the bike unless Pell hops", _x() < 214.0)
	await _hold(["move_right", "jump"], 3)
	Input.action_press("move_right")
	n = 0
	while _x() < 225.0 and n < 300:
		await get_tree().physics_frame
		if player.is_on_wall():
			await _tap("jump")
		n += 1
	_check("hopping, the bike clears the log and the cart", _x() > 224.0 and player.bike != null)
	n = 0
	while (_x() < 236.6 or not player.is_on_floor()) and n < 240 and not player.dead:
		await get_tree().physics_frame
		n += 1
	Input.action_release("move_right")
	_check("launched off the ramp, the bike clears the ravine", _x() > 236.6 and not player.dead)
	await _frames(30)
	_check("Pell lands still riding", player.bike != null)
	bellhop.wait_at(Vector2(222.0 * M, 0.0))
	await _frames(140)
	_check("the Bellhop stops at the edge of the ravine", bellhop.global_position.x < 230.2 * M and bellhop.global_position.x > 228.0 * M)
	bellhop.hide_at(chapter.bellhop_door)

	await _teleport(243.0, 0.0)
	chapter.bike.position = Vector2(243.0 * M, 0)
	await _frames(3)
	player.mount(chapter.bike)
	await _hold(["move_right"], 120)
	_check("at the stone wall Pell has to get off the bike", player.bike == null and player.mode == player.Mode.NORMAL)

	deaths.clear()
	await _teleport(227.5, 0.0)
	Input.action_press("move_right")
	n = 0
	while _x() < 229.8 and n < 200:
		await get_tree().physics_frame
		n += 1
	await _tap("jump")
	await _frames(110)
	Input.action_release("move_right")
	_check("on foot the ravine is too wide to jump", deaths.has("drowned"))
	await _frames(120)
	_check("after the ravine fall Pell restarts at the last checkpoint", absf(_x() - 238.0) < 0.6 and not player.dead)

	# --- Boathouse: the end -----------------------------------------------------------------------------
	await _teleport(252.0, 0.0)
	await _frames(5)
	_check("the jetty sounds like wood underfoot", player.surface() == "wood")
	await _hold(["move_right"], 120)
	_check("walking out along the jetty ends the chapter", main.finished)


# --- Helpers ---------------------------------------------------------------------------

func _x() -> float:
	return player.global_position.x / M


func _y() -> float:
	return -player.global_position.y / M


func _check(name: String, ok: bool) -> void:
	if ok:
		passes += 1
		print("  PASS  ", name)
	else:
		failures += 1
		print("  FAIL  ", name, "   (Pell at %.2f, %.2f m)" % [_x(), _y()])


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


## Optionally teleport (x >= 0), run right for `run` frames, jump, keep holding right.
func _jump_right(x: float, y: float, run: int, after: int) -> void:
	if x >= 0.0:
		await _teleport(x, y)
	Input.action_press("move_right")
	await _frames(run)
	await _tap("jump")
	await _frames(after)
	Input.action_release("move_right")


func _teleport(x: float, y: float) -> void:
	for a in ["move_left", "move_right", "jump", "grab"]:
		Input.action_release(a)
	player.respawn(Vector2(x * M, -(y + 0.05) * M))
	await _frames(15)
