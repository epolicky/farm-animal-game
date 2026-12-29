class_name Flora
extends Node3D
## Trees, bushes and plants. Everything is batched by mesh and material, so
## thousands of plants cost only a few dozen draw calls.

const TREES := ["oak", "maple", "birch", "pine", "spruce", "apple", "cherry", "poplar"]
const BUSHES := ["boxwood", "berry", "hydrangea", "lilac", "juniper", "forsythia"]
const PLANTS := ["fern", "tall_grass", "daisy", "sunflower", "tulip", "lavender", "coneflower", "mushroom"]
## Trunk or stem radius that birds and the farmer must walk around.
const GIRTH := {"oak": 0.4, "maple": 0.32, "birch": 0.2, "pine": 0.28, "spruce": 0.28, "apple": 0.25, "cherry": 0.24, "poplar": 0.25, "willow": 0.45,
	"boxwood": 0.45, "berry": 0.4, "hydrangea": 0.45, "lilac": 0.45, "juniper": 0.35, "forsythia": 0.45}

var solids: Array[Vector3] = []
var counts := {}
var _batches := {}
var _leaf := StandardMaterial3D.new()
var _thin := StandardMaterial3D.new()
var _bark: StandardMaterial3D
var _sway := ShaderMaterial.new()


func _init() -> void:
	_leaf.vertex_color_use_as_albedo = true
	_leaf.vertex_color_is_srgb = true
	_leaf.roughness = 1.0
	_thin = _leaf.duplicate()
	_thin.cull_mode = BaseMaterial3D.CULL_DISABLED
	_bark = _leaf
	_sway.shader = preload("res://shaders/grass.gdshader")


# --- meshes ------------------------------------------------------------------

func _blob(k: int) -> ArrayMesh:
	## A lumpy ball, so foliage doesn't look like balloons.
	var key := "blob%d" % k
	if MeshKit._cache.has(key):
		return MeshKit._cache[key]
	var noise := FastNoiseLite.new()
	noise.seed = k
	noise.frequency = 1.3
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 16
	var rings := 10
	for r in rings + 1:
		for s in seg + 1:
			var lat := PI * r / rings
			var lon := TAU * (s % seg) / seg
			var d := Vector3(sin(lat) * cos(lon), cos(lat), sin(lat) * sin(lon))
			var bump := 1.0 + 0.3 * noise.get_noise_3dv(d * 1.4) + 0.16 * noise.get_noise_3dv(d * 4.0)
			st.set_normal(d)
			st.add_vertex(d * bump)
	for r in rings:
		for s in seg:
			var a := r * (seg + 1) + s
			var b := a + seg + 1
			for i in [a, b, a + 1, a + 1, b, b + 1]:
				st.add_index(i)
	st.generate_normals()
	MeshKit._cache[key] = st.commit()
	return MeshKit._cache[key]


func _fern_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f in 8:
		var turn := Basis(Vector3.UP, TAU * f / 8.0 + 0.3 * (f % 2))
		var last := Vector3.ZERO
		for i in 8:
			var t := (i + 1) / 8.0
			var p := Vector3(0, 0.42 * sin(t * 2.2), -0.55 * t)
			var wide := 0.13 * sin(PI * clampf(t * 0.9 + 0.08, 0, 1))
			for side in [-1.0, 1.0]:
				for v in [last, p, (last + p) * 0.5 + Vector3(side * wide, -0.02, -0.04)]:
					st.set_normal(turn * Vector3(0, 1, 0.3).normalized())
					st.add_vertex(turn * v)
			last = p
	return st.commit()


func _blade_mesh(count: int, tall: float, wide: float, splay: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in count:
		var a := i * 2.4
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-sin(a), 0, cos(a)) * wide
		var root := out * 0.05
		var h := tall * (0.7 + 0.3 * absf(sin(i * 1.7)))
		var mid := root + out * splay * 0.35 + Vector3.UP * h * 0.6
		var tip := root + out * splay + Vector3.UP * h
		for v in [[root - side, 0.0], [root + side, 0.0], [mid + side, 0.6], [root - side, 0.0], [mid + side, 0.6], [mid - side, 0.6], [mid - side, 0.6], [mid + side, 0.6], [tip, 1.0]]:
			st.set_uv(Vector2(0, v[1]))
			st.set_normal(Vector3.UP)
			st.add_vertex(v[0])
	return st.commit()


func _petal_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 9:
		var a := TAU * i / 9.0
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-sin(a), 0, cos(a)) * 0.24
		for v in [out * 0.15, out * 0.65 + side, out * 0.65 - side, out * 0.65 + side, out + Vector3.UP * 0.06, out * 0.65 - side]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	return st.commit()


