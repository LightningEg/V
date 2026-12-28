extends "res://tests/automation_tests.gd"
## Skills (owner, 2026-12-22): every skill is bought with goods or gold, for exactly its price, after the one before it;
## goods stay whole when a machine changes its recipe, and older saves with training or stars load as skills.
const Content = preload("res://scripts/core/content.gd")
const RICH := 400
var perk_rows: Dictionary = {}

func _run() -> void:
	root.size = Vector2i(540, 960)
	_every_skill()
	_blocks()
	_switch()
	_fine_works()
	_machines()
	_people()
	_loot()
	_order_bag()
	_same_twice()
	for test in [_old_save, _save_again, _full_cache]:
		var world := MAIN.instantiate() as World
		world.autosave_enabled = false
		world.save_path = SAVE_PATH
		root.add_child(world)
		world.set_physics_process(false)
		world.player.set_physics_process(false)
		for i in 3:
			await process_frame
		world.close_guide()
		world.set_free_play(true)
		test.call(world)
		Save.clear(SAVE_PATH)
		world.queue_free()
		await process_frame
	print("Skills: %d/%d" % [n - fail, n])
	quit(0 if fail == 0 else 1)

# --- fixtures -------------------------------------------------------------------------------------
func rich(sim) -> void:
	sim.inventory.set_holder_capacity("hq", 20000)
	for good in Ledger.KINDS:
		sim.inventory.receive_worker(good, maxi(0, RICH - sim.inventory.stock_of(good)), "hq")

func cmd(sim, action: String, id: String) -> Dictionary:
	return sim.apply({"cmd": "skills", "action": action, "id": id})

## Learn whatever `id` needs, lowest row first. Returns the ids learned, in order.
func prepare(sim, id: String) -> Array:
	var needs: Array = perk_rows[id]["needs"]
	if needs.is_empty() or needs.any(func(x): return sim.skills.has(x)):
		return []
	var out := prepare(sim, needs[0])
	rich(sim)
	check(cmd(sim, "learn", needs[0])["ok"], "fixture: %s before %s" % [needs[0], id])
	return out + [needs[0]]

func teach(sim, id: String, level: int = 1) -> void:
	if sim.skills.level(id) >= level:
		return
	if level > 1:
		teach(sim, id, level - 1)
	prepare(sim, id)
	rich(sim)
	var done := cmd(sim, "learn", id)
	if not done["ok"]:
		check(false, "fixture: learn %s (%s)" % [id, done["reason"]])

## Everything but the price.
func state_without_price(sim) -> String:
	var parts: Dictionary = sim.state_parts()
	parts.erase("ledger")
	parts.erase("village_orders")
	return var_to_str([parts, sim.inventory.cargo_capacity, sim.workers.map(func(w): return w.cap), sim.stations.values().map(func(s): return [s.auto_rate, s.speed(), s.input_share(), s.batch_seconds(), s.output_fits()]), sim.strategy.movement_speed(), sim.strategy.gather_interval(), sim.job_board.camps()])

func stored(sim) -> Dictionary:
	return sim.inventory.stock_snapshot()

# --- tests ----------------------------------------------------------------------------------------
func _every_skill() -> void:
	for p in town().config["content"]["skills"]["perks"]:
		perk_rows[p["id"]] = p
	for id in perk_rows:
		var sim := town()
		if perk_rows[id]["branch"] == "powder": # only once Saltmarsh is founded, see powder_tests.gd
			check(not cmd(sim, "learn", id)["ok"], "%s: not before Saltmarsh" % id)
			continue
		sim.housing.settlement_tier = "engineers"
		prepare(sim, id)
		if sim.skills.has(id):
			continue
		rich(sim)
		var goods := stored(sim)
		var coins := int(sim.neighbors.coins)
		var price: Dictionary = sim.skills.cost_of(id)
		var done := cmd(sim, "learn", id)
		var paid: bool = price.keys().all(func(g): return int(stored(sim)[g]) == int(goods[g]) - int(price[g]))
		var known: bool = sim.skills.has(id) and sim.skills.level(id) == 1
		check(done["ok"] and paid and known and int(sim.neighbors.coins) == coins, "%s: learned for its price (%s)" % [id, done["reason"]])
		empty(sim)
		sim.neighbors.coins = 0
		goods = stored(sim)
		check(not cmd(sim, "learn", id)["ok"] and stored(sim) == goods, "%s: nothing without its price" % id)
	check(not cmd(town(), "forget", "m_pace")["ok"], "what is bought stays bought")

