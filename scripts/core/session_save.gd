extends RefCounted
const Valley = preload("res://scripts/core/valley.gd")
# Binary variant snapshots, no object decoding, bounded reads, checksum and
# backup rotation. Decode into staged models before touching the active world.
const Ledger=preload("res://scripts/core/slice_inventory.gd")
const UiProgress=preload("res://scripts/ui/ui_progress.gd")
const UiTeaching=preload("res://scripts/ui/ui_teaching.gd")
const Strategy=preload("res://scripts/systems/strategy.gd")
const Economy=preload("res://scripts/systems/faction_economy.gd")
const Settlement=preload("res://scripts/systems/settlement.gd")
const Threats=preload("res://scripts/systems/threats.gd")
const Autonomy=preload("res://scripts/systems/autonomy.gd")
const Content=preload("res://scripts/core/content.gd")
## v31 (Stage 3, M5-01): the Ambitions board, saved as the top-level "ambitions" record.
## v33 (Stage 3, M5-02): housing arrivals per day and village migrants. (v31 and v33 were built in parallel;
## v32 was never used.)
## v34 stores hero training and station cargo intent.
## v35 stored the Drop point carts (top-level "carts", gone in v37); older saves have no Drop points.
## v36 (owner, 2026-12-22): attacks, guards that are no people, items that wear. Feasts, comforts, gifts and
## the Fast/Thrifty choice are gone.
## v37 (owner, 2026-12-26): one stock for the whole town. Drop points hold nothing and have no carts (what rolled on one
## is back in storage), storage rules per building are gone, `jobs.safe` says how much of a good is always kept.
const VERSION:=37
const LEGACY_VERSIONS:=[1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,33,34,35,36]
const Neighbors=preload("res://scripts/sim/sim_neighbors.gd")
const Nests=preload("res://scripts/sim/sim_nests.gd")
const Combat=preload("res://scripts/sim/sim_combat.gd")
const Gear=preload("res://scripts/sim/sim_gear.gd")
const Guards=preload("res://scripts/sim/sim_guards.gd")
const Raids=preload("res://scripts/sim/sim_raids.gd")
const Frontier=preload("res://scripts/sim/sim_frontier.gd")
const TradePost=preload("res://scripts/sim/sim_trade_post.gd")
const Army=preload("res://scripts/sim/sim_army.gd")
const Expeditions=preload("res://scripts/sim/sim_expeditions.gd")
const Dealer=preload("res://scripts/sim/sim_dealer.gd")
const Shelf=preload("res://scripts/sim/sim_shelf.gd")
const Roads=preload("res://scripts/sim/sim_roads.gd")
const AutoStaff=preload("res://scripts/sim/sim_autostaff.gd")
const Ambitions=preload("res://scripts/sim/sim_ambitions.gd")
const Orders=preload("res://scripts/sim/sim_orders.gd")
const Skills=preload("res://scripts/sim/sim_skills.gd")
const Trips=preload("res://scripts/sim/sim_trips.gd")
const Squads=preload("res://scripts/sim/sim_squads.gd")
const Styles=preload("res://scripts/sim/sim_styles.gd")
const Fine=preload("res://scripts/sim/sim_fine.gd")
const Masters=preload("res://scripts/sim/sim_masters.gd")
const Chores=preload("res://scripts/sim/sim_chores.gd")
const Heat=preload("res://scripts/sim/sim_heat.gd")
const Out=preload("res://scripts/sim/sim_out.gd")
const Spoils=preload("res://scripts/sim/sim_spoils.gd")
const Steps=preload("res://scripts/sim/sim_steps.gd")
const Warden=preload("res://scripts/sim/sim_warden.gd")
const Cities=preload("res://scripts/sim/sim_cities.gd")
const SimWorld=preload("res://scripts/sim/sim_world.gd")
const Fields=preload("res://scripts/sim/sim_fields.gd")
const Facts=preload("res://scripts/sim/sim_facts.gd")
const Paths=preload("res://scripts/sim/sim_paths.gd")
const GEAR_ITEMS:=["backpack_12","backpack_16","backpack_24","hero_pack_1","hero_pack_2","hero_pack_3"]
const DayNight=preload("res://scripts/sim/sim_daynight.gd")
const Retired=preload("res://scripts/core/retired_buildings.gd")
const Roles=preload("res://scripts/core/roles.gd")
const Housing=preload("res://scripts/sim/sim_housing.gd")
const Site=preload("res://scripts/sim/sim_site.gd")
const Station=preload("res://scripts/sim/sim_station.gd")
const JobBoard=preload("res://scripts/sim/sim_job_board.gd")
const DIFFICULTIES:=["relaxed","standard","challenge"]
const MAX_BYTES:=1048576
const MAGIC:="OUTPOST1"
const DEFAULT_PATH:="user://outpost-session.dat"
const ROLES=Roles.ALL
const STATES=["idle","outbound","gathering","returning","blocked","guarding","going_home","target met","path blocked","injured","dead","waiting","to_source","to_dest","to_station","operating","to_site","building","to_stop","sleeping"]

static func capture(world) -> Dictionary:
	world.ensure_recruit_views()
	var data:=_town(world.sim,world.recruits)
	data["player"]={"position":world.player.global_position if world.sim.combat.hero_down<=0.0 else world.sim.combat.hero_awake()["position"],"hp":world.sim.combat.hero_awake()["hp"],"facing":world.sim.hero.facing}
	data["ui"]=world.ui_progress.snapshot().merged({"teach":world.ui_teaching.snapshot()})
	data["sound"]=world.sound.enabled
	# The other town, packed, and the convoy between them (optional: only once it is founded).
	var cities: Dictionary=world.sim.cities.snapshot()
	if not cities.is_empty():
		data["cities"]=cities
	return data

## A town nobody looks at (sim_cities founds one): the same record without a screen.
static func town_record(sim) -> Dictionary:
	var data:=_town(sim,sim.workers)
	data["player"]={"position":sim.hero.position,"hp":sim.hero.hp,"facing":sim.hero.facing}
	data["sound"]=true
	return data

## `people`: the workers of the simulation, or what shows them on the screen.
static func _town(sim,people: Array) -> Dictionary:
	var items:Array=[]
	for b in sim.settlement.buildings:
		items.append({"kind":b["kind"],"anchor":b["anchor"],"rotated":b["rotated"],"access":b["access"],"priority":b.get("priority","normal"),"level":int(b.get("level",1))})
		if int(b.get("base",0))>0:
			items[-1]["base"]=int(b["base"])
	var workers:Array=[]
	for worker in people:
		var one=worker.sim if worker is Node else worker
		workers.append({"id":worker.recruit_id,"position":worker.position,"role":worker.role,"requested":worker.requested_role,"state":worker.state,"cargo":worker.cargo,"cargo_kind":worker.cargo_kind,"elapsed":worker.elapsed,"health":worker.health_status,"route":worker.route.duplicate(),"task":one.task,"job":one.job.duplicate(true),"time_in":one.time_in.duplicate(),"route_fresh":worker.route_revision==sim.settlement.revision,"produced":one.produced,"tier":one.tier,"earned":one.earned_tier,"house":one.house_id,"name":one.person_name,"trait":one.survivor_trait,"actions":one.actions.duplicate(),"sleeping":one.sleeping,"drop":one.drop_station,"workplace":one.workplace,"route_def":one.route_def.duplicate(true),"until":one.gather_until,"pack":one.pack,"node":one.gather_node,"protected":one.cargo_protected})
		if one.trip_active: # how long the way took is what the automatic jobs go by
			workers[-1]["trip"]=[one.trip_kind,one.trip_elapsed]
		if worker.state=="to_stop":
			# M4-04: a Trader mid-route is saved at home with the load to put away (the trip restarts).
			workers[workers.size()-1]["state"]="returning" if worker.cargo>0 else "waiting"
			workers[workers.size()-1]["route"]=[]
			workers[workers.size()-1]["job"]={}
	var data:={"schema":VERSION,
		"ledger":{"site_reserved":sim.inventory.site_reservations_snapshot(),"stock":sim.inventory.stock_snapshot(),"holders":sim.inventory.holders_snapshot(),"cargo":sim.inventory.cargo_snapshot(),"cache":sim.inventory.cache_snapshot(),"cache_limit":maxi(sim.inventory.cache_capacity,int(sim.config["economy"]["cache_capacity"])),"deposited":sim.inventory.deposited_snapshot()},
		"land":sim.settlement.owned.keys(),"fog":sim.settlement.revealed.keys(),"buildings":items,
		"gear":{"unlocked":sim.strategy.unlocked.duplicate(),"bag":sim.strategy.bag,"weapon":sim.strategy.weapon,"armored":sim.strategy.armored,"magazine":sim.strategy.magazine,"reserve":sim.strategy.reserve,"locker":sim.strategy.ammo_locker,"store":sim.strategy.gear_store.duplicate(),"hero_pack":sim.strategy.hero_pack,"traits":sim.strategy.traits.duplicate(),"fetch":sim.hero_fetch.duplicate(),"leaves":sim.hero_work.leaves.keys()},
		"faction":{"recruited":sim.faction.recruited,"assignments":sim.faction.assignments.duplicate(),"targets":sim.faction.targets.duplicate(),"stage":sim.settlement.owned.size()-1,"assigned":sim.faction.first_assigned,"health":sim.faction.health.duplicate()},
		"sim":{"ticks":sim.clock.ticks,"difficulty":sim.difficulty},
		"consumed":sim.construction_consumed.duplicate(),
		"sites":sim.settlement.sites.map(func(site):
			return {"kind":site["kind"],"anchor":site["anchor"],"rotated":site["rotated"],"access":site["access"],"priority":site.get("priority","normal"),"upgrade":site.get("upgrade",false),"level_to":int(site.get("level_to",1)),"price":sim.settlement.site_price(site),"state":sim.sites[site["id"]].snapshot()}),
		"kind_levels":sim.settlement.kind_levels.duplicate(),
		"plans":sim.settlement.plans_snapshot().map(func(plan):
			return {"kind":plan["kind"],"anchor":plan["anchor"],"rotated":plan["rotated"]}),
		"raises":sim.settlement.raises_snapshot(),
		"fallen":sim.settlement.fallen.duplicate(),
		"blueprints":sim.settlement.blueprints.keys(),
		"housing":sim.housing.snapshot(),
		"daynight":sim.daynight.snapshot(),
		"stations":sim.station_ids().reduce(func(acc,id):
			acc[id]=sim.stations[id].snapshot()
			return acc,{}),
		"jobs":{"orders":sim.job_board.orders.duplicate(),"safe":sim.job_board.safe.duplicate(true),"max_stock":sim.job_board.max_stock.duplicate(),"first":sim.job_board.load_order.duplicate(),"raw":sim.job_board.raw_marks.duplicate()},
		"paths":sim.paths.snapshot(),
		"neighbors":sim.neighbors.snapshot(),
		"nests":sim.nests.snapshot(),
		"combat":sim.combat.snapshot(),"items":sim.gear.snapshot(),"guards":sim.guards.snapshot(),"raids":sim.raids.snapshot(),
		"v2":sim.v2_snapshot(),
		"ambitions":sim.ambitions.snapshot(),
		"fields":sim.fields.snapshot(),
		"facts":sim.facts.snapshot(),
		"threats":sim.risk.snapshot(),"autonomy":sim.autonomy.snapshot(),
		"workers":workers}
	# Always there, also when empty: a save without it is from before skills and is converted (Skills.from_old).
	data["skills"]=sim.skills.snapshot()
	var village_orders: Dictionary=sim.village_orders.snapshot()
	if not village_orders.is_empty():
		data["village_orders"]=village_orders
	var deal: Dictionary=sim.dealer.snapshot()
	if not deal.is_empty():
		data["deal"]=deal
	var shelf: Dictionary=sim.shelf.snapshot()
	if not shelf.is_empty():
		data["shelf"]=shelf
	var run_land: Dictionary=sim.land.snapshot()
	if not run_land.is_empty():
		data["run_land"]=run_land
	var roads: Dictionary=sim.roads.snapshot()
	if not roads.is_empty():
		data["roads"]=roads
	var trips: Dictionary=sim.trips.snapshot()
	if not trips.is_empty():
		data["trips"]=trips
	var squads: Dictionary=sim.squads.snapshot()
	if not squads.is_empty():
		data["squads"]=squads
	var masters: Dictionary=sim.masters.snapshot()
	if not masters.is_empty():
		data["masters"]=masters
	var chores: Dictionary=sim.chores.snapshot()
	if not chores.is_empty():
		data["chores"]=chores
	var heat: Dictionary=sim.heat.snapshot()
	if not heat.is_empty():
		data["heat"]=heat
	var out: Dictionary=sim.out.snapshot()
	if not out.is_empty():
		data["out"]=out
	var spoils: Dictionary=sim.spoils.snapshot()
	if not spoils.is_empty():
		data["spoils"]=spoils
	var styles: Dictionary=sim.styles.snapshot()
	if not styles.is_empty():
		data["styles"]=styles
	var fine: Dictionary=sim.fine.snapshot()
	if not fine.is_empty():
		data["fine"]=fine
	var steps: Dictionary=sim.steps.snapshot()
	if not steps.is_empty():
		data["steps"]=steps
	var warden: Dictionary=sim.warden.snapshot()
	if not warden.is_empty():
		data["warden"]=warden
	return data

