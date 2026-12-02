extends CanvasLayer
## No words in the game itself. This only draws the film look (vignette,
## grain, flicker), fades, the opening/closing titles and the pause screen.

const FILM := """
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform vec2 light_uv = vec2(0.62, 0.1);
uniform float ray_strength = 0.75;
uniform int ray_samples = 40;
uniform float ray_decay = 0.965;
uniform int blur_r = 2;
float rand(vec2 co) { return fract(sin(dot(co, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 uv = SCREEN_UV;
	// Volumetric light: march from this pixel toward the light, gathering the
	// bright fog seen along the way. Dark shapes in between block it, so they
	// cast long shafts of shadow through the haze.
	vec2 to_light = light_uv - uv;
	float jitter = rand(uv * 913.0 + fract(TIME)) / float(ray_samples);
	float rays = 0.0;
	float decay = 1.0;
	for (int i = 0; i < ray_samples; i++) {
		vec2 suv = uv + to_light * (float(i) / float(ray_samples) + jitter);
		float l = dot(textureLod(screen_tex, clamp(suv, vec2(0.001), vec2(0.999)), 0.0).rgb, vec3(0.333));
		rays += smoothstep(0.78, 0.97, l) * decay;
		decay *= ray_decay;
	}
	rays /= float(ray_samples);
	float d = distance(uv, vec2(0.5, 0.46));
	// Soft focus toward the edges of the frame.
	float edge_blur = smoothstep(0.3, 0.75, d) * 2.5;
	vec3 c = vec3(0.0);
	float wsum = 0.0;
	for (int x = -blur_r; x <= blur_r; x++) {
		for (int y = -blur_r; y <= blur_r; y++) {
			float w = exp(-float(x * x + y * y) / 4.0);
			c += textureLod(screen_tex, uv + vec2(float(x), float(y)) * SCREEN_PIXEL_SIZE * edge_blur, 0.0).rgb * w;
			wsum += w;
		}
	}
	c /= wsum;
	c += vec3(rays) * ray_strength;
	// Light grade: a soft wash spreading from the light, which ties every layer
	// into one lit scene.
	vec2 la = (uv - light_uv) * vec2(1.78, 1.0);
	c += vec3(0.07) * exp(-dot(la, la) * 2.2);
	// Monochrome with a gentle S-curve.
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	g = smoothstep(0.0, 1.0, g * 0.95 + 0.02);
	// Old film: grain, flicker, the odd scratch and dust speck.
	float t = floor(TIME * 18.0);
	float grain = rand(uv * vec2(1280.0, 720.0) + t * 0.13) - 0.5;
	g += grain * 0.085;
	g *= 0.96 + 0.05 * rand(vec2(t, 3.1));
	float scratch = step(0.9985, rand(vec2(floor(uv.x * 420.0), t))) * step(0.5, rand(vec2(t, 7.0)));
	g = mix(g, 0.75, scratch * 0.35);
	float speck = step(0.99993, rand(floor(uv * vec2(320.0, 180.0)) + t));
	g = mix(g, 0.0, speck);
	// Heavy vignette.
	float vig = smoothstep(0.85, 0.22, d);
	g *= mix(0.08, 1.0, vig);
	COLOR = vec4(vec3(g), 1.0);
}
"""

var _title: Label
var _sub: Label
var _controls: Label
var _pause: Label
var _fade: ColorRect


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	var film := ColorRect.new()
	film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = FILM
	var m := ShaderMaterial.new()
	m.shader = sh
	film.material = m
	if Game.low_quality:
		m.set_shader_parameter("ray_samples", 14)
		m.set_shader_parameter("ray_decay", 0.905)
		m.set_shader_parameter("blur_r", 0)
	add_child(film)
	film.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title = _label(52, -80.0, -10.0)
	_sub = _label(20, 0.0, 40.0)
	_controls = _label(17, 250.0, 290.0)
	_controls.text = "move  A D / arrows      jump  Space      grab / bike  E or Shift      hide  S (in bushes)"
	if preload("res://scripts/touch_controls.gd").should_show():
		_controls.text = ""  # The on-screen buttons explain themselves.
	_pause = _label(28, -20.0, 20.0)
	_pause.text = "paused"
	_pause.visible = false
	for l in [_title, _sub, _controls]:
		l.modulate.a = 0.0
	Game.pause_changed.connect(func(p: bool) -> void: _pause.visible = p)


func _label(size: int, top: float, bottom: float) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(0.85, 0.85, 0.82))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 6)
	add_child(l)
	l.anchor_left = 0.0
	l.anchor_right = 1.0
	l.anchor_top = 0.5
	l.anchor_bottom = 0.5
	l.offset_top = top
	l.offset_bottom = bottom
	return l


func fade(alpha: float, duration: float) -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", alpha, duration)
	await tw.finished


var _intro_tw: Tween


func skip_intro() -> void:
	if _intro_tw:
		_intro_tw.kill()
	_fade.color.a = 0.0
	for l in [_title, _sub, _controls]:
		l.modulate.a = 0.0


func intro(title: String, subtitle: String) -> void:
	_fade.color.a = 1.0
	_title.text = title
	_sub.text = subtitle
	var tw := create_tween()
	_intro_tw = tw
	tw.tween_property(_title, "modulate:a", 1.0, 1.2)
	tw.parallel().tween_property(_sub, "modulate:a", 1.0, 1.2)
	tw.tween_interval(1.5)
	tw.tween_property(_title, "modulate:a", 0.0, 1.0)
	tw.parallel().tween_property(_sub, "modulate:a", 0.0, 1.0)
	tw.tween_property(_fade, "color:a", 0.0, 1.8)
	tw.parallel().tween_property(_controls, "modulate:a", 0.7, 1.8)
	tw.tween_interval(5.0)
	tw.tween_property(_controls, "modulate:a", 0.0, 1.5)


func outro(title: String, subtitle: String) -> void:
	_title.text = title
	_sub.text = subtitle
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 2.5)
	tw.tween_property(_title, "modulate:a", 1.0, 1.5)
	tw.parallel().tween_property(_sub, "modulate:a", 1.0, 1.5)
