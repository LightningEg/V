extends "res://tests/rhythm_walls_tests.gd"
## The first ten minutes (2026-12-23): a site whose goods lie in the store gets built without any page or button,
## people gather while there is room and else help, the first Guard is cheap once, the machines' other goods have
## limits too, food tells an honest number of days, and who waits stands about naturally and steps aside.
## Desktop / headless.
const HeroWork = preload("res://scripts/sim/sim_hero_work.gd")
const Save = preload("res://scripts/core/session_save.gd")
const Layout = preload("res://scripts/core/world_layout.gd")
const Rules = preload("res://scripts/core/slice_rules.gd")
const WhyChain = preload("res://scripts/ui/why_chain.gd")
const SiteCard = preload("res://scripts/ui/site_card.gd")
const TownNeeds = preload("res://scripts/ui/town_needs.gd")
const BuildingInfo = preload("res://scripts/ui/building_info.gd")
const Rhythm = preload("res://scripts/ui/day_rhythm.gd")
const MAIN = preload("res://scenes/main.tscn")
const AWAY := Vector3(-23.4, 0.8, -23.4)

func _run() -> void:
	_site_by_itself()
	_hero_takes_for_site()
	_no_machines()
	_auto_carries()
	_enough()
	_first_guard()
	_limits()
	_food()
	_waiting_places()
	_step_aside()
	_site_reason()
	_brought_along()
	_warehouse_room()
	_waiting_is_cheap()
	await _saves()
	await _guards_hint()
	print("First ten minutes: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

## A new game on a land, with `goods` in the HQ store.
func start(goods: Dictionary, land: int = 3) -> SimWorld:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), 41, land)
	for good in goods:
		sim.inventory.receive_worker(good, goods[good], "hq")
	for b in sim.config["content"]["buildings"]["buildings"]:
		if bool(b.get("requires_blueprint", false)):
			sim.settlement.grant_blueprint(str(b["id"]))
	sim.hero.teleport(AWAY)
	return sim

## A finished building beside the HQ; its station, when it is a machine.
func built(sim, kind: String) -> String:
	var holds: int = sim.inventory.holder_capacity("hq")
	sim.inventory.set_holder_capacity("hq", 5000)
	for good in sim.settlement.cost(kind): # the reserve is not for spending
		sim.inventory.receive_worker(good, int(sim.settlement.cost(kind)[good]) + 10, "hq")
	var known: Array = sim.station_ids()
	if not sim.settlement.place(kind, sim.settlement.nearest_valid_cell(kind, Vector3(3, 0, 8), []), false, []):
		check(false, "fixture: a %s (%s)" % [kind, sim.settlement.last_result])
	sim.inventory.set_holder_capacity("hq", holds)
	sim.inventory.storage_capacity = holds
	sim.sync_stations()
	sim.housing.refresh()
	var found: Array = sim.station_ids().filter(func(id): return not known.has(id))
	return found[0] if not found.is_empty() else ""

func plan(sim, kind: String, near: Vector3 = Vector3(3, 0, 8)) -> String:
	var cell: Vector2i = sim.settlement.nearest_valid_cell(kind, near, sim.actor_points())
	return sim.settlement.site_id(kind, cell) if sim.place_site(kind, cell, false) else ""

func run(sim, seconds: float, done: Callable = Callable()) -> float:
	for i in int(seconds * 10.0):
		sim.step()
		if done.is_valid() and done.call():
			return i * 0.1
	return INF

## Wood in store, in people's hands and still standing: gathering in between changes nothing in it.
func all_wood(sim) -> int:
	var sum: int = sim.inventory.stock_of("wood")
	for w in sim.workers:
		sum += int(w.cargo) if w.cargo_kind == "wood" else 0
	for id in sim.fields.order:
		sum += int(sim.fields.nodes[id]["units"]) if sim.fields.nodes[id]["kind"] == "wood" else 0
	return sum

