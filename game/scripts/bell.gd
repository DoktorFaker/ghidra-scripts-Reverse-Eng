extends "res://scripts/interactable.gd"
## A reception desk bell. Ringing it makes a very loud noise at the desk,
## which lures anything that hunts by sound away from you.

const LB := preload("res://scripts/level_builder.gd")
const NOISE := 30.0
const COOLDOWN := 3.0

var _cool := 0.0


func _ready() -> void:
	super()
	prompt = "Ring the service bell"
	radius = 1.7
	reach_y = 1.3
	var brass := Color(0.8, 0.62, 0.28)
	add_child(LB.mesh(LB.cylinder(0.1, 0.03), Vector3(0, 0.015, 0), Color(0.15, 0.1, 0.06)))
	var dome := SphereMesh.new()
	dome.radius = 0.08
	dome.height = 0.08
	dome.is_hemisphere = true
	add_child(LB.mesh(dome, Vector3(0, 0.03, 0), brass, Vector3.ONE, brass * 0.25))
	add_child(LB.mesh(LB.cylinder(0.012, 0.04), Vector3(0, 0.12, 0), brass))


func _process(delta: float) -> void:
	_cool = maxf(0.0, _cool - delta)
	enabled = _cool <= 0.0


func interact(_player) -> void:
	if _cool > 0.0:
		return
	_cool = COOLDOWN
	Game.sound.emit("bell", global_position)
	Game.make_noise(global_position, NOISE)
