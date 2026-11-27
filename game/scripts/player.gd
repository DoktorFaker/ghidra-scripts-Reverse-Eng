extends CharacterBody2D
## Pell: a small hooded figure. Run, jump, grab ledges and climb up, and
## hold [grab] to push or pull crates. The body is drawn and animated by
## pell_rig.gd.

const PellRig := preload("res://scripts/pell_rig.gd")
const M := 64.0

const SPEED := 4.2 * M
const PUSH_SPEED := 1.9 * M
const ACCEL := 30.0 * M
const AIR_ACCEL := 16.0 * M
const JUMP_VELOCITY := 6.4 * M
const GRAVITY := 16.0 * M
const HEIGHT := 1.15 * M
const RADIUS := 0.22 * M
const CLIMB_TIME := 0.55
const REACH_MIN := 0.5 * M  # Ledges lower than this you simply jump onto.
const REACH_MAX := 1.6 * M  # Hands reach this far above the feet.

enum Mode { NORMAL, CLIMB, DEAD }

var mode: Mode = Mode.NORMAL
var dead := false
var facing := 1.0
var frozen := false
var grabbed: RigidBody2D = null

var _grab_offset := 0.0
var _intended_vx := 0.0
var _jump_buffer := 0.0
var _coyote := 0.0
var _was_on_floor := true
var _fall_speed := 0.0
var _step_timer := 0.0
var _climb_t := 0.0
var _climb_start := Vector2.ZERO
var _climb_hang := Vector2.ZERO
var _climb_to := Vector2.ZERO

var _rig
var _death_tw: Tween


func _ready() -> void:
	add_to_group("player")
	floor_snap_length = 0.25 * M
	var shape := CapsuleShape2D.new()
	shape.radius = RADIUS
	shape.height = HEIGHT
	var col := CollisionShape2D.new()
	col.shape = shape
	col.position.y = -HEIGHT * 0.5
	add_child(col)
	_rig = PellRig.new()
	add_child(_rig)


func _physics_process(delta: float) -> void:
	match mode:
		Mode.DEAD:
			velocity.x = move_toward(velocity.x, 0.0, ACCEL * delta)
			velocity.y += GRAVITY * delta
			move_and_slide()
			_animate(delta)
			return
		Mode.CLIMB:
			_process_climb(delta)
			_animate(delta)
			return

	if is_on_floor():
		_coyote = 0.1
	else:
		velocity.y += GRAVITY * delta
		_fall_speed = maxf(_fall_speed, velocity.y)
		_coyote -= delta
	_jump_buffer -= delta

	var input := 0.0 if frozen else Input.get_axis("move_left", "move_right")
	if not frozen and Input.is_action_just_pressed("jump"):
		_jump_buffer = 0.15
	_update_grab()
	if grabbed == null and absf(input) > 0.1:
		facing = signf(input)

	var target := input * (PUSH_SPEED if grabbed != null else SPEED)
	velocity.x = move_toward(velocity.x, target, (ACCEL if is_on_floor() else AIR_ACCEL) * delta)
	if _jump_buffer > 0.0 and _coyote > 0.0 and grabbed == null:
		velocity.y = -JUMP_VELOCITY
		_rig.on_jump()
		_jump_buffer = 0.0
		_coyote = 0.0
		Game.sound.emit("jump", global_position)
	_intended_vx = velocity.x

	move_and_slide()
	_drive_grabbed()
	if not is_on_floor():
		_try_ledge(input)
	_landing()
	_footsteps(delta)
	_animate(delta)


## Height of Pell's feet in metres (y up), handy for level logic and tests.
func feet_m() -> Vector2:
	return Vector2(global_position.x / M, -global_position.y / M)


# --- Dying ---------------------------------------------------------------------

