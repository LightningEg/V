extends "res://tests/orders_skills_tests.gd"
## Trips and parts (owner, 2026-12-22, item 3): Guards leave the valley with provisions and bring back machine parts
## nobody can make. Sending, the rule shown before, walking out and home, being hurt, too weak, called back, parts in
## machines, saving at every stage and old saves. Desktop / headless.
const Valley = preload("res://scripts/core/valley.gd")

func _run() -> void:
	root.size = Vector2i(540, 960)
	_send_and_return()
	_hurt_and_weak()
	_call_back()
	_blocks_and_people()
	_parts()
	_all_places()
	var world := MAIN.instantiate() as World
	world.autosave_enabled = false
	world.save_path = SAVE_PATH
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	for i in 3:
		await process_frame
	world.close_guide()
	world.set_free_play(true)
	_saves(world)
	await _screens(world)
	Save.clear(SAVE_PATH)
	world.queue_free()
	await process_frame
	print("Trips: %d/%d" % [n - fail, n])
	quit(0 if fail == 0 else 1)

func trip(sim, action: String, more: Dictionary = {}) -> Dictionary:
	return sim.apply({"cmd": "trips", "action": action}.merged(more))

func send(sim, guards: int, place := "bus_yard") -> Dictionary:
	return trip(sim, "send", {"place": place, "guards": guards})

## A town with `count` Guards on duty and full stores.
func guarded(count: int) -> SimWorld:
	var sim := town()
	guards(sim, count)
	rich(sim)
	return sim

func guards(sim, count: int) -> void:
	while sim.workers.size() < count + 2:
		sim.debug_admit_survivor()
	for w in sim.workers: # the shared town rests its first three
		if w.health_status == "injured":
			w.health_status = "healthy"
			w._start_role()
	for i in count:
		sim.apply({"cmd": "faction", "action": "assign", "id": i, "value": "guard", "quantity": 1})
	for i in 1200:
		if sim.trips._ready().size() == count:
			break
		sim.step()
	check(sim.trips._ready().size() == count, "fixture: %d Guards on duty" % count)

## Steps until the trip is in `state` ("" = over). False when it takes too long.
func until(sim, state: String, most := 6000) -> bool:
	for i in most:
		if str(sim.trips.trip.get("state", "")) == state:
			return true
		sim.step()
	return false

func events(sim, kind: String) -> Array:
	return sim.drain_events().filter(func(e): return e["type"] == kind)

func _send_and_return() -> void:
	var sim := guarded(3)
	var crew: Array = sim.trips._ready()
	var food: int = sim.inventory.stock_of("food")
	var coins: int = sim.neighbors.coins
	sim.drain_events()
	var guess: Dictionary = sim.trips.predict("bus_yard", 3)
	check(guess == {"group": 9, "points": 5, "won": true, "hurt": 0}, "three Guards at the Bus yard: safe, and it says so before (%s)" % str(guess))
	var sent := send(sim, 3)
	check(sent["ok"] and sim.inventory.stock_of("food") == food - 6 and sim.trips.trip["members"] == crew, "they take 6 food along (%s)" % sent["reason"])
	check(sim.groups.guard_ids().is_empty() and int(sim.guards_snapshot()["away"]) == 3, "and are not at home")
	var start: Vector3 = sim.workers[crew[0]].position
	sim.step()
	var pace: float = sim.workers[crew[0]].position.distance_to(start)
	check(pace < 1.0 and not sim.workers[crew[0]].away, "they walk, nobody jumps")
	check(until(sim, "away") and crew.all(func(g): return sim.workers[g].away), "all reach the edge of the known land and are gone")
	var edge: Vector3 = sim.trips.trip["exit"]
	check(crew.all(func(g): return sim.workers[g].position.distance_to(edge) < 2.5) and sim.settlement.is_revealed(Valley.section_at(edge)), "at the exit, on land that is known")
	var ticks: int = sim.clock.ticks
	check(until(sim, "home") and absf((sim.clock.ticks - ticks) * 0.1 - 60.0) < 1.0, "away for one minute (%.1f s)" % ((sim.clock.ticks - ticks) * 0.1))
	check(sim.trips.parts.is_empty() and sim.neighbors.coins == coins, "nothing arrives before they do")
	check(until(sim, "") and sim.trips.parts == {"motor": 1} and sim.neighbors.coins == coins + 10, "home: one Motor and 10 coins, once")
	var told := events(sim, "trip_home")
	check(told.size() == 1 and told[0]["won"] and told[0]["parts"] == {"motor": 1}, "the town hears of it once")
	check(crew.all(func(g): return sim.workers[g].health_status == "healthy" and not sim.workers[g].away and sim.workers[g].requested_role == "guard"), "nobody is hurt")
	check(send(sim, 3)["reason"] == "Again in 3 days.", "the place rests for three days")
	for i in 60:
		sim.step()
	check(crew.any(func(g): return sim.workers[g].state != "guarding"), "and they go back to work")
	sim.trips.rests["bus_yard"] = sim.clock.day_index()
	check(send(sim, 1)["ok"], "after that it is worth a trip again")

