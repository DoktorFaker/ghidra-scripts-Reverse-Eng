extends Node2D
## Chapter 1: the grounds of the sinking Grand Marlowe Hotel, at night.
## Layout is in metres, y up, ground top at 0. The play layer is black;
## parallax layers behind are greys that fade into the fog; black shapes
## in front scroll past faster than the play layer.
##
##    0-22   Garden path    jump a step, grab and climb a wall
##   22-40   Service yard   push a crate onto the plate to lift the shutter
##   40-60   Loading dock   push a crate off the dock, use it to climb a high wall
##   60-92   Courtyard      a searchlight sweeps; hide behind the carts
##   92-126  Kitchen yard   the Bellhop bursts out; run, and jump the flooded gap
##  126-154  Basement       wade through the flooded cellar and climb out
##  154-201  Hedge garden   the Gardener walks with his lantern; hide in the bushes,
##                          pull the lever (he hears it) and slip through the gate
##  201-250  Orchard road   take the bike, outrun the Bellhop, jump the ravine
##  250-262  Boathouse      the jetty, and the end of the chapter

const LB := preload("res://scripts/level_builder.gd")
const PlateScript := preload("res://scripts/plate.gd")
const ShutterScript := preload("res://scripts/shutter.gd")
const SearchlightScript := preload("res://scripts/searchlight.gd")
const GardenerScript := preload("res://scripts/gardener.gd")
const LeverScript := preload("res://scripts/lever.gd")
const BikeScript := preload("res://scripts/bike.gd")
const CrowScript := preload("res://scripts/crow.gd")
const M := 64.0

const FAR := Color(0.5, 0.5, 0.48)
const MID := Color(0.36, 0.36, 0.35)
const NEAR := Color(0.2, 0.2, 0.2)

var player_spawn := LB.px(1.0, 0.05)
var bellhop_door := LB.px(95.0, 0.0)
var chase_trigger_x := 98.0 * M
var pit_edge := LB.px(115.4, 0.0)
var after_pit_checkpoint := 5
var bike_checkpoint := 7
var after_ravine_checkpoint := 8
var ravine_edge := LB.px(229.6, 1.55)
var bike_chase_spawn := LB.px(202.0, 0.0)
var end_x := 257.5 * M

## {x, pos} in pixels: passing x makes pos the respawn point.
var checkpoints: Array = [
	{"x": -9999.0, "pos": LB.px(1.0, 0.05)},
	{"x": 21.0 * M, "pos": LB.px(21.5, 0.05)},
	{"x": 39.5 * M, "pos": LB.px(39.8, 0.05)},
	{"x": 59.0 * M, "pos": LB.px(59.5, 0.05)},
	{"x": 92.0 * M, "pos": LB.px(92.5, 0.05)},
	{"x": 119.6 * M, "pos": LB.px(120.6, 0.05)},
	{"x": 155.0 * M, "pos": LB.px(155.5, 0.05)},
	{"x": 201.0 * M, "pos": LB.px(201.5, 0.05)},
	{"x": 237.0 * M, "pos": LB.px(238.0, 0.05)},
]
## {x0, x1, zoom, lift, lead}: how the camera frames each stretch (metres).
var camera_zones: Array = [
	{"x0": -99.0, "x1": 60.0, "zoom": 1.1, "lift": 3.2, "lead": 1.6},
	{"x0": 60.0, "x1": 92.0, "zoom": 0.78, "lift": 4.4, "lead": 0.5},
	{"x0": 92.0, "x1": 126.0, "zoom": 0.95, "lift": 3.1, "lead": 3.0},
	{"x0": 126.0, "x1": 154.0, "zoom": 1.1, "lift": 2.6, "lead": 1.2},
	{"x0": 154.0, "x1": 201.0, "zoom": 0.86, "lift": 3.5, "lead": 1.2},
	{"x0": 201.0, "x1": 248.0, "zoom": 0.74, "lift": 3.3, "lead": 4.5},
	{"x0": 248.0, "x1": 999.0, "zoom": 1.0, "lift": 2.8, "lead": 1.0},
]
## Falling in here drowns you (pixels).
var death_zones: Array[Rect2] = [Rect2(LB.px(116.0, -0.7), Vector2(3.0, 6.0) * M),
	Rect2(LB.px(230.1, -0.8), Vector2(6.4, 8.0) * M)]
## Bushes Pell can hide in, and water Pell wades through (pixels).
var hide_zones: Array[Rect2] = []
var water_zones: Array[Rect2] = [Rect2(LB.px(130.0, -0.55), Vector2(20.0, 1.0) * M)]
## What the main ground is made of, by stretch: [x0, x1, surface] in pixels.
var surface_regions: Array = [
	[-9999.0, 22.0 * M, "grass"], [22.0 * M, 92.0 * M, "stone"], [92.0 * M, 119.0 * M, "grass"],
	[119.0 * M, 154.0 * M, "stone"], [154.0 * M, 9999.0 * M, "grass"]]

