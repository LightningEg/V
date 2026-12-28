extends RefCounted
## TWO CITIES (owner, 2026-12-24: "I kinda wish the second city to be close to the base, maybe we can do what minecraft
## does, nothing computes if it is out of sight"). The town the hero is in is the whole running game. The other one is a
## saved town, packed into a few bytes, and a small book of its stores: every ten seconds it eats and makes what it did
## on average in its last days, in whole units, and never more than there is or fits. Nobody dies there, nothing attacks
## it, nothing is built. Whoever walks through the pass wakes it (world_cities.gd) and puts this one to sleep.
## THE CONVOY: one cart on the real road to the pass. Beyond the pass it is a few seconds and the books. It thinks by itself
## (owner, 2026-12-28): each city gives what it has above its own wants and gets what it lacks (sim_far_town.gd). A good
## can also be fixed by hand, one way or not at all.
## The town that sleeps may grow a little, from its own goods (sim_far_town.gd).
## Goods are conserved everywhere: what finds no room stays on the cart, or in the cache when a town wakes up.
## Figures and names: data/cities.json. Design: logs/18 §7 and §11.
const Ledger = preload("res://scripts/core/slice_inventory.gd")
const Rules = preload("res://scripts/core/slice_rules.gd")
const Valley = preload("res://scripts/core/valley.gd")
const Spoils = preload("res://scripts/sim/sim_spoils.gd")
const Map = preload("res://scripts/core/production_map.gd")
const Housing = preload("res://scripts/sim/sim_housing.gd")
const Far = preload("res://scripts/sim/sim_far_town.gd")
const HOME := ""
## Parts of a unit: books are kept in whole numbers.
const ONE := 1000000
const STATES := ["here", "out", "gorge", "in"]
const MOST_LOAD := 400
const MOST_BYTES := 600000
const MOST_STOCK := 1000000
const RETRY := 5.0
## The cart brings at least this many of a made good, or this part of the stores.
const FEW := 10
const FEW_PART := 40
## As in sim_gear.
const MOST_ITEMS := 60
## How far into the pass the cart goes, and where it stands at HQ.
const DEEP := 4.5
const STAND := Vector3(-3.4, 0, 3.4)
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var cfg: Dictionary = {}
## The town that sleeps: {size, bytes} (var_to_bytes, compressed). Empty until the second city is founded.
var away: Dictionary = {}
## Its stores while it sleeps, see open_books.
var books: Dictionary = {}
## Fixed by hand. City -> {good: how many stay there}: what is above goes to the other city.
var send: Dictionary = {}
## Goods the cart leaves alone, by hand.
var hold: Array = []
## The cart: {state, to (city, in the gorge), position, route, time, goods}.
var convoy: Dictionary = {}
var _revision := -1
var _made_kinds := {}
var _beat := 0.0

func configure(world) -> void:
	_world_ref = weakref(world)
	cfg = world.config["content"]["cities"]
	forget()

func forget() -> void:
	away = {}
	books = {}
	send = {}
	hold = []
	convoy = {}
	_revision = -1
	_beat = 0.0

# --- which is which -----------------------------------------------------------------------------------------
func founded() -> bool:
	return not away.is_empty()

## The city of the running game, and the other one.
func here() -> String:
	return sim.settlement.land.city

func other() -> String:
	return str(cfg["cities"].keys()[0]) if here() == HOME else HOME

func name_of(city: String) -> String:
	return "Home" if city == HOME else str(cfg["cities"][city]["name"])

# --- founding -------------------------------------------------------------------------------------------------
## Pioneers who can go: a Master only when there is nobody else.
func pioneers() -> Array:
	var masters: Array = sim.masters.masters.values() # a further Engineer of a kind may go like anybody else
	var out: Array = sim.workers.filter(func(w): return w.health_status == "healthy" and w.earned_tier == cfg["found"]["tier"])
	out.sort_custom(func(a, b):
		var ma := masters.has(a.recruit_id)
		var mb := masters.has(b.recruit_id)
		return a.recruit_id < b.recruit_id if ma == mb else mb)
	return out

## What it takes, for the card: [{icon | good, text, need, have, done}].
func needs() -> Array:
	var out := [{"icon": "skull", "text": "The pass is open", "need": 1, "have": 1 if sim.warden.is_open() else 0},
		{"icon": "users", "text": "Pioneers", "need": int(cfg["found"]["people"]), "have": pioneers().size()}]
	for good in cfg["found"]["cart"]:
		out.append({"good": good, "text": "", "need": int(cfg["found"]["cart"][good]), "have": sim.inventory.available(good)})
	return out

