extends Node2D
## The Bellhop: an over-tall, faceless porter with arms to its knees.
## Once it is after you it never stops, but it can't climb higher than
## STEP_UP and it won't cross a gap. A small bell at its belt rings as it runs.

const LB := preload("res://scripts/level_builder.gd")
const M := 64.0

enum State { HIDDEN, EMERGE, CHASE }

const SPEED := 4.4 * M
const STEP_UP := 1.5 * M
const DROP_MAX := 1.5 * M
const CATCH := 0.8 * M
const EMERGE_TIME := 0.6

var state: State = State.HIDDEN
var target_player = null
var facing := -1.0

var _emerge_t := 0.0
var _anim_t := 0.0
var _moving := false
var _tinkle_t := 0.0
var _rig: Node2D
var _head: Node2D
var _arm_back: Array
var _arm_front: Array
var _leg_back: Array
var _leg_front: Array
var _tinkle: AudioStreamPlayer2D


func _ready() -> void:
	_build_rig()
	_tinkle = AudioStreamPlayer2D.new()
	_tinkle.max_distance = 2500.0
	add_child(_tinkle)


func set_tinkle(stream: AudioStream) -> void:
	_tinkle.stream = stream


func hide_at(pos: Vector2) -> void:
	global_position = pos
	state = State.HIDDEN
	visible = false


func emerge() -> void:
	state = State.EMERGE
	visible = true
	_emerge_t = 0.0
	modulate = Color(0.35, 0.35, 0.35)
	Game.sound.emit("slam", global_position)


## Place it already chasing (used when respawning past the gap).
func wait_at(pos: Vector2) -> void:
	global_position = pos
	state = State.CHASE
	visible = true
	modulate = Color.WHITE


func is_chasing() -> bool:
	return state != State.HIDDEN


func _physics_process(delta: float) -> void:
	_moving = false
	match state:
		State.HIDDEN:
			return
		State.EMERGE:
			# Steps out of the doorway (behind the lane) into the dark.
			_emerge_t += delta
			var u := clampf(_emerge_t / EMERGE_TIME, 0.0, 1.0)
			modulate = Color(0.35, 0.35, 0.35).lerp(Color.WHITE, u)
			if target_player != null:
				facing = signf(target_player.global_position.x - global_position.x)
			if _emerge_t >= EMERGE_TIME:
				state = State.CHASE
		State.CHASE:
			_chase(delta)
	_animate(delta)


func _chase(delta: float) -> void:
	if target_player == null:
		return
	var p: Vector2 = target_player.global_position
	var dx := p.x - global_position.x
	if absf(dx) > 0.3 * M:
		facing = signf(dx)
		var nx := global_position.x + facing * SPEED * delta
		var gy = _ground_at(nx)
		if gy != null and global_position.y - gy <= STEP_UP and gy - global_position.y <= DROP_MAX:
			global_position.x = nx
			global_position.y = move_toward(global_position.y, gy, 9.0 * M * delta)
			_moving = true
	if not target_player.dead and absf(dx) < CATCH and absf(p.y - global_position.y) < 1.6 * M:
		target_player.die("caught")


## Pixel y of the ground at x, or null if there is none (a gap).
func _ground_at(x: float):
	var from := Vector2(x, global_position.y - 3.0 * M)
	var q := PhysicsRayQueryParameters2D.create(from, Vector2(x, global_position.y + 3.5 * M))
	q.hit_from_inside = true
	if target_player != null:
		q.exclude = [target_player.get_rid()]
	var hit := get_world_2d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return null
	if (hit.normal as Vector2) == Vector2.ZERO:
		return from.y  # Inside a wall: far too high.
	return (hit.position as Vector2).y


