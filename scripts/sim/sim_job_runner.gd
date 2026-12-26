extends RefCounted
const Roles = preload("res://scripts/core/roles.gd")
## Runs transporters and operators (and generalists doing transport). Decision order for
## these roles: pick a job from the board, walk, pick up / deliver / operate, repeat.
## Transporters carry one good per trip; operators never fetch inputs; nobody drops cargo.
const Ledger = preload("res://scripts/core/slice_inventory.gd")
const Settlement = preload("res://scripts/systems/settlement.gd")
const Trader = preload("res://scripts/sim/sim_trader.gd")
const RUNNER_STATES := ["waiting", "to_source", "to_dest", "to_station", "operating", "to_site", "building", "to_stop"]
const ARRIVED := 0.35

## True when this worker should be driven by the runner instead of the gatherer machine.
static func active(w) -> bool:
	if w.health_status == "healthy" and w.state == "to_dest" and w.cargo > 0 and not w.job.is_empty():
		return true # finishing a delivery, even if a new role is already requested
	return w.health_status == "healthy" and w.work_kind() in ["transporter", "operator", "builder"] and w.requested_role == w.role and w.state in RUNNER_STATES

static func step(w, sim, delta: float) -> void:
	if delta <= 0.0:
		return
	if w.settlement != null and w.route_revision != w.settlement.revision and w.state in ["to_source", "to_dest", "to_station", "to_site", "to_stop"]:
		var seen: int = w.route_revision
		w.route_revision = w.settlement.revision
		var target := _target(w, sim)
		if not w.settlement.way_holds(w.position, w.route, target, seen):
			w.route.assign(w.settlement.worker_path(w.position, target) if target != Vector3.INF else [])
	match w.state:
		"to_stop":
			Trader.step(w, sim, delta)
		"waiting":
			_take_work(w, sim)
		"to_source":
			if w._travel(delta) and _arrived(w, sim):
				_pickup(w, sim)
		"to_dest":
			if w._travel(delta) and _arrived(w, sim):
				_deliver(w, sim)
		"to_station":
			if w._travel(delta) and _arrived(w, sim):
				w.state = "operating"
		"to_site":
			if w._travel(delta) and _arrived(w, sim):
				w.state = "building"
		"building":
			var site_id: String = w.job.get("site", "")
			# Leave when the site is gone/finished or the next work step lacks materials: pick better work.
			if not sim.sites.has(site_id) or not sim.sites[site_id].materials_allow_next_unit() or not sim.sites[site_id].within_reach(w.position):
				w.job = {}
				w.state = "waiting"
		"operating":
			if not sim.stations.has(w.job.get("station", "")) or not sim.stations[w.job["station"]].within_reach(w.position):
				w.job = {}
				w.state = "waiting"
			elif w.role in w.TASK_ROLES and w.workplace == "" and (int(sim.clock.ticks) + w.recruit_id) % 10 == 0 and not sim.job_board.busy():
				# A Maker leaves a station at once for a site that can take work (sites come first, unless the
				# houses or the next plan wait for this station's product: SimJobBoard.urgent_station), and
				# leaves one that cannot work (no inputs / output full) for any carry job. Stage 1: it also
				# leaves a station whose product reached its stock limit, or whose product nothing uses while
				# a station with a needed product has a free spot (SimJobBoard.operator_should_leave), and somebody
				# has to bring a site its goods when there is no Hauler.
				var here = sim.stations[w.job["station"]]
				if (sim.job_board.best_build_site(w) != "" and (sim.job_board.site_stands_still(w) or not sim.job_board.urgent_station(here))) or (not sim.job_board.workable(here) and not sim.job_board.best_transport_job(w).is_empty()) or sim.job_board.operator_should_leave(w, here) or (w.role == "gatherer" and sim.job_board.gather_again(w)) or sim.job_board.site_forgotten(w):
					w.job = {}
					w.task = ""
					w._pick_task()

## A route can also end because a new building closed it. Work and goods only change hands on the spot: without
## this a Maker "worked" a machine from across the town, and a load could jump the rest of the way.
static func _arrived(w, sim) -> bool:
	var target := _target(w, sim)
	if w.settlement == null or target == Vector3.INF or Vector3(w.position.x - target.x, 0.0, w.position.z - target.z).length() <= ARRIVED:
		return true
	_no_way(w, sim)
	return false