func _site_by_itself() -> void:
	for land in [3, 7, 21, 11]:
		var sim := start({"wood": 16, "scrap": 4}, land)
		var id := plan(sim, "shelter")
		var t := run(sim, 90.0, func(): return not sim.sites.has(id))
		check(id != "" and t < 60.0, "land %d: people nobody gave a job carry to a Shelter and build it (%.0f s)" % [land, t])
	# They are called back from the trees.
	var out := start({"wood": 16, "scrap": 4})
	run(out, 12.0)
	check(out.workers.any(func(w): return w.state in ["outbound", "gathering"]), "fixture: people are out gathering (%s)" % str(out.workers.map(func(w): return w.state)))
	var site := plan(out, "shelter")
	var late := run(out, 90.0, func(): return not out.sites.has(site))
	check(late < 60.0, "and they come back from gathering for it (%.0f s)" % late)
	# Only a site brings them to carry: a machine does not.
	var mill := start({"wood": 40})
	var saw := built(mill, "sawmill")
	run(mill, 60.0)
	check(int(mill.stations[saw].input.get("wood", 0)) == 0, "people without a job bring nothing to a machine")

func _hero_takes_for_site() -> void:
	var sim := start({"wood": 40, "scrap": 10})
	for w in sim.workers: # nobody helps
		w.casualty("injured")
	var id := plan(sim, "shelter")
	var need: Dictionary = sim.sites[id].needs.duplicate()
	var before: int = sim.inventory.stock_of("wood")
	sim.hero.teleport(Vector3(0, 0.8, 4))
	var goods := HeroWork.fetchable_goods(sim, HeroWork.storage_in_reach(sim))
	check(int(goods.get("wood", 0)) == mini(int(need["wood"]), sim.inventory.cargo_capacity), "at the HQ store Take offers what the site misses (%s)" % str(goods))
	var r: Dictionary = sim.apply({"cmd": "hero", "action": "fetch"})
	var took: int = sim.inventory.cargo_snapshot().get("wood", 0)
	check(r["ok"] and took == int(goods.get("wood", -1)) and sim.inventory.stock_of("wood") == before - took, "taking it moves it into the bag once (%s)" % r["reason"])
	check(int(sim.inventory.site_reservation(id).get("wood", 0)) == int(need["wood"]) - took, "and out of the promise of that site")
	run(sim, 5.0)
	check(int(sim.inventory.site_reservation(id).get("wood", 0)) == int(need["wood"]) - took, "the site does not ask for it a second time while he is on the way")
	check(HeroWork.fetchable_goods(sim, HeroWork.storage_in_reach(sim)).get("wood", 0) == 0 or need["wood"] > took, "nor is it offered twice")
	sim.hero.teleport(sim.sites[id].point + Vector3(0, 0.8, 0))
	run(sim, 3.0)
	check(not sim.sites.has(id) or int(sim.sites[id].delivered.get("wood", 0)) == took, "standing at the site he hands it over")
	check(sim.inventory.cargo_snapshot().get("wood", 0) == 0 and sim.inventory.stock_of("wood") == before - took, "nothing is made or lost on the way")
	# He walks off with it: after a minute the site asks again, and no goods are lost.
	var gone := start({"wood": 40, "scrap": 10})
	for w in gone.workers:
		w.casualty("injured")
	var at := plan(gone, "shelter")
	gone.hero.teleport(Vector3(0, 0.8, 4))
	gone.apply({"cmd": "hero", "action": "fetch"})
	gone.hero.teleport(AWAY)
	run(gone, 70.0)
	check(int(gone.inventory.site_reservation(at).get("wood", 0)) == int(gone.sites[at].needs["wood"]), "if he walks off with it the site is promised goods again after a minute")
	gone.hero.teleport(gone.sites[at].point + Vector3(0, 0.8, 0))
	var all: int = gone.inventory.stock_of("wood") + int(gone.inventory.cargo_snapshot().get("wood", 0))
	run(gone, 3.0)
	check(gone.inventory.cargo_snapshot().get("wood", 0) == 0 and gone.inventory.stock_of("wood") == all - 10, "and if he comes late after all his are taken, once")
	gone.hero.teleport(AWAY)
	var back: Dictionary = gone.apply({"cmd": "hero", "action": "fetch"})
	check(not back["ok"], "far from a store there is nothing to take")

