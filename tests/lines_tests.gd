extends "res://tests/polish_fight_tests.gd"
## Product lines (owner, 2026-12-23: "actually make the machine as if it has an extended product line ... it can
## produce both planks and furniture"): every line runs at once, a level or a skill opens the next one. Also: people
## gather slower than the hero, what each land gives, guards that split. Desktop / headless.
const VALLEY := preload("res://scripts/core/valley.gd")
const OLD := "res://tests/fixtures/lines_before.save"

func _run() -> void:
	_open()
	_side_by_side()
	_off_and_on()
	_all_of_a_kind()
	_limits()
	_crew()
	_lands()
	_guards_split()
	_bag()
	await _old_save()
	await _scene()
	print("Product lines: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

func town_with(kind: String, level: int) -> Array:
	var sim := quiet()
	sim.settlement.grant_blueprint(kind)
	var b := built(sim, kind, Vector3(8, 0, 12))
	b["level"] = level
	sim.sync_stations()
	return [sim, sim.station_id(kind, b["anchor"]), b]

func _open() -> void:
	var t := town_with("sawmill", 2)
	var sim = t[0]
	check(sim.lines(t[1]).size() == 1, "a level 2 Sawmill has one line")
	t[2]["level"] = 3
	sim.sync_stations()
	check(sim.lines(t[1]).map(func(l): return l.recipe_out.keys()[0]) == ["planks", "furniture"], "level 3 adds furniture, planks go on")
	check(sim.machine_ids() == [t[1]] and sim.station_ids().size() == 2, "one machine, two lines")
	t = town_with("sawmill", 1)
	t[0].skills.perks["m_early"] = 3
	t[0].skills._apply()
	t[0].sync_lines()
	check(t[0].lines(t[1]).size() == 2, "the skill opens it on a small one")
	for row in [["kiln", "bricks"], ["smelter", "steel"], ["loom", "clothes"], ["electronics_lab", "components"]]:
		var s := town_with(row[0], 3)
		check(s[0].lines(s[1]).size() == 2 and s[0].lines(s[1])[1].recipe_out.has(row[1]), "%s: %s" % row)

func _side_by_side() -> void:
	var t := town_with("sawmill", 3)
	var sim = t[0]
	for line in sim.lines(t[1]):
		for good in line.recipe_in:
			line.accept_input(good, int(line.recipe_in[good]) * 2)
	for i in 400:
		sim.tick_stations(0.1)
	var made: Array = sim.lines(t[1]).map(func(l): return int(l.cycles))
	check(made[0] >= 2 and made[1] >= 1, "both lines made something at the same time, by themselves: %s" % str(made))
	# Planks of the first line go straight into the second when it has none.
	t = town_with("sawmill", 3)
	sim = t[0]
	var second = sim.lines(t[1])[1]
	sim.lines(t[1])[0].accept_input("wood", 8)
	for i in 400:
		sim.tick_stations(0.1)
	check(int(second.input["planks"]) > 0 or second.cycles > 0 or second.progress > 0.0, "the next line takes planks straight from the first")

func _off_and_on() -> void:
	var t := town_with("sawmill", 3)
	var sim = t[0]
	var second = sim.lines(t[1])[1]
	second.accept_input("planks", 1)
	var before: int = sim.inventory.stock_of("planks")
	check(sim.apply({"cmd": "jobs", "action": "line", "station": second.id, "off": true})["ok"] and second.paused, "a line can be switched off")
	check(sim.inventory.stock_of("planks") == before + 1 and second.input_total() == 0, "what lay in it is back in store")
	check(sim.job_board.limit_reached(second), "nobody brings it goods or works for it")
	check(sim.lines(t[1])[0].can_work() == sim.lines(t[1])[0].has_inputs(), "the other line goes on")
	check(sim.apply({"cmd": "jobs", "action": "line", "station": second.id, "off": false})["ok"] and not second.paused, "and on again")

## Owner, 2026-12-25: "if I stop the metal production ... it stops across all of the same machine type".
func _all_of_a_kind() -> void:
	var t := town_with("smelter", 3)
	var sim = t[0]
	var spots := [t[2]]
	for at in [Vector3(-10, 0, 14), Vector3(-10, 0, -14)]:
		var b := built(sim, "smelter", at)
		b["level"] = 3
		spots.append(b)
	built(sim, "sawmill", Vector3(12, 0, -12))["level"] = 3
	sim.sync_stations()
	var ids: Array = spots.map(func(b): return sim.station_id("smelter", b["anchor"]))
	var others: Array = sim.stations.values().filter(func(st): return st.kind != "smelter")
	var firsts: Array = ids.map(func(id): return sim.stations[id])
	var seconds: Array = ids.map(func(id): return sim.lines(id)[1])
	firsts[0].accept_input("scrap", 2)
	firsts[1].accept_input("scrap", 3)
	var before: int = sim.inventory.stock_of("scrap")
	var off: Dictionary = sim.apply({"cmd": "jobs", "action": "line", "station": ids[1], "off": true})
	check(off["ok"] and firsts.size() == 3 and firsts.all(func(l): return l.paused), "metal off at one Smelter is off at all three")
	check(str(off["reason"]).contains("×3") and str(off["reason"]).ends_with("off"), "and it says so (%s)" % off["reason"])
	check(sim.inventory.stock_of("scrap") == before + 5 and firsts.all(func(l): return l.input_total() == 0), "what lay in all of them is back in store")
	check(seconds.all(func(l): return not l.paused) and not others.is_empty() and others.all(func(l): return not l.paused), "steel and other machines go on")
	var fourth := built(sim, "smelter", Vector3(14, 0, 2))
	fourth["level"] = 3
	sim.sync_stations()
	var newest: Array = sim.lines(sim.station_id("smelter", fourth["anchor"]))
	check(newest.size() == 2 and newest[0].paused and not newest[1].paused, "a new Smelter starts like the others")
	firsts[0].paused = false # an older save: some on, some off
	check(sim.apply({"cmd": "jobs", "action": "line", "station": ids[0], "off": true})["ok"] and firsts.all(func(l): return l.paused), "a mixed town becomes one again")
	check(sim.apply({"cmd": "jobs", "action": "line", "station": ids[2], "off": false})["ok"] and firsts.all(func(l): return not l.paused) and not newest[0].paused, "and one tap turns all on")
	# No room for what lies in all of them: nothing changes anywhere.
	firsts[0].accept_input("scrap", 2)
	firsts[1].accept_input("scrap", 2)
	for id in sim.inventory.holder_ids():
		sim.inventory.set_holder_capacity(id, sim.inventory.holder_total(id))
	var full: Dictionary = sim.apply({"cmd": "jobs", "action": "line", "station": ids[0], "off": true})
	check(not full["ok"] and firsts.all(func(l): return not l.paused) and int(firsts[0].input["scrap"]) == 2, "with a full store none of them changes (%s)" % full["reason"])

func _limits() -> void:
	var t := town_with("sawmill", 3)
	var sim = t[0]
	var second = sim.lines(t[1])[1]
	var have: int = sim.inventory.available("planks")
	sim.inventory.transact({"planks": have - 6}, {})
	check(sim.job_board.saved_draw(second, "planks", {}) == 0, "the last planks are for building, not for furniture")

func _crew() -> void:
	var t := town_with("sawmill", 3)
	var sim = t[0]
	var first = sim.stations[t[1]]
	var second = sim.lines(t[1])[1]
	first.accept_input("wood", 4)
	check(sim.job_board.workable(second) and not second.can_work(), "a machine is worth working at while one of its lines can run")
	check(sim.job_capacity()["maker"]["stations"] == int(first.spots), "the places at a machine count once, not for every line")
	sim.hero.teleport(first.point)
	check(sim.hero_work.nearby_station(sim) == first, "the hero works the machine, not one line of it")

func _lands() -> void:
	var sim := make(5)
	var land = sim.settlement.land
	land.make(5)
	var owned := {}
	var last := 1.0
	for s in VALLEY.all_sections():
		if s != land.HQ and land.type_of(s) == "forest":
			owned[s] = true
			var now: float = land.gather_bonus("wood", owned)
			# Lands that touch help each other on top of it (2026-12-28).
			var touching: float = minf(0.75, 0.05 * land.pairs_of(["forest"], owned))
			check(is_equal_approx(now - touching, minf(2.5, last + 0.15)), "wood land %d: %.2f times as fast" % [owned.size(), now])
			last = now - touching
			if owned.size() == 5:
				break
	var all: Array = VALLEY.all_sections().filter(func(s): return s != land.HQ and s != land.pass_at()) # the pass only says that it is the way out
	check(all.all(func(s): return not land.trait_of(s).is_empty() and land.info(s)[1] == land.trait_of(s)["text"]), "every land has one thing of its own")
	for row in [["wide", func(): return land.building_share(), 0.95], ["ridge", func(): return land.reach_factor(), 1.05]]:
		var some = all.filter(func(s): return land.region(s).get("trait") == row[0] and land.place_at(s).is_empty())
		land.owned = {}
		for s in some.slice(0, 2):
			land.owned[s] = true
		if some.size() >= 2:
			check(is_equal_approx(row[1].call(), 1.0 + (row[2] - 1.0) * 2.0), "%s: two such lands count twice, for the whole town" % row[0])
	var old = all.filter(func(s): return land.region(s).get("trait") == "old_trees")
	for number in range(1, 30): # not every run has some
		if old.is_empty():
			land.make(number)
			old = all.filter(func(s): return land.region(s).get("trait") == "old_trees")
	land.owned = {}
	check(not old.is_empty() and land.units_factor(old[0], "wood") == land.rich(old[0]), "old trees hold what others hold while the land is nobody's")
	land.owned = {old[0]: true}
	check(land.units_factor(old[0], "wood") == 2 * land.rich(old[0]), "and twice the wood once it is yours")
	land.make(5)
	check(float(sim.config["workers"]["work_seconds"]) >= 6.0 * 0.65 * 2.0, "people take at least six times as long as the hero")

func _guards_split() -> void:
	var sim := quiet()
	sim.guards.units.clear()
	for i in 2:
		sim.guards.add("shooter").position = Vector3(0, 0, 1.0 + i)
	check(sim.guards.units.size() == 2, "two guards")
	var north = foe(sim, Vector3(0, 0, -16))
	var south = foe(sim, Vector3(0, 0, 20))
	for u in [north, south]:
		u.max_hp = 9999
		u.hp = 9999
	sim.combat._collect()
	var goes: Array = sim.guards.units.map(func(g): return sim.combat._danger(g))
	check(goes.has(north) and goes.has(south), "attacked from two sides, two guards go for one each")

func _bag() -> void:
	var t := town_with("workshop", 1)
	var sim = t[0]
	var room: int = sim.inventory.cargo_capacity
	var ask := {"cmd": "strategy", "action": "sew_bag", "id": "", "cell": t[2]["anchor"]}
	check(sim.apply(ask)["ok"] and sim.inventory.cargo_capacity == room + 8, "a Workshop sews a bigger bag")
	check(not sim.apply(ask)["ok"] and sim.inventory.cargo_capacity == room + 8, "the next one needs a bigger Workshop")

func scene_world():
	var w = MAIN.instantiate()
	w.save_path = "user://lines_test.save"
	w.autosave_enabled = false
	Save.clear(w.save_path)
	root.add_child(w)
	for i in 5:
		await process_frame
	w.close_guide()
	w.set_process(false)
	w.set_physics_process(false)
	return w

func _old_save() -> void:
	var w = await scene_world()
	DirAccess.copy_absolute(ProjectSettings.globalize_path(OLD), ProjectSettings.globalize_path(w.save_path))
	var staged: Dictionary = Save.read_best(w.save_path, w.config)
	check(not staged.is_empty(), "a save from before the lines opens")
	if not staged.is_empty():
		w._restore_session(staged)
		var sim = w.sim
		check(not sim.settlement.buildings.any(func(b): return b["kind"] in ["tailor", "bakery", "brickworks"]), "the Tailor and the like are gone")
		check(sim.station_ids().all(func(id): return sim.stations[id].line_of != "" or sim.stations[id].kind not in ["workshop", "smelter"] or sim.stations[id].recipe_id in ["tools", "metal", "metal_scrap"]), "switched machines make their first good again")
		check(sim.lines(sim.machine_ids().filter(func(id): return id.begins_with("sawmill"))[0]).size() == 2, "and the skill gives every Sawmill its second line")
		var whole := true
		# In store then, what lay in the machines that changed, and what the three buildings had cost.
		var owed := {"planks": 5 + 2 + 24, "cloth": 5 + 2 + 2 + 4, "stone": 5 + 2 + 6 + 10, "metal": 5 + 2, "fuel": 5 + 2 + 2 + 2, "food": 9 + 2, "bricks": 5}
		for good in owed:
			var now: int = sim.inventory.stock_of(good) + int(sim.inventory.cache_snapshot().get(good, 0))
			whole = whole and now == owed[good]
			if now != owed[good]:
				print("  ", good, " ", now, " not ", owed[good])
		check(whole, "nothing was lost: every good is in store or in the cache")
		check(w.save_checkpoint(w.save_path) and not Save.read_best(w.save_path, w.config).is_empty(), "it saves and opens again with its lines")
	w.queue_free()
	await process_frame

func _scene() -> void:
	var w = await scene_world()
	var sim = w.sim
	rich(sim, 200)
	sim.settlement.blueprints["sawmill"] = true
	var b := built(sim, "sawmill", Vector3(8, 0, 12))
	b["level"] = 3
	sim.sync_stations()
	w._sync_buildings()
	w.selection = {"type": "building", "id": sim.settlement.buildings.find(b)}
	w._refresh_selection()
	var model: Dictionary = load("res://scripts/ui/card_data.gd").building(w, w.selection["id"], false)
	check(model["products"].size() == 2, "the card shows both lines")
	w._card_action(str(model["products"][1]["id"]))
	check(sim.lines(sim.station_id("sawmill", b["anchor"]))[1].paused, "a tap switches one off")
	w.queue_free()
	await process_frame
