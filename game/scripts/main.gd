extends Node2D
## Runs a chapter: the backdrop, follow camera, checkpoints, deaths,
## the chase and the ending.

const Chapter1 := preload("res://scripts/chapter1.gd")
const PlayerScript := preload("res://scripts/player.gd")
const BellhopScript := preload("res://scripts/bellhop.gd")
const HudScript := preload("res://scripts/hud.gd")
const SfxScript := preload("res://scripts/sfx.gd")
const LB := preload("res://scripts/level_builder.gd")
const M := 64.0

const SKY := """
shader_type canvas_item;
void fragment() {
	float glow = 1.0 - smoothstep(0.0, 0.95, distance(UV * vec2(1.0, 1.4), vec2(0.5, 0.3)));
	vec3 col = mix(vec3(0.2, 0.2, 0.19), vec3(0.86, 0.86, 0.82), glow);
	COLOR = vec4(col, 1.0);
}
"""

var chapter
var player
var bellhop
var hud
var sfx
var cam: Camera2D
var checkpoint_i := 0
var chase_started := false
var dying := false
var finished := false
var deaths := 0
var bike_chase_started := false

var _lead := 0.0


func _ready() -> void:
	_make_sky()
	chapter = Chapter1.new()
	chapter.name = "Chapter1"
	add_child(chapter)
	chapter.build()

	player = PlayerScript.new()
	player.name = "Player"
	player.z_index = 2
	chapter.lane.add_child(player)
	player.global_position = chapter.player_spawn
	player.hide_zones = chapter.hide_zones
	player.water_zones = chapter.water_zones
	player.surface_regions = chapter.surface_regions
	chapter.gardener.target_player = player
	for c in chapter.crows:
		c.player = player

	bellhop = BellhopScript.new()
	bellhop.name = "Bellhop"
	bellhop.z_index = 1
	bellhop.target_player = player
	chapter.lane.add_child(bellhop)
	bellhop.hide_at(chapter.bellhop_door)

	cam = Camera2D.new()
	add_child(cam)
	cam.make_current()
	_make_dust()
	_make_papers()
	_make_moon()

	hud = HudScript.new()
	add_child(hud)
	add_child(preload("res://scripts/touch_controls.gd").new())
	sfx = SfxScript.new()
	add_child(sfx)
	bellhop.set_tinkle(sfx.tinkle_wav)

	chapter.searchlight.player = player
	chapter.searchlight.ground_y = 0.0
	chapter.searchlight.spotted.connect(_on_spotted)
	Game.player_died.connect(_on_died)

	_update_camera(0.0, true)
	hud.intro("PAPER GIRL", "USSR  ·  April 1986")


func _make_sky() -> void:
	var layer := CanvasLayer.new()
	layer.layer = -100
	add_child(layer)
	var rect := ColorRect.new()
	var sh := Shader.new()
	sh.code = SKY
	var m := ShaderMaterial.new()
	m.shader = sh
	rect.material = m
	layer.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## The light source: a hazy moon low behind the hotel. It sits between the far
## and middle backdrop layers, so roofs, trees and figures cut it into the
## shafts of light drawn by the film pass (which aims its rays at this spot).
const MOON_SCREEN := Vector2(0.62, 0.1)
var _moon: Node2D


func _make_moon() -> void:
	_moon = Node2D.new()
	_moon.z_as_relative = false
	_moon.z_index = -33  # Behind the far town and the plant: they stand against it.
	cam.add_child(_moon)
	LB.halo(_moon, Vector2.ZERO, 9.0 * M, Color(1.0, 1.0, 0.96, 0.75))
	LB.halo(_moon, Vector2.ZERO, 3.2 * M, Color(1.0, 1.0, 0.97, 1.0))
	var disc := Polygon2D.new()
	disc.polygon = LB.ellipse(Vector2.ZERO, 1.05 * M, 1.05 * M, 40)
	disc.color = Color(0.97, 0.97, 0.94)
	_moon.add_child(disc)


func _place_moon() -> void:
	var view := get_viewport().get_visible_rect().size
	_moon.position = (MOON_SCREEN - Vector2(0.5, 0.5)) * view / cam.zoom
	_moon.scale = Vector2.ONE / cam.zoom


## Newspapers tumbling along on the wind: the town's last edition.
func _make_papers() -> void:
	var img := Image.create(14, 10, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.85, 0.85, 0.8, 1.0))
	for y in [3, 5, 7]:
		for x in range(2, 12):
			img.set_pixel(x, y, Color(0.6, 0.6, 0.57, 1.0))  # Lines of print.
	var tex := ImageTexture.create_from_image(img)
	var p := CPUParticles2D.new()
	p.texture = tex
	p.z_index = 6
	p.amount = 7
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(900, 300)
	p.position = Vector2(-500, 100)
	p.direction = Vector2(1, -0.15)
	p.spread = 25.0
	p.gravity = Vector2(0, 14)
	p.initial_velocity_min = 70.0
	p.initial_velocity_max = 150.0
	p.angular_velocity_min = -220.0
	p.angular_velocity_max = 220.0
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.4
	p.color = Color(1, 1, 1, 0.75)
	p.local_coords = false
	cam.add_child(p)