func _no_machines() -> void:
	var sim := start({"wood": 60, "food": 40})
	sim.inventory.set_holder_capacity("hq", 90) # full, so there is nothing to gather
	var saw := built(sim, "sawmill")
	sim.stations[saw].accept_input("wood", 10)
	var ran := false
	for i in 900:
		sim.step()
		ran = ran or sim.workers.any(func(w): return w.state in ["operating", "to_station"])
	check(not ran, "by hand first: people without a job never run a machine, even with nothing else to do")

func _auto_carries() -> void:
	var sim := start({"wood": 60, "scrap": 20, "planks": 10})
	var saw := built(sim, "sawmill")
	sim.stations[saw].accept_input("wood", 10)
	sim.apply({"cmd": "jobs", "action": "auto", "value": true})
	run(sim, 20.0)
	var id := plan(sim, "depot")
	var carried := run(sim, 40.0, func(): return not sim.sites.has(id) or sim.sites[id].delivered.values().any(func(q): return int(q) > 0))
	check(id != "" and carried < 40.0, "with Auto jobs somebody brings a waiting site its goods (%.0f s)" % carried)
	var t := run(sim, 120.0, func(): return not sim.sites.has(id))
	check(t < 100.0, "and it gets built (%.0f s)" % t)

func _enough() -> void:
	# The reserve and what is promised to sites cannot be spent, so they are not "enough".
	var sim := start({})
	sim.inventory.set_holder_capacity("hq", 90)
	var most: int = sim.job_board.raw_most("wood")
	sim.inventory._take("wood", 999)
	sim.inventory._take("scrap", 999)
	sim.inventory._take("food", 999)
	sim.inventory.receive_worker("food", 18, "hq")
	sim.inventory.receive_worker("scrap", 22, "hq")
	sim.inventory.receive_worker("wood", most, "hq")
	var open := 0
	for w in sim.workers:
		if sim.job_board.unassigned_choice(w) == "wood":
			open += 1
	check(sim.inventory.available("wood") < most and open > 0, "with %d wood of which 10 are the reserve, wood is still worth gathering" % most)
	# What the town saves up for may go beyond the room that stays free, or a nearly full store would wait for ever.
	var saving := start({})
	saving.inventory.set_holder_capacity("hq", 130)
	saving.inventory.storage_capacity = 130
	saving.inventory.receive_worker("food", 24, "hq")
	saving.inventory.receive_worker("scrap", 35, "hq")
	saving.inventory._take("wood", 999)
	saving.inventory.receive_worker("wood", 26, "hq")
	saving.inventory.receive_worker("planks", 130 - saving.inventory.stock_total() - 18, "hq")
	var short: int = saving.job_board.raw_shortfall("wood", {"wood": 30}, true)
	check(short > 0 and saving.job_board.unassigned_choice(saving.workers[0]) != "wood", "fixture: %d wood short for a plan of 30, and nobody saves for it yet" % short)
	saving.settlement.owned[Vector2i(2, 1)] = true
	saving.settlement.plans.append({"id": "plan_x", "kind": "warehouse", "anchor": Vector2i(10, 14), "rotated": false})
	saving.job_board.begin_step()
	var lacks: int = saving.job_board.raw_shortfall("wood", saving.job_board.pending_need(), true)
	check(lacks > 0 and saving.job_board.unassigned_choice(saving.workers[0]) != "", "with a plan waiting for %d more wood somebody still gathers" % lacks)
	# Never full by gathering alone, and who then waits says the true reason.
	for land in [3, 7]:
		var long := start({}, land)
		var top := 0
		var cap: int = long.inventory.storage_capacity
		for i in 9000:
			long.step()
			top = maxi(top, long.inventory.stock_total())
		check(top <= cap * 0.9, "land %d: fifteen minutes of gathering leave room in the store (%d of %d at most)" % [land, top, cap])
		check(top >= cap * 0.6, "but do not stop early either (%d of %d)" % [top, cap])
		var idle: Array = long.workers.filter(func(w): return w.state in ["waiting", "going_home"])
		check(idle.size() == long.workers.size() and idle.all(func(w): return long._wait_reason(w) == "enough stored" and WhyChain.doing(w) == ("enough stored" if w.state == "waiting" else "going home")), "then they wait because enough is stored, and say so (%s)" % str(long.workers.map(func(w): return WhyChain.doing(w))))
		check(WhyChain.reason_art("enough stored") != null, "with a picture")
	var bare := start({})
	for id in bare.fields.order:
		bare.fields.nodes[id]["units"] = 0
	run(bare, 20.0)
	check(bare._wait_reason(bare.workers[0]) == "no route", "where nothing grows any more the reason is still that nothing is in reach")
	# A Gatherer with enough stored lends a hand at a machine instead of standing about.
	var town := start({"wood": 40, "food": 24, "scrap": 20})
	town.inventory.set_holder_capacity("hq", 90)
	var saw := built(town, "sawmill")
	town.stations[saw].accept_input("wood", 10)
	for id in 3:
		town.apply({"cmd": "faction", "action": "assign", "id": id, "value": "gatherer"})
	var helped := run(town, 60.0, func(): return town.workers.any(func(w): return w.state == "operating"))
	check(helped < 60.0, "a Gatherer with nothing worth gathering helps at a machine (%.0f s)" % helped)

