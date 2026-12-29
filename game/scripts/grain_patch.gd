class_name GrainPatch
extends Node3D

var left := 14


func _ready() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = MeshKit.ball(0.011, 6)
	mm.instance_count = 90
	for i in 90:
		var p := Vector3(randfn(0, 0.42), 0, randfn(0, 0.42))
		p.y = Game.world.floor_y(global_position + p) - global_position.y + 0.012
		mm.set_instance_transform(i, Transform3D(Basis(), p))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = MeshKit.paint("#e3b04b", 0.6)
	add_child(node)
	Game.patches.append(self)


func take() -> bool:
	if left <= 0:
		return false
	left -= 1
	var node := get_child(0) as MultiMeshInstance3D
	node.multimesh.visible_instance_count = int(90 * left / 14.0)
	if left <= 0:
		Game.patches.erase(self)
		queue_free()
	return true


func _exit_tree() -> void:
	Game.patches.erase(self)
