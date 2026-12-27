extends RefCounted
## The day rhythm (Stage 3 B): the dawn card (M5-06, master 6f/U31), the winter warning, the
## autosave at dawn (M5-08, I21) and the "what's new" moments ("something new every ~10 min").
##
## Everything is derived from counters and events the sim already has: the facts' closed days (made/used),
## the people and coin counts, finished trade trips, tier_reached, neighbor_found/opened, village_grew,
## friendship_level, blueprints bought, nests cleared. No new mechanic, no save change: the baselines live
## only while the game runs (reset at start and after a load), and nothing accrues while the game is closed.
## The world owns one of these; the view (scripts/ui/dawn_card.gd) only renders the card it returns.
const Content = preload("res://scripts/core/content.gd")
const ReleaseGate = preload("res://scripts/core/release_gate.gd")
const StallView = preload("res://scripts/ui/neighbor_panel.gd")
const ProductionMap = preload("res://scripts/core/production_map.gd")
const RAW := ["wood", "scrap", "food"]
## A road that got at least this much shorter (seconds of walking) after a clearing is news.
const ROAD_NEWS_SECONDS := 3.0
## Days before winter the warning toast comes (M5-06).
const WARN_DAYS := 2

## People, coins and finished trips at the last dawn (or since the start / the last load).
var base_people := 0
var base_coins := 0
var base_trips: Dictionary = {}
## Coins earned (+) or spent (-) per village since the last dawn, from neighbor_trade events.
var coins_by_village: Dictionary = {}
## "What's new" lines since the last dawn (shown again in the dawn card's details).
var news: Array = []
## Building kinds the player can build now (what's new diffs it when a tier or blueprint opens more).
var known_kinds: Dictionary = {}
## Walking seconds from HQ to each found village's stall (a clearing can shorten them).
var road_seconds: Dictionary = {}
## The year the winter warning last fired (once per year).
var warned_year := -1
## The last card built: {line, details: [str], kind: "dawn" | "welcome"}.
var last_card: Dictionary = {}
var _dawn_due := false
var _roads_due := false

# --- baselines ----------------------------------------------------------------------------------
## Start counting from now: a new game, or right after a load (nothing is counted for the closed time).
func reset(world) -> void:
	var sim = world.sim
	base_people = int(sim.faction.living_count())
	base_coins = int(sim.neighbors.coins)
	base_trips = trips_by_village(sim)
	coins_by_village = {}
	news = []
	known_kinds = buildable_kinds(sim)
	road_seconds = roads(world)
	warned_year = -1
	_dawn_due = false
	_roads_due = false

## Finished Trader trips per village so far (runtime counter in sim_neighbors).
static func trips_by_village(sim) -> Dictionary:
	return (sim.neighbors.get("trips_done") as Dictionary).duplicate() if sim.neighbors.get("trips_done") is Dictionary else {}

## Kinds that can be built now: shown this release and tier (ReleaseGate), unlocked by the tier, and with plans.
static func buildable_kinds(sim) -> Dictionary:
	var out := {}
	var town = sim.settlement
	for b in sim.config["content"]["buildings"]["buildings"]:
		var kind := str(b["id"])
		if town.spec(kind).is_empty() or not ReleaseGate.building_shown(sim, kind):
			continue
		if bool(b.get("retired",false)) or not town.has_blueprint(kind):
			continue
		out[kind] = true
	return out

## Walking seconds from HQ to each found valley village's stall along the workers' real route.
static func roads(world) -> Dictionary:
	var sim = world.sim
	var out := {}
	var speed := maxf(0.1, float(world.config["workers"]["speed"]))
	for id in sim.neighbors.order:
		var vid := str(id)
		if not sim.neighbors.found(vid) or not sim.neighbors.is_valley(vid):
			continue
		var route: Array = sim.settlement.worker_path(sim.settlement.HQ, sim.neighbors.post(vid))
		if route.is_empty():
			continue
		out[vid] = sim.settlement.route_length(sim.settlement.HQ, route) / speed
	return out

