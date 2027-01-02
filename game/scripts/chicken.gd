class_name Chicken
extends Node3D
## One bird: needs, growth, genetics and behaviour.

enum { IDLE, WALK, PECK, HUNT, FEED, WATER, GRAIN, FOLLOW, PLAY, NEST, BROOD, BED, ROOST, CROW, COURT, DUST, HELD, AVATAR, GUARD, SPAR, SWIM, HERD, TIDBIT }

const DOING := ["resting", "strolling", "scratching for food", "chasing a bug", "eating", "drinking", "eating scratch grain", "following you", "playing", "laying an egg", "sitting on eggs", "heading to the coop", "roosting", "crowing", "courting", "dust bathing", "being held", "being you", "guarding the flock", "sparring for rank", "swimming", "herding the hens", "calling the hens to a bug"]

## Other poultry swap chicken sounds for their own.
const CALLS := {
	"duck": {"cluck": "quack2", "cluck2": "quack2", "purr": "quack2", "cackle": "quack", "crow": "quack", "squawk": "quack"},
	"guinea": {"cluck": "guinea2", "cluck2": "guinea2", "purr": "guinea2", "cackle": "guinea", "crow": "guinea", "squawk": "guinea"},
	"turkey": {"cluck": "turkey", "cluck2": "turkey", "purr": "turkey", "cackle": "turkey", "crow": "gobble", "squawk": "turkey"},
}
## Weight in pounds of a bird whose calls play at the pitch they were recorded at.
const VOICE_WEIGHT := {"chicken": 6.5, "duck": 7.5, "guinea": 3.2, "turkey": 18.0}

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
var lay := 0.0
var sire: Dictionary = {}
var sire_days := 0.0
var mate := 0
var home := 0 # index of the coop this bird sleeps in
var on_guard := false
var mother := 0 # id of the hen a chick follows

## A rooster turns back a hen this far from the rest of his flock.
const STRAY := 8.0

var state := IDLE
var model := ChickenModel.new()
var _stage := ""
var _path: Array[Vector3] = []
var _timer := 0.0
var _think := randf() * 0.4
var _bug: Bug
var _beast: Predator
var _rival: Chicken
var _waiting := false # a mother hen slows down for stragglers
var _swagger := randf_range(4.0, 20.0) # seconds until this rooster picks a fight
var _tick := randi() % 4
var _ball: PeckBall
var _hen: Chicken
var _nest := -1
var _late := randf() * 0.45
var _voice := randf_range(3.0, 20.0)
var _crow := randf_range(10.0, 60.0)
var _hop_from := Vector3.ZERO
var _hop_to := Vector3.ZERO
var _hop := 1.0
var _hop_time := 0.5
var _arrived := false
var _fall := 0.0
var _shown := Vector3.INF # where the body is drawn, easing after `position`
var _glide := Vector3.ZERO
var _heading := 0.0
var _spin := 0.0
var _unseen := 0.0
var _skip := 0
var _herd_rest := randf_range(4.0, 12.0) # seconds until a rooster looks for strays again
var _herded := 0.0 # seconds a hen keeps walking after her rooster shoos her
var _flock_spot := Vector3.ZERO # where a rooster is driving a stray hen
var _calls := 0.0


func _ready() -> void:
	add_child(model)
	lay = randf() * 0.8
	_check_stage()


# --- life --------------------------------------------------------------------

func stage() -> String:
	return "chick" if age < Game.CHICK_DAYS else ("young" if age < Game.ADULT_DAYS else "adult")


func species() -> String:
	return Breeds.species_of(dna)


func is_rooster() -> bool:
	return not female and stage() == "adult" and species() == "chicken"


func kind_name() -> String:
	var words: Array = Breeds.WORDS[species()]
	match stage():
		"chick": return words[2]
		"young": return words[3 if female else 4]
	return words[0 if female else 1]


func weight() -> float:
	var grown := clampf(0.08 + 0.92 * age / Game.ADULT_DAYS, 0.08, 1.0)
	return (dna.hen if female else dna.roo) * dna.genes.size * grown


func condition() -> float:
	return clampf(minf(minf(food, water), 60.0) / 60.0 * 0.5 + happy * 0.003 + health * 0.002, 0.0, 1.0)


func value() -> float:
	var grown := {"chick": 0.3, "young": 0.55, "adult": 0.8}
	return maxf(3.0, dna.price * pow(Breeds.score(dna), 2.5) * grown[stage()] * (0.5 + 0.5 * condition()))


func meat_yield() -> float:
	return 0.0 if stage() == "chick" else weight() * 0.7


func _check_stage() -> void:
	var now := stage()
	if now != _stage:
		_stage = now
		model.build(dna, female, now)
	var full: float = (dna.hen if female else dna.roo) * dna.genes.size
	var grown := 1.0
	if now == "chick":
		grown = lerpf(0.8, 1.25, age / Game.CHICK_DAYS)
	elif now == "young":
		grown = lerpf(0.55, 1.0, (age - Game.CHICK_DAYS) / (Game.ADULT_DAYS - Game.CHICK_DAYS))
	model.scale = Vector3.ONE * pow(full / 6.5, 0.36) * 1.12 * grown


func live(hours: float) -> void:
	var calm := 0.35 if state in [ROOST, BROOD] else 1.0
	age += hours / 24.0
	food = maxf(food - hours * 2.8 * calm, 0.0)
	water = maxf(water - hours * 3.4 * calm, 0.0)
	var goal := 45.0 + (15.0 if food > 30 else -25.0) + (15.0 if water > 30 else -25.0) + bond * 0.2
	happy = move_toward(happy, clampf(goal * dna.genes.charm, 0, 100), hours * 2.0)
	var ailing := food <= 0.0 or water <= 0.0
	health = clampf(health + hours * (-3.0 / dna.genes.hardy if ailing else 2.0), 5.0, 100.0)
	sire_days = maxf(sire_days - hours / 24.0, 0.0)
	if female and _stage == "adult" and state != BROOD:
		lay = minf(lay + hours / 24.0 * dna.eggs / 365.0 * dna.genes.lay * lerpf(0.25, 1.3, condition()), 1.5)
	if state == BROOD and _nest >= 0 and _nest < Game.nests.size():
		_warm_eggs(hours)
	_swagger -= hours / Game.HOURS_PER_SEC
	_check_stage()


