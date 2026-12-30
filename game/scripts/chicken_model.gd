class_name ChickenModel
extends Node3D
## Procedural chicken: body, neck, wings, tail and legs, plus their animation.
## Faces -Z. An average hen is about 0.55 m tall in game (slightly oversized).

const FEATHER := preload("res://shaders/feather.gdshader")
const WING := [[-0.085, 0.0, 0.004, 0.015], [-0.05, 0.0, 0.02, 0.055], [0.02, -0.005, 0.024, 0.072], [0.1, 0.005, 0.017, 0.055], [0.17, 0.025, 0.008, 0.028], [0.205, 0.035, 0.002, 0.006]]
## When each syllable starts and how long it lasts, in seconds, for each
## recorded crow. The bird's head and beak follow it.
const CROWS := {
	"crow0": [[0.04, 0.1], [0.2, 0.2], [0.46, 0.4], [0.96, 1.07]],
	"crow2": [[0.03, 0.17], [0.3, 0.14], [0.49, 0.32], [0.82, 1.1]],
	"crow3": [[0.03, 0.2], [0.47, 0.15], [0.63, 0.33], [1.1, 0.72]],
	"crow4": [[0.03, 0.2], [0.3, 0.15], [0.55, 0.43], [1.17, 0.44]],
}
const RED := "#c22a20"

var pose := "walk" # walk, peck, drink, sit, crow, dust, court, sleep
var speed := 0.0
var flap := 0.0
var turn := 0.0 # radians per second
var air := 0.0 # 1 while jumping or fluttering
var chatter := 0.0 # seconds left with the beak open
var crow_rate := 1.0
var crow_voice := "crow0"

var _phase := randf() * TAU
var _time := randf() * 10.0
var _body := Node3D.new()
var _neck := Node3D.new()
var _head := Node3D.new()
var _wings: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _tail: Node3D
var _chick := false
var _species := "chicken"
var _hip := 0.24
var _tail_rest := Vector3.ZERO
var _fan: Array[Node3D] = []
var _neck_rest := Vector3.ZERO
var _walk := 0.0 # 0 standing, 1 walking
var _run := 0.0 # 0 walking, 1 flat-out run
var _shins: Array[Node3D] = []
var _feet: Array[Node3D] = []
var _leg_rest: Array[Vector3] = []
var _bones := Vector2(0.125, 0.15) # hip to hock, hock to foot
var _jaw: MeshInstance3D
var _springs := {}
var _move := "stand"
var _move_time := randf()
var _move_length := 1.0
var _last_pose := ""
var _last_going := 0.0
var _call_time := 0.0
var _glance := Vector3.ZERO
var _glance_time := 0.0
var _wing_phase := randf() * TAU
var _landed := true


func build(dna: Dictionary, female: bool, stage: String) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_wings.clear()
	_legs.clear()
	_shins.clear()
	_feet.clear()
	_leg_rest.clear()
	_jaw = null
	_body = Node3D.new()
	add_child(_body)
	_neck = Node3D.new()
	_head = Node3D.new()
	_chick = stage == "chick"
	_species = Breeds.species_of(dna)
	_hip = 0.24
	_fan.clear()
	if _chick:
		_hip = 0.065
		_build_chick(dna)
	elif _species == "duck":
		_build_duck(dna, female, stage == "adult")
	elif _species == "guinea":
		_build_guinea(dna, stage == "adult")
	elif _species == "turkey":
		_build_turkey(dna, female, stage == "adult")
	else:
		_build_bird(dna, female, stage == "adult")
	_neck_rest = _neck.position
	_tail_rest = _tail.rotation
	# Tiny parts don't need shadows, which saves a lot of draw calls.
	for i in range(1, _head.get_child_count()):
		_head.get_child(i).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_head.get_child(i).visibility_range_end = 32.0


func _feather(look: Dictionary, color: String, pattern: int, second := "") -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = FEATHER
	m.set_shader_parameter("base", Color(color))
	m.set_shader_parameter("second", Color(second if second != "" else str(look.second)))
	m.set_shader_parameter("pattern", pattern)
	m.set_shader_parameter("sheen", 1.0 if Color(color).get_luminance() < 0.05 else 0.2)
	return m


func _build_chick(dna: Dictionary) -> void:
	var look: Dictionary = dna.look
	var tone := Color(str(look.base))
	var fluff := Color("#f2cf62" if _species in ["chicken", "duck"] else "#c79a62").lerp(tone, 0.55 if tone.get_luminance() < 0.2 else 0.2)
	var mat := MeshKit.paint(fluff, 1.0)
	var pale := MeshKit.paint(fluff.lightened(0.25), 1.0)
	MeshKit.add(_body, MeshKit.ball(0.075), mat, Vector3(0, 0.12, 0.01), Vector3.ZERO, Vector3(0.95, 0.92, 1.15))
	MeshKit.add(_body, MeshKit.ball(0.05), pale, Vector3(0, 0.105, -0.045))
	_neck.position = Vector3(0, 0.155, -0.05)
	_body.add_child(_neck)
	_neck.add_child(_head)
	_head.position = Vector3(0, 0.05, -0.015)
	MeshKit.add(_head, MeshKit.ball(0.05), mat)
	var beak := MeshKit.paint("#e0a04a", 0.5)
	if _species == "duck":
		MeshKit.add(_head, MeshKit.ball(0.024, 10), beak, Vector3(0, -0.01, -0.058), Vector3.ZERO, Vector3(0.75, 0.3, 1.25))
	else:
		MeshKit.add(_head, MeshKit.rod(0.014, 0.0, 0.032), beak, Vector3(0, -0.005, -0.058), Vector3(-PI / 2, 0, 0))
	if _species in ["guinea", "turkey"]: # striped down
		for side in [-1.0, 0.0, 1.0]:
			MeshKit.add(_body, MeshKit.ball(0.02, 8), MeshKit.paint("#5a3b22", 1.0), Vector3(side * 0.035, 0.181 - absf(side) * 0.012, 0.015), Vector3.ZERO, Vector3(0.45, 0.3, 3.2))
	for side in [-1.0, 1.0]:
		MeshKit.add(_head, MeshKit.ball(0.008, 8), MeshKit.paint("#111111", 0.15), Vector3(side * 0.041, 0.01, -0.024))
		var wing := Node3D.new()
		wing.position = Vector3(side * 0.066, 0.135, -0.01)
		_body.add_child(wing)
		MeshKit.add(wing, MeshKit.ball(0.035), pale, Vector3(0, -0.012, 0.02), Vector3.ZERO, Vector3(0.35, 0.7, 1.1))
		_wings.append(wing)
		var leg := _joint_leg(side * 0.03, 0.005)
		MeshKit.add(leg, MeshKit.rod(0.006, 0.007, _bones.x, 6), beak, Vector3(0, -_bones.x * 0.5, 0))
		MeshKit.add(_shins[-1], MeshKit.rod(0.005, 0.006, _bones.y, 6), beak, Vector3(0, -_bones.y * 0.5, 0))
		_toes(_feet[-1], beak, 0.45)
	_tail = Node3D.new()
	_body.add_child(_tail)


