extends RefCounted
const Roles = preload("res://scripts/core/roles.gd")
## Phase B (owner approved 2026-12-08): three permanent neighbor settlements in the valley and
## the valley coin. Each settlement is placed once from the seed in a section of its region type
## and never moves or leaves. It sells its specialty goods and wants others; prices move with its
## stock (scarce = dear). You trade by walking the hero to its trading post: you sell goods from
## the backpack for coins and buy goods into the backpack (and blueprints) with coins. Coins are
## never made from nothing: they only come from selling goods. Stocks change on the day tick only
## (no offline change). Data: data/neighbors.json.
##
## V2 Frontier & Trade (owner 2026-12-10, data/trade.json):
## * Every village has a type (lumber, forge, farm, quarry, fort) that names a ladder of wants.
## * Villages grow (levels 1-4) from the coins you are paid for goods they want. Each level adds the
##   next ladder want and makes the village 50% bigger (stock targets and daily amounts). Never shrinks.
## * Friendship stays as M4-07 (points = coins traded, 150 / 500). Friendly villages also sell their
##   type's blueprints through the Trading post and send visiting traders (sim_trade_post).
## * Frontier villages (sim_frontier) join the list when an expedition sees them and open when one
##   reaches them. Their "post" is the valley gate toward them: Traders walk there and go away.
const Valley = preload("res://scripts/core/valley.gd")
const Rules = preload("res://scripts/core/slice_rules.gd")
const Frontier = preload("res://scripts/sim/sim_frontier.gd")
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var data: Dictionary = {}
var trade: Dictionary = {}
var goods_value: Dictionary = {}
## V2: id -> {growth: int, level: int}. Missing = level 1, no growth.
var growth: Dictionary = {}
## V2: frontier villages, id -> {section: Vector2i, type: String, name: String}
var frontier: Dictionary = {}
var _defs: Dictionary = {}
## id -> {section: Vector2i, stock: {good: int}}
var places: Dictionary = {}
var order: Array = []
var coins := 0
var trades := 0
var _opened: Dictionary = {}
## Blueprints already bought, by settlement: "id:building" -> true.
var bought: Dictionary = {}

func configure(world) -> void:
	_world_ref = weakref(world)
	data = world.config["content"]["neighbors"]
	trade = world.config["content"].get("trade", {})
	goods_value = {}
	for g in world.config["content"]["goods"]["goods"]:
		goods_value[str(g["id"])] = int(g.get("value", 1))

## The village as it is now: its base row (valley data or frontier type) at its growth level.
func def(id: String) -> Dictionary:
	if is_holding(id):
		return sim.frontier.holding_def(id)
	if _defs.has(id):
		return _defs[id]
	var d := effective_def(with_swap(with_eager(base_def(data, trade, id, frontier.get(id, {})), eager.get(id, {}), trade), swaps.get(id, {}), trade), trade, level_of(id))
	if not d.is_empty():
		_defs[id] = d
	return d

## WHO LOVES WHAT (owner, 2026-12-27: "randomise the neighbour because not all runs should have that. Let the magic of
## randomness hit, like the concept of a god seed"): every village has a small chance of its own that it cannot get
## enough of one good, drawn from all but what it makes. It takes much of it, pays more and is a friend sooner. Half of
## the runs have nobody like that near home, and nothing makes it fit the land: when it does, that is luck.
## Village -> {good, pay}. Nobody in land 0. Figures: data/trade.json "eager". Optional in saves.
var eager: Dictionary = {}

static func choose_eager(trade_data: Dictionary, land, villages: Dictionary) -> Dictionary:
	var out := {}
	if land == null or land.number == 0 or land.city != "" or not trade_data.has("eager"):
		return out
	var rule: Dictionary = trade_data["eager"]
	for id in villages: # id -> its row, for what it makes
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([land.number, "loves", id])
		if rng.randf() >= float(rule["chance"]):
			continue
		var goods: Array = rule["goods"].keys().filter(func(good): return not villages[id]["sells"].has(good))
		var good := str(goods[rng.randi() % goods.size()])
		# The far towns pay well as it is; for what is worth little it has to be more to matter.
		var span: Array = rule["pay_far" if villages[id].get("depth", 0) > 0 else ("pay_cheap" if rule["goods"][good].get("cheap", false) else "pay")]
		# Mostly a little more, seldom a lot.
		out[id] = {"good": good, "pay": snappedf(lerpf(float(span[0]), float(span[1]), pow(rng.randf(), float(rule["rare"]))), 0.1)}
	return out

static func with_eager(base: Dictionary, love: Dictionary, trade_data: Dictionary) -> Dictionary:
	if base.is_empty() or love.is_empty():
		return base
	var rule: Dictionary = trade_data["eager"]["goods"][love["good"]]
	var usual: Dictionary = base["wants"].get(love["good"], {})
	base["wants"][love["good"]] = {"target": maxi(int(rule["target"]), int(usual.get("target", 0))), "per_day": maxi(int(rule["per_day"]), int(usual.get("per_day", 0)))}
	return base

## SWAPS (owner, 2026-12-27: "so I can get planks sell it to get metal"): some villages take much of one good and give
## much of another for it, cheaper than anybody else. One trader brings the one and comes home with the other. Drawn by
## lot like the loves above; at least one village of a valley has such a deal. Village -> {takes, gives}. Nobody in land
## 0. Figures: data/trade.json "swaps". Optional in saves.
var swaps: Dictionary = {}

## Is the home land rich in what this good is made of (1), poor in it (-1), or neither (0)? A deal comes more often for
## what a run lacks, against what it has plenty of: that is what ties the land to trade. Still a draw, not a promise.
const MADE_ON := {"wood": "forest", "planks": "forest", "fuel": "forest", "scrap": "scrap", "metal": "scrap", "tools": "scrap", "food": "farm", "bread": "farm", "cloth": "farm"}
static func home_has(land, good: String) -> int:
	if not MADE_ON.has(good):
		return 0
	var many := Valley.all_sections().filter(func(s): return s != land.HQ and Valley.is_home(s) and land.type_of(s) == MADE_ON[good]).size()
	var plenty := 2 if MADE_ON[good] == "farm" else 3
	return 1 if many >= plenty else (-1 if many <= 1 and MADE_ON[good] != "farm" else 0)

