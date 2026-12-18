extends SceneTree
const World = preload("res://scripts/world/bootstrap_world.gd")
const MAIN = preload("res://scenes/main.tscn")
var n := 0
var fail := 0
func _initialize() -> void:
	call_deferred("_run")
func check(ok: bool, caption: String) -> void:
	n+=1
	if ok:
		print("PASS: ",caption)
	else:
		fail+=1
		printerr("FAIL: ",caption)
func _run() -> void:
	var world := MAIN.instantiate() as World
	root.add_child(world)
	await process_frame
	if not world.boot_ok:
		quit(1)
		return
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	var stick = world.mobile.joystick
	# M2-01: the bottom bar takes the lowest strip; the thumb zone ends above it.
	var start := Vector2(80,stick.size.y-stick.bottom_inset-100)
	check(stick.begin_drag(4,start),"thumb starts in lower left play area")
	stick.update_drag(4,start+Vector2(2,0))
	check(world.player.touch_intent==Vector2.ZERO,"thumb deadzone")
	stick.update_drag(4,start+Vector2(90,0))
	check(is_equal_approx(world.player.touch_intent.length(),1.0) and world.player.touch_intent.x>0.99,"thumb motion normalized")
	stick.update_drag(9,start+Vector2(-90,0))
	check(world.player.touch_intent.x>0.99,"other fingers cannot steal joystick")
	stick.end_drag(4)
	check(world.player.touch_intent==Vector2.ZERO,"release clears movement")
	check(not stick.begin_drag(3,Vector2(stick.size.x-20,stick.size.y-100)),"right-side buttons do not start joystick")
	world._mobile_command("manage")
	check(world.management_open and world.player.input_locked and not stick.enabled,"HQ management locks movement")
	world.set_management(false)
	check(not world.player.input_locked and stick.enabled,"close management restores thumb")
	# Stage 2 (one combat): the hero leads a clearing at a nest; Auto and Retreat are the only fight buttons.
	var nest: Dictionary = world.sim.nests.nests[0]
	world.sim.settlement.revealed[nest["section"]] = true
	world.place_hero(nest["center"] + Vector3(0,0.8,3))
	world._mobile_command("manage")
	check(world.management_open, "management opens away from HQ before a clearing")
	world.set_management(false)
	check(not world.encounter_active,"walking up to a nest alone is safe")
	world._mobile_command("clearing")
	check(world.selection.get("type","")=="nest" and not world.encounter_active,"the nest button opens the nest card; nothing starts")
	world.combat.lead(int(nest["id"]),0)
	check(world.encounter_active and world.auto_melee,"Lead a clearing starts with Auto ON (the hero joins)")
	world._mobile_command("auto")
	check(not world.auto_melee and world.encounter_active,"manual toggle works")
	world._mobile_command("retreat")
	check(world.guided_return and not world.encounter_active,"touch retreat safe")
	world.toggle_pause()
	check(world.paused_game and world.player.touch_intent==Vector2.ZERO and not stick.enabled,"pause clears thumb")
	world.queue_free()
	await process_frame
	print("Mobile controls: ",n-fail,"/",n)
	quit(0 if fail==0 else 1)
