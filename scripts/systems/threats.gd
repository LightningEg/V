extends RefCounted
const Ledger=preload("res://scripts/core/slice_inventory.gd")
const Layout=preload("res://scripts/core/world_layout.gd")
const Settlement=preload("res://scripts/systems/settlement.gd")
const GATE:=Vector3(0,0,-7.5)
const SITE_NAMES=["Supply cache","Stranded survivor","Traveling trader","Infected patrol"]
const SITE_TYPES=["cache","rescue","trade","patrol"]
const CANDIDATES=[Vector3(-18,0,-18),Vector3(-18,0,10),Vector3(18,0,18),Vector3(-4,0,-18),Vector3(18,0,3),Vector3(1,0,18),Vector3(18,0,-18),Vector3(-17,0,-1),Vector3(-5,0,18),Vector3(6,0,18),Vector3(-18,0,18),Vector3(18,0,-4),Vector3(-4,0,-14),Vector3(3,0,14)]
var cfg: Dictionary
var seed_value:=1
var sites: Array[Vector3]=[]
var site_state:=["open","open","open","open"]
var raids:=["open","open","open"]
var raid_paid: Array[bool]=[false,false,false]
var gate_hp:=100
var deaths_cycle:=0
var deaths_total:=0
var cycle_peak:=3
var recovery_lock:=false
var serial:=0
var last_resolved:=0
var active: Dictionary={}
var last_result:="No settlement threats unless you accept one."
var last_loss: Dictionary={}
var routes: Dictionary={}

func _init(settings: Dictionary) -> void:
	cfg=settings["threats"]
	cycle_peak=int(settings["workers"]["initial"])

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
		if point.distance_to(Settlement.HQ)<7 or Layout.inside_arena(point) or town.worker_path(Settlement.HQ,point).is_empty():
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
	town.opportunity_points.assign(sites)
	return sites.size()==4

func raid_available(index: int,land: int,healthy: int) -> bool:
	return index>=0 and index<raids.size() and raids[index]=="open" and active.is_empty() and not recovery_lock and healthy>=2 and gate_hp>0 and land>=int(cfg["raid_land"][index])

func begin_raid(index: int,town: Settlement,healthy: int,living: int,exposure_cap: Dictionary={}) -> bool:
	if not raid_available(index,town.owned.size(),healthy):
		last_result="Raid unavailable. Check territory and recovery."
		return false
	var units: Array=[]
	routes.clear()
	var count:=int(cfg["raid_units"][index])
	# Use actual routes to the protected gate. Reject rather than start an impossible wave.
	for i in range(count):
		var spawn:=Vector3(-2.0+float(i)*1.0,0,-15.5)
		var target:=GATE+Vector3((float(i)-float(count-1)*0.5)*0.48,0,0)
		if town.worker_path(GATE,target).is_empty():
			target=GATE
		var route:=town.worker_path(spawn,target)
		if route.is_empty():
			for alternate in [Vector3(-3,0,-13),Vector3(3,0,-13),Vector3(0,0,-10.5),Vector3(-1.0,0,-10.5)]:
				route=town.worker_path(alternate,target)
				if not route.is_empty():
					spawn=alternate
					break
		if route.is_empty():
			last_result="Gate approach blocked. Free a northern approach."
			routes.clear()
			return false
		units.append({"position":spawn,"hp":int(cfg["unit_hp"]),"target":target})
		routes[i]=route
	var exposure: Dictionary={}
	for resource in Ledger.RAW3:
		exposure[resource]=mini(town.ledger.available(resource),maxi(0,int(exposure_cap.get(resource,town.ledger.available(resource)))))
	cycle_peak=maxi(cycle_peak,living)
	serial+=1
	active={"kind":"raid","index":index,"id":serial,"elapsed":0.0,"pressure":0.0,"guard_clock":0.0,"strike_clock":0.0,"units":units,"center":GATE,"exposure":exposure}
	last_result="Raid accepted. Reach the north gate before contact."
	return true

func begin_patrol() -> bool:
	if not active.is_empty() or sites.size()!=4 or site_state[3]!="open":
		return false
	serial+=1
	var center: Vector3=sites[3]
	active={"kind":"patrol","index":3,"id":serial,"elapsed":0.0,"pressure":0.0,"guard_clock":0.0,"strike_clock":0.0,"center":center,"units":[{"position":center+Vector3(-1.1,0,-0.7),"hp":int(cfg["unit_hp"])},{"position":center+Vector3(1.1,0,0.7),"hp":int(cfg["unit_hp"])}]}
	last_result="Patrol engaged. No settlement losses here."
	return true

