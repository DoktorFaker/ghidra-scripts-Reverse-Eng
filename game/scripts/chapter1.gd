extends Node2D
## Chapter 1: a Soviet town beside the power plant, April 1986, the night everyone left.
## Layout is in metres, y up, ground top at 0. The play layer is black;
## parallax layers behind are greys that fade into the fog; black shapes
## in front scroll past faster than the play layer.
##
##    0-22   Kurchatov St   kiosk, bus stop; jump a step, climb a low wall
##   22-40   Grocery yard   push a crate onto the plate to lift the shutter
##   40-60   Loading dock   push a crate off the dock, use it to climb a high wall
##   60-92   Checkpoint     a searchlight sweeps from the watchtower; hide behind cover
##   92-126  Hotel yard     the hotel porter bursts out; run, and jump the flooded gap
##  126-154  Cellar         wade through the flooded cellar and climb out
##  154-201  Park           a liquidator with a torch patrols; hide in the bushes,
##                          pull the lever (he hears it) and slip through the gate
##  201-250  Road to plant  take the bike, outrun the porter, jump the canal
##  250-262  River jetty    the end of the chapter

const LB := preload("res://scripts/level_builder.gd")
const PlateScript := preload("res://scripts/plate.gd")
const ShutterScript := preload("res://scripts/shutter.gd")
const SearchlightScript := preload("res://scripts/searchlight.gd")
const GardenerScript := preload("res://scripts/gardener.gd")
const LeverScript := preload("res://scripts/lever.gd")
const BikeScript := preload("res://scripts/bike.gd")
const CrowScript := preload("res://scripts/crow.gd")
const NpcScript := preload("res://scripts/npc.gd")
const M := 64.0

const FAR := Color(0.4, 0.4, 0.39)
const MID := Color(0.29, 0.29, 0.285)
const NEAR := Color(0.17, 0.17, 0.17)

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
var helicopter: Node2D
var ferris: Node2D
var _rotor: Line2D
var _cabins: Array = []
var _heli_t := 0.0
var _hint_glows: Array = []

var lane: Node2D
var _rng := RandomNumberGenerator.new()


func build() -> void:
	_rng.seed = 1931
	_ridge(0.1, -36, 3.0, Color(0.62, 0.62, 0.6), 4.0, 11.0, 0.05)
	_parallax_far()
	_ridge(0.3, -22, 2.0, Color(0.42, 0.42, 0.41), 1.5, 5.0, 0.11)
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


## A long mountain ridge: two ranges sliding at different speeds are what
## sell the depth (far = palest and haziest).
func _ridge(scroll: float, z: int, blur: float, color: Color, lo: float, hi: float, freq: float) -> void:
	var p := _layer(scroll, z, blur)
	var pts: Array = [Vector2(-60, -8)]
	var x := -60.0
	var ph := _rng.randf() * 20.0
	while x < 160.0:
		var n := 0.5 + 0.5 * sin(x * freq + ph) * cos(x * freq * 0.37 + ph * 0.5)
		var crag := 0.25 * absf(sin(x * freq * 4.1 + ph))
		pts.append(Vector2(x, lerpf(lo, hi, n) + crag))
		x += 0.8
	pts.append(Vector2(160, -8))
	LB.polygon(p, pts, color)