func _first_guard() -> void:
	var sim := make(5)
	var first: Dictionary = sim.guards.hire_goods("shooter")
	check(first == {"food": 8, "scrap": 6, "planks": 2}, "the first Shooter costs what a town of five minutes has (%s)" % str(first))
	for good in ["food", "metal", "tools", "scrap", "planks"]:
		sim.inventory.receive_worker(good, 60, "hq")
	var had: int = sim.inventory.stock_of("scrap")
	var r: Dictionary = sim.guards.hire("shooter")
	check(r["ok"] and had - sim.inventory.stock_of("scrap") == 6, "and exactly that is taken (%s)" % r["reason"])
	var full := {}
	for good in sim.config["content"]["combat"]["guards"]["shooter"]["cost"]:
		full[good] = int(sim.config["content"]["combat"]["guards"]["shooter"]["cost"][good])
	check(sim.guards.hire_goods("shooter") == full and full.has("metal"), "the second one costs the full price")
	sim.guards.units.clear()
	check(sim.guards.hire_goods("shooter") == full, "and it stays so when the first is gone: no cheap rifles")
	var kept: Dictionary = sim.guards.snapshot()
	var again := make(5)
	again.guards.restore(kept)
	check(again.guards.hire_goods("shooter") == full, "a loaded game remembers it")
	kept.erase("first_done")
	var content: Dictionary = sim.config["content"]["combat"]
	again.guards.restore(kept)
	check(again.guards.hire_goods("shooter") == full, "an older save of somebody who had a Guard keeps the full price")
	again.guards.restore({"order": "home", "next": 1, "units": []})
	check(again.guards.hire_goods("shooter") == first, "one who never had a Guard gets the first price")
	check(sim.guards.valid_data(kept, content, {}) and not sim.guards.valid_data(kept.merged({"first_done": "yes"}), content, {}), "the new field may be missing, but must be true or false")