func _hurt_and_weak() -> void:
	var sim := guarded(3)
	sim.trips.worn = {}
	sim.trips._places["bus_yard"]["points"] = 8
	check(sim.trips.predict("bus_yard", 3) == {"group": 9, "points": 8, "won": true, "hurt": 2}, "just strong enough: won, two hurt")
	sim.drain_events()
	send(sim, 3)
	check(until(sim, "") and sim.trips.parts == {"motor": 1}, "they bring the Motor")
	var hurt: int = sim.workers.filter(func(w): return w.health_status == "injured").size()
	check(hurt == events(sim, "worker_injured").size() and hurt <= 2 and sim.workers.all(func(w): return w.health_status != "dead"), "%d hurt at home, nobody died" % hurt)
	sim = guarded(2)
	sim.trips._places["bus_yard"]["points"] = 10
	var guess: Dictionary = sim.trips.predict("bus_yard", 2)
	check(not guess["won"] and guess["group"] == 6, "two are too weak for 10, and it says so")
	var coins: int = sim.neighbors.coins
	send(sim, 2)
	check(until(sim, "") and sim.trips.parts.is_empty() and sim.neighbors.coins == coins, "too weak: they bring nothing")
	check(sim.trips.points("bus_yard") == 4 and sim.trips.days_left("bus_yard") == 0, "but the place is weaker for good and open at once")

func _call_back() -> void:
	var sim := guarded(2)
	var food: int = sim.inventory.stock_of("food")
	send(sim, 2)
	for i in 20:
		sim.step()
	check(trip(sim, "back")["ok"] and sim.trips.trip.is_empty() and sim.inventory.stock_of("food") == food, "called back on the way: every bit of food returns")
	send(sim, 2)
	until(sim, "away")
	check(not trip(sim, "back")["ok"] and sim.trips.active(), "beyond the valley they cannot be called")
	sim = guarded(2)
	send(sim, 2)
	check(sim.inventory.set_holder_capacity("hq", sim.inventory.holder_total("hq")), "fixture: full stores")
	var stock := var_to_str(sim.inventory.stock_snapshot())
	check(trip(sim, "back")["reason"] == "No room in storage." and sim.trips.active() and var_to_str(sim.inventory.stock_snapshot()) == stock, "with no room the call is refused whole, and they go on")

func _blocks_and_people() -> void:
	var sim := guarded(3)
	check(send(sim, 0)["ok"] == false and send(sim, 4)["ok"] == false and send(sim, 2, "nowhere")["ok"] == false, "none, too many, or an unknown place: refused")
	check(send(sim, 3, "glass_farm")["reason"] == "Clear 1 more nest.", "a far place opens with the first nest")
	var reserve: int = sim.inventory.stock_of("food") - sim.inventory.available("food")
	sim.inventory.transact({"food": sim.inventory.available("food") - 5}, {})
	check(send(sim, 2)["reason"] == "Not enough goods." and sim.inventory.available("food") == 5 and sim.inventory.stock_of("food") == reserve + 5, "the protected food is never taken")
	rich(sim)
	sim.trips._places["bus_yard"]["points"] = 2
	sim.apply({"cmd": "jobs", "action": "guards_order", "value": "follow"})
	check(send(sim, 2)["ok"] and not send(sim, 1)["ok"], "one trip at a time")
	var crew: Array = sim.trips.trip["members"].duplicate()
	check(sim.trips.most() == 1 and sim.clearing.healthy_guards().size() == 1, "whoever is on it cannot be sent elsewhere")
	# A new job for someone who is away, and an illness on the way.
	sim.apply({"cmd": "faction", "action": "assign", "id": crew[0], "value": "gatherer", "quantity": 1})
	until(sim, "away")
	check(sim.workers[crew[0]].away, "a new job waits until they are back")
	sim.workers[crew[1]].casualty("infected")
	sim.step()
	check(not sim.trips.has(crew[1]) and not sim.workers[crew[1]].away, "whoever falls ill is off the trip")
	check(until(sim, "") and sim.trips.parts == {"motor": 1}, "the others still bring the find")
	for i in 100:
		sim.step()
	check(sim.workers[crew[0]].role == "gatherer" and sim.workers[crew[0]].state != "guarding", "and the new job starts at home (%s)" % sim.workers[crew[0]].state)

