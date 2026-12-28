extends RefCounted
## THE LAND OF THIS RUN (owner, 2026-12-22: "luck of what I found", "every run has its own merits"). Which section is
## forest, scrap, farmland or open, and the few special places that are only there this time. Nothing is chosen in a
## menu: you find it and build around it. The settlement holds this object (`settlement.land`), everybody asks it.
##
## Land 0 is the land as it always was: tests, tools and saves from before use it. A new run of the real game gets a
## number of its own (bootstrap_world). The sections and places are saved as they are, not only the number, so a later
## change of the rules below never turns somebody's farmland into a scrapyard. Names, places, figures: data/land.json.
const Valley = preload("res://scripts/core/valley.gd")
const HQ := Vector2i(1, 1)
const HQ_INFO := ["HQ", "Starting settlement"]
const BESIDE_HQ := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(2, 1), Vector2i(1, 2)]
const CORNERS := [Vector2i(0, 0), Vector2i(2, 0), Vector2i(0, 2), Vector2i(2, 2)]
## No farmland at home here: the first trees and bushes, or the way south, leave a farm too little room.
const NO_FIELDS := [Vector2i(0, 1), Vector2i(1, 2)]
const TYPES := ["forest", "scrap", "farm", "open"]
## Land 0, home: the same records as in data/land.json (the outer sections are Valley.OUTER).
const FIRST := {
	Vector2i(0, 0): {"name": "Timber reserve", "text": "New timber cluster", "type": "forest", "wood": 14},
	Vector2i(1, 0): {"name": "Watch ridge", "text": "Open land", "type": "open"},
	Vector2i(2, 0): {"name": "Old yard", "text": "Open land", "type": "open"},
	Vector2i(0, 1): {"name": "Woodland", "text": "Wood comes in faster", "type": "forest", "bonus": "wood", "wood": 16, "food": 2},
	Vector2i(2, 1): {"name": "Scrapyard", "text": "Scrap comes in faster", "type": "scrap", "bonus": "scrap", "scrap": 9},
	Vector2i(0, 2): {"name": "Farmland", "text": "Food comes in faster", "type": "farm", "bonus": "food", "food": 10},
	Vector2i(1, 2): {"name": "Warehouse district", "text": "Southern depot +20 storage", "type": "open", "store": 20},
	Vector2i(2, 2): {"name": "Salvage yard", "text": "New scrap cluster", "type": "scrap", "scrap": 9},
}
## A special place covers this many cells each way and keeps this far from the edge of its section, where walls stand.
const PLACE := 2
const PLACE_GAP := 1
## Nothing special here: other things stand there (supply sites of threats.gd, the start's own goals).
const KEEP_OFF := 3.2
var data: Dictionary = {}
var number := 0
## Section -> region id of data/land.json (empty for land 0).
var regions: Dictionary = {}
## [{kind, cell (its first cell), seen, done, count}]: done = found, or its gift was given; count = what a vein still
## owes, or the rounds a bunker had no room for.
var places: Array = []
## What this run started with ("" = nothing), and whether it was handed over.
var arrival := ""
var arrived := true
## Which city this land belongs to: "" the valley, else an id of data/cities.json. A new town beyond the pass has lands
## of its own, with their own names.
var city := ""
## LAND WITH A JOB (owner, 2026-12-27: "make the land I purchase make sense or else I sit on mostly empty land", "fix
## all"): every land of yours is for work, homes, stores or guard. Section -> job of data/land.json "jobs". Chosen when
## it is claimed, changed by a tap later; the building that comes with it comes once. Never in land 0.
var jobs: Dictionary = {}
## Square -> how often Engineers raised its land (sim_out.gd): its job gives more with every level.
var levels: Dictionary = {}
## Square -> what a land not yet yours costs, as a share: its nest fell fast, or a Pioneer was there.
var shares: Dictionary = {}
var _cities: Dictionary = {}
## Building -> the one city it can stand in.
var _only: Dictionary = {}
var _defs: Dictionary = {}
var _first_tags: Dictionary = {}

func configure(content: Dictionary) -> void:
	data = content["land"]
	_first_tags = content["buildings"]["region_tags"]
	_defs = {}
	for r in data["regions"]:
		_defs[r["id"]] = r
	_cities = content["cities"]["cities"]
	_only = {}
	for b in content["buildings"]["buildings"]:
		if b.has("only"):
			_only[b["id"]] = b["only"]
	for id in _cities:
		for r in _cities[id]["regions"]:
			_defs[r["id"]] = r

## The rules of this city ({} for the valley).
func city_rules() -> Dictionary:
	return _cities.get(city, {})

## What cannot be built here: there is nothing for it to work with.
func never(kind: String) -> bool:
	return city_rules().get("never", []).has(kind) or _only.get(kind, city) != city

func no_reason() -> String:
	return str(city_rules().get("no_reason", "Only beyond the pass."))