# --- events -------------------------------------------------------------------------------------
## One sim event. Returns the toasts to show now: [[text, icon], ...]. The dawn card itself waits for flush().
func on_event(world, event: Dictionary) -> Array:
	var sim = world.sim
	var toasts: Array = []
	match str(event.get("type", "")):
		"dawn":
			_dawn_due = true
		"neighbor_trade":
			var vid := str(event.get("id", ""))
			if event.has("coins") and vid != "":
				coins_by_village[vid] = int(coins_by_village.get(vid, 0)) + int(event["coins"])
			if event.has("blueprint"):
				toasts.append_array(_new_buildings(sim))
		"tier_reached":
			news.append("Reached %s" % str(event["tier"]).capitalize())
			toasts.append_array(_new_buildings(sim))
		"neighbor_found":
			news.append("Found %s" % str(sim.neighbors.def(str(event["id"]))["name"]))
			var love := StallView.loves(sim, str(event["id"]))
			if love != "": # luck: said at once, not with the next morning
				toasts.append(_news("%s: %s" % [str(sim.neighbors.def(str(event["id"]))["name"]), love], "★"))
			_roads_due = true
		"neighbor_opened":
			toasts.append(_news("%s trades with you now" % str(sim.neighbors.def(str(event["id"]))["name"]), "⚑"))
			_roads_due = true
		"village_grew":
			toasts.append(_news("%s grew: it buys and sells more" % str(sim.neighbors.def(str(event["id"]))["name"]), "⚑"))
		"friendship_level":
			news.append("%s: %s" % [str(sim.neighbors.def(str(event["id"]))["name"]), sim.neighbors.level_name(int(event["level"]))])
		"nest_cleared":
			news.append("%s cleared" % str(event.get("name", "A nest")))
			_roads_due = true
	return toasts

func _news(text: String, icon: String) -> Array:
	news.append(text)
	return [text, icon]

## Buildings the town can build now that it could not before ("New to build: Well, Herb garden").
func _new_buildings(sim) -> Array:
	var now := buildable_kinds(sim)
	if known_kinds.is_empty():
		# Not counted yet (before the first reset): nothing is "new", it is the start.
		known_kinds = now
		return []
	var fresh: PackedStringArray = []
	for kind in now:
		if not known_kinds.has(kind):
			fresh.append(ProductionMap.building_name(sim.config["content"], str(kind)))
	known_kinds = now
	if fresh.is_empty():
		return []
	return [_news("New to build: " + ", ".join(fresh), "✦")]

## After a frame's events: roads a clearing shortened, and the dawn card when a dawn passed.
## Returns {toasts: [[text, icon]], card: {} or the dawn card, dawn: bool (save now), warning: ""}.
func flush(world) -> Dictionary:
	var sim = world.sim
	var out := {"toasts": [], "card": {}, "dawn": false, "warning": ""}
	if _roads_due:
		_roads_due = false
		var now := roads(world)
		for vid in now:
			if road_seconds.has(vid) and float(road_seconds[vid]) - float(now[vid]) >= ROAD_NEWS_SECONDS:
				out["toasts"].append(_news("The road to %s is %d s shorter now" % [str(sim.neighbors.def(str(vid))["name"]), roundi(float(road_seconds[vid]) - float(now[vid]))], "➤"))
		road_seconds = now
	if not _dawn_due:
		return out
	_dawn_due = false
	out["dawn"] = true
	out["toasts"].append_array(_new_buildings(sim))
	var warning := season_warning(sim)
	if warning != "":
		out["warning"] = warning
		out["toasts"].append([warning, "❄"])
	var people := int(sim.faction.living_count())
	var trips := trips_by_village(sim)
	var trip_delta := {}
	for vid in trips:
		var n := int(trips[vid]) - int(base_trips.get(vid, 0))
		if n > 0:
			trip_delta[vid] = n
	out["card"] = dawn_card(sim, people - base_people, trip_delta, coins_by_village, int(sim.neighbors.coins) - base_coins, news)
	last_card = out["card"]
	base_people = people
	base_coins = int(sim.neighbors.coins)
	base_trips = trips
	coins_by_village = {}
	news = []
	return out

# --- the winter warning --------------------------------------------------------------------------
## "Winter in 2 days · fuel for 6 days": once per year, at the dawn two days before winter ("" otherwise).
func season_warning(sim) -> String:
	var f: Dictionary = sim.facts.forecast()
	if bool(f["winter_now"]) or int(f["days_until_winter"]) != WARN_DAYS:
		return ""
	var year := int(sim.clock.year())
	if year == warned_year:
		return ""
	warned_year = year
	if int(f["heating_fuel_per_day"]) <= 0:
		return "Winter in %d days" % WARN_DAYS
	return "Winter in %d days · fuel for %d days" % [WARN_DAYS, int(floor(float(f["fuel_days"])))]

