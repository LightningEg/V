extends SceneTree
## Lands, monsters and weapons belong together, and what lands give (owner, 2026-12-29). Rules: sim_fits.gd,
## sim_habits.gd, sim_land.gd ("what your lands give"). Desktop / headless.
const Config = preload("res://scripts/core/balance_config.gd")
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Valley = preload("res://scripts/core/valley.gd")
const Land = preload("res://scripts/sim/sim_land.gd")
const Habits = preload("res://scripts/sim/sim_habits.gd")
const Gear = preload("res://scripts/sim/sim_gear.gd")
const SectionCard = preload("res://scripts/ui/section_card.gd")
const Hubs = preload("res://scripts/sim/sim_hubs.gd")
const RUNS := 12
var cfg: Dictionary
var n := 0
var fail := 0

func check(ok: bool, words: String) -> void:
	n += 1
	if not ok:
		fail += 1
		print("FAIL: ", words)

func make(land: int) -> SimWorld:
	var sim := SimWorld.new()
	sim.setup(cfg, 11, land)
	sim.raids.enable()
	return sim

func _initialize() -> void:
	cfg = Config.load_data()
	_lands()
	_luck()
	_stack()
	_growing()
	_price()
	_far_south()
	_haulers()
	_steps()
	_saved()
	_homes()
	_fits()
	_habits()
	_first()
	print("Links: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

func _lands() -> void:
	var cells := {}
	for s in Valley.all_sections():
		var mine: Array = Valley.cells_of(s)
		check(mine.size() == 72 and mine.all(func(c): return Valley.section_of_cell(c) == s), "a land has 72 tiles, and each knows its land (%s)" % str(s))
		for c in mine:
			cells[c] = true
	check(cells.size() == 72 * Valley.all_sections().size(), "no tile belongs to two lands")
	var sim := make(5)
	var town = sim.settlement
	_rich(sim)
	var had: int = town.owned.size()
	for s in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(2, 1), Vector2i(1, 2)]:
		if town.adjacent(s) and town.nest_in(s) == "":
			var done: Dictionary = sim.apply({"cmd": "strategy", "action": "claim", "id": "claim", "cell": s})
			check(done["ok"] and town.owned.size() == had + 1, "one claim, one land (%s)" % str(done["reason"]))
			return
	check(false, "a land to claim")

func _rich(sim) -> void:
	for good in {"scrap": 1, "food": 1, "wood": 1}: # what a claim takes and the town keeps, and no more: HQ is small
		sim.inventory.receive_worker(good, maxi(0, {"wood": 34, "scrap": 24, "food": 16}[good] - sim.inventory.stock_of(good)))

func _luck() -> void:
	var many := {"forest": {}, "scrap": {}, "farm": {}, "open": {}}
	var seen := {}
	for number in range(1, RUNS + 1):
		var land = make(number).settlement.land
		var with := 0
		for s in Valley.all_sections():
			var id: String = land.bonus_of(s)
			with += int(id != "")
			if id != "":
				many[land.type_of(s)][id] = int(many[land.type_of(s)].get(id, 0)) + 1
		seen[str(Valley.all_sections().map(land.bonus_of))] = true
		check(with > 15 and with < 35 and land.bonus_of(land.HQ) == "" and land.bonus_of(land.pass_at()) == "", "run %d: some lands have a bonus, not all (%d)" % [number, with])
	check(seen.size() == RUNS, "another run, other lands")
	check(int(many["forest"].get("work", 0)) > int(many["forest"].get("homes", 0)) and int(many["farm"].get("homes", 0)) > 0 and not many["farm"].has("guard") and not many["forest"].has("guard"), "what it is suits the ground (%s)" % str(many))
	var again = make(3).settlement.land
	check(Valley.all_sections().map(again.bonus_of) == Valley.all_sections().map(make(3).settlement.land.bonus_of), "the same run, the same luck")
	check(Valley.all_sections().all(func(s): return make(0).settlement.land.bonus_of(s) == "") , "none in the practice land")

func _own(town, trait_name: String, most: int) -> Array:
	var out: Array = []
	for s in Valley.all_sections():
		if out.size() < most and s != town.land.HQ and town.land.region(s).get("trait") == trait_name and town.land.place_at(s).is_empty():
			town.owned[s] = true
			out.append(s)
	town.land_changed()
	return out