var crates: Array[RigidBody2D] = []
var crate_yard: RigidBody2D
var crate_dock: RigidBody2D
var plate
var shutter
var searchlight
var gardener
var lever
var gate
var bike
var crows: Array = []
var lamps: Array = []

var lane: Node2D
var _rng := RandomNumberGenerator.new()


func build() -> void:
	_rng.seed = 1931
	_parallax_far()
	_parallax_mid()
	_parallax_near()
	lane = Node2D.new()
	lane.name = "Lane"
	add_child(lane)
	_ground()
	_garden_path()
	_service_yard()
	_loading_dock()
	_courtyard()
	_kitchen_yard()
	_basement()
	_hedge_garden()
	_orchard_road()
	_boathouse()
	_foreground()


# --- Parallax backdrop -------------------------------------------------------------

## A parallax layer whose contents are blurred by `blur` (depth of field).
func _layer(scroll: float, z: int, blur: float) -> Node2D:
	var p := Parallax2D.new()
	p.scroll_scale = Vector2(scroll, scroll * 0.6 + 0.4)
	p.z_index = z
	add_child(p)
	if blur <= 0.0:
		return p
	return LB.blur_group(p, blur)


func _fog_band(parent: Node, x0: float, x1: float, y0: float, y1: float, alpha: float) -> void:
	var pg := Polygon2D.new()
	pg.polygon = LB.pts([Vector2(x0, y1), Vector2(x1, y1), Vector2(x1, y0), Vector2(x0, y0)])
	pg.vertex_colors = PackedColorArray([Color(0.75, 0.75, 0.72, 0.0), Color(0.75, 0.75, 0.72, 0.0),
		Color(0.75, 0.75, 0.72, alpha), Color(0.75, 0.75, 0.72, alpha)])
	parent.add_child(pg)


func _parallax_far() -> void:
	var p := _layer(0.2, -30, 2.6)
	# Distant rooftops, towers and chimneys of the old town.
	var x := -40.0
	while x < 80.0:
		var w := _rng.randf_range(4.0, 9.0)
		var h := _rng.randf_range(9.0, 19.0)
		LB.polygon(p, [Vector2(x, -6), Vector2(x + w, -6), Vector2(x + w, h), Vector2(x + w * 0.5, h + _rng.randf_range(0.5, 3.0)), Vector2(x, h)], FAR)
		if _rng.randf() < 0.4:
			LB.rect(p, x + w * 0.7, h, x + w * 0.7 + 0.6, h + 2.5, FAR, false)
		x += w + _rng.randf_range(-1.0, 1.5)
	_fog_band(p, -40, 90, -6, 7, 0.55)


func _parallax_mid() -> void:
	var p := _layer(0.45, -20, 1.6)
	# The hotel: one long, uneven building with towers, gables and chimneys.
	var x := -30.0
	while x < 150.0:
		var w := _rng.randf_range(4.0, 8.0)
		var h := _rng.randf_range(2.5, 5.5)
		var roof := _rng.randi() % 3
		var shape: Array = [Vector2(x - 0.2, -6), Vector2(x + w + 0.2, -6), Vector2(x + w + 0.2, h)]
		if roof == 0:
			shape.append(Vector2(x + w * 0.5, h + w * 0.45))  # Gable.
		elif roof == 1:
			shape.append_array([Vector2(x + w * 0.65, h), Vector2(x + w * 0.62, h + 3.5), Vector2(x + w * 0.5, h + 5.0), Vector2(x + w * 0.38, h + 3.5), Vector2(x + w * 0.35, h)])  # Spire.
		shape.append(Vector2(x - 0.2, h))
		LB.polygon(p, shape, MID)
		if _rng.randf() < 0.5:
			LB.rect(p, x + w * 0.2, h, x + w * 0.2 + 0.5, h + 1.6, MID, false)  # Chimney.
		for wy: float in [0.6, 2.8]:
			if wy < h - 1.2:
				var wx := x + 0.8
				while wx < x + w - 1.2:
					if _rng.randf() < 0.6:
						var lit := _rng.randf() < 0.08
						var arch: Array = [Vector2(wx, wy), Vector2(wx + 0.7, wy), Vector2(wx + 0.7, wy + 1.3), Vector2(wx + 0.35, wy + 1.6), Vector2(wx, wy + 1.3)]
						LB.polygon(p, arch, Color(0.58, 0.58, 0.55) if lit else Color(0.3, 0.3, 0.29))
					wx += 1.5
		x += w
	# Light falling through the fog in shafts.
	for sx: float in [8.0, 31.0, 58.0, 84.0]:
		var shaft := LB.polygon(p, [Vector2(sx, 18), Vector2(sx + 3.0, 18), Vector2(sx + 9.0, -2), Vector2(sx + 4.5, -2)], Color(1, 1, 0.95, 0.07))
		shaft.material = LB.additive()
	_fog_band(p, -30, 160, -6, 5, 0.5)


