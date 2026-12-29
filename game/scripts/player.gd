class_name Player
extends Node3D
## First-person farmer, or third-person chicken when `avatar` is set.

const TOOLS := ["Hand", "Scratch grain", "Mealworms", "Peck ball"]
const STOCK := ["", "grain", "worms", "ball"]

var camera := Camera3D.new()
var tool := 0
var held: Chicken
var avatar: Chicken
var focus := {}
var yaw := 0.0
var pitch := -0.1
var look_speed := 0.0025
var _rise := 0.0
var _eye := 1.6
var _bob := 0.0
var _peck := 0.0


func _ready() -> void:
	camera.fov = 72
	camera.near = 0.04
	camera.far = 260
	add_child(camera)
	camera.make_current()


func offering() -> bool:
	return tool == 2 and avatar == null and Game.stock.worms > 0


func direction() -> Vector3:
	return Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))


func _unhandled_input(event: InputEvent) -> void:
	if Game.ui.busy():
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * look_speed
		pitch = clampf(pitch - event.relative.y * look_speed, -1.5, 1.4)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if avatar:
				peck()
			else:
				use_tool()
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			tool = posmod(tool - 1, 4)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			tool = posmod(tool + 1, 4)
	elif event.is_action_pressed("become"):
		if avatar:
			stop_being()
		else:
			be_nearest()
	elif event.is_action_pressed("use"):
		if avatar:
			peck()
		else:
			interact()
	elif event.is_action_pressed("carry"):
		if avatar:
			if avatar.female:
				avatar.cry("cluck2" if avatar.stage() == "adult" else "peep", 2.0)
			elif avatar.stage() == "adult":
				avatar.cry("crow", 4.0, 90.0)
				avatar.model.pose = "crow"
				_peck = 3.0
			else:
				avatar.cry("peep", 2.0)
		else:
			carry()
	else:
		for i in 4:
			if event.is_action_pressed("tool%d" % (i + 1)):
				tool = i


func _process(delta: float) -> void:
	var wish := Vector3.ZERO
	var run := false
	if not Game.ui.busy():
		var axis := Input.get_vector("left", "right", "forward", "back")
		wish = Vector3(axis.x, 0, axis.y).rotated(Vector3.UP, yaw)
		run = Input.is_action_pressed("run")
	if avatar:
		_be_chicken(delta, wish, run)
		return
	if wish.length() > 0.0:
		var test := func(p: Vector3) -> bool: return not Game.world.blocked(p, 0.28)
		var moved := Game.world.slide(position, wish * (6.2 if run else 3.4) * delta, test)
		_bob += position.distance_to(moved)
		position.x = moved.x
		position.z = moved.z
	var ground := Game.world.floor_y(position)
	var busy: bool = Game.ui.busy()
	if not busy and Input.is_action_just_pressed("jump") and position.y <= ground + 0.03:
		_rise = 4.0
	_rise -= 11.0 * delta
	if _rise <= 0.0 and position.y + _rise * delta <= ground + 0.02:
		position.y = lerpf(position.y, ground, 1.0 - exp(-delta * 18.0))
		_rise = 0.0
	else:
		position.y += _rise * delta
	_eye = lerpf(_eye, 0.65 if not busy and Input.is_action_pressed("crouch") else 1.6, 1.0 - exp(-delta * 10.0))
	camera.position = Vector3(0, _eye + sin(_bob * 3.6) * 0.022, 0)
	camera.rotation = Vector3(pitch, yaw, 0)
	if held:
		held.position = camera.global_position + direction() * 0.75 + Vector3(0, -0.52, 0)
		held.rotation.y = yaw + PI / 2
	_find_focus()


func _find_focus() -> void:
	focus = {}
	var eye := camera.global_position
	var dir := direction()
	var best := 3.6
	for c in Game.chickens:
		if c != held:
			var t := _hit(eye, dir, c.position + Vector3.UP * 0.28, 0.32)
			if t < best:
				best = t
				focus = {"id": "chicken", "bird": c}
	for g in Game.goats:
		var size: float = g.model.scale.x
		var t := _hit(eye, dir, g.position + Vector3.UP * 0.65 * size, maxf(0.5 * size, 0.3))
		if t < best:
			best = t
			focus = {"id": "goat", "goat": g}
	for ball in Game.balls:
		var t := _hit(eye, dir, ball.position, 0.25)
		if t < best:
			best = t
			focus = {"id": "ball", "ball": ball}
	for spot in Game.world.spots:
		var t := _hit(eye, dir, spot.pos, spot.r)
		if t < best:
			best = t
			focus = spot