func _warm_eggs(hours: float) -> void:
	var nest: Dictionary = Game.nests[_nest]
	for egg in nest.eggs.duplicate():
		if egg.fertile:
			egg.progress += hours
			if egg.progress >= Game.HATCH_HOURS and Game.has_room():
				nest.eggs.erase(egg)
				Game.hatch(egg, Game.world.nest_pos(_nest) + Vector3(-0.9, 0, 0), id)
				Game.egg_changed.emit()
	if not nest.eggs.any(func(e): return e.fertile):
		nest.brood = false


func quick_day() -> void:
	## Stand-in for daytime behaviour while time is skipped.
	if state == AVATAR:
		pass
	if Game.is_bedtime():
		return
	if food < 45.0:
		if Game.feeder >= 6.0:
			Game.feeder -= 6.0
			food += 48.0
		else:
			food += 1.2 # slim pickings from foraging
	if water < 45.0 and Game.water >= 5.0:
		Game.water -= 5.0
		water += 50.0
	if female and _stage == "adult":
		if sire_days < 1.0 and state != BROOD:
			for r in Game.chickens:
				if r.can_court(self):
					receive(r)
					break
		if lay >= 1.0 and Game.hour < 17.0:
			var n := _free_nest()
			if n >= 0:
				_lay_in(n)


func settle() -> void:
	## Snap to a sensible place for the current hour.
	_path.clear()
	_hop = 1.0
	on_guard = false
	if state == BROOD and _nest >= 0 and _nest < Game.nests.size() and Game.nests[_nest].brood:
		return
	if state == HELD:
		Game.player.held = null
	if Game.is_bedtime():
		state = ROOST
		global_position = _bed()
		rotation = Vector3(0, PI + randf_range(-0.25, 0.25), 0)
	elif state != AVATAR:
		Game.world.release_roost(self)
		global_position = Game.world.random_open(_home_coop().door_point() + Vector3(0, 0, 2), 3.0)
		global_position.y = Game.world.floor_y(global_position)
		state = IDLE


func to_dict() -> Dictionary:
	return {"id": id, "title": title, "dna": dna, "female": female, "age": age, "food": food, "water": water, "happy": happy, "health": health, "bond": bond, "lay": lay, "sire": sire, "sire_days": sire_days, "mate": mate, "home": home, "mother": mother}


static func from_dict(d: Dictionary) -> Chicken:
	var c := Chicken.new()
	for key in d:
		c.set(key, d[key])
	return c


# --- helpers -----------------------------------------------------------------

func _pick_up_gait(delta: float, pace: float) -> bool:
	## Walks along the path. Returns true on arrival.
	if _path.is_empty():
		model.speed = 0.0
		return true
	if _waiting:
		pace = minf(pace, 0.35)
	var next := _path[0]
	var flat := Vector3(next.x - position.x, 0, next.z - position.z)
	var reach := pace * delta
	if flat.length() <= maxf(reach, 0.05):
		_path.pop_front()
		if _path.is_empty():
			model.speed = 0.0
			return true
		return false
	var dir := flat.normalized()
	_tick = (_tick + 1) % 4
	for other in Game.chickens if _tick == 0 else []: # keep a little personal space
		if other != self and other.state != ROOST:
			var away: Vector3 = position - other.position
			away.y = 0
			var gap := away.length()
			if gap < 0.32 and gap > 0.001:
				var pushed := position + away / gap * delta * 2.0
				if Game.world.is_open(pushed):
					position.x = pushed.x
					position.z = pushed.z
	position += dir * reach
	face(dir, delta)
	model.speed = pace
	return false


func face(dir: Vector3, delta: float) -> void:
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-delta * 16.0))


func _go(new_state: int, to: Vector3, limit := 30.0) -> void:
	state = new_state
	_path = Game.world.route(position, to)
	_timer = limit
	_arrived = false


func _hop_toward(to: Vector3, time := 0.55) -> void:
	_hop_from = position
	_hop_to = to
	_hop = 0.0
	_hop_time = time
	model.flap = 0.8
	Sfx.play_at("flap", position, randf_range(0.9, 1.1), -8.0, 14.0)


func cry(sound: String, db := -4.0, reach := 22.0) -> void:
	# The calls are recordings, so a bird of its kind's usual size plays them as
	# recorded: bigger breeds sound lower, young birds higher.
	var usual: float = VOICE_WEIGHT.get(species(), 6.5)
	var pitch := randf_range(0.94, 1.06)
	if _stage == "chick":
		pitch *= pow(usual / ((dna.hen if female else dna.roo) * dna.genes.size), 0.1)
	else:
		pitch *= clampf(pow(usual / maxf(weight(), 0.5), 0.18), 0.8, 1.3)
	var calls: Dictionary = CALLS.get(species(), {})
	if _stage != "chick" and calls.has(sound):
		sound = calls[sound]
	if sound == "crow":
		pitch = clampf(pow(8.5 / maxf(weight(), 1.0), 0.22), 0.86, 1.22) * (0.95 + 0.1 * fmod(id * 0.37, 1.0))
		model.crow_rate = pitch
		model.crow_voice = ChickenModel.CROWS.keys()[id % ChickenModel.CROWS.size()]
		sound = model.crow_voice
	model.chatter = 0.12 if sound != "purr" else 0.0
	Sfx.play_at(sound, position + Vector3.UP * 0.4, pitch, db, reach)


func crow() -> void:
	cry("crow", 6.5, 90.0)
	state = CROW
	_timer = 3.0 if is_rooster() else 6.0
	_crow = randf_range(35.0, 110.0) if Game.hour > 7.0 else randf_range(7.0, 18.0)


