extends SceneTree
const Actor=preload("res://scripts/view/actor_model.gd")
func _initialize(): call_deferred("_run")
func _run():
	root.size=Vector2i(320,360)
	var w:=Node3D.new(); root.add_child(w)
	var env:=WorldEnvironment.new(); var e:=Environment.new(); e.background_mode=Environment.BG_COLOR; e.background_color=Color("#6d7448"); e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color=Color("#9aa7b0"); e.ambient_light_energy=0.5; e.tonemap_mode=Environment.TONE_MAPPER_FILMIC; env.environment=e; w.add_child(env)
	var sun:=DirectionalLight3D.new(); sun.rotation_degrees=Vector3(-40,-40,0); sun.light_color=Color("#ffd7a3"); sun.light_energy=1.3; sun.shadow_enabled=true; w.add_child(sun)
	var cam:=Camera3D.new(); cam.position=Vector3(3.0,1.3,0.0); cam.rotation_degrees=Vector3(-8,90,0); cam.fov=40; w.add_child(cam); cam.current=true
	var g:=MeshInstance3D.new(); var pm:=PlaneMesh.new(); pm.size=Vector2(20,20); g.mesh=pm; var gm:=StandardMaterial3D.new(); gm.albedo_color=Color("#6d7448"); g.material_override=gm; w.add_child(g)
	for kind in ["survivor_a"]:
		var holder:=Node3D.new(); w.add_child(holder)
		var a=Actor.create(holder,kind,1.75,0.0)
		if a==null: print("NOFIG ",kind); continue
		a.rotation.y=PI*0.25
		var names:Array=a.player.get_animation_list()
		print("CLIPS ",kind," ",",".join(names))
		for clip in names:
			if not clip in ["gather_chop","build"]: continue
			var an=a.player.get_animation(clip)
			for k in range(6):
				a.clip=""; a.play(clip); a.player.seek(an.length*k/6.0,true); a.player.pause()
				for i in range(3): await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("res://screenshots/anim2/%s__%s__%d.png"%[kind,clip,k])
		holder.queue_free()
		await process_frame
	quit()
