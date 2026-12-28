extends SceneTree
## Phase B of the trading valley (owner approved 2026-12-08): three permanent neighbor
## settlements with traits, the valley coin (only earned by selling), trading by carrying goods
## to a settlement's post, prices that move with its stock, and blueprints bought with coins.
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Valley = preload("res://scripts/core/valley.gd")
const Neighbors = preload("res://scripts/sim/sim_neighbors.gd")
const Save = preload("res://scripts/core/session_save.gd")
const MAIN = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/bootstrap_world.gd")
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

func make(seed_value: int = 41) -> SimWorld:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), seed_value)
	sim.daynight.enabled = false
	return sim

## Stand at a settlement's post with its section explored.
func visit(sim: SimWorld, id: String) -> void:
	sim.settlement.revealed[sim.neighbors.places[id]["section"]] = true
	sim.hero.teleport(sim.neighbors.post(id) + Vector3(0, 0.8, 0))

func _run() -> void:
	_placement()
	_discovery()
	_trading()
	_market()
	_save()
	await _ui()
	print("Phase B: %d/%d checks passed" % [n - fail, n])
	quit(0 if fail == 0 else 1)

func _placement() -> void:
	var sim := make()
	var nb = sim.neighbors
	check(nb.order == ["timberhold", "ashforge", "greenrow"], "three settlements: Timberhold, Ashforge, Greenrow")
	var types_ok := true
	var apart := true
	for id in nb.order:
		var s: Vector2i = nb.places[id]["section"]
		if Valley.is_home(s) or str(Valley.OUTER[s][1]) != str(nb.def(id)["region"]):
			types_ok = false
		for other in nb.order:
			if other != id and Valley.section_center(s).distance_to(Valley.section_center(nb.places[other]["section"])) < 16.0:
				apart = false
	check(types_ok, "each stands in valley land of its kind (wood town in a forest, forge on scrap land, farmers on farmland)")
	check(apart, "they are spread out over the valley")
	var twin := make()
	check(Neighbors.sections_of(twin.neighbors.snapshot()) == Neighbors.sections_of(nb.snapshot()), "same seed, same places (permanent, from the seed)")
	var r: Rect2 = nb.footprint(nb.data, nb.places["ashforge"]["section"])
	var inside := 0
	for id in sim.fields.order:
		var p: Vector3 = sim.fields.nodes[id]["point"]
		if r.grow(0.5).has_point(Vector2(p.x, p.z)):
			inside += 1
	check(inside == 0, "no tree or scrap pile stands inside a settlement")
	check(sim.settlement.reserved.has(sim.settlement.cell_at(Vector3(r.get_center().x, 0, r.get_center().y))), "nothing can be built on a settlement's ground")
	var route: Array = sim.settlement.path(Vector3(0, 0, 8), nb.post("ashforge"))
	check(not route.is_empty(), "there is a walkable way from town to each trading post")

func _discovery() -> void:
	var sim := make()
	var nb = sim.neighbors
	check(not nb.found("greenrow"), "a settlement is unknown until you explore its land")
	var target: Vector3 = nb.post("greenrow")
	var found_event := false
	for i in range(1500):
		var d := Vector3(target.x - sim.hero.position.x, 0, target.z - sim.hero.position.z)
		if d.length() < 1.0:
			break
		sim.hero.direction = d.normalized()
		sim.step()
		for e in sim.drain_events():
			if e["type"] == "neighbor_found" and e["id"] == "greenrow":
				found_event = true
	check(nb.found("greenrow") and found_event, "walking there finds it (event neighbor_found)")

