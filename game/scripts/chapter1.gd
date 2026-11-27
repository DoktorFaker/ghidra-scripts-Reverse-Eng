extends Node3D
## Chapter 1: The Grand Marlowe Hotel (sinking).
## Rooms run left to right along X; Z is depth (-3 back wall .. +3 camera side).
##
##   0-16  Flooded lift lobby  - jump the luggage, crawl under the collapsed ceiling
##  16-32  Laundry             - push the crate, climb to the service key
##  32-56  Guest corridor      - the Bellhop patrols; ring the bell, hide under tables
##  56-76  Kitchen             - the chase; jump the counter, crawl under the pot rack
##  76-80  Service stairs      - down, below the waterline (end of chapter)

const LB := preload("res://scripts/level_builder.gd")
const DoorScript := preload("res://scripts/door.gd")
const PickupScript := preload("res://scripts/pickup.gd")
const BellScript := preload("res://scripts/bell.gd")

const FLOOR := Color(0.15, 0.17, 0.17)
const LOBBY_WALL := Color(0.3, 0.25, 0.22)
const LAUNDRY_WALL := Color(0.24, 0.29, 0.31)
const CORRIDOR_WALL := Color(0.34, 0.17, 0.16)
const KITCHEN_WALL := Color(0.3, 0.31, 0.28)
const STAIR_WALL := Color(0.2, 0.22, 0.22)
const WOOD := Color(0.3, 0.19, 0.11)
const METAL := Color(0.4, 0.42, 0.42)
const BRASS := Color(0.72, 0.55, 0.24)
const LINEN := Color(0.78, 0.78, 0.72)
const WATER := Color(0.12, 0.3, 0.34, 0.55)
const INVISIBLE := Color(0, 0, 0, 0)

var nav_region: NavigationRegion3D
var geo: Node3D

var player_spawn := Vector3(1.5, 0.1, 0.0)
var stalker_spawn := Vector3(52.0, 0.1, 0.0)
var chase_spawn := Vector3(45.0, 0.1, 0.5)
var chase_trigger_x := 57.5
var end_x := 77.6
var patrol: Array[Vector3] = [Vector3(37, 0, 0.5), Vector3(53.5, 0, 1.5), Vector3(44.5, 0, -0.3), Vector3(50, 0, 2.0)]
var water_zones: Array[AABB] = []
var hide_zones: Array[AABB] = []
var radio_points: Array[Vector3] = [
	Vector3(14.8, 0.0, 2.2), Vector3(30.8, 0.0, 2.3), Vector3(55.0, 0.0, 2.4),
	Vector3(74.6, 0.0, 2.4), Vector3(79.6, -1.5, 2.0)]
## {x, pos}: passing x makes pos the respawn point.
var checkpoints: Array = []
## {x0, x1, pos, look}: the fixed camera used while the player's x is in range.
var camera_zones: Array = []
## {x, text, dur}: shown once when the player passes x.
var hints: Array = []

var crate: RigidBody3D
var staff_door
var exit_door
var service_key
var bell

var _flicker: Array = []
var _t := 0.0


func build() -> void:
	nav_region = NavigationRegion3D.new()
	nav_region.name = "Geometry"
	add_child(nav_region)
	geo = nav_region
	_shell()
	_lift_lobby()
	_laundry()
	_corridor()
	_kitchen()
	_stairwell()


## Bakes the walkable area for the stalkers from the static geometry. The
## Bellhop is 2.2 m tall, so crawl spaces and the gaps under tables are
## places it cannot follow.
func bake_navigation() -> void:
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	nm.agent_height = 2.25
	nm.agent_radius = 0.5
	nm.agent_max_climb = 0.25
	nav_region.navigation_mesh = nm
	nav_region.bake_navigation_mesh(false)


func _process(delta: float) -> void:
	_t += delta
	for f in _flicker:
		var light: OmniLight3D = f["light"]
		var base: float = f["base"]
		match f["mode"]:
			"flicker":
				light.light_energy = base * (0.08 if randf() < 0.05 else randf_range(0.85, 1.05))
			"pulse":
				light.light_energy = base * (0.55 + 0.45 * sin(_t * 3.0))


func _add_light(pos: Vector3, color: Color, energy: float, light_range: float, mode: String = "") -> OmniLight3D:
	var l := LB.omni(geo, pos, color, energy, light_range)
	if mode != "":
		_flicker.append({"light": l, "base": energy, "mode": mode})
	return l


