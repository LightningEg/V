extends RefCounted
## Phase D (owner approved 2026-12-08): infected nests in the valley. A few nests are placed once
## from the seed in valley sections (never the town, never a settlement's section). Each holds a
## handful of infected with finite hp. Their section cannot be claimed until every infected there
## is dead; then the nest is cleared for good.
##
## Nests never attack the town: their infected wake when the hero or a guard comes close, fight within their leash
## and go back (sim_combat, in real time). Damage stays for good (the per-infected hp array below). Uncleared nests
## block claims, and workers' routes keep out of a ring around them. Nothing happens while the game is closed.
##
## THE RIM (owner, 2026-12-23: "Bigger and more dangerous"): most lands of the two outer rings (Valley.depth 2 and 3)
## hold one of their own, with more infected, tougher ones and other kinds (shield bearers, bursters, howlers), now and
## then a boss that sleeps there. They stroll about instead of standing still. Figures: nests.json "rim".
##
## MOODS (owner, 2026-12-27: "Sometimes I dont have nests, or the map has tough nests"): each run draws how many nests it has
## and, apart from that, how tough they are (nests.json "moods", "tough_chance"). Land 0 is always the usual one. GRADES: how strong the ones inside are
## together gives a nest its name, its colour and what it pays ("make tough nests give me more and colour code them").
const Valley = preload("res://scripts/core/valley.gd")
const Rules = preload("res://scripts/core/slice_rules.gd")
const Unit = preload("res://scripts/sim/sim_unit.gd")
const Ledger = preload("res://scripts/core/slice_inventory.gd")
## Enemy ids start here (kept from when the practice arena used 0..2).
const ID_BASE := 100
const ROUTE_MARGIN := 1.0
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var data: Dictionary = {}
## [{id, name, section: Vector2i, center: Vector3, cleared: bool, enemies: [Enemy], engaged: bool,
## level: 0 = one of the four of the valley, else Valley.depth of its land}]
var nests: Array = []
## Goods lost to attackers (facts).
var lost: Dictionary = {}

func configure(world) -> void:
	_world_ref = weakref(world)
	data = world.config["content"]["nests"]

## Sections for the nests from the seed: valley land, far from HQ, not a settlement's section,
## not next to another nest (beyond the first four they may be). Pure for a given seed and settlement layout.
static func choose_sections(nest_data: Dictionary, seed_value: int, taken: Array, many: int = 4) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, "nests"])
	var hq := Valley.section_center(Vector2i(1, 1))
	var pool: Array = []
	for s in Valley.old_sections():
		if Valley.is_home(s) or taken.has(s) or Valley.section_center(s).distance_to(hq) < float(nest_data["min_distance"]):
			continue
		pool.append(s)
	pool.sort()
	var out: Array = []
	for i in range(many):
		for attempt in range(40):
			if pool.is_empty():
				break
			var s: Vector2i = pool[rng.randi_range(0, pool.size() - 1)]
			var near := false
			for o in out:
				if i < 4 and absi(o.x - s.x) <= 1 and absi(o.y - s.y) <= 1:
					near = true
			if not near:
				out.append(s)
				pool.erase(s)
				break
	return out

static func count_for(nest_data: Dictionary, seed_value: int, index: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, "nest_size", index])
	return rng.randi_range(int(nest_data["infected_min"]), int(nest_data["infected_max"]))

## How this run turned out: {mood (a key of nests.json "moods"), inner, share, harder}. How many and how tough are two
## lots, so few but deadly ones can be, and many weak ones. Land 0 is always as it was.
static func luck_of(nest_data: Dictionary, seed_value: int, land) -> Dictionary:
	if land == null or land.number == 0 or land.city != "":
		return {"mood": "usual", "inner": nest_data["names"].size(), "share": float(nest_data["rim"]["share"]), "harder": 0}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, "nest mood"])
	var moods: Dictionary = nest_data["moods"]
	var pick := rng.randf() * float(moods.values().reduce(func(sum, m): return sum + float(m["weight"]), 0.0))
	var mood: String = moods.keys().back()
	for key in moods:
		pick -= float(moods[key]["weight"])
		if pick < 0.0:
			mood = key
			break
	var rule: Dictionary = moods[mood]
	return {"mood": mood, "inner": rng.randi_range(int(rule["inner"][0]), int(rule["inner"][1])), "share": float(rule["share"]), "harder": int(rng.randf() < float(nest_data["tough_chance"]))}

