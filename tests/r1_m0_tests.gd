extends SceneTree
## R1 milestone M0 (foundation): night is cosmetic and lamp posts are retired (M0-02), the population cap is
## gone (M0-03), the fishery is gone (M0-04); the economy retune (M0-05) appends here.
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Save = preload("res://scripts/core/session_save.gd")
const MAIN = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/bootstrap_world.gd")
const BuildPanel = preload("res://scripts/ui/strategy_panel.gd")
const DAY := 1200
const DUSK := 900
var n := 0
var fail := 0
func _initialize() -> void:
	call_deferred("_run")
func check(ok: bool, caption: String) -> void:
	n += 1
	if ok:
		print("PASS: ", caption)
	else:
		fail += 1
		printerr("FAIL: ", caption)

func spot(sim: SimWorld, kind: String) -> Vector2i:
	for x in range(8, 16):
		for y in range(8, 16):
			if sim.settlement.preview(kind, Vector2i(x, y), false, [])["ok"]:
				return Vector2i(x, y)
	return Vector2i(-1, -1)

func _run() -> void:
	await _m0_02()
	await _m0_02_fixes()
	_m0_05()
	_m0_03()
	await _m0_04()
	print("R1 M0 foundation: ", n - fail, "/", n)
	quit(0 if fail == 0 else 1)