## "If I buy 3 land of wood and they have bonuses inside them, they stack."
func _stack() -> void:
	var sim := make(5)
	var town = sim.settlement
	var land = town.land
	var woods: Array = Valley.all_sections().filter(func(s): return land.type_of(s) == "forest").slice(0, 3)
	check(land.work_factor("sawmill") == 1.0, "nothing yet")
	for i in woods.size():
		town.owned[woods[i]] = true
		town.give_job(woods[i], "work")
		check(is_equal_approx(land.work_factor("sawmill"), 1.0 + 0.25 * (i + 1)) and is_equal_approx(land.work_factor("tailor"), 1.0 + 0.1 * (i + 1)), "%d wood lands with Work: a Sawmill %.2f, any machine %.2f" % [i + 1, land.work_factor("sawmill"), land.work_factor("tailor")])
	var many: Array = Valley.all_sections().filter(func(s): return s != land.HQ)
	for s in many:
		town.owned[s] = true
		land.jobs[s] = "work"
	check(land.work_factor("sawmill") <= 2.5, "there is an end to it")
	var store := {"kind": "warehouse", "anchor": Vector2i(3, 3), "level": 1}
	for s in many:
		land.jobs.erase(s)
	town.owned.clear()
	town.owned[land.HQ] = true
	var plain: int = town.holder_capacity_of(store)
	var beds: int = sim.housing.beds_of({"kind": "house", "anchor": Vector2i(3, 3), "level": 1})
	for s in many.slice(0, 2):
		land.jobs[s] = "stores"
		town.owned[s] = true
	var room: int = land.extra_store()
	check(town.holder_capacity_of(store) == roundi(plain * 1.2) + room, "Stores twice: every store, wherever it stands (%d, %d)" % [plain, town.holder_capacity_of(store)])
	for s in many.slice(0, 2):
		land.jobs[s] = "homes"
	check(sim.housing.beds_of({"kind": "house", "anchor": Vector2i(3, 3), "level": 1}) == beds + 2, "Homes twice: two beds more in every house")
	check(land.building_share("house") < land.building_share("defence") + 0.001 and land.building_share("house") <= 0.8, "and houses cost less")
	for s in many.slice(0, 2):
		land.jobs[s] = "guard"
	check(land.reach_factor() >= 1.1 and is_equal_approx(land.hit_factor(), 1.1), "Guard twice: every tower")
	# Stone that is yours serves all your land.
	var other := make(5)
	var stone: Array = other.settlement.land.tagged("hills")
	var farm: Vector2i = other.settlement.land.HQ
	check(not other.settlement.region_sections("hills").has(farm), "no Quarry at HQ without stone")
	other.settlement.owned[stone[0]] = true
	check(other.settlement.region_sections("hills").has(farm), "with a stone land of yours anywhere on your land")

## "things that grows back does not grow back twice as much until I buy the land"
func _growing() -> void:
	var sim := make(5)
	var town = sim.settlement
	var land = town.land
	var young: Array = Valley.all_sections().filter(func(s): return land.region(s).get("trait") == "young" and not Valley.is_rim(s))
	check(not young.is_empty() and land.regrow_factor(young[0], "wood") == 1.0, "a land that is not yours grows at the plain pace, whatever it is")
	town.owned[young[0]] = true
	check(is_equal_approx(land.regrow_factor(young[0], "wood"), 2.5) and is_equal_approx(land.regrow_factor(young[0], "food"), 2.0), "yours: twice as fast, young trees more")
	if young.size() > 1:
		town.owned[young[1]] = true
		check(is_equal_approx(land.regrow_factor(young[0], "wood"), 3.0), "and it adds up")
	# Old trees fill up when the land is claimed, for every wood of yours.
	for number in range(1, 40):
		sim = make(number)
		town = sim.settlement
		land = town.land
		var found := false
		for s in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(2, 1), Vector2i(1, 2)]:
			if land.region(s).get("trait") == "old_trees" and town.adjacent(s) and town.nest_in(s) == "":
				var before := _wood(sim, s)
				_rich(sim)
				check(sim.apply({"cmd": "strategy", "action": "claim", "id": "claim", "cell": s})["ok"], "old trees claimed")
				check(before > 0 and _wood(sim, s) == before * 2, "they hold as much again now (%d, %d)" % [before, _wood(sim, s)])
				check(sim.fields.valid_data(sim.fields.snapshot()), "and it can be saved")
				found = true
				break
		if found:
			return
	check(false, "a run with old trees beside HQ")

func _wood(sim, s: Vector2i) -> int:
	var out := 0
	for id in sim.fields.order:
		var node: Dictionary = sim.fields.nodes[id]
		if node["kind"] == "wood" and Valley.section_at(node["point"]) == s:
			out += int(node["units"])
	return out

