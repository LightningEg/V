extends SceneTree
## From the owner's phone, day 3 (2026-12-27): "Save failed" after land was claimed, job tiles that did nothing when
## tapped, bonuses nobody could tell apart, and a switch for what the hero gathers.
const MAIN = preload("res://scenes/main.tscn")
const Save = preload("res://scripts/core/session_save.gd")
const Card = preload("res://scripts/ui/components/card.gd")
const SectionCard = preload("res://scripts/ui/section_card.gd")
const Valley = preload("res://scripts/core/valley.gd")
const PATH := "user://owner-day3.save"
var n := 0
var fail := 0
var world

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, what: String) -> void:
	n += 1
	fail += 0 if ok else 1
	print(("PASS: " if ok else "FAIL: ") + what)

func fill(many: int) -> void:
	for good in ["wood", "scrap", "food", "planks", "bricks", "tools", "metal"]:
		world.inventory.receive_worker(good, clampi(many - world.inventory.available(good), 0, world.inventory.free_storage()), "hq")

func _run() -> void:
	Save.clear(PATH)
	world = MAIN.instantiate()
	world.save_path = PATH
	world.autosave_enabled = false
	world.start_land = 7
	root.add_child(world)
	await process_frame
	world.set_free_play(true)
	world.close_guide()
	_claims()
	_shut_in()
	_steps()
	_tiles()
	_gives()
	await _gather()
	Save.clear(PATH)
	world.queue_free()
	await process_frame
	print("The owner's third day: %d/%d" % [n - fail, n])
	quit(1 if fail > 0 else 0)

## Every job brings a building; it has to work at once, and the game has to be saved right after.
func _claims() -> void:
	var sim = world.sim
	var town = world.settlement
	for s in Valley.all_sections():
		if not Valley.is_home(s):
			town.revealed[s] = true
	sim.inventory.set_holder_capacity("hq", 4000)
	var saves: Array = []
	var asleep: Array = []
	for job in ["work", "homes", "stores", "guard", "work", "work"]:
		fill(300)
		sim.neighbors.coins = 500
		var open: Array = Valley.all_sections().filter(func(s): return town.adjacent(s) and town.claim_gates_clear(s, true))
		var done: Dictionary = sim.apply({"cmd": "strategy", "action": "claim", "id": job, "cell": open[0]})
		if not done["ok"]:
			asleep.append(done["reason"])
			continue
		for b in town.buildings:
			if town.spec(b["kind"]).has("station") and not sim.stations.has("%s_%d_%d" % [b["kind"], b["anchor"].x, b["anchor"].y]):
				asleep.append(b["kind"])
		saves.append(true)
	check(asleep.is_empty() and saves.size() == 6, "what comes with claimed land works at once (%s)" % str(asleep))

func _shut_in() -> void:
	# A fresh game, because the big HQ store above is none a save may have.
	Save.clear(PATH)
	world.queue_free()
	world = MAIN.instantiate()
	world.save_path = PATH
	world.autosave_enabled = false
	world.start_land = 7
	root.add_child(world)
	world.set_free_play(true)
	world.close_guide()
	var town = world.settlement
	check(world.save_checkpoint(PATH), "a new game is saved")
	town.give_building("warehouse", town.nearest_valid_cell("warehouse", Vector3(0, 0, -6), world.sim.actor_points()), world.sim.actor_points())
	fill(40)
	var open: Array = Valley.all_sections().filter(func(s): return town.adjacent(s) and town.claim_gates_clear(s, true) and town.land.type_of(s) != "open")
	var done: Dictionary = world._run_command({"cmd": "strategy", "action": "claim", "id": "work", "cell": open[0]})
	check(done["ok"] and world.save_checkpoint(PATH), "right after a claim the game is saved (%s, %s)" % [done["reason"], world.save_status])
	var w = world.sim.workers[0]
	var there: Vector3 = w.position
	w.position = Vector3(town.buildings[0]["rect"].get_center().x, 0, town.buildings[0]["rect"].get_center().y)
	check(not town.gets_home(w.position), "somebody stands where there is no way home")
	check(world.save_checkpoint(PATH), "that does not stop the game from being saved (%s)" % world.save_status)
	var back: Dictionary = Save.read_best(PATH, world.config)
	check(not back.is_empty() and back["settlement"].gets_home(back["data"]["workers"][0]["position"]), "and in the save they stand where they can walk home")
	w.position = there
	var copy: Dictionary = Save.capture(world).duplicate(true)
	copy["stations"].erase(copy["stations"].keys()[0])
	check(Save.check(copy, world.config), "a machine without a record begins afresh")
	copy = Save.capture(world).duplicate(true)
	copy["fields"] = 5
	check(not Save.check(copy, world.config) and Save.refused == "trees", "what is really broken is refused, and it says what (%s)" % Save.refused)

