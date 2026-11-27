extends CharacterBody3D
## A pursuer that cannot be fought. Chapter 1's is the Bellhop: tall, blind,
## and hunting by sound. Later chapters can reuse this script with `sight`
## enabled, different speeds, or hearing turned off.

const LB := preload("res://scripts/level_builder.gd")

enum State { PATROL, INVESTIGATE, LISTEN, CHASE }

const GRAVITY := 12.0
const HEIGHT := 2.2
const RADIUS := 0.45

var hearing := true
var sight := false
var sight_range := 10.0
var sight_fov := 80.0
var speed_patrol := 1.4
var speed_investigate := 2.8
var speed_chase := 4.3
var catch_radius := 1.1
var listen_time := 2.5

var state: State = State.PATROL
var patrol_points: Array[Vector3] = []
var target_player = null
var active := true

var _goal := Vector3.ZERO
var _patrol_i := 0
var _listen_t := 0.0
var _repath_t := 0.0
var _stuck_t := 0.0
var _last_pos := Vector3.ZERO
var _anim_t := 0.0
var _tinkle_t := 0.0
var _agent: NavigationAgent3D
var _vis: Node3D
var _head: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _tinkle: AudioStreamPlayer3D


func _ready() -> void:
	add_to_group("stalker")
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = RADIUS
	cap.height = HEIGHT
	cs.shape = cap
	cs.position.y = HEIGHT * 0.5
	add_child(cs)
	_agent = NavigationAgent3D.new()
	_agent.path_desired_distance = 0.6
	_agent.target_desired_distance = 0.8
	_agent.radius = RADIUS
	_agent.height = HEIGHT
	add_child(_agent)
	_build_visual()
	_tinkle = AudioStreamPlayer3D.new()
	_tinkle.unit_size = 4.0
	_tinkle.max_distance = 30.0
	_tinkle.position.y = 1.0
	add_child(_tinkle)
	Game.noise_made.connect(_on_noise)


## Its little brass bell rings as it walks, so you can hear it coming.
func set_tinkle(stream: AudioStream) -> void:
	_tinkle.stream = stream


func reset_to(pos: Vector3) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	state = State.PATROL
	active = true
	_patrol_i = 0
	if not patrol_points.is_empty():
		_set_goal(patrol_points[0])


func investigate(pos: Vector3) -> void:
	state = State.INVESTIGATE
	_set_goal(pos)


func start_chase() -> void:
	state = State.CHASE
	_repath_t = 0.0


func is_chasing() -> bool:
	return state == State.CHASE


func _on_noise(pos: Vector3, radius: float) -> void:
	if not hearing or not active or state == State.CHASE:
		return
	if global_position.distance_to(pos) <= radius:
		investigate(pos)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	var speed := 0.0
	if active:
		match state:
			State.PATROL:
				speed = speed_patrol
				if _reached():
					_next_patrol()
			State.INVESTIGATE:
				speed = speed_investigate
				if _reached():
					_begin_listen()
			State.LISTEN:
				_listen_t -= delta
				if _listen_t <= 0.0:
					_resume_patrol()
			State.CHASE:
				speed = speed_chase
				_repath_t -= delta
				if target_player != null:
					if target_player.hidden:
						_begin_listen()  # Lost the trail.
						speed = 0.0
					elif _repath_t <= 0.0:
						_repath_t = 0.2
						_set_goal(target_player.global_position)
		if sight and state != State.CHASE and _can_see_player():
			start_chase()
	var dir := _steer() if speed > 0.0 else Vector3.ZERO
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	move_and_slide()
	_check_stuck(delta, speed)
	_check_catch()
	_animate(delta, dir, speed)


func _set_goal(p: Vector3) -> void:
	_goal = p
	_agent.target_position = p


func _map_ready() -> bool:
	return NavigationServer3D.map_get_iteration_id(_agent.get_navigation_map()) != 0


func _reached() -> bool:
	var d := Vector2(_goal.x - global_position.x, _goal.z - global_position.z).length()
	if d < 0.8:
		return true
	return _map_ready() and _agent.is_navigation_finished()


func _steer() -> Vector3:
	var next: Vector3
	if _map_ready():
		if _agent.is_navigation_finished():
			return Vector3.ZERO
		next = _agent.get_next_path_position()
	else:
		next = _goal
	var to := next - global_position
	to.y = 0.0
	if to.length() < 0.05:
		return Vector3.ZERO
	return to.normalized()


func _next_patrol() -> void:
	if patrol_points.is_empty():
		return
	_patrol_i = (_patrol_i + 1) % patrol_points.size()
	_set_goal(patrol_points[_patrol_i])


func _resume_patrol() -> void:
	state = State.PATROL
	if patrol_points.is_empty():
		return
	var best := 0
	for i in patrol_points.size():
		if patrol_points[i].distance_to(global_position) < patrol_points[best].distance_to(global_position):
			best = i
	_patrol_i = best
	_set_goal(patrol_points[best])


func _begin_listen() -> void:
	state = State.LISTEN
	_listen_t = listen_time


