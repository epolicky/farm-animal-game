extends Node
## Gameplay checks:  godot --headless --fixed-fps 30 --path . -- --test
## Screenshots:      godot --path . -- --shots <folder> world|menus|fps

var fails := 0


func _ready() -> void:
	await get_tree().process_frame
	if "--shots" in OS.get_cmdline_user_args():
		await _shots()
	else:
		await _tests()
	get_tree().quit(1 if fails else 0)


func check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func wait_until(test: Callable, seconds: float) -> bool:
	for i in int(seconds * 30):
		if test.call():
			return true
		await get_tree().process_frame
	return false


func _tests() -> void:
	## Parts are independent, so they can run as parallel processes.
	seed(int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 1)
	var parts := {"core": _core, "range": _range, "breed": _breed, "night": _night, "input": _input_events, "land": _land, "raid": _raid, "oldsave": _old_save, "social": _social, "rooster": _rooster, "poultry": _poultry, "goats": _goats}
	var args := OS.get_cmdline_user_args()
	for part in parts:
		if args.size() < 2 or part in args:
			Game.main.new_farm()
			await parts[part].call()
	print("RESULT %d failures" % fails)


func _core() -> void:
	var g := Game
	var w := g.world
	check(Breeds.LIST.values().filter(func(b): return b.get("species", "chicken") == "chicken").size() == 24 and Breeds.LIST.size() == 32, "24 chicken breeds and 8 other poultry defined")
	for id in Breeds.LIST:
		for v in Breeds.LIST[id].v.size():
			for f in [true, false]:
				for s in ["chick", "young", "adult"]:
					var m := ChickenModel.new()
					add_child(m)
					m.build(Breeds.make(id, v), f, s)
					m.animate(0.1)
					m.free()
	check(true, "every breed, variety, sex and age builds a model")
	_gait()

	# Trading
	g.money = 1000.0
	var start := g.chickens.size()
	var hen := g.buy_chicken("brahma", 0, true, false)
	check(g.chickens.size() == start + 1 and g.money == 870.0, "buying a hen charges the listed price")
	hen.title = "Test Name"
	check(Chicken.from_dict(JSON.parse_string(JSON.stringify(hen.to_dict()))).title == "Test Name", "names survive saving")
	var worth := hen.value()
	g.sell_chicken(hen)
	check(g.chickens.size() == start and is_equal_approx(g.money, 870.0 + worth), "selling pays the bird's value")
	var bird := g.buy_chicken("jersey_giant", 0, false, false)
	g.butcher(bird)
	check(g.meat > 5.0 and g.chickens.size() == start, "butchering gives meat and removes the bird")
	var purse := g.money
	g.sell_meat()
	check(g.money > purse and g.meat == 0.0, "meat sells")
	var chick := g.buy_chicken("leghorn", 0, true, true)
	check(g.butcher(chick) == 0.0 and chick in g.chickens, "chicks can't be butchered")

	# Genetics
	var cross := Breeds.cross(Breeds.make("plymouth_rock"), Breeds.make("new_hampshire"))
	check(cross.breed == "delaware", "Plymouth Rock x New Hampshire makes a Delaware")
	var mix := Breeds.cross(Breeds.make("buckeye"), Breeds.make("holland"))
	check(mix.breed == "mix" and Breeds.title(mix).contains(" x "), "other crosses are mixes")
	check(Breeds.cross(Breeds.make("java"), Breeds.make("java")).breed == "java", "pure pairs breed true")

	g.money = 5000.0
	# Upgrades and saving
	g.upgrade_coop()
	g.upgrade_coop()
	check(g.capacity() == 40 and w.coops[0].roosts.size() >= 40 and g.nests.size() == 8, "coop upgrades fit 40 birds")
	check(w.clear_line(w.door_point() - Vector3(0, 0, 3), w.door_point()), "the largest coop's door is walkable")
	var fits := true
	for panel in ["market", "flock", "eggs", "book", "help", "pause"]:
		for t in 5:
			g.ui.open(panel)
			g.ui.tab = t
			g.ui.refresh()
			await get_tree().process_frame
			await get_tree().process_frame
			var rect: Rect2 = g.ui._window.get_global_rect()
			if not g.ui.get_viewport_rect().encloses(rect) or rect.get_center().distance_to(g.ui.get_viewport_rect().get_center()) > 3.0:
				fits = false
				print("  badly placed: ", panel, " ", t, " ", rect)
	g.ui.close()
	check(fits, "all menus open, centred and on screen")
	var data = JSON.parse_string(JSON.stringify({"flock": g.chickens.map(func(c): return c.to_dict()), "money": g.money, "day": g.day, "hour": g.hour, "nests": g.nests, "eggs": g.eggs, "stock": g.stock, "coops": g.coops, "land": g.land, "owned": g.owned, "stats": g.stats, "bugs_eaten": g.bugs_eaten, "next_id": g.next_id}))
	var count := g.chickens.size()
	g.main.load_farm(data)
	await get_tree().process_frame
	check(g.chickens.size() == count and g.coops[0].level == 2, "a saved farm loads back")


func _gait() -> void:
	## Moves a bird at a steady speed and watches its head, wings and body.
	for pace: float in [0.8, 2.6]:
		var m := ChickenModel.new()
		add_child(m)
		m.build(Breeds.make("rhode_island_red"), true, "adult")
		m.speed = pace
		var held := 0
		var thrust := 0
		var spread := 0.0
		var last := 0.0
		var foot := 0.0
		var planted := 0
		for i in 400:
			m.position.z -= pace / 120.0
			m.animate(1.0 / 120.0)
			var z := m._head.global_position.z
			if i > 160:
				var v: float = (last - z) * 120.0 / pace
				held += int(absf(v) < 0.2)
				thrust += int(v > 1.8)
				spread = maxf(spread, absf(m._wings[1].rotation.z))
			last = z
			var f: float = m._feet[0].global_position.z
			planted += int(i > 160 and absf(foot - f) * 120.0 < pace * 0.15)
			foot = f
		if pace < 1.0:
			check(planted > 130, "walking: each foot stays planted without sliding (%d%% of the time)" % (planted * 100 / 239))
			check(held > 130 and thrust > 20 and spread < 0.1, "walking: head holds still %d%% of the time, then thrusts" % (held * 100 / 239))
		else:
			check(m._body.rotation.x < -0.3 and spread > 0.8, "running: body tilts forward and wings flap")
		m.free()
	var bird: Chicken = Game.chickens[0]
	bird.settle()
	bird.set_process(false)
	bird.position = Game.world.nearest_open(Vector3(-13, 0, 6))
	bird._shown = bird.position
	bird._glide = Vector3.ZERO
	var fastest := 0.0
	var jolt := 0.0
	for i in 180: # stand, walk, turn a square corner, stop
		var way := Vector3.RIGHT if i < 80 else Vector3.BACK
		if i > 20 and i < 140:
			bird.position += way * 1.2 / 60.0
			bird.face(way, 1.0 / 60.0)
		var was := bird._glide
		bird._show(1.0 / 60.0)
		jolt = maxf(jolt, (bird._glide - was).length())
		fastest = maxf(fastest, bird._glide.length())
	check(fastest > 1.0 and jolt < 0.3, "birds ease into walking, turning and stopping (largest jolt %.2f of %.1f m/s)" % [jolt, fastest])
	bird.set_process(true)
	for voice: String in ChickenModel.CROWS:
		var crow := AudioStreamWAV.load_from_file("res://sounds/%s.wav" % voice)
		var level := func(at: float) -> float:
			var sum := 0.0
			for k in 880:
				sum += absf(crow.data.decode_s16(int(at * crow.mix_rate + k) * 2)) / 880.0
			return sum
		var beats: Array = ChickenModel.CROWS[voice]
		var last: Array = beats[-1]
		check(beats.all(func(beat): return level.call(beat[0] + beat[1] * 0.5) > 1500.0) and level.call(0.0) < 1200.0 and absf(crow.get_length() - last[0] - last[1]) < 0.12, "recorded %s is heard while the beak is open" % voice)


