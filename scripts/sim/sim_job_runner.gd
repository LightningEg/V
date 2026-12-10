extends RefCounted
const Roles = preload("res://scripts/core/roles.gd")
## Runs transporters and operators (and generalists doing transport). Decision order for
## these roles: pick a job from the board, walk, pick up / deliver / operate, repeat.
## Transporters carry one good per trip; operators never fetch inputs; nobody drops cargo.
const Ledger = preload("res://scripts/core/slice_inventory.gd")
const Settlement = preload("res://scripts/systems/settlement.gd")
const RUNNER_STATES := ["waiting", "to_source", "to_dest", "to_station", "operating", "to_site", "building"]
const ARRIVED := 0.35

## True when this worker should be driven by the runner instead of the gatherer machine.
static func active(w) -> bool:
	if w.health_status == "healthy" and w.state == "to_dest" and w.cargo > 0 and not w.job.is_empty():
		return true # finishing a delivery, even if a new role is already requested
	return w.health_status == "healthy" and w.work_kind() in ["transporter", "operator", "builder"] and w.requested_role == w.role and w.state in RUNNER_STATES

static func step(w, sim, delta: float) -> void:
	if delta <= 0.0:
		return
	if w.settlement != null and w.route_revision != w.settlement.revision and w.state in ["to_source", "to_dest", "to_station", "to_site"]:
		w.route_revision = w.settlement.revision
		var target := _target(w, sim)
		w.route.assign(w.settlement.worker_path(w.position, target) if target != Vector3.INF else [])
	match w.state:
		"waiting":
			_take_work(w, sim)
		"to_source":
			if w._travel(delta):
				_pickup(w, sim)
		"to_dest":
			if w._travel(delta):
				_deliver(w, sim)
		"to_station":
			if w._travel(delta):
				w.state = "operating"
		"to_site":
			if w._travel(delta):
				w.state = "building"
		"building":
			var site_id: String = w.job.get("site", "")
			# Leave when the site is gone/finished or the next work step lacks materials: pick better work.
			if not sim.sites.has(site_id) or not sim.sites[site_id].materials_allow_next_unit():
				w.job = {}
				w.state = "waiting"
		"operating":
			if not sim.stations.has(w.job.get("station", "")):
				w.job = {}
				w.state = "waiting"
			elif w.role in w.TASK_ROLES and w.workplace == "" and int(sim.clock.ticks) % 10 == 0:
				# A Maker leaves a station at once for a site that can take work (sites come first), and
				# leaves one that cannot work (no inputs / output full) for any carry job.
				var here = sim.stations[w.job["station"]]
				if sim.job_board.best_build_site(w) != "" or (not (here.has_inputs() and here.output_fits()) and not sim.job_board.best_transport_job(w).is_empty()):
					w.job = {}
					w.task = ""
					w._pick_task()

static func _target(w, sim) -> Vector3:
	match w.state:
		"to_source":
			return sim.job_board.point_of(w.job["from"])
		"to_dest":
			return sim.job_board.point_of(w.job["to"])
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

static func _take_work(w, sim) -> void:
	var board = sim.job_board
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
				w.state = "operating"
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
				w.state = "building"
		return
	var job: Dictionary = board.best_transport_job(w)
	if job.is_empty():
		if w.role in w.TASK_ROLES:
			w.task = ""
			w._pick_task()
		return
	w.job = job
	var source: Vector3 = board.point_of(job["from"])
	if Vector3(w.position.x - source.x, 0.0, w.position.z - source.z).length() <= ARRIVED:
		_pickup(w, sim)
	else:
		_go(w, source, "to_source")
		if w.route.is_empty():
			_pickup(w, sim)