func die(cause: String) -> void:
	if dead:
		return
	dead = true
	mode = Mode.DEAD
	_release()
	if _death_tw:
		_death_tw.kill()
	_death_tw = create_tween()
	_rig.limp = true
	if cause == "drowned":
		_rig.drowning = true
		_death_tw.tween_property(_rig, "position:y", 1.4 * M, 1.6).set_ease(Tween.EASE_IN)
	else:
		# Topples forward from the feet and crumples.
		_death_tw.tween_property(_rig, "rotation", 1.35 * facing, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_death_tw.parallel().tween_property(_rig, "position:y", 0.12 * M, 0.45).set_ease(Tween.EASE_IN)
	Game.player_died.emit(cause)


func respawn(pos: Vector2) -> void:
	if _death_tw:
		_death_tw.kill()
	_release()
	global_position = pos
	velocity = Vector2.ZERO
	mode = Mode.NORMAL
	dead = false
	frozen = false
	facing = 1.0
	_fall_speed = 0.0
	_was_on_floor = true
	_rig.facing = facing
	_rig.reset()


# --- Ledges ----------------------------------------------------------------------

func _try_ledge(input: float) -> void:
	if input * facing < 0.3 or velocity.y < -3.5 * M or frozen:
		return
	var p := global_position
	var hit := _ray(p + Vector2(0, -0.75 * M), p + Vector2(facing * 0.55 * M, -0.75 * M))
	if hit.is_empty():
		hit = _ray(p + Vector2(0, -0.35 * M), p + Vector2(facing * 0.55 * M, -0.35 * M))
		if hit.is_empty():
			return
	var wall_x: float = hit.position.x
	var probe_x := wall_x + facing * 0.3 * M
	var down := _ray(Vector2(probe_x, p.y - REACH_MAX - 0.4 * M), Vector2(probe_x, p.y - 0.2 * M))
	if down.is_empty():
		return
	var top: float = down.position.y
	var rel := p.y - top
	if rel < REACH_MIN or rel > REACH_MAX:
		return
	if not _ray(Vector2(probe_x, top - 0.05 * M), Vector2(probe_x, top - HEIGHT)).is_empty():
		return  # No room to stand up there.
	_release()
	mode = Mode.CLIMB
	_climb_t = 0.0
	velocity = Vector2.ZERO
	_climb_start = p
	var hang_y := clampf(p.y, top + 0.3 * M, top + 1.05 * M)
	_climb_hang = Vector2(wall_x - facing * (RADIUS + 2.0), hang_y)
	_climb_to = Vector2(wall_x + facing * 0.4 * M, top - 2.0)
	Game.sound.emit("ledge", global_position)


func _process_climb(delta: float) -> void:
	_climb_t += delta
	var t := _climb_t / CLIMB_TIME
	if t < 0.2:
		global_position = _climb_start.lerp(_climb_hang, t / 0.2)
	elif t < 0.75:
		var u := smoothstep(0.0, 1.0, (t - 0.2) / 0.55)
		global_position = Vector2(_climb_hang.x, lerpf(_climb_hang.y, _climb_to.y, u))
	elif t < 1.0:
		global_position = Vector2(lerpf(_climb_hang.x, _climb_to.x, (t - 0.75) / 0.25), _climb_to.y)
	else:
		global_position = _climb_to
		velocity = Vector2.ZERO
		mode = Mode.NORMAL
		_was_on_floor = true
		_fall_speed = 0.0


func _ray(a: Vector2, b: Vector2) -> Dictionary:
	var q := PhysicsRayQueryParameters2D.create(a, b)
	q.exclude = [get_rid()]
	return get_world_2d().direct_space_state.intersect_ray(q)


# --- Crates ------------------------------------------------------------------------

func _update_grab() -> void:
	var want := Input.is_action_pressed("grab") and not frozen
	if grabbed != null:
		if not want or not is_on_floor() or not is_instance_valid(grabbed) or grabbed.linear_velocity.y > 1.5 * M:
			_release()
		return
	if want and is_on_floor():
		var p := global_position + Vector2(0, -0.5 * M)
		var hit := _ray(p, p + Vector2(facing * (RADIUS + 0.4 * M), 0))
		if not hit.is_empty() and hit.collider is RigidBody2D and (hit.collider as Node).is_in_group("crate"):
			grabbed = hit.collider
			_grab_offset = grabbed.global_position.x - global_position.x
			add_collision_exception_with(grabbed)
			grabbed.add_collision_exception_with(self)
			Game.sound.emit("grab", global_position)


func _drive_grabbed() -> void:
	if grabbed == null:
		return
	var limit := 0.08 * M
	var err := global_position.x + _grab_offset - grabbed.global_position.x
	if absf(err) > limit:
		# The crate is stuck against something: hold Pell back.
		global_position.x = grabbed.global_position.x - _grab_offset + signf(err) * limit
		velocity.x = 0.0
		err = signf(err) * limit
	var v := grabbed.linear_velocity
	v.x = clampf(_intended_vx + err * 8.0, -4.0 * M, 4.0 * M)
	grabbed.linear_velocity = v


func _release() -> void:
	if grabbed != null and is_instance_valid(grabbed):
		remove_collision_exception_with(grabbed)
		grabbed.remove_collision_exception_with(self)
	grabbed = null


# --- Sounds ------------------------------------------------------------------------

func _footsteps(delta: float) -> void:
	if not is_on_floor() or absf(velocity.x) < 0.5 * M:
		_step_timer = 0.05
		return
	_step_timer -= delta
	if _step_timer <= 0.0:
		_step_timer = 0.5 if grabbed != null else 0.3
		Game.sound.emit("scrape" if grabbed != null else "step", global_position)


func _landing() -> void:
	var on_floor := is_on_floor()
	if on_floor and not _was_on_floor and _fall_speed > 2.0 * M:
		_rig.on_land(_fall_speed / M)
		if _fall_speed > 3.0 * M:
			Game.sound.emit("land", global_position)
	if on_floor:
		_fall_speed = 0.0
	_was_on_floor = on_floor


# --- Look and animation --------------------------------------------------------------

func _animate(delta: float) -> void:
	_rig.facing = facing
	var mode_name := "normal"
	if mode == Mode.DEAD:
		mode_name = "dead"
	elif mode == Mode.CLIMB:
		mode_name = "climb"
	_rig.animate(delta, {
		"vx": velocity.x, "vy": velocity.y, "on_floor": is_on_floor(), "mode": mode_name,
		"climb_t": clampf(_climb_t / CLIMB_TIME, 0.0, 1.0), "grab": grabbed != null,
	})