func _parallax_far() -> void:
	var p := _layer(0.2, -30, 2.0)
	# The far side of town, small on the horizon, and later the power plant.
	# (Far layers aren't scaled down, so distance has to be drawn small.)
	var x := -40.0
	while x < 80.0:
		var w := _rng.randf_range(2.0, 4.5)
		var h := _rng.randf_range(2.5, 5.5)
		LB.polygon(p, [Vector2(x, -6), Vector2(x + w, -6), Vector2(x + w, h), Vector2(x, h)], FAR)
		var lx := x + _rng.randf_range(0.3, w - 0.7)
		LB.rect(p, lx, h, lx + 0.5, h + 0.35, FAR, false)            # Lift house.
		x += w + _rng.randf_range(0.2, 1.5)
	LB.sprite(p, "cooling_tower", 37.0, 0.5, 6.0, FAR)
	LB.sprite(p, "reactor", 45.5, 0.5, 9.0, FAR)
	LB.sprite(p, "cooling_tower", 55.0, 0.5, 5.0, FAR)
	LB.sprite(p, "far_mill", 22.0, 0.5, 5.0, FAR)
	# Power lines marching toward the plant.
	var tops: Array = []
	var px_ := 8.0
	while px_ < 80.0:
		LB.sprite(p, "pylon", px_, 0.5, 4.5, FAR)
		tops.append(Vector2(px_, 4.4))
		px_ += 6.0
	for i in tops.size() - 1:
		for dy: float in [0.0, 0.55]:
			var wire := Line2D.new()
			var a: Vector2 = tops[i] - Vector2(0, dy)
			var b: Vector2 = tops[i + 1] - Vector2(0, dy)
			for k in 13:
				var t := k / 12.0
				wire.add_point(LB.px(lerpf(a.x, b.x, t), lerpf(a.y, b.y, t) - sin(t * PI) * 0.45))
			wire.width = 1.0
			wire.default_color = FAR
			p.add_child(wire)
	helicopter = Node2D.new()
	p.add_child(helicopter)
	LB.sprite(helicopter, "helicopter", 0.0, 0.0, 0.8, FAR)
	_rotor = Line2D.new()
	_rotor.width = 1.0
	_rotor.default_color = FAR
	_rotor.points = PackedVector2Array([LB.px(-1.6, 0.98), LB.px(1.6, 0.98)])
	helicopter.add_child(_rotor)
	_fog_band(p, -40, 90, -6, 4, 0.4)


func _parallax_mid() -> void:
	var p := _layer(0.45, -20, 1.6)
	# The town: prefabricated blocks of flats, the hotel, and the park's big wheel.
	var x := -30.0
	var last := ""
	var names := ["block_9a", "block_9b", "block_5", "block_16"]
	var heights := {"block_9a": 6.5, "block_9b": 7.0, "block_5": 4.5, "block_16": 9.5}
	while x < 150.0:
		var name: String = names[_rng.randi() % names.size()]
		if name == last:
			name = names[(names.find(name) + 1) % names.size()]
		last = name
		if x > 44.0 and x < 52.0:
			name = "hotel_soviet"
		var hgt: float = heights.get(name, 7.5)
		var info: Dictionary = LB.ART.SPRITES[name]
		var sc: float = hgt / (info["h"] - info["oy"])
		var left: float = x
		LB.sprite(p, name, left + info["ox"] * sc, -1.0, hgt, MID)
		for win in info["windows"]:
			if _rng.randf() < 0.05:
				var cx: float = left + (info["ox"] + win[0]) * sc
				LB.rect(p, cx, -1.0 + win[1] * sc, cx + win[2] * sc, -1.0 + (win[1] + win[3]) * sc, Color(0.6, 0.6, 0.57), false)
		x += info["w"] * sc + _rng.randf_range(0.5, 3.0)
		if x > 86.0:
			x += _rng.randf_range(10.0, 18.0)  # Toward the plant the town thins out to fields.
		if x > 72.0 and x < 82.0 and ferris == null:
			_ferris(p, x + 7.0)
			x += 16.0
	# Light falling through the fog in shafts.
	for sx: float in [8.0, 31.0, 58.0, 84.0]:
		var shaft := LB.polygon(p, [Vector2(sx, 18), Vector2(sx + 3.0, 18), Vector2(sx + 9.0, -2), Vector2(sx + 4.5, -2)], Color(1, 1, 0.95, 0.07))
		shaft.material = LB.additive()
	_fog_band(p, -30, 160, -6, 5, 0.5)


## The amusement park's Ferris wheel: it turns slowly in the wind.
func _ferris(p: Node, x: float) -> void:
	var sc := 0.55
	LB.sprite(p, "ferris_frame", x, -1.0, 15.9 * sc, MID)
	ferris = Node2D.new()
	ferris.position = LB.px(x, -1.0 + 15.5 * sc)
	p.add_child(ferris)
	var wheel := LB.sprite(ferris, "ferris_wheel", 0.0, 0.0, 0.0, MID)
	var info: Dictionary = LB.ART.SPRITES["ferris_wheel"]
	wheel.scale *= sc
	wheel.position = -Vector2(info["w"], info["h"]) * 0.5 * M * sc  # Centre the wheel on its hub.
	wheel.name = "Wheel"
	for i in 16:
		var cab := LB.sprite(p, "ferris_cabin", 0.0, 0.0, 0.0, MID)
		cab.scale *= sc
		_cabins.append(cab)


