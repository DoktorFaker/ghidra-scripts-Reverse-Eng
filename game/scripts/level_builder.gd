extends RefCounted
## Helpers for building blockout geometry from code.
## Placeholder art: every piece is a coloured box you can later swap for a model.

static var _mats: Dictionary = {}


static func mat(color: Color, emission: Color = Color.BLACK, rough: float = 0.85) -> StandardMaterial3D:
	var key := "%s|%s|%s" % [color, emission, rough]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emission != Color.BLACK:
		m.emission_enabled = true
		m.emission = emission
	_mats[key] = m
	return m


## A box centred on `center`. With `collide` it is a StaticBody3D (and is baked
## into the stalkers' navigation mesh). A colour with alpha 0 makes it invisible.
static func box(parent: Node, center: Vector3, size: Vector3, color: Color, collide: bool = true) -> Node3D:
	var root: Node3D
	if collide:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		body.add_child(cs)
		root = body
	else:
		root = Node3D.new()
	root.position = center
	if color.a > 0.0:
		root.add_child(mesh(BoxMesh.new(), Vector3.ZERO, color, size))
	parent.add_child(root)
	return root


## A MeshInstance3D. For BoxMesh `size` sets the box size.
static func mesh(m: Mesh, pos: Vector3, color: Color, size: Vector3 = Vector3.ONE, emission: Color = Color.BLACK) -> MeshInstance3D:
	if m is BoxMesh:
		(m as BoxMesh).size = size
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	mi.material_override = mat(color, emission)
	return mi


static func sphere(radius: float, height: float = -1.0) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0 if height < 0.0 else height
	return s


static func cylinder(radius: float, height: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = height
	return c


## A wall across the corridor at `x` (spanning z0..z1) with a doorway
## between z_open0..z_open1 that is `open_h` tall.
static func partition(parent: Node, x: float, z_open0: float, z_open1: float, open_h: float, color: Color,
		z0: float = -3.0, z1: float = 3.0, height: float = 5.0, thick: float = 0.4) -> void:
	if z_open0 > z0:
		box(parent, Vector3(x, height * 0.5, (z0 + z_open0) * 0.5), Vector3(thick, height, z_open0 - z0), color)
	if z1 > z_open1:
		box(parent, Vector3(x, height * 0.5, (z_open1 + z1) * 0.5), Vector3(thick, height, z1 - z_open1), color)
	box(parent, Vector3(x, (open_h + height) * 0.5, (z_open0 + z_open1) * 0.5),
		Vector3(thick, height - open_h, z_open1 - z_open0), color)


static func omni(parent: Node, pos: Vector3, color: Color, energy: float, light_range: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = light_range
	l.omni_attenuation = 1.2
	parent.add_child(l)
	return l