func _check_stuck(delta: float, speed: float) -> void:
	if speed <= 0.0 or state == State.CHASE:
		_stuck_t = 0.0
		_last_pos = global_position
		return
	_stuck_t += delta
	if _stuck_t > 1.5:
		if global_position.distance_to(_last_pos) < 0.3:
			if state == State.PATROL:
				_next_patrol()
			else:
				_begin_listen()
		_stuck_t = 0.0
		_last_pos = global_position


func _check_catch() -> void:
	if not active or target_player == null or target_player.frozen or target_player.hidden:
		return
	var d: Vector3 = target_player.global_position - global_position
	if Vector2(d.x, d.z).length() < catch_radius and absf(d.y) < 1.6:
		Game.player_caught.emit()


func _can_see_player() -> bool:
	if target_player == null or target_player.hidden:
		return false
	var eye := global_position + Vector3.UP * 2.0
	var to: Vector3 = target_player.global_position + Vector3.UP * 0.6 - eye
	if to.length() > sight_range:
		return false
	var fwd := Vector3(sin(_vis.rotation.y), 0.0, cos(_vis.rotation.y))
	if fwd.angle_to(Vector3(to.x, 0.0, to.z)) > deg_to_rad(sight_fov * 0.5):
		return false
	var q := PhysicsRayQueryParameters3D.create(eye, eye + to, 0xFFFFFFFF, [get_rid(), target_player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _animate(delta: float, dir: Vector3, speed: float) -> void:
	_anim_t += delta
	if dir.length() > 0.1:
		_vis.rotation.y = lerp_angle(_vis.rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-6.0 * delta))
	var moving := speed > 0.1 and Vector2(velocity.x, velocity.z).length() > 0.2
	var cadence := 3.0 + speed * 1.5
	var swing := sin(_anim_t * cadence) * (0.3 if moving else 0.03)
	var k := 1.0 - exp(-8.0 * delta)
	if state == State.CHASE:
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -1.3 + swing * 0.3, k)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -1.3 - swing * 0.3, k)
	else:
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, swing, k)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -swing, k)
	var tilt := sin(_anim_t * 1.7) * 0.45 if state == State.LISTEN else 0.0
	_head.rotation.z = lerpf(_head.rotation.z, tilt, k)
	_vis.position.y = absf(sin(_anim_t * cadence)) * 0.05 if moving else 0.0
	if moving and _tinkle.stream != null:
		_tinkle_t -= delta
		if _tinkle_t <= 0.0:
			_tinkle_t = 0.35 if state == State.CHASE else 0.75
			_tinkle.pitch_scale = randf_range(0.9, 1.1)
			_tinkle.play()


func _build_visual() -> void:
	# Original design: an over-tall porter with a blank, faceless head,
	# arms that hang to its knees and a bell at its belt.
	_vis = Node3D.new()
	add_child(_vis)
	var coat := Color(0.36, 0.06, 0.08)
	var dark := Color(0.06, 0.05, 0.06)
	var brass := Color(0.75, 0.58, 0.25)
	var skin := Color(0.8, 0.76, 0.68)
	for s in [-1.0, 1.0]:
		_vis.add_child(LB.mesh(BoxMesh.new(), Vector3(0.14 * s, 0.5, 0), dark, Vector3(0.15, 1.0, 0.15)))
	_vis.add_child(LB.mesh(BoxMesh.new(), Vector3(0, 0.9, -0.02), coat, Vector3(0.6, 0.3, 0.34)))
	_vis.add_child(LB.mesh(BoxMesh.new(), Vector3(0, 1.45, 0), coat, Vector3(0.58, 0.95, 0.34)))
	_vis.add_child(LB.mesh(BoxMesh.new(), Vector3(0, 1.94, 0), coat, Vector3(0.86, 0.12, 0.38)))
	for i in 4:
		_vis.add_child(LB.mesh(LB.sphere(0.03), Vector3(0, 1.15 + i * 0.2, 0.18), brass, Vector3.ONE, brass * 0.4))
	_vis.add_child(LB.mesh(LB.sphere(0.07), Vector3(0.22, 1.0, 0.16), brass, Vector3.ONE, brass * 0.3))
	_vis.add_child(LB.mesh(BoxMesh.new(), Vector3(0, 2.07, 0), skin, Vector3(0.1, 0.16, 0.1)))
	_head = Node3D.new()
	_head.position = Vector3(0, 2.25, 0)
	_vis.add_child(_head)
	_head.add_child(LB.mesh(LB.sphere(0.21, 0.56), Vector3(0, 0.1, 0), skin))
	_head.add_child(LB.mesh(LB.cylinder(0.16, 0.2), Vector3(0, 0.42, -0.02), coat))
	_head.add_child(LB.mesh(LB.cylinder(0.165, 0.05), Vector3(0, 0.35, -0.02), brass))
	_arm_l = _make_arm(-1.0, coat, Color(0.92, 0.92, 0.88))
	_arm_r = _make_arm(1.0, coat, Color(0.92, 0.92, 0.88))


func _make_arm(side: float, coat: Color, glove: Color) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(0.44 * side, 1.92, 0)
	_vis.add_child(pivot)
	pivot.add_child(LB.mesh(BoxMesh.new(), Vector3(0, -0.6, 0), coat, Vector3(0.11, 1.2, 0.11)))
	pivot.add_child(LB.mesh(LB.sphere(0.09), Vector3(0, -1.25, 0), glove))
	return pivot