static func _pickup(w, sim) -> void:
	var job: Dictionary = w.job
	var good: String = job["good"]
	var trade_sale: bool = job["to"]["type"] == "village"
	var trade_buy: bool = job["from"]["type"] == "village"
	if trade_sale or trade_buy:
		# A sale from home goes to the stop it names; a buy (or a hop to the next stop) starts at the village it leaves.
		var village: String = job["from"]["id"] if trade_buy else job["to"]["id"]
		var side := "buy" if trade_buy else "sell"
		if not _route_allows(w, sim, village, side, good) or not _at_endpoint(w, sim, job["from"]):
			w.job = {}
			w.state = "waiting"
			return
	var room: int = w.cap - w.cargo
	var amount := mini(int(job["qty"]), room)
	if trade_sale and not trade_buy:
		amount = mini(amount, int(sim.inventory.stock_snapshot()[good]) - sim.neighbors.slot_limit(w, str(job["to"]["id"]), "sell", good))
	elif trade_buy:
		amount = mini(amount, sim.neighbors.slot_limit(w, str(job["from"]["id"]), "buy", good) - int(sim.inventory.stock_snapshot()[good]))
	var got := 0
	match str(job["from"]["type"]):
		"holder":
			if str(job["to"]["type"]) == "site":
				# Reserved goods: only for this site, counted against its reservation.
				got = sim.inventory.take_reserved(job["from"]["id"], good, amount, job["to"]["id"]) if sim.sites.has(job["to"]["id"]) else 0
			else:
				got = sim.inventory.take_from_holder(job["from"]["id"], good, amount)
		"station":
			got = sim.stations[job["from"]["id"]].take_output(good, amount) if sim.stations.has(job["from"]["id"]) else 0
		"village":
			# Phase C: a trade hauler buys into its own pack with the town's coins.
			got = sim.neighbors.worker_buy(job["from"]["id"], w.recruit_id, good, amount)
	if got <= 0:
		w.job = {}
		w.state = "waiting"
		return
	w.cargo = got
	w.cargo_kind = good
	w.job["qty"] = got
	var dest: Vector3 = sim.job_board.point_of(job["to"])
	_go(w, dest, "to_dest")
	if w.route.is_empty():
		_deliver(w, sim)

static func _route_allows(w, sim, village: String, side: String, good: String) -> bool:
	return Roles.job_of(w.requested_role) == "trader" and sim.neighbors.slot_limit(w, village, side, good) >= 0 and sim.neighbors.opened(village) and sim.neighbors.trade_slots() > 0

static func _at_endpoint(w, sim, endpoint: Dictionary) -> bool:
	var target: Vector3 = sim.job_board.point_of(endpoint)
	return Vector2(w.position.x - target.x, w.position.z - target.z).length() <= ARRIVED

static func _deliver(w, sim) -> void:
	var job: Dictionary = w.job
	var good: String = job["good"]
	var end: Dictionary = job["to"]
	if (end["type"] == "village" or job["from"]["type"] == "village") and not _at_endpoint(w, sim, end):
		w._begin_return()
		return
	match str(end["type"]):
		"station":
			if sim.stations.has(end["id"]):
				w.cargo -= sim.stations[end["id"]].accept_input(good, w.cargo)
		"site":
			if sim.sites.has(end["id"]):
				w.cargo -= sim.sites[end["id"]].accept(good, w.cargo)
		"house":
			w.cargo -= sim.housing.accept(end["id"], good, w.cargo)
		"lamp":
			w.cargo -= sim.daynight.lamp_accept(end["id"], good, w.cargo)
		"gear":
			sim.strategy.add_gear(good, w.cargo)
			w.cargo = 0
		"holder":
			w.cargo -= sim.inventory.receive_worker(good, w.cargo, end["id"])
		"village":
			# Phase C: sell what they will take for coins; the rest comes home.
			if _route_allows(w, sim, end["id"], "sell", good):
				w.cargo -= sim.neighbors.worker_sell(end["id"], w.recruit_id, good, w.cargo)
		"locker":
			var moved := mini(w.cargo, sim.strategy.locker_capacity() - sim.strategy.ammo_locker)
			if moved > 0:
				sim.strategy.ammo_locker += moved
				w.cargo -= moved
	sim.housing.count_action(w, "transport")
	w.job = {}
	if w.cargo > 0:
		# Never drop goods: whatever did not fit goes to the nearest holder with room.
		w._begin_return()
		return
	w.cargo_kind = ""
	w.state = "waiting"
	if str(end["type"]) == "village" and sim.neighbors.stop_index(sim.neighbors.route_of(w.recruit_id), str(end["id"])) >= 0:
		# Already at the stop: buy now if the route wants something here, and carry it on (next stop, else home).
		var buy: Dictionary = sim.job_board.trade_buy_job(w, str(end["id"]))
		if not buy.is_empty():
			w.job = buy
			_pickup(w, sim)
			return
	if w.role in w.TASK_ROLES and w.requested_role == w.role:
		# Task roles choose again after every delivery (the most needed work may have changed).
		w.task = ""
		w._pick_task()