func _limits() -> void:
	var sim := start({})
	for good in ["flax", "stone", "cloth", "bread", "bricks", "clothes", "gun_parts"]:
		var limit: int = sim.job_board.effective_limit(good)
		check(limit > 0 and limit < sim.inventory.storage_capacity / 2, "%s has a limit of its own (%d)" % [good, limit])
	# Everything a Long rifle costs can be made or bought by a town.
	var made := {"wood": true, "scrap": true, "food": true}
	for recipe in sim.config["content"]["recipes"]["recipes"] if sim.config["content"]["recipes"] is Dictionary and sim.config["content"]["recipes"].has("recipes") else sim.config["content"]["recipes"]:
		var entry = recipe if recipe is Dictionary else sim.config["content"]["recipes"][recipe]
		for good in entry.get("outputs", {}):
			made[good] = true
	var cost: Dictionary = sim.config["content"]["combat"]["weapons"]["sniper"]["cost"]
	check(cost.keys().all(func(good): return made.has(good)) and not cost.has("gun_parts"), "a Long rifle costs goods the town makes (%s)" % str(cost))

func _food() -> void:
	var sim := start({})
	check(sim.facts.food_days() < 0.0, "food: nothing is claimed before anybody has eaten")
	var town := start({"food": 40})
	built(town, "shelter")
	run(town, 30.0)
	var use: float = town.job_board.home_use("food")
	var days: float = town.facts.food_days()
	check(use > 0.0 and is_equal_approx(days, town.inventory.stock_of("food") / maxf(use, 0.001)), "with a home it is the stock over what they eat in a day (%.1f days at %.1f a day)" % [days, use])

func _waiting_places() -> void:
	for land in [3, 7, 5]:
		var sim := start({}, land)
		while sim.workers.size() < 12:
			sim.debug_admit_survivor()
		sim.step()
		var homes: Array = sim.workers.map(func(w): return w.home)
		var close := INF
		for i in homes.size():
			for j in i:
				close = minf(close, Rules.planar_delta(homes[i], homes[j]).length())
		var rows := 0 # three in line at the same distance
		for i in homes.size():
			for j in homes.size():
				for k in homes.size():
					if i != j and j != k and i != k and (homes[i] + homes[k] - homes[j] * 2.0).length() < 0.12:
						rows += 1
		check(close >= 0.9 and rows == 0, "land %d: twelve people wait apart and in no row (closest %.2f m, %d rows)" % [land, close, rows])
		check(homes.all(func(p): return sim.settlement.gets_home(p) and not sim.settlement.worker_nav.is_point_solid(sim.settlement.nav_id(p))), "each where they can walk to")
		check(homes.all(func(p): return Rules.planar_delta(p, Layout.HQ_PAD).length() > 2.5), "and off the HQ pad, where the hero comes and goes")
		var twin := start({}, land)
		while twin.workers.size() < 12:
			twin.debug_admit_survivor()
		twin.step()
		check(twin.workers.map(func(w): return w.home) == homes, "the same every time")

func _step_aside() -> void:
	var sim := start({"wood": 40, "scrap": 10})
	sim.inventory.set_holder_capacity("hq", 60) # nothing to gather
	run(sim, 20.0)
	var blocked := 0
	for w in sim.workers:
		w.state = "waiting"
		w.route.clear()
	# A place that would be free but for somebody who stands about there.
	var cell := Vector2i(-1, -1)
	for x in range(6, 18):
		for y in range(6, 18):
			if cell.x < 0 and sim.settlement.preview("shelter", Vector2i(x, y), false, [])["ok"]:
				cell = Vector2i(x, y)
	sim.workers[0].position = sim.settlement.cell_center(cell)
	sim.workers[0].position.y = 0.0
	var ok: bool = sim.place_site("shelter", cell, false)
	check(ok, "who only stands about does not forbid a building (%s)" % sim.settlement.last_result)
	check(sim.workers.all(func(w): return sim.settlement.gets_home(w.position)), "they step aside at once, and can walk on")
	var t := run(sim, 90.0, func(): return sim.sites.is_empty())
	check(t < 80.0, "and build it (%.0f s)" % t)

