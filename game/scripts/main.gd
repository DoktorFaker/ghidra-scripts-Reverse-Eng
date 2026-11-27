extends Node3D
## Runs a chapter: spawns everyone, switches fixed cameras, handles
## checkpoints, hints, interaction, the chase, getting caught and the ending.

const Chapter1 := preload("res://scripts/chapter1.gd")
const PlayerScript := preload("res://scripts/player.gd")
const StalkerScript := preload("res://scripts/stalker.gd")
const HudScript := preload("res://scripts/hud.gd")
const SfxScript := preload("res://scripts/sfx.gd")
const RadioScript := preload("res://scripts/radio.gd")

var chapter
var player
var stalker
var hud
var sfx
var radio
var cams: Array[Camera3D] = []
var active_zone := -1
var checkpoint := Vector3.ZERO
var chase_started := false
var dying := false
var finished := false

var _cp_i := 0
var _hint_done: Dictionary = {}
var _radio_i := 0
var _look := Vector3.ZERO
var _elapsed := 0.0


func _ready() -> void:
	Game.reset()
	_make_environment()
	chapter = Chapter1.new()
	chapter.name = "Chapter1"
	add_child(chapter)
	chapter.build()

	player = PlayerScript.new()
	player.name = "Player"
	add_child(player)
	player.global_position = chapter.player_spawn
	player.water_zones = chapter.water_zones
	player.hide_zones = chapter.hide_zones
	checkpoint = chapter.player_spawn

	stalker = StalkerScript.new()
	stalker.name = "Bellhop"
	stalker.patrol_points = chapter.patrol
	stalker.target_player = player
	add_child(stalker)
	stalker.reset_to(chapter.stalker_spawn)

	for z in chapter.camera_zones:
		var c := Camera3D.new()
		c.fov = 50.0
		add_child(c)
		c.global_position = z["pos"]
		c.look_at(z["look"])
		cams.append(c)

	hud = HudScript.new()
	add_child(hud)
	sfx = SfxScript.new()
	add_child(sfx)
	radio = RadioScript.new()
	add_child(radio)
	radio.global_position = chapter.radio_points[0]
	sfx.attach_hum(radio)
	stalker.set_tinkle(sfx.tinkle_wav)

	Game.player_caught.connect(_on_caught)
	Game.item_collected.connect(func(label: String) -> void: hud.notify("Picked up: " + label))
	Game.message.connect(func(text: String) -> void: hud.notify(text))

	chapter.bake_navigation()
	_update_camera(0.0)
	hud.intro("BELOW THE WATERLINE", "Chapter 1  -  The Grand Marlowe Hotel")


func _make_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.01, 0.015, 0.02)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.38, 0.42)
	env.ambient_light_energy = 0.55
	env.fog_enabled = true
	env.fog_light_color = Color(0.07, 0.11, 0.12)
	env.fog_density = 0.02
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _process(delta: float) -> void:
	_elapsed += delta
	_update_camera(delta)
	var p: Vector3 = player.global_position

	while _cp_i + 1 < chapter.checkpoints.size() and p.x >= chapter.checkpoints[_cp_i + 1]["x"]:
		_cp_i += 1
		checkpoint = chapter.checkpoints[_cp_i]["pos"]

	if _elapsed > 3.5:
		for i in chapter.hints.size():
			var h: Dictionary = chapter.hints[i]
			if not _hint_done.has(i) and p.x > h["x"]:
				_hint_done[i] = true
				hud.show_hint(h["text"], h["dur"])

	if _radio_i + 1 < chapter.radio_points.size():
		var rp: Vector3 = chapter.radio_points[_radio_i]
		if Vector2(rp.x - p.x, rp.z - p.z).length() < 3.0:
			_radio_i += 1
			radio.move_to(chapter.radio_points[_radio_i])

	if not chase_started and not finished and p.x > chapter.chase_trigger_x:
		start_chase()
	if not finished and p.x > chapter.end_x:
		finish()
	if p.y < -12.0 and not dying:
		_on_caught()

	sfx.chase = stalker.is_chasing() and not finished
	var it = nearest_interactable()
	hud.set_prompt("" if it == null or player.frozen else "[E]  " + it.get_prompt())
	if it != null and not player.frozen and Input.is_action_just_pressed("interact"):
		it.interact(player)


func nearest_interactable():
	var p: Vector3 = player.global_position
	var best = null
	var best_d := INF
	for n in get_tree().get_nodes_in_group("interactable"):
		if not n.enabled:
			continue
		var np: Vector3 = n.global_position
		var d := Vector2(np.x - p.x, np.z - p.z).length()
		if d < n.radius and absf(np.y - p.y) < n.reach_y and d < best_d:
			best = n
			best_d = d
	return best


func _update_camera(delta: float) -> void:
	var p: Vector3 = player.global_position
	var zi := maxi(active_zone, 0)
	for i in chapter.camera_zones.size():
		var z: Dictionary = chapter.camera_zones[i]
		if p.x >= z["x0"] and p.x < z["x1"]:
			zi = i
			break
	var zone: Dictionary = chapter.camera_zones[zi]
	# Fixed position; the view leans a little toward the player.
	var target: Vector3 = (zone["look"] as Vector3).lerp(p + Vector3(0, 0.8, 0), 0.3)
	if zi != active_zone:
		active_zone = zi
		cams[zi].make_current()
		_look = target
	else:
		_look = _look.lerp(target, 1.0 - exp(-4.0 * delta))
	cams[zi].look_at(_look)


func start_chase() -> void:
	chase_started = true
	stalker.global_position = chapter.chase_spawn
	stalker.start_chase()
	Game.sound.emit("slam", player.global_position)
	hud.show_hint("The door bangs behind you. Bells, coming fast. RUN!", 3.5)


func finish() -> void:
	finished = true
	player.frozen = true
	stalker.active = false
	hud.set_prompt("")
	hud.outro("End of Chapter 1", "The radio hums somewhere below the waterline...\nThanks for playing this prototype.")


func _on_caught() -> void:
	if dying or finished:
		return
	dying = true
	player.frozen = true
	stalker.active = false
	Game.sound.emit("caught", player.global_position)
	await hud.fade(1.0, 0.6)
	respawn()
	await get_tree().create_timer(0.4).timeout
	await hud.fade(0.0, 0.8)
	dying = false


func respawn() -> void:
	player.respawn(checkpoint)
	stalker.reset_to(chapter.stalker_spawn)
	chase_started = false
	_update_camera(0.0)
