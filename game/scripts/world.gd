class_name World
extends Node3D
## Terrain, buildings, collision, bird pathfinding and points of interest.

const CELL := 0.4
const TERRAIN := 280
const POND := Vector3(-27, 0, 20)
const POND_BANK := Vector3(-27, 0, 14.7)
const PATHS := [[Vector2(-14, -9), Vector2(-13, -2)], [Vector2(-13, -2), Vector2(2, 3)], [Vector2(2, 3), Vector2(12, 12)], [Vector2(2, 3), Vector2(19, -12)], [Vector2(12, 14), Vector2(14, 60)], [Vector2(14, 60), Vector2(14, 135)]]
## Building plots. `land` is the land level needed before you can build there.
const SITES := [
	{"pos": Vector3(-14, 0, -12), "land": 0, "cost": 0, "color": "#9c2f22", "name": "Home yard"},
	{"pos": Vector3(25, 0, 3), "land": 0, "cost": 500, "color": "#3f6b62", "name": "East meadow"},
	{"pos": Vector3(-28, 0, -22), "land": 0, "cost": 700, "color": "#3d5f86", "name": "Northwest corner"},
	{"pos": Vector3(-2, 0, 45), "land": 1, "cost": 1000, "color": "#8a6a2f", "name": "South field"},
	{"pos": Vector3(-54, 0, -6), "land": 2, "cost": 1400, "color": "#6b4a78", "name": "West woods"},
]

const SHED := Vector3(3, 0, -26)
const SHED_SIZE := Vector2(6.0, 3.4)
const HAY_RACK := Vector3(0.8, 0, -21.4)
const TROUGH := Vector3(4.6, 0, -21.4)

var half := 42.0
var incubator_pos := Vector3(12.5, 0, -14)
var gate_pos := Vector3(11, 0, 17)
var pump_pos := Vector3(-7, 0, -13)
var stand_pos := Vector3(15, 0, 14)
var house_door := Vector3(20, 0, -16.2)
var coops: Array[Coop] = []
var spots: Array[Dictionary] = []

var _noise := FastNoiseLite.new()
var _grid := AStarGrid2D.new()
var _rects: Array[Rect2] = []
var _circles: Array[Vector3] = []
var _all_rects: Array[Rect2] = []
var _all_circles: Array[Vector3] = []
var _fence_node: Node3D
var _signs: Node3D
var _egg_nodes := Node3D.new()
var _incubator_eggs: Node3D
var _hay: MeshInstance3D
var _trough_water: MeshInstance3D
var _window_mat := StandardMaterial3D.new()
var _lamps: Array[OmniLight3D] = []
var _grown := 0.0 # how far out grass has been planted


func _ready() -> void:
	_noise.seed = 4
	_noise.frequency = 0.02
	seed(11)
	_ground()
	_house()
	_stand()
	_fixtures()
	_goat_shed()
	_pond()
	_plant_flora()
	add_child(_egg_nodes)
	sync()
	randomize()
	Game.egg_changed.connect(refresh_eggs)


# --- queries -----------------------------------------------------------------

func height(x: float, z: float) -> float:
	var r := Vector2(x, z).length()
	var calm := 1.0
	for c in [Vector2(-14, -9), Vector2(17, -17), Vector2(14, 15), Vector2(-27, 20), Vector2(25, 5), Vector2(-28, -20), Vector2(-2, 47), Vector2(-54, -4), Vector2(3, -24)]:
		calm = minf(calm, smoothstep(8.0, 15.0, Vector2(x, z).distance_to(c)))
	var h := sin(x * 0.13) * cos(z * 0.16) * 0.38 * calm
	h += smoothstep(64.0, 125.0, r) * (9.0 + 14.0 * _noise.get_noise_2d(x, z))
	return h - 0.75 * (1.0 - smoothstep(3.0, 6.0, Vector2(x - POND.x, z - POND.z).length()))


func coop_at(p: Vector3) -> Coop:
	for c in coops:
		if c.contains(p):
			return c
	return null


static func in_pond(p: Vector3, reach := 4.5) -> bool:
	return Vector2(p.x - POND.x, p.z - POND.z).length() < reach


func float_y(p: Vector3, size: float) -> float:
	## Height for a swimming bird: feet under water, body on top.
	return maxf(-0.22 - 0.13 * size, height(p.x, p.z))


func in_coop(p: Vector3) -> bool:
	return coop_at(p) != null


func nest_pos(i: int) -> Vector3:
	var n: Dictionary = Game.nests[i]
	return coops[int(n.coop)].nest_spots[int(n.slot)]


func nearest_feeder(p: Vector3) -> Vector3:
	var best := coops[0].feeder_pos
	for c in coops:
		if c.feeder_pos.distance_to(p) < best.distance_to(p):
			best = c.feeder_pos
	return best


