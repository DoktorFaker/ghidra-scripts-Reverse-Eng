extends CharacterBody3D
## Pell, the night courier. Camera-relative movement for fixed cameras,
## crouch/crawl, jumping, crate pushing, and the noise the Bellhop listens for.

const LB := preload("res://scripts/level_builder.gd")

const WALK_SPEED := 3.2
const RUN_SPEED := 5.4
const CROUCH_SPEED := 1.7
const ACCEL := 28.0
const JUMP_VELOCITY := 6.0
const GRAVITY := 12.0
const STAND_HEIGHT := 1.2
const CROUCH_HEIGHT := 0.6
const RADIUS := 0.28
const PUSH_SPEED := 1.8  # Crates move slower than walking: they feel heavy.
const WATER_SLOW := 0.65

# How far (metres) each sound carries. Crouch-walking makes no noise.
const NOISE_WALK := 3.5
const NOISE_RUN := 9.0
const NOISE_LAND := 4.0
const NOISE_HARD_LAND := 7.0
const WATER_NOISE_MULT := 1.4

var crouching := false
var hidden := false
var frozen := false
var in_water := false
var water_zones: Array[AABB] = []
var hide_zones: Array[AABB] = []

var _shape: CapsuleShape3D
var _col: CollisionShape3D
var _visual: Node3D
var _step_timer := 0.0
var _jump_buffer := 0.0
var _coyote := 0.0
var _was_on_floor := true
var _fall_speed := 0.0
var _anim_t := 0.0


func _ready() -> void:
	add_to_group("player")
	floor_snap_length = 0.2
	_shape = CapsuleShape3D.new()
	_shape.radius = RADIUS
	_shape.height = STAND_HEIGHT
	_col = CollisionShape3D.new()
	_col.shape = _shape
	_col.position.y = STAND_HEIGHT * 0.5
	add_child(_col)
	_build_visual()


func _physics_process(delta: float) -> void:
	if is_on_floor():
		_coyote = 0.12
	else:
		velocity.y -= GRAVITY * delta
		_fall_speed = maxf(_fall_speed, -velocity.y)
		_coyote -= delta
	_jump_buffer -= delta

	if frozen:
		velocity.x = move_toward(velocity.x, 0.0, ACCEL * delta)
		velocity.z = move_toward(velocity.z, 0.0, ACCEL * delta)
		move_and_slide()
		return

	_update_crouch()
	if Input.is_action_just_pressed("jump"):
		_jump_buffer = 0.15

	var input_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var dir := _camera_relative(input_dir)
	in_water = _inside_any(water_zones, global_position + Vector3.UP * 0.1)
	var running := Input.is_action_pressed("run") and not crouching
	var speed := CROUCH_SPEED if crouching else (RUN_SPEED if running else WALK_SPEED)
	if in_water:
		speed *= WATER_SLOW
	velocity.x = move_toward(velocity.x, dir.x * speed, ACCEL * delta)
	velocity.z = move_toward(velocity.z, dir.z * speed, ACCEL * delta)

	if _jump_buffer > 0.0 and _coyote > 0.0 and not crouching:
		velocity.y = JUMP_VELOCITY
		_jump_buffer = 0.0
		_coyote = 0.0

	move_and_slide()
	_push_bodies()
	_footsteps(delta, running)
	_landing()
	hidden = crouching and _inside_any(hide_zones, global_position + Vector3.UP * 0.3)
	_animate(delta, dir)


func respawn(pos: Vector3) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	frozen = false
	_fall_speed = 0.0
	_was_on_floor = true
	if crouching and can_stand():
		_set_crouch(false)


func can_stand() -> bool:
	return not test_move(global_transform, Vector3.UP * (STAND_HEIGHT - CROUCH_HEIGHT + 0.02))


func _update_crouch() -> void:
	var want := Input.is_action_pressed("crouch")
	if want and not crouching:
		_set_crouch(true)
	elif not want and crouching and can_stand():
		_set_crouch(false)


func _set_crouch(c: bool) -> void:
	crouching = c
	var h := CROUCH_HEIGHT if c else STAND_HEIGHT
	_shape.height = h
	_col.position.y = h * 0.5