## Why nobody can go yet ("" when they can).
func found_problem() -> String:
	if founded() or here() != HOME:
		return "Already founded"
	if not sim.warden.is_open():
		return "The Warden bars the way"
	if sim.raids.here() or sim.combat_active:
		return "Finish the fight first"
	var people := int(cfg["found"]["people"])
	if pioneers().size() < people:
		return "Needs %d Pioneers" % people
	if sim.faction.living_count() - people < int(sim.config["recovery"]["healthy_floor"]):
		return "Too few people would stay"
	for good in cfg["found"]["cart"]:
		if sim.inventory.available(good) < int(cfg["found"]["cart"][good]):
			return "More %s needed" % Map.good_name(sim.config["content"], good).to_lower()
	return ""

## Three Pioneers and the goods go through the pass. The new town is made and checked before anybody leaves.
func found() -> Dictionary:
	var problem := found_problem()
	if problem != "":
		return {"ok": false, "reason": problem}
	var city := other()
	var crew := pioneers().slice(0, int(cfg["found"]["people"]))
	var cart := {}
	for good in cfg["found"]["cart"]:
		cart[good] = int(cfg["found"]["cart"][good])
	var fresh = _new_town(city, crew, cart)
	if fresh == null:
		return {"ok": false, "reason": "There is no way through"}
	var save = load("res://scripts/core/session_save.gd")
	var record: Dictionary = save.town_record(fresh)
	if save.decode(record, sim.config).is_empty() or not sim.inventory.transact(cart, {}):
		return {"ok": false, "reason": "There is no way through"}
	away = pack(record)
	books = open_books(fresh)
	send = {HOME: {}, city: {}}
	hold = []
	convoy = {"state": "here", "to": "", "position": _stand(), "route": [], "time": 0.0, "goods": {}}
	for w in crew:
		_leaves(w)
	sim.housing.refresh()
	sim.emit_event({"type": "city_founded", "city": city, "name": name_of(city)})
	return {"ok": true, "reason": "%s is founded" % name_of(city)}

func _new_town(city: String, crew: Array, cart: Dictionary):
	var fresh = load("res://scripts/sim/sim_world.gd").new()
	if not fresh.setup(sim.config, hash([sim.seed_value, city]) & 0x7fffffff, 1 + (hash([sim.settlement.land.number, city]) & 0xfffff), city):
		return null
	fresh.skills.restore(sim.skills.snapshot())
	fresh.spoils.restore(sim.spoils.snapshot())
	fresh.spoils.waiting = 0
	fresh.housing.settlement_tier = sim.housing.settlement_tier
	fresh.settlement.tier = sim.housing.settlement_tier
	fresh.housing.apply_hq_storage()
	for id in sim.settlement.blueprints:
		fresh.settlement.grant_blueprint(id)
	fresh.clock.restore(sim.clock.snapshot())
	fresh.difficulty = sim.difficulty
	fresh.autostaff.set_enabled(sim.autostaff.enabled)
	fresh.chores.restore(sim.chores.snapshot()) # the switches are the player's, not the town's
	fresh.faction.first_assigned = true # nobody has to be shown how to begin
	fresh.gear.items = {} # weapons come with the hero
	fresh.gear.worn = {"weapon": 0, "armour": 0, "shoes": 0}
	for i in fresh.workers.size():
		var w = fresh.workers[i]
		var from = crew[i % crew.size()]
		w.person_name = from.person_name
		w.survivor_trait = from.survivor_trait
		w.actions = from.actions.duplicate()
		w.tier = from.earned_tier
		w.earned_tier = from.earned_tier
	var stock := {}
	for good in Ledger.KINDS:
		stock[good] = int(cart.get(good, 0))
	return fresh if fresh.inventory.load_shared_stock(stock) else null

## Somebody goes for good: their place in the list is free for the next who comes.
func _leaves(w) -> void:
	var id: int = w.recruit_id
	if w.cargo > 0 and Ledger.KINDS.has(w.cargo_kind): # what they carry stays
		if w.cargo_protected > 0:
			sim.inventory.settle_move(w.cargo_kind, w.cargo_protected)
		into(sim.inventory, w.cargo_kind, w.cargo)
	elif w.cargo > 0 and w.cargo_kind == "ammo":
		sim.strategy.ammo_locker = mini(sim.strategy.locker_capacity(), sim.strategy.ammo_locker + w.cargo)
	w.cargo = 0
	w.cargo_kind = ""
	w.cargo_protected = 0
	sim.masters.leave(id)
	sim.out.leave(id)
	sim.combat._drop_work(w)
	sim.faction.health[id] = "dead"
	sim.faction.assignments[id] = "unassigned"
	w.casualty("dead")
	# Whoever gets this place next is somebody else.
	w.tier = "survivors"
	w.earned_tier = "survivors"
	w.actions = {}
	sim.housing.give_identity(w)
	sim.emit_event({"type": "person_left", "id": id})

