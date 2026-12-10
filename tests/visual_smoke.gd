extends SceneTree
const MAIN=preload("res://scenes/main.tscn")
const World=preload("res://scripts/world/bootstrap_world.gd")
const Save=preload("res://scripts/core/session_save.gd")
## Sandboxed save so results never depend on (or overwrite) a real player's session on this machine.
const SMOKE_SAVE:="user://visual-smoke-session.dat"
var n:=0
var fail:=0
func _initialize() -> void:
	call_deferred("_run")
func check(ok: bool,caption: String) -> void:
	n+=1
	if ok:
		print("PASS: ",caption)
	else:
		fail+=1
		printerr("FAIL: ",caption)
func wait_layout() -> void:
	for i in range(5):
		await process_frame
	await RenderingServer.frame_post_draw
func inside(control: Control) -> bool:
	var bounds:=root.get_visible_rect()
	return bounds.grow(1.0).encloses(control.get_global_rect())
func capture(label: String) -> void:
	var image:=root.get_texture().get_image()
	check(image!=null and not image.is_empty() and image.save_png("res://screenshots/"+label+".png")==OK,"rendered "+label)
	if label in ["hq-540x960","field-guide-540x960","people-540x960","card-540x960","facts-numbers-540x960","facts-storage-540x960","build-540x960","active-raid-540x960","automation-540x960","forest-540x960","nest-540x960"] and image!=null and not image.is_empty():
		var preview:=image.duplicate() as Image
		preview.resize(360,640,Image.INTERPOLATE_LANCZOS)
		print("PREVIEW ",label," ",Marshalls.raw_to_base64(preview.save_jpg_to_buffer(0.72)))
