extends SceneTree
## Plays the first minutes like a person: real touch on the thumbstick, real button presses
## found by their caption. Captures a screenshot per step to screenshots/play/. Audit tool, not a gate.
const MAIN=preload("res://scenes/main.tscn")
const Save=preload("res://scripts/core/session_save.gd")
const PATH:="user://human-play.dat"
var world
var step:=0
func _initialize() -> void:
	call_deferred("_run")
func frames(k:int) -> void:
	for i in range(k):
		await process_frame
func shot(label:String) -> void:
	await frames(3)
	await RenderingServer.frame_post_draw
	step+=1
	var img:=root.get_texture().get_image()
	img.save_png("res://screenshots/play/%02d-%s.png" % [step,label])
	print("SHOT %02d %s | goal=%s | notice=%s" % [step,label,_txt(world.hud.objective_line),_notice()])
func _txt(c) -> String:
	return "" if c==null else str(c.text).replace("\n"," / ")
func _notice() -> String:
	return str(world.get("notice")) if world.get("notice")!=null else ""
func buttons(node:Node,out:Array) -> Array:
	if node is Button and node.is_visible_in_tree():
		out.append(node)
	for c in node.get_children():
		buttons(c,out)
	return out
func press(caption:String) -> bool:
	for b in buttons(root,[]):
		if _caption(b).to_lower().begins_with(caption.to_lower()) and not b.disabled:
			var r:Rect2=b.get_global_rect()
			_tap(r.get_center())
			await frames(4)
			print("PRESS '",b.text,"' at ",r.get_center())
			return true
	print("NO BUTTON ",caption," | ",buttons(root,[]).map(func(b): return _caption(b)+("(off)" if b.disabled else "")))
	return false
func _caption(b:Button) -> String:
	if b.text.strip_edges()!="": return b.text.strip_edges()
	for l in b.find_children("*","Label",true,false):
		if l.is_visible_in_tree() and str(l.text).strip_edges()!="": return str(l.text).strip_edges()
	return ""
func _tap(p:Vector2) -> void:
	var d:=InputEventMouseButton.new(); d.button_index=MOUSE_BUTTON_LEFT; d.pressed=true; d.position=p; d.global_position=p
	root.push_input(d)
	var u:=d.duplicate(); u.pressed=false
	root.push_input(u)
func walk_to(target:Vector3,limit:float=40.0) -> float:
	var stick=world.mobile.joystick if world.mobile.get("joystick")!=null else null
	var origin:Vector2=Vector2(110,root.get_visible_rect().size.y-170)
	if stick!=null: origin=stick.rest_center()
	var t:=InputEventScreenTouch.new(); t.index=0; t.pressed=true; t.position=origin
	root.push_input(t)
	var elapsed:=0.0
	while elapsed<limit:
		var delta:Vector3=target-world.player.global_position
		delta.y=0
		if delta.length()<1.2: break
		var dir:=Vector2(delta.x,delta.z).normalized()
		# Screen right/down relative to the camera yaw.
		var cam:Basis=world.camera.global_transform.basis
		var right:=Vector2(cam.x.x,cam.x.z).normalized()
		var fwd:=-Vector2(cam.z.x,cam.z.z).normalized()
		var screen:=Vector2(dir.dot(right),-dir.dot(fwd))
		var d:=InputEventScreenDrag.new(); d.index=0; d.position=origin+screen*60.0
		root.push_input(d)
		await frames(6)
		elapsed+=6.0/60.0
	var up:=InputEventScreenTouch.new(); up.index=0; up.pressed=false; up.position=origin
	root.push_input(up)
	await frames(2)
	return elapsed
func state_line() -> String:
	var jobs:={}
	for w in world.sim.workers:
		var j:String=w.requested_role
		jobs[j]=int(jobs.get(j,0))+1
	var sites:=[]
	for sid in world.sim.site_ids():
		var st=world.sim.sites[sid]
		sites.append("%s %d/%d" % [st.kind,st.work_done,st.work_total])
	return "day %s | stock %s | %d/%d | jobs %s | sites %s | built %s" % [world.sim.clock.day_index(),world.inventory.stock_snapshot(),world.inventory.stock_total(),world.inventory.storage_capacity,jobs,sites,world.settlement.buildings.map(func(b): return b["kind"])]
