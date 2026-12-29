extends RefCounted
## Model-level command executor. One entry point: apply(sim, command) -> Dictionary.
## Result: {ok: bool, reason: String, events: Array[Dictionary]}. Events tell views
## what to materialize (new worker, building, section) without the sim touching nodes.
## View-level gating (hero position, UI state) stays with the caller.
const Inventory = preload("res://scripts/core/slice_inventory.gd")
const Roles = preload("res://scripts/core/roles.gd")
const Autonomy = preload("res://scripts/systems/autonomy.gd")
const HeroWork = preload("res://scripts/sim/sim_hero_work.gd")

static func apply(sim, command: Dictionary) -> Dictionary:
	var result := {"ok": false, "reason": "", "events": []}
	match str(command.get("cmd", "")):
		"faction":
			_faction(sim, command, result)
		"strategy":
			_strategy(sim, command, result)
		"autonomy":
			_autonomy(sim, command, result)
		"risk":
			_risk(sim, command, result)
		"cache":
			_cache(sim, command, result)
		"hero":
			_hero(sim, command, result)
		"jobs":
			_jobs(sim, command, result)
		"raid":
			var called := {"ok": false, "reason": "Unknown raid action."}
			match str(command.get("action", "")):
				"bring":
					called = sim.raids.bring()
				"pay":
					called = sim.raids.pay()
				"help":
					called = sim.raids.hire_help()
				"ammo":
					called = sim.raids.buy_ammo()
			result["ok"] = called["ok"]
			result["reason"] = called["reason"]
		"gift":
			_done(result, sim.steps.take(str(command.get("id", ""))))
		"land_job":
			_done(result, sim.settlement.give_job(command.get("cell", Vector2i.MAX), str(command.get("job", ""))))
			if result["ok"]:
				sim.refresh_worker_intervals()
		"gear":
			_gear(sim, command, result)
		"guards":
			_guards(sim, command, result)
		"neighbor":
			var id := str(command.get("id", ""))
			var good := str(command.get("good", ""))
			var qty := int(command.get("qty", 1))
			var done: Dictionary
			match str(command.get("action", "")):
				"buy":
					done = sim.neighbors.buy(id, good, qty)
				"sell":
					done = sim.neighbors.sell(id, good, qty)
				"blueprint":
					done = sim.neighbors.buy_blueprint(id, str(command.get("building", "")))
				"hint":
					# Open map on the Trade sheet: the way to the nearest village shows on both maps.
					sim.neighbors.hinted = true
					done = {"ok": true, "reason": ""}
				_:
					done = {"ok": false, "reason": "Unknown trade action."}
			result["ok"] = done["ok"]
			result["reason"] = done["reason"]
		"order":
			_order(sim, command, result)
		"deal":
			_deal(sim, command, result)
		"road":
			# How many Guards keep the road to a village: {id, guards}.
			var sent: Dictionary = sim.roads.set_guards(str(command.get("id", "")), int(command.get("guards", 0)))
			result["ok"] = sent["ok"]
			result["reason"] = sent["reason"]
		"style":
			# All machines of a kind on level 5 work fast or fine: {kind, way}.
			result.merge(sim.styles.choose(str(command.get("kind", "")), str(command.get("way", ""))), true)
		"chores":
			# What the town does by itself: {name, on} | {leave: how much of everything stays in the store} |
			# {most: up to how many people it grows}.
			result["ok"] = sim.chores.set_leave(int(command["leave"])) if command.has("leave") else sim.chores.set_most(int(command["most"])) if command.has("most") else sim.chores.set_on(str(command.get("name", "")), bool(command.get("on", false)))
		"land":
			# People out on a land: {action: "settle", section, delta: 1 | -1} | {action: "raise" | "ahead", section}.
			var place: Variant = command.get("section")
			var done := {"ok": false, "reason": "Pick a land first."}
			if place is Vector2i:
				match str(command.get("action", "")):
					"settle":
						done = sim.out.settle(place, int(command.get("delta", 1)))
					"raise":
						done = sim.out.raise(place)
					"ahead":
						done = sim.out.ahead(place)
			result.merge(done, true)
		"master":
			# One Engineer looks after all buildings of a kind: {kind, action: "choose" | "free"}.
			result.merge(sim.masters.release(str(command.get("kind", ""))) if str(command.get("action", "")) == "free" else sim.masters.choose(str(command.get("kind", ""))), true)
		"squad":
			# Guards to a land of the valley: {action: "send", section, guards} | {action: "back", id}.
			var section: Variant = command.get("section")
			var gone := {"ok": false, "reason": "Unknown squad action."}
			match str(command.get("action", "")):
				"send":
					if section is Vector2i:
						gone = sim.squads.send(section, int(command.get("guards", 0)))
				"back":
					gone = sim.squads.call_back(int(command.get("id", 0)))
			result["ok"] = gone["ok"]
			result["reason"] = gone["reason"]
		"city":
			# The town beyond the pass: {action: "found"} | {action: "send", city, good, keep (below 0: this good stays
			# where it is)} | {action: "auto", good}: the cart decides again.
			match str(command.get("action", "")):
				"found":
					result.merge(sim.cities.found(), true)
				"send":
					result.merge(sim.cities.set_send(str(command.get("city", "")), str(command.get("good", "")), int(command.get("keep", -1))), true)
				"auto":
					result.merge(sim.cities.set_auto(str(command.get("good", ""))), true)
				_:
					result["reason"] = "Unknown city action."
		"skills":
			_skills(sim, command, result)
		"trips":
			_trips(sim, command, result)
		"power": # one of the three a beaten nest gives: {id}
			result.merge(sim.spoils.pick(str(command.get("id", ""))), true)
		"market":
			_market(sim, command, result)
		"army":
			_army(sim, command, result)
		"expedition":
			_expedition(sim, command, result)
		"frontier":
			_frontier(sim, command, result)
		"ambitions":
			# Stage 3 (M5-01): open the board, or swap one card (any card, any time).
			var amb: Dictionary
			match str(command.get("action", "")):
				"start":
					amb = sim.ambitions.start()
				"swap":
					amb = sim.ambitions.swap(int(command.get("slot", -1)))
				_:
					amb = {"ok": false, "reason": "Unknown ambitions action."}
			result["ok"] = bool(amb["ok"])
			result["reason"] = str(amb["reason"])
		_:
			result["reason"] = "Unknown command."
	return result

static func _event(result: Dictionary, type: String, data: Dictionary = {}) -> void:
	var event := data.duplicate()
	event["type"] = type
	result["events"].append(event)

static func _faction(sim, c: Dictionary, result: Dictionary) -> void:
	var faction = sim.faction
	var id := int(c.get("id", -1))
	var value := str(c.get("value", ""))
	var success := false
	if str(c.get("action", "")) in ["assign", "target"]:
		sim.autostaff.manual_change()
	match str(c.get("action", "")):
		"assign":
			success = faction.assign(id, value)
			if success:
				sim.workers[id].request_role(value)
		"target":
			success = faction.set_target(value, int(c.get("quantity", 0)))
		"recruit":
			faction.last_result = Growth.hire_problem(sim)
			if faction.last_result.is_empty():
				success = Growth.arrive(sim, sim.clock.day_index(), "hire")
				faction.last_result = "Hired a settler · 4 food spent." if success else "Could not hire."
	result["ok"] = success
	result["reason"] = faction.last_result
	if success and str(c.get("action", "")) == "assign":
		_event(result, "worker_changed", {"id": id})

## Units kept in a building that go back to storage when it is removed (house supplies, lamp fuel).
static func _goods_inside(sim, building: Dictionary) -> int:
	var goods := {}
	if sim.housing.is_house(building):
		goods = sim.housing.state_of(sim.housing.house_id(building))["supplies"]
	elif sim.daynight.is_lamp(building):
		return int(sim.daynight.lamp_fuel(sim.daynight.lamp_id(building)))
	var total := 0
	for good in goods:
		total += int(goods[good])
	return total