func _blocks() -> void:
	var sim := town()
	empty(sim)
	var rows := func(branch: String) -> Dictionary:
		var out := {}
		for p in sim.skills.view(branch)["perks"]:
			out[p["id"]] = p
		return out
	sim.neighbors.coins = 0
	check(rows.call("make")["m_pace"]["block"] == "goods" and rows.call("make")["m_pace"]["words"] == "Not enough" and sim.skills.snapshot() == {}, "a new town knows nothing and saves nothing")
	var before: String = state_without_price(sim)
	check(not cmd(sim, "learn", "m_pace")["ok"] and state_without_price(sim) == before and not sim.skills.can_learn_any("make"), "without goods or gold nothing is learned")
	rich(sim)
	check(rows.call("make")["m_fine"]["block"] == "link" and rows.call("make")["m_fine"]["words"] == "First: Well oiled or Self-starters" and not cmd(sim, "learn", "m_fine")["ok"], "Fine works needs one of the first row")
	teach(sim, "m_fine")
	check(sim.skills.has("m_fine") and not cmd(sim, "learn", "m_mass")["ok"] and rows.call("make")["m_mass"]["words"] == "You chose Fine works", "a fork: only one of the two in a row can be had")
	teach(sim, "t_price")
	empty(sim)
	sim.neighbors.coins = 1000
	for good in {"planks": 6, "food": 11}: # coins stand in for half of the worth, no more
		sim.inventory.receive_worker(good, {"planks": 6, "food": 11}[good], "hq")
	var row: Dictionary = rows.call("gather")["g_bag"]
	var price := 0
	for good in row["cost"]:
		price += maxi(0, int(row["cost"][good]) - sim.inventory.available(good)) * sim.skills.coin_price(good)
	check(row["coins"] == price and price > 0 and row["block"] == "" and cmd(sim, "learn", "g_bag")["ok"] and sim.neighbors.coins == 1000 - price and sim.inventory.cargo_capacity == 44, "gold pays for goods that are missing (%d)" % price)

func _switch() -> void:
	var sim := town()
	var smelter = machine(sim, "smelter", 1)
	rich(sim)
	check(sim.lines(smelter.id).size() == 1 and sim.skills.line_chips(smelter)[1]["line"] == null and sim.skills.line_chips(smelter)[1]["perk"] != "", "a small Smelter makes metal only: steel needs level 3 or its skill")
	smelter.accept_input("scrap", 4)
	smelter.output["metal"] = 3
	teach(sim, "m_more", 3)
	check(sim.lines(smelter.id).map(func(l): return l.recipe_id) == ["metal", "steel"] and smelter.input["scrap"] == 4 and smelter.output["metal"] == 3, "learned: the machine makes both, and keeps what lay in it")
	var kiln = machine(sim, "kiln", 1)
	kiln.accept_input("wood", 7)
	kiln.output["fuel"] = 2
	kiln.progress = 12.0
	teach(sim, "m_pace", 3)
	check(kiln.recipe_id == "fuel_slow" and kiln.input["wood"] == 7 and kiln.output["fuel"] == 2 and is_equal_approx(kiln.progress, 12.0 * 26.0 / 18.0) and machine(sim, "kiln", 1).recipe_id == "fuel_slow", "Well oiled 3 changes every Kiln in place, also a new one")
	check(sim.skills.line_chips(kiln).size() == 2, "a Kiln shows fuel and the bricks to come")