func _trading() -> void:
	var sim := make()
	var nb = sim.neighbors
	check(nb.coins == 0, "you start with no coins")
	sim.inventory.accept_cargo({"scrap": 10})
	check(nb.sell("timberhold", "scrap", 3)["reason"].contains("Walk"), "you must be at the post to trade")
	visit(sim, "timberhold")
	check(nb.at_post() == "timberhold", "standing at the stall counts as being at the post")
	var price_before: int = nb.sell_price("timberhold", "scrap")
	var expected: int = nb.sell_total("timberhold", "scrap", 6)
	var res: Dictionary = nb.sell("timberhold", "scrap", 6)
	check(res["ok"] and nb.coins == expected and int(sim.inventory.cargo_snapshot()["scrap"]) == 4, "selling carried scrap pays coins and empties the backpack (%d coins)" % nb.coins)
	check(nb.sell_price("timberhold", "scrap") <= price_before, "the more you sell, the less they pay")
	check(not nb.sell("timberhold", "wood", 1)["ok"], "they do not buy what they make")
	check(nb.sell("timberhold", "scrap", 9)["reason"].contains("backpack"), "you can only sell what you carry")
	var coins: int = nb.coins
	var stock_snapshot: Dictionary = sim.inventory.stock_snapshot()
	var cost: int = nb.buy_total("timberhold", "wood", 2)
	res = nb.buy("timberhold", "wood", 2)
	check(res["ok"] and nb.coins == coins - cost and int(sim.inventory.cargo_snapshot()["wood"]) == 2, "buying wood costs coins and puts it in the backpack")
	check(sim.inventory.stock_snapshot() == stock_snapshot, "buying never touches storage directly (you carry it home)")
	var broke_coins: int = nb.coins
	var before_cargo: Dictionary = sim.inventory.cargo_snapshot()
	var too_much: Dictionary = nb.buy("timberhold", "planks", 15)
	check(not too_much["ok"] and nb.coins == broke_coins and sim.inventory.cargo_snapshot() == before_cargo, "a trade you cannot afford changes nothing (%s)" % too_much["reason"])
	# No loop makes coins: at one place you cannot buy and sell the same good, and selling always
	# pays less than buying at the same stock.
	var loop := false
	for id in nb.order:
		var d: Dictionary = nb.def(id)
		for good in d["sells"]:
			if d["wants"].has(good):
				loop = true
		for good in (d["sells"] as Dictionary).keys() + (d["wants"] as Dictionary).keys():
			for stock in range(0, 2 * int((d["sells"].get(good, d["wants"].get(good, {})))["target"]) + 1):
				if nb.sell_price_at(id, good, stock) >= nb.buy_price_at(id, good, stock):
					loop = true
	check(not loop, "selling always pays less than buying: no coin loop at one settlement")
	# Blueprints.
	nb.coins = 200
	visit(sim, "ashforge")
	check(not sim.settlement.blueprints.has("smelter") and nb.buy_blueprint("ashforge", "smelter")["ok"] and sim.settlement.blueprints.has("smelter") and nb.coins == 140, "Ashforge sells the smelter blueprint for 60 coins")
	check(not nb.buy_blueprint("ashforge", "smelter")["ok"], "a blueprint is bought once")
	var cmd: Dictionary = sim.apply({"cmd": "neighbor", "action": "sell", "id": "ashforge", "good": "scrap", "qty": 2})
	check(cmd["ok"], "trades run through the sim command too (%s)" % cmd["reason"])

func _market() -> void:
	check(Neighbors.price_band(0.849) == "cheap", "a quote just below 85% of its base is cheap")
	check(Neighbors.price_band(0.85) == "fair" and Neighbors.price_band(1.15) == "fair", "85% and 115% are both fair")
	check(Neighbors.price_band(1.151) == "high", "a quote just above 115% of its base is high")
	var sim := make()
	var nb = sim.neighbors
	nb.places["timberhold"]["stock"]["wood"] = 0
	nb.places["timberhold"]["stock"]["scrap"] = 60
	var dear: int = nb.buy_price("timberhold", "wood")
	nb.on_day()
	check(int(nb.places["timberhold"]["stock"]["wood"]) == 12 and int(nb.places["timberhold"]["stock"]["scrap"]) == 52, "each day they make their specialty and use what they want")
	check(nb.buy_price("timberhold", "wood") <= dear, "prices fall as their stock grows back")
	for i in range(20):
		nb.on_day()
	check(int(nb.places["timberhold"]["stock"]["wood"]) == Neighbors.rested(int(nb.def("timberhold")["sells"]["wood"]["target"])) and int(nb.places["timberhold"]["stock"]["scrap"]) == 0, "stocks stay within finite bounds")