func place(seed_value: int) -> void:
	var taken := _taken()
	var mood := luck_of(data, seed_value, sim.settlement.land)
	var harder := int(mood["harder"])
	# Beside the pass it is quiet: there is one fight there, not three.
	taken.append_array([Vector2i.LEFT, Vector2i.RIGHT].map(func(d): return sim.settlement.land.pass_at() + d))
	var rows: Array = []
	for s in choose_sections(data, seed_value, taken, int(mood["inner"])):
		var walkers: Array = []
		for k in count_for(data, seed_value, rows.size()):
			walkers.append("walker")
		rows.append({"section": s, "level": 0, "kinds": walkers})
		taken.append(s)
	# One of the four that lies in the rim is a nest like the others there.
	for row in rows:
		if Valley.is_rim(row["section"]) or harder > 0:
			row.merge(rim_nest(data, seed_value, row["section"], harder), true)
	_build(rows + rim_rows(data, seed_value, Valley.all_sections(), taken, float(mood["share"]), harder))

## Each kind of land has monsters of its own (nests.json "homes"; owner, 2026-12-29: "linking the lands, monsters and
## weapons"). Called once the lands are laid out, for some squares join a neighbour of another kind. Not in land 0.
func settle() -> void:
	if sim.settlement.land.number == 0:
		return
	var harder := int(luck_of(data, sim.seed_value, sim.settlement.land)["harder"])
	var rows: Array = []
	for nest in nests:
		if nest.has("pass"):
			continue
		var row := {"section": nest["section"], "level": nest["level"], "kinds": nest["enemies"].map(func(e): return e.kind)}
		if int(nest["level"]) > 0:
			row = rim_nest(data, sim.seed_value, nest["section"], harder, home_of(nest["section"]))
		rows.append(row)
	_build(rows)

## Whose land it is: "forest", "open", "scrap" or "farm". Beyond the pass there is no scrapland: what an open land offers
## decides there.
func home_of(s: Vector2i) -> String:
	var land = sim.settlement.land
	var type: String = land.type_of(s)
	if land.city != "" and type == "open":
		for trait_id in data["rim"]["beyond"]:
			if str(land.region(s).get("trait", "")) == trait_id:
				return data["rim"]["beyond"][trait_id]
	return type

func _taken() -> Array:
	var taken: Array = []
	for id in sim.neighbors.order:
		taken.append(sim.neighbors.places[id]["section"])
	# Older saves may already own valley land: a nest never appears on it.
	taken.append_array(sim.settlement.owned.keys())
	taken.append(sim.settlement.land.pass_at())
	return taken

## The nests of the rim among these sections. Every land has a lot of its own, so an older game that knew only the
## inner lands finds the same nests on the new ones.
static func rim_rows(nest_data: Dictionary, seed_value: int, sections: Array, taken: Array, share: float = -1.0, harder: int = 0) -> Array:
	var out: Array = []
	if share < 0.0:
		share = float(nest_data["rim"]["share"])
	for s in sections:
		if Valley.is_rim(s) and not taken.has(s) and _lot(seed_value, "rim nest", s).randf() < share:
			out.append(rim_nest(nest_data, seed_value, s, harder))
	return out

static func _lot(seed_value: int, what: String, s: Vector2i) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, what, s])
	return rng

