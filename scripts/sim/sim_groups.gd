extends RefCounted
const Roles = preload("res://scripts/core/roles.gd")
## Phase D (owner approved 2026-12-08): Guards in groups. Groups are not capped (owner): a new
## group is made whenever you need one (numbered 1, 2, 3, ...). Each group has one order:
##   guard  - the usual guard job (guard post or town); the default
##   follow - walk with the hero (and fight nest infected near them)
##   patrol - walk the corners of one explored section, fighting what they meet
##   escort - walk with one Hauler (protects trade Haulers from nest infected)
## Group Guards walk real paths and fight infected within reach (sim_nests). Out of town by
## choice only: a group on "guard" never leaves.
const Valley = preload("res://scripts/core/valley.gd")
const Rules = preload("res://scripts/core/slice_rules.gd")
const ORDERS := ["guard", "follow", "patrol", "escort"]
## How far a group Guard looks for infected to fight.
const FIGHT_SIGHT := 9.0
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
## Worker id -> group number.
var members: Dictionary = {}
## group -> {order, target} for every group that exists; target is a section "x,y" (patrol) or a worker id as text (escort)
var orders: Dictionary = {}
## Transient walking state: worker id -> {goal: Vector3, timer: float, corner: int}
var _walk: Dictionary = {}

func configure(world) -> void:
	_world_ref = weakref(world)
	orders = {1: {"order": "guard", "target": ""}}

func groups() -> Array:
	var out: Array = orders.keys()
	out.sort()
	return out

## Make a new group (the next number) and return it.
func add_group() -> int:
	var g := 1
	while orders.has(g):
		g += 1
	orders[g] = {"order": "guard", "target": ""}
	return g

## Remove a group: its Guards go back to the guard job.
func remove_group(g: int) -> Dictionary:
	if not orders.has(g):
		return {"ok": false, "reason": "No such group."}
	orders.erase(g)
	for id in members.keys():
		if int(members[id]) == g:
			members.erase(id)
			_restart(id)
	if orders.is_empty():
		orders[1] = {"order": "guard", "target": ""}
	return {"ok": true, "reason": "Group %d removed." % g}

func order_of(g: int) -> String:
	return str(orders.get(g, {}).get("order", "guard"))

## Is this worker walked by its group order (instead of the guard job)?
func drives(w) -> bool:
	if not members.has(w.recruit_id) or w.health_status != "healthy" or w.role != "guard" or w.requested_role != "guard":
		return false
	return order_of(int(members[w.recruit_id])) != "guard"

func group_size(g: int) -> int:
	var n := 0
	for id in members:
		if int(members[id]) == g and id < sim.workers.size() and sim.workers[id].health_status == "healthy" and sim.workers[id].requested_role == "guard":
			n += 1
	return n

static func section_key(s: Vector2i) -> String:
	return "%d,%d" % [s.x, s.y]

static func parse_section(key: String) -> Vector2i:
	var parts := key.split(",")
	if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return Vector2i(99, 99)
	return Vector2i(int(parts[0]), int(parts[1]))

# --- commands -------------------------------------------------------------------------------
func set_member(id: int, g: int) -> Dictionary:
	if id < 0 or id >= sim.workers.size():
		return {"ok": false, "reason": "No such person."}
	if g == 0:
		members.erase(id)
		_restart(id)
		return {"ok": true, "reason": "Left the group."}
	if g < 1:
		return {"ok": false, "reason": "No such group."}
	if sim.workers[id].requested_role != "guard":
		return {"ok": false, "reason": "Only Guards join groups (People tab: set them to Guard)."}
	if not orders.has(g):
		orders[g] = {"order": "guard", "target": ""}
	members[id] = g
	_restart(id)
	return {"ok": true, "reason": "Joined group %d (%s)." % [g, order_of(g)]}

func order_problem(g: int, order: String, target: String) -> String:
	if not orders.has(g):
		return "No such group."
	if not ORDERS.has(order):
		return "Orders: guard, follow, patrol, escort."
	if order == "patrol":
		var s := parse_section(target)
		if not Valley.valid_section(s) or not sim.settlement.is_revealed(s):
			return "Patrol an explored region."
	if order == "escort":
		if not target.is_valid_int() or int(target) < 0 or int(target) >= sim.workers.size() or not Roles.hauls(sim.workers[int(target)].requested_role):
			return "Escort a Hauler."
	return ""

func set_order(g: int, order: String, target: String = "") -> Dictionary:
	var problem := order_problem(g, order, target)
	if problem != "":
		return {"ok": false, "reason": problem}
	orders[g] = {"order": order, "target": target if order in ["patrol", "escort"] else ""}
	for id in members:
		if int(members[id]) == g:
			_restart(id)
	return {"ok": true, "reason": "Group %d: %s." % [g, describe(g)]}

func _restart(id: int) -> void:
	_walk.erase(id)
	var w = sim.workers[id]
	if w.health_status == "healthy" and w.role == "guard" and not drives(w):
		w._start_role()

