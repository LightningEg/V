extends RefCounted
## Headless worker: state machine, route, cargo and assignment. No Node access.
## Movement is kinematic along AStarGrid2D routes; the view only displays it.
const Ledger = preload("res://scripts/core/slice_inventory.gd")
const Settlement = preload("res://scripts/systems/settlement.gd")
const Roles = preload("res://scripts/core/roles.gd")
## Jobs that wait at their workplace for the job runner: Hauler and Trader.
const JOB_ROLES := ["hauler", "trader"]
const ALL_ROLES := Roles.ALL
## Jobs that choose a task by need: Unassigned (gather, carry or build by need), Gatherer (any raw good) and Maker (build + operate).
## Stage 2 (M5-04): a Guard on Home gathers like Unassigned (an order or a clearing walks it instead, sim_groups).
const TASK_ROLES := ["unassigned", "gatherer", "maker"]
var settlement: Settlement
## After a closed way: the tick to look for work again (not saved).
var look_again := 0
var position := Vector3.ZERO
var route_revision := -1
var production_target := -1
var target_policy: Dictionary = {}
var in_flight_by_kind: Dictionary = {}
var in_flight_other := 0
var work_factor := 1.0
var recruit_id := 0
var health_status := "healthy"
var requested_role := "unassigned"
var role := "unassigned"
## M1-07 (runtime only, not saved): the Camp this Gatherer works from ("" = none) and why they wait.
var camp_id := ""
var wait_reason := ""
## M1-09 (runtime only): seconds per activity this in-game day and in the last complete one:
## "working", "walking" and "waiting:<reason>".
var activity: Dictionary = {}
var activity_prev: Dictionary = {}
## M1-11 (runtime only): the gather trip in progress (round-trip seconds from leaving to depositing).
var trip_active := false
## M4-04 (runtime only): where a Trader is on its route ({} = at home). See sim_trader.gd.
var trade_leg: Dictionary = {}
var trip_kind := ""
var trip_elapsed := 0.0
var state := "idle"
var cargo_kind := ""
var cargo := 0
## Stage 1 fix A: units of the cargo that belong to the protected reserve or a site promise (a Hauler
## moving them between two holders, SlicedInventory.move_out). They may only go back into storage and a
## loss never destroys them; storing them settles the ledger's in-transit count (store_cargo).
var cargo_protected := 0
var cap := 8
var speed := 3.5
var interval := 1.0
var elapsed := 0.0
var home := Vector3.ZERO
var guard := Vector3.ZERO
## Beyond the valley on a trip (sim_trips): nobody sees them until they are back.
var away := false
## In a house or HQ while attackers are near (sim_combat).
var sheltered := false
var routes := {}
var route: Array[Vector3] = []
## Cumulative units gathered by this worker; used for conservation audits.
var produced := 0
## Tier of this person (survivors until houses grant more in M3): gates station operation.
var tier := "survivors"
## Highest tier earned in a supplied house (paused, not lost, when supplies run out).
var earned_tier := "survivors"
var house_id := ""
## Asleep (or walking to bed) because it is night and the workplace is not lit.
var sleeping := false
## A fixed transport route {good, from, to}: this transporter loops only on it (empty = open requests).
var route_def: Dictionary = {}
## A station this gatherer is carrying its load to instead of a warehouse (it asks for the good).
var drop_station := ""
## Pinned operator station ("" = automatic). A pinned person works only there (WO-07).
var workplace := ""
## Backpack size in use (8 by default; crafted packs raise it).
var pack := 8
## "Gather until storage has X" for this assignment (-1 = use the settlement target).
var gather_until := -1
var person_name := ""
var survivor_trait := ""
## Work actions per role category (gather, transport, operate, build) for the specialist rule.
var actions: Dictionary = {}
## Generalist: the job kind currently being done ("wood"/"scrap"/"food"/"transporter" or "").
var task := ""
## Phase 3: the resource node this gatherer is walking to or gathering at ("" = none).
var gather_node := ""
## Current transport/operate job (the reservation lives here; the board derives from it).
var job: Dictionary = {}
## Optional refs set by the sim: job board (task choice) and strategy (ammo locker).
var board: RefCounted
var strategy: RefCounted
## Facts only: seconds spent per activity.
var time_in := {"working": 0.0, "walking_loaded": 0.0, "walking_empty": 0.0, "waiting": 0.0, "idle": 0.0}

