extends Node2D
## An old bicycle. Parked, it leans on its stand; ridden, Pell's rig sets
## `wheel_angle` and `crank_angle` so the wheels and pedals turn.
## Geometry is in metres (y up) relative to the ground point under the saddle.

const M := 64.0
const INK := Color(0.02, 0.02, 0.02)
const WHEEL_R := 0.3
const REAR := Vector2(-0.46, 0.3)
const FRONT := Vector2(0.5, 0.3)
const CRANK := Vector2(0.04, 0.3)
const SADDLE := Vector2(-0.12, 0.74)
const BAR := Vector2(0.34, 0.86)

var wheel_angle := 0.0
var crank_angle := 0.0
var spawn := Vector2.ZERO

var _wheels: Array[Node2D] = []
var _crank: Node2D


func _ready() -> void:
	for c in [REAR, FRONT]:
		var w := Node2D.new()
		w.position = _px(c)
		add_child(w)
		var rim := Line2D.new()
		var pts := PackedVector2Array()
		for i in 25:
			var a := TAU * i / 24.0
			pts.append(Vector2(cos(a), sin(a)) * WHEEL_R * M)
		rim.points = pts
		rim.width = 3.5
		rim.default_color = INK
		w.add_child(rim)
		for i in 6:
			var spoke := Line2D.new()
			var a := PI * i / 6.0
			spoke.points = PackedVector2Array([Vector2(cos(a), sin(a)) * WHEEL_R * M, -Vector2(cos(a), sin(a)) * WHEEL_R * M])
			spoke.width = 1.0
			spoke.default_color = INK
			w.add_child(spoke)
		_wheels.append(w)
	# Frame: chain stays, seat tube, top and down tubes, fork, handlebars.
	_tube([REAR, CRANK], 3.5)
	_tube([REAR, SADDLE + Vector2(0.02, -0.06)], 3.0)
	_tube([CRANK, SADDLE + Vector2(0.02, -0.06)], 3.5)
	_tube([SADDLE + Vector2(0.03, -0.08), BAR + Vector2(-0.04, -0.12)], 3.5)
	_tube([CRANK, BAR + Vector2(-0.04, -0.12)], 3.5)
	_tube([FRONT, BAR + Vector2(-0.04, -0.12), BAR], 3.5)
	_tube([BAR + Vector2(-0.1, 0.0), BAR + Vector2(0.06, 0.02)], 4.0)
	var saddle := Polygon2D.new()
	saddle.polygon = PackedVector2Array([_px(SADDLE + Vector2(-0.12, 0.02)), _px(SADDLE + Vector2(0.1, 0.03)),
		_px(SADDLE + Vector2(0.08, -0.03)), _px(SADDLE + Vector2(-0.1, -0.03))])
	saddle.color = INK
	add_child(saddle)
	var basket := Polygon2D.new()  # A wicker basket on the front.
	basket.polygon = PackedVector2Array([_px(BAR + Vector2(0.04, -0.06)), _px(BAR + Vector2(0.28, -0.06)),
		_px(BAR + Vector2(0.25, -0.26)), _px(BAR + Vector2(0.07, -0.26))])
	basket.color = INK
	add_child(basket)
	_crank = Node2D.new()
	_crank.position = _px(CRANK)
	add_child(_crank)
	var arm := Line2D.new()
	arm.points = PackedVector2Array([Vector2(-0.12, 0) * M, Vector2(0.12, 0) * M])
	arm.width = 3.0
	arm.default_color = INK
	_crank.add_child(arm)
	var ring := Polygon2D.new()
	var rp := PackedVector2Array()
	for i in 12:
		var a := TAU * i / 12.0
		rp.append(Vector2(cos(a), sin(a)) * 0.07 * M)
	ring.polygon = rp
	ring.color = INK
	_crank.add_child(ring)


func _process(_delta: float) -> void:
	for w in _wheels:
		w.rotation = wheel_angle
	_crank.rotation = crank_angle


## Where a pedal is (pixels, relative to this node) for a crank angle.
static func pedal_pos(angle: float) -> Vector2:
	return Vector2(CRANK.x * M + cos(angle) * 0.12 * M, -CRANK.y * M + sin(angle) * 0.12 * M)


static func saddle_px() -> Vector2:
	return Vector2(SADDLE.x * M, -SADDLE.y * M)


static func bar_px() -> Vector2:
	return Vector2(BAR.x * M, -BAR.y * M)


func _tube(points: Array, width: float) -> void:
	var l := Line2D.new()
	for p in points:
		l.add_point(_px(p))
	l.width = width
	l.default_color = INK
	l.begin_cap_mode = Line2D.LINE_CAP_ROUND
	l.end_cap_mode = Line2D.LINE_CAP_ROUND
	add_child(l)


func _px(v: Vector2) -> Vector2:
	return Vector2(v.x * M, -v.y * M)
