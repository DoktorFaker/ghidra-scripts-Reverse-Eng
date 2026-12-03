extends Node2D
## Pell's body: smooth silhouette shapes on a jointed skeleton, animated
## procedurally every frame. Covers idle breathing and glances, a full run
## cycle (stride, knee lift, toe-off, hip bob, arm swing, lean), turning,
## take-off, rising tuck, falling flail, landing squash, push and pull,
## ledge hang and climb, and limp deaths. The coat hem and the hood's tip
## are on springs so they trail and bounce behind the movement.
##
## Angles (facing right, limbs hanging down): negative swings forward.

const M := 64.0
const INK := Color(0.02, 0.02, 0.02)
const INK_BACK := Color(0.075, 0.075, 0.075)  # Far-side limbs, a touch lighter.
const RUN_STRIDE := 1.25   # Metres per full run cycle.
const PUSH_STRIDE := 0.6

var facing := 1.0
var limp := false
var drowning := false
var bike = null  # Set while riding: the bike node (a child of this rig).

var _hips: Node2D
var _torso: Node2D
var _head: Node2D
var _hood_tip: Node2D
var _coat: Polygon2D
var _legs: Array = []   # [back, front], each [thigh, shin, foot]
var _arms: Array = []   # [back, front], each [upper, fore]

var _t := 0.0
var _phase := 0.0
var _land := 0.0
var _takeoff := 0.0
var _coat_x := 0.0
var _coat_v := 0.0
var _coat_y := 0.0
var _coat_yv := 0.0
var _hood := 0.0
var _hood_v := 0.0
var _look := 0.0
var _look_target := 0.0
var _look_timer := 3.0
var _prev_vx := 0.0
var _accel_lean := 0.0
var _crank := 0.0
var _wheel := 0.0


func _ready() -> void:
	_build()


func on_jump() -> void:
	_takeoff = 1.0


func on_land(fall_speed_m: float) -> void:
	_land = clampf(fall_speed_m / 9.0, 0.25, 1.0)


func reset() -> void:
	limp = false
	drowning = false
	rotation = 0.0
	position = Vector2.ZERO
	scale = Vector2(facing, 1.0)
	_land = 0.0
	_takeoff = 0.0


