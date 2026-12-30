class_name MeshKit
## Small helpers for building procedural meshes.

static var _cache := {}


## Skins a tube through rings of [z, y, half_width, half_height] in the YZ plane.
static func loft(key: String, rings: Array, seg := 14) -> ArrayMesh:
	if _cache.has(key):
		return _cache[key]
	rings = _smooth(rings)
	seg = maxi(seg + 4, 12)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var length := 0.0
	for i in rings.size():
		var c := Vector3(0, rings[i][1], rings[i][0])
		var a: Array = rings[maxi(i - 1, 0)]
		var b: Array = rings[mini(i + 1, rings.size() - 1)]
		var tangent := Vector3(0, b[1] - a[1], b[0] - a[0]).normalized()
		var up := tangent.cross(Vector3.RIGHT).normalized()
		var slope: float = ((a[2] + a[3]) - (b[2] + b[3])) * 0.5
		var span := Vector2(b[0] - a[0], b[1] - a[1]).length()
		if i > 0:
			length += c.distance_to(Vector3(0, rings[i - 1][1], rings[i - 1][0]))
		for s in seg + 1:
			var t := TAU * s / seg
			var rw: float = rings[i][2]
			var rh: float = rings[i][3]
			verts.append(c + Vector3.RIGHT * cos(t) * rw + up * sin(t) * rh)
			var n := (Vector3.RIGHT * cos(t) * rh + up * sin(t) * rw).normalized()
			norms.append((n * span + tangent * slope).normalized())
			uvs.append(Vector2(float(s) / seg, length))
	for i in rings.size() - 1:
		for s in seg:
			var p := i * (seg + 1) + s
			var q := p + seg + 1
			for tri in [[p, q, p + 1], [p + 1, q, q + 1]]:
				var face := (verts[tri[2]] - verts[tri[0]]).cross(verts[tri[1]] - verts[tri[0]])
				if face.dot(norms[tri[0]] + norms[tri[1]] + norms[tri[2]]) < 0.0:
					idx.append_array([tri[0], tri[2], tri[1]])
				else:
					idx.append_array(tri)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_cache[key] = mesh
	return mesh


## Adds rings along a Catmull-Rom curve between the given ones, so lofts bend
## smoothly through their rings rather than in straight, faceted sections.
static func _smooth(rings: Array, steps := 3) -> Array:
	var out := []
	var last := rings.size() - 1
	for i in last:
		var p0: Array = rings[maxi(i - 1, 0)]
		var p1: Array = rings[i]
		var p2: Array = rings[i + 1]
		var p3: Array = rings[mini(i + 2, last)]
		for k in steps:
			var t := float(k) / steps
			var ring := []
			for c in 4:
				var v: float = 0.5 * (2.0 * p1[c] + (p2[c] - p0[c]) * t + (2.0 * p0[c] - 5.0 * p1[c] + 4.0 * p2[c] - p3[c]) * t * t + (3.0 * p1[c] - p0[c] - 3.0 * p2[c] + p3[c]) * t * t * t)
				# Keep each width between its neighbours' so tips don't bulge or pinch through.
				ring.append(clampf(v, minf(p1[c], p2[c]), maxf(p1[c], p2[c])) if c >= 2 else v)
			out.append(ring)
	out.append(rings[last])
	return out


static func ball(radius: float, detail := 12) -> SphereMesh:
	var key := "ball%f/%d" % [radius, detail]
	if not _cache.has(key):
		var m := SphereMesh.new()
		m.radius = radius
		m.height = radius * 2.0
		m.radial_segments = detail
		m.rings = maxi(detail / 2, 3)
		_cache[key] = m
	return _cache[key]


static func rod(bottom: float, top: float, height: float, seg := 8) -> CylinderMesh:
	var key := "rod%f/%f/%f/%d" % [bottom, top, height, seg]
	if not _cache.has(key):
		var m := CylinderMesh.new()
		m.bottom_radius = bottom
		m.top_radius = top
		m.height = height
		m.radial_segments = seg
		m.rings = 1
		_cache[key] = m
	return _cache[key]


static func paint(color: Variant, rough := 0.8, glow := 0.0) -> StandardMaterial3D:
	var key := "mat%s/%f/%f" % [color, rough, glow]
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(str(color)) if color is String else color
		m.roughness = rough
		if glow > 0.0:
			m.emission_enabled = true
			m.emission = m.albedo_color
			m.emission_energy_multiplier = glow
		_cache[key] = m
	return _cache[key]


static func add(parent: Node3D, mesh: Mesh, material: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = pos
	node.rotation = rot
	node.scale = scl
	parent.add_child(node)
	return node


static func wood(color: String, horizontal := false, plank := 0.22) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/wood.gdshader")
	m.set_shader_parameter("color", Color(color))
	m.set_shader_parameter("horizontal", horizontal)
	m.set_shader_parameter("plank", plank)
	return m


static func box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return add(parent, mesh, mat, pos, rot)


static func lamp(parent: Node3D, pos: Vector3, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.omni_range = reach
	l.light_color = Color("#ffc27a")
	parent.add_child(l)
	return l


static func gable(parent: Node3D, width: float, depth: float, rise: float, eave: float, wall: Material, roof: Material) -> void:
	for side in [-1.0, 1.0]:
		var prism := PrismMesh.new()
		prism.size = Vector3(width, rise, 0.12)
		add(parent, prism, wall, Vector3(0, eave + rise * 0.5, side * (depth * 0.5 - 0.06)))
		var run := width * 0.5 + 0.35
		var tilt := atan2(rise, width * 0.5)
		box(parent, Vector3(run / cos(tilt), 0.1, depth + 0.7), Vector3(side * run * 0.5, eave + rise - tan(tilt) * run * 0.5 + 0.06, 0), roof, Vector3(0, 0, -side * tilt))