static func _strategy(sim, c: Dictionary, result: Dictionary) -> void:
	var strategy = sim.strategy
	var settlement = sim.settlement
	var faction = sim.faction
	var action := str(c.get("action", ""))
	var id := str(c.get("id", ""))
	var cell: Vector2i = c.get("cell", Vector2i.ZERO)
	var success := false
	match action:
		"upgrade":
			if id in ["ranged", "armor"]: # v36: weapons and armour are items (see _gear)
				result["reason"] = "Make weapons and armour in Gear."
				return
			success = strategy.buy(id, settlement.has_workbench())
		"equip":
			if id in ["standard", "hauler"]:
				success = strategy.equip_bag(id)
			elif id in ["melee", "ranged"]:
				success = strategy.equip_weapon(id)
			elif id in ["armor", "no_armor"]:
				success = strategy.equip_armor(id == "armor")
		"craft":
			strategy.last_result = "Bring scrap and stop near the ammo bench to operate it." if settlement.has_building("ammo_bench") else "Build an ammo bench (and own a ranged weapon) first."
		"store_ammo":
			success = strategy.store_ammo()
		"retrieve_ammo":
			success = strategy.retrieve_ammo()
		"cancel_site":
			var site_index: int = settlement.site_at(cell)
			if site_index < 0:
				settlement.last_result = "No construction site there."
			else:
				success = sim.cancel_site(settlement.sites[site_index]["id"])
				if success:
					_event(result, "site_cancelled")
		"demolish":
			if settlement.site_at(cell) >= 0:
				success = sim.demolish_site(settlement.sites[settlement.site_at(cell)]["id"])
				if success:
					_event(result, "site_cancelled")
				result["ok"] = success
				result["reason"] = settlement.last_result
				return
			var house_index: int = settlement.building_at(cell)
			# Everything must fit before anything is taken out of the building.
			var plan: Dictionary = settlement.demolition_preview(cell)
			var inside := _goods_inside(sim, settlement.buildings[house_index]) if house_index >= 0 else 0
			for good in plan["refund"]:
				inside += int(plan["refund"][good])
			if not plan["ok"] or sim.inventory.stock_total() + inside > int(plan["cap"]):
				settlement.last_result = plan["reason"] if not plan["ok"] else "Free storage for what is inside first."
				result["reason"] = settlement.last_result
				return
			if house_index >= 0 and sim.housing.is_house(settlement.buildings[house_index]):
				var hid: String = sim.housing.house_id(settlement.buildings[house_index])
				if not sim.housing.release(hid):
					settlement.last_result = "Free storage for the house supplies first."
					result["reason"] = settlement.last_result
					return
			if house_index >= 0 and sim.daynight.is_lamp(settlement.buildings[house_index]):
				if not sim.daynight.release_lamp(sim.daynight.lamp_id(settlement.buildings[house_index])):
					settlement.last_result = "Free storage for the lamp's fuel first."
					result["reason"] = settlement.last_result
					return
			var bench = sim.station_blocking_demolition(cell)
			if bench != null:
				settlement.last_result = "Empty the station before removing the building."
				result["reason"] = settlement.last_result
				return
			success = settlement.demolish(cell)
			if success:
				sim.sync_stations()
				sim.housing.refresh()
				for kind in faction.targets:
					faction.targets[kind] = mini(int(faction.targets[kind]), sim.inventory.storage_capacity)
				sim.autonomy.clamp_limits(sim.inventory)
				_event(result, "buildings_changed")
		"place":
			var outcome: String = settlement.place_or_plan(id, cell, bool(c.get("rotated", false)), sim.actor_points())
			success = not outcome.is_empty()
			if outcome == "site_placed":
				sim.sync_sites()
				_event(result, outcome, {"id": settlement.sites.back()["id"]})
			elif success:
				_event(result, outcome)
		"wall_side":
			var pieces := Walls.build(sim, cell, Walls.square_of(id), _tower(sim, c)) if cell in Walls.SIDES.values() else []
			success = not pieces.is_empty()
			if success:
				_event(result, "side_placed", {"anchors": pieces, "side": id.get_slice("_", 2)})
		"wall_all": # every open side
			var pieces := Walls.build_all(sim, _tower(sim, c))
			success = not pieces.is_empty()
			if success:
				_event(result, "side_placed", {"anchors": pieces, "side": "every"})
		"undo_side":
			success = Walls.undo(sim, c.get("cells", []))
			if success:
				_event(result, "plan_changed")
		"raise_side":
			var raised := Walls.raise(sim, cell, Walls.square_of(id)) if cell in Walls.SIDES.values() else 0
			success = raised > 0
			if success:
				_event(result, "side_raised", {"count": raised})
		"raise_all":
			var raised := Walls.raise_all(sim)
			success = raised > 0
			settlement.last_result = "" if success else "Nothing to raise"
			if success:
				_event(result, "side_raised", {"count": raised})
		"cancel_plans":
			for plan_id in c.get("cells", []):
				success = settlement.cancel_plan(str(plan_id)) or success
			if success:
				_event(result, "plan_changed")
		"cancel_plan", "reorder_plan":
			success = settlement.cancel_plan(id) if action == "cancel_plan" else settlement.reorder_plan(id, cell)
			if success:
				_event(result, "plan_changed")
		"pave":
			success = sim.place_paving(cell)
			if success:
				_event(result, "site_placed", {"id": settlement.sites.back()["id"]})
		"sew_bag":
			var shop: int = settlement.building_at_anchor(cell)
			success = shop >= 0 and settlement.buildings[shop]["kind"] == "workshop" and sim.strategy.sew_bag(int(settlement.buildings[shop].get("level", 1)))
			result["reason"] = sim.strategy.last_result if shop >= 0 else "No Workshop here."
			result["ok"] = success
			return
		"hero_pack":
			success = sim.strategy.equip_hero_pack()
			result["reason"] = sim.strategy.last_result
			result["ok"] = success
			return
		"upgrade_building":
			var outcome: String = settlement.upgrade_or_wait(cell)
			success = not outcome.is_empty()
			if outcome == "site_placed":
				sim.sync_sites()
				_event(result, outcome, {"id": settlement.sites.back()["id"]})
			elif success:
				_event(result, outcome)
		"buy_blueprint":
			success = settlement.buy_blueprint(id)
			if success:
				_event(result, "blueprint_bought", {"kind": id})
		"claim":
			# V2: outer valley land also costs coins (the nine home sections cost goods only).
			var coin_cost := claim_coins(sim, cell)
			if coin_cost > 0 and int(sim.neighbors.coins) < coin_cost:
				settlement.last_result = "Needs %d coins to claim land outside the home valley (you have %d)." % [coin_cost, int(sim.neighbors.coins)]
				result["reason"] = settlement.last_result
				return
			var second: Vector2i = settlement.with_it(cell)
			var hidden: Array = [cell, second].filter(func(s): return s != settlement.NO_SQUARE and not settlement.is_revealed(s))
			# The square that touches your land comes first: walls move out from there.
			if second != settlement.NO_SQUARE and not settlement.touches(cell):
				var far := cell
				cell = second
				second = far
				settlement.reveal(cell)
			success = settlement.claim(cell, faction.first_assigned)
			if not success: # nothing is seen for nothing
				for s in hidden:
					settlement.revealed.erase(s)
			if success:
				for s in hidden:
					settlement.reveal(s)
					_event(result, "revealed", {"section": s})
				sim.neighbors.coins -= coin_cost
				_event(result, "section_claimed", {"cell": cell})
				sim.raids.town_grew(cell)
				sim.skills.land_claimed(cell)
				var moves := Borders.push(sim, cell)
				if second != settlement.NO_SQUARE: # the other half of this land
					settlement.owned[second] = true
					if settlement.land.squares(cell).size() == 1:
						settlement.land.join(cell, second)
					settlement.revision += 1
					moves += Borders.push(sim, second)
				if settlement.land.has_jobs():
					var job: String = id if settlement.land.data["jobs"].has(id) else settlement.land.best_job(cell)
					settlement.give_job(cell, job)
					var brought: String = settlement.land.bring(sim, cell)
					if brought != "": # it stands at once, so it also works at once (found by the owner's "Save failed")
						sim.sync_stations()
						sim.housing.refresh()
					_event(result, "land_job", {"cell": cell, "job": job, "building": brought})
				if not moves.is_empty():
					_event(result, "walls_moved", {"cell": cell, "moves": moves})
				if sim.chores.does("walls"): # the new land gets its walls by itself
					var said: String = settlement.last_result
					var pieces := Walls.build_all(sim, sim.chores.tower if sim.chores.tower in Walls.towers(sim) else "", [cell, second])
					settlement.last_result = said
					if not pieces.is_empty():
						_event(result, "side_placed", {"anchors": pieces, "side": "new"})
	result["ok"] = success
	result["reason"] = settlement.last_result if action in ["place", "claim", "buy_blueprint", "demolish", "cancel_site", "upgrade_building", "pave", "cancel_plan", "reorder_plan", "cancel_plans", "wall_side", "wall_all", "undo_side", "raise_side", "raise_all"] else strategy.last_result
	if success:
		sim.refresh_worker_intervals()
		_event(result, "strategy_changed")