func _land() -> void:
	var g := Game
	var w := g.world
	g.money = 50000.0
	var before := w.half
	check(g.open_sites() == [1, 2], "two coop sites are open at the start")
	g.build_coop(3)
	check(g.coops.size() == 1, "can't build on land you don't own")
	g.buy_land()
	g.buy_land()
	check(w.half > before + 30.0 and w.is_open(w.nearest_open(Vector3(60, 0, 60))), "land expansion moves the fence and opens the ground")
	for site in [1, 2, 3, 4]:
		g.build_coop(site)
	check(g.coops.size() == 5 and g.capacity() == 60 and g.nests.size() == 20, "four more coops can be built, each with roosts and nests")
	for c in w.coops:
		check(w.route(Vector3(0, 0, 5), c.door_point())[-1].distance_to(c.door_point()) < 0.7 and w.clear_line(c.door_point() - Vector3(0, 0, 3), c.door_point()), "coop %d can be reached and entered" % (c.index + 1))
		check(w.is_open(c._around_station()), "coop %d feeder can be reached" % (c.index + 1))
	while g.has_room():
		g.buy_chicken(Breeds.LIST.keys().pick_random(), 0, randf() < 0.8, false)
	for c in g.chickens:
		c.global_position = w.random_open(Vector3.ZERO, 55.0)
		c.lay = 0.0
	g.hour = 18.8
	await wait_until(func(): return g.hour > 20.74, 90)
	var walked := g.chickens.filter(func(c): return c.state == Chicken.ROOST).size()
	check(walked >= g.chickens.size() * 0.95, "60 birds walk home across five coops (%d)" % walked)
	await wait_until(func(): return g.hour > 21.2, 30)
	var used := {}
	for c in g.chickens:
		used[c.global_position.snappedf(0.01)] = true
	check(g.chickens.all(func(c): return c.state == Chicken.ROOST and w.in_coop(c.position)) and used.size() == 60, "all 60 roost inside, each on its own spot")


func _raid() -> void:
	var g := Game
	g.money = 9000.0
	g.upgrade_coop()
	# Enough roosters: never a loss, however many raids come.
	while g.chickens.size() < 18:
		g.buy_chicken("rhode_island_red", 0, g.roosters().size() >= 2, false)
	check(g.guards_needed() == 2 and g.roosters().size() == 2, "18 birds need 2 roosters")
	g.skipping = true
	for i in 60:
		g._raid()
		for r in g.roosters():
			r.health = 100.0
	check(g.chickens.size() == 18 and g.stats.defended == 60, "enough roosters fight off every raid (60 of 60)")
	# A raid you can watch
	g.skipping = false
	g.hour = 23.0
	for c in g.chickens:
		c.settle()
	for kind in ["fox", "coyote"]:
		g.main.send_predator(kind, true)
		check(await wait_until(func(): return g.chickens.any(func(c): return c.state == Chicken.GUARD), 40), "roosters charge at the %s" % kind)
		check(await wait_until(func(): return g.predators.any(func(p): return p.state == Predator.FIGHT), 30), "they fight the %s" % kind)
		check(await wait_until(func(): return g.predators.is_empty(), 40) and g.chickens.size() == 18, "the %s runs off with nothing" % kind)
		check(await wait_until(func(): return g.chickens.all(func(c): return c.state == Chicken.ROOST), 40), "roosters go back to roost")
	# No roosters
	for r in g.roosters():
		g.sell_chicken(r)
	var count := g.chickens.size()
	g.main.send_predator("raccoon", g._defended())
	check(await wait_until(func(): return g.chickens.size() == count - 1, 60), "with no roosters a predator takes a bird")
	g.skipping = true
	for i in 60:
		g._raid()
	check(g.chickens.size() == 2, "the last two birds are always spared")
	g.skipping = false


func _social() -> void:
	var g := Game
	g.money = 9000.0
	g.upgrade_coop()
	for id in ["jersey_giant", "leghorn"]:
		g.buy_chicken(id, 0, false, false).position = g.chickens[2].position + Vector3(1, 0, 1)
	var hen: Chicken = g.chickens[0]
	for i in 6: # three hatched under a hen, three from the incubator
		var c := g.hatch({"dna": Breeds.make("delaware")}, hen.position + Vector3(randf(), 0, randf()) * (1.0 if i < 3 else 8.0), hen.id if i < 3 else 0)
		c.food = 90.0
		c.water = 90.0
	var chicks := g.chickens.filter(func(c): return c.stage() == "chick")
	for c in g.chickens:
		c.food = 95.0
		c.water = 95.0
		c.lay = 0.0
	g.hour = 8.0
	var near := 0
	var together := 0
	var total := 0
	var sparred := [false]
	var apart := {}
	for i in 30 * 100:
		await get_tree().process_frame
		sparred[0] = sparred[0] or g.chickens.any(func(c): return c.state == Chicken.SPAR and c._arrived)
		if i > 600 and i % 15 == 0:
			for c in chicks:
				total += 1
				var mum: Chicken = c.find_mother()
				near += int(mum != null and mum.position.distance_to(c.position) < 3.0)
				if mum and mum.position.distance_to(c.position) >= 3.0:
					var why := "chick %s / hen %s" % [Chicken.DOING[c.state], Chicken.DOING[mum.state]]
					apart[why] = apart.get(why, 0) + 1
				together += int(chicks.any(func(o): return o != c and o.position.distance_to(c.position) < 2.0))
	if near <= total * 0.85:
		print("apart while: ", apart)
	check(near > total * 0.85, "chicks stay near their hen (%d%% of the time within 3 m)" % (near * 100 / total))
	check(together > total * 0.85, "chicks stay near other chicks (%d%%)" % (together * 100 / total))
	check(sparred[0], "roosters square up and spar")
	var settled: bool = await wait_until(func(): return g.duels.size() >= 3, 160)
	if not settled:
		print("unsettled: ", g.duels, g.chickens.filter(func(c): return c.is_rooster()).map(func(c): return [c.id, Chicken.DOING[c.state], c._swagger, c.health, c.position]))
	check(settled, "all three roosters settle an order")
	var order := g.pecking_order()
	check(order.size() == 3 and order.all(func(c): return c.health >= 40.0), "nobody is badly hurt: %s" % " > ".join(order.map(func(c): return c.title)))
	g.hour = 6.05
	var low := g.sun_height()
	g.hour = 13.0
	check(low > 0.0 and low < 0.1 and g.sun_height() > 1.0, "the sun is on the horizon at 6:00 and high at 1 pm")
	g.hour = 20.1
	check(g.sun_height() < 0.0, "the sun has set after 8 pm")


