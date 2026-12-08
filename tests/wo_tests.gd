extends SceneTree
## Phase 2.5 work orders (improvement pack 2026-12-08): WO-09 management anywhere, WO-12 caravan
## blueprints, WO-13 reserved wagon stop. Later work orders append their checks here.
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Caravans = preload("res://scripts/sim/sim_caravans.gd")
const MAIN = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/bootstrap_world.gd")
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
func _run() -> void:
	var cfg := Config.load_data()
	# --- WO-12: no caravan sells a blueprint the starting crate already holds.
	var starting: Array = cfg["buildings"]["starting_blueprints"]
	var clash := false
	var bought := {}
	for caravan in cfg["content"]["caravans"]["caravans"]:
		for offer in caravan["offers"]:
			for key in offer["get"]:
				if str(key).begins_with("blueprint:"):
					bought[str(key).substr(10)] = true
					if starting.has(str(key).substr(10)):
						clash = true
	check(not clash and bought.has("farm") and bought.has("smelter"), "caravan blueprint offers are never in the starting crate; farm and smelter come from caravans")
	var sim := SimWorld.new()
	sim.setup(cfg, 31)
	check(not sim.settlement.blueprints.has("smelter") and sim.settlement.blueprints.has("workshop"), "a new game starts without the smelter blueprint and with the workshop")
	sim.clock.ticks = 6 * 1200 - 1
	sim.step()
	check(sim.caravans.present and sim.caravans.caravan_id == "rust_road_traders", "the first caravan (day 6) is Rust Road Traders")
	# --- WO-13: the wagon stop is not buildable.
	var blocked := 0
	var near := 0
	for x in range(0, 48):
		for y in range(0, 48):
			var c := Vector2i(x, y)
			if (sim.settlement.cell_center(c) - Caravans.WAGON_POINT).length() <= 2.5 and sim.settlement.valid_cell(c):
				near += 1
				for kind in ["shelter", "depot"]:
					var p: Dictionary = sim.settlement.preview(kind, c, false, [])
					if not p["ok"] and p["reason"] == "The caravan stops here.":
						blocked += 1
						break
	check(near > 0 and sim.settlement.WAGON_STOP == Caravans.WAGON_POINT and blocked > 0, "cells at the wagon stop fail with 'The caravan stops here.'")
	# --- WO-09: Facts / People / Build open away from HQ; gear stays at HQ.
	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.place_hero(Vector3(-9.65, 0.8, 3.5))
	check(not world.in_safe_zone() and world.manage_available(), "management is available 14 m from HQ")
	world.set_management(true)
	world.hud.management_tab = "facts"
	world._update_hud()
	check(world.management_open and world.facts_panel.panel.visible, "the Facts tab opens and shows away from HQ")
	world.hud.management_tab = "faction"
	world._update_hud()
	check(world.faction_panel.panel.visible, "the People tab shows away from HQ")
	world.hud.management_tab = "gear"
	world._physics_process(0.016)
	check(not world.management_open, "the Gear tab closes when the hero is away from HQ (HQ-only)")
	world.set_management(true)
	world.hud.management_tab = "build"
	world._update_hud()
	check(world.management_open and world.strategy_panel.build_panel.visible, "the Build tab shows away from HQ")
	var equip: bool = world.strategy_command("equip", "wood_axe")
	check(not equip, "gear commands are refused away from HQ")
	print("Phase 2.5 work orders: %d/%d checks passed" % [n - fail, n])
	quit(0 if fail == 0 else 1)