## The tower a side of walls comes with: what was picked, when it can be built. Kept for land that gets its walls by itself.
static func _tower(sim, c: Dictionary) -> String:
	var kind := str(c.get("tower", ""))
	if kind != "" and not kind in Walls.towers(sim):
		kind = ""
	sim.chores.tower = kind
	return kind

## Village orders: {action: "accept", id, on} | "pick" | "swap" | "give" | {action: "route", id, trader}.
static func _order(sim, c: Dictionary, result: Dictionary) -> void:
	var id := str(c.get("id", ""))
	var done := {"ok": false, "reason": "Unknown order action."}
	match str(c.get("action", "")):
		"accept":
			done = sim.village_orders.accept(id, bool(c.get("on", true)))
		"pick":
			done = sim.village_orders.pick(id)
		"swap":
			done = sim.village_orders.swap(id)
		"give":
			done = sim.village_orders.give(id)
		"route":
			var trader := int(c.get("trader", -1))
			done = sim.village_orders.route(id, trader)
			if done["ok"]:
				_event(result, "worker_changed", {"id": trader})
	result["ok"] = done["ok"]
	result["reason"] = done["reason"]

## Trade: {action: "say" | "mark" | "buy_at" | "buy_now" | "buy_site" (see below)} | {action: "order", id, on} | {action: "crew", value} | {action: "swap", id}.
static func _deal(sim, c: Dictionary, result: Dictionary) -> void:
	var done := {"ok": false, "reason": "Unknown trade action."}
	match str(c.get("action", "")):
		"say":
			# At which price or better: {good, side: "buy" | "sell", value: 1-5, 0 = not at all}.
			done = sim.dealer.say(str(c.get("good", "")), str(c.get("side", "")), int(c.get("value", 0)))
		"mark":
			# {good, mark: "floor" (bought below it) | "top" (sold above it), value in units, -1 = by itself}.
			done = sim.dealer.set_mark(str(c.get("good", "")), str(c.get("mark", "")), int(c.get("value", -1)))
		"buy_at":
			done = sim.dealer.buy_at(str(c.get("id", "")), str(c.get("good", "")), int(c.get("qty", 0)))
		"buy_now":
			done = sim.dealer.buy_now(str(c.get("good", "")), int(c.get("qty", 0)))
		"buy_site":
			done = sim.dealer.buy_for_site(str(c.get("id", "")))
		"order":
			done = sim.dealer.order(str(c.get("id", "")), bool(c.get("on", true)))
		"crew":
			done = sim.dealer.set_crew(int(c.get("value", 0)))
		"swap":
			done = sim.dealer.swap(str(c.get("id", "")))
	result["ok"] = done["ok"]
	result["reason"] = done["reason"]

## Skills: {action: "learn" | "list" | "unlist", id}; the list is what the town buys next. With coins: true (here, for gear and for hiring) coins stand in for short goods.
static func _skills(sim, c: Dictionary, result: Dictionary) -> void:
	var done := {"ok": false, "reason": "Unknown skills action."}
	match str(c.get("action", "")):
		"learn":
			done = sim.skills.learn(str(c.get("id", "")), c.get("coins") == true)
		"list":
			done = sim.skills.list_add(str(c.get("id", "")))
		"unlist":
			done = sim.skills.list_drop(str(c.get("id", "")))
	result["ok"] = bool(done["ok"])
	result["reason"] = str(done["reason"])

## Trips: {action: "send", place, guards, stage, along, crew: [ids]} | "back" | {action: "fit", station, part} ("" takes the part out).
static func _trips(sim, c: Dictionary, result: Dictionary) -> void:
	var done := {"ok": false, "reason": "Unknown trip action."}
	match str(c.get("action", "")):
		"send":
			done = sim.trips.send(str(c.get("place", "")), int(c.get("guards", 0)), int(c.get("stage", 0)), c.get("along", {}), c.get("crew", []))
		"back":
			done = sim.trips.call_back()
		"join":
			done = sim.trips.join(str(c.get("part", "")))
		"fit":
			done = sim.trips.fit(str(c.get("station", "")), str(c.get("part", "")))
	result["ok"] = bool(done["ok"])
	result["reason"] = str(done["reason"])

static func _autonomy(sim, c: Dictionary, result: Dictionary) -> void:
	var autonomy: Autonomy = sim.autonomy
	var kind := str(c.get("kind", ""))
	var value := int(c.get("value", 0))
	match str(c.get("action", "")):
		"enabled":
			if not value in [0, 1]:
				return
			autonomy.enabled = value == 1
		"keep":
			if not Inventory.RAW3.has(kind) or value < 0 or value > sim.inventory.storage_capacity:
				return
			autonomy.keep[kind] = value
		"advance":
			if not autonomy.start(sim, kind, value):
				result["reason"] = autonomy.stop_reason
				return
			result["reason"] = "Advancing to " + kind + " objective."
		_:
			return
	result["ok"] = true

## Stage 2: the only risk command left completes a found opportunity site (survivor or trader).
static func _risk(sim, c: Dictionary, result: Dictionary) -> void:
	var risk = sim.risk
	var index := int(c.get("index", 0))
	var success := false
	match str(c.get("action", "")):
		"site_reward":
			# M5-02: the stranded survivor is a rescue and shares the day's newcomer limit.
			if index == 1 and not Growth.rescue_allowed(sim):
				risk.last_result = "Someone already joined today. The survivor will come with you tomorrow."
				result["reason"] = risk.last_result
				return
			var id: int = risk.claim_site(index, sim.inventory, sim.faction)
			success = id != -2
			if id >= 0:
				var rescued = sim.admit_worker(id)
				if index == 1:
					Growth.record_rescue(sim)
					# They follow the hero home (from the site); no bed free means they sleep at HQ.
					if index < risk.sites.size() and not sim.settlement.worker_path(risk.sites[index], sim.settlement.HQ).is_empty():
						rescued.position = risk.sites[index]
						rescued._start_role()
				_event(result, "worker_admitted", {"id": id})
	result["ok"] = success
	result["reason"] = risk.last_result

