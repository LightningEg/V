extends RefCounted
# P5: explicit opt-in policies. No clocks advance offline. All economic actions
# use the existing ledger / finite offers; no new currency or grant path.
const Ledger=preload("res://scripts/core/slice_inventory.gd")
const MODES=["off","buy","sell"]
const GOALS=["wood","scrap","food","gold","targets","gate"]
const LIMIT_SECONDS:=120.0
const STALL_SECONDS:=45.0
const POLICY_INTERVAL:=1.0
var enabled:=false
var modes: Dictionary={"wood":"off","scrap":"off","food":"off"}
var keep: Dictionary={"wood":20,"scrap":14,"food":8}
var gold_floor:=10
var spend_budget:=0
var repair_kind:="off"
var retreat_pressure:=0
var elapsed:=0.0
var actions:=0
var spent:=0
var earned:=0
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
	return {"enabled":enabled,"modes":modes.duplicate(),"keep":keep.duplicate(),"gold_floor":gold_floor,"spend_budget":spend_budget,"repair":repair_kind,"retreat":retreat_pressure,"elapsed":elapsed,"actions":actions,"spent":spent,"earned":earned,"result":last_result}

func restore(data: Dictionary,ledger: Ledger) -> bool:
	if not data.get("enabled") is bool or not data.get("modes") is Dictionary or not data.get("keep") is Dictionary or data["modes"].size()!=3 or data["keep"].size()!=3:
		return false
	for kind in Ledger.KINDS:
		if not data["modes"].get(kind) in MODES or not _integer(data["keep"].get(kind),0,ledger.storage_capacity):
			return false
	for key in ["gold_floor","spend_budget"]:
		if not _integer(data.get(key),0,ledger.treasury_capacity):
			return false
	for key in ["actions","spent","earned"]:
		if not _integer(data.get(key),0,1000000000):
			return false
	var clock: Variant=data.get("elapsed")
	if not (clock is float or clock is int) or not is_finite(float(clock)) or float(clock)<0.0 or float(clock)>=POLICY_INTERVAL:
		return false
	if not data.get("repair") in ["off","wood","scrap"] or not data.get("retreat") in [0,2,4,6] or not data.get("retreat") is int or not data.get("result") is String or data["result"].length()>300:
		return false
	enabled=data["enabled"]
	modes=data["modes"].duplicate()
	keep=data["keep"].duplicate()
	gold_floor=data["gold_floor"]
	spend_budget=data["spend_budget"]
	repair_kind=data["repair"]
	retreat_pressure=data["retreat"]
	elapsed=float(clock)
	actions=data["actions"]
	spent=data["spent"]
	earned=data["earned"]
	last_result=data["result"]
	reset_run()
	return true

func _integer(value: Variant,lo: int,hi: int) -> bool:
	return value is int and value>=lo and value<=hi

func clamp_limits(ledger: Ledger) -> void:
	for kind in Ledger.KINDS:
		keep[kind]=clampi(int(keep[kind]),0,ledger.storage_capacity)
	gold_floor=clampi(gold_floor,0,ledger.treasury_capacity)
	spend_budget=clampi(spend_budget,0,ledger.treasury_capacity)

func reset_run(reason: String="") -> void:
	speed=1
	goal=""
	goal_amount=0
	run_elapsed=0.0
	stall_elapsed=0.0
	best_progress=-1
	stop_reason=reason

func effective_keep(ledger: Ledger,kind: String) -> int:
	return maxi(int(keep[kind]),int(ledger.reserves.get(kind,0)))

func incoming(workers: Array,kind: String="") -> int:
	var count:=0
	for worker in workers:
		if worker.health_status=="healthy" and (kind.is_empty() or worker.cargo_kind==kind):
			count+=int(worker.cargo)
	return count

func buy_quantity(faction,workers: Array,kind: String) -> int:
	var ledger: Ledger=faction.ledger
	var rate: int=faction.price(kind,"buy")
	if not enabled or modes[kind]!="buy" or rate<=0:
		return 0
	var missing:=maxi(0,effective_keep(ledger,kind)-int(ledger.stock_snapshot()[kind])-incoming(workers,kind))
	var money:=mini(spend_budget,maxi(0,ledger.gold()-gold_floor))
	# Keep a backpack of headroom and count already carried worker cargo.
	var room:=maxi(0,ledger.free_storage()-ledger.cargo_capacity-incoming(workers))
	return mini(missing,mini(int(faction.buy_left[kind]),mini(room,floori(float(money)/rate))))

