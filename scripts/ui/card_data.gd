extends RefCounted
## Card models (M2-07/M2-08): what the selection card shows, built from sim snapshots only. Each function
## returns the model scripts/ui/components/card.gd renders; none of them changes the game.
## First page: what you would tap for. The rest waits behind More.
const ProductionMap = preload("res://scripts/core/production_map.gd")
const BuildingInfo = preload("res://scripts/ui/building_info.gd")
const Roles = preload("res://scripts/core/roles.gd")
const Kit = preload("res://scripts/ui/kit.gd")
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
	var model := {"title": BuildingInfo.name_of(content, kind), "badge": "L%d" % level, "lines": [], "more_lines": [BuildingInfo.about(content, kind)], "bars": [], "tiles": [], "steppers": [], "chips": [], "buttons": []}
	var sid: String = sim.station_id(kind, b["anchor"])
	var inv = sim.inventory
	if sim.stations.has(sid):
		_station(world, model, sid, sim.stations[sid])
	elif kind == "camp":
		_camp(world, model, b)
	elif town.HOLDER_KINDS.has(kind):
		var hid: String = town.holder_id(kind, b["anchor"])
		model["bars"].append({"label": "Stored", "value": inv.holder_total(hid), "max": inv.holder_capacity(hid), "text": "%d/%d" % [inv.holder_total(hid), inv.holder_capacity(hid)]})
		var filter: Array = inv.holder_filter(hid)
		if not filter.is_empty():
			model["more_lines"].append("Only " + ", ".join(filter))
		if kind == "drop_point":
			# Only a cart that cannot unload is news.
			var stuck: bool = sim.carts.carts.has(hid) and bool(sim.carts.carts[hid]["blocked"])
			model["lines" if stuck else "more_lines"].append(cart_line(sim, hid))
		else:
			# M4-12 hub card: what the hub holds and which buildings use it (it is their nearest hub).
			model["more_lines"].append(hub_holds_line(world, hid))
			model["more_lines"].append(Hubs.users_line(sim, hid))
	elif sim.housing.is_house(b):
		_house(world, model, b)
	elif sim.feast.is_table(b):
		_table(sim, model, sim.feast.id_of(b))
	var next_level := level + 1
	if next_level <= town.max_level(kind) and town.site_at(b["anchor"]) < 0:
		var cost: Dictionary = town.cost(kind, next_level)
		for g in cost:
			model["chips"].append({"good": str(g), "text": str(int(cost[g]))})
		var gain := BuildingInfo.gain_line(content, kind, next_level)
		# A machine's next level is about running by itself; the rest of its gains are on the Build card.
		var note := "Level %d %s" % [next_level, gain.get_slice(" · ", 0) if sim.stations.has(sid) else gain]
		if sim.stations.has(sid) and sim.stations[sid].special == "alone":
			note = "Level %d is twice as fast" % next_level
		model["more_lines"].append(note)
		# While the card asks for a choice, the next level waits behind More.
		var asking: bool = model["tiles"].any(func(t): return str(t["id"]).begins_with("special_") and not bool(t.get("more", false)))
		model["chips_more"] = asking
		model["buttons"].append({"id": "upgrade", "caption": "Upgrade", "primary": true, "more": asking})
	model["buttons"].append({"id": "demolish", "caption": "Tap again to remove" if armed else "Demolish", "more": true})
	return model

## Where a Drop point's goods go and what its cart is doing now.
static func cart_line(sim, hid: String) -> String:
	if not sim.carts.carts.has(hid):
		return "Its cart arrives in a moment"
	var cart: Dictionary = sim.carts.carts[hid]
	if bool(cart["blocked"]):
		return "Cart waits: every store it can reach is full. Build a Warehouse."
	var goal: Dictionary = sim.carts.destination(hid)
	var store := str(goal.get("target", ""))
	if store == "":
		return "Its cart has no store to go to"
	var name := "HQ" if store == sim.inventory.HQ_ID else BuildingInfo.name_of(sim.config["content"], Hubs.kind_of(store))
	var load: int = sim.carts.units(cart["load"])
	var doing := "cart is here"
	match str(cart["state"]):
		"out":
			doing = "cart on its way with %d" % load
		"back":
			doing = "cart coming back"
	return "Goes to %s, %d s away · %s" % [name if name == "HQ" else "the " + name, roundi(float(goal["seconds"])), doing]

