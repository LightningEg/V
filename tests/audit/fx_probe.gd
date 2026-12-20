extends "res://tests/audit/human_play.gd"
## Probe: renders a finished-building burst and a worker drop-off label.
func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://screenshots/play"))
	Save.clear(PATH)
	world=MAIN.instantiate()
	world.save_path=PATH
	root.size=Vector2i(540,960)
	root.add_child(world)
	world.autosave_enabled=false
	await frames(20)
	var hq:Vector3=world.settlement.HQ
	world.celebrate_built({"kind":"shelter","point":hq+Vector3(-3,0,2)})
	world.field_feedback.show_value("+6 wood",hq+Vector3(1.5,0,1),Color("#b6e0a2"))
	await frames(8)
	await shot("fx-built")
	world.sim.inventory.storage_capacity=world.sim.inventory.stock_total()
	world._update_hud()
	await frames(5)
	world._storage_chip()
	await frames(20)
	await shot("fx-storage-chip")
	quit(0)
