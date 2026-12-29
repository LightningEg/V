extends RefCounted
const Ledger = preload("res://scripts/core/slice_inventory.gd")
const Content = preload("res://scripts/core/content.gd")
const Layout = preload("res://scripts/core/world_layout.gd")
const Valley = preload("res://scripts/core/valley.gd")
const Land = preload("res://scripts/sim/sim_land.gd")
const Hubs = preload("res://scripts/sim/sim_hubs.gd")
const MAX_SAVED_SITES := 16
## Pieces that are built as whole sides (sim_walls). So many of them at a time: the other places stay free.
const LINE_KINDS := ["wall","gate"]
const LINE_SITES := 10
## Building places that walls being raised leave free.
const LINE_LEAVES := 4
## What stands in the row of the wall, one cell each: beside it nobody keeps elbow room. A gate or a tower is also
## built on top of a standing wall (owner, 2026-12-23: "a gate, or a tower can be built on top of the wall. So
## basically like they combine together"): the wall stays below it and its strength counts ("base" = its level).
const ROW_KINDS := ["wall","guard_tower","fire_tower","cannon_tower","mortar_tower"]
const ON_WALL := ["gate","guard_tower","fire_tower","cannon_tower","mortar_tower"]
const EDGE_ONLY := "Walls and towers stand on the edge of your land."
const EDGE_KEPT := "Kept for walls"
const SOMEBODY := "Somebody is in the way"
const GRID := 24
const SECTION := 8
const LIMIT := 24.0
const STEP := 2.0
const HQ := Vector3(0,0,4)
const GOALS := {"wood":Vector3(-9.65,0,3.5),"scrap":Vector3(11.35,0,0.5),"food":Vector3(-9.65,0,-4.5),"guard":Vector3(3.5,0,-5.5),"gate":Vector3(0,0,-7.5)}
## Land 0 only: where the first gatherers of the two far home fields went.
const EXTRA_GOALS := {Vector2i(0,0):{"wood":Vector3(-13,0,-14.5)},Vector2i(2,2):{"scrap":Vector3(13,0,13.5)}}
## Footprints of the three v0.20 buildings (kept exactly); every other building uses its content size.
const TYPES := {"depot":Vector2i(1,2),"workshop":Vector2i(2,2)}
## Buildings that store goods (warehouse and the gathering huts) and the good a hut collects.
const HOLDER_KINDS := ["depot","warehouse","drop_point","camp"]
## The stores goods stay in (hubs). A Drop point is a door to them, a Camp only collects.
const STORE_KINDS := ["depot","warehouse"]
var ledger: Ledger
var cfg: Dictionary
## Which section is what in this run (sim_land.gd).
var land: Land
var extra_goals: Dictionary={}
var owned := {Vector2i(1,1):true}
## Phase A fog: sections the hero has seen. The nine home sections always count as revealed.
var revealed: Dictionary={}
## Phase D: sections holding an uncleared infected nest (section -> nest name); set by sim_nests.
var nest_sections: Dictionary={}
## Where people of their own live: never comes along with a claim.
var village_sections: Dictionary={}
var buildings: Array[Dictionary]=[]
## Construction sites (layout only: kind, anchor, cells, rect, access, id). Progress lives in sim sites.
var sites: Array[Dictionary]=[]
## Unfunded footprints in queue order. They do not participate in navigation.
var plans: Array[Dictionary]=[]
## Upgrades that wait for their goods, oldest first: {id, kind, anchor} (owner, 2026-12-26: "I can press on upgrade and
## it wait for queue. If the game cannot find material it goes for the next building").
var raises: Array[Dictionary]=[]
var plan_problems := {}
var reserved := {}
var occupied := {}
var obstacles: Array[Rect2]=[]
var hero_obstacles: Array[Rect2]=[]
## Cells with a live resource node (tree, scrap pile, bush): not buildable until gathered (Phase 3).
var node_cells := {}
var nav: AStarGrid2D
var worker_nav: AStarGrid2D
var hero_nav: AStarGrid2D
var calm_nest_centers: Array[Vector2] = []
var calm_nest_radius := 0.0
var last_result := ""
var revision := 0
## Finds in the world that are still there, and what they are called (threats.gd keeps both).
var opportunity_points: Array[Vector3]=[]
var opportunity_names: Array[String]=[]
var restoring_layout:=false
## Set by sim_skills (Town): how much more every store holds, and what new land costs, as a share.
var store_factor:=1.0
var land_share:=1.0
## Test fixtures only: lets a retired kind (lamp post) be placed so the old night rules can be checked.
var allow_retired:=false
## Blueprints in the settlement (the starting crate, village friendship, ruins in Phase 3).
var blueprints: Dictionary={}
## Settlement progress for housing and milestones.
var tier:="survivors"
## Paved cells (2x2 m settlement cells) and the A* weights path tiers give (nav point -> scale).
var paved: Dictionary={}
var path_scale: Dictionary={}

func _init(stock: Ledger, settings: Dictionary, ground: Land=null) -> void:
	ledger=stock
	cfg=settings
	land=ground
	if land==null:
		land=Land.new()
		land.configure(cfg["content"])
	if land.number==0:
		extra_goals=EXTRA_GOALS
	# Actual static collider bounds; padded navigation and reserved construction cells.
	# Only what stands on a cell keeps it: the outer ring belongs to the walls, so every other cell counts.
	for solid in [Rect2(-2,-3.5,4,3),Rect2(3.5,3,3,2)]: # HQ and the tent of the newcomers
		obstacles.append(solid)
		_reserve_rect(solid)
	# The yard before HQ, where everything is handed in. Nothing else is kept free: what blocks a cell can be seen.
	_reserve_rect(Rect2(-1.9,0.1,3.8,5.8))
	for c in [Vector2i(15,13),Vector2i(15,14)]: # the tent only touches these: the first east wall closes past them
		reserved.erase(c)
	reserve_places()
	for id in cfg["content"]["buildings"].get("starting_blueprints",[]):
		blueprints[id]=true
	_rebuild_nav()

## Nothing is built on a special place.
func reserve_places() -> void:
	for c in land.blocked_cells():
		reserved[c]=true

func _reserve_rect(rect: Rect2) -> void:
	var low:=Vector2i(maxi(Valley.CELL_MIN,floori((rect.position.x+LIMIT)/STEP)-1),maxi(Valley.CELL_MIN,floori((rect.position.y+LIMIT)/STEP)-1))
	var high:=Vector2i(mini(Valley.CELL_MAX,ceili((rect.end.x+LIMIT)/STEP)+1),mini(Valley.CELL_MAX,ceili((rect.end.y+LIMIT)/STEP)+1))
	for x in range(low.x,high.x+1):
		for y in range(low.y,high.y+1):
			var c := Vector2i(x,y)
			if cell_rect(c).intersects(rect):
				reserved[c]=true

## Townspeople walk around fixed ground; the hero walks through everything but the valley edge.
func _add_static(rect: Rect2,blocks_hero: bool=false) -> void:
	obstacles.append(rect)
	if blocks_hero:
		hero_obstacles.append(rect)
		hero_nav=null
	_reserve_rect(rect.grow(0.25))

func cell_rect(c: Vector2i) -> Rect2:
	return Rect2(Vector2(c)*STEP-Vector2(LIMIT,LIMIT),Vector2(STEP,STEP))

## Settlement cell (2 m) containing a world point, or (-1,-1) outside the map.
func cell_at(p: Vector3) -> Vector2i:
	var c:=Vector2i(floori((p.x+LIMIT)/STEP),floori((p.z+LIMIT)/STEP))
	return c if valid_cell(c) else Vector2i(-1,-1)

## Path tiers make walking cheaper for A*: every nav point of a path cell gets weight 1/(1+bonus).
## Existing routes stay valid (workers pick the cheaper way on their next trip).
func apply_path_weights(bonuses: Dictionary) -> void:
	var had:=path_scale
	_judged=null
	path_scale={}
	for c in bonuses:
		var base:=Vector2i(c.x*2,c.y*2)
		for dx in range(2):
			for dy in range(2):
				path_scale[base+Vector2i(dx,dy)]=1.0/(1.0+float(bonuses[c]))
	if not path_scale.has_all(had.keys()):
		_made_of={} # what is no path any more only leaves with a new map
	for grid in [nav,worker_nav,hero_nav]:
		if grid==null:
			continue
		for point in path_scale:
			if not grid.is_point_solid(point):
				grid.set_point_weight_scale(point,float(path_scale[point]))
		grid.set_meta("routes",{})
		grid.set_meta("toward",{})

func cell_center(c: Vector2i) -> Vector3:
	var p:=cell_rect(c).get_center()
	return Vector3(p.x,0,p.y)

func section_of(c: Vector2i) -> Vector2i:
	return Vector2i(floori(float(c.x)/SECTION),floori(float(c.y)/SECTION))

## Any 2 m cell of the valley (Valley.CELL_MIN..CELL_MAX, below 0 too; the home town is 0..23).
func valid_cell(c: Vector2i) -> bool:
	return c.x>=Valley.CELL_MIN and c.y>=Valley.CELL_MIN and c.x<=Valley.CELL_MAX and c.y<=Valley.CELL_MAX

func is_revealed(section: Vector2i) -> bool:
	return Valley.is_home(section) or revealed.has(section)

## Home is always known, so the fog never records it.
func reveal(section: Vector2i) -> void:
	if not Valley.is_home(section):
		revealed[section]=true

## Reveal the section a point is in and any section within `radius` m of it. Returns the newly
## revealed sections (fog lifts only by walking; nothing is revealed while the app is closed).
func reveal_around(p: Vector3, radius: float) -> Array:
	var fresh: Array=[]
	for dx in [-radius,0.0,radius]:
		for dz in [-radius,0.0,radius]:
			var s:=Valley.section_at(Vector3(p.x+dx,0,p.z+dz))
			if Valley.valid_section(s) and not is_revealed(s) and not fresh.has(s):
				fresh.append(s)
	for s in fresh:
		revealed[s]=true
	if not fresh.is_empty():
		revision+=1
	return fresh

## A section's name and what it offers in this run.
func region_info(section: Vector2i) -> Array:
	return land.info(section)

## Why a section cannot be claimed right now ("" when it can): the checklist the claim card shows.
func claim_problems(section: Vector2i,assigned: bool) -> Array:
	if owned.has(section):
		return ["You own this land."]
	if not Valley.valid_section(section):
		return ["Outside the valley."]
	return _claim_gate_problems(section,assigned)+claim_goods_lines(section)

## Every claim step that is not about goods (fog, nest, touching land).
func _claim_gate_problems(section: Vector2i,_assigned: bool) -> Array:
	var out: Array=[]
	if not is_revealed(section):
		out.append("Explore it first: walk there to lift the fog.")
	elif nest_in(section)!="":
		out.append("Clear the %s first (fight the infected there)." % nest_in(section))
	if section==land.pass_at():
		out.append("The road stays free.")
	elif not land.squares(section).any(touches):
		out.append("It must touch land you own.")
	return out

## What a price is short of, and where the rest is: "Short: metal 3/5 (2 kept for building sites)".
func short_words(cost: Dictionary) -> String:
	var out: PackedStringArray=[]
	for good in cost:
		var free:=ledger.available(good)
		if free>=int(cost[good]):
			continue
		var why: PackedStringArray=[]
		var sites:=mini(ledger.stock_of(good),ledger.site_reserved_total(good))
		if sites>0:
			why.append("%d kept for building sites" % sites)
		var reserve:=mini(ledger.stock_of(good)-sites,int(ledger.reserves.get(good,0)))
		if reserve>0:
			why.append("%d kept as reserve" % reserve)
		var bag:=int(ledger.cargo_snapshot().get(good,0))
		if bag>0:
			why.append("%d in your backpack" % bag)
		out.append("%s %d/%d%s" % [str(good).replace("_"," "),free,int(cost[good])," (%s)" % ", ".join(why) if not why.is_empty() else ""])
	return "Short: "+", ".join(out) if not out.is_empty() else "Insufficient surplus resources."

## Stage 1 (G1): the goods side of the claim checklist, one fact line per short good
## ("Wood 14/30 spendable (24 stored, 10 kept as reserve)"), plus what fills storage when the
## missing goods cannot fit. Empty when the claim is affordable.
func claim_goods_lines(section: Vector2i=Vector2i(1,1)) -> Array:
	var out: Array=[]
	var payment:=claim_cost(section)
	var stock:=ledger.stock_snapshot()
	var missing:=0
	for kind in payment:
		var spendable:=ledger.available(kind)
		if spendable>=int(payment[kind]):
			continue
		missing+=int(payment[kind])-spendable
		var parts: PackedStringArray=["%d stored" % int(stock.get(kind,0))]
		if int(ledger.reserves.get(kind,0))>0:
			parts.append("%d kept as reserve" % int(ledger.reserves[kind]))
		if ledger.site_reserved_total(kind)>0:
			parts.append("%d promised to building sites" % ledger.site_reserved_total(kind))
		out.append("%s %d/%d spendable (%s)" % [str(kind).capitalize(),spendable,int(payment[kind]),", ".join(parts)])
	var free:=ledger.free_storage()
	if missing>free:
		var used:=ledger.stock_total()
		var cap:=ledger.storage_capacity
		var head:="Storage full %d/%d" % [used,cap] if free<=0 else "Storage %d/%d has room for %d of the %d still needed" % [used,cap,free,missing]
		var fillers:=_storage_fillers(payment)
		out.append(head+(" · %s fill it" % fillers if fillers!="" else ""))
	return out

## The goods taking the room a claim needs: the largest stocks beyond what the claim itself uses.
func _storage_fillers(payment: Dictionary) -> String:
	var stock:=ledger.stock_snapshot()
	var extra:={}
	for kind in stock:
		var keep:=ledger.site_reserved_total(kind)
		if payment.has(kind):
			keep+=int(payment[kind])+int(ledger.reserves.get(kind,0))
		if int(stock[kind])-keep>0:
			extra[kind]=int(stock[kind])-keep
	var kinds: Array=extra.keys()
	kinds.sort_custom(func(a,b): return int(extra[a])>int(extra[b]) or (int(extra[a])==int(extra[b]) and str(a)<str(b)))
	var names: PackedStringArray=[]
	for kind in kinds.slice(0,3):
		names.append("%s %d" % [str(kind).replace("_"," "),int(stock[kind])])
	if names.size()<=1:
		return "".join(names)
	return ", ".join(names.slice(0,names.size()-1))+" and "+names[names.size()-1]

## Stage 1 (G1): is a land claim waiting only for goods? True when some section next to owned land
## passes every other claim step. Derived each time from the world, never saved. `can_pay` (section -> bool)
## says whether the town can pay the claim's coins (outer valley land costs coins); a section it cannot
## pay for is not pending. Without it, only the goods count.
## Owner decision "Houses first" (Stage 1 finish B): the town only saves for the claim once every built
## house is supplied. `houses_stocked` is false while a house waits on goods; the claim is then not
## pending (claim_held_for_houses says why). Derived only.
func claim_pending(assigned: bool, can_pay: Callable = Callable(), houses_stocked: bool = true) -> bool:
	return houses_stocked and claim_waits_for_goods(assigned, can_pay)

## A claim would be saved for, but a built house still waits on goods: "Saving after houses are stocked".
func claim_held_for_houses(assigned: bool, can_pay: Callable = Callable(), houses_stocked: bool = true) -> bool:
	return not houses_stocked and claim_waits_for_goods(assigned, can_pay)

