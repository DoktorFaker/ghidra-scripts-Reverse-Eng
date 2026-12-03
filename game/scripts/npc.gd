extends Node2D
## Background people and animals that make the town feel inhabited: liquidators
## in hooded suits and gas masks shovelling, soldiers on patrol, stray dogs, and
## an old woman with her shopping bag. They never touch the player; they walk
## back and forth between two points, stop, and do their thing.
##
## kind: "liquidator" | "soldier" | "dog" | "babushka"

const LB := preload("res://scripts/level_builder.gd")
const M := 64.0

var kind := "liquidator"
var x_a := 0.0          # Pixels.
var x_b := 0.0
var tint := LB.BLACK
var speed := 0.9 * M

var _dir := 1.0
var _pause := 0.0
var _t := 0.0
var _rig: Node2D
var _legs: Array = []    # [ [upper, lower], ... ]
var _arms: Array = []
var _head: Node2D
var _tool: Node2D


func _ready() -> void:
	_t = randf() * 10.0
	_dir = 1.0 if randf() < 0.5 else -1.0
	match kind:
		"dog":
			speed = 1.9 * M
		"babushka":
			speed = 0.55 * M
		"soldier":
			speed = 1.0 * M
	_rig = Node2D.new()
	add_child(_rig)
	match kind:
		"dog":
			_build_dog()
		"babushka":
			_build_person(1.55, true)
		_:
			_build_person(1.8, false)
	_paint(_rig)


func _process(delta: float) -> void:
	_t += delta
	var moving := false
	if _pause > 0.0:
		_pause -= delta
	else:
		position.x += _dir * speed * delta
		moving = true
		if (_dir > 0.0 and position.x > x_b) or (_dir < 0.0 and position.x < x_a):
			_dir = -_dir
			_pause = randf_range(1.5, 4.0)
		elif randf() < delta * 0.12:
			_pause = randf_range(2.0, 5.0)
	_rig.scale.x = _dir
	if kind == "dog":
		_animate_dog(moving)
	else:
		_animate_person(moving)


func _animate_person(moving: bool) -> void:
	var rate := 5.5 if kind != "babushka" else 3.5
	var s := sin(_t * rate)
	if moving:
		_pose(_legs[0], -s * 0.5, 0.15 + maxf(0.0, cos(_t * rate)) * 0.6)
		_pose(_legs[1], s * 0.5, 0.15 + maxf(0.0, -cos(_t * rate)) * 0.6)
		_pose(_arms[0], s * 0.35, -0.3)
		_pose(_arms[1], -s * 0.35, -0.3)
		_rig.position.y = -absf(cos(_t * rate)) * 0.03 * M
		_head.rotation = 0.0
	else:
		_pose(_legs[0], 0.05, 0.1)
		_pose(_legs[1], -0.05, 0.1)
		_rig.position.y = 0.0
		if kind == "liquidator":
			# Digging: both arms drive the shovel down and lever it up.
			var dig := sin(_t * 2.6)
			_pose(_arms[0], -0.9 + dig * 0.5, -0.6)
			_pose(_arms[1], -0.6 + dig * 0.5, -0.8)
			_head.rotation = 0.35
		elif kind == "soldier":
			_pose(_arms[0], 0.05, -0.1)
			_pose(_arms[1], -0.05, -0.1)
			_head.rotation = sin(_t * 0.6) * 0.3
		else:
			_pose(_arms[0], 0.1, -0.2)
			_pose(_arms[1], -0.2, -0.6)
			_head.rotation = 0.2


func _animate_dog(moving: bool) -> void:
	var rate := 11.0
	var s := sin(_t * rate)
	for i in 4:
		var ph := s if i % 2 == 0 else -s
		(_legs[i][0] as Node2D).rotation = ph * 0.6 if moving else 0.0
	_head.rotation = 0.0 if moving else 0.6 + sin(_t * 3.0) * 0.1  # Sniffing the ground.
	if _tool != null:
		_tool.rotation = sin(_t * (14.0 if moving else 4.0)) * 0.35  # Tail.


func _pose(limb: Array, a: float, b: float) -> void:
	(limb[0] as Node2D).rotation = a
	(limb[1] as Node2D).rotation = b


func _paint(n: Node) -> void:
	for c in n.get_children():
		if c is Polygon2D:
			(c as Polygon2D).color = tint
		_paint(c)


