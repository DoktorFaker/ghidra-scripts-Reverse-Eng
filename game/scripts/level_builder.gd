extends RefCounted
## Helpers for building the 2D world from code. Level data is written in
## metres with y pointing UP (ground top = 0); these convert to Godot pixels
## (64 px per metre, y pointing down).
##
## Art style: flat silhouettes. The play layer is black; parallax layers are
## greys that get lighter the further away they are.

const M := 64.0
const BLACK := Color(0.02, 0.02, 0.02)
## Sizes of the silhouette sprites rendered in Blender (art/blender/silhouettes.py).
const ART := preload("res://art/sprites/manifest.gd")

const SPRITE_SWAY_SHADER := """
shader_type canvas_item;
// Sprites bend in the wind from the top; the bottom (UV.y = 1) stays rooted.
uniform float amount = 5.0;
void vertex() {
	float phase = MODEL_MATRIX[3].x * 0.013;
	float w = sin(TIME * 1.2 + phase) + 0.45 * sin(TIME * 2.7 + phase * 1.7);
	VERTEX.x += w * amount * (1.0 - UV.y);
}
"""

static var _sprite_sway: ShaderMaterial


## Places a Blender-rendered silhouette standing on (x, ground) in metres.
## `height` = visible height above the ground in metres (0 = natural size).
## The sprite is white, so `color` sets its grey; window panes come out darker.
static func sprite(parent: Node, name: String, x: float, ground: float, height: float = 0.0,
		color: Color = BLACK, flip: bool = false, sway: bool = false) -> Sprite2D:
	var info: Dictionary = ART.SPRITES[name]
	var above: float = info["h"] - info["oy"]
	var s: float = 1.0 if height <= 0.0 else height / above
	var px_scale: float = s * M / float(info.get("ppm", 64))  # Texture pixels -> world pixels.
	var sp := Sprite2D.new()
	sp.texture = load("res://art/sprites/%s.png" % name)
	sp.centered = false
	sp.scale = Vector2(-px_scale if flip else px_scale, px_scale)
	var left: float = x + info["ox"] * s if flip else x - info["ox"] * s
	sp.position = px(left, ground + above * s)
	sp.modulate = color
	if sway:
		if _sprite_sway == null:
			var sh := Shader.new()
			sh.code = SPRITE_SWAY_SHADER
			_sprite_sway = ShaderMaterial.new()
			_sprite_sway.shader = sh
		sp.material = _sprite_sway
	parent.add_child(sp)
	return sp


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
		if collide and color.v < 0.1 and size.x > 8.0:
			# Light from above catches the top edge: a soft grey rim.
			var rim := Polygon2D.new()
			var y := -size.y * 0.5
			rim.polygon = PackedVector2Array([Vector2(-size.x * 0.5, y), Vector2(size.x * 0.5, y), Vector2(size.x * 0.5, y + 5), Vector2(-size.x * 0.5, y + 5)])
			rim.vertex_colors = PackedColorArray([Color(0.3, 0.3, 0.29), Color(0.3, 0.3, 0.29), Color(0.02, 0.02, 0.02), Color(0.02, 0.02, 0.02)])
			root.add_child(rim)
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
uniform int taps = 3;
uniform vec4 tint : source_color = vec4(1.0);
void fragment() {
	vec4 sum = vec4(0.0);
	float wsum = 0.0;
	for (int x = -taps; x <= taps; x++) {
		for (int y = -taps; y <= taps; y++) {
			float w = exp(-float(x * x + y * y) / (0.7 * float(taps * taps) + 0.3));
			// Weight each sample's colour by its own alpha, so soft (anti-aliased)
			// edges blur cleanly instead of glowing.
			vec4 t = textureLod(screen_tex, SCREEN_UV + vec2(float(x), float(y)) * SCREEN_PIXEL_SIZE * radius, 0.0);
			sum += vec4(t.rgb * t.a, t.a) * w;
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
	if Game.low_quality:
		m.set_shader_parameter("taps", 1)
		m.set_shader_parameter("radius", radius * 2.5)
	g.material = m
	parent.add_child(g)
	return g


const SWAY_SHADER := """
shader_type canvas_item;
// Vertices with UV.y = 1 sway in the wind; UV.y = 0 stay put.
uniform float amount = 5.0;
uniform float speed = 1.6;
void vertex() {
	float w = sin(TIME * speed + VERTEX.x * 0.021) + 0.5 * sin(TIME * speed * 2.3 + VERTEX.x * 0.057);
	VERTEX.x += w * amount * UV.y;
}
"""

const WATER_SHADER := """
shader_type canvas_item;
// Ripples on the surface (UV.y = 1 at the top edge) and a slow shimmer.
void vertex() {
	VERTEX.y += (sin(TIME * 1.3 + VERTEX.x * 0.045) * 2.5 + sin(TIME * 2.1 + VERTEX.x * 0.11)) * UV.y;
}
void fragment() {
	float shimmer = 0.5 + 0.5 * sin(TIME * 0.8 + FRAGCOORD.x * 0.04 + sin(FRAGCOORD.y * 0.07 + TIME));
	COLOR.rgb += shimmer * 0.05;
}
"""

const RIM_SHADER := """
shader_type canvas_item;
render_mode unshaded;
// Light from above catches the edges of a silhouette: a crisp rim plus a
// soft inner glow along the lit side, so figures read as round, not flat.
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform vec2 light_dir = vec2(0.25, -1.0);
uniform vec4 rim_color : source_color = vec4(0.62, 0.62, 0.58, 1.0);
uniform float rim_px = 2.2;
uniform float glow_px = 9.0;
void fragment() {
	vec4 c = textureLod(screen_tex, SCREEN_UV, 0.0);
	if (c.a > 0.0001) { c.rgb /= c.a; }
	vec2 d = normalize(light_dir) * SCREEN_PIXEL_SIZE;
	float rim = c.a * (1.0 - textureLod(screen_tex, SCREEN_UV + d * rim_px, 0.0).a);
	float glow = 0.0;
	for (int i = 1; i <= 4; i++) {
		glow += 1.0 - textureLod(screen_tex, SCREEN_UV + d * glow_px * float(i) / 4.0, 0.0).a;
	}
	glow = c.a * glow / 4.0;
	vec3 col = c.rgb + rim_color.rgb * (clamp(rim, 0.0, 1.0) * 0.7 + glow * 0.2);
	COLOR = vec4(col, c.a);
}
"""

static var _rim: ShaderMaterial


## A CanvasGroup that lights the edges of everything inside it from above.
static func rim_group(parent: Node) -> CanvasGroup:
	if _rim == null:
		var sh := Shader.new()
		sh.code = RIM_SHADER
		_rim = ShaderMaterial.new()
		_rim.shader = sh
	var g := CanvasGroup.new()
	g.fit_margin = 24.0
	g.clear_margin = 24.0
	g.material = _rim
	parent.add_child(g)
	return g


static var _sway: ShaderMaterial
static var _water: ShaderMaterial
static var _halo_tex: GradientTexture2D


## Shared material that makes grass, leaves and cloth sway.
static func sway_material() -> ShaderMaterial:
	if _sway == null:
		var sh := Shader.new()
		sh.code = SWAY_SHADER
		_sway = ShaderMaterial.new()
		_sway.shader = sh
	return _sway


static func water_material() -> ShaderMaterial:
	if _water == null:
		var sh := Shader.new()
		sh.code = WATER_SHADER
		_water = ShaderMaterial.new()
		_water.shader = sh
	return _water


## A swaying blade/leaf: points in metres (y up); the last point is the tip.
static func blade(parent: Node, points: Array, color: Color = BLACK) -> Polygon2D:
	var pg := polygon(parent, points, color)
	var uv := PackedVector2Array()
	for i in points.size():
		uv.append(Vector2(0, 1.0 if i == points.size() - 1 else 0.0))
	pg.uv = uv
	pg.material = sway_material()
	return pg


## A soft round glow (additive), e.g. around a lamp. Radius in pixels.
static func halo(parent: Node, pos: Vector2, radius: float, color: Color) -> Sprite2D:
	if _halo_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.25, Color(1, 1, 1, 0.45))
		_halo_tex = GradientTexture2D.new()
		_halo_tex.gradient = g
		_halo_tex.fill = GradientTexture2D.FILL_RADIAL
		_halo_tex.fill_from = Vector2(0.5, 0.5)
		_halo_tex.fill_to = Vector2(1.0, 0.5)
		_halo_tex.width = 128
		_halo_tex.height = 128
	var sp := Sprite2D.new()
	sp.texture = _halo_tex
	sp.position = pos
	sp.scale = Vector2.ONE * radius * 2.0 / 128.0
	sp.modulate = color
	sp.material = additive()
	parent.add_child(sp)
	return sp


## A cone of light falling from `pos` (pixels): bright at the top, fading out.
static func light_cone(parent: Node, pos: Vector2, length: float, top_w: float, bottom_w: float, color: Color) -> Polygon2D:
	var pg := Polygon2D.new()
	pg.polygon = PackedVector2Array([pos + Vector2(-top_w, 0), pos + Vector2(top_w, 0),
		pos + Vector2(bottom_w, length), pos + Vector2(-bottom_w, length)])
	var faded := Color(color, 0.0)
	pg.vertex_colors = PackedColorArray([color, color, faded, faded])
	pg.material = additive()
	parent.add_child(pg)
	return pg


static func additive() -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return m
