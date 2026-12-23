extends RefCounted
## M5-07 / master §10 I7: "Why?" on anything that waits. One tap on a Card shows the chain of causes
## ("Kiln waiting → no wood → wood trip 22 s → trees thin") and the levers the player can pull (claim a forest,
## build a Camp, more Gatherers). Facts only: built from the reasons the sim already gives (station states,
## ProductionMap.station_reason / saving_words / claim_saving_line, the workers' waiting reasons, cover days and
## trip times). Nothing here changes the game and nothing fixes itself. At most MAX_LINKS links.
const ProductionMap = preload("res://scripts/core/production_map.gd")
const Roles = preload("res://scripts/core/roles.gd")
const Kit = preload("res://scripts/ui/kit.gd")
const MAX_LINKS := 4
## A field this empty reads as "thin" in a chain.
const THIN_SHARE := 0.3
const ARROW := " → "

static func _content(sim) -> Dictionary:
	return sim.config["content"]

static func _gname(sim, good: String) -> String:
	return ProductionMap.good_name(_content(sim), good).to_lower()

static func _bname(sim, kind: String) -> String:
	return ProductionMap.building_name(_content(sim), kind)

static func _done(links: Array, levers: Array) -> Dictionary:
	var out_links: Array = links.slice(0, MAX_LINKS)
	var out_levers: Array = []
	for lever in levers:
		if not out_levers.has(lever):
			out_levers.append(lever)
	return {"links": out_links, "levers": out_levers.slice(0, 3)}

# --- one good that something waits for ---------------------------------------------------------
## The links after "no <good>" and the levers, for a good a station or house is missing.
static func _good_links(sim, good: String, kept_for_saving: bool) -> Dictionary:
	var links: Array = []
	var levers: Array = []
	var board = sim.job_board
	var have := int(sim.inventory.stock_snapshot().get(good, 0))
	var name := _gname(sim, good)
	if have > 0 and kept_for_saving:
		var words: String = ProductionMap.saving_words(sim)
		var what := words.get_slice(" (", 0) if words != "" else "the next plan"
		links.append("%s kept for %s" % [name, what])
		if words.contains("(needs "):
			links.append("still " + words.get_slice("(", 1).trim_suffix(")"))
		levers.append("Gather more %s: more Gatherers (People)" % name)
		levers.append("Wait: the claim takes it, then work goes on")
		return {"links": links, "levers": levers}
	if have > 0:
		links.append("%d %s in storage, nobody brings it" % [have, name])
		levers.append("Add a Hauler (People)")
		return {"links": links, "levers": levers}
	links.append("storage has no %s" % name)
	for src in ProductionMap.makers(_content(sim), good, sim):
		if src["type"] == "gather":
			var trip: float = sim.facts.trip_seconds(good)
			var thin := false
			for row in sim.facts.field_rows():
				if str(row["kind"]) == good and int(row["max"]) > 0 and float(row["left"]) < THIN_SHARE * float(row["max"]):
					thin = true
			var parts: PackedStringArray = []
			if trip > 0.0:
				parts.append("%s trip %d s" % [name, roundi(trip)])
			if thin:
				parts.append("%s thin" % str(src["from"]))
			if not parts.is_empty():
				links.append(" · ".join(parts))
			levers.append("More Gatherers (People)")
			var yard: String = ProductionMap.yard_for(_content(sim), good)
			if yard != "" and not sim.settlement.has_building(yard):
				levers.append("Build a %s (Build)" % _bname(sim, yard))
			levers.append("Build a Camp near the %s" % str(src["from"]))
			levers.append("Claim land with %s (Map)" % str(src["from"]))
		else:
			var kind := str(src["building"])
			var found_one := false
			for sid in sim.station_ids():
				var other = sim.stations[sid]
				if str(other.kind) == kind:
					found_one = true
					if str(other.state) != "working":
						links.append("the %s %s" % [_bname(sim, kind).to_lower(), STATE_WORDS.get(str(other.state), "waits")])
					break
			if not found_one:
				links.append("no %s yet" % _bname(sim, kind).to_lower())
				levers.append("Build a %s (Build)" % _bname(sim, kind))
			elif ProductionMap.yard_for(_content(sim), good) == kind:
				levers.append("Upgrade the %s" % _bname(sim, kind)) # nobody can work there
			else:
				levers.append("More Makers at the %s (+ on its card)" % _bname(sim, kind))
		break
	for id in sim.neighbors.order:
		if sim.neighbors.found(str(id)) and (sim.neighbors.def(str(id)).get("sells", {}) as Dictionary).has(good):
			levers.append("Buy %s from %s (Trade)" % [name, str(sim.neighbors.def(str(id))["name"])])
			break
	return {"links": links, "levers": levers}

