extends SceneTree
## Real attacks (owner, 2026-12-22): fighting in real time, items that wear, hired guards, walls, gates, towers,
## what falls and what heals, paid skills and saving. Simulation only; desktop / headless.
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Combat = preload("res://scripts/sim/sim_combat.gd")
const Raids = preload("res://scripts/sim/sim_raids.gd")
const Gear = preload("res://scripts/sim/sim_gear.gd")
const Guards = preload("res://scripts/sim/sim_guards.gd")
const HQ := Vector3(0, 0, 4)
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

func make(seed_value: int = 7) -> SimWorld:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), seed_value)
	return sim

func rich(sim, amount := 60) -> void:
	sim.inventory.set_holder_capacity("hq", 5000)
	for good in ["wood", "scrap", "food", "planks", "metal", "tools", "steel", "cloth", "clothes", "components", "medicine", "bricks", "fuel", "furniture"]:
		sim.inventory.receive_worker(good, maxi(0, amount - sim.inventory.stock_of(good)), "hq")

func events(sim, kind: String) -> Array:
	return sim.drain_events().filter(func(e): return e["type"] == kind)

func gap(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

## The next free cell for a building, near a point.
func built(sim, kind: String, near: Vector3) -> Dictionary:
	var cell: Vector2i = sim.settlement.nearest_valid_cell(kind, near)
	if not sim.settlement.place(kind, cell, false):
		return {}
	sim.sync_stations()
	return sim.settlement.buildings[-1]

func raid_now(sim, side: String) -> void:
	sim.raids.enable()
	sim.raids.side = side
	sim.raids.bring()

func until(sim, done: Callable, most := 6000) -> bool:
	for i in most:
		if done.call():
			return true
		sim.step()
	return false

func _run() -> void:
	_nest_fight()
	_step_back()
	_items()
	_guards()
	_calendar()
	_break_things()
	_walls()
	_towers()
	_people()
	_skills()
	_records()
	_wall_row()
	_even_gathering()
	_bare_field()
	_site_after_attack()
	_own_jobs()
	print("Attacks: %d/%d" % [n - fail, n])
	quit(0 if fail == 0 else 1)

func _nest_fight() -> void:
	var sim := make()
	var nest: Dictionary = sim.nests.nests[0]
	var pays: Dictionary = sim.nests.reward_of(nest)
	var had := {}
	for good in pays:
		had[good] = sim.inventory.stock_of(good)
	var e = nest["enemies"][0]
	sim.hero.max_hp = 100000 # it is about striking; six of them would knock him out in between
	sim.hero.hp = 100000
	sim.hero.position = e.position + Vector3(2.0, 0, 0)
	var swung := false
	var hit := false
	for i in 40:
		sim.step()
		for ev in sim.drain_events():
			swung = swung or ev["type"] == "hero_swing"
			hit = hit or ev["type"] == "infected_hit"
	check(swung and hit, "the hero strikes by itself when an infected is in reach")
	sim.inventory.set_holder_capacity("hq", 5000)
	check(until(sim, func():
		var near = sim.combat._nearest_enemy(sim.hero.position, 50.0)
		if near != null:
			sim.hero.position = near.position + Vector3(1.2, 0, 0)
		return nest["cleared"], 3000), "staying next to them clears the nest")
	check(not pays.is_empty() and pays.keys().all(func(good): return sim.inventory.stock_of(good) >= int(had[good]) + int(pays[good])), "a cleared nest pays its goods (%s)" % str(pays))

## Same enemy, same time: standing still gets hit, stepping back and forth does not.
func _step_back() -> void:
	var stood := _dance(false)
	var danced := _dance(true)
	check(stood > 0 and danced == 0, "standing still costs health (%d), stepping back in time costs none (%d)" % [stood, danced])

func _dance(moves: bool) -> int:
	var sim := make()
	sim.raids.enable()
	var c: Vector3 = sim.nests.nests[0]["center"]
	for e in sim.nests.nests[0]["enemies"]:
		if e != sim.nests.nests[0]["enemies"][0]:
			e.damage(1000)
	var u = sim.nests.nests[0]["enemies"][0]
	u.kind = "walker" # whoever lives there
	u.configure(u.id, sim.combat.cfg["enemies"]["walker"], c)
	u.max_hp = 4000
	u.hp = 4000
	u.position = c
	sim.gear.cfg = sim.gear.cfg.duplicate(true)
	sim.gear.cfg["weapons"]["machete"]["push"] = 0.0
	sim.combat.cfg = sim.combat.cfg.duplicate(true)
	sim.combat.cfg["hero"]["stagger"] = 0.0
	sim.hero.position = c + Vector3(1.0, 0, 0)
	var lost := 0
	for i in 200:
		var before: int = sim.hero.hp
		sim.step()
		lost += maxi(0, before - sim.hero.hp)
		sim.hero.hp = 100
		if moves:
			var want := 3.0 if u.state == "windup" else 1.2 # out of the reach of its lunge
			var away: Vector3 = sim.hero.position - u.position
			away = away.normalized() if away.length() > 0.01 else Vector3.RIGHT
			sim.hero.position = sim.hero.position.move_toward(u.position + away * want, 4.0 * 0.1)
	return lost

func _items() -> void:
	var sim := make()
	check(sim.gear.weapon()["kind"] == "machete" and sim.gear.weapon()["look"] == "slash", "the run starts with a machete that slashes")
	check(not sim.apply({"cmd": "gear", "action": "buy", "kind": "shotgun"})["ok"], "nothing to pay with, no shotgun")
	rich(sim)
	var got: Dictionary = sim.apply({"cmd": "gear", "action": "buy", "kind": "boots"})
	check(got["ok"] and int(sim.gear.worn["shoes"]) > 0 and sim.inventory.stock_of("cloth") == 57, "boots are made from cloth and put on")
	sim.step()
	check(is_equal_approx(sim.hero.move_speed, sim.strategy.movement_speed() * 1.1), "boots make the hero a little faster")
	sim.apply({"cmd": "gear", "action": "buy", "kind": "vest"})
	var hp: int = sim.hero.hp
	sim.combat.hurt_hero(20, Vector3.ZERO)
	check(hp - sim.hero.hp == 15, "a vest takes a quarter of a hit")
	var blade := int(sim.gear.worn["weapon"])
	sim.gear.use(blade, 100000)
	check(sim.gear.broken(blade) and sim.gear.weapon()["damage"] == 5 and sim.gear.items.has(blade), "a worn-out machete stays and hits for half")
	var cost: Dictionary = sim.gear.repair_cost(blade)
	check(cost == {"metal": 1, "planks": 1} and sim.apply({"cmd": "gear", "action": "repair", "id": blade})["ok"] and sim.gear.left(blade) == 1.0, "materials make it as new, at half the price")
	sim.apply({"cmd": "gear", "action": "buy", "kind": "rifle"})
	var rifle: int = sim.gear.next_id - 1
	sim.strategy.ammo_locker = 5
	check(sim.apply({"cmd": "gear", "action": "wear", "id": rifle, "guard": 0})["ok"] and sim.gear.weapon()["reach"] > 8.0, "a rifle reaches much further")
	sim.strategy.ammo_locker = 0
	sim.strategy.magazine = 0
	sim.strategy.reserve = 0
	check(sim.gear.weapon()["kind"] == "club", "without ammo a gun is a club")
	sim.inventory.transact({"cloth": sim.inventory.stock_of("cloth")}, {})
	sim.neighbors.coins = 0
	check(not sim.apply({"cmd": "gear", "action": "buy", "kind": "boots"})["ok"], "no cloth and no coins, no boots")
	sim.neighbors.coins = 1000
	check(not sim.apply({"cmd": "gear", "action": "buy", "kind": "boots"})["ok"] and sim.neighbors.coins == 1000, "the button for goods never takes coins")
	check(sim.apply({"cmd": "gear", "action": "buy", "kind": "boots", "coins": true})["ok"] and sim.neighbors.coins == 1000 - 3 * sim.skills.coin_price("cloth"), "coins stand in for missing goods")

func _guards() -> void:
	var sim := make()
	rich(sim)
	sim.neighbors.coins = 1000
	check(not sim.apply({"cmd": "guards", "action": "hire", "kind": "ranger"})["ok"], "a village's guards come after finding it")
	var people: int = sim.workers.size()
	check(sim.apply({"cmd": "guards", "action": "hire", "kind": "shooter"})["ok"] and sim.apply({"cmd": "guards", "action": "hire", "kind": "tank"})["ok"] and sim.workers.size() == people and sim.guards.units.size() == 2, "hired guards are not people")
	var shooter = sim.guards.units[0]
	var tank = sim.guards.units[1]
	sim.strategy.ammo_locker = 30
	print("  tank %d hp %s, shooter %d hp %s" % [tank.max_hp, str(sim.combat.gun_of(tank)["reach"]), shooter.max_hp, str(sim.combat.gun_of(shooter)["reach"])])
	check(tank.max_hp > shooter.max_hp * 2 and sim.combat.gun_of(tank)["reach"] < sim.combat.gun_of(shooter)["reach"] * 0.6, "a tank is tough with a short reach, a shooter shoots far")
	sim.apply({"cmd": "faction", "action": "assign", "id": 0, "value": "guard", "quantity": 1})
	check(sim.workers[0].requested_role != "guard", "people cannot be guards")
	var rifle: int = sim.gear.add("rifle")
	check(sim.apply({"cmd": "gear", "action": "wear", "id": rifle, "guard": tank.id})["ok"] and tank.gun == rifle, "a guard takes another gun")
	check(not sim.apply({"cmd": "gear", "action": "wear", "id": int(sim.gear.worn["weapon"]), "guard": tank.id})["ok"], "guards only carry guns")
	sim.apply({"cmd": "guards", "action": "order", "value": "follow"})
	sim.hero.position = Vector3(8, 0, 6)
	check(until(sim, func(): return gap(shooter.position, sim.hero.position) < 3.5, 400), "Follow me brings them to the hero")
	sim.apply({"cmd": "guards", "action": "order", "value": "home"})
	sim.strategy.ammo_locker = 60
	raid_now(sim, "north")
	check(until(sim, func(): return not sim.raids.here()) and sim.raids.beaten == 1, "two guards beat the first attack without the hero")
	check(sim.strategy.ammo_total() < 60, "their guns used ammo")

func _calendar() -> void:
	var sim := make()
	for i in 200:
		sim.step()
	check(not sim.raids.enabled and sim.raids.units.is_empty(), "a bare town has no attacks")
	sim.raids.enable()
	var warned := -1.0
	var began := -1.0
	var first := float(sim.raids.rules()["first"])
	for i in int(first * 10.0) + 200:
		sim.step()
		for e in sim.drain_events():
			if e["type"] == "raid_warning" and warned < 0.0:
				warned = sim.raids.clock
				check(e["side"] in Raids.SIDES, "the warning says from which side")
			if e["type"] == "raid_started" and began < 0.0:
				began = sim.raids.clock
		if began > 0.0:
			break
	check(absf(began - first) < 1.0 and absf(warned - first + 90.0) < 1.0, "the first wave comes when it should, announced a minute and a half before (%.0f, %.0f)" % [began, warned])
	var last := 0
	var rises := true
	for m in range(6, 41, 2):
		var p: int = sim.raids.points_at(m * 60.0)
		rises = rises and p >= last
		last = p
	for x in 3:
		for y in 2:
			sim.settlement.owned[Vector2i(x, y)] = true
	check(rises and sim.raids.points_at(2400.0) > last + 8, "attacks grow a little with time and much with the land (%d points after 40 minutes, %d with six lands)" % [last, sim.raids.points_at(2400.0)])
	var other := make()
	other.raids.enable()
	var coins: int = other.neighbors.coins
	check(other.apply({"cmd": "raid", "action": "bring"})["ok"] and other.raids.here() and other.neighbors.coins > coins, "Bring them now pays coins and brings them")
	check(other.raids.clock >= 359.0, "calling them early does not make them weaker")

func _break_things() -> void:
	var sim := make()
	rich(sim)
	var depot := built(sim, "depot", Vector3(0, 0, 8))
	check(not depot.is_empty(), "fixture: a depot stands")
	var anchor: Vector2i = depot["anchor"]
	var id: String = sim.settlement.holder_id("depot", anchor)
	sim.inventory.set_holder_capacity(id, 40)
	var plans: int = sim.settlement.plans.size()
	sim.raids.enable()
	sim.combat.hurt_building(anchor, 40.0)
	check(sim.combat.building_left(depot) < 1.0, "a hit building shows damage")
	for i in 400:
		sim.step()
	check(sim.combat.building_left(depot) == 1.0, "after the attack it mends by itself")
	sim.combat.hurt_building(anchor, 5000.0)
	check(sim.settlement.building_at_anchor(anchor) < 0 and sim.settlement.plans.size() == plans + 1 and sim.settlement.plans[0]["anchor"] == anchor, "a fallen building leaves a plan at its place")
	check(not events(sim, "building_fell").is_empty(), "the fall is announced")
	sim.inventory.receive_worker("wood", 30, "hq")
	raid_now(sim, "south")
	sim.combat.hurt_hq(5000.0)
	check(not sim.raids.here() and sim.inventory.stock_of("wood") == int(sim.inventory.reserves["wood"]) and sim.inventory.stock_of("planks") == 0, "when HQ falls its goods are gone but the protected reserve, and they leave; the run goes on")
	sim.hero.position = HQ
	for i in 200:
		sim.step()
	check(sim.hero.hp == sim.hero.max_hp, "the hero always heals on your own land")

## A closed line of walls across the way: they break through; a gate lets your people pass.
func _walls() -> void:
	var sim := make()
	rich(sim)
	var gate := built(sim, "gate", Vector3(4, 0, 9))
	var c: Vector2 = gate["rect"].get_center()
	check(not sim.settlement.nav.is_point_solid(sim.settlement.nav_id(Vector3(c.x, 0, c.y))), "your people walk through a gate")
	var wall := built(sim, "wall", Vector3(8, 0, 9))
	c = wall["rect"].get_center()
	check(sim.settlement.nav.is_point_solid(sim.settlement.nav_id(Vector3(c.x, 0, c.y))), "nobody walks through a wall")
	sim.hero.position = Vector3(-6, 0, -6)
	raid_now(sim, "south")
	var struck := false
	for i in 1500:
		sim.step()
		sim.hero.hp = 100
		if sim.combat.hurt.size() > 0 or sim.combat.hq_hurt > 0.0:
			struck = true
			break
	check(struck, "attackers reach the town and start to break it")

func _towers() -> void:
	var sim := make()
	rich(sim)
	var tower := built(sim, "guard_tower", Vector3(2, 0, 10))
	check(not tower.is_empty() and sim.workers.size() == sim.faction.recruited and sim.guards.units.is_empty(), "a tower's shooter is nobody of the town")
	sim.strategy.ammo_locker = 50
	sim.hero.position = Vector3(-6, 0, -6)
	raid_now(sim, "south")
	var shots := 0
	for i in 1500:
		sim.step()
		shots += events(sim, "tower_shot").size()
		if not sim.raids.here():
			break
	check(shots > 2 and sim.strategy.ammo_total() <= 50 - shots, "it shoots by itself and uses the town's ammo (%d shots)" % shots)
	sim.strategy.ammo_locker = 0
	sim.strategy.magazine = 0
	sim.strategy.reserve = 0
	raid_now(sim, "south")
	shots = 0
	for i in 300:
		sim.step()
		shots += events(sim, "tower_shot").size()
	check(shots == 0, "without ammo it is silent")

func _people() -> void:
	var sim := make()
	while sim.workers.size() < 5:
		sim.debug_admit_survivor()
	var w = sim.workers[4]
	w.position = HQ
	sim.combat.hurt_person(w, 1000)
	check(w.health_status == "injured", "at home somebody is down, not dead")
	for i in 260:
		sim.step()
	check(w.health_status == "healthy" and w.is_alive_worker() if w.has_method("is_alive_worker") else w.health_status == "healthy", "and gets up again")
	w.position = Vector3(30, 0, 30)
	sim.combat.hurt_person(w, 1000)
	check(w.health_status == "dead" and sim.faction.health[4] == "dead", "outside people can die")
	for i in 3:
		sim.workers[i].position = Vector3(30, 0, 30)
		sim.combat.hurt_person(sim.workers[i], 1000)
	check(sim.faction.living_count() >= 2, "the last two are never lost")
	var other := make()
	while other.workers.size() < 4:
		other.debug_admit_survivor()
	raid_now(other, "south")
	other.hero.position = Vector3(-6, 0, -6)
	var hid := false
	for i in 1200:
		if not other.workers[0].sheltered and not hid:
			other.workers[0].position = other.raids.units[0].position + Vector3(4, 0, -4) if i == 60 and not other.raids.units.is_empty() else other.workers[0].position
		other.step()
		hid = hid or other.workers.any(func(p): return p.sheltered)
		if not other.raids.here():
			break
	check(hid, "people run into a house or HQ when attackers come close")
	until(other, func(): return not other.raids.here())
	for i in 50:
		other.step()
	check(not other.workers.any(func(p): return p.sheltered), "and come out when it is over")

func _skills() -> void:
	var sim := make()
	var learn := func(id): return sim.apply({"cmd": "skills", "action": "learn", "id": id})
	check(not learn.call("m_pace")["ok"], "a skill needs goods or coins")
	rich(sim)
	var planks: int = sim.inventory.stock_of("planks")
	check(learn.call("m_pace")["ok"] and sim.inventory.stock_of("planks") < planks, "goods buy a skill, no level needed")
	check(not learn.call("m_fine")["ok"], "a deeper skill needs one below it")
	rich(sim, 200)
	check(learn.call("m_early")["ok"] and learn.call("m_fine")["ok"], "then the way up is open")
	sim.inventory.transact({"planks": sim.inventory.stock_of("planks")}, {})
	sim.neighbors.coins = 5000
	var coins: int = sim.neighbors.coins
	check(not learn.call("t_pack")["ok"] and sim.neighbors.coins == coins, "with goods short the plain button learns nothing and takes no coins")
	learn = func(id): return sim.apply({"cmd": "skills", "action": "learn", "id": id, "coins": true})
	check(learn.call("t_pack")["ok"] and sim.neighbors.coins < coins, "the coin button pays for goods that are short")
	check(learn.call("f_arm")["ok"] and learn.call("f_drill")["ok"], "nothing is closed off by another choice")

func _records() -> void:
	var sim := make()
	rich(sim)
	sim.neighbors.coins = 1000
	sim.apply({"cmd": "guards", "action": "hire", "kind": "shooter"})
	sim.apply({"cmd": "gear", "action": "buy", "kind": "vest"})
	raid_now(sim, "south")
	for i in 100:
		sim.step()
	var content: Dictionary = sim.config["content"]["combat"]
	var records := {"c": sim.combat.snapshot(), "g": sim.guards.snapshot(), "i": sim.gear.snapshot(), "r": sim.raids.snapshot()}
	records = bytes_to_var(var_to_bytes(records))
	check(Combat.valid_data(records["c"], content, sim.workers.size()) and Guards.valid_data(records["g"], content, records["i"]["items"]) and Gear.valid_data(records["i"], content) and Raids.valid_data(records["r"], content), "a fight in full swing makes valid records")
	var twin := make()
	twin.gear.restore(records["i"])
	twin.guards.restore(records["g"])
	twin.raids.restore(records["r"])
	twin.combat.restore(records["c"])
	check(twin.gear.snapshot() == records["i"] and twin.guards.snapshot() == records["g"] and twin.raids.snapshot() == records["r"], "and comes back the same")
	records["i"]["worn"]["weapon"] = 99
	check(not Gear.valid_data(records["i"], content), "a record with an unknown item is refused")
	var a := make(3)
	var b := make(3)
	for s in [a, b]:
		raid_now(s, "east")
		for i in 400:
			s.step()
	check(a.raids.snapshot() == b.raids.snapshot() and a.combat.snapshot() == b.combat.snapshot(), "the same town and seed give the same attack")

# --- faults found while this version was made ---------------------------------------------------------
## A gate between two walls stays open for the town (its navigation cell was closed by its neighbours once).
func _wall_row() -> void:
	var sim := make()
	rich(sim)
	var row := Vector2i(-1, -1)
	sim.settlement.owned[Vector2i(1, 2)] = true
	for y in range(18, 26):
		for x in range(8, 16):
			if row.x < 0 and sim.settlement.preview("wall", Vector2i(x, y), false, [])["ok"] and sim.settlement.preview("gate", Vector2i(x + 1, y), false, [])["ok"] and sim.settlement.preview("wall", Vector2i(x + 2, y), false, [])["ok"]:
				row = Vector2i(x, y)
	var stood: bool = row.x >= 0
	for part in [["wall", 0], ["gate", 1], ["wall", 2]]:
		stood = stood and sim.settlement.place(part[0], row + Vector2i(part[1], 0), false)
	check(stood, "fixture: wall, gate, wall in a row")
	if not stood:
		return
	var gate: Rect2 = sim.settlement.buildings[-2]["rect"]
	var c := gate.get_center()
	var way: Array = sim.settlement.worker_path(Vector3(c.x, 0, c.y - 2.0), Vector3(c.x, 0, c.y + 2.0))
	var length := 0.0
	var at := Vector3(c.x, 0, c.y - 2.0)
	for p in way:
		length += gap(at, p)
		at = p
	check(not way.is_empty() and length < 6.0, "people walk straight through a gate between two walls (%.1f m)" % length)

## Small storage: three people on their own never fill it with one good.
func _even_gathering() -> void:
	var sim := make()
	for w in sim.workers:
		sim.apply({"cmd": "faction", "action": "assign", "id": w.recruit_id, "value": "gatherer", "quantity": 1})
	for i in 3000:
		sim.step()
	var all: int = sim.inventory.storage_capacity
	var held := ["wood", "scrap", "food"].map(func(k): return sim.inventory.stock_of(k))
	check(held.all(func(x): return x < all * 0.5) and sim.inventory.free_storage() > 0, "gatherers leave room and mix (%s of %d)" % [str(held), all])

## A pile nobody can walk to must not keep its people standing there while other goods are open.
func _bare_field() -> void:
	var sim := make()
	for id in sim.fields.order:
		sim.fields.nodes[id]["units"] = 0
	sim.add_resource_node("wood_open", "wood", Vector3(-6, 0, 8))
	sim.add_resource_node("scrap_shut", "scrap", Vector3(6, 0, 8))
	sim.inventory._take("scrap", 99)
	var w = sim.workers[0]
	sim.apply({"cmd": "faction", "action": "assign", "id": 0, "value": "gatherer", "quantity": 1})
	for id in sim.fields.order: # someone has all of it but the path is what is missing: skipped like a boxed-in pile
		if id == "scrap_shut":
			sim.fields.nodes[id]["point"] = Vector3(sim.settlement.HQ.x, 0, sim.settlement.HQ.z)
	var tasks := {}
	for i in 600:
		sim.step()
		if w.state in ["outbound", "gathering"]:
			tasks[w.task] = true
	check(tasks.has("wood"), "a pile out of reach is skipped for another good (%s)" % str(tasks.keys()))

## People drop their load in an attack; the building site gets its goods again afterwards.
func _site_after_attack() -> void:
	var sim := make()
	rich(sim)
	var cell: Vector2i = sim.settlement.nearest_valid_cell("depot", Vector3(-4, 0, 9))
	check(sim.apply({"cmd": "strategy", "action": "place", "id": "depot", "cell": cell, "rotated": false})["ok"], "fixture: a building site")
	var id: String = sim.site_ids()[0]
	for i in 2:
		sim.apply({"cmd": "faction", "action": "assign", "id": i, "value": ["hauler", "maker"][i], "quantity": 1})
	until(sim, func(): return sim.workers.any(func(w): return w.job.get("type") == "transport" and w.cargo > 0), 1500)
	var lost := 0
	for w in sim.workers: # they run for cover: the load goes back into a store
		if w.cargo > 0:
			lost += w.cargo
			sim.combat._drop_work(w)
			sim.inventory.receive_worker(w.cargo_kind, w.cargo)
			w.cargo = 0
			sim.combat._back_to_work(w)
	check(lost > 0, "fixture: a load for the site is dropped (%d)" % lost)
	check(until(sim, func(): return not sim.sites.has(id), 6000), "a site that lost a load in an attack is still finished")

## Everything by hand first; then the town takes over by itself, once, and stays off when switched off.
func _own_jobs() -> void:
	var sim := make()
	sim.raids.enable()
	var after := int(float(sim.config["jobs"]["auto_after_seconds"]) / sim.fixed_step)
	for i in after - 20:
		sim.step()
	check(not sim.autostaff.enabled, "at first every job is given by hand")
	for i in 60:
		sim.step()
	check(sim.autostaff.enabled, "after some minutes the town picks its own jobs")
	sim.autostaff.set_enabled(false)
	for i in 200:
		sim.step()
	check(not sim.autostaff.enabled, "switched off it stays off")
