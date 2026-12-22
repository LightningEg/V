extends RefCounted
# Original low-poly geometry. No new collision objects or gameplay state.
const Pal=preload("res://scripts/view/outpost_palette.gd")
## Region ground by 3x3 index (row-major from the north-west); the HQ centre (4) uses the main ground.
const REGION_COLORS:=["sage_dk2","olive","concrete_dark","leaf_dk","olive_dk","concrete_dk","olive_dk","sage_dk","military_olive"]
static var box_meshes: Dictionary={}
static var flat_materials: Dictionary={}
static func material(color: Color) -> StandardMaterial3D:
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Pal.snap(color) if color.a>=0.99 else color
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
	var top:=taper(parent,"CrownTop",0.70,0.02,1.30,pos+Vector3(0,2.60,0),Color("#6d8d59") if i%2==0 else Color("#5a8052"),7)
	var skirt:=taper(parent,"LowerBoughs",0.94,0.42,0.52,pos+Vector3(0,1.57,0),Color("#395a42"),7)
	skirt.rotation.y=float(i)*0.54
	top.rotation.y=float(i)*0.7
	box(parent,"LogBand",Vector3(0.73,0.14,0.73),pos+Vector3(0,0.35,0),Color("#9d794e"))
	for side in [-1,1]:
		var root:=box(parent,"Root",Vector3(0.22,0.07,0.46),pos+Vector3(side*0.32,0.055,-0.12),Color("#8b6e49"))
		root.rotation.y=side*0.6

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
	# Rooftop solar cells and a front awning identify the command building.
	for i in range(3):
		var panel:=box(decor,"SolarCell",Vector3(0.68,0.07,0.94),Vector3(-0.90+float(i)*0.76,2.85,-1.55),Color("#3b535c"))
		panel.rotation.x=-0.10
		box(decor,"CellLine",Vector3(0.62,0.025,0.045),Vector3(-0.90+float(i)*0.76,2.91,-1.55),Color("#8ca3a0"))
	box(decor,"EntranceAwning",Vector3(1.6,0.12,0.56),Vector3(0,1.98,-0.19),Color("#46594e"))
	box(decor,"AwningEdge",Vector3(1.6,0.09,0.08),Vector3(0,1.92,0.10),Color("#d7b978"))
	taper(decor,"Antenna",0.035,0.035,1.1,Vector3(1.30,3.24,-2.75),Color("#b2b8a5"),6)
	box(decor,"AntennaTip",Vector3(0.38,0.06,0.06),Vector3(1.30,3.74,-2.75),Color("#d5b875"))
	for side in [-1,1]:
		box(decor,"PadStripe",Vector3(0.10,0.012,2.9),Vector3(side*1.45,0.076,4),Color("#d3bd87"))
	box(decor,"Staging",Vector3(1.5,0.08,0.36),Vector3(0,0.085,5.45),Color("#b0bc8f"))
	for side in [-1,1]:
		box(decor,"LandingStripe",Vector3(0.65,0.018,0.14),Vector3(side*0.66,0.075,2.68),Color("#e4cf9c"))

static func building(parent: Node3D,kind: String,rect: Rect2,height: float) -> void:
	var center:=rect.get_center()
	var pos:=Vector3(center.x,0,center.y)
	var front:=rect.end.y+0.025
	var width:=rect.size.x
	if kind=="depot":
		box(parent,"LoadingDoor",Vector3(width*0.65,height*0.66,0.09),Vector3(center.x,height*0.35,front),Color("#364a40"))
		for i in range(3):
			box(parent,"DoorRib",Vector3(width*0.57,0.065,0.11),Vector3(center.x,0.27+0.23*i,front+0.035),Color("#9aab8e"))
		box(parent,"RoofMark",Vector3(width*0.7,0.025,0.21),pos+Vector3(0,height+0.19,0),Color("#d1b572"))
	elif kind=="warehouse":
		_warehouse(parent,rect,height)
	elif kind=="drop_point":
		_drop_point(parent,pos,height)
	elif kind=="flax_field":
		for i in range(4):
			var z: float=rect.position.y+rect.size.y*(0.17+0.22*i)
			box(parent,"FlaxRow",Vector3(width*0.86,0.34,0.34),Vector3(center.x,height+0.3,z),Color("#6d8d59"))
			box(parent,"FlaxBloom",Vector3(width*0.8,0.09,0.22),Vector3(center.x,height+0.51,z),Color("#829eab"))
	elif kind=="quarry":
		for block in [[-0.26,-0.2,1.0,0.75],[0.22,-0.24,0.8,0.5],[0.02,0.16,1.15,0.4],[-0.3,0.28,0.6,0.55]]:
			box(parent,"StoneBlock",Vector3(block[2],block[3],block[2]*0.8),pos+Vector3(block[0]*width,height+0.17+block[3]*0.5,block[1]*rect.size.y),Color("#b2b8a5"))
	else:
		box(parent,"WorkshopDoor",Vector3(width*0.42,1.45,0.08),Vector3(center.x,0.78,front),Color("#293c38"))
		for side in [-1,1]:
			box(parent,"WorkshopWindow",Vector3(width*0.18,0.38,0.08),Vector3(center.x+side*width*0.31,1.5,front),Color("#e0b870"))
		taper(parent,"Exhaust",0.15,0.15,0.57,pos+Vector3(width*0.31,height+0.35,-rect.size.y*0.28),Color("#3e4b47"),8)
		_trade_sign(parent,kind,pos,rect,height)