## Some section next to owned land passes every claim step but the goods (and the coins, with can_pay). Land in the rim
## (Valley.depth) is never saved for by itself: going out there is up to the player.
func claim_waits_for_goods(assigned: bool, can_pay: Callable = Callable()) -> bool:
	# Automatic stockpiling stays opt-in through the original opening.
	# This policy never restricts direct purchases on the map.
	if not has_store() or not opening_complete(assigned):
		return false
	for section in owned:
		for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var next: Vector2i=section+d
			if adjacent(next) and not Valley.is_rim(next) and _claim_gate_problems(next,assigned).is_empty() and (not can_pay.is_valid() or bool(can_pay.call(next))):
				return true
	return false

## Every claim step but the goods is done for this section (the claim card's saving line applies to it).
func claim_gates_clear(section: Vector2i, assigned: bool) -> bool:
	return not owned.has(section) and Valley.valid_section(section) and _claim_gate_problems(section,assigned).is_empty()

## What the town is saving up for (good -> units to spend): the pending claim's cost plus the cost
## of the first waiting plan, and of every good at least as much as any one thing in line costs (so none of them
## waits only because it is not the first). The job board keeps this, plus the reserve, free of other uses.
## "Houses first": the claim's cost only counts once every built house is supplied (houses_stocked).
func pending_need(assigned: bool, can_pay: Callable = Callable(), houses_stocked: bool = true) -> Dictionary:
	var need:={}
	if claim_pending(assigned, can_pay, houses_stocked):
		need=cost("claim")
	if not plans.is_empty():
		var head:=price(str(plans[0]["kind"]),plans[0]["anchor"])
		for kind in head:
			need[kind]=int(need.get(kind,0))+int(head[kind])
	var known:={}
	for row in waiting():
		if known.has(_alike(row)): # the most that one of them takes counts, so a second one of the same adds nothing
			continue
		known[_alike(row)]=true
		var one:=waiting_price(row)
		for kind in one:
			need[kind]=maxi(int(need.get(kind,0)),int(one[kind]))
	return need

## Rows of waiting() with the same answer cost the same: a hundred walls in line are priced once.
func _alike(row: Dictionary) -> Array:
	return [row["kind"],int(row.get("level_to",1)),section_of(row["anchor"]),fallen.get(row["anchor"],"")==row["kind"]]

## waiting_price for each of these rows, in their order.
func waiting_prices(rows: Array) -> Array:
	var known:={}
	return rows.map(func(row):
		var key:=_alike(row)
		if not known.has(key):
			known[key]=waiting_price(row)
		return known[key])

func footprint(kind: String, anchor: Vector2i, rotated: bool) -> Array[Vector2i]:
	var result: Array[Vector2i]=[]
	var size:=kind_size(kind)
	if size==Vector2i.ZERO:
		return result
	if rotated:
		size=Vector2i(size.y,size.x)
	for x in range(size.x):
		for y in range(size.y):
			result.append(anchor+Vector2i(x,y))
	return result

func kind_size(kind: String) -> Vector2i:
	if TYPES.has(kind):
		return TYPES[kind]
	var spec:=Content.building(cfg["content"],kind)
	if spec.is_empty():
		return Vector2i.ZERO
	return Vector2i(int(spec["size"][0]),int(spec["size"][1]))

func spec(kind: String) -> Dictionary:
	return Content.building(cfg["content"],kind)

func max_level(kind: String) -> int:
	return mini(saved_levels(kind),int(spec(kind).get("top_level",99)))

## Levels that may stand in a save: a kind that lost its upgrades (`top_level`) can still stand there raised.
func saved_levels(kind: String) -> int:
	var s:=spec(kind)
	return s["levels"].size() if not s.is_empty() else 0

func level_spec(kind: String,level: int) -> Dictionary:
	var s:=spec(kind)
	if s.is_empty() or level<1 or level>s["levels"].size():
		return {}
	return s["levels"][level-1]

## Historical content ordering only. Population tier does not determine placement.
func unlock_rank(kind: String) -> int:
	var rank:=Content.tier_rank(str(spec(kind).get("unlock","start")))
	return maxi(rank,0)

func has_blueprint(kind: String) -> bool:
	var s:=spec(kind)
	return not s.is_empty() and (not s["requires_blueprint"] or blueprints.has(kind))

## Owner (2026-12-20): any blueprint can be bought at HQ, paid from storage (reserves and site
## promises stay protected: one atomic ledger transaction). Villages and frontier finds still give them too.
func blueprint_cost(kind: String) -> Dictionary:
	var s:=spec(kind)
	var cost: Variant=s.get("blueprint_cost",{})
	var out:={}
	if s.get("requires_blueprint",false) and cost is Dictionary:
		for good in cost:
			out[str(good)]=int(cost[good])
	return out

func blueprint_shortfall(kind: String) -> Dictionary:
	var missing:={}
	var cost:=blueprint_cost(kind)
	for good in cost:
		var gap:=int(cost[good])-ledger.available(str(good))
		if gap>0:
			missing[good]=gap
	return missing

func buy_blueprint(kind: String) -> bool:
	var s:=spec(kind)
	var name:=str(s.get("name",kind.replace("_"," ").capitalize()))
	if s.is_empty() or not s.get("requires_blueprint",false):
		last_result="%s needs no blueprint." % name
		return false
	if blueprints.has(kind):
		last_result="You already own the %s blueprint." % name
		return false
	var cost:=blueprint_cost(kind)
	var missing:=blueprint_shortfall(kind)
	if not missing.is_empty() or not ledger.transact(cost,{}):
		var parts: PackedStringArray=[]
		for good in missing:
			parts.append("%d %s" % [int(missing[good]),str(good).replace("_"," ")])
		last_result="The %s blueprint needs %s more in storage." % [name,", ".join(parts)] if not parts.is_empty() else "The %s blueprint could not be paid." % name
		return false
	blueprints[kind]=true
	revision+=1
	last_result="%s blueprint bought. Tap its card to build." % name
	return true

func grant_blueprint(kind: String) -> bool:
	var s:=spec(kind)
	if s.is_empty() or not s["requires_blueprint"]:
		return false
	blueprints[kind]=true
	return true

## Which map sections a region tag (farmland, shore) covers.
func region_sections(tag: String) -> Array:
	return land.tagged(tag)

func building_rect(cells: Array) -> Rect2:
	var first: Vector2i=cells[0]
	var rect:=cell_rect(first)
	for c in cells:
		rect=rect.merge(cell_rect(c))
	# Leave a small visible setback from cell edges.
	return rect.grow(-0.15)

func _goods_text(costs: Dictionary) -> String:
	var parts: PackedStringArray=[]
	for good in costs:
		parts.append("%d %s" % [int(costs[good]),good])
	return ", ".join(parts)

## Places where a building was destroyed: anchor -> kind. The same one costs half there, once (what can still be used
## lies around), so a town that lost something gets back on its feet.
var fallen: Dictionary={}
## What a building costs at this place (less on old foundations too, see sim_land).
func price(kind: String,anchor: Vector2i,level: int=1) -> Dictionary:
	return _shared(cost(kind,level),kind,anchor,level)

## What a site that is under way was to cost: written down when it began, the price moves on afterwards.
func site_price(item: Dictionary) -> Dictionary:
	if item.has("price"):
		return item["price"]
	var level:=int(item.get("level_to",1))
	return _shared(base_cost(item["kind"],level),item["kind"],item["anchor"],level)

func _shared(full: Dictionary,kind: String,anchor: Vector2i,level: int) -> Dictionary:
	var share:=0.5 if level==1 and fallen.get(anchor,"")==kind else land.building_share(section_of(anchor),str(spec(kind).get("role","")))
	if level>1:
		share*=raise_share
	if share==1.0:
		return full
	var less:={}
	for good in full:
		less[good]=ceili(float(full[good])*share)
	return less

## ONE LEVEL PER KIND (owner, 2026-12-24: "make the upgrades costly but apply to all machines old and new"). Raising a
## Sawmill raises every Sawmill, and one built later starts at that level. Only walls, gates and towers go one by one.
## What is raised stays raised when the last one is taken down.
var kind_levels: Dictionary = {}
func level_together(kind: String) -> bool:
	return not is_defence(kind) and max_level(kind)>1

func kind_level(kind: String) -> int:
	return buildings.reduce(func(most,b): return maxi(most,int(b.get("level",1))) if b["kind"]==kind else most,int(kind_levels.get(kind,1)))

## Everything of a kind to one level. One with an old upgrade site of its own waits for that.
func _lift(kind: String,level: int) -> void:
	kind_levels[kind]=maxi(level,int(kind_levels.get(kind,1)))
	for b in buildings:
		if b["kind"]==kind and int(b.get("level",1))<level and not sites.any(func(s): return s["anchor"]==b["anchor"]):
			b["level"]=level
			_register_holder(b)

## Games from before had machines of one kind at different levels: all rise to the highest for free.
func level_out() -> void:
	var seen:={}
	for b in buildings:
		if not seen.has(b["kind"]) and level_together(b["kind"]) and kind_level(b["kind"])>1:
			_lift(b["kind"],kind_level(b["kind"]))
		seen[b["kind"]]=true
	revision+=1

## Is this kind being raised right now? The site, or {}.
func raise_of(kind: String) -> Dictionary:
	for site in sites:
		if site["kind"]==kind and site.get("upgrade",false):
			return site
	return {}

## How many of a kind stand or are being built (for the price of the next).
func copies(kind: String) -> int:
	var count:=0
	for list in [buildings,sites]:
		for b in list:
			if b["kind"]==kind and not b.get("upgrade",false):
				count+=1
	return count

## What a level or one more of a kind costs now: a level counts for all of them, and every further one costs more
## than the last (balance.json by_kind). So more of something is one big step, not another ten machines.
func _times(kind: String,level: int,standing: int) -> float:
	if spec(kind).is_empty() or is_defence(kind):
		return 1.0
	var rules: Dictionary=cfg["by_kind"]
	if level>1:
		return float(rules["raise"][mini(level,rules["raise"].size())-1])
	return minf(float(rules["most"]),pow(float(rules["copy"].get(str(spec(kind).get("role","")),1.0)),standing))

func cost(kind: String,level: int=1) -> Dictionary:
	var result:=base_cost(kind,level)
	if kind=="claim":
		return result
	var times:=_times(kind,level,copies(kind) if level==1 else 0)
	if times!=1.0:
		for good in result:
			result[good]=ceili(float(result[good])*times-0.0001)
	return result

func base_cost(kind: String,level: int=1) -> Dictionary:
	var result: Dictionary={}
	var source: Dictionary
	if kind=="claim":
		return claim_cost_for(owned.size())
	else:
		source=level_spec(kind,level).get("cost",{})
	for k in Ledger.KINDS:
		if source.has(k):
			result[k]=int(source[k])
	return result

## M4-11: the claim cost grows gently with the land you own: the base (balance.json expansion) plus
## expansion.step for every expansion.step_sections sections owned (owning 12, the 13th claim costs
## 45 wood, 29 scrap, 6 food). Derived from `owned`, never saved.
func claim_cost_for(owned_count: int) -> Dictionary:
	var source: Dictionary=cfg["expansion"]
	var every:=int(source.get("step_sections",0))
	var steps:=floori(float(maxi(owned_count,0))/float(every)) if every>0 else 0
	var step: Dictionary=source.get("step",{})
	var result: Dictionary={}
	for k in Ledger.KINDS:
		if source.has(k) or step.has(k):
			result[k]=int(source.get(k,0))+int(step.get(k,0))*steps
	for k in result: # the skill Cheap land, on top of everything else
		result[k]=ceili(float(result[k])*land_share)
	return result

## What this piece of land costs. Home and the ring round it cost the same; in the rim it is more of that and goods
## of the deeper chains on top (expansion.rim: one row for the rim, one for the far side of it).
## With a second square it is a quarter more.
func claim_cost(section: Vector2i) -> Dictionary:
	var result:=_claim_cost(section)
	var share: float=land.price_share(section) # its nest fell fast, or a Pioneer was there
	if share<1.0:
		for k in result:
			result[k]=ceili(float(result[k])*share)
	if with_it(section)!=NO_SQUARE:
		for k in result:
			result[k]=ceili(float(result[k])*float(land.data["with_it"]["price"]))
	return result

const NO_SQUARE:=Vector2i(999,999)
## The second square of this land, taken by the same claim (sim_land.squares). A land that is one square by itself (a game
## from before, or what was left over) takes a free one of its belt beside it, the same kind first, and makes it its own.
func with_it(section: Vector2i) -> Vector2i:
	if not land.has_jobs() or section==land.HQ or section==land.pass_at():
		return NO_SQUARE
	var all: Array=land.squares(section)
	if all.size()>1:
		return NO_SQUARE if owned.has(all[1]) else all[1]
	var best:=NO_SQUARE
	var best_worth:=-1
	for d in land.STEPS:
		var s: Vector2i=section+d
		if not land.same_belt(section,s) or s==land.HQ or s==land.pass_at() or owned.has(s) or not is_revealed(s) or nest_sections.has(s) or village_sections.has(s) or land.squares(s).size()>1:
			continue
		var worth:=2 if land.type_of(s)==land.type_of(section) else 1
		if worth>best_worth:
			best=s
			best_worth=worth
	return best

func _claim_cost(section: Vector2i) -> Dictionary:
	var result:=cost("claim")
	if not Valley.is_rim(section):
		return result
	var row: Dictionary=cfg["expansion"]["rim"][Valley.depth(section)-2]
	for k in Ledger.KINDS:
		var many:=ceili(float(result.get(k,0))*float(row["times"]))+ceili(float(row["goods"].get(k,0))*land_share)
		if many>0:
			result[k]=many
	return result

func build_work(kind: String,level: int=1) -> int:
	return int(level_spec(kind,level).get("build_work",1))

func has_building(kind: String) -> bool:
	for b in buildings:
		if b["kind"]==kind:
			return true
	return false

## The v0.20 gear gate: anywhere with a workbench (workshop or ammo bench).
func has_workbench() -> bool:
	return has_building("workshop") or has_building("ammo_bench")

func opening_complete(assigned: bool) -> bool:
	var p:=ledger.deposited_snapshot()
	var goal: Dictionary=cfg["objectives"]["first_deposit"]
	return assigned and int(p["wood"])>=int(goal["wood"]) and int(p["scrap"])>=int(goal["scrap"])

func adjacent(section: Vector2i) -> bool:
	if not Valley.valid_section(section) or section==land.pass_at() or owned.has(section) or not is_revealed(section):
		return false
	return land.squares(section).any(touches)

## The nest that lives in this land, in either half ("" = none).
func nest_in(section: Vector2i) -> String:
	for s in land.squares(section):
		if nest_sections.has(s):
			return str(nest_sections[s])
	return ""

func touches(section: Vector2i) -> bool:
	return [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN].any(func(d): return owned.has(section+d))

func claim(section: Vector2i,_assigned: bool) -> bool:
	if nest_in(section)!="" and is_revealed(section):
		last_result="Clear the %s first." % nest_in(section)
		return false
	if not adjacent(section):
		last_result="Explore it first (walk there)." if Valley.valid_section(section) and not is_revealed(section) and not owned.has(section) else "Select an adjacent unowned section."
		return false
	var payment:=claim_cost(section)
	if not ledger.transact(payment,{}):
		last_result="Claim needs surplus goods: "+_goods_text(payment)+". "+" · ".join(claim_goods_lines(section))
		return false
	owned[section]=true
	revision+=1
	last_result=region_info(section)[0]+" claimed · "+region_info(section)[1]
	return true