## No way there now: give the job back, take a load to storage, and look again in a second.
static func _no_way(w, sim) -> void:
	w.job = {}
	w.route.clear()
	w.look_again = int(sim.clock.ticks) + 10
	w.state = "waiting"
	if w.cargo > 0:
		w._begin_return()

static func _target(w, sim) -> Vector3:
	match w.state:
		"to_source":
			return sim.job_board.point_of(w.job["from"])
		"to_dest":
			return sim.job_board.point_of(w.job["to"])
		"to_stop":
			return Trader.target(w)
		"to_station":
			var id: String = w.job.get("station", "")
			return sim.stations[id].point if sim.stations.has(id) else Vector3.INF
		"to_site":
			var site_id: String = w.job.get("site", "")
			return sim.sites[site_id].point if sim.sites.has(site_id) else Vector3.INF
	return Vector3.INF

static func _go(w, point: Vector3, state: String) -> void:
	w.route.assign(w.settlement.worker_path(w.position, point) if w.settlement != null else [])
	w.route_revision = w.settlement.revision if w.settlement != null else -1
	w.state = state

## The door of the machine or site somebody works at is on another side now: round to it.
static func follow_door(w, sim) -> void:
	var at := Vector3.INF
	if w.state == "operating" and sim.stations.has(w.job.get("station", "")):
		at = sim.stations[w.job["station"]].point
	elif w.state == "building" and sim.sites.has(w.job.get("site", "")):
		at = sim.sites[w.job["site"]].point
	if at.is_finite() and Vector3(w.position.x - at.x, 0.0, w.position.z - at.z).length() > ARRIVED:
		_go(w, at, "to_station" if w.state == "operating" else "to_site")

static func _take_work(w, sim) -> void:
	if int(sim.clock.ticks) < w.look_again:
		return
	var board = sim.job_board
	if Roles.job_of(w.requested_role) == "trader":
		if sim.dealer.takes(w) and w.cargo == 0 and not sim.dealer.plan(w):
			return
		Trader.start(w, sim)
		return
	# A Hauler who waits at his own place found nothing last time.
	if board.busy() or (w.role in w.JOB_ROLES and not w.looks_now() and w.position.distance_to(w.home) <= 0.2):
		return
	if w.work_kind() == "operator":
		var sid: String = board.best_operator_station(w)
		if sid.is_empty():
			if w.role in w.TASK_ROLES:
				w.task = ""
				w._pick_task()
			return
		w.job = {"type": "operate", "station": sid}
		var station = sim.stations[sid]
		if Vector3(w.position.x - station.point.x, 0.0, w.position.z - station.point.z).length() <= ARRIVED:
			w.state = "operating"
		else:
			_go(w, station.point, "to_station")
			if w.route.is_empty():
				_no_way(w, sim)
		return
	if w.work_kind() == "builder":
		var site_id: String = board.best_build_site(w)
		if site_id.is_empty():
			if w.role in w.TASK_ROLES:
				w.task = ""
				w._pick_task()
			return
		w.job = {"type": "build", "site": site_id}
		var site = sim.sites[site_id]
		if Vector3(w.position.x - site.point.x, 0.0, w.position.z - site.point.z).length() <= ARRIVED:
			w.state = "building"
		else:
			_go(w, site.point, "to_site")
			if w.route.is_empty():
				_no_way(w, sim)
		return
	var job: Dictionary = board.best_transport_job(w)
	if job.is_empty():
		if w.role in w.TASK_ROLES:
			w.task = ""
			w._pick_task()
		elif w.route_def.is_empty() and w.requested_role == w.role and w.looks_now():
			w.go_wait()
		return
	job = board.taken_by(w, job)
	w.job = job
	var source: Vector3 = board.point_of(job["from"])
	if Vector3(w.position.x - source.x, 0.0, w.position.z - source.z).length() <= ARRIVED:
		_pickup(w, sim)
	else:
		_go(w, source, "to_source")
		if w.route.is_empty():
			_no_way(w, sim)