## The activity this worker is performing now (generalists switch between tasks).
func work_kind() -> String:
	if role in JOB_ROLES:
		return "transporter"
	return task if role in TASK_ROLES else role

func configure(id: int, settings: Dictionary) -> void:
	recruit_id = id
	cap = int(settings["cargo"])
	speed = float(settings["speed"])
	interval = float(settings["work_seconds"])
	# Small lane offsets give each recruit a distinct visible approach.
	var lane := float(id % 3 - 1) * 0.32
	home = Vector3(-1.2 + float(id % 3) * 1.2, 0, 4.6 + float(id / 3) * 0.5)
	guard = Vector3(3.0 + float(id % 3) * 0.65, 0, -5.8)
	position = home
	routes = {
		"wood": [Vector3(-6,0,3.3+lane),Vector3(-9.65,0,3.3+lane)],
		"scrap": [Vector3(2.7,0,1.4+lane),Vector3(7,0,1.4+lane),Vector3(11.35,0,0.5+lane)],
		"food": [Vector3(-6,0,3+lane),Vector3(-6,0,-4.7+lane),Vector3(-9.65,0,-4.7+lane)],
		"guard": [Vector3(2.9,0,1.3+lane),Vector3(2.9,0,-5.8),guard]
	}

func request_role(value: String) -> void:
	value = Roles.canonical(value)
	if health_status!="healthy" or not ALL_ROLES.has(value):
		return
	requested_role = value
	if value != "gatherer":
		camp_id = ""
		wait_reason = ""
	if requested_role == role:
		return
	if state == "to_dest" and cargo > 0 and not job.is_empty():
		# A carrier mid-delivery finishes the trip first: goods taken against a site's reservation
		# must arrive there, or the site would wait for them forever. The new role starts after.
		return
	if (state in ["idle", "waiting", "going_home"] and job.is_empty()) or position.distance_to(home) <= 0.15:
		if cargo == 0:
			_start_role()
		else:
			_begin_return()
	else:
		# Preserve old role and cargo until physical return and deposit.
		_begin_return()

func _start_role() -> void:
	trip_active = false
	trade_leg = {}
	if _fields() != null:
		_fields().release(recruit_id)
	gather_node = ""
	role = requested_role
	elapsed = 0.0
	route.clear()
	job = {}
	task = ""
	if role in JOB_ROLES:
		# Transporters and operators wait at their workplace until the job runner gives them work.
		state = "waiting"
		return
	if role in TASK_ROLES:
		_pick_task()
		return
	_head_out(role)

## Walk toward the work site of a gather/guard kind (or wait if its target is already met).
func _head_out(kind: String) -> void:
	if Roles.DIRECTED.has(role) and int(target_policy.get(kind,production_target))==0:
		state="target met"
		return
	if kind in ["wood","scrap","food"] and _fields() != null:
		# Claim the nearest live node this worker can actually walk to (a few tries: a tree boxed in
		# by buildings is skipped instead of looping on "path blocked").
		var skip := {}
		for attempt in range(4):
			var ring: Dictionary = board.ring_of(self) if board != null and board.sim() != null and attempt < 3 else {}
			gather_node = _fields().claim(kind, position, recruit_id, INF, skip, ring.get("center", Vector3.INF), ring.get("radius", INF))
			if gather_node == "" and not ring.is_empty() and camp_id == "": # nothing left on the land they live on
				gather_node = _fields().claim(kind, position, recruit_id, INF, skip)
			if gather_node == "":
				state = "target met"
				_take_another(kind)
				return
			if settlement == null:
				break
			route = settlement.worker_path(position, _work_point(kind))
			if not route.is_empty():
				state = "outbound"
				trip_active = true
				trip_kind = kind
				trip_elapsed = 0.0
				return
			skip[gather_node] = true
		_fields().release(recruit_id)
		gather_node = ""
		state = "path blocked"
		_take_another(kind)
		return
	if settlement != null:
		route = settlement.worker_path(position,_work_point(kind))
		state = "outbound" if not route.is_empty() else "path blocked"
	else:
		route.assign(routes[kind])
		state = "outbound"

