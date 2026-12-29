extends SceneTree
## Owner, 2026-12-25: "I need to be able to take out what I want. Sometimes I would need like fuel or something and I
## would press take, but it would give me something else that I don't need."
## With a display and `-- --shot=file.png` it also keeps a picture of the card.
const MAIN = preload("res://scenes/main.tscn")
const HeroWork = preload("res://scripts/sim/sim_hero_work.gd")
const AskCard = preload("res://scripts/ui/ask_card.gd")
var n := 0
var fail := 0
var world

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, caption: String) -> void:
	n += 1
	if ok:
		print("PASS: ", caption)
	else:
		fail += 1
		printerr("FAIL: ", caption)

func bag(good: String) -> int:
	return int(world.sim.inventory.cargo_snapshot().get(good, 0))

func take(good: String, amount: int) -> Dictionary:
	return world.sim.apply({"cmd": "hero", "action": "take", "good": good, "amount": amount})

func empty_bag() -> void:
	for good in world.sim.inventory.cargo_snapshot():
		world.sim.inventory.remove_cargo(good, bag(good))
	world.sim.hero_fetch = {}
	world.sim.hero_picked = {}

func _run() -> void:
	root.size = Vector2i(540, 960)
	world = MAIN.instantiate()
	world.autosave_enabled = false
	world.save_path = "user://take-test.dat"
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	for i in 3:
		await process_frame
	world.close_guide()
	world.set_free_play(true)
	var sim = world.sim
	var ledger = sim.inventory
	for w in sim.workers: # nobody else moves goods
		w.casualty("injured")
	ledger.set_holder_capacity("hq", 400)
	for good in ["fuel", "planks", "wood", "food"]:
		ledger.receive_worker(good, 40, "hq")
	world.place_hero(Vector3(0, 0.8, 4))
	empty_bag()
	_rules(sim, ledger)
	_site(sim, ledger)
	await _card(sim, ledger)
	world.queue_free()
	await process_frame
	print("Take: %d/%d" % [n - fail, n])
	quit(0 if fail == 0 else 1)

func _rules(sim, ledger) -> void:
	var stored: int = ledger.stock_of("fuel")
	var delivered: Dictionary = ledger.deposited_snapshot()
	var done := take("fuel", 5)
	check(done["ok"] and bag("fuel") == 5 and ledger.cargo_total() == 5 and ledger.stock_of("fuel") == stored - 5, "asked for 5 fuel he gets 5 fuel and nothing else (%s)" % done["reason"])
	check(HeroWork.free_cargo(sim, "fuel") == 5, "he may use it for anything: homes, machines, sites")
	done = take("fuel", 1000)
	check(done["ok"] and ledger.cargo_total() == ledger.cargo_capacity, "Max fills the bag and no more")
	check(not take("planks", 1)["ok"] and bag("planks") == 0, "a full bag takes nothing")
	sim.step()
	check(HeroWork.deposit(sim)["ok"] and ledger.stock_of("fuel") == stored and bag("fuel") == 0, "Store puts it back")
	check(ledger.deposited_snapshot() == delivered, "and that is no new delivery")
	take("fuel", 5)
	ledger.remove_cargo("fuel", 5) # used
	sim.step()
	ledger.accept_cargo({"fuel": 5}) # and found anew
	HeroWork.deposit(sim)
	check(int(ledger.deposited_snapshot()["fuel"]) == int(delivered["fuel"]) + 5, "what he brings later counts as always")
	ledger.reserves["fuel"] = ledger.stock_of("fuel") - 3
	done = take("fuel", 1000)
	check(done["amount"] == 3, "the protected reserve stays (%d taken)" % done["amount"])
	check(not take("fuel", 1)["ok"] and HeroWork.takeable(sim, "hq")["fuel"] == 0, "and is shown as kept")
	ledger.reserves["fuel"] = 0
	empty_bag()
	check(not take("gold", 5)["ok"] and not take("wood", 0)["ok"] and not take("wood", -4)["ok"], "nonsense is refused")
	world.place_hero(Vector3(40, 0.8, 40))
	check(not take("wood", 5)["ok"], "far from a store there is nothing to take")
	world.place_hero(Vector3(0, 0.8, 4))

## Goods that all belong to a site can still be taken: for that site.
func _site(sim, ledger) -> void:
	var town = sim.settlement
	var cell: Vector2i = town.nearest_valid_cell("shelter", Vector3(6, 0, 10), sim.actor_points()) # nobody stands there
	var placed: Dictionary = sim.apply({"cmd": "strategy", "action": "place", "id": "shelter", "cell": cell, "rotated": false})
	if sim.site_ids().is_empty():
		check(false, "fixture: a site (%s)" % placed["reason"])
		return
	var id: String = sim.site_ids()[0]
	var kept: int = int(ledger.site_reservation(id).get("wood", 0))
	ledger.reserves["wood"] = ledger.available("wood") + int(ledger.reserves.get("wood", 0)) # nothing is free
	var done := take("wood", 2)
	check(kept > 2 and done["ok"] and bag("wood") == 2 and int(sim.hero_site[id]["wood"]) == 2 and int(ledger.site_reservation(id)["wood"]) == kept - 2, "wood kept for a site goes with him for that site (%s)" % done["reason"])
	ledger.reserves["wood"] = 0
	HeroWork.return_supplies(sim)
	empty_bag()

func _card(sim, ledger) -> void:
	world._update_hud()
	await process_frame
	check(world.mobile.fetch_button.is_visible_in_tree(), "Take shows at a store that holds something")
	world.mobile.fetch_button.pressed.emit()
	await process_frame
	var page = world.world_take
	check(page.card != null and AskCard.front(self) == page.card and world.paused_game, "it opens a card and the game waits")
	check(bag("fuel") == 0 and ledger.cargo_total() == 0, "opening it takes nothing")
	check(["fuel", "planks", "wood", "food"].all(func(good): return page.tiles.has(good)) and not page.tiles.has("steel"), "every good that lies here is there, no other")
	for i in 20:
		await process_frame
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			await create_timer(0.4).timeout
			root.get_texture().get_image().save_png(arg.trim_prefix("--shot="))
	page._steps[1].pressed.emit()
	page.tiles["fuel"].pressed.emit()
	page.tiles["planks"].pressed.emit()
	check(bag("fuel") == 5 and bag("planks") == 5 and ledger.cargo_total() == 10 and page.card != null, "two taps take two goods and the card stays")
	page.card.back()
	await process_frame
	check(page.card == null and not world.paused_game and world.hud.visible and AskCard.front(self) == null, "back closes it and the game goes on")
	page.open()
	page.card.canceled.emit()
	page.open()
	var need: Dictionary = HeroWork.fetchable_goods(sim, "hq")
	if page.card.yes.visible:
		page.card.confirmed.emit()
		check(not need.is_empty() and need.keys().all(func(good): return bag(good) >= int(need[good])) and page.card == null, "Take needed is the old quick way (%s)" % str(need))
	else:
		check(false, "fixture: the site needs something")
		page.close()
	sim.raids.enabled = true # a fight: no card
	sim.raids.raid = {"points": 1, "time": 0.0, "lost": 0, "scale": 1.0}
	sim.raids._enter("walker")
	sim.raids.units[0].position = sim.hero.position + Vector3(2, 0, 0)
	for i in 3:
		sim.step()
	page.open()
	check(sim.combat_active and page.card == null and not take("fuel", 1)["ok"], "in a fight it does not open")
