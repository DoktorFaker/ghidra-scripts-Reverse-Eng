extends Node2D
## The Liquidator: a figure in a hooded protective suit and gas mask who walks
## the park with a torch. He hunts by sight. If his torch beam falls on Pell
## while Pell isn't hidden, he shouts and runs at Pell. Loud noises bring him
## over to look. Hiding in a bush is the only way to shake him off.
## (The file keeps its old name; it began life as the hotel's gardener.)

const LB := preload("res://scripts/level_builder.gd")
const M := 64.0

enum State { PATROL, WAIT, INVESTIGATE, LOOK, ALERT, CHASE }

const WALK := 1.25 * M
const HURRY := 2.2 * M
const RUN := 4.1 * M
const CATCH := 0.75 * M
const SIGHT := 6.0 * M
const FOV_DEG := 30.0
const STEP_UP := 1.0 * M
const DROP_MAX := 1.2 * M

var patrol_a := 0.0
var patrol_b := 0.0
var target_player = null
var active := true
var facing := -1.0
var state: State = State.PATROL
var spawn := Vector2.ZERO

var _goal_x := 0.0
var _timer := 0.0
var _last_seen_x := 0.0
var _anim_t := 0.0
var _step_t := 0.0
var _moving := false
var _speed := 0.0
var _rig: Node2D
var _head: Node2D
var _leg_back: Array
var _leg_front: Array
var _arm_lamp: Array
var _arm_back: Array
var _beam: Polygon2D
var _glow: Sprite2D
var _lantern: Node2D


func _ready() -> void:
	_build()
	Game.noise.connect(_on_noise)


func reset() -> void:
	global_position = spawn
	state = State.PATROL
	facing = -1.0
	_goal_x = patrol_a
	active = true


func is_chasing() -> bool:
	return state == State.CHASE or state == State.ALERT


func _on_noise(pos: Vector2, radius: float) -> void:
	if not active or state == State.CHASE or state == State.ALERT:
		return
	if pos.distance_to(global_position) < radius:
		state = State.INVESTIGATE
		_goal_x = clampf(pos.x, patrol_a - 3.0 * M, patrol_b + 1.0 * M)


func _physics_process(delta: float) -> void:
	_moving = false
	_speed = 0.0
	if not active:
		_animate(delta)
		return
	match state:
		State.PATROL:
			_walk_to(_goal_x, WALK, delta)
			if absf(global_position.x - _goal_x) < 4.0:
				state = State.WAIT
				_timer = 2.4
		State.WAIT:
			_timer -= delta
			if _timer <= 0.0:
				_goal_x = patrol_b if _goal_x == patrol_a else patrol_a
				state = State.PATROL
		State.INVESTIGATE:
			_walk_to(_goal_x, HURRY, delta)
			if absf(global_position.x - _goal_x) < 6.0 or not _moving:
				state = State.LOOK
				_timer = 3.2
		State.LOOK:
			# Swings the lantern this way and that.
			_timer -= delta
			if int(_timer * 0.8) % 2 == 0:
				facing = -facing if _timer > 0.0 and fmod(_timer, 1.25) < delta else facing
			if _timer <= 0.0:
				_goal_x = patrol_a if absf(global_position.x - patrol_a) > absf(global_position.x - patrol_b) else patrol_b
				state = State.PATROL
		State.ALERT:
			_timer -= delta
			if _timer <= 0.0:
				state = State.CHASE
		State.CHASE:
			if target_player != null:
				var p: Vector2 = target_player.global_position
				if target_player.is_hidden and absf(p.x - global_position.x) > 1.5 * M:
					# Lost in the bushes: go and look where Pell was last seen.
					state = State.INVESTIGATE
					_goal_x = _last_seen_x
				elif absf(p.x - global_position.x) > 15.0 * M or target_player.dead:
					state = State.PATROL
				else:
					_last_seen_x = p.x
					_walk_to(p.x, RUN, delta)
	if state != State.CHASE and state != State.ALERT and _sees_player():
		state = State.ALERT
		_timer = 0.55
		_last_seen_x = target_player.global_position.x
		facing = signf(target_player.global_position.x - global_position.x)
		Game.sound.emit("alert", global_position)
	_check_catch()
	_animate(delta)


func _walk_to(x: float, speed: float, delta: float) -> void:
	var dx := x - global_position.x
	if absf(dx) < 2.0:
		return
	facing = signf(dx)
	var nx := global_position.x + facing * minf(speed * delta, absf(dx))
	var gy = _ground_at(nx)
	if gy == null or global_position.y - gy > STEP_UP or gy - global_position.y > DROP_MAX:
		return
	global_position.x = nx
	global_position.y = move_toward(global_position.y, gy, 8.0 * M * delta)
	_moving = true
	_speed = speed