func sell_quantity(faction,kind: String) -> int:
	var ledger: Ledger=faction.ledger
	var rate: int=faction.price(kind,"sell")
	if not enabled or modes[kind]!="sell" or rate<=0:
		return 0
	var excess:=maxi(0,int(ledger.stock_snapshot()[kind])-effective_keep(ledger,kind))
	return mini(excess,mini(int(faction.sell_left[kind]),floori(float(ledger.treasury_capacity-ledger.gold())/rate)))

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
	# One action per cadence. Repair takes priority, then sales, then purchases.
	# A resource has exactly one trade mode, so no buy/sell oscillation.
	var ledger: Ledger=faction.ledger
	if can_repair(risk,ledger) and risk.repair(ledger,repair_kind):
		actions+=1
		last_result="Auto: "+risk.last_result
		return true
	for kind in Ledger.KINDS:
		var qty:=sell_quantity(faction,kind)
		if qty>0 and faction.trade(kind,"sell",qty):
			earned+=qty*faction.price(kind,"sell")
			actions+=1
			last_result="Auto: "+faction.last_result
			return true
	for kind in Ledger.KINDS:
		var qty:=buy_quantity(faction,workers,kind)
		if qty>0 and faction.trade(kind,"buy",qty):
			var cost: int=qty*faction.price(kind,"buy")
			spend_budget-=cost
			spent+=cost
			actions+=1
			last_result="Auto: "+faction.last_result
			return true
	last_result=diagnostic(faction,risk,workers)
	return false

func diagnostic(faction,risk,workers: Array) -> String:
	var ledger: Ledger=faction.ledger
	if not enabled:
		return "Policies off."
	if risk.is_active():
		return "Suspended during accepted challenge."
	if repair_kind!="off" and risk.gate_hp<100 and not can_repair(risk,ledger):
		return "Repair blocked by material keep level."
	for kind in Ledger.KINDS:
		if modes[kind]=="sell" and int(ledger.stock_snapshot()[kind])>effective_keep(ledger,kind):
			if int(faction.sell_left[kind])==0:
				return "Sell offer exhausted: "+kind
			if sell_quantity(faction,kind)==0:
				return "Treasury has insufficient room for sale."
		if modes[kind]=="buy" and int(ledger.stock_snapshot()[kind])+incoming(workers,kind)<effective_keep(ledger,kind):
			if int(faction.buy_left[kind])==0:
				return "Buy offer exhausted: "+kind
			if mini(spend_budget,maxi(0,ledger.gold()-gold_floor))<faction.price(kind,"buy"):
				return "Purchase budget or gold floor reached."
			if ledger.free_storage()-ledger.cargo_capacity-incoming(workers)<=0:
				return "Storage headroom reserved for deliveries."
	return "Policies satisfied; no eligible transaction."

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
	if goal=="gold":
		return world.inventory.gold()
	if goal=="gate":
		return world.risk.gate_hp
	if goal=="targets":
		var total:=0
		for kind in Ledger.KINDS:
			total+=mini(int(world.inventory.stock_snapshot()[kind]),int(world.faction.targets[kind]))
		return total
	return int(world.inventory.stock_snapshot().get(goal,0))

func objective(world) -> int:
	if goal=="gate":
		return 100
	if goal=="targets":
		var total:=0
		for kind in Ledger.KINDS:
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
		if not can_repair(world.risk,ledger) and not producer(faction,world.recruits,repair_kind) and buy_quantity(faction,world.recruits,repair_kind)==0:
			return "Repair materials unavailable under current policies."
		return ""
	if goal=="gold":
		var potential:=ledger.gold()
		for kind in Ledger.KINDS:
			if enabled and modes[kind]=="sell":
				var surplus:=maxi(0,int(ledger.stock_snapshot()[kind])+incoming(world.recruits,kind)-effective_keep(ledger,kind))
				var repeat_production:=producer(faction,world.recruits,kind) and int(faction.targets[kind])>effective_keep(ledger,kind)
				var units:=int(faction.sell_left[kind]) if repeat_production else mini(surplus,int(faction.sell_left[kind]))
				potential+=units*faction.price(kind,"sell")
		if potential<objective(world):
			return "Finite sell offers or surplus production cannot reach goal."
		return ""
	if goal=="targets" and objective(world)>ledger.storage_capacity:
		return "Combined targets exceed shared storage."
	if ledger.free_storage()==0:
		return "Storage full; choose trade, cache or construction."
	var wanted: Array=Ledger.KINDS if goal=="targets" else [goal]
	for kind in wanted:
		var desired: int=int(faction.targets[kind]) if goal=="targets" else goal_amount
		if int(ledger.stock_snapshot()[kind])>=desired:
			continue
		if not producer(faction,world.recruits,kind) and buy_quantity(faction,world.recruits,kind)==0:
			return "No available production or purchase for "+kind+"."
	return ""

func start(world,kind: String,amount: int) -> bool:
	if not GOALS.has(kind):
		stop_reason="Choose a valid objective."
		return false
	if kind in Ledger.KINDS and (amount<1 or amount>world.inventory.storage_capacity):
		stop_reason="Stock goal must fit storage."
		return false
	if kind=="gold" and (amount<1 or amount>world.inventory.treasury_capacity):
		stop_reason="Gold goal must fit treasury."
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