## Items: {action: "buy", kind} | "repair", id | {action: "wear", id, guard} (guard 0 = the hero) | {action: "off", slot}.
static func _gear(sim, c: Dictionary, result: Dictionary) -> void:
	var done := {"ok": false, "reason": "Unknown item action."}
	match str(c.get("action", "")):
		"buy":
			done = sim.gear.buy(str(c.get("kind", "")), c.get("coins") == true)
		"repair":
			done = sim.gear.repair(int(c.get("id", 0)), c.get("coins") == true)
		"repair_all":
			done = sim.gear.repair_all(c.get("coins") == true)
		"arm_best":
			done = sim.gear.arm_best()
		"improve":
			done = sim.gear.improve(int(c.get("id", 0)), c.get("coins") == true)
		"form": # {id, form: "big" | "crowd"}
			done = sim.gear.take_form(int(c.get("id", 0)), str(c.get("form", "")), c.get("coins") == true)
		"wear":
			done = sim.gear.wear_item(int(c.get("id", 0)), int(c.get("guard", 0)))
		"off":
			done = sim.gear.take_off(str(c.get("slot", "")))
	result.merge(done, true)

## Guards: {action: "hire", kind} | "dismiss", id | {action: "order", value: "home" | "follow"}.
static func _guards(sim, c: Dictionary, result: Dictionary) -> void:
	var done := {"ok": false, "reason": "Unknown guard action."}
	match str(c.get("action", "")):
		"hire":
			done = sim.guards.hire(str(c.get("kind", "")), c.get("coins") == true)
		"dismiss":
			done = sim.guards.dismiss(int(c.get("id", 0)))
		"order":
			done = sim.guards.set_order(str(c.get("value", "")))
	result.merge(done, true)

static func _cache(sim, c: Dictionary, result: Dictionary) -> void:
	var kind := str(c.get("kind", ""))
	var amount := int(c.get("amount", 10))
	var moved := 0
	match str(c.get("action", "")):
		"cache":
			moved = sim.inventory.cache_stock(kind, amount)
		"recover":
			moved = sim.inventory.recover_cache(kind, amount)
		"discard":
			var source := str(c.get("source", "stock"))
			if source == "cargo":
				amount = mini(amount, HeroWork.free_cargo(sim, kind))
			moved = sim.inventory.discard_surplus(kind, source, amount)
		_:
			return
	result["ok"] = true
	result["moved"] = moved

static func _hero(sim, c: Dictionary, result: Dictionary) -> void:
	match str(c.get("action", "")):
		"gather":
			result["ok"] = str(c.get("id", "")) in sim.hero_work.GATHERS
			if result["ok"]:
				if bool(c.get("on", true)):
					sim.hero_work.leaves.erase(str(c["id"]))
				else:
					sim.hero_work.leaves[str(c["id"])] = true
		"fetch":
			var done: Dictionary = HeroWork.fetch_for_stations(sim)
			result["ok"] = done["ok"]
			result["reason"] = done["reason"]
		"take":
			var picked: Dictionary = HeroWork.take(sim, str(c.get("good", "")), int(c.get("amount", 0)))
			result["ok"] = picked["ok"]
			result["reason"] = picked["reason"]
			result["amount"] = picked["amount"]
		"take_for":
			var fetched: Dictionary = HeroWork.take_for(sim, str(c.get("id", "")))
			result["ok"] = fetched["ok"]
			result["reason"] = fetched["reason"]
		"fetch_order":
			var packed: Dictionary = HeroWork.fetch_for_orders(sim)
			result["ok"] = packed["ok"]
			result["reason"] = packed["reason"]
		"deposit", "return_supplies":
			var stored: Dictionary = HeroWork.deposit(sim) if c.action == "deposit" else HeroWork.return_supplies(sim)
			result["ok"] = stored["ok"]
			result["reason"] = stored["reason"]
			result["amount"] = stored["amount"]
		_:
			result["reason"] = "Unknown hero action."

## Player controls for the job board: category order, storage rules, per-building priority.
const Content = preload("res://scripts/core/content.gd")

static func _pinned_count(sim, sid: String) -> int:
	var count := 0
	for w in sim.workers:
		if w.workplace == sid:
			count += 1
	return count