func _hit(eye: Vector3, dir: Vector3, p: Vector3, r: float) -> float:
	var rel := p - eye
	var along := rel.dot(dir)
	return along if along > 0.0 and (rel - dir * along).length() < r else INF


func prompt() -> String:
	if avatar:
		return _chicken_prompt()
	if held:
		return "Holding %s    [Q] put down" % held.title
	match focus.get("id", ""):
		"chicken":
			var c: Chicken = focus.bird
			var act := "[Click] pet"
			if tool == 2:
				act = "[Click] give mealworm"
			return "%s   %s, %s\n%s   [E] details   [Q] pick up   [V] play as" % [c.title, Breeds.title(c.dna), c.DOING[c.state], act]
		"goat":
			var g: Goat = focus.goat
			return "%s   %s, %s\n%s   [E] details" % [g.title, GoatBreeds.title(g.dna), g.DOING[g.state], {0: "[Click] pet", 1: "[Click] feed a handful of grain"}.get(tool, "[1] pet   [2] feed grain")]
		"ball": return "[E] pick up ball"
		"hay": return "Hay rack %d%%\n[E] fill" % roundi(Game.hay / Game.HAY_MAX * 100)
		"feeder": return "Feeder %d%%\n[E] fill" % roundi(Game.feeder / Game.store_max() * 100)
		"water": return "Waterer %d%%    Can %d/%d\n[E] pour" % [roundi(Game.water / Game.store_max() * 100), Game.stock.can, Game.CAN_MAX]
		"pump": return "[E] refill watering can"
		"incubator": return "Incubator %d/%d\n[E] open" % [Game.incubator.size(), Game.INCUBATORS[Game.incubator_level].cap]
		"market": return "[E] open the market"
		"site":
			var site: Dictionary = World.SITES[focus.site]
			return "Coop site: %s, room for %d more birds\n[E] build for $%d" % [site.name, Game.COOPS[0].cap, site.cost]
		"house": return "[E] go to bed" if Game.is_bedtime() else "[E] rest for 3 hours"
		"nest":
			var nest: Dictionary = Game.nests[focus.index]
			if nest.eggs.is_empty():
				return "Empty nest"
			var fertile: int = nest.eggs.filter(func(e): return e.fertile).size()
			return "%d egg%s, %d fertile%s\n[E] gather   [Q] %s" % [nest.eggs.size(), "" if nest.eggs.size() == 1 else "s", fertile, " (hatching under a hen)" if nest.brood else "", "stop hatching" if nest.brood else "let a hen hatch them"]
	return ""


func interact() -> void:
	match focus.get("id", ""):
		"chicken": Game.ui.open("flock", focus.bird)
		"goat": Game.ui.open("flock", focus.goat)
		"hay": Game.fill_hay()
		"ball":
			focus.ball.queue_free()
			Game.stock.ball += 1
			Sfx.play("pop")
		"feeder": Game.fill_feeder()
		"water": Game.fill_water()
		"pump":
			Game.stock.can = Game.CAN_MAX
			Sfx.play("pour")
			Game.say("Watering can refilled")
		"incubator": Game.ui.open("eggs")
		"market": Game.ui.open("market")
		"house": Game.main.sleep(Game.is_bedtime())
		"nest": Game.gather(focus.index)
		"site": Game.build_coop(focus.site)


func carry() -> void:
	if held:
		var spot := Game.world.nearest_open(position + Vector3(direction().x, 0, direction().z).normalized() * 0.9)
		held.position = Vector3(spot.x, Game.world.floor_y(spot), spot.z)
		held.state = Chicken.IDLE
		held = null
	elif focus.get("id", "") == "nest":
		Game.toggle_set(focus.index)
	elif focus.get("id", "") == "chicken":
		pick_up(focus.bird)


func pick_up(c: Chicken) -> void:
	if held or avatar:
		return
	if c.state == Chicken.BROOD:
		Game.say("%s is sitting on eggs. Best leave her be." % c.title)
		return
	Game.world.release_roost(c)
	held = c
	c._hop = 1.0
	c.state = Chicken.HELD
	c.bond = minf(c.bond + 2.0, 100.0)
	c.cry("cluck2")