# --- stations ------------------------------------------------------------------------------------
## The chain for a station that is not working ({} while it works).
static func station(sim, st) -> Dictionary:
	var coming := maker_coming(sim, st) if str(st.state) == "no_operator" else ""
	if coming != "" and not sim.job_board.limit_reached(st):
		return _done([_bname(sim, str(st.kind)) + " waiting", coming], [])
	var state := str(st.state)
	if state == "working":
		return {}
	# Nobody comes and nothing is brought because enough is made: that is the reason, not a missing Maker.
	if state in ["no_operator", "waiting_input"] and sim.job_board.limit_reached(st):
		state = "stock_reached"
	var bname := _bname(sim, str(st.kind))
	var board = sim.job_board
	var links: Array = []
	var levers: Array = []
	match state:
		"no_operator":
			links.append(bname + " waiting")
			var eligible := false
			for w in sim.workers:
				if st.eligible(str(w.tier)):
					eligible = true
					break
			if not eligible:
				links.append("no available Maker")
				levers.append("Hire a settler (People)")
			else:
				links.append("no Maker")
				var unassigned := 0
				var makers := 0
				for w in sim.workers:
					var job: String = Roles.job_of(w.requested_role)
					if job == "unassigned":
						unassigned += 1
					elif job == "maker":
						makers += 1
				if makers > 0:
					links.append("%d Maker%s busy elsewhere" % [makers, "" if makers == 1 else "s"])
				elif unassigned > 0:
					links.append("%d %s no job" % [unassigned, "person has" if unassigned == 1 else "people have"])
				else:
					links.append("nobody has the Maker job")
				levers.append("Tap + on Makers on this card")
				levers.append("Give someone the Maker job (People)")
		"waiting_input":
			links.append(bname + " waiting")
			var missing := ""
			for good in st.recipe_in:
				if int(st.input.get(good, 0)) < int(st.recipe_in[good]):
					missing = str(good)
					break
			if missing == "":
				links.append("goods on the way")
				levers.append("Add a Hauler (People)")
			else:
				links.append("no " + _gname(sim, missing))
				var held: String = board.held_back(st, missing)
				if held != "":
					links.append("it goes to " + str(sim.neighbors.def(held)["name"]))
					levers.append("Make more " + _gname(sim, missing))
					levers.append("Or pause the order (Trade)")
					return {"links": links, "levers": levers}
				var need: Dictionary = board.pending_need()
				var kept: bool = int(sim.inventory.stock_snapshot().get(missing, 0)) > 0 and board.saved_draw(st, missing, need) <= 0 and int(need.get(missing, 0)) > 0
				var more := _good_links(sim, missing, kept)
				links.append_array(more["links"])
				levers.append_array(more["levers"])
		"stock_reached":
			var product := str(st.recipe_out.keys()[0]) if not st.recipe_out.is_empty() else ""
			links.append(bname + " resting")
			if ProductionMap.crowded(sim, st):
				links.append("the rest of storage is kept for other goods")
				levers.append("Build or upgrade a %s (Build)" % _bname(sim, "warehouse"))
				return _done(links, levers)
			links.append("%s at the amount to keep" % _gname(sim, product))
			links.append(ProductionMap.limit_words(sim, product))
			levers.append("Keep + under More")
			levers.append("Use %s: build or upgrade" % _gname(sim, product))
		"output_full":
			var out := str(st.recipe_out.keys()[0]) if not st.recipe_out.is_empty() else ""
			links.append(bname + " waiting")
			if out != "" and board.has_limit(out) and board.stock_room(out) <= 0:
				links.append("%s at the amount to keep" % _gname(sim, out))
				links.append(ProductionMap.limit_words(sim, out))
				levers.append("Keep + under More")
			else:
				var free := 0
				for hid in sim.inventory.holder_ids():
					if sim.inventory.accepts(hid, out):
						free += sim.inventory.holder_free(hid)
				if free <= 0:
					links.append("storage full")
					links.append("no room for " + _gname(sim, out))
					levers.append("Build or upgrade a %s (Build)" % _bname(sim, "warehouse"))
					levers.append("Lower Keep limits on other cards")
				elif not board.RAW.has(out) and board.processed_room(board.pending_need()) <= 0:
					links.append("storage full")
					links.append("room kept for " + ProductionMap.saving_words(sim))
					var held: String = ProductionMap.claim_saving_line(sim)
					if held == ProductionMap.HOUSES_FIRST_LINE:
						links.append("houses stocked first")
					levers.append("Build or upgrade a %s (Build)" % _bname(sim, "warehouse"))
					levers.append("More Gatherers to finish the saving (People)")
				else:
					links.append("output full")
					links.append("%s waits for room in storage" % _gname(sim, out))
					levers.append("Build or upgrade a %s (Build)" % _bname(sim, "warehouse"))
		_:
			links.append(bname + " waiting")
			links.append(ProductionMap.station_reason(sim, st).to_lower())
	return _done(links, levers)