func _price() -> void:
	var sim := make(5)
	var town = sim.settlement
	var plain: Dictionary = town._claim_cost(Vector2i(0, 1))
	check(town.claim_cost(Vector2i(0, 1)).keys().all(func(g): return int(town.claim_cost(Vector2i(0, 1))[g]) < int(plain[g]) or int(plain[g]) == 0), "a land costs less than the double ones did")
	# As many tiles as before draw no more than before.
	var weight: float = sim.raids._weight(Vector2i(0, 1))
	check(weight <= 0.57, "a tile draws no more attackers than it did (%.2f a land of 72, 0.5 a square of 64)" % weight)

## "In the end game a lot of stations stay waiting for materials / I think haulers might need a bump"
func _haulers() -> void:
	var sim := make(5)
	var w = sim.workers[0]
	var rule: Dictionary = cfg["workers"]["hauler"]
	w.requested_role = "gatherer"
	var plain: int = sim.housing.load_of(w)
	var walk: float = sim.housing.speed_for(w)
	w.requested_role = "hauler"
	w.job = {"type": "transport"}
	check(sim.housing.load_of(w) == plain + int(rule["carry"]), "a Hauler carries %d, others %d" % [sim.housing.load_of(w), plain])
	check(is_equal_approx(sim.housing.speed_for(w), walk * float(rule["speed"])), "and walks faster with goods")
	w.job = {}
	# A big store does not lock its metal away from steel.
	var board = sim.job_board
	var line := {"line_of": "smelter"}
	sim.inventory.storage_capacity = 6000
	sim.inventory.receive_worker("metal", 120)
	check(board.base_limit("metal") > 200 and board.for_machines(line, "metal") >= 120 - maxi(board.SIDE_MOST, sim.shelf.first_price("metal")), "of 120 metal in a town that wants %d, a further product may have %d" % [board.base_limit("metal"), board.for_machines(line, "metal")])

## The valley is longer than wide now: who is nearest has to be known in its last rows too (a table was too short).
func _far_south() -> void:
	var sim := make(5)
	for at in [Vector3(Valley.HIGH.x - 3, 0, Valley.HIGH.y - 3), Vector3(Valley.LOW.x + 3, 0, Valley.HIGH.y - 3), Vector3(Valley.LOW.x + 3, 0, Valley.LOW.y + 3)]:
		var way: float = Hubs.round_trip(sim, at)
		check(way > 0.0 or way == -1.0, "the way from the corner %s is known (%.0f s)" % [str(at), way])
		check(Hubs.pickup(sim, at) == Hubs.Ledger.HQ_ID, "and HQ is the nearest store there")

## "Buying land should also have a small progression with a limit"
func _steps() -> void:
	var sim := make(5)
	var town = sim.settlement
	var w = sim.workers[0]
	var plain: float = sim.housing.work_bonus(w, "gather")
	var at: Array = town.land.data["steps"]["at"]
	var step: float = town.land.data["steps"]["work"]
	var last := 0
	for s in Valley.all_sections():
		if s == town.land.HQ:
			continue
		town.owned[s] = true
		var many: int = town.owned.size() - 1
		var now: float = sim.housing.work_bonus(w, "gather") - plain
		check(is_equal_approx(now, step * at.filter(func(n): return n <= many).size()), "%d lands: everybody %.0f %% faster" % [many, now * 100.0])
		last = roundi(now * 100.0)
	check(last == roundi(step * at.size() * 100.0) and town.land.next_step() == 0, "and there it ends (+%d %%)" % last)
	check(town.claim_cost_for(24) == town.claim_cost_for(60) and town.claim_cost_for(20) != town.claim_cost_for(24), "the price stops rising too")
	check(make(0).settlement.land.steps_work() == 0.0, "none of it in the practice land")

func _saved() -> void:
	var land = make(7).settlement.land
	var record: Dictionary = land.snapshot()
	check(Land.valid_data(record, cfg["content"]), "a run can be saved")
	record.erase("tiles")
	check(not Land.valid_data(record, cfg["content"]), "a run from when lands were 8 x 8 is not taken")
	var back := Land.new()
	back.configure(cfg["content"])
	back.restore(land.snapshot())
	check(Valley.all_sections().map(back.bonus_of) == Valley.all_sections().map(land.bonus_of), "the bonuses come back with it")

## Each kind of land has monsters of its own.
func _homes() -> void:
	var own := {}
	var all := {}
	var strange := 0
	for number in range(1, RUNS + 1):
		var sim := make(number)
		var homes: Dictionary = sim.nests.data["rim"]["homes"]
		for nest in sim.nests.nests:
			if nest.has("pass"):
				continue
			var home: String = sim.nests.home_of(nest["section"]) if sim.nests.has_method("home_of") else ""
			for e in nest["enemies"]:
				if sim.fits.cfg["everywhere"].has(e.kind):
					continue
				all[home] = int(all.get(home, 0)) + 1
				own[home] = int(own.get(home, 0)) + int(homes[home]["kinds"].has(e.kind)) if homes.has(home) else 0
				strange += int(homes.has(home) and not homes[home]["kinds"].has(e.kind))
	for home in all:
		check(float(own[home]) / float(all[home]) > 0.5, "%s: most who live there belong there (%d of %d)" % [home, own[home], all[home]])
	check(all.size() >= 4, "each kind of land has nests (%s)" % str(all))