func _rooster() -> void:
	var g := Game
	var w := g.world
	g.money = 9000.0
	for i in 3:
		g.buy_chicken("leghorn", 0, true, false)
	var hens := g.chickens.filter(func(c): return c.female)
	var roo: Chicken = g.chickens.filter(func(c): return c.is_rooster())[0]
	for c in g.chickens:
		c.food = 95.0
		c.water = 95.0
		c.lay = 0.0
	g.hour = 8.0
	await wait_until(func(): return false, 40)
	# He keeps close to his hens.
	var close := 0
	var total := 0
	var away := {}
	for i in 30 * 40:
		await get_tree().process_frame
		if i % 15 == 0 and roo.state not in [Chicken.HERD, Chicken.COURT]: # fetching or courting a hen at the edge takes him away for a while
			total += 1
			var flock := roo.flock_hens()
			var ok := roo.position.distance_to(Chicken.middle(flock)) < 9.0 and flock.any(func(c): return c.position.distance_to(roo.position) < 5.0)
			close += int(ok)
			if not ok:
				var why: String = Chicken.DOING[roo.state]
				away[why] = away.get(why, 0) + 1
	if close <= total * 0.8:
		print("away while: ", away)
	check(close > total * 0.8, "the rooster stays with his hens (%d%% of the time, apart from herding and courting)" % (close * 100 / total))
	# He turns back a hen that wanders off.
	var stray: Chicken = hens[0]
	var others := hens.filter(func(c): return c != stray)
	stray.position = w.random_open(Chicken.middle(others) + Vector3(16, 0, 0), 1.0)
	stray.state = Chicken.IDLE
	stray._timer = 30.0
	roo._herd_rest = 0.0
	var herded := [false]
	var back: bool = await wait_until(func():
		herded[0] = herded[0] or roo.state == Chicken.HERD
		return stray.position.distance_to(Chicken.middle(others)) < 5.0, 60)
	check(herded[0] and back, "the rooster herds a stray hen back to the flock (%.1f m away)" % stray.position.distance_to(Chicken.middle(others)))
	# He calls the hens to a bug he finds instead of eating it.
	for c in hens:
		c.food = 70.0
		c.position = w.random_open(roo.position, 4.0)
	roo.food = 80.0
	var bug := Bug.new()
	bug.setup("ant", roo.position + Vector3(0.1, 0, 0))
	g.main.add_child(bug)
	g.bugs.append(bug)
	roo._bug = bug
	roo.state = Chicken.HUNT
	roo._timer = 6.0
	var called := [false]
	var bug_id := bug.get_instance_id()
	var hen_food := hens.map(func(c): return c.food)
	var gone: bool = await wait_until(func():
		called[0] = called[0] or roo.state == Chicken.TIDBIT
		return not is_instance_id_valid(bug_id) or (instance_from_id(bug_id) as Node).is_queued_for_deletion(), 20)
	var fed := false
	for i in hens.size():
		fed = fed or hens[i].food > hen_food[i] + 1.0
	check(called[0] and gone and fed and roo.food < 80.0, "the rooster clucks over a bug and a hen eats it")


func _poultry() -> void:
	var g := Game
	g.money = 20000.0
	g.upgrade_coop()
	var flock := {}
	for id in ["pekin", "guinea", "bourbon_red"]:
		flock[id] = [g.buy_chicken(id, 0, true, false), g.buy_chicken(id, 0, false, false)]
	g.buy_chicken("guinea", 1, true, false)
	check(flock.pekin[1].kind_name() == "Drake" and flock.bourbon_red[1].kind_name() == "Tom", "ducks and turkeys have their own names")
	check(flock.pekin[1].can_court(flock.pekin[0]) and not flock.pekin[1].can_court(flock.guinea[0]) and not g.chickens[2].can_court(flock.pekin[0]), "each kind breeds only with its own")
	check(g.roosters().size() == 1, "only roosters count as guards")
	flock.pekin[0].receive(flock.pekin[1])
	var egg := g.make_egg(flock.pekin[0])
	check(egg.fertile and egg.dna.species == "duck" and g.egg_price(egg) > 5.0, "a duck lays a fertile duck egg")
	check(g.hatch(egg, Vector3(-10, 0, 0)).kind_name() == "Duckling", "it hatches into a duckling")
	for c in g.chickens:
		c.food = 95.0
		c.water = 95.0
		c.lay = 0.0
	g.hour = 8.0
	var swam := func() -> bool: return g.chickens.any(func(c): return c.state == Chicken.SWIM and World.in_pond(c.position))
	check(await wait_until(swam, 150), "ducks go for a swim")
	var strayed := [0]
	await wait_until(func():
		strayed[0] += int(g.chickens.any(func(c): return World.in_pond(c.position, 4.0) and c.species() != "duck"))
		return false, 20)
	check(strayed[0] == 0, "other birds stay out of the pond")
	g.hour = 18.8
	await wait_until(func(): return g.hour > 21.0, 90)
	check(g.chickens.all(func(c): return c.state == Chicken.ROOST and g.world.in_coop(c.position)), "ducks, guineas and turkeys sleep in the coop too")
	check(flock.pekin[0].position.y < 0.2 and flock.guinea[0].position.y > 0.4, "ducks bed down in the straw, the rest perch")
	for r in g.roosters():
		r.health = 100.0
	g.main.send_predator("fox", true)
	check(await wait_until(func(): return g.predators.is_empty(), 60), "the farm still sees off a fox")