func _joint_leg(x: float, z: float) -> Node3D:
	## Hip, hock and foot joints. Slightly longer than the hip is high, so the
	## leg always keeps a natural bend.
	_bones = Vector2(0.52, 0.63) * _hip
	var leg := Node3D.new()
	leg.position = Vector3(x, _hip, z)
	add_child(leg)
	var shin := Node3D.new()
	shin.position.y = -_bones.x
	leg.add_child(shin)
	var foot := Node3D.new()
	foot.position.y = -_bones.y
	shin.add_child(foot)
	_legs.append(leg)
	_shins.append(shin)
	_feet.append(foot)
	_leg_rest.append(leg.position)
	return leg


func _toes(foot: Node3D, mat: Material, size: float) -> void:
	for angle in [-0.5, 0.0, 0.5, PI]:
		var length: float = (0.045 if angle == PI else 0.075) * size
		var dir := Vector3(sin(angle), 0, -cos(angle))
		var toe := MeshKit.add(foot, MeshKit.rod(0.009 * size, 0.005 * size, length, 5), mat,
			Vector3(0, 0.006, 0) + dir * length * 0.5, Vector3(-PI / 2, -angle, 0))
		toe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		toe.visibility_range_end = 24.0


func _build_bird(dna: Dictionary, female: bool, adult: bool) -> void:
	var look: Dictionary = dna.look
	var pattern := int(look.pattern)
	var body_color := str(look.base)
	var body_pattern := pattern
	var hackle_pattern := pattern if pattern in [1, 3] else 0
	if look.barred_trim:
		hackle_pattern = 1
	if pattern == Breeds.DUCKWING and not female:
		body_color = str(look.second) # roosters: dark breast, bright hackle and back
		body_pattern = 0
	var body_mat := _feather(look, body_color, body_pattern)
	var trim_second := "#eceae2" if look.barred_trim else ""
	var hackle_mat := _feather(look, look.hackle, hackle_pattern, trim_second)
	var tail_mat := _feather(look, look.tail, 1 if hackle_pattern == 1 else 0, trim_second)
	var wing_mat := _feather(look, look.hackle if pattern == Breeds.DUCKWING and not female else look.base, 0 if pattern == Breeds.DUCKWING and not female else pattern)
	var skin := MeshKit.paint(RED, 0.55)
	var horn := MeshKit.paint(Color(str(look.shank)).lightened(0.1), 0.5)
	var wide := 0.86 if look.slim else 1.0

	var shell := [[0.25, 0.425, 0.008, 0.012], [0.21, 0.4, 0.045, 0.055], [0.14, 0.355, 0.085, 0.092], [0.05, 0.318, 0.114, 0.118],
		[-0.04, 0.306, 0.122, 0.128], [-0.11, 0.32, 0.11, 0.117], [-0.155, 0.345, 0.083, 0.088], [-0.185, 0.365, 0.045, 0.05], [-0.197, 0.372, 0.004, 0.004]]
	MeshKit.add(_body, MeshKit.loft("body", shell, 20), body_mat, Vector3.ZERO, Vector3.ZERO, Vector3(wide, 1, 1))
	if not female: # saddle feathers
		MeshKit.add(_body, MeshKit.loft("saddle", [[-0.02, 0.4, 0.02, 0.02], [0.05, 0.39, 0.085, 0.05], [0.13, 0.385, 0.088, 0.066], [0.2, 0.39, 0.06, 0.056], [0.25, 0.39, 0.01, 0.02]]), hackle_mat, Vector3.ZERO, Vector3.ZERO, Vector3(wide, 1, 1))

	# Neck and head
	_neck.position = Vector3(0, 0.345, -0.115)
	_body.add_child(_neck)
	if look.naked:
		MeshKit.add(_neck, MeshKit.loft("bare", [[0.01, -0.02, 0.05, 0.055], [-0.015, 0.05, 0.03, 0.032], [-0.04, 0.13, 0.026, 0.028], [-0.055, 0.2, 0.026, 0.026]]), MeshKit.paint("#cf6a5a", 0.6))
	else:
		MeshKit.add(_neck, MeshKit.loft("neck", [[-0.055, 0.205, 0.012, 0.012], [-0.052, 0.185, 0.033, 0.035], [-0.042, 0.135, 0.044, 0.048], [-0.026, 0.08, 0.062, 0.067], [-0.002, 0.02, 0.085, 0.088], [0.03, -0.035, 0.09, 0.08], [0.05, -0.065, 0.05, 0.04]], 16), hackle_mat, Vector3.ZERO, Vector3.ZERO, Vector3(1.0 if female else 1.12, 1, 1.0 if female else 1.1))
	_head.position = Vector3(0, 0.198, -0.056)
	_neck.add_child(_head)
	MeshKit.add(_head, MeshKit.ball(0.041, 16), hackle_mat, Vector3.ZERO, Vector3.ZERO, Vector3(0.88, 0.92, 1.12))
	var beak := MeshKit.paint("#caa050" if look.shank == Breeds.YELLOW else "#6b6256", 0.45)
	MeshKit.add(_head, MeshKit.rod(0.016, 0.001, 0.045), beak, Vector3(0, -0.005, -0.062), Vector3(-PI / 2 - 0.12, 0, 0), Vector3(0.8, 1, 1))
	_jaw = MeshKit.add(_head, MeshKit.rod(0.011, 0.001, 0.036), beak, Vector3(0, -0.0135, -0.057), Vector3(-PI / 2 - 0.05, 0, 0), Vector3(0.8, 1, 0.7))
	for side in [-1.0, 1.0]:
		MeshKit.add(_head, MeshKit.ball(0.024, 10), skin, Vector3(side * 0.021, -0.003, -0.02), Vector3.ZERO, Vector3(0.65, 0.95, 1))
		MeshKit.add(_head, MeshKit.ball(0.0095, 10), MeshKit.paint("#d9822b", 0.3), Vector3(side * 0.0335, 0.007, -0.02), Vector3.ZERO, Vector3(0.6, 1, 1))
		MeshKit.add(_head, MeshKit.ball(0.0055, 8), MeshKit.paint("#080808", 0.1), Vector3(side * 0.038, 0.007, -0.021), Vector3.ZERO, Vector3(0.6, 1, 1))
		if look.lobe:
			MeshKit.add(_head, MeshKit.ball(0.012, 8), MeshKit.paint("#f2efe8", 0.6), Vector3(side * 0.034, -0.016, 0.006), Vector3.ZERO, Vector3(0.4, 1.2, 0.9))
		var wattle := (0.6 if female else 1.25) * (1.0 if adult else 0.4) * (0.5 if look.muff else 1.0)
		MeshKit.add(_head, MeshKit.ball(0.017, 8), skin, Vector3(side * 0.012, -0.03 - 0.012 * wattle, -0.036), Vector3.ZERO, Vector3(0.35, 1.5, 1.0) * wattle)
		if look.muff:
			MeshKit.add(_head, MeshKit.ball(0.026, 10), hackle_mat, Vector3(side * 0.027, -0.024, -0.004), Vector3.ZERO, Vector3(0.7, 0.9, 1))
	if look.muff:
		MeshKit.add(_head, MeshKit.ball(0.024, 10), hackle_mat, Vector3(0, -0.036, -0.026))
	_comb(look, skin, (0.62 if female else 1.15) * (1.0 if adult else 0.35))
	if look.crest:
		MeshKit.add(_head, MeshKit.ball(0.058, 14), hackle_mat, Vector3(0, 0.05, 0.012), Vector3.ZERO, Vector3(1, 0.85, 1.05))
	elif look.tassel:
		for i in 3:
			MeshKit.add(_head, MeshKit.rod(0.008, 0.001, 0.05, 5), hackle_mat, Vector3((i - 1) * 0.01, 0.045, 0.032), Vector3(0.9, 0, (1 - i) * 0.3))

	# Wings
	var wing_mesh := MeshKit.loft("wing", WING)
	for side in [-1.0, 1.0]:
		var wing := Node3D.new()
		wing.position = Vector3(side * 0.104 * wide, 0.36, -0.035)
		_body.add_child(wing)
		MeshKit.add(wing, wing_mesh, wing_mat, Vector3(side * 0.008, -0.03, 0.03))
		_wings.append(wing)

	# Tail
	_tail = Node3D.new()
	_tail.position = Vector3(0, 0.4, 0.19)
	_body.add_child(_tail)
	if female or not adult:
		var blade := MeshKit.loft("blade", [[-0.03, -0.02, 0.01, 0.02], [0.04, 0.03, 0.009, 0.034], [0.1, 0.085, 0.007, 0.034], [0.145, 0.13, 0.002, 0.012]], 8)
		for i in 7:
			var a := (i - 3) * 0.13
			MeshKit.add(_tail, blade, tail_mat, Vector3(a * 0.05, -0.004 * absf(i - 3), 0), Vector3(-0.05 * absf(i - 3), a, -a * 1.4))
	else:
		var sickle := MeshKit.loft("sickle", [[-0.03, -0.03, 0.01, 0.02], [0.03, 0.07, 0.01, 0.026], [0.085, 0.145, 0.009, 0.028], [0.155, 0.175, 0.008, 0.027], [0.22, 0.145, 0.006, 0.022], [0.262, 0.075, 0.004, 0.014], [0.275, 0.02, 0.001, 0.004]], 8)
		for i in 9:
			var a := (i - 4) * 0.11
			var s := 1.08 - 0.075 * absf(i - 4)
			MeshKit.add(_tail, sickle, tail_mat, Vector3(a * 0.08, 0, 0), Vector3(0.09 * absf(i - 4) - 0.1, a, -a * 1.3), Vector3(1, s, s))

	# Legs
	var tall := 1.1 if look.slim else 1.0
	for side in [-1.0, 1.0]:
		var leg := _joint_leg(side * 0.055, 0.01)
		MeshKit.add(leg, MeshKit.loft("thigh", [[0.0, 0.03, 0.045, 0.055], [0.0, -0.02, 0.046, 0.056], [0.004, -0.07, 0.031, 0.035], [0.004, -0.118, 0.014, 0.015], [0.002, -0.13, 0.008, 0.008]], 10), body_mat)
		MeshKit.add(_shins[-1], MeshKit.rod(0.0105, 0.012, _bones.y), horn, Vector3(0, -_bones.y * 0.5, 0))
		MeshKit.add(_shins[-1], MeshKit.ball(0.0135, 8), horn)
		_toes(_feet[-1], horn, 1.0)
		if look.feathered:
			MeshKit.add(_shins[-1], MeshKit.loft("boot", [[0.005, -0.09, 0.024, 0.026], [0.0, -0.16, 0.03, 0.03], [-0.01, -0.215, 0.046, 0.036], [-0.02, -0.236, 0.05, 0.05]], 10), body_mat, Vector3(side * 0.008, 0.125, 0), Vector3.ZERO, Vector3(1, 1.164, 1))
	_body.scale.y = 1.0 if tall == 1.0 else 1.04


