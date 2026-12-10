extends RefCounted
## V2 (owner brainstorm 2026-12): expeditions. A squad of fighters walks to a frontier section next
## to known land (or to a valley nest) and does everything that applies there, in order:
##   1. scout: the section and its neighbours are revealed (villages there join the trade list);
##   2. clear a nest: a fight (the prediction was shown before sending; auto-retreat applies);
##   3. collect finds: coins, goods and sometimes a blueprint (only if the squad did not retreat);
##   4. open a village standing there (Trader routes can then go there).
## Goods found ride home with the party and go into storage when it returns (on main, owner 2026-12-10:
## nothing is delivered without a carrier).
## Then it walks home. Travel is `seconds_per_section` per section each way (data/frontier.json).
## The hero explores the valley on foot as before; this is the other way to explore.
const Valley = preload("res://scripts/core/valley.gd")
const Frontier = preload("res://scripts/sim/sim_frontier.gd")
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
## [{id, fighters: [ids], target: Vector2i, nest: int (-1 frontier), state: out|back, left, report: String}]
var parties: Array = []
var next_id := 1
var sent := 0
var reports: Array = []

func configure(world) -> void:
	_world_ref = weakref(world)

func seconds_to(target: Vector2i) -> float:
	return maxf(1.0, Frontier.distance(target)) * float(sim.config["content"]["frontier"]["seconds_per_section"])

## The valley nest on this section (-1 if none or cleared).
func valley_nest(target: Vector2i) -> int:
	for nest in sim.nests.nests:
		if nest["section"] == target and not nest["cleared"]:
			return int(nest["id"])
	return -1

func _nest_by_id(id: int) -> Dictionary:
	for nest in sim.nests.nests:
		if int(nest["id"]) == id:
			return nest
	return {}

## Living infected hp at a target (valley nest or frontier nest), [] when none.
func enemies_at(target: Vector2i) -> Array:
	var nid := valley_nest(target)
	if nid >= 0:
		var out: Array = []
		for e in _nest_by_id(nid)["enemies"]:
			if e.is_alive():
				out.append(int(e.hp))
		return out
	return sim.frontier.nest_enemies(target)

func target_problem(target: Vector2i) -> String:
	if Valley.valid_section(target):
		if valley_nest(target) < 0:
			return "Send expeditions to the frontier or to a valley nest."
		if not sim.settlement.is_revealed(target):
			return "Find that nest first (walk the hero there)."
		return ""
	if not sim.frontier.in_frontier(target):
		return "That is beyond the edge of the known world (limit %d)." % sim.frontier.limit()
	if not sim.frontier.reachable(target):
		return "Scout the land next to it first."
	for p in parties:
		if p["target"] == target and p["state"] == "out":
			return "A party is already on its way there."
	return ""

func send_problem(ids: Array, target: Vector2i) -> String:
	if ids.is_empty():
		return "Pick at least one fighter."
	var seen := {}
	for id in ids:
		var f: Dictionary = sim.army.fighter(int(id))
		if f.is_empty() or seen.has(int(id)):
			return "Pick trained fighters."
		seen[int(id)] = true
		if f["state"] != "ready":
			return "%s is busy (%s)." % [f["name"], f["state"]]
	return target_problem(target)

## What the Explore sheet shows before you confirm.
func preview(ids: Array, target: Vector2i) -> Dictionary:
	var out := {"problem": send_problem(ids, target), "seconds": seconds_to(target) * 2.0, "fight": {}, "info": sim.frontier.info(target)}
	var foes := enemies_at(target)
	if not foes.is_empty() and not ids.is_empty():
		out["fight"] = sim.army.predict(ids, foes)
		out["fight"]["enemies"] = foes.size()
	return out

func send(ids: Array, target: Vector2i) -> Dictionary:
	var problem := send_problem(ids, target)
	if problem != "":
		return {"ok": false, "reason": problem}
	var party := {"id": next_id, "fighters": ids.duplicate(), "target": target, "nest": valley_nest(target), "state": "out", "left": seconds_to(target), "report": "", "carry": {}}
	next_id += 1
	sent += 1
	for id in ids:
		var f: Dictionary = sim.army.fighter(int(id))
		f["state"] = "away"
		f["task"] = "exp:%d" % int(party["id"])
	parties.append(party)
	sim.emit_event({"type": "expedition_sent", "id": party["id"], "section": target})
	return {"ok": true, "reason": "%d fighter%s set out (back in about %d s)." % [ids.size(), "" if ids.size() == 1 else "s", roundi(seconds_to(target) * 2.0)]}

func step(delta: float) -> void:
	for p in parties.duplicate():
		p["left"] = float(p["left"]) - delta
		if float(p["left"]) > 0.0:
			continue
		if p["state"] == "out":
			_arrive(p)
		else:
			_home(p)

func _alive_ids(p: Dictionary) -> Array:
	var out: Array = []
	for id in p["fighters"]:
		if not sim.army.fighter(int(id)).is_empty():
			out.append(int(id))
	return out