## The job of a land you own. Stores that hold more than they could without it keep it until there is room.
func give_job(section: Vector2i,job: String) -> Dictionary:
	if not land.has_jobs() or not land.data["jobs"].has(job) or not owned.has(section) or section==land.HQ:
		return {"ok":false,"reason":"Pick a land of yours first."}
	var before: String=land.job_of(section)
	if before==job:
		return {"ok":true,"reason":""}
	var all: Array=land.squares(section).filter(func(s): return owned.has(s))
	var had: Dictionary=land.jobs.duplicate()
	for s in all:
		land.jobs[s]=job
	for b in buildings:
		if all.has(section_of(b["anchor"])) and b["kind"] in STORE_KINDS and holder_capacity_of(b)<ledger.holder_total(holder_id(b["kind"],b["anchor"])):
			land.jobs=had
			return {"ok":false,"reason":"Its stores are too full for that"}
	for b in buildings:
		if all.has(section_of(b["anchor"])):
			_register_holder(b)
	revision+=1
	return {"ok":true,"reason":"%s: %s" % [land.data["jobs"][job]["name"],land.data["jobs"][job]["text"]]}

## A land was raised: its stores hold more at once, and whoever kept figures of it looks again.
func land_changed(section: Vector2i) -> void:
	var all: Array=land.squares(section)
	for b in buildings:
		if all.has(section_of(b["anchor"])):
			_register_holder(b)
	revision+=1

## The maps of the last town a save was checked with. Saving the same town again (every few seconds) needs no new
## ones: such a town is only asked whether people can reach a place, never which way they go, and is thrown away.
static var _checked_navs:={}
## `wall`: what is extra is a piece of wall.
func _make_nav(extra: Array, avoid_nests: bool=false, block_buildings: bool=true, wall: bool=false) -> AStarGrid2D:
	if not trust_repeat or not extra.is_empty():
		return _new_nav(extra,avoid_nests,block_buildings,wall)
	var made_of:=[_nav_blocks(block_buildings),_walls().keys(),calm_nest_centers if avoid_nests else [],calm_nest_radius]
	var which:=int(avoid_nests)+2*int(block_buildings)
	if not _checked_navs.has(which) or _checked_navs[which][0]!=made_of:
		_checked_navs[which]=[made_of.duplicate(true),_new_nav(extra,avoid_nests,block_buildings)]
	return _checked_navs[which][1]

## Room kept free round a building, so a way never scrapes along it.
const ELBOW:=0.7
func _nav_blocks(block_buildings: bool) -> Array:
	var blocks:=(obstacles if block_buildings else hero_obstacles).duplicate()
	if block_buildings:
		for b in buildings:
			if b["kind"]!="gate":
				blocks.append(b["rect"])
		for site in sites:
			if not site.get("walkable",false) and site["kind"]!="gate":
				blocks.append(site["rect"])
	return blocks

## The walls people build: their rects. Beside them nobody keeps the elbow room of other buildings. So a hole one
## cell wide in a row of them is a way through, with a gate in it, with none yet or with none any more; and in which
## order a town was built, or lost a piece, never decides who can pass where.
func _walls() -> Dictionary:
	var walls:={}
	for b in buildings+sites:
		if b["kind"] in ROW_KINDS:
			walls[b["rect"]]=true
	return walls

func _new_nav(extra: Array, avoid_nests: bool, block_buildings: bool, wall: bool=false) -> AStarGrid2D:
	var grid:=AStarGrid2D.new()
	grid.region=Rect2i(Valley.NAV_MIN,Valley.NAV_MIN,Valley.NAV_MAX-Valley.NAV_MIN+1,Valley.NAV_MAX-Valley.NAV_MIN+1)
	grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.update()
	var blocks:=_nav_blocks(block_buildings)
	blocks.append_array(extra)
	grid.set_meta("blocks",blocks)
	# The same solid cells once more as plain bytes (1 = solid): the flood in _reach reads these.
	var solid:=PackedByteArray()
	solid.resize(NAV_WIDTH*NAV_WIDTH)
	var free:=PackedByteArray() # the other way round
	free.resize(NAV_WIDTH*NAV_WIDTH)
	free.fill(1)
	for edge in [Rect2i(Valley.NAV_MIN,Valley.NAV_MIN,NAV_WIDTH,1),Rect2i(Valley.NAV_MIN,Valley.NAV_MAX,NAV_WIDTH,1),Rect2i(Valley.NAV_MIN,Valley.NAV_MIN,1,NAV_WIDTH),Rect2i(Valley.NAV_MAX,Valley.NAV_MIN,1,NAV_WIDTH)]:
		grid.fill_solid_region(edge,true)
	for i in NAV_WIDTH:
		solid[i]=1
		solid[i*NAV_WIDTH]=1
		solid[i*NAV_WIDTH+NAV_WIDTH-1]=1
		solid[(NAV_WIDTH-1)*NAV_WIDTH+i]=1
		free[i]=0
		free[i*NAV_WIDTH]=0
		free[i*NAV_WIDTH+NAV_WIDTH-1]=0
		free[(NAV_WIDTH-1)*NAV_WIDTH+i]=0
	var walls:=_walls() if block_buildings else {}
	if wall:
		for rect in extra:
			walls[rect]=true
	grid.set_meta("made_of",_padding(blocks,walls))
	for rect in blocks:
		var padded: Rect2=rect if walls.has(rect) else rect.grow(ELBOW)
		# Cell centres are x-23.5,y-23.5: exactly the cells whose centre Rect2.has_point accepts.
		var low:=Vector2i(maxi(Valley.NAV_MIN+1,ceili(padded.position.x+23.5)),maxi(Valley.NAV_MIN+1,ceili(padded.position.y+23.5)))
		var high:=Vector2i(mini(Valley.NAV_MAX,ceili(padded.end.x+23.5)),mini(Valley.NAV_MAX,ceili(padded.end.y+23.5)))
		if high.x<=low.x or high.y<=low.y:
			continue
		grid.fill_solid_region(Rect2i(low,high-low),true)
		for y in range(low.y,high.y):
			var row: int=(y-Valley.NAV_MIN)*NAV_WIDTH-Valley.NAV_MIN
			for x in range(low.x,high.x):
				solid[row+x]=1
				free[row+x]=0
	if avoid_nests and not calm_nest_centers.is_empty():
		var rings:=_nest_rings()
		grid.set_meta("calm_nests", calm_nest_centers)
		grid.set_meta("calm_at", rings["at"])
		for line in rings["lines"]:
			grid.fill_solid_region(line,true)
			var row: int=(line.position.y-Valley.NAV_MIN)*NAV_WIDTH-Valley.NAV_MIN
			for x in range(line.position.x,line.end.x):
				solid[row+x]=1
				free[row+x]=0
	grid.set_meta("solid",solid)
	grid.set_meta("free",free)
	for point in path_scale:
		if not grid.is_point_solid(point):
			grid.set_point_weight_scale(point,float(path_scale[point]))
	grid.set_meta("routes",{})
	grid.set_meta("toward",{})
	return grid

## The rings round the nests: {lines: a row of map points each, at: section -> centres of the rings that reach into it}.
## The rim has dozens of nests and they hardly ever change, so this is worked out once for all the maps made with them.
var _rings:={}
func _nest_rings() -> Dictionary:
	if _rings.get("centers")==calm_nest_centers and _rings["radius"]==calm_nest_radius:
		return _rings
	var lines: Array[Rect2i]=[]
	var at:={}
	# A half-metre buffer keeps orthogonal one-metre edges outside the ring.
	var radius := calm_nest_radius + 0.5
	for center in calm_nest_centers:
		var extent := Vector3(radius, 0, radius)
		var origin := Vector3(center.x, 0, center.y)
		var low := nav_id(origin - extent)
		var high := nav_id(origin + extent)
		for y in range(low.y, high.y + 1):
			var from := high.x + 1
			var to := low.x - 1
			for x in range(low.x, high.x + 1):
				var point := nav_point(Vector2i(x, y))
				if center.distance_squared_to(Vector2(point.x, point.z)) <= radius * radius:
					from = mini(from, x)
					to = maxi(to, x)
			if to >= from:
				lines.append(Rect2i(from, y, to - from + 1, 1))
		var first := Valley.section_at(origin - extent)
		var last := Valley.section_at(origin + extent)
		for x in range(first.x, last.x + 1):
			for y in range(first.y, last.y + 1):
				if not at.has(Vector2i(x, y)):
					at[Vector2i(x, y)] = []
				at[Vector2i(x, y)].append(center)
	_rings={"centers":calm_nest_centers.duplicate(),"radius":calm_nest_radius,"lines":lines,"at":at}
	return _rings

## The nests whose ring can touch the line between two points on this map.
func _rings_near(a: Vector2,b: Vector2,g: AStarGrid2D) -> Array:
	var at: Dictionary=g.get_meta("calm_at",{})
	if at.is_empty():
		return []
	var first:=Valley.section_at(Vector3(minf(a.x,b.x),0,minf(a.y,b.y)))
	var last:=Valley.section_at(Vector3(maxf(a.x,b.x),0,maxf(a.y,b.y)))
	if first==last:
		return at.get(first,[])
	var out: Array=[]
	for x in range(first.x,last.x+1):
		for y in range(first.y,last.y+1):
			for center in at.get(Vector2i(x,y),[]):
				if not out.has(center):
					out.append(center)
	return out

static func _nav_index(id: Vector2i) -> int:
	return (id.y-Valley.NAV_MIN)*NAV_WIDTH+id.x-Valley.NAV_MIN

func nav_id(p: Vector3) -> Vector2i:
	return Vector2i(clampi(floori(p.x+LIMIT),Valley.NAV_MIN,Valley.NAV_MAX),clampi(floori(p.z+LIMIT),Valley.NAV_MIN,Valley.NAV_MAX))

func nav_point(id: Vector2i) -> Vector3:
	return Vector3(id.x-23.5,0,id.y-23.5)

func _nearest(p: Vector3,g: AStarGrid2D) -> Vector2i:
	var id:=nav_id(p)
	if not g.is_point_solid(id) and segment_clear(p,nav_point(id),g):
		return id
	var best:=g.region.end
	var distance:=INF
	# A worker loaded from an older save can already be inside a calm ring.
	# Allow its first segment to leave that ring, still respecting physical obstacles.
	var escape_nest := Vector2.INF
	for center in _rings_near(Vector2(p.x,p.z),Vector2(p.x,p.z),g):
		if Vector2(p.x, p.z).distance_squared_to(center) <= calm_nest_radius * calm_nest_radius:
			escape_nest = center
			break
	var extent := 2 if escape_nest == Vector2.INF else ceili(calm_nest_radius * 2.0) + 2
	for x in range(-extent, extent + 1):
		for y in range(-extent, extent + 1):
			var c:=id+Vector2i(x,y)
			if g.region.has_point(c) and not g.is_point_solid(c):
				var d:=nav_point(c).distance_squared_to(Vector3(p.x,0,p.z))
				if d<distance and segment_clear(p,nav_point(c),g,escape_nest):
					distance=d
					best=c
	return best

func path(from: Vector3,to: Vector3,grid: AStarGrid2D=null) -> Array[Vector3]:
	var g:=nav if grid==null else grid
	var result: Array[Vector3]=[]
	var a:=_nearest(from,g)
	var b:=nav_id(to)
	# Never report arrival at a substitute destination behind a blocker.
	if not Valley.inside(to) or g.is_point_solid(b) or not segment_clear(nav_point(b),to,g):
		return result
	if not g.region.has_point(a):
		return result
	var cache: Dictionary=g.get_meta("routes",{})
	var key:=Vector4i(a.x,a.y,b.x,b.y)
	var ids: Array[Vector2i]
	if cache.has(key):
		ids=cache[key]
	else:
		ids=g.get_id_path(a,b)
		if cache.size()>=256:
			cache.clear()
		cache[key]=ids
		g.set_meta("routes",cache)
	if ids.is_empty():
		return result
	# All interior segments are orthogonal. Do not smooth across corners.
	for id in ids:
		result.append(nav_point(id))
	result.append(Vector3(to.x,0,to.z))
	return result

## The way to whoever stands where nobody can walk (right at a wall): as near as one gets. [] when that is here.
func path_toward(from: Vector3,to: Vector3,g: AStarGrid2D) -> Array[Vector3]:
	var result: Array[Vector3]=[]
	var a:=_nearest(from,g)
	if not Valley.inside(to) or not g.region.has_point(a):
		return result
	var cache: Dictionary=g.get_meta("toward",{})
	var b:=nav_id(to)
	var key:=Vector4i(a.x,a.y,b.x,b.y)
	if not cache.has(key):
		if cache.size()>=256:
			cache.clear()
		var goal:=_nearest_reached(a,b,g)
		cache[key]=g.get_id_path(a,b,true) if goal.x<-9999 else g.get_id_path(a,goal)
		g.set_meta("toward",cache)
	if cache[key].size()>1:
		for id in cache[key]:
			result.append(nav_point(id))
	return result

## The cell nearest to `b` that can be walked to from `a`, looked for in rings round `b`. Without it the search for a way that
## does not exist went over the whole map (6 to 25 ms, whenever a guard wanted to where nobody can walk). x -99999 = not
## known: `a` itself is cut off from HQ.
const FAR_OFF:=Vector2i(-99999,0)
func _nearest_reached(a: Vector2i,b: Vector2i,g: AStarGrid2D) -> Vector2i:
	var reach:=_reach(g) if g.has_meta("solid") else {}
	if reach.is_empty() or reach["cells"][_nav_index(a)]==0:
		return FAR_OFF
	var cells: PackedByteArray=reach["cells"]
	var best:=FAR_OFF
	var least:=INF
	for ring in NAV_WIDTH:
		if float(ring*ring)>least:
			break
		for i in range(-ring,ring+1):
			for c in [b+Vector2i(i,-ring),b+Vector2i(i,ring),b+Vector2i(-ring,i),b+Vector2i(ring,i)]:
				if g.region.has_point(c) and cells[_nav_index(c)]==1 and float((c-b).length_squared())<least:
					least=float((c-b).length_squared())
					best=c
	return best

func route_length(from: Vector3,route: Array) -> float:
	var previous:=Vector3(from.x,0,from.z)
	var total:=0.0
	for p in route:
		total+=previous.distance_to(p)
		previous=p
	return total

