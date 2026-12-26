extends RefCounted
## The part of the reference bot that lives through attacks (off unless `bot.defence` is set): guard towers on the side
## the next attack comes from, ammo, hired guards, repairs, newcomers hired as soon as there is a bed, and the hero with the machete. Commands and steering only.
const Layout = preload("res://scripts/core/world_layout.gd")
const Rules = preload("res://scripts/core/slice_rules.gd")
const Growth = preload("res://scripts/sim/sim_growth.gd")
const WAYS := {"north": Vector3(0, 0, -1), "south": Vector3(0, 0, 1), "west": Vector3(-1, 0, 0), "east": Vector3(1, 0, 0)}
## One more tower and one more guard for this many minutes.
const MINUTES_PER_TOWER := 5.0
const MINUTES_PER_GUARD := 7.0
var bot
## false: only the hero fights (what happens to a town that spends nothing on defence).
var spends := true
## false: the hero never fights.
var fights := true
## true: coins instead of towers. A wave is paid off when the purse allows, else fighters are hired for it.
var pays := false
var spent := {"pay": 0, "help": 0, "ammo": 0}
## [[minute, side, points, won, buildings lost, people dead]]
var raids: Array = []
var _open := {}
var _seen := 0

func _init(owner) -> void:
	bot = weakref(owner)

func _send(sim, command: Dictionary) -> bool:
	return bool(bot.get_ref()._send(sim, command).get("ok", false))

## True while the hero is in a fight (the rest of the bot waits).
func act(sim) -> bool:
	_watch(sim)
	if sim.clock.ticks % 50 == 0 and not sim.raids.here() and Growth.hire_blocker(sim).is_empty():
		_send(sim, {"cmd": "faction", "action": "recruit"})
	if (spends or pays) and sim.clock.ticks % 50 == 0:
		_spend(sim)
	if pays and sim.clock.ticks % 50 == 0:
		_pay(sim)
	if not fights or not sim.raids.about():
		return false
	if sim.clock.ticks % 5 == 0:
		_fight(sim)
	return true

func _pay(sim) -> void:
	var view: Dictionary = sim.raids.view()
	if not view["here"] and view["wait"] > 45.0:
		return
	for way in ["pay", "help"]:
		if int(view["purse"]) >= int(view[way]) and (way == "pay" or int(view["help_left"]) > 0):
			if _send(sim, {"cmd": "raid", "action": way}):
				spent[way] = int(spent[way]) + int(view[way])
			return

func _watch(sim) -> void:
	var view: Dictionary = sim.raids.view()
	if view["here"] and _open.is_empty():
		_open = {"minute": sim.clock.seconds() / 60.0, "side": view["side"], "points": view["points"], "beaten": view["beaten"], "buildings": sim.settlement.buildings.size(), "people": sim.workers.size()}
	elif not view["here"] and not _open.is_empty():
		raids.append([snappedf(_open["minute"], 0.1), _open["side"], _open["points"], int(view["beaten"]) > int(_open["beaten"]), maxi(0, int(_open["buildings"]) - sim.settlement.buildings.size()), maxi(0, int(_open["people"]) - sim.workers.size())])
		_open = {}

func _spend(sim) -> void:
	var minutes: float = sim.clock.seconds() / 60.0
	var town = sim.settlement
	if minutes < 3.0:
		return
	for id in sim.gear.items:
		if float(sim.gear.left(id)) < 0.35:
			_send(sim, {"cmd": "gear", "action": "repair", "id": id, "coins": true})
	# Homes first: a town that cannot grow cannot defend itself either.
	var towers: int = town.planned_count("guard_tower")
	if town.building_count("house") < 2 and minutes < 13.0 and (towers > 0 or minutes < 8.0):
		return
	if sim.site_ids().size() < 3 and towers < (1 if pays else int((minutes - 3.0) / MINUTES_PER_TOWER)):
		_place(sim, "guard_tower", Layout.HQ_PAD + WAYS[sim.raids.side] * 9.0)
	if pays: # one tower for the small groups is enough
		return
	if towers > 0 and minutes > 7.0:
		for kind in ["workshop", "ammo_bench"]:
			if town.planned_count(kind) == 0 and sim.site_ids().size() < 3:
				_place(sim, kind, Layout.HQ_PAD)
				break
	for road in sim.roads.view():
		if road["closed"] and int(road["guards"]) < 3 and sim.roads.free_guards().size() > 1:
			_send(sim, {"cmd": "road", "id": road["id"], "guards": int(road["guards"]) + 1})
	if sim.guards.own().size() < int(minutes / MINUTES_PER_GUARD):
		for kind in ["tank", "shooter"] if sim.guards.own().size() % 2 == 0 else ["shooter", "tank"]:
			if _send(sim, {"cmd": "guards", "action": "hire", "kind": kind, "coins": true}):
				break

func _place(sim, kind: String, near: Vector3) -> void:
	var cost: Dictionary = sim.settlement.cost(kind)
	if not sim.settlement.has_blueprint(kind) or cost.keys().any(func(good): return sim.inventory.available(good) < int(cost[good])):
		return
	var cell: Vector2i = bot.get_ref()._find_cell(sim, kind, near)
	if cell != Vector2i(-1, -1) and _send(sim, {"cmd": "strategy", "action": "place", "id": kind, "cell": cell, "rotated": false}):
		bot.get_ref().log.append("%.1f min: placed %s (defence)" % [sim.clock.seconds() / 60.0, kind])

## Go for the nearest attacker; hurt badly, go back to HQ.
func _fight(sim) -> void:
	var hero = sim.hero
	var foe = sim.combat._nearest_enemy(hero.position, 60.0)
	var goal: Vector3 = Layout.HQ_PAD
	if foe != null and hero.hp > 35:
		var gap: Vector3 = Rules.planar_delta(foe.position, hero.position)
		if gap.length() < 1.9:
			hero.route.clear()
			return
		goal = foe.position
	if Rules.planar_delta(hero.position, goal).length() > 0.6:
		hero.route = sim.settlement.clearing_path(hero.position, goal)
		if hero.route.is_empty() and foe != null: # it stands against a building: go to a free spot beside it
			for i in 16:
				var beside: Vector3 = goal + Vector3(1.6 + 0.8 * (i / 8), 0, 0).rotated(Vector3.UP, i * PI / 4.0)
				hero.route = sim.settlement.clearing_path(hero.position, beside)
				if not hero.route.is_empty():
					break
			if hero.route.is_empty(): # something was built where he stands: a hero can walk out of it
				hero.route = sim.settlement.hero_path(hero.position, goal)