func nearest_water(p: Vector3) -> Vector3:
	var best := coops[0].water_pos
	for c in coops:
		if c.water_pos.distance_to(p) < best.distance_to(p):
			best = c.water_pos
	return best


func floor_y(p: Vector3) -> float:
	return 0.08 if in_coop(p) else height(p.x, p.z)


func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x + half) / CELL), floori((p.z + half) / CELL))


func is_open(p: Vector3) -> bool:
	var c := _cell(p)
	return _grid.is_in_boundsv(c) and not _grid.is_point_solid(c)


func blocked(p: Vector3, radius: float) -> bool:
	## Exact collision used by the farmer.
	if absf(p.x) > half - radius or absf(p.z) > half - radius:
		return true
	var at := Vector2(p.x, p.z)
	return _hits(at, radius)


func _hits(at: Vector2, radius: float) -> bool:
	for r in _all_rects:
		if r.grow(radius).has_point(at):
			return true
	for c in _all_circles:
		if at.distance_to(Vector2(c.x, c.y)) < c.z + radius:
			return true
	return false


func slide(from: Vector3, step: Vector3, test: Callable) -> Vector3:
	for option in [step, Vector3(step.x, 0, 0), Vector3(0, 0, step.z)]:
		if test.call(from + option):
			return from + option
	return from


func nearest_open(p: Vector3) -> Vector3:
	if is_open(p):
		return p
	for ring in range(1, 30):
		for a in 16:
			var q := p + Vector3.RIGHT.rotated(Vector3.UP, TAU * a / 16) * ring * 0.3
			if is_open(q):
				return q
	return Vector3.ZERO


func random_open(center: Vector3, radius: float) -> Vector3:
	for i in 12:
		var p := center + Vector3(randf_range(-radius, radius), 0, randf_range(-radius, radius))
		if is_open(p) and not in_coop(p):
			return p
	return nearest_open(center)


func clear_line(a: Vector3, b: Vector3) -> bool:
	var n := ceili(a.distance_to(b) / 0.18)
	for i in n + 1:
		if not is_open(a.lerp(b, float(i) / maxi(n, 1))):
			return false
	return true


func route(from: Vector3, to: Vector3) -> Array[Vector3]:
	from = Vector3(from.x, 0, from.z)
	to = nearest_open(Vector3(to.x, 0, to.z))
	var out: Array[Vector3] = []
	if clear_line(from, to):
		out.append(to)
		return out
	var points := _grid.get_point_path(_cell(nearest_open(from)), _cell(to), true)
	var here := from
	var last := from
	for p in points: # string-pull so birds don't walk in 45 degree steps
		var q := Vector3(p.x, 0, p.y)
		if last != from and not clear_line(here, q):
			out.append(last)
			here = last
		last = q
	out.append(to)
	return out


func door_point() -> Vector3:
	return coops[0].door_point()


func claim_roost(c: Chicken) -> Vector3:
	## Birds return to their own coop, or the nearest one with a free spot.
	if c.home < coops.size() and coops[c.home].claims.has(c.id):
		return coops[c.home].roosts[coops[c.home].claims[c.id]]
	if c.home >= coops.size() or not coops[c.home].has_space():
		var best: Coop
		for coop in coops:
			if coop.has_space() and (best == null or coop.position.distance_to(c.position) < best.position.distance_to(c.position)):
				best = coop
		c.home = best.index if best else 0
	var home := coops[c.home]
	var taken := home.claims.values()
	for i in home.roosts.size():
		if i not in taken:
			home.claims[c.id] = i
			return home.roosts[i]
	return home.roosts[0]


func release_roost(c: Chicken) -> void:
	if c.home < coops.size():
		coops[c.home].claims.erase(c.id)


func goat_bed(i: int) -> Vector3:
	return SHED + Vector3((i % 5 - 2) * 1.05, 0, -0.75 + (i / 5) * 1.35)


# --- building helpers --------------------------------------------------------

func _solid(center: Vector3, size: Vector2) -> void:
	_rects.append(Rect2(Vector2(center.x, center.z) - size * 0.5, size))


# --- terrain -----------------------------------------------------------------

func _on_path(x: float, z: float) -> float:
	var best := 99.0
	var p := Vector2(x, z)
	for s in PATHS:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, s[0], s[1])))
	for spot in [Vector2(-10, -2.5), Vector2(-17, -2.5), Vector2(-7, -12.5), Vector2(0.8, -21.4), Vector2(4.6, -21.4)]:
		best = minf(best, p.distance_to(spot) - 0.6)
	for i in range(1, SITES.size()): # worn ground on each building plot
		var c := Vector2(SITES[i].pos.x, SITES[i].pos.z)
		best = minf(best, p.distance_to(c + Vector2(0, 4.4)) - 1.6)
		for side in [-3.5, 3.5]:
			best = minf(best, p.distance_to(c + Vector2(side, 6.2)) - 0.5)
	return 1.0 - smoothstep(0.7, 1.9, best)


