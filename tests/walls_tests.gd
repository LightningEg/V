extends "res://tests/sides_tests.gd"
## Walls in one go (owner, 2026-12-29: "it drops like a lot of things to build. I think the wall should be automatic, and
## when I press, yes, it should jump to the next one ... or give me a button that says build all"): every open side with
## one order, the bar that moves on, new land that gets its walls, and the short ways the many walls are looked at.
const MAIN = preload("res://scenes/main.tscn")
const Needs = preload("res://scripts/ui/town_needs.gd")
const Chores = preload("res://scripts/sim/sim_chores.gd")
const LANDS := [Vector2i(1, 2), Vector2i(2, 1), Vector2i(2, 2), Vector2i(3, 2)]
const PLENTY := {"planks": 2500, "scrap": 2500, "metal": 1500, "bricks": 1500, "wood": 1500, "tools": 300}
var world

func _run() -> void:
	cfg = Config.load_data()
	_same_as_by_hand()
	_all()
	_shut_in()
	_raise_all()
	_new_land()
	_save_check()
	_short_ways()
	await _bar()
	print("Walls in one go: %d/%d" % [n - fail, n])
	quit(1 if fail > 0 else 0)

func order(sim, action: String, tower: String = "guard_tower") -> Dictionary:
	return sim.apply({"cmd": "strategy", "action": action, "id": "", "cell": Vector2i.ZERO, "tower": tower})

func placed(result: Dictionary) -> Array:
	var rows: Array = result["events"].filter(func(e): return e["type"] == "side_placed")
	return rows[0]["anchors"] if not rows.is_empty() else []

## What stands, is built and waits: sorted words, so two towns can be compared.
func pieces(town) -> Array:
	var out: Array = []
	for list in [["b", town.buildings], ["s", town.sites], ["p", town.plans]]:
		for item in list[1]:
			out.append("%s %s %s" % [list[0], item["kind"], item["anchor"]])
	out.sort()
	return out

## A whole line judged on one map of all ways gives what one piece after the other gave.
func _same_as_by_hand() -> void:
	var differ := 0
	var doors := 0
	var count := 0
	for tower in ["", "guard_tower"]:
		for goods in [{"planks": 0}, {"planks": 60, "scrap": 30}, PLENTY]:
			var a := town_with(LANDS, goods)
			var b := town_with(LANDS, goods)
			for one in Walls.list(a.settlement):
				var there: Array = Walls.view(a, one["way"], one["section"], tower)["missing"]
				a.settlement.place_line(there, a.actor_points())
				a.sync_sites()
				Walls._one_by_one(b.settlement, Walls.view(b, one["way"], one["section"], tower)["missing"], b.actor_points())
				b.sync_sites()
				count += there.size()
			differ += 0 if pieces(a.settlement) == pieces(b.settlement) else 1
			for item in a.settlement.sites:
				doors += 0 if a.settlement._meets(item["access"], item["rect"]) and not a.settlement.worker_path(a.settlement.HQ, item["access"]).is_empty() else 1
	check(differ == 0 and count > 200, "a whole side at once gives the same pieces as one by one (%d pieces, %d towns differ)" % [count, differ])
	check(doors == 0, "and people can walk to every one of them (%d they cannot)" % doors)

func _all() -> void:
	var sim := town_with(LANDS)
	var town = sim.settlement
	var free: int = sim.inventory.available("planks")
	var said := Walls.all(sim, "guard_tower")
	var result := order(sim, "wall_all")
	var anchors := placed(result)
	check(result["ok"] and anchors.size() == said["missing"].size() and anchors.size() > 50, "Build all starts or plans every piece it named (%d)" % anchors.size())
	check(Walls.states(town).values().all(func(state): return state == "waits"), "no side is open after it")
	var unique := {}
	for a in anchors:
		unique[a] = true
	check(unique.size() == anchors.size(), "no place is taken twice")
	check(town.line_sites() <= town.LINE_SITES and town.sites.size() <= town.MAX_SAVED_SITES and not town.plans.is_empty(), "the rest stands in line (%d at once, %d wait)" % [town.sites.size(), town.plans.size()])
	check(not order(sim, "wall_all")["ok"], "a second one finds nothing to do")
	check(sim.apply({"cmd": "strategy", "action": "undo_side", "cells": anchors})["ok"] and town.sites.is_empty() and town.plans.is_empty() and sim.inventory.available("planks") == free, "one Undo takes all of it back, with its goods")
	# One order gives what a tap for each side gives.
	order(sim, "wall_all")
	finish_all(sim)
	check(open_cells(town).is_empty() and town.plans.is_empty(), "built, the town is closed on every side (%s)" % [open_cells(town)])
	var gates: Array = town.buildings.filter(func(b): return b["kind"] == "gate")
	check(gates.size() >= 4, "with gates to go out by (%d)" % gates.size())

