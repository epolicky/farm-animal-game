class_name Goat
extends Node3D
## One goat: needs, growth, pregnancy and behaviour.

enum { IDLE, WALK, GRAZE, EAT, DRINK, COURT, BED, SLEEP }

const DOING := ["resting", "strolling", "grazing", "eating hay", "drinking", "courting", "heading to the goat shed", "asleep in the shed"]
const KID_DAYS := 2.0
const ADULT_DAYS := 5.0
const PREGNANT_HOURS := 72.0
const REST_DAYS := 2.0
const ANY_BUCK := 0
const NO_BUCK := -1

var id := 0
var title := ""
var dna: Dictionary
var female := true
var age := 0.0
var food := 80.0
var water := 80.0
var happy := 60.0
var health := 100.0
var bond := 0.0
var mate := ANY_BUCK # a doe's chosen buck: an id, ANY_BUCK or NO_BUCK
var sire: Dictionary = {} # father of the kids a pregnant doe is carrying
var due := 0.0 # hours until she gives birth
var rest := 0.0 # days before a doe can be bred again
var mother := 0 # id of the doe a kid follows
var bed := 0 # sleeping spot in the shed

var state := IDLE
var model := GoatModel.new()
var _stage := ""
var _path: Array[Vector3] = []
var _timer := 0.0
var _think := randf() * 0.4
var _arrived := false
var _doe: Goat
var _late := randf() * 0.4
var _voice := randf_range(6.0, 30.0)


func _ready() -> void:
	add_child(model)
	_check_stage()


# --- life --------------------------------------------------------------------

func stage() -> String:
	return "kid" if age < KID_DAYS else ("young" if age < ADULT_DAYS else "adult")


func kind_name() -> String:
	return {"kid": ["Doe kid", "Buck kid"], "young": ["Doeling", "Buckling"], "adult": ["Doe", "Buck"]}[stage()][0 if female else 1]


func pregnant() -> bool:
	return not sire.is_empty()


func weight() -> float:
	return (dna.doe if female else dna.buck) * dna.genes.size * clampf(0.07 + 0.93 * age / ADULT_DAYS, 0.07, 1.0)


func condition() -> float:
	return clampf(minf(minf(food, water), 60.0) / 60.0 * 0.5 + happy * 0.003 + health * 0.002, 0.0, 1.0)


func value() -> float:
	var grown: float = {"kid": 0.3, "young": 0.55, "adult": 0.8}[stage()]
	return maxf(10.0, dna.price * pow(GoatBreeds.score(dna), 2.0) * grown * (0.5 + 0.5 * condition()))


func _check_stage() -> void:
	var now := stage()
	if now != _stage:
		_stage = now
		model.build(dna, female, now)
	var full: float = (dna.doe if female else dna.buck) * dna.genes.size
	model.scale = Vector3.ONE * pow(full / 135.0, 0.33) * lerpf(0.42, 1.0, minf(age / ADULT_DAYS, 1.0))


func live(hours: float) -> void:
	var calm := 0.4 if state == SLEEP else 1.0
	age += hours / 24.0
	food = maxf(food - hours * 2.6 * calm * (1.3 if pregnant() else 1.0), 0.0)
	water = maxf(water - hours * 3.0 * calm, 0.0)
	var goal := 45.0 + (15.0 if food > 30 else -25.0) + (15.0 if water > 30 else -25.0) + bond * 0.2
	happy = move_toward(happy, clampf(goal, 0, 100), hours * 2.0)
	var ailing := food <= 0.0 or water <= 0.0
	health = clampf(health + hours * (-3.0 / dna.genes.hardy if ailing else 2.0), 5.0, 100.0)
	rest = maxf(rest - hours / 24.0, 0.0)
	if pregnant():
		due = maxf(due - hours, 0.0)
		if due <= 0.0 and Game.goats.size() < Game.GOAT_CAP: # waits for space in the shed
			_give_birth()
	_check_stage()


func can_court(doe: Goat) -> bool:
	## A doe must be grown, rested and well fed to breed.
	if female or stage() != "adult" or not doe.female or doe.stage() != "adult":
		return false
	return not doe.pregnant() and doe.rest <= 0.0 and doe.food > 30.0 and doe.health > 40.0 and (doe.mate == ANY_BUCK or doe.mate == id)


func receive(buck: Goat) -> void:
	sire = buck.dna.duplicate(true)
	due = PREGNANT_HOURS
	Game.say("%s is expecting! Kids are due in %d days." % [title, roundi(due / 24.0)])