static func _draw_swap(trade_data: Dictionary, land, id: String, row: Dictionary, love: Dictionary, metal: bool = false) -> Dictionary:
	var rule: Dictionary = trade_data["swaps"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([land.number, "swap", id])
	rng.randf()
	var gives: Array = []
	for good in rule["gives"]:
		if not row["wants"].has(good) and good != love.get("good", "") and (not metal or good == "metal"):
			for i in int(rule["gives"][good]["often"]) * (int(rule["lacks"]) if home_has(land, good) < 0 else 1):
				gives.append(good)
	var takes: Array = rule["takes"].keys().filter(func(good): return not row["sells"].has(good))
	if gives.is_empty():
		return {}
	var give := str(gives[rng.randi() % gives.size()])
	takes.erase(give)
	for good in takes.duplicate():
		if home_has(land, good) > 0:
			for i in int(rule["rich"]) - 1:
				takes.append(good)
	return {"takes": str(takes[rng.randi() % takes.size()]), "gives": give}

static func choose_swaps(trade_data: Dictionary, land, villages: Dictionary, loves: Dictionary) -> Dictionary:
	var out := {}
	if land == null or land.number == 0 or land.city != "" or not trade_data.has("swaps"):
		return out
	var luck := {}
	for id in villages:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([land.number, "swap", id])
		luck[id] = rng.randf()
	var first: Array = villages.keys()
	first.sort_custom(func(a, b): return luck[a] < luck[b])
	for id in first:
		if luck[id] < float(trade_data["swaps"]["chance"]) or out.is_empty():
			var made := _draw_swap(trade_data, land, id, villages[id], loves.get(id, {}))
			if not made.is_empty():
				out[id] = made
	return out

static func with_swap(base: Dictionary, deal: Dictionary, trade_data: Dictionary) -> Dictionary:
	if base.is_empty() or deal.is_empty():
		return base
	for side in [["wants", "takes"], ["sells", "gives"]]:
		var good: String = deal[side[1]]
		var usual: Dictionary = base[side[0]].get(good, {})
		var rule: Dictionary = trade_data["swaps"][side[1]][good]
		base[side[0]][good] = {"target": maxi(int(rule["target"]), int(usual.get("target", 0))), "per_day": maxi(int(rule["per_day"]), int(usual.get("per_day", 0)))}
	return base

static func _valid_swaps(deals: Variant, trade_data: Dictionary, villages: Dictionary, loves: Dictionary, frontier_rows: Dictionary, neighbor_data: Dictionary) -> bool:
	if not deals is Dictionary:
		return false
	for id in deals:
		var deal: Variant = deals[id]
		if not villages.has(id) or not deal is Dictionary or not trade_data.get("swaps", {}).get("takes", {}).has(deal.get("takes")) or not trade_data["swaps"]["gives"].has(deal.get("gives")) or deal["takes"] == deal["gives"]:
			return false
		var row := base_def(neighbor_data, trade_data, id, frontier_rows.get(id, {}))
		if row.is_empty() or row["sells"].has(deal["takes"]) or row["wants"].has(deal["gives"]) or loves.get(id, {}).get("good", "") == deal["gives"]:
			return false
	return true

func swap_of(id: String) -> Dictionary:
	return swaps.get(id, {})

func _choose_swaps(ids: Array) -> Dictionary:
	return choose_swaps(trade, sim.settlement.land if sim != null else null, _base_rows(ids), eager)

func _base_rows(ids: Array) -> Dictionary:
	var villages := {}
	for id in ids:
		villages[id] = base_def(data, trade, id, frontier.get(id, {})).merged({"depth": 0})
	return villages

## The village that would make a new deal for metal (a gift, sim_steps.gd): one you know before one you do not. "" = none.
func swap_to_come() -> String:
	if not trade.has("swaps"):
		return ""
	var able: Array = order.filter(func(id): return is_valley(id) and not swaps.has(id) and not _defs_of_base(id)["wants"].has("metal") and eager_for(id) != "metal")
	for id in able:
		if found(id):
			return id
	return able[0] if not able.is_empty() else ""

func _defs_of_base(id: String) -> Dictionary:
	return base_def(data, trade, id, frontier.get(id, {}))

func add_swap() -> void:
	var id := swap_to_come()
	if id == "":
		return
	swaps[id] = _draw_swap(trade, sim.settlement.land, id, _defs_of_base(id), eager.get(id, {}), true)
	_defs.erase(id)
	_fill_stock(id)

## A good the village did not have before begins with a full shelf.
func _fill_stock(id: String) -> void:
	var usual := start_stock(def(id))
	for good in usual:
		if not places[id]["stock"].has(good):
			places[id]["stock"][good] = usual[good]

static func _valid_eager(loves: Variant, trade_data: Dictionary, villages: Dictionary) -> bool:
	if not loves is Dictionary:
		return false
	for id in loves:
		var love: Variant = loves[id]
		if not villages.has(id) or not love is Dictionary or not love.get("good") is String or not trade_data.get("eager", {}).get("goods", {}).has(love["good"]) or not love.get("pay") is float or not (love["pay"] >= 1.0 and love["pay"] <= float(trade_data["eager"]["pay_cheap"][1]) + 0.01):
			return false
	return true

## The good this village cannot get enough of ("" = none).
func eager_for(id: String) -> String:
	return str(eager.get(id, {}).get("good", ""))

func eager_pay(id: String, good: String) -> float:
	return float(eager[id]["pay"]) if eager_for(id) == good and good != "" else 1.0

func _choose_eager(ids: Array) -> Dictionary:
	return choose_eager(trade, sim.settlement.land if sim != null else null, _base_rows(ids))

## Base row: a valley village from neighbors.json, or a frontier village built from its type.
static func base_def(neighbor_data: Dictionary, trade_data: Dictionary, id: String, frontier_row: Dictionary) -> Dictionary:
	for n in neighbor_data.get("neighbors", []):
		if str(n["id"]) == id:
			var out: Dictionary = n.duplicate(true)
			out["valley"] = true
			out["pay"] = float(trade_data.get("types", {}).get(str(n.get("type", "")), {}).get("pay", 1.0))
			return out
	if frontier_row.is_empty() or not trade_data.get("types", {}).has(str(frontier_row.get("type", ""))):
		return {}
	var t: Dictionary = trade_data["types"][str(frontier_row["type"])]
	var out := {"id": id, "name": str(frontier_row["name"]), "type": str(frontier_row["type"]), "trait": str(t["name"]), "region": str(frontier_row["type"]),
		"pitch": "", "sells": {}, "wants": {}, "blueprints": {}, "pay": float(t.get("pay", 1.0)), "valley": false}
	for side in ["sells", "wants"]:
		for good in t[side]:
			out[side][good] = {"target": int(t[side][good][0]), "per_day": int(t[side][good][1])}
	return out

## A base row at a growth level: amounts scaled by (1 + scale * (level - 1)), one ladder want added per
## level above 1. Pure: save validation uses it too. Without trade data the base row is returned.
static func effective_def(base: Dictionary, trade_data: Dictionary, level: int) -> Dictionary:
	if base.is_empty():
		return {}
	var out := base.duplicate(true)
	out["level"] = level
	out["type_blueprints"] = {}
	if trade_data.is_empty() or not trade_data.get("types", {}).has(str(base.get("type", ""))):
		return out
	var g: Dictionary = trade_data["growth"]
	var scale := 1.0 + float(g["scale_per_level"]) * float(level - 1)
	# What it uses up grows slower than its store: a big village must not become a well of gold.
	var use := 1.0 + float(g.get("use_per_level", g["scale_per_level"])) * float(level - 1)
	for side in ["sells", "wants"]:
		for good in out[side]:
			out[side][good] = {"target": int(round(float(base[side][good]["target"]) * scale)), "per_day": int(round(float(base[side][good]["per_day"]) * (use if side == "wants" else scale)))}
	var ladder: Array = trade_data["types"][str(base["type"])]["ladder"]
	for i in range(mini(level - 1, ladder.size())):
		var good := str(ladder[i])
		if not out["sells"].has(good) and not out["wants"].has(good):
			out["wants"][good] = {"target": int(round(float(g["ladder_target"]) * scale)), "per_day": int(round(float(g["ladder_per_day"]) * use))}
	out["type_blueprints"] = trade_data["types"][str(base["type"])]["blueprints"].duplicate()
	return out

func level_of(id: String) -> int:
	return int(growth.get(id, {}).get("level", 1))

func is_valley(id: String) -> bool:
	return not frontier.has(id) and not id.begins_with("h_")

## A route stop on your own frontier land ("h_x_y"): Traders pick up the yield waiting there.
func is_holding(id: String) -> bool:
	return id.begins_with("h_") and sim != null and sim.frontier.is_holding_id(id)

func stop_name(id: String) -> String:
	return str(def(id).get("name", "?"))

## Pick one section per settlement from the seed: its region type, at least min_distance from
## the town and from each other. Pure: the same seed always gives the same valley.
## `land`: the land of the run (null = land 0). They stay on the lands the valley had before it grew: beyond those it is
## no place to live, and an older game finds them where they were.
static func choose_sections(neighbor_data: Dictionary, seed_value: int, land = null) -> Dictionary:
	if land != null and land.city != "": # nobody lives beyond the pass
		return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, "neighbors"])
	var out := {}
	var hq := Valley.section_center(Vector2i(1, 1))
	var far := float(neighbor_data.get("min_distance", 30))
	for n in neighbor_data["neighbors"]:
		if n.has("depth"):
			continue
		var pool: Array = []
		for s in Valley.old_sections():
			if Valley.is_home(s) or (str(Valley.OUTER[s][1]) if land == null else land.type_of(s)) != str(n["region"]):
				continue
			if Valley.section_center(s).distance_to(hq) < far:
				continue
			pool.append(s)
		pool.sort()
		var picked := Vector2i(99, 99)
		for attempt in range(40):
			if pool.is_empty():
				break
			var s: Vector2i = pool[rng.randi_range(0, pool.size() - 1)]
			var ok := true
			for other in out.values():
				if Valley.section_center(s).distance_to(Valley.section_center(other)) < far * 0.75:
					ok = false
			if ok:
				picked = s
				break
		if picked.x == 99 and not pool.is_empty():
			picked = pool[0]
		out[str(n["id"])] = picked
	out.merge(choose_far(neighbor_data, seed_value, out.values(), out.values()))
	return out

## The rich towns in the rim (data "depth": the belt they stand in), id -> section. Drawn apart from the old ones, so
## those stay where they were. `taken`: lands they cannot have; `towns`: lands of the villages there are, to keep away
## from. One without room is left out.
static func choose_far(neighbor_data: Dictionary, seed_value: int, taken: Array, towns: Array, known: Array = []) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, "far neighbors"])
	var out := {}
	taken = taken.duplicate()
	towns = towns.duplicate()
	for n in neighbor_data["neighbors"]:
		if not n.has("depth") or known.has(str(n["id"])):
			continue
		var pool: Array = Valley.all_sections().filter(func(s): return Valley.depth(s) == int(n["depth"]) and not taken.has(s) and s != Valley.PASS)
		if pool.is_empty():
			continue
		# The three with most room round them, one of those by lot.
		var room := func(s: Vector2i) -> float:
			var least := 999.0
			for other in towns:
				least = minf(least, Vector2(s - other).length())
			return least
		pool.sort_custom(func(a, b): return [-room.call(a), a] < [-room.call(b), b])
		var picked: Vector2i = pool[rng.randi_range(0, mini(5, pool.size() - 1))]
		out[str(n["id"])] = picked
		taken.append(picked)
		towns.append(picked)
	return out

## A game from before the far towns gets them on lands nobody has touched. Changes the saved record.
static func add_far(record: Dictionary, neighbor_data: Dictionary, trade_data: Dictionary, taken: Array) -> void:
	if not record.get("places") is Dictionary:
		return
	var towns: Array = sections_of(record).values()
	var fresh := choose_far(neighbor_data, 1, taken + towns, towns, record["places"].keys())
	for id in fresh:
		record["places"][id] = {"section": fresh[id], "stock": start_stock(effective_def(base_def(neighbor_data, trade_data, id, {}), trade_data, 1))}

static func footprint(neighbor_data: Dictionary, section: Vector2i) -> Rect2:
	var c := Valley.section_center(section)
	var size: Array = neighbor_data.get("footprint", [6, 6])
	return Rect2(c.x - float(size[0]) * 0.5, c.z - float(size[1]) * 0.5, float(size[0]), float(size[1]))

## The trading post: where the hero stands to trade (south side of the settlement). A frontier
## village has no post in the valley: its "post" is the valley gate toward it (Traders leave there).
func post(id: String) -> Vector3:
	if is_holding(id):
		return gate(sim.frontier.holding_section(id))
	if frontier.has(id):
		return gate(places[id]["section"])
	var r := footprint(data, places[id]["section"])
	return Vector3(r.get_center().x, 0, r.end.y + 1.5)

## The point just inside the valley edge on the straight line from HQ toward a frontier section.
static func gate(s: Vector2i) -> Vector3:
	var c := Valley.section_center(s)
	var lo := Valley.WORLD_MIN + 3.0
	var hi := Valley.WORLD_MAX - 3.0
	return Vector3(clampf(c.x, lo, hi), 0, clampf(c.z, lo, hi))