func pet() -> void:
	bond = minf(bond + 4.0, 100.0)
	happy = minf(happy + 5.0, 100.0)
	Game.main.hearts(position + Vector3.UP * 0.7, 3)
	cry("purr" if _stage != "chick" else "peep")


func treat() -> void:
	bond = minf(bond + 9.0, 100.0)
	happy = minf(happy + 9.0, 100.0)
	food = minf(food + 10.0, 100.0)
	Game.main.hearts(position + Vector3.UP * 0.7, 5)
	cry("cluck2")
	state = PECK
	_timer = 0.8


func eat_bug(bug: Bug) -> void:
	if bug.is_queued_for_deletion():
		return
	food = minf(food + bug.info.food, 100.0)
	water = minf(water + bug.info.food * 0.3, 100.0)
	happy = minf(happy + 2.0, 100.0)
	Game.count_bug(bug.kind)
	Game.bugs.erase(bug)
	bug.queue_free()
	Sfx.play_at("pop", position, 1.3, -10.0, 12.0)


func can_court(hen: Chicken) -> bool:
	if female or species() != hen.species() or _stage != "adult" or not hen.female or hen._stage != "adult" or hen.state in [BROOD, HELD]:
		return false
	return (hen.mate == 0 or hen.mate == id) and (mate == 0 or mate == hen.id)


func receive(rooster: Chicken) -> void:
	sire = rooster.dna.duplicate(true)
	sire_days = 4.0


func _home_coop() -> Coop:
	return Game.world.coops[mini(home, Game.world.coops.size() - 1)]


func _free_nest() -> int:
	var best := -1
	var best_score := INF
	for i in Game.nests.size():
		var n: Dictionary = Game.nests[i]
		if n.brood or n.eggs.size() >= 6:
			continue
		var score: float = n.eggs.size() + Game.world.nest_pos(i).distance_to(position) * 0.15
		if score < best_score:
			best_score = score
			best = i
	return best


func _lay_in(index: int) -> void:
	lay = 0.0
	Game.nests[index].eggs.append(Game.make_egg(self))
	Game.egg_changed.emit()


func _wants_brood() -> int:
	if not female or _stage != "adult":
		return -1
	for i in Game.nests.size():
		var n: Dictionary = Game.nests[i]
		if n.brood and (int(n.sitter) == id or not Game.chickens.any(func(c): return c.id == int(n.sitter) and c.state == BROOD)):
			return i
	return -1


# --- behaviour ---------------------------------------------------------------

func _process(delta: float) -> void:
	live(delta * Game.HOURS_PER_SEC)
	_speak(delta)
	_behave(delta)
	_show(delta)


func _behave(delta: float) -> void:
	if state == AVATAR:
		return
	if state == HELD:
		model.speed = 0.0
		model.pose = "sit"
		return
	if _hop < 1.0:
		_hop = minf(_hop + delta / _hop_time, 1.0)
		position = _hop_from.lerp(_hop_to, _hop) + Vector3.UP * sin(_hop * PI) * 0.3
		return
	# No bird is ever left outside after dark.
	if (Game.hour >= 20.75 or Game.hour < 5.0) and state != ROOST and state != BROOD and not on_guard:
		settle()
	_timer -= delta
	_think -= delta
	_herd_rest -= delta
	_herded = maxf(_herded - delta, 0.0)
	if _think <= 0.0:
		_think = randf_range(0.3, 0.5)
		_decide()
	_act(delta)
	if state not in [ROOST, BROOD, NEST, SWIM] and _hop >= 1.0:
		position.y = Game.world.floor_y(position)


func _show(delta: float) -> void:
	## Draws the bird with weight: the body eases after the spot the bird has
	## moved to, so it speeds up, slows down and rounds corners smoothly.
	var gap := position - _shown
	if state == HELD or gap.length() > 1.3 or delta <= 0.0:
		_shown = position
		_glide = Vector3.ZERO
		_heading = rotation.y
		_spin = 0.0
	else:
		var quick := 30.0 if state == AVATAR else 15.0
		var before := _shown
		_glide = (_glide + gap * delta * quick * quick) / (1.0 + 2.0 * quick * delta + quick * quick * delta * delta)
		_shown += _glide * delta
		_shown.y = lerpf(before.y, position.y, 1.0 - exp(-delta * 30.0))
		var bend := clampf(angle_difference(_heading, rotation.y), -1.2, 1.2)
		var nimble := 20.0 if state == AVATAR else 13.0
		_spin = (_spin + bend * delta * nimble * nimble) / (1.0 + 2.0 * nimble * delta + nimble * nimble * delta * delta)
		_heading += _spin * delta
	model.position = (_shown - position).rotated(Vector3.UP, -rotation.y)
	model.rotation.y = _heading - rotation.y
	var aloft := _hop < 1.0 or (state == AVATAR and position.y > Game.world.floor_y(position) + 0.12 and not World.in_pond(position))
	if aloft:
		model.air = 1.0
	var paddling := species() == "duck" and World.in_pond(position)
	model.speed = 0.0 if aloft or paddling or state in [ROOST, BROOD] else minf(Vector2(_glide.x, _glide.z).length(), 3.5)
	model.turn = 0.0 if paddling or state in [ROOST, BROOD] else _spin
	# Birds far from the camera are animated less often.
	_unseen += delta
	_skip -= 1
	if _skip <= 0:
		var cam := get_viewport().get_camera_3d()
		var far := cam.global_position.distance_to(global_position) if cam else 0.0
		_skip = 1 if far < 26.0 else (2 if far < 45.0 else 4)
		model.animate(_unseen)
		_unseen = 0.0


