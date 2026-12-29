extends Node
## Farm state, economy, clock and saving.

signal said(text: String)
signal egg_changed

const DAY_SECONDS := 600.0
const HOURS_PER_SEC := 24.0 / DAY_SECONDS
var save_path := "user://farm.json"
const COOPS := [{"cap": 12, "width": 5.0, "nests": 4, "cost": 0}, {"cap": 24, "width": 6.5, "nests": 6, "cost": 400}, {"cap": 40, "width": 8.5, "nests": 8, "cost": 1100}]
const INCUBATORS := [{"cap": 6, "cost": 0}, {"cap": 12, "cost": 220}, {"cap": 24, "cost": 600}]
const HATCH_HOURS := 48.0
const CHICK_DAYS := 1.5
const ADULT_DAYS := 4.0
const LAND := [{"half": 42.0, "cost": 0}, {"half": 58.0, "cost": 800}, {"half": 76.0, "cost": 2000}]
const BIRDS_PER_ROOSTER := 10
const CAN_MAX := 3
const MEAT_PRICE := 5.0
const GOAT_CAP := 10
const HAY_MAX := 120.0
const SUPPLIES := {
	"feed": {"name": "Layer feed (50 lb bag)", "cost": 10, "amount": 60, "about": "Fills the feeder"},
	"bulk": {"name": "Bulk feed (5 bags)", "cost": 42, "amount": 300, "about": "Better value for a big flock"},
	"grain": {"name": "Scratch grain (10 handfuls)", "cost": 6, "amount": 10, "about": "Toss it and the flock comes running"},
	"worms": {"name": "Dried mealworms (8 treats)", "cost": 8, "amount": 8, "about": "Hand-feed to earn trust fast"},
	"ball": {"name": "Peck ball", "cost": 12, "amount": 1, "about": "Throw it and chickens chase it"},
	"hay": {"name": "Hay (2 bales)", "cost": 14, "amount": 40, "about": "Fills the hay rack for goats"},
}
const NAMES := ["Henrietta", "Pearl", "Goldie", "Dottie", "Maple", "Hazel", "Clementine", "Biscuit", "Nugget", "Pepper", "Juniper", "Olive", "Marigold", "Penny", "Ginger", "Mabel", "Poppy", "Waffles", "Clover", "Ruby", "Willow", "Daisy", "Butters", "Fern", "Honey", "Tilly", "Opal", "Winnie", "Birdie", "Peaches"]
const ROO_NAMES := ["Rusty", "Duke", "Colonel", "Hank", "Gus", "Boone", "Otis", "Rooster Cogburn", "Chester", "Elvis", "Wyatt", "Moses", "Jasper", "Banjo", "Sarge", "Clyde", "Amos", "Ranger", "Buck", "Earl"]

const DOE_NAMES := ["Nanny", "Buttercup", "Heidi", "Clarabelle", "Primrose", "Luna", "Bramble", "Ivy", "Dolly", "Mocha", "Snowdrop", "Sage", "Thistle", "Pippa", "Truffle"]
const BUCK_NAMES := ["Billy", "Gruff", "Bucky", "Ramsey", "Oscar", "Thor", "Bandit", "Waldo", "Murphy", "Ziggy", "Angus", "Bruno", "Cosmo", "Rocky", "Figaro"]

var money := 250.0
var day := 1
var hour := 7.0
var raining := false
var stock := {}
var eggs: Array = []
var incubator: Array = []
var incubator_level := 0
var coops: Array = []
var land := 0
var feeder := 70.0
var water := 80.0
var hay := 40.0
var nests: Array = []
var meat := 0.0
var owned := {}
var bugs_eaten := {}
var stats := {}
var next_id := 1

var chickens: Array[Chicken] = []
var goats: Array[Goat] = []
var bugs: Array[Bug] = []
var patches: Array[GrainPatch] = []
var balls: Array[PeckBall] = []
var predators: Array[Predator] = []
var duels := {} # "low id-high id" of two roosters -> id of the winner
var raid_in := -1.0 # hours until a predator turns up, or negative for none
var skipping := false
var world: World
var player: Player
var ui: Control
var main: Node3D
var persist := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	reset()
	var keys := {"forward": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D, "run": KEY_SHIFT, "jump": KEY_SPACE, "crouch": KEY_C,
		"use": KEY_E, "carry": KEY_Q, "become": KEY_V, "flock": KEY_TAB, "book": KEY_B, "help": KEY_H, "eggs": KEY_G,
		"tool1": KEY_1, "tool2": KEY_2, "tool3": KEY_3, "tool4": KEY_4}
	for action in keys:
		InputMap.add_action(action)
		var ev := InputEventKey.new()
		ev.physical_keycode = keys[action]
		InputMap.action_add_event(action, ev)