## Walls all round without a gate: not as one line; piece by piece they may stand in line, and the last ones never begin.
func _shut_in() -> void:
	var sim := town_with([])
	var town = sim.settlement
	var ring: Array = Walls.all(sim)["missing"].map(func(p): return {"kind": "wall", "anchor": p["anchor"]})
	var before := pieces(town)
	check(town.place_line(ring, []).is_empty() and pieces(town) == before, "a ring without a gate is refused and leaves nothing behind")
	var some := Walls._put(sim, ring)
	finish_all(sim)
	check(not some.is_empty() and town._leads_out(town.nav) and town.buildings.filter(func(b): return b["kind"] == "wall").size() < ring.size(), "piece by piece the way out stays open")

func _raise_all() -> void:
	var sim := town_with([Vector2i(2, 1)], PLENTY)
	var town = sim.settlement
	check(not order(sim, "raise_all")["ok"] and town.last_result == "Nothing to raise", "without walls there is nothing to raise")
	order(sim, "wall_all")
	finish_all(sim)
	var now := Walls.all_raise(town)
	check(now["anchors"].size() > 20 and int(now["level"]) == 2, "all walls can go up a level (%d)" % now["anchors"].size())
	var result := order(sim, "raise_all")
	var raised: Array = result["events"].filter(func(e): return e["type"] == "side_raised")
	check(result["ok"] and raised[0]["count"] == now["anchors"].size() and town.sites.size() <= town.MAX_SAVED_SITES - Walls.KEEP_FREE, "one order raises them, with building places left over")
	check(Walls.all_raise(town)["anchors"].is_empty(), "what rises or waits for it is not offered again")

func claim(sim, square: Vector2i) -> Dictionary:
	sim.settlement.revealed[square] = true
	sim.neighbors.coins = 9000
	return sim.apply({"cmd": "strategy", "action": "claim", "cell": square})

func _new_land() -> void:
	var sim := town_with([], {"food": 200}.merged(PLENTY))
	var town = sim.settlement
	check(not sim.chores.does("walls"), "the switch is off from the start")
	check(claim(sim, Vector2i(2, 1))["ok"] and town.sites.is_empty() and town.plans.is_empty(), "off: new land gets no walls")
	sim.apply({"cmd": "chores", "name": "walls", "on": true})
	var result := claim(sim, Vector2i(1, 2))
	var anchors := placed(result)
	var squares := {}
	for a in anchors:
		squares[town.section_of(a)] = true
	var beside := anchors.filter(func(a): return town.section_of(a) != Vector2i(1, 2))
	check(result["ok"] and anchors.size() > 5 and squares.has(Vector2i(1, 2)) and beside.size() <= 2 and beside.all(func(a): return Rect2i(8, 16, 8, 8).grow(1).has_point(a)), "on: the new square gets its walls, the others stay as they are but for a corner where they meet (%s)" % [beside])
	check(result["events"].any(func(e): return e["type"] == "side_placed" and e["side"] == "new"), "and the game says so")
	build(sim, "2_1_north", Vector2i.UP, "")
	check(sim.chores.tower == "", "the kind of tower picked last is kept")
	var saved: Dictionary = sim.chores.snapshot()
	var other := town_with([])
	other.chores.restore(saved)
	check(Chores.valid_data(saved) and other.chores.does("walls") and other.chores.tower == "", "both are in the save")
	check(not Chores.valid_data({"on": [], "leave": 20, "tower": "castle"}) and Chores.valid_data({"on": [], "leave": 20}), "nonsense in a save is refused, an old save is fine")
	other.chores.restore({})
	check(other.chores.tower == "guard_tower" and not other.chores.does("walls"), "an old save has what was the rule before")

## A copy as a save makes it; null when it is refused.
func copy_of(town, repeat: bool, records: Array, sites: Array):
	var copy := Town.new(town.ledger, cfg, town.land)
	copy.trust_repeat = repeat
	copy.level_spec("wall", 1)
	return copy if copy.restore_layout(town.owned.keys(), records, sites) else null