func _arrive(p: Dictionary) -> void:
	var target: Vector2i = p["target"]
	var lines: Array = []
	var retreated := false
	if Valley.valid_section(target):
		var nest := _nest_by_id(int(p["nest"]))
		if not nest.is_empty() and not nest["cleared"]:
			var living: Array = []
			for e in nest["enemies"]:
				if e.is_alive():
					living.append(e)
			var hp: Array = living.map(func(e): return int(e.hp))
			var r: Dictionary = sim.army.resolve(_alive_ids(p), hp, "nest_%d" % int(nest["id"]))
			for i in range(living.size()):
				living[i].restore_health(int(r["enemies"][i]))
			lines.append(_fight_line(r, str(nest["name"])))
			retreated = not r["won"]
	else:
		var seen: Array = sim.frontier.scout(target)
		for v in seen:
			if sim.neighbors.add_frontier(v):
				lines.append("found %s (%s)" % [str(v["name"]), str(sim.config["content"]["trade"]["types"][str(v["type"])]["name"]).to_lower()])
		lines.append("scouted %s" % sim.frontier.section_name(target).to_lower())
		var foes: Array = sim.frontier.nest_enemies(target)
		if not foes.is_empty():
			var r: Dictionary = sim.army.resolve(_alive_ids(p), foes, "frontier_%d_%d" % [target.x, target.y])
			sim.frontier.apply_fight(target, r["enemies"])
			lines.append(_fight_line(r, "the nest"))
			retreated = not r["won"]
		if not retreated and not _alive_ids(p).is_empty():
			var find: Dictionary = sim.frontier.collect(target)
			if not find.is_empty():
				var parts: Array = []
				if int(find["coins"]) > 0:
					parts.append("%d coins" % int(find["coins"]))
				for good in find["goods"]:
					parts.append("%d %s" % [int(find["goods"][good]), str(good).replace("_", " ")])
					p["carry"][good] = int(p["carry"].get(good, 0)) + int(find["goods"][good])
				if str(find["blueprint"]) != "":
					parts.append("the %s blueprint" % str(find["blueprint"]).replace("_", " "))
				lines.append("found " + ", ".join(parts))
			var v: Dictionary = sim.frontier.village_at(target)
			if not v.is_empty():
				sim.neighbors.add_frontier(v)
				if sim.neighbors.open_frontier(str(v["id"])):
					lines.append("opened trade with %s" % str(v["name"]))
	p["report"] = "; ".join(lines) if not lines.is_empty() else "nothing new"
	if _alive_ids(p).is_empty():
		if not (p["carry"] as Dictionary).is_empty():
			p["report"] = str(p["report"]) + "; what they carried was lost"
			sim.emit_event({"type": "load_lost", "expedition": int(p["id"]), "goods": p["carry"].duplicate()})
		_finish(p)
		return
	p["state"] = "back"
	p["left"] = seconds_to(target)

func _fight_line(r: Dictionary, what: String) -> String:
	var text := ("cleared %s" % what) if r["won"] else ("retreated from %s" % what)
	if not r["dead"].is_empty():
		text += " (%d fell)" % r["dead"].size()
	return text

func _home(p: Dictionary) -> void:
	sim.frontier.deliver(p.get("carry", {}))
	for id in _alive_ids(p):
		var f: Dictionary = sim.army.fighter(int(id))
		f["state"] = "ready"
		f["task"] = ""
	_finish(p)

func _finish(p: Dictionary) -> void:
	parties.erase(p)
	var line := "Expedition %d: %s." % [int(p["id"]), str(p["report"])]
	reports.append(line)
	while reports.size() > 8:
		reports.pop_front()
	sim.emit_event({"type": "expedition_home", "id": int(p["id"]), "report": str(p["report"])})

# --- save ---------------------------------------------------------------------------------------
func snapshot() -> Dictionary:
	return {"parties": parties.duplicate(true), "next": next_id, "sent": sent, "reports": reports.duplicate()}

static func default_data() -> Dictionary:
	return {"parties": [], "next": 1, "sent": 0, "reports": []}

static func valid_data(record: Variant, fighter_ids: Dictionary) -> bool:
	if not record is Dictionary or not record.get("parties") is Array or not record.get("reports") is Array:
		return false
	for key in ["next", "sent"]:
		if not record.get(key) is int or int(record[key]) < 0:
			return false
	var ids := {}
	for p in record["parties"]:
		if not p is Dictionary or not p.get("id") is int or ids.has(p["id"]) or int(p["id"]) >= int(record["next"]):
			return false
		ids[p["id"]] = true
		if not p.get("target") is Vector2i or not p.get("nest") is int or not p.get("state") in ["out", "back"] or not p.get("report") is String or not p.get("fighters") is Array:
			return false
		var carry: Variant = p.get("carry", {})
		if not carry is Dictionary:
			return false
		for good in carry:
			if not good is String or not carry[good] is int or int(carry[good]) < 0 or int(carry[good]) > 1000:
				return false
		if not (p.get("left") is float or p.get("left") is int) or float(p["left"]) < -1.0 or float(p["left"]) > 100000.0:
			return false
		for f in p["fighters"]:
			if not f is int:
				return false
			# A fighter who fell on the way is no longer on the roster.
			if fighter_ids.has(f) and fighter_ids[f] != "exp:%d" % int(p["id"]):
				return false
	for line in record["reports"]:
		if not line is String:
			return false
	return true

func restore(record: Dictionary) -> bool:
	var tasks := {}
	for f in sim.army.fighters:
		tasks[int(f["id"])] = str(f["task"])
	if not valid_data(record, tasks):
		return false
	parties = []
	for p in record["parties"]:
		var row: Dictionary = p.duplicate(true)
		row["left"] = float(row["left"])
		if not row.has("carry"):
			row["carry"] = {}
		parties.append(row)
	next_id = int(record["next"])
	sent = int(record["sent"])
	reports = record["reports"].duplicate()
	return true