func _animate(delta: float) -> void:
	_anim_t += delta
	_rig.scale.x = facing
	var k := 1.0 - exp(-10.0 * delta)
	if _moving:
		var ph := _anim_t * 9.0
		var s := sin(ph)
		_pose(_leg_back, -s * 0.8, 0.2 + maxf(0.0, cos(ph)) * 1.0, k)
		_pose(_leg_front, s * 0.8, 0.2 + maxf(0.0, -cos(ph)) * 1.0, k)
		_pose(_arm_back, -1.2 + s * 0.25, -0.2, k)
		_pose(_arm_front, -1.3 - s * 0.25, -0.2, k)
		_rig.position.y = -absf(cos(ph)) * 0.08 * M
		_head.rotation = lerpf(_head.rotation, 0.15, k)
		_tinkle_t -= delta
		if _tinkle_t <= 0.0 and _tinkle.stream != null:
			_tinkle_t = 0.32
			Game.sound.emit("monster_step", global_position)
			_tinkle.pitch_scale = randf_range(0.9, 1.1)
			_tinkle.play()
	else:
		_pose(_leg_back, 0.0, 0.05, k)
		_pose(_leg_front, 0.0, 0.05, k)
		_pose(_arm_back, 0.05 + sin(_anim_t * 1.3) * 0.08, -0.1, k)
		_pose(_arm_front, -0.05 - sin(_anim_t * 1.3) * 0.08, -0.1, k)
		_rig.position.y = 0.0
		# Standing still, it tilts its blank head, listening.
		_head.rotation = lerpf(_head.rotation, sin(_anim_t * 1.1) * 0.45, k * 0.5)


func _pose(limb: Array, a: float, b: float, k: float) -> void:
	(limb[0] as Node2D).rotation = lerpf((limb[0] as Node2D).rotation, a, k)
	(limb[1] as Node2D).rotation = lerpf((limb[1] as Node2D).rotation, b, k)


func _build_rig() -> void:
	# Side-on silhouette: stooped, long-coated, a narrow elongated head under
	# a small pillbox hat, and arms that hang to its knees.
	_rig = Node2D.new()
	LB.rim_group(self).add_child(_rig)
	_arm_back = LB.limb(_rig, Vector2(-2, -1.98 * M), 0.66 * M, 0.62 * M, 0.085 * M)
	_leg_back = LB.limb(_rig, Vector2(-2, -1.12 * M), 0.58 * M, 0.55 * M, 0.1 * M)
	LB.polygon(_rig, [Vector2(-0.2, 2.06), Vector2(0.14, 2.08), Vector2(0.2, 1.9), Vector2(0.15, 1.45),
		Vector2(0.27, 0.95), Vector2(0.05, 1.0), Vector2(-0.3, 0.92), Vector2(-0.17, 1.45), Vector2(-0.24, 1.9)])
	var bell := Polygon2D.new()
	bell.polygon = LB.ellipse(Vector2(0.17, -1.1) * M, 0.065 * M, 0.07 * M)
	bell.color = LB.BLACK
	_rig.add_child(bell)
	LB.polygon(_rig, [Vector2(0.0, 2.25), Vector2(0.08, 2.25), Vector2(0.09, 2.04), Vector2(-0.04, 2.04)])
	_head = Node2D.new()
	_head.position = Vector2(0.05 * M, -2.22 * M)
	_rig.add_child(_head)
	var skull := Polygon2D.new()
	skull.polygon = LB.ellipse(Vector2(0.02 * M, -0.22 * M), 0.13 * M, 0.25 * M, 22)
	skull.color = LB.BLACK
	_head.add_child(skull)
	var hat := LB.polygon(_head, [Vector2(-0.12, 0.5), Vector2(0.13, 0.52), Vector2(0.14, 0.38), Vector2(-0.13, 0.36)])
	hat.rotation = -0.15
	_leg_front = LB.limb(_rig, Vector2(2, -1.12 * M), 0.58 * M, 0.55 * M, 0.1 * M)
	_arm_front = LB.limb(_rig, Vector2(2, -1.98 * M), 0.66 * M, 0.62 * M, 0.085 * M)
	for arm in [_arm_back, _arm_front]:
		for f in 3:  # Long thin fingers.
			var finger := Polygon2D.new()
			var fx := (f - 1) * 3.0
			finger.polygon = PackedVector2Array([Vector2(fx - 1, 0.6 * M), Vector2(fx + 1, 0.6 * M), Vector2(fx + 2.0, 0.8 * M), Vector2(fx, 0.8 * M)])
			finger.color = LB.BLACK
			(arm[1] as Node2D).add_child(finger)