func _old_save() -> void:
	## A farm saved before extra coops existed must still load.
	var g := Game
	var data := {"money": 77.0, "day": 4, "hour": 9.0, "coop_level": 1, "stock": {"feed": 5, "grain": 1, "worms": 1, "ball": 0, "can": 2},
		"nests": [], "stats": {"laid": 3, "hatched": 1, "sold": 0, "earned": 5.0, "butchered": 0}, "flock": []}
	for i in 6:
		data.nests.append({"eggs": [g.make_egg(g.chickens[0])] if i == 5 else [], "brood": false, "sitter": 0})
	for c in g.chickens:
		var d: Dictionary = c.to_dict()
		d.erase("home")
		data.flock.append(d)
	g.main.load_farm(JSON.parse_string(JSON.stringify(data)))
	await get_tree().process_frame
	check(g.capacity() == 24 and g.nests.size() == 6 and g.nests[5].eggs.size() == 1 and g.chickens.size() == 3 and g.money == 77.0, "a farm from the first version loads with its coop, eggs and birds")
	var real := "user://farm.json"
	if FileAccess.file_exists(real): # read only; never written by tests
		var mine = JSON.parse_string(FileAccess.get_file_as_string(real))
		g.main.load_farm(mine)
		await get_tree().process_frame
		check(g.chickens.size() == mine.flock.size() and is_equal_approx(g.money, mine.money), "the farm currently saved on this PC loads")


func _key(code: Key, hold := 1) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = down
		Input.parse_input_event(ev)
		for i in hold if down else 2:
			await get_tree().process_frame


func _click_button(starts_with: String) -> bool:
	for b in Game.ui.find_children("*", "Button", true, false):
		if b.text.begins_with(starts_with) and b.is_visible_in_tree() and not b.disabled:
			b.pressed.emit()
			await get_tree().process_frame
			await get_tree().process_frame
			return true
	return false


func _input_events() -> void:
	## Drives the game the way a person does: buttons, keys and the save file.
	var g := Game
	g.save_path = "user://test_farm.json"
	g.persist = true
	DirAccess.remove_absolute(g.save_path)
	g.ui.open("title")
	check(await _click_button("New farm as the farmer") and g.ui.current == "help", "title starts a farm and shows the guide")
	await _key(KEY_ESCAPE)
	check(g.ui.current == "", "Esc closes a window")
	var at := g.player.position
	await _key(KEY_W, 30)
	check(at.distance_to(g.player.position) > 2.0, "W walks")
	await _key(KEY_2)
	check(g.player.tool == 1, "2 selects scratch grain")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	Input.parse_input_event(click)
	await get_tree().process_frame
	await get_tree().process_frame
	check(g.stock.grain == 9 and g.patches.size() == 1, "click tosses grain")
	var c: Chicken = g.chickens[0]
	c.position = g.world.nearest_open(g.player.position + Vector3(0, 0, -1.5))
	_look(g.player.position, c.position + Vector3.UP * 0.28)
	c.state = Chicken.IDLE
	await get_tree().process_frame
	await _key(KEY_E)
	check(g.ui.current == "flock" and g.ui.subject == c, "E on a bird opens its details")
	var edit: LineEdit = g.ui.find_children("*", "LineEdit", true, false).filter(func(e): return e.is_visible_in_tree())[0]
	edit.text = "Princess Lay-a"
	await _click_button("Save name")
	check(c.title == "Princess Lay-a", "a bird can be renamed")
	var birds := g.chickens.size()
	g.ui.open("flock", g.chickens[1])
	await _click_button("Butcher")
	check(g.chickens.size() == birds and g.ui._dialog != null, "butchering asks first")
	for b in g.ui._dialog.find_children("*", "Button", true, false):
		if b.text == "Butcher":
			b.pressed.emit()
	await get_tree().process_frame
	check(g.chickens.size() == birds - 1 and g.meat > 0.0, "confirming butchers the bird")
	await _key(KEY_ESCAPE)
	await _key(KEY_V)
	check(g.player.avatar != null, "V becomes a chicken")
	at = g.player.position
	await _key(KEY_W, 30)
	check(at.distance_to(g.player.position) > 0.8, "W runs as a chicken")
	await _key(KEY_E, 25)
	await _key(KEY_Q)
	await _key(KEY_V)
	check(g.player.avatar == null, "V returns to the farmer")
	await _key(KEY_ESCAPE)
	check(g.ui.current == "pause" and get_tree().paused, "Esc pauses")
	await _click_button("Save")
	g.ui.close()
	var cash := g.money
	var saved := g.chickens.size()
	g.main.new_farm()
	g.ui.open("title")
	check(await _click_button("Continue"), "title offers the saved farm")
	check(g.chickens.size() == saved and is_equal_approx(g.money, cash) and g.chickens.any(func(b): return b.title == "Princess Lay-a"), "the save file restores birds, names and money")
	DirAccess.remove_absolute(g.save_path)
	g.persist = false

	# Picking an item far down a list rebuilds the window; the list stays put.
	g.ui.open("market")
	await get_tree().process_frame
	var list: ScrollContainer = g.ui._window.find_children("*", "ScrollContainer", true, false)[0]
	list.scroll_vertical = 100000
	await get_tree().process_frame
	var bottom := list.scroll_vertical
	var picks := list.find_children("*", "Button", true, false)
	picks[picks.size() - 1].pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	list = g.ui._window.find_children("*", "ScrollContainer", true, false)[0]
	check(bottom > 0 and list.scroll_vertical == bottom, "picking from the bottom of a list keeps it scrolled down")
	await get_tree().create_timer(0.3).timeout
	list.scroll_vertical = 200
	await get_tree().process_frame
	check(g.ui._scroll_at == 200, "scrolling after a pick is remembered")
	# On some computers part of the layout comes a frame late and briefly makes
	# the list's box taller; the list must still end where it was.
	list.scroll_vertical = 100000
	await get_tree().process_frame
	picks = list.find_children("*", "Button", true, false)
	picks[picks.size() - 1].pressed.emit()
	await get_tree().process_frame
	list = g.ui._window.find_children("*", "ScrollContainer", true, false)[0]
	var tall := list.custom_minimum_size
	list.custom_minimum_size.y = 1400
	await get_tree().process_frame
	list.custom_minimum_size = tall
	await get_tree().create_timer(0.3).timeout
	check(list.scroll_vertical == bottom and g.ui._scroll_at == bottom, "a late layout pass doesn't move a list to the middle")
	# Selling the last animal makes the list shorter; it stays at the bottom.
	for i in 12:
		g.add_chicken(Breeds.make("leghorn", 0), true, 40.0, Vector3(i, 0, 3))
	g.ui.tab = 4
	g.ui.refresh()
	await get_tree().process_frame
	list = g.ui._window.find_children("*", "ScrollContainer", true, false)[0]
	list.scroll_vertical = 100000
	await get_tree().process_frame
	var sells := list.find_children("*", "Button", true, false)
	sells[sells.size() - 1].pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	list = g.ui._window.find_children("*", "ScrollContainer", true, false)[0]
	var end := list.get_v_scroll_bar().max_value - list.get_v_scroll_bar().page
	check(end > 0 and list.scroll_vertical == int(end), "selling the last animal keeps the list at the bottom")
	g.ui.close()


