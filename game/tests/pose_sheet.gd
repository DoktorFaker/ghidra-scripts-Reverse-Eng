extends Node2D
## Renders Pell in a strip of poses (run cycle + every special move) so the
## animation can be checked frame by frame.
## Run (needs a display):  godot --path game res://tests/pose_sheet.tscn -- <out.png>

const PellRig := preload("res://scripts/pell_rig.gd")
const M := 64.0

func _ready() -> void:
	get_window().size = Vector2i(1900, 560)
	RenderingServer.set_default_clear_color(Color(0.72, 0.72, 0.69))
	var cam := Camera2D.new()
	cam.zoom = Vector2(1.6, 1.6)
	cam.position = Vector2(7.5 * M * 0.8, -0.55 * M * 1.4)
	add_child(cam)
	var rows := [
		# label, state, extra steps
		["run", {"vx": 4.2 * M, "vy": 0.0, "on_floor": true, "mode": "normal", "climb_t": 0.0, "grab": false}],
		["special", null],
	]
	var y := 0.0
	# Row 1: eight frames across one run cycle.
	for i in 8:
		var r := PellRig.new()
		add_child(r)
		r.position = Vector2(i * 1.2 * M, 0)
		for f in 60:
			r.animate(1.0 / 60.0, rows[0][1])
		# Advance to this frame's phase within the cycle.
		var steps := int(round(i * (1.25 / 4.2) / 8.0 * 60.0))
		for f in steps:
			r.animate(1.0 / 60.0, rows[0][1])
		r._phase = i * TAU / 8.0
		for f in 12:
			r._phase -= 4.2 * (1.0 / 60.0) / 1.25 * TAU
			r.animate(1.0 / 60.0, rows[0][1])
	# Row 2: idle, jump up, fall, land, push, pull, hang, climb, dead.
	var specials := [
		[{"vx": 0.0, "vy": 0.0, "on_floor": true, "mode": "normal", "climb_t": 0.0, "grab": false}, ""],
		[{"vx": 3.0 * M, "vy": -5.0 * M, "on_floor": false, "mode": "normal", "climb_t": 0.0, "grab": false}, ""],
		[{"vx": 3.0 * M, "vy": 6.0 * M, "on_floor": false, "mode": "normal", "climb_t": 0.0, "grab": false}, ""],
		[{"vx": 0.5 * M, "vy": 0.0, "on_floor": true, "mode": "normal", "climb_t": 0.0, "grab": false}, "land"],
		[{"vx": 1.9 * M, "vy": 0.0, "on_floor": true, "mode": "normal", "climb_t": 0.0, "grab": true}, ""],
		[{"vx": -1.9 * M, "vy": 0.0, "on_floor": true, "mode": "normal", "climb_t": 0.0, "grab": true}, ""],
		[{"vx": 0.0, "vy": 0.0, "on_floor": false, "mode": "climb", "climb_t": 0.1, "grab": false}, ""],
		[{"vx": 0.0, "vy": 0.0, "on_floor": false, "mode": "climb", "climb_t": 0.6, "grab": false}, ""],
		[{"vx": 0.0, "vy": 0.0, "on_floor": true, "mode": "dead", "climb_t": 0.0, "grab": false}, "dead"],
		[{"vx": 0.0, "vy": 0.0, "on_floor": true, "mode": "hide", "climb_t": 0.0, "grab": false}, ""],
		[{"vx": 6.0 * M, "vy": 0.0, "on_floor": true, "mode": "ride", "climb_t": 0.0, "grab": false}, "ride"],
		[{"vx": 6.0 * M, "vy": 0.0, "on_floor": true, "mode": "ride", "climb_t": 0.0, "grab": false}, "ride2"],
	]
	for i in specials.size():
		var r := PellRig.new()
		add_child(r)
		r.position = Vector2(i * 1.05 * M - 0.4 * M, 1.9 * M)
		var st: Dictionary = specials[i][0]
		if String(specials[i][1]).begins_with("ride"):
			var bk = load("res://scripts/bike.gd").new()
			r.add_child(bk)
			r.move_child(bk, 0)
			r.bike = bk
			if specials[i][1] == "ride2":
				for f in 13:
					r.animate(1.0 / 60.0, st)
			r.position.x += (i - 9) * 0.6 * M
		if specials[i][1] == "dead":
			r.limp = true
			r.rotation = 1.35
			r.position.y += 0.12 * M
		for f in 40:
			if specials[i][1] == "land" and f == 34:
				r.on_land(8.0)
			r.animate(1.0 / 60.0, st)
	# Ground lines.
	for gy in [0.0, 1.9 * M]:
		var g := Polygon2D.new()
		g.polygon = PackedVector2Array([Vector2(-100, gy), Vector2(1200, gy), Vector2(1200, gy + 6), Vector2(-100, gy + 6)])
		g.color = Color(0.3, 0.3, 0.3)
		add_child(g)
	for i in 6: await get_tree().process_frame
	var args := OS.get_cmdline_user_args()
	get_viewport().get_texture().get_image().save_png(args[0] if args.size() > 0 else "user://poses.png")
	print("saved poses")
	get_tree().quit()