func _run() -> void:
	Save.clear(SMOKE_SAVE)
	var world:=MAIN.instantiate() as World
	world.save_path=SMOKE_SAVE
	root.add_child(world)
	world.autosave_enabled=false
	# A fresh session opens the intro guide; close it so panel captures show the panels.
	world.close_guide()
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	for dims in [Vector2i(540,960),Vector2i(450,1000),Vector2i(480,800)]:
		root.size=dims
		world.set_management(false)
		world._update_hud()
		await wait_layout()
		var tag: String="%dx%d" % [dims.x,dims.y]
		check(inside(world.hud.top_panel) and inside(world.hud.tabs),"HQ HUD and bottom bar within portrait "+tag)
		check(not world.mini_navigation.visible,"map inset does not clutter HQ "+tag)
		check(world.hud.objective_line.visible and world.hud.objective_line.size.y>=16.0 and not world.hud.objective_line.text.is_empty(),"opening objective has readable height "+tag)
		var locator_point:=world.camera.unproject_position(world.player.player_locator.global_position)
		check(locator_point.y>world.hud.top_panel.get_global_rect().end.y and locator_point.y<root.get_visible_rect().end.y-120.0,"player locator remains in playfield "+tag)
		if dims==Vector2i(540,960):
			print("HUD HEIGHT 540x960: ",world.hud.top_panel.size.y)
			check(world.hud.top_panel.size.y<=190.0,"the HUD is at most 190 px tall at 540x960 (%d px)" % int(world.hud.top_panel.size.y))
		if dims==Vector2i(540,960):
			for percent in [115,130]:
				world.display_profile.choose_text(percent,"",false)
				world.apply_text_size()
				await wait_layout()
				print("HUD HEIGHT at text %d%%: %d" % [percent,int(world.hud.top_panel.size.y)])
				check(world.hud.top_panel.size.y<=190.0,"the HUD is at most 190 px tall at text %d%% (%d px)" % [percent,int(world.hud.top_panel.size.y)])
			world.display_profile.choose_text(100,"",false)
			world.apply_text_size()
			await wait_layout()
		capture("hq-"+tag)
		world.set_management(true)
		world.hud.management_tab="faction"
		world._update_hud()
		await wait_layout()
		check(inside(world.hud.tabs) and inside(world.faction_panel.panel) and world.faction_panel.panel.get_global_rect().end.y <= world.hud.tabs.get_global_rect().position.y,"faction tab and panel fit "+tag)
		if dims==Vector2i(540,960):
			capture("people-"+tag)
		# M2-09: Facts on Numbers and on Storage fit the sheet.
		for facts_mode in [0,1]:
			world.facts_panel.set_mode(facts_mode)
			world.hud.management_tab="facts"
			world._update_hud()
			await wait_layout()
			check(world.facts_panel.panel.visible and inside(world.management_sheet.frame),"Facts %s fits the sheet %s" % [["Numbers","Storage"][facts_mode],tag])
			if dims==Vector2i(540,960):
				capture("facts-%s-%s" % [["numbers","storage"][facts_mode],tag])
		world.facts_panel.set_mode(0)
		world.hud.management_tab="build"
		world._update_hud()
		await wait_layout()
		check(inside(world.strategy_panel.build_panel),"build panel within portrait "+tag)
		if dims==Vector2i(540,960):
			capture("build-"+tag)
		world.strategy_panel._show_view("land")
		world._update_hud()
		await wait_layout()
		check(inside(world.strategy_panel.build_panel),"build land view within portrait "+tag)
		if dims==Vector2i(540,960):
			capture("build-land-"+tag)
		world.strategy_panel._show_view("buildings")
		world.hud.management_tab="chains"
		world.chains_panel.select("tools")
		world._update_hud()
		await wait_layout()
		check(inside(world.hud.tabs) and inside(world.chains_panel.panel),"chains tab and panel fit "+tag)
		if dims==Vector2i(540,960):
			capture("chains-"+tag)
		world.hud.management_tab="routes"
		if dims==Vector2i(540,960) and world.sim.neighbors.routes.is_empty():
			# M4-05: a Trading post, an opened village and a route, so the capture shows a route card and the builder.
			world.sim.inventory.storage_capacity=400
			for good in ["wood","scrap","planks"]:
				world.sim.inventory.receive_worker(good,40,world.sim.inventory.HQ_ID)
			var post_cell:=Vector2i(-1,-1)
			for x in range(4,26):
				for y in range(4,26):
					if post_cell.x<0 and world.sim.settlement.preview("trading_post",Vector2i(x,y),false,[])["ok"]:
						post_cell=Vector2i(x,y)
			world.settlement.place("trading_post",post_cell,false,[])
			world.sim.settlement.revealed[world.sim.neighbors.places["ashforge"]["section"]]=true
			world.sim.neighbors._opened["ashforge"]=true
			world.sim.apply({"cmd":"jobs","action":"trade_route","op":"new","stops":[{"village":"ashforge","load":[{"good":"metal","up_to":12}],"unload":[{"good":"scrap","keep":10}]}],"trader":0})
			world.routes_panel.new_button.pressed.emit()
		world._update_hud()
		await wait_layout()
		check(inside(world.routes_panel.panel),"trade routes panel fits "+tag)
		if dims==Vector2i(540,960):
			capture("routes-"+tag)
		world.hud.management_tab="groups"
		world._update_hud()
		await wait_layout()
		check(inside(world.groups_panel.panel),"guard groups panel fits "+tag)
		if dims==Vector2i(540,960):
			world._groups_command({"cmd":"faction","action":"guard","id":0,"value":"HQ watch"})
			await wait_layout()
			capture("groups-"+tag)
			world._groups_command({"cmd":"faction","action":"assign","id":0,"value":"unassigned"})
			world.groups_panel.message.text=""
		world.hud.management_tab="gear"
		world._update_hud()
		await wait_layout()
		check(inside(world.strategy_panel.gear_panel),"gear panel within portrait "+tag)
		world.hud.tab_buttons["valley"].pressed.emit()
		await wait_layout()
		check(inside(world.valley_panel) and world.valley_panel.visible, "Valley panel fits "+tag)
		if dims==Vector2i(540,960):
			capture("valley-"+tag)
			world.hud.menu_button.pressed.emit()
			await wait_layout()
			capture("menu-"+tag)
			world.hud.close_menu()
		world.hud.management_tab="cache"
		world._update_hud()
		await wait_layout()
		check(inside(world.hud.cache_panel),"cache panel within portrait "+tag)
		world.hud.management_tab="risk"
		world._update_hud()
		await wait_layout()
		check(inside(world.risk_panel.panel),"risk panel within portrait "+tag)
		if dims==Vector2i(540,960):
			capture("risk-"+tag)
		world.hud.management_tab="auto"
		world._update_hud()
		await wait_layout()
		check(inside(world.autonomy_panel.panel),"automation panel fits "+tag)
		if dims==Vector2i(540,960):
			capture("automation-"+tag)
		world.set_management(false)
		check(world.open_guide(),"guide opens "+tag)
		await wait_layout()
		check(inside(world.guide.panel) and world.guide.map.get_global_rect().size.x>200.0,"map and guide fit "+tag)
		check(inside(world.guide.next_action) and inside(world.guide.next_button),"recommended route fits portrait "+tag)
		if dims==Vector2i(540,960):
			capture("field-guide-"+tag)
		world.close_guide()
	root.size=Vector2i(540,960)
	world.place_hero(Vector3(-9.65,0.8,3.2))
	world._update_camera()
	world._update_gather(0.3)
	world._update_hud()
	await wait_layout()
	check(world.hud.interaction_line.visible and world.hud.interaction_line.size.y>=16.0 and world.hud.interaction_line.text.contains("AUTO-GATHER"),"gather instruction rendered with readable height")
	check(world.mini_navigation.visible and inside(world.mini_navigation),"live navigation fits field view")
	check(world.hud.activity_bar.visible and inside(world.hud.activity_bar),"gather progress bar fits HUD")
	capture("forest-540x960")
	world.place_hero(Vector3(10,0.8,-10))
	world._update_camera()
	world._update_hud()
	await wait_layout()
	capture("nest-540x960")
	world.player.reset_position()
	world._update_camera()
	world.nest_cleared=true
	world.settlement.owned[Vector2i(0,1)]=true
	world.set_management(true)
	world.hud.management_tab="risk"
	world._update_hud()
	await wait_layout()
	check(world.risk_command("raid",0),"risk confirmation opens from HQ")
	await wait_layout()
	var confirmation: ConfirmationDialog=null
	for node in world.get_children():
		if node is ConfirmationDialog and node.visible:
			confirmation=node
	check(confirmation!=null and confirmation.size.x<=root.get_visible_rect().size.x and confirmation.size.y<=root.get_visible_rect().size.y,"risk confirmation fits portrait")
	capture("risk-confirmation-540x960")
	if confirmation!=null:
		confirmation.hide()
		confirmation.queue_free()
	var wave_started:=world.start_raid(0)
	check(wave_started,"visual fixture accepts wave")
	world.place_hero(Vector3(0,0.8,-7.5))
	world._update_camera()
	for i in range(75):
		if wave_started and world.risk.is_active():
			world._tick_risk(0.1)
	world._update_hud()
	await wait_layout()
	check(inside(world.mobile.return_button) and inside(world.mobile.auto_button),"active raid controls fit portrait")
	check(world.hud.objective_line.visible and world.hud.objective_line.size.y>=16.0 and world.hud.objective_line.text.begins_with("RAID"),"raid instruction rendered with readable height")
	check(not world.mini_navigation.visible,"combat view prioritizes actions")
	capture("active-raid-540x960")
	world.display_profile.choose("battery",world,"",false)
	await wait_layout()
	check(not world.get_node("Sun").shadow_enabled,"battery display shadow setting rendered")
	capture("battery-raid-540x960")
	world.display_profile.choose("detail",world,"",false)
	await wait_layout()
	check(world.get_node("Sun").shadow_enabled,"detail setting restores shadows")
	# M2-07: the building card (recipe icons, bars, steppers, upgrade) fits the portrait screen.
	root.size=Vector2i(540,960)
	world.set_management(false)
	world.sim.inventory.storage_capacity=400
	for good in ["wood","scrap","planks"]:
		world.sim.inventory.receive_worker(good,40)
	var card_cell:=Vector2i(-1,-1)
	for x in range(8,16):
		for y in range(8,16):
			if card_cell.x<0 and world.sim.settlement.preview("sawmill",Vector2i(x,y),false,[])["ok"]:
				card_cell=Vector2i(x,y)
	world.settlement.place("sawmill",card_cell,false,[])
	world.sim.sync_stations()
	world._rebuild_buildings()
	world.selection={"type":"building","id":world.settlement.building_at(card_cell)}
	world._refresh_selection()
	world._update_hud()
	await wait_layout()
	check(world.selection_card.visible and inside(world.selection_card),"the building card fits the 540x960 screen")
	capture("card-540x960")
	world.selection={}
	world._refresh_selection()
	# Record desktop rendering workload; these are not Android benchmarks.
	print("RENDER WORKLOAD draw_calls=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," objects=",Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)," primitives=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	world.queue_free()
	await process_frame
	Save.clear(SMOKE_SAVE)
	print("Visual portrait smoke: ",n-fail,"/",n)
	quit(0 if fail==0 else 1)
