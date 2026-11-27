extends CanvasLayer
## On-screen buttons for phones and tablets. They press the same input
## actions as the keyboard, so the rest of the game doesn't know the
## difference. Only shown on touchscreens.
##
##   left thumb:  ◀  ▶   (slide between them without lifting)
##   right thumb: jump (big), grab, hide

const SIZE := 132.0       # Button diameter in viewport pixels.
const MARGIN := 34.0

var _buttons: Array = []  # [TouchScreenButton, anchor (0 = left, 1 = right), centre offset, diameter]
var _rotate_hint: Label
var _tex_cache: Dictionary = {}


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = should_show()
	if not visible:
		return
	_add_button("move_left", "left", 0, Vector2(MARGIN + SIZE * 0.5, -MARGIN - SIZE * 0.5))
	_add_button("move_right", "right", 0, Vector2(MARGIN + SIZE * 1.6, -MARGIN - SIZE * 0.5))
	_add_button("jump", "up", 1, Vector2(-MARGIN - SIZE * 0.62, -MARGIN - SIZE * 0.62), 1.25)
	_add_button("grab", "hand", 1, Vector2(-MARGIN - SIZE * 1.85, -MARGIN - SIZE * 0.42))
	_add_button("hide", "down", 1, Vector2(-MARGIN - SIZE * 0.62, -MARGIN - SIZE * 1.95), 0.85)
	_rotate_hint = Label.new()
	_rotate_hint.text = "turn your phone sideways"
	_rotate_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rotate_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_rotate_hint.add_theme_font_size_override("font_size", 34)
	_rotate_hint.add_theme_color_override("font_color", Color(0.85, 0.85, 0.82))
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.85)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.add_child(_rotate_hint)
	_rotate_hint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.name = "RotateHint"
	add_child(bg)
	get_viewport().size_changed.connect(_layout)
	_layout()


## True on phones and tablets (or anything with a touchscreen and no keyboard
## pressed yet).
static func should_show() -> bool:
	if OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_feature("mobile"):
		return true
	return DisplayServer.is_touchscreen_available()


func _layout() -> void:
	var view := get_viewport().get_visible_rect().size
	for b in _buttons:
		var anchor_x: float = 0.0 if b[1] == 0 else view.x
		var d: float = b[3]
		(b[0] as Node2D).position = Vector2(anchor_x, view.y) + (b[2] as Vector2) - Vector2(d, d) * 0.5
	var portrait := view.y > view.x
	get_node("RotateHint").visible = portrait


func _add_button(action: String, icon: String, anchor: int, offset: Vector2, scale_f: float = 1.0) -> void:
	var b := TouchScreenButton.new()
	b.action = action
	b.passby_press = action.begins_with("move")
	var d := SIZE * scale_f
	b.texture_normal = _circle(int(d), 0.16)
	b.texture_pressed = _circle(int(d), 0.38)
	var shape := CircleShape2D.new()
	shape.radius = d * 0.62  # A bit bigger than it looks: easier to hit.
	b.shape = shape
	b.shape_centered = true
	b.visibility_mode = TouchScreenButton.VISIBILITY_ALWAYS
	add_child(b)
	var ic := _icon(icon, d)
	ic.position = Vector2(d, d) * 0.5
	b.add_child(ic)
	_buttons.append([b, anchor, offset, d])


func _circle(d: int, alpha: float) -> ImageTexture:
	var key := "%d_%f" % [d, alpha]
	if _tex_cache.has(key):
		return _tex_cache[key]
	var img := Image.create(d, d, false, Image.FORMAT_RGBA8)
	var c := Vector2(d, d) * 0.5
	var r := d * 0.5 - 2.0
	for y in d:
		for x in d:
			var dist := Vector2(x + 0.5, y + 0.5).distance_to(c)
			var a := 0.0
			if dist < r:
				a = alpha
				if dist > r - 4.0:
					a = 0.55  # Ring.
			a *= clampf(r - dist + 1.0, 0.0, 1.0)
			img.set_pixel(x, y, Color(0.92, 0.92, 0.88, a))
	var t := ImageTexture.create_from_image(img)
	_tex_cache[key] = t
	return t


func _icon(kind: String, d: float) -> Polygon2D:
	var p := Polygon2D.new()
	p.color = Color(0.95, 0.95, 0.9, 0.8)
	var s := d * 0.2
	match kind:
		"left":
			p.polygon = PackedVector2Array([Vector2(-s, 0), Vector2(s * 0.7, -s), Vector2(s * 0.7, s)])
		"right":
			p.polygon = PackedVector2Array([Vector2(s, 0), Vector2(-s * 0.7, -s), Vector2(-s * 0.7, s)])
		"up":
			p.polygon = PackedVector2Array([Vector2(0, -s), Vector2(s, s * 0.7), Vector2(-s, s * 0.7)])
		"down":
			p.polygon = PackedVector2Array([Vector2(0, s), Vector2(s, -s * 0.7), Vector2(-s, -s * 0.7)])
		"hand":
			# An open hand: palm and four fingers.
			var pts := PackedVector2Array()
			for i in 12:
				var a := TAU * i / 12.0
				pts.append(Vector2(cos(a) * s * 0.55, sin(a) * s * 0.5 + s * 0.35))
			p.polygon = pts
			for f in 4:
				var finger := Polygon2D.new()
				finger.color = p.color
				var fx := (f - 1.5) * s * 0.32
				finger.polygon = PackedVector2Array([Vector2(fx - s * 0.1, 0), Vector2(fx + s * 0.1, 0),
					Vector2(fx + s * 0.09, -s * 0.85), Vector2(fx - s * 0.09, -s * 0.85)])
				p.add_child(finger)
	return p