## Who lives in a nest of that land: {section, level, kinds}. `harder`: so many levels above what the land says.
static func rim_nest(nest_data: Dictionary, seed_value: int, s: Vector2i, harder: int = 0, home: String = "") -> Dictionary:
	var rim: Dictionary = nest_data["rim"]["homes"].get(home, nest_data["rim"])
	var level := clampi(maxi(1, Valley.depth(s)) + harder, 2, 3)
	var rule := level_rule(nest_data, level)
	var rng := _lot(seed_value, "rim infected", s)
	var kinds: Array = []
	var total := 0.0
	for kind in rim["kinds"]:
		total += float(rim["kinds"][kind])
	for i in rng.randi_range(int(rule["infected"][0]), int(rule["infected"][1])):
		var pick := rng.randf() * total
		for kind in rim["kinds"]:
			pick -= float(rim["kinds"][kind])
			if pick <= 0.0:
				kinds.append(kind)
				break
	if rng.randf() < float(rule["boss"]):
		# It sleeps in the middle, with half as many round it.
		kinds = [str(rim["bosses"][rng.randi() % rim["bosses"].size()])] + kinds.slice(0, maxi(2, kinds.size() / 2))
	return {"section": s, "level": level, "kinds": kinds}

## The figures of a level: 2 = the rim, 3 = the far side of it ({} for the four nests of the valley).
static func level_rule(nest_data: Dictionary, level: int) -> Dictionary:
	return nest_data["rim"]["levels"][level - 2] if level >= 2 else {}

static func name_of(nest_data: Dictionary, index: int) -> String:
	var names: Array = nest_data["names"] + nest_data["rim"]["names"]
	return str(names[index % names.size()])

static func inner_most(nest_data: Dictionary) -> int:
	return nest_data["moods"].values().reduce(func(most_yet, m): return maxi(most_yet, int(m["inner"][1])), nest_data["names"].size())

## How many nests a valley can hold at most.
static func most(nest_data: Dictionary) -> int:
	return inner_most(nest_data) + Valley.all_sections().filter(Valley.is_rim).size()

## [health, damage] of one who lives there. In the valley's own four a walker has the health of the nests' figure.
static func figures(nest_data: Dictionary, enemies: Dictionary, walker_hp: int, kind: String, level: int) -> Array:
	var hp := walker_hp if kind == "walker" else int(enemies[kind]["hp"])
	if level < 2:
		return [hp, int(enemies[kind]["damage"])]
	var rule := level_rule(nest_data, level)
	var tough := 1.0 if bool(enemies[kind].get("boss", false)) else float(rule["hp"])
	return [roundi(float(hp) * tough), roundi(float(enemies[kind]["damage"]) * float(rule["damage"]))]

func boss_in(nest: Dictionary) -> bool:
	return nest["enemies"].any(func(e): return e.is_alive() and bool(sim.config["content"]["combat"]["enemies"][e.kind].get("boss", false)))

## How strong all who live there are together (the fallen too, so a half beaten nest keeps its colour), in the points
## of combat.json and by how tough their level makes them.
func strength_of(nest: Dictionary) -> float:
	var all: Dictionary = sim.config["content"]["combat"]["enemies"]
	var points := 0.0
	for e in nest["enemies"]:
		points += float(all[e.kind]["points"])
	return points * float(level_rule(data, int(nest["level"])).get("hp", 1.0))

## 0 weak .. 3 deadly: a row of nests.json "grades". The Warden is no nest: the last one, for his colour.
func grade_of(nest: Dictionary) -> int:
	if nest.has("pass"):
		return data["grades"].size() - 1
	if not nest.has("grade"): # nobody moves in
		var strong := strength_of(nest)
		nest["grade"] = data["grades"].filter(func(g): return strong >= float(g["from"])).size() - 1
	return nest["grade"]

func grade(nest: Dictionary) -> Dictionary:
	return data["grades"][grade_of(nest)]

func color_of(nest: Dictionary) -> Color:
	return Color(str(grade(nest)["color"]))

## What clearing it pays.
func reward_of(nest: Dictionary) -> Dictionary:
	return {} if nest.has("pass") else grade(nest)["reward"]