func _fine_works() -> void:
	var sim := town()
	teach(sim, "m_fine")
	var shop = machine(sim, "workshop", 1)
	for i in 400:
		if shop.cycles == 5:
			break
		shop.accept_input("planks", 9)
		shop.accept_input("metal", 9)
		shop.step(1.0, 1.0)
	check(shop.cycles == 5 and shop.produced["tools"] == 6 and shop.output["tools"] == 6 and shop.made_since(0, "tools") == 6, "Fine works: 6 tools from 5 batches")
	var twin = load("res://scripts/sim/sim_station.gd").for_building(sim.config, sim.settlement, sim.settlement.buildings[sim.settlement.building_at_anchor(shop.anchor)])
	check(twin.restore(shop.snapshot()) and twin.produced == shop.produced and twin.consumed == shop.consumed, "the made total survives a save")

func _machines() -> void:
	var sim := town()
	var one = machine(sim, "sawmill", 1)
	var two = machine(sim, "sawmill", 2)
	teach(sim, "m_early")
	check(is_equal_approx(one.auto_rate, 0.9) and two.auto_rate == float(two.base_auto), "Self-starters: only a level 1 machine changes")
	sim.sync_stations()
	check(is_equal_approx(one.auto_rate, 0.9), "and it stays so when the town is built on")
	teach(sim, "m_more", 2) # every fourth batch
	two.accept_input("wood", 99)
	var wood_in: int = two.consumed.get("wood", 0)
	var batches: int = two.cycles
	for i in 400:
		two.take_output("planks", 9)
		two.accept_input("wood", 99)
		two.step(0.5, 1.0)
		if two.cycles >= batches + 8:
			break
	check(two.cycles == batches + 8 and int(two.consumed["wood"]) - wood_in == 6 * int(two.recipe_in["wood"]), "Careful work: two of eight batches use no goods (%d wood)" % (int(two.consumed["wood"]) - wood_in))
	teach(sim, "m_mass")
	check(is_equal_approx(one.auto_rate, 1.25) and is_equal_approx(two.auto_rate, float(two.base_auto) + 0.35), "Big works: a third of a Maker more")

func _people() -> void:
	var sim := town()
	var w = sim.workers[0]
	w.recover_health()
	w.request_role("gatherer")
	var plain: int = w.cap
	teach(sim, "g_crew")
	check(w.cap == plain + 12, "Strong crew: a Gatherer carries 12 more")
	teach(sim, "g_more", 3)
	rich(sim)
	var fuel := int(sim.inventory.stock_of("fuel"))
	sim.skills.find("wood", 4, 5)
	sim.skills.find("wood", 5, 9)
	check(int(sim.inventory.stock_of("fuel")) == fuel + 1 and int(sim.facts.found["fuel"]) == 1, "Rich harvest 3: one fuel for five wood, counted")
	# Long arms: never more than a tree holds.
	teach(sim, "g_bag")
	var tree: Dictionary = sim.resource_nodes.filter(func(x): return x["kind"] == "wood")[0]
	sim.fields.nodes[tree["id"]]["units"] = 3
	var got: Array = [sim.hero_work._harvest(sim, [tree]), sim.hero_work._harvest(sim, [tree])]
	check(got == [3, 0] and int(sim.inventory.cargo_snapshot()["wood"]) == 3, "never more than a tree holds")
	check(sim.strategy.swing_targets() == 2 * int(sim.config["gather"]["targets_per_swing"]), "Big bag: two at one swing")

func _loot() -> void:
	var sim := town()
	for i in 2:
		for e in sim.nests.nests[i]["enemies"]:
			e.damage(999)
	sim.nests.step(0.1)
	rich(sim)
	var metal := int(sim.inventory.stock_of("metal"))
	sim.housing.settlement_tier = "settlers"
	teach(sim, "c_march", 3)
	check(int(sim.inventory.stock_of("metal")) == metal + 8 and sim.skills.looted == 2, "Quick march 3 pays for nests cleared before")
	sim.skills.pay_loot()
	check(int(sim.inventory.stock_of("metal")) == metal + 8, "but only once ever")

