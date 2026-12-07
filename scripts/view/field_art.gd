extends RefCounted
# Original low-poly geometry. No new collision objects or gameplay state.
static var box_meshes: Dictionary={}
static var flat_materials: Dictionary={}
static func material(color: Color) -> StandardMaterial3D:
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=color
	mat.roughness=0.96
	return mat

static func box(parent: Node3D,name_id: String,size: Vector3,pos: Vector3,color: Color) -> MeshInstance3D:
	if not box_meshes.has(size):
		var m:=BoxMesh.new()
		m.size=size
		box_meshes[size]=m
	if not flat_materials.has(color):
		flat_materials[color]=material(color)
	return mesh(parent,name_id,box_meshes[size],pos,flat_materials[color])

static func mesh(parent: Node3D,name_id: String,shape: Mesh,pos: Vector3,mat: StandardMaterial3D) -> MeshInstance3D:
	var visual:=MeshInstance3D.new()
	visual.name=name_id
	visual.mesh=shape
	visual.position=pos
	visual.material_override=mat
	parent.add_child(visual)
	return visual

static func taper(parent: Node3D,name_id: String,bottom: float,top: float,height: float,pos: Vector3,color: Color,sides: int=6) -> MeshInstance3D:
	var shape:=CylinderMesh.new()
	shape.bottom_radius=bottom
	shape.top_radius=top
	shape.height=height
	shape.radial_segments=sides
	shape.rings=1
	return mesh(parent,name_id,shape,pos,material(color))

static func tree(parent: Node3D,pos: Vector3,i: int) -> void:
	# Existing trunk remains the only solid part.
	taper(parent,"CrownBase",0.83,0.23,1.05,pos+Vector3(0,1.83,0),Color("#48694d"),7)
	var top:=taper(parent,"CrownTop",0.65,0.02,1.18,pos+Vector3(0,2.55,0),Color("#638356") if i%2==0 else Color("#55764e"),7)
	top.rotation.y=float(i)*0.7
	box(parent,"LogBand",Vector3(0.73,0.14,0.73),pos+Vector3(0,0.35,0),Color("#9d794e"))

static func scrap(parent: Node3D,pos: Vector3,i: int) -> void:
	var stack:=box(parent,"SalvagePlate",Vector3(0.8,0.13,0.65),pos+Vector3(0,0.69,0),Color("#66757a"))
	stack.rotation.y=0.35*float(i-1)
	var pipe:=taper(parent,"SalvagePipe",0.19,0.19,0.72,pos+Vector3(0.1,0.89,0.1),Color("#aa7959"),8)
	pipe.rotation.z=PI/2
	box(parent,"Stripe",Vector3(0.23,0.05,0.61),pos+Vector3(0.22,0.79,0),Color("#c3a268"))

static func food(parent: Node3D,pos: Vector3,i: int) -> void:
	for j in range(3):
		var offset:=Vector3(float(j-1)*0.24,0.41,0)
		taper(parent,"Crop",0.15,0.04,0.43,pos+offset,Color("#b7bf6b"),5)
		var grain:=box(parent,"Grain",Vector3(0.13,0.22,0.12),pos+offset+Vector3(0,0.21,0),Color("#e4c477"))
		grain.rotation.z=float(j-1)*0.25

static func hq(parent: Node3D) -> void:
	var decor:=Node3D.new()
	decor.name="HQDetails"
	parent.add_child(decor)
	# Prefabricated concrete command post, facing deposit pad.
	box(decor,"Door",Vector3(0.93,1.58,0.07),Vector3(0,0.82,-0.46),Color("#243330"))
	box(decor,"DoorHeader",Vector3(1.15,0.16,0.1),Vector3(0,1.69,-0.42),Color("#d3ae67"))
	for side in [-1,1]:
		box(decor,"CornerBeam",Vector3(0.24,2.34,0.11),Vector3(side*1.75,1.2,-0.43),Color("#809080"))
		box(decor,"Window",Vector3(0.84,0.46,0.09),Vector3(side*1.14,1.54,-0.41),Color("#d6ba77"))
		box(decor,"WindowShade",Vector3(0.96,0.13,0.23),Vector3(side*1.14,1.85,-0.40),Color("#263a35"))
		box(decor,"SideReinforcement",Vector3(0.12,1.85,2.65),Vector3(side*2.01,1.05,-2),Color("#526964"))
	for i in range(4):
		box(decor,"RoofRail",Vector3(3.7,0.055,0.11),Vector3(0,2.72,-3.08+0.7*i),Color("#688078"))
	box(decor,"Vent",Vector3(0.85,0.34,0.62),Vector3(-1.18,2.86,-2.65),Color("#8a9385"))
	taper(decor,"Antenna",0.035,0.035,1.1,Vector3(1.30,3.24,-2.75),Color("#b2b8a5"),6)
	box(decor,"AntennaTip",Vector3(0.38,0.06,0.06),Vector3(1.30,3.74,-2.75),Color("#d5b875"))
	for side in [-1,1]:
		box(decor,"PadStripe",Vector3(0.10,0.012,2.9),Vector3(side*1.45,0.076,4),Color("#d3bd87"))
	box(decor,"Staging",Vector3(1.5,0.08,0.36),Vector3(0,0.085,5.45),Color("#b0bc8f"))