func _mesh(id: String) -> Mesh:
	var key := "flora_" + id
	if not MeshKit._cache.has(key):
		var m: Mesh
		match id:
			"fern": m = _fern_mesh()
			"blades": m = _blade_mesh(16, 0.75, 0.012, 0.3)
			"leaves": m = _blade_mesh(6, 0.28, 0.03, 0.12)
			"petals": m = _petal_mesh()
			"cone": m = MeshKit.rod(1.0, 0.08, 1.0, 11)
			"stick": m = MeshKit.rod(1.0, 0.8, 1.0, 8)
			"bead": m = MeshKit.ball(1.0, 8)
			"shingle": m = MeshKit.rod(1.0, 0.0, 1.0, 9)
		MeshKit._cache[key] = m
	return MeshKit._cache[key]


# --- batching ----------------------------------------------------------------

func _put(mesh: Mesh, mat: Material, root: Transform3D, at: Vector3, size: Vector3, color: Color, rot := Vector3.ZERO) -> void:
	var key := [mesh, mat]
	if not _batches.has(key):
		_batches[key] = [[], []]
	_batches[key][0].append(root * Transform3D(Basis.from_euler(rot).scaled_local(size), at))
	_batches[key][1].append(color)


func flush() -> void:
	for key in _batches:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = key[0]
		mm.instance_count = _batches[key][0].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, _batches[key][0][i])
			mm.set_instance_color(i, _batches[key][1][i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = key[1]
		add_child(node)
	_batches.clear()


func plant(id: String, x: float, z: float, size := 1.0) -> void:
	var root := Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * size), Vector3(x, Game.world.height(x, z) - 0.03, z))
	counts[id] = counts.get(id, 0) + 1
	if GIRTH.has(id):
		solids.append(Vector3(x, z, GIRTH[id] * size))
	match id:
		"oak": _broadleaf(root, 0.34, 3.4, "#5b4330", ["#3f6b2a", "#4f7a30", "#5d8436"], 1.0, 3.8, 1.2, 8)
		"maple": _broadleaf(root, 0.27, 3.3, "#6a5344", [["#c4562a", "#d9772f", "#b5402a"], ["#d89b2e", "#e0b040", "#c98427"], ["#5a8034", "#6b9040", "#7a9a3c"]].pick_random(), 0.92, 3.9, 0.95, 7)
		"apple": _fruit(root, ["#4d7a33", "#5d8a3c", "#6b9644"], "#d02f2a")
		"cherry": _broadleaf(root, 0.2, 2.3, "#5a3a34", ["#f3bccb", "#f7cfd9", "#eaa2b7"], 0.78, 2.7, 0.9, 7)
		"birch": _birch(root)
		"poplar":
			_put(_mesh("stick"), _bark, root, Vector3(0, 1.0, 0), Vector3(0.2, 2.0, 0.2), Color("#77705f"))
			for i in 5:
				_put(_blob(i % 3), _leaf, root, Vector3(0, 2.2 + i * 1.15, 0), Vector3(1, 1.15, 1) * (0.95 - absf(i - 1.4) * 0.17), Color("#6f9440").lerp(Color("#8aa84a"), randf()))
		"pine": _conifer(root, 4, 1.75, 1.7, "#3c6338", 1.7)
		"spruce": _conifer(root, 7, 1.45, 1.15, "#2f5648", 0.7)
		"willow": _willow(root)
		"boxwood":
			for i in 3:
				_put(_blob(i), _leaf, root, Vector3((i - 1) * 0.35, 0.36, 0.12 * (i % 2)), Vector3(0.46, 0.44, 0.46), Color("#3e6a30").lerp(Color("#548040"), randf()))
		"berry": _bush(root, "#47703a", ["#a81f3c", "#7a1f58"].pick_random(), 0.032, 34)
		"hydrangea": _bush(root, "#4f7d3e", ["#7f9fe0", "#d98fc0", "#b99be6", "#f0eef5"].pick_random(), 0.12, 15)
		"lilac": _bush(root, "#5b8246", "#a98bd6", 0.085, 22, 1.45)
		"forsythia": _bush(root, "#8f9a35", "#f2cf33", 0.05, 46, 1.2)
		"juniper":
			for i in 3:
				_put(_mesh("cone"), _leaf, root, Vector3(0, 0.45 + i * 0.42, 0), Vector3(0.5 - i * 0.12, 0.75, 0.5 - i * 0.12), Color("#4d7360").lerp(Color("#5f8772"), randf()))
		"fern": _put(_mesh("fern"), _thin, root, Vector3.ZERO, Vector3.ONE, Color("#4f8a3a").lerp(Color("#6f9c42"), randf()))
		"tall_grass":
			_put(_mesh("blades"), _sway, root, Vector3.ZERO, Vector3.ONE * randf_range(0.9, 1.5), Color(0.38, 0.4, 0.13).lerp(Color(0.5, 0.42, 0.2), randf()))
		"daisy": _flowers(root, 6, 0.3, 0.075, "#fbf8ee", "#efc12f")
		"coneflower": _flowers(root, 5, 0.48, 0.085, ["#c86a9c", "#e0852f", "#f0c23a"].pick_random(), "#5b2f1c")
		"sunflower": _flowers(root, 3, 1.35, 0.2, "#f3b81f", "#4a2c16")
		"tulip":
			for i in 6:
				var p := _around(0.2)
				_put(_mesh("stick"), _leaf, root, p + Vector3(0, 0.14, 0), Vector3(0.007, 0.28, 0.007), Color("#5f8f3c"))
				_put(_mesh("bead"), _leaf, root, p + Vector3(0, 0.31, 0), Vector3(0.035, 0.052, 0.035), Color(["#d8342f", "#f1c232", "#e989b4", "#f6efe2", "#7d3f98"].pick_random()))
			_put(_mesh("leaves"), _sway, root, Vector3.ZERO, Vector3.ONE, Color(0.2, 0.36, 0.12))
		"lavender":
			_put(_mesh("blades"), _sway, root, Vector3.ZERO, Vector3(0.8, 0.6, 0.8), Color(0.3, 0.38, 0.24))
			for i in 14:
				var p := _around(0.24)
				_put(_mesh("bead"), _leaf, root, p + Vector3(0, randf_range(0.38, 0.52), 0), Vector3(0.018, 0.07, 0.018), Color("#8a6fc4").lerp(Color("#a98be0"), randf()))
		"mushroom":
			var cap := Color(["#c23a2a", "#b98a55", "#e6d8bd"].pick_random())
			for i in 4:
				var p := _around(0.14)
				var h := randf_range(0.06, 0.13)
				_put(_mesh("stick"), _leaf, root, p + Vector3(0, h * 0.5, 0), Vector3(0.014, h, 0.014), Color("#efe6d2"))
				_put(_mesh("bead"), _leaf, root, p + Vector3(0, h, 0), Vector3(0.045, 0.028, 0.045), cap)
		"cattail":
			_put(_mesh("blades"), _sway, root, Vector3.ZERO, Vector3(0.8, 1.6, 0.8), Color(0.24, 0.36, 0.12))
			for i in 4:
				var p := _around(0.16)
				_put(_mesh("stick"), _leaf, root, p + Vector3(0, 0.6, 0), Vector3(0.008, 1.2, 0.008), Color("#7f8f4a"))
				_put(_mesh("stick"), _leaf, root, p + Vector3(0, 1.18, 0), Vector3(0.028, 0.2, 0.028), Color("#6b4022"))