func _rng(salt: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([number, "land", salt])
	return rng

static func _shuffled(list: Array, rng: RandomNumberGenerator) -> Array:
	var out := list.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var held: Variant = out[i]
		out[i] = out[j]
		out[j] = held
	return out

# --- making a land --------------------------------------------------------------------------------------
## The sections of a new run. Beside HQ there is always a good forest or a good scrapyard, the other one and farmland is always at home.
func make(new_number: int, new_city: String = "") -> void:
	number = new_number
	city = new_city
	regions = {}
	places = []
	jobs = {}
	levels = {}
	shares = {}
	arrival = ""
	arrived = number == 0 or city != ""
	if number == 0:
		return
	if city != "":
		_make_city(_rng(city))
		return
	_make_home(_rng("home"))
	_make_valley(_rng("valley"))
	_make_rim(_rng("rim"))
	var rng := _rng("arrival")
	arrival = str(data["arrivals"][rng.randi_range(0, data["arrivals"].size() - 1)]["id"])

## Lands of a city beyond the pass: drawn from its own list. Its good always lies at home.
func _make_city(rng: RandomNumberGenerator) -> void:
	var ids: Array = city_rules()["regions"].map(func(r): return r["id"])
	var home := _shuffled(ids.filter(func(id): return id.begins_with("sh_")), rng)
	var far := _shuffled(ids.filter(func(id): return id.begins_with("so_")), rng)
	for s in Valley.all_sections():
		if s != HQ:
			regions[s] = home.pop_back() if Valley.is_home(s) else far.pop_back()

func _make_home(rng: RandomNumberGenerator) -> void:
	var mixes: Array = data["home_mixes"]
	var mix: Dictionary = mixes[rng.randi_range(0, mixes.size() - 1)]
	var near := _shuffled(BESIDE_HQ, rng)
	var pools := {}
	for r in _shuffled(data["regions"].filter(func(r): return str(r["id"]).begins_with("h_")), rng):
		var key := str(r["type"])
		if key != "farm" and r.has("bonus"): # the good forest and the good scrapyard lie beside HQ
			key += "+"
		if not pools.has(key):
			pools[key] = []
		pools[key].append(r["id"])
	# One of the two good ones is sure to lie beside HQ, the other anywhere at home: some runs begin with wood, some with
	# scrap, and some lucky ones with both (owner, 2026-12-27: "every run its own").
	var first := ["forest+", "scrap+"] if rng.randf() < 0.5 else ["scrap+", "forest+"]
	regions[near[0]] = pools[first[0]][0]
	var other: Vector2i = _shuffled([near[1], near[2], near[3]] + CORNERS, rng)[0]
	regions[other] = pools[first[1]][0]
	var rest := _shuffled(([near[1], near[2], near[3]] + CORNERS).filter(func(s): return s != other), rng)
	var fields := rest.filter(func(s): return not NO_FIELDS.has(s)).slice(0, int(mix["farm"]))
	for s in fields:
		regions[s] = pools["farm"].pop_back()
		rest.erase(s)
	for type in ["forest", "scrap"]:
		for i in range(int(mix[type]) - 1):
			regions[rest.pop_back()] = pools[type].pop_back()
	# A stony one first: a quarry always has a place at home.
	var open: Array = pools["open"].filter(func(id): return _defs[id].has("tags"))
	open = [open[0]] + pools["open"].filter(func(id): return not _defs[id].has("tags"))
	for i in range(rest.size()):
		regions[rest[i]] = open[i]

func _make_valley(rng: RandomNumberGenerator) -> void:
	_lay_out(rng, "outer", "o_", Valley.old_sections().filter(func(s): return not Valley.is_home(s)))

## The 28 lands of the bigger valley (owner, 2026-12-23: "Bigger and more dangerous"): drawn apart from the others, so
## a run from before finds just these new, and the same ones whenever it is loaded.
func _make_rim(rng: RandomNumberGenerator) -> void:
	_lay_out(rng, "rim", "r_", Valley.new_sections())

## Woods lie beside woods more often than not, and every run has more of one thing than of another.
func _lay_out(rng: RandomNumberGenerator, part: String, mark: String, sections: Array) -> void:
	var limits: Dictionary = data[part]
	var pools := {}
	for r in _shuffled(data["regions"].filter(func(r): return str(r["id"]).begins_with(mark)), rng):
		if not pools.has(r["type"]):
			pools[r["type"]] = []
		pools[r["type"]].append(r["id"])
	# Two stony ones first among the open land.
	var stony: Array = pools["open"].filter(func(id): return _defs[id].has("tags")).slice(0, 2)
	pools["open"] = stony + pools["open"].filter(func(id): return not stony.has(id))
	var luck := {}
	for type in TYPES:
		luck[type] = rng.randf_range(0.6, 1.6)
	var outer: Array = _shuffled(sections, rng)
	var chosen := {}
	var count := {"forest": 0, "scrap": 0, "farm": 0, "open": 0}
	for s in outer:
		var left: int = outer.size() - chosen.size()
		var owed := 0
		for type in TYPES:
			owed += maxi(0, int(limits[type][0]) - int(count[type]))
		var weights := {}
		for type in TYPES:
			var short: bool = int(count[type]) < int(limits[type][0])
			if int(count[type]) >= int(limits[type][1]) or (owed >= left and not short):
				continue
			var beside := 0
			for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if chosen.get(s + d, "") == type or (regions.has(s + d) and type_of(s + d) == type):
					beside += 1
			weights[type] = float(luck[type]) * (1.0 + 0.8 * beside)
		var roll := rng.randf() * float(weights.values().reduce(func(a, b): return a + b, 0.0))
		var pick := str(weights.keys().back())
		for type in weights:
			roll -= float(weights[type])
			if roll < 0.0:
				pick = type
				break
		chosen[s] = pick
		count[pick] += 1
	for type in TYPES:
		var ids: Array = pools[type].slice(0, int(count[type]))
		ids = _shuffled(ids, rng)
		for s in outer:
			if chosen[s] == type:
				regions[s] = ids.pop_back()

## Where the special places lie: after the villages and nests have theirs. Called once for a new run.
func place(sim) -> void:
	places = []
	if number == 0:
		return
	var rng := _rng("places")
	var taken := {HQ: true}
	for id in sim.neighbors.order:
		taken[sim.neighbors.places[id]["section"]] = true
	var nests := {}
	for nest in sim.nests.nests:
		nests[nest["section"]] = true
	_join(taken, nests)
	taken.merge(nests)
	var kinds := _shuffled(data["places"].keys(), rng)
	var home := _shuffled(BESIDE_HQ + CORNERS, rng)
	var outer := Valley.old_sections().filter(func(s): return not Valley.is_home(s))
	var close := _shuffled(outer.filter(func(s): return s.x <= Valley.HOME_MAX + 1 and s.y <= Valley.HOME_MAX + 1), rng)
	var span: Array = data["places_outer"]
	# One worth owning at home, one of any sort beside it; then one to find, one to own and the rest further out.
	_add_place(sim, rng, kinds, home, taken, "own")
	for i in range(int(data["places_home"][rng.randi() % data["places_home"].size()]) - 1): # luck: mostly two, now and then five
		_add_place(sim, rng, kinds, home, taken)
	_add_place(sim, rng, kinds, close, taken, "find")
	_add_place(sim, rng, kinds, close, taken, "own")
	for i in range(rng.randi_range(int(span[0]), int(span[1])) - 2):
		_add_place(sim, rng, kinds, _shuffled(outer, rng), taken)
	var far := _rng("rim places")
	for i in range(int(data["places_rim"])):
		_add_place(sim, far, kinds, _shuffled(Valley.new_sections(), far), taken)

func _add_place(sim, rng: RandomNumberGenerator, kinds: Array, sections: Array, taken: Dictionary, sort: String = "") -> void:
	for kind in kinds:
		var rule: Dictionary = data["places"][kind]
		if sort != "" and str(rule["when"]) != sort:
			continue
		for s in sections:
			if taken.has(s) or not rule["types"].has(type_of(s)):
				continue
			var cell := _free_place(sim.settlement, s, rng)
			if cell.x == 9999:
				continue
			for square in squares(s):
				taken[square] = true
			kinds.erase(kind)
			places.append({"kind": kind, "cell": cell, "seen": false, "done": false, "count": 0})
			return

## Four free cells near a corner of the section, away from everything the start needs. (9999, 0) = none.
func _free_place(town, s: Vector2i, rng: RandomNumberGenerator) -> Vector2i:
	var side: int = town.SECTION
	var last: int = side - PLACE - PLACE_GAP
	var tries := _shuffled([Vector2i(PLACE_GAP, PLACE_GAP), Vector2i(last, PLACE_GAP), Vector2i(PLACE_GAP, last), Vector2i(last, last)], rng)
	if Valley.is_home(s) and type_of(s) == "farm":
		# The side towards HQ is for the fields.
		tries.sort_custom(func(a, b): return _from_hq(town, s * side + a) > _from_hq(town, s * side + b))
	for x in range(PLACE_GAP, last + 1):
		for y in range(PLACE_GAP, last + 1):
			tries.append(Vector2i(x, y))
	for t in tries:
		var cell: Vector2i = s * side + t
		if _place_fits(town, cell):
			return cell
	return Vector2i(9999, 0)

static func _from_hq(town, cell: Vector2i) -> float:
	return centre_of(town, cell).distance_to(Vector3.ZERO)

func _place_fits(town, cell: Vector2i) -> bool:
	for x in range(PLACE):
		for y in range(PLACE):
			var c := cell + Vector2i(x, y)
			if not town.valid_cell(c) or town.reserved.has(c) or town.occupied.has(c) or town.nav.is_point_solid(town.nav_id(town.cell_center(c))):
				return false
	var at := centre_of(town, cell)
	for p in town.all_goals() + load("res://scripts/systems/threats.gd").CANDIDATES:
		if Vector2(p.x - at.x, p.z - at.z).length() < KEEP_OFF:
			return false
	return true

static func centre_of(town, cell: Vector2i) -> Vector3:
	var a: Vector3 = town.cell_center(cell)
	var b: Vector3 = town.cell_center(cell + Vector2i(PLACE - 1, PLACE - 1))
	return (a + b) * 0.5

# --- one land, two squares --------------------------------------------------------------------------------
## ONE LAND WITH A LOT OF SPACE (owner, 2026-12-27: "you are giving me two lands, not a lot of one land"): most lands are two
## squares with one name, one kind, one trait and one job. In the record both squares hold the same region, so nothing
## else has to be saved. Squares with a village or the pass stay by themselves, and so does what is left over. A nest in one half has to be cleared for
## the whole land; two nests are never in one land.
const STEPS := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]

