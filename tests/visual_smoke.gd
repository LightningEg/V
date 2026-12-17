extends SceneTree
const MAIN=preload("res://scenes/main.tscn")
const World=preload("res://scripts/world/bootstrap_world.gd")
const Save=preload("res://scripts/core/session_save.gd")
const Bot=preload("res://scripts/tools/reference_bot.gd")
const SafeArea=preload("res://scripts/ui/safe_area.gd")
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
		check(world.camera.projection==Camera3D.PROJECTION_PERSPECTIVE and is_equal_approx(world.camera.fov,38.0) and not world.overview.active,"follow camera is the master 6.11 perspective view (FOV 38) "+tag)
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
		check(inside(world.guide.next_action) and inside(world.guide.context),"next step and map note fit portrait "+tag)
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
	await _midgame()
	Save.clear(SMOKE_SAVE)
	print("Visual portrait smoke: ",n-fail,"/",n)
	quit(0 if fail==0 else 1)

## Stage 0: the same glass checks at minute 20 and minute 60 of a game the reference bot plays
## (fixed seed, auto jobs off as on a new Relaxed game). Views are rebuilt through save -> load.
func _midgame() -> void:
	root.size=Vector2i(540,960)
	var world:=MAIN.instantiate() as World
	world.save_path=SMOKE_SAVE
	root.add_child(world)
	world.autosave_enabled=false
	world.close_guide()
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.sim.autostaff.set_enabled(false)
	var bot:=Bot.new()
	var done:=0.0
	for minute in [20.0,60.0]:
		var steps:=int((minute-done)*60.0/world.sim.fixed_step)
		for i in range(steps):
			bot.act(world.sim)
			world.sim.step()
			if i%50==0:
				world._apply_sim_events()
		world._apply_sim_events()
		done=minute
		check(world.save_checkpoint(SMOKE_SAVE) and world.load_checkpoint(SMOKE_SAVE),"minute %d save reloads" % int(minute))
		if world.paused_game:
			world.toggle_pause()
		world.set_physics_process(false)
		world.player.set_physics_process(false)
		world.set_management(false)
		world.player.reset_position()
		world._update_camera()
		world._update_hud()
		await wait_layout()
		var tag:="minute%d" % int(minute)
		print("STATE %s tier=%s people=%d buildings=%d" % [tag,world.sim.housing.settlement_tier,world.sim.workers.size(),world.settlement.buildings.size()])
		check(world.hud.top_panel.size.y<=190.0 and inside(world.hud.top_panel) and inside(world.hud.tabs),"the HUD is at most 190 px and on screen at %s (%d px)" % [tag,int(world.hud.top_panel.size.y)])
		check(not world.hud.objective_line.text.contains("\n") and world.hud.objective_line.size.y<=40.0,"the goal row is one line at %s (%s)" % [tag,world.hud.objective_line.text.c_escape()])
		var words:=_world_words(world)
		check(words.is_empty(),"no text floats over the world at %s: %s" % [tag,words])
		capture(tag+"-540x960")
		world.hud.menu_button.pressed.emit()
		await wait_layout()
		var menu_ok:=world.hud.menu.visible and world.hud.menu.size.x>=200.0 and inside(world.hud.menu)
		for key in world.hud.menu_buttons:
			var b: Button=world.hud.menu_buttons[key]
			menu_ok=menu_ok and b.size.x>=ThemeDB.fallback_font.get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x
		check(menu_ok,"the menu shows every caption at %s (%d px wide)" % [tag,int(world.hud.menu.size.x)])
		capture(tag+"-menu-540x960")
		world.hud.close_menu()
		# Out in the field: the minimap shows and stays clear of the joystick ring and the pill slot.
		world.place_hero(Vector3(-9.65,0.8,3.2))
		world._update_camera()
		world._update_hud()
		await wait_layout()
		var map_rect:=world.mini_navigation.get_global_rect()
		var m:=SafeArea.margins(root)
		var vh:=root.get_visible_rect().size.y
		var ring_top: float=vh-96.0-m.w-world.mobile.joystick.bottom_inset-world.mobile.joystick.RADIUS
		var pill_top: float=vh+world.hud.interaction_pill.offset_top
		check(world.mini_navigation.visible and inside(world.mini_navigation) and map_rect.end.y<=ring_top and map_rect.end.y<=pill_top and map_rect.position.y>=world.hud.top_panel.get_global_rect().end.y,"the minimap clears the joystick, the pill and the top bar at %s (%s)" % [tag,map_rect])
		check(_world_words(world).is_empty(),"no text floats over the field at %s" % tag)
		capture(tag+"-field-540x960")
		world.player.reset_position()
		world._update_camera()
	world.queue_free()
	await process_frame

func _world_words(world: Node) -> Array:
	var out: Array=[]
	var letters:=RegEx.create_from_string("[A-Za-z]")
	for node in world.find_children("*","Label3D",true,false):
		var l:=node as Label3D
		if l.is_visible_in_tree() and letters.search(l.text)!=null and l.modulate.a>0.01:
			out.append("%s=%s" % [world.get_path_to(l),l.text.c_escape()])
	return out