## What this workplace makes, readable from outside (these kinds have no model of their own yet).
static func _trade_sign(parent: Node3D,kind: String,pos: Vector3,rect: Rect2,height: float) -> void:
	var top:=pos+Vector3(0,height+0.17,0)
	var w:=rect.size.x
	match kind:
		"loom","tailor":
			var tones: Array=["#efe3c2","#829eab","#c9a45c"] if kind=="loom" else ["#a0523c","#829eab","#e0c872"]
			for i in range(3):
				var roll:=taper(parent,"ClothRoll",0.24,0.24,w*0.5,top+Vector3(-w*0.12,0.24,-rect.size.y*0.28+i*0.55),Color(tones[i]),8)
				roll.rotation.z=PI/2
		"bakery":
			taper(parent,"OvenChimney",0.42,0.3,1.0,top+Vector3(-w*0.24,0.5,-rect.size.y*0.2),Color("#a0523c"),8)
			for i in range(3):
				box(parent,"Loaf",Vector3(0.5,0.26,0.28),top+Vector3(-0.1+i*0.02,0.14,0.2+i*0.42),Color("#d6b04a"))
		"brickworks":
			taper(parent,"KilnStack",0.5,0.32,1.5,top+Vector3(-w*0.24,0.75,-rect.size.y*0.2),Color("#7d4a37"),8)
			for i in range(3):
				box(parent,"BrickPile",Vector3(1.2-0.3*i,0.22,0.7-0.12*i),top+Vector3(0.15,0.11+0.22*i,rect.size.y*0.24),Color("#a0523c"))

## The big store: a long hall with a pitched roof, wide doors on both ends and crates at the wall.
static func _warehouse(parent: Node3D,rect: Rect2,height: float) -> void:
	var center:=rect.get_center()
	var pos:=Vector3(center.x,0,center.y)
	var long_x:=rect.size.x>rect.size.y
	var span:=minf(rect.size.x,rect.size.y)
	var length:=maxf(rect.size.x,rect.size.y)
	var hall:=Node3D.new()
	hall.name="WarehouseHall"
	hall.position=pos
	hall.rotation.y=PI/2 if long_x else 0.0
	parent.add_child(hall)
	var roof:=PrismMesh.new()
	roof.size=Vector3(span+0.3,0.95,length+0.2)
	mesh(hall,"PitchedRoof",roof,Vector3(0,height+0.64,0),material(Color("#5d7484")))
	for i in range(3):
		box(hall,"RoofRib",Vector3(span+0.36,0.1,0.14),Vector3(0,height+0.2,-length*0.33+length*0.33*i),Color("#d1b572"))
	for side in [-1.0,1.0]:
		box(hall,"HallDoor",Vector3(span*0.6,height*0.78,0.1),Vector3(0,height*0.39,side*(length*0.5+0.03)),Color("#364a40"))
		for i in range(4):
			box(hall,"DoorRib",Vector3(span*0.54,0.07,0.12),Vector3(0,0.3+0.42*i,side*(length*0.5+0.06)),Color("#9aab8e"))
		for i in range(3):
			box(hall,"HighWindow",Vector3(0.08,0.36,0.8),Vector3(side*(span*0.5+0.02),height*0.72,-length*0.3+length*0.3*i),Color("#e0b870"))

