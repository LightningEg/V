extends RefCounted
const PATH="user://outpost-display.cfg"
const ActorModel=preload("res://scripts/view/actor_model.gd")
const BuildingModel=preload("res://scripts/view/building_model.gd")
const LookPass=preload("res://scripts/view/look/look_pass.gd")
const MODES=["battery","balanced","detail"]
const TEXT_SCALES=[100,115,130]
var mode:="balanced"
var text_scale:=100
## Stage 3 (M5-06, master U33): the dawn card can be turned off in Settings; kept next to the display profile.
var dawn_card:=true
## Free play (owner, 2026-12-20): no goal row, no teaching steps, every tab and blueprint from the start.
## On by default; Menu → Settings turns the old guided start back on.
var free_play:=true
## The line with the pictures a second (owner, 2026-12-27: "fps drops heavily"), Menu -> Settings.
var speed_line:=false
var persisted:=false
func load_setting(path: String=PATH) -> void:
	var cfg:=ConfigFile.new()
	if cfg.load(path)==OK:
		var value: Variant=cfg.get_value("display","profile","balanced")
		if value is String and MODES.has(value):
			mode=value
		var scale: Variant=cfg.get_value("display","text_scale",100)
		if scale is int and TEXT_SCALES.has(scale):
			text_scale=scale
		var dawn: Variant=cfg.get_value("display","dawn_card",true)
		if dawn is bool:
			dawn_card=dawn
		var free: Variant=cfg.get_value("play","free_play",true)
		if free is bool:
			free_play=free
		speed_line=cfg.get_value("display","speed_line",false)==true
func apply(world) -> void:
	var sun:=world.get_node_or_null("Sun") as DirectionalLight3D
	if sun!=null:
		# Only "detail" has the sun's shadows (owner, 2026-12-27: "I can forgo beauty for speed. No shadows if needed"):
		# for them everything is drawn a second time.
		sun.shadow_enabled=mode=="detail"
		LookPass.sun_gain=1.0 if sun.shadow_enabled else LookPass.SUN_WITHOUT_SHADOWS
		sun.directional_shadow_max_distance=46.0
		sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		if world.has_method("_update_daylight"):
			world._update_daylight()
	ActorModel.crowd_shadows=mode=="detail"
	BuildingModel.fine=1.0 if mode=="detail" else BuildingModel.TOWN_FINE
	# A lighter version of a model (made by tools/assets/lighter.gd) may be off by about a thousandth of the picture:
	# two dots on a phone, which nobody sees.
	var window: Window=world.get_window() if world.is_inside_tree() else null
	if window!=null:
		window.mesh_lod_threshold=_coarse(window)
	if world.is_inside_tree():
		for figure in world.get_tree().get_nodes_in_group(ActorModel.CROWD):
			figure.shade(figure)
		for building in world.get_tree().get_nodes_in_group(BuildingModel.GROUP):
			building.refine()
		for thing in world.get_tree().get_nodes_in_group(BuildingModel.LAND_GROUP):
			thing.lod_bias=BuildingModel.fine
	if DisplayServer.get_name()!="headless":
		Engine.max_fps=30 if mode=="battery" else 60
	var pacer: Node=world.get_node_or_null("FramePacer")
	if pacer!=null:
		pacer.when_plain=func(on): plainer(world,on)
		pacer.start(mode=="balanced")
		if mode=="battery" and window!=null and DisplayServer.get_name()!="headless":
			window.scaling_3d_scale=0.7 # fewer points to colour, less heat; the letters stay sharp
	for root_name in ["TerrainDetails/GroundFlecks","TerrainDetails/RegionGroundPatches"]:
		var batch:=world.get_node_or_null(root_name) as MultiMeshInstance3D
		if batch!=null:
			batch.multimesh.visible_instance_count=int(batch.multimesh.instance_count/2) if mode=="battery" else -1
func _coarse(window: Window) -> float:
	return 1.0 if mode=="detail" else clampf(float(window.size.y)*window.scaling_3d_scale/900.0,1.0,3.0)
## The pacer asks for a picture that takes less work ("balanced" only), or for the usual one again.
func plainer(world,on: bool) -> void:
	for decor in ["LookScatter","LandDress"]:
		var node:=world.get_node_or_null(decor) as Node3D
		if node!=null:
			node.visible=not on
	world.get_window().mesh_lod_threshold=_coarse(world.get_window())*(2.0 if on else 1.0)
func choose(value: String,world,path: String=PATH,save: bool=true) -> bool:
	if not MODES.has(value):
		return false
	mode=value
	apply(world)
	if save:
		var cfg:=ConfigFile.new()
		cfg.load(path)
		cfg.set_value("display","profile",mode)
		cfg.set_value("display","text_scale",text_scale)
		cfg.set_value("display","dawn_card",dawn_card)
		cfg.set_value("play","free_play",free_play)
		persisted=cfg.save(path)==OK
	return true
func cycle(world,save: bool=true) -> void:
	choose(MODES[(MODES.find(mode)+1)%MODES.size()],world,PATH,save)

## M2-10: text size 100 / 115 / 130 %, kept next to the display profile (not in the game save).
func choose_text(value: int,path: String=PATH,save: bool=true) -> bool:
	if not TEXT_SCALES.has(value):
		return false
	text_scale=value
	if save:
		var cfg:=ConfigFile.new()
		cfg.load(path)
		cfg.set_value("display","profile",mode)
		cfg.set_value("display","text_scale",text_scale)
		cfg.set_value("display","dawn_card",dawn_card)
		cfg.set_value("play","free_play",free_play)
		persisted=cfg.save(path)==OK
	return true
func cycle_text(save: bool=true) -> void:
	choose_text(TEXT_SCALES[(TEXT_SCALES.find(text_scale)+1)%TEXT_SCALES.size()],PATH,save)

## Stage 3: dawn card on/off.
func choose_dawn(value: bool,path: String=PATH,save: bool=true) -> void:
	dawn_card=value
	if save:
		var cfg:=ConfigFile.new()
		cfg.load(path)
		cfg.set_value("display","profile",mode)
		cfg.set_value("display","text_scale",text_scale)
		cfg.set_value("display","dawn_card",dawn_card)
		cfg.set_value("play","free_play",free_play)
		persisted=cfg.save(path)==OK

## Free play on/off (kept next to the display profile, not in the game save).
func choose_free_play(value: bool,path: String=PATH,save: bool=true) -> void:
	free_play=value
	if save:
		var cfg:=ConfigFile.new()
		cfg.load(path)
		cfg.set_value("display","profile",mode)
		cfg.set_value("display","text_scale",text_scale)
		cfg.set_value("display","dawn_card",dawn_card)
		cfg.set_value("play","free_play",free_play)
		persisted=cfg.save(path)==OK

## The line with the pictures a second on/off (kept next to the display profile).
func choose_speed_line(value: bool,path: String=PATH,save: bool=true) -> void:
	speed_line=value
	if save:
		var cfg:=ConfigFile.new()
		cfg.load(path)
		cfg.set_value("display","speed_line",speed_line)
		persisted=cfg.save(path)==OK
