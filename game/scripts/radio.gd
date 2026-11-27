extends Node3D
## The humming radio that guides Pell. It always waits a little further on.

const LB := preload("res://scripts/level_builder.gd")

var _light: OmniLight3D
var _t := 0.0


func _ready() -> void:
	add_child(LB.mesh(BoxMesh.new(), Vector3(0, 0.16, 0), Color(0.35, 0.22, 0.12), Vector3(0.5, 0.32, 0.22)))
	add_child(LB.mesh(BoxMesh.new(), Vector3(-0.1, 0.16, 0.112), Color(0.08, 0.07, 0.06), Vector3(0.2, 0.2, 0.01)))
	add_child(LB.mesh(BoxMesh.new(), Vector3(0.13, 0.2, 0.112), Color(0.3, 0.9, 0.5),
		Vector3(0.14, 0.07, 0.01), Color(0.2, 0.9, 0.45)))
	var antenna := LB.mesh(LB.cylinder(0.008, 0.5), Vector3(0.15, 0.5, 0), Color(0.6, 0.6, 0.6))
	antenna.rotation.z = -0.4
	add_child(antenna)
	_light = OmniLight3D.new()
	_light.position = Vector3(0, 0.4, 0.3)
	_light.light_color = Color(0.4, 1.0, 0.6)
	_light.light_energy = 0.8
	_light.omni_range = 3.0
	add_child(_light)


func _process(delta: float) -> void:
	_t += delta
	_light.light_energy = 0.6 + 0.25 * sin(_t * 5.0) + randf() * 0.15


func move_to(p: Vector3) -> void:
	global_position = p
	_t = 0.0