## `any`: the first side that works will do (only asked whether there is one).
## `off_edge`: a door never opens onto the ring where the walls go, or onto a plan: what comes there would shut it.
## `open`: what stays joined to HQ (_ways_kept), when that is known already.
## `inside`: the side that looks to HQ (a wall is built from there), without measuring the ways.
func _access(rect: Rect2,g: AStarGrid2D,any: bool=false,off_edge: bool=false,open: Dictionary={},inside: bool=false) -> Vector3:
	var center:=rect.get_center()
	var candidates: Array[Vector3]=[]
	# Sample the closest navigable point outside each face. The nearest 1m
	# navigation center can round toward the footprint, so test extra clearance.
	for side in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		for clearance in [1.05,1.45,1.85,2.25]:
			var extent:=rect.size.x*0.5 if side.x!=0 else rect.size.y*0.5
			var p: Vector2=center+side*(extent+float(clearance))
			if not Valley.inside(Vector3(p.x,0,p.y)):
				continue
			var id:=nav_id(Vector3(p.x,0,p.y))
			if g.is_point_solid(id):
				continue
			var point:=nav_point(id)
			if off_edge and (is_edge(cell_at(point)) or plans.any(func(plan): return plan["rect"].grow(ELBOW).has_point(Vector2(point.x,point.z)))):
				continue
			if not open.is_empty() and open["cells"][_nav_index(id)]==1 or joined(point,g):
				if any:
					return point
				candidates.append(point)
				break
	if candidates.is_empty():
		return Vector3.INF
	var best:=candidates[0]
	if candidates.size()==1:
		return best
	var distance:=INF
	for point in candidates:
		var d:=point.distance_to(HQ) if inside else route_length(HQ,path(HQ,point,g))
		if d<distance:
			best=point
			distance=d
	return best

## This point when people can walk from it to HQ, else the nearest one where they can.
func open_point_near(p: Vector3) -> Vector3:
	var g:=worker_nav
	if g==null or not g.is_point_solid(nav_id(p)) and gets_home(p):
		return p
	var centre:=nav_id(p)
	for r in range(1,24):
		var best:=p
		var best_distance:=INF
		for x in range(centre.x-r,centre.x+r+1):
			for y in range(centre.y-r,centre.y+r+1):
				var id:=Vector2i(x,y)
				if maxi(absi(x-centre.x),absi(y-centre.y))!=r or not g.region.has_point(id) or g.is_point_solid(id):
					continue
				var point:=nav_point(id)
				var distance:=point.distance_to(Vector3(p.x,point.y,p.z))
				if distance<best_distance and gets_home(point):
					best=point
					best_distance=distance
		if best_distance<INF:
			return Vector3(best.x,p.y,best.z)
	return p

## The free spot nearest to a point inside owned land (Vector2i(-1,-1) when none): the one-tap build card.
func nearest_valid_cell(kind: String,near: Vector3,actors: Array=[]) -> Vector2i:
	var cells: Array=[]
	for section in owned:
		for x in range(8):
			for y in range(8):
				var cell: Vector2i=section*8+Vector2i(x,y)
				cells.append([(cell_center(cell)-near).length(),cell])
	cells.sort_custom(func(a,b): return a[0]<b[0])
	for entry in cells:
		if preview(kind,entry[1],false,actors)["ok"]:
			return entry[1]
	return Vector2i(-1,-1)

func _footprint_preview(kind: String,anchor: Vector2i,rotated: bool) -> Dictionary:
	var cells:=footprint(kind,anchor,rotated)
	if cells.is_empty():
		return {"ok":false,"reason":"Unknown building."}
	if kind=="paving":
		return {"ok":false,"reason":"Use the paving command on a cell."}
	if not restoring_layout and land.never(kind):
		return {"ok":false,"reason":land.no_reason()}
	var building_spec:=spec(kind)
	if not restoring_layout and not allow_retired and bool(building_spec.get("retired",false)):
		return {"ok":false,"reason":"%s was retired: night is only scenery now." % kind.replace("_"," ").capitalize()}
	if not restoring_layout and not has_blueprint(kind):
		return {"ok":false,"reason":"Needs the %s blueprint: buy it on its Build card." % kind.replace("_"," ")}
	if building_spec.has("regions"):
		var allowed:=false
		for tag in building_spec["regions"]:
			if region_sections(tag).has(section_of(anchor)):
				allowed=true
		if not allowed:
			return {"ok":false,"reason":"Needs %s land." % ", ".join(building_spec["regions"])}
	for c in cells:
		if not valid_cell(c) or not owned.has(section_of(c)):
			return {"ok":false,"reason":"Not your land."}
		if not restoring_layout and section_of(c)!=section_of(anchor):
			return {"ok":false,"reason":"Too close to the edge of this land."}
		if not restoring_layout and not lenient and fallen.get(anchor,"")!=kind and is_defence(kind)!=is_edge(c):
			return {"ok":false,"reason":EDGE_KEPT if is_edge(c) else EDGE_ONLY}
		if occupied.has(c) and not _goes_on_wall(kind,c):
			return {"ok":false,"reason":"%s stands here." % _name_at(c)}
		if reserved.has(c):
			return {"ok":false,"reason":"%s stands here." % ("HQ" if cell_center(c).length()<9.0 else "Something special")}
	if int(building_spec.get("max_count",0))>0 and planned_count(kind)>=int(building_spec["max_count"]):
		return {"ok":false,"reason":"Limit of %d %s per settlement." % [int(building_spec["max_count"]),kind.replace("_"," ")]}
	var rect:=building_rect(cells)
	if not restoring_layout:
		for i in range(opportunity_points.size()):
			if rect.grow(0.8).has_point(Vector2(opportunity_points[i].x,opportunity_points[i].z)):
				return {"ok":false,"reason":"%s is here. Visit it first." % (opportunity_names[i] if i<opportunity_names.size() else "A find")}
	return {"ok":true,"cells":cells,"rect":rect}

## Set while pieces that stand already are put down again (sim_borders) or a plan of an older save is read.
var lenient:=false

## The outermost cells of the owned land, where somebody can come in: only walls, gates and towers stand there
## (owner, 2026-12-23: "preserve it for them no one can build on it"). They move out with the land.
func is_edge(c: Vector2i) -> bool:
	var home:=section_of(c)
	for way in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
		var next:=section_of(c+way)
		if next!=home and Valley.valid_section(next) and not owned.has(next):
			return true
	return is_bend(c)

## The cell where two sides meet at an inner corner of uneven land: foreign land only touches its point. A wall belongs
## there too, or the two sides stand beside each other and do not join (owner, 2026-12-27: "a corner has no wall").
func is_bend(c: Vector2i) -> bool:
	var home:=section_of(c)
	if not owned.has(home):
		return false
	var at:=c-home*SECTION
	if (at.x!=0 and at.x!=SECTION-1) or (at.y!=0 and at.y!=SECTION-1):
		return false
	var way:=Vector2i(-1 if at.x==0 else 1,-1 if at.y==0 else 1)
	return Valley.valid_section(home+way) and not owned.has(home+way) and owned.has(home+Vector2i(way.x,0)) and owned.has(home+Vector2i(0,way.y))

## A gate or a tower may join a wall that stands, is being built or is planned; a wall may come below one that waits.
func _goes_on_wall(kind: String,c: Vector2i) -> bool:
	if kind in ON_WALL:
		return has_wall(c) and not top_waits(c)
	return kind=="wall" and top_waits(c) and not has_wall(c)

## A wall on this cell: finished, being built or planned.
func has_wall(c: Vector2i) -> bool:
	var at:=building_at(c)
	return at>=0 and buildings[at]["kind"]=="wall" or wall_coming(c)

## A wall that is not finished: its own site or plan, or a better level of it.
func wall_coming(c: Vector2i) -> bool:
	return (sites+plans).any(func(item): return item["kind"]=="wall" and item["cells"].has(c))

## A gate or a tower that is still to come on this cell.
func top_waits(c: Vector2i) -> bool:
	return (sites+plans).any(func(item): return item["kind"] in ON_WALL and item["cells"].has(c))

## What a cell holds now: a plan, else a site, else a building, else nothing.
func _vacate(cells: Array) -> void:
	for c in cells:
		occupied.erase(c)
		var at:=building_at(c)
		if at>=0:
			occupied[c]=buildings[at]["kind"]
		at=site_at(c)
		if at>=0 and not sites[at].get("upgrade",false):
			occupied[c]="site"
		for plan in plans:
			if plan["cells"].has(c):
				occupied[c]="plan"

## What stands on a cell, by its name.
func _name_at(c: Vector2i) -> String:
	for b in buildings+sites+plans:
		if b["cells"].has(c):
			return str(b["kind"]).replace("_"," ").capitalize()
	return "Something"

## The maps the last spot was judged with. What is started there needs just these, so _rebuild_nav takes them.
var _judged: AStarGrid2D=null
var _judged_calm: AStarGrid2D=null
func preview(kind: String,anchor: Vector2i,rotated: bool,actors: Array=[],include_routes: bool=false) -> Dictionary:
	_judged=null
	_judged_calm=null
	var footprint_check:=_footprint_preview(kind,anchor,rotated)
	if not footprint_check["ok"]:
		return footprint_check
	var rect: Rect2=footprint_check["rect"]
	for actor in actors:
		if rect.grow(0.8).has_point(Vector2(actor.x,actor.z)):
			return {"ok":false,"reason":SOMEBODY}
	var extra:=[] if kind=="gate" else [rect] # a gate closes nothing
	var row:=kind in ROW_KINDS
	var proposed:=_make_nav(extra,false,true,row)
	# Most spots cut no way at all: then only the points right beside the footprint need a route search.
	var elbow:=0.0 if row else ELBOW
	var open:=_ways_kept(rect,nav,proposed,elbow)
	if not open.is_empty():
		_hand_on(open,rect,elbow,proposed)
	var access:=_meeting_point({"kind":kind,"rect":rect},proposed)
	if access==Vector3.INF:
		return {"ok":false,"reason":"Nobody gets there"}
	for i in range(opportunity_points.size()):
		if not _still_open(opportunity_points[i],rect,open) and not joined(opportunity_points[i],proposed) and joined(opportunity_points[i],nav):
			return {"ok":false,"reason":"Closes the way to: %s." % (opportunity_names[i] if i<opportunity_names.size() else "a find")}
	if open.is_empty() and not restoring_layout and _leads_out(nav) and not _leads_out(proposed):
		return {"ok":false,"reason":"Nobody could get out: leave a gate"}
	# Buildings have no door (owner, 2026-12-23): people come to any side, and to one closed in by others they reach over
	# from the nearest free ground (see _meet_again). Only one that would be cut off altogether stops this.
	for b in buildings+sites:
		if not _still_open(b["access"],rect,open) and not joined(b["access"],proposed) and _meeting_point(b,proposed)==Vector3.INF:
			return {"ok":false,"reason":"Closes the way to: %s" % str(b["kind"]).replace("_"," ").capitalize()}
	for actor in actors:
		if not _still_open(actor,rect,open,false) and not gets_home(actor,proposed):
			return {"ok":false,"reason":"Somebody would be shut in"}
	# People also keep out of calm nests, so a footprint can close the last way between a nest and a wall.
	if not calm_nest_centers.is_empty() and not actors.is_empty():
		var walks:=_make_nav(extra,true,true,row)
		var calm:=_ways_kept(rect,worker_nav,walks,elbow)
		if not calm.is_empty():
			_hand_on(calm,rect,elbow,walks)
		_judged_calm=walks
		for actor in actors:
			if not _still_open(actor,rect,calm,false) and not gets_home(actor,walks) and gets_home(actor):
				return {"ok":false,"reason":"Somebody would be shut in"}
	_judged=proposed
	var result := {"ok": true, "reason": "Valid placement.", "cells": footprint_check["cells"], "rect": rect, "access": access}
	if include_routes:
		result["routes"] = proposed
	return result

## Do people get from HQ to land that is not ours? True when that cannot be said.
func _leads_out(g: AStarGrid2D) -> bool:
	var reach:=_reach(g) if g.has_meta("solid") else {}
	if reach.is_empty():
		return true
	var cells: PackedByteArray=reach["cells"]
	var i:=cells.find(1)
	while i>=0:
		var at:=nav_point(Vector2i(i%NAV_WIDTH+Valley.NAV_MIN,i/NAV_WIDTH+Valley.NAV_MIN))
		if not owned.has(section_of(cell_at(at))):
			return true
		i=cells.find(1,i+1)
	return false

## How far (m) people reach over other buildings to one that is closed in.
const OVER:=12.0
## Where people meet a building: at a side of it, best not where walls or plans go, else on the nearest free ground.
func _meeting_point(b: Dictionary,g: AStarGrid2D) -> Vector3:
	var at:=_access(b["rect"],g,false,not lenient and not restoring_layout and not is_defence(b["kind"]))
	if at==Vector3.INF:
		at=_access(b["rect"],g)
	return at if at!=Vector3.INF else _beside(b["rect"],g)

func _beside(rect: Rect2,g: AStarGrid2D) -> Vector3:
	var best:=Vector3.INF
	var away:=OVER
	var low:=nav_id(Vector3(rect.position.x-OVER,0,rect.position.y-OVER))
	var high:=nav_id(Vector3(rect.end.x+OVER,0,rect.end.y+OVER))
	for x in range(low.x,high.x+1):
		for y in range(low.y,high.y+1):
			var id:=Vector2i(x,y)
			if g.is_point_solid(id):
				continue
			var p:=nav_point(id)
			var d:=Vector2(p.x,p.z).distance_to(Vector2(p.x,p.z).clamp(rect.position,rect.end))
			if d<away and joined(p,g):
				away=d
				best=p
	return best

## A saved meeting point: on the ground beside the building or, closed in, within reach of it.
static func _meets(at: Vector3,rect: Rect2) -> bool:
	var p:=Vector2(at.x,at.z)
	return at.is_finite() and absf(at.y)<=0.01 and rect.grow(OVER+0.1).has_point(p) and not rect.grow(0.6).has_point(p)

## The points people can reach from HQ now, when the new footprint cannot cut any way ({} when it may).
## Every way over the footprint passes the free cells around its edge; when those hang together in one run,
## the rest of the map stays as joined as it was. `now` is today's grid, `proposed` the same with the footprint.
func _ways_kept(rect: Rect2,now: AStarGrid2D,proposed: AStarGrid2D,elbow: float) -> Dictionary:
	if rect.grow(WAY_MARGIN).has_point(Vector2(HQ.x,HQ.z)) or proposed.get_meta("blocks").size()!=now.get_meta("blocks").size()+1:
		return {}
	var pad:=rect.grow(elbow)
	var low:=Vector2i(ceili(pad.position.x+23.5),ceili(pad.position.y+23.5))-Vector2i.ONE
	var high:=Vector2i(floori(pad.end.x+23.5),floori(pad.end.y+23.5))+Vector2i.ONE
	var ring: Array[Vector2i]=[]
	for x in range(low.x,high.x):
		ring.append(Vector2i(x,low.y))
	for y in range(low.y,high.y):
		ring.append(Vector2i(high.x,y))
	for x in range(high.x,low.x,-1):
		ring.append(Vector2i(x,high.y))
	for y in range(high.y,low.y,-1):
		ring.append(Vector2i(low.x,y))
	var runs:=0
	var before:=_free(now,ring.back())
	for cell in ring:
		var free:=_free(now,cell)
		if free and not before:
			runs+=1
		before=free
	return _reach(now) if runs<=1 else {}

const WAY_MARGIN:=2.5
func _free(g: AStarGrid2D,cell: Vector2i) -> bool:
	return g.region.has_point(cell) and not g.is_point_solid(cell)

## Can this point still be reached, without searching for the way? False only means "search for it".
func _still_open(p: Vector3,rect: Rect2,reach: Dictionary,fixed: bool=true) -> bool:
	if reach.is_empty() or rect.grow(WAY_MARGIN).has_point(Vector2(p.x,p.z)):
		return false
	# Goals and entrances stay where they are, so their answer is kept with the grid.
	if fixed and reach["points"].has(p):
		return reach["points"][p]
	var g: AStarGrid2D=reach["grid"].get_ref()
	var id:=nav_id(p)
	var open: bool=Valley.inside(p) and reach["cells"][(id.y-Valley.NAV_MIN)*NAV_WIDTH+id.x-Valley.NAV_MIN]==1 and segment_clear(p,nav_point(id),g)
	if fixed:
		reach["points"][p]=open
	return open