func _eyes(wide: float, up: float, z: float, iris: String) -> void:
	for side in [-1.0, 1.0]:
		MeshKit.add(_head, MeshKit.ball(0.009, 10), MeshKit.paint(iris, 0.3), Vector3(side * wide, up, z), Vector3.ZERO, Vector3(0.6, 1, 1))
		MeshKit.add(_head, MeshKit.ball(0.0058, 8), MeshKit.paint("#080808", 0.1), Vector3(side * (wide + 0.004), up, z - 0.001), Vector3.ZERO, Vector3(0.6, 1, 1))


func _wing_pair(mat: Material, x: float, y: float, z: float, size: Vector3) -> void:
	var mesh := MeshKit.loft("wing", WING)
	for side in [-1.0, 1.0]:
		var wing := Node3D.new()
		wing.position = Vector3(side * x, y, z)
		_body.add_child(wing)
		MeshKit.add(wing, mesh, mat, Vector3(side * 0.008, -0.03, 0.03), Vector3.ZERO, size)
		_wings.append(wing)


func _leg_pair(x: float, z: float, thigh: Material, horn: Material, thick: float) -> Array[Node3D]:
	var first := _feet.size()
	for side in [-1.0, 1.0]:
		var leg := _joint_leg(side * x, z)
		MeshKit.add(leg, MeshKit.ball(0.05, 12), thigh, Vector3(0, -_hip * 0.19, 0), Vector3.ZERO, Vector3(0.85, _hip * 7.0, 1.0) * thick)
		MeshKit.add(_shins[-1], MeshKit.rod(0.011 * thick, 0.012 * thick, _bones.y), horn, Vector3(0, -_bones.y * 0.5, 0))
		MeshKit.add(_shins[-1], MeshKit.ball(0.0135 * thick, 8), horn)
	return _feet.slice(first)


