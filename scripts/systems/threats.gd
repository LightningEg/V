extends RefCounted
## Opportunity sites around the town (supply cache, stranded survivor, traveling trader).
## Stage 2 (one combat, owner Q1/Q11): raids, the gate, the deaths budget and the Infected patrol
## site are retired. The four-slot site array keeps its shape for saves: slot 3 (the old patrol) is
## always "done" and never shown. Nothing here attacks; every site is a voluntary visit.
const Ledger=preload("res://scripts/core/slice_inventory.gd")
const Settlement=preload("res://scripts/systems/settlement.gd")
const SITE_NAMES=["Supply cache","Stranded survivor","Traveling trader","Infected patrol"]
const SITE_TYPES=["cache","rescue","trade","patrol"]
## The retired patrol slot.
const RETIRED_SITE:=3
const CANDIDATES=[Vector3(-18,0,-18),Vector3(-18,0,10),Vector3(18,0,18),Vector3(-4,0,-18),Vector3(18,0,3),Vector3(1,0,18),Vector3(18,0,-18),Vector3(-17,0,-1),Vector3(-5,0,18),Vector3(6,0,18),Vector3(-18,0,18),Vector3(18,0,-4),Vector3(-4,0,-14),Vector3(3,0,14)]
var cfg: Dictionary
var seed_value:=1
var sites: Array[Vector3]=[]
var site_state:=["open","open","open","done"]
var serial:=0
var last_result:="Supply cache, stranded survivor and traveling trader: visit them when you like."

func _init(settings: Dictionary) -> void:
	cfg=settings["threats"]

func initialize_sites(town: Settlement,seed_input: int) -> bool:
	seed_value=seed_input
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_input
	var candidates: Array=CANDIDATES.duplicate()
	for i in range(candidates.size()-1,0,-1):
		var j:=rng.randi_range(0,i)
		var p: Vector3=candidates[i]
		candidates[i]=candidates[j]
		candidates[j]=p
	# A highly developed migrated settlement may occupy normal sites.
	for y in range(2,22,2):
		for x in range(2,22,2):
			candidates.append(town.cell_center(Vector2i(x,y)))
	sites.clear()
	for point in candidates:
		if sites.size()>=4:
			break
		if point.distance_to(Settlement.HQ)<7 or town.worker_path(Settlement.HQ,point).is_empty():
			continue
		var clear:=true
		for other in sites:
			if point.distance_to(other)<6:
				clear=false
		for rect in town.worker_nav.get_meta("blocks",[]):
			if rect.grow(2.2).has_point(Vector2(point.x,point.z)):
				clear=false
		if clear:
			sites.append(point)
	site_state[RETIRED_SITE]="done"
	_town=weakref(town)
	_tell_town()
	return sites.size()==4

## The open site within reach of a point (-1 = none). The retired slot is never offered.
func site_index(point: Vector3) -> int:
	for i in range(sites.size()):
		if i!=RETIRED_SITE and Vector3(point.x,0,point.z).distance_to(sites[i])<=2.3 and site_state[i]=="open":
			return i
	return -1

## Stage 2: the site the hero stands at that still has something to do: open, or a survivor or
## trader found ("earned") but not yet helped / traded with (-1 = none).
func site_near(point: Vector3) -> int:
	for i in range(sites.size()):
		if i!=RETIRED_SITE and Vector3(point.x,0,point.z).distance_to(sites[i])<=2.3 and (site_state[i]=="open" or (site_state[i]=="earned" and i in [1,2])):
			return i
	return -1

var _town: WeakRef
## The town keeps only finds free that are still there.
func _tell_town() -> void:
	var town=_town.get_ref() if _town!=null else null
	if town==null:
		return
	town.opportunity_points.clear()
	town.opportunity_names.clear()
	for i in range(sites.size()):
		if shown(i):
			town.opportunity_points.append(sites[i])
			town.opportunity_names.append(str(SITE_NAMES[i]))

func shown(index: int) -> bool:
	return index>=0 and index<sites.size() and index!=RETIRED_SITE and site_state[index] in ["open","earned"]

func visit(index: int,ledger: Ledger) -> bool:
	if index<0 or index>=RETIRED_SITE or site_state[index]!="open":
		return false
	if index==0:
		var reward: Dictionary={}
		for kind in cfg["cache_reward"]:
			reward[kind]=int(cfg["cache_reward"][kind])
		if not ledger.accept_cargo(reward):
			last_result="Free backpack space for the whole cache."
			return false
		site_state[index]="spent"
		_tell_town()
		last_result="Cache collected. Carry it back to HQ."
	else:
		site_state[index]="earned"
		_tell_town()
		last_result="Opportunity found."
	serial+=1
	return true

func claim_site(index: int,ledger: Ledger,faction) -> int:
	if index<1 or index>=RETIRED_SITE or site_state[index]!="earned":
		return -2
	if index==1:
		var id: int=faction.recruit(true)
		if id<0:
			last_result=faction.last_result
			return -2
		site_state[index]="spent"
		_tell_town()
		last_result="Rescued recruit joined."
		return id
	var costs: Dictionary={}
	var reward: Dictionary={}
	for key in cfg["trade_cost"]:
		costs[key]=int(cfg["trade_cost"][key])
	for key in cfg["trade_reward"]:
		reward[key]=int(cfg["trade_reward"][key])
	if not ledger.transact(costs,reward):
		last_result="Offer cannot fit or needs surplus stock."
		return -2
	site_state[index]="spent"
	_tell_town()
	last_result="Opportunity completed."
	return -1

func snapshot() -> Dictionary:
	return {"seed":seed_value,"sites":sites.duplicate(),"site_state":site_state.duplicate(),"serial":serial,"result":last_result}

## v30 shape: {seed, sites[4], site_state[4] (slot 3 "done"), serial, result}. Older shapes are
## migrated in session_save before this runs.
func restore(data: Dictionary,town: Settlement,_faction=null) -> bool:
	if not data.get("seed") is int or not data.get("serial") is int or int(data["serial"])<0 or not data.get("result") is String:
		return false
	if not data.get("sites") is Array or data["sites"].size()!=4 or not data.get("site_state") is Array or data["site_state"].size()!=4:
		return false
	for i in range(4):
		var p: Variant=data["sites"][i]
		if not p is Vector3 or not p.is_finite() or absf(p.y)>0.001 or (data["site_state"][i] in ["open","earned"] and town.worker_path(Settlement.HQ,p).is_empty()):
			return false
		if i==RETIRED_SITE:
			if data["site_state"][i]!="done":
				return false
		elif not data["site_state"][i] in ["open","earned","spent"] or (i==0 and data["site_state"][i]=="earned"):
			return false
	seed_value=data["seed"]
	sites.assign(data["sites"])
	site_state=data["site_state"].duplicate()
	_town=weakref(town)
	_tell_town()
	serial=data["serial"]
	last_result=data["result"]
	return true