## Nothing of this can be walked to: something else may be open.
func _take_another(kind: String) -> void:
	if role in TASK_ROLES and barred == "":
		barred = kind
		_pick_task()
		barred = ""

## Generalist: ask the job board for the highest-priority available job (gather or transport).
var barred := "" # the raw good that could not be reached, while it picks another one
func _pick_task() -> void:
	if board != null and barred == "" and board.busy():
		# Many have looked for work in this step already: this one looks in one of the next ones.
		task = ""
		state = "waiting"
		return
	if board == null:
		task = ""
	elif role == "gatherer":
		board.camp_for(self)
		task = board.gatherer_choice(self)
	elif role == "maker":
		task = board.maker_choice(self)
	else:
		task = board.unassigned_choice(self)
	if task == "" or task == "transporter" or task == "builder" or task == "operator":
		state = "waiting"
		if task == "":
			go_wait()
		return
	_head_out(task)

## Nothing to do: off to one's own place to wait (sim_rest), out of the way of doors and stores.
func go_wait() -> void:
	if cargo > 0 or settlement == null or position.distance_to(home) <= 0.2:
		return
	var walk := settlement.worker_path(position, home)
	if not walk.is_empty():
		route = walk
		route_revision = settlement.revision
		state = "going_home"

## The sim's resource nodes (null in a bare test worker without a board).
## Is a skill there that changes how people gather?
func _knows(effect: String) -> bool:
	return board != null and board.sim() != null and board.sim().skills.has(effect)

func _fields():
	return board.sim().fields if board != null and board.sim() != null else null

## Where this worker works for a kind: its claimed node for gathering, else the role destination.
func _work_point(kind: String) -> Vector3:
	if kind in ["wood","scrap","food"] and _fields() != null and gather_node != "" and _fields().nodes.has(gather_node):
		return _fields().stand_point(gather_node)
	return settlement.destination(kind,position)

## Storage is full and this load cannot be stored: if a building site still lacks this good, carry the
## load there (the site takes it like the hero's backpack: SimHeroWork.serve_stations), so a full town
## can still build its way out. Nothing is dropped; the site's reservation shrinks by what it accepts.
func _carry_to_site() -> bool:
	if cargo <= 0 or cargo_protected > 0 or cargo_kind == "ammo" or board == null or settlement == null:
		return false
	var world = board.sim()
	if world == null:
		return false
	var best := ""
	var best_distance := INF
	var best_qty := 0
	for sid in world.site_ids():
		var site = world.sites[sid]
		if not site.needs.has(cargo_kind):
			continue
		var open: int = site.missing(cargo_kind) - board.in_transit_to(cargo_kind, "site", sid)
		var distance := Vector3(position.x - site.point.x, 0.0, position.z - site.point.z).length()
		if open > 0 and distance < best_distance:
			best = sid
			best_distance = distance
			best_qty = mini(cargo, open)
	if best == "":
		return false
	var walk: Array[Vector3] = settlement.worker_path(position, world.sites[best].point)
	if walk.is_empty() and best_distance > 0.35:
		return false
	job = {"type": "transport", "id": "own:%d:%s" % [recruit_id, best], "good": cargo_kind, "qty": best_qty,
		"from": {"type": "holder", "id": settlement.holder_id_at(position) if settlement.holder_id_at(position) != "" else Ledger.HQ_ID}, "to": {"type": "site", "id": best},
		"category": "build", "own_cargo": true}
	route = walk
	route_revision = settlement.revision
	state = "to_dest"
	return true