func _ground() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := TERRAIN
	for iz in n + 1:
		for ix in n + 1:
			var x := ix - n * 0.5
			var z := iz - n * 0.5
			st.set_color(Color(_on_path(x, z), 0, 0))
			st.set_uv(Vector2(x, z))
			st.add_vertex(Vector3(x, height(x, z), z))
	for iz in n:
		for ix in n:
			var a := iz * (n + 1) + ix
			for i in [a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1]:
				st.add_index(i)
	st.generate_normals()
	var tex := NoiseTexture2D.new()
	tex.seamless = true
	tex.width = 512
	tex.height = 512
	var fn := FastNoiseLite.new()
	fn.frequency = 0.015
	fn.fractal_octaves = 5
	tex.noise = fn
	tex.generate_mipmaps = true
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/ground.gdshader")
	mat.set_shader_parameter("noise", tex)
	MeshKit.add(self, st.commit(), mat)


func _multi(mesh: Mesh, mat: Material, places: Array, colors: Array = [], shadows := true, parent: Node3D = self) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colors.is_empty()
	mm.mesh = mesh
	mm.instance_count = places.size()
	for i in places.size():
		mm.set_instance_transform(i, places[i])
		if not colors.is_empty():
			mm.set_instance_color(i, colors[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	if not shadows:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)


func _grass(inner: float, outer: float, density: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 5:
		var a := i * 1.26
		var side := Vector3(cos(a), 0, sin(a)) * 0.012
		var root := Vector3(cos(a * 2.3), 0, sin(a * 2.3)) * 0.05
		var lean := Vector3(sin(a * 1.7), 0, cos(a * 1.7)) * 0.06
		for v in [[root - side, 0.0], [root + side, 0.0], [root + lean + Vector3.UP * (0.13 + 0.02 * i), 1.0]]:
			st.set_uv(Vector2(0, v[1]))
			st.set_normal(Vector3.UP)
			st.add_vertex(v[0])
	var tuft := st.commit()
	var places := []
	var colors := []
	var petals := []
	var petal_colors := []
	for i in int((outer * outer - inner * inner) * 4.0 * density):
		var x := randf_range(-outer, outer)
		var z := randf_range(-outer, outer)
		var p := Vector3(x, 0, z)
		while maxf(absf(p.x), absf(p.z)) < inner:
			p = Vector3(randf_range(-outer, outer), 0, randf_range(-outer, outer))
		x = p.x
		z = p.z
		if _on_path(x, z) > 0.35 or _on_plot(x, z) or (maxf(absf(x), absf(z)) < half - 1.0 and not is_open(p)):
			continue
		var lush := _noise.get_noise_2d(x * 4.0, z * 4.0)
		if lush < randf_range(-0.9, 0.0):
			continue
		p.y = height(x, z) - 0.01
		var s := randf_range(0.7, 1.25) * (1.0 + lush * 0.7)
		places.append(Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3(s, s, s)), p))
		colors.append(Color(0.16, 0.27, 0.055).lerp(Color(0.33, 0.37, 0.1), randf() * 0.7))
		if randf() < 0.018:
			petals.append(Transform3D(Basis().scaled(Vector3(1, 0.5, 1)), p + Vector3.UP * 0.17))
			petal_colors.append([Color("#fff4d8"), Color("#f7d154"), Color("#c9a0e8"), Color("#f09bb0")].pick_random())
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/grass.gdshader")
	_multi(tuft, mat, places, colors, false)
	var flower := StandardMaterial3D.new()
	flower.vertex_color_use_as_albedo = true
	flower.vertex_color_is_srgb = true
	_multi(MeshKit.ball(0.028, 7), flower, petals, petal_colors, false)


func _on_plot(x: float, z: float) -> bool:
	if absf(x - SHED.x) < 3.1 and absf(z - SHED.z) < 1.8:
		return true
	for s in SITES:
		if absf(x - s.pos.x) < 4.6 and absf(z - s.pos.z) < 2.7:
			return true
	return false