func _parallax_near() -> void:
	var p := _layer(0.75, -10, 0.8)
	# Dead garden trees, iron fences and lamp posts between the lane and the hotel.
	var x := -20.0
	while x < 235.0:
		var roll := _rng.randf()
		if roll < 0.45:
			_tree(p, x, _rng.randf_range(5.0, 8.5), NEAR)
		elif roll < 0.7:
			_fence(p, x, _rng.randf_range(4.0, 8.0))
		else:
			LB.rect(p, x, -4, x + 0.15, 4.2, NEAR, false)
			LB.rect(p, x - 0.35, 4.2, x + 0.5, 4.5, NEAR, false)
		x += _rng.randf_range(5.0, 10.0)
	var mound: Array = [Vector2(-30, -6)]
	var mx := -30.0
	var phase := _rng.randf() * 10.0
	while mx < 240.0:
		# Smooth rolling bushes: a few layered waves plus a little noise.
		var y := 0.35 + 0.45 * sin(mx * 0.35 + phase) + 0.25 * sin(mx * 0.9 + phase * 2.0) + _rng.randf_range(-0.05, 0.05)
		mound.append(Vector2(mx, y))
		mx += 0.4
	mound.append(Vector2(240, -6))
	LB.polygon(p, mound, NEAR)
	_fog_band(p, -30, 240, -6, 2.5, 0.35)


func _tree(parent: Node, x: float, height: float, color: Color) -> void:
	LB.polygon(parent, [Vector2(x - 0.35, -4), Vector2(x + 0.35, -4), Vector2(x + 0.12, height), Vector2(x - 0.1, height)], color)
	for i in 7:
		var y := height * _rng.randf_range(0.35, 1.0)
		var side := -1.0 if i % 2 == 0 else 1.0
		var length := _rng.randf_range(1.2, 3.2)
		var angle := _rng.randf_range(0.3, 1.0)
		var line := Line2D.new()
		var a := LB.px(x, y)
		var b := a + Vector2(side * cos(angle), -sin(angle)) * length * M
		var c := b + Vector2(side * 0.5, -0.4).normalized() * length * 0.4 * M
		line.points = PackedVector2Array([a, b, c])
		line.width = 7.0
		var curve := Curve.new()
		curve.add_point(Vector2(0, 1))
		curve.add_point(Vector2(1, 0.15))
		line.width_curve = curve
		line.default_color = color
		parent.add_child(line)


func _fence(parent: Node, x: float, length: float) -> void:
	LB.rect(parent, x, 1.6, x + length, 1.7, NEAR, false)
	LB.rect(parent, x, 0.5, x + length, 0.58, NEAR, false)
	var fx := x
	while fx <= x + length:
		LB.polygon(parent, [Vector2(fx - 0.04, -1), Vector2(fx + 0.04, -1), Vector2(fx + 0.04, 1.9), Vector2(fx, 2.05), Vector2(fx - 0.04, 1.9)], NEAR)
		fx += 0.35


func _foreground() -> void:
	# Big black shapes that sweep past in front of everything.
	var p := _layer(1.35, 20, 3.2)
	for x: float in [10.0, 38.0, 66.0, 97.0, 128.0, 160.0, 192.0, 221.0, 250.0, 276.0, 305.0, 334.0]:
		if _rng.randf() < 0.5:
			# A thick root or trunk rising out of frame.
			LB.polygon(p, [Vector2(x - 1.2, -3), Vector2(x + 1.0, -3), Vector2(x + 0.4, 12), Vector2(x - 0.3, 12)])
		else:
			# Weeds and grass in the dark foreground.
			for i in 12:
				var gx := x + _rng.randf_range(-2.0, 2.0)
				var gh := _rng.randf_range(0.6, 2.2)
				LB.polygon(p, [Vector2(gx - 0.08, -3), Vector2(gx + 0.08, -3), Vector2(gx + _rng.randf_range(-0.5, 0.5), gh - 0.2)])
	for x: float in [24.0, 82.0, 145.0, 236.0, 290.0]:
		# A chain hanging from above.
		LB.rect(p, x, 4.5, x + 0.06, 12.0, LB.BLACK, false)
		var hook := Polygon2D.new()
		hook.polygon = LB.ellipse(LB.px(x + 0.03, 4.4), 0.22 * M, 0.22 * M)
		hook.color = LB.BLACK
		p.add_child(hook)


# --- Play lane -------------------------------------------------------------------------