## The squares of the land `s` lies in, `s` first.
func squares(s: Vector2i) -> Array:
	var out: Array = [s]
	var id: String = regions.get(s, "")
	if id != "":
		for d in STEPS:
			if regions.get(s + d, "") == id:
				out.append(s + d)
	return out

## May these two be one land? They lie in the same belt, so the price, the danger and what grows there are the same.
static func same_belt(a: Vector2i, b: Vector2i) -> bool:
	return Valley.valid_section(a) and Valley.valid_section(b) and Valley.depth(a) == Valley.depth(b) and Valley.is_home(a) == Valley.is_home(b) and Valley.is_old(a) == Valley.is_old(b)

## `b` becomes part of the land of `a`. A new dictionary, so that every figure kept for the old one is worked out anew.
func join(a: Vector2i, b: Vector2i) -> void:
	regions = regions.duplicate()
	regions[b] = regions[a]

## Pairs up the squares of a new run. Woods with woods first, then with open land, which is swallowed: more room to build.
## The last land of its kind in a belt, a good one beside HQ and stony ground are never swallowed.
func _join(alone: Dictionary, nests: Dictionary) -> void:
	var rng := _rng("join")
	var free := {}
	var left := {} # belt -> kind or tag -> how many lands
	for s in _shuffled(Valley.all_sections(), rng):
		if s == HQ or s == pass_at():
			continue
		for key in _kinds(s):
			left[key] = int(left.get(key, 0)) + 1
		if not alone.has(s):
			free[s] = true
	while not free.is_empty():
		# The one with the fewest neighbours to go with is next, so few are left over.
		var s := Vector2i(99, 99)
		var least := 9
		for at in free:
			var many := STEPS.filter(func(d): return free.has(at + d) and same_belt(at, at + d) and not (nests.has(at) and nests.has(at + d))).size()
			if many < least:
				least = many
				s = at
		free.erase(s)
		var best := {}
		for d in STEPS:
			var other: Vector2i = s + d
			if not free.has(other) or not same_belt(s, other) or (nests.has(s) and nests.has(other)):
				continue
			for pair in [[s, other], [other, s]]:
				var worth := _worth(pair[0], pair[1], left)
				if worth > 0 and (best.is_empty() or worth > best["worth"]):
					best = {"worth": worth, "stays": pair[0], "goes": pair[1], "other": other}
		if best.is_empty():
			continue
		for key in _kinds(best["goes"]):
			left[key] -= 1
		join(best["stays"], best["goes"])
		free.erase(best["other"])

