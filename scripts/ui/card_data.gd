extends RefCounted
## Card models (M2-07/M2-08): what the selection card shows, built from sim snapshots only. Each function
## returns the model scripts/ui/components/card.gd renders; none of them changes the game.
## First page: what you would tap for. The rest waits behind More.
const RoadCard = preload("res://scripts/ui/road_card.gd")
const Content = preload("res://scripts/core/content.gd")
const WhyChain = preload("res://scripts/ui/why_chain.gd")
const ProductionMap = preload("res://scripts/core/production_map.gd")
const BuildingInfo = preload("res://scripts/ui/building_info.gd")
const Roles = preload("res://scripts/core/roles.gd")
const Kit = preload("res://scripts/ui/kit.gd")
const InOut = preload("res://scripts/ui/in_out.gd")
const NeighborPanel = preload("res://scripts/ui/neighbor_panel.gd")
const Comforts = preload("res://scripts/sim/sim_comforts.gd")
const WAIT_WORDS := {"working": "Working", "walking_loaded": "Carrying", "walking_empty": "Walking", "waiting": "Waiting", "idle": "Resting"}

static func name_of(kind: String) -> String:
	return kind.replace("_", " ").capitalize()

static func _pairs(content: Dictionary, goods: Dictionary) -> Array:
	var out: Array = []
	for g in goods:
		out.append([str(g), int(goods[g])])
	return out

## The building card. `armed` is true while the demolish button waits for its second tap.
static func building(world, index: int, armed: bool) -> Dictionary:
	var town = world.settlement
	var sim = world.sim
	if index < 0 or index >= town.buildings.size():
		return {}
	var b: Dictionary = town.buildings[index]
	var kind: String = b["kind"]
	var level := int(b.get("level", 1))
	var content: Dictionary = world.config["content"]
	var model := {"title": BuildingInfo.name_of(content, kind), "badge": "L%d" % level, "about": BuildingInfo.about(content, kind), "look": "building:" + kind, "lines": [], "more_lines": [], "bars": [], "tiles": [], "steppers": [], "chips": [], "buttons": []}
	var sid: String = sim.station_id(kind, b["anchor"])
	var inv = sim.inventory
	if sim.stations.has(sid):
		_station(world, model, sid, sim.stations[sid])
		if kind == "workshop":
			_bag(world, model, level)
	elif kind == "camp":
		_camp(world, model, b)
	elif town.HOLDER_KINDS.has(kind):
		# One stock for the whole town (owner, 2026-12-26): every store shows all of it.
		var hid: String = town.holder_id(kind, b["anchor"])
		if kind != "drop_point":
			_stock(model, sim)
			model["more_lines"].append("Adds room for %d" % inv.holder_capacity(hid))
			model["more_lines"].append(Hubs.users_line(sim, hid))
	elif sim.housing.is_house(b):
		_house(world, model, b)
	elif str(BuildingInfo.spec(content, kind).get("role", "")) == "defence":
		_defence(world, model, b, index)
	if kind == "wall":
		_on_wall(world, model, b)
	if sim.stations.has(sid) or sim.housing.is_house(b):
		model["ranks"] = ranks(str(b.get("priority", "normal")))
	# An upgrade is never refused for want of goods: it stands in line (owner, 2026-12-26).
	var together: bool = town.level_together(kind)
	var ahead: int = town.level_ahead(index)
	var next_level := ahead + 1
	var in_line: Dictionary = town.raise_waiting(index)
	if ahead > level:
		model["lines"].append({"text": "Level %d is being built" % ahead, "id": "", "calm": true})
	if not in_line.is_empty():
		model["lines"].append({"text": "Level %d is next. %s" % [next_level, town.plan_status(in_line)], "id": "", "calm": true})
		model["buttons"].append({"id": "upgrade_cancel", "caption": "Cancel upgrade"})
	elif next_level <= town.max_level(kind) and (ahead > level or town.site_at(b["anchor"]) < 0):
		var cost: Dictionary = town.price(kind, b["anchor"], next_level)
		for g in cost:
			# Like on the Build page: a price that is short says how much of it is there.
			var there := int(inv.available(str(g)))
			var short := there < int(cost[g])
			model["chips"].append({"good": str(g), "text": "%d/%d" % [there, int(cost[g])] if short else str(int(cost[g])), "short": short})
		# One that needs nobody: counted like the amount on its card, so the two agree.
		var st = sim.stations.get(sid)
		var here: bool = st != null and not st.alone.is_empty()
		var gain := BuildingInfo.gain_line(content, kind, next_level, st.part_speed * st.pace * sim.run_factor(st) if here else 1.0, st.own_rate() - st.base_auto if here else 0.0)
		# A machine's next level is about running by itself; the rest of its gains are on the Build card.
		var note := "Level %d: %s" % [next_level, gain.get_slice(" · ", 0) if sim.stations.has(sid) else gain]
		model["more_lines"].append(note)
		if sim.stations.has(sid):
			model["minute_next"] = InOut.at_level(sim, sid, next_level)
			model["minute_next"]["level"] = next_level
		model["buttons"].append({"id": "upgrade", "caption": "Upgrade all" if together and town.building_count(kind) > 1 else "Upgrade", "primary": true})
	model["buttons"].append({"id": "demolish", "caption": "Tap again to remove" if armed else "Demolish", "more": true})
	if armed:
		# What comes back, right over the button that is tapped again.
		var refund: Dictionary = town.demolition_preview(b["anchor"]).get("refund", {})
		model["refund"] = []
		for g in refund:
			model["refund"].append({"good": str(g), "text": str(int(refund[g]))})
	return model