func _ground() -> void:
	LB.rect(lane, -6.0, -8.0, -3.0, 12.0)              # Left boundary.
	LB.rect(lane, -6.0, -8.0, 116.0, 0.0).set_meta("surface", "ground")
	LB.rect(lane, 116.0, -8.0, 119.0, -3.6)            # Bottom of the flooded gap.
	LB.rect(lane, 119.0, -8.0, 126.0, 0.0).set_meta("surface", "ground")
	for i in 4:
		LB.rect(lane, 126.0 + i, -8.0, 127.0 + i, -0.3 * (i + 1))
	LB.rect(lane, 130.0, -8.0, 150.0, -1.2).set_meta("surface", "stone")
	# Steps up out of the cellar: drawn as steps, walked as a slope.
	var stairs := StaticBody2D.new()
	stairs.set_meta("surface", "stone")
	var scp := CollisionPolygon2D.new()
	scp.polygon = LB.pts([Vector2(150.0, -1.2), Vector2(154.0, 0.0), Vector2(154.0, -8.0), Vector2(150.0, -8.0)])
	stairs.add_child(scp)
	lane.add_child(stairs)
	for i in 4:
		LB.rect(lane, 150.0 + i, -8.0, 151.0 + i, -0.9 + 0.3 * i, LB.BLACK, false)
	LB.rect(lane, 154.0, -8.0, 230.0, 0.0).set_meta("surface", "ground")
	LB.rect(lane, 230.0, -10.0, 236.6, -6.0)                     # Ravine floor.
	LB.rect(lane, 236.6, -8.0, 251.5, 0.0).set_meta("surface", "ground")
	LB.rect(lane, 251.5, -8.0, 262.0, -1.6)                       # Lake bed under the jetty.
	LB.rect(lane, 262.0, -8.0, 266.0, 14.0)                       # Far boundary.
	_ground_edge(-3.0, 116.0, 0.0)
	_ground_edge(119.0, 126.0, 0.0)
	_ground_edge(154.0, 226.0, 0.0)
	_ground_edge(236.6, 251.5, 0.0)


## Lumpy soil, stones and grass along a flat stretch of ground, so the
## silhouette never shows a ruler-straight edge.
func _ground_edge(x0: float, x1: float, top: float) -> void:
	var edge: Array = [Vector2(x0, top - 0.3)]
	var x := x0
	while x < x1:
		edge.append(Vector2(x, top + _rng.randf_range(-0.02, 0.07)))
		x += _rng.randf_range(0.3, 0.9)
	edge.append(Vector2(x1, top + 0.02))
	edge.append(Vector2(x1, top - 0.3))
	LB.polygon(lane, edge)
	x = x0 + 0.2
	while x < x1 - 0.2:
		var r := _rng.randf()
		if r < 0.55:
			var h := _rng.randf_range(0.08, 0.32)
			LB.blade(lane, [Vector2(x - 0.04, top), Vector2(x + 0.04, top), Vector2(x + _rng.randf_range(-0.15, 0.15), top + h)])
		elif r < 0.62:
			var stone := Polygon2D.new()
			stone.polygon = LB.ellipse(LB.px(x, top + 0.02), _rng.randf_range(0.1, 0.25) * M, _rng.randf_range(0.05, 0.1) * M, 10)
			stone.color = LB.BLACK
			lane.add_child(stone)
		x += _rng.randf_range(0.1, 0.45)


## Grass on top of a block and a few vines hanging down its sides.
func _dress(x0: float, x1: float, top: float, vines: int = 2) -> void:
	var x := x0 + 0.08
	while x < x1 - 0.08:
		var h := _rng.randf_range(0.05, 0.16)
		LB.polygon(lane, [Vector2(x - 0.025, top), Vector2(x + 0.025, top), Vector2(x + _rng.randf_range(-0.1, 0.1), top + h)])
		x += _rng.randf_range(0.12, 0.4)
	for i in vines:
		var vx := x0 + 0.05 if i % 2 == 0 else x1 - 0.05
		var line := Line2D.new()
		var length := _rng.randf_range(0.4, minf(1.2, top * 0.8))
		var pts_v := PackedVector2Array()
		for k in 6:
			pts_v.append(LB.px(vx + sin(k * 1.3 + i) * 0.04 + (0.02 if i % 2 == 0 else -0.02), top - length * k / 5.0))
		line.points = pts_v
		line.width = 3.0
		line.default_color = LB.BLACK
		lane.add_child(line)


func _water(x0: float, x1: float, top: float, bottom: float) -> void:
	var w := LB.polygon(lane, [Vector2(x0, bottom), Vector2(x1, bottom), Vector2(x1, top), Vector2(x0, top)], Color(0.32, 0.33, 0.32, 0.8))
	w.uv = PackedVector2Array([Vector2(0, 0), Vector2(0, 0), Vector2(0, 1), Vector2(0, 1)])
	w.material = LB.water_material()
	w.z_index = 4
	var shine := LB.rect(lane, x0, top - 0.03, x1, top, Color(0.75, 0.75, 0.72, 0.6), false)
	shine.z_index = 4


func _garden_path() -> void:
	_crow(9.5, 0.0)
	_crow(10.3, 0.0)
	_bench(17.5)
	LB.rect(lane, 6.0, 0.0, 8.0, 0.9).set_meta("surface", "stone")       # Low step: jump.
	_dress(6.0, 8.0, 0.9, 1)
	LB.rect(lane, 11.0, 0.0, 14.0, 1.7)     # Garden wall: grab and climb.
	LB.rect(lane, 10.9, 1.62, 14.1, 1.78).set_meta("surface", "stone")   # Coping stone.
	_dress(10.9, 14.1, 1.78, 3)


