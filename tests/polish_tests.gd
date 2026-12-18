extends SceneTree
const MAIN=preload("res://scenes/main.tscn")
const World=preload("res://scripts/world/bootstrap_world.gd")
const Save=preload("res://scripts/core/session_save.gd")
var n:=0
var fail:=0
func _initialize() -> void:
	call_deferred("_run")
func check(ok: bool,label: String) -> void:
	n+=1
	if ok:
		print("PASS: ",label)
	else:
		fail+=1
		printerr("FAIL: ",label)
func _run() -> void:
	var w:=MAIN.instantiate() as World
	root.add_child(w)
	w.set_physics_process(false)
	w.player.set_physics_process(false)
	await process_frame
	check(w.boot_ok,"polished world boots")
	check(w.has_node("TerrainDetails/RegionGroundPatches") and w.has_node("SupplyStackDetails"),"batched terrain and original supply detail")
	check(w.player.player_locator.no_depth_test and w.player.player_locator.visible,"player remains locatable through scenery")
	var snapshot:=Save.capture(w)
	check(w.field_feedback.labels.size()==10 and w.route_markers.size()==6,"bounded reusable visual pools")
	w.field_feedback.show_value("test",w.player.position,Color.WHITE)
	check(Save.capture(w)==snapshot,"feedback cannot mutate saved game")
	for i in range(24):
		w.field_feedback.show_value(str(i),w.player.position,Color.WHITE)
	check(w.field_feedback.get_child_count()==10,"bursts reuse fixed labels")
	w.field_feedback.tick(1.0)
	check(w.field_feedback.labels.all(func(l):return not l.visible),"floating numbers expire")
	check(w.open_guide(true) and w.guide.recommended=="wood","opening recommends first missing delivery")
	check(w.guide.next_action.text.contains("wood") and not w.map_layer.visible,"next step named (no walk button), the Map layer hidden in guide")
	w.close_guide()
	# Owner, 2026-12-17: only Retreat in a fight walks the hero; its breadcrumbs still show and clear.
	w.place_hero(Vector3(10,0.8,-10))
	check(w.begin_encounter() and w.start_guided_return(),"retreat walk starts")
	w._update_hud()
	check(w.route_markers.any(func(m):return m.visible),"route breadcrumb visible")
	w._cancel_walk("test")
	w._update_hud()
	check(w.route_markers.all(func(m):return not m.visible),"cancel clears route breadcrumbs")
	w.place_hero(Vector3(-9.65,0.8,3.2))
	w._update_gather(0.3)
	w._update_hud()
	check(w.hud.activity_bar.visible and w.hud.activity_bar.value>0.0,"gather progress reflects cadence")
	var before:=w.inventory.cargo_total()
	check(w.gather_once()>0 and w.inventory.cargo_total()>before and w._gain_label.text.contains("WOOD"),"gain text reports real acquired kind")
	for i in range(3):
		w.gather_once()
	w.guide.refresh(w)
	check(w.inventory.cargo_snapshot()["wood"]>=12 and w.guide.recommended=="scrap","guide counts wood already carried")
	w.place_hero(Vector3(11.35,0.8,0.2))
	for i in range(12):
		if w.inventory.cargo_total()>=w.inventory.cargo_capacity:
			break
		w.gather_once()
	w.guide.refresh(w)
	check(w.inventory.cargo_total()==20 and w.guide.recommended=="hq","full bag recommends deposit, not more gathering")
	w.player.reset_position()
	var cargo:=w.inventory.cargo_total()
	w.deposit_and_recover()
	check(w.inventory.cargo_total()==0 and w.field_feedback.labels.any(func(l):return l.visible and l.text=="+%d STORED" % cargo),"deposit feedback reports actual transfer")
	w.place_hero(Vector3(10,0.8,-10))
	check(w.begin_encounter(),"combat still explicitly opt-in")
	w.auto_melee=false
	w._update_hud()
	w.mobile._touches[20]=w.mobile.attack_button
	w.mobile._touches[21]=w.mobile.attack_button
	w.touch_attack=true
	check(w.mobile.cancel_touch(20) and w.touch_attack,"cancel one attack finger preserves other hold")
	check(w.mobile.cancel_touch(21) and not w.touch_attack,"cancel last attack finger clears hold")
	w.hp=21
	check(w.take_damage(12),"damage accepted")
	check(w.field_feedback.labels.any(func(l):return l.visible and l.text=="-1 HP"),"stop-loss feedback reports applied damage, not nominal damage")
	check(not w.encounter_active and w.in_safe_zone(),"emergency retreat unchanged")
	check(w.sound.voices.size()==w.sound.clips.size(),"independent bounded sound voices")
	w.sound.enabled=false
	check(not w.sound.enabled,"mute applies to all feedback")
	check(w.inventory.stock_total()<=w.inventory.storage_capacity,"polish preserves capacity")
	w.queue_free()
	await process_frame
	print("Demo polish: ",n-fail,"/",n)
	quit(0 if fail==0 else 1)