static func _jobs(sim, c: Dictionary, result: Dictionary) -> void:
	var board = sim.job_board
	# Whoever is pinned or has a route is left alone by the automatic jobs, so those go on (owner, 2026-12-28).
	match str(c.get("action", "")):
		"auto":
			sim.autostaff.set_enabled(bool(c.get("value", true)))
			if sim.autostaff.enabled:
				sim.autostaff.balance()
			result["ok"] = true
			result["reason"] = "People staff themselves." if sim.autostaff.enabled else "Advanced: you set jobs by hand."
			return
		"workplace":
			# Pin one operator to a station ("" clears the pin and returns them to automatic).
			var wid := int(c.get("id", -1))
			var wtarget := str(c.get("target", ""))
			var is_camp: bool = board.camps().has(wtarget)
			if wid < 0 or wid >= sim.workers.size() or (wtarget != "" and not sim.stations.has(wtarget) and not is_camp):
				result["reason"] = "Pick a person and one of your stations or Camps."
				return
			if not is_camp and wtarget != "" and sim.places(wtarget) == 0:
				result["reason"] = "It runs by itself: nobody works there."
				return
			var pinned = sim.workers[wid]
			if is_camp:
				# M1-08: a Camp can be pinned too; the person becomes a Gatherer who works from it for good.
				var others := 0
				for other in sim.workers:
					if other != pinned and other.workplace == wtarget:
						others += 1
				if others >= int(board.camps()[wtarget]["slots"]):
					result["reason"] = "Every spot here is taken."
					return
				if pinned.requested_role != "gatherer":
					sim.faction.assign(pinned.recruit_id, "gatherer")
					pinned.request_role("gatherer")
				pinned.workplace = wtarget
				board.camp_for(pinned)
				result["ok"] = true
				result["reason"] = "Pinned to %s." % wtarget.replace("_", " ")
				return
			pinned.workplace = wtarget
			if wtarget != "" and pinned.requested_role != "maker":
				sim.faction.assign(pinned.recruit_id, "maker")
				pinned.request_role("maker")
			if pinned.job.get("type") == "operate" and pinned.job.get("station") != wtarget and wtarget != "":
				pinned.job = {}
			result["ok"] = true
			var problem: String = board.pin_problem(pinned)
			result["reason"] = ("Pinned to %s." % wtarget.replace("_", " ") if wtarget != "" else "Back to automatic.") + ((" " + problem) if problem != "" else "")
		"count":
			_job_count(sim, c, result)
		"let_go":
			# The number the player set for a job: the town picks it again.
			sim.autostaff.let_go(str(c.get("job", "")))
			result["ok"] = true
		"gather":
			# Which raw good Gatherers go for: {good, value: "high" (First) | "normal" | "low" (Last)}.
			var raw := str(c.get("good", ""))
			var said_raw := str(c.get("value", ""))
			if not board.RAW.has(raw) or not board.MARKS.has(said_raw):
				result["reason"] = "Pick wood, scrap or food."
				return
			if said_raw == "normal":
				board.raw_marks.erase(raw)
			else:
				board.raw_marks[raw] = said_raw
			board.forget()
			result["ok"] = true
		"balance":
			# Balance is what automatic jobs do themselves, so it never counts as a job set by hand.
			var was_running: bool = sim.autostaff.running
			sim.autostaff.running = true
			_job_balance(sim, result)
			sim.autostaff.running = was_running
		"staff":
			# The (+)/(-) on a building card: add the nearest suitable person, or release the latest pin.
			var sid := str(c.get("target", ""))
			var delta := int(c.get("delta", 0))
			if not sim.stations.has(sid) or delta == 0:
				result["reason"] = "Pick a station."
				return
			if delta < 0:
				var latest = null
				for w in sim.workers:
					if w.workplace == sid and (latest == null or w.recruit_id > latest.recruit_id):
						latest = w
				if latest == null:
					result["reason"] = "No one is pinned here."
					return
				latest.workplace = ""
				result["ok"] = true
				result["reason"] = "%s released to automatic." % latest.person_name
				return
			var station = sim.stations[sid]
			if sim.places(sid) == 0:
				result["reason"] = "It runs by itself: nobody works there."
				return
			if _pinned_count(sim, sid) >= sim.places(sid):
				result["reason"] = "Every spot here is taken."
				return
			var pick = null
			var pick_score := INF
			for w in sim.workers:
				if w.health_status != "healthy" or w.workplace != "":
					continue
				if not station.eligible(w.tier):
					continue
				# Someone stranded with no walkable route cannot take the new role (it starts only after
				# the walk home), so the pin would never begin: pick a person who can move.
				if w.state == "path blocked" or not _can_change_role(w):
					continue
				var rank := 0.0 if w.requested_role == "maker" else (1.0 if w.requested_role == "unassigned" else 2.0)
				# A Maker who is building, or while a site waits, is the builder: pinning them would stall
				# the site, so they are the last choice (M1-01).
				if w.requested_role == "maker" and (w.job.get("type") == "build" or not sim.site_ids().is_empty()):
					rank = 3.0
				var score: float = rank * 1000.0 + Vector3(w.position.x - station.point.x, 0.0, w.position.z - station.point.z).length()
				if score < pick_score:
					pick_score = score
					pick = w
			if pick == null:
				result["reason"] = "No Maker is free. Unpin a worker or operate it yourself."
				return
			# A pinned person is a Maker (Unassigned people only gather, so they would never operate).
			if pick.requested_role != "maker":
				sim.faction.assign(pick.recruit_id, "maker")
				pick.request_role("maker")
			pick.workplace = sid
			# Same as the "workplace" command: a Maker already operating another station moves on
			# (otherwise a pinned Maker stays at a full station and the pin never starts).
			if pick.job.get("type") == "operate" and pick.job.get("station") != sid:
				pick.job = {}
			result["ok"] = true
			result["reason"] = "%s works at %s." % [pick.person_name, sid.replace("_", " ")]
		"safe":
			# How much of a good is always kept (owner, 2026-12-26): `amount` units, or `share` percent of all storage.
			# Only what is free counts: goods set aside for a building site come on top. 0 = nothing special.
			var good := str(c.get("good", ""))
			var rule := {"share": c["share"]} if c.has("share") else {"n": c.get("amount")}
			if not Inventory.KINDS.has(good) or not (rule.values()[0] is int and rule.values()[0] == 0 or board.valid_safe(rule)):
				result["reason"] = "Choose 0-9999 units, or 0-100 % of storage."
				return
			if rule.values()[0] == 0:
				board.safe.erase(good)
			else:
				board.safe[good] = rule
			board.forget()
			result["ok"] = true
			result["reason"] = "Always keeps %d %s." % [board.safe_of(good), good.replace("_", " ")] if board.safe.has(good) else "Nothing special is kept of %s." % good.replace("_", " ")
		"mark":
			# The floor or the ceiling of a good in percent of all storage, -1 = the game works it out (sim_shelf.gd).
			var done: Dictionary = sim.shelf.set_mark(str(c.get("good", "")), str(c.get("mark", "")), int(c.get("value", -1)))
			result["ok"] = done["ok"]
			result["reason"] = done["reason"]
		"auto_marks":
			var done: Dictionary = sim.shelf.automatic(str(c.get("good", "")))
			result["ok"] = done["ok"]
			result["reason"] = done["reason"]
		"lock":
			var done: Dictionary = sim.shelf.lock(str(c.get("good", "")), bool(c.get("on", true)))
			result["ok"] = done["ok"]
			result["reason"] = done["reason"]
		"sell_over":
			sim.shelf.sells = bool(c.get("on", true))
			board.forget()
			if sim.shelf.sells:
				sim.dealer.post_ready()
			result["ok"] = true
		"stock_order":
			var product := str(c.get("good",""))
			var target: Variant = c.get("amount")
			if not Inventory.KINDS.has(product) or not target is int or target<0 or target>9999:
				result.reason = "Choose a valid stock target."
				return
			if target==0:
				board.orders.erase(product)
			else:
				if not sim.station_ids().any(func(sid): return sim.stations[sid].recipe_out.has(product)):
					result.reason = "Select a machine that makes this good."
					return
				board.orders[product] = target
			result.ok = true
			result.reason = "Stock order cancelled." if target==0 else "%s stock target · %d" % [product.capitalize(),target]
		"max_stock":
			var limit_good := str(c.get("good", ""))
			var limit := int(c.get("amount", -1))
			if not Inventory.KINDS.has(limit_good) or limit > 9999:
				result["reason"] = "Invalid stock limit."
				return
			# amount >= 0: the player's limit; NO_LIMIT (-2): the player's "no limit"; any other negative: auto.
			if limit == board.NO_LIMIT:
				board.max_stock[limit_good] = board.NO_LIMIT
			elif limit < 0:
				board.max_stock.erase(limit_good)
			else:
				board.max_stock[limit_good] = limit
			result["ok"] = true
			if limit == board.NO_LIMIT:
				result["reason"] = "Keep %s: no limit (stations store all they make)." % limit_good
			elif limit >= 0:
				result["reason"] = "Stations stop storing %s at %d." % [limit_good, limit]
			elif board.has_limit(limit_good):
				result["reason"] = "Keep %s: auto (%d)." % [limit_good, board.effective_limit(limit_good)]
			else:
				result["reason"] = "No stock limit for %s." % limit_good
		"route":
			var id := int(c.get("id", -1))
			var good := str(c.get("good", ""))
			var src: Variant = c.get("from")
			var dst: Variant = c.get("to")
			if id < 0 or id >= sim.workers.size() or not Roles.hauls(sim.workers[id].requested_role) or not Inventory.KINDS.has(good) or not src is Dictionary or not dst is Dictionary or src == dst:
				result["reason"] = "Routes need a transporter, a good, a source and a destination."
				return
			if not board.endpoint_exists(src, true) or not board.endpoint_exists(dst, false):
				result["reason"] = "Invalid route endpoints."
				return
			sim.workers[id].route_def = {"good": good, "from": {"type": str(src["type"]), "id": str(src["id"])}, "to": {"type": str(dst["type"]), "id": str(dst["id"])}}
			result["ok"] = true
			result["reason"] = "Transporter %d loops %s on its route." % [id + 1, good]
		"trade_route":
			# One-stop shortcut (the old rule shape): this Trader runs home -> village -> home.
			var tid := int(c.get("id", -1))
			var rule := {"trade": str(c.get("village", "")), "sell": str(c.get("sell", "")), "sell_above": c.get("sell_above", 0), "buy": str(c.get("buy", "")), "buy_below": c.get("buy_below", 0)}
			if tid < 0 or tid >= sim.workers.size() or Roles.job_of(sim.workers[tid].requested_role) != "trader":
				result["reason"] = "Pick a Trader (People tab: set someone to Trader)."
				return
			for key in ["sell_above", "buy_below"]:
				if not rule[key] is int:
					result["reason"] = "Amounts must be 0-9999."
					return
			var made_route: Dictionary = sim.neighbors.route_from_rule(rule, tid, sim.workers[tid].cap)
			var mine: Dictionary = sim.neighbors.route_of(tid)
			var saved: Dictionary = sim.neighbors.save_route(made_route, int(mine.get("id", -1)))
			if not saved["ok"]:
				result["reason"] = saved["reason"]
				return
			result["ok"] = true
			result["route"] = saved["id"]
			result["reason"] = "%s now trades with %s." % [sim.workers[tid].person_name if sim.workers[tid].person_name != "" else "Trader %d" % (tid + 1), sim.neighbors.def(rule["trade"])["name"]]
		"route_save":
			# M4-04: add (route < 0) or replace a route object: {stops, trader}.
			var saved2: Dictionary = sim.neighbors.save_route({"stops": c.get("stops", []), "trader_id": int(c.get("trader", -1))} if c.has("trader") else {"stops": c.get("stops", [])}, int(c.get("route", -1)))
			result["ok"] = saved2["ok"]
			result["route"] = saved2["id"]
			result["reason"] = saved2["reason"] if not saved2["ok"] else "Route saved."
		"route_remove":
			result["ok"] = sim.neighbors.remove_route(int(c.get("route", -1)))
			result["reason"] = "Route removed." if result["ok"] else "No such route."
		"route_trader":
			var why: String = sim.neighbors.set_trader(int(c.get("route", -1)), int(c.get("trader", -1)))
			result["ok"] = why == ""
			result["reason"] = why if why != "" else "Trader set."
		"route_clear":
			var rid := int(c.get("id", -1))
			if rid < 0 or rid >= sim.workers.size():
				result["reason"] = "No such worker."
				return
			sim.workers[rid].route_def = {}
			var owned: Dictionary = sim.neighbors.route_of(rid)
			if not owned.is_empty():
				sim.neighbors.remove_route(int(owned["id"]))
			result["ok"] = true
			result["reason"] = "Route cleared: back to open requests."
		"line": # one product line of a machine on or off
			var switched: Dictionary = sim.pause_line(str(c.get("station", "")), bool(c.get("off", false)))
			result["ok"] = switched["ok"]
			result["reason"] = switched["reason"]
		"pack":
			var pid := int(c.get("id", -1))
			var size := int(c.get("size", 8))
			if pid < 0 or pid >= sim.workers.size() or not [8, 12, 16, 24].has(size):
				result["reason"] = "Invalid backpack."
				return
			result["ok"] = sim.assign_pack(pid, size)
			result["reason"] = "Backpack %d assigned." % size if result["ok"] else "No such backpack in stock, or the worker is carrying too much."
		"role_pack":
			var role := Roles.canonical(str(c.get("role", "")))
			var role_size := int(c.get("size", 8))
			if not [8, 12, 16, 24].has(role_size):
				result["reason"] = "Invalid backpack."
				return
			var given := 0
			for w in sim.workers:
				if w.requested_role == role and w.pack != role_size and sim.assign_pack(w.recruit_id, role_size):
					given += 1
			result["ok"] = given > 0
			result["reason"] = "%d %s workers carry a %d-slot backpack." % [given, role, role_size] if given > 0 else "No backpacks could be assigned."
		"worker_rule":
			var wid := int(c.get("id", -1))
			var limit := int(c.get("amount", -1))
			if wid < 0 or wid >= sim.workers.size() or limit < -1 or limit > sim.inventory.storage_capacity:
				result["reason"] = "Invalid gathering rule."
				return
			sim.workers[wid].gather_until = limit
			result["ok"] = true
			result["reason"] = "Gather until storage has %d." % limit if limit >= 0 else "Gathering follows the settlement targets."
		# A building or a building site comes First, as usual or Last, for everybody who carries, builds or works there.
		"mark":
			var said := str(c.get("value", ""))
			var found := false
			for item in sim.settlement.buildings + sim.settlement.sites:
				if board.MARKS.has(said) and item["anchor"] == c.get("cell"):
					item["priority"] = said
					found = true
			result["ok"] = found
			result["reason"] = "" if found else "Nothing stands there."
			board.forget()
			board.forget_marks()
		"load_first":
			var what := str(c.get("what", ""))
			var place: int = board.load_order.find(what)
			if place <= 0:
				result["reason"] = "That already comes first."
				return
			board.load_order.remove_at(place)
			board.load_order.insert(place - 1, what)
			board.forget()
			result["ok"] = true
		"building_priority":
			var level := str(c.get("value", ""))
			var index := int(c.get("index", -1))
			if not sim.config["jobs"]["building_weights"].has(level) or index < 0 or index >= sim.settlement.buildings.size():
				result["reason"] = "Invalid building priority."
				return
			sim.settlement.buildings[index]["priority"] = level
			result["ok"] = true
			result["reason"] = "Building priority: " + level + "."
		_:
			result["reason"] = "Unknown jobs action."