func reset() -> void:
	money = 250.0
	day = 1
	hour = 7.0
	raining = false
	stock = {"feed": 60, "grain": 10, "worms": 6, "ball": 1, "hay": 0, "can": CAN_MAX}
	eggs = []
	incubator = []
	incubator_level = 0
	coops = [{"site": 0, "level": 0}]
	land = 0
	nests = []
	raid_in = -1.0
	duels = {}
	feeder = 70.0
	water = 80.0
	hay = 40.0
	meat = 0.0
	owned = {}
	bugs_eaten = {}
	stats = {"laid": 0, "hatched": 0, "sold": 0, "earned": 0.0, "butchered": 0, "defended": 0, "lost": 0, "kids": 0}
	next_id = 1
	set_nests()


func set_nests() -> void:
	## Nest boxes are only ever added, so hens keep their place.
	for i in coops.size():
		for slot in COOPS[int(coops[i].level)].nests:
			if not nests.any(func(n): return int(n.coop) == i and int(n.slot) == slot):
				nests.append({"eggs": [], "brood": false, "sitter": 0, "coop": i, "slot": slot})


func say(text: String) -> void:
	said.emit(text)


func capacity() -> int:
	var total := 0
	for c in coops:
		total += COOPS[int(c.level)].cap
	return total


func store_max() -> float:
	## Feeders and waterers are linked, and bigger coops hold more.
	return capacity() * 10.0


func has_room(extra := 1) -> bool:
	return chickens.size() + extra <= capacity()


func daylight() -> float:
	return smoothstep(5.2, 7.0, hour) * (1.0 - smoothstep(18.8, 20.6, hour))


func sun_height() -> float:
	## Angle of the sun above the horizon in radians, negative at night.
	if hour >= 6.0 and hour <= 20.0:
		return sin((hour - 6.0) / 14.0 * PI) * 1.1
	return -sin(fposmod(hour - 20.0, 24.0) / 10.0 * PI) * 0.8


func is_bedtime() -> bool:
	return hour >= 18.9 or hour < 5.8


func spend(cost: float) -> bool:
	if money < cost:
		say("Not enough money. You need $%d." % ceili(cost))
		return false
	money -= cost
	return true


func earn(amount: float) -> void:
	money += amount
	stats.earned += amount
	Sfx.play("coin")


# --- clock -------------------------------------------------------------------

func advance(hours: float) -> void:
	var before := hour
	hour += hours
	if before < 5.0 and hour >= 5.0:
		raining = randf() < 0.22
	elif raining and randf() < hours * 0.12:
		raining = false
	if before < 20.0 and hour >= 20.0 and day >= 2 and randf() < 0.6:
		raid_in = randf_range(2.2, 8.0)
	if raid_in >= 0.0:
		raid_in -= hours
		if raid_in < 0.0:
			_raid()
	if hour >= 24.0:
		hour -= 24.0
		for key in duels.keys(): # now and then a beaten rooster tries again
			if randf() < 0.08:
				duels.erase(key)
		day += 1
		say("Day %d" % day)
	_incubate(hours)


func skip(hours: float) -> void:
	## Coarse simulation used for sleeping and napping.
	skipping = true
	for p in predators.duplicate():
		p.queue_free()
		_quick_raid(p.kind)
	var left := hours
	while left > 0.0:
		var step := minf(left, 0.25)
		left -= step
		advance(step)
		for c in chickens.duplicate():
			c.live(step)
			c.quick_day()
		for g in goats.duplicate():
			g.live(step)
			g.quick_day()
	skipping = false
	for c in chickens:
		c.settle()
	for g in goats:
		g.settle()