func is_active() -> bool:
	return not active.is_empty()

func alive_count() -> int:
	var count:=0
	for unit in active.get("units",[]):
		if unit["hp"]>0:
			count+=1
	return count

func remaining_fraction() -> float:
	var units: Array=active.get("units",[])
	if units.is_empty():
		return 0.0
	var total:=0
	for unit in units:
		total+=int(unit["hp"])
	return float(total)/float(units.size()*int(cfg["unit_hp"]))

func strike(index: int,amount: int) -> bool:
	if active.is_empty() or index<0 or index>=active["units"].size() or amount<=0 or int(active["units"][index]["hp"])<=0:
		return false
	active["units"][index]["hp"]=maxi(0,int(active["units"][index]["hp"])-amount)
	return true

func approach(delta: float,town: Settlement,player_pos: Vector3,guards: Array) -> Dictionary:
	if not is_active() or delta<=0.0:
		return {}
	var dt:=minf(delta,0.25)
	active["elapsed"]+=dt
	var units: Array=active["units"]
	var raid: bool=active["kind"]=="raid"
	if alive_count()==0:
		return {"done":true,"won":true,"hit":0}
	if raid and float(active["elapsed"])<float(cfg["warning_seconds"]):
		return {}
	var at_gate:=0
	for i in range(units.size()):
		if int(units[i]["hp"])<=0:
			continue
		var pos: Vector3=units[i]["position"]
		if raid:
			if not routes.has(i):
				routes[i]=town.worker_path(pos,units[i]["target"])
			var route: Array=routes[i]
			var budget:=float(cfg["unit_speed"])*dt
			while not route.is_empty() and budget>0.00001:
				var distance:=pos.distance_to(route[0])
				if distance<=budget:
					pos=route.pop_front()
					budget-=distance
				else:
					pos=pos.move_toward(route[0],budget)
					budget=0.0
			if pos.distance_to(units[i]["target"])<0.65:
				at_gate+=1
		else:
			var center: Vector3=active["center"]
			var target:=Vector3(player_pos.x,0,player_pos.z)
			target=center+(target-center).limit_length(3.0)
			var candidate:=pos.move_toward(target,float(cfg["unit_speed"])*dt)
			if pos.distance_to(target)>0.75 and town.segment_clear(pos,candidate,town.worker_nav):
				pos=candidate
		units[i]["position"]=pos
	# Every ready guard contributes at most one shot per interval; empty
	# structures do not count. Player attack uses the same ammo/arc as arena.
	if raid:
		active["guard_clock"]+=dt
		while float(active["guard_clock"])>=float(cfg["guard_interval"]):
			active["guard_clock"]-=float(cfg["guard_interval"])
			for guard in guards:
				var nearest:=-1
				var distance:=INF
				for i in range(units.size()):
					var d: float=units[i]["position"].distance_to(guard["position"])
					if int(units[i]["hp"])>0 and d<=float(guard["radius"]) and d<distance and town.segment_clear(guard["position"],units[i]["position"],town.nav):
						distance=d
						nearest=i
				if nearest>=0:
					strike(nearest,int(cfg["guard_damage"]))
		active["pressure"]+=dt if at_gate>0 else 0.0
	var hit:=0
	active["strike_clock"]+=dt
	if float(active["strike_clock"])>=float(cfg["player_strike_interval"]):
		active["strike_clock"]=0.0
		for unit in units:
			if int(unit["hp"])>0 and Vector3(player_pos.x,0,player_pos.z).distance_to(unit["position"])<=1.35:
				hit=int(cfg["player_damage"])
				break
	var won:=alive_count()==0
	var done:=won or float(active["elapsed"])>=float(cfg["max_seconds"]) or (raid and float(active["pressure"])>=float(cfg["pressure_limit"]))
	return {"done":done,"won":won,"hit":hit}