## First, Normal or Last for the people who carry, work and build.
static func ranks(mark: String) -> Array:
	return [["high", "First"], ["normal", "Normal"], ["low", "Last"]].map(func(row): return {"id": "mark_" + row[0], "caption": row[1], "picked": mark == row[0]})

## All that is in storage, wherever it is looked at, and the way to the page that sets what is kept.
static func _stock(model: Dictionary, sim) -> void:
	var inv = sim.inventory
	model["bars"].append({"label": "Storage", "value": inv.stock_total(), "max": inv.storage_capacity, "text": "%d/%d" % [inv.stock_total(), inv.storage_capacity]})
	var stock: Dictionary = inv.stock_snapshot()
	model["stock"] = inv.KINDS.filter(func(good): return int(stock[good]) > 0).map(func(good): return {"good": good, "text": str(int(stock[good]))})
	model["buttons"].append({"id": "stock_page", "caption": "All goods"})

static func _station(world, model: Dictionary, sid: String, st) -> void:
	var sim = world.sim
	var content: Dictionary = world.config["content"]
	_lines(model, sim, st)
	_parts(model, sim, sid)
	if sim.heat.KINDS.has(st.kind) and sim.heat.on():
		model["more_lines"].append("Hot: 50% faster, burns 1 fuel a minute" if sim.heat.hot(st.kind) else "With fuel to spare it runs 50% faster")
	if sim.styles.open(st):
		for way in sim.styles.WAYS:
			var rule: Dictionary = sim.styles.WAYS[way]
			model["tiles"].append({"id": "style_" + way, "icon": rule["icon"], "title": rule["name"], "text": rule["text"], "picked": sim.styles.of(st) == way})
	var fine: float = sim.fine.share(st)
	if fine > 0.0:
		var good: String = st.recipe_out.keys()[0]
		model["lines"].append({"text": "1 batch in %d has a fine piece. %d here" % [roundi(1.0 / fine), sim.fine.there(good)], "id": "", "calm": true})
	var figures := InOut.machine(sim, sid)
	model["minute"] = {"in": figures["in"], "out": figures["out"]}
	model["more_facts"] = []
	var names: PackedStringArray = []
	for w in sim.workers:
		if (w.job.get("type") == "operate" and w.job.get("station") == sid) or w.workplace == sid:
			names.append("%s%s" % [w.person_name if w.person_name != "" else "R%d" % (w.recruit_id + 1), " (pinned)" if w.workplace == sid else ""])
	var taken: int = sim.job_board.spots_taken(sid)
	var places: int = sim.places(sid)
	if places > 0: # a machine that needs nobody has no places to give
		model["steppers"].append({"id": "staff", "label": "Makers", "text": "%d/%d" % [taken, places], "can_minus": taken > 0, "can_plus": taken < places})
	if not st.alone.is_empty():
		model["lines"].append("Runs on its own") # how much a minute stands in the row of its good
	if not names.is_empty():
		model["more_facts"].append({"icon": "users", "text": ", ".join(names)})
	if sim.masters.gives(st.kind):
		model["more_facts"].append({"icon": "star", "text": "Master: %s" % sim.masters.who(st.kind).person_name})
	if sim.masters.team(st.kind).size() > 1 or sim.masters.improved(st.kind) > 0:
		model["more_facts"].append({"icon": "cog", "text": "%d Engineers · improved %d" % [sim.masters.team(st.kind).size(), sim.masters.improved(st.kind)]})
	# What lies in the machine now: raw goods in, finished goods out.
	for line in sim.lines(sid):
		for pile in [line.input, line.output]:
			for good in pile:
				if int(pile[good]) > 0 or line == st:
					model["more_facts"].append({"good": str(good), "text": str(int(pile[good]))})
	if st.own_rate() > 0.0 and st.alone.is_empty():
		model["more_lines"].append("Runs by itself" if st.own_rate() == 1.0 else "Runs by itself at %d%%" % roundi(st.own_rate() * 100.0))
	# One line, and only when it does not work; a tap on it says why.
	if str(st.state) != "working":
		model["lines"].append({"text": stands_still(sim, st), "id": "why", "calm": str(st.state) == "stock_reached" or sim.job_board.limit_reached(st)})
	if not st.recipe_out.is_empty() and sim.inventory.KINDS.has(st.recipe_out.keys()[0]):
		var product := str(st.recipe_out.keys()[0])
		var board = sim.job_board
		var limit: int = board.base_limit(product)
		var order := int(board.orders.get(product,0))
		if order>0:
			model.steppers.append({"id":"order","label":"Refill up to","text":str(order),"can_minus":true,"can_plus":order<9999,"more":true})
			var target: int = board.effective_limit(product)
			var stored: int = sim.inventory.stock_of(product)
			model.more_lines.append("%s · %d of %d in store" % [name_of(product),stored,target])
			if target<order:
				model.more_lines.append("Raise Keep for more.")
			elif target>order:
				model.more_lines.append("A building plan needs more.")
			var missing: PackedStringArray = []
			var needs: Dictionary = board.order_needs()
			for good in needs:
				if good==product:
					continue
				var source := ""
				if good not in board.RAW and not sim.station_ids().any(func(id): return sim.stations[id].recipe_out.has(good)):
					var makers := ProductionMap.makers(content,good,sim)
					if not makers.is_empty():
						source = " (%s or trade)" % name_of(makers[0].building)
				missing.append("%d %s%s" % [needs[good],good,source])
			if not missing.is_empty():
				model.more_lines.append("Still needed: " + ", ".join(missing))
			elif stored<target and sim.inventory.free_storage()==0:
				model.more_lines.append("Storage is full")
			model.buttons.append({"id":"order_cancel","caption":"Stop refilling","more":true})
		var auto: bool = board.is_auto(product)
		# How much the town keeps: the number it picks itself ("Auto"), your own, or all of it (+ past the top too).
		model["steppers"].append({"id": "limit", "label": "Keep", "good": product, "text": "All" if limit < 0 else str(limit), "can_minus": limit != 0, "can_plus": limit >= 0, "more": true,
			"picks": [{"id": "limit_auto", "caption": "Auto", "picked": auto}, {"id": "limit_none", "caption": "All", "picked": limit < 0}]})
	for line in sim.lines(sid).slice(1):
		var made := str(line.recipe_out.keys()[0])
		if made == str(st.recipe_out.keys()[0]):
			continue
		var most: int = sim.job_board.base_limit(made)
		var id := "limit:" + str(line.id)
		model["steppers"].append({"id": id, "label": "Keep", "good": made, "text": "All" if most < 0 else str(most), "can_minus": most != 0, "can_plus": most >= 0, "more": true,
			"picks": [{"id": id + "_auto", "caption": "Auto", "picked": sim.job_board.is_auto(made)}, {"id": id + "_none", "caption": "All", "picked": most < 0}]})
	if not st.yesterday.is_empty():
		model["state"] = {"label": "Yesterday", "shares": st.yesterday.duplicate()}