func lantern_pos() -> Vector2:
	return _lantern.global_position


## True when Pell is in the lantern light, not hidden, with a clear view.
func _sees_player() -> bool:
	if target_player == null or target_player.dead or target_player.is_hidden:
		return false
	var eye := lantern_pos()
	var to: Vector2 = target_player.global_position + Vector2(0, -0.6 * M) - eye
	if to.length() > SIGHT or to.x * facing <= 0.0:
		return false
	var look := Vector2(facing, 0.22).normalized()
	if absf(look.angle_to(to)) > deg_to_rad(FOV_DEG):
		return false
	var q := PhysicsRayQueryParameters2D.create(eye, eye + to)
	q.exclude = [target_player.get_rid()]
	return get_world_2d().direct_space_state.intersect_ray(q).is_empty()


func _check_catch() -> void:
	if target_player == null or target_player.dead or target_player.is_hidden:
		return
	var d: Vector2 = target_player.global_position - global_position
	if absf(d.x) < CATCH and absf(d.y) < 1.6 * M:
		target_player.die("caught")


func _ground_at(x: float):
	var from := Vector2(x, global_position.y - 3.0 * M)
	var q := PhysicsRayQueryParameters2D.create(from, Vector2(x, global_position.y + 3.0 * M))
	q.hit_from_inside = true
	if target_player != null:
		q.exclude = [target_player.get_rid()]
	var hit := get_world_2d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return null
	if (hit.normal as Vector2) == Vector2.ZERO:
		return from.y
	return (hit.position as Vector2).y


func _animate(delta: float) -> void:
	_anim_t += delta
	_rig.scale.x = facing
	var k := 1.0 - exp(-12.0 * delta)
	var running := _speed > 3.0 * M
	if _moving:
		var rate := 13.0 if running else 4.5
		var ph := _anim_t * rate
		var amp := 0.85 if running else 0.4
		_pose(_leg_back, -sin(ph) * amp + 0.1, 0.35 + maxf(0.0, cos(ph)) * (1.1 if running else 0.5), k)
		_pose(_leg_front, sin(ph) * amp + 0.1, 0.35 + maxf(0.0, -cos(ph)) * (1.1 if running else 0.5), k)
		_pose(_arm_back, sin(ph) * (0.7 if running else 0.25), -0.5, k)
		_rig.position.y = -absf(cos(ph)) * (0.07 if running else 0.03) * M
		if state == State.CHASE:
			_pose(_arm_lamp, -1.6, -0.2, k)
		else:
			_pose(_arm_lamp, -1.05 + sin(ph) * 0.06, -0.35, k)
		_step_t -= delta
		if _step_t <= 0.0:
			_step_t = 0.28 if running else 0.55
			Game.sound.emit("gardener_step", global_position)
	else:
		_pose(_leg_back, 0.12, 0.35, k)
		_pose(_leg_front, 0.02, 0.35, k)
		_pose(_arm_back, 0.1 + sin(_anim_t * 1.4) * 0.05, -0.5, k)
		var raise := -1.9 if state == State.ALERT else (-1.2 + sin(_anim_t * 1.6) * 0.25 if state == State.LOOK else -1.05)
		_pose(_arm_lamp, raise, -0.3, k)
		_rig.position.y = 0.0
	_head.rotation = lerpf(_head.rotation, -0.35 if state == State.ALERT else sin(_anim_t * 0.9) * 0.12, k)
	# The lantern hangs straight down whatever the arm does, and its light points ahead.
	_lantern.global_rotation = 0.0
	var flick := 0.85 + randf() * 0.15
	_glow.modulate.a = 0.55 * flick
	var red := state == State.ALERT or state == State.CHASE
	_beam.color = Color(1.0, 0.55, 0.45, 0.2) if red else Color(1.0, 0.95, 0.8, 0.13 * flick)
	var dir := Vector2(1.0, 0.22).normalized()
	var spread := tan(deg_to_rad(FOV_DEG))
	var tip := dir * SIGHT
	var perp := Vector2(-dir.y, dir.x) * SIGHT * spread
	_beam.polygon = PackedVector2Array([Vector2(0, -4), Vector2(0, 4), tip + perp, tip - perp])


func _pose(limb: Array, a: float, b: float, k: float) -> void:
	(limb[0] as Node2D).rotation = lerpf((limb[0] as Node2D).rotation, a, k)
	(limb[1] as Node2D).rotation = lerpf((limb[1] as Node2D).rotation, b, k)


