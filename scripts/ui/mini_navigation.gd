extends Control
const Valley=preload("res://scripts/core/valley.gd")
# Small read-only tactical inset. Full interactive planning remains in Field Guide.
const Layout=preload("res://scripts/core/world_layout.gd")
const SafeArea=preload("res://scripts/ui/safe_area.gd")
var session
var shown:=false
const DIM:=Vector2(132,152)
## Distance from the viewport's bottom edge to the minimap's bottom edge (Stage 0, B2):
## set by the world so the map sits above the joystick ring and the interaction pill.
var clear_from_bottom:=346.0-DIM.y
func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	get_viewport().size_changed.connect(_position)
	_position()
	hide()
func _position() -> void:
	var m:=SafeArea.margins(get_viewport())
	offset_left=m.x
	offset_right=m.x+DIM.x
	offset_left=m.x
	offset_bottom=-clear_from_bottom
	offset_top=offset_bottom-DIM.y

## Places the map with its bottom edge `clearance` px above the viewport bottom; returns
## the top edge in viewport pixels so the caller can check it clears the top HUD.
func place(clearance: float) -> float:
	if not is_equal_approx(clearance,clear_from_bottom):
		clear_from_bottom=clearance
		_position()
	return get_viewport().get_visible_rect().size.y-clearance-DIM.y
func refresh(world,allowed: bool) -> void:
	session=world
	shown=allowed
	visible=allowed
	if allowed:
		queue_redraw()
func point(p: Vector3) -> Vector2:
	return Vector2(9,22)+(Vector2(p.x,p.z)-Vector2(Valley.WORLD_MIN,Valley.WORLD_MIN))/Valley.size()*114.0
func area(rect: Rect2) -> Rect2:
	return Rect2(point(Vector3(rect.position.x,0,rect.position.y)),rect.size/Valley.size()*114.0)
func _draw() -> void:
	if session==null or not shown:
		return
	draw_rect(Rect2(Vector2.ZERO,DIM),Color(0.045,0.09,0.068,0.83))
	draw_rect(Rect2(Vector2.ZERO,DIM),Color("#82957a"),false,1.0)
	var font:=ThemeDB.fallback_font
	draw_string(font,Vector2(9,16),"FIELD   N ↑",HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("#e7d2a3"))
	for c in Valley.all_sections():
		var tile:=area(Valley.section_rect(c))
		draw_rect(tile.grow(-0.4),Color("#4f6d50") if session.settlement.owned.has(c) else (Color("#283c32") if session.settlement.is_revealed(c) else Color("#0d1411")))
	draw_rect(area(Rect2(6,-14,8,6)),Color("#8d5c4c"))
	for resource in session.sim.resource_nodes:
		if session.sim.fields.units_of(str(resource["id"]))<=0 or not session.settlement.is_revealed(Valley.section_at(resource["position"])):
			continue
		var color: Color={"wood":Color("#a0cd88"),"scrap":Color("#b3cbd0"),"food":Color("#e0b663")}[resource["kind"]]
		draw_circle(point(resource["position"]),1.2,color)
	for b in session.settlement.buildings:
		draw_rect(area(b["rect"]),Color("#8c9c8a"))
	for id in session.sim.neighbors.order:
		if session.sim.neighbors.found(id):
			draw_rect(area(session.sim.neighbors.footprint(session.sim.neighbors.data,session.sim.neighbors.places[id]["section"])),Color("#d1b46a"))
	for nest in session.sim.nests.nests:
		if not nest["cleared"] and session.settlement.is_revealed(nest["section"]):
			var nc: Vector3=nest["center"]
			draw_rect(area(Rect2(nc.x-2.5,nc.z-2.5,5,5)),Color("#c0634e"))
	for i in range(session.risk.sites.size()):
		if session.risk.site_state[i]=="open":
			var p:=point(session.risk.sites[i])
			draw_colored_polygon(PackedVector2Array([p+Vector2(0,-3),p+Vector2(3,0),p+Vector2(0,3),p+Vector2(-3,0)]),Color("#e1ad63"))
	draw_rect(area(Rect2(-2,-3.5,4,3)),Color("#e2cda0"))
	draw_circle(point(Layout.HQ_PAD),3.4,Color("#b9de9d"))
	var player_pos:=point(session.player.position)
	if session.guided_return:
		var prev:=player_pos
		for waypoint in session.return_route:
			var next:=point(waypoint)
			draw_line(prev,next,Color("#f0ce81"),1.3,true)
			prev=next
	draw_circle(player_pos,4.0,Color("#101d16"))
	draw_circle(player_pos,2.8,Color("#fff2d4"))
	var face:=Vector2(session.player.facing.x,session.player.facing.z)
	draw_line(player_pos,player_pos+face*7,Color("#fff2d4"),1.5,true)
	var label: String="HQ %.0fm" % Vector2(session.player.position.x-Layout.HQ_PAD.x,session.player.position.z-Layout.HQ_PAD.z).length()
	draw_string(font,Vector2(9,147),label,HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("#dae3d1"))