## What a line that needs nobody brings in a minute where it stands, with the season, the skills and its part.
static func alone_rate(sim, st) -> float:
	return 60.0 * float(st.recipe_out.values()[0]) / st.batch_seconds() * st.own_rate() * sim.run_factor(st)

## Why a machine stands still, in a few words; the tap on it (Why?) tells the rest.
static func stands_still(sim, st) -> String:
	var product: String = str(st.recipe_out.keys()[0]) if not st.recipe_out.is_empty() else ""
	var made := ProductionMap.good_name(sim.config["content"], product).to_lower()
	if str(st.state) == "stock_reached" or sim.job_board.limit_reached(st):
		return "Storage keeps room for other goods" if ProductionMap.crowded(sim, st) else "Enough %s in store" % made
	match str(st.state):
		"no_operator":
			var coming := WhyChain.maker_coming(sim, st)
			return coming if coming != "" else "Nobody works here"
		"waiting_input":
			for good in st.recipe_in:
				if int(st.input.get(good, 0)) < int(st.recipe_in[good]):
					var name := ProductionMap.good_name(sim.config["content"], str(good))
					return "%s on the way" % name if sim.inventory.available(str(good)) > 0 else "No %s" % name.to_lower()
		"output_full":
			return "No room for %s" % made
	return "Waiting"