## "Holds wood 24 · food 12 · planks 6" (the largest stocks first, at most four), or "Empty".
static func hub_holds_line(world, hid: String) -> String:
	var stock: Dictionary = world.sim.inventory.holder_stock(hid)
	var goods: Array = []
	for g in stock:
		if int(stock[g]) > 0:
			goods.append(str(g))
	goods.sort_custom(func(a, b): return int(stock[a]) > int(stock[b]) or (int(stock[a]) == int(stock[b]) and a < b))
	var parts: PackedStringArray = []
	for g in goods.slice(0, 4):
		parts.append("%s %d" % [str(g).replace("_", " "), int(stock[g])])
	return ("Holds " + " · ".join(parts)) if not parts.is_empty() else "Empty"

static func _station(world, model: Dictionary, sid: String, st) -> void:
	var sim = world.sim
	var content: Dictionary = world.config["content"]
	_recipes(model, sim, st)
	model["recipe"] = {"in": _pairs(content, st.recipe_in), "out": _pairs(content, st.recipe_out), "seconds": float(st.batch_seconds())}
	_specials(model, st)
	_parts(model, sim, sid)
	model["bars"].append({"label": "In", "value": st.input_total(), "max": st.input_capacity, "text": "%d/%d" % [st.input_total(), st.input_capacity], "more": true})
	model["bars"].append({"label": "Out", "value": st.output_total(), "max": st.output_capacity, "text": "%d/%d" % [st.output_total(), st.output_capacity], "more": true})
	var names: PackedStringArray = []
	for w in sim.workers:
		if (w.job.get("type") == "operate" and w.job.get("station") == sid) or w.workplace == sid:
			names.append("%s%s" % [w.person_name if w.person_name != "" else "R%d" % (w.recruit_id + 1), " (pinned)" if w.workplace == sid else ""])
	var taken: int = sim.job_board.spots_taken(sid)
	model["steppers"].append({"id": "staff", "label": "Makers", "text": "%d/%d" % [taken, st.spots], "can_minus": taken > 0, "can_plus": taken < st.spots})
	if not names.is_empty():
		model["more_lines"].append(", ".join(names))
	if st.own_rate() > 0.0:
		model["more_lines"].append("Runs by itself" if st.own_rate() == 1.0 else "Runs by itself at %d%%" % roundi(st.own_rate() * 100.0))
	# One line, and only when it does not work; a tap on it says why.
	if str(st.state) != "working":
		model["lines"].append({"text": ProductionMap.station_reason(sim, st), "id": "why"})
	if not st.recipe_out.is_empty() and sim.inventory.KINDS.has(st.recipe_out.keys()[0]):
		var product := str(st.recipe_out.keys()[0])
		var board = sim.job_board
		var limit: int = board.base_limit(product)
		var order := int(board.orders.get(product,0))
		model.steppers.append({"id":"order","label":"Refill up to","text":"Off" if order==0 else str(order),"can_minus":order>0,"can_plus":order<9999,"more":true})
		if order>0:
			var target: int = board.effective_limit(product)
			var stored: int = sim.inventory.stock_of(product)
			model.more_lines.append("%s · %d stored · target %d" % [name_of(product),stored,target])
			if target<order:
				model.more_lines.append("Raise the base limit for a larger order.")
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
				model.more_lines.append("All orders need · " + ", ".join(missing))
			elif stored<target and sim.inventory.free_storage()==0:
				model.more_lines.append("Storage is full")
			model.buttons.append({"id":"order_cancel","caption":"Cancel stock order","more":true})
		var auto: bool = board.is_auto(product)
		var shown := "no limit" if limit < 0 else ("auto (%d)" % limit if auto else str(limit))
		# Stage 1: + past the top (the town's storage) is "no limit", the player's choice to store all of it.
		model["steppers"].append({"id": "limit", "label": "Base limit" if order>0 else "Keep %s" % ProductionMap.good_name(content, product), "text": shown, "can_minus": limit != 0, "can_plus": limit >= 0, "more": true})
		if not auto:
			model["buttons"].append({"id": "limit_auto", "caption": "Keep %s: auto" % ProductionMap.good_name(content, product), "more": true})
		if limit >= 0:
			model["buttons"].append({"id": "limit_none", "caption": "Keep %s: no limit" % ProductionMap.good_name(content, product), "more": true})
	if not st.yesterday.is_empty():
		model["state"] = {"label": "Yesterday", "shares": st.yesterday.duplicate()}