func _fence() -> void:
	if _fence_node:
		_fence_node.queue_free()
	_fence_node = Node3D.new()
	add_child(_fence_node)
	var posts := []
	var rails := []
	var edge := half + 0.3
	var steps := int(half * 0.81)
	for i in steps:
		var t0 := lerpf(-edge, edge, float(i) / steps)
		var t1 := lerpf(-edge, edge, float(i + 1) / steps)
		for side in 4:
			var turn := Basis(Vector3.UP, side * PI / 2)
			var a := turn * Vector3(t0, 0, edge)
			var b := turn * Vector3(t1, 0, edge)
			a.y = height(a.x, a.z)
			b.y = height(b.x, b.z)
			posts.append(Transform3D(Basis(), a + Vector3.UP * 0.55))
			if side == 0 and t0 < 14.0 and t1 > 14.0:
				continue # the farm gate
			for h in [0.35, 0.7, 1.05]:
				var dir := b - a
				rails.append(Transform3D(Basis.looking_at(dir, Vector3.UP).scaled_local(Vector3(1, 1, dir.length())), (a + b) * 0.5 + Vector3.UP * h))
	var post := BoxMesh.new()
	post.size = Vector3(0.14, 1.3, 0.14)
	var rail := BoxMesh.new()
	rail.size = Vector3(0.04, 0.12, 1.0)
	_multi(post, MeshKit.wood("#e9e3d6"), posts, [], true, _fence_node)
	_multi(rail, MeshKit.wood("#efe9dc", true), rails, [], true, _fence_node)
	var gate := MeshKit.box(_fence_node, Vector3(2.5, 0.9, 0.06), Vector3(14.0, height(14, edge) + 0.6, edge), MeshKit.wood("#b98a55", true, 0.18))
	gate.name = "Gate"


func _plantable(x: float, z: float, gap: float) -> bool:
	if _on_path(x, z) > 0.02 or Vector2(x - POND.x, z - POND.z).length() < 6.0 + gap:
		return false
	for s in SITES:
		if absf(x - s.pos.x) < 5.5 + gap and z > s.pos.z - 4.0 - gap and z < s.pos.z + 8.0 + gap:
			return false
	for keep in [Vector3(20, -19, 7.5), Vector3(15, 14, 5), Vector3(12.5, -13.5, 3), Vector3(-7, -13, 2.5), Vector3(-13.5, -2.5, 6), Vector3(20, -14, 3.5), Vector3(3, -24, 5.5)]:
		if Vector2(x - keep.x, z - keep.y).length() < keep.z + gap:
			return false
	return true


func _plant_flora() -> void:
	var f := Flora.new()
	add_child(f)
	var rng_spot := func(reach: float) -> Vector2: return Vector2(randf_range(-reach, reach), randf_range(-reach, reach))
	# Named specimens around the home yard
	for t in [["oak", -34, -33, 1.2], ["maple", -20, -34, 1.1], ["birch", -36, -8, 1.0], ["birch", -34.5, -5.5, 0.85], ["spruce", 0, -34, 1.1], ["cherry", 36, 14, 1.1],
			["pine", 34, -32, 1.2], ["oak", 32, 30, 1.15], ["maple", -6, 31, 1.0], ["willow", -35.5, 24, 1.1], ["willow", -19, 25, 0.95], ["willow", -31, 11.5, 0.85], ["apple", 3, 20, 1.0], ["apple", -2, 24, 0.95], ["apple", 5, 26, 1.0],
			["cherry", 27, 20, 0.95], ["birch", -26, 6, 1.0], ["poplar", 34, -10, 1.0], ["poplar", 36, -6, 1.05], ["maple", 6, -16, 0.95], ["oak", -36, 36, 1.0]]:
		f.plant(t[0], t[1], t[2], t[3])
	for b in [["hydrangea", 16.2, -15.9], ["hydrangea", 17.2, -15.6], ["lavender", 22.9, -15.5], ["lavender", 23.6, -15.7], ["lavender", 24.3, -15.5], ["boxwood", 24.9, -16.0], ["lilac", 15.0, -17.5],
			["sunflower", -18.6, -9.2], ["sunflower", -19.2, -10.2], ["sunflower", -18.9, -11.4], ["sunflower", 18.2, 14.6], ["tulip", 18.0, 13.2], ["tulip", 18.6, 13.6], ["daisy", 17.7, 15.6]]:
		f.plant(b[0], b[1], b[2])
	for i in 22: # reeds around the pond
		var a := randf() * TAU
		if sin(a) > -0.75: # leave the north bank open
			f.plant("cattail", POND.x + cos(a) * 5.0, POND.z + sin(a) * 5.0, randf_range(0.8, 1.15))
	# Woods beyond the first fence, thinning into groves and meadow
	for i in 900:
		var p: Vector2 = rng_spot.call(128.0)
		var edge := maxf(absf(p.x), absf(p.y))
		if edge < 47.0 or p.length() > 128.0 or not _plantable(p.x, p.y, 1.5):
			continue
		var grove := _noise.get_noise_2d(p.x * 1.6 + 300.0, p.y * 1.6)
		if edge < 80.0 and grove < 0.02:
			continue
		var conifer := _noise.get_noise_2d(p.x * 0.9, p.y * 0.9 - 200.0) > 0.05
		var kind: String = ["pine", "spruce", "spruce", "birch"].pick_random() if conifer else ["oak", "oak", "maple", "birch", "poplar", "cherry", "apple"].pick_random()
		f.plant(kind, p.x, p.y, randf_range(0.85, 1.45))
	for i in 330:
		var p: Vector2 = rng_spot.call(80.0)
		if _plantable(p.x, p.y, 0.6) and (maxf(absf(p.x), absf(p.y)) > 34.0 or i % 5 == 0):
			f.plant(Flora.BUSHES.pick_random(), p.x, p.y, randf_range(0.8, 1.25))
	for i in 1500: # plants grow in drifts of the same kind
		var p: Vector2 = rng_spot.call(80.0)
		if not _plantable(p.x, p.y, 0.0):
			continue
		var kind: String = Flora.PLANTS[int(absf(_noise.get_noise_2d(p.x * 2.2 - 500.0, p.y * 2.2)) * 40.0) % Flora.PLANTS.size()]
		if kind == "sunflower" and i % 3 != 0:
			kind = "tall_grass"
		f.plant(kind, p.x, p.y, randf_range(0.8, 1.2))
	f.flush()
	_circles.append_array(f.solids)