## One row for every product line: what goes in, what comes out and how it runs. A line that is not open yet says
## what opens it. Tap an open one to switch it off or on, a closed one to see its skill.
static func _lines(model: Dictionary, sim, st) -> void:
	model["products"] = []
	var chips: Array = sim.skills.line_chips(st)
	for chip in chips:
		var line = chip["line"]
		var recipe: Dictionary = Content.recipe(sim.config["content"], chip["id"])
		var good := str(chip["good"])
		var row := {"id": "", "name": name_of(good), "in": _pairs(sim.config["content"], recipe["inputs"] if line == null else line.recipe_in), "out": _pairs(sim.config["content"], recipe["outputs"] if line == null else line.recipe_out)}
		if line == null:
			row["state"] = "closed"
			row["text"] = "Level %d" % int(chip["level"])
			row["id"] = "open_perk:" + str(chip["perk"]) if chip["perk"] != "" else ""
		else:
			row["state"] = "off" if line.paused else ("on" if line.state == "working" else "waits")
			row["text"] = "Off" if line.paused else ((("%.0f s" % line.batch_seconds()) if line.alone.is_empty() else "%s a minute" % BuildingInfo._number(alone_rate(sim, line))) if line.state == "working" or line == st else stands_still(sim, line))
			if sim.lines(st.id).size() > 1:
				row["id"] = ("line_on:" if line.paused else "line_off:") + line.id
		model["products"].append(row)

## A Workshop sews you the next bigger bag: what it costs and how much more it holds.
static func _bag(world, model: Dictionary, level: int) -> void:
	var bag: Dictionary = world.strategy.next_bag()
	if bag.is_empty():
		return
	var chips: Array = []
	for good in bag["cost"]:
		chips.append({"good": str(good), "text": str(int(bag["cost"][good])), "short": world.sim.inventory.available(str(good)) < int(bag["cost"][good])})
	model["bag"] = {"id": "bag", "text": "Bigger bag +%d" % int(bag["slots"]), "chips": chips, "locked": "Level %d" % int(bag["level"]) if level < int(bag["level"]) else ""}

