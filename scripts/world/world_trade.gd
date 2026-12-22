extends RefCounted
## Stage 2 (one trade surface, master 4.9): the world side of trading, split out of bootstrap_world.gd.
## * The Trade sheet (routes_panel) and the route line are made and refreshed here.
## * The stall is a section of the Trade sheet: at a village stall the context button "Trade" opens the
##   Trade sheet (set_management(true, "routes")); walking away hides the section, the sheet stays.
## * Every stall button runs the existing sim command (neighbor buy / sell / blueprint, order); every
##   route card change runs the existing jobs / market command. No other path moves coins or goods.
## * The village views (houses, stall, sign) stand on the ground the sim blocked for each neighbor.
const VillageLook = preload("res://scripts/view/look/village_look.gd")
const RoutesPanel = preload("res://scripts/ui/routes_panel.gd")
const RouteLine = preload("res://scripts/world/route_line.gd")
const Pal = preload("res://scripts/view/outpost_palette.gd")

var world
var neighbor_root: Node3D

func _init(owner_world) -> void:
	world = owner_world

## Called once from the world's _ready.
func setup() -> void:
	var panel := RoutesPanel.new()
	panel.name = "RoutesPanel"
	world.routes_panel = panel
	world.add_child(panel)
	panel.command.connect(routes_command)
	panel.show_trader.connect(show_trader)
	panel.open_post.connect(func():
		world.set_management(true, "build")
		world.strategy_panel.focus_building("trading_post"))
	panel.open_building.connect(func(kind: String):
		world.set_management(true, "build")
		world.strategy_panel.focus_building(kind))
	panel.open_map.connect(func():
		# The button says walk to a village, so the Map has to show one.
		world._run_command({"cmd": "neighbor", "action": "hint"})
		world.set_management(false)
		world.world_map.toggle(world))
	panel.open_skill.connect(func(id: String):
		world.set_management(true, "skills")
		world.skills_panel.open_perk(id)
		world._update_hud())
	panel.show_machine.connect(func(kind: String): world.world_skills.show_machine(kind))
	panel.stall_trade.connect(func(action: String, id: String, good: String, qty: int): neighbor_trade(action, id, good, qty))
	var line := RouteLine.new()
	world.route_line = line
	world.add_child(line)

## Per HUD pass: the Trade sheet (with its stall section) and the route line.
func update_view() -> void:
	var sheet_open: bool = world.management_open and world.hud.management_tab == "routes"
	world.routes_panel.refresh(world, sheet_open)
	var selection: Dictionary = world.selection
	# Routes also draw on the Map (Stage 2 one map).
	var map_open: bool = world.world_map != null and world.world_map.map_open(world)
	world.route_line.update_view(world.sim, sheet_open or map_open, int(selection.get("id", -1)) if selection.get("type") == "worker" else -1, world.overview.active)

## The hero stands at a village stall and may open the Trade sheet there (context button "Trade").
func stall_available(context: Dictionary) -> bool:
	var stall_id: String = context.get("stall", "")
	return not stall_id.is_empty() and world.manage_available() and not world.management_open and not world.paused_game and not world.build_mode.active and not world.hud.menu.visible

## Context button "Trade" at a stall: the Trade sheet opens with the stall section on top.
func open_stall() -> void:
	var id: String = world.sim.neighbors.at_post()
	if not id.is_empty() and world.manage_available() and not world.management_open and not world.build_mode.active:
		world.set_management(true, "routes")

## Phase B: a stall button (sell / buy / blueprint) through the sim command.
func neighbor_trade(action: String, id: String, good: String, qty: int) -> Dictionary:
	var command := {"cmd": "neighbor", "action": action, "id": id, "good": good, "qty": qty}
	if action == "blueprint":
		command["building"] = good
	var result: Dictionary = world._run_command(command)
	world.routes_panel.stall_view.set_message(str(result.get("reason", "")))
	if result.get("ok", false):
		world.sound.feedback("deposit")
		world._save_if_enabled()
	world._update_hud()
	return result

## Trade sheet commands: village orders (order), routes (jobs), the coin floor and a good's price rule (market).
func routes_command(command: Dictionary) -> void:
	if world.encounter_active or world.guide_open or (world.paused_game and not world._planning_available()):
		return
	var result: Dictionary = world._run_command(command)
	var reason := str(result.get("reason", ""))
	if result.get("ok", false) and str(command.get("cmd", "")) == "market" and str(command.get("action", "")) == "rule":
		reason = RoutesPanel.rule_message(command)
	world.routes_panel.say(reason)
	if str(command.get("action", "")) == "route_save":
		world.routes_panel.saved(bool(result["ok"]))
	if result["ok"]:
		if str(command.get("action", "")) == "give":
			world.sound.feedback("deposit")
		world._save_if_enabled()
	world._update_hud()

## M4-05: tapping a route card selects its Trader in the world (the route line follows the selection, M4-06).
func show_trader(worker_id: int) -> void:
	if worker_id < 0 or worker_id >= world.sim.workers.size():
		return
	world.selection = {"type": "worker", "id": worker_id}
	world._refresh_selection()
	world._update_hud()

## Phase B: each neighbor is a small village (houses, a market stall at its trading post and a
## name sign) standing on the ground the sim blocked for it. Hidden under the fog until found.
func build_neighbor_views() -> void:
	if neighbor_root != null:
		world.remove_child(neighbor_root)
		neighbor_root.queue_free()
	neighbor_root = Node3D.new()
	neighbor_root.name = "Neighbors"
	world.add_child(neighbor_root)
	var sim = world.sim
	for id in sim.neighbors.order:
		var village := Node3D.new()
		village.name = "Village_" + id
		village.set_meta("neighbor", id)
		neighbor_root.add_child(village)
		var r: Rect2 = sim.neighbors.footprint(sim.neighbors.data, sim.neighbors.places[id]["section"])
		var c := Vector3(r.get_center().x, 0, r.get_center().y)
		# Each village has its own style (VillageLook): Timberhold logs, Greenrow whitewash and thatch,
		# Ashforge dark stone and embers. One merged mesh per village.
		var post: Vector3 = sim.neighbors.post(id)
		VillageLook.build(village, id, c, post)
		var sign := Label3D.new()
		sign.text = sim.neighbors.def(id)["name"] + "\n" + sim.neighbors.def(id)["trait"]
		sign.position = c + Vector3(0, 3.2, 0)
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign.no_depth_test = true
		sign.font_size = 40
		sign.outline_size = 8
		sign.pixel_size = 0.012
		sign.modulate = Color("#f1dca2")
		# Stage 0: on Relaxed the village name shows in the overview only (_refresh_world_labels).
		sign.name = "Sign"
		village.add_child(sign)
	refresh_neighbor_views()

func refresh_neighbor_views() -> void:
	if neighbor_root == null:
		return
	for village in neighbor_root.get_children():
		village.visible = world.sim.neighbors.found(str(village.get_meta("neighbor")))
