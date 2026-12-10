extends Control
const Layout=preload("res://scripts/core/world_layout.gd")
const Settlement=preload("res://scripts/systems/settlement.gd")
const Valley=preload("res://scripts/core/valley.gd")
var world
var highlighted:=""
const COLORS={"wood":Color("#8db77b"),"scrap":Color("#a7c0c4"),"food":Color("#e8bf75")}
func _ready() -> void:
	custom_minimum_size.y=278
	mouse_filter=Control.MOUSE_FILTER_IGNORE
func refresh(session,selection: String="") -> void:
	world=session
	highlighted=selection
	queue_redraw()
func map_rect() -> Rect2:
	var span:=minf(size.x-16.0,size.y-30.0)
	return Rect2(Vector2((size.x-span)*0.5,12),Vector2(span,span))
func point(p: Vector3) -> Vector2:
	var rect:=map_rect()
	# Phase A: the map shows the whole valley (96 m).
	return rect.position+(Vector2(p.x,p.z)-Vector2(Valley.WORLD_MIN,Valley.WORLD_MIN))/Valley.size()*rect.size
func area(rect: Rect2) -> Rect2:
	var p:=point(Vector3(rect.position.x,0,rect.position.y))
	return Rect2(p,rect.size/Valley.size()*map_rect().size)
func caption(p: Vector2,value: String,color: Color=Color("#e5e8d9"),sz: int=11) -> void:
	var font:=ThemeDB.fallback_font
	var width:=font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
	draw_string(font,p-Vector2(width*0.5,0),value,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,color)
func _draw() -> void:
	if world==null or size.x<30:
		return
	var rect:=map_rect()
	draw_rect(rect,Color("#21352c"))
	for c in Valley.all_sections():
		var tile:=area(Valley.section_rect(c))
		var seen: bool=world.settlement.is_revealed(c)
		var mine: bool=world.settlement.owned.has(c)
		draw_rect(tile.grow(-1.0),Color("#496348") if mine else (Color("#2f4238") if seen else Color("#121a16")))
		draw_rect(tile,Color("#d8c48a") if mine else Color("#526258"),false,1.5 if mine else 1.0)
		var label: String=("HQ" if c==Vector2i(1,1) else str(Settlement.region_info(c)[0]).get_slice(" ",0)) if seen else "?"
		caption(tile.position+Vector2(tile.size.x/2.0,11),label,Color("#ccd7bf") if seen else Color("#5d6c62"),9)
	var arena:=area(Rect2(6,-14,8,6))
	draw_rect(arena,Color("#83594a"))
	draw_rect(arena,Color("#d59b74"),false,1.5)
	caption(arena.get_center()+Vector2(0,4),"NEST",Color("#f8d4a9"),10)
	for building in world.settlement.buildings:
		draw_rect(area(building["rect"]),Color("#a5b9a2"))
	# Phase B: found neighbor settlements.
	for id in world.sim.neighbors.order:
		if world.sim.neighbors.found(id):
			var r: Rect2=world.sim.neighbors.footprint(world.sim.neighbors.data,world.sim.neighbors.places[id]["section"])
			draw_rect(area(r),Color("#d1b46a"))
			caption(area(r).get_center()+Vector2(0,-6),str(world.sim.neighbors.def(id)["name"]),Color("#f1dca2"),10)
	# Phase D: explored, uncleared valley nests.
	for nest in world.sim.nests.nests:
		if not nest["cleared"] and world.settlement.is_revealed(nest["section"]):
			var c: Vector3=nest["center"]
			var r:=area(Rect2(c.x-2.5,c.z-2.5,5,5))
			draw_rect(r,Color("#83594a"))
			draw_rect(r,Color("#d59b74"),false,1.5)
			caption(r.get_center()+Vector2(0,-6),"NEST %d" % world.sim.nests.alive(nest),Color("#f8d4a9"),10)
	# M4-09: a soft arrow from HQ toward the nearest unopened village while the wanderer's hint is live.
	if world.sim.neighbors.hint_active():
		var from:=point(Layout.HQ_PAD)
		var to:=point(world.sim.neighbors.post(world.sim.neighbors.hint_target()))
		var dir:=(to-from).normalized()
		var tip:=from+dir*minf(40.0,from.distance_to(to)*0.5)
		var soft:=Color(0.95,0.85,0.5,0.7)
		draw_line(from+dir*8.0,tip,soft,2.5,true)
		var side:=Vector2(-dir.y,dir.x)
		draw_colored_polygon(PackedVector2Array([tip+dir*7.0,tip+side*5.0,tip-side*5.0]),soft)
	draw_rect(area(Rect2(-2,-3.5,4,3)),Color("#dbca9c"))
	draw_circle(point(Layout.HQ_PAD),5,Color("#a8c68f"))
	for kind in ["wood","scrap","food"]:
		var pos: Vector3=Settlement.GOALS[kind]
		# Phase 3: every live tree, scrap pile and bush (stumps and empty piles are not shown).
		for resource in world.sim.resource_nodes:
			if resource["kind"]==kind and world.sim.fields.units_of(str(resource["id"]))>0 and world.settlement.is_revealed(Valley.section_at(resource["position"])):
				draw_circle(point(resource["position"]),1.8,COLORS[kind])
		var p:=point(pos)+Vector2(0,13)
		caption(p,kind.capitalize(),COLORS[kind],11)
	for i in range(world.risk.sites.size()):
		if world.risk.site_state[i]=="open":
			var p:=point(world.risk.sites[i])
			var diamond:=PackedVector2Array([p+Vector2(0,-4),p+Vector2(4,0),p+Vector2(0,4),p+Vector2(-4,0)])
			draw_colored_polygon(diamond,Color("#dfb16b"))
	if world.guided_return:
		var prev:=point(world.player.position)
		for waypoint in world.return_route:
			var next:=point(waypoint)
			draw_line(prev,next,Color("#efd597"),2.0,true)
			prev=next
	var player_pos:=point(world.player.position)
	draw_circle(player_pos,6.5,Color("#101f1b"))
	draw_circle(player_pos,4.7,Color("#fff2cb"))
	var face:=Vector2(world.player.facing.x,world.player.facing.z)
	draw_line(player_pos,player_pos+face*10.0,Color("#fff2cb"),2.0,true)
	draw_rect(rect,Color("#a6b598"),false,2.0)
	caption(Vector2(rect.get_center().x,rect.end.y+15),"NORTH ↑     • You     ◆ Opportunity",Color("#d1d6c5"),11)
