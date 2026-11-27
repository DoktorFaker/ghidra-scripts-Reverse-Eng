extends "res://scripts/interactable.gd"
## A glinting item (a key) that goes into the inventory.

const LB := preload("res://scripts/level_builder.gd")

var item_id := ""
var item_label := ""
var _base_y := 0.0
var _t := 0.0


func setup(id: String, label: String) -> void:
	item_id = id
	item_label = label
	prompt = "Take the " + label.to_lower()
	radius = 1.3
	reach_y = 1.2


func _ready() -> void:
	super()
	_base_y = position.y
	var gold := Color(0.95, 0.75, 0.3)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.05
	ring.outer_radius = 0.09
	var r := LB.mesh(ring, Vector3(-0.12, 0, 0), gold, Vector3.ONE, gold * 0.5)
	r.rotation.x = PI * 0.5
	add_child(r)
	add_child(LB.mesh(BoxMesh.new(), Vector3(0.06, 0, 0), gold, Vector3(0.22, 0.04, 0.03), gold * 0.5))
	add_child(LB.mesh(BoxMesh.new(), Vector3(0.15, -0.04, 0), gold, Vector3(0.03, 0.06, 0.03), gold * 0.5))
	var glow := OmniLight3D.new()
	glow.light_color = gold
	glow.light_energy = 0.8
	glow.omni_range = 1.6
	add_child(glow)


func _process(delta: float) -> void:
	_t += delta
	rotation.y += delta * 1.6
	position.y = _base_y + sin(_t * 2.0) * 0.05


func interact(_player) -> void:
	Game.give_item(item_id, item_label)
	Game.sound.emit("pickup", global_position)
	remove_from_group("interactable")
	queue_free()