func _range() -> void:
	var g := Game
	var w := g.world
	var far := 0.0
	var bugs_before := 0
	for i in 30 * 150: # 2.5 real minutes, 6 game hours
		await get_tree().process_frame
		for c in g.chickens:
			far = maxf(far, c.position.distance_to(w.door_point()))
			if not w.is_open(c.position) and c.state not in [Chicken.ROOST, Chicken.BROOD, Chicken.NEST] and c._hop >= 1.0:
				bugs_before += 1
	var eaten := 0
	for k in g.bugs_eaten:
		eaten += g.bugs_eaten[k]
	check(far > 9.0, "birds range across the yard (max %.0f m from the coop)" % far)
	check(eaten > 5, "birds hunt bugs (%d eaten, %d kinds)" % [eaten, g.bugs_eaten.size()])
	check(bugs_before < 40, "birds stay out of walls (%d bad frames)" % bugs_before)

	# Food, water, grain, ball
	var h: Chicken = g.chickens[0]
	h.food = 10.0
	h.lay = 0.0
	check(await wait_until(func(): return h.food > 60.0, 60), "a hungry bird walks to the feeder and eats")
	h.water = 10.0
	check(await wait_until(func(): return h.water > 60.0, 60), "a thirsty bird drinks")
	for c in g.chickens:
		c.food = 60.0
	var patch := GrainPatch.new()
	patch.position = h.position + Vector3(2, 0, 2)
	g.main.add_child(patch)
	check(await wait_until(func(): return not is_instance_valid(patch) or patch.left < 14, 30), "birds eat tossed grain")
	var ball := PeckBall.new()
	ball.position = h.position + Vector3(1.5, 0.6, 0)
	ball.velocity = Vector3(1, 0, 0)
	for c in g.chickens:
		c.food = 99.0
	g.main.add_child(ball)
	check(await wait_until(func(): return g.chickens.any(func(c): return c.state == Chicken.PLAY), 15), "birds chase the ball")


func _breed() -> void:
	var g := Game
	var w := g.world
	var h: Chicken = g.chickens[0]
	g.hour = 9.0
	for c in g.chickens:
		c.water = 95.0
	var roo: Chicken = g.chickens[2]
	h.sire_days = 0.0
	roo._timer = 0.0
	check(await wait_until(func(): return h.sire_days > 0.0, 90), "rooster courts a hen")
	g.hour = 9.0
	h.lay = 1.0
	var laid: int = g.stats.laid
	check(await wait_until(func(): return g.stats.laid > laid, 90), "hen walks to a nest box and lays")
	var idx := -1
	for i in g.nests.size():
		if g.nests[i].eggs.any(func(e): return e.fertile):
			idx = i
	check(idx >= 0, "the egg is fertile")
	if idx >= 0:
		var spare: Dictionary = g.nests[idx].eggs[0].duplicate(true)
		g.toggle_set(idx)
		g.hour = 9.0
		check(await wait_until(func(): return g.chickens.any(func(c): return c.state == Chicken.BROOD), 60), "a hen sits on the clutch")
		var before: int = g.stats.hatched
		g.eggs.append(spare)
		g.incubate_egg(spare)
		check(g.incubator.size() == 1, "fertile egg goes in the incubator")
		g.feeder = 120.0
		g.water = 120.0
		g.skip(50.0)
		check(g.stats.hatched >= before + 2, "eggs hatch under a hen and in the incubator (%d)" % (g.stats.hatched - before))
	g.gather(0)


func _night() -> void:
	var g := Game
	var w := g.world
	# Night: fill the coop, scatter everyone, confirm that all roost
	g.money = 9000.0
	while g.has_room():
		g.buy_chicken(Breeds.LIST.keys().pick_random(), 0, randf() < 0.7, false)
	for n in g.nests:
		n.brood = false
	g.hour = 17.0
	for c in g.chickens:
		c.settle()
		c.global_position = w.random_open(Vector3.ZERO, 36.0)
		c.lay = 0.0
	g.hour = 18.85
	await wait_until(func(): return g.hour > 20.7, 90)
	var walked := g.chickens.filter(func(c): return c.state == Chicken.ROOST).size()
	check(walked >= g.chickens.size() - 1, "birds walk home to roost by dark (%d of %d)" % [walked, g.chickens.size()])
	await wait_until(func(): return g.hour > 21.5, 60)
	check(g.chickens.all(func(c): return c.state == Chicken.ROOST and w.in_coop(c.position)), "every bird is roosting in the coop at night")
	var used := {}
	for c in g.chickens:
		used[c.global_position.snappedf(0.01)] = true
	check(used.size() == g.chickens.size(), "each bird has its own spot on the bars")
	g.hour = 4.9
	var crowed := [false]
	check(await wait_until(func():
		for c in g.main.get_children():
			if c is AudioStreamPlayer3D and c.stream in ChickenModel.CROWS.keys().map(func(id): return Sfx.sounds[id]):
				crowed[0] = true
		return crowed[0], 60), "roosters crow at dawn")
	g.hour = 5.7
	await wait_until(func(): return g.hour > 8.0, 90)
	check(g.chickens.filter(func(c): return not w.in_coop(c.position)).size() > g.chickens.size() * 0.6, "birds leave the coop in the morning")

	# Being a chicken
	var me: Chicken = g.chickens[3]
	g.player.be(me)
	check(g.player.avatar == me and me.state == Chicken.AVATAR, "player becomes a chicken")
	me.position = w.random_open(Vector3(5, 0, 5), 4.0)
	var from := me.position
	for i in 45:
		me.steer(1.0 / 30, Vector3.FORWARD, true, i == 5)
		await get_tree().process_frame
	check(from.distance_to(me.position) > 2.0, "chicken moves under control")
	var bug := Bug.new()
	bug.setup("ladybug", me.position + Vector3(0.2, 0, 0))
	g.main.add_child(bug)
	g.bugs.push_front(bug)
	var n: int = g.bugs_eaten.get("ladybug", 0)
	g.player._peck = 0.0
	g.player.peck()
	check(int(g.bugs_eaten.get("ladybug", 0)) == n + 1, "chicken player eats a bug")
	g.hour = 20.74
	check(await wait_until(func(): return g.hour > 5.9 and g.hour < 8.0 and not g.main._sleeping, 30), "chicken player is sent to roost after dark")
	g.player.stop_being()
	check(g.player.avatar == null and me.state != Chicken.AVATAR, "player returns to being the farmer")