## {cmd:"jobs", action:"count", job, delta:+1|-1} (M1-02): the player sets counts, the town picks the people.
## +1 takes an Unassigned person first, else one from the largest other job; inside that pool the best trait
## fit wins, then the lowest id. -1 returns the worst fit to Unassigned. Pinned people never move.
static func _job_count(sim, c: Dictionary, result: Dictionary) -> void:
	var job := Roles.canonical(str(c.get("job", "")))
	var delta := int(c.get("delta", 0))
	var own: bool = sim.autostaff.enabled and sim.autostaff.JOBS.has(job)
	if not Roles.COUNTED.has(job) or not (delta == 1 or delta == -1 or (own and delta == 0)):
		result["reason"] = "Pick a job and + or -."
		return
	if own:
		# The others go on by themselves: only this number is the player's now (0: keep it as it is).
		result["reason"] = sim.autostaff.fix(job, delta)
		result["ok"] = result["reason"] == ""
		return
	var trading: int = sim.dealer.traders().size()
	_move_one(sim, job, delta, result)
	# The People page counts Traders too: the Trade page keeps that number.
	if sim.dealer.traders().size() != trading:
		sim.dealer.keep_crew()

static func _move_one(sim, job: String, delta: int, result: Dictionary) -> void:
	var movable: Array = []
	var tally := {}
	for w in sim.workers:
		if w.health_status != "healthy":
			continue
		var group: String = Roles.job_of(w.requested_role)
		tally[group] = int(tally.get(group, 0)) + 1
		if w.workplace == "" and not sim.out.is_out(w.recruit_id):
			movable.append(w)
	if delta == 1:
		var pool: Array = []
		for w in movable:
			if Roles.job_of(w.requested_role) == "unassigned":
				pool.append(w)
		if pool.is_empty():
			var largest := ""
			for group in tally:
				if group != job and group != "unassigned" and (largest == "" or int(tally[group]) > int(tally[largest]) or (int(tally[group]) == int(tally[largest]) and str(group) < largest)):
					largest = str(group)
			for w in movable:
				if largest != "" and Roles.job_of(w.requested_role) == largest:
					pool.append(w)
		if pool.is_empty():
			result["reason"] = "Nobody free."
			return
		var best = null
		for w in pool:
			if best == null or (Roles.fits(w.survivor_trait, job) and not Roles.fits(best.survivor_trait, job)):
				best = w
		sim.apply({"cmd": "faction", "action": "assign", "id": best.recruit_id, "value": job})
		result["ok"] = true
		result["reason"] = "%s is now a %s." % [best.person_name if best.person_name != "" else "Someone", job.capitalize()]
		return
	var worst = null
	for w in movable:
		if Roles.job_of(w.requested_role) != job:
			continue
		if worst == null or (not Roles.fits(w.survivor_trait, job) and Roles.fits(worst.survivor_trait, job)) or (Roles.fits(w.survivor_trait, job) == Roles.fits(worst.survivor_trait, job) and w.recruit_id > worst.recruit_id):
			worst = w
	if worst == null:
		result["reason"] = "Nobody to move."
		return
	sim.apply({"cmd": "faction", "action": "assign", "id": worst.recruit_id, "value": "unassigned"})
	result["ok"] = true
	result["reason"] = "%s is Unassigned now." % (worst.person_name if worst.person_name != "" else "Someone")

## A role change starts with the walk home (or to a drop-off with cargo); someone who has no route there
## would stay stranded and the new job would never begin.
static func _can_change_role(w) -> bool:
	if w.settlement == null:
		return true
	if w.cargo > 0:
		return not w.settlement.deposit_route(w.position, w.cargo_kind).is_empty()
	return w.position.distance_to(w.home) <= 0.2 or not w.settlement.worker_path(w.position, w.home).is_empty()