func _speak(delta: float) -> void:
	_voice -= delta
	if _voice <= 0.0:
		_voice = randf_range(5.0, 26.0)
		if state != ROOST:
			cry("peep" if _stage != "adult" else ["cluck", "cluck2", "purr"].pick_random(), -9.0, 14.0)
	if not female and _stage == "adult" and state != AVATAR and species() != "duck":
		_crow -= delta
		if Game.hour > 4.9 and Game.hour < 6.6:
			_crow = minf(_crow, randf_range(2.0, 12.0))
		if _crow <= 0.0 and Game.hour > 4.9 and Game.hour < 19.5:
			if state in [IDLE, WALK, PECK, DUST]:
				crow()
			elif state == ROOST:
				cry("crow", 4.0, 90.0) # first crow of the day, still on the bar
				_crow = randf_range(7.0, 18.0)


func _decide() -> void:
	var world := Game.world
	_waiting = my_chicks().any(func(c): return c.position.distance_to(position) > 2.4)
	var morning := Game.hour >= 5.8 + _late and Game.hour < 18.9
	if state == ROOST:
		if morning:
			world.release_roost(self)
			_hop_toward(world.nearest_open(_home_coop().position + Vector3(randf_range(-1.2, 0.2), 0, 0.6)) + Vector3.UP * 0.08)
			_go(WALK, world.random_open(_home_coop().door_point() + Vector3(0, 0, 4), 5.0))
			_path = world.route(_hop_to, world.random_open(_home_coop().door_point() + Vector3(0, 0, 4), 5.0))
		return
	if state == BROOD:
		if _nest >= Game.nests.size() or not Game.nests[_nest].brood:
			_hop_toward(world.nearest_open(position + Vector3(-1.0, 0, 0)) + Vector3.UP * 0.08)
			state = IDLE
			_timer = 1.0
		return
	if state == SWIM:
		return
	if state in [NEST, CROW, GUARD, SPAR] or (state == COURT and _arrived):
		return
	# Birds far from their coop set off sooner, so they get in before dark.
	var trek := position.distance_to(_home_coop().position) / 2.2 * Game.HOURS_PER_SEC
	if Game.hour >= maxf(18.9 + _late - trek, 18.0) or Game.hour < 5.8:
		if state != BED:
			var spot := world.claim_roost(self)
			_go(BED, Vector3(spot.x, 0, _home_coop().position.z + 0.35))
		return
	if state == BED:
		state = IDLE
	if state in [HERD, TIDBIT]:
		return
	if _herded > 0.0 and state == WALK and not _path.is_empty():
		return # her rooster is driving her back to the flock
	if _stage == "chick" and _follow_mother():
		return
	var chicks := my_chicks()
	var brood := _wants_brood()
	if brood >= 0:
		Game.nests[brood].sitter = id
		_nest = brood
		_go(NEST, world.nest_pos(brood) + Vector3(-0.85, 0, 0))
		return
	if female and lay >= 1.0 and Game.hour > 6.2 and Game.hour < 17.5:
		_nest = _free_nest()
		if _nest >= 0:
			_go(NEST, world.nest_pos(_nest) + Vector3(-0.85, 0, 0))
			return
	if state in [FEED, WATER] and _timer > 0.0:
		return
	# A mother hen takes her brood to food and water when they need it.
	if (water < 38.0 or chicks.any(func(c): return c.water < 45.0)) and Game.water > 1.0:
		_go(WATER, _around(world.nearest_water(position)))
		return
	if (food < 42.0 or chicks.any(func(c): return c.food < 45.0)) and Game.feeder > 1.0:
		_go(FEED, _around(world.nearest_feeder(position)))
		return
	if state == GRAIN and _timer > 0.0:
		return
	if food < 97.0:
		for patch in Game.patches:
			if patch.position.distance_to(position) < 16.0:
				_go(GRAIN, patch.position + Vector3(randfn(0, 0.4), 0, randfn(0, 0.4)), 9.0)
				return
	var player: Player = Game.player
	if player.offering() and player.position.distance_to(position) < 7.0 and world.in_coop(player.position) == world.in_coop(position):
		if state != FOLLOW or _path.is_empty():
			_go(FOLLOW, player.position + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * 1.2, 2.0)
		return
	if state == PLAY and _timer > 0.0:
		return
	for ball in Game.balls:
		if ball.position.distance_to(position) < 10.0 and randf() < (0.6 if ball.velocity.length() > 0.3 else 0.06):
			_ball = ball
			state = PLAY
			_timer = 8.0
			return
	if is_rooster() and _seek_rival():
		return
	if state in [HUNT, COURT] and _timer > 0.0:
		return
	if not female and _stage == "adult" and randf() < 0.25:
		for hen in Game.chickens:
			if can_court(hen) and (hen.mate == id or not _outranked_near(hen.position, 4.0)) and hen.sire_days < 1.0 and (hen.position.distance_to(position) < 12.0 or hen.mate == id):
				_hen = hen
				_go(COURT, hen.position, 15.0)
				return
	if is_rooster() and _keep_flock():
		return
	var near := 5.5 if food < 95.0 or randf() < 0.25 else 0.0 # full birds are choosy
	if not chicks.is_empty():
		near = minf(near, 0.0 if _waiting else 1.8) # stay with the brood
	var reach := near
	# A rooster hunts among his hens, and a hen doesn't wander off from her rooster after bugs.
	var mid := position
	var leash := INF
	if is_rooster():
		var flock := flock_hens()
		if not flock.is_empty():
			mid = middle(flock)
			leash = 6.0
	elif female and _stage == "adult" and chicks.is_empty():
		var roo := my_rooster()
		if roo:
			mid = roo.position
			leash = 9.0
	for bug in Game.bugs:
		var gap := bug.position.distance_to(position)
		if gap < near and bug.reachable() and world.in_coop(bug.position) == world.in_coop(position) and bug.position.distance_to(mid) < leash:
			near = gap
			_bug = bug
	if near < reach:
		state = HUNT
		_timer = 6.0
		return
	if _timer > 0.0:
		return
	_potter()


func _around(p: Vector3) -> Vector3:
	return p + Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * 0.68