## Distance from the town in sections (frontier travel time and route risk).
func distance(id: String) -> float:
	if is_holding(id):
		return Frontier.distance(sim.frontier.holding_section(id))
	return Frontier.distance(places[id]["section"])

## Place the three settlements (new game) and block their ground for building and walking.
func place(seed_value: int) -> void:
	setup_places(choose_sections(data, seed_value, sim.settlement.land))

func setup_places(sections: Dictionary) -> void:
	_opened.clear()
	places = {}
	order = []
	growth = {}
	frontier = {}
	got = {}
	eager = _choose_eager(sections.keys())
	swaps = _choose_swaps(sections.keys())
	_defs = {}
	for n in data["neighbors"]:
		var id := str(n["id"])
		if not sections.has(id):
			continue
		places[id] = {"section": sections[id], "stock": start_stock(def(id))}
		order.append(id)
	block_ground(sim.settlement, data, sections)

## They begin short of what they want: with full stores every price of the first two days was "Very low".
const START_WANTS := 0.3

static func start_stock(d: Dictionary) -> Dictionary:
	var stock := {}
	for good in d["sells"]:
		stock[good] = int(d["sells"][good]["target"])
	for good in d["wants"]:
		stock[good] = int(START_WANTS * float(d["wants"][good]["target"]))
	return stock

static func block_ground(town, neighbor_data: Dictionary, sections: Dictionary) -> void:
	for id in sections:
		town.add_static_block(footprint(neighbor_data, sections[id]))
		town.village_sections[sections[id]] = true
	town.rebuild_navigation()

func found(id: String) -> bool:
	if is_holding(id):
		return true
	if frontier.has(id):
		return true  # seen by an expedition
	return places.has(id) and sim.settlement.is_revealed(places[id]["section"])

## The settlement whose post the hero is standing at ("" if none).
func at_post() -> String:
	if sim.combat_active:
		return ""
	for id in order:
		if is_valley(id) and found(id) and Rules.planar_delta(sim.hero.position, post(id)).length() <= float(data.get("trade_reach", 3.0)):
			return id
	return ""

## Discovery shows the village on the map. Only the hero can open its stall.
func opened(id: String) -> bool:
	return _opened.has(id) or is_holding(id)

func visit_stall() -> void:
	var id := at_post()
	if not id.is_empty() and not opened(id):
		open_stall(id)

func open_stall(id: String) -> void:
	_opened[id] = true
	sim.emit_event({"type": "neighbor_opened", "id": id})
	sim.village_orders.offer(id)

# --- prices -------------------------------------------------------------------------------
func _row(id: String, good: String) -> Dictionary:
	var n := def(id)
	if n["sells"].has(good):
		return n["sells"][good]
	return n["wants"].get(good, {})

## What they ask, against the list price: a little under it while nobody bought for a while, more with every unit taken.
## They are never sold out (owner, 2026-12-28: "it is a hassle to buy due to bottlenecks"): below nothing in store the
## price climbs on, and it falls back by half in a minute (refill). The ebb moves it up and down.
func _factor(id: String, good: String, stock: int) -> float:
	return _asked(float(_row(id, good)["target"]), float(stock)) * ebb(id, good)

func _asked(target: float, stock: float) -> float:
	var swing := float(data["price_swing"])
	return maxf(1.0 - swing, RESTED_PRICE + swing * (RESTED * target - stock) / (SLOPE * target))

## So full their store gets by itself, times the target.
const RESTED := 1.4
## Their price then, and how gently it climbs: a full pack must not make them dear.
const RESTED_PRICE := 0.85
const SLOPE := 2.5
## So many times the target can be taken at once; by then the price is far beyond reason.
const DEPTH := 20
const REFILL_TICKS := 100
const REFILL_SHARE := 0.11

static func rested(target: int) -> int:
	return ceili(RESTED * float(target))

## Units that can be bought there now.
func to_be_had(id: String, good: String) -> int:
	if not places.has(id) or not def(id)["sells"].has(good):
		return 0
	return maxi(0, int(places[id]["stock"].get(good, 0)) + DEPTH * int(def(id)["sells"][good]["target"]))

## Every ten seconds: what was bought comes back, half of it in a minute.
func refill() -> void:
	for id in order:
		var stock: Dictionary = places[id]["stock"]
		var sold: Dictionary = def(id)["sells"]
		for good in sold:
			var gap := rested(int(sold[good]["target"])) - int(stock.get(good, 0))
			if gap > 0:
				stock[good] = int(stock.get(good, 0)) + ceili(float(gap) * REFILL_SHARE)

## Prices rise and fall slowly by themselves (data/trade.json "ebb"; around 1). A good is dear or cheap in all
## villages at once, and each village adds a little of its own: waiting pays, running between them hardly more than
## before. Only from the seed and the clock: nothing to save.
var _ebb: Dictionary = {}
var _ebb_step := -1

func ebb(id: String, good: String) -> float:
	var cfg: Dictionary = trade.get("ebb", {})
	if cfg.is_empty() or sim == null:
		return 1.0
	var step: int = sim.clock.ticks / int(cfg["step_ticks"])
	if step != _ebb_step:
		_ebb_step = step
		_ebb.clear()
	var key := id + ":" + good
	if not _ebb.has(key):
		var day := float(step * int(cfg["step_ticks"])) / float(sim.clock.ticks_per_day)
		_ebb[key] = 1.0 + _wave("", good, day, cfg["valley"]) + _wave(id, good, day, cfg["village"])
	return _ebb[key]

func _wave(id: String, good: String, day: float, row: Dictionary) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(sim.seed_value), "ebb", id, good])
	var length := rng.randf_range(float(row["days"][0]), float(row["days"][1]))
	return float(row["part"]) * sin(TAU * (rng.randf() + day / length))

func base(good: String) -> int:
	return 2 * int(goods_value.get(good, 1))

## Coins to buy one unit from them at a stock level / coins they pay for one unit.
func buy_price_at(id: String, good: String, stock: int) -> int:
	return maxi(1, ceili(float(base(good)) * _factor(id, good, stock) * buy_mult(id, good)))

## What they pay: more while they run short of it, less for everything they got lately (owner, 2026-12-23: "once I
## started trading, the gold was so fast"). One good in masses is worth little, many different ones and more villages
## much. Never below `low` of the usual price (data/trade.json "tired").
func _sell_factor(id: String, good: String, stock: int) -> float:
	var target := float(_row(id, good)["target"])
	var swing := float(data["price_swing"])
	var short := swing * maxf(0.0, 1.0 - maxf(0.0, float(stock)) / target)
	var here := int(places[id]["stock"].get(good, 0)) if places.has(id) else stock
	return maxf((1.0 + short) * ebb(id, good) * _still_pays(id, target, lately(id, good) + float(maxi(0, stock - here))), float(trade.get("tired", {}).get("low", 0.35)))

## Share of the price left after they got `units` lately. The skill Firm price, or a friend, wins a part of the loss back.
func _still_pays(id: String, target: float, units: float) -> float:
	var cfg: Dictionary = trade.get("tired", {})
	if cfg.is_empty() or units <= 0.0:
		return 1.0
	var low := float(cfg["low"])
	var much := units / (float(cfg["at"]) * target)
	var share := low + (1.0 - low) / (1.0 + much * much)
	var firm: float = clampf(float(sim.skills.power("t_price")), 0.0, 1.0) if sim != null and sim.skills != null and sim.skills.has_method("power") else 0.0
	firm = maxf(firm, float(_at_level("firm", id, 0.0))) # a friend still pays for a big load
	return share + (1.0 - share) * firm

## Village -> good -> [units, tick]: what they bought from anybody but an order, half of it forgotten every
## `half_days`. Worked out when it is asked for, so nothing has to run between two sales. Optional in saves.
var got: Dictionary = {}
const FORGOTTEN := 0.05

func lately(id: String, good: String) -> float:
	var row: Array = got.get(id, {}).get(good, [])
	if row.is_empty() or sim == null:
		return 0.0
	var days := float(maxi(0, int(sim.clock.ticks) - int(row[1]))) / float(sim.clock.ticks_per_day)
	return float(row[0]) * pow(0.5, days / float(trade["tired"]["half_days"]))

## Goods sold to them: into their store, and they remember it.
func _take_in(id: String, good: String, qty: int) -> void:
	places[id]["stock"][good] = int(places[id]["stock"].get(good, 0)) + qty
	if trade.has("tired"):
		if not got.has(id):
			got[id] = {}
		got[id][good] = [lately(id, good) + float(qty), int(sim.clock.ticks)]

static func _valid_got(data: Variant, villages: Dictionary) -> bool:
	if not data is Dictionary:
		return false
	for id in data:
		if not villages.has(id) or not data[id] is Dictionary:
			return false
		for good in data[id]:
			var row: Variant = data[id][good]
			if not good is String or not villages[id]["wants"].has(good) or not row is Array or row.size() != 2 or not row[0] is float or not is_finite(row[0]) or float(row[0]) < 0.0 or float(row[0]) > 1000000.0 or not row[1] is int or int(row[1]) < 0:
				return false
	return true

func _got_now() -> Dictionary:
	var out := {}
	for id in got:
		for good in got[id]:
			if lately(id, good) >= FORGOTTEN:
				if not out.has(id):
					out[id] = {}
				out[id][good] = got[id][good].duplicate()
	return out

func sell_price_at(id: String, good: String, stock: int) -> int:
	return floori(float(base(good)) * _sell_factor(id, good, stock) * float(data["sell_ratio"]) * sell_mult(id) * pay(id) * eager_pay(id, good))

## What this village pays compared with others: its type, and more the further out it lies (sim_roads.gd).
func pay(id: String) -> float:
	var far := 1.0
	if places.has(id) and is_valley(id) and trade.has("roads"):
		far = float(trade["roads"]["pay"][danger(id) - 1])
	return far * float(def(id).get("pay", 1.0))