func use_tool() -> void:
	var dir := direction()
	if tool > 0 and Game.stock[STOCK[tool]] < 1:
		Game.say("You're out of %s. Buy more at the market stand." % TOOLS[tool].to_lower())
		return
	match tool:
		0:
			if held:
				held.pet()
			elif focus.get("id", "") == "chicken":
				focus.bird.pet()
			elif focus.get("id", "") == "goat":
				focus.goat.pet()
		1:
			if focus.get("id", "") == "goat":
				Game.stock.grain -= 1
				focus.goat.treat()
				return
			var spot := position + Vector3(dir.x, 0, dir.z).normalized() * clampf(1.6 / maxf(-dir.y, 0.25), 1.2, 5.0)
			spot = Game.world.nearest_open(spot)
			var patch := GrainPatch.new()
			patch.position = Vector3(spot.x, Game.world.floor_y(spot), spot.z)
			Game.main.add_child(patch)
			Game.stock.grain -= 1
			Sfx.play("scatter")
		2:
			if focus.get("id", "") == "chicken" and focus.bird.state != Chicken.ROOST:
				Game.stock.worms -= 1
				focus.bird.treat()
		3:
			var ball := PeckBall.new()
			ball.position = camera.global_position + dir * 0.4
			ball.velocity = dir * 6.5 + Vector3.UP * 1.5
			Game.main.add_child(ball)
			Game.stock.ball -= 1


# --- being a chicken ---------------------------------------------------------

func be(c: Chicken) -> void:
	if held:
		carry()
	if avatar:
		stop_being()
	if c.state == Chicken.BROOD:
		Game.say("%s is busy sitting on eggs" % c.title)
		return
	if c.state in [Chicken.ROOST, Chicken.NEST] or c._hop < 1.0:
		Game.world.release_roost(c)
		var spot := Game.world.nearest_open(Vector3(c.position.x, 0, c.position.z))
		c.position = Vector3(spot.x, Game.world.floor_y(spot), spot.z)
		c._hop = 1.0
	avatar = c
	c.state = Chicken.AVATAR
	c.model.pose = "walk"
	yaw = c.rotation.y
	pitch = -0.25
	focus = {}
	Game.say("You are now %s! Press V to be the farmer again." % c.title)
	c.cry("cluck2")


func be_nearest() -> void:
	if focus.get("id", "") == "chicken":
		be(focus.bird)
		return
	var best: Chicken
	for c in Game.chickens:
		if c != held and c.state != Chicken.BROOD and (best == null or c.position.distance_to(position) < best.position.distance_to(position)):
			best = c
	if best:
		be(best)
	else:
		Game.say("You need a chicken first")


func stop_being() -> void:
	if avatar == null:
		return
	var c := avatar
	avatar = null
	c.state = Chicken.IDLE
	c._path.clear()
	c._timer = 1.0
	var back := c.position + Vector3(sin(yaw), 0, cos(yaw)) * 1.6
	if Game.world.blocked(back, 0.3):
		back = Game.world.nearest_open(back)
	position = Vector3(back.x, Game.world.floor_y(back), back.z)
	pitch = -0.4


func _be_chicken(delta: float, wish: Vector3, run: bool) -> void:
	_peck -= delta
	if _peck <= 0.0 and avatar.model.pose != "walk":
		avatar.model.pose = "walk"
	if _peck > 0.0:
		wish = Vector3.ZERO
	avatar.steer(delta, wish, run, not Game.ui.busy() and Input.is_action_just_pressed("jump"))
	position = avatar.position
	var inside := Game.world.in_coop(avatar.position)
	var top := 0.75 * avatar.model.scale.x if avatar.stage() != "chick" else 0.3
	var eye := avatar.position + Vector3.UP * top
	var at := eye
	var reach := (1.0 if inside else 1.9) * clampf(avatar.model.scale.x, 0.6, 1.3)
	for i in 10: # pull the camera in when a wall is behind the bird
		var p := eye - direction() * reach * (i + 1) / 10.0
		if Game.world.blocked(p, 0.06) or p.y < Game.world.floor_y(p) + 0.08:
			break
		at = p
	camera.global_position = at
	camera.rotation = Vector3(pitch, yaw, 0)