## A small landing: an open deck with crates and a sign that points on to the Warehouse.
static func _drop_point(parent: Node3D,pos: Vector3,height: float) -> void:
	var deck:=height+0.17
	box(parent,"CrateBig",Vector3(0.7,0.6,0.7),pos+Vector3(-0.42,deck+0.3,-0.4),Color("#b89a63"))
	box(parent,"CrateSmall",Vector3(0.5,0.42,0.5),pos+Vector3(0.28,deck+0.21,-0.5),Color("#c9a45c"))
	box(parent,"SignPost",Vector3(0.12,1.7,0.12),pos+Vector3(0.68,deck+0.85,0.55),Color("#6b5236"))
	box(parent,"SignBoard",Vector3(0.95,0.42,0.1),pos+Vector3(0.52,deck+1.5,0.62),Color("#5d7484"))
	var arrow:=PrismMesh.new()
	arrow.size=Vector3(0.42,0.36,0.1)
	var tip:=mesh(parent,"SignArrow",arrow,pos+Vector3(-0.12,deck+1.5,0.62),material(Color("#5d7484")))
	tip.rotation.z=PI/2
	box(parent,"SignMark",Vector3(0.6,0.08,0.03),pos+Vector3(0.5,deck+1.5,0.69),Color("#e4cf9c"))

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
		var p:=Vector3(rng.randf_range(-23,23),0.021,rng.randf_range(-23,23))
		if absf(p.x)<8 and absf(p.z)<8:
			continue
		if p.x>5 and p.x<15 and p.z> -15 and p.z< -7:
			continue
		points.append(p)
	batch.instance_count=points.size()
	for i in range(points.size()):
		var transform:=Transform3D(Basis(Vector3.UP,rng.randf_range(0,TAU)),points[i])
		batch.set_instance_transform(i,transform)
		batch.set_instance_color(i,Pal.color("sage") if i%3==0 else Pal.color("olive_dk"))
	var instance:=MultiMeshInstance3D.new()
	instance.name="GroundFlecks"
	instance.multimesh=batch
	var mat:=material(Color.WHITE)
	mat.vertex_color_use_as_albedo=true
	instance.material_override=mat
	instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	decor.add_child(instance)
	_terrain_patches(decor)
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
	var torso:=CylinderMesh.new()
	torso.top_radius=0.285
	torso.bottom_radius=0.205
	torso.height=0.53
	torso.radial_segments=8
	torso.rings=1
	var body:=mesh(rig,"Torso",torso,Vector3(0,0.81,0),shirt)
	body.scale.z=0.66
	var head:=SphereMesh.new()
	head.radius=0.17
	head.height=0.34
	head.radial_segments=8
	head.rings=4
	mesh(rig,"Head",head,Vector3(0,1.27,-0.015),material(skin))
	var helmet:=SphereMesh.new()
	helmet.radius=0.19
	helmet.height=0.19
	helmet.radial_segments=8
	helmet.rings=4
	mesh(rig,"Headgear",helmet,Vector3(0,1.405,0),material(Color("#d4b56c") if player else (Color("#69594b") if enemy else Color("#66786e"))))
	box(rig,"Belt",Vector3(0.49,0.09,0.33),Vector3(0,0.57,0),Color("#63543c"))
	if not enemy:
		box(rig,"Pack",Vector3(0.35,0.37,0.16),Vector3(0,0.89,0.24),Color("#495e51"))
		box(rig,"PackFlap",Vector3(0.37,0.11,0.18),Vector3(0,1.04,0.25),Color("#b0a078") if player else Color("#7f947e"))
		for side in [-1,1]:
			box(rig,"Harness",Vector3(0.055,0.38,0.025),Vector3(side*0.14,0.83,-0.17),Color("#596255"))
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
		var sleeve:=BoxMesh.new()
		sleeve.size=Vector3(0.17,0.29,0.18)
		mesh(arm,"Sleeve",sleeve,Vector3(0,-0.15,0),shirt)
		box(arm,"Hand",Vector3(0.15,0.15,0.16),Vector3(0,-0.35,0),skin)
	rig.set_meta("base_y",base_y)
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
		phase=fposmod(phase+distance*10.0,TAU)
		if orient:
			rig.rotation.y=atan2(-offset.x,-offset.z)
	rig.set_meta("walk_phase",phase)
	var swing:=sin(phase)*0.65 if moving else 0.0
	rig.position.y=float(rig.get_meta("base_y",0.0))+(absf(sin(phase))*0.035 if moving else 0.0)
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
	var colors: Array[Color]=[]
	for n in REGION_COLORS:
		colors.append(Pal.color(n))
	for i in range(9):
		if i==4:
			continue
		var center:=Vector3(float(i%3-1)*16.0,0,float(floori(float(i)/3.0)-1)*16.0)
		var tile:=box(root,"RegionTile",Vector3(15.97,0.012,15.97),center+Vector3(0,0.006,0),colors[i])
		tile.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func _terrain_patches(parent: Node3D) -> void:
	# Flat, deterministic region-colored ground detail: two draw batches,
	# no colliders, no random gameplay state, no overhead on owned building tiles.
	var rng:=RandomNumberGenerator.new()
	rng.seed=19372
	var colors: Array[Color]=[]
	for n in REGION_COLORS:
		colors.append(Pal.color(n))
	var positions: Array[Vector3]=[]
	for i in range(560):
		var p:=Vector3(rng.randf_range(-23.5,23.5),0.019,rng.randf_range(-23.5,23.5))
		if absf(p.x)<8.15 and absf(p.z)<8.15:
			continue
		if p.x>5.0 and p.x<15.0 and p.z> -15.0 and p.z< -7.0:
			continue
		positions.append(p)
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(6):
		var a:=float(i)*TAU/6.0
		var b:=float(i+1)*TAU/6.0
		surface.set_normal(Vector3.UP)
		surface.add_vertex(Vector3.ZERO)
		surface.set_normal(Vector3.UP)
		surface.add_vertex(Vector3(cos(a)*0.55,0,sin(a)*0.55))
		surface.set_normal(Vector3.UP)
		surface.add_vertex(Vector3(cos(b)*0.55,0,sin(b)*0.55))
	var shape:=surface.commit()
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_colors=true
	batch.mesh=shape
	batch.instance_count=positions.size()
	for i in range(positions.size()):
		var p:=positions[i]
		var sx:=rng.randf_range(0.65,1.65)
		var sz:=rng.randf_range(0.35,1.2)
		var basis:=Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3(sx,1,sz))
		batch.set_instance_transform(i,Transform3D(basis,p))
		var index:=clampi(int((p.z+24.0)/16.0),0,2)*3+clampi(int((p.x+24.0)/16.0),0,2)
		var tint:=colors[index].darkened(0.13) if i%3==0 else colors[index].lightened(0.10)
		batch.set_instance_color(i,tint)
	var inst:=MultiMeshInstance3D.new()
	inst.name="RegionGroundPatches"
	inst.multimesh=batch
	var mat:=material(Color.WHITE)
	mat.vertex_color_use_as_albedo=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	inst.material_override=mat
	inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)

