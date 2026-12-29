class_name PeckBall
extends Node3D

const RADIUS := 0.11
var velocity := Vector3.ZERO


func _ready() -> void:
	MeshKit.add(self, MeshKit.ball(RADIUS, 16), MeshKit.paint("#e2483d", 0.35))
	for a in 3:
		var ring := TorusMesh.new()
		ring.inner_radius = RADIUS * 0.93
		ring.outer_radius = RADIUS * 1.03
		MeshKit.add(self, ring, MeshKit.paint("#ffe9a8", 0.4), Vector3.ZERO, Vector3(a * PI / 3, 0, a * PI / 3))
	Game.balls.append(self)


func _exit_tree() -> void:
	Game.balls.erase(self)


func _process(delta: float) -> void:
	velocity.y -= 9.8 * delta
	var next := position + velocity * delta
	if not Game.world.is_open(next):
		velocity.x *= -0.6
		velocity.z *= -0.6
		next = position + Vector3(0, velocity.y * delta, 0)
	var ground := Game.world.floor_y(next) + RADIUS
	if next.y <= ground:
		next.y = ground
		velocity.y = -velocity.y * 0.45 if velocity.y < -0.8 else 0.0
		velocity.x *= exp(-delta * 1.1)
		velocity.z *= exp(-delta * 1.1)
	var flat := Vector3(next.x - position.x, 0, next.z - position.z)
	if flat.length() > 0.0005:
		global_rotate(Vector3.UP.cross(flat).normalized(), flat.length() / RADIUS)
	position = next