func chicken_target() -> Dictionary:
	var c := avatar
	var world := Game.world
	for bug in Game.bugs:
		if bug.reachable() and Vector2(bug.position.x - c.position.x, bug.position.z - c.position.z).length() < 0.65:
			return {"id": "bug", "bug": bug}
	for patch in Game.patches:
		if patch.position.distance_to(c.position) < 0.9:
			return {"id": "grain", "patch": patch}
	for ball in Game.balls:
		if ball.position.distance_to(c.position) < 0.7:
			return {"id": "ball", "ball": ball}
	if c.position.distance_to(world.nearest_feeder(c.position)) < 1.1:
		return {"id": "feeder"}
	if c.position.distance_to(world.nearest_water(c.position)) < 1.1:
		return {"id": "water"}
	var coop := world.coop_at(c.position)
	if coop:
		if c.female and c.lay >= 1.0 and c._free_nest() >= 0 and c.position.x > coop.position.x + coop.width * 0.5 - 1.6:
			return {"id": "nest"}
		if Game.hour >= 18.0 or Game.hour < 5.8:
			return {"id": "roost"}
	if c.species() == "duck" and World.in_pond(c.position):
		return {"id": "dabble"}
	for hen in Game.chickens:
		if hen != c and hen.position.distance_to(c.position) < 0.9 and c.can_court(hen) and hen.sire_days < 1.0:
			return {"id": "court", "hen": hen}
	return {}


func _chicken_prompt() -> String:
	var c := avatar
	var line := "%s   food %d   water %d   happy %d" % [c.title, c.food, c.water, c.happy]
	var act: String = {"bug": "[E] snatch the bug!", "grain": "[E] eat scratch grain", "ball": "[E] kick the ball", "feeder": "[E] eat", "water": "[E] drink", "nest": "[E] lay your egg", "roost": "[E] roost until morning", "court": "[E] dance for the hen", "dabble": "[E] dabble for pondweed"}.get(chicken_target().get("id", ""), "[E] scratch and peck")
	if Game.hour >= 18.5 and not Game.world.in_coop(c.position):
		act = "It's getting dark. Get back to the coop!"
	elif c.female and c.lay >= 1.0:
		act += "    (an egg is ready: find a nest box)"
	return "%s\n%s   [Q] %s   [V] be the farmer" % [line, act, {"duck": "quack", "guinea": "call", "turkey": "cluck" if c.female else "gobble"}.get(c.species(), "cluck" if c.female else "crow")]


func peck() -> void:
	if _peck > 0.0:
		return
	var c := avatar
	var target := chicken_target()
	c.model.pose = "peck"
	_peck = 0.55
	match target.get("id", ""):
		"bug": c.eat_bug(target.bug)
		"grain":
			if target.patch.take():
				c.food = minf(c.food + 9.0, 100.0)
		"ball":
			var flat: Vector3 = target.ball.position - c.position
			flat.y = 0
			c.kick(target.ball, flat)
		"feeder":
			var bite := minf(2.0, Game.feeder)
			Game.feeder -= bite
			c.food = minf(c.food + bite * 8.0, 100.0)
		"water":
			c.model.pose = "drink"
			_peck = 1.2
			var sip := minf(1.5, Game.water)
			Game.water -= sip
			c.water = minf(c.water + sip * 12.0, 100.0)
		"nest":
			c.model.pose = "sit"
			_peck = 1.5
			c._lay_in(c._free_nest())
			c.cry("cackle", 2.0)
			Game.say("You laid an egg!")
		"roost": Game.main.sleep(true)
		"dabble":
			c.food = minf(c.food + 3.0, 100.0)
			c.water = 100.0
			c.happy = minf(c.happy + 1.0, 100.0)
			Sfx.play_at("pour", c.position, 1.6, -10.0)
		"court":
			c.model.pose = "court"
			_peck = 1.8
			target.hen.receive(c)
			Game.main.hearts(target.hen.position + Vector3.UP * 0.6, 4)
			Game.say("%s is smitten. Her next eggs will be fertile." % target.hen.title)
		_:
			c.food = minf(c.food + 0.4, 100.0)
			Sfx.play_at("step", c.position, 1.4, -6.0)
