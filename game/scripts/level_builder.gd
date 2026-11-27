extends RefCounted
## Helpers for building the 2D world from code. Level data is written in
## metres with y pointing UP (ground top = 0); these convert to Godot pixels
## (64 px per metre, y pointing down).
##
## Art style: flat silhouettes. The play layer is black; parallax layers are
## greys that get lighter the further away they are.

const M := 64.0
const BLACK := Color(0.02, 0.02, 0.02)


static func px(x: float, y: float) -> Vector2:
	return Vector2(x * M, -y * M)


## Converts a list of metre points (y up) into a pixel polygon.
static func pts(points: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in points:
		out.append(px(p.x, p.y))
	return out


static func polygon(parent: Node, points: Array, color: Color = BLACK) -> Polygon2D:
	var pg := Polygon2D.new()
	pg.polygon = pts(points)
	pg.color = color
	parent.add_child(pg)
	return pg


## An axis-aligned block from (x0, y0) to (x1, y1) in metres. Solid if `collide`.
static func rect(parent: Node, x0: float, y0: float, x1: float, y1: float,
		color: Color = BLACK, collide: bool = true) -> Node2D:
	var center := px((x0 + x1) * 0.5, (y0 + y1) * 0.5)
	var size := Vector2(absf(x1 - x0), absf(y1 - y0)) * M
	var root: Node2D
	if collide:
		var body := StaticBody2D.new()
		var cs := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = size
		cs.shape = shape
		body.add_child(cs)
		root = body
	else:
		root = Node2D.new()
	root.position = center
	if color.a > 0.0:
		var pg := Polygon2D.new()
		pg.polygon = PackedVector2Array([-size * 0.5, Vector2(size.x, -size.y) * 0.5, size * 0.5, Vector2(-size.x, size.y) * 0.5])
		pg.color = color
		root.add_child(pg)
	parent.add_child(root)
	return root


## Polygon points (pixels) for a circle or ellipse centred on `c` (pixels).
static func ellipse(c: Vector2, rx: float, ry: float, n: int = 18) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		out.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return out


## A two-segment limb hanging down from `pos` (pixels). Returns [upper, lower].
## Rotation convention (facing right): negative swings forward.
static func limb(parent: Node2D, pos: Vector2, l1: float, l2: float, thick: float, color: Color = BLACK) -> Array:
	var up := Node2D.new()
	up.position = pos
	parent.add_child(up)
	up.add_child(_bar(l1, thick, color))
	var low := Node2D.new()
	low.position = Vector2(0, l1)
	up.add_child(low)
	low.add_child(_bar(l2, thick * 0.85, color))
	return [up, low]


static func _bar(length: float, thick: float, color: Color) -> Polygon2D:
	# A capsule: smooth rounded ends read much better as a silhouette.
	var pg := Polygon2D.new()
	var r := thick * 0.5
	var pts_out := PackedVector2Array()
	for i in 7:
		var a := PI + PI * i / 6.0
		pts_out.append(Vector2(cos(a) * r, sin(a) * r))
	for i in 7:
		var a := PI * i / 6.0
		pts_out.append(Vector2(cos(a) * r * 0.85, length + sin(a) * r * 0.85))
	pg.polygon = pts_out
	pg.color = color
	return pg


const BLUR_SHADER := """
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform float radius = 2.0;
uniform vec4 tint : source_color = vec4(1.0);
void fragment() {
	vec4 sum = vec4(0.0);
	float wsum = 0.0;
	for (int x = -3; x <= 3; x++) {
		for (int y = -3; y <= 3; y++) {
			float w = exp(-float(x * x + y * y) / 6.0);
			sum += textureLod(screen_tex, SCREEN_UV + vec2(float(x), float(y)) * SCREEN_PIXEL_SIZE * radius, 0.0) * w;
			wsum += w;
		}
	}
	vec4 c = sum / wsum;
	if (c.a > 0.0001) {
		c.rgb /= c.a;
	}
	COLOR = c * tint;
}
"""

static var _blur_shader: Shader


## A CanvasGroup whose contents are drawn out of focus (depth of field).
static func blur_group(parent: Node, radius: float) -> CanvasGroup:
	if _blur_shader == null:
		_blur_shader = Shader.new()
		_blur_shader.code = BLUR_SHADER
	var g := CanvasGroup.new()
	g.fit_margin = 64.0
	g.clear_margin = 64.0
	var m := ShaderMaterial.new()
	m.shader = _blur_shader
	m.set_shader_parameter("radius", radius)
	g.material = m
	parent.add_child(g)
	return g


static func additive() -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return m
