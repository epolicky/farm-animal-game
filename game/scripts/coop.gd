class_name Coop
extends Node3D
## One chicken coop: building, roost bars, nest boxes, feeder and waterer.

const DEPTH := 5.0
const TALL := 2.6

var index := 0
var level := 0
var width := 5.0
var nest_spots: Array[Vector3] = []
var roosts: Array[Vector3] = []
var walls: Array[Rect2] = []
var claims := {}
var feeder_pos := Vector3.ZERO
var water_pos := Vector3.ZERO

var _door: Node3D
var _open := 1.0
var _feed: MeshInstance3D
var _water: MeshInstance3D
var _lamps: Array[OmniLight3D] = []


func contains(p: Vector3) -> bool:
	return absf(p.x - position.x) < width * 0.5 and absf(p.z - position.z) < DEPTH * 0.5


func door_point() -> Vector3:
	return position + Vector3(0, 0, DEPTH * 0.5 + 1.6)


func _around_station() -> Vector3:
	return feeder_pos + Vector3(0, 0, 0.68)


func has_space() -> bool:
	return claims.size() < Game.COOPS[level].cap


func build(coop_index: int, site: int, coop_level: int, window_mat: Material) -> void:
	index = coop_index
	level = coop_level
	width = Game.COOPS[level].width
	position = World.SITES[site].pos
	var w := width
	var d := DEPTH
	var red := MeshKit.wood(World.SITES[site].color)
	var white := MeshKit.wood("#efe8da", true)
	var straw := MeshKit.paint("#cfa95a", 1.0)
	MeshKit.box(self, Vector3(w, 0.16, d), Vector3.ZERO, straw)
	MeshKit.box(self, Vector3(w, TALL, 0.12), Vector3(0, TALL * 0.5, -d * 0.5 + 0.06), red)
	for side in [-1.0, 1.0]:
		MeshKit.box(self, Vector3(0.12, TALL, d), Vector3(side * (w * 0.5 - 0.06), TALL * 0.5, 0), red)
		var part := (w - 1.6) * 0.5
		MeshKit.box(self, Vector3(part, TALL, 0.12), Vector3(side * (0.8 + part * 0.5), TALL * 0.5, d * 0.5 - 0.06), red)
		MeshKit.box(self, Vector3(0.12, 2.1, 0.18), Vector3(side * 0.8, 1.05, d * 0.5 - 0.06), white)
		var pane := MeshKit.box(self, Vector3(0.75, 0.75, 0.2), Vector3(side * (0.8 + part * 0.5), 1.5, d * 0.5 - 0.06), window_mat)
		MeshKit.box(pane, Vector3(0.9, 0.08, 0.24), Vector3(0, 0.41, 0), white)
		MeshKit.box(pane, Vector3(0.9, 0.08, 0.24), Vector3(0, -0.41, 0), white)
		MeshKit.box(pane, Vector3(0.06, 0.8, 0.24), Vector3.ZERO, white)
		for s2 in [-1.0, 1.0]:
			MeshKit.box(pane, Vector3(0.08, 0.8, 0.24), Vector3(s2 * 0.41, 0, 0), white)
		for z in [-1.0, 1.0]:
			MeshKit.box(self, Vector3(0.16, TALL, 0.16), Vector3(side * (w * 0.5 - 0.06), TALL * 0.5, z * (d * 0.5 - 0.06)), white)
	MeshKit.box(self, Vector3(1.6, TALL - 2.1, 0.12), Vector3(0, 2.1 + (TALL - 2.1) * 0.5, d * 0.5 - 0.06), red)
	MeshKit.box(self, Vector3(1.84, 0.14, 0.2), Vector3(0, 2.16, d * 0.5 - 0.06), white)
	MeshKit.gable(self, w, d, 1.5, TALL, red, MeshKit.wood("#4a4d52", false, 0.4))
	var board := Label3D.new()
	board.text = "THE COOP" if index == 0 else "COOP %d" % (index + 1)
	board.font_size = 96
	board.pixel_size = 0.004
	board.modulate = Color("#f5ecd8")
	board.position = Vector3(0, 2.95, d * 0.5 + 0.03)
	add_child(board)
	_door = MeshKit.box(self, Vector3(1.6, 2.1, 0.07), Vector3(-1.62, 1.05, d * 0.5 + 0.06), MeshKit.wood("#c9b28c", true, 0.3))

	var c := Vector2(position.x, position.z)
	var part_w := (w - 1.6) * 0.5
	walls = [
		Rect2(c + Vector2(-w * 0.5, -d * 0.5), Vector2(w, 0.12)),
		Rect2(c + Vector2(-w * 0.5, -d * 0.5), Vector2(0.12, d)),
		Rect2(c + Vector2(w * 0.5 - 0.12, -d * 0.5), Vector2(0.12, d)),
		Rect2(c + Vector2(-w * 0.5, d * 0.5 - 0.12), Vector2(part_w, 0.12)),
		Rect2(c + Vector2(0.8, d * 0.5 - 0.12), Vector2(part_w, 0.12)),
	]
	_build_roosts()
	_build_nests(straw)
	for lamp_pos in [Vector3(0, 2.35, 0.4), Vector3(0, 2.6, d * 0.5 + 1.1)]:
		_lamps.append(MeshKit.lamp(self, lamp_pos, 6.5))
	_build_stations()


