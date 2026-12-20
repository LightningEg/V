extends SceneTree
const MAIN=preload("res://scenes/main.tscn")
const World=preload("res://scripts/world/bootstrap_world.gd")
const Save=preload("res://scripts/core/session_save.gd")
const Bot=preload("res://scripts/tools/reference_bot.gd")
const SafeArea=preload("res://scripts/ui/safe_area.gd")
const Valley=preload("res://scripts/core/valley.gd")
const Hubs=preload("res://scripts/sim/sim_hubs.gd")
const TownLook=preload("res://scripts/view/look/town_look.gd")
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
		check(not world.map_layer.visible,"the Map layer stays hidden in the follow view "+tag)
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
		world.hud.management_tab="routes"
		world._update_hud()
		await wait_layout()
		check(inside(world.routes_panel.panel),"trade routes panel fits "+tag)
		if dims==Vector2i(540,960):
			capture("routes-"+tag)
		world.hud.management_tab="gear"
		world._update_hud()
		await wait_layout()
		check(inside(world.strategy_panel.gear_panel),"gear panel within portrait "+tag)
		world.set_management(false)
		world.hud.tab_buttons["valley"].pressed.emit()
		world._update_hud()
		await wait_layout()
		check(world.overview.active and world.map_layer.visible and inside(world.map_layer.legend), "the Map opens the overview with its legend on screen "+tag)
		if dims==Vector2i(540,960):
			capture("map-"+tag)
		world.hud.tab_buttons["valley"].pressed.emit()
		check(not world.overview.active, "tapping Map again returns to the hero "+tag)
		world.set_management(true)
		if dims==Vector2i(540,960):
			world.hud.menu_button.pressed.emit()
			await wait_layout()
			capture("menu-"+tag)
			world.hud.close_menu()
		world.hud.management_tab="cache"
		world._update_hud()
		await wait_layout()
		check(inside(world.hud.cache_panel),"cache panel within portrait "+tag)
		world.hud.management_tab="auto"
		world._update_hud()
		await wait_layout()
		check(inside(world.autonomy_panel.panel),"automation panel fits "+tag)
		if dims==Vector2i(540,960):
			capture("automation-"+tag)
		world.set_management(false)
		check(world.open_guide(),"guide opens "+tag)
		await wait_layout()
		check(inside(world.guide.panel),"guide fits "+tag)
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
	check(world.hud.activity_bar.visible and inside(world.hud.activity_bar),"gather progress bar fits HUD")
	capture("forest-540x960")
	# Stage 2 (one combat): the nest card, then a clearing the hero leads (no raids, no Risk tab).
	var nest: Dictionary = world.sim.nests.nests[0]
	world.sim.settlement.revealed[nest["section"]] = true
	# The fixture reveals the section directly (no "revealed" event), so lift its mist cover too.
	world._refresh_fog()
	world.combat.refresh_nest_views()
	world.place_hero(nest["center"] + Vector3(0,0.8,3))
	world._update_camera()
	world.selection = {"type":"nest","id":int(nest["id"])}
	world._refresh_selection()
	world._update_hud()
	await wait_layout()
	capture("nest-540x960")
	var led: bool = world.combat.lead(int(nest["id"]), 0)
	check(led,"visual fixture leads a clearing")
	world.selection = {}
	world._refresh_selection()
	world._update_hud()
	await wait_layout()
	check(inside(world.mobile.return_button) and inside(world.mobile.auto_button),"clearing controls fit portrait")
	check(world.hud.objective_line.visible and world.hud.objective_line.size.y>=16.0 and world.hud.objective_line.text.begins_with("Clearing"),"clearing goal rendered with readable height")
	capture("active-clearing-540x960")
	world.display_profile.choose("battery",world,"",false)
	await wait_layout()
	check(not world.get_node("Sun").shadow_enabled,"battery display shadow setting rendered")
	capture("battery-clearing-540x960")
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
	world.free_play=false  # these checks cover the guided start (goal row, Ambitions board)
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
		var cut:=[]
		for key in world.hud.menu_buttons:
			var b: Button=world.hud.menu_buttons[key]
			# Stage 2: a hidden entry (More on Relaxed in R1, or Start over when More holds it) has no caption to show.
			if not b.visible:
				continue
			if b.size.x<ThemeDB.fallback_font.get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x:
				cut.append(b.text)
		menu_ok=menu_ok and cut.is_empty()
		check(menu_ok,"the menu shows every caption at %s (%d px wide; cut %s)" % [tag,int(world.hud.menu.size.x),str(cut)])
		capture(tag+"-menu-540x960")
		world.hud.close_menu()
		# Out in the field (Stage 2: no minimap; the Map is the overview).
		world.place_hero(Vector3(-9.65,0.8,3.2))
		world._update_camera()
		world._update_hud()
		await wait_layout()
		check(_world_words(world).is_empty(),"no text floats over the field at %s" % tag)
		capture(tag+"-field-540x960")
		world.player.reset_position()
		world._update_camera()
	await _stage3(world)
	world.queue_free()
	await process_frame