static func building(parent: Node3D,kind: String,rect: Rect2,height: float) -> void:
	var center:=rect.get_center()
	var pos:=Vector3(center.x,0,center.y)
	var front:=rect.end.y+0.025
	var width:=rect.size.x
	if kind=="guard_post":
		for side in [-1,1]:
			box(parent,"PostBrace",Vector3(0.12,height,0.12),pos+Vector3(side*(width/2-0.12),height/2,rect.size.y/2+0.04),Color("#4d5a4f"))
		box(parent,"WatchWindow",Vector3(width*0.70,0.47,0.08),Vector3(center.x,height-0.55,front),Color("#243a36"))
		box(parent,"WatchRail",Vector3(width*0.82,0.09,0.14),Vector3(center.x,height-0.83,front+0.04),Color("#dfc385"))
		taper(parent,"Signal",0.06,0.06,0.55,pos+Vector3(0.25,height+0.38,0),Color("#c8b47e"))
	elif kind=="depot":
		box(parent,"LoadingDoor",Vector3(width*0.65,height*0.66,0.09),Vector3(center.x,height*0.35,front),Color("#364a40"))
		for i in range(3):
			box(parent,"DoorRib",Vector3(width*0.57,0.065,0.11),Vector3(center.x,0.27+0.23*i,front+0.035),Color("#9aab8e"))
		box(parent,"RoofMark",Vector3(width*0.7,0.025,0.21),pos+Vector3(0,height+0.19,0),Color("#d1b572"))
	else:
		box(parent,"WorkshopDoor",Vector3(width*0.42,1.45,0.08),Vector3(center.x,0.78,front),Color("#293c38"))
		for side in [-1,1]:
			box(parent,"WorkshopWindow",Vector3(width*0.18,0.38,0.08),Vector3(center.x+side*width*0.31,1.5,front),Color("#e0b870"))
		taper(parent,"Exhaust",0.15,0.15,0.57,pos+Vector3(width*0.31,height+0.35,-rect.size.y*0.28),Color("#3e4b47"),8)

static func terrain(parent: Node3D) -> void:
	var decor:=Node3D.new()
	decor.name="TerrainDetails"
	parent.add_child(decor)
	# Batched low-profile ground flecks, fixed seed independent of encounter seed.
	var rng:=RandomNumberGenerator.new()
	rng.seed=7321
	var shape:=BoxMesh.new()
	shape.size=Vector3(0.18,0.018,0.08)
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_colors=true
	batch.mesh=shape
	var points:Array[Vector3]=[]
	for i in range(360):
		var p:=Vector3(rng.randf_range(-23,23),0.008,rng.randf_range(-23,23))
		if absf(p.x)<8 and absf(p.z)<8:
			continue
		if p.x>5 and p.x<15 and p.z> -15 and p.z< -7:
			continue
		points.append(p)
	batch.instance_count=points.size()
	for i in range(points.size()):
		var transform:=Transform3D(Basis(Vector3.UP,rng.randf_range(0,TAU)),points[i])
		batch.set_instance_transform(i,transform)
		batch.set_instance_color(i,Color("#829473") if i%3==0 else Color("#536e57"))
	var instance:=MultiMeshInstance3D.new()
	instance.name="GroundFlecks"
	instance.multimesh=batch
	var mat:=material(Color.WHITE)
	mat.vertex_color_use_as_albedo=true
	instance.material_override=mat
	instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	decor.add_child(instance)
	# Edge posts remain within the existing perimeter; no invisible obstructions.
	for side in [-1,1]:
		for i in range(6):
			var x: float=-20.0+i*8.0
			box(decor,"FencePost",Vector3(0.43,1.22,0.43),Vector3(x,0.61,side*23.65),Color("#708071"))
			box(decor,"FencePost",Vector3(0.43,1.22,0.43),Vector3(side*23.65,0.61,x),Color("#708071"))

