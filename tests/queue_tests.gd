extends SceneTree
## Owner, 2026-12-26: "I can press on upgrade and it wait for queue. If the game cannot find material it goes for the
## next building to finish it." Also: goods for an upgrade are put down first and at any machine of the kind, and the
## Take card lists what each build, upgrade and machine misses.
## With a display and `-- --shot=file.png` it keeps a picture of that card.
const MAIN = preload("res://scenes/main.tscn")
const Save = preload("res://scripts/core/session_save.gd")
const HeroWork = preload("res://scripts/sim/sim_hero_work.gd")
const CardData = preload("res://scripts/ui/card_data.gd")
var n := 0
var fail := 0
var world
var sim
var town
var ledger

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, caption: String) -> void:
	n += 1
	if ok:
		print("PASS: ", caption)
	else:
		fail += 1
		printerr("FAIL: ", caption)

func upgrade(at: Vector2i) -> Dictionary:
	return sim.apply({"cmd": "strategy", "action": "upgrade_building", "id": "", "cell": at})

func stock(goods: Dictionary) -> void:
	for good in ledger.KINDS:
		ledger.take_from_holder("hq", good, 10000)
	for good in goods:
		ledger.receive_worker(good, goods[good], "hq")

func empty_bag() -> void:
	for good in ledger.cargo_snapshot():
		ledger.remove_cargo(good, int(ledger.cargo_snapshot()[good]))
	sim.hero_fetch = {}
	sim.hero_picked = {}
	sim.hero_site = {}

func bag(good: String) -> int:
	return int(ledger.cargo_snapshot().get(good, 0))

func stand(at: Vector2i) -> void:
	var b: Dictionary = town.buildings[town.building_at_anchor(at)]
	sim.hero.position = Vector3(b["access"].x, sim.hero.position.y, b["access"].z)
	sim.hero.velocity = Vector3.ZERO
	sim.hero.direction = Vector3.ZERO

func steps(count: int) -> void:
	for i in count:
		sim.step()

func put(kind: String, near: Vector3, goods: Dictionary = {}) -> Vector2i:
	var cell: Vector2i = town.nearest_valid_cell(kind, near)
	for good in ledger.KINDS:
		ledger.receive_worker(good, 60 if goods.is_empty() else int(goods.get(good, 0)), "hq")
	sim.apply({"cmd": "strategy", "action": "place", "id": kind, "cell": cell, "rotated": false})
	for i in 400: # somebody stands there: it starts when they have walked on
		if not town.sites.is_empty():
			break
		sim.step()
	if town.sites.is_empty():
		print("  not placed: ", town.last_result, " ", ledger.stock_snapshot(), " ", town.price(kind, cell))
		return cell
	var id: String = town.sites.back()["id"]
	for good in sim.sites[id].needs:
		sim.sites[id].accept(good, 999)
	sim.sites[id].work_done = sim.sites[id].work_total
	sim.finish_site(id)
	return cell

func _run() -> void:
	root.size = Vector2i(540, 960)
	world = MAIN.instantiate()
	world.autosave_enabled = false
	world.save_path = "user://queue-test.dat"
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	for i in 3:
		await process_frame
	world.close_guide()
	world.set_free_play(true)
	sim = world.sim
	town = sim.settlement
	ledger = sim.inventory
	_saved()
	sim = world.sim
	town = sim.settlement
	ledger = sim.inventory
	for w in sim.workers: # nobody else moves goods or stands in the way
		w.casualty("injured")
		w.position = Vector3(2, 0, 3)
	ledger.set_holder_capacity("hq", 2000)
	sim.raids.enabled = false
	var saw := put("sawmill", Vector3(6, 0, 10))
	var saw2 := put("sawmill", Vector3(-8, 0, 12))
	var house := put("house", Vector3(10, 0, -8))
	check(town.building_at_anchor(saw) >= 0 and town.building_at_anchor(saw2) >= 0 and saw != saw2 and town.building_at_anchor(house) >= 0, "fixture: two Sawmills and a House")
	_line(saw, saw2, house)
	_hand_over(saw, saw2)
	_short(saw)
	await _card(saw)
	world.queue_free()
	await process_frame
	print("Queue: %d/%d" % [n - fail, n])
	quit(0 if fail == 0 else 1)

func _saved() -> void:
	var saw := put("sawmill", Vector3(6, 0, 10), {"wood": 12, "scrap": 8})
	stock({})
	check(town.building_at_anchor(saw) >= 0 and upgrade(saw)["ok"] and town.raises.size() == 1, "fixture: an upgrade waits")
	var data: Dictionary = Save.capture(world).duplicate(true)
	var opened: Dictionary = Save.decode(data.duplicate(true), world.config)
	check(not opened.is_empty(), "a town with an upgrade in line saves and opens")
	if not opened.is_empty():
		world._restore_session(opened)
		var now = world.sim.settlement
		check(now.raises.size() == 1 and now.raises[0]["anchor"] == saw, "and it still waits there")
	data.erase("raises")
	check(not Save.decode(data, world.config).is_empty(), "a save from before opens too")
	town = world.sim.settlement
	world.sim.apply({"cmd": "strategy", "action": "demolish", "id": "", "cell": saw})
	world.sim.step()
	check(town.building_at_anchor(saw) < 0 and town.waiting().is_empty(), "a building that is gone waits for nothing")
	town.raises = [] as Array[Dictionary]