## Stage 3 looks on the minute-60 town: the goal card with Ambitions, the dawn card (one line and
## opened), a "Why?" chain on a station card, an L2 house up close at dusk (lit windows), cobble paving,
## the Map with hub rings and a section card.
func _stage3(world) -> void:
	root.size=Vector2i(540,960)
	world.set_management(false)
	world.hud.dawn_card.dismiss()
	world.player.reset_position()
	world._update_camera()
	world.selection={}
	world._refresh_selection()
	world.hud.goal_requested.emit()
	world._update_hud()
	await wait_layout()
	var goal: Dictionary=world._card_model()
	check(world.selection_card.visible and inside(world.selection_card) and (goal.get("lines",[]) as Array).has("AMBITIONS (pick any)"),"the goal card shows the Ambitions board on screen")
	capture("s3-goal-ambitions-540x960")
	world.selection={}
	world._refresh_selection()
	# The dawn card: the day's real card when there is one.
	var dawn: Dictionary=world.rhythm.last_card if not world.rhythm.last_card.is_empty() else {"line":"Yesterday: a quiet day","details":["People: %d" % world.sim.workers.size()]}
	world.hud.dawn_card.show_card(dawn)
	world.hud.position_tabs()
	await wait_layout()
	var card: Control=world.hud.dawn_card
	check(card.visible and inside(card) and card.get_global_rect().position.y>=world.hud.top_panel.get_global_rect().end.y-1.0,"the dawn card sits on screen under the top bar")
	capture("s3-dawn-card-540x960")
	world.hud.dawn_card.toggle()
	world.hud.position_tabs()
	await wait_layout()
	check(world.hud.dawn_card.expanded and inside(card),"the opened dawn card fits the screen")
	capture("s3-dawn-card-open-540x960")
	world.hud.dawn_card.dismiss()
	# A "Why?" chain on a station card.
	var station_index:=-1
	for i in range(world.settlement.buildings.size()):
		var b: Dictionary=world.settlement.buildings[i]
		if station_index<0 and world.sim.stations.has(world.sim.station_id(str(b["kind"]),b["anchor"])):
			station_index=i
	check(station_index>=0,"the minute-60 town has a station for the Why? chain")
	if station_index>=0:
		world.selection={"type":"building","id":station_index}
		world._refresh_selection()
		world._card_action("why")
		world._update_hud()
		await wait_layout()
		check(world.why_open() and world.selection_card.visible and inside(world.selection_card),"the Why? chain opens on the station card and fits the screen")
		capture("s3-why-chain-540x960")
		world._card_action("why")
		world.selection={}
		world._refresh_selection()
	# An L2 house up close at dusk, then cobble paving.
	var house_index:=-1
	for i in range(world.settlement.buildings.size()):
		if house_index<0 and str(world.settlement.buildings[i]["kind"])=="house":
			house_index=i
	check(house_index>=0,"the minute-60 town has a house")
	if house_index>=0:
		var house: Dictionary=world.settlement.buildings[house_index]
		var old_level:=int(house.get("level",1))
		house["level"]=2
		world._rebuild_buildings()
		var clock=world.sim.clock
		var ticks:=int(clock.ticks)
		clock.ticks=clock.day_index()*clock.ticks_per_day+clock.daylight_ticks+30
		world._update_daylight()
		var center: Vector3=(house["rect"] as Rect2).get_center().x*Vector3.RIGHT+(house["rect"] as Rect2).get_center().y*Vector3.BACK
		world.place_hero(center+Vector3(1.5,0.8,4.5))
		world._update_camera()
		world._update_hud()
		await wait_layout()
		var hero_point:Vector2=world.camera.unproject_position(world.player.player_locator.global_position)
		check(TownLook.window_material().emission_energy_multiplier>0.5 and hero_point.y>world.hud.top_panel.get_global_rect().end.y and hero_point.y<root.get_visible_rect().end.y-120.0,"an L2 house at dusk: windows lit, the hero in the playfield")
		capture("s3-house-l2-dusk-540x960")
		clock.ticks=ticks
		world._update_daylight()
		var paved: Array=[]
		for dx in range(-3,4):
			for dy in range(-1,3):
				var c: Vector2i=world.settlement.cell_at(Vector3(center.x+dx*2.0,0.0,(house["rect"] as Rect2).end.y+1.0+dy*2.0))
				if world.settlement.valid_cell(c) and world.settlement.building_at(c)<0 and not world.settlement.paved.has(c):
					paved.append(c)
					world.settlement.paved[c]=true
		world._refresh_path_tiles()
		world._update_hud()
		await wait_layout()
		check(not paved.is_empty(),"cobble fixture: %d paved cells by the house" % paved.size())
		capture("s3-paving-540x960")
		for c in paved:
			world.settlement.paved.erase(c)
		world._refresh_path_tiles()
		house["level"]=old_level
		world._rebuild_buildings()
		world.player.reset_position()
		world._update_camera()
	# The Map with hub rings, then a section card.
	world.hud.tab_buttons["valley"].pressed.emit()
	world._update_hud()
	await wait_layout()
	check(world.overview.active and world.map_layer.visible and Hubs.hub_ids(world.sim).size()>=1,"the Map shows the hubs (%s)" % str(Hubs.hub_ids(world.sim)))
	capture("s3-map-hubs-540x960")
	var target:=Vector2i(-99,-99)
	# A claimable section (next to owned land) when there is one, else any revealed unowned section.
	for pass_no in range(2):
		for s in Valley.all_sections():
			var next_to:=false
			for d in [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]:
				next_to=next_to or world.settlement.owned.has(s+d)
			if target.x==-99 and world.settlement.is_revealed(s) and not world.settlement.owned.has(s) and (next_to or pass_no==1):
				target=s
	check(target.x!=-99,"a revealed, unowned section for the section card (%s)" % str(target))
	if target.x!=-99:
		world.selection={"type":"section","id":target,"round_trip":Hubs.round_trip(world.sim,Valley.section_center(target))}
		world._refresh_selection()
		world._update_hud()
		await wait_layout()
		check(world.selection_card.visible and inside(world.selection_card),"the section card fits the screen")
		capture("s3-section-card-540x960")
		world.selection={}
		world._refresh_selection()
	world.hud.tab_buttons["valley"].pressed.emit()
	world._update_hud()
	await wait_layout()

func _world_words(world: Node) -> Array:
	var out: Array=[]
	var letters:=RegEx.create_from_string("[A-Za-z]")
	for node in world.find_children("*","Label3D",true,false):
		var l:=node as Label3D
		if l.is_visible_in_tree() and letters.search(l.text)!=null and l.modulate.a>0.01:
			out.append("%s=%s" % [world.get_path_to(l),l.text.c_escape()])
	return out
