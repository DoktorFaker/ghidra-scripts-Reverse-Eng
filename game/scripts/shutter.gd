extends AnimatableBody2D
## A heavy slatted shutter that rises while it is held open.

const LB := preload("res://scripts/level_builder.gd")
const M := 64.0

var size := Vector2(0.3, 3.2) * M
var lift := 2.4 * M
var open := false
var _closed_y := 0.0


func _ready() -> void:
	var cs := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = size
	cs.shape = sh
	add_child(cs)
	var h := size * 0.5
	var pg := Polygon2D.new()
	pg.polygon = PackedVector2Array([-h, Vector2(h.x, -h.y), h, Vector2(-h.x, h.y)])
	pg.color = LB.BLACK
	add_child(pg)
	# Slats: thin gaps of light through the shutter.
	for i in 8:
		var y := -h.y + (i + 0.5) * size.y / 8.0
		var gap := Polygon2D.new()
		gap.polygon = PackedVector2Array([Vector2(-h.x + 3, y), Vector2(h.x - 3, y), Vector2(h.x - 3, y + 2), Vector2(-h.x + 3, y + 2)])
		gap.color = Color(0.2, 0.2, 0.2)
		add_child(gap)
	_closed_y = position.y


func set_open(o: bool) -> void:
	if o != open:
		open = o
		Game.sound.emit("shutter", global_position)


func is_open() -> bool:
	return position.y < _closed_y - 1.3 * M


func _physics_process(delta: float) -> void:
	position.y = move_toward(position.y, _closed_y - (lift if open else 0.0), 1.6 * M * delta)