func _service_yard() -> void:
	_laundry(24.0, 29.5, 3.2)
	_lamp(33.0, 6.5, 2.2)
	crate_yard = _crate(24.5, 0.5)
	plate = PlateScript.new()
	plate.position = LB.px(31.8, 0.0)
	lane.add_child(plate)
	shutter = ShutterScript.new()
	shutter.position = LB.px(35.2, 1.6)
	lane.add_child(shutter)
	LB.rect(lane, 34.8, 3.2, 35.6, 12.0)    # Wall above the shutter.
	plate.changed.connect(shutter.set_open)
	# A cable runs from the plate, over a pulley, to the shutter.
	LB.rect(lane, 31.78, 0.0, 31.84, 3.5, LB.BLACK, false)
	LB.rect(lane, 31.8, 3.47, 34.8, 3.53, LB.BLACK, false)
	var pulley := Polygon2D.new()
	pulley.polygon = LB.ellipse(LB.px(31.8, 3.5), 0.16 * M, 0.16 * M)
	pulley.color = LB.BLACK
	lane.add_child(pulley)


func _loading_dock() -> void:
	_lamp(50.5, 6.5, 2.0)
	_crow(48.5, 0.0)
	LB.rect(lane, 41.0, 0.0, 47.0, 1.6).set_meta("surface", "wood")     # Dock: climb it.
	_dress(41.0, 47.0, 1.6, 2)
	crate_dock = _crate(44.6, 2.1)
	LB.rect(lane, 55.0, 0.0, 57.5, 3.2)     # High wall: needs the crate.
	LB.rect(lane, 54.9, 3.1, 57.6, 3.3).set_meta("surface", "stone")
	_dress(54.9, 57.6, 3.3, 3)


func _courtyard() -> void:
	_crow(61.5, 0.0)
	_urn(73.0)
	_urn(79.0)
	searchlight = SearchlightScript.new()
	searchlight.position = LB.px(76.0, 5.3)
	lane.add_child(searchlight)
	var pole := LB.rect(lane, 75.9, 0.0, 76.1, 5.2, Color(0.12, 0.12, 0.12), false)
	pole.z_index = -1
	# Laundry carts to hide behind.
	for x: float in [65.0, 70.5, 81.5, 87.0]:
		LB.rect(lane, x - 0.6, 0.3, x + 0.6, 1.4).set_meta("surface", "metal")
		LB.rect(lane, x - 0.7, 1.3, x + 0.7, 1.45, LB.BLACK, false)
		for wx: float in [-0.4, 0.4]:
			var wheel := Polygon2D.new()
			wheel.polygon = LB.ellipse(LB.px(x + wx, 0.15), 0.15 * M, 0.15 * M)
			wheel.color = LB.BLACK
			lane.add_child(wheel)


func _kitchen_yard() -> void:
	_lamp(103.0, 6.8, 2.4)
	for bx: float in [112.0, 112.9]:
		_barrel(bx)
	# The doorway the Bellhop comes out of (just behind the lane).
	var door := LB.rect(lane, 94.2, 0.0, 95.8, 2.8, Color(0.1, 0.1, 0.1), false)
	door.z_index = -2
	var frame := LB.rect(lane, 93.9, 2.8, 96.1, 3.1, Color(0.06, 0.06, 0.06), false)
	frame.z_index = -2
	LB.rect(lane, 101.0, 0.0, 101.6, 0.6)     # Bins: jump.
	LB.rect(lane, 106.0, 0.0, 110.0, 1.2).set_meta("surface", "metal")     # Coal bunker: climb.
	_dress(106.0, 110.0, 1.2, 2)
	_water(116.0, 119.0, -0.7, -3.6)
	# Broken railing at the edge of the gap.
	LB.rect(lane, 115.7, 0.0, 115.76, 1.1, LB.BLACK, false)
	LB.rect(lane, 115.7, 1.04, 116.4, 1.1, LB.BLACK, false)
	LB.rect(lane, 119.2, 0.0, 119.26, 0.8, LB.BLACK, false)


func _basement() -> void:
	var wall := LB.rect(lane, 128.0, -1.2, 150.0, 7.0, Color(0.1, 0.1, 0.1), false)
	wall.z_index = -3
	var arch := LB.polygon(lane, [Vector2(140, -1.2), Vector2(142.4, -1.2), Vector2(142.4, 1.0), Vector2(141.2, 1.7), Vector2(140, 1.0)], LB.BLACK)
	arch.z_index = -2
	LB.rect(lane, 128.0, 3.2, 150.0, 12.0)   # Low ceiling.
	_water(130.0, 150.0, -0.55, -1.2)
	_lamp(136.0, 3.2, 1.0, true)
	_lamp(146.0, 3.2, 0.8, true)


