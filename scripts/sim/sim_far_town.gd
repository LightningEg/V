extends RefCounted
## THE CITY YOU ARE NOT IN (owner, 2026-12-28: "The cart thinks by itself", "It grows without you"). Two things about a
## town as plain figures, so that they also hold while it sleeps in the books of sim_cities.gd:
##  WANTS  good -> how many of it the town should have. The cart gives only what lies above that and brings only what is
##         missing to it.
##  GROW   once a day at most the town that sleeps hires somebody (4 food, a free bed) or raises its Houses or one kind of
##         machine by a level, at the price the buttons ask, from its own stores. The switch is the player's "the town grows
##         by itself" (sim_chores.gd). No new buildings, no fights. What it did is done for real when it wakes (`woken`).
const Content = preload("res://scripts/core/content.gd")
const Ledger = preload("res://scripts/core/slice_inventory.gd")
const Growth = preload("res://scripts/sim/sim_growth.gd")
const Grow = preload("res://scripts/sim/sim_grow.gd")
## Parts of a unit, as in sim_cities.gd.
const ONE := 1000000
const DAYS := 3.0 # days of use a town wants in store
const MOST_KINDS := 40

# --- wants ----------------------------------------------------------------------------------------------------
## `most`: more than this of one good is only wanted for what is kept safe or being built.
static func wants(town, most: int, asleep: bool) -> Dictionary:
	var board = town.job_board
	var pending: Dictionary = board.pending_need()
	var out := {}
	for good in Ledger.KINDS:
		var use := float(board.use_per_day(good))
		if good == town.housing.FISH: # every home eats it, also while there is none yet
			use = maxf(use, board.meals_a_day() / town.housing.FISH_WORTH)
		var many := mini(most, ceili(use * DAYS))
		if not asleep: # what happens by itself next; the town that sleeps says so itself (`saves`)
			many = maxi(many, mini(most, int(town.chores.wish.get(good, 0))))
		many = maxi(many, board.safe_of(good)) + int(pending.get(good, 0))
		if many > 0:
			out[good] = many
	return out

# --- the books ------------------------------------------------------------------------------------------------
## What the town that goes to sleep could become: {people, beds, idle, pages (since the last thing it did), hired,
## safe, kinds: {kind: {level, from, steps: [{cost, pace {recipe: parts}, more {good: parts a page}, beds}]}}}.
static func open(town, share: float) -> Dictionary:
	var out := {"people": int(town.faction.living_count()), "beds": 0, "idle": bool(town.grow.many_idle()), "pages": 0, "hired": 0, "safe": {}, "kinds": {}}
	out["beds"] = out["people"]
	for id in town.housing.house_ids():
		out["beds"] += maxi(0, int(town.housing.free_beds(id)))
	for good in Ledger.KINDS:
		var kept: int = town.job_board.safe_of(good)
		if kept > 0:
			out["safe"][good] = kept
	var land = town.settlement
	var busy := {} # the player's own plans go first
	for list in [land.sites, land.raises, land.plans]:
		for row in list:
			busy[str(row.get("kind", ""))] = true
	for b in land.buildings:
		var kind := str(b["kind"])
		var spec: Dictionary = land.spec(kind)
		if out["kinds"].has(kind) or busy.has(kind) or out["kinds"].size() >= MOST_KINDS or not land.level_together(kind) or not (spec.has("station") or kind == Grow.KIND):
			continue
		var level: int = land.kind_level(kind)
		var steps: Array = []
		for next in range(level + 1, land.max_level(kind) + 1):
			var step := {"cost": {}, "pace": {}, "more": {}, "beds": 0}
			var price: Dictionary = land.price(kind, b["anchor"], next)
			for good in price:
				step["cost"][good] = int(price[good])
			if kind == Grow.KIND:
				var more: Dictionary = town.grow._more_at(next)
				for good in more:
					step["more"][good] = roundi(float(more[good]) * share * ONE)
				step["beds"] = land.copies(kind) * maxi(0, int(land.level_spec(kind, next).get("beds", 0)) - int(land.level_spec(kind, next - 1).get("beds", 0)))
			else:
				for id in spec["recipes"]:
					step["pace"][id] = roundi(_strength(town, kind, id, next) / maxf(0.01, _strength(town, kind, id, next - 1)) * ONE)
			steps.append(step)
		out["kinds"][kind] = {"level": level, "from": level, "steps": steps}
	return out

