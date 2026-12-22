extends "res://tests/automation_tests.gd"
## Skills (owner, 2026-12-22): every skill can be learned and taken back with nothing lost but its price, goods stay
## whole when a machine changes its recipe, and older saves with hero training load as skills.
const Content = preload("res://scripts/core/content.gd")
const RICH := 60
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
func master(sim) -> void:
	for branch in sim.skills.BRANCHES:
		sim.skills.add_xp(branch, 40000)

func rich(sim) -> void:
	sim.inventory.set_holder_capacity("hq", 5000)
	for good in Ledger.KINDS:
		sim.inventory.receive_worker(good, maxi(0, RICH - sim.inventory.stock_of(good)), "hq")
	sim.village_orders.gifts = {"acorn": 90, "ember": 90, "sunflower": 90}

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

func teach(sim, id: String) -> void:
	if sim.skills.has(id):
		return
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
	return var_to_str([parts, sim.inventory.cargo_capacity, sim.workers.map(func(w): return w.cap), sim.stations.values().map(func(s): return [s.auto_rate, s.speed(), s.input_share(), s.batch_seconds(), s.output_fits()]), sim.strategy.movement_speed(), sim.strategy.gather_interval(), sim.clearing.hero_strength(), sim.clearing.guard_strength(), sim.job_board.camps()])

func stored(sim) -> Dictionary:
	return sim.inventory.stock_snapshot()

# --- tests ----------------------------------------------------------------------------------------
func _every_skill() -> void:
	var sim := town()
	for p in sim.config["content"]["skills"]["perks"]:
		perk_rows[p["id"]] = p
	master(sim)
	for kind in ["kiln", "smelter", "workshop"]:
		machine(sim, kind, 1)
	for id in perk_rows:
		var before_all := state_without_price(sim)
		var needs := prepare(sim, id)
		rich(sim)
		var before := state_without_price(sim)
		var goods := stored(sim)
		var done := cmd(sim, "learn", id)
		var paid: bool = perk_rows[id]["cost"].keys().all(func(g): return int(stored(sim)[g]) == int(goods[g]) - int(perk_rows[id]["cost"][g]))
		var known: bool = sim.skills.has(id) and (not perk_rows[id].has("twin") or sim.skills.has(perk_rows[id]["twin"]))
		var back := cmd(sim, "forget", id)
		check(done["ok"] and paid and known and back["ok"] and state_without_price(sim) == before, "%s: learned for its price, taken back as before (%s%s)" % [id, done["reason"], back["reason"]])
		needs.reverse()
		for other in needs:
			cmd(sim, "forget", other)
		check(state_without_price(sim) == before_all, "%s: its row below goes too" % id)
	check(sim.skills.perks.is_empty() and sim.skills.points() == 16, "all 16 stars are back")

func _blocks() -> void:
	var sim := town()
	var rows := func(branch: String) -> Dictionary:
		var out := {}
		for p in sim.skills.view(branch)["perks"]:
			out[p["id"]] = p
		return out
	check(rows.call("make")["m_hands"]["block"] == "level" and rows.call("make")["m_hands"]["words"] == "Make 1" and sim.skills.snapshot() == {}, "a new town knows nothing and saves nothing")
	sim.skills.add_xp("make", 100)
	check(sim.skills.points() == 1 and rows.call("make")["m_hands"]["block"] == "goods" and sim.skills.can_learn_any("make") and not sim.skills.can_learn_any("gather"), "100 Make points: a star, and the goods are missing")
	master(sim)
	check(rows.call("make")["m_fine"]["block"] == "link" and rows.call("make")["m_fine"]["words"] == "First: Steel", "Fine works needs Steel first")
	teach(sim, "f_steel")
	check(rows.call("make")["m_steel"]["twin"] and rows.call("make")["m_fine"]["block"] != "link", "Steel learned as a fighter counts for the maker")
	teach(sim, "m_fine")
	check(cmd(sim, "forget", "f_steel")["reason"] == "Fine works needs it." and sim.skills.has("f_steel"), "and stays while Fine works hangs on it")
	check(rows.call("make")["m_mass"]["block"] == "choice" and rows.call("make")["m_mass"]["words"] == "You chose Fine works", "the last row is one choice")
	teach(sim, "t_coin")
	empty(sim)
	sim.neighbors.coins = 1000
	var row: Dictionary = rows.call("gather")["g_bag"]
	check(row["coins"] == 8 * 5 * 3 and row["block"] == "" and cmd(sim, "learn", "g_bag")["ok"] and sim.neighbors.coins == 880, "Coins will do: missing goods cost 3 times their value")
	sim.inventory.accept_cargo({"wood": 25})
	check(cmd(sim, "forget", "g_bag")["reason"] == "Empty your bag first." and sim.inventory.cargo_capacity == 30, "a full bag cannot shrink")

