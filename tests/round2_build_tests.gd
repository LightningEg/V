extends "res://tests/order_loop_tests.gd"
## Building in few taps (owner, 2026-12-23): a whole side of walls at once, lists that follow the finger from any
## card, and the next one ready after Place. Taps and drags are real touch events. Desktop / headless.
const Walls = preload("res://scripts/sim/sim_walls.gd")
const Town = preload("res://scripts/systems/settlement.gd")
const TouchScroll = preload("res://scripts/ui/touch_scroll.gd")
const RawSim = preload("res://scripts/sim/sim_world.gd")
const Balance = preload("res://scripts/core/balance_config.gd")
var world: World
var taps := 0

func _run() -> void:
	_sides()
	_queue()
	root.size = Vector2i(540, 960)
	world = MAIN.instantiate() as World
	world.autosave_enabled = false
	world.save_path = SAVE_PATH
	Save.clear(SAVE_PATH)
	root.add_child(world)
	world.autosave_enabled = false
	await frames(3)
	world.close_guide()
	world.set_free_play(true)
	world.sim.raids.enabled = false
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	await _lists()
	await _taps()
	Save.clear(SAVE_PATH)
	world.queue_free()
	await process_frame
	print("Building in few taps: %d/%d" % [n - fail, n])
	quit(0 if fail == 0 else 1)

func frames(count: int) -> void:
	for i in count:
		await process_frame

func town_with(goods: Dictionary, land: Array = []) -> RawSim:
	var sim := RawSim.new()
	sim.setup(Balance.load_data(), 5)
	for s in land:
		sim.settlement.owned[s] = true
	sim.inventory.set_holder_capacity("hq", 5000)
	for good in goods:
		sim.inventory.receive_worker(good, goods[good], "hq")
	return sim

func side(sim, way: Vector2i, action: String = "wall_side") -> Dictionary:
	return sim.apply({"cmd": "strategy", "action": action, "id": "", "cell": way})

func finish_all(sim) -> void:
	for id in sim.site_ids():
		var site = sim.sites[id]
		for good in site.needs:
			site.delivered[good] = int(site.needs[good])
		sim.inventory.release_site(id)
		sim.finish_site(id)
	sim.drain_events()

func _sides() -> void:
	# The starting land closes all the way round, HQ's yard and the crates included.
	var fresh := town_with({"wood": 100, "scrap": 60, "planks": 400}, [])
	check(Walls.SIDES.values().all(func(dir): return Walls.view(fresh, dir)["missing"].size() == (8 if dir.x == 0 else 9)), "all four sides of the starting land close")
	# Uneven land: the north side is the top of (1,0) and the top of (2,1).
	var sim := town_with({"wood": 100, "scrap": 60, "planks": 400}, [Vector2i(1, 0), Vector2i(2, 1)])
	var town = sim.settlement
	var cells: Array = Walls.edge(town, Vector2i.UP).map(func(l): return l["cell"])
	check(cells.size() == 16 and cells.has(Vector2i(8, -1)) and cells.has(Vector2i(23, 8)) and not cells.has(Vector2i(8, 8)), "a side is every outer edge that looks that way, on uneven land too")
	var planks: int = sim.inventory.available("planks")
	var view := Walls.view(sim, Vector2i.UP)
	var pieces: int = view["missing"].size()
	check(pieces >= 14 and view["missing"].filter(func(p): return p["kind"] == "gate").size() == 1, "one gate, the rest walls (%d)" % pieces)
	check(int(view["price"]["planks"]) == 2 * (pieces - 1) + 3 and int(view["price"]["scrap"]) == 2, "the price is the whole line's")
	var done := side(sim, Vector2i.UP)
	check(done["ok"] and town.line_sites() == Town.LINE_SITES and town.sites.size() + town.plans.size() == pieces, "one tap: some building places at once, the rest are plans (%d + %d)" % [town.sites.size(), town.plans.size()])
	check(Walls.view(sim, Vector2i.UP)["missing"].is_empty() and not side(sim, Vector2i.UP)["ok"], "nothing is placed twice")
	var anchors: Array = done["events"].filter(func(e): return e["type"] == "side_placed")[0]["anchors"]
	check(sim.apply({"cmd": "strategy", "action": "undo_side", "cells": anchors})["ok"] and town.sites.is_empty() and town.plans.is_empty() and sim.inventory.available("planks") == planks, "one Undo takes all of it back, every good free again")
	side(sim, Vector2i.UP)
	var first = sim.sites[sim.site_ids()[0]]
	first.delivered["planks"] = 1
	check(not sim.apply({"cmd": "strategy", "action": "undo_side", "cells": anchors})["ok"] and not town.sites.is_empty(), "no Undo once something was brought")
	first.delivered["planks"] = 0
	for i in 40:
		finish_all(sim)
		while not town.start_next_plan([]).is_empty():
			pass
		sim.sync_sites()
	view = Walls.view(sim, Vector2i.UP)
	check(view["stands"].size() == pieces and view["waits"].is_empty(), "the plans become walls by themselves")
	var gate: Dictionary = view["stands"].filter(func(b): return b["kind"] == "gate")[0]
	var out: Vector3 = town.cell_center(gate["anchor"] + Vector2i.UP)
	check(not town.path(town.HQ, out, town.nav).is_empty(), "people walk out through its gate")
	# One piece gone: only that one is missing, and the gate is not built twice.
	var wall: Dictionary = view["stands"].filter(func(b): return b["kind"] == "wall")[3]
	town.demolish(wall["anchor"])
	check(Walls.view(sim, Vector2i.UP)["missing"] == [{"kind": "wall", "anchor": wall["anchor"]}], "only the missing pieces are built")
	side(sim, Vector2i.UP)
	finish_all(sim)
	var standing: int = town.sites.size()
	check(side(sim, Vector2i.UP, "raise_side")["ok"] and town.sites.size() == standing and town.raises.size() == Walls.view(sim, Vector2i.UP)["rising"], "no bricks: the whole side waits in line (%d)" % town.raises.size())
	sim.inventory.receive_worker("bricks", 100, "hq")
	for i in 40:
		sim.step()
	check(town.sites.size() == Town.MAX_SAVED_SITES - Walls.KEEP_FREE and town.sites.all(func(s): return s["upgrade"]), "a finished side is raised together, and places stay free")
	# The land grows: the line of that part goes out with it.
	town.owned[Vector2i(2, 0)] = true
	town.revision += 1
	var moves: Array = load("res://scripts/sim/sim_borders.gd").push(sim, Vector2i(2, 0))
	view = Walls.view(sim, Vector2i.UP)
	check(moves.size() >= 7 and view["missing"].size() <= 2 and view["line"].has(Vector2i(20, -1)), "claimed land pushes the line out, and the side knows it there (%d moved, %d missing)" % [moves.size(), view["missing"].size()])