## How dangerous the way there is, 1..3: the skulls of the land it stands on.
func danger(id: String) -> int:
	return clampi(Valley.depth(places[id]["section"]), 1, 3) if places.has(id) and is_valley(id) else 1

func buy_price(id: String, good: String) -> int:
	return buy_price_at(id, good, int(places[id]["stock"].get(good, 0)))

func sell_price(id: String, good: String) -> int:
	return sell_price_at(id, good, int(places[id]["stock"].get(good, 0)))

## The usual price, in the whole coins really paid: their stock at its target, no ebb, no friendship.
func usual_price(good: String, selling: bool) -> int:
	return maxi(1, floori(float(base(good)) * float(data["sell_ratio"]))) if selling else base(good)

## FIVE LEVELS OF PRICE (owner, 2026-12-28: "Put 5 level of price not 3 like high amazing normal like that"): 5 is always
## the best for you. Measured against what this village itself asks or pays on a usual day when nobody traded lately, so
## the word says "now or later" and the coins say "here or there". Against the list price a hungry village would always
## be amazing. Bounds: data/trade.json "levels".
const SELL_WORDS := ["", "Very low", "Low", "Normal", "High", "Amazing"]
const BUY_WORDS := ["", "Very high", "High", "Normal", "Low", "Amazing"]
static func level_word(level: int, selling: bool) -> String:
	return (SELL_WORDS if selling else BUY_WORDS)[clampi(level, 0, 5)]

func usual_here(id: String, good: String, selling: bool) -> int:
	var target := int(_row(id, good)["target"])
	if selling:
		return maxi(1, floori(float(base(good)) * (1.0 + float(data["price_swing"])) * float(data["sell_ratio"]) * sell_mult(id) * pay(id) * eager_pay(id, good)))
	return maxi(1, ceili(float(base(good)) * _asked(float(target), float(rested(target))) * buy_mult(id, good)))

## `more`: after that many units went over the counter.
func deal_level(id: String, good: String, selling: bool, more: int = 0) -> int:
	var here := int(places[id]["stock"].get(good, 0))
	var now := sell_price_at(id, good, here + more) if selling else buy_price_at(id, good, here - more)
	var part := float(now) / float(usual_here(id, good, selling))
	var bounds: Array = trade.get("levels", {}).get("sell" if selling else "buy", [0.65, 0.88, 1.1, 1.2] if selling else [1.4, 1.12, 0.9, 0.78])
	for i in 4:
		if part < float(bounds[i]) if selling else part > float(bounds[i]):
			return i + 1
	return 5

## Total coins for qty units, price moving after each unit (buying lowers their stock).
func buy_total(id: String, good: String, qty: int) -> int:
	var stock := int(places[id]["stock"].get(good, 0))
	var total := 0
	for i in range(qty):
		total += buy_price_at(id, good, stock - i)
	return total

func sell_total(id: String, good: String, qty: int) -> int:
	var stock := int(places[id]["stock"].get(good, 0))
	var total := 0
	for i in range(qty):
		total += sell_price_at(id, good, stock + i)
	return total

## Where a price lies against its usual one.
static func price_band(relative_price: float) -> String:
	if relative_price < 0.85:
		return "cheap"
	if relative_price > 1.15:
		return "high"
	return "fair"

func stall_snapshot() -> Dictionary:
	var id := at_post()
	if id.is_empty():
		return {}
	var village := def(id)
	var cargo: Dictionary = sim.inventory.cargo_snapshot()
	var stock: Dictionary = places[id]["stock"]
	var sells: Array[Dictionary] = []
	for good in village["sells"]:
		var have: int = stock[good]
		sells.append({"good": good, "price": buy_price_at(id, good, have), "band": buy_word(id, good),
			"level": deal_level(id, good, false), "five_total": buy_total(id,good,5), "buy_one": buy_problem(id, good, 1), "buy_five": buy_problem(id, good, 5)})
	var buys: Array[Dictionary] = []
	for good in village["wants"]:
		var have: int = stock[good]
		var carried: int = maxi(0, int(cargo.get(good, 0)) - int(sim.hero_fetch.get(good, 0)))
		var row := {"good": good, "price": sell_price_at(id, good, have), "band": sell_word(id, good), "level": deal_level(id, good, true), "carried": carried}
		if carried > 0:
			row["sell_one"] = sell_problem(id, good, 1)
			row["to_sell"] = clampi(sim.dealer.own(good), 1, carried) # not what was bought
			row["sell_all"] = sell_problem(id, good, row["to_sell"])
			row["all_total"] = sell_total(id, good, row["to_sell"])
		buys.append(row)
	var blueprints: Array[Dictionary] = []
	for building in village["blueprints"]:
		blueprints.append({"kind": building, "price": blueprint_price(id, building),
			"owned": sim.settlement.blueprints.has(building), "problem": blueprint_problem(id, building)})
	return {"id": id, "name": village["name"], "trait": village["trait"], "sells": sells, "buys": buys,
		"blueprints": blueprints, "coins": coins, "pack": sim.inventory.cargo_total(), "capacity": sim.inventory.cargo_capacity,
		"friend": friend_line(id), "friend_short": friend_short(id), "order": sim.village_orders.view(id), "cargo": cargo.duplicate()}

## "●●○ Friendly · 210 pts (290 to Trusted)" for headers and rows.
func friend_line(id: String) -> String:
	var level := friend_level(id)
	var line := "%s %s · %d pts" % [friend_pips(id), level_name(level), friend_points(id)]
	if level < LEVELS.size() - 1:
		line += " (%d to %s)" % [friend_next(id), level_name(level + 1)]
	return line

# --- trading ------------------------------------------------------------------------------
func buy_problem(id: String, good: String, qty: int) -> String:
	if not places.has(id) or not def(id)["sells"].has(good) or qty < 1:
		return "They do not sell that."
	if at_post() != id:
		return "Walk to %s's trading post." % def(id)["name"]
	var total := buy_total(id, good, qty)
	if coins < total:
		return "Needs %d coins (you have %d)." % [total, coins]
	if sim.inventory.cargo_total() + qty > sim.inventory.cargo_capacity:
		return "Your backpack is full."
	return ""

func sell_problem(id: String, good: String, qty: int) -> String:
	if not places.has(id) or not def(id)["wants"].has(good) or qty < 1:
		return "They do not buy that."
	if at_post() != id:
		return "Walk to %s's trading post." % def(id)["name"]
	if sim.hero_work.free_cargo(sim, good) < qty:
		return "Carry it here in your backpack first."
	if sim.dealer.own(good) < qty:
		return "Bought, not sold on."
	if int(places[id]["stock"][good]) + qty > 2 * int(_row(id, good)["target"]):
		return "They have enough %s for now." % good
	if sell_total(id, good, qty) < 1:
		return "They would pay nothing for it now."
	return ""

func buy(id: String, good: String, qty: int) -> Dictionary:
	var problem := buy_problem(id, good, qty)
	if problem != "":
		return {"ok": false, "reason": problem}
	var cost := buy_total(id, good, qty)
	if not sim.inventory.accept_cargo({good: qty}):
		return {"ok": false, "reason": "Your backpack is full."}
	coins -= cost
	places[id]["stock"][good] = int(places[id]["stock"][good]) - qty
	visit_stall()
	trades += 1
	add_friendship(id, cost)
	sim.emit_event({"type": "neighbor_trade", "id": id, "good": good, "qty": qty, "coins": -cost})
	return {"ok": true, "reason": "Bought %d %s for %d coins." % [qty, good, cost]}

func sell(id: String, good: String, qty: int) -> Dictionary:
	var problem := sell_problem(id, good, qty)
	if problem != "":
		return {"ok": false, "reason": problem}
	var paid := sell_total(id, good, qty)
	sim.inventory.remove_cargo(good, qty)
	var fine: Dictionary = sim.fine.sold(good, qty, paid)
	coins += paid + int(fine["coins"])
	_take_in(id, good, qty)
	visit_stall()
	trades += 1
	add_friendship(id, _thanks(id, good, paid))
	add_growth(id, paid)
	sim.emit_event({"type": "neighbor_trade", "id": id, "good": good, "qty": -qty, "coins": paid + int(fine["coins"])})
	return {"ok": true, "reason": "Sold %d %s for %d coins.%s" % [qty, good, paid + int(fine["coins"]), " %d fine: double." % int(fine["n"]) if int(fine["n"]) > 0 else ""]}

func blueprint_problem(id: String, building: String) -> String:
	if not places.has(id) or not def(id)["blueprints"].has(building):
		return "They do not sell that blueprint."
	if at_post() != id:
		return "Walk to %s's trading post." % def(id)["name"]
	if sim.settlement.blueprints.has(building):
		return "You already own that blueprint."
	if coins < blueprint_price(id, building):
		return "Needs %d coins (you have %d)." % [blueprint_price(id, building), coins]
	return ""

func buy_blueprint(id: String, building: String) -> Dictionary:
	var problem := blueprint_problem(id, building)
	if problem != "":
		return {"ok": false, "reason": problem}
	coins -= blueprint_price(id, building)
	sim.settlement.grant_blueprint(building)
	bought["%s:%s" % [id, building]] = true
	visit_stall()
	trades += 1
	sim.emit_event({"type": "neighbor_trade", "id": id, "blueprint": building})
	return {"ok": true, "reason": "Bought the %s blueprint." % building.replace("_", " ")}

# --- day tick and fog ----------------------------------------------------------------------
## They make their specialty and use what they want, within finite bounds.
func on_day() -> void:
	for id in order:
		var n := def(id)
		var stock: Dictionary = places[id]["stock"]
		for good in n["sells"]:
			stock[good] = maxi(int(stock[good]), mini(rested(int(n["sells"][good]["target"])), int(stock[good]) + int(n["sells"][good]["per_day"])))
		for good in n["wants"]:
			stock[good] = maxi(0, int(stock[good]) - int(n["wants"][good]["per_day"]))

