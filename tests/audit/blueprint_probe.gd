extends "res://tests/audit/human_play.gd"
## Probe: renders Build › Production with locked cards offering their blueprints (guided start).
func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://screenshots/play"))
	Save.clear(PATH)
	world=MAIN.instantiate()
	world.save_path=PATH
	world.free_play=false
	root.size=Vector2i(540,960)
	root.add_child(world)
	world.autosave_enabled=false
	world.close_guide()
	await frames(20)
	# The desktop display profile can turn free play back on (it grants every blueprint): undo that here.
	world.set_free_play(false)
	for kind in world.settlement.blueprints.keys():
		if not kind in ["workshop","herb_garden"]:
			world.settlement.blueprints.erase(kind)
	world.sim.inventory.storage_capacity=400
	world.sim.inventory.receive_worker("planks",20)
	world.sim.inventory.receive_worker("scrap",30)
	world.set_management(true,"build")
	world._update_hud()
	await frames(5)
	for v in ["make","gather"]:
		if world.strategy_panel.has_method("_show_view"):
			world.strategy_panel._show_view(v)
		await frames(10)
		await shot("bp-"+v)
		for sc in world.find_children("*","ScrollContainer",true,false):
			if sc.is_visible_in_tree():
				sc.scroll_vertical=10000
		await frames(10)
		await shot("bp-"+v+"-low")
	quit(0)