func _build_roosts() -> void:
	# Bars across the back, stepped like stairs.
	var mat := MeshKit.wood("#a47c4f", true, 0.1)
	var per_bar := ceili(Game.COOPS[level].cap / 3.0)
	var span := width - 1.3
	for t in 3:
		var y := 1.5 - t * 0.42
		var z := -DEPTH * 0.5 + 0.5 + t * 0.55
		MeshKit.box(self, Vector3(span, 0.07, 0.09), Vector3(-0.45, y, z), mat)
		for i in per_bar:
			roosts.append(position + Vector3(-0.45 - span * 0.5 + span * (i + 0.5) / per_bar, y + 0.035, z))
	for side in [-1.0, 1.0]:
		MeshKit.box(self, Vector3(0.07, 0.07, 2.0), Vector3(-0.45 + side * span * 0.5, 1.02, -DEPTH * 0.5 + 1.05), mat, Vector3(0.65, 0, 0))
	roosts.reverse() # fill the low bar first


func _build_nests(straw: Material) -> void:
	var mat := MeshKit.wood("#d8c39a", true, 0.18)
	for i in Game.COOPS[level].nests:
		var row: int = i % 2
		var p := Vector3(width * 0.5 - 0.42, 0.3 + row * 0.75, DEPTH * 0.5 - 0.75 - (i / 2) * 0.72)
		MeshKit.box(self, Vector3(0.6, 0.05, 0.72), p, mat)
		MeshKit.box(self, Vector3(0.06, 0.14, 0.72), p + Vector3(-0.28, 0.08, 0), mat)
		MeshKit.box(self, Vector3(0.6, 0.72, 0.04), p + Vector3(0, 0.36, 0.36), mat)
		MeshKit.box(self, Vector3(0.6, 0.72, 0.04), p + Vector3(0, 0.36, -0.36), mat)
		if row == 0:
			MeshKit.box(self, Vector3(0.5, 0.2, 0.7), p - Vector3(-0.04, 0.12, 0), mat)
		else:
			MeshKit.box(self, Vector3(0.68, 0.05, 0.78), p + Vector3(0, 0.73, 0), mat, Vector3(0, 0, 0.12))
		MeshKit.add(self, MeshKit.ball(0.3, 12), straw, p + Vector3(0, 0.03, 0), Vector3.ZERO, Vector3(0.9, 0.2, 1.05))
		nest_spots.append(position + p + Vector3(0, 0.08, 0))


func _build_stations() -> void:
	var steel := MeshKit.paint("#a9b0b5", 0.35)
	var red := MeshKit.paint("#c0392b", 0.4)
	feeder_pos = position + (Vector3(4, 0, 9.5) if index == 0 else Vector3(3.5, 0, 6.2))
	water_pos = position + (Vector3(-3, 0, 9.5) if index == 0 else Vector3(-3.5, 0, 6.2))
	var f := Node3D.new()
	add_child(f)
	f.global_position = feeder_pos + Vector3(0, Game.world.height(feeder_pos.x, feeder_pos.z), 0)
	MeshKit.add(f, MeshKit.rod(0.42, 0.42, 0.08, 24), red, Vector3(0, 0.08, 0))
	_feed = MeshKit.add(f, MeshKit.rod(0.38, 0.38, 0.05, 24), MeshKit.paint("#cf9f4d", 1.0), Vector3(0, 0.12, 0))
	MeshKit.add(f, MeshKit.rod(0.2, 0.23, 0.6, 24), steel, Vector3(0, 0.46, 0))
	MeshKit.add(f, MeshKit.rod(0.27, 0.02, 0.14, 24), red, Vector3(0, 0.83, 0))
	var wa := Node3D.new()
	add_child(wa)
	wa.global_position = water_pos + Vector3(0, Game.world.height(water_pos.x, water_pos.z), 0)
	MeshKit.add(wa, MeshKit.rod(0.42, 0.44, 0.1, 24), steel, Vector3(0, 0.08, 0))
	_water = MeshKit.add(wa, MeshKit.rod(0.4, 0.4, 0.04, 24), MeshKit.paint("#3f8fb8", 0.05), Vector3(0, 0.12, 0))
	MeshKit.add(wa, MeshKit.rod(0.27, 0.27, 0.48, 24), MeshKit.paint("#7fb7d1", 0.15), Vector3(0, 0.38, 0))
	MeshKit.add(wa, MeshKit.rod(0.28, 0.1, 0.12, 24), steel, Vector3(0, 0.68, 0))


func update(delta: float, dark: float) -> void:
	var shut := Game.hour >= 21.0 or Game.hour < 5.5
	if shut:
		var visitors: Array = [Game.player]
		visitors.append_array(Game.predators)
		visitors.append_array(Game.chickens.filter(func(c): return c.on_guard))
		for v in visitors:
			if v.position.distance_to(door_point()) < 4.0 or contains(v.position):
				shut = false
				break
	_open = move_toward(_open, 0.0 if shut else 1.0, delta * 0.8)
	_door.position.x = -1.62 * _open
	_feed.visible = Game.feeder > 2.0
	_water.visible = Game.water > 2.0
	for l in _lamps:
		l.light_energy = 0.75 + 0.9 * dark
