extends RefCounted
const Roles = preload("res://scripts/core/roles.gd")
## Stage 2 (one combat, M5-04): one Guards set. Every Guard belongs to group 1 and the town gives
## the whole set one order:
##   guard  - "Home": Guards gather like Unassigned (sim_worker); the default
##   follow - "Follow me": up to FOLLOW_MAX Guards walk with the hero (the rest stay Home)
## Patrol and escort keep their code paths but wait for a later release (LATER_ORDERS); a clearing
## (sim_clearing) can walk its chosen Guards to a nest instead, over the town's real routes.
## Guards never fight here: the only fight is a clearing, decided by preparation.
const Valley = preload("res://scripts/core/valley.gd")
const Rules = preload("res://scripts/core/slice_rules.gd")
const ORDERS := ["guard", "follow", "patrol", "escort"]
## Orders that wait for a later release (R2). Kept here so old code paths stay readable.
const LATER_ORDERS := ["patrol", "escort"]
## Up to this many Guards follow the hero; the rest stay Home.
const FOLLOW_MAX := 6
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
## Worker id -> group number (always 1 for every Guard).
var members: Dictionary = {}
## group -> {order, target}; only group 1 exists.
var orders: Dictionary = {}
## Transient walking state: worker id -> {goal: Vector3, timer: float, corner: int}
var _walk: Dictionary = {}

func configure(world) -> void:
	_world_ref = weakref(world)
	orders = {1: {"order": "guard", "target": ""}}

func groups() -> Array:
	return [1]

func order_of(_g: int = 1) -> String:
	return str(orders.get(1, {}).get("order", "guard"))

## The Guards set as the player sees it: "home" or "follow".
func guards_order() -> String:
	return "follow" if order_of() == "follow" else "home"

## Keep membership in step with the Guard job: every healthy Guard is in group 1.
func sync_members() -> void:
	var now := {}
	for w in sim.workers:
		if w.health_status == "healthy" and w.requested_role == "guard":
			now[w.recruit_id] = 1
	if now != members:
		members = now

## Healthy Guards by id, without those on a trip.
func guard_ids() -> Array:
	var out: Array = []
	for w in sim.workers:
		if w.health_status == "healthy" and w.requested_role == "guard" and not sim.trips.has(w.recruit_id):
			out.append(w.recruit_id)
	return out

## The Guards that follow the hero now (lowest ids first, at most FOLLOW_MAX; none on Home).
func followers() -> Array:
	if order_of() != "follow":
		return []
	var out: Array = []
	for id in guard_ids():
		if out.size() >= FOLLOW_MAX:
			break
		out.append(id)
	return out

## Is this worker walked by an order or a clearing (instead of gathering)?
func drives(w) -> bool:
	if sim.trips.has(w.recruit_id):
		return true
	if w.health_status != "healthy" or w.requested_role != "guard" or w.role != "guard":
		return false
	if sim.clearing != null and sim.clearing.drives(w):
		return true
	return followers().has(w.recruit_id)

func group_size(_g: int = 1) -> int:
	return guard_ids().size()

static func section_key(s: Vector2i) -> String:
	return "%d,%d" % [s.x, s.y]

static func parse_section(key: String) -> Vector2i:
	var parts := key.split(",")
	if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return Vector2i(99, 99)
	return Vector2i(int(parts[0]), int(parts[1]))

# --- commands -------------------------------------------------------------------------------
## {cmd:jobs, action:guards_order, value:"home"|"follow"}
func set_guards_order(value: String) -> Dictionary:
	match value:
		"home":
			return set_order(1, "guard")
		"follow":
			return set_order(1, "follow")
	return {"ok": false, "reason": "Guards: Home or Follow me."}

func order_problem(g: int, order: String, _target: String) -> String:
	if g != 1:
		return "No such group."
	if not ORDERS.has(order):
		return "Orders: Home, Follow me."
	if LATER_ORDERS.has(order):
		return "Patrols and escorts come in a later release."
	return ""