func _pond() -> void:
	var disc := MeshKit.rod(5.0, 5.0, 0.02, 40)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/water.gdshader")
	MeshKit.add(self, disc, mat, POND + Vector3(0, -0.22, 0))
	_circles.append(Vector3(POND.x, POND.z, 4.6))
	for i in 26:
		var a := TAU * i / 26.0 + randf() * 0.1
		var r := randf_range(4.9, 5.4)
		var p := POND + Vector3(cos(a) * r, 0, sin(a) * r)
		p.y = height(p.x, p.z)
		MeshKit.add(self, MeshKit.ball(0.28, 9), MeshKit.paint("#8b8a83", 0.9), p, Vector3(0, a, 0), Vector3(randf_range(0.7, 1.4), 0.6, 1))


# --- buildings ---------------------------------------------------------------

func sync() -> void:
	## Rebuilds fence, coops and pathfinding to match the farm's state.
	for c in coops:
		c.queue_free()
	coops.clear()
	half = Game.LAND[Game.land].half
	_all_rects = _rects.duplicate()
	_all_circles = _circles.filter(func(c): return maxf(absf(c.x), absf(c.y)) < half + 1.5)
	for i in Game.coops.size():
		var coop := Coop.new()
		add_child(coop)
		coop.build(i, int(Game.coops[i].site), int(Game.coops[i].level), _window_mat)
		coops.append(coop)
		_all_rects.append_array(coop.walls)
		for p in [coop.feeder_pos, coop.water_pos]:
			_all_circles.append(Vector3(p.x, p.z, 0.25))
	_fence()
	_build_grid()
	if _grown < half + 9.0:
		_grass(_grown, half + 9.0, 11.0 if _grown < 1.0 else 5.0)
		_grown = half + 9.0
	_refresh_spots()
	refresh_eggs()


func _build_grid() -> void:
	var n := int(half * 2 / CELL)
	_grid.region = Rect2i(0, 0, n, n)
	_grid.cell_size = Vector2(CELL, CELL)
	_grid.offset = Vector2(-half + CELL * 0.5, -half + CELL * 0.5)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	_grid.fill_solid_region(_grid.region, true)
	_grid.fill_solid_region(Rect2i(1, 1, n - 2, n - 2), false)
	for r in _all_rects:
		_stamp(r.grow(0.2), func(_p): return true)
	for c in _all_circles:
		var reach := c.z + 0.2
		var middle := Vector2(c.x, c.y)
		_stamp(Rect2(middle - Vector2(reach, reach), Vector2(reach, reach) * 2.0), func(p): return p.distance_to(middle) < reach)


func _stamp(area: Rect2, covers: Callable) -> void:
	var a := _cell(Vector3(area.position.x, 0, area.position.y))
	var b := _cell(Vector3(area.end.x, 0, area.end.y))
	for ix in range(a.x, b.x + 1):
		for iz in range(a.y, b.y + 1):
			var p := Vector2(ix + 0.5, iz + 0.5) * CELL - Vector2(half, half)
			var cell := Vector2i(ix, iz)
			if _grid.is_in_boundsv(cell) and area.has_point(p) and covers.call(p):
				_grid.set_point_solid(cell)