## Goods into a town, whatever happens: what finds no room lies in the cache.
static func into(ledger, good: String, many: int) -> void:
	var left: int = many - int(ledger.receive_worker(good, many))
	if left > 0:
		ledger._cache[good] += left # as SimNests.give; cache_stock() would only move what is in the stores
		ledger.changes += 1
		ledger.cache_capacity = maxi(ledger.cache_capacity, ledger.cache_total())

# --- asleep and awake ---------------------------------------------------------------------------------------
static func pack(record: Dictionary) -> Dictionary:
	var bytes := var_to_bytes(record)
	return {"size": bytes.size(), "bytes": bytes.compress(FileAccess.COMPRESSION_ZSTD)}

## The saved town ({} when it cannot be read).
static func unpack(packed: Dictionary) -> Dictionary:
	if packed.is_empty():
		return {}
	var bytes: PackedByteArray = packed["bytes"].decompress(int(packed["size"]), FileAccess.COMPRESSION_ZSTD)
	var record: Variant = bytes_to_var(bytes) if not bytes.is_empty() else null
	return record if record is Dictionary else {}

## Why the hero cannot go to the other city now ("" when they can).
func cross_problem() -> String:
	if not founded():
		return "Nobody lives there"
	if sim.hero.down:
		return "Get up first"
	if sim.raids.here():
		return "Not during an attack"
	return "Finish the fight first" if sim.combat_active else ""

## What goes with the hero from the town they leave to the one they come to (both saved records).
static func carry(from: Dictionary, to: Dictionary) -> void:
	to["sim"] = from["sim"].duplicate(true)
	to["skills"] = from["skills"].duplicate(true)
	Spoils.carry(from, to)
	if from.has("steps"): # their gifts go with the hero too
		to["steps"] = from["steps"].duplicate(true)
	to["sound"] = from["sound"]
	if from.has("ui"):
		to["ui"] = from["ui"].duplicate(true)
	to["neighbors"]["coins"] = from["neighbors"]["coins"]
	from["neighbors"]["coins"] = 0
	var tiers: Array = load("res://scripts/core/content.gd").TIER_IDS
	to["housing"]["tier"] = tiers[maxi(tiers.find(from["housing"]["tier"]), tiers.find(to["housing"]["tier"]))]
	for id in from["blueprints"]:
		if not to["blueprints"].has(id):
			to["blueprints"].append(id)
	# The backpack and what is in it. Ammo in the town's locker and spare bags stay where they are.
	for key in ["unlocked", "bag", "weapon", "armored", "magazine", "reserve", "hero_pack", "traits"]:
		to["gear"][key] = from["gear"][key]
	to["gear"]["leaves"] = from["gear"].get("leaves", [])
	to["gear"]["fetch"] = {}
	from["gear"]["fetch"] = {}
	for good in Ledger.KINDS:
		to["ledger"]["cargo"][good] = int(to["ledger"]["cargo"].get(good, 0)) + int(from["ledger"]["cargo"][good])
		from["ledger"]["cargo"][good] = 0
	# The switches are the player's, not the town's.
	if from.has("chores"):
		to["chores"] = from["chores"].duplicate(true)
		to["chores"].erase("wish")
	else:
		to.erase("chores")
	from["gear"]["magazine"] = 0
	from["gear"]["reserve"] = 0
	_carry_items(from, to)

## Weapons, armour and shoes: everything no Guard has in hand.
static func _carry_items(from: Dictionary, to: Dictionary) -> void:
	var stays := {}
	for g in from["guards"]["units"]:
		stays[int(g["gun"])] = true
	var next := maxi(int(from["items"]["next"]), int(to["items"]["next"]))
	var kept: Dictionary = to["items"]["items"]
	var worn := {"weapon": 0, "armour": 0, "shoes": 0}
	var leaves: Dictionary = from["items"]["items"]
	var on: Array = from["items"]["worn"].values()
	var ids: Array = leaves.keys()
	ids.sort_custom(func(a, b): return a < b if on.has(a) == on.has(b) else on.has(a)) # what he wears first
	for id in ids:
		if stays.has(id) or kept.size() >= MOST_ITEMS: # what is too much waits there
			continue
		kept[next] = leaves[id]
		for slot in worn:
			if int(from["items"]["worn"][slot]) == id:
				worn[slot] = next
		leaves.erase(id)
		next += 1
	to["items"] = {"items": kept, "worn": worn, "next": next}
	from["items"]["worn"] = {"weapon": 0, "armour": 0, "shoes": 0}

