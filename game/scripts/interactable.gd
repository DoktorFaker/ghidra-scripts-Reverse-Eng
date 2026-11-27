extends Node3D
## Base for things the player can use with [E]. The main scene finds the
## nearest enabled one within `radius` (flat distance) and `reach_y` (height).

var prompt := "Interact"
var radius := 1.5
var reach_y := 1.3
var enabled := true


func _ready() -> void:
	add_to_group("interactable")


func get_prompt() -> String:
	return prompt


func interact(_player) -> void:
	pass