## M0-02 (PD-20, owner 2026-12-08): night is cosmetic and lamp posts are retired.
func _m0_02() -> void:
	var cfg := Config.load_data()
	# --- M0-02 data: night is cosmetic, the lamp post is retired and not offered.
	check(cfg["clock"]["night_sleep"] == false and Config.validate(cfg).is_empty(), "PD-20: balance sets clock.night_sleep false and still validates")
	var bad := cfg.duplicate(true)
	bad["clock"]["night_sleep"] = "no"
	check(not Config.validate(bad).is_empty(), "clock.night_sleep must be a boolean")
	var lamp := {}
	for b in cfg["content"]["buildings"]["buildings"]:
		if b["id"] == "lamp_post":
			lamp = b
	check(bool(lamp.get("retired", false)), "the lamp post is marked retired in data/buildings.json")
	var in_tier := false
	for tier in cfg["content"]["tiers"]["tiers"]:
		if (tier.get("unlocks", []) as Array).has("lamp_post"):
			in_tier = true
	check(not in_tier and not BuildPanel.TYPES.has("lamp_post"), "no tier unlocks and no build list offers a lamp post")
	var probe := SimWorld.new()
	probe.setup(cfg, 7)
	probe.settlement.tier = "engineers"
	var refused: Dictionary = probe.settlement.preview("lamp_post", spot(probe, "house"), false, [])
	check(not refused["ok"] and str(refused["reason"]).contains("retired"), "placing a lamp post is refused as retired")

	# --- M0-02 behaviour: nobody sleeps and output per day does not depend on the night.
	var night_on := gatherers(611)
	var night_off := gatherers(611)
	night_off.daynight.enabled = false
	check(not night_on.daynight.night_sleep and night_on.daynight.enabled, "the game runs with cosmetic night: clock and view keep their night, nobody has a bed rule")
	var asleep_seen := 0
	var at_dusk := 0
	var at_midnight := 0
	for i in range(3 * DAY):
		night_on.step()
		night_off.step()
		for w in night_on.workers:
			if w.sleeping or w.state == "sleeping" or w.state == "going_home":
				asleep_seen += 1
		if night_on.clock.ticks == DUSK:
			at_dusk = gathered_total(night_on)
		if night_on.clock.ticks == DAY - 10:
			at_midnight = gathered_total(night_on)
	check(asleep_seen == 0, "over 3 days nobody ever goes to bed or walks home for the night")
	check(at_midnight > at_dusk, "people keep gathering through the first night (%d -> %d units)" % [at_dusk, at_midnight])
	check(gathered_total(night_on) > 0 and gathered_total(night_on) == gathered_total(night_off) and night_on.inventory.stock_snapshot() == night_off.inventory.stock_snapshot(), "3 days produce exactly the same goods with the night on or forced off (%d units)" % gathered_total(night_on))
	check(night_on.state_digest() == night_off.state_digest(), "the whole sim state is identical with the night on or off")
	# A save from before PD-20 that holds a sleeper wakes them and puts them back to work.
	var sleeper := gatherers(612)
	sleeper.workers[0].sleeping = true
	sleeper.workers[0].state = "sleeping"
	for i in range(20):
		sleeper.step()
	check(not sleeper.workers[0].sleeping and sleeper.workers[0].state != "sleeping", "a person saved asleep before PD-20 wakes up on load")

	# --- Regression found while doing M0-02: pinning a Maker who is operating another station.
	var pin := SimWorld.new()
	pin.setup(cfg, 77)
	pin.inventory.storage_capacity = 400
	pin.hero.teleport(Vector3(-23.4, 0.8, -23.4))
	for good in {"wood": 80, "scrap": 60, "planks": 30}:
		pin.inventory.receive_worker(good, {"wood": 80, "scrap": 60, "planks": 30}[good])
	var ids := {}
	for kind in ["sawmill", "well"]:
		pin.settlement.place(kind, spot(pin, kind), false, [])
		pin.sync_stations()
		for sid in pin.station_ids():
			if sid.begins_with(kind):
				ids[kind] = sid
	pin.apply({"cmd": "faction", "action": "assign", "id": 0, "value": "maker"})
	pin.apply({"cmd": "faction", "action": "assign", "id": 1, "value": "wood"})
	pin.apply({"cmd": "faction", "action": "assign", "id": 2, "value": "scrap"})
	pin.workers[0].job = {"type": "operate", "station": ids["sawmill"]}
	pin.workers[0].state = "operating"
	var staffed: Dictionary = pin.apply({"cmd": "jobs", "action": "staff", "target": ids["well"], "delta": 1})
	check(staffed["ok"] and pin.workers[0].workplace == ids["well"], "(+) pins the Maker to the well")
	check(pin.workers[0].job.is_empty(), "a Maker already operating the sawmill drops that job when pinned to the well")
	var went := false
	for i in range(1500):
		pin.step()
		if pin.workers[0].job.get("station", "") == ids["well"]:
			went = true
	check(went, "and then goes to work at the well")

	# --- M0-02 save migration (v13 and v14 -> v15): lamp posts are removed with a full refund.
	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.sim.settlement.tier = "engineers"
	world.sim.settlement.allow_retired = true
	var cell: Vector2i = world.sim.settlement.nearest_valid_cell("lamp_post", world.sim.settlement.HQ)
	var placed: Dictionary = world.sim.settlement.preview("lamp_post", cell, false, [])
	check(placed["ok"], "fixture: a lamp post can be placed for the old-save test")
	var site_cell := Vector2i(-1, -1)
	var site_preview: Dictionary = {"ok": false}
	for x in range(8, 16):
		for y in range(8, 16):
			if site_cell.x < 0 and Vector2i(x, y) != cell and abs(x - cell.x) + abs(y - cell.y) > 2:
				var trial: Dictionary = world.sim.settlement.preview("lamp_post", Vector2i(x, y), false, [])
				if trial["ok"]:
					site_cell = Vector2i(x, y)
					site_preview = trial
	check(site_preview["ok"], "fixture: a second lamp post spot exists for an unfinished site")
	world.sim.settlement.allow_retired = false
	var base := Save.capture(world)
	var before := goods_total(world.sim.inventory)
	check(base["schema"] == Save.VERSION and Save.VERSION == 37 and Save.LEGACY_VERSIONS.has(36) and Save.LEGACY_VERSIONS.has(35) and Save.LEGACY_VERSIONS.has(34) and Save.LEGACY_VERSIONS.has(33) and Save.LEGACY_VERSIONS.has(30) and Save.LEGACY_VERSIONS.has(29) and Save.LEGACY_VERSIONS.has(28) and Save.LEGACY_VERSIONS.has(27) and Save.LEGACY_VERSIONS.has(26) and Save.LEGACY_VERSIONS.has(25) and Save.LEGACY_VERSIONS.has(20) and Save.LEGACY_VERSIONS.has(19) and Save.LEGACY_VERSIONS.has(13) and Save.LEGACY_VERSIONS.has(14) and Save.LEGACY_VERSIONS.has(15) and Save.LEGACY_VERSIONS.has(17) and Save.LEGACY_VERSIONS.has(18), "schema 37 retains previous save readers")
	var v13 := base.duplicate(true)
	v13["schema"] = 13
	v13["buildings"].append({"kind": "lamp_post", "anchor": cell, "rotated": false, "access": placed["access"], "priority": "normal", "level": 2})
	v13["daynight"]["lamps"]["lamp_post_%d_%d" % [cell.x, cell.y]] = {"fuel": 1, "lit": false, "burned": 3}
	var site_id := "site_lamp_post_%d_%d" % [site_cell.x, site_cell.y]
	v13["sites"].append({"kind": "lamp_post", "anchor": site_cell, "rotated": false, "access": site_preview["access"], "priority": "normal", "upgrade": false, "level_to": 1, "state": {"id": site_id, "delivered": {"wood": 2, "scrap": 0}, "work_done": 0, "progress": 0.0, "state": "waiting_materials", "facts": {"building": 0.0, "waiting_materials": 0.0, "no_builder": 0.0}}})
	v13["ledger"]["site_reserved"][site_id] = {}
	var migrated := Save.decode(v13.duplicate(true), cfg)
	check(not migrated.is_empty() and migrated["data"]["schema"] == Save.VERSION, "a v13 save holding a lamp post and a lamp site migrates and decodes")
	if not migrated.is_empty():
		var town = migrated["settlement"]
		var inv = migrated["inventory"]
		check(town.building_count("lamp_post") == 0 and town.sites.all(func(s): return s["kind"] != "lamp_post") and migrated["data"]["daynight"]["lamps"].is_empty(), "the lamp post, the lamp site and its fuel record are gone")
		# L1 + L2 cost (wood 4 scrap 4, planks 3 scrap 3) + 1 fuel + 2 wood delivered to the site.
		var refund := (4 + 4) + (3 + 3) + 1 + 2
		check(goods_total(inv) == before + refund, "everything it cost, held and had delivered comes back: +%d goods (%d -> %d)" % [refund, before, goods_total(inv)])
		check(inv.cache_total() == 0 and inv.stock_snapshot()["fuel"] == base["ledger"]["stock"]["fuel"] + 1, "with room in storage the refund goes to storage (fuel is back)")
		check(not migrated["sites"].has(site_id), "no construction site is left behind")
	# The same lamp post in a v14 save (the version M0-04 produced) is refunded too.
	var v14 := v13.duplicate(true)
	v14["schema"] = 14
	var migrated14 := Save.decode(v14, cfg)
	check(not migrated14.is_empty() and migrated14["data"]["schema"] == Save.VERSION and migrated14["settlement"].building_count("lamp_post") == 0 and goods_total(migrated14["inventory"]) == before + (4 + 4) + (3 + 3) + 1 + 2, "a v14 save holding a lamp post migrates to v15 with the same full refund")
	# Full storage: the refund waits in the cache and is never deleted.
	var full := v13.duplicate(true)
	var hq: Dictionary = full["ledger"]["holders"]["hq"]
	var used := 0
	for good in hq["stock"]:
		used += int(hq["stock"][good])
	hq["stock"]["wood"] = int(hq["stock"]["wood"]) + int(hq["capacity"]) - used
	full["ledger"]["stock"]["wood"] = int(full["ledger"]["stock"]["wood"]) + int(hq["capacity"]) - used
	var depots := 0
	for id in full["ledger"]["holders"]:
		if id != "hq":
			depots += 1
	var full_before: int = 0
	for good in full["ledger"]["stock"]:
		full_before += int(full["ledger"]["stock"][good])
	for good in full["ledger"]["cache"]:
		full_before += int(full["ledger"]["cache"][good])
	var overflow := Save.decode(full, cfg)
	if depots == 0:
		check(not overflow.is_empty() and goods_total(overflow["inventory"]) == full_before + 17, "with storage full the 17 refunded goods wait in the cache: nothing is deleted")
		check(not overflow.is_empty() and overflow["inventory"].cache_total() >= 17, "the full-storage refund sits in the cache")
	else:
		check(not overflow.is_empty() and goods_total(overflow["inventory"]) == full_before + 17, "with storage full nothing is deleted")
	# A worker that was carrying fuel to the lamp keeps its cargo and drops the errand.
	var carrier := v13.duplicate(true)
	var lamp_key := "lamp_post_%d_%d" % [cell.x, cell.y]
	carrier["workers"][0]["cargo"] = 1
	carrier["workers"][0]["cargo_kind"] = "fuel"
	carrier["ledger"]["cargo"]["fuel"] = int(carrier["ledger"]["cargo"].get("fuel", 0)) + 1
	carrier["workers"][0]["job"] = {"type": "transport", "good": "fuel", "qty": 1, "from": {"type": "holder", "id": "hq"}, "to": {"type": "lamp", "id": lamp_key}}
	carrier["workers"][0]["state"] = "to_dest"
	var carried := Save.decode(carrier, cfg)
	check(not carried.is_empty() and carried["data"]["workers"][0]["job"].is_empty() and int(carried["data"]["workers"][0]["cargo"]) == 1, "a hauler heading for a retired lamp keeps its cargo and drops the errand")
	world.queue_free()
	await process_frame