func _give_birth() -> void:
	var count := 2 if randf() < 0.4 * dna.genes.twins else 1
	count = mini(count, Game.GOAT_CAP - Game.goats.size())
	var names := []
	for i in count:
		var kid := Game.add_goat(GoatBreeds.cross(dna, sire), randf() < 0.5, 0.0, Game.world.nearest_open(position + Vector3(0.6 - 1.2 * i, 0, 0.6)))
		kid.mother = id
		names.append(kid.title)
		if state == SLEEP:
			kid.settle()
	sire = {}
	rest = REST_DAYS
	Game.stats.kids = int(Game.stats.get("kids", 0)) + count
	Sfx.play_at("hatch", position, 1.0, 0.0)
	Game.say("%s had %s: %s!" % [title, "twins" if count == 2 else "a kid", " and ".join(names)])


func quick_day() -> void:
	## Stand-in for daytime behaviour while time is skipped.
	if Game.is_bedtime():
		return
	if food < 45.0:
		if Game.hay >= 6.0:
			Game.hay -= 6.0
			food += 48.0
		else:
			food += 1.0
	if water < 45.0 and Game.water >= 5.0:
		Game.water -= 5.0
		water += 50.0
	if female:
		for buck in Game.goats:
			if buck.can_court(self):
				receive(buck)
				break


func settle() -> void:
	## Snap to a sensible place for the current hour.
	_path.clear()
	_timer = 0.0
	if Game.is_bedtime():
		state = SLEEP
		position = Game.world.goat_bed(bed)
		rotation.y = PI + (bed % 3 - 1) * 0.3
	else:
		state = IDLE
		position = Game.world.random_open(World.SHED + Vector3(0, 0, 6), 3.5)
	position.y = Game.world.floor_y(position)


func to_dict() -> Dictionary:
	return {"id": id, "title": title, "dna": dna, "female": female, "age": age, "food": food, "water": water, "happy": happy, "health": health, "bond": bond, "mate": mate, "sire": sire, "due": due, "rest": rest, "mother": mother, "bed": bed}


static func from_dict(d: Dictionary) -> Goat:
	var g := Goat.new()
	for key in d:
		g.set(key, d[key])
	return g


func pet() -> void:
	bond = minf(bond + 4.0, 100.0)
	happy = minf(happy + 5.0, 100.0)
	Game.main.hearts(position + Vector3.UP * model.scale.x * 1.2, 3)
	bleat()


func treat() -> void:
	## A handful of grain from the farmer.
	food = minf(food + 10.0, 100.0)
	bond = minf(bond + 7.0, 100.0)
	happy = minf(happy + 7.0, 100.0)
	Game.main.hearts(position + Vector3.UP * model.scale.x * 1.2, 5)
	bleat()


func bleat(db := -4.0) -> void:
	Sfx.play_at("bleat", position + Vector3.UP * 0.6, randf_range(0.92, 1.08) * pow(135.0 / maxf(weight(), 10.0), 0.2), db, 26.0)


# --- behaviour ---------------------------------------------------------------

func _process(delta: float) -> void:
	live(delta * Game.HOURS_PER_SEC)
	_voice -= delta
	if _voice <= 0.0:
		_voice = randf_range(12.0, 45.0)
		if state != SLEEP:
			bleat(-9.0)
	# Like the birds, no goat is left outside after dark.
	if (Game.hour >= 20.75 or Game.hour < 5.0) and state != SLEEP:
		settle()
	_timer -= delta
	_think -= delta
	if _think <= 0.0:
		_think = randf_range(0.3, 0.5)
		_decide()
	_act(delta)
	position.y = Game.world.floor_y(position)
	model.animate(delta)


func _go(new_state: int, to: Vector3, limit := 40.0) -> void:
	state = new_state
	_path = Game.world.route(position, to)
	_timer = limit
	_arrived = false


func _step(delta: float, pace: float) -> bool:
	## Walks along the path. Returns true on arrival.
	if _path.is_empty():
		model.speed = 0.0
		return true
	var flat := _path[0] - position
	flat.y = 0
	if flat.length() <= pace * delta + 0.05:
		_path.pop_front()
	else:
		position += flat.normalized() * pace * delta
		_face(flat, delta)
	model.pose = "stand"
	model.speed = pace
	return false


func _face(flat: Vector3, delta: float) -> void:
	rotation.y = lerp_angle(rotation.y, atan2(-flat.x, -flat.z), 1.0 - exp(-delta * 7.0))


func _beside(station: Vector3) -> Vector3:
	return station + Vector3(randf_range(-0.7, 0.7), 0, [-1.05, 1.05].pick_random())