# --- Hedge garden: the Gardener ------------------------------------------------------

func _hedge_garden() -> void:
	_crow(157.5, 0.0)
	# Clipped hedges and a dry fountain just behind the lane.
	var hx := 156.0
	while hx < 200.0:
		var w := _rng.randf_range(2.5, 4.5)
		var h := _rng.randf_range(1.8, 2.6)
		var hedge := LB.polygon(lane, [Vector2(hx, 0), Vector2(hx + w, 0), Vector2(hx + w, h - 0.3),
			Vector2(hx + w - 0.3, h), Vector2(hx + 0.3, h), Vector2(hx, h - 0.3)], Color(0.17, 0.17, 0.17))
		hedge.z_index = -2
		hx += w + _rng.randf_range(0.6, 2.0)
	var basin := LB.polygon(lane, [Vector2(176.0, 0.0), Vector2(181.0, 0.0), Vector2(180.6, 0.7), Vector2(176.4, 0.7)], Color(0.06, 0.06, 0.06))
	basin.z_index = -1
	var statue := LB.polygon(lane, [Vector2(178.2, 0.7), Vector2(178.8, 0.7), Vector2(178.75, 2.2), Vector2(179.1, 2.6),
		Vector2(178.9, 2.9), Vector2(178.5, 3.05), Vector2(178.1, 2.9), Vector2(178.25, 2.2)], Color(0.06, 0.06, 0.06))
	statue.z_index = -1
	for bx: float in [159.5, 167.0, 175.0, 184.0, 191.0]:
		_bush(bx)
	_lamp(170.0, 6.0, 1.8)
	_lamp(187.0, 6.0, 1.8)
	gardener = GardenerScript.new()
	gardener.patrol_a = 162.0 * M
	gardener.patrol_b = 196.0 * M
	gardener.spawn = LB.px(196.0, 0.0)
	gardener.z_index = 1
	lane.add_child(gardener)
	gardener.reset()
	gardener.facing = 1.0
	lever = LeverScript.new()
	lever.position = LB.px(194.5, 0.0)
	lever.z_index = -1
	lane.add_child(lever)
	gate = ShutterScript.new()
	gate.style = "gate"
	gate.size = Vector2(0.2, 3.0) * M
	gate.lift = 2.6 * M
	gate.position = LB.px(199.0, 1.5)
	lane.add_child(gate)
	lever.pulled.connect(func() -> void: gate.set_open(true))
	LB.rect(lane, 198.6, 3.0, 199.4, 14.0)                       # Wall over the gate.
	var arch := LB.polygon(lane, [Vector2(197.6, 3.0), Vector2(200.4, 3.0), Vector2(200.4, 3.5), Vector2(199.0, 4.1), Vector2(197.6, 3.5)])
	arch.z_index = -1


## A dense bush Pell can crawl into and hide (hold down).
func _bush(x: float) -> void:
	var bush := Node2D.new()
	bush.z_index = 3
	lane.add_child(bush)
	for i in 9:
		var bx := x + _rng.randf_range(-0.75, 0.75)
		var by := _rng.randf_range(0.35, 0.95)
		var blob := Polygon2D.new()
		blob.polygon = LB.ellipse(LB.px(bx, by), _rng.randf_range(0.35, 0.55) * M, _rng.randf_range(0.3, 0.45) * M, 14)
		blob.color = LB.BLACK
		bush.add_child(blob)
	for i in 16:
		var lx := x + _rng.randf_range(-0.9, 0.9)
		var ly := _rng.randf_range(0.8, 1.35)
		LB.blade(bush, [Vector2(lx - 0.05, ly - 0.3), Vector2(lx + 0.05, ly - 0.3), Vector2(lx + _rng.randf_range(-0.2, 0.2), ly + 0.12)])
	hide_zones.append(Rect2(LB.px(x - 0.85, 1.4), Vector2(1.7, 1.4) * M))


# --- Orchard road: the bike ------------------------------------------------------------