## Defect found while making M0-02 pass the economy audit: a stranded person was picked for a pin.
func _m0_02_fixes() -> void:
	var cfg := Config.load_data()
	# A pin never takes a stranded person (no walkable route): their new role would never start.
	var sim := SimWorld.new()
	sim.setup(cfg, 78)
	sim.inventory.storage_capacity = 400
	sim.hero.teleport(Vector3(-23.4, 0.8, -23.4))
	for good in {"wood": 80, "scrap": 60, "planks": 30}:
		sim.inventory.receive_worker(good, {"wood": 80, "scrap": 60, "planks": 30}[good])
	sim.settlement.place("well", spot(sim, "well"), false, [])
	sim.sync_stations()
	var well := ""
	for sid in sim.station_ids():
		if sid.begins_with("well"):
			well = sid
	check(well != "", "fixture: a well")
	# Both candidates are Makers (the best rank), so only distance and the stranded state decide.
	sim.apply({"cmd": "faction", "action": "assign", "id": 0, "value": "maker"})
	sim.apply({"cmd": "faction", "action": "assign", "id": 1, "value": "maker"})
	var stuck = sim.workers[0]
	var free = sim.workers[1]
	stuck.position = sim.stations[well].point
	free.position = free.home # a spot with a route home (the pin also checks that now)
	stuck.state = "path blocked"
	free.state = "target met"
	var staffed: Dictionary = sim.apply({"cmd": "jobs", "action": "staff", "target": well, "delta": 1})
	check(staffed["ok"] and free.workplace == well and stuck.workplace == "", "(+) skips the nearer person who is stranded (path blocked) and pins the one who can walk")

