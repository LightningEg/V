extends SceneTree
const Actor=preload("res://scripts/view/actor_model.gd")
const Tools=preload("res://scripts/view/look/hand_tools.gd")
func _initialize(): call_deferred("_run")
func _run():
	root.size=Vector2i(320,360)
	var w:=Node3D.new(); root.add_child(w)
	var sun:=DirectionalLight3D.new(); sun.rotation_degrees=Vector3(-40,-40,0); w.add_child(sun)
	var env:=WorldEnvironment.new(); var e:=Environment.new(); e.background_mode=Environment.BG_COLOR; e.background_color=Color("#6d7448"); e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color=Color.WHITE; e.ambient_light_energy=0.5; env.environment=e; w.add_child(env)
	var cam:=Camera3D.new(); cam.position=Vector3(2.0,1.6,2.0); cam.rotation_degrees=Vector3(-15,45,0); cam.fov=40; w.add_child(cam); cam.current=true
	var holder:=Node3D.new(); w.add_child(holder)
	var a=Actor.create(holder,"survivor_a",1.75,0.0)
	var variants=[Vector3(180,0,0),Vector3(0,0,0),Vector3(90,0,0),Vector3(-90,0,0),Vector3(0,0,90),Vector3(0,0,-90),Vector3(90,90,0),Vector3(-90,90,0)]
	for vi in range(variants.size()):
		Tools.GRIP=variants[vi]
		a.clip=""; a.play("idle"); a.clip=""; a.play("gather_chop")
		var an=a.player.get_animation("gather_chop")
		a.player.seek(an.length*0.5,true); a.player.pause()
		for i in range(3): await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://screenshots/grip_%d.png"%vi)
	quit()