# --- the books of the town that sleeps -------------------------------------------------------------------------
## What a town has, makes and eats, at the moment it goes to sleep.
func open_books(town) -> Dictionary:
	var ledger = town.inventory
	var out := {"stock": {}, "floor": {}, "room": int(ledger.storage_capacity), "limits": {}, "eats": {}, "owed": {}, "makes": []}
	for good in Ledger.KINDS:
		out["stock"][good] = int(ledger.stock_of(good))
		out["floor"][good] = int(ledger.stock_of(good)) - int(ledger.available(good))
	var clock: Dictionary = town.config["clock"]
	var day := float(clock["day_seconds"])
	var share := float(cfg["books"]["every"]) / day
	for good in Ledger.KINDS:
		var eaten: float = town.job_board.home_use(good)
		if eaten > 0.0:
			out["eats"][good] = roundi(eaten * share * ONE)
			out["owed"][good] = 0
	# Which recipes bring a good, and how much of it their machines could make in a day at most.
	var ways := {}
	for id in town.station_ids():
		var st = town.stations[id]
		if st.paused:
			continue
		var most: float = day / maxf(0.1, float(st.batch_seconds())) * (float(st.own_rate()) + float(st.spots) * float(st.hands)) * float(town.run_factor(st))
		for good in st.recipe_out:
			if not ways.has(good):
				ways[good] = {}
			if not ways[good].has(st.recipe_id):
				ways[good][st.recipe_id] = {"in": st.recipe_in.duplicate(), "out": st.recipe_out.duplicate(), "most": 0.0, "kind": st.kind, "id": st.recipe_id}
			ways[good][st.recipe_id]["most"] += most
	for good in ["wood", "scrap", "food"]: # by hand
		var hands: int = town.workers.filter(func(w): return w.health_status == "healthy" and w.work_kind() == good).size()
		if hands > 0:
			if not ways.has(good):
				ways[good] = {}
			ways[good]["by hand"] = {"in": {}, "out": {good: 1}, "most": float(hands) * day / float(town.config["workers"]["work_seconds"])}
	var raw: Array = []
	var made: Array = []
	for good in Ledger.KINDS:
		if not ways.has(good):
			continue
		var a_day: float = town.facts._average("made", good, int(cfg["books"]["days"]))
		var all := 0.0
		for id in ways[good]:
			all += float(ways[good][id]["most"]) * float(ways[good][id]["out"][good])
		if a_day <= 0.0 or all <= 0.0:
			continue
		for id in ways[good]:
			var row: Dictionary = ways[good][id]
			var rate := roundi(minf(a_day / all, 1.0) * float(row["most"]) * share * ONE)
			if rate > 0:
				var line := {"in": row["in"], "out": row["out"], "rate": rate, "got": 0}
				if row.has("kind"): # so that a better machine, or more people, make more of it
					line["kind"] = row["kind"]
					line["id"] = row["id"]
					line["top"] = roundi(float(row["most"]) * share * ONE)
				(raw if row["in"].is_empty() else made).append(line)
		var limit: int = town.job_board.effective_limit(good)
		if limit >= 0:
			out["limits"][good] = limit
	out["makes"] = raw + made
	out["wants"] = Far.wants(town, _enough(out["room"]), true)
	out["grow"] = Far.open(town, share)
	return out

## The most of one good the cart brings: it fills nobody's store with one thing.
func _enough(store: int) -> int:
	return maxi(int(cfg["convoy"]["enough"]), store / int(cfg["convoy"]["share"]))

# --- the town that sleeps grows -----------------------------------------------------------------------------------
func far_grows() -> bool:
	return books.has("grow") and sim.chores.does("grow")

func _rules() -> Dictionary:
	return {"most": sim.chores.most, "leave": sim.chores.leave, "a_day": roundi(float(sim.config["clock"]["day_seconds"]) / float(cfg["books"]["every"])), "worth": sim.skills.worth, "brings": _can_bring}

## Could the cart bring this good from here?
func _can_bring(good: String) -> bool:
	return not hold.has(good) and not send[other()].has(good) and (sim.inventory.stock_of(good) > 0 or sim.grow._made_here(good))

## How the other city does, in one line.
func far_line() -> String:
	if not founded() or not books.has("grow"):
		return ""
	var people: int = books["grow"]["people"]
	var line := "%s: %d people" % [name_of(other()), people]
	if not sim.chores.does("grow"):
		return line
	var next := Far.plan(books, _rules())
	if next["do"] == "raise":
		var kind: String = next["kind"]
		var what: String = "Houses" if kind == "house" else str(sim.settlement.spec(kind).get("name", kind))
		next["line"] = "%s %s of level %d" % ["Soon" if next["ok"] else "Saves up for", what, int(books["grow"]["kinds"][kind]["level"]) + 1]
	return line if next["line"] == "" else "%s. %s" % [line, next["line"]]