## M0-05 (economy model, Changes tab): station cycles (half as long since 2026-12-22: short runs) and the gather time per unit.
func _m0_05() -> void:
	var cfg := Config.load_data()
	var want := {"planks": 12.0, "fuel": 12.0, "metal": 20.0, "tools": 24.0, "medicine": 20.0, "food_farm": 16.0, "components": 32.0, "water": 12.0}
	for r in cfg["content"]["recipes"]["recipes"]:
		if want.has(r["id"]):
			check(is_equal_approx(float(r["work_seconds"]), float(want[r["id"]])), "M0-05: recipe %s takes %.0f s per cycle" % [r["id"], want[r["id"]]])
	check(is_equal_approx(float(cfg["workers"]["work_seconds"]), 6.0), "M0-05: a gatherer takes 6 s per unit (workers.work_seconds)")
	var Content = load("res://scripts/core/content.gd")
	var slow: Dictionary = cfg["content"].duplicate(true)
	slow["recipes"]["recipes"][0]["work_seconds"] = 90.0
	check(Content.validate(slow) == "", "M0-05: a 90 s recipe cycle is valid")
	slow["recipes"]["recipes"][0]["work_seconds"] = 91.0
	check(Content.validate(slow) != "", "M0-05: a recipe cycle over 90 s is rejected")
	slow["recipes"]["recipes"][0]["work_seconds"] = 0.5
	check(Content.validate(slow) != "", "M0-05: a recipe cycle under 1 s is rejected")
	var house_ok := false
	var supplies: Dictionary = cfg["content"]["tiers"]["house_daily_supplies"]
	for key in supplies:
		if str(key).ends_with("1") and int(supplies[key].get("food", 0)) == 4 and int(supplies[key].get("water", 0)) == 2:
			house_ok = true
	check(house_ok, "M0-05: the level 1 house still needs 4 food and 2 water a day")

