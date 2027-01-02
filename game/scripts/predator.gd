class_name Predator
extends Node3D
## A night raider. It sneaks to a coop; roosters on guard run it off,
## and with too few of them it may carry a bird away.

enum { SNEAK, FIGHT, GRAB, FLEE }

const KINDS := {
	"fox": {"name": "fox", "coat": "#b5531f", "belly": "#efe6d8", "legs": "#241a16", "tail": "#b5531f", "tip": "#f3ece0", "size": 1.0, "pace": 2.6, "bushy": 1.0},
	"raccoon": {"name": "raccoon", "coat": "#6d6a66", "belly": "#a39d94", "legs": "#2b2826", "tail": "#77736e", "tip": "#26221f", "size": 0.8, "pace": 2.0, "bushy": 0.9, "mask": true},
	"coyote": {"name": "coyote", "coat": "#8b7659", "belly": "#cdbfa6", "legs": "#a5825a", "tail": "#7d6a50", "tip": "#231e1a", "size": 1.35, "pace": 2.9, "bushy": 0.8},
	"bobcat": {"name": "bobcat", "coat": "#a07a4e", "belly": "#e3d6c0", "legs": "#a07a4e", "tail": "#a07a4e", "tip": "#1f1a17", "size": 1.1, "pace": 2.7, "bushy": 0.25, "spots": true},
}

var kind := "fox"
var state := SNEAK
var coop: Coop
var guards: Array[Chicken] = []
var defended := true
var _path: Array[Vector3] = []
var _timer := 0.0
var _phase := 0.0
var _speed := 0.0
var _legs: Array[Node3D] = []
var _head := Node3D.new()
var _tail := Node3D.new()
var _woke := false


func setup(id: String, target: Coop, safe: bool) -> void:
	kind = id
	coop = target
	defended = safe
	var k: Dictionary = KINDS[id]
	var coat := MeshKit.paint(k.coat, 0.95)
	var belly := MeshKit.paint(k.belly, 0.95)
	var dark := MeshKit.paint("#15110f", 0.4)
	var legs := MeshKit.paint(k.legs, 0.95)
	scale = Vector3.ONE * float(k.size)
	MeshKit.add(self, MeshKit.loft("beast", [[0.34, 0.4, 0.02, 0.03], [0.28, 0.4, 0.09, 0.1], [0.12, 0.4, 0.1, 0.11], [-0.08, 0.41, 0.105, 0.125], [-0.24, 0.43, 0.1, 0.12], [-0.33, 0.47, 0.07, 0.085], [-0.42, 0.54, 0.055, 0.06], [-0.46, 0.57, 0.01, 0.01]], 14), coat)
	MeshKit.add(self, MeshKit.ball(0.1, 12), belly, Vector3(0, 0.38, -0.3), Vector3.ZERO, Vector3(0.8, 0.95, 0.8))
	_head.position = Vector3(0, 0.58, -0.43)
	add_child(_head)
	MeshKit.add(_head, MeshKit.ball(0.085, 14), coat, Vector3.ZERO, Vector3.ZERO, Vector3(1, 0.9, 1.05))
	MeshKit.add(_head, MeshKit.rod(0.052, 0.02, 0.13 if id != "bobcat" else 0.06, 12), belly, Vector3(0, -0.022, -0.115), Vector3(-PI / 2 - 0.1, 0, 0))
	MeshKit.add(_head, MeshKit.ball(0.016, 8), dark, Vector3(0, -0.015, -0.18 if id != "bobcat" else -0.145))
	for side in [-1.0, 1.0]:
		MeshKit.add(_head, MeshKit.rod(0.036, 0.004, 0.1, 6), coat, Vector3(side * 0.05, 0.095, 0.015), Vector3(0, 0, -side * 0.2), Vector3(1, 1, 0.5))
		if k.has("mask"):
			MeshKit.add(_head, MeshKit.ball(0.034, 8), dark, Vector3(side * 0.038, 0.012, -0.06), Vector3.ZERO, Vector3(1.1, 0.75, 0.7))
		MeshKit.add(_head, MeshKit.ball(0.013, 8), MeshKit.paint("#f4e06a", 0.2, 3.0), Vector3(side * 0.037, 0.018, -0.078))
		for z in [-0.24, 0.24]:
			var leg := Node3D.new()
			leg.position = Vector3(side * 0.065, 0.36, z)
			add_child(leg)
			MeshKit.add(leg, MeshKit.rod(0.02, 0.042, 0.36, 8), legs, Vector3(0, -0.17, 0))
			MeshKit.add(leg, MeshKit.ball(0.028, 8), legs, Vector3(0, -0.34, -0.012), Vector3.ZERO, Vector3(1, 0.6, 1.4))
			_legs.append(leg)
	if k.has("spots"):
		for i in 26:
			var a := i * 2.4
			MeshKit.add(self, MeshKit.ball(0.014, 6), dark, Vector3(cos(a) * 0.098, 0.42 + absf(sin(a)) * 0.085, -0.22 + i * 0.018), Vector3.ZERO, Vector3(1, 0.6, 1.3))
	_tail.position = Vector3(0, 0.43, 0.31)
	add_child(_tail)
	var bushy: float = k.bushy
	for i in 6:
		var tip := i == 5 or (k.has("mask") and i % 2 == 1)
		MeshKit.add(_tail, MeshKit.ball(0.06, 10), MeshKit.paint(k.tip if tip else k.tail, 1.0), Vector3(0, -0.028 * i * bushy, 0.075 * i * bushy), Vector3.ZERO, Vector3.ONE * (0.75 + 0.35 * sin(i * 0.6)) * lerpf(0.6, 1.0, bushy))


