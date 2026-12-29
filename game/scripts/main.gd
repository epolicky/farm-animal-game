extends Node3D

var env := Environment.new()
var sky := ShaderMaterial.new()
var sun := DirectionalLight3D.new()
var moon := DirectionalLight3D.new()
var rain := GPUParticles3D.new()
var started := false
var _spawn := 0.0
var _saved_day := 1
var _sleeping := false


func _ready() -> void:
	Game.main = self
	get_tree().auto_accept_quit = false
	_build_sky()
	Game.world = World.new()
	add_child(Game.world)
	Game.player = Player.new()
	Game.player.position = Vector3(-9, 0, 5)
	Game.player.yaw = 0.35
	add_child(Game.player)
	var layer := CanvasLayer.new()
	add_child(layer)
	Game.ui = preload("res://scripts/ui.gd").new()
	layer.add_child(Game.ui)
	new_farm()
	var args := OS.get_cmdline_user_args()
	if "--test" in args or "--shots" in args:
		Game.persist = false
		started = true
		var runner: Node = load("res://tests/runner.gd").new()
		add_child(runner)
	else:
		started = false
		Game.ui.open("title")


func _build_sky() -> void:
	var s := Sky.new()
	sky.shader = preload("res://shaders/sky.gdshader")
	s.radiance_size = Sky.RADIANCE_SIZE_128
	s.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	s.sky_material = sky
	env.background_mode = Environment.BG_SKY
	env.sky = s
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	env.ssao_radius = 0.6
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.fog_enabled = true
	env.fog_density = 0.0022
	env.fog_sky_affect = 0.0
	var node := WorldEnvironment.new()
	node.environment = env
	add_child(node)
	for l in [sun, moon]:
		l.shadow_enabled = true
		l.directional_shadow_max_distance = 40.0
		l.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		add_child(l)
	moon.light_color = Color("#8fa8e0")
	moon.rotation = Vector3(-0.9, 2.4, 0)
	var drop := BoxMesh.new()
	drop.size = Vector3(0.008, 0.35, 0.008)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.75, 0.83, 0.95, 0.35)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop.material = mat
	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(14, 0.5, 14)
	proc.direction = Vector3.DOWN
	proc.spread = 1.0
	proc.initial_velocity_min = 11.0
	proc.initial_velocity_max = 13.0
	rain.process_material = proc
	rain.draw_pass_1 = drop
	rain.amount = 1400
	rain.lifetime = 0.8
	rain.emitting = false
	rain.visibility_aabb = AABB(Vector3(-16, -14, -16), Vector3(32, 20, 32))
	add_child(rain)


func clear_farm() -> void:
	Game.player.stop_being()
	Game.player.held = null
	for c in Game.chickens:
		c.queue_free()
	Game.chickens.clear()
	for g in Game.goats:
		g.queue_free()
	Game.goats.clear()
	for list in [Game.bugs, Game.patches, Game.balls, Game.predators]:
		for n in list.duplicate():
			n.queue_free()
		list.clear()


func new_farm() -> void:
	clear_farm()
	Game.reset()
	Game.world.sync()
	var near := Vector3(-12, 0, 0)
	for setup in [["rhode_island_red", true], ["plymouth_rock", true], ["rhode_island_red", false]]:
		Game.add_chicken(Breeds.make(setup[0], 0), setup[1], Game.ADULT_DAYS + 2.0, Game.world.random_open(near, 3.0))
	_saved_day = 1


func load_farm(data: Dictionary) -> void:
	clear_farm()
	Game.reset()
	Game.apply_save(data)
	Game.world.sync()
	for d in data.flock:
		var c := Chicken.from_dict(d)
		Game.place_chicken(c, Vector3.ZERO)
		c.lay = d.lay
		c.settle()
	for d in data.get("herd", []):
		var g := Goat.from_dict(d)
		Game.place_goat(g, Vector3.ZERO)
		g.settle()
	_saved_day = Game.day


func start() -> void:
	started = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if started:
			Game.save_game()
		get_tree().quit()


func _process(delta: float) -> void:
	if started and not _sleeping:
		Game.advance(delta * Game.HOURS_PER_SEC)
		if Game.day != _saved_day and Game.hour > 6.0:
			_saved_day = Game.day
			Game.save_game()
		if Game.player.avatar and (Game.hour >= 20.75 or Game.hour < 5.0):
			Game.say("Too dark to be out. You hurry back to the roost.")
			sleep(true)
	_light(delta)
	_bugs(delta)