## M0-03 (owner, 2026-12-08): the population cap of 12 is gone; beds in supplied houses are the limit.
func _m0_03() -> void:
	var cfg := Config.load_data()
	check(Config.validate(cfg).is_empty() and not cfg["workers"].has("population_max"), "M0-03: data/balance.json has no population_max and validates")
	var stale := cfg.duplicate(true)
	stale["workers"]["population_max"] = 12
	check(not Config.validate(stale).is_empty(), "M0-03: a leftover population_max key is rejected")
	for b in cfg["content"]["buildings"]["buildings"]:
		if b["id"] == "house":
			b["levels"][0]["beds"] = 16
	var sim := SimWorld.new()
	sim.setup(cfg, 431)
	sim.inventory.storage_capacity = 600
	sim.hero.teleport(Vector3(-23.4, 0.8, -23.4))
	for good in ["wood", "planks", "food", "water"]:
		sim.inventory.receive_worker(good, 200)
	var houses := 0
	for i in range(2):
		var cell := spot(sim, "house")
		if cell.x >= 0 and sim.settlement.place("house", cell, false, []):
			houses += 1
			sim.sync_stations()
			sim.housing.refresh()
	check(houses == 2 and sim.housing.total_beds() >= 30, "fixture: free beds in supplied houses (%d beds)" % sim.housing.total_beds())
	for day in range(30):
		for id in sim.housing.house_ids():
			var building: Dictionary = sim.housing.building_of(id)
			for good in sim.housing.daily_need(building):
				sim.housing.accept(id, good, sim.housing.buffer_cap(building, good))
		sim.inventory.receive_worker("food", 20)
		for i in range(DAY):
			sim.step()
	check(sim.faction.living_count() > 24, "with 30 free beds in supplied houses the population passes 24 (%d people)" % sim.faction.living_count())
	check(sim.faction.living_count() <= sim.housing.population_cap(), "and never exceeds the beds (+2 at HQ): %d of %d" % [sim.faction.living_count(), sim.housing.population_cap()])
	var bare := SimWorld.new()
	bare.setup(Config.load_data(), 432)
	bare.hero.teleport(Vector3(-23.4, 0.8, -23.4))
	bare.inventory.receive_worker("food", 40)
	for i in range(3 * DAY):
		bare.step()
	check(bare.faction.living_count() == 3 and bare.housing.wanderers_total == 0, "arrivals still need a free bed in a supplied house: none come without one")


## Three gatherers on deep starting nodes with a high target, hero parked far away.
func gatherers(seed_value: int) -> SimWorld:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), seed_value)
	sim.inventory.storage_capacity = 400
	sim.hero.teleport(Vector3(-23.4, 0.8, -23.4))
	for id in sim.fields.order.duplicate():
		if str(id) in ["wood_0", "wood_1", "wood_2", "scrap_0", "scrap_1", "scrap_2", "food_0", "food_1", "food_2"]:
			sim.fields.nodes[id]["units"] = 900
			sim.fields.nodes[id]["max"] = 900
		else:
			sim.fields._remove(id)
	sim.fields._sync_blocking()
	for id in [0, 1, 2]:
		sim.faction.set_target(["wood", "scrap", "food"][id], 300)
		sim.apply({"cmd": "faction", "action": "assign", "id": id, "value": ["wood", "scrap", "food"][id], "quantity": 1})
	return sim

func gathered_total(sim: SimWorld) -> int:
	var total := 0
	for k in sim.facts.gathered:
		total += int(sim.facts.gathered[k])
	return total


func goods_total(inv) -> int:
	var total := 0
	for good in inv.stock_snapshot():
		total += int(inv.stock_snapshot()[good])
	for good in inv.cache_snapshot():
		total += int(inv.cache_snapshot()[good])
	return total