func _kinds(s: Vector2i) -> Array:
	var belt := [Valley.is_home(s), Valley.is_old(s)]
	return [belt + [type_of(s)]] + region(s).get("tags", []).map(func(tag): return belt + [tag])

## How well `goes` becomes part of `stays`: 0 = not at all.
func _worth(stays: Vector2i, goes: Vector2i, left: Dictionary) -> int:
	if (type_of(stays) == "farm" and NO_FIELDS.has(goes) and Valley.is_home(goes)) or (Valley.is_home(goes) and region(goes).has("bonus") and type_of(goes) != "farm"):
		return 0
	if _kinds(goes).any(func(key): return int(left[key]) <= (2 if str(key.back()) in ["forest", "scrap", "farm", "open"] and not Valley.is_home(goes) else 1)):
		return 0
	var a := type_of(stays)
	var b := type_of(goes)
	return 3 if a == b else (2 if b == "open" else 1)

# --- what a section is ----------------------------------------------------------------------------------
const PASS_INFO := {"name": "The pass", "type": "open", "text": "The way out of the valley"}
const PASS_HOME := {"name": "The pass", "type": "open", "text": "The way home"}
func pass_at() -> Vector2i:
	return Valley.PASS if city == "" else Vector2i(int(city_rules()["pass"][0]), int(city_rules()["pass"][1]))

func region(s: Vector2i) -> Dictionary:
	if s == pass_at():
		return PASS_INFO if city == "" else PASS_HOME
	if number > 0:
		return _defs.get(regions.get(s, ""), {})
	if FIRST.has(s):
		return FIRST[s]
	return {"name": Valley.OUTER[s][0], "type": Valley.OUTER[s][1], "text": Valley.OUTER[s][2]} if Valley.OUTER.has(s) else {}

## [name, what it offers].
func info(s: Vector2i) -> Array:
	if s == HQ:
		return HQ_INFO if city == "" else [city_rules()["hq"], city_rules()["about"]]
	var r := region(s)
	return [r["name"], r.get("text", str(trait_of(s).get("text", "")))] if not r.is_empty() else ["Unknown", ""]

## "forest", "scrap", "farm" or "open" ("open" for HQ, "" outside the valley).
func type_of(s: Vector2i) -> String:
	return "open" if s == HQ else str(region(s).get("type", ""))

## Trees, scrap piles and bushes a section starts with.
func mix(s: Vector2i) -> Dictionary:
	if s == HQ or s == pass_at():
		return {}
	if city != "" and not Valley.is_home(s):
		return city_rules()["mix"][type_of(s)]
	if not Valley.is_home(s):
		return Valley.MIX_NEW.get(type_of(s), Valley.MIX[type_of(s)]) if not Valley.is_old(s) else Valley.MIX[type_of(s)]
	var r := region(s)
	return {"wood": int(r.get("wood", 0)), "scrap": int(r.get("scrap", 0)), "food": int(r.get("food", 0))}

## How many of them stand beside HQ wherever they fell: something is in reach whatever land lies there.
func beside(kind: String, many: int) -> int:
	return many if city == "" else int(city_rules()["beside"].get(kind, 0))

## The home sections of a type, in map order: new trees and scrap piles turn up there.
func home_sections(type: String) -> Array:
	var out: Array = (BESIDE_HQ + CORNERS).filter(func(s): return type_of(s) == type)
	out.sort()
	return out

## Cells of a section where berry bushes may grow. On home farmland they keep to the half away from HQ: the half next
## to town stays free for farms and herb gardens.
func bush_area(s: Vector2i, side: int) -> Rect2i:
	var area := Rect2i(0, 0, side, side)
	if not Valley.is_home(s) or type_of(s) != "farm":
		return area
	var way := s - HQ
	if way.x != 0:
		return Rect2i(0 if way.x < 0 else side / 2, 0, side / 2, side)
	return Rect2i(0, 0 if way.y < 0 else side / 2, side, side / 2)

## The sections a building may need: "farmland", "meadow", "hills" (buildings.json "regions").
func tagged(tag: String) -> Array:
	var out: Array = []
	if number == 0:
		for pair in _first_tags.get(tag, []):
			out.append(Vector2i(int(pair[0]), int(pair[1])))
		return out
	for s in regions:
		if region(s).get("tags", []).has(tag) or (city != "" and str(trait_of(s).get("tag", "")) == tag):
			out.append(s)
	for p in places:
		var s := section_of(p)
		if data["places"][p["kind"]].get("tag", "") == tag and not out.has(s):
			out.append(s)
	return out

# --- the job of a land ----------------------------------------------------------------------------------
func has_jobs() -> bool:
	return number != 0

func job_of(s: Vector2i) -> String:
	return str(jobs.get(s, ""))

func _job(s: Vector2i) -> Dictionary:
	return data["jobs"][jobs[s]] if jobs.has(s) else {}

## What this land is best for: its good where there is one to bring in.
func best_job(s: Vector2i) -> String:
	var own := trait_of(s)
	if own.has("reach"):
		return "guard"
	if own.has("store") or region(s).has("store"):
		return "stores"
	return "work" if type_of(s) != "open" or not region(s).get("tags", []).is_empty() else "homes"