func _parallax_near() -> void:
	var p := _layer(0.75, -10, 0.8)
	# The street: trees gone wild, concrete fences, lamps, kiosks, shops,
	# a bus stop, a parked Lada; barbed wire round the checkpoint.
	var x := -20.0
	while x < 235.0:
		var lane_x := x / 0.75
		var roll := _rng.randf()
		if lane_x > 62.0 and lane_x < 95.0 and roll < 0.5:
			LB.sprite(p, "barbed_fence", x + 4.5, -0.1, 2.7, NEAR)
			x += 9.0
			continue
		if roll < 0.36:
			_tree(p, x, _rng.randf_range(5.0, 8.5), NEAR)
		elif roll < 0.43:
			_fence(p, x, _rng.randf_range(4.0, 8.0))
		elif roll < 0.58:
			LB.sprite(p, "street_lamp", x, -0.2, 7.0, NEAR, _rng.randf() < 0.5)
		elif roll < 0.68:
			var shop: String = ["shop_gastronom", "shop_produkty", "shop_apteka", "shop_kino"][_rng.randi() % 4]
			LB.sprite(p, shop, x + 4.0, -0.2, 6.0, NEAR)
			x += 6.0
		elif roll < 0.76:
			LB.sprite(p, "kiosk", x, -0.2, 3.2, NEAR)
		elif roll < 0.83:
			LB.sprite(p, "lada", x, -0.2, 1.6, NEAR, _rng.randf() < 0.5)
		elif roll < 0.9:
			LB.sprite(p, "bus_stop", x, -0.2, 2.9, NEAR)
		else:
			LB.sprite(p, "phone_box", x, -0.2, 2.5, NEAR)
		x += _rng.randf_range(4.0, 8.0)
	var mound: Array = [Vector2(-30, -6)]
	var mx := -30.0
	var phase := _rng.randf() * 10.0
	while mx < 240.0:
		# Smooth rolling bushes: a few layered waves plus a little noise.
		var y := 0.2 + 0.35 * sin(mx * 0.35 + phase) + 0.2 * sin(mx * 0.9 + phase * 2.0) + _rng.randf_range(-0.05, 0.05)
		mound.append(Vector2(mx, y))
		mx += 0.4
	mound.append(Vector2(240, -6))
	LB.polygon(p, mound, NEAR)
	# People in the middle distance.
	for spec in [["babushka", 4.0, 14.0], ["dog", 10.0, 22.0], ["liquidator", 47.0, 56.0], ["soldier", 50.0, 62.0],
			["liquidator", 58.0, 66.0], ["dog", 80.0, 95.0], ["liquidator", 118.0, 128.0], ["soldier", 150.0, 160.0],
			["liquidator", 165.0, 178.0], ["dog", 185.0, 200.0]]:
		_npc(p, spec[0], spec[1], spec[2], Color(0.15, 0.15, 0.15))
	_fog_band(p, -30, 240, -6, 2.5, 0.35)


## A gnarled dead tree (one of the Blender-modelled ones), swaying gently.
func _tree(parent: Node, x: float, height: float, color: Color) -> void:
	LB.sprite(parent, "tree_%d" % (_rng.randi() % 4 + 1), x, -0.2, height, color, _rng.randf() < 0.5, true)


## A run of concrete fence panels.
func _fence(parent: Node, x: float, length: float) -> void:
	var fx := x
	while fx < x + length:
		LB.sprite(parent, "concrete_fence", fx + 2.0, -0.1, 2.6, NEAR)
		fx += 4.2


## A background character walking between x0 and x1 (metres) in `parent`.
func _npc(parent: Node, kind: String, x0: float, x1: float, color: Color, ground: float = -0.15) -> Node2D:
	var n = NpcScript.new()
	n.kind = kind
	n.x_a = x0 * M
	n.x_b = x1 * M
	n.tint = color
	n.position = LB.px(_rng.randf_range(x0, x1), ground)
	parent.add_child(n)
	return n