func _light(delta: float) -> void:
	var day := Game.daylight()
	var rise := Game.sun_height()
	# The sun comes up in the east at 6:00 and sets in the west at 20:00.
	var turn := lerpf(1.9, -1.4, (Game.hour - 6.0) / 14.0)
	sun.rotation = Vector3(-maxf(rise, 0.035), turn, 0)
	var golden := exp(-pow((rise - 0.03) / 0.24, 2.0)) * (0.3 if Game.raining else 1.0)
	sun.light_energy = 1.4 * smoothstep(-0.03, 0.22, rise) * (0.45 if Game.raining else 1.0)
	sun.visible = sun.light_energy > 0.01
	sun.light_color = Color("#fff3df").lerp(Color("#ff8a45"), golden)
	moon.light_energy = 0.28 * (1.0 - day)
	moon.visible = day < 0.6
	var top := Color("#070b1c").lerp(Color("#3f78b8"), day).lerp(Color("#4a5488"), golden * 0.45)
	var horizon := Color("#141c36").lerp(Color("#bfd6e4"), day)
	if Game.raining:
		top = top.lerp(Color("#6d7680") * day, 0.75)
		horizon = horizon.lerp(Color("#98a0a6") * day, 0.75)
	sky.set_shader_parameter("top", top)
	sky.set_shader_parameter("horizon", horizon)
	sky.set_shader_parameter("glow", Color("#ff7a2a"))
	sky.set_shader_parameter("ground", Color("#39402c") * lerpf(0.12, 1.0, day))
	sky.set_shader_parameter("sun_dir", Basis.from_euler(Vector3(-rise, turn, 0)).z)
	sky.set_shader_parameter("moon_dir", moon.basis.z)
	sky.set_shader_parameter("golden", golden)
	sky.set_shader_parameter("night", 1.0 - day)
	sky.set_shader_parameter("overcast", 1.0 if Game.raining else 0.0)
	env.fog_light_color = horizon.lerp(Color("#e08a62"), golden * 0.6)
	env.fog_light_energy = lerpf(0.4, 0.9, day)
	env.ambient_light_energy = lerpf(0.7, 1.0, day)
	rain.emitting = Game.raining and not Game.world.in_coop(Game.player.position)
	rain.global_position = Game.player.camera.global_position + Vector3.UP * 7.0
	Game.world.update(delta, 1.0 - day)
	Sfx.ambience(day, Game.raining, delta)


func _bugs(delta: float) -> void:
	_spawn -= delta
	if _spawn > 0.0:
		return
	_spawn = 0.5
	var reach := Game.world.half - 10.0
	if Game.bugs.size() < 60 + 35 * Game.land:
		var kind := BugTypes.pick(Game.hour, Game.raining)
		var bug := Bug.new()
		bug.setup(kind, Game.world.random_open(Vector3(randf_range(-reach, reach), 0, randf_range(-reach, reach)), 6.0))
		add_child(bug)
		Game.bugs.append(bug)
	for bug in Game.bugs.duplicate():
		if not BugTypes.active(bug.kind, Game.hour) and not Game.raining and randf() < 0.05:
			Game.bugs.erase(bug)
			bug.queue_free()


func sleep(all_night: bool) -> void:
	if _sleeping:
		return
	_sleeping = true
	await Game.ui.fade(true)
	Game.skip(fposmod(6.0 - Game.hour, 24.0) if all_night else 3.0)
	if Game.player.avatar:
		var c := Game.player.avatar
		var spot := Game.world.random_open(Game.world.door_point(), 1.0)
		c.position = Vector3(spot.x, Game.world.floor_y(spot), spot.z)
		c.model.pose = "walk"
	_sleeping = false
	await Game.ui.fade(false)
	if all_night:
		for c in Game.chickens:
			if c.is_rooster():
				c.cry("crow", 4.0, 90.0)
				break


func send_predator(kind: String, defended: bool) -> Predator:
	var homes := {}
	for c in Game.chickens:
		homes[c.home] = true
	var coop: Coop = Game.world.coops[mini(homes.keys().pick_random(), Game.world.coops.size() - 1)]
	var edge := Game.world.half - 3.0
	var from := Vector3(-edge if coop.position.x < 0 else edge, 0, clampf(coop.position.z + randf_range(5, 22), -edge, edge))
	var beast := Predator.new()
	add_child(beast)
	beast.position = Game.world.nearest_open(from)
	beast.setup(kind, coop, defended)
	beast.begin()
	return beast


func hearts(where: Vector3, count: int) -> void:
	for i in count:
		var h := Node3D.new()
		var mat := MeshKit.paint("#ff5a78", 0.5, 0.6)
		for side in [-1.0, 1.0]:
			MeshKit.add(h, MeshKit.ball(0.03, 10), mat, Vector3(side * 0.02, 0.018, 0))
		MeshKit.add(h, MeshKit.rod(0.0, 0.045, 0.07, 10), mat, Vector3(0, -0.022, 0), Vector3.ZERO, Vector3(1, 1, 0.6))
		add_child(h)
		h.global_position = where + Vector3(randf_range(-0.2, 0.2), randf_range(-0.1, 0.1), randf_range(-0.2, 0.2))
		h.scale = Vector3.ONE * 0.2
		var tw := h.create_tween()
		tw.tween_property(h, "scale", Vector3.ONE, 0.2)
		tw.parallel().tween_property(h, "position:y", h.position.y + 0.6, 1.3)
		tw.tween_property(h, "scale", Vector3.ONE * 0.01, 0.25)
		tw.tween_callback(h.queue_free)


func feather_puff(where: Vector3, color: Color) -> void:
	Sfx.play_at("flap", where, 0.8, 0.0)
	for i in 18:
		var f := MeshKit.add(self, MeshKit.ball(0.05, 8), MeshKit.paint(color, 0.9), Vector3.ZERO, Vector3(randf() * TAU, randf() * TAU, 0), Vector3(0.35, 0.08, 1.0))
		f.global_position = where
		var tw := f.create_tween()
		tw.tween_property(f, "position", where + Vector3(randf_range(-0.8, 0.8), randf_range(0.2, 0.9), randf_range(-0.8, 0.8)), 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(f, "position:y", where.y - 0.28, randf_range(1.2, 2.2))
		tw.parallel().tween_property(f, "rotation:z", randf_range(-5, 5), 1.5)
		tw.tween_callback(f.queue_free)