func _queue() -> void:
	# Few goods: one wall at a time, the reserve is never touched, and what is placed later still gets its turn.
	var sim := town_with({"wood": 40, "scrap": 30, "planks": 3})
	var town = sim.settlement
	sim.inventory.transact({"planks": sim.inventory.available("planks") - 3}, {})
	side(sim, Vector2i.LEFT)
	check(town.sites.size() == 1 and town.sites[0]["kind"] == "gate" and town.plans.size() >= 3, "short of planks: the gate first, the rest waits")
	sim.apply({"cmd": "strategy", "action": "place", "id": "house", "cell": town.nearest_valid_cell("house", town.HQ), "rotated": false})
	check(town.plans[0]["kind"] == "house", "a house placed after the wall stands before it in line")
	sim.inventory.receive_worker("planks", 6, "hq")
	check(town.start_next_plan([]).is_empty(), "the wall does not eat the planks the house waits for")
	sim.inventory.receive_worker("planks", 2, "hq")
	check(town.start_next_plan([]).begins_with("site_house"), "the house starts first")
	var at: Vector2i = town.nearest_valid_cell("shelter", town.HQ)
	check(town.place_or_plan("shelter", at, false, [town.cell_center(at)]) == "plan_changed" and town.start_next_plan([]).begins_with("site_shelter"), "somebody walking by does not refuse a building: it starts when they are past")
	var back := RawSim.new()
	back.setup(Balance.load_data(), 5)
	check(back.settlement.restore_plans(town.plans_snapshot()) and back.settlement.plans.size() == town.plans.size(), "waiting walls are loaded again")

# --- real fingers --------------------------------------------------------------------------------------
func finger(down: bool, at: Vector2) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.pressed = down
	e.position = at
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func drag(at: Vector2, by: Vector2, steps: int) -> Array:
	var places: Array = []
	finger(true, at)
	await process_frame
	for i in steps:
		var e := InputEventScreenDrag.new()
		e.index = 0
		e.position = at + by * (i + 1)
		e.relative = by
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await process_frame
		await process_frame
		places.append(e.position)
	return places

func tap(on: Control) -> void:
	taps += 1
	var at := on.get_global_rect().get_center()
	finger(true, at)
	await process_frame
	finger(false, at)
	await frames(4)
	await create_timer(0.2).timeout # pages slide
	await frames(4)

func tap_side(id: String) -> void:
	taps += 1
	var picture = world.build_mode.side_bar.picture
	for one in picture.sides:
		if one["id"] == id:
			var e: Array = picture.ends(one)
			var at: Vector2 = picture.get_global_transform() * ((e[0] + e[1]) * 0.5)
			finger(true, at)
			await process_frame
			finger(false, at)
			await frames(4)