func _steps() -> void:
	var sim = world.sim
	var rule: Dictionary = sim.steps.cfg["steps"].filter(func(r): return r["id"] == "big")[0]
	check(sim.stations.size() > 0 and not sim.steps._done(rule), "no big step yet")
	sim.stations.values()[0].level_now = int(rule["machine"])
	check(sim.steps._done(rule) == true, "a machine of that level is a big step")
	sim.stations.values()[0].level_now = 1

func _tiles() -> void:
	var card := Card.new()
	root.add_child(card)
	var got: Array = []
	card.action.connect(func(id): got.append(id))
	card._tiles([{"id": "job:a", "icon": "cog", "title": "A", "text": "x", "picked": true}, {"id": "job:b", "icon": "cog", "title": "B", "text": "x", "picked": false}])
	var b: Button = card.find_children("*", "Button", true, false)[1]
	b.button_pressed = true
	b.pressed.emit()
	check(got == ["job:b"] and not b.button_pressed, "a tap on a tile arrives, and it is lit only once the game says so (%s)" % str(got))
	card.queue_free()

func _gives() -> void:
	var town = world.settlement
	var s: Vector2i = town.owned.keys().filter(func(x): return x != town.land.HQ and town.land.type_of(x) in ["forest", "scrap"] and town.land.job_of(x) == "work")[0]
	var rows: Array = SectionCard.gives(world.sim, s, "work")
	var who := rows.map(func(r): return r["who"])
	check(who.has("Whole town") and who.has("Built here") and who.has("Job: Work"), "each bonus says what it counts for (%s)" % str(rows.map(func(r): return "%s: %s" % [r["who"], r["text"]])))
	var yard := "lumber_yard" if town.land.type_of(s) == "forest" else "scrap_yard"
	var real := roundi((town.land.work_factor(yard, s * 8 + Vector2i(1, 1)) - 1.0) * 100.0)
	check(str(rows).contains("+%d%%" % real), "and the figure is what the machine really gets (+%d%%)" % real)
	var homes: Array = SectionCard.gives(world.sim, s, "homes")
	check(not str(homes).contains("all others") and str(homes).contains("Job: Homes"), "for another job it is worked out anew")
	var done: Dictionary = world.sim.apply({"cmd": "land_job", "cell": s, "job": "homes"})
	check(done["ok"] and SectionCard.job_tiles(town, s, town.land.job_of(s)).filter(func(t): return t["picked"]).map(func(t): return t["id"]) == ["job:homes"], "the job of an owned land can be changed, and one tile is lit")

func _gather() -> void:
	var sim = world.sim
	var node: String = sim.fields.order.filter(func(id): return sim.fields.nodes[id]["kind"] == "wood" and int(sim.fields.nodes[id]["units"]) > 0)[0]
	sim.hero.position = sim.fields.nodes[node]["point"] + Vector3(0.6, 0, 0)
	check(sim.hero_work.selected(sim).any(func(t): return t["kind"] == "wood"), "the hero stands at a tree")
	world._update_hud()
	check(world.hud.gather_bar.is_visible_in_tree() and world.hud.gather_bar.buttons.size() == 3, "wood, scrap and food have a button each, in sight without a tap")
	var b: Button = world.hud.gather_bar.buttons["wood"]
	b.button_pressed = false
	b.pressed.emit()
	check(sim.hero_work.leaves.has("wood") and not sim.hero_work.selected(sim).any(func(t): return t["kind"] == "wood"), "wood switched off: he walks past it")
	var had: int = sim.inventory.cargo_total()
	for i in 200:
		sim.hero_work.update_gather(sim, 0.05)
	check(int(sim.inventory.cargo_snapshot()["wood"]) == 0 and sim.inventory.cargo_total() >= had, "and picks none up")
	check(sim.workers.all(func(w): return w.health_status == "healthy") and sim.fields.nodes[node]["units"] > 0, "his people are not asked")
	check(world.save_checkpoint(PATH) and world.load_checkpoint(PATH) and world.sim.hero_work.leaves.keys() == ["wood"], "it is kept in the save (%s)" % world.save_status)
	world._run_command({"cmd": "hero", "action": "gather", "id": "wood", "on": true})
	check(world.sim.hero_work.leaves.is_empty() and not world.sim.apply({"cmd": "hero", "action": "gather", "id": "gold", "on": true})["ok"], "and can be switched on again")
	await process_frame
	world._update_hud()
	check(world.hud.gather_bar.buttons.values().all(func(one): return one.button_pressed and not one.get_meta("struck").visible), "and no button is struck through")