func _same_twice() -> void:
	var digests: Array = []
	for run in 2:
		var sim := town()
		for w in sim.workers:
			w.recover_health()
			w.request_role("gatherer")
		for kind in ["sawmill", "kiln"]:
			machine(sim, kind, 1)
		for id in ["m_pace", "m_early", "g_crew", "g_more", "f_arm"]:
			teach(sim, id)
		for i in 1500:
			sim.step()
		digests.append(sim.state_digest())
	check(digests[0] == digests[1], "same seed, same commands, same town after 1500 steps")

# --- saves ----------------------------------------------------------------------------------------
## A save as it was before skills: no record, no steel or furniture, trained ranks.
func age(raw: Dictionary, ranks: Array) -> Dictionary:
	var old := raw.duplicate(true)
	old.erase("skills")
	old.erase("village_orders")
	old["gear"]["traits"] = {"packing": ranks[0], "fieldcraft": ranks[1], "craftsmanship": ranks[2]}
	var tables: Array = [old["ledger"]["stock"], old["ledger"]["cargo"], old["ledger"]["cache"], old["ledger"]["deposited"], old["facts"]["base_made"], old["facts"]["base_used"]]
	for id in old["ledger"]["holders"]:
		tables.append(old["ledger"]["holders"][id]["stock"])
	for day in old["facts"]["days"]:
		tables.append_array([day["made"], day["used"]])
	for t in tables:
		t.erase("steel")
		t.erase("furniture")
	return old

func _old_save(world: World) -> void:
	var sim = world.sim
	for good in ["wood", "scrap", "planks"]:
		sim.inventory.receive_worker(good, 14)
	check(sim.settlement.place("sawmill", sim.settlement.nearest_valid_cell("sawmill", Vector3(6, 0, 8)), false, []), "fixture: a Sawmill")
	sim.sync_stations()
	for i in 700:
		sim.step()
	check(world.save_checkpoint(SAVE_PATH), "fixture: a town is saved")
	var raw: Dictionary = Save.read_raw(SAVE_PATH)
	var bad: Array = []
	for a in 3:
		for b in 3:
			for c in 3:
				var old := age(raw, [a, b, c])
				var load := 20 + 5 * a
				old["ledger"]["cargo"]["wood"] = load
				var copy := old.duplicate(true)
				var staged: Dictionary = Save.decode(old, sim.config)
				if staged.is_empty() or old != copy:
					bad.append([a, b, c, "refused or changed the source"])
					continue
				var record: Dictionary = staged["data"]["skills"]
				if staged["inventory"].cargo_total() - int(raw["ledger"]["cargo"]["scrap"]) - int(raw["ledger"]["cargo"]["food"]) != load or record["perks"].has("g_bag") != (a > 0) or record["perks"].has("g_feet") != (b > 0) or record["perks"].has("m_hands") != (c > 0):
					bad.append([a, b, c, record])
	check(bad.is_empty(), "27 old saves with every training rank load with a full bag (%s)" % str(bad))
	# Work went slower before: a machine may be further along than one whole batch takes now.
	var works := age(raw, [0, 0, 0])
	works["schema"] = 35
	var busy := 0
	for id in works["stations"]:
		works["stations"][id]["progress"] = 23.5
		busy += 1
	check(busy > 0 and not Save.decode(works, sim.config).is_empty(), "an old save with %d machines at work loads" % busy)
	var staged: Dictionary = Save.decode(age(raw, [2, 1, 0]), sim.config)
	world._restore_session(staged)
	check(world.sim.skills.has("g_bag") and world.sim.inventory.cargo_capacity == 44 and world.sim.inventory.stock_snapshot()["wood"] == raw["ledger"]["stock"]["wood"], "training became skills, storage is the same")
	check(world.save_checkpoint(SAVE_PATH) and world.load_checkpoint(SAVE_PATH) and world.sim.strategy.traits == {"packing": 0, "fieldcraft": 0, "craftsmanship": 0}, "and it saves in the new way")

