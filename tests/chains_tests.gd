extends "res://tests/lines_tests.gd"
## Every chain stands on its own (owner, 2026-12-27: "more revising for how it is all connected"; logs/19 §4): what a
## machine makes and what it is raised with come from one raw good, so does each way to fight. Old games keep what they
## held and finish what they began. Desktop / headless.
const Map := preload("res://scripts/core/production_map.gd")
const Plan := preload("res://scripts/ui/plan_page.gd")
const BEFORE := "res://tests/fixtures/chains_before.save"
## What that save held: in stores, and in machines that take fewer goods now.
const HELD := {"wood": 10, "fuel": 8 + 2 + 2 + 4, "planks": 12 + 1, "steel": 6 + 4}

func _run() -> void:
	_recipes()
	_raises()
	_ways()
	_marks()
	_coins()
	_told()
	await _before()
	await _begun()
	print("Chains: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

func content() -> Dictionary:
	return Config.load_data()["content"]

func _recipes() -> void:
	for r in content()["recipes"]["recipes"]:
		var made := Map.chain_of(str(r["outputs"].keys()[0]))
		if r["id"] in ["fuel", "fuel_slow"]:
			made = Map.chain_of("wood")
		check(r["inputs"].keys().all(func(g): return Map.chain_of(str(g)) == made), "%s is made of its own chain" % r["id"])

func _raises() -> void:
	for b in content()["buildings"]["buildings"]:
		if b["role"] != "station":
			continue
		var from := 2 if b["id"] in ["farm", "well", "herb_garden", "kiln", "scrap_yard", "sulphur_pit", "powder_mill", "salt_pan", "fish_house"] else 1 # planks begin it
		var chains := {}
		for level in b["levels"].slice(from):
			for good in level["cost"]:
				chains[Map.chain_of(str(good))] = true
		if b["id"] in ["salt_pan", "fish_house"]:
			check(chains.size() == 2 and chains.has(Map.chain_of("stone")) and chains.has(Map.chain_of("salt")), "%s is raised with stone and salted fish" % b["name"])
		elif b["id"] in ["sulphur_pit", "powder_mill"]:
			check(chains.size() == 2 and chains.has(Map.chain_of("stone")), "%s is raised with stone and powder" % b["name"])
		elif b["id"] in ["farm", "well", "herb_garden", "flax_field", "loom"]:
			check(chains.keys().all(func(c): return c in [Map.chain_of("flax"), Map.chain_of("medicine")]), "%s is raised with what the fields give" % b["name"])
		else:
			check(chains.size() == 1, "%s is raised with goods of one chain" % b["name"])

func _ways() -> void:
	var pays := {}
	for row in Map.pays(content()):
		pays[row["raw"]] = row
	check(pays["wood"]["buildings"].has("House") and pays["wood"]["buildings"].has("Fire tower") and pays["wood"]["gear"] == ["Spear"] and pays["wood"]["skills"] == ["make"], "wood: homes, fire towers, the Spear, Make skills")
	check(pays["scrap"]["gear"].has("Rifle") and pays["scrap"]["buildings"].has("Guard tower") and pays["scrap"]["skills"].has("fight"), "scrap: guns, gun towers, Fight skills")
	check(pays["stone"]["buildings"].has("Wall") and pays["stone"]["gear"] == ["War hammer"] and pays["stone"]["skills"] == ["town"], "stone: walls, the hammer, Town skills")
	check(pays["flax"]["skills"].has("command") and pays["flax"]["skills"].has("gather"), "the fields: squads and gatherers")

func _marks() -> void:
	var sim := quiet()
	var gear = sim.gear
	check(gear.mark_cost("spear", 0).has("furniture") and gear.mark_cost("hammer", 1).keys() == ["bricks"] and gear.mark_cost("rifle", 0) == gear.cfg["marks"][0]["cost"], "a weapon is made better with the goods it is made of")

func _coins() -> void:
	var sim := quiet()
	check(sim.skills.coin_share("t_pack") == 1.0 and sim.skills.coin_share("m_pace") == 0.5, "Trade skills can be bought with coins alone, others half")
	for good in sim.inventory.stock_snapshot():
		sim.inventory.take_from_holder("hq", good, 9999)
	sim.neighbors.coins = 5000
	check(sim.skills.problem("t_pack") == "" and sim.skills.problem("m_pace") != "", "with coins and empty stores only the Trade skill can be learned")

func _told() -> void:
	var sim := quiet()
	var rows: Array = Plan.facts(sim).filter(func(r): return r["id"] == "pays")
	check(rows.size() == 1 and rows[0]["rules"].any(func(t): return t.begins_with("Scrap") and t.contains("Rifle")) and not rows[0]["rules"].any(func(t): return t.contains("powder")), "Town, Plan says what pays for what; powder only with the second city")

func everything(sim, good: String) -> int:
	var many: int = sim.inventory.stock_of(good) + int(sim.inventory.cache_snapshot().get(good, 0))
	for id in sim.stations:
		many += int(sim.stations[id].input.get(good, 0)) + int(sim.stations[id].output.get(good, 0))
	return many

func _before() -> void:
	var w = await scene_world()
	DirAccess.copy_absolute(ProjectSettings.globalize_path(BEFORE), ProjectSettings.globalize_path(w.save_path))
	var staged: Dictionary = Save.read_best(w.save_path, w.config)
	check(not staged.is_empty(), "a save with fuel in the Smelter and planks in the Workshop opens")
	if not staged.is_empty():
		w._restore_session(staged)
		var sim = w.sim
		for good in HELD:
			check(everything(sim, good) >= HELD[good], "nothing is lost: %d %s of %d" % [everything(sim, good), good, HELD[good]])
		check(sim.stations.values().all(func(st): return st.input.keys().all(func(g): return st.recipe_in.has(g))), "no machine holds what it does not take")
		for i in 100:
			sim.step()
		check(w.save_checkpoint(w.save_path) and not Save.read_best(w.save_path, w.config).is_empty(), "it runs, saves and opens again")
	w.queue_free()
	await process_frame

## An upgrade begun at the old price is finished at the old price.
func _begun() -> void:
	var w = await scene_world()
	var sim = w.sim
	var hold: int = sim.inventory.holder_capacity("hq")
	sim.inventory.set_holder_capacity("hq", 500)
	for good in ["wood", "planks", "scrap", "metal"]:
		sim.inventory.receive_worker(good, 40, "hq")
	var b := built(sim, "sawmill", Vector3(14, 0, 12))
	for i in 300: # whoever stood there walks away
		sim.step()
	for good in ["planks", "scrap", "metal"]:
		sim.inventory.receive_worker(good, 40, "hq")
	check(sim.settlement.upgrade_or_wait(b["anchor"]) != "" and sim.settlement.sites.size() == 1, "fixture: an upgrade is under way")
	sim.sync_sites()
	for good in sim.inventory.stock_snapshot():
		sim.inventory.take_from_holder("hq", good, maxi(0, sim.inventory.available(good) - 4))
	sim.inventory.set_holder_capacity("hq", hold)
	for x in sim.workers: # the machine was put where somebody may have stood
		x.position = Vector3(-4, 0, 7) if sim.settlement.gets_home(Vector3(-4, 0, 7)) else sim.hero.position
		x.route.clear()
	var data: Dictionary = Save.capture(w).duplicate(true)
	check(not Save.decode(data.duplicate(true), w.config).is_empty(), "fixture: it saves")
	var old: Dictionary = data["sites"][0]["price"].duplicate()
	old["tools"] = 2 # a good it does not cost today
	data["sites"][0]["price"] = old
	data["sites"][0]["state"]["delivered"]["tools"] = 0
	var staged: Dictionary = Save.decode(data, w.config)
	check(not staged.is_empty(), "a site begun for other goods than today's still opens")
	if not staged.is_empty():
		check(staged["sites"].values()[0].needs == old, "and still costs what it was begun for")
	w.queue_free()
	await process_frame