## st: vx, vy (px/s), on_floor, mode ("normal" | "climb" | "dead" | "hide" |
## "ride"), climb_t (0..1), grab (bool)
func animate(delta: float, st: Dictionary) -> void:
	_t += delta
	var vx: float = st["vx"]
	var vy: float = st["vy"]
	var on_floor: bool = st["on_floor"]
	var mode: String = st["mode"]
	var hs := absf(vx) / M
	var local_vx := vx * facing / M

	# Turning: the figure narrows through side-on instead of flipping.
	var sx := move_toward(scale.x, facing, delta * 9.0)
	if absf(sx) < 0.12:
		sx = 0.12 * (facing if sx == 0.0 else signf(sx))
	scale.x = sx

	# Acceleration lean (leans into starting, back when stopping).
	var accel := (vx - _prev_vx) / maxf(delta, 0.001) / M
	_prev_vx = vx
	_accel_lean = lerpf(_accel_lean, clampf(accel * facing * 0.025, -0.25, 0.25), 1.0 - exp(-8.0 * delta))

	var thigh := [0.0, 0.0]
	var shin := [0.08, 0.08]
	var foot := [0.0, 0.0]
	var upper := [0.08, -0.06]
	var fore := [-0.15, -0.2]
	var lean := 0.0
	var hip := 0.0     # Pixels down from standing height.
	var head := 0.0
	var breathe := 0.0
	var speed_k := 18.0
	var hip_x := 0.0

	if mode == "dead":
		speed_k = 7.0
		if drowning:
			upper = [-2.6 + sin(_t * 9.0) * 0.5, -2.9 + sin(_t * 9.0 + 1.6) * 0.5]
			fore = [-0.4, -0.3]
			thigh = [0.3 + sin(_t * 6.0) * 0.3, -0.3 - sin(_t * 6.0) * 0.3]
			shin = [0.6, 0.5]
			head = -0.4
		else:
			upper = [0.5, -0.35]
			fore = [-0.6, -0.4]
			thigh = [0.35, -0.25]
			shin = [0.9, 0.7]
			foot = [0.3, 0.2]
			head = 0.6
			lean = 0.3
	elif mode == "climb":
		var u: float = st["climb_t"]
		if u < 0.2:
			# Hanging from the edge, legs dangling.
			upper = [-3.0, -3.08]
			fore = [-0.05, 0.0]
			thigh = [0.1 + sin(_t * 7.0) * 0.18, -0.15 + sin(_t * 7.0 + 1.2) * 0.18]
			shin = [0.35, 0.45]
			foot = [0.4, 0.4]
			lean = -0.05
			head = -0.25
		elif u < 0.75:
			# Pulling up: elbows bend, the front knee comes up onto the ledge.
			var k := (u - 0.2) / 0.55
			upper = [lerpf(-3.0, -0.9, k), lerpf(-3.08, -1.0, k)]
			fore = [lerpf(-0.05, -1.9, k), lerpf(0.0, -2.0, k)]
			thigh = [lerpf(0.1, 0.35, k), lerpf(-0.15, -1.7, k)]
			shin = [lerpf(0.35, 0.7, k), lerpf(0.45, 2.1, k)]
			foot = [0.3, lerpf(0.4, -0.3, k)]
			lean = lerpf(-0.05, 0.55, k)
			head = lerpf(-0.25, -0.1, k)
		else:
			# Rising from a crouch on top.
			var k := (u - 0.75) / 0.25
			upper = [lerpf(-0.9, 0.2, k), lerpf(-1.0, -0.2, k)]
			fore = [lerpf(-1.9, -0.3, k), lerpf(-2.0, -0.3, k)]
			thigh = [lerpf(0.35, 0.0, k), lerpf(-1.7, 0.0, k)]
			shin = [lerpf(0.7, 0.1, k), lerpf(2.1, 0.1, k)]
			foot = [lerpf(0.3, 0.0, k), lerpf(-0.3, 0.0, k)]
			lean = lerpf(0.55, 0.1, k)
			hip = lerpf(0.12, 0.0, k) * M
	elif mode == "ride":
		# On the bike: hips on the saddle, feet on the turning pedals, hands
		# on the bars, all solved with two-bone IK each frame.
		speed_k = 30.0
		_crank += local_vx * delta * 2.4
		_wheel += local_vx * delta / 0.3
		if bike != null:
			bike.crank_angle = _crank
			bike.wheel_angle = _wheel
		var seat: Vector2 = bike.saddle_px() if bike != null else Vector2(-0.12 * M, -0.74 * M)
		hip_x = seat.x
		hip = seat.y + 0.585 * M - 0.02 * M
		var hips_pos := Vector2(seat.x, seat.y - 0.02 * M)
		for i in 2:
			var ped: Vector2 = bike.pedal_pos(_crank + PI * i) if bike != null else Vector2.ZERO
			var leg := _ik(Vector2.ZERO, ped - hips_pos, 0.28 * M, 0.26 * M, 1.0)
			thigh[i] = leg.x
			shin[i] = leg.y
			foot[i] = -(leg.x + leg.y) + 0.2
		lean = 0.5 + clampf(local_vx * 0.02, 0.0, 0.15) + (0.1 if not on_floor else 0.0)
		var bar: Vector2 = bike.bar_px() if bike != null else Vector2(0.34 * M, -0.86 * M)
		var shoulder := Vector2(0, -0.37 * M)
		var bar_local := (bar - hips_pos).rotated(-_torso.rotation)
		for i in 2:
			var arm := _ik(shoulder, bar_local + Vector2(-2.0 * i, 0), 0.22 * M, 0.21 * M, -1.0)
			upper[i] = arm.x
			fore[i] = arm.y
		head = -0.45 if on_floor else -0.3
	elif mode == "hide":
		# Curled up small inside the bush, trembling a little.
		hip = 0.3 * M
		thigh = [-1.55, -1.7]
		shin = [2.35, 2.45]
		foot = [-0.75, -0.7]
		upper = [-0.7, -0.55]
		fore = [-1.75, -1.85]
		lean = 0.55
		head = 0.35
		breathe = sin(_t * 9.0) * 0.012
	elif not on_floor:
		if vy < 0.0:
			# Rising: front knee tucked, reaching up.
			thigh = [0.4, -1.1]
			shin = [0.55, 1.45]
			foot = [0.35, -0.15]
			upper = [0.6, -2.1]
			fore = [-0.4, -0.5]
			lean = 0.15
			if _takeoff > 0.0:
				# The first instant after take-off: legs still extended behind.
				var k := _takeoff
				thigh = [lerpf(0.4, 0.55, k), lerpf(-1.1, 0.15, k)]
				shin = [lerpf(0.55, 0.1, k), lerpf(1.45, 0.2, k)]
				foot = [lerpf(0.35, 0.8, k), lerpf(-0.15, 0.6, k)]
		else:
			# Falling: legs reaching for the ground, arms flailing up.
			var f := clampf(vy / (8.0 * M), 0.0, 1.0)
			thigh = [0.15, -0.5]
			shin = [0.45, 0.6]
			foot = [0.2, 0.1]
			upper = [-1.9 - f * 0.6 + sin(_t * 12.0) * 0.35 * f, -2.3 - f * 0.5 + sin(_t * 12.0 + 1.7) * 0.35 * f]
			fore = [-0.4, -0.3]
			lean = 0.05
			head = -0.15 * f
	elif st["grab"]:
		var moving := hs > 0.15
		var amt := clampf(hs / 1.9, 0.0, 1.0)
		if moving:
			_phase += hs * delta / PUSH_STRIDE * TAU
		var pulling := local_vx < -0.1
		for i in 2:
			var ph := _phase + PI * i
			var swing := maxf(0.0, cos(ph))
			if pulling:
				# Leaning back, heels dug in, stepping backwards.
				thigh[i] = (-0.45 if i == 1 else 0.15) + sin(ph) * 0.35 * amt
				shin[i] = 0.25 + swing * 0.8 * amt
			else:
				# Shoulder into it, back leg driving.
				thigh[i] = (0.55 if i == 0 else -0.1) - sin(ph) * 0.4 * amt
				shin[i] = 0.2 + swing * 0.9 * amt
			foot[i] = -(thigh[i] + shin[i]) + (0.35 if i == 0 and not pulling else 0.0)
		upper = [-1.45, -1.55] if not pulling else [-1.6, -1.65]
		fore = [-0.15, -0.1] if not pulling else [0.0, 0.0]
		lean = -0.32 if pulling else 0.45
		hip = (0.1 if pulling else 0.07) * M
		head = 0.15 if not pulling else -0.1
	else:
		var amt := clampf(hs / 4.2, 0.0, 1.0)
		if hs > 0.05:
			_phase += hs * delta / RUN_STRIDE * TAU
		for i in 2:
			var ph := _phase + PI * i
			var swing := maxf(0.0, cos(ph))
			thigh[i] = -0.82 * sin(ph) * amt
			shin[i] = 0.08 + (1.35 * pow(swing, 1.4) + 0.12) * amt
			foot[i] = -(thigh[i] + shin[i]) * 0.85 + 0.65 * maxf(0.0, sin(ph)) * maxf(0.0, cos(ph)) * amt
			upper[i] = 0.72 * sin(ph) * amt + (0.08 if i == 0 else -0.06) * (1.0 - amt)
			fore[i] = -0.2 - (0.35 + 0.55 * maxf(0.0, -sin(ph))) * amt
		hip = 0.035 * M * amt * -cos(2.0 * _phase) + 0.02 * M * amt
		lean = 0.16 * amt + _accel_lean
		head = -lean * 0.55 + sin(2.0 * _phase) * 0.03 * amt
		# Idle life, fading out as Pell gets moving.
		var idle := 1.0 - amt
		breathe = sin(_t * 2.3) * 0.014 * idle
		_look_timer -= delta
		if _look_timer <= 0.0:
			_look_timer = randf_range(2.5, 5.5)
			_look_target = randf_range(-0.22, 0.18) if randf() < 0.7 else 0.0
		_look = lerpf(_look, _look_target, 1.0 - exp(-3.0 * delta))
		head += _look * idle
		upper[0] += sin(_t * 2.3) * 0.03 * idle
		upper[1] += sin(_t * 2.3 + 0.5) * 0.03 * idle

	# Landing squash.
	if on_floor and (mode == "normal" or mode == "ride") and _land > 0.0:
		hip += 0.13 * M * _land
		for i in 2:
			thigh[i] -= 0.5 * _land
			shin[i] += 1.0 * _land
			foot[i] -= 0.5 * _land
		lean += 0.3 * _land
		upper = [upper[0] - 0.3 * _land, upper[1] - 0.5 * _land]
	_land = move_toward(_land, 0.0, delta * 5.0)
	_takeoff = move_toward(_takeoff, 0.0, delta * 8.0)

	var k := 1.0 - exp(-speed_k * delta)
	for i in 2:
		_lerp_rot(_legs[i][0], thigh[i], k)
		_lerp_rot(_legs[i][1], shin[i], k)
		_lerp_rot(_legs[i][2], foot[i], k)
		_lerp_rot(_arms[i][0], upper[i], k)
		_lerp_rot(_arms[i][1], fore[i], k)
	_lerp_rot(_torso, lean, k)
	_lerp_rot(_head, head, k)
	_hips.position.y = lerpf(_hips.position.y, -0.585 * M + hip, k)
	_hips.position.x = lerpf(_hips.position.x, hip_x, k)
	_torso.scale.y = 1.0 + breathe

	# Springs: the coat hem trails and flares, the hood tip bobs.
	var coat_target := clampf(-local_vx * 0.03, -0.11, 0.11)
	_coat_v += (coat_target - _coat_x) * 140.0 * delta
	_coat_v *= exp(-9.0 * delta)
	_coat_x += _coat_v * delta
	var flare_target := clampf(vy / M * 0.018, -0.06, 0.12) if not on_floor else 0.0
	_coat_yv += (flare_target - _coat_y) * 140.0 * delta
	_coat_yv *= exp(-9.0 * delta)
	_coat_y += _coat_yv * delta
	var hood_target := clampf(local_vx * 0.12 + vy / M * 0.05, -0.5, 0.9)
	_hood_v += (hood_target - _hood) * 90.0 * delta
	_hood_v *= exp(-6.0 * delta)
	_hood += _hood_v * delta
	_hood_tip.rotation = _hood
	_update_coat()


