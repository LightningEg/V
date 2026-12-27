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
	_grades()
	_runs()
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
	var carried := _carried(0)
	check(carried < 2500, "carrying goods between six Allies all day brings a bounded sum (%d coins)" % carried)

## The most a day brings that only carries goods from the villages that make them to those that use them, all six Allies
## of full size: what one makes in a day, or the other uses, with the price as tired as it is after days of it.
func _carried(land: int) -> int:
	var sim := make(land)
	var nb = sim.neighbors
	for id in nb.order:
		nb.friendship[id] = 2500
		nb.add_growth(id, 2500)
	var total := 0
	var sold := {}
	for id in nb.order:
		for good in nb.def(id)["sells"]:
			var best := 0
			var where := ""
			for other in nb.order:
				if not nb.def(other)["wants"].has(good) or sold.has(other + good):
					continue
				var units := mini(int(nb.def(id)["sells"][good]["per_day"]), int(nb.def(other)["wants"][good]["per_day"]))
				nb.got[other] = {good: [units * 2.9, int(sim.clock.ticks)]}
				var gain := 0
				for i in units:
					gain += maxi(0, nb.sell_price_at(other, good, i) - nb.buy_price_at(id, good, int(nb.def(id)["sells"][good]["target"]) - i))
				if gain > best:
					best = gain
					where = other
			sold[where + good] = true
			total += best
	return total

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

func _runs() -> void:
	var moods := {}
	var grades := {}
	var near := {}
	var eager := {}
	var wrong := []
	for land in range(1, RUNS + 1):
		var sim := make(land)
		var mood := Nests.mood_of(sim.nests.data, land, sim.settlement.land)
		moods[mood] = int(moods.get(mood, 0)) + 1
		var inner := 0
		for nest in sim.nests.nests:
			if nest.has("pass"):
				continue
			inner += int(Valley.is_old(nest["section"]))
			grades[sim.nests.grade_of(nest)] = int(grades.get(sim.nests.grade_of(nest), 0)) + 1
		near[mood] = near.get(mood, []) + [inner]
		if not Nests.valid_data(sim.nests.snapshot(), sim.nests.data, int(cfg["combat"]["walker_hp"]), cfg["content"]["combat"]["enemies"]):
			wrong.append(land)
		if sim.neighbors.eager.size() == 1:
			var id: String = sim.neighbors.eager.keys()[0]
			eager[sim.neighbors.eager[id]] = int(eager.get(sim.neighbors.eager[id], 0)) + 1
			if not sim.neighbors.def(id)["wants"].has(sim.neighbors.eager[id]) or sim.neighbors.pay(id) <= 0.0:
				wrong.append(id)
	print("  moods %s, inner nests %s, grades %s, loves %s" % [str(moods), str(near), str(grades), str(eager)])
	check(moods.size() == 4, "all four kinds of run turn up")
	check(grades.size() == 4, "nests of all four colours turn up")
	check(near["quiet"].max() < near["many"].min(), "a quiet run has fewer nests near home than one full of them")
	check(eager.size() >= 2 and eager.values().reduce(func(a, b): return a + b, 0) == RUNS, "every run has one village that loves what the land has, and not always the same")
	check(wrong.is_empty(), "all can be saved (%s)" % str(wrong))
	check(Nests.mood_of(cfg["content"]["nests"], 5, make(0).settlement.land) == "usual" and make(0).neighbors.eager.is_empty(), "the test land is as it always was")
	var same := make(7)
	check(str(same.nests.snapshot()) == str(make(7).nests.snapshot()) and same.neighbors.eager == make(7).neighbors.eager, "the same land gives the same run")

func _saved() -> void:
	var land := 0
	for i in range(1, RUNS):
		if Nests.mood_of(cfg["content"]["nests"], i, make(i).settlement.land) == "tough":
			land = i
			break
	var sim := make(land)
	var id: String = sim.neighbors.eager.keys()[0]
	var good: String = sim.neighbors.eager[id]
	var friend: int = sim.neighbors.friend_points(id)
	var points: int = sim.neighbors._thanks(id, good, 100)
	check(points == 150 and friend == 0, "100 coins of what they love count as 150 points")
	var record: Dictionary = sim.neighbors.snapshot()
	check(not Neighbors.record_defs(record, cfg["content"]["neighbors"], cfg["content"]["trade"]).is_empty(), "the eager village can be read back")
	record["eager"] = {id: "gold"}
	check(Neighbors.record_defs(record, cfg["content"]["neighbors"], cfg["content"]["trade"]).is_empty(), "a made up good is refused")
	record.erase("eager")
	check(Neighbors.record_defs(record, cfg["content"]["neighbors"], cfg["content"]["trade"]).has(id) or good == "", "a game from before can still be read")
	var world = MAIN.instantiate()
	world.save_path = SAVE_PATH
	world.autosave_enabled = false
	Save.clear(SAVE_PATH)
	world.start_land = land
	root.add_child(world)
	for i in 5:
		await process_frame
	var fits := func(): return not Save.decode(Save.capture(world).duplicate(true), world.config).is_empty()
	check(world.sim.neighbors.eager.size() == 1 and world.sim.neighbors.found(world.sim.neighbors.eager.keys()[0]) and fits.call(), "the village that loves it is on the Map from the start, and the game can be saved")
	var old: Dictionary = Save.capture(world).duplicate(true)
	for village in old["neighbors"]["eager"]: # it did not take that good yet
		var usual: Dictionary = Neighbors.base_def(world.config["content"]["neighbors"], world.config["content"]["trade"], village, {})
		if not usual["wants"].has(old["neighbors"]["eager"][village]):
			old["neighbors"]["places"][village]["stock"].erase(old["neighbors"]["eager"][village])
	old["neighbors"].erase("eager")
	check(not Save.decode(old, world.config).is_empty(), "a whole game from before still loads")
	var loved: Dictionary = world.sim.neighbors.eager.duplicate()
	check(world.sim.neighbors.restore(old["neighbors"]) and world.sim.neighbors.eager == loved and world.sim.neighbors.places[loved.keys()[0]]["stock"].has(loved.values()[0]), "and gets the same village, with room for that good")
	var could := {}
	for i in range(1, 60):
		var mood := Nests.mood_of(world.sim.nests.data, i, world.sim.settlement.land)
		if not could.has(mood):
			world.sim.nests.place(i)
			could[mood] = fits.call()
	check(could.size() == 4 and could.values().all(func(ok): return ok), "a whole game of every kind can be saved (%s)" % str(could))
	var nest: Dictionary = world.sim.nests.nests[0]
	var card: Dictionary = NestCard.model(world, 0)
	check(str(card["badge"]).begins_with(str(world.sim.nests.grade(nest)["name"])) and card["facts"][0]["tint"] == world.sim.nests.color_of(nest), "the card says how strong it is, in its colour (%s)" % str(card["badge"]))
	check(StallView.loves(sim, id).contains("more, friends sooner"), "the village says what it loves (%s)" % StallView.loves(sim, id))
	world.queue_free()
	await process_frame