## FAST CLEARS (owner, 2026-12-28: "Better weapons, more speedy clears so more resources and more land"): the clock runs
## while somebody fights there, from the first wound on. In time: double goods and cheaper land; in twice the time: half
## as much again. Slower brings what it always did. Never in land 0.
func fast_seconds(nest: Dictionary) -> float:
	return float(grade(nest)["fast"])

## 2 = in time, 1 = in twice the time, 0 = slower.
func pace_of(nest: Dictionary) -> int:
	if sim.settlement.land.number == 0 or nest.has("pass"):
		return 0
	var took := float(nest.get("fought", 0.0))
	return 2 if took <= fast_seconds(nest) else (1 if took <= 2.0 * fast_seconds(nest) else 0)

func _count_time(nest: Dictionary, delta: float) -> void:
	if nest.has("fought") or nest["enemies"].any(func(e): return e.hp < e.max_hp):
		nest["fought"] = float(nest.get("fought", 0.0)) + delta

func _build(rows: Array) -> void:
	nests = []
	var next := ID_BASE
	var all: Dictionary = sim.config["content"]["combat"]["enemies"]
	for i in range(rows.size()):
		var s: Vector2i = rows[i]["section"]
		var level := int(rows[i]["level"])
		var kinds: Array = rows[i]["kinds"]
		var center: Vector3 = Valley.section_center(s)
		var nest := {"id": i, "name": name_of(data, i), "section": s, "center": center, "cleared": false, "enemies": [], "engaged": false, "level": level}
		for k in range(kinds.size()):
			var e := Unit.new()
			var angle := TAU * float(k) / float(kinds.size())
			var body: Dictionary = all[kinds[k]].duplicate()
			var made := figures(data, all, int(sim.config["combat"]["walker_hp"]), kinds[k], level)
			body["hp"] = made[0]
			body["damage"] = made[1]
			e.kind = kinds[k]
			var boss := bool(body.get("boss", false))
			e.configure(next, body, center + Vector3(cos(angle), 0.0, sin(angle)) * (0.0 if boss else (1.6 if level == 0 else 2.4)))
			e.think = k * 0.1
			e.bounds = Rect2(center.x - float(data["leash"]), center.z - float(data["leash"]), 2.0 * float(data["leash"]), 2.0 * float(data["leash"]))
			nest["enemies"].append(e)
			next += 1
		nests.append(nest)
	var gate: Dictionary = sim.warden.nest(nests.size())
	if not gate.is_empty():
		nests.append(gate)
	_sync_settlement()

## The settlement refuses to claim a section with an uncleared nest.
func _sync_settlement() -> void:
	var blocked := {}
	for nest in nests:
		if not nest["cleared"]:
			blocked[nest["section"]] = nest["name"]
	sim.settlement.nest_sections = blocked
	refresh_worker_rings()

## Every uncleared nest is calm (Stage 2: all difficulties): workers' routes keep out of its ring.
func refresh_worker_rings() -> void:
	var centers: Array[Vector2] = []
	for nest in nests:
		if not nest["cleared"]:
			var center: Vector3 = nest["center"]
			centers.append(Vector2(center.x, center.z))
	sim.settlement.set_calm_nest_rings(centers, float(data["aggro"]) + ROUTE_MARGIN if not centers.is_empty() else 0.0)

static func _lives(e) -> bool:
	return e.is_alive()

func alive(nest: Dictionary) -> int:
	var count := 0
	for e in nest["enemies"]:
		if e.is_alive():
			count += 1
	return count

func nest_at(section: Vector2i) -> Dictionary:
	for nest in nests:
		if nest["section"] == section:
			return nest
	return {}

func all_enemies() -> Array:
	var out: Array = []
	for nest in nests:
		out.append_array(nest["enemies"])
	return out

func cleared_count() -> int:
	var count := 0
	for nest in nests:
		if nest["cleared"]:
			count += 1
	return count

