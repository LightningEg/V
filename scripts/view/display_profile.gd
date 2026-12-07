extends RefCounted
const PATH="user://outpost-display.cfg"
const MODES=["battery","balanced","detail"]
var mode:="balanced"
var persisted:=false
func load_setting(path: String=PATH) -> void:
	var cfg:=ConfigFile.new()
	if cfg.load(path)==OK:
		var value: Variant=cfg.get_value("display","profile","balanced")
		if value is String and MODES.has(value):
			mode=value
func apply(world) -> void:
	var sun:=world.get_node_or_null("Sun") as DirectionalLight3D
	if sun!=null:
		sun.shadow_enabled=mode!="battery"
		sun.directional_shadow_max_distance=26.0 if mode=="balanced" else 46.0
	if DisplayServer.get_name()!="headless":
		Engine.max_fps=60 if mode=="detail" else 30
	for root_name in ["TerrainDetails/GroundFlecks","TerrainDetails/RegionGroundPatches"]:
		var batch:=world.get_node_or_null(root_name) as MultiMeshInstance3D
		if batch!=null:
			batch.multimesh.visible_instance_count=int(batch.multimesh.instance_count/2) if mode=="battery" else -1
func choose(value: String,world,path: String=PATH,save: bool=true) -> bool:
	if not MODES.has(value):
		return false
	mode=value
	apply(world)
	if save:
		var cfg:=ConfigFile.new()
		cfg.set_value("display","profile",mode)
		persisted=cfg.save(path)==OK
	return true
func cycle(world,save: bool=true) -> void:
	choose(MODES[(MODES.find(mode)+1)%MODES.size()],world,PATH,save)