func free_in(book: Dictionary, good: String) -> int:
	return maxi(0, int(book["stock"][good]) - int(book["floor"][good]))

static func room_in(book: Dictionary) -> int:
	var total := 0
	for good in book["stock"]:
		total += int(book["stock"][good])
	return maxi(0, int(book["room"]) - total)

## Ten seconds in the town that sleeps.
func _turn_page() -> void:
	for good in books["eats"]:
		var owed: int = int(books["owed"][good]) + int(books["eats"][good])
		var due := owed / ONE
		var eaten := mini(due, free_in(books, good)) # what is not there is not eaten
		books["stock"][good] -= eaten
		books["owed"][good] = owed - due * ONE
		if eaten < due and good in Housing.FISH_FILLS and free_in(books, Housing.FISH) > 0: # but salted fish is, one for three
			var fish := mini((due - eaten) / Housing.FISH_WORTH, free_in(books, Housing.FISH))
			books["stock"][Housing.FISH] -= fish
			books["owed"][good] += maxi(0, due - eaten - fish * Housing.FISH_WORTH) % Housing.FISH_WORTH * ONE
	var room := room_in(books)
	for row in books["makes"]:
		row["got"] += int(row["rate"])
		var due: int = int(row["got"]) / ONE
		if due < 1:
			continue
		var batches := due
		var grows := 0
		for good in row["in"]:
			batches = mini(batches, free_in(books, good) / int(row["in"][good]))
			grows -= int(row["in"][good])
		for good in row["out"]:
			grows += int(row["out"][good])
			if books["limits"].has(good):
				batches = mini(batches, maxi(0, int(books["limits"][good]) - int(books["stock"][good])) / int(row["out"][good]))
		if grows > 0:
			batches = mini(batches, room / grows)
		for good in row["in"]:
			books["stock"][good] -= batches * int(row["in"][good])
		for good in row["out"]:
			books["stock"][good] += batches * int(row["out"][good])
		room -= batches * grows
		row["got"] = mini(int(row["got"]) - batches * ONE, ONE) # work that cannot be done is not saved up
	if far_grows():
		Far.turn(books, _rules())

## The town wakes: its ledger gets what the books say.
static func close_books(book: Dictionary, ledger) -> void:
	for good in Ledger.KINDS:
		var less: int = int(ledger.stock_of(good)) - int(book["stock"][good])
		if less > 0:
			ledger._take(good, less)
	for good in Ledger.KINDS:
		var more: int = int(book["stock"][good]) - int(ledger.stock_of(good))
		if more > 0:
			into(ledger, good, more)

# --- a step ---------------------------------------------------------------------------------------------------
func step(delta: float) -> void:
	if away.is_empty():
		return
	_beat += delta
	if _beat >= float(cfg["books"]["every"]):
		_beat -= float(cfg["books"]["every"])
		_turn_page()
	_step_convoy(delta)

# --- the convoy ------------------------------------------------------------------------------------------------
## Every level of the best Trading post at home makes the wagon bigger (owner, 2026-12-27: "wagon slow").
func load_most() -> int:
	return mini(MOST_LOAD, int(cfg["convoy"]["load"]) + int(cfg["convoy"].get("load_level", 0)) * _post_level() + int(sim.skills.power("p_cart")))

## Seen from the other city it is what the wagon last left home with.
func _post_level() -> int:
	if here() != HOME:
		return int(convoy.get("post", 0))
	var best := 0
	for b in sim.settlement.buildings:
		if b["kind"] == "trading_post":
			best = maxi(best, int(b.get("level", 1)))
	convoy["post"] = best
	return best

func _on_cart() -> int:
	var total := 0
	for good in convoy["goods"]:
		total += int(convoy["goods"][good])
	return total

func _stand() -> Vector3:
	return sim.settlement.open_point_near(STAND)

## Where the road leaves the land.
func edge() -> Vector3:
	var s: Vector2i = sim.settlement.land.pass_at()
	var center := Valley.section_center(s)
	return sim.settlement.open_point_near(center + Vector3(0, 0, DEEP if center.z > 0.0 else -DEEP))

## How many of each good a city should have (asleep: from its books).
func wants_of(city: String) -> Dictionary:
	if city == here():
		return Far.wants(sim, _enough(sim.inventory.storage_capacity), false)
	var out: Dictionary = books["wants"].duplicate() if books.has("wants") else _old_wants()
	if far_grows():
		var saves := Far.saves(books, Far.plan(books, _rules()), _rules())
		for good in saves:
			out[good] = maxi(int(out.get(good, 0)), int(saves[good]))
	return out