## Called with sections the fog just lifted from: emits "neighbor_found" for settlements there.
func on_revealed(sections: Array) -> void:
	for id in order:
		if sections.has(places[id]["section"]):
			sim.emit_event({"type": "neighbor_found", "id": id})

# --- M4-09: the wanderer's direction hint ----------------------------------------------------
var hinted := false
const HQ_POINT := Vector3(0, 0, 4)

## The village nearest to HQ that nobody has opened yet ("" when all are).
func hint_target() -> String:
	var best := ""
	var best_d := INF
	for id in order:
		if opened(id):
			continue
		var d := Rules.planar_delta(HQ_POINT, post(id)).length()
		if d < best_d:
			best_d = d
			best = id
	return best

func hint_direction(id: String) -> String:
	var delta := Rules.planar_delta(HQ_POINT, post(id))
	if absf(delta.x) >= absf(delta.z):
		return "east" if delta.x > 0.0 else "west"
	return "south" if delta.z > 0.0 else "north"

func hint_text(id: String) -> String:
	return "I came from the %s. %s live there." % [hint_direction(id), str(def(id)["trait"])]

## The arrow shows from the first hint until a village is opened.
func hint_active() -> bool:
	return hinted and hint_target() != "" and _opened.is_empty()

## The first wanderer before any village is opened tells where to go. {} when there is nothing to say.
func wanderer_hint() -> Dictionary:
	if hinted or not _opened.is_empty():
		return {}
	var id := hint_target()
	if id == "":
		return {}
	hinted = true
	return {"id": id, "text": hint_text(id)}

# --- M4-07: friendship (points = coin value traded with that village) --------------------------
var friendship: Dictionary = {}

func friend_cfg() -> Dictionary:
	return data.get("friendship", {})

func friend_points(id: String) -> int:
	return int(friendship.get(id, 0))

## 0 Known, 1 Friendly (150), 2 Trusted (500), 3 Partner (1200), 4 Ally (2500). Owner, 2026-12-27: "if we trade a lot
## it gives more levels. So volume matters": every level pays better and takes bigger loads.
const LEVELS := ["Known", "Friendly", "Trusted", "Partner", "Ally"]
func friend_level(id: String) -> int:
	var pts := friend_points(id)
	return friend_cfg().get("levels", [150, 500]).filter(func(needed): return pts >= int(needed)).size()

static func level_name(level: int) -> String:
	return LEVELS[clampi(level, 0, LEVELS.size() - 1)]

## For the screen: {level, name, points, next}
func friend_view(id: String) -> Dictionary:
	return {"level": friend_level(id), "name": level_name(friend_level(id)), "points": friend_points(id), "next": friend_next(id)}

## The figure of this village's level in a list of data/neighbors.json "friendship".
func _at_level(key: String, id: String, otherwise: float) -> float:
	var list: Array = friend_cfg().get(key, [])
	return float(list[mini(friend_level(id), list.size() - 1)]) if not list.is_empty() else otherwise

## Pips for U5: Known ●○○○○ to Ally ●●●●●.
func friend_pips(id: String) -> String:
	var level := friend_level(id) + 1
	return "●".repeat(level) + "○".repeat(LEVELS.size() - level)

## Stage 2 stall header: "●●○ Friendly (210/500)" (points / next level; points alone at the top).
func friend_short(id: String) -> String:
	var level := friend_level(id)
	var pts := friend_points(id)
	if level >= LEVELS.size() - 1:
		return "%s %s (%d)" % [friend_pips(id), level_name(level), pts]
	return "%s %s (%d/%d)" % [friend_pips(id), level_name(level), pts, pts + friend_next(id)]

## Points still needed for the next level (0 at the top).
func friend_next(id: String) -> int:
	var level := friend_level(id)
	var levels: Array = friend_cfg().get("levels", [150, 500])
	return int(levels[level]) - friend_points(id) if level < levels.size() else 0

## What a deal is worth to them: its coins, and half as much again for what they cannot get enough of.
func _thanks(id: String, good: String, paid: int) -> int:
	return roundi(paid * float(trade["eager"]["points"])) if good != "" and eager_for(id) == good else paid

## Coins traded count as points; reaching a level runs its unlock once and raises an event.
func add_friendship(id: String, coins_traded: int) -> void:
	if coins_traded <= 0 or not places.has(id):
		return
	var before := friend_level(id)
	friendship[id] = friend_points(id) + coins_traded
	var after := friend_level(id)
	for level in range(before + 1, after + 1):
		_unlock(id, level)
		sim.emit_event({"type": "friendship_level", "id": id, "level": level})

func _unlock(id: String, level: int) -> void:
	# Greenrow's farm blueprint comes with Friendly (granting is idempotent, so a loaded game cannot double it).
	if level == 1 and id == "greenrow":
		sim.settlement.grant_blueprint("farm")

func buy_mult(id: String, good: String) -> float:
	var m := float(trade["swaps"]["price"]) if swap_of(id).get("gives", "") == good else 1.0
	if friend_level(id) >= 1 and id == "ashforge" and good == "tools":
		m *= float(friend_cfg().get("tools_sale", 0.8))
	return m * _at_level("buy", id, 1.0)

func sell_mult(id: String) -> float:
	return _at_level("sell", id, 1.0)

func blueprint_price(id: String, building: String) -> int:
	var price := int(def(id)["blueprints"][building])
	if id == "ashforge" and building == "smelter" and friend_level(id) >= 1:
		price = int(floor(float(price) * float(friend_cfg().get("smelter_discount", 0.5))))
	return price

## Farms work 20% faster once Greenrow is Friendly (seed stock).
func farm_factor(station_kind: String) -> float:
	return float(friend_cfg().get("seed_farms", 1.2)) if station_kind == "farm" and friend_level("greenrow") >= 1 else 1.0

## Units a Trader carries on this route: the lumber cart (+50% on routes that stop at a Friendly Timberhold,
## up to a small bag and 8 more, and never less than the bag itself) and the Trade skills.
func trader_pack(route: Dictionary, base_cap: int) -> int:
	var cap := base_cap
	if friend_level("timberhold") >= 1 and village_stops(route).any(func(st): return str(st["village"]) == "timberhold"):
		cap = maxi(cap, mini(int(floor(float(cap) * float(friend_cfg().get("cart_pack", 1.5)))), int(sim.config["workers"]["cargo"]) + 8))
	cap = floori(float(cap + int(sim.skills.power("t_pack"))) * (1.0 + sim.skills.power("t_fleet") + sim.skills.power("t_more")) + 0.0001)
	return mini(cap, MAX_PACK)

## Days between migrant arrivals from friendly villages (wired in M5-02): 0 = none yet.
func migrant_days() -> int:
	var best := 0
	for id in order:
		var level := friend_level(id)
		if level >= 2:
			return int(friend_cfg().get("migrants_trusted_days", 2))
		if level >= 1:
			best = int(friend_cfg().get("migrants_friendly_days", 4))
	return best

# --- M4-04: routes are owned by the Trading post and run by Traders -----------------------------
## A route: {id, trader_id (-1 = none), stops: [{village ("" = home), load: [{good, up_to}], unload: [{good, keep}]}]}.
## The first and last stops are home; the stops between are villages. Optional load fields:
## at home `floor` (leave at least this much in storage), at a village `until` (stop buying when home stock reaches it).
var routes: Array = []
var next_route_id := 1

## The most a Trader can carry and the most routes a town can have (a save holds no more).
const MAX_PACK := 400
const MAX_ROUTES := 8

## Route slots open: the sum of `routes` over built trading posts, and more with the skill.
func trade_slots() -> int:
	var slots := 0
	for building in sim.settlement.buildings:
		if str(building.get("kind", "")) == "trading_post":
			slots += int(sim.settlement.level_spec("trading_post", int(building.get("level", 1))).get("routes", 0))
	if slots > 0:
		slots += int(sim.skills.power("t_route"))
	return mini(slots, MAX_ROUTES)

## Village stops one route may chain: 1 at level 1, 2 at level 2 (best post wins).
func max_village_stops() -> int:
	var best := 0
	for building in sim.settlement.buildings:
		if str(building.get("kind", "")) == "trading_post":
			best = maxi(best, int(sim.settlement.level_spec("trading_post", int(building.get("level", 1))).get("stops", 1)))
	return best

func trade_routes_used() -> int:
	return routes.size()

func route_by_id(route_id: int) -> Dictionary:
	for r in routes:
		if int(r["id"]) == route_id:
			return r
	return {}

## The route this person runs ({} when none).
func route_of(worker_id: int) -> Dictionary:
	for r in routes:
		if int(r["trader_id"]) == worker_id:
			return r
	return {}

func village_stops(route: Dictionary) -> Array:
	return (route["stops"] as Array).filter(func(st): return str(st["village"]) != "")