## What comes with the land for a job, the first of these that fits there.
func brings(job: String, s: Vector2i) -> Array:
	var lists: Dictionary = data["jobs"][job]["brings"]
	return lists.get(type_of(s), lists.get("any", []))

func level_of(s: Vector2i) -> int:
	return int(levels.get(s, 0))

func raise_level(s: Vector2i, all: Array) -> void:
	var to := level_of(s) + 1
	for q in all:
		levels[q] = to

## A figure of the job with what the levels add to it.
func job_figure(s: Vector2i, what: String, plain: float) -> float:
	return _of_job(s, what, plain)

func _of_job(s: Vector2i, what: String, plain: float) -> float:
	var job := _job(s)
	return float(job[what]) + float(job.get("more", {}).get(what, 0.0)) * level_of(s) if job.has(what) else plain

const LEAST_SHARE := 0.4
func cheapen(s: Vector2i, share: float) -> void:
	for q in squares(s):
		shares[q] = maxf(LEAST_SHARE, price_share(q) * share)

func price_share(s: Vector2i) -> float:
	return float(shares.get(s, 1.0))

func store_share(s: Vector2i) -> float:
	return 1.0 + _of_job(s, "store", 0.0)

func more_beds(s: Vector2i) -> int:
	return int(_of_job(s, "beds", 0.0))

## The building of its job, once: called right after the claim. Returns its kind ("" = no room for any).
func bring(sim, s: Vector2i) -> String:
	if not jobs.has(s):
		return ""
	for kind in brings(jobs[s], s):
		for square in squares(s) if sim.settlement.has_blueprint(kind) else []:
			if sim.settlement.owned.has(square) and _build_free(sim, kind, square * 8 + Vector2i(3, 3)).x != 9999:
				return kind
	return ""

func extra_store(s: Vector2i) -> int:
	return int(region(s).get("store", trait_of(s).get("store", 0))) if s != HQ else 0

# --- the special places ---------------------------------------------------------------------------------
static func section_of(p: Dictionary) -> Vector2i:
	return Vector2i(floori(float(p["cell"].x) / 8.0), floori(float(p["cell"].y) / 8.0))

func rule(p: Dictionary) -> Dictionary:
	return data["places"][p["kind"]]

## The special place of the land this square belongs to.
func place_at(s: Vector2i) -> Dictionary:
	if places.is_empty():
		return {}
	var all := squares(s)
	for p in places:
		if all.has(section_of(p)):
			return p
	return {}

func spot(town, p: Dictionary) -> Vector3:
	return centre_of(town, p["cell"])

## Does a special place stand on this cell? The old watchtower makes room for the real one.
func covers(cell: Vector2i) -> bool:
	for p in places:
		if not _gone(p) and Rect2i(p["cell"], Vector2i(PLACE, PLACE)).has_point(cell):
			return true
	return false

## A find is a mark on the map until it is taken; what works for you stays one.
func on_map(town, p: Dictionary) -> bool:
	return town.is_revealed(section_of(p)) and not _gone(p) and (str(rule(p)["when"]) == "own" or not p["done"] or int(p["count"]) > 0)

func _gone(p: Dictionary) -> bool:
	return rule(p).has("building") and bool(p["done"])

## Cells nothing can be built on. Those of the watchtower stay free: its section is not yours before it is claimed,
## and then the tower comes there.
func blocked_cells() -> Array:
	var out: Array = []
	for p in places:
		if rule(p).has("building"):
			continue
		for x in range(PLACE):
			for y in range(PLACE):
				out.append(p["cell"] + Vector2i(x, y))
	return out

func _owned(key: String, town) -> Dictionary:
	for p in places:
		if rule(p).has(key) and str(rule(p)["when"]) == "own" and town.owned.has(section_of(p)):
			return p
	return {}

## What a land is good for (owner, 2026-12-23: "rethink and polish the different lands"; "this is how a land bonus or
## a skill can matter as well"). Its type: people bring its good in faster with every such land you own, and the
## machines that like it work a quarter faster there; what brings in the land's own good works half as fast again. And one thing of its own, its trait (data/land.json "traits").
const HOME_OF := {"forest": ["lumber_yard", "sawmill", "kiln"], "scrap": ["scrap_yard", "smelter", "ammo_bench", "gunsmith"], "farm": ["farm", "herb_garden", "flax_field"], "open": ["quarry", "sulphur_pit", "powder_mill", "salt_pan", "fish_house", "workshop", "electronics_lab", "loom"]}
const HOME_WORK := 1.25
const YARDS := ["lumber_yard", "scrap_yard", "farm", "sulphur_pit", "salt_pan"]
const YARD_WORK := 1.5
## Every land of its kind you own speeds up gathering of its good, up to a limit.
const LAND_GOOD := {"forest": "wood", "scrap": "scrap", "farm": "food"}
const LAND_STEP := 0.25
const LAND_MOST := 1.0

## The one thing of its own a land has ({} = none, or land 0).
func trait_of(s: Vector2i) -> Dictionary:
	return data.get("traits", {}).get(region(s).get("trait", ""), {}) if s != HQ else {}

## How much more a tree, pile or bush holds here. The rim is what the danger is for: two or three times as much.
func units_factor(s: Vector2i) -> int:
	return int(trait_of(s).get("units", 1)) * rich(s)

static func rich(s: Vector2i) -> int:
	return maxi(1, Valley.depth(s))

## How much sooner things grow back here. `sooner`: everywhere (Quick fingers 3).
var sooner := 1.0
func regrow_factor(s: Vector2i) -> float:
	return sooner * float(trait_of(s).get("regrow", 1.0)) * _of_job(s, "regrow", 1.0) * (float(data["rim_regrow"]) if Valley.is_rim(s) else 1.0)