## A person, side on. Heights in metres.
func _build_person(h: float, scarf: bool) -> void:
	var k := h / 1.8
	_legs.append(LB.limb(_rig, Vector2(-1, -0.9 * M * k), 0.46 * M * k, 0.44 * M * k, 0.13 * M * k))
	_arms.append(LB.limb(_rig, Vector2(-2, -1.45 * M * k), 0.33 * M * k, 0.3 * M * k, 0.1 * M * k))
	var body: Array
	if kind == "liquidator":
		# A loose protective suit with a hood.
		body = [Vector2(-0.24, 1.5), Vector2(0.2, 1.5), Vector2(0.26, 0.85), Vector2(-0.28, 0.85)]
	elif kind == "soldier":
		# A long greatcoat flaring at the hem.
		body = [Vector2(-0.2, 1.5), Vector2(0.2, 1.5), Vector2(0.3, 0.55), Vector2(-0.32, 0.55)]
	else:
		# A heavy coat and a long skirt.
		body = [Vector2(-0.22, 1.35), Vector2(0.2, 1.35), Vector2(0.32, 0.35), Vector2(-0.34, 0.35)]
	var b := []
	for p in body:
		b.append(p * k)
	LB.polygon(_rig, b)
	_head = Node2D.new()
	_head.position = Vector2(0.02 * M, -1.62 * M * k)
	_rig.add_child(_head)
	var skull := Polygon2D.new()
	skull.polygon = LB.ellipse(Vector2.ZERO, 0.13 * M * k, 0.15 * M * k)
	_head.add_child(skull)
	match kind:
		"liquidator":
			LB.polygon(_head, [Vector2(-0.17, 0.12), Vector2(0.1, 0.17), Vector2(0.17, 0.0), Vector2(0.1, -0.16), Vector2(-0.16, -0.14)])
			# Gas mask: goggles bulge and a filter canister at the snout.
			var can := Polygon2D.new()
			can.polygon = LB.ellipse(Vector2(0.2 * M * k, 0.07 * M * k), 0.06 * M * k, 0.07 * M * k)
			_head.add_child(can)
			_tool = Node2D.new()
			_tool.rotation = 0.3
			(_arms[0][1] as Node2D).add_child(_tool)
			LB.polygon(_tool, [Vector2(-0.02, 0.3), Vector2(0.02, 0.3), Vector2(0.03, -0.85), Vector2(-0.01, -0.85)])
			LB.polygon(_tool, [Vector2(-0.09, -0.85), Vector2(0.11, -0.85), Vector2(0.08, -1.08), Vector2(-0.06, -1.08)])
		"soldier":
			LB.polygon(_head, [Vector2(-0.16, 0.12), Vector2(0.16, 0.12), Vector2(0.24, 0.07), Vector2(0.15, 0.04), Vector2(-0.15, 0.04)])
			LB.polygon(_head, [Vector2(-0.14, 0.12), Vector2(0.13, 0.12), Vector2(0.11, 0.22), Vector2(-0.12, 0.22)])
		"babushka":
			LB.polygon(_head, [Vector2(-0.17, -0.05), Vector2(-0.14, 0.12), Vector2(0.05, 0.18), Vector2(0.14, 0.08), Vector2(-0.22, -0.2)])
			var bag := Node2D.new()
			bag.position = Vector2(0, 0.28 * M)
			(_arms[0][1] as Node2D).add_child(bag)
			LB.polygon(bag, [Vector2(-0.14, 0.0), Vector2(0.14, 0.0), Vector2(0.17, -0.3), Vector2(-0.17, -0.3)])
	_legs.append(LB.limb(_rig, Vector2(1, -0.9 * M * k), 0.46 * M * k, 0.44 * M * k, 0.13 * M * k))
	_arms.append(LB.limb(_rig, Vector2(2, -1.45 * M * k), 0.33 * M * k, 0.3 * M * k, 0.1 * M * k))


func _build_dog() -> void:
	LB.polygon(_rig, [Vector2(-0.45, 0.55), Vector2(0.35, 0.6), Vector2(0.38, 0.38), Vector2(-0.42, 0.36)])
	for lx: float in [-0.36, -0.26, 0.24, 0.32]:
		_legs.append(LB.limb(_rig, LB.px(lx, 0.42), 0.2 * M, 0.2 * M, 0.07 * M))
	_head = Node2D.new()
	_head.position = LB.px(0.36, 0.58)
	_rig.add_child(_head)
	LB.polygon(_head, [Vector2(-0.04, 0.0), Vector2(0.1, 0.12), Vector2(0.3, 0.02), Vector2(0.28, -0.06), Vector2(0.02, -0.08)])
	LB.polygon(_head, [Vector2(0.04, 0.1), Vector2(0.09, 0.22), Vector2(0.12, 0.1)])
	_tool = Node2D.new()
	_tool.position = LB.px(-0.44, 0.55)
	_rig.add_child(_tool)
	LB.polygon(_tool, [Vector2(0.0, 0.03), Vector2(-0.3, 0.18), Vector2(-0.28, 0.12), Vector2(0.0, -0.03)])
