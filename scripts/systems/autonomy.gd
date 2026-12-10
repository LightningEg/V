extends RefCounted
# Opt-in policies. No clocks advance offline. There is no market any more (trade
# is at village stalls and on routes), so the policy layer keeps automatic gate repair, retreat
# pressure and the bounded "advance to objective" runs.
const Ledger=preload("res://scripts/core/slice_inventory.gd")
const GOALS=["wood","scrap","food","targets","gate"]
const LIMIT_SECONDS:=120.0
const STALL_SECONDS:=45.0
const POLICY_INTERVAL:=1.0
var enabled:=false
## Protected floor per gathered good that automatic repair will not spend below.
var keep: Dictionary={"wood":20,"scrap":14,"food":8}
var repair_kind:="off"
var retreat_pressure:=0
var elapsed:=0.0
var actions:=0
var last_result:="Policies off. Configure and enable at HQ."
# Observation and fast-forward are transient controls, never resumed on load.
var speed:=1
var goal:=""
var goal_amount:=0
var run_elapsed:=0.0
var stall_elapsed:=0.0
var best_progress:=-1
var stop_reason:=""

func snapshot() -> Dictionary:
	return {"enabled":enabled,"keep":keep.duplicate(),"repair":repair_kind,"retreat":retreat_pressure,"elapsed":elapsed,"actions":actions,"result":last_result}

## Accepts current saves and older ones (extra market fields are ignored).
func restore(data: Dictionary,ledger: Ledger) -> bool:
	if not data.get("enabled") is bool or not data.get("keep") is Dictionary:
		return false
	for kind in Ledger.RAW3:
		if not _integer(data["keep"].get(kind),0,ledger.storage_capacity):
			return false
	if not _integer(data.get("actions"),0,1000000000):
		return false
	var clock: Variant=data.get("elapsed")
	if not (clock is float or clock is int) or not is_finite(float(clock)) or float(clock)<0.0 or float(clock)>=POLICY_INTERVAL:
		return false
	if not data.get("repair") in ["off","wood","scrap"] or not data.get("retreat") in [0,2,4,6] or not data.get("retreat") is int or not data.get("result") is String or data["result"].length()>300:
		return false
	enabled=data["enabled"]
	keep={"wood":int(data["keep"]["wood"]),"scrap":int(data["keep"]["scrap"]),"food":int(data["keep"]["food"])}
	repair_kind=data["repair"]
	retreat_pressure=data["retreat"]
	elapsed=float(clock)
	actions=data["actions"]
	last_result=data["result"]
	reset_run()
	return true

func _integer(value: Variant,lo: int,hi: int) -> bool:
	return value is int and value>=lo and value<=hi

func clamp_limits(ledger: Ledger) -> void:
	for kind in Ledger.RAW3:
		keep[kind]=clampi(int(keep[kind]),0,ledger.storage_capacity)

func reset_run(reason: String="") -> void:
	speed=1
	goal=""
	goal_amount=0
	run_elapsed=0.0
	stall_elapsed=0.0
	best_progress=-1
	stop_reason=reason

func effective_keep(ledger: Ledger,kind: String) -> int:
	return maxi(int(keep.get(kind,0)),int(ledger.reserves.get(kind,0)))

func can_repair(risk,ledger: Ledger) -> bool:
	if not enabled or repair_kind=="off" or risk.is_active():
		return false
	var cost: Dictionary=risk.repair_cost(repair_kind)
	return not cost.is_empty() and int(ledger.stock_snapshot()[repair_kind])-int(cost[repair_kind])>=effective_keep(ledger,repair_kind)

func step(delta: float,faction,risk,workers: Array) -> bool:
	if not enabled or risk.is_active() or delta<=0.0:
		return false
	elapsed+=delta
	if elapsed<POLICY_INTERVAL:
		return false
	elapsed=fmod(elapsed,POLICY_INTERVAL)
	var ledger: Ledger=faction.ledger
	if can_repair(risk,ledger) and risk.repair(ledger,repair_kind):
		actions+=1
		last_result="Auto: "+risk.last_result
		return true
	last_result=diagnostic(faction,risk,workers)
	return false