func _lists() -> void:
	world.set_management(true, "build")
	world.strategy_panel._show_view("make")
	await frames(20)
	var list := world.strategy_panel.build_panel.get_child(0) as ScrollContainer
	var pressed: Array = []
	for b in list.find_children("*", "BaseButton", true, false):
		b.pressed.connect(func(): pressed.append(b))
	var at := list.get_global_rect().get_center() + Vector2(0, 60)
	var card: Button
	for b in world.strategy_panel.cards.values():
		if b.is_visible_in_tree() and b.get_global_rect().has_point(at):
			card = b
	check(card != null, "the finger starts on a card")
	var seen: Array = []
	finger(true, at)
	await process_frame
	for i in 10:
		var e := InputEventScreenDrag.new()
		e.index = 0
		e.position = at - Vector2(0, 14.0 * (i + 1))
		e.relative = Vector2(0, -14)
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await frames(2)
		seen.append(list.scroll_vertical)
	print("  list per picture: ", seen)
	check(seen == [0, 14, 28, 42, 56, 70, 84, 98, 112, 126], "the list follows the finger to the unit, from a card")
	finger(false, at - Vector2(0, 140))
	await frames(6)
	check(TouchScroll.moving and list.scroll_vertical > 150, "let go it rolls on (%d)" % list.scroll_vertical)
	var card_at: Vector2 = list.get_global_rect().get_center()
	finger(true, card_at)
	await process_frame
	var stopped := list.scroll_vertical
	finger(false, card_at)
	await frames(6)
	check(list.scroll_vertical == stopped and not TouchScroll.moving, "a touch stops it")
	check(pressed.is_empty() and world.management_open, "neither the drag nor the stopping touch opened a card")
	# The place in the list is kept over a visit to another tab and over closing the page.
	world.strategy_panel._show_view("homes")
	await frames(6)
	world.strategy_panel._show_view("make")
	await frames(6)
	world.set_management(false)
	await frames(12)
	world.set_management(true, "build")
	await frames(12)
	check(world.strategy_panel.build_view == "make" and absi(list.scroll_vertical - stopped) <= 1, "the page remembers its tab and its place (%d / %d)" % [list.scroll_vertical, stopped])
	world.strategy_panel._show_view("homes")
	world.set_management(false)
	await frames(12)

func _taps() -> void:
	for good in ["planks", "wood", "scrap"]:
		world.inventory.receive_worker(good, 40, "hq")
	world.settlement.owned[Vector2i(1, 0)] = true
	world.settlement.revision += 1
	world._update_hud()
	await create_timer(0.3).timeout
	taps = 0
	await tap(world.hud.tab_buttons["build"])
	await tap(world.strategy_panel.cards["house"])
	for i in 3:
		check(world.build_mode.active and world.build_mode.kind == "house" and world.build_mode.valid, "house %d is ready to place" % (i + 1))
		await tap(world.build_mode.place_button)
	var houses: int = (world.settlement.sites + world.settlement.plans).filter(func(s): return s["kind"] == "house").size()
	check(houses == 3 and world.build_mode.title.text.ends_with("×3"), "three houses placed, and the bar counts them")
	print("  three houses: %d taps" % taps)
	check(taps == 5, "three houses in five taps")
	await tap(world.build_mode.panel.find_child("Cancel", true, false))
	check(not world.build_mode.active, "the bar closes")
	taps = 0
	await tap(world.hud.tab_buttons["build"])
	await tap(world.strategy_panel.category_buttons["defend"])
	await tap(world.strategy_panel.cards["wall"])
	check(world.build_mode.siding and world.build_mode.side_bar.visible, "Wall opens the sides")
	await tap_side("1_1_west")
	check(world.sides.side == "1_1_west" and world.sides._root.get_child_count() > 0, "the line of that side stands on the ground")
	await tap(world.build_mode.side_bar.go)
	check(Walls.states(world.settlement)["1_1_west"] == "waits" and Walls.states(world.settlement)["1_0_west"] == "", "the west side of that square is under way, the next square is not")
	print("  a side of walls: %d taps" % taps)
	check(taps == 5, "a side of walls in five taps")
	await tap(world.build_mode.side_bar.undo)
	check(Walls.states(world.settlement)["1_1_west"] == "" and world.settlement.line_sites() == 0, "Undo on the bar takes the side back")
	world.sides.tap(world.settlement.cell_center(Vector2i(15, 12)))
	check(world.sides.side == "1_1_east", "a tap on the ground picks the side beside it")
	await tap(world.build_mode.side_bar.go)
	check(world.save_checkpoint(SAVE_PATH), "the town with a side under way saves")
	world.cancel_build_mode()
	await frames(4)
	check(not world.build_mode.active and world.sides._root == null, "nothing is left on the ground")