func _switch() -> void:
	var sim := town()
	master(sim)
	var smelter = machine(sim, "smelter", 1)
	rich(sim)
	check(sim.switch_recipe(smelter.id, "steel")["reason"] == "Learn it first.", "a locked recipe says so")
	teach(sim, "m_steel")
	smelter.accept_input("scrap", 4)
	smelter.accept_input("fuel", 2)
	smelter.output["metal"] = 3
	smelter.progress = 11.0
	var total := stored(sim)
	check(sim.apply({"cmd": "jobs", "action": "recipe", "station": smelter.id, "recipe": "steel"})["ok"] and smelter.recipe_id == "steel" and smelter.progress == 0.0, "a machine with goods in it changes to steel")
	check(int(stored(sim)["scrap"]) == int(total["scrap"]) + 4 and int(stored(sim)["fuel"]) == int(total["fuel"]) + 2 and int(stored(sim)["metal"]) == int(total["metal"]) + 3, "what lay in it is back in storage")
	# Two machines, room for only one of them: taking the skill back changes nothing.
	var second = machine(sim, "smelter", 1)
	sim.switch_recipe(second.id, "steel")
	for st in [smelter, second]:
		st.accept_input("metal", 4)
	sim.inventory.set_holder_capacity("hq", sim.inventory.stock_total() + 6)
	total = stored(sim)
	check(cmd(sim, "forget", "m_steel")["reason"] == "No room in storage." and stored(sim) == total and smelter.recipe_id == "steel" and smelter.input["metal"] == 4 and sim.skills.has("m_steel"), "no room for both: refused whole")
	sim.inventory.set_holder_capacity("hq", 5000)
	check(cmd(sim, "forget", "m_steel")["ok"] and smelter.recipe_id == "metal" and second.recipe_id == "metal" and int(stored(sim)["metal"]) == int(total["metal"]) + 8, "with room both make metal again")
	var kiln = machine(sim, "kiln", 1)
	kiln.accept_input("wood", 7)
	kiln.output["fuel"] = 2
	kiln.progress = 12.0
	teach(sim, "m_slow")
	check(kiln.recipe_id == "fuel_slow" and kiln.input["wood"] == 7 and kiln.output["fuel"] == 2 and is_equal_approx(kiln.progress, 18.0) and machine(sim, "kiln", 1).recipe_id == "fuel_slow", "Slow burn changes every Kiln in place, also a new one")
	check(sim.skills.recipe_chips(kiln).size() == 1 and sim.skills.recipe_chips(smelter).map(func(c): return c["open"]) == [true, false, false], "chips: no choice at a Kiln, two locked ones at a Smelter")

func _fine_works() -> void:
	var sim := town()
	master(sim)
	teach(sim, "m_fine")
	var shop = machine(sim, "workshop", 1)
	shop.accept_input("planks", 5)
	shop.accept_input("metal", 5)
	while shop.has_inputs():
		shop.step(1.0, 1.0)
	check(shop.cycles == 5 and shop.produced["tools"] == 7 and shop.output["tools"] == 7 and shop.made_since(0, "tools") == 7, "Fine works: 7 tools from 5 batches")
	var twin = load("res://scripts/sim/sim_station.gd").for_building(sim.config, sim.settlement, sim.settlement.buildings[sim.settlement.building_at_anchor(shop.anchor)])
	check(twin.restore(shop.snapshot()) and twin.produced == shop.produced and twin.consumed == shop.consumed, "the made total survives a save")

func _machines() -> void:
	var sim := town()
	master(sim)
	var one = machine(sim, "sawmill", 1)
	var two = machine(sim, "sawmill", 2)
	teach(sim, "m_early")
	check(one.auto_rate == 0.25 and two.auto_rate == 0.5 and not one.can_specialise(), "Self-starters: only a level 1 machine changes")
	sim.sync_stations()
	check(one.auto_rate == 0.25, "and it stays so when the town is built on")
	teach(sim, "m_both")
	check(is_equal_approx(two.speed(), 1.5) and is_equal_approx(two.input_share(), 2.0 / 3.0) and one.speed() == 1.0, "Both ways: fast and thrifty from level 2")
	teach(sim, "m_mass")
	check(one.auto_rate == 0.75 and two.auto_rate == 1.0, "Big works: half a Maker more")