## Can the people walk from HQ to this spot? Without a map of that the answer is yes: then the way is looked for.
func people_reach(p: Vector3) -> bool:
	if worker_nav==null or not worker_nav.has_meta("solid") or not Valley.inside(p):
		return true
	var reach:=_reach(worker_nav)
	if reach.is_empty():
		return true
	var id:=nav_id(p)
	if reach["cells"][(id.y-Valley.NAV_MIN)*NAV_WIDTH+id.x-Valley.NAV_MIN]!=1:
		return false
	# Only somebody right beside a wall can be cut off from the middle of the cell they stand in.
	for x in range(-1,2):
		for y in range(-1,2):
			if not _free(worker_nav,id+Vector2i(x,y)):
				return segment_clear(p,nav_point(id),worker_nav)
	return true

const NAV_WIDTH:=Valley.NAV_MAX-Valley.NAV_MIN+1
## Every cell joined to HQ (1 per cell), worked out once per grid. A changed layout makes a new grid.
func _reach(g: AStarGrid2D) -> Dictionary:
	if g.has_meta("reach"):
		return g.get_meta("reach")
	var out:={}
	var start:=nav_id(HQ)
	if _nearest(HQ,g)==start:
		out={"grid":weakref(g),"cells":_joined_cells(g.get_meta("solid"),g.get_meta("free"),_nav_index(start)),"points":{}}
	g.set_meta("reach",out)
	return out

## Everything that hangs together with the cell `start` (1 per cell). Not cell by cell: each row is cut into stretches
## without a gap, and stretches that touch in the next row belong together. A quarter of the time on a map of 16,000 cells.
static func _joined_cells(solid: PackedByteArray,free: PackedByteArray,start: int) -> PackedByteArray:
	var from:=PackedInt32Array()
	var to:=PackedInt32Array()
	var root:=PackedInt32Array()
	var home:=-1
	var above:=0 # the stretches of the row before: above ..< first
	for y in NAV_WIDTH:
		var first:=from.size()
		var last:=(y+1)*NAV_WIDTH
		var i:=solid.find(0,y*NAV_WIDTH)
		var up:=above
		while i>=0 and i<last:
			var end:=solid.find(1,i) # the edge of the map is solid
			var me:=from.size()
			from.append(i)
			to.append(end)
			root.append(me)
			if start>=i and start<end:
				home=me
			while up<first and to[up]+NAV_WIDTH<=i:
				up+=1
			var at:=up
			while at<first and from[at]+NAV_WIDTH<end:
				var a:=at
				while root[a]!=a:
					a=root[a]
				var b:=me
				while root[b]!=b:
					b=root[b]
				root[maxi(a,b)]=mini(a,b)
				at+=1
			i=solid.find(0,end)
		above=first
	var cells:=free.duplicate()
	if home<0:
		cells.fill(0)
		return cells
	while root[home]!=home:
		home=root[home]
	for k in from.size():
		var a:=k
		while root[a]!=a:
			a=root[a]
		root[k]=a
		if a!=home:
			for i in range(from[k],to[k]):
				cells[i]=0
	return cells

## Can people walk from HQ to this point? The same answer as "path(HQ,to,g) is not empty", without a search.
func joined(to: Vector3,g: AStarGrid2D) -> bool:
	if not g.has_meta("solid"):
		return not path(HQ,to,g).is_empty()
	if not Valley.inside(to):
		return false
	var id:=nav_id(to)
	if g.is_point_solid(id):
		return false
	var reach:=_reach(g)
	if reach.is_empty():
		return not path(HQ,to,g).is_empty()
	# In the middle of a free cell nothing stands in the way.
	return reach["cells"][_nav_index(id)]==1 and (to==nav_point(id) or segment_clear(nav_point(id),to,g))

## Can someone who stands here walk home? The same answer as "path(from,HQ,g) is not empty" (the people's own map when
## no other is given), from one flood for everybody instead of a search for each.
func gets_home(from: Vector3,g: AStarGrid2D=worker_nav) -> bool:
	var reach:=_reach(g) if g.has_meta("solid") else {}
	if reach.is_empty():
		return not path(from,HQ,g).is_empty()
	var id:=_nearest(from,g)
	return g.region.has_point(id) and reach["cells"][_nav_index(id)]==1

## Hand the flood on to the grid a new building made, when it cut no way: only its own cells are gone. A save
## puts every building back one by one, and each would need a flood of its own.
func _keep_reach(rect: Rect2,before: AStarGrid2D,elbow: float) -> void:
	var reach:=_ways_kept(rect,before,nav,elbow)
	if not reach.is_empty():
		_hand_on(reach,rect,elbow,nav)

func _hand_on(reach: Dictionary,rect: Rect2,elbow: float,to: AStarGrid2D) -> void:
	if to.has_meta("reach"):
		return
	var cells: PackedByteArray=reach["cells"].duplicate()
	var pad:=rect.grow(elbow)
	for x in range(floori(pad.position.x+23.5),ceili(pad.end.x+23.5)+1):
		for y in range(floori(pad.position.y+23.5),ceili(pad.end.y+23.5)+1):
			if to.is_in_bounds(x,y) and to.is_point_solid(Vector2i(x,y)):
				cells[(y-Valley.NAV_MIN)*NAV_WIDTH+x-Valley.NAV_MIN]=0
	var points:={}
	for p in reach["points"]:
		if not rect.grow(WAY_MARGIN).has_point(Vector2(p.x,p.z)):
			points[p]=reach["points"][p]
	to.set_meta("reach",{"grid":weakref(to),"cells":cells,"points":points})

## Finished buildings, active sites and plans count toward placement limits.
func planned_count(kind: String) -> int:
	var count:=0
	for b in buildings+sites+plans:
		if b["kind"]==kind and not b.get("upgrade",false):
			count+=1
	return count

func site_id(kind: String,anchor: Vector2i) -> String:
	return "site_%s_%d_%d" % [kind,anchor.x,anchor.y]

func upgrade_site_id(kind: String,anchor: Vector2i,level: int) -> String:
	return "upgrade_%s_%d_%d_L%d" % [kind,anchor.x,anchor.y,level]

func site_at(cell: Vector2i) -> int:
	for i in range(sites.size()):
		if sites[i]["cells"].has(cell):
			return i
	return -1

## Place a construction site instead of an instant building: cells and nav are claimed now,
## the materials are only RESERVED in the ledger (delivered later by people). Atomic.
func place_site(kind: String,anchor: Vector2i,rotated: bool,actors: Array=[]) -> bool:
	var p:=preview(kind,anchor,rotated,actors)
	if not p["ok"]:
		last_result=p["reason"]
		return false
	return _start_site(kind,anchor,rotated,p)

func _start_site(kind: String,anchor: Vector2i,rotated: bool,p: Dictionary) -> bool:
	if kind in ON_WALL and wall_coming(anchor):
		last_result="The wall below is not finished."
		return false
	if str(occupied.get(anchor,""))=="wall":
		return _start_on_wall(kind,anchor)
	var id:=site_id(kind,anchor)
	if fallen.get(anchor,kind)!=kind:
		fallen.erase(anchor)
	var needs:=price(kind,anchor)
	if not _set_aside(id,needs):
		last_result=short_words(needs)
		return false
	var item: Dictionary={"price":needs,"id":id,"kind":kind,"anchor":anchor,"rotated":rotated,"cells":p["cells"],"rect":p["rect"],"access":p["access"],"priority":"normal"}
	sites.append(item)
	_vacate(item["cells"])
	_rebuild_nav()
	revision+=1
	last_result=kind.replace("_"," ").capitalize()+" site placed. Materials reserved; builders and transporters will build it."
	return true

## A whole line of walls, gates and towers at once: [{kind, anchor}]. One map of all ways is made with everything standing,
## because such a map takes longer than all the rest: what goes together goes one by one too. The places that were started
## or planned; [] when it does not go together like that, then each piece has to be looked at by itself.
func place_line(pieces: Array,actors: Array) -> Array:
	var rows: Array=[]
	var rects: Array=[]
	for p in pieces:
		var check:=_footprint_preview(p["kind"],p["anchor"],false)
		if check["ok"]:
			rows.append([p,check])
			if p["kind"]!="gate": # a gate closes nothing
				rects.append(check["rect"])
	if rows.is_empty():
		return []
	var in_the_way: Array=actors.filter(func(a): return rows.any(func(row): return row[1]["rect"].grow(0.8).has_point(Vector2(a.x,a.z))))
	var others: Array=actors.filter(func(a): return not in_the_way.has(a))
	var proposed:=_make_nav(rects,false,true,true)
	if _leads_out(nav) and not _leads_out(proposed):
		return []
	if opportunity_points.any(func(point): return not joined(point,proposed) and joined(point,nav)):
		return []
	if (buildings+sites).any(func(b): return not joined(b["access"],proposed) and _meeting_point(b,proposed)==Vector3.INF):
		return []
	if others.any(func(actor): return not gets_home(actor,proposed)):
		return []
	var walks: AStarGrid2D=null
	if not calm_nest_centers.is_empty():
		walks=_make_nav(rects,true,true,true)
		if others.any(func(actor): return not gets_home(actor,walks) and gets_home(actor)):
			return []
	var open:=line_sites()
	var done: Array=[]
	_nav_waits=true
	for row in rows:
		var kind: String=row[0]["kind"]
		var anchor: Vector2i=row[0]["anchor"]
		var check: Dictionary=row[1]
		check["access"]=_access(check["rect"],proposed,false,false,{},true)
		if check["access"]==Vector3.INF:
			check["access"]=_beside(check["rect"],proposed)
		if check["access"]==Vector3.INF:
			continue
		var someone:=in_the_way.any(func(a): return check["rect"].grow(0.8).has_point(Vector2(a.x,a.z)))
		var below:=kind in ON_WALL and wall_coming(anchor) # it comes on top once that stands
		if not someone and not below and open<LINE_SITES and sites.size()<MAX_SAVED_SITES and can_fund(kind,anchor):
			if not _start_site(kind,anchor,false,check):
				continue
			open+=1
		else:
			_add_plan(kind,anchor,false,check)
		done.append(anchor)
	_nav_waits=false
	_judged=proposed
	_judged_calm=walks
	_rebuild_nav()
	return done

## The wall stands until the piece on top of it is done, so there is never a hole.
func _start_on_wall(kind: String,anchor: Vector2i) -> bool:
	if not _site_slot_free():
		return false
	var id:=upgrade_site_id(kind,anchor,1)
	if not _set_aside(id,price(kind,anchor)):
		last_result=short_words(price(kind,anchor))
		return false
	sites.append(_on_wall_item(kind,buildings[building_at(anchor)]))
	_rebuild_nav()
	revision+=1
	last_result="%s on the wall started." % kind.replace("_"," ").capitalize()
	return true

func _on_wall_item(kind: String,wall: Dictionary) -> Dictionary:
	return {"id":upgrade_site_id(kind,wall["anchor"],1),"kind":kind,"anchor":wall["anchor"],"rotated":wall["rotated"],"cells":wall["cells"],"rect":wall["rect"],"access":wall["access"],"priority":wall.get("priority","normal"),"upgrade":true,"level_to":1}

## Strategy placement starts a funded site when a slot is free, otherwise queues the footprint.
func place_or_plan(kind: String, anchor: Vector2i, rotated: bool, actors: Array) -> String:
	var check := preview(kind, anchor, rotated, actors)
	# They walk on: it is planned now and starts by itself in a moment.
	var someone: bool = check["reason"] == SOMEBODY
	if someone:
		check = preview(kind, anchor, rotated)
	if not check["ok"]:
		last_result = check["reason"]
		return ""
	# On a wall that is not finished it waits for it.
	var below := kind in ON_WALL and wall_coming(anchor)
	if not someone and not below and sites.size() < MAX_SAVED_SITES and can_fund(kind,anchor):
		return "site_placed" if _start_site(kind, anchor, rotated, check) else ""
	for cell in check["cells"]:
		if site_at(cell) >= 0 and not below:
			last_result = "%s stands here." % _name_at(cell)
			return ""
	_add_plan(kind, anchor, rotated, check)
	if kind not in LINE_KINDS: # a long wall that waits lets everything else pass
		for i in range(plans.size()-1):
			if plans[i]["kind"] in LINE_KINDS and not fallen.has(plans[i]["anchor"]):
				plans.insert(i,plans.pop_back())
				break
	if below:
		last_result = "%s comes on top once the wall stands" % kind.replace("_", " ").capitalize()
		return "plan_changed"
	last_result = ("%s starts in a moment" if someone and can_fund(kind,anchor) else "%s waits for goods") % kind.replace("_", " ").capitalize()
	return "plan_changed"

func can_fund(kind: String,anchor: Vector2i=Vector2i(-99,-99)) -> bool:
	return _have(price(kind,anchor))

func _have(needs: Dictionary) -> bool:
	for good in needs:
		if ledger.available(good) < int(needs[good]):
			return false
	return true

func _add_plan(kind: String, anchor: Vector2i, rotated: bool, check: Dictionary) -> void:
	plans.append({"id":site_id(kind,anchor), "kind":kind, "anchor":anchor, "rotated":rotated,
		"cells":check["cells"], "rect":check["rect"]})
	for cell in check["cells"]:
		occupied[cell] = "plan"
	revision += 1

func _take_plan(index: int) -> Dictionary:
	var plan: Dictionary = plans.pop_at(index)
	plan_problems.erase(plan.id)
	_vacate(plan["cells"])
	return plan

func _plan_index(id: String) -> int:
	for index in range(plans.size()):
		if plans[index]["id"] == id:
			return index
	return -1

func cancel_plan(id: String) -> bool:
	for row in raises:
		if row["id"] == id:
			raises.erase(row)
			revision += 1
			last_result = "Upgrade cancelled."
			return true
	var index := _plan_index(id)
	if index < 0:
		last_result = "That plan is no longer waiting."
		return false
	var plan := _take_plan(index)
	if fallen.get(plan["anchor"], "") == plan["kind"]:
		fallen.erase(plan["anchor"])
	revision += 1
	last_result = "Plan cancelled."
	return true

func reorder_plan(id: String, target: Vector2i) -> bool:
	var index := _plan_index(id)
	var destination := -1
	for i in range(plans.size()):
		if plans[i]["anchor"] == target:
			destination = i
			break
	if index < 0 or destination < 0 or index == destination:
		last_result = "Choose another waiting plan."
		return false
	var plan: Dictionary = plans.pop_at(index)
	plans.insert(destination, plan)
	last_result = "Plans reordered."
	return true