func _line(saw: Vector2i, saw2: Vector2i, house: Vector2i) -> void:
	var saw_price: Dictionary = town.price("sawmill", saw, 2)
	var house_price: Dictionary = town.price("house", house, 2)
	print("  prices: ", saw_price, " ", house_price)
	stock({})
	var done := upgrade(saw)
	check(done["ok"] and town.sites.is_empty() and town.raises.size() == 1, "with an empty store Upgrade is taken and waits (%s)" % done["reason"])
	check(not upgrade(saw2)["ok"] and town.raises.size() == 1, "the same shared upgrade is not put in line twice")
	check(upgrade(house)["ok"] and town.raises.size() == 2, "another one can wait too")
	var need: Dictionary = sim.job_board.pending_need()
	check(saw_price.keys().all(func(g): return int(need.get(g, 0)) >= int(saw_price[g])) and house_price.keys().all(func(g): return int(need.get(g, 0)) >= int(house_price[g])), "the town saves for both (%s)" % str(need))
	var model: Dictionary = CardData.building(world, town.building_at_anchor(saw2), false)
	check(model["buttons"].any(func(b): return b["id"] == "upgrade_cancel") and not model["buttons"].any(func(b): return b["id"] == "upgrade"), "every machine of the kind shows that it waits and can cancel it")
	steps(15)
	check(town.sites.is_empty(), "nothing starts without goods")
	var records: Array = town.raises_snapshot()
	town.raises = [] as Array[Dictionary]
	check(town.restore_raises(records) and town.raises.size() == 2, "the line is kept in a save")
	check(not town.restore_raises([{"kind": 3}]) and town.restore_raises([{"kind": "house", "anchor": saw}]) and town.raises.is_empty(), "a broken record is refused, one without its building is dropped")
	town.restore_raises(records)
	# Only the second one can be paid: it passes the first.
	town.raises.reverse()
	check(town.raises[0]["kind"] == "house" and int(house_price["planks"]) > int(saw_price["planks"]), "fixture: the House waits first and needs more planks")
	stock(saw_price)
	steps(3)
	check(town.sites.size() == 1 and town.sites[0]["kind"] == "sawmill" and town.raises.size() == 1, "what can be paid starts, though something else waits before it")
	check(upgrade(saw)["ok"] and town.plan_status(town.raise_waiting(town.building_at_anchor(saw))) == "After level 2", "the level after that can wait already")
	steps(3)
	check(town.sites.size() == 1, "and comes after it")
	for site in town.sites.duplicate():
		sim.cancel_site(site["id"])
	for row in town.raises.duplicate():
		sim.apply({"cmd": "strategy", "action": "cancel_plan", "id": row["id"], "cell": Vector2i.ZERO})
	check(town.raises.is_empty() and town.waiting().is_empty(), "Cancel takes it out of the line")

func _hand_over(saw: Vector2i, saw2: Vector2i) -> void:
	var price: Dictionary = town.price("sawmill", saw, 2)
	stock(price)
	check(upgrade(saw)["ok"] and town.sites.size() == 1, "with the goods there it starts at once")
	var id: String = town.sites[0]["id"]
	var good: String = price.keys()[0]
	empty_bag()
	ledger.accept_cargo({good: 1})
	stand(saw)
	steps(2)
	check(int(sim.sites[id].delivered[good]) == 1 and bag(good) == 0, "at the machine itself his goods go to the upgrade")
	ledger.accept_cargo({good: 1})
	stand(saw2)
	steps(2)
	check(int(sim.sites[id].delivered[good]) == 2 and bag(good) == 0, "and at any other machine of the kind")
	check(sim.sites[id].materials_allow_next_unit() or HeroWork.nearby_station(sim) != null and HeroWork.nearby_station(sim).anchor == saw2, "with nothing to build yet he operates the machine (with goods for the first piece of work he builds)")
	for g in price:
		sim.sites[id].accept(g, 999)
	check(HeroWork.nearby_station(sim) == null and HeroWork.work_target(sim) == sim.sites[id], "with all goods there he builds on the upgrade first")
	var before: int = sim.sites[id].work_done
	steps(60)
	check(not sim.sites.has(id) or sim.sites[id].work_done > before, "and it goes on")
	for i in 4000:
		if not sim.sites.has(id):
			break
		sim.step()
	check(not sim.sites.has(id) and town.building_level(town.building_at_anchor(saw)) == 2 and town.building_level(town.building_at_anchor(saw2)) == 2, "worked on at the second, both are level 2")