## Is a point within the danger of an uncleared nest? Returns its name ("" = safe).
func danger_at(p: Vector3, margin: float = 0.0) -> String:
	for nest in nests:
		if not nest["cleared"] and Rules.planar_delta(p, nest["center"]).length() <= float(data["aggro"]) + margin:
			return nest["name"]
	return ""

## The first uncleared nest a walking route passes ("" = safe route).
## Pass the current position to check segments of a loaded route as well.
func route_danger(route: Array, origin: Vector3 = Vector3.INF) -> String:
	var previous := Vector2(origin.x, origin.z)
	var radius := float(data["aggro"]) + ROUTE_MARGIN
	for p: Vector3 in route:
		var to := Vector2(p.x, p.z)
		for nest in nests:
			if nest["cleared"]:
				continue
			var center := Vector2(nest["center"].x, nest["center"].z)
			var closest := to if origin == Vector3.INF else Geometry2D.get_closest_point_to_segment(center, previous, to)
			if closest.distance_squared_to(center) <= radius * radius:
				return nest["name"]
		previous = to
	return ""

## A nest is cleared once no infected is left; it pays its reward once.
func step(delta: float) -> void:
	for nest in nests:
		if nest["cleared"]:
			continue
		if nest.has("pass"):
			sim.warden.step(nest, delta)
		elif not nest["enemies"].any(_lives):
			_clear(nest)
			_reward(nest)
		elif nest["engaged"]:
			_count_time(nest, delta)
		if not nest["cleared"] and not nest.has("pass") and int(nest["level"]) > 0 and Rules.planar_delta(sim.hero.position, nest["center"]).length() < SEEN:
			_stroll(nest)

## Those of the rim walk about on their land, slowly, from one spot to the next. Where they are follows from the time
## alone, so nothing has to be saved, and nobody looks while the hero is further away than this.
const SEEN := 40.0
const AMBLE := 0.11

func _stroll(nest: Dictionary) -> void:
	var span := int(data["rim"]["stroll_seconds"]) * 10
	var wide := float(level_rule(data, int(nest["level"]))["stroll"])
	for e in nest["enemies"]:
		if not e.is_alive() or bool(sim.config["content"]["combat"]["enemies"][e.kind].get("boss", false)):
			continue
		var t: int = sim.clock.ticks + e.id * 37
		var from := _spot(nest, e.id, t / span, wide)
		var way := _spot(nest, e.id, t / span + 1, wide) - from
		var done := minf(1.0, float(t % span) * AMBLE / maxf(0.1, way.length()))
		e.home = from + way * done
		if e.active or nest["engaged"]:
			continue # it fights, or is on its way back
		e.position = e.home
		if done < 1.0:
			e.face(way)

func _spot(nest: Dictionary, id: int, turn: int, wide: float) -> Vector3:
	var roll := absi(hash([sim.seed_value, nest["section"], id, turn]))
	var far := 1.5 + (wide - 1.5) * float(roll % 100) / 100.0
	return nest["center"] + Vector3(cos(roll / 100 % 628 * 0.01), 0, sin(roll / 100 % 628 * 0.01)) * far

func _clear(nest: Dictionary) -> void:
	nest["cleared"] = true
	nest["engaged"] = false
	_sync_settlement()
	sim.emit_event({"type": "nest_cleared", "id": nest["id"], "name": nest["name"]})

