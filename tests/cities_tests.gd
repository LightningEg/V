extends "res://tests/squads_tests.gd"
## The second city (owner, 2026-12-24: "yes build ... your suggestion for the second city", "nothing computes if it is
## out of sight"): founding, the books of the town that sleeps, the convoy, the walk through the pass and the save.
## Rules first, then the real scene; desktop / headless. Written with the code; not run before the owner asks for it.
const Cities = preload("res://scripts/sim/sim_cities.gd")
const Ledger = preload("res://scripts/core/slice_inventory.gd")
const CITY := "saltmarsh"
const FILE := "user://cities_tests.save"

func _run() -> void:
	_first_things_first()
	_founding()
	_the_new_land()
	_books()
	_convoy()
	_lists()
	_carried()
	_records()
	await _scene_walk()
	print("Two cities: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

## Everything it takes: seven people, all Pioneers, an open pass and full stores.
func prepare(sim) -> void:
	rich(sim, 600)
	sim.inventory.set_holder_capacity("hq", 20000)
	for good in ["bread", "water", "fuel"]:
		sim.inventory.receive_worker(good, 100, "hq")
	while sim.workers.size() < 7:
		sim.debug_admit_survivor()
	sim.housing.settlement_tier = "pioneers"
	for w in sim.workers:
		w.earned_tier = "pioneers"
		w.tier = "pioneers"
	sim.settlement.revealed[sim.land.pass_at()] = true
	sim.warden.restore({"beaten": true})
	for e in sim.nests.nest_at(sim.land.pass_at()).get("enemies", []):
		e.hp = 0

## Stores as big as they really are, so that the town can be saved: HQ and two Warehouses, what the cart takes and a little.
func honest(sim) -> void:
	for i in 2:
		check(not built(sim, "warehouse", Vector3(8, 0, 8)).is_empty(), "fixture: a Warehouse stands")
	for good in Ledger.KINDS:
		sim.inventory._take(good, sim.inventory.stock_of(good))
	sim.inventory.set_holder_capacity("hq", sim.housing.hq_capacity(sim.config, "pioneers", sim.settlement.store_factor))
	for good in sim.cities.cfg["found"]["cart"]:
		sim.inventory.receive_worker(good, int(sim.cities.cfg["found"]["cart"][good]) + 12)
	for w in sim.workers: # nobody stands in the new walls
		w.position = sim.settlement.open_point_near(w.home)

func two_cities(small: bool = false) -> SimWorld:
	var sim := town_of([])
	prepare(sim)
	if small:
		honest(sim)
	check(sim.apply({"cmd": "city", "action": "found"})["ok"], "founded: %s" % sim.cities.found_problem())
	return sim

func _first_things_first() -> void:
	var sim := town_of([])
	check(sim.cities.found_problem() == "The Warden bars the way", "nobody goes past the Warden")
	check(not sim.apply({"cmd": "city", "action": "found"})["ok"] and not sim.cities.founded(), "and nothing is founded")
	prepare(sim)
	for w in sim.workers:
		w.earned_tier = "engineers"
	check(sim.cities.found_problem() == "Needs 3 Pioneers", "Engineers are not enough")
	for w in sim.workers:
		w.earned_tier = "pioneers"
	sim.inventory._take("steel", sim.inventory.stock_of("steel"))
	check(sim.cities.found_problem() == "More steel needed", "goods are needed: %s" % sim.cities.found_problem())
	check(sim.cities.needs().any(func(row): return row.get("good", "") == "steel" and row["have"] < row["need"]), "the card says which")
	check(not sim.skills.branch_open("powder") and not sim.gear.buy("launcher")["ok"], "no Powder skills and no grenades yet")

func _founding() -> void:
	var sim := town_of([])
	prepare(sim)
	var people: int = sim.faction.living_count()
	var planks: int = sim.inventory.stock_of("planks")
	sim.drain_events()
	check(sim.apply({"cmd": "city", "action": "found"})["ok"], "three Pioneers found it")
	var seen: Array = sim.drain_events()
	check(sim.cities.founded() and sim.cities.here() == "" and sim.cities.name_of(sim.cities.other()) == "Saltmarsh", "it is called Saltmarsh")
	check(sim.faction.living_count() == people - 3, "they are gone from here")
	check(planks - sim.inventory.stock_of("planks") == int(sim.cities.cfg["found"]["cart"]["planks"]), "with what they need")
	check(seen.filter(func(e): return e["type"] == "person_left").size() <= 3, "nobody else leaves")
	check(sim.skills.branch_open("powder") and sim.cities.convoy["state"] == "here", "Powder opens and the cart stands at HQ")
	check(not sim.apply({"cmd": "city", "action": "found"})["ok"], "there is only one")
	steps(sim, 5.0)
	check(sim.faction.living_count() == people - 3, "and the town goes on")

func _the_new_land() -> void:
	var sim := two_cities()
	var record: Dictionary = Cities.unpack(sim.cities.away)
	check(record.get("run_land", {}).get("city", "") == CITY and record["workers"].size() == 3, "its record holds a land of its own and three people")
	check(record["workers"].all(func(w): return w["earned"] == "pioneers"), "all of them Pioneers")
	var staged: Dictionary = Save.decode(record, sim.config)
	check(not staged.is_empty(), "it can be read")
	if staged.is_empty():
		return
	var town = staged["settlement"]
	check(town.land.city == CITY and town.land.pass_at() == Vector2i(1, -2), "the pass lies on the other side there")
	check(town.land.never("lumber_yard") and not town.land.never("sulphur_pit") and sim.land.never("sulphur_pit"), "sulphur only there, wood only here")
	check(Valley.all_sections().any(func(s): return Valley.is_home(s) and str(town.land.trait_of(s).get("tag", "")) == "vents"), "yellow land lies at its door")
	for good in sim.cities.cfg["found"]["cart"]:
		check(staged["inventory"].stock_of(good) == int(sim.cities.cfg["found"]["cart"][good]), "%s came along" % good)
	check(record["neighbors"].get("places", {}).is_empty(), "no villages")

func _books() -> void:
	var sim := two_cities()
	var book: Dictionary = sim.cities.books
	sim.cities.send = {"": {}, CITY: {}}
	book["eats"] = {"bread": Cities.ONE / 2}
	book["owed"] = {"bread": 0}
	book["makes"] = [{"in": {}, "out": {"sulphur": 1}, "rate": Cities.ONE, "got": 0}, {"in": {"sulphur": 2, "fuel": 1}, "out": {"powder": 1}, "rate": Cities.ONE, "got": 0}]
	book["limits"] = {"powder": 3}
	book["room"] = 100000
	var bread: int = book["stock"]["bread"]
	var fuel: int = book["stock"]["fuel"]
	for i in 10:
		sim.cities._turn_page()
	check(book["stock"]["bread"] == bread - 5, "ten pages: five loaves eaten")
	check(book["stock"]["powder"] == 3 and book["stock"]["fuel"] == fuel - 3 and book["stock"]["sulphur"] == 4, "powder up to its limit, from what there is (%s)" % [[book["stock"]["powder"], book["stock"]["fuel"], book["stock"]["sulphur"]]])
	for i in 400:
		sim.cities._turn_page()
	check(Ledger.KINDS.all(func(good): return book["stock"][good] >= 0), "nothing falls below nothing")
	book["room"] = 0
	var before: int = book["stock"]["sulphur"]
	sim.cities._turn_page()
	check(book["stock"]["sulphur"] == before, "a full store takes no more")
	var ledger = Save.decode(Cities.unpack(sim.cities.away), sim.config)["inventory"]
	Cities.close_books(book, ledger)
	check(Ledger.KINDS.all(func(good): return ledger.stock_of(good) + int(ledger.cache_snapshot()[good]) == int(book["stock"][good])), "the town wakes up with exactly that")

## Everything of one good, wherever it is.
func everywhere(sim, good: String) -> int:
	return sim.inventory.stock_of(good) + int(sim.cities.books["stock"][good]) + int(sim.cities.convoy["goods"].get(good, 0))

func _convoy() -> void:
	var sim := two_cities()
	sim.cities.books["makes"] = []
	sim.cities.books["eats"] = {}
	sim.cities.books["owed"] = {}
	sim.cities.books["stock"]["sulphur"] = 30
	sim.cities.books["room"] = 1000
	sim.cities.send = {"": {"steel": 100}, CITY: {"sulphur": 4}}
	var steel := everywhere(sim, "steel")
	var there: int = sim.cities.books["stock"]["steel"]
	var states := {}
	var t := wait_for(sim, 600.0, func():
		states[sim.cities.convoy["state"]] = true
		return sim.inventory.stock_of("sulphur") > 0)
	check(t < 600.0, "the cart brings sulphur home (%.0f s)" % t)
	check(states.size() == 4, "over the road and through the pass: %s" % [states.keys()])
	check(sim.cities.books["stock"]["steel"] > there, "and took steel there")
	check(everywhere(sim, "steel") == steel and everywhere(sim, "sulphur") == 30, "nothing is lost on the way")
	check(sim.cities.books["stock"]["sulphur"] >= 4, "what is to stay there stays")
	check(Cities._sum(sim.cities.convoy["goods"]) <= sim.cities.load_most(), "never more than fits")

func _lists() -> void:
	var sim := two_cities()
	check(sim.apply({"cmd": "city", "action": "send", "city": "", "good": "bread", "keep": 30})["ok"] and sim.cities.send[""]["bread"] == 30, "bread goes, 30 stay")
	check(sim.apply({"cmd": "city", "action": "send", "city": "", "good": "bread", "keep": -1})["ok"] and not sim.cities.send[""].has("bread"), "and no more")
	check(not sim.apply({"cmd": "city", "action": "send", "city": "atlantis", "good": "bread", "keep": 1})["ok"] and not sim.apply({"cmd": "city", "action": "send", "city": "", "good": "gold", "keep": 1})["ok"], "nonsense is refused")
	check(sim.cities.rows().size() == Ledger.KINDS.size() and sim.cities.convoy_line() != "", "the page has something to show")

func _carried() -> void:
	var sim := two_cities(true)
	sim.neighbors.coins = 77
	sim.inventory._cargo["wood"] = 5
	var weapon: Dictionary = sim.gear.items[int(sim.gear.worn["weapon"])].duplicate()
	var left: Dictionary = Save.town_record(sim)
	var next: Dictionary = Cities.unpack(sim.cities.away)
	Cities.carry(left, next)
	check(next["neighbors"]["coins"] == 77 and left["neighbors"]["coins"] == 0, "coins go with the hero")
	check(next["ledger"]["cargo"]["wood"] == 5 and left["ledger"]["cargo"]["wood"] == 0, "so does the backpack")
	check(next["items"]["items"][next["items"]["worn"]["weapon"]] == weapon and left["items"]["items"].is_empty(), "and every weapon")
	check(not Save.decode(left, sim.config).is_empty() and not Save.decode(next, sim.config).is_empty(), "both towns can still be read")
	Cities.carry(next, left)
	check(left["neighbors"]["coins"] == 77 and left["ledger"]["cargo"]["wood"] == 5, "and back again")

func _records() -> void:
	var sim := two_cities()
	steps(sim, 20.0)
	var record: Dictionary = sim.cities.snapshot()
	check(Cities.valid_data(record, sim.config["content"]) and Cities.valid_data({}, sim.config["content"]), "it is saved")
	var other := town_of([])
	check(other.cities.snapshot().is_empty(), "a run without a second city saves nothing of it")
	other.cities.restore(record)
	check(other.cities.snapshot() == record, "and comes back the same")
	for bad in [[], {"away": 3}, record.merged({"beat": -1.0}, true), record.merged({"send": {}}, true), record.merged({"convoy": {}}, true), record.merged({"books": {}}, true)]:
		check(not Cities.valid_data(bad, sim.config["content"]), "a broken one is refused")

# --- the real scene -----------------------------------------------------------------------------------------
func _scene_walk() -> void:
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
	honest(sim)
	world.ensure_recruit_views()
	sim.neighbors.coins = 50
	check(not world.world_cities.through(), "nowhere to go yet")
	check(world.world_cities.found(), "founded: %s" % sim.cities.found_problem())
	var people: int = sim.faction.living_count()
	var number: int = sim.settlement.land.number
	var home := {}
	for good in Ledger.KINDS:
		home[good] = sim.inventory.stock_of(good)
	check(world.world_cities.through(), "the hero walks through the pass")
	check(sim.settlement.land.city == CITY and sim.cities.here() == CITY and sim.cities.other() == "", "and stands in Saltmarsh")
	check(not world.paused_game and not world.hud.dawn_card.visible, "the game goes on at once")
	check(world.recruits.size() == 3 and sim.faction.living_count() == 3 and sim.neighbors.coins == 50, "three people live there, the coins came along")
	check(Valley.section_at(sim.hero.position) == sim.settlement.land.pass_at() and sim.combat.enemies().is_empty(), "at the gate, and nobody waits there")
	check(not sim.ambitions.active and not world.gear_panel.trips_known(sim) and not world.ui_teaching.active(world), "no trips, no ambitions and no first steps there")
	check(world.resource_view._shown_revision == -1, "the trees are drawn anew")
	world.resource_view.refresh(sim)
	for i in 30:
		sim.step()
	world._apply_sim_events()
	world.routes_panel.refresh(world, true)
	check(world.routes_panel.convoy_view.visible and world.routes_panel.start_box.get_child_count() == 0, "Trade shows the convoy and asks for no Trading post")
	check(not Save.decode(Save.capture(world).duplicate(true), world.config).is_empty() and world.save_checkpoint(FILE), "it can be saved there")
	check(world.load_checkpoint(FILE) and sim.settlement.land.city == CITY and sim.cities.founded(), "and goes on there after a load")
	world.toggle_pause()
	check(world.world_cities.through() and sim.settlement.land.city == "" and sim.settlement.land.number == number, "and back home")
	check(sim.faction.living_count() == people and sim.neighbors.coins == 50, "everybody is still there")
	check(["wood", "metal", "cloth"].all(func(good): return sim.inventory.stock_of(good) <= home[good]), "nothing came from nowhere")
	Save.clear(FILE)
	world.queue_free()
	await process_frame