## M0-04: the fishery and the fish recipe are gone; old saves refund fisheries in full.
func _m0_04() -> void:
	var cfg := Config.load_data()
	var ids: Array = cfg["content"]["buildings"]["buildings"].map(func(b): return b["id"])
	var recipe_ids: Array = cfg["content"]["recipes"]["recipes"].map(func(r): return r["id"])
	var stations: Array = cfg["content"]["recipes"]["recipes"].map(func(r): return r["station"])
	var unlocked := false
	for tier in cfg["content"]["tiers"]["tiers"]:
		if (tier.get("unlocks", []) as Array).has("fishery"):
			unlocked = true
	check(not ids.has("fishery") and not recipe_ids.has("fish") and not stations.has("fishery") and not unlocked, "M0-04: no fishery building, fish recipe or tier unlock in the data")
	check(not (load("res://scripts/ui/strategy_panel.gd").TYPES as Array).has("fishery"), "M0-04: the build list has no fishery")
	var probe := SimWorld.new()
	probe.setup(cfg, 9)
	check(not probe.settlement.preview("fishery", Vector2i(9, 9), false, [])["ok"], "M0-04: a fishery cannot be placed")

	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	var base := Save.capture(world)
	var before := goods_total(world.sim.inventory)
	check(base["schema"] == Save.VERSION and Save.VERSION == 37 and Save.LEGACY_VERSIONS.has(36) and Save.LEGACY_VERSIONS.has(35) and Save.LEGACY_VERSIONS.has(34) and Save.LEGACY_VERSIONS.has(33) and Save.LEGACY_VERSIONS.has(30) and Save.LEGACY_VERSIONS.has(29) and Save.LEGACY_VERSIONS.has(28) and Save.LEGACY_VERSIONS.has(27) and Save.LEGACY_VERSIONS.has(26) and Save.LEGACY_VERSIONS.has(25) and Save.LEGACY_VERSIONS.has(20) and Save.LEGACY_VERSIONS.has(19) and Save.LEGACY_VERSIONS.has(13), "schema 37 retains previous save readers")
	var cell := Vector2i(9, 9)
	var hq_cell := Vector2i(12, 12)
	var access := Vector3(0.5, 0.0, 4.5)
	var v13 := base.duplicate(true)
	v13["schema"] = 13
	v13["buildings"].append({"kind": "fishery", "anchor": cell, "rotated": false, "access": access, "priority": "normal", "level": 2})
	var sid := "fishery_%d_%d" % [cell.x, cell.y]
	v13["stations"][sid] = {"input": {}, "output": {"food": 3}, "progress": 0.0, "state": "waiting", "facts": {}, "cycles": 0, "consumed": {}, "produced": {}, "recipe": "fish"}
	var site_id := "site_fishery_%d_%d" % [hq_cell.x, hq_cell.y]
	v13["sites"].append({"kind": "fishery", "anchor": hq_cell, "rotated": false, "access": access, "priority": "normal", "upgrade": false, "level_to": 1, "state": {"id": site_id, "delivered": {"wood": 2, "scrap": 1}, "work_done": 0, "progress": 0.0, "state": "waiting_materials", "facts": {}}})
	v13["ledger"]["site_reserved"][site_id] = {}
	# The fishery record is removed before anything validates it, so its footprint does not matter.
	var data := Save.decode(v13.duplicate(true), cfg)
	check(not data.is_empty() and data["data"]["schema"] == Save.VERSION, "a v13 save holding a fishery and a fishery site migrates and decodes")
	if not data.is_empty():
		var inv = data["inventory"]
		var refund := (8 + 4) + (4 + 4) + 3 + 2 + 1
		check(data["settlement"].building_count("fishery") == 0 and data["sites"].is_empty() and not data["stations"].has(sid), "the fishery, its site and its station are gone")
		check(goods_total(inv) == before + refund, "both levels of cost, the held food and the delivered goods come back: +%d goods (%d -> %d)" % [refund, before, goods_total(inv)])
	# Full storage: the refund waits in the cache and is never deleted.
	var full := v13.duplicate(true)
	var hq: Dictionary = full["ledger"]["holders"]["hq"]
	var used := 0
	for good in hq["stock"]:
		used += int(hq["stock"][good])
	var room := int(hq["capacity"]) - used
	hq["stock"]["wood"] = int(hq["stock"]["wood"]) + room
	full["ledger"]["stock"]["wood"] = int(full["ledger"]["stock"]["wood"]) + room
	var other_holders: int = full["ledger"]["holders"].size() - 1
	var full_before := 0
	for good in full["ledger"]["stock"]:
		full_before += int(full["ledger"]["stock"][good])
	for good in full["ledger"]["cache"]:
		full_before += int(full["ledger"]["cache"][good])
	var overflow := Save.decode(full, cfg)
	check(other_holders == 0 and not overflow.is_empty() and goods_total(overflow["inventory"]) == full_before + 26 and overflow["inventory"].cache_total() >= 26, "with storage full the 26 refunded goods wait in the cache: nothing is deleted")
	# A worker that was operating the fishery loses the errand and keeps its cargo.
	var op := v13.duplicate(true)
	op["workers"][0]["job"] = {"type": "operate", "station": sid}
	op["workers"][0]["workplace"] = sid
	op["workers"][0]["state"] = "operating"
	var op_data := Save.decode(op, cfg)
	check(not op_data.is_empty() and op_data["data"]["workers"][0]["job"].is_empty() and str(op_data["data"]["workers"][0]["workplace"]) == "", "a Maker pinned to a removed fishery is released")
	world.queue_free()
	await process_frame