func _orchard_road() -> void:
	_crow(205.0, 0.0)
	_crow(205.6, 0.0)
	# The boathouse door the Bellhop comes through.
	var door := LB.rect(lane, 201.3, 0.0, 202.7, 2.6, Color(0.1, 0.1, 0.1), false)
	door.z_index = -2
	bike = BikeScript.new()
	bike.add_to_group("bike")
	bike.position = LB.px(207.0, 0.0)
	bike.spawn = bike.position
	bike.z_index = 1
	lane.add_child(bike)
	# Fallen branches and a cart: hop them on the bike.
	LB.rect(lane, 214.0, 0.0, 214.8, 0.45).set_meta("surface", "wood")
	LB.rect(lane, 220.0, 0.0, 220.9, 0.55).set_meta("surface", "wood")
	# The ramp: a plank kicker at the edge of the ravine.
	var ramp := StaticBody2D.new()
	ramp.set_meta("surface", "wood")
	var cp := CollisionPolygon2D.new()
	cp.polygon = LB.pts([Vector2(226.0, 0.0), Vector2(229.0, 1.0), Vector2(230.0, 1.6), Vector2(230.0, -4.0), Vector2(226.0, -4.0)])
	ramp.add_child(cp)
	LB.polygon(ramp, [Vector2(226.0, 0.0), Vector2(229.0, 1.0), Vector2(230.0, 1.6), Vector2(230.0, -4.0), Vector2(226.0, -4.0)])
	lane.add_child(ramp)
	for sx: float in [227.0, 228.3, 229.6]:
		var strut := LB.rect(lane, sx, 0.0, sx + 0.08, 1.4, Color(0.1, 0.1, 0.1), false)
		strut.z_index = -1
	_water(230.0, 236.6, -2.6, -6.0)
	# A broken bridge hangs over the ravine.
	var plank := LB.polygon(lane, [Vector2(230.0, 0.0), Vector2(231.6, -0.9), Vector2(231.7, -0.75), Vector2(230.0, 0.15)])
	plank.z_index = -1
	var plank2 := LB.polygon(lane, [Vector2(236.6, 0.0), Vector2(235.2, -1.2), Vector2(235.1, -1.05), Vector2(236.6, 0.15)])
	plank2.z_index = -1
	# Orchard trees, a few on the lane itself.
	for tx: float in [211.0, 217.5, 224.0, 240.5]:
		var t := Node2D.new()
		t.z_index = -1
		lane.add_child(t)
		_tree(t, tx, _rng.randf_range(4.5, 6.0), Color(0.05, 0.05, 0.05))
	_lamp(222.0, 6.5, 2.2)
	# A stone wall: the bike can't go further.
	LB.rect(lane, 246.0, 0.0, 247.4, 1.4).set_meta("surface", "stone")
	_dress(246.0, 247.4, 1.4, 2)


func _boathouse() -> void:
	# Jetty planks over dark water, and a rowing boat with a lamp.
	var jetty := LB.rect(lane, 251.5, -0.2, 262.0, 0.0)
	jetty.set_meta("surface", "wood")
	for px_: float in range(252, 262, 2):
		var post := LB.rect(lane, px_, -1.5, px_ + 0.15, 0.0, Color(0.05, 0.05, 0.05), false)
		post.z_index = -1
	var wbox := LB.rect(lane, 251.5, -1.5, 262.0, -0.2, Color(0.3, 0.31, 0.3, 0.6), false)
	wbox.z_index = -2
	var boat := LB.polygon(lane, [Vector2(258.0, -0.15), Vector2(262.0, -0.15), Vector2(262.5, 0.25), Vector2(257.5, 0.25)], Color(0.03, 0.03, 0.03))
	boat.z_index = -1
	_lamp(259.5, 4.8, 3.6, true)
	var house := LB.polygon(lane, [Vector2(250, 0), Vector2(262, 0), Vector2(262, 4.2), Vector2(256, 6.8), Vector2(250, 4.2)], Color(0.07, 0.07, 0.07))
	house.z_index = -3


# --- Props and lights ---------------------------------------------------------------------

## A lamp hanging on a chain from `top` (metres): glow, light cone, slow sway, flicker.
func _lamp(x: float, top: float, chain: float, bare_bulb: bool = false) -> void:
	var pivot := Node2D.new()
	pivot.position = LB.px(x, top)
	pivot.z_index = 2
	lane.add_child(pivot)
	LB.rect(pivot, -0.012, -chain, 0.012, 0.0, LB.BLACK, false)
	if bare_bulb:
		var bulb := Polygon2D.new()
		bulb.polygon = LB.ellipse(Vector2(0, chain * M), 0.07 * M, 0.09 * M)
		bulb.color = Color(0.9, 0.9, 0.85)
		pivot.add_child(bulb)
	else:
		LB.polygon(pivot, [Vector2(-0.22, -chain - 0.02), Vector2(0.22, -chain - 0.02), Vector2(0.1, -chain + 0.14), Vector2(-0.1, -chain + 0.14)])
		var glass := Polygon2D.new()
		glass.polygon = LB.ellipse(Vector2(0, chain * M + 0.06 * M), 0.07 * M, 0.06 * M)
		glass.color = Color(0.95, 0.95, 0.9)
		pivot.add_child(glass)
	var glow := LB.halo(pivot, Vector2(0, chain * M + 0.05 * M), 2.4 * M, Color(1.0, 0.97, 0.88, 0.55))
	var below := (top - chain) * M
	var cone := LB.light_cone(pivot, Vector2(0, chain * M + 0.1 * M), below, 0.15 * M, 1.8 * M, Color(1.0, 0.97, 0.9, 0.2))
	lamps.append({"pivot": pivot, "glow": glow, "cone": cone, "phase": _rng.randf() * 10.0})