## Parts from trips: what sits in this machine, and behind More what could.
static func _parts(model: Dictionary, sim, sid: String) -> void:
	var trips = sim.trips
	var here := str(trips.fitted.get(sid, ""))
	for id in trips.part_rules():
		var free := int(trips.parts.get(id, 0))
		if (free <= 0 and here != id) or not trips.fits(sid, id):
			continue
		var rule: Dictionary = trips.part_rules()[id]
		model["tiles"].append({"id": "part_" + str(id), "icon": str(rule["icon"]), "title": "%s%s" % [rule["name"], " ×%d" % free if free > 0 else ""], "text": trips.does(sid, id), "picked": here == id, "more": true})
	if here != "":
		model["facts"] = model.get("facts", []) + [{"icon": str(trips.part_rules()[here]["icon"]), "text": str(trips.part_rules()[here]["name"]), "tint": Color("#17403a")}]
	elif trips.parts.keys().any(func(id): return trips.fits(sid, id)):
		model["buttons"].append({"id": "parts", "caption": "Fit a part"})

## Wall, gate, tower: what is left of it, and what the tower shoots with.
## What can go on top of this wall, each with its price: one tap.
static func _on_wall(world, model: Dictionary, b: Dictionary) -> void:
	var town = world.settlement
	if str(town.occupied.get(b["anchor"], "")) != "wall" or town.site_at(b["anchor"]) >= 0:
		return
	for top in town.ON_WALL:
		if not town.has_blueprint(top):
			continue
		var price: Dictionary = town.price(top, b["anchor"])
		var words: PackedStringArray = []
		for good in price:
			words.append("%d %s" % [int(price[good]), Kit.words(str(good)).to_lower()])
		model["tiles"].append({"id": "top_" + top, "icon": TOPS[top], "title": BuildingInfo.name_of(world.config["content"], top), "text": " · ".join(words.slice(0, 2)) + ("\n" + " · ".join(words.slice(2)) if words.size() > 2 else "")})

const TOPS := {"gate": "door-open", "guard_tower": "crosshair", "fire_tower": "flame", "cannon_tower": "cannon", "mortar_tower": "powder"}

static func _defence(world, model: Dictionary, b: Dictionary, _index: int) -> void:
	var sim = world.sim
	var most := roundi(sim.combat.building_most(b))
	var left := ceili(sim.combat.building_left(b) * most)
	model["bars"].append({"label": "Strength", "value": left, "max": most, "text": "%d/%d" % [left, most]})
	var facts: Array = BuildingInfo.tower_facts(sim.config["content"], str(b["kind"]), int(b.get("level", 1)))
	if facts.is_empty():
		return
	# Here the last one says what there is, not what a shot takes.
	var spec: Dictionary = world.settlement.level_spec(b["kind"], int(b.get("level", 1)))
	var burns: bool = spec.has("bursts")
	var eats := str(spec.get("loads", "fuel")) if burns else "ammo"
	var have: int = sim.inventory.available(eats) if burns else sim.strategy.ammo_total()
	facts[-1] = {"good": eats, "text": str(have)}
	model["facts"] = facts
	if sim.trips.fitted.size() + sim.trips.parts.size() > 0:
		_parts(model, sim, sim.trips.tower_spot(b["anchor"]))
	if burns and have < 1 and int(sim.combat.charge.get(b["anchor"], 0)) <= 0:
		model["lines"].append("No fuel to spare: it cannot burn" if eats == "fuel" else "No %s to spare: it cannot shoot" % eats)
	elif not burns and have < int(spec.get("rounds", 1)):
		model["lines"].append("No ammo: it cannot shoot" if have == 0 else "Needs %d ammo for a shot" % int(spec["rounds"]))

static func _camp(world, model: Dictionary, b: Dictionary) -> void:
	var sim = world.sim
	var town = world.settlement
	var hid: String = town.holder_id("camp", b["anchor"])
	var spec: Dictionary = town.level_spec("camp", int(b.get("level", 1)))
	var slots := int(spec.get("slots", 1))
	var members: int = sim.job_board.camp_members(hid)
	model["lines"].append("Gatherers %d/%d" % [members, slots])
	var reach: Dictionary = sim.camp_reach_contents(hid)
	var trees := int(reach.get("trees", 0))
	var bushes := int(reach.get("bushes", 0))
	model["more_lines"].append("In reach: %d tree%s, %d bush%s" % [trees, "" if trees == 1 else "s", bushes, "" if bushes == 1 else "es"])
	_stock(model, sim)