## Books from before the cart thought by itself: three days of what homes eat.
func _old_wants() -> Dictionary:
	var out := {}
	for good in books["eats"]:
		out[good] = ceili(float(books["eats"][good]) * float(_rules()["a_day"]) * Far.DAYS / ONE)
	return out

func _is_made(good: String) -> bool:
	if _made_kinds.is_empty():
		for g in sim.config["content"]["goods"]["goods"]:
			_made_kinds[str(g["id"])] = g["kind"] == "processed" and g["id"] != "gun_parts"
	return _made_kinds.get(good, false)

## Does this city make or gather this good itself?
func makes(city: String, good: String) -> bool:
	return sim.grow._made_here(good) if city == here() else Far._made(books, good)

## What a city gives now, the good the other lacks most first. `have` and `there` tell how many of a good are free here
## and stored there, `store` how much fits there in all, `free` how much still does.
##  By itself: what is above the wants of this city, up to the wants of the other. Of what a city does not make it keeps
##  at least 40 (a young town the planks it came with), and only what is far above that goes where nobody needs it. Of every made good the other does not make it also
##  gets a few, as long as a quarter of its stores is open. A tenth always stays open.
##  By hand: what is above the number that stays, up to `enough` there.
func _picks(city: String, have: Callable, there: Callable, room: int, store: int, free: int) -> Dictionary:
	var to := other() if city == here() else here()
	var by_hand: Dictionary = send.get(city, {})
	var back: Dictionary = send.get(to, {})
	var keeps := wants_of(city)
	var lacks := wants_of(to)
	var enough := _enough(store)
	var plenty := _enough(int(books["room"]) if city != here() else sim.inventory.storage_capacity)
	var few := clampi(store / FEW_PART, FEW, enough)
	var rows: Array = []
	for good in Ledger.KINDS:
		var is_there: int = there.call(good) + int(convoy["goods"].get(good, 0))
		if by_hand.has(good):
			rows.append([float(is_there) / enough, good, mini(int(have.call(good)) - int(by_hand[good]), enough - is_there), 0, true])
			continue
		if back.has(good) or hold.has(good):
			continue
		var wanted := int(lacks.get(good, 0))
		var stays := int(keeps.get(good, 0))
		if not makes(city, good):
			stays = maxi(stays, int(cfg["convoy"]["enough"]) if is_there < wanted else plenty)
		var spare: int = int(have.call(good)) - stays
		var target := maxi(wanted, few) if _is_made(good) and not makes(to, good) else wanted
		if spare > 0 and is_there < target:
			var need: bool = is_there < wanted
			rows.append([float(is_there) / target + (0.0 if need else 1.0), good, mini(spare, target - is_there), store / (10 if need else 4), false])
	rows.sort()
	var out := {}
	for row in rows:
		var many := mini(room, int(row[2]) if row[4] else mini(row[2], free - row[3]))
		if many > 0:
			out[row[1]] = many
			room -= many
			free -= many
	return out

func picks_here() -> Dictionary:
	return _picks(here(), sim.inventory.available, func(good): return books["stock"][good], load_most() - _on_cart(), int(books["room"]), room_in(books) - _on_cart())

func picks_there(room: int) -> Dictionary:
	return _picks(other(), func(good): return free_in(books, good), sim.inventory.stock_of, room, sim.inventory.storage_capacity, sim.inventory.free_storage() - _on_cart())

static func _sum(goods: Dictionary) -> int:
	var total := 0
	for good in goods:
		total += int(goods[good])
	return total

func _step_convoy(delta: float) -> void:
	match str(convoy["state"]):
		"here":
			convoy["time"] = float(convoy["time"]) + delta
			if float(convoy["time"]) >= float(cfg["convoy"]["wait"]):
				convoy["time"] = 0.0
				_at_home()
		"out", "in":
			_roll(delta)
		"gorge":
			convoy["time"] = float(convoy["time"]) - delta
			if float(convoy["time"]) > 0.0:
				return
			if convoy["to"] == here():
				convoy["position"] = edge()
				convoy["to"] = ""
				_go("in")
			else:
				_trade_there()

## At HQ: first off with what came, then on with what goes.
func _at_home() -> void:
	_unload_here()
	var on := picks_here()
	var waits := _sum(picks_there(load_most()))
	if _sum(on) < int(cfg["convoy"]["least"]) and waits < int(cfg["convoy"]["least"]):
		return
	if not sim.inventory.transact(on, {}):
		return
	for good in on:
		convoy["goods"][good] = int(convoy["goods"].get(good, 0)) + int(on[good])
	_go("out")

func _unload_here() -> void:
	var off := {}
	for good in convoy["goods"].keys():
		var stored: int = sim.inventory.receive_worker(good, int(convoy["goods"][good]))
		if stored > 0:
			off[good] = stored
			_off_cart(good, stored)
	if not off.is_empty():
		sim.emit_event({"type": "convoy_in", "goods": off, "position": convoy["position"]})

