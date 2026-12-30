extends SceneTree
## Audit probe: does a town hold an attack without its leader, by walls, towers and Guards at home? What the card of a
## trade road says (sim_home.gd) is held against it. A measurement, not a gate suite.
## godot --headless --path . --script res://tests/audit/home_probe.gd -- [--land=7] [--lands=4,9] [--minutes=20,45] [--walls=none,ring,towers,strong] [--guards=0,2,4,8] [--seeds=1] [--look=1]
const Config = preload("res://scripts/core/balance_config.gd")
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Valley = preload("res://scripts/core/valley.gd")
const Walls = preload("res://scripts/sim/sim_walls.gd")

func _arg(name: String, usual: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.get_slice("=", 1)
	return usual

func _init() -> void:
	for lands in _arg("lands", "4,9").split(","):
		for minutes in _arg("minutes", "20,45").split(","):
			for walls in _arg("walls", "none,ring,towers,strong").split(","):
				for guards in _arg("guards", "0,2,4,8").split(","):
					for n in int(_arg("seeds", "1")):
						_one(41 + n, int(lands), int(minutes), walls, int(guards))
	quit()

func _one(number: int, lands: int, minutes: int, walls: String, guards: int) -> void:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), number, int(_arg("land", "7")))
	sim.raids.enable()
	sim.gear.picking = false
	var town = sim.settlement
	sim.inventory.storage_capacity += 60000
	for good in ["wood", "scrap", "planks", "metal", "bricks", "tools", "steel", "stone", "components", "bread", "fuel", "powder"]:
		sim.inventory.receive_worker(good, 3000)
	while town.owned.size() < lands:
		var next: Array = Valley.all_sections().filter(func(s): return town.adjacent(s) and not town.nest_sections.has(s) and not town.village_sections.has(s))
		if next.is_empty():
			break
		next.sort_custom(func(a, b): return Valley.section_center(a).length() < Valley.section_center(b).length())
		town.owned[next[0]] = true
	town.revision += 1
	for kind in ["wall", "gate", "guard_tower", "house"]:
		town.grant_blueprint(kind)
	for i in lands * 2:
		var cell: Vector2i = town.nearest_valid_cell("house", Valley.section_center(town.owned.keys()[i % town.owned.size()]))
		if cell.x > -999:
			town.place("house", cell, false)
	if walls != "none":
		var known := Walls.book(town)
		var all := []
		for one in Walls.list(town):
			for m in Walls.view(sim, one["way"], one["section"], "" if walls == "ring" else "guard_tower", known)["missing"]:
				Walls._note(known, m)
				all.append(m)
		for m in all.filter(func(m): return not m["kind"] in town.ON_WALL) + all.filter(func(m): return m["kind"] in town.ON_WALL):
			town.place(m["kind"], m["anchor"], false)
		for b in town.buildings:
			if walls == "strong" and b["kind"] in ["wall", "gate", "guard_tower"]:
				b["level"] = mini(3, town.max_level(b["kind"]))
				b["base"] = 3
	town.revision += 1
	sim.sync_stations()
	for i in guards:
		sim.guards.add("tank" if i % 2 == 0 else "shooter")
	sim.strategy.ammo_locker = 900
	sim.raids.clock = minutes * 60.0
	sim.raids.danger = minutes * 60.0 / float(sim.raids.rules()["danger"]["every"])
	sim.raids.count = minutes / 13
	sim.raids.band_wait = 99999.0
	sim.raids.side = sim.raids._pick_side()
	sim.raids.wait = 1.0
	sim.hero.teleport(Vector3(0, 0.8, 5))
	var home = sim.home if "home" in sim else null
	var says: String = "%s left %.2f" % [str(home.needs()), float(home._look()["left"])] if home != null else "-"
	if _arg("look", "") != "": # only what it says
		print("LOOK lands %d min %d %s says %s points %d side %s" % [lands, minutes, walls, says, sim.raids.points_at(minutes * 60.0), sim.raids.side])
		return
	var houses: int = town.buildings.filter(func(b): return b["kind"] == "house").size()
	var over := {}
	var t := 0
	sim.drain_events()
	while t < 5000 and over.is_empty():
		sim.hero.hp = 0 # nobody helps
		sim.step()
		sim.strategy.ammo_locker = 900
		for e in sim.drain_events():
			if e["type"] == "raid_over":
				over = e
		t += 1
	print("HOME lands %d min %d %s guards %d says %s | %s lost %s, houses %d/%d, guards left %d, %d s, points %d side %s towers %d" % [lands, minutes, walls, guards, says, "won" if over.get("won", false) else "not won", str(over.get("lost", "?")), town.buildings.filter(func(b): return b["kind"] == "house").size(), houses, sim.guards.units.filter(func(g): return g.hp > 0).size(), t / 10, sim.raids.points_at(minutes * 60.0), sim.raids.side, town.buildings.filter(func(b): return b["kind"] == "guard_tower").size()])