func describe(g: int) -> String:
	var o: Dictionary = orders.get(g, {"order": "guard", "target": ""})
	match str(o["order"]):
		"follow":
			return "follow the hero"
		"patrol":
			var s := parse_section(str(o["target"]))
			return "patrol %s" % (str(Valley.OUTER[s][0]) if Valley.OUTER.has(s) else "town land")
		"escort":
			var id := int(o["target"])
			var w = sim.workers[id] if id < sim.workers.size() else null
			return "escort %s" % (w.person_name if w != null and w.person_name != "" else "Hauler %d" % (id + 1))
	return "guard town"

# --- walking --------------------------------------------------------------------------------
func _slot(w) -> Vector3:
	var k := 0
	for id in members:
		if id == w.recruit_id:
			break
		if members[id] == members[w.recruit_id]:
			k += 1
	var angle := 2.4 + float(k) * 1.3
	return Vector3(cos(angle), 0.0, sin(angle)) * 1.6

## Where this Guard wants to be now (INF = stay put).
func goal(w) -> Vector3:
	# Fight first: the nearest engaged infected within sight.
	var best := Vector3.INF
	var best_d := FIGHT_SIGHT
	for e in sim.nests.engaged_enemies():
		var d: float = Rules.planar_delta(w.position, e.position).length()
		if d < best_d:
			best = e.position
			best_d = d
	if best != Vector3.INF:
		return best
	var o: Dictionary = orders[int(members[w.recruit_id])]
	match str(o["order"]):
		"follow":
			return sim.hero.position + _slot(w)
		"escort":
			var id := int(o["target"])
			if id < sim.workers.size() and sim.workers[id].health_status == "healthy":
				return sim.workers[id].position + _slot(w) * 0.8
			return w.home
		"patrol":
			var r: Rect2 = Valley.section_rect(parse_section(str(o["target"]))).grow(-3.0)
			var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
			var st: Dictionary = _walk.get(w.recruit_id, {})
			var c: int = int(st.get("corner", 0)) % 4
			var p := Vector3(corners[c].x, 0.0, corners[c].y)
			if Rules.planar_delta(w.position, p).length() < 1.3:
				c = (c + 1) % 4
				st["corner"] = c
				_walk[w.recruit_id] = st
				p = Vector3(corners[c].x, 0.0, corners[c].y)
			return p
	return Vector3.INF

func step(w, delta: float) -> void:
	w.state = "guarding"
	var target := goal(w)
	if target == Vector3.INF:
		return
	var st: Dictionary = _walk.get(w.recruit_id, {"goal": Vector3.INF, "timer": 0.0, "corner": 0})
	st["timer"] = float(st.get("timer", 0.0)) - delta
	var close := Rules.planar_delta(w.position, target).length() <= 1.1
	if close:
		w.route.clear()
	elif (w.route.is_empty() and float(st["timer"]) <= 0.0) or w.route_revision != w.settlement.revision or st.get("goal", Vector3.INF) == Vector3.INF or Rules.planar_delta(st["goal"], target).length() > 1.5:
		w.route.assign(w.settlement.worker_path(w.position, target))
		w.route_revision = w.settlement.revision
		st["goal"] = target
		st["timer"] = 1.0
	_walk[w.recruit_id] = st
	if not w.route.is_empty():
		w._travel(delta)

# --- save -----------------------------------------------------------------------------------
func snapshot() -> Dictionary:
	return {"members": members.duplicate(), "orders": orders.duplicate(true)}

static func valid_data(record: Variant, worker_count: int) -> bool:
	if not record is Dictionary or not record.get("members") is Dictionary or not record.get("orders") is Dictionary:
		return false
	for id in record["members"]:
		if not id is int or int(id) < 0 or int(id) >= worker_count or not record["members"][id] is int or not record["orders"].has(record["members"][id]):
			return false
	if record["orders"].is_empty():
		return false
	for g in record["orders"]:
		var o: Variant = record["orders"][g]
		if not g is int or int(g) < 1 or not o is Dictionary or not o.get("order") in ORDERS or not o.get("target") is String or str(o["target"]).length() > 12:
			return false
		var target: String = o["target"]
		match o["order"]:
			"guard", "follow":
				if target != "":
					return false
			"patrol":
				if not Valley.valid_section(parse_section(target)):
					return false
			"escort":
				if not target.is_valid_int() or int(target) < 0:
					return false
	return true

func restore(record: Dictionary) -> bool:
	if not valid_data(record, sim.workers.size()):
		return false
	members = record["members"].duplicate()
	orders = record["orders"].duplicate(true)
	# An order whose target is gone falls back to guarding.
	for g in orders:
		if order_problem(g, str(orders[g]["order"]), str(orders[g]["target"])) != "":
			orders[g] = {"order": "guard", "target": ""}
	_walk.clear()
	return true