func resolve(ledger: Ledger,faction,workers: Array,retreat: bool=false) -> Dictionary:
	if not is_active() or int(active["id"])<=last_resolved:
		return {}
	var id: int=active["id"]
	var kind: String=active["kind"]
	var index: int=active["index"]
	var victory:=alive_count()==0
	var severity:=remaining_fraction()
	var damage:=0
	var lost: Dictionary={}
	var casualty:=-1
	var status:=""
	if kind=="raid":
		raids[index]="won" if victory else ("retreated" if retreat else "lost")
		# Before contact the raid can be abandoned without damage, but consumes
		# the opportunity. Once contact happens the accepted downside resolves once.
		if not victory and float(active["pressure"])>0.0:
			damage=mini(gate_hp,ceili(25.0*severity))
			gate_hp-=damage
			lost=ledger.bounded_loss(0.2*severity,0.2,active["exposure"])
			if faction.healthy_count()>2 and severity>=0.30:
				var ordered: Array=workers.duplicate()
				ordered.sort_custom(func(a,b):
					var a_guard: int=1 if a.ready_guard() else 0
					var b_guard: int=1 if b.ready_guard() else 0
					if a_guard!=b_guard:
						return a_guard>b_guard
					return a.recruit_id>b.recruit_id)
				var death_allowed:=severity>=0.75 and deaths_cycle<2
				for worker in ordered:
					if not faction.is_healthy(worker.recruit_id) or (not worker.ready_guard() and worker.position.distance_to(Settlement.HQ)>7.0):
						continue
					if death_allowed and worker.cargo>0:
						continue
					casualty=worker.recruit_id
					break
				if casualty<0:
					for worker in ordered:
						if faction.is_healthy(worker.recruit_id) and (worker.ready_guard() or worker.position.distance_to(Settlement.HQ)<=7.0):
							casualty=worker.recruit_id
							death_allowed=false
							break
				if casualty>=0:
					status="dead" if death_allowed else "injured"
					if faction.set_casualty(casualty,status):
						workers[casualty].casualty(status)
						if status=="dead":
							deaths_cycle+=1
							deaths_total+=1
					else:
						casualty=-1
						status=""
			recovery_lock=damage>0 or casualty>=0 or not lost.values().all(func(v):return v==0)
	else:
		site_state[3]="earned" if victory else "spent"
	last_resolved=id
	active.clear()
	routes.clear()
	last_loss={"id":id,"kind":kind,"index":index,"victory":victory,"retreat":retreat,"gate":damage,"stock":lost,"casualty":casualty,"status":status}
	if victory:
		last_result="Challenge cleared. Claim the finite reward at HQ."
	elif damage>0 or casualty>=0:
		last_result="Raid resolved · gate -%d · %s. Recover at HQ." % [damage,("R%d "+status) % (casualty+1) if casualty>=0 else "no casualty"]
	else:
		last_result="Challenge ended safely. No further threat."
	return last_loss.duplicate(true)

func repair_cost(kind: String) -> Dictionary:
	if not kind in ["wood","scrap"] or gate_hp>=100:
		return {}
	return {kind:ceili(float(100-gate_hp)/5.0)*int(cfg["repair_"+kind+"_per_5"])}

func repair(ledger: Ledger,kind: String) -> bool:
	var cost:=repair_cost(kind)
	if is_active() or cost.is_empty() or not ledger.transact(cost,{}):
		last_result="Repair unavailable or insufficient surplus."
		return false
	gate_hp=100
	last_result="Gate fully repaired."
	return true

func release_recovery(faction) -> bool:
	if is_active() or (not recovery_lock and not (deaths_cycle>0 and faction.healthy_count()>=cycle_peak)) or gate_hp<100 or faction.injured_count()>0 or faction.healthy_count()<2:
		last_result="Repair gate and treat injuries before releasing recovery."
		return false
	# Two deaths across incomplete recovery; replacement, repair and treatment
	# are required to reset the casualty budget, not simply toggling the lock.
	if faction.healthy_count()>=cycle_peak:
		deaths_cycle=0
	recovery_lock=false
	last_result="Recovery complete. Loss budget resets after full replacement." if deaths_cycle>0 else "Recovery complete. Risk is optional again."
	return true

func claim_raid_reward(index: int,ledger: Ledger) -> bool:
	if index<0 or index>=3 or raids[index]!="won" or raid_paid[index] or is_active():
		return false
	var reward: Dictionary={}
	for kind in cfg["raid_rewards"][index]:
		reward[kind]=int(cfg["raid_rewards"][index][kind])
	if not ledger.transact({},reward):
		last_result="Storage full. Reward remains available."
		return false
	raid_paid[index]=true
	last_result="Raid reward claimed."
	return true