func begin() -> void:
	Game.predators.append(self)
	_path = Game.world.route(position, coop.door_point())
	Sfx.play_at("growl_" + kind, position, 1.0, 0.0, 45.0)


func _exit_tree() -> void:
	Game.predators.erase(self)


func flee(from: Vector3) -> void:
	if state == FLEE:
		return
	state = FLEE
	_timer = 14.0
	Sfx.play_at("yelp_" + kind, position, randf_range(0.95, 1.05), 2.0, 50.0)
	var away := position - from
	away.y = 0
	var edge := Game.world.half - 2.0
	var out := position + away.normalized() * 60.0
	_path = Game.world.route(position, Vector3(clampf(out.x, -edge, edge), 0, clampf(out.z, -edge, edge)))


func _move(delta: float, pace: float) -> bool:
	if _path.is_empty():
		_speed = 0.0
		return true
	var flat := _path[0] - position
	flat.y = 0
	_speed = pace
	if flat.length() <= pace * delta + 0.05:
		_path.pop_front()
		return _path.is_empty()
	position += flat.normalized() * pace * delta
	_face(flat, delta)
	return false


func _face(flat: Vector3, delta: float) -> void:
	rotation.y = lerp_angle(rotation.y, atan2(-flat.x, -flat.z), 1.0 - exp(-delta * 8.0))


func _process(delta: float) -> void:
	_timer -= delta
	var pace: float = KINDS[kind].pace
	match state:
		SNEAK:
			if not _woke and position.distance_to(coop.door_point()) < (22.0 if Game.has_lookout() else 13.0):
				_woke = true
				for c in Game.chickens:
					if c.species() == "guinea" and c.stage() != "chick":
						c.cry("crow", 6.0, 90.0)
						Game.say("%s the guinea sounds the alarm!" % c.title)
						break
				guards = Game.wake_guards(self)
			var arrived := _move(delta, pace)
			for g in guards:
				if is_instance_valid(g) and g.position.distance_to(position) < 1.1:
					state = FIGHT
					_timer = 3.5
			if arrived and state == SNEAK:
				if defended and not guards.is_empty():
					state = FIGHT
					_timer = 5.0
				elif defended:
					_lose()
				else:
					state = GRAB
					_timer = 1.2
		FIGHT:
			_speed = 0.0
			for g in guards:
				if is_instance_valid(g):
					_face(g.position - position, delta)
					break
			if randf() < delta * 5.0:
				Sfx.play_at(["squawk", "growl_" + kind, "flap"].pick_random(), position, randf_range(0.9, 1.05), 0.0, 45.0)
			if _timer <= 0.0:
				if defended:
					_lose()
				else:
					state = GRAB
					_timer = 0.8
		GRAB:
			if _timer <= 0.0:
				_take_bird()
		FLEE:
			if _move(delta, pace * 1.9) or _timer <= 0.0:
				queue_free()
	if state != FLEE and Game.player.avatar == null and Game.player.position.distance_to(position) < 3.2:
		Game.say("You chase off the %s!" % KINDS[kind].name)
		flee(Game.player.position)
	position.y = Game.world.floor_y(position)
	_phase += delta * _speed * 5.5 / scale.x
	for i in _legs.size():
		_legs[i].rotation.x = sin(_phase + (PI if i in [1, 2] else 0.0)) * 0.55 if _speed > 0.1 else 0.0
	_head.rotation.x = -0.3 if state == SNEAK else 0.15 * sin(_phase * 3.0 + _timer * 14.0)
	_tail.rotation.y = 0.25 * sin(_timer * 3.0)


func _lose() -> void:
	Game.report_defence(kind, guards)
	flee(coop.position)


func _take_bird() -> void:
	var bird := Game.pick_victim(coop.index)
	if bird:
		# Carry the bird off in its jaws.
		var prize := ChickenModel.new()
		_head.add_child(prize)
		prize.build(bird.dna, bird.female, bird.stage())
		prize.position = Vector3(0.12, -0.25, -0.16)
		prize.rotation = Vector3(0.4, PI / 2, 0)
		prize.scale = bird.model.scale * 0.8 / scale.x
		bird.cry("squawk", 4.0, 60.0)
		Game.lose_bird(bird, kind)
	flee(coop.position)
