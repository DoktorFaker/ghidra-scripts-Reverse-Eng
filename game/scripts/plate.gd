extends Node2D
## A pressure plate in the ground. Only something heavy (a crate) presses it.

const LB := preload("res://scripts/level_builder.gd")
const M := 64.0

signal changed(pressed: bool)

var width := 1.6 * M
var pressed := false
var _top: Polygon2D


func _ready() -> void:
	_top = Polygon2D.new()
	_top.polygon = PackedVector2Array([Vector2(-width * 0.5, -6), Vector2(width * 0.5, -6), Vector2(width * 0.5, 0), Vector2(-width * 0.5, 0)])
	_top.color = Color(0.16, 0.16, 0.16)
	add_child(_top)


func _physics_process(_delta: float) -> void:
	var now := false
	for c in get_tree().get_nodes_in_group("crate"):
		var cp: Vector2 = c.global_position
		if absf(cp.x - global_position.x) < width * 0.5 and cp.y > global_position.y - 0.8 * M:
			now = true
	if now != pressed:
		pressed = now
		changed.emit(now)
		Game.sound.emit("clunk", global_position)
	_top.position.y = lerpf(_top.position.y, 5.0 if pressed else 0.0, 0.3)