func _snap(name_text: String) -> void:
	for i in 12:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var args := OS.get_cmdline_user_args()
	get_viewport().get_texture().get_image().save_png(args[args.find("--shots") + 1].path_join(name_text + ".png"))


func _gait_strip() -> void:
	## Side-on rows of successive poses: a full walk cycle, a run cycle, then
	## a line-up of other moves.
	var g := Game
	g.ui.close()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	g.hour = 11.0
	for c in g.chickens:
		c.position = Vector3(20, 0, 5)
	for name: String in ["walk", "run", "moves"]:
		var row: Array[Node] = []
		var pace: float = {"walk": 0.8, "run": 2.6, "moves": 0.0}[name]
		for i in 7:
			var m := ChickenModel.new()
			g.main.add_child(m)
			var act: Array = [["peck", "strike"], ["peck", "scratch"], ["walk", "preen"], ["crow", ""], ["sit", ""], ["drink", ""], ["walk", "stand"]][i]
			m.build(Breeds.make("rhode_island_red"), name != "moves" or act[0] != "crow", "adult")
			m._phase = 0.0
			m._time = 0.0
			m.speed = pace
			m.position = Vector3(-15.5 + i * 0.62, 0, 7)
			m.position.y = g.world.height(m.position.x, 7)
			m.rotation.y = PI / 2
			for f in 120:
				m.animate(1.0 / 120.0)
			if name == "moves":
				m.pose = act[0]
				for f in {"crow": 180, "peck": 14}.get(act[0], 90):
					if act[1] != "" and f > 1:
						m._move = act[1]
						m._move_length = 3.0
						if act[1] == "strike":
							m._move_time = 0.3
					m.animate(1.0 / 120.0)
			else:
				var stride := 0.2 * (1.0 + 0.5 * m._run)
				for f in 20:
					m.animate(i / 7.0 * 2.0 * stride / pace / 20.0)
			row.append(m)
		_look(Vector3(-13.6, 0, 9.0), Vector3(-13.6, 0.33, 7))
		g.main.get_viewport().get_camera_3d().fov = 60
		await _snap("gait_" + name)
		for m in row:
			m.free()


func _goats() -> void:
	var g := Game
	var w := g.world
	for id in GoatBreeds.LIST:
		for coat in GoatBreeds.LIST[id].coats.size():
			for f in [true, false]:
				for s in ["kid", "young", "adult"]:
					var m := GoatModel.new()
					add_child(m)
					m.build(GoatBreeds.make(id, coat), f, s)
					m.animate(0.1)
					m.free()
	check(true, "every goat breed, coat, sex and age builds a model")

	# Purchasing
	g.money = 50.0
	check(g.buy_goat("alpine", 0, true, false) == null and g.goats.is_empty() and g.money == 50.0, "a goat you can't afford isn't sold")
	g.money = 1000.0
	var doe := g.buy_goat("alpine", 0, true, false)
	var buck := g.buy_goat("nubian", 0, false, false)
	check(g.goats.size() == 2 and g.money == 600.0 and doe.kind_name() == "Doe" and buck.kind_name() == "Buck", "buying a doe and a buck charges the listed prices")
	check(w.clear_line(World.SHED + Vector3(0, 0, 4), w.goat_bed(2)) and range(g.GOAT_CAP).all(func(i): return w.is_open(w.goat_bed(i))), "the shed can be entered and every bed is free")

	# Feeding
	doe.mate = Goat.NO_BUCK
	g.hour = 8.0
	g.hay = 0.0
	g.stock.hay = 0
	g.fill_hay()
	check(g.hay == 0.0, "an empty barn can't fill the rack")
	g.buy_supply("hay")
	g.fill_hay()
	check(g.hay == 40.0 and g.stock.hay == 0 and g.money == 586.0, "bought hay fills the rack")
	doe.food = 10.0
	doe.water = 90.0
	check(await wait_until(func(): return doe.food > 80.0, 90) and g.hay < 35.0, "a hungry goat walks to the rack and eats hay")
	doe.water = 10.0
	check(await wait_until(func(): return doe.water > 80.0, 60), "a thirsty goat drinks at the trough")
	doe.food = 50.0
	doe.state = Goat.IDLE
	doe._timer = 5.0
	doe._think = 5.0
	g.player.tool = 1
	_look(doe.position + Vector3(0, 0, 2.0), doe.position + Vector3.UP * 0.6)
	await get_tree().process_frame
	await get_tree().process_frame
	check(g.player.focus.get("id", "") == "goat", "the farmer can aim at a goat")
	var grain: int = g.stock.grain
	g.player.use_tool()
	check(doe.food > 59.0 and g.stock.grain == grain - 1 and g.patches.is_empty(), "grain can be fed by hand")
	g.player.interact()
	check(g.ui.current == "flock" and g.ui.tab == 1 and g.ui.goat == doe, "E on a goat opens its details")
	await _click_button("Any buck")
	check(doe.mate == Goat.ANY_BUCK, "a doe's buck can be chosen")
	g.ui.close()

	# Breeding
	doe.food = 20.0
	check(not buck.can_court(doe), "a hungry doe won't breed")
	doe.food = 90.0
	doe.mate = Goat.NO_BUCK
	check(not buck.can_court(doe), "a doe can be kept from breeding")
	doe.mate = buck.id
	g.hour = 9.0
	buck.food = 90.0
	buck.water = 90.0
	doe.water = 90.0
	check(await wait_until(func(): return doe.pregnant(), 120), "the buck courts the doe")
	var copy := Goat.from_dict(JSON.parse_string(JSON.stringify(doe.to_dict())))
	check(copy.pregnant() and copy.title == doe.title and copy.mate == buck.id, "pregnancy survives saving")
	copy.free()
	while g.goats.size() < g.GOAT_CAP:
		g.add_goat(GoatBreeds.make("boer"), true, 1.0, World.SHED + Vector3(0, 0, 6))
	g.money = 1000.0
	check(g.buy_goat("alpine", 0, true, false) == null and g.money == 1000.0, "a full shed takes no more goats")
	doe.due = 0.01
	for i in 30:
		await get_tree().process_frame
	check(g.goats.size() == g.GOAT_CAP and doe.pregnant() and doe.due == 0.0, "birth waits while the shed is full")
	g.sell_goat(g.goats[-1])
	check(await wait_until(func(): return not doe.pregnant(), 5), "the kid is born once there is room")
	var kid: Goat = g.goats[-1]
	check(kid.stage() == "kid" and kid.mother == doe.id and kid.dna.breed == "mix" and GoatBreeds.title(kid.dna).contains(" x ") and doe.rest > 1.9 and g.stats.kids == 1, "a crossbred kid is born and the doe rests")
	var beds := {}
	for x in g.goats:
		beds[x.bed] = true
	check(beds.size() == g.GOAT_CAP, "each goat has its own bed")
	kid.age = 4.999
	await wait_until(func(): return kid._stage == "adult", 5)
	check(kid.stage() == "adult" and kid.kind_name() in ["Doe", "Buck"], "kids grow up")

	# Nights, sleeping through and saving
	g.hour = 18.7
	check(await wait_until(func(): return g.goats.all(func(x): return x.state == Goat.SLEEP), 50) and g.hour < 20.75, "goats walk home at dusk")
	g.hay = 100.0
	g.skip(fposmod(6.0 - g.hour, 24.0))
	check(await wait_until(func(): return g.goats.all(func(x): return x.state != Goat.SLEEP), 30), "goats get up in the morning")
	while g.goats.size() > 2:
		g.sell_goat(g.goats[-1])
	doe.rest = 0.0
	doe.food = 90.0
	g.skip(24.0 * 5)
	check(g.stats.kids >= 2 and g.hay < 100.0, "goats eat and breed while time is skipped")
	g.save_path = "user://test_goats.json"
	g.persist = true
	g.save_game()
	var herd := g.goats.map(func(x): return x.title)
	var hay := g.hay
	g.main.new_farm()
	check(g.goats.is_empty(), "a new farm starts without goats")
	g.main.load_farm(g.read_save())
	check(g.goats.map(func(x): return x.title) == herd and is_equal_approx(g.hay, hay), "the save file restores the herd and hay")
	var old := g.read_save()
	for key in ["herd", "hay"]:
		old.erase(key)
	old.stock.erase("hay")
	g.main.load_farm(old)
	g.buy_supply("hay")
	check(g.goats.is_empty() and g.stock.hay == 40, "farms saved before goats still load")
	DirAccess.remove_absolute(g.save_path)
	g.persist = false