## Things left behind: computers, televisions, telephones, gas masks, a doll.
## Drawn a shade lighter than the play layer so they never look like obstacles.
func _clutter(x0: float, x1: float, count: int, ground: float = 0.0) -> void:
	var items := ["crt_computer", "crt_tv", "typewriter", "rotary_phone", "radio", "gas_mask", "doll", "barrel", "fridge"]
	var heights := {"crt_computer": 0.62, "crt_tv": 1.05, "typewriter": 0.35, "rotary_phone": 0.2, "radio": 0.45,
		"gas_mask": 0.2, "doll": 0.38, "barrel": 0.9, "fridge": 1.5}
	for i in count:
		var name: String = items[_rng.randi() % items.size()]
		var x := _rng.randf_range(x0, x1)
		var sp := LB.sprite(lane, name, x, ground, heights[name], Color(0.11, 0.11, 0.11), _rng.randf() < 0.5)
		sp.z_index = -1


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


## Something standing just behind the play layer, a shade lighter than it.
func _backdrop(name: String, x: float, height: float = 0.0, flip: bool = false, ground: float = 0.0) -> Sprite2D:
	var sp := LB.sprite(lane, name, x, ground, height, Color(0.12, 0.12, 0.12), flip)
	sp.z_index = -2
	return sp


func _garden_path() -> void:
	# Kurchatov Street: a newspaper kiosk, the bus stop, a phone box, a parked Lada.
	_backdrop("kiosk", 3.5, 3.0)
	_backdrop("street_lamp", 9.0, 7.5)
	_backdrop("bus_stop", 17.0, 2.7)
	_backdrop("phone_box", 20.5, 2.4)
	_backdrop("lada", 26.5, 1.5, true)
	_npc(lane, "babushka", 15.0, 19.0, Color(0.12, 0.12, 0.12), 0.0).z_index = -1
	_npc(lane, "dog", 1.0, 9.0, Color(0.1, 0.1, 0.1), 0.0).z_index = -1
	_clutter(0.5, 20.0, 4)
	_crow(9.5, 0.0)
	_crow(10.3, 0.0)
	_bench(17.5)
	LB.rect(lane, 6.0, 0.0, 8.0, 0.9).set_meta("surface", "stone")       # Low step: jump.
	_dress(6.0, 8.0, 0.9, 1)
	LB.rect(lane, 11.0, 0.0, 14.0, 1.45).set_meta("surface", "stone")    # Low wall: jump at it to climb.
	_dress(11.0, 14.0, 1.45, 3)


func _service_yard() -> void:
	# The back yard of the grocery.
	_backdrop("shop_gastronom", 30.0, 6.5)
	_backdrop("kvass_tank", 37.5, 1.5)
	_clutter(23.0, 38.0, 4)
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
	# A faint pulse marks the things to use, until the shutter is open.
	_hint_glows.append(LB.halo(plate, Vector2(0, -6), 1.4 * M, Color(1, 1, 0.95, 0.3)))
	_hint_glows.append(LB.halo(crate_yard, Vector2.ZERO, 1.1 * M, Color(1, 1, 0.95, 0.3)))
	# A cable runs from the plate, over a pulley, to the shutter.
	LB.rect(lane, 31.78, 0.0, 31.84, 3.5, LB.BLACK, false)
	LB.rect(lane, 31.8, 3.47, 34.8, 3.53, LB.BLACK, false)
	var pulley := Polygon2D.new()
	pulley.polygon = LB.ellipse(LB.px(31.8, 3.5), 0.16 * M, 0.16 * M)
	pulley.color = LB.BLACK
	lane.add_child(pulley)


func _loading_dock() -> void:
	_backdrop("bus", 51.0, 3.0, true)
	_backdrop("street_lamp", 58.5, 7.5, true)
	_npc(lane, "liquidator", 48.0, 53.0, Color(0.12, 0.12, 0.12), 0.0).z_index = -1
	_clutter(41.0, 54.0, 4)
	_lamp(50.5, 6.5, 2.0)
	_crow(48.5, 0.0)
	LB.rect(lane, 41.0, 0.0, 47.0, 1.6).set_meta("surface", "wood")     # Dock: climb it.
	_dress(41.0, 47.0, 1.6, 2)
	crate_dock = _crate(44.6, 2.1)
	LB.rect(lane, 55.0, 0.0, 57.5, 3.2)     # High wall: needs the crate.
	LB.rect(lane, 54.9, 3.1, 57.6, 3.3).set_meta("surface", "stone")
	_dress(54.9, 57.6, 3.3, 3)


