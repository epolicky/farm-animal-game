class_name GoatModel
extends Node3D
## Procedural goat, facing -Z, about 0.75 m at the shoulder before scaling.

var pose := "stand" # stand, graze, eat, drink or lie
var speed := 0.0

var _rig := Node3D.new()
var _neck := Node3D.new()
var _head := Node3D.new()
var _tail := Node3D.new()
var _legs: Array[Node3D] = []
var _phase := randf() * TAU
var _time := randf() * 10.0


func build(dna: Dictionary, female: bool, stage: String) -> void:
	for n in get_children():
		n.free()
	_rig = Node3D.new()
	_neck = Node3D.new()
	_head = Node3D.new()
	_tail = Node3D.new()
	_legs.clear()
	add_child(_rig)
	var coat := MeshKit.paint(str(dna.coat[1]), 0.95)
	var face := MeshKit.paint(str(dna.coat[2]), 0.95)
	var socks := MeshKit.paint(str(dna.coat[3]), 0.95)
	var dark := MeshKit.paint("#1c1613", 0.5)
	var horn := MeshKit.paint("#8f8068", 0.6)
	MeshKit.add(_rig, MeshKit.loft("goat", [[0.44, 0.63, 0.01, 0.02], [0.4, 0.61, 0.1, 0.12], [0.24, 0.57, 0.155, 0.185], [0.0, 0.55, 0.17, 0.2], [-0.22, 0.58, 0.145, 0.185], [-0.35, 0.62, 0.1, 0.14], [-0.41, 0.64, 0.01, 0.02]], 18), coat)
	_neck.position = Vector3(0, 0.66, -0.3)
	_rig.add_child(_neck)
	MeshKit.add(_neck, MeshKit.loft("goatneck", [[0.0, -0.02, 0.115, 0.115], [-0.008, 0.1, 0.1, 0.104], [-0.006, 0.25, 0.082, 0.086], [0.004, 0.37, 0.072, 0.075], [0.006, 0.44, 0.04, 0.042]], 16), face)
	MeshKit.add(_neck, MeshKit.ball(0.13, 14), coat)
	_head.position = Vector3(0, 0.42, 0)
	_neck.add_child(_head)
	_head.scale = Vector3.ONE * (1.3 if stage == "kid" else 1.0)
	MeshKit.add(_head, MeshKit.ball(0.09, 14), face, Vector3.ZERO, Vector3.ZERO, Vector3(0.9, 0.95, 1.15))
	MeshKit.add(_head, MeshKit.rod(0.072, 0.045, 0.18, 14), face, Vector3(0, -0.02, -0.13), Vector3(-PI / 2 - 0.12, 0, 0))
	MeshKit.add(_head, MeshKit.ball(0.047, 12), face, Vector3(0, -0.031, -0.22), Vector3.ZERO, Vector3(1, 0.9, 0.8))
	MeshKit.add(_head, MeshKit.ball(0.02, 8), dark, Vector3(0, -0.015, -0.25), Vector3.ZERO, Vector3(1.2, 0.7, 0.6))
	for side in [-1.0, 1.0]:
		MeshKit.add(_head, MeshKit.ball(0.017, 10), MeshKit.paint("#d9a63c", 0.2), Vector3(side * 0.071, 0.022, -0.055))
		MeshKit.add(_head, MeshKit.ball(0.009, 8), dark, Vector3(side * 0.083, 0.022, -0.062), Vector3.ZERO, Vector3(0.7, 0.6, 1.3))
		if dna.ears == "long":
			MeshKit.add(_head, MeshKit.ball(0.05, 10), face, Vector3(side * 0.105, -0.08, 0.0), Vector3(0.1, 0, side * 0.2), Vector3(0.28, 2.2, 0.85))
		else:
			MeshKit.add(_head, MeshKit.ball(0.05, 10), face, Vector3(side * 0.13, 0.045, 0.01), Vector3(0, 0, side * 0.35), Vector3(1.4, 0.55, 0.35))
		if stage != "kid": # horns sweep up and back, larger on bucks
			var long := (0.75 if female else 1.25) * (0.5 if stage == "young" else 1.0)
			var at := Vector3(side * 0.036, 0.07, -0.01)
			for i in 5:
				var lean := 0.25 + i * 0.32
				var step := Vector3(side * 0.12, cos(lean), sin(lean)).normalized() * 0.055 * long
				var thick := (0.021 - i * 0.0035) * (1.0 if female else 1.3)
				MeshKit.add(_head, MeshKit.rod(thick, thick * 0.8, 0.065 * long, 8), horn, at + step * 0.5, Vector3(lean, 0, -side * 0.12))
				at += step
		for z in [-0.25, 0.29]:
			var leg := Node3D.new()
			leg.position = Vector3(side * 0.095, 0.5, z)
			_rig.add_child(leg)
			MeshKit.add(leg, MeshKit.ball(0.075, 10), coat, Vector3(0, 0.0, 0), Vector3.ZERO, Vector3(0.75, 1.5, 1.1))
			MeshKit.add(leg, MeshKit.rod(0.024, 0.046, 0.46, 10), socks, Vector3(0, -0.23, 0))
			MeshKit.add(leg, MeshKit.rod(0.034, 0.028, 0.06, 10), dark, Vector3(0, -0.47, -0.006))
			_legs.append(leg)
	if stage == "adult":
		var beard := 0.1 if female else 0.17
		MeshKit.add(_head, MeshKit.rod(0.004, 0.028, beard, 8), face, Vector3(0, -0.065 - beard * 0.5, -0.17))
		if female:
			MeshKit.add(_rig, MeshKit.ball(0.075, 12), MeshKit.paint("#d9a58c", 0.8), Vector3(0, 0.39, 0.22), Vector3.ZERO, Vector3(1, 0.85, 1.05))
	_tail.position = Vector3(0, 0.72, 0.4)
	_rig.add_child(_tail)
	MeshKit.add(_tail, MeshKit.ball(0.035, 8), coat, Vector3(0, 0.05, 0.03), Vector3(0.5, 0, 0), Vector3(1, 2.0, 0.6))
	animate(0.0)