## {cmd:"jobs", action:"balance"} (M1-04): a one-shot split from what the town needs now. The game never
## changes the split by itself; only this command does (Automatic jobs reruns it). Traders (people who run a
## trade route) and pinned people are left alone. Stage 1 order, each capped by the people left:
## 1. Gatherers for the raw goods the town uses (food for the houses, wood and scrap for staffed stations;
##    measured use includes construction), at the yield one Gatherer brings in a day (gather_yield); at least one.
## 2. One Maker, then one Hauler once there is anything to carry to (stations or houses).
## 3. Makers for stations below their stock limit (one at a level 2 machine, none at one that runs itself), plus up to two open sites.
## 4. Gatherers for the pending need's shortfall (the claim or the next plan), spread over jobs.stock_days.
## 5. Haulers up to about one per 4 stations and houses (they carry inputs only).
## 6. Whoever is left takes the other places at the machines (they work faster with every pair of hands), and only
##    then gathers (owner, 2026-12-22: "gathering is way faster than production ... 17 gatherers versus 3 makers").
static func _job_balance(sim, result: Dictionary) -> void:
	sim.dealer.staff()
	var people: Array = []
	for w in sim.workers:
		if w.health_status != "healthy" or w.workplace != "" or not w.route_def.is_empty() or sim.out.is_out(w.recruit_id) or sim.out.lives_out(w):
			continue
		# A Trader who runs a Trading-post route (M4-04 routes live on sim.neighbors, not route_def).
		if Roles.job_of(w.requested_role) == "trader" and (sim.dealer.active() or sim.dealer.holds_crew() or not sim.neighbors.route_of(w.recruit_id).is_empty()):
			continue
		people.append(w)
	if people.is_empty():
		result["reason"] = "Nobody to balance."
		return
	var quota := _quota(sim, people)
	var plan := {}
	var left: Array = people.duplicate()
	# Keep people who already hold a fitting job (lowest ids first), so pressing it twice changes nothing.
	for job in ["gatherer", "maker", "hauler"]:
		for w in people:
			if int(quota[job]) > 0 and Roles.job_of(w.requested_role) == job and left.has(w):
				plan[w.recruit_id] = job
				quota[job] = int(quota[job]) - 1
				left.erase(w)
	# Fill the rest of each quota from the others: best trait fit, then lowest id.
	for job in ["gatherer", "maker", "hauler"]:
		while int(quota[job]) > 0 and not left.is_empty():
			var best = left[0]
			for w in left:
				if Roles.fits(w.survivor_trait, job) and not Roles.fits(best.survivor_trait, job):
					best = w
			plan[best.recruit_id] = job
			quota[job] = int(quota[job]) - 1
			left.erase(best)
	# Whoever is left gathers. With all three numbers the player's own, the rest has no job and helps where it can.
	for w in left:
		plan[w.recruit_id] = "gatherer" if quota["gatherer"] < 0 else "unassigned"
	var changed := 0
	for w in people:
		var want: String = plan[w.recruit_id]
		if Roles.job_of(w.requested_role) != want:
			sim.apply({"cmd": "faction", "action": "assign", "id": w.recruit_id, "value": want})
			changed += 1
	result["ok"] = true
	var now := {}
	for w in people:
		now[plan[w.recruit_id]] = int(now.get(plan[w.recruit_id], 0)) + 1
	result["reason"] = "Balanced: %d Makers, %d Haulers, %d Gatherers (%d changed)." % [int(now.get("maker", 0)), int(now.get("hauler", 0)), int(now.get("gatherer", 0)), changed]

## How many of these people do what: {gatherer, hauler, maker}; gatherer -1 = everybody who is left. What the player set
## (autostaff.fixed) is taken out first, as far as there are people.
static func _quota(sim, people: Array) -> Dictionary:
	var out := {"gatherer": -1, "hauler": 0, "maker": 0}
	var own: Dictionary = sim.autostaff.fixed if sim.autostaff.enabled else {}
	var left_count: int = people.size()
	for job in sim.autostaff.JOBS:
		if own.has(job):
			var elsewhere: int = sim.workers.filter(func(w): return w.health_status == "healthy" and Roles.job_of(w.requested_role) == job and not people.has(w)).size()
			out[job] = clampi(int(own[job]) - elsewhere, 0, left_count)
			left_count -= int(out[job])
	var now := {}
	for job in sim.autostaff.JOBS:
		if not own.has(job):
			now[job] = people.filter(func(w): return Roles.job_of(w.requested_role) == job).size()
	var known: Dictionary = sim.autostaff.split(now, left_count)
	if not known.is_empty():
		out.merge(known, true)
		return out
	var picks_makers := not own.has("maker")
	var picks_haulers := not own.has("hauler")
	var maker_spots := 0
	var more_spots := 0
	var stations := 0
	var counts: Dictionary = sim.job_board.town_counts() # nobody moves before all is counted
	for sid in sim.machine_ids():
		if sim.places(sid) == 0:
			continue # it needs nobody, and nobody brings it anything
		var crewed: Array = sim.crew_lines(sid)
		var station = crewed[0]
		stations += 1
		if crewed.all(func(line): return sim.job_board.limit_reached(line, counts)):
			continue
		var taken := 0
		for w in sim.workers:
			if w.workplace == sid:
				taken += 1
		# A machine that runs itself keeps nobody busy: level 2 is worth one helper, level 3 none.
		var wanted := 1 if station.base_auto <= 0.0 or station.own_rate() < 1.0 else 0
		maker_spots += maxi(0, wanted - taken)
		more_spots += maxi(0, int(station.spots) - maxi(wanted, taken))
	var open_sites: int = mini(sim.site_ids().size(), 2)
	var carry_places: int = stations + sim.housing.house_ids().size()
	var gatherers := 0
	var savers := 0
	var part_stays := false # a quarter of those left still gathers, unless the yards bring in all the town needs
	if not own.has("gatherer"):
		# While machines wait for hands no more than four in ten gather, however much one of them could swallow.
		gatherers = mini(maxi(1, gatherers_needed(sim, false)), left_count)
		if maker_spots + open_sites > 0:
			gatherers = mini(gatherers, ceili(float(left_count) * 0.4))
		elif more_spots > 0:
			# Machines that go on alone want hands and goods too: never the whole town in the woods.
			gatherers = mini(gatherers, ceili(float(left_count) * 0.6))
		savers = gatherers_needed(sim, true)
		part_stays = savers > 0 or gatherers_needed(sim, false) > 0
	left_count -= gatherers
	# The first Maker comes before the Hauler: Makers fetch for themselves when nobody else does.
	if picks_makers:
		out["maker"] = mini(mini(1, maker_spots + open_sites), left_count)
		left_count -= int(out["maker"])
	if picks_haulers and carry_places > 0:
		out["hauler"] = mini(haulers_called(sim, people), left_count)
		left_count -= int(out["hauler"])
	if picks_makers:
		var next_makers: int = mini(maxi(0, maker_spots + open_sites - int(out["maker"])), left_count)
		out["maker"] += next_makers
		left_count -= next_makers
	left_count -= mini(savers, left_count)
	if picks_haulers and carry_places > 0:
		var more_haulers: int = clampi(maxi(1, int(round(float(carry_places) / 4.0))) - int(out["hauler"]), 0, left_count)
		out["hauler"] += more_haulers
		left_count -= more_haulers
	if picks_makers:
		var hands := mini(more_spots, left_count - (left_count / 4 if part_stays else 0))
		out["maker"] += hands
		left_count -= hands
	# Nobody is left over because of a number that is set: the jobs that go on by themselves take them.
	if own.has("gatherer") and left_count > 0:
		if picks_makers:
			out["maker"] += left_count
		elif picks_haulers:
			out["hauler"] += left_count
	return out