## "Xan is on the way": a Maker has this machine and only has to get there. "" when nobody has it.
static func maker_coming(sim, st) -> String:
	for w in sim.workers:
		if w.job.get("type") == "operate" and w.job.get("station") == st.id and str(w.state) not in ["blocked", "path blocked"]:
			return "%s is on the way" % (w.person_name if w.person_name != "" else "A Maker")
	return ""

# --- houses --------------------------------------------------------------------------------------
## The chain for a house that waits on goods ({} when it is supplied or empty).
static func house(sim, b: Dictionary) -> Dictionary:
	var housing = sim.housing
	var id: String = housing.house_id(b)
	var need: Dictionary = housing.daily_need(b)
	var missing := ""
	for good in need:
		if housing.supply_count(id, str(good)) < int(need[good]):
			missing = str(good)
			break
	if missing == "":
		return {}
	var links: Array = ["%s waiting" % _bname(sim, str(b["kind"])), "no " + _gname(sim, missing)]
	var more := _good_links(sim, missing, false)
	links.append_array(more["links"])
	var levers: Array = more["levers"]
	if int(sim.inventory.stock_snapshot().get(missing, 0)) > 0 and levers.is_empty():
		levers.append("Add a Hauler (People)")
	return _done(links, levers)

# --- people --------------------------------------------------------------------------------------
## What another machine in the chain does, in words.
const STATE_WORDS := {"no_operator": "has no Maker", "waiting_input": "waits for goods", "output_full": "is full", "stock_reached": "made enough"}
const REASON_WORDS := {"target met": "enough made", "storage full": "storage full", "no free spot": "no free place where they are pinned",
	"no input": "a workplace has no goods", "camp full": "the Camp is full", "no route": "no way to work", "nothing to build": "nothing to make or build", "enough stored": "enough stored"}

## The same reasons in the two or three words a job row or a person card has room for.
const REASON_SHORT := {"target met": "enough made", "storage full": "storage is full", "no free spot": "no free place",
	"no input": "goods are missing", "camp full": "the Camp is full", "no route": "nothing in reach", "nothing to build": "nothing to do", "enough stored": "enough stored"}
## The picture beside such a reason.
const REASON_ART := {"enough stored": "package", "storage full": "package", "target met": "check"}
const DOING := {"outbound": "on the way", "gathering": "gathering", "returning": "bringing goods", "going_home": "going home",
	"to_source": "fetching goods", "to_dest": "carrying goods", "to_station": "on the way", "operating": "working",
	"to_site": "on the way", "building": "building", "to_stop": "on the way", "waiting": "nothing to do", "target met": "enough made",
	"blocked": "nothing in reach", "path blocked": "nothing in reach"}

static func reason_words(reason: String) -> String:
	return str(REASON_SHORT.get(reason, reason))

static func reason_art(reason: String) -> Texture2D:
	return Kit.texture(str(REASON_ART[reason])) if REASON_ART.has(reason) else null

## What somebody does, in plain words: "fetching planks". Who waits says why.
static func doing(w) -> String:
	if waiting(w) and str(w.state) in ["waiting", "target met", "blocked", "path blocked"] and Roles.job_of(w.requested_role) != "trader" and w.board != null and w.board.sim() != null:
		return reason_words(w.board.sim()._wait_reason(w))
	var words := str(DOING.get(str(w.state), str(w.state).replace("_", " ")))
	var good := str(w.job.get("good", ""))
	return words.replace("goods", good.replace("_", " ")) if good != "" and str(w.state) in ["to_source", "to_dest"] else words