func _short(saw: Vector2i) -> void:
	for site in town.sites.duplicate():
		sim.cancel_site(site["id"])
	stock({})
	empty_bag()
	if town.max_level("sawmill") < 3:
		return
	var price: Dictionary = town.price("sawmill", saw, 3)
	var good: String = price.keys()[0]
	upgrade(saw)
	check(town.raises.size() == 1, "level 3 waits")
	ledger.accept_cargo({good: 2})
	stand(saw)
	steps(12)
	check(town.raises.is_empty() and town.sites.size() == 1 and int(sim.sites[town.sites[0]["id"]].delivered[good]) == 2 and bag(good) == 0, "he brings a part himself: it opens and takes that part")
	var id: String = town.sites[0]["id"]
	ledger.receive_worker(good, 3, "hq")
	steps(12)
	check(int(ledger.site_reservation(id).get(good, 0)) == mini(3, sim.sites[id].missing(good)), "what comes in later is set aside for it")
	sim.demolish_site(id)
	check(not sim.sites.has(id) and ledger.site_reserved_total(good) == 0, "taken up again nothing stays promised")

func _card(saw: Vector2i) -> void:
	world.place_hero(Vector3(0, 0.8, 4))
	empty_bag()
	stock({"wood": 30, "planks": 6, "metal": 2})
	sim.settlement.raises = [] as Array[Dictionary]
	for st in sim.stations.values():
		for good in st.input:
			st.input[good] = 0
	upgrade(saw)
	put_site()
	sim.step()
	var rows: Array = HeroWork.wants(sim, "hq")
	print("  rows: ", rows)
	check(rows.any(func(r): return r["key"] == "make:sawmill" and int(r["can"].get("wood", 0)) > 0), "the Sawmill's input is a row")
	check(rows.any(func(r): return r["kind"] == "sawmill" and r["level"] == 3), "its upgrade is another")
	world._update_hud()
	world.world_take.open()
	var page = world.world_take
	await process_frame
	check(page.card != null and page._pages[0].visible and page.rows.has("make:sawmill"), "the card opens on what is needed")
	for i in 30:
		await process_frame
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			await create_timer(0.4).timeout
			root.get_texture().get_image().save_png(arg.trim_prefix("--shot="))
			await _pictures(arg.trim_prefix("--shot="), saw)
	page.rows["make:sawmill"].pressed.emit()
	check(bag("wood") > 0 and bag("planks") == 0 and page.card != null, "Take at the Sawmill takes its wood and nothing else")
	empty_bag()
	check(rows.filter(func(r): return r["kind"] == "sawmill" and r["level"] > 0).size() == 1, "one row for the upgrade, none for a level that comes later")
	var up: Array = HeroWork.wants(sim, "hq").filter(func(r): return r["kind"] == "sawmill" and r["level"] == 3)
	var done: Dictionary = HeroWork.take_for(sim, up[0]["key"])
	check(done["ok"] and town.sites.any(func(s): return s["kind"] == "sawmill" and s.get("upgrade", false)), "Take at the waiting upgrade takes what there is and opens it (%s)" % done["reason"])
	stand(saw)
	page.close()
	steps(3)
	var site = sim.sites[town.sites.filter(func(s): return s["kind"] == "sawmill")[0]["id"]]
	check(site.delivered_total() > 0 and ledger.cargo_total() == 0, "and he puts it all down there")
	check(not HeroWork.take_for(sim, "make:nothing")["ok"], "nonsense is refused")

## Only with a picture asked for: the building card and the Plans list with an upgrade in line.
func _pictures(path: String, saw: Vector2i) -> void:
	world.world_take.close()
	world.place_hero(town.buildings[town.building_at_anchor(saw)]["access"] + Vector3(0, 0.8, 1))
	empty_bag()
	world.selection = {"type": "building", "id": town.building_at_anchor(saw)}
	world._rebuild_sites()
	world._refresh_selection()
	await create_timer(1.5).timeout
	root.get_texture().get_image().save_png(path.replace(".png", "_card.png"))
	world.selection = {}
	world.set_management(true, "build")
	world.strategy_panel.plans_rows.show()
	world.strategy_panel.refresh(town, "build", true, [], town.waiting())
	await create_timer(1.0).timeout
	root.get_texture().get_image().save_png(path.replace(".png", "_plans.png"))
	world.set_management(false, "build")
	world.place_hero(Vector3(0, 0.8, 4))
	world.world_take.open()

func put_site() -> void:
	var cell: Vector2i = town.nearest_valid_cell("shelter", Vector3(6, 0, 16))
	sim.apply({"cmd": "strategy", "action": "place", "id": "shelter", "cell": cell, "rotated": false})