## Haulers before anything else is staffed (owner, 2026-12-24: "I wait 5 mins for someone to bring fuel"): one more for
## every four machines that stand empty beside a full store, up to a third of the people. Who then still has nothing
## to carry is let go one at a time, so the number does not jump.
static func haulers_called(sim, people: Array) -> int:
	var now: Array = people.filter(func(w): return Roles.job_of(w.requested_role) == "hauler")
	var dry: int = sim.job_board.dry_machines()
	var wanted: int = now.size() + ceili(dry / 4.0) if dry > 0 else now.size() - (1 if now.any(func(w): return w.state == "waiting") else 0)
	return clampi(wanted, 1, maxi(1, ceili(people.size() / 3.0)))

## Stage 1: Gatherers the town needs: for each raw good, its use a day (saving = false) or its shortfall for
## the pending need spread over jobs.stock_days (saving = true), divided by what one Gatherer brings in a day.
static func gatherers_needed(sim, saving: bool) -> int:
	var board = sim.job_board
	var need: Dictionary = board.pending_need().duplicate()
	var total := 0.0
	for kind in board.RAW:
		need[kind] = maxi(int(need.get(kind, 0)), board.safe_of(kind)) # what is always kept has to be fetched as well
		var daily: float = float(board.raw_shortfall(kind, need, true)) / maxf(0.5, board.stock_days) if saving else board.use_per_day(kind)
		# What the yards bring in nobody has to fetch: first for what is used, the rest is saved.
		daily -= maxf(0.0, sim.made_alone(kind) - (board.use_per_day(kind) if saving else 0.0))
		if daily > 0.0:
			total += daily / gather_yield(sim, kind)
	return int(ceil(total - 0.000001))

## Units one Gatherer brings home in a day, from the data: a full load (workers.cargo) per round trip, a trip
## being the walk to the nearest live field from the HQ and back (workers.speed) plus one work step per unit
## (workers.work_seconds, as SimWorker gathers).
static func gather_yield(sim, kind: String) -> float:
	var cfg: Dictionary = sim.config
	var cargo: float = float(cfg["workers"]["cargo"]) + sim.skills.power("g_crew", 1)
	if sim.autostaff.trips.has(kind): # how long it really took yesterday, with every way round a building
		return cargo * float(cfg["clock"]["day_seconds"]) / maxf(1.0, float(sim.autostaff.trips[kind]))
	var distance: float = sim.fields.nearest_gatherable_distance(kind, sim.settlement.HQ)
	if distance == INF:
		return 1.0e9
	var trip: float = 2.0 * distance / float(cfg["workers"]["speed"]) + cargo * float(cfg["workers"]["work_seconds"]) / (sim.skills.gather_pace() * (1.0 + sim.skills.power("g_crew")))
	return cargo * float(cfg["clock"]["day_seconds"]) / maxf(1.0, trip)


# --- V2 commands --------------------------------------------------------------------------------
const Valley = preload("res://scripts/core/valley.gd")
const Growth = preload("res://scripts/sim/sim_growth.gd")
const Borders = preload("res://scripts/sim/sim_borders.gd")
const Walls = preload("res://scripts/sim/sim_walls.gd")

## Coins to claim a section: 0 for the nine home sections; outer valley sections cost
## valley_coins + valley_step per outer section already owned (data/trade.json "claims").
static func claim_coins(sim, section: Vector2i) -> int:
	if Valley.is_home(section) or not Valley.valid_section(section):
		return 0
	var claims: Dictionary = sim.config["content"]["trade"]["claims"]
	var outer := 0
	for s in sim.settlement.owned:
		if not Valley.is_home(s):
			outer += 1
	var coins := int(claims["valley_coins"]) + int(claims["valley_step"]) * outer
	if sim.settlement.with_it(section) != sim.settlement.NO_SQUARE:
		coins = ceili(float(coins) * float(sim.land.data["with_it"]["price"]))
	return coins

static func _done(result: Dictionary, done: Dictionary) -> void:
	result["ok"] = bool(done.get("ok", false))
	result["reason"] = str(done.get("reason", ""))

## {cmd:"market", action: rule|floor|escort|blueprint, ...} (Traders run the routes: see the "trade" command)
static func _market(sim, c: Dictionary, result: Dictionary) -> void:
	var post = sim.trade_post
	match str(c.get("action", "")):
		"rule":
			var good := str(c.get("good", ""))
			var problem: String = post.set_rule(good, c)
			_done(result, {"ok": problem == "", "reason": problem if problem != "" else _rule_text(good, post.rule_of(good))})
		"floor":
			var problem: String = post.set_floor(int(c.get("value", 0)))
			_done(result, {"ok": problem == "", "reason": problem if problem != "" else "Trade keeps at least %d coins." % post.coin_floor})
		"escort":
			_done(result, post.set_escorts(int(c.get("route", -1)), _ints(c.get("fighters", []))))
		"blueprint":
			_done(result, sim.neighbors.buy_type_blueprint(str(c.get("village", "")), str(c.get("building", ""))))
		_:
			result["reason"] = "Unknown market action."

static func _rule_text(good: String, r: Dictionary) -> String:
	var name := good.replace("_", " ")
	match str(r["mode"]):
		"sell":
			return "Sell %s above %d (%s)." % [name, int(r["keep"]), {"any": "any price", "fair": "fair or high price", "high": "high price only"}[str(r["rule"])]]
		"buy":
			return "Buy %s when below %d, up to %d (%s)." % [name, int(r["below"]), int(r["upto"]), {"any": "any price", "fair": "cheap or fair price", "cheap": "cheap price only"}[str(r["rule"])]]
	return "%s is not traded." % name.capitalize()

static func _ints(value: Variant) -> Array:
	var out: Array = []
	if value is Array:
		for v in value:
			if v is int or v is float:
				out.append(int(v))
	return out

## {cmd:"army", action:"train", fighter, armour}
static func _army(sim, c: Dictionary, result: Dictionary) -> void:
	match str(c.get("action", "")):
		"train":
			_done(result, sim.army.train(str(c.get("fighter", "")), str(c.get("armour", "none"))))
		"predict":
			var section: Vector2i = c.get("section", Vector2i.MAX)
			var p: Dictionary = sim.army.predict(_ints(c.get("fighters", [])), sim.expeditions.enemies_at(section))
			result["ok"] = true
			result["reason"] = str(p["text"])
			result["prediction"] = p
		_:
			result["reason"] = "Unknown army action."

## {cmd:"expedition", action: send|preview, fighters, section}
static func _expedition(sim, c: Dictionary, result: Dictionary) -> void:
	var section: Variant = c.get("section", null)
	if not section is Vector2i:
		result["reason"] = "Pick a section."
		return
	match str(c.get("action", "")):
		"send":
			_done(result, sim.expeditions.send(_ints(c.get("fighters", [])), section))
		"preview":
			var p: Dictionary = sim.expeditions.preview(_ints(c.get("fighters", [])), section)
			result["ok"] = str(p["problem"]) == ""
			result["reason"] = str(p["problem"]) if str(p["problem"]) != "" else (str(p["fight"].get("text", "No nest here: a safe trip.")))
			result["preview"] = p
		_:
			result["reason"] = "Unknown expedition action."

## {cmd:"frontier", action:"claim", section}
static func _frontier(sim, c: Dictionary, result: Dictionary) -> void:
	var section: Variant = c.get("section", null)
	if not section is Vector2i:
		result["reason"] = "Pick a section."
		return
	match str(c.get("action", "")):
		"claim":
			_done(result, sim.frontier.claim_holding(section))
		_:
			result["reason"] = "Unknown frontier action."