## Converts stick/keys into world direction relative to the active fixed camera,
## so "up" always means "away from the camera".
func _camera_relative(v: Vector2) -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return Vector3(v.x, 0.0, v.y)
	var basis := cam.global_transform.basis
	var fwd := -basis.z
	fwd.y = 0.0
	var right := basis.x
	right.y = 0.0
	var d := right.normalized() * v.x + fwd.normalized() * -v.y
	return d.limit_length(1.0)


func _push_bodies() -> void:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var body := c.get_collider()
		if body is RigidBody3D:
			var n := c.get_normal()
			if absf(n.y) > 0.5:
				continue
			var rb := body as RigidBody3D
			var push := Vector3(-n.x, 0.0, -n.z).normalized()
			var along := rb.linear_velocity.dot(push)
			if along < PUSH_SPEED:
				rb.apply_central_impulse(push * (PUSH_SPEED - along) * rb.mass * 0.5)


func _footsteps(delta: float, running: bool) -> void:
	var hspeed := Vector2(velocity.x, velocity.z).length()
	if not is_on_floor() or hspeed < 0.6:
		_step_timer = 0.1
		return
	_step_timer -= delta
	if _step_timer > 0.0:
		return
	if crouching:
		_step_timer = 0.55
		return
	_step_timer = 0.3 if running else 0.45
	var r := NOISE_RUN if running else NOISE_WALK
	if in_water:
		r *= WATER_NOISE_MULT
		Game.sound.emit("splash", global_position)
	else:
		Game.sound.emit("step_run" if running else "step", global_position)
	Game.make_noise(global_position, r)


func _landing() -> void:
	var on_floor := is_on_floor()
	if on_floor and not _was_on_floor:
		if _fall_speed > 9.0:
			Game.make_noise(global_position, NOISE_HARD_LAND)
			Game.sound.emit("land_hard", global_position)
		elif _fall_speed > 3.0:
			Game.make_noise(global_position, NOISE_LAND)
			Game.sound.emit("land", global_position)
	if on_floor:
		_fall_speed = 0.0
	_was_on_floor = on_floor


func _inside_any(zones: Array[AABB], p: Vector3) -> bool:
	for a in zones:
		if a.has_point(p):
			return true
	return false


func _animate(delta: float, dir: Vector3) -> void:
	if dir.length() > 0.1:
		_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-12.0 * delta))
	var target_scale := 0.55 if crouching else 1.0
	_visual.scale.y = lerpf(_visual.scale.y, target_scale, 1.0 - exp(-15.0 * delta))
	var hspeed := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and hspeed > 0.3:
		_anim_t += delta * hspeed * 2.4
		_visual.position.y = absf(sin(_anim_t)) * 0.04
	else:
		_visual.position.y = lerpf(_visual.position.y, 0.0, 0.3)


func _build_visual() -> void:
	# Yellow raincoat, deep hood, courier bag: a readable silhouette in the dark.
	_visual = Node3D.new()
	add_child(_visual)
	var coat := Color(0.86, 0.66, 0.1)
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.26
	capsule.height = 0.95
	_visual.add_child(LB.mesh(capsule, Vector3(0, 0.48, 0), coat))
	_visual.add_child(LB.mesh(LB.sphere(0.22), Vector3(0, 1.0, -0.01), coat))
	_visual.add_child(LB.mesh(LB.sphere(0.15, 0.22), Vector3(0, 0.98, 0.1), Color(0.05, 0.05, 0.06)))
	for s in [-1.0, 1.0]:
		_visual.add_child(LB.mesh(LB.sphere(0.022), Vector3(0.055 * s, 1.0, 0.24),
			Color(0.9, 0.88, 0.75), Vector3.ONE, Color(0.6, 0.55, 0.4)))
	_visual.add_child(LB.mesh(BoxMesh.new(), Vector3(0, 0.6, -0.27), Color(0.32, 0.2, 0.12), Vector3(0.36, 0.32, 0.14)))
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 1.1, 0.35)
	lamp.light_color = Color(1.0, 0.85, 0.6)
	lamp.light_energy = 0.55
	lamp.omni_range = 3.8
	add_child(lamp)