func _potter() -> void:
	var roll := randf()
	if species() == "duck" and _stage != "chick" and roll < 0.3 and Game.hour < 18.3 and my_chicks().is_empty():
		_go(SWIM, World.POND_BANK, 45.0)
		return
	if roll < 0.42:
		state = PECK
		_timer = randf_range(1.5, 4.0)
	elif roll < 0.52:
		state = IDLE
		_timer = randf_range(1.0, 3.0)
	elif roll < 0.57 and _stage == "adult" and not Game.raining:
		state = DUST
		_timer = randf_range(5.0, 9.0)
		happy = minf(happy + 3.0, 100.0)
	else:
		var center := position
		var spread := 9.0 if my_chicks().is_empty() else 4.0
		var hens := flock_hens() if is_rooster() else []
		if not hens.is_empty(): # a rooster potters among his hens
			center = middle(hens)
			spread = 3.0
		if species() == "guinea": # guineas travel as a gang
			var gang := Game.chickens.filter(func(c): return c != self and c.species() == "guinea" and c._stage != "chick")
			if not gang.is_empty():
				center = gang.pick_random().position
				spread = 3.5
		elif female and _stage == "adult" and spread > 5.0:
			var roo := my_rooster()
			if roo and roo.position.distance_to(position) > 4.0: # hens drift back toward their rooster
				center = roo.position
				spread = 3.5
		_go(WALK, Game.world.random_open(center, spread), 20.0)


func _act(delta: float) -> void:
	var pace := 0.75 + 0.1 * fmod(id * 0.61, 1.0)
	if _stage == "chick":
		pace = 1.3 # little legs, always catching up
		if state == WALK and not _path.is_empty() and _path[-1].distance_to(position) > 2.0:
			pace = 2.1
	elif _herded > 0.0:
		pace = 1.5 # hurrying back to the flock
	elif not my_chicks().is_empty():
		pace = 0.55 # a mother walks slowly for her brood
	match state:
		IDLE:
			model.pose = "walk"
			model.speed = 0.0
		PECK:
			model.pose = "peck"
			model.speed = 0.0
			if _timer < 0.4 and food < 60.0:
				food += delta * 2.0
		DUST:
			model.pose = "dust"
			model.speed = 0.0
		CROW:
			model.pose = "crow"
			model.speed = 0.0
			if _timer <= 0.0:
				state = IDLE
		WALK:
			model.pose = "walk"
			if _pick_up_gait(delta, pace):
				state = IDLE
				_timer = 0.0
		HUNT:
			_chase_bug(delta)
		FEED, WATER, GRAIN:
			_dine(delta, pace)
		FOLLOW:
			model.pose = "walk"
			if _pick_up_gait(delta, 1.9):
				face(Game.player.position - position, delta)
		PLAY:
			_play(delta)
		COURT:
			_court(delta)
		BED:
			model.pose = "walk"
			if _pick_up_gait(delta, 3.2 if position.distance_to(_home_coop().position) > 28.0 else 2.3):
				on_guard = false
				state = ROOST
				_hop_toward(_bed(), 0.7)
				rotation.y = PI + randf_range(-0.25, 0.25)
		ROOST:
			model.speed = 0.0
			model.pose = "sleep" if Game.is_bedtime() else "sit"
		NEST:
			_use_nest(delta)
		GUARD:
			_guard(delta)
		SPAR:
			_spar(delta)
		SWIM:
			_swim(delta)
		HERD:
			_herd(delta)
		TIDBIT:
			_tidbit(delta)
		BROOD:
			model.speed = 0.0
			model.pose = "sit"
			position = Game.world.nest_pos(_nest)


func _chase_bug(delta: float) -> void:
	if not is_instance_valid(_bug) or _timer <= 0.0:
		state = IDLE
		_timer = 0.0
		return
	model.pose = "walk"
	var flat := _bug.position - position
	flat.y = 0
	var next := position + flat.normalized() * 2.2 * delta
	if flat.length() > 0.22:
		face(flat, delta)
		if Game.world.is_open(next):
			position = next
			model.speed = 2.2
		else:
			state = IDLE
			_timer = 0.5
	elif _bug.reachable():
		if is_rooster() and food > 30.0 and _offer(_bug):
			return
		if _bug.altitude > 0.3:
			model.flap = 0.6
		eat_bug(_bug)
		_bug = null
		state = PECK
		_timer = 0.7


func _dine(delta: float, pace: float) -> void:
	model.pose = "walk"
	if not _pick_up_gait(delta, pace * 1.8 if state != GRAIN else 2.4):
		return
	if not _arrived:
		_arrived = true
		_timer = 5.0
	model.pose = "drink" if state == WATER else "peck"
	if state == FEED:
		face(Game.world.nearest_feeder(position) - position, delta)
		var bite := minf(delta * 1.6, Game.feeder)
		Game.feeder -= bite
		food = minf(food + bite * 8.0, 100.0)
		if bite <= 0.0 or (food >= 100.0 and my_chicks().is_empty()):
			_timer = 0.0
	elif state == WATER:
		face(Game.world.nearest_water(position) - position, delta)
		var sip := minf(delta * 1.3, Game.water)
		Game.water -= sip
		water = minf(water + sip * 10.0, 100.0)
		if sip <= 0.0 or (water >= 100.0 and my_chicks().is_empty()):
			_timer = 0.0
	else:
		for patch in Game.patches:
			if patch.position.distance_to(position) < 2.2:
				if randf() < delta * 1.2 and patch.take():
					food = minf(food + 9.0, 100.0)
					happy = minf(happy + 1.5, 100.0)
				if food >= 100.0:
					_timer = 0.0
				break
	if _timer <= 0.0:
		state = IDLE


func _play(delta: float) -> void:
	if not is_instance_valid(_ball) or _timer <= 0.0:
		state = IDLE
		_timer = 0.0
		return
	model.pose = "walk"
	var flat := _ball.position - position
	flat.y = 0
	if flat.length() > 0.3:
		var next := position + flat.normalized() * 2.4 * delta
		if Game.world.is_open(next):
			position = next
		face(flat, delta)
		model.speed = 2.4
	else:
		kick(_ball, flat)