## House card: the buffer of each supply the house uses and which one is missing.
static func _house(world, model: Dictionary, b: Dictionary) -> void:
	var sim = world.sim
	var housing = sim.housing
	var id: String = housing.house_id(b)
	var need: Dictionary = housing.daily_need(b)
	var missing: PackedStringArray = []
	for good in need:
		var have: int = housing.supply_count(id, str(good))
		var cap: int = maxi(int(need[good]), housing.buffer_cap(b, str(good)))
		var short: bool = have < int(need[good])
		# The first page only shows what it lacks.
		model["bars"].append({"label": str(good).capitalize(), "value": have, "max": cap, "text": "%d/%d" % [have, cap], "more": not short})
		if short:
			missing.append(str(good))
	var residents: int = housing.residents_of(id).size()
	model["facts"] = [{"icon": "bed", "text": "%d/%d" % [residents, housing.beds_of(b)]}]
	# What the people here enjoy: bright while they have it, pale while they long for it.
	for good in Comforts.goods_for(housing.content, b):
		model["facts"].append({"good": str(good), "pale": not Comforts.enjoys(housing, id, str(good))})
		if not need.has(good):
			var room: int = housing.buffer_cap(b, str(good))
			model["bars"].append({"label": str(good).capitalize(), "value": housing.supply_count(id, str(good)), "max": room, "text": "%d/%d" % [housing.supply_count(id, str(good)), room], "more": true})
	var extra := roundi(Comforts.bonus(housing, id) * 100.0)
	if extra > 0:
		model["facts"].append({"icon": "hammer", "text": "+%d%%" % extra, "tint": Color("#1a7544")})
	if not missing.is_empty():
		model["lines"].append({"text": "Missing: " + ", ".join(missing), "id": "why"})

## Person card: name, trait, tier, job, what they are doing, and a pin.
static func person(world, id: int, pin_pending: bool) -> Dictionary:
	var sim = world.sim
	if id < 0 or id >= sim.workers.size():
		return {}
	var w = sim.workers[id]
	var trait_name := ""
	for t in world.config["content"]["roles"].get("traits", []):
		if str(t.get("id", "")) == str(w.survivor_trait):
			trait_name = str(t.get("name", ""))
	var job: String = Roles.job_of(w.requested_role)
	var doing := WhyChain.doing(w)
	if str(w.wait_reason) != "":
		doing = WhyChain.reason_words(str(w.wait_reason))
	elif w.task == "operator" and sim.stations.has(str(w.job.get("station", ""))):
		doing = name_of(sim.stations[str(w.job["station"])].kind)
	var lines: Array = [{"text": "%s · %s" % [name_of(job), doing], "id": "why"}]
	var more: Array = []
	if w.workplace != "":
		more.append("Pinned to the %s" % name_of(Hubs.kind_of(str(w.workplace))))
	if w.health_status != "healthy":
		lines.append(name_of(str(w.health_status)))
	var model := {"title": w.person_name if w.person_name != "" else "Worker R%d" % (id + 1), "badge": str(w.tier).capitalize().trim_suffix("s"), "lines": lines, "more_lines": more, "bars": [], "steppers": [], "chips": [], "buttons": []}
	if WhyChain.waiting(w) and sim._wait_reason(w) in ["enough stored", "storage full"]:
		model["facts"] = [{"icon": "package", "text": "%d/%d" % [sim.inventory.stock_total(), sim.inventory.storage_capacity]}]
	if trait_name != "":
		more.insert(0, trait_name)
	model["buttons"].append({"id": "pin_cancel" if pin_pending else "pin_person", "caption": "Tap a building…" if pin_pending else "Pin to building", "primary": false, "more": not pin_pending})
	return model

## Field card: "Wood field · 64/120 · full again in ~2 days".
static func field(world, node_id: String) -> Dictionary:
	var kind := node_id.get_slice("_", 0)
	for row in world.sim.facts.field_rows():
		if str(row["kind"]) == kind:
			var left := int(row["left"])
			var most := int(row["max"])
			var again := "full" if left >= most else ("never regrows" if int(row["regrow"]) <= 0 else "full again in ~%d days" % int(row["regrow"]))
			return {"title": "%s field" % kind.capitalize(), "lines": ["%d/%d · %s" % [left, most, again]], "bars": [{"label": "Left", "value": left, "max": most, "text": "%d/%d" % [left, most]}], "steppers": [], "chips": [], "buttons": []}
	return {}

