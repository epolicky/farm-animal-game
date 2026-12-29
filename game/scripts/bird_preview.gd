class_name BirdPreview
extends SubViewportContainer
## Slowly turning 3D portrait of a bird or goat.

var _model: Node3D
var _view := SubViewport.new()


func _init(dna: Dictionary, female: bool, stage: String, size_px: Vector2) -> void:
	custom_minimum_size = size_px
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	add_child(_view)
	var cam := Camera3D.new()
	cam.fov = 30
	cam.position = Vector3(0, 0.5, 1.75) if stage != "chick" else Vector3(0, 0.25, 0.75)
	cam.rotation.x = -0.1
	_view.add_child(cam)
	var key := DirectionalLight3D.new()
	key.rotation = Vector3(-0.7, 0.6, 0)
	key.light_energy = 1.2
	_view.add_child(key)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#e8e2d4")
	env.environment.ambient_light_energy = 0.6
	_view.add_child(env)
	var goat: bool = dna.get("species", "") == "goat"
	_model = GoatModel.new() if goat else ChickenModel.new()
	if goat:
		_model.scale = Vector3.ONE * (0.6 if stage != "kid" else 0.5)
	_view.add_child(_model)
	_model.build(dna, female, stage)
	_model.rotation.y = 0.9


func _process(delta: float) -> void:
	_model.rotation.y += delta * 0.5
	_model.animate(delta)