# --- the cards -----------------------------------------------------------------------------------
## Goods made (or used) on the last closed day, biggest first: [[good, n], ...].
static func day_goods(sim, key: String) -> Array:
	var days: Array = sim.facts.days
	if days.is_empty():
		return []
	var table: Dictionary = days[days.size() - 1][key]
	var out: Array = []
	for good in table:
		if int(table[good]) > 0:
			out.append([str(good), int(table[good])])
	out.sort_custom(func(a, b): return int(a[1]) > int(b[1]) or (int(a[1]) == int(b[1]) and str(a[0]) < str(b[0])))
	return out

static func _goods_words(sim, pairs: Array) -> String:
	var parts: PackedStringArray = []
	for p in pairs:
		parts.append("%d %s" % [int(p[1]), ProductionMap.good_name(sim.config["content"], str(p[0])).to_lower()])
	return ", ".join(parts)

## The season line: "Summer · 2 days left, then autumn" (or "Winter · 1 day left, then spring").
static func season_line(sim) -> String:
	var f: Dictionary = sim.facts.forecast()
	var left := int(f["days_left_in_season"])
	return "%s · %d day%s left, then %s" % [str(f["season"]).capitalize(), left, "" if left == 1 else "s", str(f["next_season"])]

## The dawn card: one line ("Yesterday: +2 people · 34 planks made · 1 trip to Greenrow +18 coins") and its
## details. Every number is a sim counter: made/used from the facts' last closed day, people from the faction,
## trips from the Traders' finished trips, coins from the trades of the day.
static func dawn_card(sim, people_delta: int, trips: Dictionary, coins: Dictionary, coin_delta: int, new_lines: Array) -> Dictionary:
	var parts: PackedStringArray = []
	if people_delta != 0:
		parts.append("%+d %s" % [people_delta, "person" if absi(people_delta) == 1 else "people"])
	var made := day_goods(sim, "made")
	var shown := 0
	for p in made:
		if not RAW.has(str(p[0])) and shown < 2:
			parts.append("%d %s made" % [int(p[1]), ProductionMap.good_name(sim.config["content"], str(p[0])).to_lower()])
			shown += 1
	if shown == 0 and not made.is_empty():
		parts.append("%d %s gathered" % [int(made[0][1]), ProductionMap.good_name(sim.config["content"], str(made[0][0])).to_lower()])
	var trip_ids: Array = trips.keys()
	trip_ids.sort()
	for vid in trip_ids:
		var n := int(trips[vid])
		var c := int(coins.get(vid, 0))
		parts.append("%d trip%s to %s%s" % [n, "" if n == 1 else "s", str(sim.neighbors.def(str(vid))["name"]), (" %+d coins" % c) if c != 0 else ""])
	var line := "Yesterday: " + (" · ".join(parts) if not parts.is_empty() else "a quiet day")
	var details: Array = []
	if not made.is_empty():
		details.append("Made: " + _goods_words(sim, made))
	var used := day_goods(sim, "used")
	if not used.is_empty():
		details.append("Used: " + _goods_words(sim, used))
	details.append("People: %d%s" % [int(sim.faction.living_count()), (" (%+d)" % people_delta) if people_delta != 0 else ""])
	if int(sim.neighbors.coins) > 0 or coin_delta != 0:
		details.append("Coins: %d%s" % [int(sim.neighbors.coins), (" (%+d)" % coin_delta) if coin_delta != 0 else ""])
	for text in new_lines:
		details.append("New: " + str(text))
	details.append(season_line(sim))
	return {"kind": "dawn", "line": line, "details": details, "day": int(sim.clock.day_index()) + 1}

## Continue (M5-08): the game opens paused on this card. Only what the save holds is shown (the last closed day);
## nothing happened while the game was closed.
static func welcome_card(sim) -> Dictionary:
	var made := day_goods(sim, "made")
	var line := "Welcome back · tap Resume"
	var details: Array = []
	if not made.is_empty():
		details.append("Last full day made: " + _goods_words(sim, made))
	var used := day_goods(sim, "used")
	if not used.is_empty():
		details.append("Last full day used: " + _goods_words(sim, used))
	details.append("People: %d" % int(sim.faction.living_count()))
	details.append(season_line(sim))
	details.append("Nothing changed while you were away. Tap Resume to carry on.")
	return {"kind": "welcome", "line": line, "details": details, "day": int(sim.clock.day_index()) + 1}