func _decide() -> void:
	var world := Game.world
	if state == SLEEP:
		if Game.hour >= 5.8 + _late and Game.hour < 18.9:
			_go(WALK, world.random_open(World.SHED + Vector3(0, 0, 7), 4.0))
		return
	# Goats far from the shed set off sooner, so they get in before dark.
	var trek := position.distance_to(World.SHED) / 2.0 * Game.HOURS_PER_SEC
	if Game.hour >= maxf(18.9 + _late - trek, 18.0) or Game.hour < 5.8:
		if state != BED:
			_go(BED, world.goat_bed(bed))
		return
	if state == BED:
		state = IDLE
	if state in [EAT, DRINK, COURT] and _timer > 0.0:
		return
	if water < 40.0 and Game.water > 1.0:
		_go(DRINK, _beside(World.TROUGH))
		return
	if food < 50.0 and Game.hay > 1.0:
		_go(EAT, _beside(World.HAY_RACK))
		return
	if not female and _stage == "adult" and Game.goats.size() < Game.GOAT_CAP and randf() < 0.2:
		for doe in Game.goats:
			if can_court(doe) and doe.state in [IDLE, WALK, GRAZE] and doe.position.distance_to(position) < 25.0:
				_doe = doe
				_go(COURT, doe.position, 20.0)
				return
	if _stage == "kid":
		for doe in Game.goats:
			if doe.id == mother and doe.position.distance_to(position) > 2.5 and doe.state != SLEEP:
				if state != WALK or _path.is_empty() or _path[-1].distance_to(doe.position) > 2.0:
					_go(WALK, world.random_open(doe.position, 1.2), 8.0)
				return
	if _timer > 0.0:
		return
	if randf() < 0.55:
		state = GRAZE
		_timer = randf_range(4.0, 9.0)
	elif randf() < 0.35:
		state = IDLE
		_timer = randf_range(2.0, 5.0)
	else: # wander, but not too far from home
		var center := position if position.distance_to(World.SHED) < 24.0 else position.lerp(World.SHED + Vector3(0, 0, 6), 0.6)
		_go(WALK, world.random_open(center, 8.0), 25.0)


func _act(delta: float) -> void:
	var pace := 1.8 if _stage == "kid" else 1.1
	match state:
		IDLE:
			model.pose = "stand"
			model.speed = 0.0
		WALK:
			if _step(delta, pace):
				state = IDLE
				_timer = 0.0
		GRAZE:
			model.pose = "graze"
			model.speed = 0.0
			if food < 60.0: # grass helps, but it can't replace hay
				food += delta * 0.1
		EAT, DRINK:
			_dine(delta, pace)
		COURT:
			_court(delta)
		BED:
			if _step(delta, 2.0):
				state = SLEEP
		SLEEP:
			model.pose = "lie" if Game.is_bedtime() else "stand"
			model.speed = 0.0


func _dine(delta: float, pace: float) -> void:
	if not _step(delta, pace * 1.3):
		return
	if not _arrived:
		_arrived = true
		_timer = 14.0
	if state == EAT:
		model.pose = "eat"
		_face(Vector3(0, 0, World.HAY_RACK.z - position.z), delta)
		var bite := minf(delta * 0.8, Game.hay)
		Game.hay -= bite
		food = minf(food + bite * 8.0, 100.0)
		if bite <= 0.0 or food >= 100.0:
			_timer = 0.0
	else:
		model.pose = "drink"
		_face(Vector3(0, 0, World.TROUGH.z - position.z), delta)
		var sip := minf(delta * 0.8, Game.water)
		Game.water -= sip
		water = minf(water + sip * 10.0, 100.0)
		if sip <= 0.0 or water >= 100.0:
			_timer = 0.0
	if _timer <= 0.0:
		state = IDLE


func _court(delta: float) -> void:
	if not is_instance_valid(_doe) or not can_court(_doe) or _timer <= 0.0 and not _arrived:
		state = IDLE
		_timer = 0.0
		return
	var flat := _doe.position - position
	flat.y = 0
	if not _arrived:
		if flat.length() < 1.3:
			_arrived = true
			_timer = 3.0
			bleat()
		elif _step(delta, 1.7):
			_path = Game.world.route(position, _doe.position)
		return
	model.pose = "stand"
	model.speed = 0.0
	_face(flat, delta)
	if _timer <= 0.0:
		_doe.receive(self)
		Game.main.hearts(_doe.position + Vector3.UP * _doe.model.scale.x * 1.2, 5)
		state = IDLE
		_timer = 2.0