func _incubate(hours: float) -> void:
	for egg in incubator.duplicate():
		egg.progress += hours
		if egg.progress >= HATCH_HOURS and has_room():
			incubator.erase(egg)
			hatch(egg, world.incubator_pos + Vector3(randf_range(-0.6, 0.6), 0, 1.0))
			egg_changed.emit()


func hatch(egg: Dictionary, where: Vector3, mother := 0) -> Chicken:
	var female := randf() < 0.55
	stats.hatched += 1
	var c := add_chicken(egg.dna, female, 0.0, where)
	c.mother = mother
	Sfx.play_at("hatch", where, 1.0, 0.0)
	say("%s hatched, a %s %s!" % [c.title, Breeds.title(egg.dna), c.kind_name().to_lower()])
	return c


# --- eggs --------------------------------------------------------------------

func make_egg(hen: Chicken) -> Dictionary:
	var fertile := not hen.sire.is_empty() and hen.sire_days > 0.0
	var quality: float = clampf(hen.dna.genes.quality * (0.6 + 0.4 * hen.condition()), 0.4, 2.0)
	stats.laid += 1
	return {"shell": hen.dna.egg, "quality": quality, "fertile": fertile, "progress": 0.0, "mother": hen.title,
		"breed": Breeds.title(hen.dna), "dna": Breeds.cross(hen.dna, hen.sire) if fertile else {}}


func egg_price(egg: Dictionary) -> float:
	return Breeds.EGG_PRICES[egg.shell] * egg.quality * (1.5 if egg.fertile else 1.0)


func gather(index: int) -> int:
	var nest: Dictionary = nests[index]
	var n: int = nest.eggs.size()
	eggs.append_array(nest.eggs)
	nest.eggs = []
	nest.brood = false
	egg_changed.emit()
	if n > 0:
		Sfx.play("pop")
		say("Gathered %d egg%s" % [n, "" if n == 1 else "s"])
	return n


func toggle_set(index: int) -> void:
	var nest: Dictionary = nests[index]
	if nest.brood:
		nest.brood = false
		say("Nest %d is back to normal" % (index + 1))
	elif not nest.eggs.any(func(e): return e.fertile):
		say("No fertile eggs here. A hen needs time with a rooster first.")
	else:
		nest.brood = true
		say("A hen will sit on nest %d until the eggs hatch" % (index + 1))


func incubate_egg(egg: Dictionary) -> void:
	if not egg.fertile:
		say("That egg is not fertile")
	elif incubator.size() >= INCUBATORS[incubator_level].cap:
		say("The incubator is full")
	else:
		eggs.erase(egg)
		incubator.append(egg)
		Sfx.play("pop")
		egg_changed.emit()


func sell_eggs(keep_fertile: bool) -> void:
	var total := 0.0
	var n := 0
	for egg in eggs.duplicate():
		if keep_fertile and egg.fertile:
			continue
		total += egg_price(egg)
		n += 1
		eggs.erase(egg)
	if n > 0:
		earn(total)
		say("Sold %d eggs for $%d" % [n, roundi(total)])
	egg_changed.emit()


# --- chickens ----------------------------------------------------------------

func add_chicken(dna: Dictionary, female: bool, age: float, where: Vector3, title := "") -> Chicken:
	var c := Chicken.new()
	c.id = next_id
	next_id += 1
	c.dna = dna
	c.female = female
	c.age = age
	if title == "":
		var pool := (NAMES if female else ROO_NAMES).duplicate()
		pool.shuffle()
		title = pool[0]
		for option in pool:
			if not chickens.any(func(o): return o.title == option):
				title = option
				break
	c.title = title
	if dna.breed != "mix" and not owned.has(dna.breed):
		owned[dna.breed] = day
		if day > 1 or chickens.size() > 3:
			say("New breed in your book: %s" % Breeds.title(dna))
	place_chicken(c, where)
	return c


func place_chicken(c: Chicken, where: Vector3) -> void:
	chickens.append(c)
	main.add_child(c)
	c.global_position = Vector3(where.x, world.floor_y(where), where.z)


func buy_price(id: String, chick: bool) -> float:
	return roundf(Breeds.LIST[id].price * (0.35 if chick else 1.0))