func _parts() -> void:
	var sim := town()
	var mill = machine(sim, "sawmill", 1)
	var second = machine(sim, "smelter", 1)
	check(not trip(sim, "fit", {"station": mill.id, "part": "motor"})["ok"] and mill.part == "", "no part, nothing to fit")
	sim.trips.parts = {"motor": 1, "solar": 1, "gauge": 1}
	var alone: float = mill.own_rate()
	var batch: float = mill.batch_seconds()
	check(trip(sim, "fit", {"station": mill.id, "part": "motor"})["ok"] and is_equal_approx(mill.batch_seconds() * 1.5, batch) and not sim.trips.parts.has("motor"), "Motor: a batch takes %.0f s instead of %.0f" % [mill.batch_seconds(), batch])
	check(trip(sim, "fit", {"station": mill.id, "part": "solar"})["ok"] and sim.trips.parts == {"motor": 1, "gauge": 1} and is_equal_approx(mill.batch_seconds(), batch), "another part in its place: the Motor is free again")
	check(is_equal_approx(mill.own_rate(), alone + 1.0), "Solar roof: the work of one more person, also with nobody there")
	check(trip(sim, "fit", {"station": second.id, "part": "motor"})["ok"] and second.part == "motor" and mill.part == "solar", "each machine its own")
	check(not trip(sim, "fit", {"station": second.id, "part": "solar"})["ok"] and second.part == "motor", "a part cannot be in two machines")
	trip(sim, "fit", {"station": mill.id, "part": "gauge"})
	var more := 0
	for i in 9:
		more += mill._bonus(str(mill.recipe_out.keys()[0]), i)
	check(more == 3 and is_equal_approx(mill.own_rate(), alone), "Fine gauge: one more from every third batch")
	check(trip(sim, "fit", {"station": mill.id, "part": ""})["ok"] and mill.part == "" and mill.part_every == 0 and sim.trips.parts == {"solar": 1, "gauge": 1}, "taken out, the machine is as before")
	var b: Array = sim.settlement.buildings.filter(func(x): return sim.station_id(x["kind"], x["anchor"]) == second.id)
	sim.settlement.buildings.erase(b[0])
	sim.sync_stations()
	check(not sim.stations.has(second.id) and sim.trips.parts == {"solar": 1, "gauge": 1, "motor": 1} and sim.trips.fitted.is_empty(), "a machine torn down gives its part back")

func _all_places() -> void:
	var sim := guarded(6)
	for nest in sim.nests.nests:
		nest["cleared"] = true
	var open: Array = sim.trips._places.keys().filter(func(id): return sim.trips.nests_missing(id) == 0)
	check(open.size() == 5, "with every nest cleared every place is known (%d of %d)" % [open.size(), sim.trips._places.size()])
	for id in open:
		rich(sim)
		var guess: Dictionary = sim.trips.predict(id, 6)
		check(guess["won"], "%s can be won by six Guards (%d against %d)" % [id, guess["group"], guess["points"]])
		var before: Dictionary = sim.trips.parts.duplicate()
		check(send(sim, mini(6, sim.trips.most()), id)["ok"] and until(sim, ""), "%s: there and back" % id)
		if guess["hurt"] == 0:
			check(sim.trips.parts != before, "%s: something came home" % id)
		for w in sim.workers:
			if w.health_status != "healthy":
				sim.faction.set_casualty(w.recruit_id, "healthy")
				w.health_status = "healthy"
				w.request_role("guard")
		for i in 1500:
			if sim.trips._ready().size() == 6:
				break
			sim.step()

## Save, load and compare everything the sim knows, then go on to the end.
func again(world: World, tag: String) -> void:
	var before: Dictionary = world.sim.state_parts()
	var gone: Array = world.sim.workers.map(func(w): return w.away)
	check(world.save_checkpoint(SAVE_PATH) and world.load_checkpoint(SAVE_PATH), "%s: saves and loads" % tag)
	var after: Dictionary = world.sim.state_parts()
	var differ: Array = before.keys().filter(func(k): return var_to_str(before[k]) != var_to_str(after[k]))
	check(differ.is_empty() and world.sim.workers.map(func(w): return w.away) == gone, "%s: exactly as it was %s" % [tag, str(differ)])