static func _pickup(w, sim) -> void:
	var job: Dictionary = w.job
	var good: String = job["good"]
	var room: int = maxi(0, w.cap - w.cargo) # a load skill taken back mid-trip
	var amount := mini(sim.job_board._all_of(job), room)
	var got := 0
	var guarded := 0
	match str(job["from"]["type"]):
		"holder":
			if str(job["to"]["type"]) == "site":
				# Reserved goods: only for this site, counted against its reservation.
				got = sim.inventory.take_reserved(job["from"]["id"], good, amount, job["to"]["id"]) if sim.sites.has(job["to"]["id"]) else 0
			elif str(job["to"]["type"]) == "holder" and not w.route_def.has("good"):
				# Storage to storage (Camp stock, keep rules): the goods stay in stock, so no reserve limit.
				# The reserve / site-promised part stays on the ledger as protected goods in transit.
				var split: Dictionary = sim.inventory.move_out(job["from"]["id"], good, amount)
				got = int(split["moved"])
				guarded = int(split["protected"])
			else:
				got = sim.inventory.take_from_holder(job["from"]["id"], good, amount)
		"station":
			got = sim.stations[job["from"]["id"]].take_output(good, amount) if sim.stations.has(job["from"]["id"]) else 0
	if got <= 0:
		w.job = {}
		w.state = "waiting"
		return
	w.cargo = got
	w.cargo_kind = good
	w.cargo_protected = guarded
	_share_out(w.job, got)
	var dest: Vector3 = sim.job_board.point_of(job["to"])
	_go(w, dest, "to_dest")
	if w.route.is_empty() and _arrived(w, sim):
		_deliver(w, sim)

## Less was there than asked for: the first stop gets its part, the last ones go without.
static func _share_out(job: Dictionary, got: int) -> void:
	var stops: Array = job.get("more", [])
	job["qty"] = got if stops.is_empty() else mini(got, int(job["qty"]))
	var left: int = got - int(job["qty"])
	for part in stops:
		part["qty"] = mini(left, int(part["qty"]))
		left -= int(part["qty"])
	stops = stops.filter(func(part): return int(part["qty"]) > 0)
	if stops.is_empty():
		job.erase("more")
	else:
		job["more"] = stops

## On to the next one that waits for the rest of this load. False: that was the last.
static func _next_stop(w, sim) -> bool:
	var stops: Array = w.job.get("more", [])
	while not stops.is_empty():
		var next: Dictionary = stops.pop_front()
		if not sim.job_board.endpoint_exists(next["to"], false):
			continue
		var job: Dictionary = w.job.duplicate()
		job["to"] = next["to"]
		job["qty"] = w.cargo if stops.is_empty() else mini(w.cargo, int(next["qty"]))
		job["more"] = stops
		if stops.is_empty():
			job.erase("more")
		w.job = job
		_go(w, sim.job_board.point_of(job["to"]), "to_dest")
		if w.route.is_empty() and _arrived(w, sim):
			_deliver(w, sim)
		return true
	return false

static func _deliver(w, sim) -> void:
	var job: Dictionary = w.job
	var good: String = job["good"]
	var end: Dictionary = job["to"]
	match str(end["type"]):
		"station":
			if sim.stations.has(end["id"]):
				w.cargo -= sim.stations[end["id"]].accept_input(good, w.cargo)
		"site":
			if sim.sites.has(end["id"]):
				var accepted: int = sim.sites[end["id"]].accept(good, w.cargo)
				w.cargo -= accepted
				if bool(job.get("own_cargo", false)) and accepted > 0:
					# A stored-nowhere load (full storage) went straight in: it replaces reserved stock.
					sim.inventory.release_partial(end["id"], good, accepted)
		"house":
			w.cargo -= sim.housing.accept(end["id"], good, w.cargo)
		"lamp":
			w.cargo -= sim.daynight.lamp_accept(end["id"], good, w.cargo)
		"gear":
			sim.strategy.add_gear(good, w.cargo)
			w.cargo = 0
		"holder":
			w.store_cargo(sim.inventory, sim.inventory.receive_worker(good, w.cargo, end["id"]))
		"locker":
			var moved := mini(w.cargo, sim.strategy.locker_capacity() - sim.strategy.ammo_locker)
			if moved > 0:
				sim.strategy.ammo_locker += moved
				w.cargo -= moved
	sim.housing.count_action(w, "transport")
	if w.cargo > 0 and _next_stop(w, sim):
		return
	w.job = {}
	if w.cargo > 0:
		# Never drop goods: whatever did not fit goes to the nearest holder with room.
		w._begin_return()
		return
	w.cargo_kind = ""
	w.cargo_protected = 0
	w.state = "waiting"
	if w.role in w.TASK_ROLES and w.requested_role == w.role:
		# Task roles choose again after every delivery (the most needed work may have changed).
		w.task = ""
		w._pick_task()