func animate(delta: float) -> void:
	_time += delta
	_phase += delta * speed * 5.0 / maxf(scale.x, 0.2)
	var lying := pose == "lie"
	var ease_in := 1.0 if delta == 0.0 else 1.0 - exp(-delta * 6.0)
	var chew := sin(_time * 9.0) * 0.05
	# [neck pitch, head pitch relative to the neck]
	var aim: Array = {"graze": [-2.6, 1.4 + chew], "drink": [-2.05, 1.1 + chew], "eat": [-1.45, 0.95 + chew], "lie": [-0.9, 0.6]}.get(pose, [-0.7 + 0.05 * sin(_phase * 2.0), 0.45])
	_neck.rotation.x = lerpf(_neck.rotation.x, aim[0], ease_in)
	_head.rotation.x = lerpf(_head.rotation.x, aim[1], ease_in)
	_head.rotation.y = 0.12 * sin(_time * 0.7) if pose == "stand" else 0.0
	_rig.position.y = lerpf(_rig.position.y, -0.31 if lying else 0.0, ease_in)
	_tail.rotation.z = 0.5 * sin(_time * 16.0) * maxf(0.0, sin(_time * 0.9))
	for i in _legs.size():
		var goal := 0.0
		if lying:
			goal = -1.4 if i % 2 == 0 else 1.4 # folded under the body
		elif speed > 0.05:
			goal = sin(_phase + (PI if i in [1, 2] else 0.0)) * minf(0.25 + speed * 0.12, 0.55)
		_legs[i].rotation.x = lerpf(_legs[i].rotation.x, goal, ease_in if lying or speed <= 0.05 else 1.0)