func _build_duck(dna: Dictionary, female: bool, adult: bool) -> void:
	var look: Dictionary = dna.look
	var drake := not female and adult
	var mallard: bool = int(look.pattern) == Breeds.PENCILED
	var coat := _feather(look, "#a9a7a2" if mallard and drake else str(look.base), 0 if mallard and drake else int(look.pattern))
	var head_mat := _feather(look, look.hackle if drake or not mallard else look.base, 0)
	var breast := _feather(look, "#5a2f1e" if mallard and drake else str(look.base), 0 if mallard and drake else int(look.pattern))
	var tail_mat := _feather(look, look.tail, 0)
	var horn := MeshKit.paint(str(look.shank), 0.5)
	if drake and not mallard and Color(str(look.base)).get_luminance() < 0.1:
		head_mat.set_shader_parameter("sheen", 1.6)
	_hip = 0.15
	# A long, low boat of a body with an upswept tail
	MeshKit.add(_body, MeshKit.loft("duck", [[0.31, 0.325, 0.008, 0.008], [0.26, 0.29, 0.05, 0.03], [0.17, 0.235, 0.1, 0.075], [0.05, 0.205, 0.128, 0.108], [-0.08, 0.2, 0.13, 0.115], [-0.17, 0.215, 0.105, 0.1], [-0.225, 0.24, 0.06, 0.062], [-0.245, 0.25, 0.005, 0.005]], 20), coat)
	MeshKit.add(_body, MeshKit.ball(0.11, 18), breast, Vector3(0, 0.215, -0.13), Vector3.ZERO, Vector3(1.0, 0.92, 1.0))
	_neck.position = Vector3(0, 0.255, -0.17)
	_body.add_child(_neck)
	MeshKit.add(_neck, MeshKit.loft("duckneck", [[0.035, -0.06, 0.07, 0.06], [0.005, 0.0, 0.055, 0.056], [-0.018, 0.07, 0.035, 0.037], [-0.022, 0.13, 0.032, 0.034], [-0.025, 0.18, 0.034, 0.035], [-0.03, 0.2, 0.01, 0.01]], 14), head_mat)
	if mallard and drake:
		MeshKit.add(_neck, MeshKit.rod(0.046, 0.042, 0.014, 14), MeshKit.paint("#f2efe6", 0.8), Vector3(0, 0.035, -0.008))
	_head.position = Vector3(0, 0.195, -0.04)
	_neck.add_child(_head)
	MeshKit.add(_head, MeshKit.ball(0.046, 16), head_mat, Vector3.ZERO, Vector3.ZERO, Vector3(0.86, 0.95, 1.2))
	var bill := MeshKit.paint("#e8a02e" if str(look.shank) != "#4a4038" else "#3d423c", 0.4)
	MeshKit.add(_head, MeshKit.ball(0.03, 12), bill, Vector3(0, -0.013, -0.074), Vector3(0.1, 0, 0), Vector3(0.78, 0.33, 1.35))
	MeshKit.add(_head, MeshKit.ball(0.018, 10), bill, Vector3(0, -0.003, -0.052), Vector3.ZERO, Vector3(0.9, 0.7, 1.1))
	_eyes(0.036, 0.012, -0.018, "#3a2418")
	_wing_pair(coat, 0.112, 0.265, -0.05, Vector3(1.0, 0.85, 1.18))
	_tail = Node3D.new()
	_tail.position = Vector3(0, 0.3, 0.25)
	_body.add_child(_tail)
	for i in 5:
		var a := (i - 2) * 0.22
		MeshKit.add(_tail, MeshKit.ball(0.045, 10), tail_mat, Vector3(a * 0.09, 0.005, 0.03), Vector3(-0.35, a, 0), Vector3(0.45, 0.14, 1.5))
	if drake: # the curled feather that marks a drake
		var curl := TorusMesh.new()
		curl.inner_radius = 0.016
		curl.outer_radius = 0.027
		MeshKit.add(_tail, curl, tail_mat, Vector3(0, 0.035, 0.03), Vector3(0, 0, PI / 2))
	for foot in _leg_pair(0.06, 0.02, coat, horn, 1.0):
		var web := PrismMesh.new() # webbed foot, flat triangle
		web.size = Vector3(0.095, 0.1, 0.008)
		MeshKit.add(foot, web, horn, Vector3(0, 0.006, -0.03), Vector3(PI / 2, 0, 0))