func _shell() -> void:
	LB.box(geo, Vector3(38.5, -0.25, 0), Vector3(77.4, 0.5, 6.8), FLOOR)
	var walls := [[0.0, 16.0, LOBBY_WALL], [16.0, 32.0, LAUNDRY_WALL], [32.0, 56.0, CORRIDOR_WALL],
		[56.0, 76.0, KITCHEN_WALL], [76.0, 80.4, STAIR_WALL]]
	for w in walls:
		var a: float = w[0]
		var b: float = w[1]
		var c: Color = w[2]
		LB.box(geo, Vector3((a + b) * 0.5, 2.5, -3.2), Vector3(b - a, 5.0, 0.4), c)
		# Darker wainscot panelling along the bottom of the back wall.
		LB.box(geo, Vector3((a + b) * 0.5, 0.6, -2.98), Vector3(b - a, 1.2, 0.04), c.darkened(0.45), false)
	LB.box(geo, Vector3(40.0, 2.5, 3.2), Vector3(80.8, 5.0, 0.4), INVISIBLE)  # Camera-side wall.
	LB.box(geo, Vector3(-0.2, 2.5, 0), Vector3(0.4, 5.0, 6.8), LOBBY_WALL)
	LB.box(geo, Vector3(80.4, 1.0, 0), Vector3(0.4, 8.0, 6.8), STAIR_WALL)


func _lift_lobby() -> void:
	# The lift Pell wakes up in.
	LB.box(geo, Vector3(1.5, 2.75, 0), Vector3(3.0, 0.3, 6.0), METAL)
	LB.partition(geo, 3.0, -1.2, 1.2, 2.6, METAL, -3.0, 3.0, 2.9, 0.2)
	LB.box(geo, Vector3(3.15, 1.3, -0.95), Vector3(0.06, 2.6, 0.5), METAL.darkened(0.3), false)
	LB.box(geo, Vector3(3.15, 1.3, 1.05), Vector3(0.06, 2.6, 0.3), METAL.darkened(0.3), false)
	# Knee-deep water.
	water_zones.append(AABB(Vector3(-0.5, -1.0, -3.2), Vector3(11.5, 1.6, 6.4)))
	LB.box(geo, Vector3(5.25, 0.05, 0), Vector3(11.0, 0.1, 6.0), WATER, false)
	# Fallen luggage barrier: jump it.
	LB.box(geo, Vector3(7.6, 0.35, 0), Vector3(1.2, 0.7, 6.0), Color(0.28, 0.16, 0.12))
	LB.box(geo, Vector3(7.4, 0.9, -2.4), Vector3(0.9, 0.4, 1.0), Color(0.45, 0.32, 0.2))
	LB.box(geo, Vector3(7.8, 0.85, 2.3), Vector3(0.8, 0.3, 1.0), Color(0.2, 0.28, 0.3))
	# Collapsed ceiling: only a crawl gap underneath.
	LB.box(geo, Vector3(13.0, 2.975, 0), Vector3(1.0, 4.05, 6.0), WOOD.darkened(0.2))
	LB.box(geo, Vector3(13.0, 0.95, 0), Vector3(1.3, 0.12, 6.0), WOOD, false)
	LB.box(geo, Vector3(12.3, 0.2, -2.5), Vector3(0.5, 0.4, 0.6), Color(0.35, 0.33, 0.3))
	LB.partition(geo, 16.0, -1.0, 1.0, 2.6, LOBBY_WALL)
	_add_light(Vector3(1.5, 2.3, 0), Color(0.7, 0.85, 1.0), 1.2, 5.0, "flicker")
	_add_light(Vector3(9.0, 3.8, -1.0), Color(0.4, 0.7, 0.75), 0.9, 9.0)
	checkpoints.append({"x": -1.0, "pos": player_spawn})
	camera_zones.append({"x0": -10.0, "x1": 16.0, "pos": Vector3(8.0, 4.2, 10.5), "look": Vector3(8.0, 1.2, 0)})
	hints.append({"x": -1.0, "text": "Move: WASD / arrows    Run: Shift (loud)    Crouch: Ctrl    Jump: Space    Use: E", "dur": 7.0})
	hints.append({"x": 5.0, "text": "Climb over the luggage: [Space] to jump.", "dur": 4.0})
	hints.append({"x": 10.8, "text": "Too low to walk under. Hold [Ctrl] to crawl.", "dur": 4.0})