func site_index(point: Vector3) -> int:
	for i in range(sites.size()):
		if Vector3(point.x,0,point.z).distance_to(sites[i])<=2.3 and site_state[i]=="open":
			return i
	return -1

func visit(index: int,ledger: Ledger) -> bool:
	if is_active() or index<0 or index>=4 or site_state[index]!="open":
		return false
	if index==0:
		var reward: Dictionary={}
		for kind in cfg["cache_reward"]:
			reward[kind]=int(cfg["cache_reward"][kind])
		if not ledger.accept_cargo(reward):
			last_result="Free backpack space for the whole cache."
			return false
		site_state[index]="spent"
		last_result="Cache collected. Carry it back to HQ."
	elif index==3:
		return begin_patrol()
	else:
		site_state[index]="earned"
		last_result="Opportunity found. Visit HQ → Threats to complete."
	return true

func claim_site(index: int,ledger: Ledger,faction) -> int:
	if is_active() or index<1 or index>3 or site_state[index]!="earned":
		return -2
	if index==1:
		var id: int=faction.recruit(true)
		if id<0:
			last_result=faction.last_result
			return -2
		site_state[index]="spent"
		last_result="Rescued recruit joined."
		return id
	var costs: Dictionary={}
	var reward: Dictionary={}
	if index==2:
		for key in cfg["trade_cost"]:
			costs[key]=int(cfg["trade_cost"][key])
		for key in cfg["trade_reward"]:
			reward[key]=int(cfg["trade_reward"][key])
	else:
		for key in cfg["patrol_reward"]:
			reward[key]=int(cfg["patrol_reward"][key])
	if not ledger.transact(costs,reward):
		last_result="Offer cannot fit or needs surplus stock."
		return -2
	site_state[index]="spent"
	last_result="Opportunity completed."
	return -1

func snapshot() -> Dictionary:
	return {"seed":seed_value,"sites":sites.duplicate(),"site_state":site_state.duplicate(),"raids":raids.duplicate(),"paid":raid_paid.duplicate(),"gate":gate_hp,"deaths_cycle":deaths_cycle,"deaths_total":deaths_total,"cycle_peak":cycle_peak,"lock":recovery_lock,"serial":serial,"resolved":last_resolved,"active":active.duplicate(true),"result":last_result,"loss":last_loss.duplicate(true)}