## What a machine can do at a level, in people.
static func _strength(town, kind: String, recipe_id: String, level: int) -> float:
	var row: Dictionary = town.settlement.level_spec(kind, level)
	var alone: Array = Content.recipe(town.config["content"], recipe_id).get("alone", [])
	var hands := float(alone[clampi(level, 1, alone.size()) - 1]) if not alone.is_empty() else float(row.get("auto", 0.0)) + float(row["spots"])
	return hands * float(row.get("speed", 1.0))

# --- what it does next ----------------------------------------------------------------------------------------
## {do: "" | "hire" | "raise", kind, cost, ok, line}. `rules`: {most, leave, a_day (pages), worth (Callable), brings
## (Callable: can the other city send this good?)}.
static func plan(book: Dictionary, rules: Dictionary) -> Dictionary:
	var g: Dictionary = book["grow"]
	var pages := float(rules["a_day"])
	var out := {"do": "", "cost": {}, "ok": false, "line": ""}
	var room: bool = g["people"] < mini(g["beds"], rules["most"]) and not g["idle"]
	if room:
		var people := int(g["people"])
		# Nobody is there to help when it runs short: food for some days, not for one.
		var eats := ceili(float(book["eats"].get("food", 0)) * pages * DAYS / ONE * (people + 1) / maxi(1, people))
		var cost := {"food": Growth.HIRE_FOOD}
		out = {"do": "hire", "cost": cost, "ok": _free(book, "food") >= Growth.HIRE_FOOD + maxi(eats, _stays(book, "food", rules)), "line": "Somebody new comes soon"}
		if out["ok"]:
			return out
		out["cost"] = {"food": Growth.HIRE_FOOD + eats}
		out["line"] = "Needs more food for more people"
	# While it waits for that food it does what it can pay already.
	var waits := out
	var best := 0.0
	for kind in g["kinds"]:
		var row: Dictionary = g["kinds"][kind]
		var at: int = row["level"] - row["from"]
		if at >= row["steps"].size():
			continue
		var step: Dictionary = row["steps"][at]
		var asks := _asks(book, step, pages)
		if not asks.keys().all(func(good): return _free(book, good) - _stays(book, good, rules) >= asks[good] or _made(book, good) or rules["brings"].call(good)):
			continue
		var price: float = float(rules["worth"].call(step["cost"])) * (Grow.LIFTS if kind == Grow.KIND else 1.0)
		if out["do"] == "raise" and price >= best:
			continue
		best = price
		var ok: bool = asks.keys().all(func(good): return _free(book, good) - _stays(book, good, rules) >= asks[good])
		out = {"do": "raise", "kind": kind, "cost": asks, "ok": ok, "line": ""}
	return waits if waits["do"] == "hire" and not out["ok"] else out

## The price, and of what better Houses use for the first time enough for some days.
static func _asks(book: Dictionary, step: Dictionary, pages: float) -> Dictionary:
	var out: Dictionary = step["cost"].duplicate()
	for good in step["more"]:
		var days := 1.0 if book["eats"].has(good) or _made(book, good) else Grow.NEW_GOOD_DAYS
		out[good] = int(out.get(good, 0)) + ceili(float(step["more"][good]) * pages / ONE * days)
	return out

static func _made(book: Dictionary, good: String) -> bool:
	return book["makes"].any(func(row): return row["out"].has(good))

static func _free(book: Dictionary, good: String) -> int:
	return maxi(0, int(book["stock"][good]) - int(book["floor"][good]))

static func _stays(book: Dictionary, good: String, rules: Dictionary) -> int:
	return maxi(int(rules["leave"]), int(book["grow"]["safe"].get(good, 0)))

## What it saves up for: the cart brings that too and takes none of it away.
static func saves(book: Dictionary, next: Dictionary, rules: Dictionary) -> Dictionary:
	var out := {}
	if next["do"] != "":
		for good in next["cost"]:
			out[good] = int(next["cost"][good]) + _stays(book, good, rules)
	return out