func kick(ball: PeckBall, flat: Vector3) -> void:
	ball.velocity = flat.normalized().rotated(Vector3.UP, randf_range(-0.6, 0.6)) * randf_range(2.0, 3.5) + Vector3.UP * 1.5
	happy = minf(happy + 3.0, 100.0)
	bond = minf(bond + 1.0, 100.0)
	model.flap = 0.5
	Sfx.play_at("pop", position, 0.7, -4.0)


func _court(delta: float) -> void:
	if not is_instance_valid(_hen) or not can_court(_hen) or (_timer <= 0.0 and not _arrived):
		state = IDLE
		return
	if not _arrived:
		model.pose = "walk"
		if _hen.position.distance_to(position) < 0.7:
			_arrived = true
			_timer = 3.0
			cry("cluck2")
		elif _pick_up_gait(delta, 1.8):
			_path = Game.world.route(position, _hen.position)
		return
	model.pose = "court"
	model.speed = 0.6
	var around := (position - _hen.position)
	around.y = 0
	var next := _hen.position + around.normalized().rotated(Vector3.UP, delta * 1.6) * 0.6
	if Game.world.is_open(next):
		face(next - position, delta)
		position = Vector3(next.x, position.y, next.z)
	if _timer <= 0.0:
		_hen.receive(self)
		Game.main.hearts(_hen.position + Vector3.UP * 0.6, 4)
		state = IDLE
		_timer = 2.0


func _bed() -> Vector3:
	## Ducks can't perch, so they bed down in the straw under the bars.
	var spot := Game.world.claim_roost(self)
	return Vector3(spot.x, 0.08, spot.z) if species() == "duck" else spot


func _swim(delta: float) -> void:
	model.pose = "walk"
	if not _arrived:
		if _pick_up_gait(delta, 1.1):
			if position.distance_to(World.POND_BANK) > 1.5:
				state = IDLE # couldn't reach the water
				return
			_arrived = true
			_timer = randf_range(18.0, 40.0)
			_path.clear()
			_path.append(World.POND)
			Sfx.play_at("pour", position, 1.4, -12.0, 18.0)
		position.y = Game.world.floor_y(position)
		return
	var leaving := _timer <= 0.0 or Game.hour >= 18.7 or Game.hour < 5.5
	var goal := World.POND_BANK if leaving else _path[0]
	var flat := goal - position
	flat.y = 0
	if flat.length() < 0.25:
		if leaving:
			state = IDLE
			_timer = 0.0
			return
		_path[0] = World.POND + Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * randf_range(0.5, 3.7)
	else:
		position += flat.normalized() * delta * 0.7
		face(flat, delta)
	var afloat := World.in_pond(position)
	model.speed = 0.0 if afloat else 0.7 # paddling, not walking
	position.y = Game.world.float_y(position, model.scale.x)
	water = 100.0
	food = minf(food + delta * 0.25, 100.0)
	happy = minf(happy + delta * 0.5, 100.0)


# --- family ------------------------------------------------------------------

func my_chicks() -> Array:
	if not female or _stage != "adult":
		return []
	return Game.chickens.filter(func(c): return c.mother == id and c._stage == "chick")


func find_mother() -> Chicken:
	var best: Chicken
	var best_score := INF
	for c in Game.chickens:
		if c.female and c._stage == "adult" and c.state not in [HELD, AVATAR]:
			if c.id == mother:
				return c
			# Orphans join a hen that already has chicks if one is about.
			var score: float = c.position.distance_to(position) - (15.0 if not c.my_chicks().is_empty() else 0.0) + (0.0 if c.species() == species() else 60.0)
			if score < best_score:
				best_score = score
				best = c
	if best:
		mother = best.id
	return best


func _follow_mother() -> bool:
	## True when this chick is busy keeping up with its hen and siblings.
	var hen := find_mother()
	if hen == null:
		return false
	_late = hen._late
	if home != hen.home and hen.home < Game.world.coops.size() and Game.world.coops[hen.home].has_space():
		home = hen.home # sleep in the same coop
	var world := Game.world
	for station in [[WATER, world.nearest_water(position), water, Game.water], [FEED, world.nearest_feeder(position), food, Game.feeder]]:
		if state == station[0] and _timer > 0.0:
			return true
		if station[2] < (80.0 if station[1].distance_to(position) < 4.0 else 18.0) and station[3] > 1.0:
			_go(station[0], _around(station[1]))
			return true
	# Aim for a spot just behind the hen, pulled toward the other chicks.
	var spot := hen.position + hen.global_basis.z * 0.55
	var siblings := Game.chickens.filter(func(c): return c != self and c.mother == mother and c._stage == "chick")
	for c in siblings:
		spot += (c.position - hen.position).limit_length(1.2) * 0.35 / siblings.size()
	spot += Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4))
	var gap := hen.position.distance_to(position)
	if gap > 1.3:
		if state != WALK or _path.is_empty() or _path[-1].distance_to(spot) > 0.9:
			_go(WALK, spot, 6.0)
		return true
	for bug in Game.bugs: # snap up anything right beside the family
		if bug.position.distance_to(position) < 1.2 and bug.reachable() and state != HUNT:
			_bug = bug
			state = HUNT
			_timer = 2.0
			return true
	if _timer <= 0.0:
		if randf() < 0.65:
			state = PECK
			_timer = randf_range(0.8, 2.2)
		else:
			_go(WALK, spot, 4.0)
	return true


# --- a rooster and his hens ----------------------------------------------------

func flock_hens() -> Array:
	## The grown hens a rooster looks after: those of his coop, or else any of his kind.
	var free := func(c: Chicken) -> bool: return c.female and c._stage == "adult" and c.species() == species() and c.state not in [HELD, AVATAR, ROOST, BED, NEST, BROOD]
	var mine := Game.chickens.filter(func(c): return free.call(c) and c.home == home)
	return mine if not mine.is_empty() else Game.chickens.filter(free)