func _build_guinea(dna: Dictionary, adult: bool) -> void:
	var look: Dictionary = dna.look
	var coat := _feather(look, look.base, int(look.pattern))
	var plain := _feather(look, look.hackle, 0)
	var skin := MeshKit.paint("#dfe6ec", 0.6)
	var red := MeshKit.paint(RED, 0.5)
	_hip = 0.2
	# Hunched, teardrop body with a drooping tail
	MeshKit.add(_body, MeshKit.loft("guinea", [[0.27, 0.2, 0.01, 0.01], [0.22, 0.235, 0.05, 0.05], [0.13, 0.295, 0.105, 0.11], [0.03, 0.315, 0.13, 0.14], [-0.07, 0.3, 0.125, 0.132], [-0.15, 0.3, 0.092, 0.1], [-0.2, 0.32, 0.05, 0.055], [-0.215, 0.33, 0.004, 0.004]], 20), coat)
	_neck.position = Vector3(0, 0.34, -0.14)
	_body.add_child(_neck)
	MeshKit.add(_neck, MeshKit.loft("guineaneck", [[0.03, -0.05, 0.075, 0.07], [0.0, 0.01, 0.052, 0.055], [-0.02, 0.06, 0.03, 0.032], [-0.028, 0.09, 0.022, 0.023]], 12), plain)
	MeshKit.add(_neck, MeshKit.loft("guineabare", [[-0.022, 0.06, 0.025, 0.026], [-0.029, 0.09, 0.024, 0.025], [-0.034, 0.125, 0.02, 0.021], [-0.04, 0.158, 0.019, 0.02], [-0.045, 0.18, 0.021, 0.022], [-0.046, 0.194, 0.01, 0.01]], 14), MeshKit.paint("#9fb4cc", 0.6))
	_head.position = Vector3(0, 0.185, -0.045)
	_neck.add_child(_head)
	MeshKit.add(_head, MeshKit.ball(0.031, 14), skin, Vector3.ZERO, Vector3.ZERO, Vector3(0.85, 0.95, 1.2))
	MeshKit.add(_head, MeshKit.rod(0.013, 0.001, 0.036), MeshKit.paint("#c98a4a", 0.45), Vector3(0, -0.004, -0.05), Vector3(-PI / 2 - 0.15, 0, 0))
	if adult:
		MeshKit.add(_head, MeshKit.rod(0.014, 0.003, 0.045, 7), MeshKit.paint("#8a5a3c", 0.6), Vector3(0, 0.043, 0.006), Vector3(0.3, 0, 0), Vector3(0.7, 1, 1.2))
	for side in [-1.0, 1.0]:
		MeshKit.add(_head, MeshKit.ball(0.016, 8), red, Vector3(side * 0.02, -0.027, -0.024), Vector3(0, 0, side * 0.7), Vector3(0.4, 1.0, 0.9) * (1.0 if adult else 0.5))
	_eyes(0.025, 0.006, -0.012, "#5a3a24")
	_wing_pair(coat, 0.114, 0.36, -0.05, Vector3(1.0, 1.05, 1.05))
	_tail = Node3D.new()
	_tail.position = Vector3(0, 0.23, 0.22)
	_body.add_child(_tail)
	for i in 5:
		var a := (i - 2) * 0.2
		MeshKit.add(_tail, MeshKit.ball(0.045, 10), coat, Vector3(a * 0.08, -0.02, 0.02), Vector3(0.55, a, 0), Vector3(0.5, 0.2, 1.4))
	for foot in _leg_pair(0.05, 0.01, coat, MeshKit.paint(str(look.shank), 0.5), 0.9):
		_toes(foot, MeshKit.paint(str(look.shank), 0.5), 0.85)


## Z of the front surface of a loft at height y, for setting things onto it.
static func _front(rings: Array, y: float) -> float:
	for i in rings.size() - 1:
		var a: Array = rings[i]
		var b: Array = rings[i + 1]
		if y <= b[1] or i == rings.size() - 2:
			var t := clampf(inverse_lerp(a[1], b[1], y), 0.0, 1.0)
			return lerpf(a[0] - a[3], b[0] - b[3], t)
	return 0.0


func _build_turkey(dna: Dictionary, female: bool, adult: bool) -> void:
	var look: Dictionary = dna.look
	var tom := not female and adult
	var coat := _feather(look, look.base, int(look.pattern))
	var neck_mat := _feather(look, look.hackle, int(look.pattern))
	coat.set_shader_parameter("sheen", 0.9)
	var tail_mat := _feather(look, look.tail, 0)
	var band := _feather(look, look.second, 0)
	var edge := _feather(look, "#e9dcc3", 0)
	var skin := MeshKit.paint("#c9525a" if tom else "#a98f96", 0.55)
	var blue := MeshKit.paint("#7fa3c9", 0.55)
	_hip = 0.27
	MeshKit.add(_body, MeshKit.loft("turkey", [[0.27, 0.42, 0.01, 0.015], [0.21, 0.4, 0.06, 0.06], [0.12, 0.375, 0.108, 0.11], [0.02, 0.365, 0.138, 0.142], [-0.08, 0.375, 0.142, 0.152], [-0.16, 0.4, 0.115, 0.125], [-0.205, 0.425, 0.066, 0.072], [-0.222, 0.435, 0.004, 0.004]], 20), coat)
	_neck.position = Vector3(0, 0.44, -0.14)
	_body.add_child(_neck)
	MeshKit.add(_neck, MeshKit.loft("turkeyneck", [[0.04, -0.06, 0.085, 0.08], [0.01, 0.0, 0.062, 0.065], [-0.015, 0.06, 0.036, 0.038], [-0.022, 0.09, 0.02, 0.02]], 12), neck_mat)
	# Bare skin: a soft S-curve from inside the feather ruff up into the head
	var bare := [[-0.008, 0.03, 0.03, 0.032], [-0.016, 0.08, 0.025, 0.027], [-0.027, 0.125, 0.021, 0.023], [-0.038, 0.163, 0.022, 0.024], [-0.043, 0.193, 0.024, 0.026], [-0.044, 0.212, 0.01, 0.01]]
	MeshKit.add(_neck, MeshKit.loft("turkeybare", bare, 14), skin)
	_head.position = Vector3(0, 0.205, -0.042)
	_neck.add_child(_head)
	MeshKit.add(_head, MeshKit.ball(0.031, 14), blue, Vector3.ZERO, Vector3.ZERO, Vector3(0.85, 0.9, 1.25))
	MeshKit.add(_head, MeshKit.rod(0.013, 0.002, 0.042), MeshKit.paint("#d6c39c", 0.45), Vector3(0, -0.004, -0.052), Vector3(-PI / 2 - 0.2, 0, 0))
	_eyes(0.026, 0.007, -0.012, "#4a2f20")
	var red := MeshKit.paint("#d0262c", 0.45)
	var flesh := 1.0 if tom else 0.45
	MeshKit.add(_head, MeshKit.ball(0.011, 12), red, Vector3(0.009, -0.018 - 0.016 * flesh, -0.058), Vector3(0, 0, 0.15), Vector3(0.7, 2.6, 0.7) * flesh) # snood
	for i in 6 if tom else 2: # wattles and caruncles, set into the front of the neck
		var y := 0.17 - i * 0.022
		var lump := (0.8 + 0.3 * (i % 3)) * flesh
		MeshKit.add(_neck, MeshKit.ball(0.017, 12), red, Vector3(0.012 * sin(i * 2.1), y, _front(bare, y) + 0.004 - 0.006 * (i % 2)), Vector3.ZERO, Vector3(1.0, 0.85, 0.8) * lump)
	if tom: # beard
		MeshKit.add(_body, MeshKit.rod(0.002, 0.012, 0.13, 6), MeshKit.paint("#141211", 0.9), Vector3(0, 0.33, -0.235), Vector3(-0.25, 0, 0))
	_wing_pair(coat, 0.124, 0.43, -0.05, Vector3(1.05, 1.15, 1.12))
	# Fan tail: folded blades that spread when the tom struts
	_tail = Node3D.new()
	_tail.position = Vector3(0, 0.42, 0.2)
	_body.add_child(_tail)
	var size := 1.0 if tom else 0.72
	for i in 15:
		var blade := Node3D.new()
		_tail.add_child(blade)
		MeshKit.add(blade, MeshKit.ball(0.05, 10), tail_mat, Vector3(0, 0, 0.13) * size, Vector3.ZERO, Vector3(0.62, 0.05, 2.6) * size)
		MeshKit.add(blade, MeshKit.ball(0.034, 10), band, Vector3(0, 0.001, 0.215) * size, Vector3.ZERO, Vector3(0.9, 0.09, 0.42) * size)
		MeshKit.add(blade, MeshKit.ball(0.03, 10), edge, Vector3(0, 0, 0.243) * size, Vector3.ZERO, Vector3(0.95, 0.09, 0.45) * size)
		_fan.append(blade)
	var horn := MeshKit.paint(str(look.shank), 0.5)
	for foot in _leg_pair(0.062, 0.0, coat, horn, 1.15):
		_toes(foot, horn, 1.15)