## One page of the books. True when something was done.
static func turn(book: Dictionary, rules: Dictionary) -> bool:
	var g: Dictionary = book["grow"]
	g["pages"] = mini(int(g["pages"]) + 1, int(rules["a_day"]))
	if g["pages"] < int(rules["a_day"]):
		return false
	var next := plan(book, rules)
	if not next["ok"]:
		return false
	g["pages"] = 0
	if next["do"] == "hire":
		book["stock"]["food"] -= Growth.HIRE_FOOD
		var was := maxi(1, int(g["people"]))
		g["people"] += 1
		g["hired"] += 1
		for good in book["eats"]:
			book["eats"][good] = int(book["eats"][good]) * (was + 1) / was
		for row in book["makes"]:
			row["rate"] = _up_to(int(row["rate"]) * (was + 1) / was, row)
		return true
	var kind: Dictionary = g["kinds"][next["kind"]]
	var step: Dictionary = kind["steps"][kind["level"] - kind["from"]]
	for good in step["cost"]:
		book["stock"][good] -= int(step["cost"][good])
	kind["level"] += 1
	g["beds"] += int(step["beds"])
	for good in step["more"]:
		book["eats"][good] = int(book["eats"].get(good, 0)) + int(step["more"][good])
		book["owed"][good] = int(book["owed"].get(good, 0))
	for row in book["makes"]:
		if row.get("kind", "") == next["kind"] and step["pace"].has(row.get("id", "")):
			var pace: int = step["pace"][row["id"]]
			row["top"] = int(row["top"]) * pace / ONE
			row["rate"] = _up_to(int(row["rate"]) * pace / ONE, row)
	return true

static func _up_to(rate: int, row: Dictionary) -> int:
	return mini(rate, maxi(int(row["rate"]), int(row["top"]))) if row.has("top") else rate

## What it did since it fell asleep: {people, levels: {kind: level}} ({} = nothing).
static func done(book: Dictionary) -> Dictionary:
	var g: Dictionary = book.get("grow", {})
	var out := {}
	if int(g.get("hired", 0)) > 0:
		out["people"] = int(g["hired"])
	for kind in g.get("kinds", {}):
		if g["kinds"][kind]["level"] > g["kinds"][kind]["from"]:
			if not out.has("levels"):
				out["levels"] = {}
			out["levels"][kind] = int(g["kinds"][kind]["level"])
	return out

## The people who came while nobody looked walk in. Homes are stocked first, as they were every day. Should somebody find
## no bed, their food is back in store.
static func woken(town, people: int) -> int:
	for id in town.housing.house_ids():
		town.housing.stock_up(id)
	town.housing.refresh()
	var came := 0
	for i in people:
		if Growth.arrive(town, town.clock.day_index(), "woken"):
			came += 1
		else:
			town.inventory.receive_worker("food", Growth.HIRE_FOOD)
	return came

# --- save -----------------------------------------------------------------------------------------------------
static func _whole(n: Variant, least: int, most: int) -> bool:
	return n is int and n >= least and n <= most

static func valid(g: Variant, table: Callable) -> bool:
	if not g is Dictionary or not _whole(g.get("people"), 0, 10000) or not _whole(g.get("beds"), 0, 100000) or not g.get("idle") is bool or not _whole(g.get("pages"), 0, 100000) or not _whole(g.get("hired"), 0, 10000) or not table.call(g.get("safe")):
		return false
	if not g.get("kinds") is Dictionary or g["kinds"].size() > MOST_KINDS:
		return false
	for kind in g["kinds"]:
		var row: Variant = g["kinds"][kind]
		if not kind is String or not row is Dictionary or not row.get("steps") is Array or row["steps"].size() > 30 or not _whole(row.get("from"), 1, 99) or not _whole(row.get("level"), row["from"], row["from"] + row["steps"].size()):
			return false
		for step in row["steps"]:
			if not step is Dictionary or not table.call(step.get("cost")) or not table.call(step.get("more")) or not _whole(step.get("beds"), 0, 100000) or not step.get("pace") is Dictionary:
				return false
			if not step["pace"].keys().all(func(id): return id is String and _whole(step["pace"][id], 0, 1000 * ONE)):
				return false
	return true