func my_rooster() -> Chicken:
	## The nearest grown male of her kind from her coop, if any.
	var best: Chicken
	for c in Game.chickens:
		if c.is_rooster() and c.species() == species() and c.home == home and c.state not in [HELD, AVATAR] and (best == null or c.position.distance_to(position) < best.position.distance_to(position)):
			best = c
	return best


static func middle(birds: Array) -> Vector3:
	var sum := Vector3.ZERO
	for b in birds:
		sum += b.position
	return sum / birds.size()


func _keep_flock() -> bool:
	## Keeps a rooster with his hens. Returns true when he sets off to rejoin them or fetch a stray.
	var hens := flock_hens()
	if hens.is_empty():
		return false
	if _herd_rest <= 0.0 and hens.size() >= 2:
		for hen in hens:
			var rest := hens.filter(func(h): return h != hen)
			var spot := middle(rest)
			if hen.position.distance_to(spot) > STRAY and hen._herded <= 0.0 and hen.state in [IDLE, WALK, PECK, DUST, HUNT] and hen.my_chicks().is_empty() and not Game.world.in_coop(hen.position) and not Game.chickens.any(func(r): return r != self and r.state == HERD and r._hen == hen):
				_hen = hen
				_flock_spot = spot
				_go(HERD, _behind(hen), 15.0 + hen.position.distance_to(position) * 1.2)
				return true
		_herd_rest = randf_range(2.0, 4.0)
	if state == WALK and _timer > 0.0 and not _path.is_empty():
		return false
	var center := middle(hens)
	if position.distance_to(center) > 6.0:
		_go(WALK, Game.world.random_open(center, 2.5), 12.0)
		return true
	var nearest: Chicken = hens[0]
	for hen in hens:
		if hen.position.distance_to(position) < nearest.position.distance_to(position):
			nearest = hen
	if nearest.position.distance_to(position) > 4.5:
		_go(WALK, Game.world.random_open(nearest.position.lerp(center, 0.3), 1.5), 12.0)
		return true
	return false


func _behind(hen: Chicken) -> Vector3:
	var away := hen.position - _flock_spot
	away.y = 0
	return Game.world.nearest_open(hen.position + away.normalized() * 1.3)


func _herd(delta: float) -> void:
	if not is_instance_valid(_hen) or _hen.state in [HELD, AVATAR, ROOST, BED, NEST, BROOD] or _timer <= 0.0 or _hen.position.distance_to(_flock_spot) < 3.5:
		state = IDLE
		_timer = 0.0
		_herd_rest = randf_range(8.0, 20.0)
		return
	var rest := flock_hens().filter(func(h): return h != _hen)
	if not rest.is_empty():
		_flock_spot = middle(rest)
	var spot := _behind(_hen)
	if (_path.is_empty() and position.distance_to(spot) > 0.6) or (not _path.is_empty() and _path[-1].distance_to(spot) > 1.2):
		_path = Game.world.route(position, spot)
	model.pose = "walk"
	if _pick_up_gait(delta, 2.2) or position.distance_to(_hen.position) < 1.6:
		model.pose = "court" # wing down, sidling at her
		face(_hen.position - position, delta)
		if _hen._herded <= 0.0:
			_hen.shoo(_flock_spot)
			cry("cluck2", -4.0)


func shoo(to: Vector3) -> void:
	## Her rooster is driving her back to the others.
	_go(WALK, Game.world.random_open(to, 1.5), 12.0)
	_herded = 12.0
	model.flap = 0.3


func _offer(bug: Bug) -> bool:
	## A rooster who finds a bug calls his hens over to eat it.
	if not Game.chickens.any(func(c): return _hungry_hen(c, 12.0)):
		return false
	state = TIDBIT
	_timer = 8.0
	_calls = 0.0
	bug.pinned = 1.0
	var back := position - (bug.position - position).normalized() * 0.3
	if Game.world.is_open(back):
		position = Vector3(back.x, position.y, back.z)
	return true


func _hungry_hen(c: Chicken, reach: float) -> bool:
	return c.female and c._stage == "adult" and c.species() == species() and c.food < 99.0 and c.state in [IDLE, WALK, PECK, DUST, HUNT, GRAIN] and c.position.distance_to(position) < reach and Game.world.in_coop(c.position) == Game.world.in_coop(position)


func _tidbit(delta: float) -> void:
	if not is_instance_valid(_bug) or _bug.is_queued_for_deletion():
		_bug = null
		state = IDLE
		_timer = randf_range(1.0, 2.5)
		return
	_bug.pinned = 0.5 # held down under his beak
	model.pose = "peck" # picking it up and dropping it, over and over
	model.speed = 0.0
	face(_bug.position - position, delta)
	_calls -= delta
	if _calls <= 0.0:
		_calls = randf_range(0.8, 1.2)
		cry("tidbit", -2.0, 30.0)
		for c in Game.chickens:
			if _hungry_hen(c, 12.0) and c._bug != _bug:
				c._bug = _bug
				c.state = HUNT
				c._timer = 9.0
	if _timer <= 0.0: # nobody came
		eat_bug(_bug)
		_bug = null
		state = PECK
		_timer = 0.7


# --- rank --------------------------------------------------------------------

func _outranked_near(where: Vector3, reach: float) -> bool:
	return Game.chickens.any(func(c): return c != self and not c.female and c.position.distance_to(where) < reach and Game.outranks(c, self))


func _seek_rival() -> bool:
	for c in Game.chickens:
		if c == self or not c.is_rooster() or c.state not in [IDLE, WALK, PECK, DUST, HUNT, COURT]:
			continue
		var gap: float = c.position.distance_to(position)
		if gap < 1.1 and Game.outranks(c, self): # give way to a better bird
			_go(WALK, Game.world.random_open(position + (position - c.position).normalized() * 3.0, 1.0), 6.0)
			return true
		if _swagger <= 0.0 and gap < 45.0 and health > 45.0 and c.health > 45.0 and not Game.duels.has(Game.duel_key(self, c)):
			_square_up(c)
			c._square_up(self)
			return true
	return false


