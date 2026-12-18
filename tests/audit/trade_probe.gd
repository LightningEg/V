extends "res://tests/audit/human_play.gd"
## Probe: what a player sees on the way to and at the first village stall.
func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://screenshots/play"))
	Save.clear(PATH)
	world=MAIN.instantiate()
	world.save_path=PATH
	root.size=Vector2i(540,960)
	root.add_child(world)
	world.autosave_enabled=false
	await frames(20)
	var n=world.sim.neighbors
	var first:String=str(n.order[0])
	var post:Vector3=n.post(first)
	print("first village ",first," post ",post," section ",n.places[first]["section"])
	await press("Map")
	await frames(20)
	await shot("trade-map")
	await press("Map")
	world.place_hero(post+Vector3(0,0.8,2.5))
	await frames(10)
	await walk_to(post,8.0)
	await frames(30)
	await shot("trade-at-stall")
	print("context: ",world.interaction," found ",n.found(first)," at_post ",n.at_post())
	await press("Trade")
	await frames(20)
	await shot("trade-sheet")
	print("VISIBLE: ",buttons(root,[]).map(func(b): return _caption(b)))
	var sold:=false
	for cap in ["Sell","Sell 1","Sell 5"]:
		if await press(cap):
			sold=true
			break
	await frames(10)
	await shot("trade-sold")
	print("trades ",n.trades," notice ",world.notice," goal ",_txt(world.hud.objective_line))
	quit(0)
