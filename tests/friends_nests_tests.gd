extends SceneTree
## Friends by volume and nests of every colour (owner, 2026-12-27: "If we trade a lot it gives more levels … so volume
## matters", "sometimes I dont have nests, or the map has tough nests, make tough nests give me more and colour code them").
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Nests = preload("res://scripts/sim/sim_nests.gd")
const Neighbors = preload("res://scripts/sim/sim_neighbors.gd")
const Valley = preload("res://scripts/core/valley.gd")
const Save = preload("res://scripts/core/session_save.gd")
const NestCard = preload("res://scripts/ui/nest_card.gd")
const Hides = preload("res://scripts/sim/sim_hides.gd")
const ProductionMap = preload("res://scripts/core/production_map.gd")
const RunCard = preload("res://scripts/ui/run_card.gd")
const StallView = preload("res://scripts/ui/neighbor_panel.gd")
const MAIN := preload("res://scenes/main.tscn")
const SAVE_PATH := "user://friends_nests_tests.save"
const RUNS := 40
var n := 0
var fail := 0
var cfg: Dictionary

func check(ok: bool, what: String) -> void:
	n += 1
	if not ok:
		fail += 1
	print("%s: %s" % ["PASS" if ok else "FAIL", what])

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	cfg = Config.load_data()
	_levels()
	_volume()
	_orders()
	_grades()
	_runs()
	_hides()
	await _saved()
	print("Friends and nests: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

func make(land: int) -> SimWorld:
	var sim := SimWorld.new()
	sim.setup(cfg, land, land)
	return sim

func _levels() -> void:
	var sim := make(0)
	var nb = sim.neighbors
	var seen := []
	for points in [0, 150, 500, 1200, 2500, 9000]:
		nb.friendship["greenrow"] = points
		seen.append(nb.friend_level("greenrow"))
	check(seen == [0, 1, 2, 3, 4, 4], "five levels: 0, 150, 500, 1200, 2500 points (%s)" % str(seen))
	check(nb.friend_pips("greenrow") == "●●●●●" and nb.friend_next("greenrow") == 0 and nb.level_name(4) == "Ally", "the top one is an Ally with five hearts")
	var sell := []
	var buy := []
	for points in [0, 150, 500, 1200, 2500]:
		nb.friendship["greenrow"] = points
		sell.append(nb.sell_mult("greenrow"))
		buy.append(nb.buy_mult("greenrow", "food"))
	check(range(4).all(func(i): return sell[i + 1] >= sell[i] and buy[i + 1] <= buy[i]) and sell[4] > sell[2] and buy[4] < buy[2], "each level pays at least as well and asks no more (%s, %s)" % [str(sell), str(buy)])
	check(nb.order.all(func(id): return nb.def(id)["sells"].keys().all(func(good): return nb.room_for(id, good) == 0)), "no village buys back what it makes itself")
	# Nothing is bought to be sold again, by hand either (owner, 2026-12-28: "Donot do arbitrage").
	sim = make(0)
	nb = sim.neighbors
	nb.coins = 500
	for id in nb.order:
		nb.friendship[id] = 2500
		sim.settlement.revealed[nb.places[id]["section"]] = true
	var stop: Array = nb.order.filter(func(id): return nb.def(id)["wants"].has("food") and nb.is_valley(id))
	sim.hero.position = nb.post("greenrow")
	check(nb.buy("greenrow", "food", 5)["ok"], "food bought by hand")
	sim.drain_events()
	sim.hero.position = nb.post(stop[0])
	var mine: int = sim.dealer.own("food")
	check(mine == sim.inventory.stock_of("food") and nb.sell_problem(stop[0], "food", 5) == ("" if mine >= 5 else "Bought, not sold on."), "what was bought is not your own (%d)" % mine)
	sim.dealer.bought["food"] += mine
	check(nb.sell_problem(stop[0], "food", 1) == "Bought, not sold on.", "and it is not sold on at another village")
	sim.inventory.receive_worker("food", 3)
	check(nb.sell_problem(stop[0], "food", 3) == "" and nb.sell_problem(stop[0], "food", 4) != "", "of your own as many as you have")

## The most a day brings that only carries goods from the villages that make them to those that use them, all six Allies
## of full size: what one makes in a day, or the other uses, with the price as tired as it is after days of it.
## What `units` of a good bring, sold one after the other.
func _brings(nb, id: String, good: String, units: int) -> int:
	return range(units).reduce(func(sum, i): return sum + nb.sell_price_at(id, good, int(nb.places[id]["stock"].get(good, 0)) + i), 0)

func _volume() -> void:
	var sim := make(0)
	var nb = sim.neighbors
	var good: String = nb.def("greenrow")["wants"].keys()[0]
	var early := _brings(nb, "greenrow", good, 30)
	nb.friendship["greenrow"] = 2500
	var one := float(nb.sell_mult("greenrow"))
	var late := _brings(nb, "greenrow", good, 30)
	check(float(late) > float(early) * one, "a big load brings an Ally's price AND loses less on the way (30 %s: %d, before %d)" % [good, late, early])
	nb.add_growth("greenrow", 2500)
	check(nb.level_of("greenrow") == 4 and int(nb.def("greenrow")["wants"][good]["target"]) >= 3 * int(make(0).neighbors.def("greenrow")["wants"][good]["target"]), "and the village grew with it: it takes several times as much")
	check(_brings(nb, "greenrow", good, 60) > late * 1.5, "so twice the load really brings a lot more")

## Villages ask for goods at every friend level (at the two highest nothing came: the list had three rows).
func _orders() -> void:
	var sim := make(7)
	for points in [0, 150, 500, 1200, 2500]:
		sim.neighbors.friendship["greenrow"] = points
		var made: Variant = sim.village_orders._draw("greenrow", 1, "", 0, "")
		check(made is Dictionary and made.has("lines") and int(made["gifts"]) > 0, "an order at %d points" % points)

func _grades() -> void:
	var data: Dictionary = cfg["content"]["nests"]
	var worth := []
	for g in data["grades"]:
		worth.append(g["reward"].keys().reduce(func(sum, good): return sum + int(g["reward"][good]) * _value(good), 0))
	check(range(3).all(func(i): return worth[i + 1] > worth[i]), "the tougher, the more it pays (%s)" % str(worth))
	check(range(1, 4).all(func(i): return float(worth[i]) / float(data["grades"][i]["from"]) >= float(worth[0]) / 7.0), "and more for each point of danger")
	check(data["grades"].map(func(g): return g["color"]).all(func(c): return data["grades"].filter(func(g): return g["color"] == c).size() == 1), "each has a colour of its own")

func _value(good: String) -> int:
	return make_value.get_or_add(good, make(0).neighbors.base(good))
var make_value := {}

## Luck (owner: "Let the magic of randomness hit, like the concept of a god seed"): every part of a run is a lot of its own.
func _runs() -> void:
	var moods := {}
	var tough := 0
	var grades := {}
	var near := {}
	var lovers := {}
	var wrong := []
	var places := {}
	for land in range(1, RUNS + 1):
		var sim := make(land)
		var luck := Nests.luck_of(sim.nests.data, land, sim.settlement.land)
		moods[luck["mood"]] = int(moods.get(luck["mood"], 0)) + 1
		tough += int(luck["harder"])
		var inner := 0
		for nest in sim.nests.nests:
			if nest.has("pass"):
				continue
			inner += int(Valley.is_old(nest["section"]))
			grades[sim.nests.grade_of(nest)] = int(grades.get(sim.nests.grade_of(nest), 0)) + 1
		near[luck["mood"]] = near.get(luck["mood"], []) + [inner]
		if not Nests.valid_data(sim.nests.snapshot(), sim.nests.data, int(cfg["combat"]["walker_hp"]), cfg["content"]["combat"]["enemies"]) or Neighbors.record_defs(sim.neighbors.snapshot(), cfg["content"]["neighbors"], cfg["content"]["trade"]).is_empty():
			wrong.append(land)
		var close: int = sim.neighbors.eager.keys().filter(func(id): return ["timberhold", "ashforge", "greenrow"].has(id)).size()
		lovers[close] = int(lovers.get(close, 0)) + 1
		for id in sim.neighbors.eager:
			var love: Dictionary = sim.neighbors.eager[id]
			if not sim.neighbors.def(id)["wants"].has(love["good"]) or sim.neighbors.def(id)["sells"].has(love["good"]) or sim.neighbors.sell_price(id, love["good"]) < 1 or not sim.neighbors.places[id]["stock"].has(love["good"]):
				wrong.append(id)
		var at_home: int = sim.settlement.land.places.filter(func(p): return Valley.is_home(Valley.section_at(sim.settlement.cell_center(p["cell"])) if sim.settlement.has_method("cell_center") else Vector2i(int(floor(float(p["cell"].x) / 8.0)), int(floor(float(p["cell"].y) / 8.0))))).size()
		places[at_home] = int(places.get(at_home, 0)) + 1
	print("  moods %s, tough %d, inner nests %s, grades %s, near villages that love something %s, places at home %s" % [str(moods), tough, str(near), str(grades), str(lovers), str(places)])
	check(moods.size() == 4 and tough > 0 and tough < RUNS / 2, "none, few, usual and many nests turn up, and now and then tough ones")
	check(grades.size() == 4, "nests of all four colours turn up")
	check(near["none"].max() < near["many"].min(), "a run without nests has fewer near home than one full of them")
	check(int(lovers.get(0, 0)) >= RUNS / 4 and int(lovers.get(0, 0)) <= RUNS * 3 / 4 and lovers.size() >= 2, "not every run has a village near home that loves something")
	check(places.size() >= 3, "and not every home has as many special places")
	check(wrong.is_empty(), "all can be saved (%s)" % str(wrong))
	check(Nests.luck_of(cfg["content"]["nests"], 5, make(0).settlement.land)["mood"] == "usual" and make(0).neighbors.eager.is_empty() and make(0).hides.all().is_empty(), "the test land is as it always was")
	var same := make(7)
	var again := make(7)
	check(str(same.nests.snapshot()) == str(again.nests.snapshot()) and same.neighbors.eager == again.neighbors.eager and str(same.settlement.land.regions) == str(again.settlement.land.regions) and same.hides.all() == again.hides.all(), "the same seed gives the same luck")

## A thick hide: one weapon, or that weapon of a level, does all its harm; nothing does none.
func _hides() -> void:
	var rule: Dictionary = cfg["content"]["combat"]["hides"]
	var counts := {}
	var bad := []
	var land := 0
	var also := {}
	for number in range(1, 400):
		var hides := Hides.draw(rule, number)
		counts[hides.size()] = int(counts.get(hides.size(), 0)) + 1
		var arms := {}
		for h in hides:
			arms[h["weapon"]] = true
			also[h["also"]] = true
			if h["also"] == h["weapon"] or chain_of_weapon(cfg["content"], h["weapon"]) == chain_of_weapon(cfg["content"], h["also"]):
				bad.append(number)
		if arms.size() != hides.size():
			bad.append(number)
		if land == 0 and hides.size() == 3 and hides[2]["weapon"] == "sniper":
			land = number
	check(counts.size() == 4 and bad.is_empty() and land > 0, "runs with none to three hides, each with a weapon of its own (%s)" % str(counts))
	check(also.size() == 4, "and a second thing from another chain gets through: fire, blasts, Spear or Hammer")
	var sim := make(land)
	var h: Dictionary = sim.hides.all()[2]
	h["also"] = "fire"
	var id: int = sim.gear.next_id if "next_id" in sim.gear else 1
	sim.gear.items[id] = {"kind": "sniper", "wear": 0}
	var arm: Dictionary = sim.gear.weapon_of(id)
	arm["kind"] = "sniper" # with or without ammo
	arm["item"] = id
	check(sim.hides.through(h["kind"], arm) == 1.0 and sim.hides.words(h["kind"]) == "", "before its danger level there is none")
	sim.raids.danger = float(h["from"]) - 1.0
	check(is_equal_approx(sim.hides.through(h["kind"], arm), float(rule["below"])), "a plain one of the right weapon does less")
	sim.gear.items[id]["mark"] = 2
	check(sim.hides.through(h["kind"], arm) == 1.0, "the one of level 2 all of it")
	check(is_equal_approx(sim.hides.through(h["kind"], {"kind": "machete", "item": 0}), float(rule["wrong"])) and is_equal_approx(sim.hides.through(h["kind"], {}), float(rule["others"])), "the wrong one a third, a tower not quite half")
	check(sim.hides.words(h["kind"]) == "Thick hide: Long rifle II and fire do all their harm, other weapons 35%, other towers 45%", "and it says so (%s)" % sim.hides.words(h["kind"]))
	check(sim.hides.through(h["kind"], {}, "fire") == 1.0 and sim.hides.through(h["kind"], {}, "blasts") < 1.0, "fire gets through this one, blasts do not")
	h["also"] = "hammer"
	check(is_equal_approx(sim.hides.through(h["kind"], {"kind": "hammer", "item": 0}), float(rule["below"])), "a Hammer has to be of the same level")
	sim.hides.step()
	check(sim.drain_events().filter(func(e): return e["type"] == "hide_grown").is_empty(), "after a load old hides are no news")
	sim.raids.danger = 0.0
	sim.hides.forget()
	sim.step()
	check(sim.hides.looked(), "it looks at once, so nothing that grows right after a load is missed")
	sim.raids.danger = float(sim.hides.all()[0]["from"]) - 1.0
	sim.hides.step()
	check(sim.drain_events().filter(func(e): return e["type"] == "hide_grown").size() == 1, "a new one is told once")
	var foe = sim.nests.nests[0]["enemies"][0]
	foe.kind = str(h["kind"])
	sim.gear.items[id] = {"kind": "sniper", "wear": 0, "mark": 2} # made up, so the step above threw it away
	foe.max_hp = 1000
	foe.hp = 1000
	sim.raids.danger = float(h["from"]) - 1.0
	sim.combat.hit_enemy(foe, 100, foe.position - foe.facing * 2.0, 1.0, true, {}, {"kind": "machete", "item": 0})
	var wrong: int = 1000 - foe.hp
	foe.hp = 1000
	sim.combat.hit_enemy(foe, 100, foe.position - foe.facing * 2.0, 1.0, true, {}, arm)
	check(wrong >= 1 and wrong < (1000 - foe.hp) / 2, "in a real fight too (%d with a machete, %d with a Long rifle II)" % [wrong, 1000 - foe.hp])

func _saved() -> void:
	var land := 0
	for i in range(1, 400): # one where a village near home loves something it does not take otherwise
		var luck: Dictionary = make(i).neighbors.eager if i < 60 else {}
		if luck.keys().any(func(id): return not Neighbors.base_def(cfg["content"]["neighbors"], cfg["content"]["trade"], id, {})["wants"].has(luck[id]["good"])):
			land = i
			break
	var sim := make(land)
	var id: String = sim.neighbors.eager.keys()[0]
	var good: String = sim.neighbors.eager[id]["good"]
	check(sim.neighbors._thanks(id, good, 100) == 150, "100 coins of what they love count as 150 points")
	var record: Dictionary = sim.neighbors.snapshot()
	for made_up in [{id: "gold"}, {id: {"good": "gold", "pay": 1.5}}, {id: {"good": good, "pay": 99.0}}, {"nobody": {"good": good, "pay": 1.5}}]:
		record["eager"] = made_up
		check(Neighbors.record_defs(record, cfg["content"]["neighbors"], cfg["content"]["trade"]).is_empty(), "a made up one is refused: %s" % str(made_up))
	var world = MAIN.instantiate()
	world.save_path = SAVE_PATH
	world.autosave_enabled = false
	Save.clear(SAVE_PATH)
	world.start_land = land
	root.add_child(world)
	for i in 5:
		await process_frame
	check(world.sim.seed_value == land and world.sim.neighbors.eager == sim.neighbors.eager, "one number is the whole run")
	var fits := func(): return not Save.decode(Save.capture(world).duplicate(true), world.config).is_empty()
	check(fits.call(), "a whole game can be saved")
	var old: Dictionary = Save.capture(world).duplicate(true)
	for village in old["neighbors"]["eager"]: # it did not take that good yet
		var usual: Dictionary = Neighbors.base_def(world.config["content"]["neighbors"], world.config["content"]["trade"], village, {})
		if not usual["wants"].has(old["neighbors"]["eager"][village]["good"]):
			old["neighbors"]["places"][village]["stock"].erase(old["neighbors"]["eager"][village]["good"])
	old["neighbors"].erase("eager")
	check(not Save.decode(old, world.config).is_empty(), "a whole game from before still loads")
	var loved: Dictionary = world.sim.neighbors.eager.duplicate(true)
	check(world.sim.neighbors.restore(old["neighbors"]) and world.sim.neighbors.eager == loved and world.sim.neighbors.places[id]["stock"].has(good), "and draws the same luck, with room for that good")
	var could := {}
	for i in range(1, 60):
		var luck := Nests.luck_of(world.sim.nests.data, i, world.sim.settlement.land)
		var key := "%s%s" % [luck["mood"], " tough" if int(luck["harder"]) > 0 else ""]
		if not could.has(key):
			world.sim.nests.place(i)
			could[key] = fits.call()
	check(could.size() >= 7 and could.values().all(func(ok): return ok), "a whole game of every kind can be saved (%s)" % str(could))
	world.combat.build_nest_views()
	var bound: Array = world.combat.nest_figures()
	check(not bound.is_empty(), "the nests have figures")
	if not bound.is_empty():
		bound[0].grow_hide("nobody")
		var before: bool = bound[0].thick
		var kind: String = bound[0].unit.kind
		world.sim.emit_event({"type": "hide_grown", "kind": kind, "name": "Brute", "text": "Brutes grow a thick hide"})
		world._apply_sim_events()
		check(not before and not bound[0].thick, "in a nest the right weapon counts, not a hide: nobody there grows rock")
	var nest: Dictionary = world.sim.nests.nests[0]
	var card: Dictionary = NestCard.model(world, 0)
	check(str(card["badge"]).begins_with(str(world.sim.nests.grade(nest)["name"])) and card["facts"][0]["tint"] == world.sim.nests.color_of(nest), "the card says how strong it is, in its colour (%s)" % str(card["badge"]))
	check(StallView.loves(sim, id).begins_with("Loves "), "the village says what it loves (%s)" % StallView.loves(sim, id))
	var over = RunCard.of_run(world.sim)
	root.add_child(over)
	check(over.find_child("This", true, false).text == "Seed %d" % land, "the end of a run shows its seed")
	over.wanted.text = "4711"
	over.confirmed.emit()
	check(RunCard.seed_wanted(self) == 4711 and not has_meta(RunCard.NEXT_SEED), "and the next run can be given one, once")
	over.wanted.text = "abc"
	over.confirmed.emit()
	var lot := RunCard.seed_wanted(self)
	check(lot >= 1 and lot <= RunCard.MOST_SEED, "anything else is a lot")
	over.queue_free()
	world.queue_free()
	await process_frame

## The chain most of a weapon is made of; fire is wood, blasts are no chain a gun is on (powder, or a Cannon tower).
func chain_of_weapon(content: Dictionary, id: String) -> String:
	if id in ["fire", "blasts"]:
		return "wood" if id == "fire" else "blasts"
	for row in ProductionMap.pays(content):
		if row["gear"].has(content["combat"]["weapons"][id]["name"]):
			return row["raw"]
	return id
