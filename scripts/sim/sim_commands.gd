extends RefCounted
## Model-level command executor. One entry point: apply(sim, command) -> Dictionary.
## Result: {ok: bool, reason: String, events: Array[Dictionary]}. Events tell views
## what to materialize (new worker, building, section) without the sim touching nodes.
## View-level gating (hero position, UI state) stays with the caller.
const Inventory = preload("res://scripts/core/slice_inventory.gd")
const Autonomy = preload("res://scripts/systems/autonomy.gd")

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
	match str(c.get("action", "")):
		"assign":
			if value == "guard":
				success = faction.assign_guard(id, "HQ watch", sim.settlement.post_keys())
				if success:
					sim.workers[id].set_guard_post("HQ watch")
			else:
				success = faction.assign(id, value)
				if success:
					sim.workers[id].guard_post = ""
					sim.workers[id].request_role(value)
		"guard":
			success = faction.assign_guard(id, value, sim.settlement.post_keys())
			if success:
				sim.workers[id].set_guard_post(value)
		"target":
			success = faction.set_target(value, int(c.get("quantity", 0)))
		"recruit":
			# Recruiting for goods is gone (Phase 2 M3): survivors walk in by themselves
			# when a house has a free bed, supplies and the settlement has food.
			faction.last_result = "Survivors arrive on their own: build houses and keep them supplied."
	result["ok"] = success
	result["reason"] = faction.last_result
	if success and str(c.get("action", "")) == "assign":
		_event(result, "worker_changed", {"id": id})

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
			success = strategy.buy(id, settlement.has_workbench(), settlement.has_building("guard_post"))
		"equip":
			if id in ["standard", "hauler"]:
				success = strategy.equip_bag(id)
			elif id in ["melee", "ranged"]:
				success = strategy.equip_weapon(id)
			elif id in ["armor", "no_armor"]:
				success = strategy.equip_armor(id == "armor")
		"craft":
			# Crafting is a station now: stand at the Workshop door (bring scrap) to operate the ammo bench.
			strategy.last_result = "Operate the ammo bench: bring scrap to its door and stand there." if settlement.has_building("ammo_bench") else "Build an ammo bench (and own a ranged weapon) first."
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
				success = sim.cancel_site(settlement.sites[settlement.site_at(cell)]["id"])
				result["ok"] = success
				result["reason"] = settlement.last_result
				return
			var house_index: int = settlement.building_at(cell)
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
				sim.reconcile_guard_posts()
				for kind in faction.targets:
					faction.targets[kind] = mini(int(faction.targets[kind]), sim.inventory.storage_capacity)
				sim.autonomy.clamp_limits(sim.inventory)
				_event(result, "buildings_changed")
		"place":
			if not settlement.opening_complete(faction.first_assigned):
				settlement.last_result = "Deposit wood and scrap, then assign a recruit first."
			else:
				# Construction is work: a site is placed, materials are reserved (not spent), and
				# transporters, builders or the hero build it. See SimWorld.place_site.
				success = sim.place_site(id, cell, bool(c.get("rotated", false)))
				if success:
					_event(result, "site_placed", {"id": settlement.site_id(id, cell)})
		"upgrade_building":
			success = settlement.place_upgrade_site(cell)
			if success:
				sim.sync_sites()
				_event(result, "site_placed", {"id": settlement.sites.back()["id"]})
		"claim":
			success = settlement.claim(cell, faction.first_assigned)
			if success:
				_event(result, "section_claimed", {"cell": cell})
	result["ok"] = success
	result["reason"] = settlement.last_result if action in ["place", "claim", "demolish", "cancel_site", "upgrade_building"] else strategy.last_result
	if success:
		sim.refresh_worker_intervals()
		_event(result, "strategy_changed")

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
		"repair":
			if value < 0 or value > 2:
				return
			autonomy.repair_kind = ["off", "wood", "scrap"][value]
		"retreat":
			if value < 0 or value > 3:
				return
			autonomy.retreat_pressure = value * 2
		"advance":
			if not autonomy.start(sim, kind, value):
				result["reason"] = autonomy.stop_reason
				return
			result["reason"] = "Advancing to " + kind + " objective."
		_:
			return
	result["ok"] = true

static func _risk(sim, c: Dictionary, result: Dictionary) -> void:
	var risk = sim.risk
	var index := int(c.get("index", 0))
	var success := false
	var action := str(c.get("action", ""))
	match action:
		"repair_wood", "repair_scrap":
			success = risk.repair(sim.inventory, action.trim_prefix("repair_"))
		"heal_food", "heal_wood":
			success = sim.faction.heal(index, action == "heal_wood")
			if success:
				sim.workers[index].recover_health()
				_event(result, "worker_changed", {"id": index})
			risk.last_result = sim.faction.last_result
		"recover":
			success = risk.release_recovery(sim.faction)
		"raid_reward":
			success = risk.claim_raid_reward(index, sim.inventory)
		"site_reward":
			var id: int = risk.claim_site(index, sim.inventory, sim.faction)
			success = id != -2
			if id >= 0:
				sim.admit_worker(id)
				_event(result, "worker_admitted", {"id": id})
	result["ok"] = success
	result["reason"] = risk.last_result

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
			moved = sim.inventory.discard_surplus(kind, str(c.get("source", "stock")), amount)
		_:
			return
	result["ok"] = true
	result["moved"] = moved

static func _hero(sim, c: Dictionary, result: Dictionary) -> void:
	match str(c.get("action", "")):
		"dash":
			var toward: Vector3 = c.get("dir", Vector3.ZERO)
			result["ok"] = sim.hero.start_dash(toward)
			result["reason"] = "Dash." if result["ok"] else "Dash recharging."
		_:
			result["reason"] = "Unknown hero action."

## Player controls for the job board: category order, storage rules, per-building priority.
static func _jobs(sim, c: Dictionary, result: Dictionary) -> void:
	var board = sim.job_board
	match str(c.get("action", "")):
		"order":
			result["ok"] = board.set_priority_order(c.get("order", []))
			result["reason"] = "Job priorities updated." if result["ok"] else "Invalid priority list."
		"keep":
			var good := str(c.get("good", ""))
			var amount := int(c.get("amount", 0))
			if not Inventory.KINDS.has(good) or amount < 0 or amount > sim.inventory.holder_capacity(Inventory.HQ_ID):
				result["reason"] = "Invalid storage rule."
				return
			if amount == 0:
				board.keep_at_hq.erase(good)
			else:
				board.keep_at_hq[good] = amount
			result["ok"] = true
			result["reason"] = "Keep %d %s at HQ." % [amount, good] if amount > 0 else "Storage rule cleared."
		"building_priority":
			var level := str(c.get("value", ""))
			var index := int(c.get("index", -1))
			if not sim.config["jobs"]["building_weights"].has(level) or index < 0 or index >= sim.settlement.buildings.size():
				result["reason"] = "Invalid building priority."
				return
			sim.settlement.buildings[index]["priority"] = level
			result["ok"] = true
			result["reason"] = "Building priority: " + level + "."
		"filter":
			var holder := str(c.get("holder", ""))
			var goods: Variant = c.get("goods", [])
			if not goods is Array or not sim.inventory.set_filter(holder, goods):
				result["reason"] = "Invalid storage filter (the HQ accepts everything)."
				return
			result["ok"] = true
			result["reason"] = "Filter set." if not goods.is_empty() else "Filter cleared: accepts everything."
		_:
			result["reason"] = "Unknown jobs action."