# --- Stage 2: the Map's cards (section, village, nest) and the goal card ----------------------------
const StrategyPanel = preload("res://scripts/ui/strategy_panel.gd")
const Settlement = preload("res://scripts/systems/settlement.gd")
const ReleaseGate = preload("res://scripts/core/release_gate.gd")
const UiTeaching = preload("res://scripts/ui/ui_teaching.gd")
const SectionCard = preload("res://scripts/ui/section_card.gd")
const Growth = preload("res://scripts/sim/sim_growth.gd")
const Hubs = preload("res://scripts/sim/sim_hubs.gd")
const EngineersRoad = preload("res://scripts/core/engineers_road.gd")
## A storage ring is a round trip this short (seconds at a worker's walking speed).
const RING_SECONDS := 30.0

static func cost_words(cost: Dictionary) -> String:
	var parts: PackedStringArray = []
	for g in cost:
		parts.append("%d %s" % [int(cost[g]), str(g)])
	return " ".join(parts)

## Section card (Stage 3, M4-11: scripts/ui/section_card.gd): contents, claim cost, checklist with the
## first blocker on top, "Far from storage" and [Claim this land · cost]. `round_trip` is the walk to the
## nearest hub and back in seconds (< 0 = worked out there).
static func section(world, s: Vector2i, round_trip: float = -1.0) -> Dictionary:
	return SectionCard.model(world, s, round_trip)

## Village card: name, how good a friend and what it asks for; what it sells and wants waits behind More.
static func village(world, id: String) -> Dictionary:
	var nb = world.sim.neighbors
	if not nb.places.has(id):
		return {}
	if not nb.found(id):
		return {"title": "SOMEONE LIVES HERE", "lines": ["Walk there to meet them."], "bars": [], "steppers": [], "chips": [], "buttons": []}
	var d: Dictionary = nb.def(id)
	var stock: Dictionary = nb.places[id].get("stock", {})
	var sells: PackedStringArray = []
	for good in d.get("sells", {}):
		if ReleaseGate.good_shown(world.sim, str(good)):
			sells.append("%s (%s)" % [str(good), nb.level_word(nb.deal_level(id, str(good), false), false).to_lower()])
	var wants: PackedStringArray = []
	for good in d.get("wants", {}):
		if ReleaseGate.good_shown(world.sim, str(good)):
			wants.append("%s (%s)" % [str(good), nb.level_word(nb.deal_level(id, str(good), true), true).to_lower()])
	var more: Array = [str(d.get("trait", ""))]
	if not sells.is_empty():
		more.append("Sells " + " · ".join(sells))
	if not wants.is_empty():
		more.append("Wants " + ", ".join(wants))
	var opened: bool = nb.opened(id)
	var model := {"title": str(d["name"]), "friend": nb.friend_view(id), "lines": [] if opened else ["Walk there or build a Trading post."], "more_lines": more, "bars": [], "steppers": [], "chips": [], "buttons": []}
	var help: Dictionary = NeighborPanel.defence(world.sim, id)
	if not help.is_empty():
		model["facts"] = [{"icon": help["icon"], "text": help["text"], "tint": Kit.GOOD if help["on"] else Kit.QUIET}]
	var love: String = NeighborPanel.loves(world.sim, id)
	if love != "":
		model["lines"].append(love)
	var deal: String = NeighborPanel.swaps(world.sim, id)
	if deal != "":
		model["lines"].append(deal)
		if opened and world.sim.dealer.swapping(id):
			model["lines"].append("✓ Your traders swap here")
		elif opened:
			model["buttons"].append({"id": "swap", "caption": "Swap %s for %s" % [Kit.words(nb.swap_of(id)["takes"]).to_lower(), Kit.words(nb.swap_of(id)["gives"]).to_lower()]})
	var order: Dictionary = world.sim.village_orders.view(id)
	if not order.is_empty():
		model["order"] = {"lines": order["lines"].map(func(l): return {"good": str(l["good"]), "text": "%d/%d" % [int(l["done"]), int(l["need"])]}), "coins": int(order["coins"])}
	if opened:
		RoadCard.add_to(model, world.sim.roads.row(id))
		model["buttons"].append({"id": "trade", "caption": "Trade", "primary": true})
	return model