## Recheck funding, clearance and routes in priority order. Failed candidates keep
## their original footprint and queue position. At most one starts each tick.
## `patient`: the town asks in every step. One that could not start (somebody in the way, no way round it) is looked at again
## after WAIT_AGAIN askings or when something was built or fell, and at most one is looked at in a step: each look measures
## the ways of the whole town, 10 to 25 ms in a big one.
const WAIT_AGAIN:=10
var _refused:={} # plan id -> [the layout, askings left]
func start_next_plan(actors: Array,patient: bool=false) -> String:
	if sites.size() >= MAX_SAVED_SITES:
		return ""
	for id in _refused.keys():
		_refused[id][1]-=1
		if _refused[id][0]!=revision or _refused[id][1]<=0:
			_refused.erase(id)
	var ahead:={} # goods for what stands before the walls in line
	var line_full:=line_sites()>=LINE_SITES
	var below:={} # cells with a wall that is not finished
	for item in sites+plans:
		if item["kind"]=="wall":
			for c in item["cells"]:
				below[c]=true
	var too_much:={} # a hundred walls that wait: on the same land they cost the same, so one look is enough
	for index in range(plans.size()):
		var kind: String=plans[index]["kind"]
		var line:=kind in LINE_KINDS
		if line and line_full:
			continue
		if kind in ON_WALL and below.has(plans[index]["anchor"]):
			continue
		var alike:=_alike(plans[index])
		if line and too_much.has(alike):
			continue
		var needs:=price(kind,plans[index]["anchor"])
		if line and needs.keys().any(func(good): return ledger.available(good)-int(ahead.get(good,0))<int(needs[good])):
			too_much[alike]=true
			continue
		if patient and _refused.has(plans[index]["id"]):
			continue
		if not can_fund(kind,plans[index]["anchor"]):
			for good in needs:
				ahead[good]=int(ahead.get(good,0))+int(needs[good])
			continue
		var plan := _take_plan(index)
		if place_site(plan["kind"], plan["anchor"], plan["rotated"], actors):
			return sites.back()["id"] # on top of a wall it has another name than the plan had
		plan_problems[plan.id] = last_result
		plans.insert(index, plan)
		for cell in plan["cells"]:
			occupied[cell] = "plan"
		_refused[plan["id"]]=[revision,WAIT_AGAIN]
		if patient:
			return ""
	return ""

## Open sites of walls and gates (not the ones being raised a level).
func line_sites() -> int:
	return sites.filter(func(s): return s["kind"] in LINE_KINDS and not s.get("upgrade",false)).size()

func plan_status(plan: Dictionary) -> String:
	var missing: PackedStringArray = []
	if plan.has("level_to") and raise_busy(plan):
		return "After level %d" % (int(plan["level_to"]) - 1)
	var needs := waiting_price(plan)
	for good in needs:
		var shortfall := int(needs[good]) - ledger.available(good)
		if shortfall > 0:
			missing.append("%d %s" % [shortfall,good.replace("_"," ")])
	if not missing.is_empty():
		return "Needs " + ", ".join(missing) + (" · Storage full" if ledger.free_storage()==0 else "")
	if sites.size() >= MAX_SAVED_SITES:
		return "Waiting for a free construction slot"
	return plan_problems.get(plan.id,"Funded")

## Goods for a new site: all of them, or (start_short) what is free now; the rest is set aside as it comes in.
var _short:=false
func _set_aside(id: String,needs: Dictionary) -> bool:
	if not _short:
		return ledger.reserve_for_site(id,needs)
	var part:={}
	for good in needs:
		part[good]=clampi(ledger.available(good),0,int(needs[good]))
	return ledger.reserve_for_site(id,part)

## The hero brings goods for something that waits: it opens with what there is, so he can put them down (owner,
## 2026-12-26). `id` of a waiting() row. The id of the new site, else "" (last_result says why).
func start_short(id: String,actors: Array) -> String:
	if not _site_slot_free():
		return ""
	var before:=sites.size()
	_short=true
	for row in raises.duplicate():
		if row["id"]==id and not raise_busy(row) and place_upgrade_site(row["anchor"]):
			raises.erase(row)
	var index:=_plan_index(id)
	if index>=0 and not (plans[index]["kind"] in ON_WALL and wall_coming(plans[index]["anchor"])):
		var plan:=_take_plan(index)
		if not place_site(plan["kind"],plan["anchor"],plan["rotated"],actors):
			plans.insert(index,plan)
			for cell in plan["cells"]:
				occupied[cell]="plan"
	_short=false
	return sites.back()["id"] if sites.size()>before else ""

# --- upgrades in line ---------------------------------------------------------------------------
## Everything that waits for goods: new buildings, then upgrades (these with "level_to").
func waiting() -> Array[Dictionary]:
	var out:=plans.duplicate()
	for row in raises:
		var at:=building_at_anchor(row["anchor"])
		if at>=0 and buildings[at]["kind"]==row["kind"]:
			out.append(_raise_row(row,at))
	return out

func _raise_row(row: Dictionary,at: int) -> Dictionary:
	return {"id":row["id"],"kind":row["kind"],"anchor":row["anchor"],"level_to":level_ahead(at)+1}

func waiting_price(row: Dictionary) -> Dictionary:
	return price(row["kind"],row["anchor"],int(row.get("level_to",1)))

## The level this building has once what is under way at it is done.
func level_ahead(index: int) -> int:
	var b: Dictionary=buildings[index]
	var level:=int(b.get("level",1))
	for site in sites:
		if _raises_it(site,b["kind"],b["anchor"]):
			level=maxi(level,int(site["level_to"]))
	return level

func _raises_it(site: Dictionary,kind: String,anchor: Vector2i) -> bool:
	return site.get("upgrade",false) and site["kind"]==kind and (site["anchor"]==anchor or level_together(kind))

## Something is being built at it: the upgrade in line comes after that.
func raise_busy(row: Dictionary) -> bool:
	return sites.any(func(site): return site["anchor"]==row["anchor"] or _raises_it(site,row["kind"],row["anchor"]))

## The upgrade in line for this building (for all of its kind where they rise together), {} without one.
func raise_waiting(index: int) -> Dictionary:
	var b: Dictionary=buildings[index]
	for row in raises:
		if row["kind"]==b["kind"] and (row["anchor"]==b["anchor"] or level_together(b["kind"])):
			var at:=building_at_anchor(row["anchor"])
			if at>=0 and buildings[at]["kind"]==row["kind"]:
				return _raise_row(row,at)
	return {}

## Upgrade: at once when the goods are there, else in line. "site_placed", "plan_changed" or "" (last_result says why).
func upgrade_or_wait(cell: Vector2i) -> String:
	var index:=building_at(cell)
	if index<0:
		last_result="Select a constructed building."
		return ""
	var b: Dictionary=buildings[index]
	if level_ahead(index)>=max_level(b["kind"]):
		last_result="Already at the highest level."
		return ""
	if not raise_waiting(index).is_empty():
		last_result="The upgrade is waiting already."
		return ""
	if not raise_busy(b) and place_upgrade_site(cell):
		return "site_placed"
	wait_raise(b["anchor"])
	last_result="Upgrade in line. "+plan_status(raise_waiting(index))
	return "plan_changed"

func wait_raise(anchor: Vector2i) -> bool:
	var index:=building_at_anchor(anchor)
	if index<0 or level_ahead(index)>=max_level(buildings[index]["kind"]) or not raise_waiting(index).is_empty():
		return false
	var kind: String=buildings[index]["kind"]
	raises.append({"id":"raise_%s_%d_%d" % [kind,anchor.x,anchor.y],"kind":kind,"anchor":anchor})
	revision+=1
	return true

## The first upgrade in line that can be paid starts; who cannot be paid lets the next one pass. Its id, else "".
func start_next_raise() -> String:
	if sites.size()>=MAX_SAVED_SITES:
		return ""
	for row in raises.duplicate():
		var index:=building_at_anchor(row["anchor"])
		if index<0 or buildings[index]["kind"]!=row["kind"] or level_ahead(index)>=max_level(row["kind"]):
			raises.erase(row) # gone, or raised in another way
			revision+=1
			continue
		if row["kind"] in LINE_KINDS and sites.size()>=MAX_SAVED_SITES-LINE_LEAVES: # a long wall leaves room for the rest
			continue
		if raise_busy(row) or not _have(price(row["kind"],row["anchor"],int(buildings[index].get("level",1))+1)):
			continue
		if place_upgrade_site(row["anchor"]):
			raises.erase(row)
			return sites.back()["id"]
	return ""

## Walls that moved out with new land keep their place in line.
func move_raises(moved: Dictionary) -> void:
	for row in raises:
		if moved.has(row["anchor"]):
			row["anchor"]=moved[row["anchor"]]
			row["id"]="raise_%s_%d_%d" % [row["kind"],row["anchor"].x,row["anchor"].y]

func raises_snapshot() -> Array:
	return raises.map(func(row): return {"kind":row["kind"],"anchor":row["anchor"]})

func restore_raises(records: Variant) -> bool:
	if not records is Array or records.size()>buildings.size():
		return false
	raises=[]
	for record in records:
		if not record is Dictionary or not record.get("kind") is String or not record.get("anchor") is Vector2i:
			return false
		var index:=building_at_anchor(record["anchor"])
		if index<0 or buildings[index]["kind"]!=record["kind"] or not raise_waiting(index).is_empty():
			continue
		raises.append({"id":"raise_%s_%d_%d" % [record["kind"],record["anchor"].x,record["anchor"].y],"kind":record["kind"],"anchor":record["anchor"]})
	return true

func plans_snapshot() -> Array[Dictionary]:
	return plans.duplicate(true)

func restore_fallen(record: Variant) -> bool:
	if not record is Dictionary or record.size()>Valley.CELLS:
		return false
	for anchor in record:
		if not anchor is Vector2i or not valid_cell(anchor) or not record[anchor] is String or spec(record[anchor]).is_empty():
			return false
	fallen=record.duplicate()
	return true

func restore_plans(records: Array) -> bool:
	if records.size() > owned.size() * SECTION * SECTION:
		return false
	for record in records:
		if not record is Dictionary or not record.get("kind") is String or not record.get("anchor") is Vector2i or not record.get("rotated") is bool:
			return false
		lenient = true
		var check := _footprint_preview(record["kind"], record["anchor"], record["rotated"])
		lenient = false
		if not check["ok"]:
			return false
		for cell in check["cells"]:
			if site_at(cell) >= 0 and not (record["kind"] in ON_WALL and wall_coming(cell)):
				return false
		_add_plan(record["kind"], record["anchor"], record["rotated"], check)
	return true

## Turn a finished site into the real building (the sim has already consumed the materials).
## An upgrade site raises the existing building's level instead.
func complete_site(id: String) -> bool:
	for i in range(sites.size()):
		if sites[i]["id"]==id:
			var item: Dictionary=sites[i]
			sites.remove_at(i)
			if item["kind"]=="paving":
				paved[item["anchor"]]=true
				revision+=1
				last_result="Paving finished."
				return true
			if item.get("upgrade",false):
				var index:=building_at(item["anchor"])
				if index<0:
					return false
				var under: Dictionary=buildings[index]
				if under["kind"]!=item["kind"]: # a gate or a tower on a wall
					under["base"]=int(under.get("level",1))
					under["kind"]=item["kind"]
					_vacate(under["cells"])
				under["level"]=int(item["level_to"])
				if under.has("base"): # one piece: the wall below gets better with what stands on it
					under["base"]=mini(maxi(int(under["base"]),int(under["level"])),max_level("wall"))
				_register_holder(under)
				if level_together(under["kind"]):
					_lift(under["kind"],kind_level(under["kind"]))
				_rebuild_nav()
				revision+=1
				last_result=String(item["kind"]).replace("_"," ").capitalize()+" upgraded to level %d." % int(item["level_to"])
				return true
			fallen.erase(item["anchor"])
			if first_level>1 and spec(item["kind"]).has("station") and level_together(item["kind"]) and kind_level(item["kind"])<first_level:
				_lift(item["kind"],first_level)
			var building: Dictionary={"kind":item["kind"],"anchor":item["anchor"],"rotated":item["rotated"],"cells":item["cells"],"rect":item["rect"],"access":item["access"],"priority":item.get("priority","normal"),"level":kind_level(item["kind"]) if level_together(item["kind"]) else 1}
			buildings.append(building)
			_vacate(item["cells"])
			_register_holder(building)
			_rebuild_nav()
			revision+=1
			last_result=String(item["kind"]).replace("_"," ").capitalize()+" built."
			return true
	return false

## A save holds this many open sites; one more and the town could not be saved at all.
func _site_slot_free() -> bool:
	if sites.size()<MAX_SAVED_SITES:
		return true
	last_result="%d building sites are open: finish one first." % MAX_SAVED_SITES
	return false

## Paving is a construction site on one cell: planks + scrap delivered, builder work, no timer.
func place_paving_site(cell: Vector2i) -> bool:
	if not valid_cell(cell) or not owned.has(section_of(cell)):
		last_result="Pave a cell inside owned territory."
		return false
	if paved.has(cell) or occupied.has(cell) or site_at(cell)>=0:
		last_result="That cell is already paved, built on or planned."
		return false
	if not _site_slot_free():
		return false
	var id:="pave_%d_%d" % [cell.x,cell.y]
	if not ledger.reserve_for_site(id,cost("paving")):
		last_result=short_words(cost("paving"))
		return false
	sites.append(_paving_item(cell))
	revision+=1
	last_result="Paving planned. Materials reserved; builders and transporters will pave it."
	return true

func _paving_item(cell: Vector2i) -> Dictionary:
	var center:=cell_center(cell)
	return {"id":"pave_%d_%d" % [cell.x,cell.y],"kind":"paving","anchor":cell,"rotated":false,"cells":[cell],"rect":cell_rect(cell).grow(-0.3),"access":center,"priority":"normal","walkable":true}

## Start an upgrade: a site on an existing building whose materials are reserved now and
## delivered/built by people like any other site. Atomic.
func place_upgrade_site(cell: Vector2i) -> bool:
	var index:=building_at(cell)
	if index<0:
		last_result="Select a constructed building."
		return false
	var item: Dictionary=buildings[index]
	var kind: String=item["kind"]
	var target:=int(item.get("level",1))+1
	if target>max_level(kind):
		last_result="Already at the highest level."
		return false
	for site in sites:
		if site["anchor"]==item["anchor"] or (site["kind"]==kind and site.get("upgrade",false) and level_together(kind)):
			last_result="The next level is already being built."
			return false
	if not _site_slot_free():
		return false
	var id:=upgrade_site_id(kind,item["anchor"],target)
	var needs:=price(kind,item["anchor"],target)
	if not _set_aside(id,needs):
		last_result=short_words(needs)
		return false
	sites.append({"price":needs,"id":id,"kind":kind,"anchor":item["anchor"],"rotated":item["rotated"],"cells":item["cells"],"rect":item["rect"],"access":item["access"],"priority":item.get("priority","normal"),"upgrade":true,"level_to":target})
	_rebuild_nav()
	revision+=1
	last_result=kind.replace("_"," ").capitalize()+" upgrade to level %d planned. Materials reserved." % target
	return true

func building_level(index: int) -> int:
	return int(buildings[index].get("level",1)) if index>=0 and index<buildings.size() else 0

## Add or resize the storage holder of a warehouse or hut building.
func _register_holder(building: Dictionary) -> void:
	var kind: String=building["kind"]
	if not HOLDER_KINDS.has(kind):
		return
	var id:=holder_id(kind,building["anchor"])
	var capacity:=holder_capacity_of(building)
	if ledger.has_holder(id):
		ledger.set_holder_capacity(id,capacity)
	else:
		ledger.add_holder(id,capacity,building["access"])

func holder_capacity_of(building: Dictionary) -> int:
	var level:=int(building.get("level",1))
	var capacity:=int(level_spec(building["kind"],level).get("capacity",0))
	if building["kind"] in STORE_KINDS:
		capacity=roundi(float(capacity)*land.store_share(section_of(building["anchor"])))+land.extra_store(section_of(building["anchor"]))
	return floori(float(capacity)*store_factor+0.0001)