static func figure(parent: Node3D,shirt: StandardMaterial3D,height: float,base_y: float,enemy: bool=false,player: bool=false) -> Node3D:
	var rig:=Node3D.new()
	rig.name="Figure"
	rig.position.y=base_y
	parent.add_child(rig)
	var scale_value:=height/1.5
	rig.scale=Vector3.ONE*scale_value
	var trousers:=Color("#3d4d4b") if not enemy else Color("#4b4540")
	var skin:=Color("#d8bc96") if not enemy else Color("#b99475")
	var torso:=BoxMesh.new()
	torso.size=Vector3(0.48,0.53,0.31)
	mesh(rig,"Torso",torso,Vector3(0,0.81,0),shirt)
	box(rig,"Head",Vector3(0.32,0.33,0.30),Vector3(0,1.28,-0.015),skin)
	box(rig,"Hair",Vector3(0.35,0.09,0.32),Vector3(0,1.46,0),Color("#3f4235") if not player else Color("#c9aa69"))
	box(rig,"Belt",Vector3(0.49,0.09,0.33),Vector3(0,0.57,0),Color("#63543c"))
	if not enemy:
		box(rig,"Pack",Vector3(0.35,0.37,0.16),Vector3(0,0.89,0.24),Color("#67775a"))
	if player:
		box(rig,"Visor",Vector3(0.34,0.095,0.045),Vector3(0,1.32,-0.18),Color("#344b46"))
	for i in range(2):
		var side: float=-1.0 if i==0 else 1.0
		var leg:=Node3D.new()
		leg.name="Leg%d" % i
		leg.position=Vector3(side*0.125,0.56,0)
		rig.add_child(leg)
		box(leg,"Trouser",Vector3(0.19,0.43,0.20),Vector3(0,-0.21,0),trousers)
		box(leg,"Boot",Vector3(0.21,0.14,0.27),Vector3(0,-0.47,-0.025),Color("#343b34"))
		var arm:=Node3D.new()
		arm.name="Arm%d" % i
		arm.position=Vector3(side*0.32,1.02,0)
		rig.add_child(arm)
		box(arm,"Sleeve",Vector3(0.17,0.29,0.18),Vector3(0,-0.15,0),shirt.albedo_color)
		box(arm,"Hand",Vector3(0.15,0.15,0.16),Vector3(0,-0.35,0),skin)
	rig.set_meta("last_position",parent.position)
	rig.set_meta("walk_phase",0.0)
	return rig

static func pose(rig: Node3D,point: Vector3,orient: bool=true) -> void:
	if rig==null:
		return
	var last: Vector3=rig.get_meta("last_position",point)
	var offset:=Vector3(point.x-last.x,0,point.z-last.z)
	rig.set_meta("last_position",point)
	var distance:=offset.length()
	var phase: float=rig.get_meta("walk_phase",0.0)
	var moving:=distance>0.0001 and distance<1.0
	if moving:
		phase+=distance*10.0
		if orient:
			rig.rotation.y=atan2(-offset.x,-offset.z)
	rig.set_meta("walk_phase",phase)
	var swing:=sin(phase)*0.65 if moving else 0.0
	for i in range(2):
		var sign_value: float=1.0 if i==0 else -1.0
		var leg: Node3D=rig.get_node("Leg%d" % i)
		var arm: Node3D=rig.get_node("Arm%d" % i)
		leg.rotation.x=swing*sign_value
		arm.rotation.x=-swing*sign_value*0.65

static func regions(parent: Node3D) -> void:
	var root:=Node3D.new()
	root.name="RegionTerrain"
	parent.add_child(root)
	var colors: Array[Color]=[Color("#526c53"),Color("#65766a"),Color("#77786d"),Color("#59745a"),Color("#798b72"),Color("#737b70"),Color("#817e5d"),Color("#6e7961"),Color("#727968")]
	for i in range(9):
		if i==4:
			continue
		var center:=Vector3(float(i%3-1)*16.0,0,float(floori(float(i)/3.0)-1)*16.0)
		var tile:=box(root,"RegionTile",Vector3(15.97,0.012,15.97),center+Vector3(0,0.006,0),colors[i])
		tile.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func nest(parent: Node3D,center: Vector3,half: Vector2) -> void:
	var root:=Node3D.new()
	root.name="NestDetails"
	parent.add_child(root)
	# Amber dashed outline marks the exact arena boundary without new collision.
	for side in [-1,1]:
		for i in range(8):
			box(root,"HazardStripe",Vector3(0.56,0.025,0.1),center+Vector3(-half.x+0.5+i,0.046,side*half.y),Color("#bf9667"))
		for i in range(6):
			box(root,"HazardStripe",Vector3(0.1,0.025,0.56),center+Vector3(side*half.x,0.046,-half.y+0.5+i),Color("#bf9667"))
	# Low-profile debris is purely decorative and does not obstruct pathing.
	for i in range(5):
		var piece:=box(root,"Rubble",Vector3(0.32,0.09,0.22),center+Vector3(-2.9+i*1.4,0.08,-2.35),Color("#87796a"))
		piece.rotation.y=float(i)*0.73