## Two-bone IK. Returns (upper, lower) rotations so a limb hanging from
## `origin` reaches `target` (both pixels, in the limb's parent space).
## bend = 1 puts the joint forward (knees), -1 behind (elbows).
func _ik(origin: Vector2, target: Vector2, l1: float, l2: float, bend: float) -> Vector2:
	var d := target - origin
	var dist := clampf(d.length(), absf(l1 - l2) + 1.0, l1 + l2 - 0.5)
	var phi := atan2(-d.x, d.y)
	var a := acos(clampf((l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist), -1.0, 1.0))
	var kn := acos(clampf((l1 * l1 + l2 * l2 - dist * dist) / (2.0 * l1 * l2), -1.0, 1.0))
	return Vector2(phi - a * bend, (PI - kn) * bend)


func _lerp_rot(n: Node2D, target: float, k: float) -> void:
	n.rotation = lerpf(n.rotation, target, k)


# --- Shapes -----------------------------------------------------------------------

func _build() -> void:
	_hips = Node2D.new()
	_hips.position = Vector2(0, -0.585 * M)
	add_child(_hips)
	_legs.append(_make_leg(_hips, INK_BACK))
	_torso = Node2D.new()
	_hips.add_child(_torso)
	_arms.append(_make_arm(_torso, INK_BACK))
	_coat = Polygon2D.new()
	_coat.color = INK
	_torso.add_child(_coat)
	# The paper round: a shoulder bag stuffed with newspapers, the folded papers
	# catching the light above its flap.
	var bag := Node2D.new()
	bag.position = Vector2(-0.14 * M, -0.05 * M)
	_torso.add_child(bag)
	for i in 4:
		var paper := Polygon2D.new()
		var px0 := -0.12 + i * 0.05
		paper.polygon = _smooth_m([Vector2(px0, 0.08), Vector2(px0 + 0.05, 0.09), Vector2(px0 + 0.06, 0.2 + 0.02 * (i % 2)),
			Vector2(px0 + 0.01, 0.21 + 0.02 * (i % 2))], 2)
		paper.color = Color(0.82, 0.82, 0.78)
		bag.add_child(paper)
	var sack := Polygon2D.new()
	sack.polygon = _smooth_m([Vector2(-0.16, 0.1), Vector2(0.1, 0.1), Vector2(0.12, -0.1), Vector2(0.02, -0.16), Vector2(-0.15, -0.12)], 3)
	sack.color = INK
	bag.add_child(sack)
	var strap := Polygon2D.new()
	strap.polygon = _smooth_m([Vector2(0.02, 0.1), Vector2(0.06, 0.1), Vector2(0.26, 0.5), Vector2(0.21, 0.52)], 2)
	strap.color = INK
	bag.add_child(strap)
	_head = Node2D.new()
	_head.position = Vector2(0.025 * M, -0.6 * M)
	_torso.add_child(_head)
	# Hood with the face opening just a dark curve at the front.
	var hood := Polygon2D.new()
	hood.polygon = _smooth_m([Vector2(0.15, 0.02), Vector2(0.12, 0.12), Vector2(0.02, 0.18), Vector2(-0.11, 0.14),
		Vector2(-0.17, 0.02), Vector2(-0.14, -0.11), Vector2(-0.04, -0.17), Vector2(0.1, -0.14), Vector2(0.16, -0.08)], 4)
	hood.color = INK
	_head.add_child(hood)
	_hood_tip = Node2D.new()
	_hood_tip.position = Vector2(-0.12 * M, -0.02 * M)
	_head.add_child(_hood_tip)
	var tip := Polygon2D.new()
	tip.polygon = _smooth_m([Vector2(0.05, 0.08), Vector2(-0.04, 0.06), Vector2(-0.13, -0.04), Vector2(-0.2, -0.16),
		Vector2(-0.11, -0.12), Vector2(0.03, -0.06)], 4)
	tip.color = INK
	_hood_tip.add_child(tip)
	_legs.append(_make_leg(_hips, INK))
	_arms.append(_make_arm(_torso, INK))
	_update_coat()