## Pictures of what this machine can make: a tap switches at once, a locked one opens its skill.
## One that cannot be anything else shows none.
static func _recipes(model: Dictionary, sim, st) -> void:
	var chips: Array = sim.skills.recipe_chips(st)
	if chips.size() < 2:
		return
	model["recipes"] = []
	for chip in chips:
		var good := str(chip["good"])
		var pack: bool = not sim.inventory.KINDS.has(good)
		model["recipes"].append({"id": ("recipe:" + str(chip["id"])) if chip["open"] else ("open_perk:" + str(chip["perk"])), "good": good, "from": chip["from"],
			"picked": chip["chosen"], "locked": not chip["open"], "pack": pack, "name": name_of(str(chip["id"]) if pack else good)})

## What this machine can be from level 2 on. On the first page until the player picked; then the title says it
## and the choice waits behind More.
static func _specials(model: Dictionary, st) -> void:
	if not st.can_specialise():
		return
	for id in st.specials:
		var rule: Dictionary = st.special_rules[id]
		model["tiles"].append({"id": "special_" + str(id), "icon": str(rule["icon"]), "title": str(rule["name"]), "text": str(rule["text"]), "picked": st.special == id, "more": st.special != ""})
	if st.special != "":
		model["badge"] = "%s · %s" % [model["badge"], st.special_rules[st.special]["name"]]

## Parts from trips: what sits in this machine, and behind More what could.
static func _parts(model: Dictionary, sim, sid: String) -> void:
	var trips = sim.trips
	var here := str(trips.fitted.get(sid, ""))
	for id in trips.part_rules():
		var free := int(trips.parts.get(id, 0))
		if free <= 0 and here != id:
			continue
		var rule: Dictionary = trips.part_rules()[id]
		model["tiles"].append({"id": "part_" + str(id), "icon": str(rule["icon"]), "title": "%s%s" % [rule["name"], " ×%d" % free if free > 0 else ""], "text": str(rule["text"]), "picked": here == id, "more": true})
	if here != "":
		model["facts"] = [{"icon": str(trips.part_rules()[here]["icon"]), "text": str(trips.part_rules()[here]["name"]), "tint": Color("#ffe4a8")}]
	elif not trips.parts.is_empty():
		model["buttons"].append({"id": "parts", "caption": "Fit a part"})

## Feast table: one picture for each dish, how much of it lies there, and what it adds.
static func _table(sim, model: Dictionary, id: String) -> void:
	var feast = sim.feast
	model["badge"] = ""
	for good in feast.dishes():
		var on: bool = feast.picked(id).has(good)
		model["tiles"].append({"id": "dish_" + str(good), "good": str(good), "text": "%d/%d · +%d%%" % [mini(feast.held(id, good), feast.need(good)), feast.need(good), int(feast.dishes()[good]["percent"])], "picked": on})
	if feast.percent() > 0:
		model["lines"].append("♥ +%d%% work and walking · %d day%s" % [feast.percent(), feast.days_left(), "" if feast.days_left() == 1 else "s"] + (", then +%d%%" % int(feast.feasts[1]) if feast.feasts.size() > 1 else ""))
	elif feast.picked(id).is_empty():
		model["lines"].append("Pick what Haulers should bring")
	var ready: int = feast.ready_percent(id)
	model["buttons"].append({"id": "feast", "caption": "Feast +%d%%" % ready if ready > 0 else "Feast", "primary": ready > 0, "disabled": ready <= 0})