static func waiting(w) -> bool:
	return w.health_status == "healthy" and (str(w.wait_reason) != "" or str(w.state) in ["waiting", "target met", "blocked", "path blocked"])

## The chain for a person who waits ({} when they work).
static func person(sim, w) -> Dictionary:
	if not waiting(w):
		return {}
	var who: String = w.person_name if str(w.person_name) != "" else "R%d" % (int(w.recruit_id) + 1)
	var reason: String = sim._wait_reason(w)
	if str(w.wait_reason) in ["no route", "nothing to sell or buy", "goods for the order", "the next order"]:
		reason = "no route" if str(w.wait_reason) == "no route" else "no input"
	var words := "nothing to carry" if reason == "nothing to build" and Roles.job_of(w.requested_role) == "hauler" else str(REASON_WORDS.get(reason, reason))
	var links: Array = [who + " waiting", words]
	var levers: Array = []
	match reason:
		"no input":
			for sid in sim.station_ids():
				var st = sim.stations[sid]
				if str(st.state) == "waiting_input":
					var chain := station(sim, st)
					if chain.get("links", []).size() >= 2:
						links.append("%s: %s" % [_bname(sim, str(st.kind)), str(chain["links"][1])])
						for i in range(2, chain["links"].size()):
							links.append(str(chain["links"][i]))
						levers.append_array(chain["levers"])
					break
			if Roles.job_of(w.requested_role) == "trader":
				levers.append("Change the route's goods (Trade)")
		"storage full":
			levers.append("Build or upgrade a %s (Build)" % _bname(sim, "warehouse"))
			levers.append("Lower Keep limits on station cards")
		"enough stored":
			levers.append("Build or upgrade a %s (Build)" % _bname(sim, "warehouse"))
			levers.append("Give them another job (People)")
		"target met":
			levers.append("Keep + on the station card")
		"camp full":
			levers.append("Upgrade the Camp")
			levers.append("Build a %s nearby" % _bname(sim, "drop_point"))
		"no route":
			if Roles.job_of(w.requested_role) == "trader":
				links.append(str(w.wait_reason) if str(w.wait_reason) != "" and str(w.wait_reason) != "no route" else "nothing chosen on Trade")
				levers.append("Make a route (Trade)")
			else:
				levers.append("Clear the way or claim the land (Map)")
		"nothing to build":
			levers.append("Plan a building (Build)")
			levers.append("Give them another job (People)")
		"no free spot":
			levers.append("Pin them to another station")
	if levers.is_empty():
		levers.append("Give them another job (People)")
	return _done(links, levers)

# --- the Card -------------------------------------------------------------------------------------
## The chain for the current selection ({} when nothing there waits).
static func for_selection(world, selection: Dictionary) -> Dictionary:
	var sim = world.sim
	match str(selection.get("type", "")):
		"building":
			var index := int(selection.get("id", -1))
			if index < 0 or index >= world.settlement.buildings.size():
				return {}
			var b: Dictionary = world.settlement.buildings[index]
			var sid: String = sim.station_id(str(b["kind"]), b["anchor"])
			if sim.stations.has(sid):
				return station(sim, sim.stations[sid])
			if sim.housing.is_house(b):
				return house(sim, b)
		"worker":
			var id := int(selection.get("id", -1))
			if id >= 0 and id < sim.workers.size():
				return person(sim, sim.workers[id])
	return {}

## "Kiln waiting → no wood → storage has no wood → wood trip 22 s".
static func chain_text(chain: Dictionary) -> String:
	return ARROW.join(PackedStringArray(chain.get("links", [])))

## The reason line of a waiting card can be tapped, and Why? stands behind More, and the chain lines while it is open.
static func decorate(world, selection: Dictionary, model: Dictionary, open: bool) -> void:
	if model.is_empty():
		return
	var chain := for_selection(world, selection)
	if chain.is_empty():
		# Nothing waits: its lines are plain text.
		for i in model["lines"].size():
			if model["lines"][i] is Dictionary:
				model["lines"][i] = model["lines"][i]["text"]
		return
	if open:
		model["lines"].append("Why: " + chain_text(chain))
		if not chain["levers"].is_empty():
			model["lines"].append("You could: " + " · ".join(PackedStringArray(chain["levers"])))
	model["buttons"].insert(0, {"id": "why", "caption": "Hide why" if open else "Why?", "primary": false, "more": not open})
