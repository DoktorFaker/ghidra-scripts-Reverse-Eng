extends Node2D
## A crow pecking at the ground. When Pell comes close it caws and flaps away.

const LB := preload("res://scripts/level_builder.gd")
const M := 64.0

var player = null
var flying := false
var _v := Vector2.ZERO
var _t := 0.0
var _peck := 0.0
var _wing: Node2D
var _body: Node2D


func _ready() -> void:
	_body = Node2D.new()
	add_child(_body)
	LB.polygon(_body, [Vector2(-0.2, 0.18), Vector2(-0.02, 0.3), Vector2(0.12, 0.26), Vector2(0.17, 0.2),
		Vector2(0.1, 0.12), Vector2(-0.05, 0.08), Vector2(-0.26, 0.14)])
	var head := Polygon2D.new()
	head.polygon = LB.ellipse(LB.px(0.14, 0.3), 0.06 * M, 0.055 * M)
	head.color = LB.BLACK
	_body.add_child(head)
	LB.polygon(_body, [Vector2(0.19, 0.32), Vector2(0.29, 0.29), Vector2(0.19, 0.28)])  # Beak.
	LB.polygon(_body, [Vector2(-0.01, 0.09), Vector2(0.0, 0.0), Vector2(0.02, 0.09)])
	LB.polygon(_body, [Vector2(0.04, 0.09), Vector2(0.05, 0.0), Vector2(0.07, 0.09)])
	_wing = Node2D.new()
	_wing.position = LB.px(0.0, 0.22)
	_body.add_child(_wing)
	LB.polygon(_wing, [Vector2(0.06, 0.0), Vector2(-0.3, 0.06), Vector2(-0.18, -0.03)])
	_t = randf() * 10.0


func _process(delta: float) -> void:
	_t += delta
	if not flying:
		_peck -= delta
		if _peck <= 0.0:
			_peck = randf_range(0.6, 2.2)
			_body.scale.x = -1.0 if randf() < 0.3 else 1.0
		_body.rotation = 0.35 if fmod(_t, 1.7) < 0.15 else 0.0
		if player != null and global_position.distance_to(player.global_position) < 4.5 * M:
			flying = true
			var away := signf(global_position.x - player.global_position.x)
			_v = Vector2(away * randf_range(3.0, 5.0), -randf_range(4.0, 6.0)) * M
			_body.scale.x = away
			Game.sound.emit("crow", global_position)
			Game.sound.emit("wings", global_position)
	else:
		_v.y -= 0.5 * M * delta
		position += _v * delta
		_body.rotation = -0.25
		_wing.scale.y = sin(_t * 28.0) * 1.6
		if position.y < -30.0 * M:
			queue_free()