func _saves() -> void:
	var world := MAIN.instantiate()
	world.autosave_enabled = false
	world.save_path = "user://polish_start_tests.save"
	Save.clear(world.save_path)
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	for i in 3:
		await process_frame
	var sim: SimWorld = world.sim
	var cfg: Dictionary = world.config
	for good in ["wood", "scrap", "planks"]:
		sim.inventory.receive_worker(good, 14, "hq")
	var bad := 0
	var first := ""
	for i in 900:
		if i in [30, 300, 500]:
			var cell: Vector2i = sim.settlement.nearest_valid_cell(["shelter", "well", "shelter"][[30, 300, 500].find(i)], Vector3(3, 0, 8), sim.actor_points())
			sim.place_site(["shelter", "well", "shelter"][[30, 300, 500].find(i)], cell, false)
		if i == 60:
			sim.hero.teleport(Vector3(0, 0.8, 4))
			world.player.global_position = Vector3(0, 0.8, 4)
			sim.apply({"cmd": "hero", "action": "fetch"})
		if i % 15 == 0 or i in [31, 61, 301]:
			var data: Dictionary = Save.capture(world)
			if not Save.check(data, cfg):
				bad += 1
				first = first if first != "" else "%d %s" % [i, str(sim.workers.map(func(w): return w.state))]
		sim.step()
	check(bad == 0, "a save at any moment of all this is accepted (%d refused %s)" % [bad, first])
	# Loaded in the middle of an errand: what he was bringing still goes to the site, and nothing doubles.
	sim.inventory.receive_worker("wood", 20, "hq")
	sim.inventory.remove_cargo("wood", sim.inventory.cargo_snapshot().get("wood", 0))
	sim.hero_fetch = {}
	sim.hero_site = {}
	var site := plan(sim, "shelter", Vector3(-6, 0, 8))
	sim.hero.teleport(Vector3(0, 0.8, 4))
	world.player.global_position = Vector3(0, 0.8, 4)
	sim.apply({"cmd": "hero", "action": "fetch"})
	var bag: int = sim.inventory.cargo_snapshot().get("wood", 0)
	var all := all_wood(sim) + bag
	check(site != "" and bag > 0 and world.save_checkpoint(world.save_path) and world.load_checkpoint(world.save_path), "fixture: saved and loaded with %d wood for a site in the bag" % bag)
	sim = world.sim
	check(sim.workers.all(func(w): return sim.settlement.gets_home(w.home)), "people find their waiting places again")
	run(sim, 3.0)
	check(int(sim.inventory.site_reservation(site).get("wood", 0)) == int(sim.sites[site].needs["wood"]) - bag, "the site is not promised it twice")
	sim.hero.teleport(sim.sites[site].point + Vector3(0, 0.8, 0))
	run(sim, 2.0)
	var there: int = sim.sites[site].delivered.get("wood", 0) if sim.sites.has(site) else bag
	check(there == bag and all_wood(sim) + there == all and sim.hero_fetch.is_empty(), "he hands it over after loading (%d)" % there)
	world.queue_free()
	await process_frame

## The site card and the Needs list say "nobody is free" only when nobody comes.
func _site_reason() -> void:
	var sim := start({"wood": 8})
	run(sim, 2.0)
	check(sim.workers.all(func(w): return w.state == "outbound" or w.state == "gathering"), "fixture: all are out gathering (%s)" % str(sim.workers.map(func(w): return w.state)))
	var id := plan(sim, "shelter")
	check(SiteCard.reason(sim, sim.sites[id]).is_empty(), "a new site while people without a job are out: they come, so nothing is stuck (%s)" % str(SiteCard.reason(sim, sim.sites[id])))
	for w in sim.workers:
		w.casualty("injured")
	check(SiteCard.reason(sim, sim.sites[id]).get("why", "") == "carrier", "with nobody on their feet the card says so")
	sim.hero.teleport(Vector3(0, 0.8, 4))
	sim.apply({"cmd": "hero", "action": "fetch"})
	check(SiteCard.reason(sim, sim.sites[id]).is_empty(), "but not while the hero brings the goods himself (%s)" % str(SiteCard.reason(sim, sim.sites[id])))