static func _digest(bytes: PackedByteArray) -> PackedByteArray:
	var hash:=HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	return hash.finish()

static func read_raw(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f:=FileAccess.open(path,FileAccess.READ)
	if f==null or f.get_length()<=0 or f.get_length()>MAX_BYTES:
		return {}
	var bytes:=f.get_buffer(f.get_length())
	f.close()
	if bytes.size()<=40 or bytes.slice(0,8).get_string_from_ascii()!=MAGIC:
		return {}
	var payload:=bytes.slice(40)
	if _digest(payload)!=bytes.slice(8,40):
		return {}
	var data: Variant=bytes_to_var(payload)
	return data if data is Dictionary and data.get("schema") in LEGACY_VERSIONS+[VERSION] else {}

## Main thread only. In Godot 4.4.1 two threads that read the same constant Array (Ledger.KINDS) get each other's
## elements, so checking a save on a worker thread breaks the check and could also break the running game (tried 2026-12-22).
static func write(path: String,data: Dictionary,cfg: Dictionary) -> bool:
	return check(data,cfg) and store(path,data,cfg)

## The halves of a write: only what passed `check` may be stored.
## Which part of the last save was refused, for the line on the screen ("" = none).
static var refused:=""

static func check(data: Dictionary,cfg: Dictionary) -> bool:
	return not decode(data,cfg,true).is_empty()

## The check in pieces (await it): `breathe` gives the signal each piece waits for.
static func check_slowly(data: Dictionary,cfg: Dictionary,breathe: Callable) -> bool:
	var staged: Dictionary=await _decode_in_pieces().call(data,cfg,true,breathe)
	return not staged.is_empty()

## May the file be written by another thread? Only over the file this session wrote last: then there is nothing to check.
static func plain_store(cfg: Dictionary) -> bool:
	return not _checked_bytes.is_empty() and is_same(cfg,_checked_cfg)

## The other thread's part: bytes and files only, nothing of the game. Returns the bytes in the file, or none when the
## file is not the one written last or something failed; then store() does the whole work on the main thread.
static func store_over(files: Array,magic: PackedByteArray,known: PackedByteArray,data: Dictionary) -> PackedByteArray:
	var none:=PackedByteArray()
	var payload:=var_to_bytes(data)
	var hashing:=HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(payload)
	var bytes:=magic
	bytes.append_array(hashing.finish())
	bytes.append_array(payload)
	if bytes.size()>MAX_BYTES or bytes_to_var(payload)!=data or FileAccess.get_file_as_bytes(files[0])!=known:
		return none
	var f:=FileAccess.open(files[1],FileAccess.WRITE)
	if f==null:
		return none
	f.store_buffer(bytes)
	f.flush()
	var error:=f.get_error()
	f.close()
	if error!=OK or FileAccess.get_file_as_bytes(files[1])!=bytes:
		return none
	if DirAccess.copy_absolute(files[0],files[2])!=OK or DirAccess.rename_absolute(files[2],files[3])!=OK or DirAccess.rename_absolute(files[1],files[0])!=OK:
		return none
	return bytes

static func files_of(path: String) -> Array:
	return ["",".tmp",".bak.tmp",".bak"].map(func(end): return ProjectSettings.globalize_path(path+end))

static func last_bytes() -> PackedByteArray:
	return _checked_bytes

static func stored(bytes: PackedByteArray,cfg: Dictionary) -> void:
	_checked_bytes=bytes
	_checked_cfg=cfg

static func store(path: String,data: Dictionary,cfg: Dictionary) -> bool:
	var payload:=var_to_bytes(data)
	var bytes:=MAGIC.to_ascii_buffer()
	bytes.append_array(_digest(payload))
	bytes.append_array(payload)
	# What the file will give back is what was checked.
	if bytes.size()>MAX_BYTES or bytes_to_var(payload)!=data:
		return false
	# The file this session wrote and checked last time, byte for byte, needs no second check.
	var old_bytes:=FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()
	var checked: bool=not old_bytes.is_empty() and old_bytes==_checked_bytes and is_same(cfg,_checked_cfg)
	var old: Dictionary={} if checked else read_raw(path)
	# If the only valid copy is an interrupted staging file, protect it
	# before opening the next staging file for writing.
	var best: Dictionary={}
	if not checked and old.is_empty():
		best=read_best(path,cfg)
	if best.get("recovered_temp",false):
		var orphan: String=best.get("source_path","")
		var rescue:=path+".recover.tmp"
		if orphan!=rescue:
			if DirAccess.copy_absolute(ProjectSettings.globalize_path(orphan),ProjectSettings.globalize_path(rescue))!=OK:
				return false
		if DirAccess.rename_absolute(ProjectSettings.globalize_path(rescue),ProjectSettings.globalize_path(path+".bak"))!=OK:
			return false
	var tmp:=path+".tmp"
	var f:=FileAccess.open(tmp,FileAccess.WRITE)
	if f==null:
		return false
	f.store_buffer(bytes)
	f.flush()
	var error:=f.get_error()
	f.close()
	if error!=OK or FileAccess.get_file_as_bytes(tmp)!=bytes:
		return false
	# Preserve the previous valid snapshot, not a corrupted primary.
	if checked or (not old.is_empty() and not decode(old,cfg,true).is_empty()):
		var backup_tmp:=path+".bak.tmp"
		if DirAccess.copy_absolute(ProjectSettings.globalize_path(path),ProjectSettings.globalize_path(backup_tmp))!=OK:
			return false
		if DirAccess.rename_absolute(ProjectSettings.globalize_path(backup_tmp),ProjectSettings.globalize_path(path+".bak"))!=OK:
			return false
	_checked_bytes=bytes
	_checked_cfg=cfg
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp),ProjectSettings.globalize_path(path))==OK

## The bytes of the last save that passed every check (see write).
static var _checked_bytes:=PackedByteArray()
static var _checked_cfg: Dictionary={}

static func read_best(path: String,cfg: Dictionary) -> Dictionary:
	for candidate in [path,path+".bak",path+".tmp",path+".bak.tmp",path+".recover.tmp"]:
		var data:=read_raw(candidate)
		if not data.is_empty():
			var staged:=decode(data,cfg)
			if not staged.is_empty():
				staged["backup"]=candidate!=path
				staged["recovered_temp"]=candidate!=path and candidate!=path+".bak"
				staged["source_path"]=candidate
				return staged
	return {}

static func clear(path: String) -> bool:
	var ok:=true
	for suffix in ["",".bak",".tmp",".bak.tmp",".recover.tmp"]:
		if FileAccess.file_exists(path+suffix) and DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))!=OK:
			ok=false
	return ok

static func integer(v: Variant,lo: int,hi: int) -> bool:
	return v is int and v>=lo and v<=hi

static func quantities(data: Variant,cap: int,shared: bool=true,kinds: Array=Ledger.KINDS) -> bool:
	if not data is Dictionary or data.size()!=kinds.size():
		return false
	var total:=0
	for kind in kinds:
		if not integer(data.get(kind),0,cap):
			return false
		total+=int(data[kind])
	return not shared or total<=cap