## How much harder a tower hits here.
func hit_factor(anchor: Vector2i) -> float:
	return _of_job(Vector2i(floori(float(anchor.x) / 8.0), floori(float(anchor.y) / 8.0)), "hit", 1.0) if not levels.is_empty() else 1.0

## How much further a tower shoots here.
const MOST_REACH := 1.6
func reach_factor(anchor: Vector2i) -> float:
	var s := Vector2i(floori(float(anchor.x) / 8.0), floori(float(anchor.y) / 8.0))
	return float(trait_of(s).get("reach", 1.0)) * minf(MOST_REACH, _of_job(s, "reach", 1.0))

func at_home(kind: String, s: Vector2i) -> bool:
	return s != HQ and HOME_OF.get(type_of(s), []).has(kind)

## How much faster a machine works on the ground it likes.
static func home_work(kind: String) -> float:
	return YARD_WORK if YARDS.has(kind) else HOME_WORK

## 1.0 and more: how much faster a good is gathered for the lands owned.
## Kept until a land is claimed or this land changes: every person asks in every step.
var _bonus := {}
var _bonus_of := []
func gather_bonus(role: String, owned: Dictionary) -> float:
	if _bonus_of.is_empty() or _bonus_of[0] != owned.size() or _bonus_of[1] != number or _bonus_of[2] != city or not is_same(_bonus_of[3], regions) or not is_same(_bonus_of[4], owned) or _bonus_of[5] != regions.size():
		_bonus_of = [owned.size(), number, city, regions, owned, regions.size()]
		_bonus = {}
	if not _bonus.has(role):
		_bonus[role] = _gather_bonus(role, owned)
	return _bonus[role]

func _gather_bonus(role: String, owned: Dictionary) -> float:
	var types: Array = LAND_GOOD.keys().filter(func(type): return LAND_GOOD[type] == role)
	return 1.0 + minf(LAND_MOST, LAND_STEP * lands_of(types, owned)) + minf(NEXT_MOST, NEXT_STEP * pairs_of(types, owned))

## NEIGHBOURS (owner, 2026-12-28): two lands of one kind that touch help each other. How often that is so among yours.
const NEXT_STEP := 0.1
const NEXT_MOST := 1.0
func pairs_of(types: Array, owned: Dictionary) -> int:
	if number == 0:
		return 0
	var seen := {}
	for s in owned:
		if s == HQ or not types.has(type_of(s)):
			continue
		for d in [Vector2i.RIGHT, Vector2i.DOWN]:
			var q: Vector2i = s + d
			if q == HQ or not owned.has(q) or type_of(q) != type_of(s) or squares(s).has(q):
				continue
			var a: Vector2i = squares(s).min()
			var b: Vector2i = squares(q).min()
			seen[[a, b] if a < b else [b, a]] = true
	return seen.size()

## How many lands of yours of the same kind touch this one.
func beside_same(s: Vector2i, owned: Dictionary) -> int:
	var seen := {}
	for q in squares(s):
		for d in STEPS:
			if q + d != HQ and owned.has(q + d) and not squares(s).has(q + d) and type_of(q + d) == type_of(s):
				seen[squares(q + d).min()] = true
	return seen.size()

## How many lands of these kinds are among the squares owned: a land of two squares is one.
func lands_of(types: Array, owned: Dictionary) -> int:
	var many := 0
	var seen := {}
	for s in owned:
		if s == HQ or not types.has(type_of(s)):
			continue
		var id: Variant = regions.get(s, s)
		many += 0 if seen.has(id) else 1
		seen[id] = true
	return many

## A machine on its good ground: 1.3 = 30% faster.
## Kept for each machine: the land and its special places stay what they are for a whole run.
var _work := {}
var _work_of := []
func work_factor(kind: String, anchor: Vector2i) -> float:
	ground()
	var key := [kind, anchor]
	if not _work.has(key):
		_work[key] = _work_factor(kind, anchor)
	return _work[key]

## A number that goes up when what the land does for machines has changed.
var _grounds := 0
func ground() -> int:
	if _work_of.is_empty() or not is_same(_work_of[0], places) or not is_same(_work_of[1], regions) or _work_of[2] != [places.size(), regions.size(), number, jobs.hash(), levels.hash()]:
		_work_of = [places, regions, [places.size(), regions.size(), number, jobs.hash(), levels.hash()]]
		_work = {}
		_grounds += 1
	return _grounds

func _work_factor(kind: String, anchor: Vector2i) -> float:
	var s := Vector2i(floori(float(anchor.x) / 8.0), floori(float(anchor.y) / 8.0))
	var out := (home_work(kind) if at_home(kind, s) else 1.0) * _of_job(s, "faster", 1.0)
	if trait_of(s).get("kinds", []).has(kind):
		out *= float(trait_of(s)["faster"])
	var p := place_at(s)
	return out * float(rule(p)["faster"]) if not p.is_empty() and rule(p).get("kinds", []).has(kind) else out

## Wide ground and Old foundations: what a building in this section costs, as a share.
## `role`: the job of the land makes homes or towers cheaper.
func building_share(s: Vector2i, role: String = "") -> float:
	var p := place_at(s)
	var job := float(_job(s).get("price", 1.0)) if job_of(s) == {"house": "homes", "defence": "guard"}.get(role, "-") else 1.0
	return job * float(trait_of(s).get("price", 1.0)) * (float(rule(p)["price"]) if not p.is_empty() and p["kind"] == "foundations" else 1.0)

## The soldiers' camp: goods and coins of a Guard, as a share.
func guard_share(town) -> float:
	var p := _owned("guard", town)
	return float(rule(p)["price"]) if not p.is_empty() else 1.0

## Crossroads: what villages pay for their orders, as a share.
func order_share(town) -> float:
	var p := _owned("pays", town)
	return float(rule(p)["pays"]) if not p.is_empty() else 1.0