func _begin_return() -> void:
	trade_leg = {} # another job ends a Trader's trip; an order must not wait for its load
	if gather_node != "" and _fields() != null:
		_fields().release(recruit_id)
	gather_node = ""
	if state in ["returning","blocked"]:
		return
	job = {}
	route.clear()
	drop_station = ""
	if cargo == 0:
		trip_active = false
	if cargo > 0 and cargo_protected <= 0 and board != null and settlement != null and camp_id != "" and board.camp_ring(camp_id).has("door"):
		# M1-07: a Camp Gatherer brings the load to the Camp's own store, nowhere else.
		var to_camp := settlement.worker_path(position, board.camp_ring(camp_id)["door"])
		if not to_camp.is_empty():
			route = to_camp
			state = "returning"
			elapsed = 0.0
			return
	if cargo > 0 and cargo_protected <= 0 and board != null and settlement != null:
		# A station that asks for this good wins over a warehouse (owner: smarter by distance later).
		# Protected cargo (reserve / site goods) only ever goes back into storage.
		var wanted: String = board.station_dropoff(self)
		if wanted != "":
			var there: Vector3 = board.station_point(wanted)
			var walk := settlement.worker_path(position, there)
			if not walk.is_empty():
				drop_station = wanted
				route = walk
				state = "returning"
				elapsed = 0.0
				return
	if settlement != null:
		route = settlement.deposit_route(position,cargo_kind) if cargo>0 else settlement.worker_path(position,home)
		state = "returning" if not route.is_empty() else "path blocked"
		elapsed=0.0
		return
	# Find closest safe waypoint on old route and retrace to HQ.
	var old: Array = routes.get(role,[])
	var nearest := -1
	var distance := INF
	for i in range(old.size()):
		var d: float = position.distance_to(old[i])
		if d < distance:
			nearest = i
			distance = d
	for i in range(nearest,-1,-1):
		route.append(old[i])
	route.append(home)
	state = "returning"
	elapsed = 0.0

## Who found nothing to do looks again a moment later. A handful of people do so every step; the bigger the town, the
## more they take turns, down to twice a second each.
const LOOK_EVERY := 5
func looks_now(every: int = 0) -> bool:
	if board == null or board.sim() == null:
		return true
	if every == 0:
		every = mini(1 + board.sim().workers.size() / 10, LOOK_EVERY)
	return (board.sim().clock.ticks + recruit_id) % every == 0

func _work_waits() -> bool:
	match role:
		"unassigned":
			return board.unassigned_choice(self) != ""
		"gatherer":
			return board.gatherer_choice(self) != ""
		"maker":
			return board.maker_choice(self) != ""
	return not board.best_transport_job(self).is_empty()

func _travel(delta: float) -> bool:
	var remaining := speed * delta
	while not route.is_empty() and remaining > 0.00001:
		var distance := position.distance_to(route[0])
		if distance <= remaining:
			position = route.pop_front()
			remaining -= distance
		else:
			position = position.move_toward(route[0],remaining)
			remaining = 0.0
	return route.is_empty()

func _way_holds(seen: int) -> bool:
	match state:
		"outbound", "guarding":
			return settlement.way_holds(position, route, _work_point(work_kind()), seen)
		"going_home":
			return settlement.way_holds(position, route, home, seen)
		"returning":
			if cargo == 0:
				return settlement.way_holds(position, route, home, seen)
			return drop_station == "" and not route.is_empty() and settlement.is_dropoff(route.back()) and settlement.way_holds(position, route, route.back(), seen)
	return false