func _comb(look: Dictionary, skin: Material, s: float) -> void:
	match str(look.comb):
		"single":
			s *= 1.3 if look.big_comb else 1.0
			MeshKit.add(_head, MeshKit.ball(0.03, 12), skin, Vector3(0, 0.034, -0.008), Vector3.ZERO, Vector3(0.16, 0.6, 1.25) * Vector3(1, s, s))
			for i in 5:
				var h: float = [0.022, 0.032, 0.037, 0.032, 0.024][i] * s
				MeshKit.add(_head, MeshKit.rod(0.0095 * s, 0.002, h, 6), skin, Vector3(0, 0.036 + 0.014 * s + h * 0.35, -0.008 + (i - 2) * 0.0145 * s), Vector3((i - 2) * 0.17, 0, 0), Vector3(0.45, 1, 1))
		"rose":
			MeshKit.add(_head, MeshKit.ball(0.022, 10), skin, Vector3(0, 0.036, -0.014), Vector3.ZERO, Vector3(0.75, 0.42, 1.3) * s)
			MeshKit.add(_head, MeshKit.rod(0.009 * s, 0.001, 0.032 * s, 6), skin, Vector3(0, 0.037, 0.018 * s), Vector3(PI / 2 - 0.15, 0, 0))
		"pea":
			for i in 3:
				var size := 0.75 if i != 1 else 1.0
				MeshKit.add(_head, MeshKit.ball(0.014, 8), skin, Vector3((i - 1) * 0.008, 0.035, -0.018), Vector3.ZERO, Vector3(0.35, 0.75, 1.5) * s * size)
		_:
			MeshKit.add(_head, MeshKit.ball(0.016, 8), skin, Vector3(0, 0.032, -0.024), Vector3.ZERO, Vector3(1, 0.7, 0.9) * s)


func _spring(key: String, goal: float, pace: float, damping: float, delta: float) -> float:
	## Moves a value toward its goal with weight and follow-through.
	## This form stays steady at any frame rate.
	var s: Vector2 = _springs.get(key, Vector2(goal, 0.0))
	s.y = (s.y + delta * pace * pace * (goal - s.x)) / (1.0 + 2.0 * damping * pace * delta + pace * pace * delta * delta)
	s.x += s.y * delta
	_springs[key] = s
	return s.x


func _bend_leg(i: int, foot: Vector2, point: float) -> void:
	## Two-bone leg. `foot` is (height, distance behind the hip) from the hip.
	var a := _bones.x
	var b := _bones.y
	var d := clampf(foot.length(), absf(a - b) + 0.004, (a + b) * 0.995)
	var aim := atan2(-foot.y, -foot.x)
	var thigh := aim - acos(clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0)) # the hock bends backward
	var shin := aim + acos(clampf((b * b + d * d - a * a) / (2.0 * b * d), -1.0, 1.0))
	_legs[i].rotation.x = thigh
	_shins[i].rotation.x = shin - thigh
	_feet[i].rotation.x = point - shin


func _next_move(resting: bool) -> void:
	## Picks the next little thing to do, so no two birds move in step.
	_move_time = 0.0
	var roll := randf()
	if resting:
		_move = "preen" if roll < 0.16 else ("shake" if roll < 0.27 else "stand")
		_move_length = {"preen": randf_range(1.8, 3.6), "shake": 0.75, "stand": randf_range(1.0, 4.0)}[_move]
	else:
		_move = "strike" if roll < 0.66 or _move == "up" else ("search" if roll < 0.8 else ("scratch" if roll < 0.92 and _species != "duck" else "up"))
		_move_length = {"strike": randf_range(0.26, 0.4), "search": randf_range(0.2, 0.5), "scratch": randf_range(0.7, 1.1), "up": randf_range(0.5, 0.9)}[_move]