## What a run starts with was not made on the first day.
func _brought_along() -> void:
	for land in [3, 7]:
		var sim := start({}, land)
		run(sim, 1.0)
		check(sim.inventory.stock_of("metal") + sim.inventory.stock_of("medicine") > 1, "fixture: land %d gives something to start with" % land)
		for i in sim.clock.ticks_per_day:
			sim.step()
		var said := str(Rhythm.dawn_card(sim, 0, {}, {}, 0, [])["line"])
		check(not said.contains("made"), "land %d: the first morning does not call it made (%s)" % [land, said])

## The warning about a nearly full store and the build card promise the same room.
func _warehouse_room() -> void:
	var sim := start({"wood": 40})
	sim.inventory.receive_worker("scrap", sim.inventory.free_storage() - 5)
	var rows: Array = TownNeeds.collect(sim).filter(func(r): return r["key"] == "storage_soon")
	var card := BuildingInfo.gives_line(sim.config["content"], "warehouse")
	check(rows.size() == 1 and card.contains(str(rows[0]["fix"]).get_slice(" ", 5)), "a Warehouse adds what its card says (%s, %s)" % [str(rows.map(func(r): return r["fix"])), card])

## The hero beats the first small group with his own hands; a moment later the toast offers a Guard.
func _guards_hint() -> void:
	var world := MAIN.instantiate()
	world.autosave_enabled = false
	world.save_path = "user://polish_start_tests.save"
	Save.clear(world.save_path)
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	for i in 3:
		await process_frame
	world.close_guide()
	world.set_free_play(true)
	var sim: SimWorld = world.sim
	sim.raids._send_band()
	for u in sim.raids.units:
		u.position = sim.hero.position + Vector3(1.2, 0, 0)
		u.hp = 1
	var struck := -1
	var said := -1
	for i in 400:
		sim.step()
		world._apply_sim_events()
		world.news.tick(0.1)
		if struck < 0 and sim.raids.units.is_empty():
			struck = i
			check(sim.combat.fighting(), "fixture: he still counts as fighting when the last one falls")
		if said < 0 and world.hud.toast.active.get("caption", "") == "Hire":
			said = i
		if struck >= 0 and world.hud.toast.active.get("caption", "") != "Hire":
			world.hud.toast.clear() # what was said has been read
	check(struck >= 0 and said > struck and said - struck < 150, "the first group beaten by hand: the toast offers a Guard in the first calm moment (%d, %d)" % [struck, said])
	Save.clear(world.save_path)
	world.queue_free()
	await process_frame

## A big town looks for the waiting places again whenever something is built or falls: no search for a way of its own
## for each of them (it took a tenth of a second with 60 people, in the middle of an attack).
func _waiting_is_cheap() -> void:
	var sim := start({"wood": 20})
	for i in 16:
		var section := Vector2i(1 + i % 4, 1 + i / 4)
		if sim.settlement.adjacent(section) and not sim.settlement.nest_sections.has(section):
			sim.settlement.owned[section] = true
	for kind in ["house", "well", "depot", "sawmill", "house", "shelter", "well", "house", "depot", "shelter"]:
		built(sim, kind)
	while sim.workers.size() < 30 and sim.debug_admit_survivor() >= 0:
		pass
	sim.step()
	var before: Array = sim.workers.map(func(w): return w.home)
	sim.settlement.worker_nav.set_meta("routes", {})
	sim.settlement.revision += 1
	sim.rest.refresh(sim)
	var searches: int = sim.settlement.worker_nav.get_meta("routes").size()
	check(sim.workers.size() == 30 and searches == 0, "%d people find their waiting places with %d searches for a way" % [sim.workers.size(), searches])
	check(before == sim.workers.map(func(w): return w.home) and sim.workers.all(func(w): return sim.settlement.gets_home(w.home)), "the same places as before, all of them within reach")