## Dust and ash drifting slowly through the air, in front of and behind Pell.
func _make_dust() -> void:
	for layer in [[-5, 0.55, 2.0, 60], [15, 0.9, 4.0, 18]]:
		var d := CPUParticles2D.new()
		d.z_index = layer[0]
		d.amount = layer[3]
		d.lifetime = 9.0
		d.preprocess = 9.0
		d.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		d.emission_rect_extents = Vector2(1100, 600)
		d.direction = Vector2(1, 0.4)
		d.spread = 40.0
		d.gravity = Vector2(0, 4)
		d.initial_velocity_min = 6.0
		d.initial_velocity_max = 22.0
		d.scale_amount_min = layer[2] * 0.5
		d.scale_amount_max = layer[2]
		d.color = Color(0.8, 0.8, 0.78, layer[1] * 0.5)
		d.local_coords = false
		cam.add_child(d)


func _physics_process(_delta: float) -> void:
	var p: Vector2 = player.global_position
	while checkpoint_i + 1 < chapter.checkpoints.size() and p.x >= chapter.checkpoints[checkpoint_i + 1]["x"]:
		checkpoint_i += 1
	if not chase_started and not finished and p.x > chapter.chase_trigger_x and checkpoint_i < chapter.after_pit_checkpoint:
		chase_started = true
		bellhop.emerge()
	# Taking the bike wakes the Bellhop again, right behind Pell.
	if not bike_chase_started and player.bike != null and checkpoint_i == chapter.bike_checkpoint:
		bike_chase_started = true
		bellhop.hide_at(chapter.bike_chase_spawn)
		bellhop.emerge()
	# The lever.
	if not player.dead and not player.frozen and Input.is_action_just_pressed("grab") and not chapter.lever.done:
		if absf(p.x - chapter.lever.global_position.x) < 0.9 * M and absf(p.y - chapter.lever.global_position.y) < 1.0 * M:
			chapter.lever.pull()
	if not player.dead:
		for z in chapter.death_zones:
			if (z as Rect2).has_point(p):
				player.die("drowned")
		if p.y > 12.0 * M:
			player.die("fell")
	if not finished and p.x > chapter.end_x:
		_finish()
	var near_bellhop: bool = bellhop.is_chasing() and absf(bellhop.global_position.x - p.x) < 25.0 * M
	sfx.chase = (near_bellhop or chapter.gardener.is_chasing()) and not finished and not player.dead


func _process(delta: float) -> void:
	_update_camera(delta, false)
	_place_moon()


func _zone() -> Dictionary:
	var x: float = player.global_position.x / M
	for z in chapter.camera_zones:
		if x >= z["x0"] and x < z["x1"]:
			return z
	return chapter.camera_zones[0]


func _update_camera(delta: float, snap: bool) -> void:
	var z := _zone()
	var p: Vector2 = player.global_position
	var lead_target: float = player.facing * float(z["lead"]) * M
	var target := p + Vector2(_lead, -float(z["lift"]) * M)
	var zoom := Vector2.ONE * float(z["zoom"])
	if snap:
		_lead = lead_target
		cam.position = p + Vector2(_lead, -float(z["lift"]) * M)
		cam.zoom = zoom
		return
	_lead = lerpf(_lead, lead_target, 1.0 - exp(-1.5 * delta))
	cam.position = cam.position.lerp(target, 1.0 - exp(-5.0 * delta))
	cam.zoom = cam.zoom.lerp(zoom, 1.0 - exp(-1.5 * delta))


func _on_spotted() -> void:
	player.frozen = true
	await get_tree().create_timer(0.5).timeout
	player.die("spotted")


func _on_died(cause: String) -> void:
	if dying or finished:
		return
	dying = true
	deaths += 1
	Game.sound.emit(cause, player.global_position)
	await get_tree().create_timer(1.1).timeout
	await hud.fade(1.0, 0.4)
	respawn()
	await get_tree().create_timer(0.3).timeout
	await hud.fade(0.0, 0.5)
	dying = false


func respawn() -> void:
	player.respawn(chapter.checkpoints[checkpoint_i]["pos"])
	chapter.searchlight.reset()
	chapter.gardener.reset()
	chase_started = checkpoint_i >= chapter.after_pit_checkpoint
	bike_chase_started = checkpoint_i > chapter.bike_checkpoint
	if checkpoint_i == chapter.after_pit_checkpoint:
		bellhop.wait_at(chapter.pit_edge)  # Still standing at the gap, watching.
	elif checkpoint_i >= chapter.after_ravine_checkpoint:
		bellhop.wait_at(chapter.ravine_edge)
	else:
		bellhop.hide_at(chapter.bellhop_door)
	if checkpoint_i >= chapter.after_ravine_checkpoint:
		chapter.reset_bike(LB.px(239.5, 0.0))
	else:
		chapter.reset_bike()
	_update_camera(0.0, true)


func _finish() -> void:
	finished = true
	player.frozen = true
	hud.outro("PAPER GIRL", "to be continued")