func buy_chicken(id: String, variety: int, female: bool, chick: bool) -> Chicken:
	if not has_room():
		say("The coop is full. Upgrade it or sell some birds.")
		return null
	if not spend(buy_price(id, chick)):
		return null
	var c := add_chicken(Breeds.make(id, variety), female, 0.2 if chick else ADULT_DAYS + 1.0, world.gate_pos + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)))
	Sfx.play("coin")
	say("%s the %s has arrived by the market stand" % [c.title, Breeds.title(c.dna)])
	return c


func remove_chicken(c: Chicken) -> void:
	if player.avatar == c:
		player.stop_being()
	if player.held == c:
		player.held = null
	for other in chickens:
		if other.mate == c.id:
			other.mate = 0
	world.release_roost(c)
	chickens.erase(c)
	c.queue_free()


func sell_chicken(c: Chicken) -> void:
	var value := c.value()
	stats.sold += 1
	say("Sold %s for $%d" % [c.title, roundi(value)])
	remove_chicken(c)
	earn(value)


func butcher(c: Chicken) -> float:
	var pounds := c.meat_yield()
	if pounds <= 0.0:
		say("%s is too young to butcher" % c.title)
		return 0.0
	meat += pounds
	stats.butchered += 1
	main.feather_puff(c.global_position + Vector3.UP * 0.3, Color(str(c.dna.look.base)))
	say("%s was butchered: %.1f lb of meat to sell" % [c.title, pounds])
	remove_chicken(c)
	return pounds


func sell_meat() -> void:
	if meat <= 0.0:
		return
	var total := meat * MEAT_PRICE
	say("Sold %.1f lb of meat for $%d" % [meat, roundi(total)])
	meat = 0.0
	earn(total)


func buy_supply(id: String) -> void:
	if spend(SUPPLIES[id].cost):
		stock["feed" if id == "bulk" else id] += SUPPLIES[id].amount
		Sfx.play("coin")


func fill_feeder() -> void:
	var amount := minf(store_max() - feeder, stock.feed)
	if amount < 1.0:
		say("The feeder is full" if stock.feed >= 1 else "Out of feed. Buy a bag at the market stand.")
		return
	feeder += amount
	stock.feed -= int(ceilf(amount))
	Sfx.play("scatter", 0.7)
	say("Filled the feeder")


func fill_water() -> void:
	if water > store_max() - 1.0:
		say("The waterer is full")
	elif stock.can <= 0:
		say("Your watering can is empty. Refill it at the red pump.")
	else:
		stock.can -= 1
		water = minf(store_max(), water + maxf(60.0, store_max() / 3.0))
		Sfx.play("pour")
		say("Topped up the waterer")


# --- goats -------------------------------------------------------------------

func add_goat(dna: Dictionary, female: bool, age: float, where: Vector3) -> Goat:
	var g := Goat.new()
	g.id = next_id
	next_id += 1
	g.dna = dna
	g.female = female
	g.age = age
	var pool := (DOE_NAMES if female else BUCK_NAMES).duplicate()
	pool.shuffle()
	g.title = pool[0]
	for option in pool:
		if not goats.any(func(o): return o.title == option):
			g.title = option
			break
	while goats.any(func(o): return o.bed == g.bed):
		g.bed += 1
	place_goat(g, where)
	return g


func place_goat(g: Goat, where: Vector3) -> void:
	goats.append(g)
	main.add_child(g)
	g.global_position = Vector3(where.x, world.floor_y(where), where.z)


func goat_price(id: String, kid: bool) -> float:
	return roundf(GoatBreeds.LIST[id].price * (0.4 if kid else 1.0))


func buy_goat(id: String, coat: int, female: bool, kid: bool) -> Goat:
	if goats.size() >= GOAT_CAP:
		say("The goat shed is full. Sell a goat to make room.")
		return null
	if not spend(goat_price(id, kid)):
		return null
	var g := add_goat(GoatBreeds.make(id, coat), female, 0.2 if kid else Goat.ADULT_DAYS + 1.0, world.nearest_open(world.gate_pos + Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1.5, 1.5))))
	Sfx.play("coin")
	say("%s the %s goat has arrived by the market stand" % [g.title, GoatBreeds.title(g.dna)])
	return g


func sell_goat(g: Goat) -> void:
	var price := g.value()
	for other in goats:
		if other.mate == g.id:
			other.mate = Goat.ANY_BUCK
	goats.erase(g)
	g.queue_free()
	say("Sold %s for $%d" % [g.title, roundi(price)])
	earn(price)