func _saves(world: World) -> void:
	var sim = world.sim
	check(not Save.capture(world).has("trips"), "a town that never sent anyone saves nothing about trips")
	guards(sim, 2)
	check(put(sim, "sawmill").x >= 0, "fixture: a sawmill")
	world._rebuild_buildings()
	sim.inventory.receive_worker("food", maxi(0, 14 - sim.inventory.available("food")))
	sim.trips.parts = {"solar": 1}
	var mill: String = sim.stations.keys()[0]
	trip(sim, "fit", {"station": mill, "part": "solar"})
	check(send(sim, 2)["ok"], "two set out")
	for i in 15:
		sim.step()
	again(world, "on the way out")
	check(world.sim.stations[mill].part == "solar", "the fitted part is still in its machine")
	check(until(world.sim, "away"), "after loading they reach the edge")
	again(world, "beyond the valley")
	check(world.recruits.size() == world.sim.workers.size() and not world.recruits[world.sim.trips.trip["members"][0]].visible, "and stay out of sight")
	check(until(world.sim, "home"), "they turn back")
	world.sim.step()
	again(world, "on the way home")
	check(until(world.sim, "") and world.sim.trips.parts == {"motor": 1}, "one Motor, no matter how often it was loaded")
	again(world, "afterwards")
	var raw_save: Dictionary = Save.read_raw(SAVE_PATH)
	for change in [{"parts": {"motor": -1}}, {"parts": {"gold": 1}}, {"fitted": {mill: "gold"}}, {"trip": {"place": "bus_yard"}}, {"won": {"nowhere": 1}}, {"rests": 3}]:
		var wrong := raw_save.duplicate(true)
		wrong["trips"].merge(change, true)
		check(Save.decode(wrong, sim.config).is_empty(), "a broken record is refused (%s)" % str(change))
	raw_save["trips"]["fitted"]["sawmill_99_99"] = "gauge"
	world._restore_session(Save.decode(raw_save, sim.config))
	check(world.sim.trips.parts.get("gauge", 0) == 1, "a part in a machine that is gone comes back free")
	raw_save.erase("trips")
	var old: Dictionary = Save.decode(raw_save, sim.config)
	check(not old.is_empty(), "a save from before trips loads")
	world._restore_session(old)
	check(world.sim.trips.snapshot().is_empty() and world.sim.stations[mill].part == "", "and starts without any")

func _screens(world: World) -> void:
	var sim = world.sim
	sim.inventory.receive_worker("food", maxi(0, 14 - sim.inventory.available("food")))
	world.set_management(true, "trips")
	for i in 3:
		await process_frame
	var panel = world.trips_panel
	check(panel.visible and panel.find_children("Place_*", "", true, false).size() == 5, "the sheet shows five places")
	var go: Button = panel.find_child("Place_bus_yard", true, false).find_child("Send", true, false)
	check(go != null and not go.disabled, "the first can be sent to")
	go.pressed.emit()
	check(sim.trips.active(), "a tap sends them")
	panel.refresh(sim, true)
	check(panel.find_child("Running", true, false) != null and panel.find_child("Place_bus_yard", true, false) == null, "the trip stands on top, once")
	world.set_management(false)
	sim.trips.trip = {}
	sim.trips.parts = {"motor": 1}
	var at: int = -1
	for i in sim.settlement.buildings.size():
		if sim.settlement.buildings[i]["kind"] == "sawmill":
			at = i
	world.selection = {"type": "building", "id": at}
	world._refresh_selection()
	check(world.selection_card.card.model["buttons"].any(func(b): return b["id"] == "parts"), "a machine's card offers the part")
	world._card_action("part_motor")
	var b: Dictionary = sim.settlement.buildings[at]
	var id: String = sim.station_id(b["kind"], b["anchor"])
	check(sim.stations[id].part == "motor", "a tap fits it")
	world._update_hud()
	check(world.building_root.get_node_or_null(id + "/Part") != null, "it stands beside the machine")
	world._card_action("part_motor")
	world._update_hud()
	check(sim.stations[id].part == "" and world.building_root.get_node_or_null(id + "/Part") == null, "a second tap takes it out")