func _make_leg(parent: Node2D, color: Color) -> Array:
	var thigh := Node2D.new()
	parent.add_child(thigh)
	thigh.add_child(_shape(_taper(0.28, 0.068, 0.05), color))
	var shin := Node2D.new()
	shin.position = Vector2(0, 0.28 * M)
	thigh.add_child(shin)
	shin.add_child(_shape(_taper(0.26, 0.048, 0.036), color))
	var foot := Node2D.new()
	foot.position = Vector2(0, 0.26 * M)
	shin.add_child(foot)
	foot.add_child(_shape(_smooth_m([Vector2(-0.05, 0.02), Vector2(0.02, 0.035), Vector2(0.1, 0.01),
		Vector2(0.125, -0.025), Vector2(0.09, -0.05), Vector2(-0.05, -0.05)], 3), color))
	return [thigh, shin, foot]


func _make_arm(parent: Node2D, color: Color) -> Array:
	var upper := Node2D.new()
	upper.position = Vector2(0.0, -0.37 * M)
	parent.add_child(upper)
	upper.add_child(_shape(_taper(0.22, 0.045, 0.034), color))
	var fore := Node2D.new()
	fore.position = Vector2(0, 0.22 * M)
	upper.add_child(fore)
	fore.add_child(_shape(_taper(0.2, 0.034, 0.026), color))
	var hand := Polygon2D.new()
	hand.polygon = _ellipse(Vector2(0.005 * M, 0.225 * M), 0.034 * M, 0.042 * M)
	hand.color = color
	fore.add_child(hand)
	return [upper, fore]


