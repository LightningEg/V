extends "res://tests/audit/human_play.gd"
## Probe: renders the everyday screens of a small free-play town (Build tabs, cards, storage, goods)
## at 540x960. Not a gate suite. Run like the other audit probes (needs xvfb); --tag=NAME prefixes the shots.
var tag := "ux"
## --only=storage skips the sheets and cards (half a minute less).
var only := ""

func _town() -> void:
	var s = world.sim.settlement
	world.sim.inventory.storage_capacity = 400
	s.owned[Vector2i(2, 1)] = true
	for good in ["wood", "scrap", "food", "planks", "wood"]:
		world.sim.inventory.receive_worker(good, 60)
	for want in [["sawmill", Vector2i(9, 9)], ["well", Vector2i(13, 9)], ["shelter", Vector2i(8, 13)], ["depot", Vector2i(14, 13)], ["warehouse", Vector2i(20, 10)], ["drop_point", Vector2i(10, 12)]]:
		var spot: Dictionary = {}
		for y in range(want[1].y if want[1].x > 15 else 8, 16):
			for x in range(16 if want[1].x > 15 else 8, 24):
				if spot.is_empty() and s.preview(want[0], Vector2i(x, y), false)["ok"]:
					spot = {"a": Vector2i(x, y)}
		if not spot.is_empty():
			s.place(want[0], spot["a"], false)
	world.sim.sync_stations()
	for i in range(600):
		world.sim.step()
	world._rebuild_buildings()
	world._apply_sim_events()

## The hero at a Drop point with a full bag, then the cart on its way and at the Warehouse.
func _storage_shots() -> void:
	var sim = world.sim
	var drop := ""
	for id in sim.inventory.holder_ids():
		if str(id).begins_with("drop_point"):
			drop = id
	if drop == "":
		return
	var at: Vector3 = sim.inventory.holder_position(drop)
	sim.inventory.accept_cargo({"wood": sim.inventory.cargo_capacity - sim.inventory.cargo_total()})
	world.place_hero(at + Vector3(4, 0, 3))
	await frames(12)
	await shot(tag + "-bag-full")
	world.place_hero(at)
	await frames(6)
	world.deposit()
	for i in range(70):
		sim.step()
	await frames(20)
	await shot(tag + "-cart")
	for id in sim.carts.ids():
		var goal := str(sim.carts.destination(id)["target"])
		world.place_hero(sim.inventory.holder_position(goal) + Vector3(0, 0, 2))
	await frames(12)
	await shot(tag + "-warehouse")

func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tag="):
			tag = a.substr(6)
		if a.begins_with("--only="):
			only = a.substr(7)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://screenshots/play"))
	Save.clear(PATH)
	world = MAIN.instantiate()
	world.save_path = PATH
	root.size = Vector2i(540, 960)
	root.add_child(world)
	world.autosave_enabled = false
	world.close_guide()
	await frames(20)
	await shot(tag + "-start")
	_town()
	await frames(20)
	await shot(tag + "-town")
	if only == "storage":
		await _storage_shots()
		quit(0)
		return
	world.set_management(true, "build")
	world._update_hud()
	for v in ["homes", "gather", "make", "store", "trade"]:
		world.strategy_panel._show_view(v)
		await frames(12)
		await shot(tag + "-build-" + v)
	for tab in ["faction", "facts", "needs"]:
		if tab == "needs":
			world.hud.needs_requested.emit()
		else:
			world.set_management(true, tab)
		await frames(12)
		await shot(tag + "-" + tab)
	world.set_management(false)
	world.hud.good_requested.emit("planks")
	await frames(8)
	await shot(tag + "-good")
	world.hud.good_popup.hide()
	world.begin_build_mode("sawmill")
	await frames(20)
	await shot(tag + "-place")
	world.cancel_build_mode()
	world.set_management(false)
	for i in range(world.settlement.buildings.size()):
		var b: Dictionary = world.settlement.buildings[i]
		world.selection = world.select_at_point(Vector3(b["rect"].get_center().x, 0, b["rect"].get_center().y))
		world._refresh_selection()
		await frames(12)
		await shot(tag + "-card-" + str(b["kind"]))
	world.selection = {}
	world._refresh_selection()
	await _storage_shots()
	world.display_profile.text_scale = 130
	world.apply_text_size()
	world.set_management(true, "build")
	for v in ["make", "store"]:
		world.strategy_panel._show_view(v)
		await frames(12)
		await shot(tag + "-big-" + v)
	quit(0)
