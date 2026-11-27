extends "res://scripts/interactable.gd"
## A door that slides up into the frame. Can need a key, and "heavy" doors
## take time to heave open while making a lot of noise.

const LB := preload("res://scripts/level_builder.gd")

var key_id := ""
var heavy := false
var heavy_time := 1.2
var locked_text := "It's locked."
var size := Vector3(0.2, 2.6, 2.0)
var color := Color(0.3, 0.2, 0.12)
var is_open := false

var _opening := false
var _slab: StaticBody3D
var _col: CollisionShape3D


func setup(p_size: Vector3, p_color: Color, p_key: String = "", p_heavy: bool = false, p_locked_text: String = "") -> void:
	size = p_size
	color = p_color
	key_id = p_key
	heavy = p_heavy
	if p_locked_text != "":
		locked_text = p_locked_text
	radius = 1.8
	reach_y = 2.0
	prompt = "Heave the heavy door open" if heavy else "Open the door"


func _ready() -> void:
	super()
	_slab = StaticBody3D.new()
	_slab.position.y = size.y * 0.5
	add_child(_slab)
	_col = CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	_col.shape = sh
	_slab.add_child(_col)
	_slab.add_child(LB.mesh(BoxMesh.new(), Vector3.ZERO, color, size))
	var brass := Color(0.75, 0.58, 0.25)
	for s in [-1.0, 1.0]:
		_slab.add_child(LB.mesh(BoxMesh.new(), Vector3((size.x * 0.5 + 0.03) * s, 0.0, size.z * 0.35),
			brass, Vector3(0.05, 0.08, 0.18)))
	if key_id != "":
		# Little red "staff only" plate.
		_slab.add_child(LB.mesh(BoxMesh.new(), Vector3(-size.x * 0.5 - 0.02, 0.55, 0), Color(0.5, 0.05, 0.05),
			Vector3(0.02, 0.18, 0.6), Color(0.35, 0.02, 0.02)))


func get_prompt() -> String:
	if key_id != "" and not Game.has_item(key_id):
		return "Try the door"
	return prompt


func interact(_player) -> void:
	if is_open or _opening:
		return
	if key_id != "" and not Game.has_item(key_id):
		Game.message.emit(locked_text)
		return
	_opening = true
	enabled = false
	if heavy:
		Game.message.emit("It's heavy... come on, come on...")
		Game.sound.emit("heavy_door", global_position)
		Game.make_noise(global_position, 14.0)
		await get_tree().create_timer(heavy_time).timeout
		if not is_inside_tree():
			return
	else:
		Game.sound.emit("door", global_position)
		Game.make_noise(global_position, 7.0)
	open()


func open() -> void:
	is_open = true
	_opening = false
	enabled = false
	var tw := create_tween()
	tw.tween_property(_slab, "position:y", size.y * 1.5 - 0.15, 0.45)
	tw.tween_callback(func() -> void: _col.disabled = true)