## The Town skills: stores that stand hold more at once.
## Skills: what an upgrade costs (Quick raises 3), and the level a new machine starts at (Big works 3).
var raise_share:=1.0
var first_level:=1
func set_skills(store: float,claim: float) -> void:
	land_share=maxf(0.3,claim)
	if is_equal_approx(store,store_factor):
		return
	store_factor=store
	for building in buildings:
		_register_holder(building)

## Remove a site's layout (cells and nav). Materials are handled by the caller.
func remove_site(id: String) -> bool:
	for i in range(sites.size()):
		if sites[i]["id"]==id:
			var freed: Array=sites[i]["cells"]
			sites.remove_at(i)
			_vacate(freed)
			_rebuild_nav()
			revision+=1
			last_result="Construction site cancelled."
			return true
	return false

func place(kind: String,anchor: Vector2i,rotated: bool,actors: Array=[]) -> bool:
	var p:=preview(kind,anchor,rotated,actors)
	if not p["ok"]:
		last_result=p["reason"]
		return false
	if kind in ON_WALL and wall_coming(anchor):
		last_result="The wall below is not finished."
		return false
	if not ledger.transact(base_cost(kind),{}):
		last_result=short_words(base_cost(kind))
		return false
	var item: Dictionary={"kind":kind,"anchor":anchor,"rotated":rotated,"cells":p["cells"],"rect":p["rect"],"access":p["access"],"priority":"normal","level":kind_level(kind) if level_together(kind) else 1}
	if str(occupied.get(anchor,""))=="wall": # on top of it
		item["base"]=int(buildings[building_at(anchor)].get("level",1))
		buildings.remove_at(building_at(anchor))
	buildings.append(item)
	for c in item["cells"]:
		occupied[c]=kind
	_rebuild_nav()
	_register_holder(item)
	revision+=1
	last_result=kind.replace("_"," ").capitalize()+" built."
	return true

## A building that costs nothing: it came with the land (sim_land).
func give_building(kind: String,anchor: Vector2i,actors: Array=[]) -> bool:
	var p:=preview(kind,anchor,false,actors)
	if not p["ok"]:
		return false
	var item: Dictionary={"kind":kind,"anchor":anchor,"rotated":false,"cells":p["cells"],"rect":p["rect"],"access":p["access"],"priority":"normal","level":kind_level(kind) if level_together(kind) else 1}
	buildings.append(item)
	for c in item["cells"]:
		occupied[c]=kind
	_rebuild_nav()
	_register_holder(item)
	revision+=1
	return true

func destination(role: String,from: Vector3) -> Vector3:
	var best: Vector3=GOALS.get(role,HQ)
	var best_path:=worker_path(from,best)
	var distance:=route_length(from,best_path) if not best_path.is_empty() else INF
	for section in extra_goals:
		if owned.has(section) and extra_goals[section].has(role):
			var point: Vector3=extra_goals[section][role]
			var candidate:=worker_path(from,point)
			if not candidate.is_empty() and route_length(from,candidate)<distance:
				best=point
				distance=route_length(from,candidate)
	return best

## Route to the nearest drop-off that has room; if every holder is full, the nearest one.
func deposit_route(from: Vector3,good: String="") -> Array[Vector3]:
	var with_room:=deposit_route_with_room(from,good)
	return with_room if not with_room.is_empty() else _nearest_dropoff_route(from)

func _nearest_dropoff_route(from: Vector3) -> Array[Vector3]:
	var best:=worker_path(from,HQ)
	var distance:=route_length(from,best) if not best.is_empty() else INF
	for b in buildings:
		if not b["kind"] in STORE_KINDS or Vector3(from.x,0,from.z).distance_to(b["access"])>=distance:
			continue
		var candidate:=worker_path(from,b["access"])
		if candidate.is_empty():
			continue
		var length:=route_length(from,candidate)
		if length<distance:
			best=candidate
			distance=length
	return best

func at_depot(p: Vector3) -> bool:
	for b in buildings:
		if HOLDER_KINDS.has(b["kind"]):
			var offset:=Vector3(p.x,0,p.z)-Vector3(b["access"])
			if offset.length()<=1.05:
				return true
	return false

## Phase B: ground a neighbor settlement stands on (blocks building and walking, like a wall).
func add_static_block(rect: Rect2) -> void:
	_add_static(rect)

func rebuild_navigation() -> void:
	_rebuild_nav(true)

func is_defence(kind: String) -> bool:
	return str(spec(kind).get("role",""))=="defence"

## Where people come to a building follows what is built round it. True when a door is somewhere else now.
func _meet_again() -> bool:
	var moved:=false
	# To one that is closed in the way is searched all round it. On the same map, with the same land and plans, that
	# gives the same place again.
	var made_of:=[owned.size(),plans.map(func(plan): return plan["rect"])]
	if nav.get_meta("met_with",[])!=made_of:
		nav.set_meta("met_with",made_of)
		nav.set_meta("met",{})
	var met: Dictionary=nav.get_meta("met")
	for item in buildings+sites:
		var at: Vector3=item["access"]
		var near: bool=item["rect"].grow(3.0).has_point(Vector2(at.x,at.z))
		if near and joined(at,nav) or met.get(item["rect"],Vector3.INF)==at:
			continue
		var now:=_meeting_point(item,nav)
		if now!=Vector3.INF:
			met[item["rect"]]=now
		if now==Vector3.INF or now==at:
			continue
		item["access"]=now
		moved=true
		if HOLDER_KINDS.has(item["kind"]) and not item.has("id"):
			ledger.move_holder(holder_id(item["kind"],item["anchor"]),now)
	return moved

## The value `revision` had, or is about to get, when a way or a door last changed. Many things raise `revision` that
## close no way (a building finished on its own site, a better level): who is on the way need not look again for those.
var walk_revision:=0
## What the maps in use are made of: every rect that blocks, and whether it goes without elbow room.
var _made_of:={}
static func _padding(blocks: Array,walls: Dictionary) -> Dictionary:
	var out:={}
	for rect in blocks:
		out[rect]=walls.has(rect)
	return out

var _nav_waits:=false # several things go up at once: the maps are made after the last
func _rebuild_nav(fresh: bool=false) -> void:
	if _nav_waits:
		return
	if hero_nav==null:
		hero_nav=_make_nav([],true,false)
	var blocks:=_nav_blocks(true)
	var made_of:=_padding(blocks,_walls())
	if not fresh and nav!=null and worker_nav!=null and made_of==_made_of:
		# The same ground as before: the maps stay, with every way and distance that was found on them.
		nav.set_meta("blocks",blocks)
		worker_nav.set_meta("blocks",blocks)
	else:
		_made_of=made_of
		walk_revision=revision+1
		var ways:=worker_nav
		var judged: bool=not fresh and not trust_repeat and _judged!=null and _judged.get_meta("made_of")==made_of
		nav=_judged if judged else _make_nav([])
		worker_nav=_judged_calm if judged and _judged_calm!=null else _make_nav([],true)
		_judged=null
		_judged_calm=null
		Hubs.carry_over(ways,worker_nav)
	if not restoring_layout and _meet_again():
		walk_revision=revision+1

func set_calm_nest_rings(centers: Array[Vector2], radius: float) -> void:
	if calm_nest_centers == centers and calm_nest_radius == radius:
		return
	calm_nest_centers = centers
	calm_nest_radius = radius
	_judged = null
	_judged_calm = null
	var ways:=worker_nav
	worker_nav = _make_nav([],true)
	Hubs.carry_over(ways,worker_nav)
	hero_nav = _make_nav([],true,false)
	revision += 1
	walk_revision = revision

## Stage 2: Guards on a clearing walk real routes that may enter a calm nest's ring (the town's
## navigation without the rings; buildings and walls still block).
func clearing_path(from: Vector3,to: Vector3) -> Array[Vector3]:
	return path(from,to,nav)

## Guided hero walks can cross building footprints and still route around calm nests.
func hero_path(from: Vector3,to: Vector3) -> Array[Vector3]:
	return path(from,to,hero_nav)

## After the layout changed: does the way somebody is walking still lead to `to`, with nothing new in it?
## `seen`: the revision this way was last looked at; when no way changed since, it still holds.
func way_holds(from: Vector3,route: Array,to: Vector3,seen: int=-1) -> bool:
	if route.is_empty() or worker_nav==null or not to.is_finite() or route.back()!=Vector3(to.x,0,to.z):
		return false
	if seen>=walk_revision:
		return true
	var before:=from
	var last:=route.size()-1
	for i in route.size():
		var point: Vector3=route[i]
		if i<last and worker_nav.is_point_solid(nav_id(point)):
			return false
		# Between two neighbouring free cells nothing can stand.
		if (i==0 or i==last or absf(point.x-before.x)+absf(point.z-before.z)>1.01) and not segment_clear(before,point,worker_nav):
			return false
		before=point
	return true

func worker_path(from: Vector3,to: Vector3) -> Array[Vector3]:
	return path(from,to,worker_nav)

## Where each was found last (asked hundreds of times in a step): looked at first, so it never has to be thrown away.
var _found_at: Dictionary={}
var _found_anchor: Dictionary={}
func building_at(cell: Vector2i) -> int:
	var last: int=_found_at.get(cell,-1)
	if last>=0 and last<buildings.size() and buildings[last]["cells"].has(cell):
		return last
	for i in range(buildings.size()):
		if buildings[i]["cells"].has(cell):
			_found_at[cell]=i
			return i
	return -1

func demolition_preview(cell: Vector2i) -> Dictionary:
	var index:=building_at(cell)
	if index<0:
		return {"ok":false,"reason":"Select a constructed building.","refund":{}}
	var item: Dictionary=buildings[index]
	var kind: String=item["kind"]
	var cap:=ledger.storage_capacity
	if HOLDER_KINDS.has(kind):
		cap-=holder_capacity_of(item)
	for site in sites:
		if site["anchor"]==item["anchor"]:
			return {"ok":false,"reason":"Cancel the upgrade first.","refund":{}}
	# Half of what the last one of its kind cost. Its level belongs to the kind and stays, so it brings nothing back.
	var spent: Dictionary={}
	for level in range(1,(1 if level_together(kind) else int(item.get("level",1)))+1):
		var level_cost:=base_cost(kind,level)
		if level==1:
			for good in level_cost:
				level_cost[good]=ceili(float(level_cost[good])*_times(kind,1,maxi(0,copies(kind)-1))-0.0001)
		for key in level_cost:
			spent[key]=int(spent.get(key,0))+int(level_cost[key])
	for level in range(1,int(item.get("base",0))+1):
		var below:=base_cost("wall",level)
		for key in below:
			spent[key]=int(spent.get(key,0))+int(below[key])
	var refund := demolition_refund(spent)
	var total := 0
	for amount in refund.values():
		total += int(amount)
	if ledger.stock_total()+total>cap:
		return {"ok":false,"reason":"Free storage for the reduced capacity and refund.","refund":refund}
	return {"ok":true,"reason":"Remove "+kind.replace("_"," ")+" and recover materials.","refund":refund,"cap":cap,"index":index}

func demolition_refund(spent: Dictionary) -> Dictionary:
	var refund := {}
	for good in spent:
		var amount := floori(float(spent[good]) * float(cfg["strategy"]["demolition_refund"]))
		if amount > 0:
			refund[good] = amount
	return refund

func demolish(cell: Vector2i) -> bool:
	var p:=demolition_preview(cell)
	if not p["ok"]:
		last_result=p["reason"]
		return false
	var item: Dictionary=buildings[p["index"]]
	# Capacity and refund were validated together. No deletion and no partial refund.
	# A depot's stock moves into the other holders first, then the refund is stored.
	if HOLDER_KINDS.has(item["kind"]) and not ledger.remove_holder(holder_id(item["kind"],item["anchor"])):
		last_result="Free storage for the reduced capacity and refund."
		return false
	if not ledger.transact({},p["refund"]):
		last_result="Refund cannot fit."
		return false
	buildings.remove_at(p["index"])
	_vacate(item["cells"])
	_rebuild_nav()
	revision+=1
	last_result="Building removed. Materials refunded."
	return true

# --- pieces that move (sim_borders) ------------------------------------------------------------------
func lift(item: Dictionary) -> void:
	buildings.erase(item)
	_vacate(item["cells"])

func relaid() -> void:
	_rebuild_nav()
	revision+=1

## Puts a lifted piece down at another place, with everything it had. False where it may not stand.
func set_down(item: Dictionary,anchor: Vector2i) -> bool:
	lenient=true
	var check:=preview(item["kind"],anchor,item["rotated"])
	lenient=false
	if not check["ok"]:
		return false
	var piece:=item.duplicate()
	for key in ["cells","rect","access"]:
		piece[key]=check[key]
	piece["anchor"]=anchor
	buildings.append(piece)
	_vacate(piece["cells"])
	relaid()
	return true

func put_back(before: Array) -> void:
	for b in buildings.duplicate():
		lift(b)
	for b in before:
		buildings.append(b)
		for c in b["cells"]:
			occupied[c]=b["kind"]
	relaid()

func move_plan(id: String,anchor: Vector2i) -> bool:
	var index:=_plan_index(id)
	if index<0:
		return false
	var plan:=_take_plan(index)
	var to:=anchor
	lenient=true
	var check:=_footprint_preview(plan["kind"],to,plan["rotated"])
	lenient=false
	if not check["ok"]:
		to=plan["anchor"]
		check={"ok":true,"cells":plan["cells"],"rect":plan["rect"]}
	if fallen.has(plan["anchor"]) and to!=plan["anchor"]:
		fallen[to]=fallen[plan["anchor"]]
		fallen.erase(plan["anchor"])
	_add_plan(plan["kind"],to,plan["rotated"],check)
	plans.insert(index,plans.pop_back())
	return to==anchor

## A building is gone (sim_world.ruin_building emptied it). The same one stays as a plan where it still fits.
func ruin(anchor: Vector2i) -> void:
	var index:=building_at_anchor(anchor)
	if index<0:
		return
	var item: Dictionary=buildings[index]
	buildings.remove_at(index)
	_vacate(item["cells"])
	_rebuild_nav()
	revision+=1
	# It stood here a moment ago, so its place and its door are good; whether it cuts anybody off is asked when it starts.
	var check:=_footprint_preview(item["kind"],anchor,item["rotated"])
	if check["ok"]:
		check["access"]=item["access"]
		fallen[anchor]=item["kind"]
		_add_plan(item["kind"],anchor,item["rotated"],check)
		plans.push_front(plans.pop_back())

func is_dropoff(point: Vector3) -> bool:
	return Vector3(point.x,0,point.z).distance_to(HQ)<=0.2 or at_depot(point)

func all_goals() -> Array:
	var result:=GOALS.values()
	# Preserve access even before the new region is bought.
	for section in extra_goals:
		result.append_array(extra_goals[section].values())
	return result

## A Depot or a Warehouse stands (the town has storage besides HQ).
func has_store() -> bool:
	return STORE_KINDS.any(func(kind): return has_building(kind))

func depot_count() -> int:
	var count:=0
	for b in buildings:
		if b["kind"]=="depot":
			count+=1
	return count

## Stable storage-holder id for a depot (its anchor cell).
func depot_id(anchor: Vector2i) -> String:
	return "depot_%d_%d" % [anchor.x,anchor.y]