func place(tab:String,tile:String) -> bool:
	world.set_management(false)
	await frames(3)
	if not await press("Build"): return false
	await press(tab)
	if not await press(tile):
		world.set_management(false)
		return false
	await press("Suggested")
	await frames(5)
	var ok:=await press("✓ Place")
	if not ok:
		ok=await press("Plan build")
	await frames(5)
	if world.build_mode.active:
		print("  still in build mode: ",world.notice)
		await press("✕ Cancel")
	print("  placed ",tile,": ",world.notice)
	await press("People")
	await press("Balance")
	print("  ",world.notice)
	world.set_management(false)
	return ok
func goal_follow() -> void:
	# A person speeds the game up once the town runs itself.
	for i in range(2):
		var r:Rect2=world.hud.speed_button.get_global_rect()
		_tap(r.get_center())
		await frames(4)
	print("  speed ",world.hud.speed_button.text)
	var last:=""
	var same:=0
	for round in range(40):
		var goal:String=_txt(world.hud.objective_line)
		print("ROUND ",round," goal=",goal," | ",state_line())
		if goal!=last:
			last=goal; same=0
			await shot("goal-"+goal.get_slice("·",1).strip_edges().replace(" ","-").left(24))
		else:
			same+=1
		var g:=goal.to_lower()
		if g.contains("camp"): await place("Gather","Camp")
		elif g.contains("shelter"): await place("Homes","Shelter")
		elif g.contains("sawmill"): await place("Make","Sawmill")
		elif g.contains("house and a well") or g.contains("house"):
			if not world.settlement.has_building("house") and world.sim.site_ids().filter(func(i): return world.sim.sites[i].kind=="house").is_empty(): await place("Homes","House")
			if not world.settlement.has_building("well") and world.sim.site_ids().filter(func(i): return world.sim.sites[i].kind=="well").is_empty(): await place("Homes","Well")
		elif g.contains("east"):
			await walk_path(world.settlement.HQ+Vector3(26,0,0),30.0)
			print("  hero now ",world.sim.hero.position)
		else:
			if same==0: print("  (goal not automated: ",goal,")")
		await frames(60*20)
		if same>=6:
			await shot("stuck")
			print("STUCK on ",goal)
			await press("▸")
			await shot("stuck-card")
			break

## Steer along the town's paths the way a person walks around fences (waypoints from the worker path).
func walk_path(target:Vector3,limit:float=40.0) -> void:
	var points:Array=world.settlement.worker_path(world.sim.hero.position,target)
	if points.is_empty():
		points=[target]
	for p in points:
		await walk_to(p,limit)
func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://screenshots/play"))
	Save.clear(PATH)
	world=MAIN.instantiate()
	world.save_path=PATH
	root.size=Vector2i(540,960)
	root.add_child(world)
	world.autosave_enabled=false
	await frames(30)
	await shot("first-screen")
	for cap in ["Got it","Start","Close","OK","Begin","Let's go"]:
		if await press(cap): break
	await frames(20)
	await shot("after-intro")
	var hq:Vector3=world.player.global_position
	var wood:Dictionary={}
	for node in world.sim.resource_nodes:
		if node["kind"]=="wood" and (wood.is_empty() or (node["position"]-hq).length()<(wood["position"]-hq).length()):
			wood=node
	print("nearest wood ",wood, " dist ",(wood["position"]-hq).length())
	var took:=await walk_to(wood["position"])
	print("walk took %.1fs, hero at %s" % [took,world.player.global_position])
	await shot("at-wood")
	await frames(60*8)
	print("carry after 8s: ",world.sim.hero.get("carry") if world.sim.hero.get("carry")!=null else world.sim.hero)
	await shot("gathering")
	await walk_to(hq)
	await shot("back-at-hq")
	await press("Deposit")
	await frames(30)
	await shot("after-deposit")
	var scrap:Dictionary={}
	for node in world.sim.resource_nodes:
		if node["kind"]=="scrap" and (scrap.is_empty() or (node["position"]-hq).length()<(scrap["position"]-hq).length()):
			scrap=node
	await walk_to(scrap["position"])
	await frames(60*8)
	await shot("scrap")
	await walk_to(hq)
	await press("Deposit")
	await frames(20)
	await shot("opening-done")
	await press("People")
	await press("Balance")
	await shot("balanced")
	await press("Build")
	await shot("build")
	await press("Homes")
	await press("Shelter")
	await frames(10)
	await shot("shelter-picked")
	print("VISIBLE: ",buttons(root,[]).map(func(b): return _caption(b)))
	await press("Suggested")
	await frames(10)
	await shot("shelter-suggested")
	await press("✓ Place")
	await frames(10)
	await shot("house-placed")
	print("VISIBLE: ",buttons(root,[]).map(func(b): return _caption(b)))
	await press("People")
	await press("Balance")
	await press("People")
	await goal_follow()
	print("DONE")
	quit(0)