func diagnostic(faction,risk,_workers: Array) -> String:
	var ledger: Ledger=faction.ledger
	if not enabled:
		return "Policies off."
	if risk.is_active():
		return "Suspended during accepted challenge."
	if repair_kind!="off" and risk.gate_hp<100 and not can_repair(risk,ledger):
		return "Repair blocked by material keep level."
	return "Policies satisfied; nothing to do."

## Units currently carried by healthy workers (optionally one good).
func incoming(workers: Array,kind: String="") -> int:
	var count:=0
	for worker in workers:
		if worker.health_status=="healthy" and (kind.is_empty() or worker.cargo_kind==kind):
			count+=int(worker.cargo)
	return count

func producer(faction,workers: Array,kind: String) -> bool:
	for worker in workers:
		if worker.health_status!="healthy":
			continue
		if worker.cargo>0 and worker.cargo_kind==kind:
			return true
		if worker.requested_role==kind and int(faction.targets[kind])>int(faction.ledger.stock_snapshot()[kind]) and worker.state!="path blocked":
			return true
	return false

func progress(world) -> int:
	if goal=="gate":
		return world.risk.gate_hp
	if goal=="targets":
		var total:=0
		for kind in Ledger.RAW3:
			total+=mini(int(world.inventory.stock_snapshot()[kind]),int(world.faction.targets[kind]))
		return total
	return int(world.inventory.stock_snapshot().get(goal,0))

func objective(world) -> int:
	if goal=="gate":
		return 100
	if goal=="targets":
		var total:=0
		for kind in Ledger.RAW3:
			total+=int(world.faction.targets[kind])
		return total
	return goal_amount

func blocked(world) -> String:
	var ledger: Ledger=world.inventory
	var faction=world.faction
	if progress(world)>=objective(world):
		return ""
	if goal=="gate":
		if not enabled or repair_kind=="off":
			return "Decision needed: select automatic repair or repair manually."
		if not can_repair(world.risk,ledger) and not producer(faction,world.recruits,repair_kind):
			return "Repair materials unavailable under current policies."
		return ""
	if goal=="targets" and objective(world)>ledger.storage_capacity:
		return "Combined targets exceed shared storage."
	if ledger.free_storage()==0:
		return "Storage full; free space by cache or construction."
	var wanted: Array=Ledger.RAW3 if goal=="targets" else [goal]
	for kind in wanted:
		var desired: int=int(faction.targets[kind]) if goal=="targets" else goal_amount
		if int(ledger.stock_snapshot()[kind])>=desired:
			continue
		if not producer(faction,world.recruits,kind):
			return "No available production for "+kind+"."
	return ""

func start(world,kind: String,amount: int) -> bool:
	if not GOALS.has(kind):
		stop_reason="Choose a valid objective."
		return false
	if kind in Ledger.KINDS and (amount<1 or amount>world.inventory.storage_capacity):
		stop_reason="Stock goal must fit storage."
		return false
	reset_run()
	goal=kind
	goal_amount=amount
	best_progress=progress(world)
	if best_progress>=objective(world):
		reset_run("Objective already reached.")
		return false
	var reason:=blocked(world)
	if not reason.is_empty():
		reset_run(reason)
		return false
	speed=4
	return true

func advance(world,delta: float) -> String:
	if goal.is_empty():
		return ""
	run_elapsed+=delta
	var current:=progress(world)
	if current>=objective(world):
		return "Objective reached."
	if current>best_progress:
		best_progress=current
		stall_elapsed=0.0
	else:
		stall_elapsed+=delta
	if run_elapsed>=LIMIT_SECONDS:
		return "120 simulation-second limit reached."
	var reason:=blocked(world)
	if not reason.is_empty():
		return reason
	if stall_elapsed>=STALL_SECONDS:
		return "No objective progress for 45 simulation seconds."
	return ""