func set_order(g: int, order: String, target: String = "") -> Dictionary:
	var problem := order_problem(g, order, target)
	if problem != "":
		return {"ok": false, "reason": problem}
	var before := followers()
	orders[1] = {"order": order, "target": ""}
	var after := followers()
	for id in guard_ids():
		if before.has(id) != after.has(id):
			_restart(id)
	return {"ok": true, "reason": "Guards: %s." % describe()}

## A Guard leaves an order or a clearing: back to gathering (a load is put away first).
func _restart(id: int) -> void:
	_walk.erase(id)
	if id < 0 or id >= sim.workers.size():
		return
	var w = sim.workers[id]
	if w.health_status != "healthy" or w.role != "guard" or drives(w):
		return
	w.route.clear()
	if w.cargo > 0:
		w.state = "waiting"
		w._begin_return()
	else:
		w._start_role()

## Release a Guard that the clearing or the order no longer drives.
func release(id: int) -> void:
	_restart(id)

func describe(_g: int = 1) -> String:
	if order_of() == "follow":
		return "Follow me (up to %d; the rest stay home)" % FOLLOW_MAX
	return "Home (they gather)"

# --- walking --------------------------------------------------------------------------------
func _slot(w) -> Vector3:
	var k: int = maxi(0, followers().find(w.recruit_id))
	var angle := 2.4 + float(k) * 1.3
	return Vector3(cos(angle), 0.0, sin(angle)) * 1.6

## Where this Guard wants to be now (INF = stay put).
func goal(w) -> Vector3:
	if sim.trips.has(w.recruit_id):
		return sim.trips.goal(w)
	if sim.clearing != null and sim.clearing.drives(w):
		return sim.clearing.slot_for(w)
	if followers().has(w.recruit_id):
		return sim.hero.position + _slot(w)
	return Vector3.INF

func step(w, delta: float) -> void:
	w.state = "guarding"
	if w.gather_node != "" and sim.fields != null:
		sim.fields.release(w.recruit_id)
		w.gather_node = ""
	var target := goal(w)
	if target == Vector3.INF:
		return
	var clearing: bool = sim.clearing != null and sim.clearing.drives(w)
	var st: Dictionary = _walk.get(w.recruit_id, {"goal": Vector3.INF, "timer": 0.0, "corner": 0})
	st["timer"] = float(st.get("timer", 0.0)) - delta
	var close := Rules.planar_delta(w.position, target).length() <= (0.4 if clearing else 1.1)
	if close:
		w.route.clear()
	elif (w.route.is_empty() and float(st["timer"]) <= 0.0) or w.route_revision != w.settlement.revision or st.get("goal", Vector3.INF) == Vector3.INF or Rules.planar_delta(st["goal"], target).length() > 1.5:
		# A clearing may enter the calm nest's ring; everyone else keeps the workers' routes.
		var walk: Array[Vector3] = w.settlement.clearing_path(w.position, target) if clearing else w.settlement.worker_path(w.position, target)
		w.route.assign(walk)
		w.route_revision = w.settlement.revision
		st["goal"] = target
		st["timer"] = 1.0
	_walk[w.recruit_id] = st
	if not w.route.is_empty():
		w._travel(delta)

# --- save -----------------------------------------------------------------------------------
func snapshot() -> Dictionary:
	if sim != null:
		sync_members()
	return {"members": members.duplicate(), "orders": orders.duplicate(true)}

## Stage 2 (v30): one group (1) with order guard or follow. Older shapes are migrated before this.
static func valid_data(record: Variant, worker_count: int) -> bool:
	if not record is Dictionary or not record.get("members") is Dictionary or not record.get("orders") is Dictionary:
		return false
	for id in record["members"]:
		if not id is int or int(id) < 0 or int(id) >= worker_count or not record["members"][id] is int or int(record["members"][id]) != 1:
			return false
	if record["orders"].size() != 1 or not record["orders"].get(1) is Dictionary:
		return false
	var o: Dictionary = record["orders"][1]
	return o.get("order") in ["guard", "follow"] and o.get("target") is String and str(o["target"]) == ""

func restore(record: Dictionary) -> bool:
	if not valid_data(record, sim.workers.size()):
		return false
	orders = record["orders"].duplicate(true)
	_walk.clear()
	sync_members()
	return true