func _house() -> void:
	var house := Node3D.new()
	house.position = Vector3(20, 0, -20)
	add_child(house)
	_window_mat.albedo_color = Color("#9fc3d4")
	_window_mat.roughness = 0.1
	_window_mat.emission_enabled = true
	_window_mat.emission = Color("#ffb860")
	var siding := MeshKit.wood("#e8dfc8", true, 0.2)
	var trim := MeshKit.wood("#fbf7ee", true)
	MeshKit.box(house, Vector3(9, 3.2, 6.5), Vector3(0, 1.6, 0), siding)
	MeshKit.gable(house, 9, 6.5, 2.4, 3.2, siding, MeshKit.wood("#5c3f36", false, 0.4))
	MeshKit.box(house, Vector3(1.1, 2.2, 0.12), Vector3(0, 1.15, 3.28), MeshKit.wood("#3f6b62", false, 0.18))
	MeshKit.add(house, MeshKit.ball(0.05), MeshKit.paint("#d9b34a", 0.3), Vector3(0.4, 1.1, 3.38))
	for x in [-2.9, 2.9]:
		MeshKit.box(house, Vector3(1.4, 1.2, 0.1), Vector3(x, 1.75, 3.27), trim)
		MeshKit.box(house, Vector3(1.2, 1.0, 0.12), Vector3(x, 1.75, 3.28), _window_mat)
		MeshKit.box(house, Vector3(0.06, 1.0, 0.14), Vector3(x, 1.75, 3.29), trim)
		MeshKit.box(house, Vector3(1.2, 0.06, 0.14), Vector3(x, 1.75, 3.29), trim)
	MeshKit.box(house, Vector3(0.8, 2.0, 0.8), Vector3(-2.6, 5.2, -1), MeshKit.wood("#8d4a3a", true, 0.12))
	MeshKit.box(house, Vector3(5, 0.12, 1.9), Vector3(0, 0.02, 4.2), MeshKit.wood("#a98a62", false, 0.2))
	MeshKit.box(house, Vector3(5.4, 0.1, 2.2), Vector3(0, 2.75, 4.2), MeshKit.wood("#5c3f36", false, 0.4), Vector3(0.12, 0, 0))
	for x in [-2.4, 2.4]:
		MeshKit.box(house, Vector3(0.14, 2.6, 0.14), Vector3(x, 1.3, 5.05), trim)
	_solid(house.position, Vector2(9, 6.5))
	_lamps.append(MeshKit.lamp(house, Vector3(0, 2.3, 4.6), 9.0))


func _stand() -> void:
	var s := Node3D.new()
	s.position = stand_pos
	add_child(s)
	var wood := MeshKit.wood("#b98a55", true, 0.16)
	MeshKit.box(s, Vector3(3.4, 0.95, 0.8), Vector3(0, 0.47, 0), wood)
	MeshKit.box(s, Vector3(3.7, 0.08, 1.05), Vector3(0, 0.98, 0), MeshKit.wood("#d9b27c", false, 0.2))
	for x in [-1.7, 1.7]:
		for z in [-0.45, 1.1]:
			MeshKit.box(s, Vector3(0.1, 2.7, 0.1), Vector3(x, 1.35, z), wood)
	for i in 9:
		MeshKit.box(s, Vector3(0.44, 0.05, 2.3), Vector3((i - 4) * 0.44, 2.72, 0.2), MeshKit.paint("#d8483a" if i % 2 == 0 else "#f6eedd", 0.9), Vector3(-0.2, 0, 0))
	var board := Label3D.new()
	board.text = "FARM MARKET"
	board.font_size = 110
	board.pixel_size = 0.0035
	board.outline_size = 22
	board.modulate = Color("#fff3d6")
	board.outline_modulate = Color("#5a3420")
	board.position = Vector3(0, 0.55, -0.43)
	board.rotation.y = PI
	s.add_child(board)
	for i in 5:
		MeshKit.box(s, Vector3(0.42, 0.16, 0.3), Vector3(-1.35 + i * 0.68, 1.1, -0.1), MeshKit.paint("#c9a066", 0.9))
		for k in 5:
			MeshKit.add(s, MeshKit.ball(0.05), MeshKit.paint(Breeds.EGG_NAMES.keys()[i], 0.5), Vector3(-1.48 + i * 0.68 + k * 0.065, 1.2, -0.1 + 0.07 * (k % 2)), Vector3.ZERO, Vector3(0.85, 1.1, 0.85))
	_solid(stand_pos, Vector2(3.6, 1.0))
	_lamps.append(MeshKit.lamp(s, Vector3(0, 2.3, 0), 6.0))