## Why a route cannot be saved ("" = it can). `except_id` is the route being edited (its slot is free).
## `orders` in the route (not saved) allows empty lists: a route for village orders only.
func route_problem(route: Dictionary, except_id: int = -1) -> String:
	var stops: Variant = route.get("stops")
	if not stops is Array or stops.size() < 3 or stops.size() > 4:
		return "A route is home, one or two villages, and home."
	var ends_ok: bool = str(stops[0].get("village", "x")) == "" and str(stops[stops.size() - 1].get("village", "x")) == ""
	if not ends_ok:
		return "A route starts and ends at home."
	var villages: int = stops.size() - 2
	for st in stops:
		var vid := str(st.get("village", "")) if st is Dictionary else ""
		if vid != "":
			if not (places.has(vid) or is_holding(vid)) or not found(vid):
				return "Find that village first (walk there)."
			if not opened(vid):
				return "Visit the stall first." if is_valley(vid) else "Send an expedition there first."
	if trade_slots() == 0:
		return "Build a Trading post first."
	if villages > max_village_stops():
		return "Upgrade the Trading post to chain two villages."
	var used := 0
	for r in routes:
		if int(r["id"]) != except_id:
			used += 1
	if used >= trade_slots():
		return "All %d trade routes are in use (upgrade or build another Trading post)." % trade_slots()
	var any := false
	for i in range(stops.size()):
		var st: Variant = stops[i]
		if not st is Dictionary or not st.get("load") is Array or not st.get("unload") is Array:
			return "Every stop needs load and unload lists."
		var id := str(st.get("village", ""))
		if (i > 0 and i < stops.size() - 1) != (id != ""):
			return "Only the middle stops are villages."
		if id != "":
			if not (places.has(id) or is_holding(id)) or not found(id):
				return "Find that village first (walk there)."
			if not opened(id):
				return "Visit the stall first." if is_valley(id) else "Send an expedition there first."
		if is_holding(id) and not (st["unload"] as Array).is_empty():
			return "Your land buys nothing: only load there."
		for entry in st["load"]:
			if not entry is Dictionary or not sim.inventory.KINDS.has(str(entry.get("good", ""))):
				return "Pick a known good to load."
			if id != "" and not def(id)["sells"].has(str(entry["good"])):
				return "%s does not sell %s." % [def(id)["name"], entry["good"]]
			var cap: Variant = entry.get("up_to", 0)
			if not cap is int or int(cap) < 1 or int(cap) > 9999:
				return "Amounts must be 1-9999."
			for extra in ["floor", "until"]:
				if entry.has(extra) and (not entry[extra] is int or int(entry[extra]) < 0 or int(entry[extra]) > 9999):
					return "Amounts must be 0-9999."
			any = true
		for entry in st["unload"]:
			if not entry is Dictionary or not sim.inventory.KINDS.has(str(entry.get("good", ""))):
				return "Pick a known good to unload."
			if id != "" and not def(id)["wants"].has(str(entry["good"])):
				return "%s does not buy %s." % [def(id)["name"], entry["good"]]
			var keep: Variant = entry.get("keep", 0)
			if not keep is int or int(keep) < 0 or int(keep) > 9999:
				return "Amounts must be 0-9999."
	if not any and not bool(route.get("orders", false)) and not is_order_route(route_by_id(except_id)):
		return "Choose something to load."
	return ""

## A route that sells and buys nothing by itself: its Trader only brings what the villages ordered.
func is_order_route(route: Dictionary) -> bool:
	return not route.is_empty() and (route["stops"] as Array).all(func(st): return st["load"].is_empty() and st["unload"].is_empty())

## Adds a route (id < 0) or replaces route `route_id`. Returns {ok, reason, id}. The trader is kept unless given.
func save_route(route: Dictionary, route_id: int = -1) -> Dictionary:
	var problem := route_problem(route, route_id)
	if problem != "":
		return {"ok": false, "reason": problem, "id": route_id}
	var trader := int(route.get("trader_id", -1))
	if route_id >= 0:
		var old := route_by_id(route_id)
		if old.is_empty():
			return {"ok": false, "reason": "No such route.", "id": route_id}
		if not route.has("trader_id"):
			trader = int(old["trader_id"])
	if trader >= 0 and (trader >= sim.workers.size() or Roles.job_of(sim.workers[trader].requested_role) != "trader"):
		return {"ok": false, "reason": "Pick a Trader (People tab: set someone to Trader).", "id": route_id}
	var other := route_of(trader) if trader >= 0 else {}
	if not other.is_empty() and int(other["id"]) != route_id:
		return {"ok": false, "reason": "That Trader already runs another route.", "id": route_id}
	var clean := {"id": route_id if route_id >= 0 else next_route_id, "trader_id": trader, "stops": (route["stops"] as Array).duplicate(true)}
	if route_id >= 0:
		for i in range(routes.size()):
			if int(routes[i]["id"]) == route_id:
				if routes[i].stops != clean.stops:
					trip_log.erase(route_id)
				routes[i] = clean
	else:
		next_route_id += 1
		routes.append(clean)
	return {"ok": true, "reason": "", "id": int(clean["id"])}

func remove_route(route_id: int) -> bool:
	for i in range(routes.size()):
		if int(routes[i]["id"]) == route_id:
			trip_log.erase(route_id)
			routes.remove_at(i)
			return true
	return false

func set_trader(route_id: int, worker_id: int) -> String:
	var r := route_by_id(route_id)
	if r.is_empty():
		return "No such route."
	if worker_id >= 0:
		if worker_id >= sim.workers.size() or Roles.job_of(sim.workers[worker_id].requested_role) != "trader":
			return "Pick a Trader (People tab: set someone to Trader)."
		var other := route_of(worker_id)
		if not other.is_empty() and int(other["id"]) != route_id:
			return "That Trader already runs another route."
	r["trader_id"] = worker_id
	return ""

## One-stop route from the old rule shape {trade, sell, sell_above, buy, buy_below} (M4-04 migration and the legacy command).
static func route_from_rule(rule: Dictionary, trader_id: int, cap: int = 8) -> Dictionary:
	var home_load: Array = []
	var village_unload: Array = []
	var village_load: Array = []
	if str(rule.get("sell", "")) != "":
		home_load.append({"good": str(rule["sell"]), "up_to": maxi(1, cap), "floor": int(rule.get("sell_above", 0))})
		village_unload.append({"good": str(rule["sell"]), "keep": 0})
	if str(rule.get("buy", "")) != "":
		village_load.append({"good": str(rule["buy"]), "up_to": maxi(1, cap), "until": int(rule.get("buy_below", 0))})
	return {"id": -1, "trader_id": trader_id, "stops": [
		{"village": "", "load": home_load, "unload": []},
		{"village": str(rule.get("trade", "")), "load": village_load, "unload": village_unload},
		{"village": "", "load": [], "unload": []}]}

func _good_name(good: String) -> String:
	return good.replace("_", " ")

## One line for a route: "Home → Greenrow: sell planks above 10, buy food up to 40".
func route_sentence(route: Dictionary) -> String:
	var parts: Array = ["Home"]
	var acts: Array = []
	for st in route["stops"]:
		var id := str(st["village"])
		if id == "":
			for e in st["load"]:
				var line := "take %s" % _good_name(str(e["good"]))
				if int(e.get("floor", 0)) > 0:
					line = "sell %s above %d" % [_good_name(str(e["good"])), int(e["floor"])]
				acts.append(line)
			continue
		parts.append(str(def(id).get("name", id)))
		for e in st["unload"]:
			if not acts.any(func(a): return str(a).begins_with("sell %s" % _good_name(str(e["good"])))):
				acts.append("sell %s" % _good_name(str(e["good"])))
		for e in st["load"]:
			acts.append("buy %s up to %d" % [_good_name(str(e["good"])), int(e.get("until", e["up_to"]))])
	parts.append("Home")
	var head := " → ".join(parts) if parts.size() > 3 else "Home → %s" % parts[1]
	var text := head + (": " + ", ".join(acts) if not acts.is_empty() else ": orders")
	if int(route["trader_id"]) < 0:
		text += " (no Trader)"
	return text

## M4-04b: trips finished on this route, newest last (runtime only, last 3 kept): {coins, goods, seconds}.
var trip_log: Dictionary = {}
## Stage 3 (dawn card): finished Trader trips per village since the game started or loaded (runtime only,
## never saved; the dawn card counts the difference from one dawn to the next).
var trips_done: Dictionary = {}

func record_trip(route_id: int, coins_delta: int, goods: int, seconds: float) -> void:
	var route := route_by_id(route_id)
	if not route.is_empty():
		for stop in village_stops(route):
			trips_done[str(stop["village"])] = int(trips_done.get(str(stop["village"]), 0)) + 1
	var log: Array = trip_log.get(route_id, [])
	log.append({"coins": coins_delta, "goods": goods, "seconds": seconds})
	while log.size() > 3:
		log.pop_front()
	trip_log[route_id] = log

## Averages over the last 3 trips: {trips, coins, goods, seconds} (zeros before the first trip).
func route_report(route_id: int) -> Dictionary:
	var log: Array = trip_log.get(route_id, [])
	if log.is_empty():
		return {"trips": 0, "net_per_minute": 0.0, "coins": 0, "goods": 0, "seconds": 0.0}
	var c := 0
	var g := 0
	var t := 0.0
	for e in log:
		c += int(e["coins"])
		g += int(e["goods"])
		t += float(e["seconds"])
	return {"trips": log.size(), "net_per_minute": 60.0*c/t if t>0 else 0.0, "coins": int(round(float(c) / log.size())), "goods": int(round(float(g) / log.size())), "seconds": t / log.size()}

## Trader trait: +5% on that person's sales, -5% on their buys (M4-04).
func _trader_trait(worker_id: int) -> bool:
	return worker_id >= 0 and worker_id < sim.workers.size() and sim.workers[worker_id].survivor_trait == "trader"

## Units of a good the village will take now (until double its target).
func room_for(id: String, good: String) -> int:
	if not places.has(id) or not def(id)["wants"].has(good):
		return 0
	return maxi(0, 2 * int(_row(id, good)["target"]) - int(places[id]["stock"].get(good, 0)))

## How many units coins can buy now (price rises as their stock falls), capped by stock and qty.
func affordable(id: String, good: String, qty: int) -> int:
	if not places.has(id) or not def(id)["sells"].has(good):
		return 0
	return affordable_with_budget(id,good,qty,spendable())