static func _camp(world, model: Dictionary, b: Dictionary) -> void:
	var sim = world.sim
	var town = world.settlement
	var hid: String = town.holder_id("camp", b["anchor"])
	var spec: Dictionary = town.level_spec("camp", int(b.get("level", 1)))
	var slots := int(spec.get("slots", 1))
	var members: int = sim.job_board.camp_members(hid)
	model["lines"].append("Gatherers %d/%d" % [members, slots])
	var reach: Dictionary = sim.camp_reach_contents(hid)
	model["more_lines"].append("In reach: %d trees, %d bushes" % [int(reach.get("trees", 0)), int(reach.get("bushes", 0))])
	var inv = sim.inventory
	model["bars"].append({"label": "Stored", "value": inv.holder_total(hid), "max": inv.holder_capacity(hid), "text": "%d/%d" % [inv.holder_total(hid), inv.holder_capacity(hid)]})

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
	if not missing.is_empty():
		model["lines"].append({"text": "Missing: " + ", ".join(missing), "id": "why"})
	# What makes life good here, and what would.
	var extra: float = Comforts.bonus(housing, id)
	var open: PackedStringArray = []
	for good in Comforts.goods_for(housing.content, b):
		if Comforts.enjoys(housing, id, good):
			continue
		open.append("%s (%s)" % [str(good).capitalize(), BuildingInfo.source_words(housing.content, good, world.sim)])
	if extra > 0.0:
		model["facts"].append({"icon": "heart", "text": "+%d%% work" % roundi(extra * 100.0), "tint": Kit.HEART})
		model["more_lines"].append("Enjoys: " + ", ".join(PackedStringArray(Comforts.enjoyed(housing, id))))
	if not open.is_empty():
		model["more_lines"].append("Would enjoy: " + ", ".join(open))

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
	var doing := str(w.state).capitalize()
	if str(w.wait_reason) != "":
		doing = "Waiting: %s" % str(w.wait_reason)
	elif w.task == "operator" and sim.stations.has(str(w.job.get("station", ""))):
		doing = name_of(sim.stations[str(w.job["station"])].kind)
	elif w.task != "":
		doing = "%s · %s" % [doing, str(w.task)]
	var lines: Array = [{"text": "%s · %s" % [name_of(job), doing], "id": "why"}]
	var more: Array = []
	var cosy: float = Comforts.bonus(sim.housing, w.house_id)
	if cosy > 0.0:
		more.append("Good home: +%d%% work" % roundi(cosy * 100.0))
	if sim.feast.percent() > 0:
		more.append("Feast: +%d%%" % sim.feast.percent())
	if w.workplace != "":
		more.append("Pinned to %s" % str(w.workplace).replace("_", " "))
	if w.health_status != "healthy":
		lines.append(name_of(str(w.health_status)))
	var model := {"title": w.person_name if w.person_name != "" else "Worker R%d" % (id + 1), "badge": str(w.tier).capitalize(), "lines": lines, "more_lines": more, "bars": [], "steppers": [], "chips": [], "buttons": []}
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
const Comforts = preload("res://scripts/sim/sim_comforts.gd")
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

## Village card: name, hearts and what it asks for; what it sells and wants waits behind More.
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
			var band: String = nb.price_band(nb._factor(id, str(good), int(stock.get(good, 0))) * nb.buy_mult(id, str(good)))
			sells.append("%s %s" % [str(good), band])
	var wants: PackedStringArray = []
	for good in d.get("wants", {}):
		if ReleaseGate.good_shown(world.sim, str(good)):
			wants.append(str(good))
	var more: Array = [str(d.get("trait", ""))]
	if not sells.is_empty():
		more.append("Sells " + " · ".join(sells))
	if not wants.is_empty():
		more.append("Wants " + ", ".join(wants))
	var opened: bool = nb.opened(id)
	var model := {"title": str(d["name"]), "hearts": nb.friend_level(id) + 1, "lines": [] if opened else ["Walk to its stall to trade."], "more_lines": more, "bars": [], "steppers": [], "chips": [], "buttons": []}
	var order: Dictionary = world.sim.village_orders.view(id)
	if not order.is_empty():
		model["order"] = {"lines": order["lines"].map(func(l): return {"good": str(l["good"]), "text": "%d/%d" % [int(l["done"]), int(l["need"])]}), "gift": str(order["gift"]), "gift_color": str(world.sim.village_orders.gift_def(order["gift"]).get("color", "#ffffff")), "gifts": int(order["gifts"]), "coins": int(order["coins"])}
	if opened:
		model["buttons"].append({"id": "trade", "caption": "Trade", "primary": true})
	return model

## Nest strength (master 4.10 / M5-03): points = Σ ceil(2·hp / walker hp) over the living infected.
static func nest_points(world, nest: Dictionary) -> int:
	var clearing = world.sim.get("clearing")
	if clearing != null and clearing.has_method("nest_points"):
		return int(clearing.nest_points(nest))
	var walker_hp := float(world.config["combat"]["walker_hp"])
	var points := 0
	for e in nest["enemies"]:
		if e.is_alive():
			points += ceili(2.0 * float(e.hp) / maxf(1.0, walker_hp))
	return points

## Strength words (same scale for nest and group): small ≤ 5 · medium 6–10 · large 11+.
static func strength_word(points: int) -> String:
	return "small" if points <= 5 else ("medium" if points <= 10 else "large")

## Until the Stage 2 nest card lands (P1), a tapped nest shows its name, its infected and its strength.
static func nest(world, id: int) -> Dictionary:
	var nests: Array = world.sim.nests.nests
	if id < 0 or id >= nests.size():
		return {}
	var n: Dictionary = nests[id]
	var points := nest_points(world, n)
	return {"title": str(n["name"]).to_upper(), "lines": ["%d infected · %s (%d)" % [world.sim.nests.alive(n), strength_word(points), points]] if not n["cleared"] else ["Cleared"],
		"bars": [], "steppers": [], "chips": [], "buttons": []}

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
