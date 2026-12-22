extends RefCounted
## The world side of the Gear sheet (like world_skills.gd): makes it, runs its commands, and tells about items and
## guards. No rule lives here.
const GearPanel = preload("res://scripts/ui/gear_panel.gd")
var world
var panel

func _init(owner_world) -> void:
	world = owner_world

func setup() -> void:
	panel = GearPanel.new()
	panel.name = "GearPanel"
	world.gear_panel = panel
	world.add_child(panel)
	panel.command.connect(run)
	panel.open_trips.connect(func(): world.set_management(true, "trips"))

func update_view() -> void:
	panel.refresh(world.sim, world.management_open and world.hud.management_tab == "gear")

func run(command: Dictionary) -> Dictionary:
	if world.guide_open:
		return {"ok": false, "reason": "Close the guide first."}
	var result: Dictionary = world._run_command(command)
	if result.get("ok", false):
		world.player.move_speed = world.strategy.movement_speed()
		world.sound.feedback("complete" if str(command.get("action", "")) in ["buy", "repair", "hire"] else "deposit")
		world._save_if_enabled()
	elif str(result.get("reason", "")) != "":
		world.hud.toast.push(str(result["reason"]))
	panel._key = ""
	world._update_hud()
	return result