func affordable_with_budget(id: String, good: String, qty: int, can_spend: int) -> int:
	var most := mini(qty,to_be_had(id,good))
	var stock := int(places[id].stock.get(good,0))
	var n := 0
	var total := 0
	while n < most:
		total += buy_price_at(id,good,stock-n)
		if total > can_spend:
			break
		n += 1
	return n

## Coins Traders and visitors may spend: everything above the Market's coin floor (V2).
func spendable() -> int:
	if sim != null and sim.get("trade_post") != null and sim.trade_post.sim != null:
		return maxi(0, coins - int(sim.trade_post.coin_floor))
	return coins

func sale_proceeds(id: String, worker_id: int, good: String, qty: int) -> int:
	var total := sell_total(id,good,qty)
	return roundi(total * 1.05) if _trader_trait(worker_id) else total

func purchase_cost(id: String, worker_id: int, good: String, qty: int) -> int:
	var total := buy_total(id,good,qty)
	return roundi(total * 0.95) if _trader_trait(worker_id) else total

## A hauler standing at the post sells what it carries (what they take). Returns units sold.
func worker_sell(id: String, worker_id: int, good: String, qty: int) -> int:
	if not opened(id):
		return 0
	var n := mini(qty, room_for(id, good))
	while n > 0 and sell_total(id, good, n) < 1:
		n -= 1
	if n <= 0:
		return 0
	var paid := sale_proceeds(id,worker_id,good,n)
	var fine: Dictionary = sim.fine.sold(good, n, paid)
	coins += paid + int(fine["coins"])
	_take_in(id, good, n)
	trades += 1
	add_friendship(id, _thanks(id, good, paid))
	add_growth(id, paid)
	sim.emit_event({"type": "neighbor_trade", "id": id, "good": good, "qty": -n, "coins": paid + int(fine["coins"]), "worker": worker_id})
	return n

## Bought by hand on the Trade page (sim_dealer.buy_at): paid now, fetched by a Trader later.
func paid_ahead(id: String, good: String, qty: int, cost: int) -> void:
	coins -= cost
	places[id]["stock"][good] = int(places[id]["stock"].get(good, 0)) - qty
	trades += 1
	add_friendship(id, cost)
	sim.emit_event({"type": "neighbor_trade", "id": id, "good": good, "qty": qty, "coins": -cost, "worker": -1})

## A hauler buys into its own pack with the town's coins. Returns units bought.
func worker_buy(id: String, worker_id: int, good: String, qty: int) -> int:
	if not opened(id):
		return 0
	var n := affordable(id, good, qty)
	if n <= 0:
		return 0
	var cost := purchase_cost(id,worker_id,good,n)
	coins -= cost
	places[id]["stock"][good] = int(places[id]["stock"][good]) - n
	trades += 1
	add_friendship(id, cost)
	sim.emit_event({"type": "neighbor_trade", "id": id, "good": good, "qty": n, "coins": -cost, "worker": worker_id})
	return n

# --- V2: growth, type blueprints, visitors and frontier villages ------------------------------
## Coins paid for goods a village wants make it grow (never shrinks). Each level adds the next ladder want.
func add_growth(id: String, paid: int) -> void:
	if paid <= 0 or not places.has(id) or trade.is_empty():
		return
	var row: Dictionary = growth.get(id, {"growth": 0, "level": 1})
	row["growth"] = int(row["growth"]) + paid
	growth[id] = row
	var t: Array = trade["growth"]["thresholds"]
	while int(row["level"]) <= t.size() and int(row["growth"]) >= int(t[int(row["level"]) - 1]):
		row["level"] = int(row["level"]) + 1
		_defs.erase(id)
		var d := def(id)
		var stock: Dictionary = places[id]["stock"]
		for good in d["wants"]:
			if not stock.has(good):
				stock[good] = 0
		for good in d["sells"]:
			if not stock.has(good):
				stock[good] = int(d["sells"][good]["target"])
		sim.emit_event({"type": "village_grew", "id": id, "level": int(row["level"])})

## Growth points still needed for the next level (0 at the top level).
func growth_to_next(id: String) -> int:
	if trade.is_empty():
		return 0
	var t: Array = trade["growth"]["thresholds"]
	var level := level_of(id)
	if level > t.size():
		return 0
	return maxi(0, int(t[level - 1]) - int(growth.get(id, {}).get("growth", 0)))

## The village type's blueprints, sold to Friendly villages through the Trading post (no walk).
func type_blueprint_problem(id: String, building: String) -> String:
	if not places.has(id) or not opened(id) or not def(id)["type_blueprints"].has(building):
		return "They do not sell that blueprint."
	if friend_level(id) < 1:
		return "%s sells it once you are Friendly (%d / %d)." % [def(id)["name"], friend_points(id), int(friend_cfg().get("friendly", 150))]
	if not sim.settlement.has_building("trading_post"):
		return "Build a Trading post first."
	if sim.settlement.blueprints.has(building):
		return "You already own that blueprint."
	var price := int(def(id)["type_blueprints"][building])
	if coins < price:
		return "Needs %d coins (you have %d)." % [price, coins]
	return ""

func buy_type_blueprint(id: String, building: String) -> Dictionary:
	var problem := type_blueprint_problem(id, building)
	if problem != "":
		return {"ok": false, "reason": problem}
	coins -= int(def(id)["type_blueprints"][building])
	sim.settlement.grant_blueprint(building)
	bought["%s:%s" % [id, building]] = true
	trades += 1
	sim.emit_event({"type": "neighbor_trade", "id": id, "blueprint": building})
	return {"ok": true, "reason": "Bought the %s blueprint." % building.replace("_", " ")}

## A visiting trader sells you goods at your post (factor > 1 is their markup). Coins above the floor only.
## Returns {units, coins}; stock and coins change together.
func visitor_sell_to_town(id: String, good: String, qty: int, factor: float) -> Dictionary:
	if not places.has(id) or not def(id)["sells"].has(good):
		return {"units": 0, "coins": 0}
	var n := maxi(0, mini(qty, int(places[id]["stock"].get(good, 0))))
	while n > 0 and ceili(float(buy_total(id, good, n)) * factor) > spendable():
		n -= 1
	if n <= 0:
		return {"units": 0, "coins": 0}
	var cost := ceili(float(buy_total(id, good, n)) * factor)
	coins -= cost
	places[id]["stock"][good] = int(places[id]["stock"][good]) - n
	trades += 1
	add_friendship(id, cost)
	sim.emit_event({"type": "neighbor_trade", "id": id, "good": good, "qty": n, "coins": -cost, "visitor": true})
	return {"units": n, "coins": cost}

## A visiting trader buys your goods at your post (factor < 1 is their cut). Returns {units, coins}.
func visitor_buy_from_town(id: String, good: String, qty: int, factor: float) -> Dictionary:
	var n := mini(qty, room_for(id, good))
	while n > 0 and floori(float(sell_total(id, good, n)) * factor) < 1:
		n -= 1
	if n <= 0:
		return {"units": 0, "coins": 0}
	var paid := floori(float(sell_total(id, good, n)) * factor)
	coins += paid
	_take_in(id, good, n)
	trades += 1
	add_friendship(id, _thanks(id, good, paid))
	add_growth(id, paid)
	sim.emit_event({"type": "neighbor_trade", "id": id, "good": good, "qty": -n, "coins": paid, "visitor": true})
	return {"units": n, "coins": paid}

## Unit price word for the Market rules: the coins really paid now against the usual ones, so the same number of
## coins always has the same word. `more`: after that many units went over the counter.
func buy_word(id: String, good: String, more: int = 0) -> String:
	return price_band(float(buy_price_at(id, good, int(places[id]["stock"].get(good, 0)) - more)) / float(usual_price(good, false)))

func sell_word(id: String, good: String, more: int = 0) -> String:
	return price_band(float(sell_price_at(id, good, int(places[id]["stock"].get(good, 0)) + more)) / float(usual_price(good, true)))

## An expedition saw a frontier village: it joins the list (not opened until a party reaches it).
func add_frontier(v: Dictionary) -> bool:
	var id := str(v["id"])
	if places.has(id):
		return false
	frontier[id] = {"section": v["section"], "type": str(v["type"]), "name": str(v["name"])}
	_defs.erase(id)
	places[id] = {"section": v["section"], "stock": start_stock(def(id))}
	order.append(id)
	sim.emit_event({"type": "village_seen", "id": id})
	return true

## An expedition reached a frontier village: it opens for trade.
func open_frontier(id: String) -> bool:
	if not frontier.has(id) or opened(id):
		return false
	_opened[id] = true
	sim.emit_event({"type": "neighbor_opened", "id": id})
	return true

## One row per known village for the Market sheet.
func village_rows() -> Array:
	var out: Array = []
	for id in order:
		if not found(id):
			continue
		var d := def(id)
		var bps: Array = []
		for b in d["type_blueprints"]:
			bps.append({"kind": b, "price": int(d["type_blueprints"][b]), "owned": sim.settlement.blueprints.has(b), "problem": type_blueprint_problem(id, b)})
		out.append({"id": id, "name": str(d["name"]), "type": str(d.get("type", "")), "type_name": str(trade.get("types", {}).get(str(d.get("type", "")), {}).get("name", "")),
			"level": level_of(id), "friend": friend_line(id), "friend_level": friend_level(id), "growth_to_next": growth_to_next(id), "opened": opened(id),
			"distance": snappedf(distance(id), 0.1), "sells": (d["sells"] as Dictionary).keys(), "wants": (d["wants"] as Dictionary).keys(), "valley": is_valley(id), "blueprints": bps})
	return out

# --- save ---------------------------------------------------------------------------------
func snapshot() -> Dictionary:
	var list := {}
	for id in order:
		list[id] = {"section": places[id]["section"], "stock": places[id]["stock"].duplicate()}
	return {"coins": coins, "trades": trades, "places": list, "bought": bought.keys(), "opened": order.filter(opened), "routes": routes.duplicate(true), "next_route": next_route_id, "friendship": friendship.duplicate(), "hinted": hinted, "growth": growth.duplicate(true), "frontier": frontier.duplicate(true), "got": _got_now(), "eager": eager.duplicate(true), "swaps": swaps.duplicate(true)}