func _fixtures() -> void:
	var steel := MeshKit.paint("#a9b0b5", 0.35)
	var red := MeshKit.paint("#c0392b", 0.4)
	# Hand pump
	var p := Node3D.new()
	p.position = pump_pos
	add_child(p)
	MeshKit.add(p, MeshKit.rod(0.4, 0.4, 0.12, 20), MeshKit.paint("#8b8a83", 0.9), Vector3(0, 0.05, 0))
	MeshKit.add(p, MeshKit.rod(0.09, 0.08, 1.0), red, Vector3(0, 0.6, 0))
	MeshKit.add(p, MeshKit.rod(0.13, 0.1, 0.18), red, Vector3(0, 1.12, 0))
	MeshKit.add(p, MeshKit.rod(0.04, 0.04, 0.34), red, Vector3(0, 0.92, 0.2), Vector3(1.35, 0, 0))
	MeshKit.add(p, MeshKit.rod(0.025, 0.025, 0.75), red, Vector3(0, 1.12, -0.3), Vector3(1.1, 0, 0))
	MeshKit.add(p, MeshKit.rod(0.18, 0.22, 0.3, 16), steel, Vector3(0, 0.2, 0.42))
	_circles.append(Vector3(pump_pos.x, pump_pos.z, 0.35))
	# Incubator bench
	var b := Node3D.new()
	b.position = incubator_pos
	add_child(b)
	var wood := MeshKit.wood("#a98a62", true, 0.2)
	MeshKit.box(b, Vector3(1.9, 0.08, 0.9), Vector3(0, 0.85, 0), wood)
	for x in [-0.85, 0.85]:
		for z in [-0.35, 0.35]:
			MeshKit.box(b, Vector3(0.09, 0.85, 0.09), Vector3(x, 0.42, z), wood)
		MeshKit.box(b, Vector3(0.1, 2.5, 0.1), Vector3(x, 1.25, -0.5), wood)
		MeshKit.box(b, Vector3(0.1, 2.3, 0.1), Vector3(x, 1.15, 0.7), wood)
	MeshKit.box(b, Vector3(2.3, 0.08, 1.7), Vector3(0, 2.45, 0.1), MeshKit.wood("#4a4d52", false, 0.4), Vector3(0.14, 0, 0))
	MeshKit.box(b, Vector3(1.3, 0.16, 0.65), Vector3(0, 0.97, 0), MeshKit.paint("#f0e6cf", 0.6))
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.8, 0.93, 1.0, 0.22)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	MeshKit.box(b, Vector3(1.3, 0.26, 0.65), Vector3(0, 1.18, 0), glass)
	_incubator_eggs = Node3D.new()
	_incubator_eggs.position = Vector3(0, 1.08, 0)
	b.add_child(_incubator_eggs)
	var heat := MeshKit.lamp(b, Vector3(0, 1.6, 0), 2.5)
	heat.light_energy = 0.8
	_solid(incubator_pos, Vector2(1.9, 0.9))


func _goat_shed() -> void:
	## Open-fronted shelter, with a hay rack and a water trough outside.
	var s := Node3D.new()
	s.position = SHED
	add_child(s)
	var w := SHED_SIZE.x
	var d := SHED_SIZE.y
	var planks := MeshKit.wood("#8a6f4d")
	var beam := MeshKit.wood("#6d5438")
	var straw := MeshKit.paint("#cfa95a", 1.0)
	MeshKit.box(s, Vector3(w, 0.05, d), Vector3.ZERO, straw)
	MeshKit.box(s, Vector3(w, 1.9, 0.1), Vector3(0, 0.95, -d * 0.5 + 0.05), planks)
	for side in [-1.0, 1.0]:
		MeshKit.box(s, Vector3(0.1, 1.9, d), Vector3(side * (w * 0.5 - 0.05), 0.95, 0), planks)
		_solid(SHED + Vector3(side * (w * 0.5 - 0.05), 0, 0), Vector2(0.1, d))
		MeshKit.box(s, Vector3(0.14, 2.4, 0.14), Vector3(side * (w * 0.5 - 0.07), 1.2, d * 0.5 - 0.07), beam)
	_solid(SHED + Vector3(0, 0, -d * 0.5 + 0.05), Vector2(w, 0.1))
	var tilt := atan2(0.5, d)
	MeshKit.box(s, Vector3(w + 0.6, 0.08, (d + 0.8) / cos(tilt)), Vector3(0, 2.2, 0), MeshKit.wood("#4a4d52", false, 0.4), Vector3(-tilt, 0, 0))
	MeshKit.box(s, Vector3(w, 0.16, 0.1), Vector3(0, 2.32, d * 0.5 - 0.07), beam)
	var board := Label3D.new()
	board.text = "GOATS"
	board.font_size = 56
	board.pixel_size = 0.004
	board.modulate = Color("#f5ecd8")
	board.outline_modulate = Color("#3d2c1e")
	board.position = Vector3(0, 2.2, d * 0.5 + 0.06)
	s.add_child(board)
	_lamps.append(MeshKit.lamp(s, Vector3(0, 1.8, 0.6), 6.0))
	var rack := Node3D.new()
	rack.position = HAY_RACK
	add_child(rack)
	for x in [-0.8, 0.8]:
		MeshKit.box(rack, Vector3(0.1, 0.95, 0.1), Vector3(x, 0.47, 0), beam)
	MeshKit.box(rack, Vector3(1.7, 0.06, 0.3), Vector3(0, 0.38, 0), beam)
	for side in [-1.0, 1.0]:
		MeshKit.box(rack, Vector3(1.7, 0.07, 0.05), Vector3(0, 0.88, side * 0.27), beam)
		for i in 8:
			MeshKit.box(rack, Vector3(0.03, 0.54, 0.03), Vector3(-0.7 + i * 0.2, 0.63, side * 0.2), beam, Vector3(side * 0.26, 0, 0))
	_hay = MeshKit.add(rack, MeshKit.ball(0.5, 14), MeshKit.paint("#b9a04e", 1.0), Vector3(0, 0.65, 0))
	_solid(HAY_RACK, Vector2(1.7, 0.6))
	var steel := MeshKit.paint("#a9b0b5", 0.35)
	var trough := Node3D.new()
	trough.position = TROUGH
	add_child(trough)
	MeshKit.box(trough, Vector3(1.5, 0.05, 0.55), Vector3(0, 0.1, 0), steel)
	for side in [-1.0, 1.0]:
		MeshKit.box(trough, Vector3(1.5, 0.36, 0.04), Vector3(0, 0.26, side * 0.27), steel)
		MeshKit.box(trough, Vector3(0.04, 0.36, 0.55), Vector3(side * 0.75, 0.26, 0), steel)
	_trough_water = MeshKit.box(trough, Vector3(1.45, 0.02, 0.5), Vector3(0, 0.36, 0), MeshKit.paint("#3f8fb8", 0.05))
	_solid(TROUGH, Vector2(1.5, 0.6))


