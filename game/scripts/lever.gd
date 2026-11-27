extends Node2D
## A rusty lever on a post. Pull it with [grab]. It works the garden gate, but
## the screech carries a long way.

const LB := preload("res://scripts/level_builder.gd")
const M := 64.0

signal pulled

var done := false
var _handle: Node2D


func _ready() -> void:
	LB.rect(self, -0.08, 0.0, 0.08, 1.1, LB.BLACK, false)
	LB.rect(self, -0.16, 1.0, 0.16, 1.2, LB.BLACK, false)
	_handle = Node2D.new()
	_handle.position = LB.px(0, 1.1)
	_handle.rotation = -0.6
	add_child(_handle)
	LB.polygon(_handle, [Vector2(-0.025, 0.0), Vector2(0.025, 0.0), Vector2(0.025, 0.75), Vector2(-0.025, 0.75)])
	var knob := Polygon2D.new()
	knob.polygon = LB.ellipse(Vector2(0, -0.75 * M), 0.07 * M, 0.07 * M)
	knob.color = LB.BLACK
	_handle.add_child(knob)


func pull() -> void:
	if done:
		return
	done = true
	var tw := create_tween()
	tw.tween_property(_handle, "rotation", 0.7, 0.5).set_trans(Tween.TRANS_BACK)
	Game.sound.emit("lever", global_position)
	Game.noise.emit(global_position, 24.0 * M)
	pulled.emit()


func reset() -> void:
	done = false
	_handle.rotation = -0.6