func _save_check() -> void:
	var sim := town_with([Vector2i(2, 1)], PLENTY)
	var town = sim.settlement
	order(sim, "wall_all")
	for i in 2: # some stand, some are being built
		for id in sim.site_ids():
			for good in sim.sites[id].needs:
				sim.sites[id].delivered[good] = int(sim.sites[id].needs[good])
			sim.inventory.release_site(id)
			sim.finish_site(id)
		while not town.start_next_plan([]).is_empty():
			pass
		sim.sync_sites()
	var records: Array = town.buildings.duplicate(true)
	var sites: Array = town.sites.duplicate(true)
	check(not records.is_empty() and not sites.is_empty(), "a town in the middle of it (%d stand, %d are built)" % [records.size(), sites.size()])
	Town._proven = {}
	check(copy_of(town, false, records, sites) != null, "loads with every check")
	var known: int = Town._proven["places"].size()
	check(known == records.size() + sites.size(), "all of it counts as proven, what is being built too (%d)" % known)
	var short = copy_of(town, true, records, sites)
	check(short != null and pieces(short) == pieces(copy_of(town, false, records, sites)), "the short check gives the same town")
	# What was a site stands now, another began: the same ground.
	var stands: Array = records + [sites[0]]
	var first: Dictionary = sites[0].duplicate(true)
	first["level"] = 1
	stands[-1] = first
	check(copy_of(town, true, stands, sites.slice(1)) != null, "a site that became a building is taken as it is")
	# Not everything may pass because most of it is known.
	Town._proven = {}
	copy_of(town, false, records, sites)
	var broken: Array = records.duplicate(true)
	broken.append({"kind": "wall", "anchor": records[0]["anchor"], "rotated": false, "access": records[0]["access"], "level": 1})
	check(copy_of(town, true, broken, sites) == null, "two things on one place are refused by the short check too")
	var gates: Array = records.filter(func(b): return b["kind"] == "gate")
	if not gates.is_empty():
		var closed: Array = records.map(func(b): return b if b["kind"] != "gate" else b.merged({"kind": "wall"}, true))
		var full = copy_of(town, false, closed, sites)
		Town._proven = {}
		copy_of(town, false, records, sites)
		var fast = copy_of(town, true, closed, sites)
		check((full == null) == (fast == null), "gates that became walls are looked at in full (%s)" % ("refused" if fast == null else "fine"))
	Town._proven = {}

## The answers that are remembered or given for many at once are the ones the long way gives.
func _short_ways() -> void:
	var sim := town_with(LANDS, {"planks": 40})
	var town = sim.settlement
	order(sim, "wall_all")
	var rows: Array = town.waiting()
	var prices: Array = town.waiting_prices(rows)
	check(rows.size() > 50 and range(rows.size()).all(func(i): return prices[i] == town.waiting_price(rows[i])), "%d rows in line have their own price" % rows.size())
	var most := {}
	for p in prices:
		for good in p:
			most[good] = maxi(int(most.get(good, 0)), int(p[good]))
	var need: Dictionary = town.pending_need(true)
	check(most.keys().all(func(good): return int(need.get(good, 0)) >= int(most[good])), "what the line needs next is still counted")
	var needs: Array = []
	Needs._plans(sim, needs)
	check(needs.size() <= 4 and needs.any(func(r): return int(r["text"]) > 5), "the list of needs has a row for each kind, not for each wall (%s)" % [needs.map(func(r): return r["text"])])
	finish_all(town_goods(sim))
	var wrong := 0
	for round in 3:
		for b in town.buildings:
			town.building_at(b["anchor"])
			town.building_at_anchor(b["anchor"])
		if round > 0:
			town.buildings.remove_at(0 if round == 1 else town.buildings.size() - 1)
		for y in range(0, 40):
			for x in range(0, 40):
				var c := Vector2i(x, y)
				var at := -1
				var anchor := -1
				for i in town.buildings.size():
					if at < 0 and town.buildings[i]["cells"].has(c):
						at = i
					if anchor < 0 and town.buildings[i]["anchor"] == c:
						anchor = i
				wrong += int(town.building_at(c) != at) + int(town.building_at_anchor(c) != anchor)
	check(wrong == 0, "where a building was found last is never believed when it is gone (%d wrong)" % wrong)

func town_goods(sim):
	for good in PLENTY:
		sim.inventory.receive_worker(good, PLENTY[good], "hq")
	return sim