## Metal between the scrap, herbs under the bushes: some of what is gathered on such a land of yours brings one more.
## In the rim now and then something better lies between: metal, steel or parts.
func _find(sim, at: Vector3, units: int) -> void:
	var s := Valley.section_at(at)
	if not sim.settlement.owned.has(s):
		return
	var t := trait_of(s)
	if t.has("find"):
		_find_one(sim, at, units, str(t["find"]), float(t["chance"]), 0)
	if Valley.is_rim(s):
		var finds: Dictionary = data["rim_finds"][type_of(s)]
		for i in finds.size():
			_find_one(sim, at, units, str(finds.keys()[i]), float(finds.values()[i]), i + 1)

func _find_one(sim, at: Vector3, units: int, good: String, chance: float, which: int) -> void:
	var many := 0
	for i in units:
		var roll := [sim.seed_value, sim.clock.ticks, roundi(at.x * 10.0), roundi(at.z * 10.0), i]
		if absi(hash(roll if which == 0 else roll + [which])) % 1000 < int(chance * 1000.0):
			many += 1
	var got: int = sim.inventory.receive_worker(good, many) if many > 0 else 0
	if got > 0:
		sim.facts.count_found(good, got)
		sim.emit_event({"type": "place_gave", "good": good, "amount": got, "position": at})

## Somebody gathered here: a metal vein pays for every so many units, as soon as a store has room for it.
func gathered(sim, at: Vector3, units: int) -> void:
	if units <= 0:
		return
	_find(sim, at, units)
	if places.is_empty():
		return
	var p := place_at(Valley.section_at(at))
	if p.is_empty() or not rule(p).has("every") or not sim.settlement.owned.has(section_of(p)):
		return
	var every := int(rule(p)["every"])
	p["count"] = mini(int(p["count"]) + units, every * 20)
	var good := str(rule(p)["good"])
	var got: int = sim.inventory.receive_worker(good, int(p["count"]) / every)
	if got > 0:
		p["count"] = int(p["count"]) - got * every
		sim.facts.count_found(good, got)
		sim.emit_event({"type": "place_gave", "good": good, "amount": got, "position": at})

# --- finding them ---------------------------------------------------------------------------------------
func step(sim) -> void:
	if number == 0:
		return
	if not arrived:
		_arrive(sim)
	if sim.clock.ticks % 5 != 0:
		return
	var town = sim.settlement
	for p in places:
		var s := section_of(p)
		if (p["seen"] and p["done"] and int(p["count"]) == 0) or not town.is_revealed(s):
			continue
		var at := spot(town, p)
		var d := Vector2(sim.hero.position.x - at.x, sim.hero.position.z - at.z).length()
		if not p["seen"] and d <= float(data["seen_at"]):
			p["seen"] = true
			sim.emit_event({"type": "place_seen", "kind": p["kind"], "name": rule(p)["name"], "land": info(s)[0], "position": at})
		if str(rule(p)["when"]) == "own":
			if town.owned.has(s) and not p["done"]:
				_hand_over(sim, p, at)
		elif d <= float(data["found_at"]) and not sim.combat_active:
			_open(sim, p, at)

## A squad stands at a find (sim_squads): it opens it as the hero does. False: there was nothing to take.
func open_at(sim, s: Vector2i) -> bool:
	var p := place_at(s)
	if p.is_empty() or str(rule(p)["when"]) != "find" or p["done"]:
		return false
	p["seen"] = true
	_open(sim, p, spot(sim.settlement, p))
	return p["done"]

## What comes with the land once, when it is yours.
func _hand_over(sim, p: Dictionary, at: Vector3) -> void:
	var r := rule(p)
	if r.has("building"):
		var cell := _build_free(sim, str(r["building"]), p["cell"])
		if cell.x == 9999:
			return
		p["done"] = true
		sim.emit_event({"type": "place_paid", "kind": p["kind"], "name": r["name"], "building": r["building"], "position": at})
	elif r.has("guard"):
		if sim.guards.own().size() >= int(sim.guards.cfg["guard_cap"]) or sim.gear.items.size() >= sim.gear.MOST:
			return # there is no room yet: he waits
		p["done"] = true
		var g = sim.guards.add(str(r["guard"]))
		g.position = sim.settlement.open_point_near(at)
		sim.emit_event({"type": "place_paid", "kind": p["kind"], "name": r["name"], "guard": g.title, "position": at})
	else:
		p["done"] = true
		sim.emit_event({"type": "place_paid", "kind": p["kind"], "name": r["name"], "position": at})

## The tower stands where it always stood, or on the nearest free cell of that land when something is in the way.
func _build_free(sim, kind: String, cell: Vector2i) -> Vector2i:
	var town = sim.settlement
	var s := Vector2i(floori(float(cell.x) / 8.0), floori(float(cell.y) / 8.0))
	var cells: Array = []
	for x in range(8):
		for y in range(8):
			cells.append(s * 8 + Vector2i(x, y))
	cells.sort_custom(func(a, b): return a.distance_squared_to(cell) < b.distance_squared_to(cell) if a.distance_squared_to(cell) != b.distance_squared_to(cell) else a < b)
	for c in cells:
		if town.give_building(kind, c, sim.actor_points()):
			sim.rest.step_aside(sim)
			return c
	return Vector2i(9999, 0)

## A find is opened once. Goods that find no room wait in the cache (sim_nests.give); rounds that find none stay there.
func _open(sim, p: Dictionary, at: Vector3) -> void:
	var r := rule(p)
	var out := {"type": "place_paid", "kind": p["kind"], "name": r["name"], "position": at, "goods": {}, "coins": 0, "item": "", "ammo": 0}
	if not p["done"]:
		if r.has("items") and sim.gear.items.size() >= sim.gear.MOST:
			return
		p["done"] = true
		p["count"] = int(r.get("ammo", 0))
		out["goods"] = _give(sim, r.get("goods", {}))
		out["coins"] = int(r.get("coins", 0))
		sim.neighbors.coins += out["coins"]
		if r.has("items"):
			var list: Array = r["items"]
			out["item"] = _give_item(sim, str(list[posmod(number, list.size())]))
	var rounds := _load_ammo(sim, int(p["count"]))
	p["count"] = int(p["count"]) - rounds
	out["ammo"] = rounds
	if not out["goods"].is_empty() or out["coins"] > 0 or out["item"] != "" or rounds > 0:
		sim.emit_event(out)

