extends CanvasLayer
## On-screen text, fades, vignette and film grain.

const VIGNETTE := """
shader_type canvas_item;
uniform float strength = 0.92;
float rand(vec2 co) { return fract(sin(dot(co, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	float d = distance(UV, vec2(0.5));
	float v = smoothstep(0.3, 0.82, d) * strength;
	float n = rand(floor(UV * vec2(640.0, 360.0)) + fract(TIME * 7.0) * 91.0);
	float edge = pow(1.0 - v, 3.0);
	COLOR = vec4(vec3(n) * edge, v + 0.022 * edge);
}
"""

var _hint: Label
var _prompt: Label
var _notice: Label
var _title: Label
var _sub: Label
var _pause: Label
var _fade: ColorRect
var _hint_tw: Tween
var _notice_tw: Tween


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	var vign := ColorRect.new()
	vign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = VIGNETTE
	var m := ShaderMaterial.new()
	m.shader = sh
	vign.material = m
	add_child(vign)
	vign.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hint = _label(22, 0.0, 0.0, 24.0, 110.0)
	_prompt = _label(24, 1.0, 1.0, -90.0, -36.0)
	_notice = _label(24, 0.5, 0.5, 110.0, 170.0)
	_title = _label(46, 0.5, 0.5, -80.0, -10.0)
	_sub = _label(22, 0.5, 0.5, 0.0, 44.0)
	_pause = _label(30, 0.5, 0.5, -30.0, 30.0)
	_pause.text = "PAUSED  -  Esc to resume"
	_pause.visible = false
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	move_child(_fade, 1)
	for l in [_hint, _notice, _title, _sub]:
		l.modulate.a = 0.0
	Game.pause_changed.connect(func(p: bool) -> void: _pause.visible = p)


func _label(size: int, a_top: float, a_bottom: float, top: float, bottom: float) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(0.86, 0.9, 0.84))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	l.add_theme_constant_override("outline_size", 8)
	add_child(l)
	l.anchor_left = 0.0
	l.anchor_right = 1.0
	l.anchor_top = a_top
	l.anchor_bottom = a_bottom
	l.offset_left = 40.0
	l.offset_right = -40.0
	l.offset_top = top
	l.offset_bottom = bottom
	return l


func show_hint(text: String, duration: float = 4.0) -> void:
	_hint.text = text
	if _hint_tw:
		_hint_tw.kill()
	_hint_tw = _pulse(_hint, duration)


func notify(text: String) -> void:
	_notice.text = text
	if _notice_tw:
		_notice_tw.kill()
	_notice_tw = _pulse(_notice, 3.0)


func set_prompt(text: String) -> void:
	_prompt.text = text


func fade(alpha: float, duration: float) -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", alpha, duration)
	await tw.finished


func intro(title: String, subtitle: String) -> void:
	_fade.color.a = 1.0
	_title.text = title
	_sub.text = subtitle
	var tw := create_tween()
	tw.tween_property(_title, "modulate:a", 1.0, 1.0)
	tw.parallel().tween_property(_sub, "modulate:a", 1.0, 1.0)
	tw.tween_interval(1.6)
	tw.tween_property(_title, "modulate:a", 0.0, 0.8)
	tw.parallel().tween_property(_sub, "modulate:a", 0.0, 0.8)
	tw.tween_property(_fade, "color:a", 0.0, 1.4)


func outro(title: String, subtitle: String) -> void:
	_title.text = title
	_sub.text = subtitle
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 0.88, 2.0)
	tw.tween_property(_title, "modulate:a", 1.0, 1.0)
	tw.parallel().tween_property(_sub, "modulate:a", 1.0, 1.0)


func _pulse(l: Label, duration: float) -> Tween:
	var tw := create_tween()
	tw.tween_property(l, "modulate:a", 1.0, 0.35)
	tw.tween_interval(duration)
	tw.tween_property(l, "modulate:a", 0.0, 0.8)
	return tw