## The bar in the running game.
func _bar() -> void:
	root.size = Vector2i(540, 960)
	world = MAIN.instantiate()
	world.autosave_enabled = false
	world.save_path = "user://walls-test.dat"
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	for i in 3:
		await process_frame
	world.close_guide()
	world.set_free_play(true)
	var sim = world.sim
	var town = sim.settlement
	sim.raids.enabled = false
	for s in LANDS:
		town.owned[s] = true
	town.revision += 1
	sim.inventory.set_holder_capacity("hq", 9000)
	for good in PLENTY:
		sim.inventory.receive_worker(good, 60, "hq")
	check(world.strategy_command("side_mode", ""), "the bar opens")
	var bar = world.build_mode.side_bar
	world.sides.refresh()
	check(bar.all_row.visible and bar.all.text == "Build all %d sides" % Walls.list(town).size(), "the button for all sides says how many (%s)" % bar.all.text)
	var first: String = world.sides.side
	bar.go.pressed.emit()
	var second: String = world.sides.side
	check(second != first and Walls.states(town)[first] == "waits" and Walls.states(town)[second] == "", "Build moves on to the next open side (%s, then %s)" % [first, second])
	var a: Array = world.sides._ends(world.sides._list.filter(func(one): return one["id"] == first)[0])
	var b: Array = world.sides._ends(world.sides.picked())
	check(a.any(func(p): return b.any(func(q): return p.distance_to(q) < 0.1)), "the one that begins where that one ends")
	check(bar.undo.visible and world.sides.can_undo(), "Undo is there for the side just built")
	bar.undo.pressed.emit()
	check(Walls.states(town)[first] == "" and town.sites.is_empty() and town.plans.is_empty(), "and takes it back though another one is picked")
	var guard := 0
	while Walls.states(town).values().has("") and guard < 40:
		guard += 1
		bar.go.pressed.emit()
	check(guard == Walls.list(town).size(), "pressing the same button goes round the whole town (%d taps)" % guard)
	_same_ground(town, "after a tap for each side")
	for plan in town.plans.duplicate():
		town.cancel_plan(plan["id"])
	for site in town.sites.duplicate():
		sim.cancel_site(site["id"])
	sim.sync_sites()
	world._rebuild_sites()
	_same_ground(town, "after all was taken back")
	world.sides.refresh()
	await process_frame
	world.sides.refresh()
	bar.all.pressed.emit()
	check(not Walls.states(town).values().has(""), "Build all closes every side with one tap")
	world.sides.refresh()
	check(not bar.all_row.visible, "then the button is gone")
	_same_ground(town, "after Build all")
	for i in 40:
		sim.step()
		if i % 10 == 9:
			for id in sim.site_ids().slice(0, 3):
				for good in sim.sites[id].needs:
					sim.sites[id].delivered[good] = int(sim.sites[id].needs[good])
				sim.inventory.release_site(id)
				sim.finish_site(id)
		world._apply_sim_events()
	world._rebuild_sites()
	_same_ground(town, "while they are built")
	world.queue_free()
	await process_frame

## What is drawn is what is there, and what a fresh look at the town would draw.
func _same_ground(town, when: String) -> void:
	var sites = world.world_sites
	var names := func() -> Array:
		var out: Array = world.site_root.get_children().filter(func(c): return not c.is_queued_for_deletion()).map(func(c): return "%s %d" % [str(c.name).lstrip("@").get_slice("@", 0), c.get_child(0).multimesh.instance_count if c.get_child_count() > 0 and c.get_child(0) is MultiMeshInstance3D else 0])
		out.sort()
		return out
	var kept: Array = names.call()
	var glasses: int = sites._glasses.multimesh.visible_instance_count if sites._glasses != null else 0
	sites.clear()
	sites.sync()
	var on_top := {}
	for item in town.sites + town.plans:
		if item["kind"] in town.ON_WALL:
			on_top[item["anchor"]] = true
	var waits: int = town.plans.filter(func(p): return p["kind"] != "wall" or not on_top.has(p["anchor"])).size() + town.raises.size()
	check(kept == names.call() and kept.size() == world.site_root.get_children().filter(func(c): return not c.is_queued_for_deletion()).size() and world._site_views.size() == town.sites.size(), "the ground shows the same as a fresh look, %s (%d groups, %d sites)" % [when, kept.size(), town.sites.size()])
	check(glasses == waits, "with an hourglass over each that waits (%d of %d)" % [glasses, waits])