static func supply_stack(parent: Node3D) -> void:
	var root:=Node3D.new()
	root.name="SupplyStackDetails"
	parent.add_child(root)
	# Existing obstacle's visual footprint only.
	box(root,"Lid",Vector3(2.92,0.08,1.91),Vector3(5,1.23,4),Color("#727d64"))
	for x in [4.05,5.0,5.95]:
		box(root,"Band",Vector3(0.11,0.035,1.93),Vector3(x,1.29,4),Color("#b4ac87"))
		box(root,"FrontBrace",Vector3(0.10,1.09,0.04),Vector3(x,0.63,5.02),Color("#69735c"))
	box(root,"CrateSeam",Vector3(2.91,0.055,0.04),Vector3(5,0.59,5.02),Color("#4e5d50"))

# Bake small, immutable decorative groups by material color. This preserves
# per-group visibility and culling; never batch actors, colliders, markers,
# interactable resources or changing materials.
static func batch_decor(root: Node3D) -> int:
	var groups: Dictionary={}
	for child in root.get_children():
		if not child is MeshInstance3D:
			continue
		var item:=child as MeshInstance3D
		if not item.mesh is PrimitiveMesh or not item.material_override is StandardMaterial3D:
			continue
		var mat:=item.material_override as StandardMaterial3D
		if mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED or mat.shading_mode!=BaseMaterial3D.SHADING_MODE_PER_PIXEL:
			continue
		var key: String=str(mat.albedo_color)+"/"+str(item.cast_shadow)
		if not groups.has(key):
			groups[key]=[]
		groups[key].append(item)
	var reduction:=0
	for key in groups:
		var items: Array=groups[key]
		if items.size()<2:
			continue
		var builder:=SurfaceTool.new()
		builder.begin(Mesh.PRIMITIVE_TRIANGLES)
		for item in items:
			var source:=ArrayMesh.new()
			source.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,item.mesh.get_mesh_arrays())
			builder.append_from(source,0,item.transform)
		var merged:=builder.commit()
		if merged==null or merged.get_surface_count()==0:
			continue
		var first: MeshInstance3D=items[0]
		var visual:=MeshInstance3D.new()
		visual.name="BakedDecor"
		visual.mesh=merged
		visual.material_override=first.material_override
		visual.cast_shadow=first.cast_shadow
		root.add_child(visual)
		for item in items:
			root.remove_child(item)
			item.queue_free()
		reduction+=items.size()-1
	return reduction