func step(delta: float, ledger: Ledger) -> void:
	if delta <= 0.0 or health_status!="healthy":
		return
	if trip_active:
		trip_elapsed += delta
	if settlement != null and route_revision != settlement.revision:
		var seen:=route_revision
		route_revision=settlement.revision
		if _way_holds(seen):
			pass # nothing stands in the way: walk on
		elif state=="outbound" or state=="guarding":
			route=settlement.worker_path(position,_work_point(work_kind()))
			state="outbound" if not route.is_empty() else "path blocked"
		elif state=="going_home":
			route=settlement.worker_path(position,home)
			state="going_home" if not route.is_empty() else "path blocked"
		elif state=="blocked" and cargo>0 and not settlement.is_dropoff(position):
			route=settlement.deposit_route(position,cargo_kind)
			state="returning" if not route.is_empty() else "path blocked"
		elif state=="returning":
			route=settlement.deposit_route(position,cargo_kind) if cargo>0 else settlement.worker_path(position,home)
			state="returning" if not route.is_empty() else "path blocked"
		elif state=="path blocked":
			if cargo>0:
				_begin_return()
			else:
				_start_role()
	if state in ["outbound", "gathering"] and role == "unassigned" and requested_role == role and board != null and settlement != null and not board.sim().sites.is_empty() and (board.sim().clock.ticks + recruit_id) % 10 == 0 and board.site_calls(self):
		# A building site has work: gathering can wait.
		if cargo > 0:
			_begin_return()
		else:
			_start_role()
		return
	if state == "idle":
		if requested_role != role or role in TASK_ROLES:
			_start_role()
	elif state=="waiting":
		if role in TASK_ROLES and requested_role == role:
			# Whoever found nothing waits at their own place; anybody else was only sent to the back of the queue.
			if looks_now() or position.distance_to(home) > 0.2:
				_pick_task()
		elif requested_role != role:
			_start_role()
	elif state=="path blocked":
		# Another job may be reachable; and now and then the way is looked for again.
		if cargo == 0 and (requested_role != role or (board != null and board.sim() != null and (board.sim().clock.ticks + recruit_id) % 50 == 0)):
			_start_role()
	elif state=="target met":
		if requested_role!=role:
			_start_role()
		elif looks_now() and needs_production(ledger):
			_start_role()
		elif role in TASK_ROLES and board != null and board.sim() != null and (board.sim().clock.ticks + recruit_id) % 20 == 0:
			_pick_task() # its field is bare: something else may be open
	elif state == "outbound":
		if work_kind() in ["wood","scrap","food"] and not needs_production(ledger):
			_begin_return()
		elif _travel(delta):
			state = "gathering"
			elapsed = 0.0
			if cargo == 0 and work_kind() in ["wood", "scrap", "food"] and _knows("d_full"): # picked up on the way out
				cargo_kind = work_kind()
				cargo = mini(cap / 4, cap - 1)
				produced += cargo
	elif state == "gathering":
		if requested_role != role:
			_begin_return()
		elif not needs_production(ledger):
			_begin_return()
		else:
			elapsed += delta
			var cadence:=interval*work_factor
			while elapsed >= cadence and cargo < cap and needs_production(ledger):
				elapsed -= cadence
				cargo_kind = work_kind()
				if _fields() != null:
					var spares: bool = produced % 4 == 3 and _fields().units_of(gather_node) > 0 and _knows("x_spare") # it stays where it grows
					if not spares and _fields().take_node(gather_node, 1) < 1:
						break
				cargo += 1
				produced += 1
			if cargo >= cap or not needs_production(ledger):
				_begin_return()
			elif _fields() != null and _fields().units_of(gather_node) <= 0:
				# This tree or pile is used up: walk on to the next one nearby, else carry the load home.
				var next: String = _fields().claim(work_kind(), position, recruit_id, float(_fields().cfg.get("roam", 9.0)))
				var walk: Array[Vector3] = []
				if next != "" and settlement != null:
					walk = settlement.worker_path(position, _fields().stand_point(next))
				if next != "" and not walk.is_empty():
					gather_node = next
					route = walk
					state = "outbound"
				elif cargo > 0:
					_begin_return()
				else:
					gather_node = ""
					_start_role()
	elif state=="going_home":
		# On the way there they already look for work, twice a second.
		if board != null and board.sim() != null and looks_now(LOOK_EVERY) and not board.busy() and _work_waits():
			_start_role()
		elif not (role in JOB_ROLES or role in TASK_ROLES) or task != "" or requested_role != role:
			_start_role()
		elif _travel(delta):
			state = "waiting"
	elif state == "returning":
		if _travel(delta):
			state = "blocked"
	elif state == "blocked":
		if drop_station != "":
			var sid := drop_station
			drop_station = ""
			if board != null:
				board.deliver_gathered(self, sid)
		if cargo > 0:
			if settlement!=null and not settlement.is_dropoff(position):
				route=settlement.deposit_route(position,cargo_kind)
				state="returning" if not route.is_empty() else "path blocked"
				return
			var here:=settlement.holder_id_at(position) if settlement!=null else ""
			if cargo_kind == "ammo":
				# Rounds are not stock: they go to the HQ ammo locker, and only there.
				if here != Ledger.HQ_ID and settlement != null:
					route = settlement.worker_path(position, Settlement.HQ)
					state = "returning" if not route.is_empty() else "path blocked"
					return
				var moved := mini(cargo, strategy.locker_capacity() - strategy.ammo_locker) if strategy != null else 0
				if moved > 0:
					strategy.ammo_locker += moved
					cargo -= moved
			else:
				store_cargo(ledger, ledger.receive_worker(cargo_kind,cargo,here))
		if cargo > 0:
			if cargo_kind == "ammo":
				return # locker full: keep the rounds until there is room
			if camp_id != "" and settlement != null and settlement.holder_id_at(position) == camp_id:
				# M1-07: the Camp store is full (no room in storage either); its Gatherer waits.
				wait_reason = "camp full"
				return
			# This holder is full: walk to the nearest one with room, else wait (cargo is never dropped).
			if settlement!=null and ledger.free_storage()>0:
				var alternative:=settlement.deposit_route_with_room(position,cargo_kind)
				if not alternative.is_empty():
					route=alternative
					state="returning"
					elapsed=0.0
					return
			_carry_to_site()
			return
		if trip_active and board != null and board.sim() != null:
			board.sim().facts.record_trip(trip_kind, trip_elapsed)
		trip_active = false
		cargo_kind = ""
		cargo_protected = 0
		wait_reason = ""
		if requested_role in ["wood","scrap","food"] and not needs_production(ledger,requested_role):
			# Wait at HQ without restarting useless trips. No artificial timer.
			role = requested_role
			if ledger.free_storage()>0:
				state="target met"
			return
		_start_role()
	elif state == "guarding" and requested_role != role:
		_begin_return()