func _around(r: float) -> Vector3:
	var a := randf() * TAU
	return Vector3(cos(a), 0, sin(a)) * randf_range(r * 0.2, r)


func _broadleaf(root: Transform3D, girth: float, trunk: float, bark: String, greens: Array, blob: float, crown: float, spread: float, count: int) -> void:
	_put(_mesh("stick"), _bark, root, Vector3(0, trunk * 0.5, 0), Vector3(girth, trunk, girth), Color(bark))
	for i in 3: # limbs
		var a := i * 2.1
		_put(_mesh("stick"), _bark, root, Vector3(cos(a) * 0.4, trunk * 0.9, sin(a) * 0.4), Vector3(girth * 0.35, 1.3, girth * 0.35), Color(bark), Vector3(sin(a) * 0.7, 0, -cos(a) * 0.7))
	for i in count + 1:
		var a := TAU * i / count
		var p := Vector3(cos(a) * spread, crown + 0.35 * sin(i * 2.4), sin(a) * spread) if i < count else Vector3(0, crown + 0.85 * blob, 0)
		_put(_blob(i % 3), _leaf, root, p, Vector3.ONE * blob * randf_range(0.85, 1.2), Color(greens[i % greens.size()]))


func _fruit(root: Transform3D, greens: Array, fruit: String) -> void:
	_broadleaf(root, 0.2, 2.1, "#64503f", greens, 0.75, 2.6, 0.85, 7)
	for i in 26:
		var a := randf() * TAU
		var lift := randf_range(-0.5, 0.55)
		var r := 1.58 * sqrt(1.0 - lift * lift * 0.7)
		_put(_mesh("bead"), _leaf, root, Vector3(cos(a) * r, 2.6 + lift, sin(a) * r), Vector3.ONE * 0.075, Color(fruit))