func _refresh_spots() -> void:
	spots = [
		{"id": "pump", "pos": pump_pos + Vector3.UP * 0.7, "r": 0.6},
		{"id": "incubator", "pos": incubator_pos + Vector3.UP * 1.0, "r": 0.8},
		{"id": "market", "pos": stand_pos + Vector3.UP * 1.0, "r": 1.6},
		{"id": "house", "pos": house_door + Vector3.UP * 1.2, "r": 0.9},
		{"id": "hay", "pos": HAY_RACK + Vector3.UP * 0.6, "r": 0.6},
		{"id": "water", "pos": TROUGH + Vector3.UP * 0.3, "r": 0.55},
	]
	for c in coops:
		spots.append({"id": "feeder", "pos": c.feeder_pos + Vector3.UP * 0.4, "r": 0.55})
		spots.append({"id": "water", "pos": c.water_pos + Vector3.UP * 0.4, "r": 0.55})
	for i in Game.nests.size():
		spots.append({"id": "nest", "index": i, "pos": nest_pos(i) + Vector3.UP * 0.15, "r": 0.33})
	if _signs:
		_signs.queue_free()
	_signs = Node3D.new()
	add_child(_signs)
	for site in Game.open_sites():
		var p: Vector3 = SITES[site].pos + Vector3(0, 0, 3.2)
		p.y = height(p.x, p.z)
		MeshKit.box(_signs, Vector3(0.1, 1.5, 0.1), p + Vector3(0, 0.7, 0), MeshKit.wood("#8a6a48"))
		MeshKit.box(_signs, Vector3(1.5, 0.75, 0.08), p + Vector3(0, 1.25, 0.06), MeshKit.wood("#e8d9b8", true))
		var text := Label3D.new()
		text.text = "COOP SITE\n$%d" % SITES[site].cost
		text.font_size = 64
		text.pixel_size = 0.004
		text.modulate = Color("#5a3420")
		text.outline_size = 0
		text.position = p + Vector3(0, 1.25, 0.12)
		_signs.add_child(text)
		for k in 4: # corner stakes mark out the building
			var at: Vector3 = SITES[site].pos + Vector3(2.5 if k % 2 else -2.5, 0.25, 2.5 if k > 1 else -2.5)
			MeshKit.box(_signs, Vector3(0.07, 0.55, 0.07), at, MeshKit.paint("#e2703a", 0.8))
		spots.append({"id": "site", "site": site, "pos": p + Vector3.UP * 1.2, "r": 0.8})


func refresh_eggs() -> void:
	for parent in [_egg_nodes, _incubator_eggs]:
		for n in parent.get_children():
			n.queue_free()
	for i in Game.nests.size():
		var list: Array = Game.nests[i].eggs
		for k in mini(list.size(), 7):
			var a := TAU * k / 6.0
			var off := Vector3(cos(a), 0, sin(a)) * (0.075 if k < 6 else 0.0)
			_egg(_egg_nodes, list[k], nest_pos(i) + off + Vector3.UP * 0.035)
	for i in Game.incubator.size():
		_egg(_incubator_eggs, Game.incubator[i], Vector3((i % 8 - 3.5) * 0.14, 0, (i / 8 - 1) * 0.17))


func _egg(parent: Node3D, egg: Dictionary, pos: Vector3) -> void:
	MeshKit.add(parent, MeshKit.ball(0.04, 14), MeshKit.paint(egg.shell, 0.45), pos, Vector3(PI / 2, randf() * TAU, 0), Vector3(0.86, 1.15, 0.86))


func update(delta: float, dark: float) -> void:
	_window_mat.emission_energy_multiplier = dark * 1.6
	for l in _lamps:
		l.light_energy = 2.2 * dark
	_hay.visible = Game.hay > 1.0
	_hay.scale = Vector3(1.4, 0.2 + 0.4 * Game.hay / Game.HAY_MAX, 0.42)
	_trough_water.visible = Game.water > 2.0
	for c in coops:
		c.update(delta, dark)