func animate(delta: float) -> void:
	if pose == "crow" and _species == "turkey":
		pose = "strut"
	_time += delta
	var size := maxf(scale.x, 0.01)
	var going := speed / size
	var resting := pose == "walk" and going < 0.12
	if pose != _last_pose:
		if pose == "peck":
			_move = "strike"
			_move_time = 0.0
			_move_length = 0.3
		elif pose == "crow":
			_call_time = 0.0
		_last_pose = pose
	_move_time += delta
	_call_time += delta * crow_rate
	if (resting or pose == "peck") and _move_time > _move_length:
		_next_move(resting)
	var scratching := pose == "peck" and _move == "scratch"

	# --- gait ---
	var push := (going - _last_going) / maxf(delta, 0.001)
	_last_going = going
	var surge := _spring("surge", clampf(push * 0.05, -0.16, 0.16), 9.0, 0.7, delta)
	var ease_in := 1.0 - exp(-delta * 9.0)
	_run = lerpf(_run, smoothstep(1.45, 2.1, speed), ease_in)
	var stepping := maxf(going, absf(turn) * 0.07) # turning on the spot takes small steps
	_walk = lerpf(_walk, smoothstep(0.04, 0.35, stepping), 1.0 - exp(-delta * 12.0))
	var ahead := clampf(going / maxf(stepping, 0.01), 0.0, 1.0) * _walk
	var scratch := _spring("scratch", 1.0 if scratching else 0.0, 14.0, 1.0, delta)
	# One step covers `stride` model units, so feet and head stay locked to the ground.
	var stride := (0.075 if _chick else 0.2 * _hip / 0.24) * (1.0 + 0.5 * _run)
	_phase = fposmod(_phase + delta * (stepping / stride * PI + (TAU * 2.1 if scratching else 0.0)), TAU * 8.0)
	var cycle := fposmod(_phase / TAU, 1.0)

	# --- what the body is trying to do ---
	var neck := 0.0
	var head := 0.0
	var pitch := 0.0
	var drop := 0.0
	var twist := 0.0
	var stretch := 0.0
	var jaw := 0.0
	var wing := 0.0
	var quick := 11.0 # how sharply the neck moves
	var glance := 1.0
	var u := clampf(_move_time / _move_length, 0.0, 1.0)
	match pose:
		"peck":
			glance = 0.15
			quick = 24.0
			pitch = -0.42
			neck = -1.55
			head = 0.7
			match _move:
				"strike":
					pitch = -0.6 if u < 0.42 else -0.45
					neck = -1.93 if u < 0.42 else -1.45
					head = 0.5 if u < 0.42 else 0.8
					jaw = 0.5 if u > 0.3 and u < 0.6 else 0.0
				"search": twist = 0.35 * signf(sin(_time * 1.7))
				"scratch":
					neck = -0.75
					head = 0.1
					pitch = -0.2
					quick = 12.0
				"up":
					neck = 0.05
					head = 0.0
					pitch = -0.05
					glance = 0.8
					quick = 13.0
		"drink": # dip, scoop, then tip the head back to swallow
			var sip := fposmod(_time, 2.4) / 2.4
			var up := smoothstep(0.38, 0.55, sip) * (1.0 - smoothstep(0.86, 1.0, sip))
			neck = lerpf(-1.75, 0.15, up)
			head = lerpf(0.5, 0.75, up)
			pitch = -0.22 * (1.0 - up)
			jaw = 0.25 * up * absf(sin(_time * 9.0))
			glance = 0.0
		"crow": # throw the head up on every syllable and hold the last one
			var loud := 0.0
			for beat in CROWS[crow_voice]:
				if _call_time > beat[0] - 0.03 and _call_time < beat[0] + beat[1]:
					loud = minf(1.0, 0.55 + beat[1] * 0.5) * (1.0 - 0.6 * smoothstep(0.6, 1.0, (_call_time - beat[0]) / beat[1]))
			var end: float = CROWS[crow_voice][-1][0] + CROWS[crow_voice][-1][1]
			var raised := 1.0 - smoothstep(end - 0.1, end + 0.3, _call_time)
			quick = 21.0
			neck = lerpf(0.0, 0.12 - 0.34 * loud, raised)
			head = lerpf(0.0, 0.25 + 0.4 * loud, raised)
			pitch = 0.3 * raised + 0.07 * loud
			stretch = 0.08 * raised + 0.16 * loud
			jaw = loud
			wing = 0.1 * raised
			glance = 0.0
		"sit":
			drop = 0.17 * _hip / 0.24
			glance = 0.8
		"sleep":
			drop = 0.15 * _hip / 0.24
			neck = 0.45 + 0.04 * sin(_time * 1.1)
			head = -0.55
			glance = 0.0
		"dust": # roll and fling dirt in bursts, then rest
			var burst := smoothstep(-0.2, 0.3, sin(_time * 1.6))
			drop = 0.18 * _hip / 0.24
			pitch = 0.1 * sin(_time * 7.0) * burst
			flap = maxf(flap, 0.3 * burst)
			neck = -0.5 * burst
			glance = 0.5
		"strut":
			neck = 0.45
			head = -0.35
			pitch = 0.16
			flap = 0.0
			glance = 0.2
		"spar": # low neck, raised hackles, half-open wings
			neck = -0.8 + 0.28 * sin(_time * 5.0) + 0.12 * sin(_time * 8.3)
			head = 0.75
			pitch = -0.12
			flap = maxf(flap, 0.2)
			quick = 18.0
			glance = 0.0
		"court":
			neck = -0.5 + 0.15 * sin(_time * 8.0)
			glance = 0.0
		_:
			neck = -0.4 * _run
			head = -neck + 0.36 * _run
			glance = 1.0 - 0.75 * _walk
			if resting and not _chick:
				if _move == "preen": # reach round and nibble the back feathers
					var side := 1.0 if fposmod(_move_length * 10.0, 1.0) < 0.5 else -1.0
					twist = 2.25 * side
					neck = -0.85 + 0.1 * sin(_time * 3.1)
					head = 0.55 + 0.09 * sin(_time * 27.0)
					jaw = 0.2
					wing = 0.12
					glance = 0.0
				elif _move == "shake":
					wing = 0.28 * sin(PI * u)
	if _chick:
		jaw = 0.0

	# Birds hold their gaze still, then snap it to the next thing.
	_glance_time -= delta
	if _glance_time <= 0.0:
		_glance_time = randf_range(0.35, 2.2)
		_glance = Vector3(randf_range(-0.2, 0.16), randf_range(-0.95, 0.95), randf_range(-0.3, 0.3)) * (1.0 if randf() < 0.75 else 0.2)
	var look_x := _spring("look_x", _glance.x * glance, 26.0, 0.9, delta)
	var look_y := _spring("look_y", _glance.y * glance, 26.0, 0.9, delta)
	var look_z := _spring("look_z", _glance.z * glance, 22.0, 0.9, delta)
	neck = _spring("neck", neck, quick, 0.8, delta)
	head = _spring("head", head, quick * 1.15, 0.8, delta)
	twist = _spring("twist", twist, 10.0, 0.9, delta)
	pitch = _spring("pitch", pitch, 16.0 if pose == "peck" else 10.0, 0.75, delta)
	drop = _spring("drop", drop, 7.5, 0.85, delta)
	stretch = _spring("stretch", stretch, 20.0, 0.75, delta)
	jaw = _spring("jaw", maxf(jaw, 0.7 if chatter > 0.0 else 0.0), 38.0, 0.9, delta)
	chatter -= delta
	air = move_toward(air, 0.0, delta * 9.0)
	if air > 0.5:
		_landed = false
	elif not _landed: # knees give on landing
		_landed = true
		_springs["drop"] += Vector2(0.0, 0.8 * _hip)

	# --- body ---
	# Head-bob: the head holds still in the world while the body passes beneath
	# it, then thrusts forward to start the next step.
	const HOLD := 0.72
	var part := fposmod(_phase / PI, 1.0)
	var sweep := part / HOLD if part < HOLD else 1.0 - smoothstep(0.0, 1.0, (part - HOLD) / (1.0 - HOLD))
	var bob := (sweep - 0.5) * stride * HOLD * ahead * (1.0 - 0.6 * _run)
	if pose == "court" or pose == "strut":
		bob = 0.0
	elif _species == "duck": # ducks waddle more than they bob
		bob *= 0.35
	var duck := _species == "duck"
	var tilt := -0.42 * _run - surge
	var sway := cos(TAU * (cycle - 0.32)) # which foot carries the weight
	var weight := maxf(_walk, scratch * 0.8)
	# Walking rises over the planted leg. Running sinks into it and springs up.
	var rise := 0.5 - 0.5 * cos(TAU * 2.0 * (cycle - lerpf(0.07, 0.21, _run)))
	var bounce := rise * _hip * lerpf(0.055, 0.11, _run) * weight
	var lean := _spring("lean", clampf(turn * going * 0.035, -0.25, 0.25), 8.0, 0.8, delta)
	var shiver := sin(_time * 52.0) * sin(PI * u) * 0.09 if resting and _move == "shake" and not _chick else 0.0
	var roll := sway * (0.16 if duck else 0.035) * weight + lean + shiver + (sin(_time * 9.0) * 0.22 * smoothstep(-0.2, 0.3, sin(_time * 1.6)) if pose == "dust" else 0.0)
	var hips := sin(TAU * (cycle - 0.07)) * (0.09 if duck else 0.05) * weight
	roll = _spring("roll", roll, 45.0, 1.0, delta)
	_body.rotation = Vector3(pitch + tilt, hips, roll)
	var hip := _hip # tilt about the hips, not the feet
	var idle := (1.0 - _walk) * sin(_time * 0.7) # shifting weight while standing
	_body.position = Vector3(-sway * _hip * (0.1 if duck else 0.045) * weight + idle * _hip * 0.03,
		-drop * (0.35 if _chick else 1.0) + bounce + hip * (1.0 - cos(tilt)) + 0.003 * sin(_time * 2.0) * (1.0 - _walk),
		-hip * sin(tilt))

	# --- neck and head ---
	var swing := 0.0 if _chick else asin(clampf(bob / 0.2, -0.9, 0.9))
	_neck.position = _neck_rest + Vector3(0, 0.2 * (1.0 - cos(swing)) - bounce, bob if _chick else 0.0)
	# The neck cancels the body's roll and sway, which keeps the head level.
	_neck.rotation = Vector3(neck * (0.8 if _chick else 1.0) + swing + surge, twist + look_y * 0.35 - hips, -roll * 0.85)
	_head.rotation = Vector3(head - swing + look_x, look_y * 0.65, look_z)
	var ruff := lerpf(_neck.scale.x, 1.35 if pose == "spar" else 1.0 + 0.5 * stretch, 1.0 - exp(-delta * 10.0))
	_neck.scale = Vector3(ruff, 1.0 + stretch, ruff)
	_head.scale = Vector3(1.0 / ruff, 1.0 / (1.0 + stretch), 1.0 / ruff)
	if _jaw:
		_jaw.rotation.x = -PI / 2 - 0.05 - jaw * 0.55
		_jaw.position.y = -0.0135 - jaw * 0.009

	# --- legs ---
	var plant := lerpf(0.64, 0.42, _run) # share of each cycle the foot is down
	var travel := 2.0 * stride * plant * maxf(ahead, scratch * 0.75)
	var hop := smoothstep(0.0, 1.0, air)
	for i in _legs.size():
		var c := fposmod(cycle + i * 0.5, 1.0)
		var z := 0.0
		var lift := 0.0
		if c < plant: # planted: slides back exactly as fast as the bird moves on
			z = (c / plant - 0.5) * travel
		else:
			var s := (c - plant) / (1.0 - plant)
			z = (0.5 - (s - sin(TAU * s) / TAU * 0.85)) * travel
			lift = sin(PI * s) * weight
		var up := lift * _hip * lerpf(0.24, 0.42, _run) + hop * _hip * 0.35
		var side := _leg_rest[i].x
		_legs[i].position = Vector3(side + _body.position.x, _hip - drop * (0.35 if _chick else 1.0) + bounce * 0.8 - side * roll * 0.6, _leg_rest[i].z)
		_legs[i].rotation.z = _body.position.x / _hip # feet stay put while the hips shift
		_bend_leg(i, Vector2(up - _legs[i].position.y, z + hop * _hip * 0.3), -0.95 * lift - 0.8 * hop)

	# --- tail and wings trail behind the body ---
	var open := 1.0 if pose == "strut" or (pose == "court" and _species == "turkey") else 0.0
	for i in _fan.size():
		var t := i / 14.0 - 0.5
		var spread := lerpf(_fan[i].rotation.y, t * lerpf(0.35, 2.9, open), 1.0 - exp(-delta * 6.0))
		_fan[i].rotation.y = spread
		_fan[i].position.y = -absf(t) * 0.03
	var cock := _tail_rest.x + (0.1 - 1.25 * _spring("fan", open, 5.0, 1.0, delta) if not _fan.is_empty() else 0.0)
	_tail.rotation = Vector3(cock + _spring("tail_x", -(pitch + tilt) * 0.35 - bounce * 2.2 + 0.1 * stretch, 15.0, 0.35, delta),
		_tail_rest.y + _spring("tail_y", -turn * 0.05 - hips * 1.5 + shiver * 4.0, 13.0, 0.4, delta), _tail_rest.z - roll * 0.5)
	flap = move_toward(flap, 0.0, delta * 1.5)
	var burst := 0.75 + 0.25 * sin(_time * 3.7)
	var power := _spring("power", maxf(clampf(flap * 2.0, 0.0, 1.0), _run * 0.8 * burst), 16.0, 0.9, delta)
	var held := _spring("wing", 0.16 if pose == "strut" else wing, 12.0, 0.8, delta)
	_wing_phase += delta * lerpf(20.0, 27.0, power)
	var stroke := sin(_wing_phase + 0.35 * sin(_wing_phase)) # down faster than up
	for i in _wings.size():
		var side := -1.0 if i == 0 else 1.0
		var beat := held + power * (0.72 + 0.62 * stroke) + 0.02 * absf(sway) * weight
		if pose == "court":
			beat += _spring("droop", 0.7, 9.0, 0.9, delta) if i == 0 else 0.0
		_wings[i].rotation = Vector3(-0.25 * power * cos(_wing_phase), side * 0.22 * power * cos(_wing_phase), side * maxf(beat, 0.0))
	if pose != "court":
		_springs["droop"] = Vector2.ZERO