func _look(from: Vector3, at: Vector3) -> void:
	var p := Game.player
	p.position = Vector3(from.x, Game.world.floor_y(from), from.z)
	var d := (at - (p.position + Vector3.UP * 1.6)).normalized()
	p.yaw = atan2(-d.x, -d.z)
	p.pitch = asin(d.y)


func _shots() -> void:
	var g := Game
	var part := OS.get_cmdline_user_args()[-1] # world, menus, fps or gait
	if part == "gait":
		await _gait_strip()
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	g.money = 5000.0
	g.upgrade_coop()
	g.hour = 9.5
	var ids := ["brahma", "wyandotte", "plymouth_rock", "leghorn", "jersey_giant", "ameraucana", "showgirl", "dominique", "buckeye", "pyncheon", "iowa_blue", "american_game"]
	for i in ids.size():
		var c := g.buy_chicken(ids[i], 0, i % 3 != 0, false)
		c.position = Vector3(-15 + (i % 6) * 1.1, 0, 0.5 + (i / 6) * 1.2)
		c.food = 99.0
	g.buy_chicken("delaware", 0, true, true).position = Vector3(-12, 0, 2.6)
	for i in 4:
		g.nests[i].eggs.append(g.make_egg(g.chickens[i + 4]))
	g.egg_changed.emit()
	if part == "world":
		_look(Vector3(-11, 0, 6), Vector3(-13.5, 0.4, -4))
		await _snap("02_yard")
		_look(Vector3(-12.2, 0, 3.4), Vector3(-12.2, 0.2, 1))
		await _snap("03_close")
		_look(Vector3(0, 0, 15), Vector3(4, 1.0, -8))
		await _snap("04_farm")
		_look(Vector3(13.5, 0, 9.5), Vector3(15, 1, 14))
		await _snap("05_stand")
		_look(Vector3(-13.6, 0, -11.2), Vector3(-10.9, 0.6, -11.2))
		await _snap("06_nests")
		g.player.be(g.chickens[4])
		g.player.avatar.position = Vector3(-13, 0, 2)
		g.player.yaw = 0.3
		g.player.pitch = -0.2
		await _snap("10_as_chicken")
		g.player.stop_being()
		g.hour = 21.2
		for c in g.chickens:
			c.settle()
		_look(Vector3(-14, 0, -10.2), Vector3(-14.4, 1.1, -14.3))
		await _snap("11_roost")
		_look(Vector3(-8, 0, 0), Vector3(-14, 1.6, -12))
		await _snap("12_night")
	elif part == "land":
		g.money = 50000.0
		g.hour = 10.0
		_look(Vector3(-13, 0, 14), Vector3(-30, 1.5, 20))
		await _snap("20_pond")
		_look(Vector3(-12, 0, 27), Vector3(8, 1.5, 20))
		await _snap("21_orchard")
		g.buy_land()
		g.buy_land()
		for s in [1, 2, 3, 4]:
			g.build_coop(s)
		_look(Vector3(38, 0, 18), Vector3(22, 1.5, 0))
		await _snap("22_second_coop")
		_look(Vector3(-38, 0, 12), Vector3(-56, 1.5, -8))
		await _snap("23_west_woods")
		_look(Vector3(8, 0, 66), Vector3(-6, 1.0, 40))
		await _snap("24_south_field")
	elif part == "trees":
		g.hour = 10.0
		_look(Vector3(-13, 0, 14), Vector3(-30, 1.5, 20))
		await _snap("20_pond")
		_look(Vector3(-12, 0, 27), Vector3(8, 1.5, 20))
		await _snap("21_orchard")
		_look(Vector3(20, 0, 22), Vector3(34, 2.5, 34))
		await _snap("25_grove")
	elif part == "sky":
		for t in [["30_sunrise", 6.25, Vector3(20, 3, -6)], ["31_sunset", 19.45, Vector3(-60, 5, 8)], ["32_dusk", 20.15, Vector3(-60, 8, 8)], ["33_night", 23.0, Vector3(-30, 25, -40)], ["34_noon", 13.0, Vector3(-40, 14, -30)]]:
			g.hour = t[1]
			_look(Vector3(-4, 0, 12), t[2])
			for i in 60:
				await get_tree().process_frame
			await _snap(t[0])
	elif part == "poultry":
		g.hour = 10.0
		var x := -14.0
		g.money = 20000.0
		g.upgrade_coop()
		g.upgrade_coop()
		for id in ["pekin", "rouen", "cayuga", "guinea", "bronze_turkey", "royal_palm"]:
			for f in [true, false]:
				var c := g.buy_chicken(id, 0, f, false)
				c.set_process(false)
				c.position = Vector3(x, g.world.floor_y(Vector3(x, 0, 6.0 + (0.0 if f else 0.5))), 6.0 + (0.0 if f else 0.5))
				c.rotation.y = 0.5 + PI
				c.model.pose = "strut" if id.contains("turkey") or id == "royal_palm" and not f else "walk"
				if f:
					c.model.pose = "walk"
				for i in 90:
					c.model.animate(0.03)
				x += 0.72
		_look(Vector3(-10.1, 0, 10.4), Vector3(-10.1, 0.3, 6))
		await _snap("50_poultry")
		_look(Vector3(-7.2, 0, 8.6), Vector3(-7.6, 0.45, 6))
		await _snap("51_turkeys")
		var duck := g.buy_chicken("rouen", 0, false, false)
		duck.state = Chicken.SWIM
		duck._arrived = true
		duck._timer = 60.0
		duck.position = World.POND + Vector3(1.0, 0, -2.5)
		duck._path.append(World.POND + Vector3(-1, 0, -2.2))
		_look(Vector3(-25, 0, 12.6), World.POND + Vector3(0, -0.2, -1.5))
		await _snap("52_swim")
	elif part == "fights":
		g.hour = 10.0
		var a: Chicken = g.chickens[2]
		var b := g.buy_chicken("plymouth_rock", 0, false, false)
		a.position = Vector3(-8, 0, 6)
		b.position = Vector3(-7.3, 0, 6)
		_look(Vector3(-7.6, 0, 8.2), Vector3(-7.6, 0.35, 6))
		a._square_up(b)
		b._square_up(a)
		for i in 90:
			await get_tree().process_frame
		await _snap("40_spar")
		var hen: Chicken = g.chickens[0]
		hen.position = Vector3(-3, 0, 9)
		for i in 5:
			g.hatch({"dna": Breeds.make("rhode_island_red")}, hen.position + Vector3(randf() * 0.6, 0, 0.5 + randf() * 0.5), hen.id)
		for i in 200:
			await get_tree().process_frame
		_look(hen.position + Vector3(0.3, 0, 2.2), hen.position + Vector3(0, 0.15, 0))
		await _snap("41_brood")
		g.hour = 19.75
		for kind in Predator.KINDS:
			var p := Predator.new()
			g.main.add_child(p)
			p.setup(kind, g.world.coops[0], true)
			p.set_process(false)
			p.position = Vector3(-10 + 1.4 * Predator.KINDS.keys().find(kind), 0, 8)
			p.position.y = g.world.floor_y(p.position)
			p.rotation.y = 0.9 + PI / 2
		_look(Vector3(-7.9, 0, 11.4), Vector3(-7.9, 0.3, 8))
		await _snap("42_predators")
	elif part == "goats":
		g.hour = 10.0
		var x := -1.5
		for id in GoatBreeds.LIST:
			for f in [true, false]:
				var a := g.add_goat(GoatBreeds.make(id, 0), f, 6.0, World.SHED)
				a.set_process(false)
				a.position = Vector3(x, 0, -19.2)
				a.rotation.y = PI + 0.9
				a.model.pose = ["stand", "graze"][int(x) % 2]
				for i in 60:
					a.model.animate(0.03)
				x += 1.2
		var kid := g.add_goat(GoatBreeds.make("nubian", 0), true, 0.1, World.SHED)
		kid.set_process(false)
		kid.position = Vector3(2.5, 0, -17.8)
		kid.rotation.y = PI + 0.9
		_look(Vector3(2.8, 0, -13.2), Vector3(2.8, 0.8, -20))
		await _snap("60_goats")
		g.ui.open("market")
		g.ui.tab = 1
		g.ui.refresh()
		await _snap("61_goat_market")
		g.ui.open("flock", g.goats[0])
		await _snap("62_goat_details")
		g.ui.close()
		g.hour = 20.9
		g.player.tool = 0
		for a in g.goats:
			a.set_process(true)
			a.settle()
		_look(Vector3(3, 0, -20), Vector3(3, 0.6, -26))
		for i in 60:
			await get_tree().process_frame
		await _snap("63_goat_shed")
	elif part == "menus":
		g.ui.open("title")
		await _snap("01_title")
		g.ui.close()
		g.ui.open("market")
		g.ui._pick = "wyandotte"
		g.ui.refresh()
		await _snap("07_market")
		g.ui.open("flock", g.chickens[1])
		await _snap("08_flock")
		g.ui.open("book")
		await _snap("09_book")
		g.ui.close()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		g.ui.open("eggs")
		await _snap("14_eggs")
		g.ui.open("market")
		g.ui.tab = 3
		g.ui.refresh()
		await _snap("15_property")
		g.ui.close()
		g.player.tool = 1
		_look(Vector3(-13, 0, 3), g.chickens[4].position)
		await _snap("16_hud")
	else:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		g.hour = 10.0
		for c in g.chickens:
			c.settle()
		g.upgrade_coop()
		for full in [false, true]:
			while full and g.has_room():
				g.buy_chicken("wyandotte", 0, true, false)
				g.money = 5000.0
			_look(Vector3(-11, 0, 6), Vector3(-13.5, 0.4, -4))
			for i in 60:
				await get_tree().process_frame
			var t0 := Time.get_ticks_usec()
			for i in 240:
				await get_tree().process_frame
			print("%d birds: %.0f fps" % [g.chickens.size(), 240e6 / (Time.get_ticks_usec() - t0)])
		g.money = 50000.0
		g.buy_land()
		g.buy_land()
		for site in [1, 2, 3, 4]:
			g.build_coop(site)
		while g.has_room():
			g.buy_chicken(Breeds.LIST.keys().pick_random(), 0, randf() < 0.8, false)
		for c in g.chickens:
			c.position = g.world.random_open(Vector3.ZERO, 45.0)
		_look(Vector3(20, 0, 30), Vector3(-10, 0.4, -4))
		for i in 60:
			await get_tree().process_frame
		var t1 := Time.get_ticks_usec()
		for i in 240:
			await get_tree().process_frame
		print("full land, %d birds: %.0f fps" % [g.chickens.size(), 240e6 / (Time.get_ticks_usec() - t1)])
		await _snap("13_full_flock")