func _laundry(x0: float, x1: float, y: float) -> void:
	LB.rect(lane, x0 - 0.05, 0.0, x0 + 0.05, y + 0.3, LB.BLACK, false)
	LB.rect(lane, x1 - 0.05, 0.0, x1 + 0.05, y + 0.3, LB.BLACK, false)
	var line := Line2D.new()
	for i in 9:
		var t := i / 8.0
		line.add_point(LB.px(lerpf(x0, x1, t), y + 0.2 - sin(t * PI) * 0.25))
	line.width = 2.0
	line.default_color = LB.BLACK
	lane.add_child(line)
	var x := x0 + 0.3
	while x < x1 - 0.8:
		var w := _rng.randf_range(0.6, 1.1)
		var t0 := (x - x0) / (x1 - x0)
		var top := y + 0.2 - sin(t0 * PI) * 0.25
		var drop := _rng.randf_range(0.7, 1.3)
		var sheet := Polygon2D.new()
		sheet.polygon = LB.pts([Vector2(x, top), Vector2(x + w, top), Vector2(x + w, top - drop), Vector2(x, top - drop * 0.92)])
		sheet.uv = PackedVector2Array([Vector2(0, 0), Vector2(0, 0), Vector2(0, 1), Vector2(0, 1)])
		sheet.material = LB.sway_material()
		sheet.color = Color(0.13, 0.13, 0.13) if _rng.randf() < 0.5 else Color(0.03, 0.03, 0.03)
		lane.add_child(sheet)
		x += w + _rng.randf_range(0.1, 0.35)


func _crow(x: float, y: float) -> void:
	var c := CrowScript.new()
	c.position = LB.px(x, y)
	c.z_index = 2
	lane.add_child(c)
	crows.append(c)


func _bench(x: float) -> void:
	var b := Node2D.new()
	b.z_index = -1
	lane.add_child(b)
	LB.rect(b, x - 0.8, 0.42, x + 0.8, 0.5, Color(0.06, 0.06, 0.06), false)
	LB.rect(b, x - 0.8, 0.6, x + 0.8, 0.95, Color(0.06, 0.06, 0.06), false)
	for lx: float in [x - 0.7, x + 0.62]:
		LB.rect(b, lx, 0.0, lx + 0.08, 0.95, Color(0.06, 0.06, 0.06), false)


func _urn(x: float) -> void:
	var u := LB.polygon(lane, [Vector2(x - 0.3, 0.0), Vector2(x + 0.3, 0.0), Vector2(x + 0.22, 0.6), Vector2(x + 0.4, 1.1),
		Vector2(x + 0.3, 1.5), Vector2(x - 0.3, 1.5), Vector2(x - 0.4, 1.1), Vector2(x - 0.22, 0.6)], Color(0.07, 0.07, 0.07))
	u.z_index = -1
	for i in 5:
		LB.blade(u, [Vector2(x - 0.2 + i * 0.1, 1.5), Vector2(x - 0.15 + i * 0.1, 1.5), Vector2(x - 0.3 + i * 0.15, 2.1)], Color(0.07, 0.07, 0.07))


func _barrel(x: float) -> void:
	var b := LB.rect(lane, x - 0.38, 0.0, x + 0.38, 0.95)
	b.set_meta("surface", "wood")


func _process(delta: float) -> void:
	for l in lamps:
		l["phase"] += delta
		var ph: float = l["phase"]
		(l["pivot"] as Node2D).rotation = sin(ph * 0.9) * 0.035
		var f := 1.0
		if fmod(ph * 7.3, 23.0) < 0.6:
			f = 0.3 + randf() * 0.4  # A brief stutter now and then.
		(l["glow"] as Node2D).modulate.a = 0.55 * f
		(l["cone"] as Node2D).modulate.a = f


## Puts the bike back where it was found (or at `pos`).
func reset_bike(pos = null) -> void:
	if bike == null or bike.get_parent() != lane:
		return
	bike.position = bike.spawn if pos == null else pos
	bike.scale = Vector2.ONE


func _crate(x: float, y: float) -> RigidBody2D:
	var c := RigidBody2D.new()
	c.add_to_group("crate")
	c.mass = 25.0
	c.lock_rotation = true
	c.linear_damp = 0.5
	var pm := PhysicsMaterial.new()
	pm.friction = 0.8
	c.physics_material_override = pm
	var cs := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = Vector2(M, M)
	cs.shape = sh
	c.add_child(cs)
	var pg := Polygon2D.new()
	var h := M * 0.5
	pg.polygon = PackedVector2Array([Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)])
	pg.color = LB.BLACK
	c.add_child(pg)
	# Faint plank lines.
	for i in 2:
		var line := Polygon2D.new()
		var ly := -h + (i + 1) * M / 3.0
		line.polygon = PackedVector2Array([Vector2(-h + 4, ly), Vector2(h - 4, ly), Vector2(h - 4, ly + 1.5), Vector2(-h + 4, ly + 1.5)])
		line.color = Color(0.1, 0.1, 0.1)
		c.add_child(line)
	c.position = LB.px(x, y)
	lane.add_child(c)
	crates.append(c)
	return c