static func valid_time_in(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	if value.is_empty():
		return true
	for key in ["working","walking_loaded","walking_empty","waiting","idle"]:
		var seconds: Variant=value.get(key)
		if not (seconds is float or seconds is int) or not is_finite(float(seconds)) or float(seconds)<0.0:
			return false
	return true

## A job names all the units a place still wants; the Hauler takes what fits. The biggest pack holds 24, a strong back
## 4 more, and a Trader with every skill for it far more (sim_neighbors MAX_PACK). (2026-12-22: both limits were 16, so a town with a bigger order could not be saved until it was done.)
## SimJobBoard.LOADS, in any order.
const JOB_LOADS := ["sites","homes","machines","rest"]
const MAX_JOB_UNITS := 1000
const MAX_CARGO := Neighbors.MAX_PACK

## A saved job is empty, or a well-formed transport/operate record naming known stations.
static func valid_job(job: Variant,cfg: Dictionary,station_ids: Array,site_ids: Array=[]) -> bool:
	if not job is Dictionary:
		return false
	if job.is_empty():
		return true
	if job.get("type")=="operate":
		return job.get("station") in station_ids
	if job.get("type")=="build":
		return job.get("site") in site_ids
	if job.get("type")!="transport" or not (job.get("good") in Ledger.KINDS or job.get("good")=="ammo" or job.get("good") in GEAR_ITEMS) or not integer(job.get("qty"),0,MAX_JOB_UNITS):
		return false
	for end in ["from","to"]:
		var e: Variant=job.get(end)
		if not e is Dictionary or not e.get("type") in ["holder","station","locker","site","house","lamp","gear","village"] or not e.get("id") is String:
			return false
		if e["type"]=="village":
			var allowed:=false
			for village in cfg["content"]["neighbors"]["neighbors"]:
				if village["id"]==e["id"] and village["sells" if end=="from" else "wants"].has(job["good"]):
					allowed=true
			var other: Variant=job.get("to" if end=="from" else "from")
			if not allowed or not other is Dictionary or other.get("type")!="holder":
				return false
		if e["type"]=="station" and not e["id"] in station_ids:
			return false
		if e["type"]=="site" and not e["id"] in site_ids:
			return false
	# Further stops of the same load (2026-12-24, optional).
	var more: Variant=job.get("more",[])
	if not more is Array or more.size()>8:
		return false
	for part in more:
		if not part is Dictionary or not integer(part.get("qty"),1,MAX_JOB_UNITS) or not part.get("to") is Dictionary or not part["to"].get("type") in ["station","house","lamp"] or not part["to"].get("id") is String:
			return false
		if part["to"]["type"]=="station" and not part["to"]["id"] in station_ids:
			return false
	return true

static func valid_trade_route(r: Dictionary,cfg: Dictionary) -> bool:
	if r.size()!=5 or not r.get("trade") is String or not r.get("sell") is String or not r.get("buy") is String:
		return false
	var n: Dictionary={}
	for row in cfg["content"]["neighbors"]["neighbors"]:
		if str(row["id"])==r["trade"]:
			n=row
	if n.is_empty() or (r["sell"]=="" and r["buy"]==""):
		return false
	if r["sell"]!="" and not n["wants"].has(r["sell"]):
		return false
	if r["buy"]!="" and (not n["sells"].has(r["buy"]) or not r["buy"] in Ledger.KINDS):
		return false
	return integer(r.get("sell_above"),0,9999) and integer(r.get("buy_below"),0,9999)

static func position_ok(value: Variant) -> bool:
	return value is Vector3 and value.is_finite() and value.x>=Valley.WORLD_MIN+0.2 and value.z>=Valley.WORLD_MIN+0.2 and value.x<=Valley.WORLD_MAX-0.2 and value.z<=Valley.WORLD_MAX-0.2 and value.y>=-0.1 and value.y<=3.0

## v8 (Phase 2 M1): currency, trading offers and the supply contract are gone.
## Leftover gold is dropped (owner-approved loss); the new goods start at zero.
## v27 (Stage 1, G1): a saved stock limit equal to the old flat data default was never the player's
## choice, so it becomes automatic; any other value stays an override. Before v27 a good missing from a
## saved max_stock dict had NO limit (the player removed its default), so a good with an old default that
## is absent becomes the "no limit" override (v28, JobBoard.NO_LIMIT). A save from before stock limits
## (no max_stock at all) gets every limit automatic. No goods move.
const OLD_DEFAULT_LIMITS:={"planks":30,"water":20,"fuel":30,"metal":20,"tools":10,"medicine":10,"components":10}
const NO_LIMIT:=-2
static func _migrate_v27_limits(limits: Dictionary) -> Dictionary:
	var kept:={}
	for good in limits:
		if OLD_DEFAULT_LIMITS.has(good) and int(limits[good])==int(OLD_DEFAULT_LIMITS[good]):
			continue
		kept[good]=int(limits[good])
	for good in OLD_DEFAULT_LIMITS:
		if not limits.has(good):
			kept[good]=NO_LIMIT
	return kept

static func _migrate_v8(data: Dictionary) -> void:
	var ld: Variant=data.get("ledger")
	if ld is Dictionary:
		ld.erase("gold")
		for key in ["stock","cargo","cache","deposited"]:
			if ld.get(key) is Dictionary:
				_pad_goods(ld[key])
		if ld.get("holders") is Dictionary:
			for id in ld["holders"]:
				var rec: Variant=ld["holders"][id]
				if rec is Dictionary and rec.get("stock") is Dictionary:
					_pad_goods(rec["stock"])
	var fd: Variant=data.get("faction")
	if fd is Dictionary:
		for key in ["buy","sell","contract"]:
			fd.erase(key)
	var ad: Variant=data.get("autonomy")
	if ad is Dictionary:
		for key in ["mode","gold_floor","budget","earned","spent"]:
			ad.erase(key)

## v9 (Phase 2 M2): the workshop is now a tools station; the v0.20 ammo bench is its own
## 1x1 building. Older workshops (which hosted the ammo bench and its saved buffers) become
## ammo benches at the same anchor; their station ids stay "ammo_bench_x_y".
static func _migrate_v9(data: Dictionary) -> void:
	# Unfinished workshop sites stay workshops (same footprint and cost as before).
	if data.get("buildings") is Array:
		for record in data["buildings"]:
			if record is Dictionary and record.get("kind")=="workshop":
				record["kind"]="ammo_bench"

## v14 (M0-04, owner 2026-12-08): the fishery is gone. Each old fishery (and unfinished fishery
## site) is removed with a full refund of everything it cost (all levels), held and had delivered;
## nothing is deleted (see retired_buildings.gd).
const RETIRED_V14:={"fishery":{"levels":[{"wood":8,"scrap":4},{"planks":4,"scrap":4},{"planks":6,"metal":2}]}}
static func _migrate_v14(data: Dictionary) -> void:
	Retired.retire(data,RETIRED_V14)

## v15 (PD-20, owner 2026-12-08): lamp posts are retired because night is only scenery. Each old
## lamp post (and unfinished lamp site) is removed with a full refund of everything it cost and
## held; the Nothing-deleted rule is in retired_buildings.gd.
const RETIRED_V15:={"lamp_post":{"levels":[{"wood":4,"scrap":4},{"planks":3,"scrap":3},{"planks":4,"metal":2}]}}
static func _migrate_v15(data: Dictionary) -> void:
	Retired.retire(data,RETIRED_V15)

## v16 (M1-01, master 1a): five jobs plus Unassigned. transporter -> Hauler (Trader when it runs a trade
## route), operator and builder -> Maker, generalist and no role -> Unassigned, fighter -> Guard.
## wood / scrap / food stay as directed gatherer roles until M1-05. Pins (workplace) are kept.
static func _migrate_v16(data: Dictionary) -> void:
	var traders: Dictionary={}
	if data.get("workers") is Array:
		for worker in data["workers"]:
			if not worker is Dictionary:
				continue
			var trade: bool=worker.get("route_def") is Dictionary and worker["route_def"].has("trade")
			for key in ["role","requested"]:
				var old: String=str(worker.get(key,"idle"))
				var job: String=Roles.canonical(old)
				if old=="transporter" and trade:
					job="trader"
				worker[key]=job
			if worker.get("requested")=="trader" and worker.get("id") is int:
				traders[int(worker["id"])]=true
	var faction: Variant=data.get("faction")
	if faction is Dictionary and faction.get("assignments") is Dictionary:
		for id in faction["assignments"]:
			var old: String=str(faction["assignments"][id])
			faction["assignments"][id]="trader" if traders.has(int(id)) else Roles.canonical(old)

## v17 (M1-03, master 4.2): the job priority order is gone (the stock limit is the only station control);
## stations gain the "stock_reached" fact. Old saves drop jobs.order and get a zero fact.
static func _migrate_v17(data: Dictionary) -> void:
	if data.get("jobs") is Dictionary:
		data["jobs"].erase("order")
	if data.get("stations") is Dictionary:
		for id in data["stations"]:
			var record: Variant=data["stations"][id]
			if record is Dictionary and record.get("facts") is Dictionary and not record["facts"].has("stock_reached"):
				record["facts"]["stock_reached"]=0.0

## v18 (M1-06, master 1e): one Camp replaces the woodcutter lodge, scavenger hut and forager hut. Each old
## hut (and unfinished hut site) becomes a Camp of the same level at the same place, keeping its stock; every
## id that names it (holder ids, site ids, jobs, routes, keep rules) is renamed, and the Camp takes all three
## raw goods where a hut took one.
const HUT_KINDS:=["woodcutter_lodge","scavenger_hut","forager_hut"]
static func _migrate_v18(data: Dictionary) -> void:
	var regex:=RegEx.new()
	regex.compile("^(site_|upgrade_)?(woodcutter_lodge|scavenger_hut|forager_hut)(_-?\\d+_-?\\d+(_L\\d+)?)$")
	for key in data.keys():
		data[key]=_rename_huts(data[key],regex)
	var ledger: Variant=data.get("ledger")
	if ledger is Dictionary and ledger.get("holders") is Dictionary:
		for id in ledger["holders"]:
			if str(id).begins_with("camp_") and ledger["holders"][id] is Dictionary:
				ledger["holders"][id]["filter"]=["wood","scrap","food"]

## v19 (M2-11): the screen remembers what it has revealed. An older save has revealed nothing yet; the world
## reveals everything the save already qualifies for on its first look.
static func _migrate_v19(data: Dictionary) -> void:
	data["ui"]={"revealed":[]}

## v22 (M4-04): trade routes become route objects owned by the Trading post; each old Hauler route is a
## one-stop route run by that person, now a Trader. Rules that do not check out are left on the worker so
## the save is refused as before.
static func _migrate_v22(data: Dictionary,neighbors: Dictionary,neighbor_data: Dictionary) -> bool:
	var routes:Array=[]
	var next_id:=1
	if data.get("workers") is Array:
		var cfg_like:={"content":{"neighbors":neighbor_data}}
		for worker in data["workers"]:
			if not worker is Dictionary or not worker.get("route_def") is Dictionary or not worker["route_def"].has("trade"):
				continue
			if not worker.get("id") is int or not valid_trade_route(worker["route_def"],cfg_like):
				continue
			var route:=Neighbors.route_from_rule(worker["route_def"],int(worker["id"]),int(worker.get("pack",8)))
			route["id"]=next_id
			next_id+=1
			routes.append(route)
			worker["route_def"]={}
			worker["role"]="trader"
			worker["requested"]="trader"
			var faction: Variant=data.get("faction")
			if faction is Dictionary and faction.get("assignments") is Dictionary:
				for key in faction["assignments"]:
					if int(key)==int(worker["id"]):
						faction["assignments"][key]="trader"
	neighbors["routes"]=routes
	neighbors["next_route"]=next_id
	return true

## v21: old saves recorded blueprint sellers but only a global count for goods trades.
## If any trades cannot be attributed, grandfather the revealed villages that could have traded.
static func _migrate_v21(neighbors: Dictionary, fog: Array) -> void:
	var opened: Array = []
	for purchase in neighbors["bought"]:
		var id: String = purchase.get_slice(":", 0)
		if neighbors["places"].has(id) and not opened.has(id):
			opened.append(id)
	if int(neighbors["trades"]) > neighbors["bought"].size():
		for id in neighbors["places"]:
			if fog.has(neighbors["places"][id]["section"]) and not opened.has(id):
				opened.append(id)
	neighbors["opened"] = opened

static func _rename_huts(value: Variant, regex: RegEx) -> Variant:
	if value is Dictionary:
		var out:={}
		for key in value:
			out[_rename_hut_string(key,regex) if key is String else key]=_rename_huts(value[key],regex)
		return out
	if value is Array:
		var list: Array=[]
		for item in value:
			list.append(_rename_huts(item,regex))
		return list
	if value is String:
		return _rename_hut_string(value,regex)
	return value

static func _rename_hut_string(text: String, regex: RegEx) -> String:
	if text in HUT_KINDS:
		return "camp"
	var m:=regex.search(text)
	if m==null:
		return text
	return m.get_string(1)+"camp"+m.get_string(3)

## v29: mark the part of each holder-to-holder load that the reserve and the site promises are short of
## as protected (goods in transit that a loss may never touch), so the reservations still load.
static func _migrate_v29_protected(data: Dictionary,stock) -> void:
	var ld: Dictionary=data.get("ledger",{}) if data.get("ledger") is Dictionary else {}
	var stock_now: Dictionary=ld.get("stock",{}) if ld.get("stock") is Dictionary else {}
	var promised:={}
	if ld.get("site_reserved") is Dictionary:
		for site_id in ld["site_reserved"]:
			if ld["site_reserved"][site_id] is Dictionary:
				for kind in ld["site_reserved"][site_id]:
					if ld["site_reserved"][site_id][kind] is int:
						promised[kind]=int(promised.get(kind,0))+int(ld["site_reserved"][site_id][kind])
	var short:={}
	for kind in Ledger.KINDS:
		var have:=int(stock_now.get(kind,0)) if stock_now.get(kind,0) is int else 0
		short[kind]=maxi(0,int(stock.reserves.get(kind,0))+int(promised.get(kind,0))-have)
	for worker in data["workers"]:
		if not worker is Dictionary:
			continue
		worker["protected"]=0
		var job: Variant=worker.get("job",{})
		var kind: Variant=worker.get("cargo_kind","")
		if not job is Dictionary or not job.get("from") is Dictionary or not job.get("to") is Dictionary or not kind in Ledger.KINDS or not worker.get("cargo") is int:
			continue
		if job["from"].get("type")!="holder" or job["to"].get("type")!="holder" or int(short.get(kind,0))<=0:
			continue
		var guarded:=mini(int(worker["cargo"]),int(short[kind]))
		worker["protected"]=guarded
		short[kind]=int(short[kind])-guarded

## v30 (Stage 2, one combat): raids, the gate, the deaths budget, the Infected patrol site, the
## practice arena, guard posts and guard groups are gone. Works on the raw save before validation:
##  - guard posts (buildings and sites) are retired with a full refund (Retired.retire);
##  - Guard Training (bought) is refunded; rewards that were won and not yet taken (a won raid not
##    paid, an earned patrol reward) are paid into storage (never deleted). The practice reward is
##    dropped with the practice arena (owner, Q12);
##  - threats keep their sites, site states, serial and last result; the patrol slot is "done";
##  - groups merge into one Guards set (Follow me if any group followed, else Home);
##  - autonomy drops its repair / retreat policies; guard posts on people are cleared;
##  - the dead stay dead (owner, Q11), the injured heal as before.
const RETIRED_V30:={"guard_post":{"levels":[{"wood":10,"scrap":10}]}}
const GUARD_TRAINING_V30:={"wood":8,"scrap":8}
const PATROL_REWARD_V30:={"scrap":5}
const RAID_REWARDS_V30:=[{"scrap":6,"wood":4},{"scrap":8,"wood":6},{"scrap":10,"wood":8}]
static func _migrate_v30(data: Dictionary) -> void:
	Retired.retire(data,RETIRED_V30)
	# A planned (not started) guard post had nothing paid: the plan is dropped.
	if data.get("plans") is Array:
		data["plans"]=data["plans"].filter(func(plan): return not (plan is Dictionary and plan.get("kind")=="guard_post"))
	if data.get("blueprints") is Array:
		data["blueprints"]=data["blueprints"].filter(func(id): return id!="guard_post")
	var owed:={}
	var gd: Variant=data.get("gear")
	if gd is Dictionary and gd.get("unlocked") is Dictionary and gd["unlocked"].has("guard_training"):
		if gd["unlocked"]["guard_training"]==true:
			Retired._add(owed,GUARD_TRAINING_V30)
		gd["unlocked"].erase("guard_training")
	var td: Variant=data.get("threats")
	if td is Dictionary:
		var states: Variant=td.get("site_state")
		if states is Array and states.size()==4:
			if states[3]=="earned":
				Retired._add(owed,PATROL_REWARD_V30)
			states[3]="done"
		var raids: Variant=td.get("raids")
		var paid: Variant=td.get("paid")
		if raids is Array and paid is Array and raids.size()==3 and paid.size()==3:
			for i in range(3):
				if raids[i]=="won" and paid[i]==false:
					Retired._add(owed,RAID_REWARDS_V30[i])
		data["threats"]={"seed":td.get("seed",0),"sites":td.get("sites",[]),"site_state":td.get("site_state",[]),"serial":td.get("serial",0),"result":td.get("result","")}
	Retired._store(data,owed)
	var ad: Variant=data.get("autonomy")
	if ad is Dictionary:
		ad.erase("repair")
		ad.erase("retreat")
	data.erase("walkers")
	data.erase("practice")
	data.erase("nest_cleared")
	var fd: Variant=data.get("faction")
	if fd is Dictionary:
		fd.erase("posts")
	var follow:=false
	var gr: Variant=data.get("groups")
	if gr is Dictionary and gr.get("orders") is Dictionary:
		for g in gr["orders"]:
			if gr["orders"][g] is Dictionary and gr["orders"][g].get("order")=="follow":
				follow=true
	var members:={}
	if data.get("workers") is Array:
		for worker in data["workers"]:
			if not worker is Dictionary:
				continue
			worker.erase("post")
			if worker.get("requested")=="guard" and worker.get("health")=="healthy" and worker.get("id") is int:
				members[int(worker["id"])]=1
				# Posts are gone: a Guard stands at home (or brings its load home first).
				if worker.get("state")=="guarding" or worker.get("role")=="guard":
					worker["state"]="returning" if int(worker.get("cargo",0))>0 else "waiting"
					worker["route"]=[]
					worker["route_fresh"]=false
					worker["job"]={}
	if gr!=null:
		data["groups"]={"members":members,"orders":{1:{"order":"follow" if follow else "guard","target":""}}}

## v31 (Stage 3, M5-01): older saves had no Ambitions board. It starts closed and empty; the world opens it
## when the teaching steps are done (or the sim at Settlers), exactly as in a new game. Nothing is paid back.
static func _migrate_v31(data: Dictionary) -> void:
	data["ambitions"]=Ambitions.default_data()

## v33 (Stage 3, M5-02 growth from three sources): housing counts arrivals per day under one shared
## limit and remembers each village's last migrant. Before v33 at most one person arrived a day, on
## `last_arrival`, so that day counts one arrival; no village has sent a migrant yet. Nothing else changes.
static func _migrate_v33(data: Dictionary) -> void:
	var hd: Variant=data.get("housing")
	if not hd is Dictionary:
		return
	var last: Variant=hd.get("last_arrival",-1)
	hd["arrivals"]=1 if last is int and int(last)>=0 else 0
	hd["migrants"]={}

## v36: feast tables come back as goods, what houses held of bread, clothes and furniture as well. Guards were
## people: they go back to being people without a job, and a trip that was out is over. The old rifle and armour
## become items. Attacks start with the clock at zero.
const RETIRED_V36:={"feast_table":{"levels":[{"planks":6,"wood":4}]}}
static func _migrate_v36(data: Dictionary) -> void:
	var owed:={}
	var laid: Variant=data.get("feast")
	if laid is Dictionary and laid.get("tables") is Dictionary:
		for id in laid["tables"]:
			if laid["tables"][id] is Dictionary:
				Retired._add(owed,laid["tables"][id].get("goods"))
	data.erase("feast")
	Retired.retire(data,RETIRED_V36)
	if data.get("plans") is Array:
		data["plans"]=data["plans"].filter(func(plan): return not (plan is Dictionary and plan.get("kind")=="feast_table"))
	var homes: Variant=data.get("housing")
	if homes is Dictionary and homes.get("houses") is Dictionary:
		for id in homes["houses"]:
			var kept: Variant=homes["houses"][id].get("supplies") if homes["houses"][id] is Dictionary else null
			for good in ["bread","clothes","furniture"] if kept is Dictionary else []:
				if kept.get(good) is int and kept[good]>0:
					owed[good]=int(owed.get(good,0))+int(kept[good])
				kept.erase(good)
	Retired._store(data,owed)
	data.erase("groups")
	if data.get("trips") is Dictionary and data["trips"].has("trip"):
		data["trips"]["trip"]={}
	var fd: Variant=data.get("faction")
	if fd is Dictionary and fd.get("assignments") is Dictionary:
		for id in fd["assignments"]:
			if fd["assignments"][id] in ["guard","fighter"]:
				fd["assignments"][id]="unassigned"
	if fd is Dictionary and fd.get("targets") is Dictionary:
		fd["targets"].erase("guard")
	for w in data["workers"] if data.get("workers") is Array else []:
		if not w is Dictionary:
			continue
		var stops:=false
		for key in ["role","requested"]:
			if w.get(key) in ["guard","fighter"]:
				w[key]="unassigned"
				stops=true
		var job: Variant=w.get("job")
		if job is Dictionary and job.get("to") is Dictionary and job["to"].get("type")=="table":
			stops=true
		if stops and w.get("health","healthy")=="healthy":
			w["state"]="returning" if w.get("cargo") is int and w["cargo"]>0 else "waiting"
			w["route"]=[]
			w["route_fresh"]=false
			w["job"]={}
	var items:={1:{"kind":"machete","wear":0}}
	var worn:={"weapon":1,"armour":0,"shoes":0}
	var gd: Variant=data.get("gear")
	if gd is Dictionary and gd.get("unlocked") is Dictionary:
		if gd["unlocked"].get("ranged")==true:
			items[2]={"kind":"rifle","wear":0}
			worn["weapon"]=2 if gd.get("weapon")=="ranged" else 1
		if gd["unlocked"].get("armor")==true:
			items[3]={"kind":"vest","wear":0}
			worn["armour"]=3
	data["items"]={"items":items,"worn":worn,"next":4}
	data["guards"]={"order":"home","next":1,"units":[]}
	data["raids"]={"enabled":false,"clock":0.0,"wait":0.0,"side":"north","count":0,"beaten":0,"raid":{},"queue":[],"units":[]}
	var pd: Variant=data.get("player")
	var hp: Variant=pd.get("hp") if pd is Dictionary else null
	data["combat"]={"hurt":{},"hq":0.0,"people":{},"down":{},"hero":clampi(hp,1,1000) if hp is int else 100}

## v37: what a cart carried is in storage. Who had the old order of carrying (it was never touched) gets the new one:
## building sites first.
static func _migrate_v37(data: Dictionary) -> void:
	var ld: Variant=data.get("ledger")
	if ld is Dictionary and ld.get("holders") is Dictionary and ld["holders"].get(Ledger.HQ_ID) is Dictionary and ld.get("stock") is Dictionary:
		for cart in data["carts"] if data.get("carts") is Array else []:
			for good in cart["load"] if cart is Dictionary and cart.get("load") is Dictionary else {}:
				if good in Ledger.KINDS and cart["load"][good] is int and cart["load"][good]>0:
					for pile in [ld["stock"],ld["holders"][Ledger.HQ_ID]["stock"]]:
						pile[good]=int(pile.get(good,0))+int(cart["load"][good])
	data.erase("carts")
	var jobs: Variant=data.get("jobs")
	if jobs is Dictionary:
		jobs.erase("keep")
		jobs.erase("keep_at")
		if jobs.get("first")==["homes","machines","sites","rest"]:
			jobs.erase("first")

## Older saves may hold more under a roof than fits there now. It goes to where there is room, goods that are promised to
## a building site first; what fits nowhere waits in the cache. Nothing is deleted.
static func _fit_storage(data: Dictionary,cfg: Dictionary) -> void:
	var ld: Variant=data.get("ledger")
	if not ld is Dictionary or not ld.get("holders") is Dictionary or not ld.get("stock") is Dictionary or not data.get("buildings") is Array:
		return
	var homes: Variant=data.get("housing")
	var ground:=Settlement.Land.new()
	ground.configure(cfg["content"])
	if Settlement.Land.valid_data(data.get("run_land",{}),cfg["content"]):
		ground.restore(data.get("run_land",{}))
	var town:=Settlement.new(Ledger.new(),cfg,ground)
	if data.has("skills") and Skills.valid_data(data["skills"],cfg["content"]):
		town.store_factor=Skills.saved_store(data["skills"],cfg["content"])
	var rooms:={Ledger.HQ_ID:Housing.hq_capacity(cfg,str(homes.get("tier","survivors")) if homes is Dictionary else "survivors",town.store_factor)}
	for b in data["buildings"]:
		if b is Dictionary and b.get("kind") is String and b.get("anchor") is Vector2i and Settlement.HOLDER_KINDS.has(b["kind"]):
			rooms[town.holder_id(b["kind"],b["anchor"])]=town.holder_capacity_of(b)
	var cache: Dictionary=ld["cache"] if ld.get("cache") is Dictionary else {}
	ld["cache"]=cache
	var homeless:={}
	for id in ld["holders"]:
		var row: Variant=ld["holders"][id]
		if not rooms.has(id) or not row is Dictionary or not row.get("stock") is Dictionary:
			continue
		row["capacity"]=rooms[id]
		var over:=-int(rooms[id])
		for good in row["stock"]:
			over+=int(row["stock"][good])
		while over>0:
			# From the biggest pile first.
			var most: String=row["stock"].keys().reduce(func(a,b): return a if int(row["stock"][a])>=int(row["stock"][b]) else b)
			var moved:=mini(over,maxi(1,int(row["stock"][most])/2))
			row["stock"][most]=int(row["stock"][most])-moved
			homeless[most]=int(homeless.get(most,0))+moved
			over-=moved
	var promised:=_promised(ld)
	var goods: Array=homeless.keys()
	goods.sort_custom(func(a,b): return int(promised.get(a,0))>int(promised.get(b,0)))
	for sites_first in [true,false]:
		for good in goods:
			for id in ld["holders"]:
				var row: Variant=ld["holders"][id]
				if not rooms.has(id) or not row is Dictionary or not row.get("stock") is Dictionary:
					continue
				var room:=int(rooms[id])
				for kind in row["stock"]:
					room-=int(row["stock"][kind])
				var put:=mini(room,int(homeless[good]))
				if sites_first:
					put=mini(put,int(promised.get(good,0))-(int(ld["stock"].get(good,0))-int(homeless[good])))
				if put>0:
					row["stock"][good]=int(row["stock"].get(good,0))+put
					homeless[good]-=put
	for good in goods:
		if int(homeless[good])>0:
			ld["stock"][good]=int(ld["stock"].get(good,0))-int(homeless[good])
			cache[good]=int(cache.get(good,0))+int(homeless[good])
			# Not even room for what the sites were promised: they are promised again as soon as there is.
			var over: int=int(promised.get(good,0))-int(ld["stock"][good])
			for site in ld["site_reserved"] if ld.get("site_reserved") is Dictionary else {}:
				var cut:=mini(maxi(0,over),int(ld["site_reserved"][site].get(good,0)))
				if cut>0:
					ld["site_reserved"][site][good]-=cut
					over-=cut
	var all_room:=0
	for id in rooms:
		all_room+=int(rooms[id])
	for w in data["workers"] if data.get("workers") is Array else []:
		if w is Dictionary and w.get("until") is int:
			w["until"]=mini(w["until"],all_room)
	var policy: Variant=data.get("autonomy")
	if policy is Dictionary and policy.get("keep") is Dictionary:
		for good in policy["keep"]:
			if policy["keep"][good] is int:
				policy["keep"][good]=mini(policy["keep"][good],all_room)
	var fd: Variant=data.get("faction")
	if fd is Dictionary and fd.get("targets") is Dictionary:
		for good in fd["targets"]:
			if fd["targets"][good] is int:
				fd["targets"][good]=mini(fd["targets"][good],int(rooms[Ledger.HQ_ID]))
	var held:=0
	for good in cache:
		held+=int(cache[good])
	if held>int(cfg["economy"]["cache_capacity"]):
		ld["cache_limit"]=held

static func _promised(ld: Dictionary) -> Dictionary:
	var out:={}
	for site in ld["site_reserved"].values() if ld.get("site_reserved") is Dictionary else []:
		for good in site if site is Dictionary else {}:
			out[good]=int(out.get(good,0))+(int(site[good]) if site[good] is int else 0)
	return out

static func _pad_goods(d: Dictionary) -> void:
	for kind in Ledger.KINDS:
		if not d.has(kind):
			d[kind]=0

## Machines have product lines since 2026-12-23: the bakery, brickworks and tailor became lines of the Farm, Kiln and
## Loom, and no machine is switched to another good any more. What such a building cost and what lay in a switched
## machine goes back into storage; nothing is deleted.
const RETIRED_LINES:={
	"bakery":{"levels":[{"planks":8,"stone":6},{"bricks":6,"tools":1},{"bricks":10,"metal":2,"tools":2},{"bricks":14,"metal":8,"tools":3},{"bricks":20,"components":6,"tools":6}]},
	"brickworks":{"levels":[{"planks":8,"stone":10},{"bricks":8,"tools":1},{"bricks":12,"metal":2,"tools":2},{"bricks":14,"metal":8,"tools":3},{"bricks":20,"components":6,"tools":6}]},
	"tailor":{"levels":[{"planks":8,"cloth":4},{"bricks":6,"tools":1},{"bricks":10,"metal":2,"tools":2},{"bricks":14,"metal":8,"tools":3},{"bricks":20,"components":6,"tools":6}]}}
static func _to_lines(data: Dictionary,cfg: Dictionary) -> Dictionary:
	var old:=func(record) -> bool: return record is Dictionary and RETIRED_LINES.has(record.get("kind"))
	var touched:=false
	for key in ["buildings","sites","plans"]:
		touched=touched or (data.get(key) is Array and data[key].any(old))
	touched=touched or (data.get("fallen") is Dictionary and data["fallen"].values().any(func(kind): return RETIRED_LINES.has(kind)))
	touched=touched or (data.get("blueprints") is Array and data["blueprints"].any(func(id): return RETIRED_LINES.has(id)))
	var changed: Array=[]
	var records: Dictionary=data["stations"] if data.get("stations") is Dictionary else {}
	for b in data["buildings"] if data.get("buildings") is Array else []:
		if not b is Dictionary or not b.get("anchor") is Vector2i or old.call(b):
			continue
		var id:="%s_%d_%d" % [str(b.get("kind","")),b["anchor"].x,b["anchor"].y]
		if not records.get(id) is Dictionary or not records[id].get("input") is Dictionary or not records[id].get("output") is Dictionary:
			continue
		var made: Array=Content.building(cfg["content"],str(b["kind"])).get("recipes",[])
		var now: Dictionary=Content.recipe(cfg["content"],str(records[id].get("recipe","")))
		var first:=not made.is_empty() and (str(records[id].get("recipe","")) in ["",str(made[0])] or str(now.get("replaces",""))==str(made[0]))
		if not made.is_empty() and (not first or not now.is_empty() and not records[id]["input"].has_all(now["inputs"].keys())):
			changed.append([id,now if first else Content.recipe(cfg["content"],str(made[0]))])
	if not touched and changed.is_empty():
		return data
	data=data.duplicate(true)
	var owed:={}
	for row in changed:
		var record: Dictionary=data["stations"][row[0]]
		for pile in ["input","output"]:
			for good in record[pile]:
				if good in GEAR_ITEMS and record[pile][good] is int and data.get("gear") is Dictionary and data["gear"].get("store") is Dictionary:
					data["gear"]["store"][good]=int(data["gear"]["store"].get(good,0))+int(record[pile][good])
				elif good in Ledger.KINDS:
					Retired._add(owed,{good:record[pile][good]})
			record[pile]={}
			for good in row[1]["inputs" if pile=="input" else "outputs"]:
				record[pile][good]=0
				if pile=="input" and record.get("consumed") is Dictionary and not record["consumed"].has(good):
					record["consumed"][good]=0
		record["recipe"]=row[1]["id"]
		record["progress"]=0.0
		record.erase("spared")
	Retired._clear_errands(data,changed.map(func(row): return row[0]))
	Retired._store(data,owed)
	Retired.retire(data,RETIRED_LINES)
	_raise_cache(data,cfg)
	if data.get("plans") is Array:
		data["plans"]=data["plans"].filter(func(plan): return not old.call(plan))
	if data.get("fallen") is Dictionary:
		for anchor in data["fallen"].keys():
			if RETIRED_LINES.has(data["fallen"][anchor]):
				data["fallen"].erase(anchor)
	if data.get("blueprints") is Array:
		data["blueprints"]=data["blueprints"].filter(func(id): return not RETIRED_LINES.has(id))
	return data

## Since 2026-12-23 a machine that brings in a raw good needs no goods and no people. In an older save the water for a
## Farm or Flax field goes back to storage, whoever worked at such a machine or was pinned to it is free, and nobody
## brings it anything any more. The same for every machine that takes fewer goods than it did (2026-12-27: no fuel in a
## Smelter, no planks in a Workshop): only those goods go back, the rest stays. A newer save stays as it is.
static func _to_yards(data: Dictionary,cfg: Dictionary) -> Dictionary:
	if not data.get("stations") is Dictionary or not data.get("buildings") is Array:
		return data
	var records: Dictionary=data["stations"]
	var fed: Array=[] # lines that hold a good they no longer take
	var takes:={} # line -> its recipe's inputs
	for id in records:
		var record: Variant=records[id]
		if not record is Dictionary or not record.get("input") is Dictionary:
			continue
		var recipe: Dictionary=Content.recipe(cfg["content"],str(record.get("recipe","")))
		if recipe.is_empty():
			continue
		takes[id]=recipe["inputs"]
		if record["input"].keys().any(func(good): return not recipe["inputs"].has(good)):
			fed.append(id)
	var nobody: Array=[] # machines without places
	for b in data["buildings"]:
		if not b is Dictionary or not b.get("anchor") is Vector2i or not b.get("level",1) is int:
			continue
		var spec: Dictionary=Content.building(cfg["content"],str(b.get("kind","")))
		if not spec.has("station") or b.get("level",1)<1 or b.get("level",1)>spec["levels"].size():
			continue
		if int(spec["levels"][b.get("level",1)-1]["spots"])==0:
			nobody.append("%s_%d_%d" % [b["kind"],b["anchor"].x,b["anchor"].y])
	var refused:=func(end: Variant,good: Variant) -> bool: return end is Dictionary and end.get("type")=="station" and takes.has(end.get("id")) and not takes[end["id"]].has(good)
	var misled:=func(w: Variant) -> bool:
		if not w is Dictionary:
			return false
		var job: Variant=w.get("job")
		var way: Variant=w.get("route_def")
		return w.get("workplace","") in nobody or (job is Dictionary and (job.get("station") in nobody or refused.call(job.get("to"),job.get("good")))) or (way is Dictionary and refused.call(way.get("to"),way.get("good")))
	if fed.is_empty() and not (data.get("workers") is Array and data["workers"].any(misled)):
		return data
	data=data.duplicate(true)
	var owed:={}
	for id in fed:
		var holds: Dictionary=data["stations"][id]["input"]
		for good in holds.keys():
			if not takes[id].has(good):
				Retired._add(owed,{good:holds[good]})
				holds.erase(good)
	Retired._store(data,owed)
	_raise_cache(data,cfg)
	for w in data["workers"] if data.get("workers") is Array else []:
		if not misled.call(w):
			continue
		if w.get("workplace","") in nobody:
			w["workplace"]=""
		var way: Variant=w.get("route_def")
		if way is Dictionary and refused.call(way.get("to"),way.get("good")):
			w["route_def"]={}
		var job: Variant=w.get("job")
		if job is Dictionary and (job.get("station") in nobody or refused.call(job.get("to"),job.get("good"))):
			w["job"]={}
			w["route"]=[]
			w["route_fresh"]=false
			w["state"]="returning" if w.get("cargo") is int and w["cargo"]>0 else "waiting"
	return data

## What found no room in the stores waits in the cache, however much it is.
static func _raise_cache(data: Dictionary,cfg: Dictionary) -> void:
	var ld: Variant=data.get("ledger")
	if not ld is Dictionary or not ld.get("cache") is Dictionary:
		return
	var held:=0
	for good in ld["cache"]:
		held+=int(ld["cache"][good]) if ld["cache"][good] is int else 0
	if held>maxi(int(cfg["economy"]["cache_capacity"]),int(ld.get("cache_limit",0)) if ld.get("cache_limit",0) is int else 0):
		ld["cache_limit"]=held

## A site from before prices were written down, begun for goods it no longer costs (2026-12-27: every machine is paid in
## the goods of its own chain): it stays what it was begun for, which is what came plus what was promised.
static func _begun_for(item: Dictionary,record: Variant,promised: Variant,now: Dictionary) -> void:
	if not record is Dictionary or not record.get("state") is Dictionary or not record["state"].get("delivered") is Dictionary or not promised is Dictionary:
		return
	var came: Dictionary=record["state"]["delivered"]
	if came.has_all(now.keys()) and came.size()==now.size():
		return
	var price:={}
	for good in came:
		if not good in Ledger.KINDS or not came[good] is int or not promised.get(good,0) is int:
			return
		if int(came[good])+int(promised.get(good,0))>0:
			price[good]=int(came[good])+int(promised.get(good,0))
	if not price.is_empty():
		item["price"]=price

## Levels 2 and 3 cost fewer planks since 2026-12-23. An upgrade under way that already got more than the new price
## gives the rest back to storage, and what was promised to it on top is free again. `record` and `promised` are copies.
static func _cheaper_site(record: Variant,promised: Variant,site,stock) -> void:
	if not record is Dictionary or not record.get("delivered") is Dictionary or not promised is Dictionary:
		return
	var need:=int(site.needs.get("planks",0))
	var got: Variant=record["delivered"].get("planks")
	var still: Variant=promised.get("planks",0)
	if need<=0 or not got is int or not still is int or got<0 or still<0 or got+still<=need or got+still>need*2:
		return
	var back:=maxi(0,got-need)
	record["delivered"]["planks"]=got-back
	promised["planks"]=need-(got-back)
	for holder in stock.holder_ids():
		if back>0:
			back-=stock.receive_worker("planks",back,holder)
	if back>0:
		stock._cache["planks"]=int(stock._cache.get("planks",0))+back
		var held:=0
		for good in stock._cache:
			held+=int(stock._cache[good])
		stock.cache_capacity=maxi(stock.cache_capacity,held)

## Steel, furniture, sulphur, powder, steel rounds, salt and salted fish came without a new save version: older saves simply hold none of them.
const NEW_GOODS:=["steel","furniture","sulphur","powder","slugs","salt","salted_fish"]
static func _needs_new_goods(data: Dictionary) -> bool:
	return data.get("ledger") is Dictionary and data["ledger"].get("stock") is Dictionary and not data["ledger"]["stock"].has_all(NEW_GOODS)

static func _pad_new_goods(data: Dictionary) -> void:
	var tables: Array=[]
	for key in ["stock","cargo","cache","deposited"]:
		tables.append(data["ledger"].get(key))
	var holders: Variant=data["ledger"].get("holders")
	for id in holders if holders is Dictionary else {}:
		if holders[id] is Dictionary:
			tables.append(holders[id].get("stock"))
	var facts: Variant=data.get("facts")
	if facts is Dictionary:
		tables.append_array([facts.get("base_made"),facts.get("base_used")])
		for day in facts["days"] if facts.get("days") is Array else []:
			if day is Dictionary:
				tables.append_array([day.get("made"),day.get("used")])
	# The books of the city nobody looks at.
	var cities: Variant=data.get("cities")
	if cities is Dictionary and cities.get("books") is Dictionary:
		tables.append_array([cities["books"].get("stock"),cities["books"].get("floor")])
	for table in tables:
		if table is Dictionary:
			for good in NEW_GOODS:
				if not table.has(good):
					table[good]=0

## repeat: this session proved this layout a moment ago (autosave); see Settlement.restore_layout.
static func decode(data: Dictionary,cfg: Dictionary,repeat: bool=false) -> Dictionary:
	# Called by its name in a Callable: it only waits when it is given something to wait for.
	return _decode_in_pieces().call(data,cfg,repeat,Callable())

static func _decode_in_pieces() -> Callable:
	return _decode

## `breathe`: gives a signal to wait for between two pieces of the work (autosave does one piece a picture).
static func _decode(data: Dictionary,cfg: Dictionary,repeat: bool,breathe: Callable) -> Dictionary:
	refused="version"
	var source_schema: Variant=data.get("schema")
	var legacy: bool=source_schema==1
	var migrate: bool=data.get("schema") in LEGACY_VERSIONS
	if not migrate and data.get("schema")!=VERSION:
		return {}
	if migrate:
		data=data.duplicate(true)
		# v4 added the simulation clock and difficulty; older saves start day 1, relaxed.
		if data.get("schema") in [1,2,3]:
			data["sim"]={"ticks":0,"difficulty":"relaxed"}
		if source_schema<8:
			_migrate_v8(data)
		if source_schema<9:
			_migrate_v9(data)
		if source_schema<14:
			_migrate_v14(data)
		if source_schema<15:
			_migrate_v15(data)
		if source_schema<16:
			_migrate_v16(data)
		if source_schema<17:
			_migrate_v17(data)
		if source_schema<18:
			_migrate_v18(data)
		if source_schema<19:
			_migrate_v19(data)
		if source_schema<20:
			data["plans"]=[]
		if source_schema<24:
			# M4-08: caravans are gone. A caravan trade was one atomic barter, so no goods are ever held back;
			# the saved visit state is dropped.
			data.erase("caravans")
		if source_schema<30:
			_migrate_v30(data)
		if source_schema<31:
			_migrate_v31(data)
		if source_schema<33:
			_migrate_v33(data)
		if source_schema<36:
			_migrate_v36(data)
		_migrate_v37(data)
		_fit_storage(data,cfg)
	data=_to_yards(_to_lines(data,cfg),cfg)
	if breathe.is_valid():
		await breathe.call()
	var before_skills: bool=not data.has("skills")
	if not migrate and (before_skills or _needs_new_goods(data)):
		data=data.duplicate(true)
	if _needs_new_goods(data):
		_pad_new_goods(data)
	refused="clock"
	var sim_state: Variant=data.get("sim")
	if not sim_state is Dictionary or not integer(sim_state.get("ticks"),0,2000000000) or not sim_state.get("difficulty") in DIFFICULTIES:
		return {}
	for key in ["ledger","gear","faction","player"]:
		if not data.get(key) is Dictionary:
			return {}
	for key in ["land","buildings","workers"]:
		if not data.get(key) is Array:
			return {}
	if not data.get("sound") is bool:
		return {}
	if data.has("ui") and (not UiProgress.valid_data(data["ui"]) or (data["ui"].has("teach") and not UiTeaching.valid_data(data["ui"]["teach"]))):
		return {}
	var consumed: Variant=data.get("consumed",{})
	if not consumed is Dictionary:
		return {}
	for good in consumed:
		if not good in Ledger.KINDS or not integer(consumed[good],0,1000000000):
			return {}
	refused="land"
	var ec: Dictionary=cfg["economy"]
	var stock:=Ledger.new(int(cfg["player"]["backpack_capacity"]),int(ec["storage_capacity"]),{})
	stock.cache_capacity=int(ec["cache_capacity"])
	stock.reserves=ec["reserve"].duplicate()
	# The land of this run (optional: a save without it has the land as it always was). What may stand where depends on it.
	if not Settlement.Land.valid_data(data.get("run_land",{}),cfg["content"]):
		return {}
	var ground:=Settlement.Land.new()
	ground.configure(cfg["content"])
	ground.restore(data.get("run_land",{}))
	if breathe.is_valid():
		await breathe.call()
	var town:=Settlement.new(stock,cfg,ground)
	town.trust_repeat=repeat
	# Skills make every store hold more; what the stores may hold is checked below. (Checked in full further down.)
	if data.has("skills") and Skills.valid_data(data["skills"],cfg["content"]):
		town.store_factor=Skills.saved_store(data["skills"],cfg["content"])
	if breathe.is_valid():
		await breathe.call()
	var site_records: Variant=data.get("sites",[]) if source_schema>=7 else []
	_widen_valley(data,cfg)
	# Phase A fog (optional; older saves had no valley, so nothing outside the town is revealed).
	var fog: Variant=data.get("fog",[])
	if not fog is Array or fog.size()>Valley.all_sections().size():
		return {}
	for section in fog:
		if not section is Vector2i or not Valley.valid_section(section) or Valley.is_home(section):
			return {}
		town.revealed[section]=true
	# Phase B neighbors (optional): their ground is blocked before the layout is checked. Saves
	# from before Phase B get the settlements of a fixed seed, with fresh stocks and no coins.
	refused="villages"
	var neighbor_data: Dictionary=cfg["content"]["neighbors"]
	var neighbor_record: Variant=data.get("neighbors",null)
	if neighbor_record==null:
		# Settlements are placed fresh here, so any saved nests are placed fresh too (they must
		# never sit on a settlement).
		data.erase("nests")
		var fresh_sections:=Neighbors.choose_sections(neighbor_data,1)
		var fresh_places:={}
		for n in neighbor_data["neighbors"]:
			var start_stock:={}
			for good in n["sells"]:
				start_stock[good]=int(n["sells"][good]["target"])
			for good in n["wants"]:
				start_stock[good]=int(n["wants"][good]["target"])
			fresh_places[str(n["id"])]={"section":fresh_sections[str(n["id"])],"stock":start_stock}
		neighbor_record={"coins":0,"trades":0,"places":fresh_places,"bought":[],"opened":[]}
	if not Neighbors.valid_data(neighbor_record,neighbor_data,source_schema<21,cfg["content"]["trade"],int(cfg["content"]["frontier"]["limit"])):
		return {}
	if source_schema<21:
		_migrate_v21(neighbor_record,fog)
	if source_schema<22 and not _migrate_v22(data,neighbor_record,neighbor_data):
		return {}
	if Neighbors.nobody(neighbor_record)!=(ground.city!=""):
		return {}
	if ground.city=="":
		_add_far_towns(data,neighbor_record,cfg)
	data["neighbors"]=neighbor_record
	# V2 (schema 26): frontier, Market lists, army, expeditions and automatic jobs. Older saves start
	# with none of them (and manual jobs, as they were played).
	var v2_record: Variant=data.get("v2",SimWorld.v2_defaults(cfg))
	if not _valid_v2(v2_record,cfg):
		return {}
	# A route stop on frontier land must be land the save holds.
	for r in neighbor_record.get("routes",[]):
		for st in r["stops"]:
			var stop_id:=str(st["village"])
			if stop_id.begins_with("h_") and not v2_record["frontier"]["holdings"].has(Frontier.holding_section(stop_id)):
				return {}
	data["v2"]=v2_record
	# v31 (Stage 3): the Ambitions board. Checked here; the sim restores it with the rest.
	var ambitions_record: Variant=data.get("ambitions",Ambitions.default_data())
	var template_ids: Array=cfg.get("ambitions",{}).get("templates",[]).map(func(t): return int(t["id"]))
	if not Ambitions.valid_data(ambitions_record,template_ids,int(cfg.get("ambitions",{}).get("open",3))):
		return {}
	data["ambitions"]=ambitions_record
	if breathe.is_valid():
		await breathe.call()
	refused="buildings"
	Neighbors.block_ground(town,neighbor_data,Neighbors.sections_of(neighbor_record))
	if breathe.is_valid():
		await breathe.call()
	town.breathe=breathe
	if not site_records is Array or not await Callable(town,"_restore_layout").call(data["land"],data["buildings"],site_records):
		return {}
	if breathe.is_valid():
		await breathe.call()
	# Phase D (optional): nests and guard groups. Older saves get nests placed on load (never on
	# owned land) and one group on "guard".
	refused="nests"
	var nest_record: Variant=data.get("nests",null)
	if nest_record!=null:
		if not Nests.valid_data(nest_record,cfg["content"]["nests"],int(cfg["combat"]["walker_hp"]),cfg["content"]["combat"]["enemies"]):
			return {}
		var villages: Array=Neighbors.sections_of(neighbor_record).values()
		for row in nest_record["nests"]:
			if (not row["cleared"] and town.owned.has(row["section"])) or villages.has(row["section"]):
				return {}
	if breathe.is_valid():
		await breathe.call()
	refused="fights"
	var fight: Dictionary=cfg["content"]["combat"]
	if not data.get("workers") is Array or not Gear.valid_data(data.get("items"),fight) or not Guards.valid_data(data.get("guards"),fight,data["items"]["items"]) or not Raids.valid_data(data.get("raids"),fight) or not Combat.valid_data(data.get("combat"),fight,data["workers"].size()):
		return {}
	if breathe.is_valid():
		await breathe.call()
	if data.has("blueprints"):
		if not data["blueprints"] is Array:
			return {}
		town.blueprints={}
		for id in data["blueprints"]:
			if not id is String or not town.grant_blueprint(id):
				return {}
	if breathe.is_valid():
		await breathe.call()
	refused="homes"
	var housing_data: Variant=data.get("housing",Housing.default_data(town))
	if not Housing.valid_data(housing_data,town,cfg["content"]):
		return {}
	data["housing"]=housing_data
	town.tier = housing_data["tier"]
	if breathe.is_valid():
		await breathe.call()
	refused="plans"
	if not town.restore_kind_levels(data.get("kind_levels",{})) or not town.restore_fallen(data.get("fallen",{})):
		return {}
	if not data.get("plans") is Array or not town.restore_plans(data["plans"]) or not town.restore_raises(data.get("raises",[])):
		return {}
	if breathe.is_valid():
		await breathe.call()
	# Phase 3 E6: the HQ holds more from Settlers on; size it before holder stock is restored.
	stock.set_holder_capacity(Ledger.HQ_ID,Housing.hq_capacity(cfg,str(housing_data["tier"]),town.store_factor))
	var night_data: Variant=data.get("daynight",DayNight.default_data(town))
	if not DayNight.valid_data(night_data,town):
		return {}
	data["daynight"]=night_data
	if breathe.is_valid():
		await breathe.call()
	refused="gear"
	var gear:=Strategy.new(stock,cfg)
	var gd: Dictionary=data["gear"]
	if not gd.get("unlocked") is Dictionary or gd["unlocked"].size()!=gear.unlocked.size():
		return {}
	for id in gear.unlocked:
		if not gd["unlocked"].get(id) is bool:
			return {}
	gear.unlocked=gd["unlocked"].duplicate()
	if not gd.get("bag") in ["standard","hauler"] or not gd.get("weapon") in ["melee","ranged"] or not gd.get("armored") is bool:
		return {}
	var store_data: Variant=gd.get("store",{})
	if not store_data is Dictionary or not integer(gd.get("hero_pack",0),0,3):
		return {}
	for item in store_data:
		if not item in GEAR_ITEMS or not integer(store_data[item],0,9999):
			return {}
	gear.gear_store=store_data.duplicate()
	gear.hero_pack=int(gd.get("hero_pack",0))
	if source_schema < 34:
		gd["traits"]={"packing":0,"fieldcraft":0,"craftsmanship":0}
		gd["fetch"]={}
	if not gd.get("traits") is Dictionary or gd["traits"].size()!=gear.traits.size() or not gd.get("fetch") is Dictionary:
		return {}
	for branch in gear.traits:
		if not integer(gd["traits"].get(branch),0,2):
			return {}
	# The hero's old training lives on as skills. The bag is checked below, so its size must be known here.
	if before_skills:
		data["skills"]=Skills.from_old(data,cfg["content"])
	if not Skills.valid_data(data["skills"],cfg["content"]):
		return {}
	gd["traits"]=gear.traits.duplicate()
	gear.extra_slots=Skills.saved_slots(data["skills"],cfg["content"])
	if not gear.equip_bag(gd["bag"]) or not gear.equip_weapon(gd["weapon"]) or not gear.equip_armor(gd["armored"]):
		return {}
	gear.extra_locker=Army.locker_room(town)
	if not integer(gd.get("magazine"),0,int(cfg["combat"]["magazine"])) or not integer(gd.get("reserve"),0,gear.reserve_cap()) or not integer(gd.get("locker"),0,gear.locker_capacity()):
		return {}
	gear.magazine=gd["magazine"]
	gear.reserve=gd["reserve"]
	gear.ammo_locker=gd["locker"]
	refused="stores"
	var ld: Dictionary=data["ledger"]
	if source_schema<30 and ld.get("cache") is Dictionary:
		# Refunds of retired buildings (v14, v15, v30) and v30 payouts that found no room in storage wait
		# in the cache (never deleted).
		var cached:=0
		for good in ld["cache"]:
			cached+=int(ld["cache"][good]) if ld["cache"][good] is int else 0
		stock.cache_capacity=maxi(stock.cache_capacity,cached)
	elif ld.get("cache") is Dictionary:
		# Nest rewards that found no room may lift the cache over its limit (SimNests.give), but never by more
		# than all nests pay together.
		var nests_cleared: int=nest_record["nests"].filter(func(row): return row["cleared"]).size() if nest_record!=null else 0
		var in_cache:=0
		for good in ld["cache"]:
			in_cache+=int(ld["cache"][good]) if ld["cache"][good] is int else 0
		stock.cache_capacity+=clampi(in_cache-stock.cache_capacity,0,Skills.most_from_nests(cfg["content"],nests_cleared))
	# A cache that once took in more than its limit (older games, a crushed storehouse) keeps that room.
	if ld.has("cache_limit"):
		if not integer(ld["cache_limit"],int(ec["cache_capacity"]),20000):
			return {}
		stock.cache_capacity=maxi(stock.cache_capacity,ld["cache_limit"])
	if not quantities(ld.get("stock"),stock.storage_capacity) or not quantities(ld.get("cargo"),stock.cargo_capacity) or not quantities(ld.get("cache"),stock.cache_capacity) or not quantities(ld.get("deposited"),1000000000,false):
		return {}
	for good in gd["fetch"]:
		if not Ledger.KINDS.has(good) or not integer(gd["fetch"][good],0,ld["cargo"][good]):
			return {}
	if source_schema<5:
		# Before v5 stock was one shared pool: HQ first, overflow into depots in build order.
		if not stock.load_shared_stock(ld["stock"]):
			return {}
	else:
		if not ld.get("holders") is Dictionary or not stock.restore_holder_stock(ld["holders"]) or stock.stock_snapshot()!=ld["stock"]:
			return {}
	stock._cargo=ld["cargo"].duplicate()
	stock._cache=ld["cache"].duplicate()
	stock._deposited=ld["deposited"].duplicate()
	refused="people"
	var faction:=Economy.new(stock,cfg)
	var fd: Dictionary=data["faction"]
	if not integer(fd.get("recruited"),int(cfg["workers"]["initial"]),100000) or not integer(fd.get("stage"),0,Valley.all_sections().size()-1) or fd["stage"]!=town.owned.size()-1:
		return {}
	if not fd.get("assigned") is bool or not fd.get("assignments") is Dictionary:
		return {}
	if not quantities(fd.get("targets"),stock.storage_capacity,false,Ledger.RAW3):
		return {}
	faction.recruited=fd["recruited"]
	if legacy:
		fd["health"]={}
		for id in range(faction.recruited):
			fd["health"][id]="healthy"
	if not fd.get("health") is Dictionary or fd["health"].size()!=faction.recruited:
		return {}
	for id in range(faction.recruited):
		if not fd["health"].get(id) in ["healthy","injured","dead"]:
			return {}
		if fd["health"][id]!="healthy" and fd["assignments"].get(id)!="unassigned":
			return {}
	faction.health=fd["health"].duplicate()
	# An attack may strike down more than that at once, they get up again: only who is alive counts here.
	if faction.living_count()<int(cfg["recovery"]["healthy_floor"]):
		return {}
	if fd["assignments"].size()!=faction.recruited:
		return {}
	for id in range(faction.recruited):
		if not fd["assignments"].get(id) in ROLES:
			return {}
	faction.assignments=fd["assignments"].duplicate()
	faction.targets=fd["targets"].duplicate()
	faction.first_assigned=fd["assigned"]
	var site_ids: Array=[]
	for site in town.sites:
		site_ids.append(site["id"])
	var station_ids: Array=[]
	var further: Array=[]
	for b in town.buildings:
		if not town.spec(b["kind"]).is_empty() and town.spec(b["kind"]).has("station"):
			station_ids.append("%s_%d_%d" % [b["kind"],b["anchor"].x,b["anchor"].y])
			for made in Content.building(cfg["content"],b["kind"]).get("recipes",[]).slice(1):
				var line_id: String=station_ids[-1]+Station.LINE_MARK+str(made)
				if data.get("stations") is Dictionary and data["stations"].has(line_id):
					further.append(line_id)
	if data["workers"].size()!=faction.recruited:
		return {}
	# v29 (Stage 1 fix A): the reserve / site-promised part of a Hauler's load between two holders is
	# "protected" and stays on the ledger as goods in transit. Older saves did not record it: the part
	# of a holder-to-holder load that the reserve and the site promises are short of is protected now.
	if source_schema is int and source_schema<29:
		_migrate_v29_protected(data,stock)
	if breathe.is_valid():
		await breathe.call()
	var moving:={}
	for id in range(faction.recruited):
		if id%6==5 and breathe.is_valid():
			await breathe.call()
		var worker: Variant=data["workers"][id]
		if legacy and worker is Dictionary:
			worker["health"]="healthy"
		if not worker is Dictionary or worker.get("id")!=id or not position_ok(worker.get("position")) or not worker.get("role") in ROLES or not worker.get("state") in STATES or worker.get("requested")!=faction.assignments[id] or not integer(worker.get("cargo"),0,MAX_CARGO) or not worker.get("cargo_kind") is String:
			return {}
		if worker.get("health")!=faction.health[id] or (worker["health"]!="healthy" and (worker["state"]!=worker["health"] or worker["role"]!="unassigned")) or (worker["health"]=="dead" and worker["cargo"]!=0) or (worker["health"]=="healthy" and worker["state"] in ["injured","dead"]):
			return {}
		if (worker["cargo"]>0 and not (worker["cargo_kind"] in Ledger.KINDS or worker["cargo_kind"]=="ammo" or worker["cargo_kind"] in GEAR_ITEMS)):
			return {}
		var elapsed: Variant=worker.get("elapsed")
		if not (elapsed is int or elapsed is float) or not is_finite(float(elapsed)) or float(elapsed)<0.0 or float(elapsed)>60.0:
			return {}
		if not town.gets_home(worker["position"]):
			# One person who is shut in is no reason to refuse a whole game: they stand at the nearest open spot.
			worker["position"]=town.open_point_near(worker["position"])
			worker["route"]=[]
			if not town.gets_home(worker["position"]):
				return {}
		# v4 stores the remaining route so continuation is exact; older saves recompute it.
		var saved_route: Variant=worker.get("route",[])
		if not saved_route is Array or saved_route.size()>512 or not saved_route.all(func(point):return position_ok(point)):
			return {}
		if not integer(worker.get("produced",0),0,1000000000):
			return {}
		if not worker.get("sleeping",false) is bool or not integer(worker.get("until",-1),-1,stock.storage_capacity) or not worker.get("pack",8) in [8,12,16,24]:
			return {}
		if not worker.get("drop","") is String or (worker.get("drop","")!="" and not worker["drop"] in station_ids):
			return {}
		# Optional (Phase 3): the resource node a gatherer has claimed; older saves have none.
		if not worker.get("node","") is String or str(worker.get("node","")).length()>32:
			return {}
		# v29: protected cargo (0..cargo, a stock good only).
		var guarded: Variant=worker.get("protected",0)
		if not integer(guarded,0,int(worker["cargo"])) or (int(guarded)>0 and not worker["cargo_kind"] in Ledger.KINDS):
			return {}
		if int(guarded)>0:
			moving[worker["cargo_kind"]]=int(moving.get(worker["cargo_kind"],0))+int(guarded)
		# Optional (WO-07): older saves have no pin.
		if not worker.get("workplace","") is String or (worker.get("workplace","")!="" and not worker["workplace"] in station_ids):
			return {}
		var route_record: Variant=worker.get("route_def",{})
		if not route_record is Dictionary:
			return {}
		if route_record.has("trade"):
			return {}
		elif not route_record.is_empty():
			if not route_record.get("good") in Ledger.KINDS or not route_record.get("from") is Dictionary or not route_record.get("to") is Dictionary:
				return {}
			for end_key in ["from","to"]:
				var end_record: Dictionary=route_record[end_key]
				if not end_record.get("type") in (["holder","station"] if end_key=="from" else ["holder","station","house","lamp"]) or not end_record.get("id") is String:
					return {}
				if end_record["type"]=="holder" and not stock.has_holder(end_record["id"]):
					return {}
				if end_record["type"]=="station" and not end_record["id"] in station_ids:
					return {}
		if not worker.get("tier","survivors") in Content.TIER_IDS or not worker.get("earned","survivors") in Content.TIER_IDS or not worker.get("house","") is String or not worker.get("name","") is String or str(worker.get("name","")).length()>24:
			return {}
		if not worker.get("trait","") in [""]+Housing.new().trait_ids_from(cfg["content"]) or not worker.get("actions",{}) is Dictionary:
			return {}
		var trip: Variant=worker.get("trip",[])
		if not trip is Array or not (trip.is_empty() or trip.size()==2 and trip[0] in ["wood","scrap","food"] and trip[1] is float and is_finite(trip[1]) and trip[1]>=0.0):
			return {}
		for action_key in worker.get("actions",{}):
			if not action_key in ["gather","transport","operate","build"] or not integer(worker["actions"][action_key],0,1000000000):
				return {}
		if worker.get("house","")!="" and not town.spec(str(worker["house"]).get_slice("_",0)).get("role","")=="house":
			return {}
		if not worker.get("task","") in ["","wood","scrap","food","transporter","builder","operator"] or not valid_job(worker.get("job",{}),cfg,station_ids+further,site_ids) or not valid_time_in(worker.get("time_in",{})):
			return {}
	if breathe.is_valid():
		await breathe.call()
	refused="trade"
	if data.has("village_orders") and not Orders.valid_data(data["village_orders"],neighbor_record,cfg["content"]):
		return {}
	if not Shelf.valid_data(data.get("shelf",{}),Orders.Ledger.KINDS):
		return {}
	if not Dealer.valid_data(data.get("deal",{}),Orders.Ledger.KINDS):
		return {}
	refused="trips"
	if not Trips.valid_data(data.get("trips",{}),data["guards"]["units"].map(func(g): return g["id"]),cfg["content"],data["workers"].size()):
		return {}
	if not Masters.valid_data(data.get("masters",{}),cfg["content"],data["workers"].size()):
		return {}
	if not Heat.valid_data(data.get("heat",{})) or not Spoils.valid_data(data.get("spoils",{}),cfg["content"]) or not Out.valid_data(data.get("out",{}),data["workers"].size()):
		return {}
	if not Chores.valid_data(data.get("chores",{})):
		return {}
	if not Styles.valid_data(data.get("styles",{}),cfg["content"]) or not Fine.valid_data(data.get("fine",{}),cfg["content"]):
		return {}
	refused="steps"
	if not Steps.valid_data(data.get("steps",{}),cfg["content"]):
		return {}
	if not Warden.valid_data(data.get("warden",{})):
		return {}
	if not Cities.valid_data(data.get("cities",{}),cfg["content"]):
		return {}
	refused="squads"
	if not Squads.valid_data(data.get("squads",{}),data["guards"]["units"].map(func(g): return g["id"]),[town.land.pass_at()]+(data["nests"]["nests"].map(func(n): return n["section"]) if data.get("nests") is Dictionary and data["nests"].get("nests") is Array else [])):
		return {}
	refused="roads"
	if not Roads.valid_data(data.get("roads",{}),neighbor_record["places"],cfg["content"]["combat"]["enemies"]):
		return {}
	refused="hero"
	stock.restore_moving(moving)
	var player: Dictionary=data["player"]
	var looks: Variant=player.get("facing",Vector3.FORWARD) # older saves have none
	if not looks is Vector3 or not looks.is_finite() or looks.length()<0.5 or looks.length()>1.5 or not position_ok(player.get("position")) or not integer(player.get("hp"),1,int(cfg["player"]["max_hp"])):
		return {}
	var risk:=Threats.new(cfg)
	if legacy:
		# Version 1 predates all raid exposure. Preserve all progress and create
		# deterministic opportunity sites around the existing validated layout.
		if not risk.initialize_sites(town,20261207):
			return {}
		data["threats"]=risk.snapshot()
		data["schema"]=VERSION
	elif not data.get("threats") is Dictionary or not risk.restore(data["threats"],town,faction):
		return {}
	var autonomy:=Autonomy.new()
	if source_schema in [1,2]:
		# Schemas 1-2 predate policies: start with safe defaults. Schema 3 keeps its own.
		autonomy.clamp_limits(stock)
		data["autonomy"]=autonomy.snapshot()
	elif not data.get("autonomy") is Dictionary or not autonomy.restore(data["autonomy"],stock):
		return {}
	data["schema"]=VERSION
	if breathe.is_valid():
		await breathe.call()
	# Construction sites: dynamic state, plus the ledger reservations that promise their materials.
	refused="building sites"
	var site_map:={}
	var site_index:=0
	var reserved: Variant=ld.get("site_reserved")
	if reserved is Dictionary:
		reserved=reserved.duplicate(true)
	for item in town.sites:
		if source_schema>=7 and not item.has("price") and reserved is Dictionary:
			_begun_for(item,site_records[site_index],reserved.get(item["id"]),town.site_price(item))
		var site_state:=Site.new()
		var site_level:=int(item.get("level_to",1))
		site_state.configure(item,town.site_price(item),town.build_work(item["kind"],site_level),cfg["construction"])
		if source_schema>=7:
			var saved_site: Variant=site_records[site_index]
			if saved_site is Dictionary and saved_site.get("state") is Dictionary and reserved is Dictionary:
				saved_site=saved_site.duplicate(true)
				_cheaper_site(saved_site["state"],reserved.get(item["id"]),site_state,stock)
			if not saved_site is Dictionary or not site_state.restore(saved_site.get("state",{})):
				return {}
		site_map[item["id"]]=site_state
		site_index+=1
	if source_schema>=7:
		if not reserved is Dictionary or reserved.size()!=site_map.size():
			return {}
		for id in site_map:
			if not reserved.get(id) is Dictionary:
				return {}
			for kind in reserved[id]:
				if not kind in Ledger.KINDS or not reserved[id][kind] is int or int(reserved[id][kind])+int(site_map[id].delivered.get(kind,0))>int(site_map[id].needs.get(kind,0)):
					return {}
		if not stock.restore_site_reservations(reserved):
			return {}
	else:
		# Older saves had no sites; nothing is reserved.
		stock.restore_site_reservations({})
	refused="jobs"
	var jobs_data: Variant=data.get("jobs",{})
	if not jobs_data is Dictionary:
		return {}
	jobs_data["safe"]=jobs_data.get("safe",{})
	if not jobs_data["safe"] is Dictionary:
		return {}
	for good in jobs_data["safe"]:
		if not good in Ledger.KINDS or not JobBoard.valid_safe(jobs_data["safe"][good]):
			return {}
	# What is carried first (2026-12-24, optional): every kind once.
	var first: Variant=jobs_data.get("first",JOB_LOADS)
	if not first is Array or first.size()!=JOB_LOADS.size() or not JOB_LOADS.all(func(what): return first.has(what)):
		return {}
	jobs_data["first"]=first.duplicate()
	# Which raw good Gatherers go for (2026-12-28, optional): only what is marked First or Last.
	jobs_data["raw"]=jobs_data.get("raw",{})
	if not jobs_data["raw"] is Dictionary or not jobs_data["raw"].keys().all(func(kind): return kind in JobBoard.RAW and jobs_data["raw"][kind] in ["high","low"]):
		return {}
	# Stock limits arrived with the economy audit. Since v27 (Stage 1, G1) max_stock holds the player's
	# overrides only; every other limit is automatic (days of use). Since v28 an override may also be
	# NO_LIMIT (the player's "no limit"). Saves from before stock limits have no overrides.
	var had_limits: bool=jobs_data.has("max_stock")
	var max_stock_data: Variant=jobs_data.get("max_stock",{})
	if not max_stock_data is Dictionary:
		return {}
	for good in max_stock_data:
		if not good in Ledger.KINDS or not (integer(max_stock_data[good],0,9999) or (source_schema is int and source_schema>=28 and max_stock_data[good] is int and int(max_stock_data[good])==NO_LIMIT)):
			return {}
	if source_schema is int and source_schema<27 and had_limits:
		max_stock_data=_migrate_v27_limits(max_stock_data)
	var orders: Variant=jobs_data.get("orders",{})
	if not orders is Dictionary:
		return {}
	for good in orders:
		if good not in Ledger.KINDS or not integer(orders[good],1,9999):
			return {}
	jobs_data["orders"]=orders
	jobs_data["max_stock"]=max_stock_data
	data["jobs"]=jobs_data
	if breathe.is_valid():
		await breathe.call()
	refused="paths"
	var paths_data: Variant=data.get("paths",{"walks":{},"paved":[]})
	if not Paths.valid_data(paths_data,town):
		return {}
	data["paths"]=paths_data
	# Fields arrived with WO-06: older saves start with full fields.
	refused="trees"
	var fields_data: Variant=data.get("fields",{})
	var fields_check:=Fields.new()
	fields_check.cfg=cfg["gather"]["nodes"]
	if not fields_check.valid_data(fields_data):
		return {}
	data["fields"]=fields_data
	var zero_table:={}
	for good in Ledger.KINDS:
		zero_table[good]=0
	refused="facts"
	var facts_data: Variant=data.get("facts",{"gathered":{"wood":0,"scrap":0,"food":0},"days":[],"base_made":zero_table.duplicate(),"base_used":zero_table.duplicate()})
	if not Facts.valid_data(facts_data):
		return {}
	data["facts"]=facts_data
	if breathe.is_valid():
		await breathe.call()
	# Stations follow the built workshops; v6 saves carry their buffers and fact counters.
	refused="machines"
	var station_map:={}
	var saved_stations: Variant=data.get("stations",{}) if source_schema>=6 else {}
	if not saved_stations is Dictionary:
		return {}
	var asked:=0
	for b in town.buildings:
		asked+=1
		if asked%16==0 and breathe.is_valid():
			await breathe.call()
		var sid:="%s_%d_%d" % [b["kind"],b["anchor"].x,b["anchor"].y]
		var saved_record: Variant=saved_stations.get(sid,{})
		var wanted_recipe:=str(saved_record.get("recipe","")) if saved_record is Dictionary else ""
		var station=Station.for_building(cfg,town,b,wanted_recipe)
		if station!=null:
			if wanted_recipe!="" and station.recipe_id!=wanted_recipe:
				return {}
			station_map[station.id]=station
			# The further lines of this machine, as saved.
			for made in Content.building(cfg["content"],b["kind"])["recipes"].slice(1):
				var line_id: String=station.id+Station.LINE_MARK+str(made)
				if saved_stations.has(line_id) and Content.recipe(cfg["content"],str(made)).has("line"):
					station_map[line_id]=Station.for_building(cfg,town,b,str(made),true)
	if source_schema>=6:
		var saved: Variant=data.get("stations")
		if not saved is Dictionary:
			return {}
		for id in station_map:
			if not saved.has(id): # a machine that stands without a record begins afresh
				continue
			# Machines work faster than they once did: work begun before is at most just finished.
			if saved.get(id) is Dictionary and saved[id].get("progress") is float and is_finite(saved[id]["progress"]):
				saved[id]["progress"]=minf(saved[id]["progress"],station_map[id].work_seconds)
			if not saved.get(id) is Dictionary or not station_map[id].restore(saved[id]):
				return {}
	refused=""
	data["schema"]=VERSION
	return {"inventory":stock,"settlement":town,"stations":station_map,"sites":site_map,"strategy":gear,"faction":faction,"risk":risk,"autonomy":autonomy,"skills_new":before_skills,"data":data}

static func has_checkpoint_files(path: String) -> bool:
	for suffix in ["",".bak",".tmp",".bak.tmp",".recover.tmp"]:
		if FileAccess.file_exists(path+suffix):
			return true
	return false

## The valley grew by one ring (2026-12-23), so land of the frontier that an older game knew beyond the edge is walkable
## now. What was scouted there is seen, what was cleared has no nest, a holding is paid back with what waited on it.
## `data` is a copy whenever there is something to move. Anything odd is left for the checks that follow.
## Towns in the rim (2026-12-23) for a game from before them: on land nobody owns, with no nest and nobody on it.
static func _add_far_towns(data: Dictionary,neighbors: Dictionary,cfg: Dictionary) -> void:
	var taken: Array=[]
	for s in data.get("land",[]) if data.get("land") is Array else []:
		if s is Vector2i:
			for y in range(-1,2):
				for x in range(-1,2):
					taken.append(s+Vector2i(x,y))
	if data.get("nests") is Dictionary and data["nests"].get("nests") is Array:
		for row in data["nests"]["nests"]:
			if row is Dictionary and row.get("section") is Vector2i:
				taken.append(row["section"])
	var run_land: Variant=data.get("run_land",{})
	if run_land is Dictionary and run_land.get("places") is Array:
		for place in run_land["places"]:
			if place is Dictionary and place.get("cell") is Vector2i:
				taken.append(Vector2i(floori(place["cell"].x/8.0),floori(place["cell"].y/8.0)))
	var there: Array=data["workers"].duplicate() if data.get("workers") is Array else []
	there.append(data.get("player",{}))
	for row in there:
		if row is Dictionary and row.get("position") is Vector3 and row["position"].is_finite():
			taken.append(Valley.section_at(row["position"]))
	Neighbors.add_far(neighbors,cfg["content"]["neighbors"],cfg["content"]["trade"],taken)

static func _widen_valley(data: Dictionary,cfg: Dictionary) -> void:
	var v2: Variant=data.get("v2")
	if not v2 is Dictionary or not v2.get("frontier") is Dictionary or not data.get("fog",[]) is Array or not data.get("neighbors") is Dictionary:
		return
	var record: Dictionary=v2["frontier"]
	var inner:=func(s): return s is Vector2i and Valley.valid_section(s)
	for key in ["scouted","cleared","looted","holdings"]:
		if not record.get(key) is Array:
			return
	if not ["scouted","cleared","looted","holdings"].any(func(key): return record[key].any(inner)):
		return
	record=record.duplicate(true)
	var neighbors: Dictionary=data["neighbors"].duplicate(true)
	var fog: Array=data.get("fog",[]).duplicate()
	var quiet: Array=[]
	for key in ["scouted","cleared","holdings"]:
		for s in record[key]:
			if inner.call(s) and not Valley.is_home(s) and not fog.has(s):
				fog.append(s)
			if key!="scouted" and inner.call(s) and not quiet.has(s):
				quiet.append(s)
	var claims: Dictionary=cfg["content"]["trade"]["claims"]
	var gone: Array=record["holdings"].filter(inner)
	for i in gone.size():
		if neighbors.get("coins") is int:
			neighbors["coins"]+=int(claims["holding_coins"])+int(claims["holding_step"])*(record["holdings"].size()-1-i)
		var id:=Frontier.holding_id(gone[i])
		var stock: Variant=record.get("held",{}).get(id,{}) if record.get("held",{}) is Dictionary else {}
		if stock is Dictionary and record.get("pending") is Dictionary:
			for good in stock:
				if stock[good] is int:
					record["pending"][good]=int(record["pending"].get(good,0))+int(stock[good])
			record["held"].erase(id)
	for key in ["scouted","cleared","looted","holdings"]:
		record[key]=record[key].filter(func(s): return not inner.call(s))
	# Nobody drives to a holding any more that is land like any other now.
	var ids: Array=gone.map(func(s): return Frontier.holding_id(s))
	if not ids.is_empty() and neighbors.get("routes",[]) is Array:
		for route in neighbors.get("routes",[]):
			if route is Dictionary and route.get("stops") is Array:
				route["stops"]=route["stops"].filter(func(st): return not st is Dictionary or not ids.has(str(st.get("village",""))))
	v2=v2.duplicate(true)
	v2["frontier"]=record
	# A route with nowhere left to go ends, and its escorts are free.
	for route in neighbors.get("routes",[]).duplicate() if neighbors.get("routes",[]) is Array else []:
		if not route is Dictionary or not route.get("stops") is Array or route["stops"].size()!=2 or ids.is_empty():
			continue
		neighbors["routes"].erase(route)
		if v2.get("post") is Dictionary and v2["post"].get("escorts") is Dictionary:
			v2["post"]["escorts"].erase(route.get("id"))
		if v2.get("army") is Dictionary and v2["army"].get("fighters") is Array:
			for f in v2["army"]["fighters"]:
				if f is Dictionary and str(f.get("task",""))=="route:%s" % str(route.get("id")):
					f["task"]=""
					f["state"]="ready"
	data["v2"]=v2
	data["neighbors"]=neighbors
	data["fog"]=fog
	if data.get("nests") is Dictionary and not data["nests"].get("rim",false):
		data["nests"]=data["nests"].duplicate(true)
		data["nests"]["quiet"]=quiet

## V2 records are checked here before anything is restored (the sim restores them after the layout).
static func _valid_v2(record: Variant,cfg: Dictionary) -> bool:
	if not record is Dictionary:
		return false
	for key in ["frontier","post","army","expeditions","autostaff"]:
		if not record.has(key):
			return false
	if not Frontier.valid_data(record["frontier"],int(cfg["content"]["frontier"]["limit"])):
		return false
	if not Army.valid_data(record["army"],cfg["content"]["army"]):
		return false
	if not TradePost.valid_data(record["post"],Ledger.KINDS):
		return false
	var tasks:={}
	for f in record["army"]["fighters"]:
		tasks[int(f["id"])]=str(f["task"])
	# Escorts name fighters that exist and are on that route.
	for rid in record["post"]["escorts"]:
		for fid in record["post"]["escorts"][rid]:
			if tasks.get(fid,"")!="route:%d" % int(rid):
				return false
	if not Expeditions.valid_data(record["expeditions"],tasks):
		return false
	return AutoStaff.valid_data(record["autostaff"])