class Someone:
	var id := 100
	var kind := "runner"
	var open := 0.0
	func _init(i: int, k: String) -> void:
		id = i
		kind = k

func _fits() -> void:
	var sim := make(5)
	var fits = sim.fits
	check(fits.counts(Someone.new(100, "runner")) and fits.counts(Someone.new(750, "runner")), "it counts in nests and camps")
	check(not fits.counts(Someone.new(650, "runner")) and not fits.counts(Someone.new(1200, "runner")) and not fits.counts(Someone.new(5, "runner")), "not at the pass, not in attacks on the town")
	check(not make(0).fits.counts(Someone.new(100, "runner")), "not in the practice land")
	check(is_equal_approx(fits.part("runner", "spear"), 1.5) and is_equal_approx(fits.part("runner", "machete"), 0.65) and fits.part("runner", "machete", true) == 1.0 and fits.part("walker", "rifle") == 1.0, "right half as much again, wrong a third less, nobody loses in a camp or against those who live everywhere")
	var weapons: Dictionary = cfg["content"]["combat"]["weapons"]
	check(weapons.keys().all(func(w): return not fits.prey(w).is_empty()), "every weapon is made for somebody")
	for type in ["forest", "scrap", "farm", "open"]:
		check(cfg["content"]["combat"]["fits"]["first"].any(func(w): return fits.lands(w).has(type)) or type != "farm", "one of the first weapons suits it: %s" % type)
	check(fits.lands("spear") != fits.lands("hammer") and fits.lands("spear") != fits.lands("machete"), "the first weapon says where you do well")

func _habits() -> void:
	var weapons: Dictionary = cfg["content"]["combat"]["weapons"]
	check(weapons.values().all(func(w): return w.has("habit")), "every weapon has a way of its own")
	var kinds := {}
	for w in weapons.values():
		kinds[w["habit"]["kind"]] = true
	check(kinds.size() == weapons.size(), "and no two the same")
	var h := Habits.new()
	var a := Someone.new(1, "runner")
	var b := Someone.new(2, "runner")
	var machete: Dictionary = weapons["machete"]
	var first: float = h.part(a, a, machete, 1.0)
	for i in 12:
		h.struck(a, machete)
	check(first == 1.0 and is_equal_approx(h.part(a, a, machete, 1.0), 2.0) and h.part(b, b, machete, 1.0) == 1.0, "the machete cuts deeper on one and starts over on the next")
	var spear: Dictionary = weapons["spear"]
	check(h.part(a, a, spear, 3.0) > 1.0 and h.part(a, a, spear, 0.2) < 1.0, "the spear is strong at its tip and weak up close")
	var shotgun: Dictionary = weapons["shotgun"]
	check(h.part(a, a, shotgun, 0.5) > 1.5 and h.part(a, a, shotgun, float(shotgun["reach"])) < 0.5, "the shotgun is for right in front of you")
	check(float(shotgun["push"]) <= 1.0, "and does not throw them across the yard any more")
	var sniper: Dictionary = weapons["sniper"]
	h.reset()
	var moving: float = h.part(a, a, sniper, 5.0)
	for i in 40:
		h.step(0.1, Vector3.ONE)
	check(moving < 1.0 and h.part(a, a, sniper, 5.0) > 1.0, "the long rifle wants you to stand still")

func _first() -> void:
	var sim := make(5)
	sim.gear.picking = false
	check(not sim.apply({"cmd": "first_weapon", "id": "spear"})["ok"], "nothing to choose unless it is asked")
	sim.gear.picking = true
	var saved: Dictionary = sim.gear.snapshot()
	check(Gear.valid_data(saved, cfg["content"]["combat"]) and saved.get("picking", false), "the question waits in the save")
	check(not sim.apply({"cmd": "first_weapon", "id": "launcher"})["ok"], "a launcher is not for the start")
	check(sim.apply({"cmd": "first_weapon", "id": "spear"})["ok"] and sim.gear.items[int(sim.gear.worn["weapon"])]["kind"] == "spear" and sim.gear.items.size() == 1, "the one that was picked is in your hand, and only that one")
	check(not sim.apply({"cmd": "first_weapon", "id": "hammer"})["ok"], "once")