func _square_up(rival: Chicken) -> void:
	_rival = rival
	_arrived = false
	_go(SPAR, rival.position, 14.0)
	cry("cluck2", 0.0)


func _spar(delta: float) -> void:
	if not is_instance_valid(_rival) or _rival.state != SPAR or _rival._rival != self:
		state = IDLE
		_timer = 0.0
		return
	var flat := _rival.position - position
	flat.y = 0
	if not _arrived:
		model.pose = "walk"
		if flat.length() < 1.05:
			_arrived = true
			_timer = 6.0
		elif _timer <= 0.0:
			state = IDLE
		else:
			var next := position + flat.normalized() * 1.7 * delta
			if Game.world.is_open(next):
				position = next
				model.speed = 1.4
				face(flat, delta)
			elif _pick_up_gait(delta, 1.7):
				_path = Game.world.route(position, _rival.position)
		return
	face(flat, delta)
	model.pose = "spar"
	if flat.length() < 0.95: # hold a neck's length apart
		var back := position - flat.normalized() * (0.95 - flat.length()) * minf(delta * 6.0, 1.0)
		if Game.world.is_open(back):
			position = Vector3(back.x, position.y, back.z)
	model.speed = 0.0
	if randf() < delta * 1.5: # leap at the rival, wings out
		var spot := position + flat.normalized().rotated(Vector3.UP, randf_range(-1.6, 1.6)) * randf_range(-0.1, 0.25)
		if Game.world.is_open(spot):
			_hop_toward(Vector3(spot.x, Game.world.floor_y(spot), spot.z), 0.4)
			if randf() < 0.4:
				cry("squawk", -6.0, 25.0)
	if _timer <= 0.0 and id < _rival.id: # one bird of the pair decides it
		var foe := _rival
		var winner := Game.settle_duel(self, foe)
		var loser := foe if winner == self else self
		winner._swagger = randf_range(20.0, 50.0)
		loser._swagger = randf_range(40.0, 100.0)
		loser.state = IDLE
		loser._go(WALK, Game.world.random_open(loser.position + (loser.position - winner.position).normalized() * 6.0, 1.5), 8.0)
		loser.model.flap = 0.6
		winner.crow()


func defend(beast: Predator) -> void:
	_beast = beast
	on_guard = true
	_timer = 40.0
	if state == ROOST:
		Game.world.release_roost(self)
		_hop_toward(Game.world.nearest_open(_home_coop().position + Vector3(randf_range(-1.0, 0.2), 0, 0.7)) + Vector3.UP * 0.08, 0.4)
	state = GUARD
	_path.clear()
	cry("squawk", 2.0, 50.0)


func _guard(delta: float) -> void:
	model.pose = "walk"
	if not is_instance_valid(_beast) or _beast.state == Predator.FLEE and _beast.position.distance_to(position) > 9.0 or _timer <= 0.0:
		state = IDLE # the next decision sends it back to bed
		_timer = 0.0
		if not is_instance_valid(_beast) or _beast.state == Predator.FLEE:
			cry("crow", 2.0, 90.0)
		return
	var flat := _beast.position - position
	flat.y = 0
	if flat.length() > 0.75:
		if _path.is_empty() or _path[-1].distance_to(_beast.position) > 1.5:
			_path = Game.world.route(position, _beast.position)
		_pick_up_gait(delta, 3.4)
	else: # leap and spur
		face(flat, delta)
		model.speed = 2.4
		model.flap = 1.0
		if randf() < delta * 1.6:
			var side := position + flat.normalized().rotated(Vector3.UP, randf_range(-1.2, 1.2)) * 0.5
			if Game.world.is_open(side):
				_hop_toward(Vector3(side.x, Game.world.floor_y(side), side.z), 0.35)


func _use_nest(delta: float) -> void:
	if _nest >= Game.nests.size():
		state = IDLE
		return
	if not _arrived:
		model.pose = "walk"
		if _pick_up_gait(delta, 1.6):
			_arrived = true
			_hop_toward(Game.world.nest_pos(_nest))
			rotation.y = PI / 2
			_timer = 7.0
			if Game.nests[_nest].brood:
				state = BROOD
		return
	model.pose = "sit"
	model.speed = 0.0
	if _timer <= 0.0:
		_lay_in(_nest)
		cry("cackle", 0.0, 35.0)
		_hop_toward(Game.world.nearest_open(position + Vector3(-0.95, 0, 0)) + Vector3.UP * 0.08)
		_go(WALK, position)
		_path = Game.world.route(_hop_to, Game.world.random_open(Game.world.nest_pos(_nest) + Vector3(-1.5, 0, 6), 3.0))


# --- played by the user ------------------------------------------------------

func steer(delta: float, wish: Vector3, run: bool, jump: bool) -> void:
	var world := Game.world
	var pace := 2.8 if run else 1.4
	if model.pose in ["walk", "sleep"] or wish.length() > 0.1:
		model.pose = "walk"
	model.speed = pace if wish.length() > 0.1 else 0.0
	if wish.length() > 0.1:
		var test := func(p: Vector3) -> bool: return world.is_open(p) or (species() == "duck" and World.in_pond(p, 5.4))
		var moved := world.slide(position, wish * pace * delta, test)
		position.x = moved.x
		position.z = moved.z
		face(wish, delta)
	var ground := world.floor_y(position)
	if species() == "duck" and World.in_pond(position):
		ground = world.float_y(position, model.scale.x)
	if jump and position.y <= ground + 0.02:
		_fall = 3.4
		model.flap = 1.0
		Sfx.play_at("flap", position, 1.0, -4.0)
	elif jump and _fall < 0.0:
		_fall = maxf(_fall, -0.9) # flutter down
		model.flap = 0.6
	_fall -= 8.0 * delta
	position.y = maxf(position.y + _fall * delta, ground)
	if position.y <= ground:
		_fall = 0.0
