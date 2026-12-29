class_name Bug
extends Node3D

var kind := "ant"
var info: Dictionary
var altitude := 0.0
var pinned := 0.0 # seconds a rooster holds it down for his hens
var _dir := Vector3.FORWARD
var _timer := 0.0
var _hop := 0.0
var _time := randf() * 10.0
var _wings: Array[Node3D] = []
var _segments: Array[Node3D] = []
var _glow: StandardMaterial3D


func setup(id: String, where: Vector3) -> void:
	kind = id
	info = BugTypes.LIST[id]
	position = where
	_dir = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	var s: float = info.span
	var mat := MeshKit.paint(info.color, 0.35)
	var dark := MeshKit.paint("#1a1512", 0.5)
	var body := Node3D.new()
	add_child(body)
	match id:
		"earthworm", "caterpillar":
			for i in 6:
				_segments.append(MeshKit.add(body, MeshKit.ball(0.5, 8), mat, Vector3(0, s * 0.22, (i - 2.5) * s * 0.36), Vector3.ZERO, Vector3.ONE * s * 0.5))
			return
		"snail":
			MeshKit.add(body, MeshKit.ball(0.5, 10), mat, Vector3(0, s * 0.55, s * 0.1), Vector3.ZERO, Vector3(0.6, 1, 1) * s)
			MeshKit.add(body, MeshKit.ball(0.5, 8), MeshKit.paint("#cdbd96", 0.3), Vector3(0, s * 0.15, -s * 0.2), Vector3.ZERO, Vector3(0.4, 0.3, 1.6) * s)
			return
		"butterfly", "moth", "dragonfly", "housefly", "firefly":
			MeshKit.add(body, MeshKit.ball(0.5, 8), dark if id == "butterfly" else mat, Vector3.ZERO, Vector3.ZERO, Vector3(0.25, 0.25, 1.9 if id == "dragonfly" else 1.0) * s)
			var tint := Color(str(info.color)) if id in ["butterfly", "moth"] else Color(0.85, 0.92, 1.0, 0.55)
			var wing_mat := StandardMaterial3D.new()
			wing_mat.albedo_color = tint
			wing_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			if tint.a < 1.0:
				wing_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			for side in [-1.0, 1.0]:
				var wing := Node3D.new()
				body.add_child(wing)
				MeshKit.add(wing, MeshKit.ball(0.5, 8), wing_mat, Vector3(side * s * 0.6, 0, -s * 0.1), Vector3.ZERO, Vector3(1.1, 0.03, 0.55 if id == "dragonfly" else 1.1) * s)
				_wings.append(wing)
			if id == "firefly":
				_glow = StandardMaterial3D.new()
				_glow.emission_enabled = true
				_glow.emission = Color("#d8ff5a")
				_glow.albedo_color = Color("#d8ff5a")
				MeshKit.add(body, MeshKit.ball(0.5, 8), _glow, Vector3(0, 0, s * 0.4), Vector3.ZERO, Vector3.ONE * s * 0.6)
			altitude = randf_range(0.5, 1.4)
			return
	var long := 1.7 if id in ["grasshopper", "cricket"] else 1.0
	MeshKit.add(body, MeshKit.ball(0.5, 10), mat, Vector3(0, s * 0.35, 0), Vector3.ZERO, Vector3(0.6 if long > 1.0 else 0.8, 0.55, long) * s)
	MeshKit.add(body, MeshKit.ball(0.5, 8), dark if long == 1.0 else mat, Vector3(0, s * 0.32, -s * 0.55 * long), Vector3.ZERO, Vector3.ONE * s * 0.4)
	if id == "ladybug":
		for p in [Vector3(-0.2, 0.55, 0.1), Vector3(0.2, 0.55, 0.1), Vector3(-0.17, 0.55, -0.2), Vector3(0.17, 0.55, -0.2)]:
			MeshKit.add(body, MeshKit.ball(0.5, 6), dark, p * s, Vector3.ZERO, Vector3.ONE * s * 0.2)
	var spread := 1.7 if id == "spider" else 0.9
	for i in 3 if id != "spider" else 4:
		for side in [-1.0, 1.0]:
			MeshKit.add(body, MeshKit.rod(0.5, 0.5, 1.0, 4), dark, Vector3(side * s * 0.4 * spread, s * 0.2, (i - 1) * s * 0.3), Vector3(0, 0, side * 1.0), Vector3(0.06 * s, 0.75 * s * spread, 0.06 * s))
	if long > 1.0:
		for side in [-1.0, 1.0]:
			MeshKit.add(body, MeshKit.rod(0.5, 0.5, 1.0, 4), mat, Vector3(side * s * 0.35, s * 0.55, s * 0.4), Vector3(-0.7, 0, 0), Vector3(0.12, 1.1, 0.12) * s)


func reachable() -> bool:
	return altitude < 0.75


func _process(delta: float) -> void:
	_time += delta
	_timer -= delta
	var move := str(info.move)
	var pace: float = info.speed
	if _timer <= 0.0:
		_timer = randf_range(0.6, 2.8)
		_dir = _dir.rotated(Vector3.UP, randf_range(-1.4, 1.4))
		if move == "hop":
			_hop = 1.0
	match move:
		"hop":
			_hop = maxf(_hop - delta * 2.4, 0.0)
			altitude = sin(_hop * PI) * 0.28
			if _hop <= 0.0:
				pace = 0.0
		"fly":
			altitude = 0.6 + 0.5 * sin(_time * 0.7) + 0.08 * sin(_time * 5.0)
			for i in _wings.size():
				_wings[i].rotation.z = (1.0 if i == 0 else -1.0) * sin(_time * (14.0 if kind in ["butterfly", "moth"] else 60.0)) * 0.9
	if pinned > 0.0:
		pinned -= delta
		altitude = 0.0
		pace = 0.0
	for i in _segments.size():
		_segments[i].position.x = sin(_time * 4.0 + i) * info.span * 0.18
	if _glow:
		_glow.emission_energy_multiplier = pow(maxf(0.0, sin(_time * 1.6)), 3.0) * 9.0
	var next := position + _dir * pace * delta
	if Game.world.is_open(next):
		position.x = next.x
		position.z = next.z
	else:
		_dir = _dir.rotated(Vector3.UP, PI * 0.7)
	position.y = Game.world.floor_y(position) + altitude + 0.01
	rotation.y = atan2(-_dir.x, -_dir.z)
