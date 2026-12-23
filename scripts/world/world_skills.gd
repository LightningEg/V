extends RefCounted
## The world side of the Skills sheet (like world_trade.gd): makes the panel, runs its commands and opens what
## its buttons lead to. No rule lives here or in the panel; sim_skills.gd decides everything.
const BuildingInfo = preload("res://scripts/ui/building_info.gd")
const SkillsPanel = preload("res://scripts/ui/skills_panel.gd")

var world

func _init(owner_world) -> void:
	world = owner_world

## Called once from the world's _ready.
func setup() -> void:
	var panel := SkillsPanel.new()
	panel.name = "SkillsPanel"
	world.skills_panel = panel
	world.add_child(panel)
	panel.command.connect(skills_command)
	panel.show_recipe.connect(show_recipe)
	panel.open_stock.connect(func(good: String):
		world.set_management(false)
		world.hud.open_inventory("stock", good))
	panel.open_gear.connect(func():
		if world.paused_game:
			world.hud.toast.push("Gear opens after Resume.")
		else:
			world.set_management(true, "gear"))

## Per HUD pass. Closed, it only looks whether something can be learned, for the badge on the tab.
func update_view() -> void:
	BuildingInfo.pace = {"machines": world.sim.skills.machine_pace(), "alone": world.sim.skills.machine_pace(true)}
	world.skills_panel.refresh(world, world.management_open and world.hud.management_tab == "skills")

func skills_command(command: Dictionary) -> Dictionary:
	if world.guide_open:
		return {"ok": false, "reason": "Close the guide first."}
	var result: Dictionary = world._run_command(command)
	if result.get("ok", false):
		# Light feet changes how fast the hero walks.
		world.player.move_speed = world.strategy.movement_speed()
		world.sound.feedback("complete" if str(command.get("action", "")) == "learn" else "deposit")
		world._save_if_enabled()
	elif str(result.get("reason", "")) != "":
		# What the button could not know, such as "No room in storage."
		world.hud.toast.push(str(result["reason"]))
	world._update_hud()
	return result

## "Show" on a skill that opened a recipe: a machine that can use it, else the Build tab on that machine.
func show_recipe(perk_id: String) -> void:
	show_machine(machine_for(perk_id))

## Select a machine of this kind, or open Build on it when none stands.
func show_machine(kind: String) -> void:
	if kind == "":
		return
	for i in range(world.settlement.buildings.size()):
		var item: Dictionary = world.settlement.buildings[i]
		if item["kind"] == kind:
			world.set_management(false)
			world._facts_focus(Vector3(item["rect"].get_center().x, 0, item["rect"].get_center().y))
			world.selection = {"type": "building", "id": i}
			world._refresh_selection()
			return
	world.set_management(true, "build")
	world.strategy_panel.focus_building(kind)

## The machine of the first recipe a skill opens; one that stands already wins (Steel: Smelter or Lab).
func machine_for(perk_id: String) -> String:
	var content: Dictionary = world.config["content"]
	var kinds: Array = []
	for row in content["skills"]["perks"]:
		if row["id"] == perk_id:
			for recipe in row.get("recipes", []):
				for kind in content["buildings"]["buildings"]:
					if kind.get("recipes", []).has(recipe):
						kinds.append(str(kind["id"]))
	for kind in kinds:
		if world.settlement.buildings.any(func(b): return b["kind"] == kind):
			return kind
	return kinds[0] if not kinds.is_empty() else ""
