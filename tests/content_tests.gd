extends SceneTree
## Phase 2 M1: data-driven content is validated at load; bad data fails loudly.
const Content = preload("res://scripts/core/content.gd")
const Config = preload("res://scripts/core/balance_config.gd")
var n := 0
var fail := 0
func _initialize() -> void:
	call_deferred("_run")
func check(ok: bool, caption: String) -> void:
	n += 1
	if ok:
		print("PASS: ", caption)
	else:
		fail += 1
		printerr("FAIL: ", caption)
func mutated(content: Dictionary, mutator: Callable) -> String:
	var copy: Dictionary = content.duplicate(true)
	mutator.call(copy)
	return Content.validate(copy)
func _run() -> void:
	var content := Content.load_all()
	check(not content.is_empty() and Content.validate(content).is_empty(), "shipped content loads and validates")
	var ledger_goods := 0
	for g in content["goods"]["goods"]:
		if g["kind"] != "gear":
			ledger_goods += 1
	check(ledger_goods == 11 and Content.good_ids(content).has("planks") and not Content.good_ids(content).has("gold") and Content.good_ids(content).has("backpack_12"), "the 11 goods of GDD 5.1 exist (plus gear items from M5) and there is no currency")
	var cfg := Config.load_data()
	check(not cfg.is_empty() and cfg["content"].has("caravans") and cfg["buildings"]["depot"]["build_work"] == 6 and cfg["buildings"]["depot"]["extra_storage"] == 40, "balance loading merges content and keeps the classic building numbers")
	# Buildings.
	check(not mutated(content, func(c): c["buildings"]["buildings"][0]["levels"][0]["cost"]["gold"] = 5).is_empty(), "a gold cost is rejected")
	check(not mutated(content, func(c): c["buildings"]["buildings"][0]["levels"][0]["build_work"] = 400).is_empty(), "absurd build_work is rejected")
	check(not mutated(content, func(c): c["buildings"]["buildings"][0]["levels"][0].erase("build_work")).is_empty(), "missing build_work is rejected")
	check(not mutated(content, func(c): c["buildings"]["buildings"][0]["levels"] = []).is_empty(), "a building without levels is rejected")
	var depot: Dictionary = Content.building(content, "depot")
	check(depot["levels"].size() == 3 and depot["levels"][1]["capacity"] > depot["levels"][0]["capacity"] and depot["levels"][2]["capacity"] > depot["levels"][1]["capacity"], "warehouse levels L1-L3 grow capacity")
	check(not mutated(content, func(c): c["buildings"]["buildings"][0]["levels"][1]["capacity"] = 10).is_empty(), "shrinking capacity across levels is rejected")
	var sawmill: Dictionary = Content.building(content, "sawmill")
	check(sawmill["levels"][0]["spots"] == 1 and sawmill["levels"][2]["spots"] == 3, "station levels add operator spots (1-3)")
	check(not mutated(content, func(c): Content.building(c, "sawmill")["levels"][0]["spots"] = 4).is_empty(), "more than three operator spots is rejected")
	check(not mutated(content, func(c): Content.building(c, "sawmill")["levels"][0]["input_capacity"] = 50).is_empty(), "station buffers outside 6-12 are rejected")
	for id in ["farm", "workshop", "smelter", "herb_garden", "electronics_lab"]:
		check(Content.building(content, id)["requires_blueprint"] == true, "%s requires a blueprint (found in Phase 3, bought from caravans now)" % id)
	check(not mutated(content, func(c): Content.building(c, "kiln")["recipes"] = ["nonexistent"]).is_empty(), "a building naming an unknown recipe is rejected")
	# Recipes.
	var planks: Dictionary = {}
	for r in content["recipes"]["recipes"]:
		if r["id"] == "planks":
			planks = r
	check(int(planks["inputs"]["wood"]) == 2 and planks["inputs"].size() == 1 and int(planks["outputs"]["planks"]) == 1 and float(planks["work_seconds"]) == 24.0, "recipes match the model (2 wood -> 1 planks, 24 s)")
	check(not mutated(content, func(c): c["recipes"]["recipes"][0]["work_seconds"] = 100.0).is_empty(), "a long work time (a timer in disguise) is rejected")
	check(not mutated(content, func(c): c["recipes"]["recipes"][0]["inputs"] = {"unobtainium": 1}).is_empty(), "a recipe using an unknown good is rejected")
	check(not mutated(content, func(c): c["recipes"]["recipes"][0]["station"] = "teleporter").is_empty(), "a recipe for a station no building provides is rejected")
	# Goods and tiers.
	check(not mutated(content, func(c): c["goods"]["goods"].append({"id": "gold", "name": "Gold", "kind": "raw", "value": 1, "ledger": true})).is_empty(), "a currency good is rejected (barter only)")
	check(not mutated(content, func(c): c["goods"]["goods"].remove_at(0)).is_empty(), "removing a required good is rejected")
	var house2: Dictionary = content["tiers"]["house_daily_supplies"]["house_2"]
	check(house2.size() == 4 and int(house2["food"]) == 4 and int(house2["water"]) == 2 and int(house2["tools"]) == 1 and int(house2["medicine"]) == 1, "household supplies match GDD 5.7")
	check(not mutated(content, func(c): c["tiers"]["house_daily_supplies"]["shelter"]["gold"] = 1).is_empty(), "household supplies cannot name gold")
	check(content["roles"]["traits"].size() == 7 and content["roles"]["specialist"]["actions"] == 200, "seven traits (M1-02 adds Trader) and the 200-action specialist rule are data")
	# Caravans: finite, three to five offers, always a loss.
	check(content["caravans"]["caravans"].size() == 4 and content["caravans"]["arrive_every_days"] == 6 and content["caravans"]["arrive_every_days_patrolled"] == 4 and content["caravans"]["stay_days"] == 3, "four caravans arrive every 6 days (4 if patrolled) and stay 3")
	for caravan in content["caravans"]["caravans"]:
		var offer_count: int = caravan["offers"].size()
		check(offer_count >= 3 and offer_count <= 5, "%s brings 3-5 offers (%d)" % [caravan["id"], offer_count])
	check(not mutated(content, func(c): c["caravans"]["caravans"][0]["offers"][0]["get"] = {"wood": 40}).is_empty(), "an offer that returns more value than it takes (arbitrage) is rejected")
	check(not mutated(content, func(c): c["caravans"]["caravans"][0]["offers"][0].erase("stock")).is_empty(), "an offer without a finite stock is rejected")
	check(not mutated(content, func(c): c["caravans"]["caravans"][0]["offers"].resize(1)).is_empty(), "a caravan with too few offers is rejected")
	check(not mutated(content, func(c): c["caravans"]["caravans"][0]["offers"][3]["get"] = {"blueprint:house": 1}).is_empty(), "a blueprint for a building that needs none is rejected")
	check(not mutated(content, func(c): c["caravans"]["caravans"][0]["offers"][0]["give"] = {"survivor:any": 1}).is_empty(), "players cannot sell survivors")
	# Every offer loses value for the player, so any buy -> sell cycle loses goods.
	var goods := {}
	for g in content["goods"]["goods"]:
		goods[g["id"]] = g
	var worst := 0.0
	for caravan in content["caravans"]["caravans"]:
		for offer in caravan["offers"]:
			var given := Content.side_value(offer["give"], goods, content["caravans"]["special_values"])
			var received := Content.side_value(offer["get"], goods, content["caravans"]["special_values"])
			worst = maxf(worst, float(received) / float(given))
	check(worst <= float(content["caravans"]["max_value_return"]) + 0.0001, "no offer returns more than %.0f%% of what it takes (worst %.2f)" % [float(content["caravans"]["max_value_return"]) * 100.0, worst])
	# Broken files fail loudly.
	check(Content._read("res://tests/does_not_exist.json") == null, "a missing content file reads as nothing (load_all then fails loudly)")
	# Phase 2 M2 data rules.
	check(not mutated(content, func(c): c["recipes"]["recipes"][0]["inputs"] = {}).is_empty(), "only a source recipe (the well) may take nothing in")
	check(not mutated(content, func(c): c["recipes"]["recipes"][8]["inputs"] = {"wood": 1}).is_empty(), "a source recipe may not take goods in")
	check(not mutated(content, func(c): c["buildings"]["region_tags"] = {}).is_empty(), "region tags are required")
	check(not mutated(content, func(c): c["buildings"]["buildings"][10]["regions"] = ["moon"]).is_empty(), "a building cannot name an unknown region tag")
	check(not mutated(content, func(c): c["buildings"]["starting_blueprints"] = ["depot"]).is_empty(), "the starting crate cannot hold a blueprint for a building that needs none")
	check(not mutated(content, func(c): c["buildings"]["starting_blueprints"] = ["gold_mine"]).is_empty(), "the starting crate cannot name an unknown building")
	check(not mutated(content, func(c): c["recipes"]["recipes"][3]["inputs"] = {"planks": 11, "metal": 11}).is_empty(), "a station's buffers must hold one whole cycle of each recipe")
	check(not mutated(content, func(c): c["buildings"]["buildings"][5]["levels"][0]["capacity"] = 99).is_empty(), "hut storage must not shrink with level")
	# M1-06: the three huts are one Camp; a Camp needs Gatherer slots, a reach and a growing capacity.
	var camp_index := 0
	for i in range(content["buildings"]["buildings"].size()):
		if content["buildings"]["buildings"][i]["id"] == "camp":
			camp_index = i
	check(not mutated(content, func(c): c["buildings"]["buildings"][camp_index]["levels"][0].erase("slots")).is_empty(), "a camp must have Gatherer slots")
	check(not mutated(content, func(c): c["buildings"]["buildings"][camp_index]["levels"][0].erase("reach")).is_empty(), "a camp must have a reach")
	var mill := Content.building(content, "sawmill")
	check(mill["levels"].size() == 3 and mill["levels"][2]["spots"] == 3 and Content.recipe(content, "water")["source"] == true and Content.tier_rank("engineers") == 2, "content helpers: building levels, source recipes, tier ranks")
	# Phase 2 M5 data rules.
	check(not mutated(content, func(c): c["buildings"]["buildings"][0]["levels"][0]["cost"]["backpack_12"] = 1).is_empty(), "a gear item cannot be a building cost (it is not a stockable good)")
	check(Content.building(content, "paving")["role"] == "path" and Content.recipe(content, "hero_pack_3")["min_tier"] == "engineers" and Content.recipe(content, "backpack_12")["outputs"].has("backpack_12"), "paving is a path building; backpack recipes exist with tiers")
	print("Content: ", n - fail, "/", n)
	quit(0 if fail == 0 else 1)