func _off_cart(good: String, many: int) -> void:
	convoy["goods"][good] -= many
	if int(convoy["goods"][good]) <= 0:
		convoy["goods"].erase(good)

## In the other town: off, on, and back.
func _trade_there() -> void:
	for good in convoy["goods"].keys():
		var many := mini(int(convoy["goods"][good]), room_in(books))
		if many > 0:
			books["stock"][good] += many
			_off_cart(good, many)
	var on := picks_there(load_most() - _on_cart())
	for good in on:
		books["stock"][good] -= int(on[good])
		convoy["goods"][good] = int(convoy["goods"].get(good, 0)) + int(on[good])
	convoy["to"] = here()
	convoy["time"] = float(cfg["convoy"]["there"]) + float(cfg["convoy"]["gorge"])

func _go(state: String) -> void:
	convoy["state"] = state
	convoy["time"] = 0.0
	_revision = -1

func _roll(delta: float) -> void:
	var town = sim.settlement
	var to := edge() if convoy["state"] == "out" else _stand()
	if _revision != town.revision:
		if float(convoy["time"]) > 0.0: # no way a moment ago
			convoy["time"] = float(convoy["time"]) - delta
			return
		convoy["position"] = town.open_point_near(convoy["position"]) # something was built where it stood
		convoy["route"] = [] if Rules.planar_delta(convoy["position"], to).length() <= 0.3 else town.worker_path(convoy["position"], to)
		if convoy["route"].is_empty() and Rules.planar_delta(convoy["position"], to).length() > 0.3:
			convoy["time"] = RETRY
			return
		_revision = town.revision
	var left: float = float(cfg["convoy"]["speed"]) * sim.paths.speed_factor(convoy["position"]) * delta
	var route: Array = convoy["route"]
	var at: Vector3 = convoy["position"]
	while not route.is_empty() and left > 0.00001:
		var gap := at.distance_to(route[0])
		if gap <= left:
			at = route.pop_front()
			left -= gap
		else:
			at = at.move_toward(route[0], left)
			left = 0.0
	convoy["position"] = at
	if not route.is_empty():
		return
	if convoy["state"] == "out":
		convoy["state"] = "gorge"
		convoy["to"] = other()
		convoy["time"] = float(cfg["convoy"]["gorge"])
	else:
		_go("here")
		_unload_here()

## Seen from the other city: the same cart, wherever it is, is in the gorge now.
func _turned() -> Dictionary:
	var out := convoy.duplicate(true)
	out["route"] = []
	if out["state"] != "gorge":
		out["to"] = other() if out["state"] == "out" else here()
		out["time"] = float(cfg["convoy"]["gorge"]) * (1.0 if out["state"] == "out" else 0.25)
	out["state"] = "gorge"
	return out

# --- through the pass ------------------------------------------------------------------------------------------
## The record of both cities for the town the hero comes to. `left`: the town they leave, as saved, without this field.
func crossed(left: Dictionary) -> Dictionary:
	return {"away": pack(left), "books": open_books(sim), "send": send.duplicate(true), "hold": hold.duplicate(), "convoy": _turned(), "beat": 0.0}

# --- for the player ----------------------------------------------------------------------------------------------
## By hand: `keep` stay in this city, the rest goes to the other. Below 0: the cart leaves this good alone.
func set_send(city: String, good: String, keep: int) -> Dictionary:
	if not founded() or not send.has(city) or not Ledger.KINDS.has(good):
		return {"ok": false, "reason": "Nobody lives there"}
	set_auto(good)
	if keep < 0:
		hold.append(good)
	else:
		send[city][good] = clampi(keep, 0, 9999)
	return {"ok": true, "reason": ""}

## The cart decides about this good again.
func set_auto(good: String) -> Dictionary:
	if not founded() or not Ledger.KINDS.has(good):
		return {"ok": false, "reason": "Nobody lives there"}
	hold.erase(good)
	for city in send:
		send[city].erase(good)
	return {"ok": true, "reason": ""}

## Goods with something to tell on the Convoy page, in the order of the ledger.
func rows() -> Array:
	if not founded():
		return []
	var mine: Dictionary = send[here()]
	var theirs: Dictionary = send[other()]
	return Ledger.KINDS.map(func(good): return {"good": good, "here": sim.inventory.stock_of(good), "there": int(books["stock"][good]), "keep_here": int(mine.get(good, -1)), "keep_there": int(theirs.get(good, -1)), "held": hold.has(good)})

