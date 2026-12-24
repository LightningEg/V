extends "res://tests/cities_tests.gd"
## Powder: grenades, the Mortar tower, burning ground, mines and the Powder skills (what the second city opens).
## Simulation only; desktop / headless. Written with the code; not run before the owner asks for the tests.

func _run() -> void:
	_grenades()
	_mortar()
	_card()
	_burning()
	_mines()
	_skills_of_powder()
	_where_things_stand()
	print("Powder: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

func with_powder(many: int) -> SimWorld:
	var sim := two_cities()
	sim.inventory.receive_worker("powder", many, "hq")
	sim.drain_events()
	return sim

func learn(sim, id: String, level: int) -> void:
	sim.skills.perks[id] = level
	sim.skills._apply()

func _grenades() -> void:
	var sim := with_powder(40)
	check(sim.gear.buy("launcher")["ok"], "grenades can be made")
	for id in sim.gear.items:
		if sim.gear.items[id]["kind"] == "launcher":
			sim.gear.worn["weapon"] = id
	var powder: int = sim.inventory.stock_of("powder")
	sim.hero.teleport(Vector3(14, 0.8, 14))
	var near = dummy(sim, Vector3(19, 0, 14))
	var beside = dummy(sim, Vector3(20, 0, 14.6))
	var far = dummy(sim, Vector3(27, 0, 14))
	for u in [near, beside, far]:
		u.speed = 0.0
	sim.combat._collect()
	sim.hero.face(Vector3(1, 0, 0))
	sim.combat._hero_target = near
	sim.combat._hero_strike()
	check(sim.inventory.stock_of("powder") == powder - 1, "one powder a throw")
	check(sim.blasts.shells.size() == 1 and near.hp == 9999, "it flies for a moment")
	for i in 12:
		sim.blasts.step(0.1)
	check(near.hp < 9999 and beside.hp < 9999 and far.hp == 9999, "and hits everybody where it comes down")

func _mortar() -> void:
	var sim := with_powder(200)
	sim.hero.teleport(Vector3(-20, 0.8, -20))
	var b := built(sim, "mortar_tower", Vector3(6, 0, 6))
	check(not b.is_empty(), "a Mortar tower stands")
	if b.is_empty():
		return
	var at := Vector3(b["rect"].get_center().x, 0, b["rect"].get_center().y)
	var level: Dictionary = sim.settlement.level_spec("mortar_tower", 1)
	var alone = dummy(sim, at + Vector3(8, 0, 0))
	var one = dummy(sim, at + Vector3(0, 0, 11))
	var two = dummy(sim, at + Vector3(1, 0, 11))
	var close = dummy(sim, at + Vector3(2, 0, 0))
	sim.combat._collect()
	check(sim.combat._thickest(at, float(level["near"]), float(level["range"]), float(level["splash"])) in [one, two], "it aims where most of them are")
	for u in [alone, one, two]:
		u.hp = 0
	sim.combat._collect()
	check(sim.combat._thickest(at, float(level["near"]), float(level["range"]), float(level["splash"])) == null and close.is_alive(), "but not right below itself")

## What the card of a building asks of the world.
class Desk:
	var sim
	var settlement
	var config

func _card() -> void:
	var sim := with_powder(200)
	var b := built(sim, "mortar_tower", Vector3(6, 0, 6))
	var desk := Desk.new()
	desk.sim = sim
	desk.settlement = sim.settlement
	desk.config = sim.config
	var model := {"bars": [], "facts": [], "lines": []}
	load("res://scripts/ui/card_data.gd")._defence(desk, model, b, 0)
	check(model["facts"][-1] == {"good": "powder", "text": str(sim.inventory.available("powder"))}, "its card counts the powder there is: %s" % [model["facts"]])
	model = {"bars": [], "facts": [], "lines": []}
	sim.inventory._take("powder", 9999)
	sim.combat.charge.clear()
	load("res://scripts/ui/card_data.gd")._defence(desk, model, b, 0)
	check("No powder to spare: it cannot shoot" in model["lines"], "and says when there is none")
	var section = load("res://scripts/ui/section_card.gd")
	var before := town_of([])
	check(Valley.all_sections().all(func(s): return not str(section.facts(before, s)).to_lower().contains("sulphur pit") and not str(section.facts(before, s)).contains("Powder mill")), "no land speaks of powder before the city")

func _burning() -> void:
	var sim := with_powder(20)
	learn(sim, "p_burn", 1)
	var u = dummy(sim, Vector3(20, 0, 14))
	u.speed = 0.0
	sim.combat._collect()
	sim.blasts._go_off(Vector3(20, 0, 14), 2.0, 10, 0.0, {}, Vector3(14, 0, 14), "grenade")
	var after: int = u.hp
	check(sim.blasts.fires.size() == 1, "the ground burns")
	for i in 10:
		sim.blasts.step(0.1)
	check(u.hp < after, "whoever stands in it goes on being hurt")
	for i in 40:
		sim.blasts.step(0.1)
	check(sim.blasts.fires.is_empty(), "until it goes out")

func _mines() -> void:
	var sim := with_powder(60)
	learn(sim, "p_mines", 1)
	check(sim.blasts.most_mines() == 4, "four mines at first")
	steps(sim, 40.0)
	check(sim.blasts.mines == 4 and sim.blasts.spots().size() == 4, "they are laid one after the other (%d)" % sim.blasts.mines)
	check(sim.blasts.spots().all(func(p): return not sim.combat.inside(p)), "before the land, not in it")
	var u = foe(sim, sim.blasts.spots()[0])
	u.max_hp = 9999
	u.hp = 9999
	sim.combat._collect()
	sim.blasts._look = 0.0
	sim.blasts.step(0.1)
	check(u.hp < 9999 and sim.blasts.mines == 3, "one goes off under whoever comes")
	var record: Dictionary = sim.combat.snapshot()
	check(record["mines"] == 3, "how many lie there is saved")

func _skills_of_powder() -> void:
	var sim := with_powder(300)
	check(sim.skills.learn("p_blast")["ok"] and sim.blasts.wide() > 1.0, "bigger blasts")
	check(sim.skills.learn("p_cart")["ok"] and sim.cities.load_most() > int(sim.cities.cfg["convoy"]["load"]), "a bigger wagon")
	learn(sim, "p_range", 1)
	learn(sim, "p_more", 1)
	check(sim.blasts.far() > 1.0 and sim.blasts.might() > 1.0, "further and harder")

func _where_things_stand() -> void:
	var gate = load("res://scripts/core/release_gate.gd")
	var before := town_of([])
	check(not gate.building_shown(before, "mortar_tower") and not gate.good_shown(before, "powder"), "nobody knows of powder before")
	var sim := with_powder(1)
	check(gate.building_shown(sim, "mortar_tower") and gate.building_shown(sim, "powder_mill") and not gate.building_shown(sim, "sulphur_pit"), "Mill and Mortar tower at home, the Sulphur pit only beyond the pass")