func _courtyard() -> void:
	# A checkpoint: barbed wire, a watchtower under the searchlight, warning signs.
	_crow(61.5, 0.0)
	_backdrop("watchtower", 76.0, 5.0)
	for bx: float in [62.0, 71.0, 80.0, 89.0]:
		_backdrop("barbed_fence", bx + 4.5, 2.6)
	for sx: float in [67.0, 84.5]:
		_backdrop("rad_sign", sx, 2.0)
	_backdrop("lada", 73.5, 1.5)
	_npc(lane, "soldier", 64.0, 69.0, Color(0.12, 0.12, 0.12), 0.0).z_index = -1
	_npc(lane, "soldier", 83.0, 89.0, Color(0.12, 0.12, 0.12), 0.0).z_index = -1
	_clutter(62.0, 90.0, 6)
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
	_backdrop("fridge", 98.5, 1.5)
	_backdrop("phone_box", 104.0, 2.4)
	_clutter(96.0, 114.0, 5)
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
	# The cellar of the computing centre: machines dumped down here.
	_clutter(131.0, 149.0, 8, -1.2)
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
	var statue := LB.sprite(lane, "monument", 178.5, 0.55, 3.6, Color(0.06, 0.06, 0.06))
	statue.z_index = -1
	_backdrop("kiosk", 163.0, 3.0)
	_backdrop("street_lamp", 171.5, 7.0, true)
	_clutter(156.0, 197.0, 6)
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
	LB.sprite(bush, "bush_%d" % (_rng.randi() % 3 + 1), x, -0.05, 1.5, LB.BLACK, _rng.randf() < 0.5, true)
	hide_zones.append(Rect2(LB.px(x - 0.85, 1.4), Vector2(1.7, 1.4) * M))


# --- Orchard road: the bike ------------------------------------------------------------

func _orchard_road() -> void:
	# The road toward the plant: a wrecked Lada, warning signs, gas masks in the grass.
	_backdrop("lada", 209.5, 1.5)
	_backdrop("rad_sign", 218.0, 2.1)
	_backdrop("rad_sign", 242.0, 2.1)
	_backdrop("pylon", 244.0, 13.0)
	_npc(lane, "liquidator", 238.0, 245.0, Color(0.12, 0.12, 0.12), 0.0).z_index = -1
	_npc(lane, "dog", 203.0, 212.0, Color(0.1, 0.1, 0.1), 0.0).z_index = -1
	_clutter(202.0, 225.0, 5)
	_clutter(237.0, 250.0, 3)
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
	LB.sprite(lane, "bench", x, 0.0, 0.0, Color(0.06, 0.06, 0.06)).z_index = -1


func _urn(x: float) -> void:  # Unused since the town moved to 1986.
	LB.sprite(lane, "urn", x, 0.0, 2.2, Color(0.07, 0.07, 0.07)).z_index = -1


func _barrel(x: float) -> void:
	var b := LB.rect(lane, x - 0.38, 0.0, x + 0.38, 0.95)
	b.set_meta("surface", "wood")


func _process(delta: float) -> void:
	for g in _hint_glows:
		(g as Node2D).modulate.a = 0.0 if shutter.is_open() else 0.18 + 0.14 * sin(_heli_t * 3.0)
	# The helicopter crosses the sky over the plant, again and again.
	_heli_t += delta
	if helicopter != null:
		var u := fmod(_heli_t / 70.0, 1.0)
		helicopter.position = LB.px(lerpf(18.0, 72.0, u), 9.0 + sin(_heli_t * 0.4) * 0.3)
		var blade := absf(cos(_heli_t * 31.0))
		_rotor.points = PackedVector2Array([LB.px(-1.6 * blade, 0.98), LB.px(1.6 * blade, 0.98)])
	# The big wheel creaks round; its cabins hang straight down.
	if ferris != null:
		var wheel := ferris.get_node("Wheel") as Node2D
		var ang := _heli_t * 0.035
		ferris.rotation = ang
		var r := 13.0 * 0.55 * M
		for i in _cabins.size():
			var a := ang + TAU * i / _cabins.size()
			var cab: Node2D = _cabins[i]
			var info: Dictionary = LB.ART.SPRITES["ferris_cabin"]
			# The cabin's hanging point (its model's origin) sits on the rim.
			cab.position = ferris.position + Vector2(cos(a), sin(a)) * r \
				- Vector2(info["ox"], info["h"] - info["oy"]) * M * 0.55
		wheel.visible = true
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
