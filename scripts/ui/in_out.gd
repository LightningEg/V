extends RefCounted
## What goes in and what comes out a minute (owner, 2026-12-27: "Focus on supplying me with information and I will
## compile. Anno has input and output"): for one machine, and for every good of the town with each maker and each user.
## `now` is measured over the last minutes (sim_flow.gd), `can` is what the machines and homes that stand there make and
## use while nothing stops them, with the people they have. Figures only, no advice. It changes nothing.
const BuildingInfo = preload("res://scripts/ui/building_info.gd")
## Makers and users that are no building: how they are called and shown.
const OTHERS := {
	"people": ["Gatherers", "gatherer"], "you": ["You", "backpack"], "found": ["Nests and finds", "star"], "trade_in": ["Bought", "trade"], "back": ["Given back", "package"],
	"homes": ["Homes", "house"], "building": ["Building sites", "build"], "lamps": ["Lamps", "sun"], "trade_out": ["Sold", "trade"], "spent": ["Land, skills, gear, hiring", "coins"],
}

## Batches a minute of one line with `crew` people at the machine.
static func batches(sim, st, crew: int) -> float:
	if st.paused:
		return 0.0
	return 60.0 / float(st.batch_seconds()) * (float(mini(crew, int(st.spots))) * float(st.hands) + float(st.own_rate())) * float(sim.run_factor(st))

## What one line takes and gives a minute while it runs: {in: {good: n}, out: {good: n}}.
static func of_line(sim, st, crew: int) -> Dictionary:
	return _goods(st, batches(sim, st, crew))

static func _goods(st, many: float) -> Dictionary:
	var out := {"in": {}, "out": {}}
	for good in st.recipe_in:
		out["in"][good] = many * float(st.recipe_in[good]) * float(st.input_share())
	for good in st.recipe_out:
		out["out"][good] = many * float(st.recipe_out[good])
	return out

static func _add(to: Dictionary, more: Dictionary) -> void:
	for side in more:
		for good in more[side]:
			to[side][good] = float(to[side].get(good, 0.0)) + float(more[side][good])

## The whole machine, all its lines together.
static func machine(sim, id: String, crew: int = -1) -> Dictionary:
	if crew < 0:
		crew = sim.job_board.spots_taken(id)
	var out := {"in": {}, "out": {}}
	for st in sim.lines(id):
		_add(out, of_line(sim, st, crew))
	return out

## The same machine one level higher, with the same people ({} when there is no such level).
static func at_level(sim, id: String, level: int) -> Dictionary:
	var st = sim.stations[id]
	var next: Dictionary = BuildingInfo.level(sim.config["content"], str(st.kind), level)
	if next.is_empty():
		return {}
	var crew: int = sim.job_board.spots_taken(id)
	var out := {"in": {}, "out": {}}
	for line in sim.lines(id):
		if line.paused:
			continue
		var alone: Array = line.alone
		var own := float(next.get("auto", 0.0)) if alone.is_empty() else float(alone[clampi(level, 1, alone.size()) - 1])
		own += line.mass + line.part_own if line.can_run_alone else line.part_own
		var spots := int(next.get("spots", 0)) if alone.is_empty() else 0
		var speed := float(line.part_speed) * float(next.get("speed", 1.0)) * float(line.pace)
		_add(out, _goods(line, 60.0 * speed / float(line.work_seconds) * (float(mini(crew, spots)) * float(line.hands) + own) * float(sim.run_factor(line))))
	return out

## The town: [{good, stock, ready, in, out, can_in, can_out, from: [{id, building, count, now, can}], to: [...]}], one row for every
## good that is stored, made or used. `can` is -1 for who has no steady rate (building, trade, gatherers).
static func town(sim, goods: Array) -> Array:
	var parts: Dictionary = sim.flow.parts_per_minute(sim)
	var ready: bool = sim.flow.ready()
	var can := {"in": {}, "out": {}} # side -> good -> kind of machine -> [how many, units a minute]
	for id in sim.machine_ids():
		var figures := machine(sim, id)
		var kind := str(sim.stations[id].kind)
		for side in ["in", "out"]:
			for good in figures[side]:
				var rows: Dictionary = can["out" if side == "in" else "in"].get_or_add(good, {})
				var row: Array = rows.get_or_add(kind, [0, 0.0])
				row[0] += 1
				row[1] += float(figures[side][good])
	var minutes_a_day := float(sim.config["clock"]["day_seconds"]) / 60.0
	var out: Array = []
	for good in goods:
		var home: float = sim.job_board.home_use(good) / minutes_a_day
		if home > 0.0:
			can["out"].get_or_add(good, {})["homes"] = [0, home]
		var row := {"good": good, "stock": sim.inventory.stock_of(good), "ready": ready}
		for side in ["in", "out"]:
			var measured: Dictionary = parts[side].get(good, {})
			var could: Dictionary = can[side].get(good, {})
			var list: Array = []
			for id in could:
				list.append({"id": id, "building": not OTHERS.has(id), "count": int(could[id][0]), "now": float(measured.get(id, 0.0)), "can": float(could[id][1])})
			for id in measured:
				if not could.has(id) and float(measured[id]) > 0.0:
					list.append({"id": id, "building": not OTHERS.has(id), "count": 0, "now": float(measured[id]), "can": -1.0})
			list.sort_custom(func(a, b): return maxf(a["now"], a["can"]) > maxf(b["now"], b["can"]))
			row["from" if side == "in" else "to"] = list
			row[side] = list.reduce(func(sum, r): return sum + float(r["now"]), 0.0)
			row["can_" + side] = list.reduce(func(sum, r): return sum + maxf(0.0, float(r["can"])), 0.0)
		if int(row["stock"]) > 0 or not row["from"].is_empty() or not row["to"].is_empty():
			out.append(row)
	return out

static func number(value: float) -> String:
	return "%d" % roundi(value) if value >= 9.95 else ("%.1f" % value).trim_suffix(".0")

static func name_of(sim, row: Dictionary) -> String:
	if not row["building"]:
		return OTHERS[row["id"]][0]
	var called: String = BuildingInfo.name_of(sim.config["content"], str(row["id"]))
	return "%d × %s" % [int(row["count"]), called] if int(row["count"]) > 1 else called