## Where the cart is, in a few words.
func convoy_line() -> String:
	if not founded():
		return ""
	match str(convoy["state"]):
		"out":
			return "On the way to %s" % name_of(other())
		"in":
			return "Coming home" if here() == HOME else "Coming to %s" % name_of(here())
		"gorge":
			return "Beyond the pass"
	return "No room to unload" if _on_cart() > 0 else "Waits for goods"

# --- save (optional field) ---------------------------------------------------------------------------------------
func snapshot() -> Dictionary:
	if away.is_empty():
		return {}
	return {"away": away, "books": books.duplicate(true), "send": send.duplicate(true), "hold": hold.duplicate(), "convoy": convoy.duplicate(true), "beat": snappedf(_beat, 0.0001)}

func restore(record: Dictionary) -> void:
	forget()
	if record.is_empty():
		return
	away = record["away"]
	books = record["books"].duplicate(true)
	send = record["send"].duplicate(true)
	if record.has("hold"):
		hold = record["hold"].duplicate()
	else: # before the cart thought by itself: what nobody changed since the founding is its own business now
		for city in send:
			for good in cfg["keeps"].get(city, {}):
				if int(send[city].get(good, -1)) == int(cfg["keeps"][city][good]):
					send[city].erase(good)
	convoy = record["convoy"].duplicate(true)
	_beat = float(record["beat"])

static func _table(data: Variant, least: int = 0) -> bool:
	if not data is Dictionary:
		return false
	for good in data:
		if not Ledger.KINDS.has(good) or not data[good] is int or data[good] < least or data[good] > MOST_STOCK * 1000:
			return false
	return true

## The packed town itself is read and checked in full when somebody goes there; the file has its own checksum.
static func valid_data(record: Variant, content: Dictionary) -> bool:
	if not record is Dictionary:
		return false
	if record.is_empty():
		return true
	var packed: Variant = record.get("away")
	if not packed is Dictionary or not packed.get("size") is int or packed["size"] < 1 or packed["size"] > 16 * MOST_BYTES or not packed.get("bytes") is PackedByteArray or packed["bytes"].is_empty() or packed["bytes"].size() > MOST_BYTES:
		return false
	if not record.get("beat") is float or not is_finite(record["beat"]) or record["beat"] < 0.0 or record["beat"] > 1000.0:
		return false
	var held: Variant = record.get("hold", [])
	if not held is Array or held.size() > Ledger.KINDS.size() or not held.all(func(good): return Ledger.KINDS.has(good)):
		return false
	return _valid_books(record.get("books")) and _valid_send(record.get("send"), content) and _valid_convoy(record.get("convoy"), content)

static func _valid_books(book: Variant) -> bool:
	if not book is Dictionary or not book.get("room") is int or book["room"] < 0 or not book.get("makes") is Array or book["makes"].size() > 200:
		return false
	for key in ["stock", "floor", "limits", "eats", "owed"]:
		if not _table(book.get(key)):
			return false
	if book["stock"].size() != Ledger.KINDS.size() or book["floor"].size() != Ledger.KINDS.size() or book["eats"].size() != book["owed"].size() or not book["eats"].keys().all(func(good): return book["owed"].has(good)):
		return false
	for row in book["makes"]:
		if not row is Dictionary or not _table(row.get("in"), 1) or not _table(row.get("out"), 1) or not row.get("rate") is int or row["rate"] < 0 or not row.get("got") is int or row["got"] < 0:
			return false
		if row.has("top") and (not row["top"] is int or row["top"] < 0 or not row.get("kind") is String or not row.get("id") is String):
			return false
	if book.has("grow") and not Far.valid(book["grow"], _table):
		return false
	return not book.has("wants") or _table(book["wants"])

static func _valid_send(lists: Variant, content: Dictionary) -> bool:
	if not lists is Dictionary or not lists.has(HOME) or lists.size() != 2:
		return false
	for city in lists:
		if (city != HOME and not content["cities"]["cities"].has(city)) or not _table(lists[city]):
			return false
	return true

static func _valid_convoy(cart: Variant, content: Dictionary) -> bool:
	if not cart is Dictionary or not STATES.has(cart.get("state")) or not cart.get("to") is String or (cart["to"] != "" and not content["cities"]["cities"].has(cart["to"])):
		return false
	if not cart.get("position") is Vector3 or not cart["position"].is_finite() or not cart.get("time") is float or not is_finite(cart["time"]) or not cart.get("route") is Array or cart["route"].size() > 512:
		return false
	if not cart.get("post", 0) is int or cart.get("post", 0) < 0 or cart.get("post", 0) > 20:
		return false
	return cart["route"].all(func(p): return p is Vector3 and p.is_finite()) and _table(cart.get("goods"), 1) and _sum(cart["goods"]) <= MOST_LOAD