## Units of the cargo were put into a holder: the protected part is stored first, so it leaves the
## ledger's in-transit count (SlicedInventory.settle_move). Returns the units stored.
func store_cargo(ledger: Ledger, stored: int) -> int:
	if stored <= 0:
		return 0
	cargo -= stored
	var settled := mini(stored, cargo_protected)
	if settled > 0:
		ledger.settle_move(cargo_kind, settled)
		cargo_protected -= settled
	return stored

func description() -> String:
	return "%s · %s · %d/%d" % [requested_role.capitalize(),state,cargo,cap]

func needs_production(ledger: Ledger,kind: String="") -> bool:
	var chosen:=work_kind() if kind.is_empty() else kind
	if not ["wood","scrap","food"].has(chosen):
		return false
	if ledger.free_storage()<=0:
		return false
	# An empty field is "target met" until it regrows (WO-06).
	if board!=null and board.sim()!=null and not board.sim().fields.has_any(chosen):
		return false
	if role in ["gatherer", "unassigned"]:
		return board == null or settlement == null or settlement.plans.is_empty() or board.gather_room() > 0
	var target:=int(target_policy.get(chosen,production_target))
	var other:=int(in_flight_by_kind.get(chosen,in_flight_other))
	var held:=cargo if cargo_kind==chosen else 0
	return target<0 or ledger.stock_of(chosen)+other+held<target

func casualty(status: String) -> void:
	health_status=status
	role="unassigned"
	requested_role="unassigned"
	route.clear()
	trade_leg={}
	elapsed=0.0
	state=status
	# Wounded cargo stays attached to its owner. Dead candidates must have no cargo.
	# Whoever is hurt lies where they fell, on ground they can walk away from. A dead one leaves the place: something may
	# be built there, and their place in the town is given to somebody else. A building may stand on the home spot by now.
	var spot:=home if status=="dead" else position
	position=spot if settlement==null else settlement.open_point_near(spot)

func recover_health() -> void:
	health_status="healthy"
	state="idle"
	requested_role="unassigned"
	role="unassigned"
	route.clear()
	route_revision=-1
	if cargo>0:
		_begin_return()