func _birch(root: Transform3D) -> void:
	_put(_mesh("stick"), _bark, root, Vector3(0, 2.3, 0), Vector3(0.14, 4.6, 0.14), Color("#ece8df"))
	for i in 9:
		_put(_mesh("stick"), _bark, root, Vector3(0.012 * sin(i * 3.0), 0.4 + i * 0.36, 0.012 * cos(i * 2.0)), Vector3(0.142, 0.035 + 0.02 * (i % 3), 0.142), Color("#3a3632"))
	for i in 7:
		var a := i * 2.4
		_put(_blob(i % 3), _leaf, root, Vector3(cos(a) * 0.55, 3.2 + i * 0.36, sin(a) * 0.55), Vector3(0.75, 0.62, 0.75) * (1.1 - i * 0.07), Color("#8fae45").lerp(Color("#c0b849"), randf() * 0.7))


func _conifer(root: Transform3D, tiers: int, wide: float, tall: float, color: String, bare: float) -> void:
	_put(_mesh("stick"), _bark, root, Vector3(0, bare, 0), Vector3(0.2, bare * 2.0, 0.2), Color("#5a4132"))
	for i in tiers:
		var t := float(i) / tiers
		var w := wide * (1.0 - t * 0.82)
		_put(_mesh("shingle"), _leaf, root, Vector3(0, bare + tall * (0.5 + i * 0.62), 0), Vector3(w, tall * (1.0 - t * 0.2), w), Color(color).lightened(0.1 * t + randf() * 0.05), Vector3(0, i * 0.9, 0))


func _willow(root: Transform3D) -> void:
	_put(_mesh("stick"), _bark, root, Vector3(0, 1.7, 0), Vector3(0.38, 3.4, 0.38), Color("#6b5b45"))
	_put(_blob(1), _leaf, root, Vector3(0, 4.1, 0), Vector3(2.0, 1.1, 2.0), Color("#87a044"))
	for i in 30:
		var a := i * 2.4
		var r := randf_range(1.3, 2.25)
		var drop := randf_range(1.9, 2.8)
		_put(_blob(i % 3), _leaf, root, Vector3(cos(a) * r, 4.1 - drop * 0.5, sin(a) * r), Vector3(0.2, drop * 0.55, 0.2), Color("#93ab4c").lerp(Color("#748f3a"), randf()))


func _bush(root: Transform3D, green: String, bloom: String, size: float, blooms: int, tall := 1.0) -> void:
	for i in 5:
		var a := i * 1.4
		var p := Vector3(cos(a) * 0.32, 0.38 * tall, sin(a) * 0.32) if i < 4 else Vector3(0, 0.62 * tall, 0)
		_put(_blob(i % 3), _leaf, root, p, Vector3(0.42, 0.42 * tall, 0.42), Color(green).lightened(randf() * 0.1))
	for i in blooms:
		var a := randf() * TAU
		var up := randf_range(0.05, 0.95)
		var r := 0.7 * sqrt(1.0 - up * up)
		_put(_mesh("bead"), _leaf, root, Vector3(cos(a) * r, (0.32 + up * 0.72) * tall, sin(a) * r), Vector3.ONE * size * randf_range(0.8, 1.15), Color(bloom).lightened(randf() * 0.15))


func _flowers(root: Transform3D, count: int, tall: float, size: float, petal: String, heart: String) -> void:
	for i in count:
		var p := _around(0.12 + tall * 0.22)
		var h := tall * randf_range(0.75, 1.1)
		var lean := Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3)) + (Vector3(1.0, 0, 0) if tall > 1.0 else Vector3.ZERO)
		_put(_mesh("stick"), _leaf, root, p + Vector3(0, h * 0.5, 0), Vector3(0.006 + tall * 0.006, h, 0.006 + tall * 0.006), Color("#5f8a3a"))
		_put(_mesh("petals"), _thin, root, p + Vector3(0, h, 0), Vector3.ONE * size, Color(petal), lean)
		_put(_mesh("bead"), _leaf, root, p + Vector3(0, h, 0), Vector3(1, 0.55, 1) * size * 0.36, Color(heart), lean)
	_put(_mesh("leaves"), _sway, root, Vector3.ZERO, Vector3(1, minf(tall * 2.0, 2.4), 1), Color(0.19, 0.34, 0.1))