func _laundry() -> void:
	for i in 4:
		var x := 17.5 + i * 1.05
		LB.box(geo, Vector3(x, 0.6, -2.5), Vector3(1.0, 1.2, 1.0), Color(0.6, 0.62, 0.6))
		var door := LB.mesh(LB.cylinder(0.3, 0.04), Vector3(x, 0.65, -1.98), Color(0.1, 0.12, 0.14))
		door.rotation.x = PI * 0.5
		geo.add_child(door)
	# Tall linen cabinet. The key sits on top: out of reach from the floor.
	LB.box(geo, Vector3(28.75, 1.1, -2.3), Vector3(3.5, 2.2, 1.4), WOOD)
	for i in 3:
		LB.box(geo, Vector3(27.7 + i * 1.05, 1.1, -1.58), Vector3(0.9, 1.9, 0.04), WOOD.lightened(0.1), false)
	service_key = PickupScript.new()
	service_key.setup("service_key", "Service key")
	service_key.position = Vector3(29.6, 2.45, -2.4)
	geo.add_child(service_key)
	# The crate you push under the cabinet.
	crate = RigidBody3D.new()
	crate.name = "Crate"
	crate.mass = 5.0
	crate.lock_rotation = true
	crate.linear_damp = 1.5
	var pm := PhysicsMaterial.new()
	pm.friction = 0.35
	crate.physics_material_override = pm
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3.ONE
	cs.shape = sh
	crate.add_child(cs)
	crate.add_child(LB.mesh(BoxMesh.new(), Vector3.ZERO, Color(0.45, 0.32, 0.18), Vector3.ONE))
	crate.add_child(LB.mesh(BoxMesh.new(), Vector3(0, 0, 0.51), Color(0.3, 0.2, 0.1), Vector3(0.9, 0.12, 0.02)))
	crate.position = Vector3(23.5, 0.5, 1.0)
	add_child(crate)
	# Sheets hanging from a line.
	for i in 5:
		LB.box(geo, Vector3(18.5 + i * 1.6, 3.3, -0.5 + (i % 2) * 0.6), Vector3(1.1, 1.2, 0.02), Color(LINEN, 0.85), false)
	LB.box(geo, Vector3(22.0, 3.92, 0), Vector3(9.0, 0.02, 0.02), Color(0.2, 0.2, 0.2), false)
	staff_door = DoorScript.new()
	staff_door.setup(Vector3(0.2, 2.6, 2.0), WOOD.darkened(0.2), "service_key", false,
		"Locked. A staff door - you need a service key.")
	staff_door.position = Vector3(32.0, 0, 0)
	geo.add_child(staff_door)
	LB.partition(geo, 32.0, -1.0, 1.0, 2.6, LAUNDRY_WALL)
	_add_light(Vector3(24.0, 4.3, 0), Color(0.85, 0.95, 1.0), 1.6, 11.0, "flicker")
	checkpoints.append({"x": 16.5, "pos": Vector3(17.0, 0.1, 0.5)})
	camera_zones.append({"x0": 16.0, "x1": 32.0, "pos": Vector3(24.0, 4.6, 10.5), "look": Vector3(24.0, 1.4, 0)})
	hints.append({"x": 17.0, "text": "Something glints on top of the linen cabinet.", "dur": 4.0})
	hints.append({"x": 21.5, "text": "Walk into the crate to push it.", "dur": 4.0})


func _corridor() -> void:
	# Reception desk with the service bell.
	LB.box(geo, Vector3(34.5, 0.5, -2.4), Vector3(2.0, 1.0, 1.2), WOOD)
	LB.box(geo, Vector3(34.5, 1.02, -2.4), Vector3(2.1, 0.05, 1.3), WOOD.lightened(0.15), false)
	bell = BellScript.new()
	bell.position = Vector3(34.5, 1.05, -2.1)
	geo.add_child(bell)
	for tx in [40.0, 49.0]:
		_table(tx)
	for i in 4:
		var sx := 36.0 + i * 6.0
		LB.box(geo, Vector3(sx, 2.9, -2.9), Vector3(0.2, 0.3, 0.15), BRASS, false)
		_add_light(Vector3(sx, 2.9, -2.6), Color(1.0, 0.7, 0.4), 0.9, 5.5, "flicker" if i % 2 == 0 else "")
		LB.box(geo, Vector3(sx + 3.0, 2.4, -2.97), Vector3(1.1, 0.8, 0.04), Color(0.12, 0.1, 0.08), false)
		LB.box(geo, Vector3(sx + 3.0, 2.4, -2.95), Vector3(0.9, 0.6, 0.02), Color(0.25, 0.3, 0.28), false)
	LB.box(geo, Vector3(44.0, 0.01, 0.6), Vector3(23.0, 0.02, 2.2), Color(0.35, 0.08, 0.1), false)  # Runner carpet.
	LB.partition(geo, 56.0, -1.0, 1.0, 2.6, CORRIDOR_WALL)
	checkpoints.append({"x": 32.6, "pos": Vector3(33.0, 0.1, 1.0)})
	camera_zones.append({"x0": 32.0, "x1": 44.0, "pos": Vector3(38.0, 4.2, 10.0), "look": Vector3(38.0, 1.2, 0)})
	camera_zones.append({"x0": 44.0, "x1": 56.0, "pos": Vector3(50.0, 4.2, 10.0), "look": Vector3(50.0, 1.2, 0)})
	hints.append({"x": 33.0, "text": "Something tall walks these halls. It cannot see you, but it hears everything.", "dur": 5.5})
	hints.append({"x": 36.0, "text": "Ring the bell to lure it away. Crouch under tables to hide.", "dur": 5.0})