func _save() -> void:
	var world := MAIN.instantiate() as World
	world.save_path = "user://phaseB-test.dat"
	Save.clear(world.save_path)
	root.add_child(world)
	world.autosave_enabled = false
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.sim.neighbors.coins = 37
	world.sim.neighbors.places["greenrow"]["stock"]["food"] = 11
	var snap: Dictionary = Save.capture(world)
	var staged: Dictionary = Save.decode(snap, world.config)
	check(not staged.is_empty() and staged["data"]["neighbors"]["coins"] == 37 and staged["data"]["neighbors"]["places"]["greenrow"]["stock"]["food"] == 11, "coins and settlement stocks are saved")
	var r: Rect2 = Neighbors.footprint(world.config["content"]["neighbors"], world.sim.neighbors.places["timberhold"]["section"])
	check(staged["settlement"].reserved.has(staged["settlement"].cell_at(Vector3(r.get_center().x, 0, r.get_center().y))), "a loaded game blocks the settlements' ground again")
	var bad := snap.duplicate(true)
	bad["neighbors"]["coins"] = -5
	check(Save.decode(bad, world.config).is_empty(), "negative coins are rejected")
	bad = snap.duplicate(true)
	bad["neighbors"]["places"]["ashforge"]["section"] = Vector2i(1, 1)
	check(Save.decode(bad, world.config).is_empty(), "a settlement in the town is rejected")
	var old := snap.duplicate(true)
	old.erase("neighbors")
	var staged_old: Dictionary = Save.decode(old, world.config)
	check(not staged_old.is_empty() and staged_old["data"]["neighbors"]["coins"] == 0, "an older save loads with the three settlements and no coins")
	Save.clear(world.save_path)
	world.queue_free()
	await process_frame

func _ui() -> void:
	var world := MAIN.instantiate() as World
	world.save_path = "user://phaseB-ui.dat"
	Save.clear(world.save_path)
	root.add_child(world)
	world.autosave_enabled = false
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	check(world.neighbor_root.get_child_count() == 3 and not world.neighbor_root.get_child(0).visible, "three villages, hidden until found")
	world._update_hud()
	check(not world.management_open and not world.routes_panel.stall_view.visible, "no trading sheet in town")
	var sim = world.sim
	visit(sim, "greenrow")
	world.player.position = sim.hero.position
	world._refresh_neighbor_views()
	sim.inventory.accept_cargo({"planks": 4})
	world._update_hud()
	check(not world.management_open and not world.routes_panel.stall_view.visible, "arriving at Greenrow offers Trade instead of opening the sheet")
	world._mobile_command("stall")
	check(world.management_open and world.hud.management_tab == "routes" and world.routes_panel.stall_view.visible and world.routes_panel.stall_view.title.text == "Greenrow", "Trade at Greenrow's post opens the Trade sheet with its stall section")
	check(world.neighbor_root.get_node("Village_greenrow").visible, "the found village is shown")
	var res: Dictionary = world.neighbor_trade("sell", "greenrow", "planks", 4)
	check(res["ok"] and sim.neighbors.coins > 0 and world.routes_panel.stall_view.message.text.begins_with("Sold"), "selling from the sheet pays coins (%s)" % res["reason"])
	world._update_hud()
	world._refresh_inventory()
	check(world.hud.inventory_coins.text == str(sim.neighbors.coins), "the HUD shows your coins")
	Save.clear(world.save_path)
	world.queue_free()
	await process_frame
