extends "res://tests/audit/frame_probe.gd"
## Audit probe: what the parts of one tap on Build in the walls bar cost, in the town of wall_probe.gd.
## godot --headless --fixed-fps 60 --path . --script res://tests/audit/tap_probe.gd
const Walls = preload("res://scripts/sim/sim_walls.gd")
const Runs = preload("res://scripts/view/look/wall_runs.gd")

func _t(caption: String, what: Callable, times: int = 5) -> void:
	var all: Array = []
	for i in times:
		var t := Time.get_ticks_usec()
		what.call()
		all.append(float(Time.get_ticks_usec() - t) / 1000.0)
	all.sort()
	printerr("TAP %-34s %6.2f ms (first or worst %.2f)" % [caption, all[times / 2], all[-1]])

func _run() -> void:
	Save.clear(PATH)
	await _build(int(_arg("people", "36")))
	var sim = world.sim
	var town = sim.settlement
	for i in 60:
		await process_frame
	var one: Dictionary = Walls.list(town).filter(func(o): return Walls.states(town)[o["id"]] == "")[0]
	world.sides.begin()
	await process_frame
	var sides = world.sides
	var bar = world.build_mode.side_bar
	_t("book", func(): Walls.book(town))
	_t("list + states", func(): Walls.list(town); Walls.states(town))
	_t("view", func(): Walls.view(sim, one["way"], one["section"], "guard_tower"))
	_t("all", func(): Walls.all(sim, "guard_tower"))
	_t("state", func(): sides._state())
	_t("show_side", func(): bar._shown = []; bar.show_side(sides.side, sides._view, sides._list, sides._states, town.owned.keys(), {}, false, ["guard_tower"], "guard_tower", ""))
	_t("ghosts", func(): sides._ghost_of = []; sides._ghosts({}))
	_t("ghosts, wood", func(): sides._ghost_of = []; sides._ghosts({"planks": 99, "scrap": 99}))
	_t("whole refresh", func(): sides._made_of = []; sides.refresh())
	_t("new map", func(): town._make_nav([], false))
	_t("new map, no nests", func(): town._make_nav([], true))
	_t("actor_points", func(): sim.actor_points())
	_t("_update_hud", func(): world._update_hud())
	_t("save asked", func(): world._save_if_enabled())
	_t("sound", func(): world.sound.feedback("complete"), 4)
	_t("perimeter", func(): world._refresh_perimeter())
	var from: Dictionary = sides.picked()
	_t("run_command", func(): world._run_command({"cmd": "strategy", "action": "wall_side", "id": sides.side, "cell": from["way"], "tower": "guard_tower"}), 1)
	_t("toast", func(): sides.placed(sides.last, "north"), 3)
	_t("go_on", func(): sides._go_on(from, false), 1)
	_t("_look_at_all", func(): sides._look_at_all(sides._state()), 1)
	_t("strategy_command", func(): world.strategy_command("wall_side", sides.side, sides.picked()["way"], false, "guard_tower"), 1)
	_t("whole tap", func(): sides.command("place"), 4)
	world.autosave_enabled = true
	_t("whole tap, saving", func(): sides.command("place"), 4)
	for i in 3:
		await process_frame
	_t("pick", func(): sides.pick(sides._list[-1]["id"]), 1)
	var here: Dictionary = sides.picked()
	_t("later: actor_points", func(): sim.actor_points(), 1)
	_t("later: view", func(): Walls.view(sim, here["way"], here["section"], "guard_tower"), 1)
	var rows: Array = Walls.view(sim, here["way"], here["section"], "guard_tower")["missing"]
	var step := func(caption: String, what: Callable): _t("later: " + caption, what, 1)
	var rects: Array = rows.map(func(p): return town.building_rect([p["anchor"]]))
	step.call("map", func(): town._make_nav(rects, false, true, true))
	step.call("leads out", func(): town._leads_out(town.nav))
	step.call("home", func(): for a in sim.actor_points(): town.gets_home(a))
	step.call("home, again", func(): for a in sim.actor_points(): town.gets_home(a))
	step.call("all doors", func(): for b in town.buildings + town.sites: town.joined(b["access"], town.nav))
	step.call("place_line", func(): town.place_line(rows, sim.actor_points()))
	step.call("sync_sites", func(): sim.sync_sites())
	step.call("rebuild_sites", func(): world._rebuild_sites())
	step.call("placed", func(): sides.placed(rows.map(func(p): return p["anchor"]), "north"))
	step.call("undo?", func(): sides.can_undo())
	step.call("go_on", func(): sides._go_on(here, false))
	_t("whole tap, a frame later", func(): sides.command("place"), 1)
	_t("_update_hud", func(): world._update_hud())
	for part in world.HUD_PARTS:
		_t("  " + part, func(): world.call(part) if part != "_hud_machines" else world._refresh_station_icons(), 3)
	sides.take_back()
	var missing: Array = Walls.view(sim, one["way"], one["section"], "guard_tower")["missing"]
	_t("place_line + undo", func(): Walls.undo(sim, town.place_line(missing, sim.actor_points())))
	_t("place_line", func(): town.place_line(missing, sim.actor_points()), 1)
	_t("sync_sites", func(): sim.sync_sites())
	_t("_rebuild_sites", func(): world._rebuild_sites(), 3)
	Walls.build_all(sim, "guard_tower")
	_t("_rebuild_sites, all in line", func(): world._rebuild_sites(), 3)
	_t("_rebuild_sites, nothing new", func(): world._rebuild_sites())
	_t("needs: plans", func(): load("res://scripts/ui/town_needs.gd")._plans(sim, []))
	_t("start_next_plan, no goods", func(): sim.inventory._take("planks", sim.inventory.stock_of("planks")); town.start_next_plan([], true))
	_t("pending_need", func(): town.pending_need(true))
	Save.clear(PATH)
	quit()