func _table(x: float) -> void:
	LB.box(geo, Vector3(x, 0.92, -1.8), Vector3(1.8, 0.14, 1.6), WOOD)
	for sx in [-0.8, 0.8]:
		for sz in [-0.7, 0.7]:
			LB.box(geo, Vector3(x + sx, 0.43, -1.8 + sz), Vector3(0.08, 0.86, 0.08), WOOD.darkened(0.3), false)
	LB.box(geo, Vector3(x, 0.66, -0.98), Vector3(1.84, 0.42, 0.03), Color(LINEN, 0.92), false)  # Tablecloth.
	LB.box(geo, Vector3(x - 0.3, 1.1, -1.9), Vector3(0.2, 0.22, 0.2), Color(0.5, 0.5, 0.55), false)
	hide_zones.append(AABB(Vector3(x - 0.9, -0.5, -2.7), Vector3(1.8, 1.4, 1.75)))


func _kitchen() -> void:
	# Prep counter: jump over it, or go round the front.
	LB.box(geo, Vector3(60.6, 0.55, -0.8), Vector3(1.2, 1.1, 4.4), METAL)
	# Pot rack wall: crawl under it. The Bellhop must detour round the back.
	LB.box(geo, Vector3(66.5, 2.9, 0.9), Vector3(1.0, 4.2, 4.2), Color(0.38, 0.3, 0.22))
	LB.box(geo, Vector3(66.5, 0.86, 0.9), Vector3(1.1, 0.12, 4.3), METAL, false)
	for i in 4:
		for side in [-1.0, 1.0]:
			var pot := LB.mesh(LB.cylinder(0.17, 0.24), Vector3(66.5 + side * 0.68, 1.35 + (i % 2) * 0.45, -0.5 + i * 0.95),
				Color(0.55, 0.38, 0.25))
			geo.add_child(pot)
	LB.box(geo, Vector3(71.0, 0.5, -2.6), Vector3(3.0, 1.0, 0.8), Color(0.2, 0.2, 0.2))  # Stoves.
	exit_door = DoorScript.new()
	exit_door.setup(Vector3(0.25, 2.6, 2.0), METAL.darkened(0.4), "", true)
	exit_door.position = Vector3(76.0, 0, 0)
	geo.add_child(exit_door)
	LB.partition(geo, 76.0, -1.0, 1.0, 2.6, KITCHEN_WALL)
	_add_light(Vector3(61.0, 4.3, 0.5), Color(0.9, 1.0, 0.9), 1.6, 11.0, "flicker")
	_add_light(Vector3(70.0, 4.0, -2.0), Color(1.0, 0.15, 0.1), 1.5, 10.0, "pulse")
	checkpoints.append({"x": 56.4, "pos": Vector3(56.9, 0.1, 0.0)})
	camera_zones.append({"x0": 56.0, "x1": 76.0, "pos": Vector3(66.0, 5.0, 12.5), "look": Vector3(66.0, 1.2, 0)})
	hints.append({"x": 63.5, "text": "Crawl under the pot rack! [Ctrl]", "dur": 3.0})
	hints.append({"x": 73.0, "text": "[E] Heave the door open!", "dur": 3.0})


func _stairwell() -> void:
	for i in 6:
		var top := -0.25 * (i + 1)
		LB.box(geo, Vector3(77.45 + i * 0.5, top - 1.0, 0), Vector3(0.5, 2.0, 6.0), Color(0.25, 0.25, 0.24))
	LB.box(geo, Vector3(80.0, -2.0, 0), Vector3(1.0, 1.0, 6.0), FLOOR)
	_add_light(Vector3(79.0, -0.5, 0), Color(0.3, 0.8, 0.6), 1.0, 6.0, "pulse")
	camera_zones.append({"x0": 76.0, "x1": 999.0, "pos": Vector3(78.0, 3.0, 8.0), "look": Vector3(78.5, -0.3, 0)})