## Goal card (Stage 2: a Card, no dialog): the next tier and one ✓/✗ line per step; the first-steps list
## while the goal row still teaches.
static func goal(world) -> Dictionary:
	var model := {"title": "", "lines": [], "bars": [], "steppers": [], "chips": [], "buttons": []}
	if world.ui_teaching.active(world):
		model["title"] = "FIRST STEPS"
		for step in UiTeaching.STEPS:
			model["lines"].append(("✓ " if world.ui_teaching.done.has(step["id"]) else "✗ ") + world.ui_teaching.text_of(step, world))
		return model
	var sim = world.sim
	var tiers: Array = world.config["content"]["tiers"]["tiers"]
	match str(sim.housing.settlement_tier):
		"survivors":
			var need: int = int(tiers[1]["reached_when"]["people_in_supplied_houses"])
			var have: int = sim.housing.housed_count(1)
			model["title"] = "NEXT TIER · Settlers"
			model["lines"].append("%s %d people in supplied houses (%d/%d)" % ["✓" if have >= need else "✗", need, mini(have, need), need])
		"settlers":
			var need2: Dictionary = tiers[2]["reached_when"]
			var settlers: int = sim.housing.housed_count(1)
			var wanted := int(need2["settlers"])
			var l2: bool = sim.housing.has_supplied_house(int(need2["house_level"]))
			model["title"] = "NEXT TIER · Engineers"
			model["lines"].append("%s %d Settlers in supplied houses (%d/%d)" % ["✓" if settlers >= wanted else "✗", wanted, mini(settlers, wanted), wanted])
			model["lines"].append("✓ A supplied L%d house" % int(need2["house_level"]) if l2 else "✗ A supplied L%d house (needs %d tools)" % [int(need2["house_level"]), int(world.settlement.cost("house", int(need2["house_level"])).get("tools", 1))])
			# Stage 3 (two roads): the shorter road to tools for this town, with both estimates.
			var road: Dictionary = EngineersRoad.choose(EngineersRoad.facts(sim))
			if str(road["road"]) != "done":
				model["lines"].append("→ next: " + str(road["next"]))
				var road_line: String = EngineersRoad.card_line(road)
				if road_line != "" and str(road["road"]) != "house":
					model["lines"].append(road_line)
		"engineers":
			model["title"] = "NEXT TIER · Pioneers"
			for need in sim.housing.next_tier()["needs"]:
				model["lines"].append("%s %s" % ["✓" if need["done"] else "✗", need["text"]])
		_:
			model["title"] = "GOAL"
			model["lines"].append("Keep your outpost supplied and growing")
	# M5-02: where the next person comes from, and the three sources.
	model["lines"].append(Growth.next_line(sim))
	model["lines"].append(Growth.sources_line(sim))
	ambitions(world, model)
	return model

## Stage 3 (M5-01, U10/U30): the Ambitions section of the goal card: the open cards with their progress and
## reward, and one Swap button per card (any card, any time). Nothing shows until the board is open.
static func ambitions(world, model: Dictionary) -> void:
	var board = world.sim.get("ambitions")
	if board == null or not board.active:
		return
	var rows: Array = board.rows()
	model["lines"].append("AMBITIONS (pick any)" if not rows.is_empty() else "AMBITIONS · all done for now")
	for row in rows:
		var amount := ""
		if int(row["target"]) > 1:
			var filled := int(floor(5.0 * float(row["progress"]) / float(row["target"])))
			amount = " %s%s %d/%d" % ["▓".repeat(filled), "░".repeat(5 - filled), int(row["progress"]), int(row["target"])]
		model["lines"].append("%d · %s%s · %s" % [int(row["slot"]) + 1, str(row["text"]), amount, str(row["reward"])])
		model["buttons"].append({"id": "ambition_swap_%d" % int(row["slot"]), "caption": "⟳ Swap %d" % (int(row["slot"]) + 1)})