## Every village of a record as it is at its saved level (id -> def), or {} when the frontier or growth
## rows are malformed. Saves from before V2 have neither: every village is a level-1 valley village.
static func record_defs(record: Dictionary, neighbor_data: Dictionary, trade_data: Dictionary, limit_rings: int = 64) -> Dictionary:
	var fr: Variant = record.get("frontier", {})
	var gr: Variant = record.get("growth", {})
	if not fr is Dictionary or not gr is Dictionary or (trade_data.is_empty() and (not fr.is_empty() or not gr.is_empty())):
		return {}
	var out := {}
	for n in neighbor_data["neighbors"]:
		# A far town may be missing: an older game, or no land was left for it.
		if nobody(record):
			break
		if not n.has("depth") or not record.get("places") is Dictionary or record["places"].has(str(n["id"])):
			out[str(n["id"])] = {}
	for id in fr:
		var row: Variant = fr[id]
		if not id is String or out.has(id) or Frontier.village_section(id) == Vector2i.MAX or not row is Dictionary:
			return {}
		if row.get("section") != Frontier.village_section(id) or Frontier.ring(row["section"]) < 1 or Frontier.ring(row["section"]) > limit_rings:
			return {}
		if not row.get("name") is String or str(row["name"]).length() > 40 or not trade_data["types"].has(str(row.get("type", ""))):
			return {}
		out[id] = {}
	for id in gr:
		var g: Variant = gr[id]
		if not out.has(id) or not g is Dictionary or not g.get("growth") is int or not g.get("level") is int or int(g["growth"]) < 0 or int(g["growth"]) > 100000000 or int(g["level"]) < 1 or int(g["level"]) > 4:
			return {}
	var loves: Variant = record.get("eager", {})
	if not _valid_eager(loves, trade_data, out):
		return {}
	var deals: Variant = record.get("swaps", {})
	if not _valid_swaps(deals, trade_data, out, loves, fr, neighbor_data):
		return {}
	for id in out.keys():
		out[id] = effective_def(with_swap(with_eager(base_def(neighbor_data, trade_data, id, fr.get(id, {})), loves.get(id, {}), trade_data), deals.get(id, {}), trade_data), trade_data, int(gr.get(id, {}).get("level", 1)))
		if out[id].is_empty():
			return {}
	return out

## A town beyond the pass has no villages round it (session_save checks that the valley has).
static func nobody(record: Dictionary) -> bool:
	return record.get("places") is Dictionary and record["places"].is_empty()

static func valid_data(record: Variant, neighbor_data: Dictionary, legacy: bool = false, trade_data: Dictionary = {}, limit_rings: int = 64) -> bool:
	if not record is Dictionary or not record.get("coins") is int or int(record["coins"]) < 0 or int(record["coins"]) > 100000000:
		return false
	if not record.get("trades") is int or int(record["trades"]) < 0 or not record.get("places") is Dictionary or not record.get("bought") is Array:
		return false
	var defs := record_defs(record, neighbor_data, trade_data, limit_rings)
	if defs.is_empty() != nobody(record) or record["places"].size() != defs.size():
		return false
	var used := {}
	for id in defs:
		var n: Dictionary = defs[id]
		var row: Variant = record["places"].get(id)
		if not row is Dictionary or not row.get("section") is Vector2i or not row.get("stock") is Dictionary:
			return false
		var s: Vector2i = row["section"]
		if bool(n.get("valley", true)) and (not Valley.valid_section(s) or Valley.is_home(s)):
			return false
		if used.has(s):
			return false
		used[s] = true
		var expected: Array = (n["sells"] as Dictionary).keys() + (n["wants"] as Dictionary).keys()
		# A save from before a village started wanting a good has no stock row for it yet (filled on restore).
		if row["stock"].size() > expected.size():
			return false
		for good in row["stock"]:
			if not expected.has(good):
				return false
		for good in row["stock"]:
			var target := int((n["sells"].get(good, n["wants"].get(good, {})))["target"])
			var have: Variant = row["stock"].get(good)
			if not have is int or int(have) < (-DEPTH * target if n["sells"].has(good) else 0) or int(have) > 2 * target:
				return false
	for key in record["bought"]:
		if not key is String or str(key).length() > 48:
			return false
	if not legacy:
		var visited: Variant = record.get("opened")
		if not visited is Array or visited.size() > record["places"].size():
			return false
		var seen := {}
		for id in visited:
			if not id is String or not record["places"].has(id) or seen.has(id):
				return false
			seen[id] = true
		var points: Variant = record.get("friendship", {})
		if not points is Dictionary:
			return false
		for fid in points:
			if not record["places"].has(fid) or not points[fid] is int or int(points[fid]) < 0 or int(points[fid]) > 100000000:
				return false
		# Saves from before the big orders also hold small requests: nothing was paid for them, so they are ignored.
		if not record.get("hinted", false) is bool:
			return false
		if not valid_routes(record.get("routes", []), record.get("next_route", 1), defs) or not _valid_got(record.get("got", {}), defs):
			return false
	return true

## Shape check for saved route objects (limits and content only; the Trading post's slots are checked when routes run).
## `villages` is id -> village def (record_defs).
static func valid_routes(list: Variant, next_id: Variant, villages: Dictionary) -> bool:
	if not list is Array or not next_id is int or int(next_id) < 1 or list.size() > MAX_ROUTES:
		return false
	var ids := {}
	var traders := {}
	for r in list:
		if not r is Dictionary or not r.get("id") is int or not r.get("trader_id") is int or not r.get("stops") is Array:
			return false
		var rid: int = r["id"]
		var trader: int = r["trader_id"]
		if rid < 1 or rid >= int(next_id) or ids.has(rid) or trader < -1 or trader > 1000 or (trader >= 0 and traders.has(trader)):
			return false
		ids[rid] = true
		if trader >= 0:
			traders[trader] = true
		var stops: Array = r["stops"]
		if stops.size() < 3 or stops.size() > 4:
			return false
		for i in range(stops.size()):
			var st: Variant = stops[i]
			if not st is Dictionary or not st.get("village") is String or not st.get("load") is Array or not st.get("unload") is Array:
				return false
			var vid: String = st["village"]
			var land: bool = vid.begins_with("h_") and Frontier.village_section("f" + vid.substr(1)) != Vector2i.MAX
			if (i > 0 and i < stops.size() - 1) != (vid != "") or (vid != "" and not villages.has(vid) and not land):
				return false
			if land and not st["unload"].is_empty():
				return false
			if st["load"].size() > 3 or st["unload"].size() > 3:
				return false
			for e in st["load"]:
				if not e is Dictionary or not e.get("good") is String or not e.get("up_to") is int or int(e["up_to"]) < 1 or int(e["up_to"]) > 9999:
					return false
				if vid != "" and not land and not villages[vid]["sells"].has(e["good"]):
					return false
				for extra in ["floor", "until"]:
					if e.has(extra) and (not e[extra] is int or int(e[extra]) < 0 or int(e[extra]) > 9999):
						return false
			for e in st["unload"]:
				if not e is Dictionary or not e.get("good") is String or not e.get("keep") is int or int(e["keep"]) < 0 or int(e["keep"]) > 9999:
					return false
				if vid != "" and not villages[vid]["wants"].has(e["good"]):
					return false
	return true

## Valley settlements only (their ground is blocked on the map; frontier villages are off the map).
static func sections_of(record: Dictionary) -> Dictionary:
	var out := {}
	var fr: Dictionary = record.get("frontier", {})
	for id in record["places"]:
		if not fr.has(id):
			out[id] = record["places"][id]["section"]
	return out

func restore(record: Dictionary) -> bool:
	var limit := 64
	if sim != null and sim.config.get("content", {}).has("frontier"):
		limit = int(sim.config["content"]["frontier"]["limit"])
	if not valid_data(record, data, false, trade, limit):
		return false
	places = {}
	order = []
	growth = (record.get("growth", {}) as Dictionary).duplicate(true)
	frontier = (record.get("frontier", {}) as Dictionary).duplicate(true)
	# A game from before draws its luck now.
	eager = record["eager"].duplicate(true) if record.has("eager") else _choose_eager(record["places"].keys())
	swaps = record["swaps"].duplicate(true) if record.has("swaps") else _choose_swaps(record["places"].keys())
	_defs = {}
	_ebb_step = -1
	var ids: Array = []
	for n in data["neighbors"]:
		if record["places"].has(str(n["id"])):
			ids.append(str(n["id"]))
	var fids: Array = frontier.keys()
	fids.sort()
	ids.append_array(fids)
	for id in ids:
		places[id] = {"section": record["places"][id]["section"], "stock": record["places"][id]["stock"].duplicate()}
		var d := def(id)
		for good in d["wants"]:
			if not places[id]["stock"].has(good):
				places[id]["stock"][good] = int(d["wants"][good]["target"])
		for good in d["sells"]:
			if not places[id]["stock"].has(good):
				places[id]["stock"][good] = int(d["sells"][good]["target"])
		order.append(id)
	coins = int(record["coins"])
	trades = int(record["trades"])
	_opened.clear()
	for id in record["opened"]:
		_opened[id] = true
	bought = {}
	for key in record["bought"]:
		bought[str(key)] = true
	routes = (record["routes"] as Array).duplicate(true) if record.has("routes") else []
	next_route_id = int(record.get("next_route", 1))
	trip_log = {}
	friendship = (record.get("friendship", {}) as Dictionary).duplicate()
	hinted = bool(record.get("hinted", false))
	got = (record.get("got", {}) as Dictionary).duplicate(true)
	return true
