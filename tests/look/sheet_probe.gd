extends SceneTree
const MAIN=preload("res://scenes/main.tscn")
const Save=preload("res://scripts/core/session_save.gd")
func _initialize(): call_deferred("_run")
func _run():
	Save.clear("user://sheet-probe.dat")
	var world=MAIN.instantiate(); world.save_path="user://sheet-probe.dat"; root.add_child(world)
	world.autosave_enabled=false; world.close_guide(); root.size=Vector2i(540,960)
	world.set_management(true); world.hud.management_tab="faction"; world._update_hud()
	for i in range(8): await process_frame
	for i in range(30):
		world._update_hud()
		await process_frame
	var s=world.management_sheet
	var v=s.views.get(s.active_view)
	print("ACTIVE ",s.content.size," ",s.active_view," paused=",world.paused_game," view_vis=",v.visible if v else null," size=",v.size if v else null," hint_vis=",s.empty_hint.visible," text=",s.empty_hint.text)
	for c in s.content.get_children(): print("CHILD ",c.name," ",c.get_class()," vis=",c.visible," size=",c.size," flags=",c.size_flags_vertical)
	quit()
