extends SceneTree
# Validate imported Godot resources, not just the original GLB binary format.
var passed:=0
var failed:=0
func _initialize() -> void:
	call_deferred("_run")
func check(ok: bool, label: String) -> void:
	if ok:
		passed+=1
		print("PASS: ",label)
	else:
		failed+=1
		printerr("FAIL: ",label)
func _run() -> void:
	for path in [
		"buildings/sawmill_site_frame.glb","buildings/sawmill_l1.glb","buildings/sawmill_l2.glb","buildings/sawmill_l3.glb",
		"characters/base/outpost_rig.glb","characters/parts/head_01.glb","characters/parts/infected_shambler.glb",
		"characters/parts/outfit_survivor_a_slim.glb","characters/parts/outfit_survivor_b_slim.glb",
		"characters/presets/survivor_a.glb","characters/presets/survivor_b.glb","characters/presets/shambler.glb",
		"props/light_pool.glb","props/shadow_blob.glb"]:
		var scene:=load("res://assets/models/"+path) as PackedScene
		var node: Node=null
		if scene!=null:
			node=scene.instantiate()
		check(node is Node3D,path+" imports as a 3D scene")
		if node!=null:
			node.free()
	for path in ["palette","palette_character","palette_emissive","shadow","glow"]:
		check(load("res://assets/materials/"+path+".tres") is Material,path+" material loads")
	var atlas:=load("res://assets/materials/palette_atlas.png") as Texture2D
	check(atlas!=null and atlas.get_width()==256 and atlas.get_height()==256,"palette atlas imports at 256x256")
	for kind in ["wood","scrap","food","water"]:
		check(load("res://assets/ui/icons/goods/"+kind+".svg") is Texture2D,kind+" icon loads")
	print("Batch 0 Godot import: ",passed,"/",passed+failed)
	quit(0 if failed==0 else 1)
