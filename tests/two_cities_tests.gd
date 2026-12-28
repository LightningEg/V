extends "res://tests/cities_tests.gd"
## The second city by itself (owner, 2026-12-28): the cart decides what it carries, the city nobody looks at grows, and
## homes eat Salted fish. Simulation, then the real scene; desktop / headless.
const Far = preload("res://scripts/sim/sim_far_town.gd")
const FISH := "salted_fish"

func _run() -> void:
	_nothing_to_set()
	_by_hand()
	_old_records()
	_stands_in_the_way()
	_fish_at_home()
	_fish_in_the_books()
	_grows()
	_does_not_grow()
	_broken()
	await _scene_grown()
	print("The second city by itself: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

func empty(sim, goods: Array) -> void:
	for good in goods:
		sim.inventory._take(good, sim.inventory.stock_of(good))

func quiet_books(sim) -> Dictionary:
	var book: Dictionary = sim.cities.books
	book["makes"] = []
	book["eats"] = {}
	book["owed"] = {}
	book["wants"] = {}
	book["room"] = 2000
	for good in Ledger.KINDS:
		book["stock"][good] = 0
		book["floor"][good] = 0
	return book

## A House somebody lives in, food for it and people who carry.
func lived_in(sim) -> String:
	built(sim, "house", Vector3(-8, 0, 8))
	sim.autostaff.set_enabled(true)
	sim.housing.refresh()
	for id in sim.housing.house_ids():
		if not sim.housing.residents_of(id).is_empty():
			return id
	return ""

func _nothing_to_set() -> void:
	var sim := two_cities()
	var c = sim.cities
	check(c.send == {"": {}, CITY: {}} and c.hold.is_empty(), "nothing has to be set up")
	var book := quiet_books(sim)
	book["wants"] = {"steel": 30}
	check(c.picks_here().get("steel", 0) == 30, "what the other wants goes there, no more: %s" % [c.picks_here()])
	book["stock"]["steel"] = 30
	check(not c.picks_here().has("steel"), "and nothing once it has that")
	check(not c.picks_there(100).has("steel"), "nor back again")
	# Safe goods and goods that are needed here stay.
	empty(sim, ["steel"])
	sim.inventory.receive_worker("steel", 60, "hq")
	book["stock"]["steel"] = 0
	sim.job_board.safe["steel"] = {"n": 60}
	check(not c.picks_here().has("steel"), "what the player keeps safe stays")
	sim.job_board.safe.erase("steel")
	# A town that came with a few planks keeps them.
	book["stock"]["planks"] = 24
	empty(sim, ["planks"])
	check(not c.picks_there(100).has("planks"), "a young town keeps what it came with")
	# What it makes itself it gives, down to its own use.
	book["makes"] = [{"in": {}, "out": {"powder": 1}, "rate": 1, "got": 0}]
	book["stock"]["powder"] = 9
	book["wants"] = {"powder": 4}
	empty(sim, ["powder"])
	check(c.picks_there(100).get("powder", 0) == 5, "of what it makes it keeps what it uses: %s" % [c.picks_there(100)])
	# Nobody's store is filled.
	sim.inventory.receive_worker("steel", 3000, "hq")
	book["wants"] = {"steel": 300}
	book["room"] = 100
	check(Cities._sum(c.picks_here()) <= 100 - 24 - 9 - 10, "a tenth of the stores stays open: %s" % [c.picks_here()])

func _by_hand() -> void:
	var sim := two_cities()
	var c = sim.cities
	var book := quiet_books(sim)
	book["wants"] = {"steel": 30}
	sim.apply({"cmd": "city", "action": "send", "city": "", "good": "steel", "keep": -1})
	check(c.hold == ["steel"] and not c.picks_here().has("steel"), "told to leave it alone it does")
	sim.apply({"cmd": "city", "action": "send", "city": "", "good": "steel", "keep": 10})
	check(c.hold.is_empty() and c.send[""]["steel"] == 10 and c.picks_here().get("steel", 0) > 30, "by hand it goes on up to what fits there")
	sim.apply({"cmd": "city", "action": "send", "city": CITY, "good": "steel", "keep": 0})
	check(not c.send[""].has("steel") and c.send[CITY].has("steel") and not c.picks_here().has("steel"), "one way at a time")
	check(sim.apply({"cmd": "city", "action": "auto", "good": "steel"})["ok"] and c.send == {"": {}, CITY: {}}, "and back to the cart")
	check(not sim.apply({"cmd": "city", "action": "auto", "good": "gold"})["ok"], "nonsense is refused")
	c.set_send("", "tools", -1)
	var record: Dictionary = c.snapshot()
	check(Cities.valid_data(record, sim.config["content"]) and record["hold"] == ["tools"], "it is saved")

## A record from before: what the founding had set is the cart's own business now, what the player set stays.
func _old_records() -> void:
	var sim := two_cities()
	var record: Dictionary = sim.cities.snapshot()
	record.erase("hold")
	record["books"].erase("wants")
	record["books"].erase("grow")
	record["send"] = {"": {"planks": 40, "steel": 70}, CITY: {"powder": 0}}
	check(Cities.valid_data(record, sim.config["content"]), "an old record is fine")
	sim.cities.restore(record)
	check(sim.cities.send == {"": {"steel": 70}, CITY: {}}, "only what the player changed is still set: %s" % [sim.cities.send])
	sim.apply({"cmd": "chores", "name": "grow", "on": true})
	steps(sim, 60.0)
	check(sim.cities.far_line() == "" and Far.done(sim.cities.books).is_empty(), "and it goes on, without growing until somebody was there")

func _stands_in_the_way() -> void:
	var sim := two_cities()
	var book := quiet_books(sim)
	book["wants"] = {"steel": 30}
	var at: Vector3 = sim.cities.convoy["position"]
	check(not built(sim, "house", at).is_empty(), "a House where the cart stands")
	check(wait_for(sim, 200.0, func(): return book["stock"]["steel"] > 0) < 200.0, "the cart still finds its way")

func _fish_at_home() -> void:
	var sim := two_cities()
	quiet_books(sim)
	sim.cities.hold = Ledger.KINDS.duplicate()
	var id := lived_in(sim)
	check(id != "", "fixture: a House with people")
	var house: Dictionary = sim.housing.state_of(id)
	house["supplies"] = {}
	check(sim.housing.room_for(id, FISH) == 4, "an empty House of level 1 takes four: 8 food and 4 bread (%d)" % sim.housing.room_for(id, FISH))
	check(sim.housing.accept(id, FISH, 1) == 1 and house["supplies"].get("food", 0) == 3 and not house["supplies"].has(FISH), "one is three meals")
	check(sim.housing.accept(id, FISH, 50) == 3 and sim.housing.supply_count(id, "food") == 8, "never more than fits")
	check(sim.housing.room_for(id, FISH) == 0 or sim.housing.supply_count(id, "bread") < 4, "bread counts too")
	# Haulers bring it in place of food and bread.
	house["supplies"] = {}
	empty(sim, ["food", "bread"])
	sim.inventory.receive_worker(FISH, 30, "hq")
	sim.inventory.receive_worker("water", 60, "hq")
	check(wait_for(sim, 200.0, func(): return sim.housing.supplied(id)) < 200.0, "a town without food or bread lives on fish")
	check(sim.inventory.stock_of(FISH) < 30 and sim.housing.supply_count(id, "food") <= 10, "and nobody brings too much of it: %s" % [house["supplies"]])
	sim.job_board.end_step()
	check(sim.job_board.home_use("food") == 0.0 and sim.job_board.home_use(FISH) > 0.0, "while there is plenty the town counts fish, not food")
	empty(sim, [FISH])
	check(sim.job_board.home_use("food") > 0.0 and sim.job_board.home_use(FISH) == 0.0, "without it food counts again")
	check(sim.squads.price(4) == {"food": sim.squads.price(4).get("food", 0)}, "squads go on plain food then")
	sim.inventory.receive_worker(FISH, 30, "hq")
	check(sim.squads.price(4).keys() == [FISH], "and on fish when there is some")

func _fish_in_the_books() -> void:
	var sim := two_cities()
	var book := quiet_books(sim)
	book["eats"] = {"food": Cities.ONE}
	book["owed"] = {"food": 0}
	book["stock"]["food"] = 2
	book["stock"][FISH] = 5
	for i in 2 + 15:
		sim.cities._turn_page()
	check(book["stock"]["food"] == 0 and book["stock"][FISH] == 0, "the other city eats fish when food runs out, one for three (%s)" % [[book["stock"]["food"], book["stock"][FISH]]])
	for i in 30:
		sim.cities._turn_page()
	check(book["stock"][FISH] == 0 and book["owed"]["food"] < 4 * Cities.ONE, "and nothing below nothing")

## The books of this very town, as if it slept.
func sleeps(sim) -> Dictionary:
	sim.cities.books = sim.cities.open_books(sim)
	var book: Dictionary = sim.cities.books
	book["room"] = 9000
	for good in Ledger.KINDS:
		book["stock"][good] = 200
		book["floor"][good] = 0
	return book

func days(sim, many: int) -> void:
	for i in many * 12:
		sim.cities._turn_page()

func _grows() -> void:
	var sim := two_cities()
	lived_in(sim)
	built(sim, "house", Vector3(-8, 0, 8))
	built(sim, "sawmill", Vector3(8, 0, 8))
	sim.housing.refresh()
	var book := sleeps(sim)
	var people: int = book["grow"]["people"]
	var food: int = book["stock"]["food"]
	sim.apply({"cmd": "chores", "name": "grow", "on": true})
	days(sim, 1)
	check(book["grow"]["people"] == people + 1 and book["stock"]["food"] <= food - 4, "one new person a day, for food")
	days(sim, 11)
	var did := Far.done(book)
	check(did.get("levels", {}).get("house", 1) > 1 and book["grow"]["people"] <= book["grow"]["beds"], "then better Houses: %s" % [did])
	check(Ledger.KINDS.all(func(good): return book["stock"][good] >= 0), "nobody pays with what is not there")
	check(int(did.get("people", 0)) + did.get("levels", {}).values().reduce(func(sum, level): return sum + level - 1, 0) <= 12, "one thing a day at most")
	check(Cities._valid_books(book), "it can be saved")
	check(sim.cities.far_line().begins_with("Saltmarsh: %d people" % book["grow"]["people"]), "the page says how it does: %s" % sim.cities.far_line())
	# What it saves up for is what the cart brings.
	for good in Ledger.KINDS:
		book["stock"][good] = 0
	book["stock"]["food"] = 400
	book["grow"]["people"] = book["grow"]["beds"]
	var next := Far.plan(book, sim.cities._rules())
	check(next["do"] == "raise" and not next["ok"] and next["cost"].keys().all(func(good): return sim.cities.wants_of(CITY).get(good, 0) >= next["cost"][good]), "it asks the cart for what is missing: %s" % [next])

func _does_not_grow() -> void:
	var sim := two_cities()
	lived_in(sim)
	built(sim, "house", Vector3(-8, 0, 8))
	sim.housing.refresh()
	var book := sleeps(sim)
	days(sim, 5)
	check(Far.done(book).is_empty(), "off until the switch is on")
	sim.apply({"cmd": "chores", "name": "grow", "on": true})
	sim.chores.most = book["grow"]["people"]
	book["grow"]["kinds"] = {}
	days(sim, 5)
	check(Far.done(book).is_empty(), "no more people than the player set")
	sim.chores.most = 60
	book["stock"]["food"] = 20
	days(sim, 5)
	check(Far.done(book).is_empty() and sim.cities.far_line().contains("food"), "nobody comes to a town with little food")

func _broken() -> void:
	var sim := two_cities()
	lived_in(sim)
	var book: Dictionary = sim.cities.open_books(sim)
	check(Cities._valid_books(book), "fresh books are fine")
	for bad in [{"grow": 3}, {"grow": {}}, {"wants": {"gold": 1}}, {"grow": book["grow"].merged({"people": -1}, true)}, {"grow": book["grow"].merged({"kinds": {"house": {"from": 1, "level": 90, "steps": []}}}, true)}]:
		check(not Cities._valid_books(book.merged(bad, true)), "a broken one is refused")

# --- the real scene -----------------------------------------------------------------------------------------
func _scene_grown() -> void:
	var world = load("res://scenes/main.tscn").instantiate()
	world.save_path = FILE
	world.start_land = 3
	world.autosave_enabled = false
	Save.clear(FILE)
	root.add_child(world)
	for i in 5:
		await process_frame
	world.close_guide()
	world.set_process(false)
	world.set_physics_process(false)
	var sim = world.sim
	prepare(sim)
	built(sim, "house", Vector3(-8, 0, 8))
	honest(sim)
	sim.housing.refresh()
	world.ensure_recruit_views()
	check(world.world_cities.found() and world.world_cities.through(), "founded, and over there")
	check(sim.machine_ids().is_empty(), "a town without machines knows of none")
	sim.apply({"cmd": "chores", "name": "grow", "on": true})
	var book: Dictionary = sim.cities.books
	var people: int = book["grow"]["people"]
	book["grow"]["hired"] = mini(2, book["grow"]["beds"] - people)
	book["grow"]["people"] += book["grow"]["hired"]
	var came: int = book["grow"]["hired"]
	check(came > 0 and book["grow"]["kinds"].has("house"), "fixture: free beds and a House to raise")
	book["grow"]["kinds"]["house"]["level"] = 2
	check(world.world_cities.through() and sim.cities.here() == "", "back home")
	world._apply_sim_events()
	check(sim.faction.living_count() == people + came and world.recruits.size() >= people + came, "the new people are there")
	check(sim.settlement.kind_level("house") == 2, "and the Houses are better")
	check(sim.chores.does("grow"), "the switch is the same in both cities")
	check(not Save.decode(Save.capture(world).duplicate(true), world.config).is_empty(), "it can be saved")
	Save.clear(FILE)
	world.queue_free()
	await process_frame