func fill_hay() -> void:
	var amount := minf(HAY_MAX - hay, stock.hay)
	if amount < 1.0:
		say("The hay rack is full" if stock.hay >= 1 else "Out of hay. Buy some at the market stand.")
		return
	hay += amount
	stock.hay = maxi(int(stock.hay) - ceili(amount), 0)
	Sfx.play("scatter", 0.6)
	say("Filled the hay rack")


# --- property ----------------------------------------------------------------

func _rebuild() -> void:
	set_nests()
	var unsettled := chickens.filter(func(c): return c.state in [Chicken.ROOST, Chicken.NEST, Chicken.BED] or world.in_coop(c.position))
	world.sync()
	for c in unsettled:
		c.settle()
	Sfx.play("hatch")


func upgrade_coop(i := 0) -> void:
	var next := int(coops[i].level) + 1
	if next < COOPS.size() and spend(COOPS[next].cost):
		coops[i].level = next
		_rebuild()
		say("Coop %d is bigger. Your farm has room for %d birds." % [i + 1, capacity()])


func open_sites() -> Array:
	## Plots on your land without a coop yet.
	return range(World.SITES.size()).filter(func(s): return World.SITES[s].land <= land and not coops.any(func(c): return int(c.site) == s))


func build_coop(site: int) -> void:
	if site in open_sites() and spend(World.SITES[site].cost):
		coops.append({"site": site, "level": 0})
		_rebuild()
		say("New coop built: %s. Your farm has room for %d birds." % [World.SITES[site].name, capacity()])


func buy_land() -> void:
	if land + 1 < LAND.size() and spend(LAND[land + 1].cost):
		land += 1
		_rebuild()
		say("The fence moves out! Your property is now %d by %d metres." % [LAND[land].half * 2, LAND[land].half * 2])


# --- predators ---------------------------------------------------------------

func roosters() -> Array:
	return chickens.filter(func(c): return c.is_rooster() and c.health > 25.0)


func duel_key(a: Chicken, b: Chicken) -> String:
	return "%d-%d" % [mini(a.id, b.id), maxi(a.id, b.id)]


func outranks(a: Chicken, b: Chicken) -> bool:
	return int(duels.get(duel_key(a, b), 0)) == a.id


func pecking_order() -> Array:
	## Grown roosters, top bird first, ranked by the rivals each has beaten.
	var males := chickens.filter(func(c): return c.is_rooster())
	var wins := {}
	for c in males:
		wins[c] = males.filter(func(o): return o != c and outranks(c, o)).size()
	males.sort_custom(func(a, b): return wins[a] > wins[b] or (wins[a] == wins[b] and a.id < b.id))
	return males


func settle_duel(a: Chicken, b: Chicken) -> Chicken:
	## Size, health and hardiness count, with some luck.
	var power := func(c: Chicken) -> float: return c.weight() * c.dna.genes.hardy * (0.5 + c.health / 200.0) * randf_range(0.7, 1.3)
	var winner: Chicken = a if power.call(a) >= power.call(b) else b
	var loser := b if winner == a else a
	var known := duels.has(duel_key(a, b))
	duels[duel_key(a, b)] = winner.id
	winner.happy = minf(winner.happy + 6.0, 100.0)
	loser.happy = maxf(loser.happy - 5.0, 0.0)
	loser.health = maxf(loser.health - 4.0, minf(loser.health, 40.0))
	if not known:
		say("%s put %s in his place. Top rooster: %s." % [winner.title, loser.title, pecking_order()[0].title])
	return winner


func guards_needed() -> int:
	return maxi(1, ceili(chickens.size() / float(BIRDS_PER_ROOSTER)))


func _defended() -> bool:
	## Enough roosters always win. Too few might still get lucky.
	var have := roosters().size()
	var need := guards_needed()
	# Guineas shriek at anything that moves, which gives the roosters a head start.
	return have >= need or randf() < (0.85 if has_lookout() else 0.6) * have / need


func has_lookout() -> bool:
	return chickens.any(func(c): return c.species() == "guinea" and c.stage() != "chick")