## Goods the hero took for an order pass a machine that would like them.
func _order_bag() -> void:
	var sim := town()
	var shop = machine(sim, "workshop", 1)
	empty(sim)
	sim.neighbors._opened["ashforge"] = true
	sim.village_orders.open["ashforge"] = {"lines": [{"good": "metal", "need": 8, "done": 0}], "accepted": true, "gifts": 1, "credit": 0}
	sim.inventory.accept_cargo({"metal": 10})
	sim.hero_fetch = {"metal": 10}
	sim.hero_order = {"metal": 8}
	var y: float = sim.hero.position.y
	sim.hero.teleport(sim.job_board.station_point(shop.id) + Vector3.UP * y)
	for i in 10:
		sim.step()
	check(int(sim.inventory.cargo_snapshot()["metal"]) == 8, "the machine takes only what is not for the order (%d left)" % int(sim.inventory.cargo_snapshot()["metal"]))
	sim.village_orders.accept("ashforge", false)
	for i in 10:
		sim.step()
	check(int(sim.inventory.cargo_snapshot()["metal"]) < 8, "a paused order keeps nothing back")

func _full_cache(world: World) -> void:
	var sim = world.sim
	for nest in sim.nests.nests:
		for e in nest["enemies"]:
			e.damage(999)
	sim.nests.step(0.1)
	var inv = sim.inventory
	for good in inv._cache:
		inv._cache[good] = 0
	var most: int = int(sim.config["economy"]["cache_capacity"]) + sim.skills.most_from_nests(sim.config["content"], sim.nests.nests.size())
	inv._cache["scrap"] = most
	inv.cache_capacity = most
	check(world.save_checkpoint(SAVE_PATH) and world.load_checkpoint(SAVE_PATH) and world.sim.inventory.cache_total() == most, "all nest rewards in a full town still save (%d in the cache)" % most)
	var raw: Dictionary = Save.read_raw(SAVE_PATH)
	raw["ledger"]["cache"]["scrap"] += 1
	check(Save.decode(raw, sim.config).is_empty(), "more than the nests can pay is refused")

func _save_again(world: World) -> void:
	var sim = world.sim
	var room: int = sim.inventory.holder_capacity("hq")
	for id in ["m_pace", "m_more", "g_crew", "t_price"]:
		teach(sim, id)
	empty(sim)
	sim.inventory.set_holder_capacity("hq", room)
	for w in sim.workers:
		sim.apply({"cmd": "faction", "action": "assign", "id": w.recruit_id, "value": "gatherer"})
	for i in 900:
		sim.step()
	check(world.save_checkpoint(SAVE_PATH), "a town with skills saves")
	var before: Dictionary = sim.state_parts()
	var caps: Array = sim.workers.map(func(w): return w.cap)
	check(world.load_checkpoint(SAVE_PATH), "and loads")
	var after: Dictionary = world.sim.state_parts()
	var differ: Array = before.keys().filter(func(k): return var_to_str(before[k]) != var_to_str(after[k]))
	check(differ.is_empty() and world.sim.workers.map(func(w): return w.cap) == caps, "exactly as it was (%s)" % str(differ))
	var raw: Dictionary = Save.read_raw(SAVE_PATH)
	for change in [{"looted": -1}, {"looted": 99}, {"perks": ["m_pace", "m_pace"]}, {"set": 3}, {"queue": "g_bag"}, {"kept": {"g_bag": [NAN]}}, {"kept": {"no_such": [1.0]}}]:
		var wrong := raw.duplicate(true)
		wrong["skills"].merge(change, true)
		check(Save.decode(wrong, sim.config).is_empty(), "a broken record is refused (%s)" % str(change))
	raw["skills"]["perks"].append("no_such_skill")
	var staged: Dictionary = Save.decode(raw, sim.config)
	world._restore_session(staged)
	check(not staged.is_empty() and not world.sim.skills.perks.has("no_such_skill"), "a skill that no longer exists is left out")