func _people() -> void:
	var sim := town()
	master(sim)
	var w = sim.workers[0]
	w.recover_health()
	w.request_role("gatherer")
	var plain: int = w.cap
	teach(sim, "g_crew")
	teach(sim, "f_fit")
	check(w.cap == plain + 4, "Strong crew: a Gatherer carries 4 more")
	w.request_role("guard")
	sim.step()
	check(w.cap == plain + 6, "and as a Guard with Fit Guards 6 more")
	var gathered := int(sim.skills.xp["gather"])
	rich(sim) # Strong crew came by way of Side finds
	var fuel := int(sim.inventory.stock_of("fuel"))
	sim.skills.find("wood", 9, 10)
	sim.skills.find("wood", 10, 19)
	check(int(sim.inventory.stock_of("fuel")) == fuel + 1 and int(sim.facts.found["fuel"]) == 1 and gathered >= 40000, "Side finds: one fuel for ten wood, counted")
	# Long arms: never more than a tree holds.
	cmd(sim, "forget", "g_crew")
	teach(sim, "g_hero")
	var tree: Dictionary = sim.resource_nodes.filter(func(x): return x["kind"] == "wood")[0]
	sim.fields.nodes[tree["id"]]["units"] = 3
	var got: Array = [sim.hero_work._harvest(sim, [tree]), sim.hero_work._harvest(sim, [tree]), sim.hero_work._harvest(sim, [tree])]
	check(got == [2, 1, 0] and int(sim.inventory.cargo_snapshot()["wood"]) == 3, "Long arms take 2, then the last 1")

func _loot() -> void:
	var sim := town()
	master(sim)
	for i in 2:
		for e in sim.nests.nests[i]["enemies"]:
			e.damage(999)
	sim.nests.step(0.1)
	rich(sim)
	var metal := int(sim.inventory.stock_of("metal"))
	cmd(sim, "learn", "f_loot")
	check(int(sim.inventory.stock_of("metal")) == metal + 8 and sim.skills.looted == 2, "Salvage pays for nests cleared before")
	cmd(sim, "forget", "f_loot")
	cmd(sim, "learn", "f_loot")
	check(int(sim.inventory.stock_of("metal")) == metal + 8, "but only once ever")
	for nest in sim.nests.nests:
		for e in nest["enemies"]:
			e.damage(999)
	sim.nests.step(0.1)
	sim.skills.xp["fight"] = 0
	sim.skills.refresh_level("fight")
	check(sim.skills.level("fight") == 4, "all nests cleared is Fight 4")

func _same_twice() -> void:
	var digests: Array = []
	for run in 2:
		var sim := town()
		master(sim)
		for w in sim.workers:
			w.recover_health()
			w.request_role("gatherer")
		for kind in ["sawmill", "kiln"]:
			machine(sim, kind, 1)
		for id in ["m_slow", "m_early", "g_crew", "g_finds", "f_loot"]:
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
				if staged["inventory"].cargo_total() - int(raw["ledger"]["cargo"]["scrap"]) - int(raw["ledger"]["cargo"]["food"]) != load or record["bonus"] != a + b + c or record["perks"].has("g_bag") != (a > 0) or record["perks"].has("g_feet") != (b > 0) or record["perks"].has("m_hands") != (c > 0):
					bad.append([a, b, c, record])
	check(bad.is_empty(), "27 old saves with every training rank load with a full bag (%s)" % str(bad))
	var staged: Dictionary = Save.decode(age(raw, [2, 1, 0]), sim.config)
	world._restore_session(staged)
	check(world.sim.skills.has("g_bag") and world.sim.skills.points() >= 1 and world.sim.inventory.cargo_capacity == 30 and world.sim.inventory.stock_snapshot()["wood"] == raw["ledger"]["stock"]["wood"], "training became skills and spare stars, storage is the same")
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
	master(sim)
	var room: int = sim.inventory.holder_capacity("hq")
	for id in ["m_slow", "m_both", "g_crew", "t_coin"]:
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
	for change in [{"bonus": 7}, {"looted": -1}, {"xp": {"make": 1}}, {"perks": ["m_hands", "m_hands"]}]:
		var wrong := raw.duplicate(true)
		wrong["skills"].merge(change, true)
		check(Save.decode(wrong, sim.config).is_empty(), "a broken record is refused (%s)" % str(change))
	raw["skills"]["perks"].append("no_such_skill")
	var staged: Dictionary = Save.decode(raw, sim.config)
	world._restore_session(staged)
	check(not staged.is_empty() and not world.sim.skills.perks.has("no_such_skill"), "a skill that no longer exists gives its star back")