## The cleared nest's finite reward: HQ storage first, then the backpack, then the cache (its limit
## grows if it must: nothing is ever dropped). Counted in facts as found. Plus friendship with the
## nearest valley village.
func _reward(nest: Dictionary) -> void:
	var pays := reward_of(nest).duplicate()
	var pace := pace_of(nest)
	if pace > 0:
		for good in pays:
			pays[good] = roundi(float(pays[good]) * float(data["fast"]["goods" if pace == 2 else "half"]))
		if pace == 2:
			sim.settlement.land.cheapen(nest["section"], float(data["fast"]["land"]))
	var given := give(pays)
	given.merge(sim.skills.pay_loot())
	var village := _nearest_village(nest["center"])
	var thanks := int(level_rule(data, int(nest["level"])).get("friendship", data["friendship"]))
	if village != "":
		sim.neighbors.add_friendship(village, thanks)
	sim.spoils.beaten(nest)
	sim.emit_event({"type": "nest_reward", "nest": int(nest["id"]), "goods": given, "village": village, "friendship": thanks if village != "" else 0, "pace": pace, "seconds": ceili(float(nest.get("fought", 0.0)))})

## Found goods: {good: {stored, carried, cached}}.
func give(goods: Dictionary) -> Dictionary:
	var inv = sim.inventory
	var given := {}
	for good in goods:
		var left := int(goods[good])
		var stored: int = inv.receive_worker(str(good), left, Ledger.HQ_ID)
		left -= stored
		var carried := 0
		if left > 0:
			carried = mini(left, inv.cargo_capacity - inv.cargo_total())
			if carried > 0 and inv.accept_cargo({str(good): carried}):
				left -= carried
			else:
				carried = 0
		var cached := 0
		if left > 0:
			var cache: Dictionary = inv._cache
			cache[str(good)] = int(cache.get(str(good), 0)) + left
			inv.cache_capacity = maxi(inv.cache_capacity, inv.cache_total())
			cached = left
			left = 0
		sim.facts.count_found(str(good), int(goods[good]))
		given[str(good)] = {"stored": stored, "carried": carried, "cached": cached}
	return given

func _nearest_village(center: Vector3) -> String:
	var best := ""
	var best_d := INF
	for vid in sim.neighbors.order:
		if not sim.neighbors.is_valley(vid) or not sim.neighbors.places.has(vid):
			continue
		var d: float = Rules.planar_delta(sim.neighbors.post(vid), center).length()
		if d < best_d:
			best = str(vid)
			best_d = d
	return best

## Dawn changes nothing in a nest: damage a clearing did stays for good, and the dead never respawn.
## With the skill Old nests every cleared one brings some metal at dawn, as far as storage has room. Up to so many:
## the rim has dozens, and metal should stay something you make.
const DAILY_NESTS := 6

func on_day() -> void:
	if sim.skills.has("f_spoils"):
		sim.facts.count_found("metal", sim.inventory.receive_worker("metal", int(sim.skills.power("f_spoils")) * mini(DAILY_NESTS, sim.skills.cleared_nests())))

# --- save ---------------------------------------------------------------------------------
## "rim": the nests of the bigger valley are among them; a save without it gets them when it is loaded. A nest of the
## rim also says how strong it is and who lives there.
func snapshot() -> Dictionary:
	var list: Array = []
	for nest in nests:
		if nest.has("pass"): # sim_warden.gd
			continue
		var hp: Array = []
		for e in nest["enemies"]:
			hp.append(e.hp)
		var row := {"section": nest["section"], "cleared": nest["cleared"], "hp": hp}
		if nest.has("fought") and not nest["cleared"]:
			row["fought"] = nest["fought"]
		var stone: Array = nest["enemies"].map(func(e): return e.crust) # what blows have left of it (sim_crust.gd)
		if stone.any(func(left): return left > 0) or nest["enemies"].any(func(e): return e.kind == "stoneback"):
			row["stone"] = stone
		if int(nest["level"]) > 0:
			row["level"] = nest["level"]
			row["kinds"] = nest["enemies"].map(func(e): return e.kind)
		list.append(row)
	return {"nests": list, "lost": lost.duplicate(), "rim": true}