func _build() -> void:
	var group := LB.rim_group(self)
	_rig = Node2D.new()
	group.add_child(_rig)
	_arm_back = LB.limb(_rig, Vector2(-2, -1.62 * M), 0.42 * M, 0.38 * M, 0.09 * M)
	# A dosimeter in the other hand: a box with a probe on a cable.
	LB.polygon((_arm_back[1] as Node2D), [Vector2(-0.09, -0.36), Vector2(0.09, -0.36), Vector2(0.09, -0.52), Vector2(-0.09, -0.52)])
	LB.polygon((_arm_back[1] as Node2D), [Vector2(0.08, -0.4), Vector2(0.11, -0.4), Vector2(0.2, -0.68), Vector2(0.17, -0.68)])
	_leg_back = LB.limb(_rig, Vector2(-2, -0.95 * M), 0.5 * M, 0.47 * M, 0.11 * M)
	# Long patched coat over a hunched back.
	LB.polygon(_rig, [Vector2(0.12, 1.72), Vector2(0.22, 1.55), Vector2(0.24, 1.2), Vector2(0.3, 0.62),
		Vector2(0.0, 0.58), Vector2(-0.32, 0.6), Vector2(-0.3, 1.1), Vector2(-0.34, 1.55), Vector2(-0.18, 1.78), Vector2(0.0, 1.8)])
	_head = Node2D.new()
	_head.position = Vector2(0.2 * M, -1.78 * M)
	_rig.add_child(_head)
	var skull := Polygon2D.new()
	skull.polygon = LB.ellipse(Vector2(0.04 * M, -0.08 * M), 0.15 * M, 0.17 * M)
	skull.color = LB.BLACK
	_head.add_child(skull)
	# Suit hood pulled tight, and a gas mask: round goggle, hose and filter canister.
	LB.polygon(_head, [Vector2(-0.2, -0.12), Vector2(-0.22, 0.12), Vector2(-0.05, 0.26), Vector2(0.14, 0.22),
		Vector2(0.2, 0.06), Vector2(0.16, -0.18)])
	var goggle := Polygon2D.new()
	goggle.polygon = LB.ellipse(Vector2(0.15 * M, -0.03 * M), 0.055 * M, 0.06 * M)
	goggle.color = Color(0.35, 0.35, 0.34)
	_head.add_child(goggle)
	LB.polygon(_head, [Vector2(0.12, -0.12), Vector2(0.24, -0.16), Vector2(0.27, -0.3), Vector2(0.15, -0.3)])
	var canister := Polygon2D.new()
	canister.polygon = LB.ellipse(Vector2(0.22 * M, 0.32 * M), 0.08 * M, 0.1 * M)
	canister.color = LB.BLACK
	_head.add_child(canister)
	_leg_front = LB.limb(_rig, Vector2(2, -0.95 * M), 0.5 * M, 0.47 * M, 0.11 * M)
	_arm_lamp = LB.limb(_rig, Vector2(6, -1.62 * M), 0.42 * M, 0.38 * M, 0.09 * M)
	for leg in [_leg_back, _leg_front]:
		LB.polygon((leg[1] as Node2D), [Vector2(-0.06, -0.44), Vector2(0.16, -0.44), Vector2(0.17, -0.5), Vector2(-0.06, -0.5)])
	_lantern = Node2D.new()
	_lantern.position = Vector2(0, 0.42 * M)
	(_arm_lamp[1] as Node2D).add_child(_lantern)
	# A heavy torch held out in front.
	LB.polygon(_lantern, [Vector2(-0.05, -0.06), Vector2(0.18, -0.06), Vector2(0.18, -0.16), Vector2(-0.05, -0.16)])
	LB.polygon(_lantern, [Vector2(0.18, -0.03), Vector2(0.26, -0.01), Vector2(0.26, -0.21), Vector2(0.18, -0.19)], Color(0.9, 0.9, 0.85))
	# Light from the lantern sits outside the rim group so it isn't darkened.
	var light := Node2D.new()
	add_child(light)
	_beam = Polygon2D.new()
	_beam.material = LB.additive()
	light.add_child(_beam)
	_glow = LB.halo(light, Vector2.ZERO, 1.6 * M, Color(1.0, 0.95, 0.8, 0.55))
	set_process(true)


func _process(_delta: float) -> void:
	# Keep the light glued to the lantern, pointing the way he faces.
	var lp := lantern_pos() + Vector2(0, -0.16 * M)
	_glow.global_position = lp
	_beam.global_position = lp
	_beam.scale.x = facing