func _raid() -> void:
	if chickens.is_empty():
		return
	var kind: String = Predator.KINDS.keys().pick_random()
	if skipping:
		_quick_raid(kind)
	else:
		main.send_predator(kind, _defended())


func _quick_raid(kind: String) -> void:
	if _defended():
		var team := roosters()
		team.shuffle()
		report_defence(kind, team.slice(0, guards_needed()))
	else:
		var bird := pick_victim(-1)
		if bird:
			lose_bird(bird, kind)


func wake_guards(beast: Predator) -> Array[Chicken]:
	var team: Array[Chicken] = []
	var ready := roosters().filter(func(c): return c.state in [Chicken.ROOST, Chicken.BED])
	ready.sort_custom(func(a, b): return a.position.distance_to(beast.position) < b.position.distance_to(beast.position))
	for c in ready.slice(0, guards_needed()):
		c.defend(beast)
		team.append(c)
	if not team.is_empty():
		say("A %s is prowling! %s." % [Predator.KINDS[beast.kind].name, "The roosters charge out" if team.size() > 1 else "%s charges out" % team[0].title])
	return team


func report_defence(kind: String, team: Array) -> void:
	stats.defended = int(stats.get("defended", 0)) + 1
	var names := team.filter(func(c): return is_instance_valid(c)).map(func(c): return c.title)
	for c in team:
		if is_instance_valid(c):
			c.health = maxf(c.health - randf_range(3.0, 10.0), 30.0)
			c.happy = minf(c.happy + 8.0, 100.0)
	var who: String = "Your roosters" if names.is_empty() or names.size() > 3 else " and ".join(names)
	say("%s drove off a %s!" % [who, Predator.KINDS[kind].name])


func pick_victim(coop: int) -> Chicken:
	## The last two birds are always spared, so a farm can recover.
	if chickens.size() <= 2:
		return null
	var pool := chickens.filter(func(c): return c.state != Chicken.HELD and c != player.avatar and not c.on_guard)
	var near := pool.filter(func(c): return c.home == coop)
	if not near.is_empty():
		pool = near
	return pool.pick_random() if not pool.is_empty() else null


func lose_bird(c: Chicken, kind: String) -> void:
	stats.lost = int(stats.get("lost", 0)) + 1
	main.feather_puff(c.global_position + Vector3.UP * 0.3, Color(str(c.dna.look.base)))
	say("A %s took %s! You need %d rooster%s to guard this flock." % [Predator.KINDS[kind].name, c.title, guards_needed(), "" if guards_needed() == 1 else "s"])
	remove_chicken(c)


func upgrade_incubator() -> void:
	if incubator_level + 1 < INCUBATORS.size() and spend(INCUBATORS[incubator_level + 1].cost):
		incubator_level += 1
		say("The incubator now holds %d eggs" % INCUBATORS[incubator_level].cap)


func count_bug(kind: String) -> void:
	if not bugs_eaten.has(kind):
		say("Bug journal: first %s eaten!" % BugTypes.LIST[kind].name)
	bugs_eaten[kind] = int(bugs_eaten.get(kind, 0)) + 1


# --- saving ------------------------------------------------------------------

const SAVED := ["money", "day", "hour", "raining", "stock", "eggs", "incubator", "incubator_level", "coops", "land", "feeder", "water", "hay", "nests", "meat", "owned", "bugs_eaten", "stats", "next_id", "duels"]


func save_game() -> void:
	if not persist:
		return
	var data := {"version": 1, "flock": chickens.map(func(c): return c.to_dict()), "herd": goats.map(func(g): return g.to_dict())}
	for key in SAVED:
		data[key] = get(key)
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		say("Could not save the farm")
		return
	f.store_string(JSON.stringify(data))


func read_save() -> Dictionary:
	if not FileAccess.file_exists(save_path):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	return data if data is Dictionary and data.has("flock") else {}


func apply_save(data: Dictionary) -> void:
	for key in SAVED:
		if data.has(key):
			set(key, data[key])
	if not stock.has("hay"): # farms saved before goats existed
		stock.hay = 0
	if not data.has("coops"): # farms saved before extra coops existed
		coops = [{"site": 0, "level": int(data.get("coop_level", 0))}]
		for i in nests.size():
			nests[i].coop = 0
			nests[i].slot = i
	set_nests()