func restore(data: Dictionary,town: Settlement,faction) -> bool:
	for key in ["seed","gate","deaths_cycle","deaths_total","cycle_peak","serial","resolved"]:
		if not data.get(key) is int:
			return false
	if data["gate"]<0 or data["gate"]>100 or data["deaths_total"]>3 or data["deaths_cycle"]<0 or data["deaths_cycle"]>2 or data["deaths_total"]<data["deaths_cycle"] or data["cycle_peak"]<3 or data["cycle_peak"]>6 or data["serial"]<0 or data["serial"]>4 or data["resolved"]<0 or data["resolved"]>data["serial"]:
		return false
	if not data.get("lock") is bool or not data.get("result") is String or not data.get("loss") is Dictionary or not data.get("active") is Dictionary:
		return false
	if not data.get("sites") is Array or data["sites"].size()!=4 or not data.get("site_state") is Array or data["site_state"].size()!=4 or not data.get("raids") is Array or data["raids"].size()!=3 or not data.get("paid") is Array or data["paid"].size()!=3:
		return false
	for i in range(4):
		var p: Variant=data["sites"][i]
		if not p is Vector3 or not p.is_finite() or absf(p.y)>0.001 or town.worker_path(Settlement.HQ,p).is_empty() or not data["site_state"][i] in ["open","earned","spent"]:
			return false
		if i==0 and data["site_state"][i]=="earned":
			return false
	for i in range(3):
		if not data["raids"][i] in ["open","won","lost","retreated"] or not data["paid"][i] is bool or (data["paid"][i] and data["raids"][i]!="won"):
			return false
	var wave: Dictionary=data["active"]
	if wave.is_empty():
		if data["serial"]!=data["resolved"]:
			return false
	else:
		if not wave.get("kind") in ["raid","patrol"] or not wave.get("id") is int or wave["id"]!=data["serial"] or data["resolved"]!=data["serial"]-1 or not wave.get("index") is int or not wave.get("center") is Vector3 or not wave.get("units") is Array:
			return false
		var index: int=wave["index"]
		var raid: bool=wave["kind"]=="raid"
		if raid:
			if index<0 or index>=3 or data["raids"][index]!="open" or wave["center"]!=GATE or data["lock"] or town.owned.size()<int(cfg["raid_land"][index]) or wave["units"].size()!=int(cfg["raid_units"][index]):
				return false
			if not wave.get("exposure") is Dictionary or wave["exposure"].size()!=3:
				return false
			for resource in Ledger.RAW3:
				var amount: Variant=wave["exposure"].get(resource)
				if not amount is int or amount<0 or amount>town.ledger.available(resource):
					return false
		elif index!=3 or wave["center"]!=data["sites"][3] or data["site_state"][3]!="open" or wave["units"].size()!=2:
			return false
		for key in ["elapsed","pressure","guard_clock","strike_clock"]:
			var v: Variant=wave.get(key)
			if not (v is float or v is int) or not is_finite(float(v)) or float(v)<0.0 or float(v)>float(cfg["max_seconds"])+1.0:
				return false
		for unit in wave["units"]:
			if not unit is Dictionary or not unit.get("hp") is int or unit["hp"]<0 or unit["hp"]>int(cfg["unit_hp"]) or not unit.get("position") is Vector3 or not unit["position"].is_finite() or absf(unit["position"].x)>23 or absf(unit["position"].z)>23 or absf(unit["position"].y)>0.01:
				return false
			if raid:
				if not unit.get("target") is Vector3 or not unit["target"].is_finite() or unit["target"].distance_to(GATE)>2.0 or town.worker_path(unit["position"],unit["target"]).is_empty():
					return false
			elif unit["position"].distance_to(wave["center"])>3.2:
				return false
	var resolved_count:=0
	var failed_raids:=0
	for state in data["raids"]:
		if state!="open":
			resolved_count+=1
		if state in ["lost","retreated"]:
			failed_raids+=1
	if data["deaths_total"]>failed_raids or faction.health.values().count("dead")>data["deaths_total"]:
		return false
	if data["site_state"][3]!="open":
		resolved_count+=1
	if resolved_count!=data["resolved"] or not _valid_report(data["loss"],data["resolved"]):
		return false
	if data["resolved"]>0:
		var report: Dictionary=data["loss"]
		if report["kind"]=="raid":
			if report["index"]>=3 or data["raids"][report["index"]]=="open" or report["victory"]!=(data["raids"][report["index"]]=="won"):
				return false
		elif report["index"]!=3 or data["site_state"][3]=="open" or report["gate"]!=0 or not report["stock"].is_empty() or report["casualty"]!=-1:
			return false
	if faction.healthy_count()<2 or (faction.injured_count()>0 and not data["lock"]) or (data["gate"]<100 and not data["lock"]):
		return false
	seed_value=data["seed"]
	sites.assign(data["sites"])
	town.opportunity_points.assign(sites)
	site_state=data["site_state"].duplicate()
	raids=data["raids"].duplicate()
	raid_paid.assign(data["paid"])
	gate_hp=data["gate"]
	deaths_cycle=data["deaths_cycle"]
	deaths_total=data["deaths_total"]
	cycle_peak=data["cycle_peak"]
	recovery_lock=data["lock"]
	serial=data["serial"]
	last_resolved=data["resolved"]
	active=wave.duplicate(true)
	last_result=data["result"]
	last_loss=data["loss"].duplicate(true)
	routes.clear()
	return true

func _valid_report(report: Dictionary,resolved: int) -> bool:
	if resolved==0:
		return report.is_empty()
	if report.get("id")!=resolved or not report.get("kind") in ["raid","patrol"] or not report.get("index") is int or report["index"]<0 or report["index"]>3 or not report.get("victory") is bool or not report.get("retreat") is bool or not report.get("gate") is int or report["gate"]<0 or report["gate"]>25 or not report.get("stock") is Dictionary or not report.get("casualty") is int or report["casualty"]< -1 or report["casualty"]>=6 or not report.get("status") in ["","injured","dead"]:
		return false
	if (report["casualty"]==-1)!=(report["status"]==""):
		return false
	for key in report["stock"]:
		if not Ledger.KINDS.has(key) or not report["stock"][key] is int or report["stock"][key]<0 or report["stock"][key]>60:
			return false
	return true
