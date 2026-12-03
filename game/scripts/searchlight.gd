extends Node2D
## A sweeping lamp on a pole. If its beam falls on Pell with nothing in
## between, the alarm goes off. Hide behind cover while it passes.

const LB := preload("res://scripts/level_builder.gd")
const M := 64.0

signal spotted

var x_min := 63.5 * M
var x_max := 89.5 * M
var ground_y := 0.0
var period := 11.0
var half_angle_deg := 10.0
var player = null
var paused := false
var aim_x := 63.5 * M
var alarm := false

var _t := 0.0
var _beam: Polygon2D
var _pool: Polygon2D


func _ready() -> void:
	_beam = Polygon2D.new()
	_beam.material = LB.additive()
	_beam.z_index = 5
	add_child(_beam)
	_pool = Polygon2D.new()
	_pool.material = LB.additive()
	_pool.z_index = 5
	add_child(_pool)
	var head := Polygon2D.new()
	head.polygon = PackedVector2Array([Vector2(-20, -12), Vector2(20, -12), Vector2(14, 14), Vector2(-14, 14)])
	head.color = LB.BLACK
	head.z_index = 6
	add_child(head)
	_set_alarm(false)


func reset() -> void:
	_t = 0.0
	_set_alarm(false)


func aim_point() -> Vector2:
	return Vector2(aim_x, ground_y)


func _physics_process(delta: float) -> void:
	if not paused and not alarm:
		_t += delta
		aim_x = lerpf(x_min, x_max, 0.5 - 0.5 * cos(TAU * _t / period))
	_update_visual()
	if not alarm and player != null and not player.dead and is_lit(player.global_position + Vector2(0, -0.75 * M)):
		_set_alarm(true)
		Game.sound.emit("alarm", global_position)
		spotted.emit()


## True when `p` is inside the beam and nothing blocks the lamp's view of it.
func is_lit(p: Vector2) -> bool:
	var origin := global_position
	var dir := aim_point() - origin
	if absf(dir.angle_to(p - origin)) > deg_to_rad(half_angle_deg):
		return false
	if (p - origin).length() > dir.length() * 1.1:
		return false  # Past where the beam reaches the ground.
	var q := PhysicsRayQueryParameters2D.create(origin, p)
	if player != null:
		q.exclude = [player.get_rid()]
	return get_world_2d().direct_space_state.intersect_ray(q).is_empty()


func _update_visual() -> void:
	var a := aim_point() - global_position
	var spread := tan(deg_to_rad(half_angle_deg))
	var perp := Vector2(-a.y, a.x).normalized() * a.length() * spread
	var p1 := a + perp
	var p2 := a - perp
	if p1.x < p2.x:
		var tmp := p1
		p1 = p2
		p2 = tmp
	_beam.polygon = PackedVector2Array([Vector2(-6, 0), Vector2(6, 0), p1, p2])
	var w := absf(perp.x) + a.length() * spread * 0.6
	_pool.polygon = LB.ellipse(a, w, 0.18 * M, 20)


func _set_alarm(on: bool) -> void:
	alarm = on
	_beam.color = Color(0.9, 0.3, 0.25, 0.3) if on else Color(1.0, 1.0, 0.95, 0.16)
	_pool.color = Color(0.9, 0.3, 0.25, 0.25) if on else Color(1.0, 1.0, 0.95, 0.12)