static func _give(sim, goods: Dictionary) -> Dictionary:
	var out := {}
	for good in goods:
		out[good] = int(goods[good])
	if not out.is_empty():
		sim.nests.give(out)
	return out

## A better thing than nothing goes on at once, like a bought one.
static func _give_item(sim, kind: String) -> String:
	var id: int = sim.gear.add(kind)
	var slot: String = sim.gear.slot_of(sim.gear.cfg, kind)
	if int(sim.gear.worn[slot]) == 0:
		sim.gear.worn[slot] = id
	return str(sim.gear.rule(kind)["name"])

static func _load_ammo(sim, rounds: int) -> int:
	var n := clampi(sim.strategy.locker_capacity() - int(sim.strategy.ammo_locker), 0, rounds)
	sim.strategy.ammo_locker += n
	return n

## The little you bring along, in the first moment of a new run.
func _arrive(sim) -> void:
	arrived = true
	for a in data["arrivals"]:
		if a["id"] != arrival:
			continue
		_give(sim, a.get("goods", {}))
		sim.facts.found.clear() # brought along, nobody made it: the first morning does not count it
		for kind in a.get("items", []):
			_give_item(sim, str(kind))
		_load_ammo(sim, int(a.get("ammo", 0)))
		sim.neighbors.coins += int(a.get("coins", 0))
		sim.emit_event({"type": "land_arrived", "text": a["text"]})

# --- save -----------------------------------------------------------------------------------------------
## {} for land 0: such a save has no record.
func snapshot() -> Dictionary:
	if number == 0:
		return {}
	var out := {"number": number, "regions": regions.duplicate(), "places": places.duplicate(true), "arrival": arrival, "arrived": arrived}
	if city != "":
		out["city"] = city
	if not jobs.is_empty():
		out["jobs"] = jobs.duplicate()
	if not levels.is_empty():
		out["levels"] = levels.duplicate()
	if not shares.is_empty():
		out["shares"] = shares.duplicate()
	return out

static func valid_data(record: Variant, content: Dictionary) -> bool:
	if not record is Dictionary:
		return false
	if record.is_empty():
		return true
	var rules: Dictionary = content["land"]
	if not record.get("number") is int or int(record["number"]) < 1 or not record.get("regions") is Dictionary or not record.get("places") is Array or not record.get("arrived") is bool or not record.get("arrival") is String:
		return false
	var where: Variant = record.get("city", "")
	if not where is String or (where != "" and not content["cities"]["cities"].has(where)):
		return false
	var known := {}
	for r in rules["regions"] if where == "" else content["cities"]["cities"][where]["regions"]:
		known[r["id"]] = true
	# A run from before 2026-12-23 knows only the 36 lands there were then: restore() finds the others.
	var older: bool = where == "" and record["regions"].size() == Valley.old_sections().size() - 1 and record["regions"].keys().all(func(s): return s is Vector2i and Valley.is_old(s))
	if not older and record["regions"].size() != Valley.all_sections().size() - 1:
		return false
	for s in record["regions"]:
		var id: Variant = record["regions"][s]
		if not s is Vector2i or s == HQ or not Valley.valid_section(s) or not id is String or not known.has(id) or id.get_slice("_", 0) != (("h" if Valley.is_home(s) else ("o" if Valley.is_old(s) else "r")) if where == "" else ("sh" if Valley.is_home(s) else "so")):
			return false
	if record["places"].size() > rules["places"].size():
		return false
	var work: Variant = record.get("jobs", {})
	if not work is Dictionary or not work.keys().all(func(s): return s is Vector2i and s != HQ and Valley.valid_section(s) and rules["jobs"].has(work[s])):
		return false
	for name in ["levels", "shares"]:
		var table: Variant = record.get(name, {})
		if not table is Dictionary or not table.keys().all(func(s): return s is Vector2i and Valley.valid_section(s)):
			return false
		for n in table.values():
			if not (n is int and n > 0 and n <= 1000 if name == "levels" else n is float and n >= LEAST_SHARE and n <= 1.0):
				return false
	var used := {}
	for p in record["places"]:
		if not p is Dictionary or not rules["places"].has(p.get("kind")) or not p.get("cell") is Vector2i or not p.get("seen") is bool or not p.get("done") is bool or not p.get("count") is int or int(p["count"]) < 0 or int(p["count"]) > 1000:
			return false
		var s := section_of(p)
		var at: Vector2i = p["cell"] - s * 8
		if used.has(s) or s == HQ or not Valley.valid_section(s) or at.x < PLACE_GAP or at.y < PLACE_GAP or at.x > 8 - PLACE - PLACE_GAP or at.y > 8 - PLACE - PLACE_GAP:
			return false
		used[s] = true
	return where != "" or rules["arrivals"].any(func(a): return a["id"] == record["arrival"])

func restore(record: Dictionary) -> void:
	number = int(record.get("number", 0))
	city = str(record.get("city", ""))
	regions = record.get("regions", {}).duplicate()
	places = record.get("places", []).duplicate(true)
	jobs = record.get("jobs", {}).duplicate()
	levels = record.get("levels", {}).duplicate()
	shares = record.get("shares", {}).duplicate()
	arrival = str(record.get("arrival", ""))
	arrived = bool(record.get("arrived", true))
	if number > 0 and city == "" and not regions.keys().any(func(s): return not Valley.is_old(s)):
		_make_rim(_rng("rim"))