func holder_id(kind: String,anchor: Vector2i) -> String:
	return "%s_%d_%d" % [kind,anchor.x,anchor.y]

## Storage the hero can reach from any side. Workers still deliver at the actual entrance.
func hero_holder_at(p: Vector3) -> String:
	var best := ""
	var best_distance := INF
	for b in buildings:
		if not HOLDER_KINDS.has(b["kind"]):
			continue
		var distance := Layout.footprint_distance(p, b["rect"], b["access"], 1.05)
		if not STORE_KINDS.has(b["kind"]): # a real store in reach comes first
			distance += 100.0
		if distance < best_distance:
			best = holder_id(b["kind"], b["anchor"])
			best_distance = distance
	return best

## Which holder a unit standing at this point drops goods into ("" if none).
func holder_id_at(p: Vector3) -> String:
	if Vector3(p.x,0,p.z).distance_to(HQ)<=0.2:
		return Ledger.HQ_ID
	var best:=""
	var best_distance:=INF
	for b in buildings:
		if HOLDER_KINDS.has(b["kind"]):
			var d:=(Vector3(p.x,0,p.z)-Vector3(b["access"])).length()
			if d<=1.05 and d<best_distance:
				best=holder_id(b["kind"],b["anchor"])
				best_distance=d
	return best

## Nearest drop-off (by walking route) whose holder still has room; empty if none.
func deposit_route_with_room(from: Vector3,_good: String="") -> Array[Vector3]:
	var best: Array[Vector3]=[]
	if ledger.free_storage()<=0:
		return best
	var distance:=INF
	var options: Array=[{"id":Ledger.HQ_ID,"point":HQ}]
	for b in buildings:
		if HOLDER_KINDS.has(b["kind"]):
			options.append({"id":holder_id(b["kind"],b["anchor"]),"point":b["access"]})
	# The nearest as the crow flies first: a way is never shorter than that, so the far ones need no search at all.
	var here:=Vector3(from.x,0,from.z)
	var far:=options.map(func(option): return here.distance_to(option["point"]))
	var line:=range(options.size())
	line.sort_custom(func(a,b): return far[a]<far[b] or (far[a]==far[b] and a<b))
	for i in line:
		if far[i]>=distance:
			break
		var option: Dictionary=options[i]
		var candidate:=worker_path(from,option["point"])
		if candidate.is_empty():
			continue
		var length:=route_length(from,candidate)
		if length<distance:
			best=candidate
			distance=length
	return best

func depot_capacity(anchor: Vector2i) -> int:
	var index:=building_at_anchor(anchor)
	var level:=int(buildings[index].get("level",1)) if index>=0 else 1
	return holder_capacity_of({"kind":"depot","anchor":anchor,"level":level})

func building_at_anchor(anchor: Vector2i) -> int:
	var last: int=_found_anchor.get(anchor,-1)
	if last>=0 and last<buildings.size() and buildings[last]["anchor"]==anchor:
		return last
	for i in range(buildings.size()):
		if buildings[i]["anchor"]==anchor:
			_found_anchor[anchor]=i
			return i
	return -1

func regional_factor(role: String) -> float:
	# Asked for every good in every step; only another land or another run changes it.
	var made_of:=[owned.size(),revision,land.number,land.city,land.regions.size()]
	if made_of!=_factors_of or not is_same(_factors_owned,owned) or not is_same(_factors_land,land.regions):
		_factors_of=made_of
		_factors_owned=owned
		_factors_land=land.regions
		_factors={}
	if not _factors.has(role):
		_factors[role]=1.0/land.gather_bonus(role,owned)
	return _factors[role]

var _factors: Dictionary={}
var _factors_of: Array=[]
var _factors_owned: Dictionary={}
var _factors_land: Dictionary={}

## The last layout that passed every check below in this session (same land and ground): everything that stands or is
## being built, as place -> where people meet it. All of it stood together with every way open, so any part of it does
## too, in whatever order: only a gate that is gone can close a way. Autosave sets trust_repeat: what is exactly as it
## was proven is put back without searching all its routes again, so a save in a big town does not stop the game
## (a site that became a building is the same thing on the ground). Anything new, moved or changed is checked in full,
## with all that comes after it, and loading a file always checks everything.
static var _proven: Dictionary={}
var trust_repeat:=false

func _ground_key(sections: Array) -> Array:
	return [sections,obstacles,calm_nest_centers,calm_nest_radius,nest_sections,land.regions,land.blocked_cells()]

## What it is on the ground: a tower on a wall closes no more than the wall did.
static func _place_key(record: Dictionary) -> Array:
	return ["wall" if record.get("kind") in ROW_KINDS else record.get("kind"),record.get("anchor"),record.get("rotated")]

func restore_layout(sections: Array,records: Array,site_records: Array=[]) -> bool:
	return Callable(self,"_restore_layout").call(sections,records,site_records)

## Set by an autosave that checks its copy in pieces: gives the signal to wait for (see session_save.gd). Then this
## has to be awaited; without it the answer comes at once.
var breathe:=Callable()
func _restore_layout(sections: Array,records: Array,site_records: Array) -> bool:
	restoring_layout=true
	var known: Dictionary={}
	if trust_repeat and is_same(_proven.get("cfg"),cfg) and _proven["ground"]==_ground_key(sections):
		known=_proven["places"]
		var here:={}
		for record in records+site_records:
			if record is Dictionary:
				here[_place_key(record)]=true
		if known.keys().any(func(key): return key[0]=="gate" and not here.has(key)): # it held a way open
			known={}
	var repeat:=true
	var stale_nav:=false
	var places: Dictionary={}
	var moved: Array=[] # known, but people come to it at another side now: looked at when everything stands
	var looked:=0
	# Called only on a fresh staged settlement, never the live session.
	if sections.is_empty() or sections[0]!=Vector2i(1,1) or sections.size()>Valley.all_sections().size() or records.size()>Valley.CELLS:
		return false
	for i in range(1,sections.size()):
		if not sections[i] is Vector2i or not adjacent(sections[i]):
			return false
		owned[sections[i]]=true
	for record in records:
		looked+=1 if repeat else 8 # one that is checked in full takes as long as many that are only put back
		if breathe.is_valid() and looked>=16:
			looked=0
			await breathe.call()
		if not record is Dictionary or not record.get("kind") is String or not record.get("anchor") is Vector2i or not record.get("rotated") is bool or not record.get("access") is Vector3:
			return false
		var kind: String=record["kind"]
		var anchor: Vector2i=record["anchor"]
		var rotated: bool=record["rotated"]
		var access: Vector3=record["access"]
		repeat=repeat and _stood(known,record)
		if repeat and known.get(_place_key(record))!=access and not is_defence(kind):
			moved.append(access)
		if not repeat and stale_nav:
			_rebuild_nav()
			stale_nav=false
		var p:=_footprint_preview(kind,anchor,rotated) if repeat else preview(kind,anchor,rotated)
		if not p["ok"]:
			return false
		places[_place_key(record)]=access
		var rect: Rect2=p["rect"]
		if not _meets(access,rect):
			return false
		var level: Variant=record.get("priority","normal")
		if not level is String or not cfg["jobs"]["building_weights"].has(level):
			return false
		var saved_level: Variant=record.get("level",1)
		if not saved_level is int or saved_level<1 or saved_level>saved_levels(kind):
			return false
		var item: Dictionary={"kind":kind,"anchor":anchor,"rotated":rotated,"cells":p["cells"],"rect":rect,"access":access,"priority":level,"level":saved_level}
		var base: Variant=record.get("base",0)
		if not base is int or base<0 or base>max_level("wall") or (base>0 and not kind in ON_WALL):
			return false
		if base>0:
			item["base"]=base
		buildings.append(item)
		for cell in item["cells"]:
			occupied[cell]=kind
		_register_holder(item)
		if repeat:
			stale_nav=true
			continue
		var before:=nav
		_rebuild_nav()
		_keep_reach(rect,before,0.0 if kind in ROW_KINDS else ELBOW)
		# Where people come to a wall, gate or tower moves with what is built round it (see _meet_again).
		if not is_defence(kind) and worker_path(HQ,access).is_empty():
			return false
	if breathe.is_valid():
		await breathe.call()
	if site_records.size()>MAX_SAVED_SITES:
		return false
	for record in site_records:
		if not record is Dictionary or not record.get("kind") is String or not record.get("anchor") is Vector2i or not record.get("rotated") is bool or not record.get("access") is Vector3:
			return false
		var site_kind: String=record["kind"]
		if site_kind=="paving":
			var pcell: Vector2i=record["anchor"]
			if not valid_cell(pcell) or not owned.has(section_of(pcell)) or paved.has(pcell) or occupied.has(pcell):
				return false
			sites.append(_paving_item(pcell))
			stale_nav=true
			continue
		if record.get("upgrade",false)==true:
			var host:=building_at_anchor(record["anchor"])
			var target: Variant=record.get("level_to")
			var on_wall: bool=host>=0 and buildings[host]["kind"]=="wall" and site_kind in ON_WALL
			if host<0 or not (on_wall or buildings[host]["kind"]==site_kind) or not target is int or target!=(1 if on_wall else int(buildings[host].get("level",1))+1) or target>saved_levels(site_kind):
				return false
			var upgrade_level: Variant=record.get("priority","normal")
			if not upgrade_level is String or not cfg["jobs"]["building_weights"].has(upgrade_level):
				return false
			var host_item: Dictionary=buildings[host]
			sites.append({"id":upgrade_site_id(site_kind,record["anchor"],target),"kind":site_kind,"anchor":host_item["anchor"],"rotated":host_item["rotated"],"cells":host_item["cells"],"rect":host_item["rect"],"access":host_item["access"],"priority":upgrade_level,"upgrade":true,"level_to":target})
			if not _read_price(record,sites.back()):
				return false
			stale_nav=true
			continue
		repeat=repeat and _stood(known,record)
		if repeat and known.get(_place_key(record))!=record["access"]:
			if not record["access"].is_equal_approx(nav_point(nav_id(record["access"]))):
				return false
			if not is_defence(site_kind):
				moved.append(record["access"])
		if not repeat:
			if stale_nav:
				_rebuild_nav()
				stale_nav=false
			if breathe.is_valid():
				await breathe.call()
		var site_preview:=_footprint_preview(site_kind,record["anchor"],record["rotated"]) if repeat else preview(site_kind,record["anchor"],record["rotated"])
		if not site_preview["ok"]:
			return false
		var site_level: Variant=record.get("priority","normal")
		if not site_level is String or not cfg["jobs"]["building_weights"].has(site_level):
			return false
		if not (_meets(record["access"],site_preview["rect"]) if repeat else _site_door_ok(record["access"],site_preview,is_defence(site_kind))):
			return false
		places[_place_key(record)]=record["access"]
		var site_item: Dictionary={"id":site_id(site_kind,record["anchor"]),"kind":site_kind,"anchor":record["anchor"],"rotated":record["rotated"],"cells":site_preview["cells"],"rect":site_preview["rect"],"access":record["access"],"priority":site_level}
		if not _read_price(record,site_item):
			return false
		sites.append(site_item)
		for cell in site_item["cells"]:
			occupied[cell]="site"
		if repeat:
			stale_nav=true
		else:
			_rebuild_nav()
	restoring_layout=false
	if breathe.is_valid():
		await breathe.call()
	if stale_nav:
		# Doors were looked for again when this town was last changed: an autosave only repeats what is there.
		restoring_layout=trust_repeat
		_rebuild_nav()
		restoring_layout=false
	elif not trust_repeat:
		_meet_again()
	if moved.any(func(at): return worker_path(HQ,at).is_empty()):
		return false
	_proven={"cfg":cfg,"ground":_ground_key(sections).duplicate(true),"places":places}
	revision+=1
	return true

## Did exactly this stand on the ground when the layout was proven? A gate where a wall was only opens a way.
static func _stood(known: Dictionary,record: Dictionary) -> bool:
	return known.has(_place_key(record)) or record["kind"]=="gate" and known.has(["wall",record["anchor"],record["rotated"]])

## The price a saved site was begun for (2026-12-24, optional): goods in sensible amounts. They need not be the goods it
## costs today: prices change, what was begun is finished as it was begun.
func _read_price(record: Dictionary,item: Dictionary) -> bool:
	if not record.has("price"):
		return true
	var saved: Variant=record["price"]
	if not saved is Dictionary or saved.is_empty() or saved.size()>12:
		return false
	for good in saved:
		if not good in Ledger.KINDS or not saved[good] is int or saved[good]<1 or saved[good]>100000:
			return false
	item["price"]=saved.duplicate()
	return true

## Levels of kinds from a save (optional).
func restore_kind_levels(record: Variant) -> bool:
	if not record is Dictionary:
		return false
	for kind in record:
		if not kind is String or not record[kind] is int or record[kind]<1 or record[kind]>saved_levels(kind):
			return false
	kind_levels=record.duplicate()
	return true

## A site keeps the side it was given, also when something built since would make another side nearer.
func _site_door_ok(access: Vector3,check: Dictionary,defence: bool) -> bool:
	if access.is_equal_approx(check["access"]):
		return true
	var rect: Rect2=check["rect"]
	if not _meets(access,rect):
		return false
	return access.is_equal_approx(nav_point(nav_id(access))) and (defence or not worker_path(HQ,access).is_empty())

func building_count(kind: String) -> int:
	var count:=0
	for b in buildings:
		if b["kind"]==kind:
			count+=1
	return count

## The blocks of a grid that can lie in this box, from an index over 8 m squares (made on the first question).
const BLOCK_SQUARE:=8.0
static func _blocks_near(box: Rect2,g: AStarGrid2D) -> Array:
	var low:=Vector2i((box.position/BLOCK_SQUARE).floor())
	if low!=Vector2i((box.end/BLOCK_SQUARE).floor()):
		return g.get_meta("blocks",[])
	if not g.has_meta("squares"):
		var made:={}
		for block in g.get_meta("blocks",[]):
			var from:=Vector2i((block.position/BLOCK_SQUARE).floor())
			var to:=Vector2i((block.end/BLOCK_SQUARE).floor())
			for x in range(from.x,to.x+1):
				for y in range(from.y,to.y+1):
					var square:=Vector2i(x,y)
					if not made.has(square):
						made[square]=[]
					made[square].append(block)
		g.set_meta("squares",made)
	return g.get_meta("squares").get(low,[])

func segment_clear(a: Vector3,b: Vector3,g: AStarGrid2D, escape_nest: Vector2 = Vector2.INF) -> bool:
	var from:=Vector2(a.x,a.z)
	var to:=Vector2(b.x,b.z)
	for center in _rings_near(from,to,g):
		if center == escape_nest:
			continue
		var closest := Geometry2D.get_closest_point_to_segment(center, from, to)
		if closest.distance_squared_to(center) <= calm_nest_radius * calm_nest_radius:
			return false
	# Nearly every block lies far away: one look at the box around the line settles those.
	var box:=Rect2(from,Vector2.ZERO).expand(to).grow(0.35)
	for block in _blocks_near(box,g):
		if not box.intersects(block):
			continue
		var rect: Rect2=block.grow(0.33)
		if rect.has_point(from) or rect.has_point(to):
			return false
		var corners: Array[Vector2]=[rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)]
		for i in range(4):
			if Geometry2D.segment_intersects_segment(from,to,corners[i],corners[(i+1)%4])!=null:
				return false
	return true