func _update_coat() -> void:
	var hx := _coat_x
	var hy := _coat_y
	_coat.polygon = _smooth_m([
		Vector2(0.05, 0.47), Vector2(0.11, 0.41), Vector2(0.14, 0.26), Vector2(0.15, 0.04),
		Vector2(0.2 + hx, -0.2 + hy), Vector2(0.02 + hx * 0.8, -0.25 + hy * 0.6), Vector2(-0.21 + hx, -0.21 + hy),
		Vector2(-0.16, 0.02), Vector2(-0.14, 0.27), Vector2(-0.1, 0.42), Vector2(-0.03, 0.48)], 4)


func _shape(points: PackedVector2Array, color: Color) -> Polygon2D:
	var pg := Polygon2D.new()
	pg.polygon = points
	pg.color = color
	return pg


## A limb segment: round at both ends, tapering from r1 to r2 (metres).
func _taper(length: float, r1: float, r2: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 9:
		var a := PI + PI * i / 8.0
		out.append(Vector2(cos(a) * r1, sin(a) * r1) * M)
	for i in 9:
		var a := PI * i / 8.0
		out.append(Vector2(cos(a) * r2, length + sin(a) * r2) * M)
	return out


func _ellipse(c: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 16:
		var a := TAU * i / 16.0
		out.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return out


## Closed Catmull-Rom curve through control points given in metres (y up).
func _smooth_m(points: Array, steps: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := points.size()
	for i in n:
		var p0: Vector2 = points[(i - 1 + n) % n]
		var p1: Vector2 = points[i]
		var p2: Vector2 = points[(i + 1) % n]
		var p3: Vector2 = points[(i + 2) % n]
		for s in steps:
			var t := float(s) / steps
			var t2 := t * t
			var t3 := t2 * t
			var p := 0.5 * ((2.0 * p1) + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (3.0 * p1 - p0 - 3.0 * p2 + p3) * t3)
			out.append(Vector2(p.x * M, -p.y * M))
	return out