static func valid_data(record: Variant, nest_data: Dictionary, max_hp: int, enemies: Dictionary = {}) -> bool:
	if not record is Dictionary or not record.get("nests") is Array or not record.get("lost") is Dictionary or not record.get("rim", true) is bool:
		return false
	if record["nests"].size() > most(nest_data):
		return false
	var used := {}
	var plain := 0
	var most_hp := {} # by kind and level: the same few again and again
	for row in record["nests"]:
		if not row is Dictionary or not row.get("section") is Vector2i or not row.get("cleared") is bool or not row.get("hp") is Array or not row.get("level", 0) is int or not row.get("kinds", []) is Array:
			return false
		if not row.get("fought", 0.0) is float or not is_finite(row.get("fought", 0.0)) or row.get("fought", 0.0) < 0.0:
			return false
		var s: Vector2i = row["section"]
		if not Valley.valid_section(s) or Valley.is_home(s) or used.has(s):
			return false
		used[s] = true
		var level: int = row.get("level", 0)
		var kinds: Array = row.get("kinds", [])
		if level == 0:
			plain += 1
			if not kinds.is_empty() or row["hp"].size() < int(nest_data["infected_min"]) or row["hp"].size() > int(nest_data["infected_max"]):
				return false
		elif level < maxi(2, Valley.depth(s)) or level > 3 or kinds.size() != row["hp"].size() or kinds.is_empty() or kinds.size() > 12 or not kinds.all(func(kind): return kind is String and enemies.has(kind) and str(enemies[kind].get("attack", "")) != "charge" and not enemies[kind].has("brood") and not enemies[kind].has("only")):
			return false
		var living := 0
		if row.has("stone") and (not row["stone"] is Array or row["stone"].size() != row["hp"].size() or not row["stone"].all(func(left): return left is int and left >= 0 and left <= 20)):
			return false
		for k in row["hp"].size():
			var hp: Variant = row["hp"][k]
			var limit := max_hp
			if level != 0:
				var one := [kinds[k], level]
				if not most_hp.has(one):
					most_hp[one] = int(figures(nest_data, enemies, max_hp, kinds[k], level)[0])
				limit = most_hp[one]
			if not hp is int or int(hp) < 0 or int(hp) > limit:
				return false
			if int(hp) > 0:
				living += 1
		# All dead and not cleared yet is right for one step: the last one fell after the nests had their turn. The
		# next step clears the nest and pays its reward, so it is saved as it is.
		if row["cleared"] and living > 0:
			return false
	if plain > inner_most(nest_data):
		return false
	for good in record["lost"]:
		if not good is String or not record["lost"][good] is int or int(record["lost"][good]) < 0:
			return false
	return true

func restore(record: Dictionary) -> bool:
	if not valid_data(record, data, int(sim.config["combat"]["walker_hp"]), sim.config["content"]["combat"]["enemies"]):
		return false
	var rows: Array = []
	# In a game from before the Warden somebody else may sleep in the pass.
	var kept: Array = record["nests"].filter(func(row): return row["section"] != sim.settlement.land.pass_at())
	for row in kept:
		var kinds: Array = row.get("kinds", []).duplicate()
		if kinds.is_empty():
			for hp in row["hp"]:
				kinds.append("walker")
		rows.append({"section": row["section"], "level": int(row.get("level", 0)), "kinds": kinds})
	var known := rows.size()
	if not record.get("rim", false):
		# From before the valley was bigger: its own lands stay as they were, the ones around them have their nests.
		# "quiet": lands beyond the old edge where the town had already been (session_save.gd).
		rows += rim_rows(data, sim.seed_value, Valley.new_sections(), _taken() + record.get("quiet", []))
	_build(rows)
	for i in range(known):
		for k in range(nests[i]["enemies"].size()):
			nests[i]["enemies"][k].restore_health(int(kept[i]["hp"][k]))
			nests[i]["enemies"][k].crust = mini(nests[i]["enemies"][k].crust, int(kept[i]["stone"][k]) if kept[i].has("stone") else 99)
		nests[i]["cleared"] = kept[i]["cleared"]
		if kept[i].has("fought"):
			nests[i]["fought"] = kept[i]["fought"]
	lost = record["lost"].duplicate()
	_sync_settlement()
	return true
