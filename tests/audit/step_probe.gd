extends "res://tests/audit/perf_probe.gd"
## Audit probe: which steps of the simulation are slow, and which part of them took the time. A town of 45
## buildings with 36 people and then with 60 lives three minutes (one or two days): attacks on, jobs by
## themselves, a new building planned every 15 seconds. The same town always lives the same life, so it runs
## several rounds and every step counts with its quickest one: what else the computer does falls out.
## Numbers only compare on the same machine; no scene is loaded.
## godot --headless --path . --script res://tests/audit/step_probe.gd -- [people=36,60] [minutes=3] [rounds=2] [raids=1] [slow=8] [parts=14]
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const NEW_ONES := ["shelter", "well", "shelter", "sawmill", "drop_point", "farm"]
var asked := {"people": "36,60", "minutes": "3", "rounds": "2", "raids": "1", "slow": "8", "buildings": "45", "parts": "14"}
var parts := {}
var last := 0

func _heard(part: String) -> void:
	var now := Time.get_ticks_usec()
	parts[part] = int(parts.get(part, 0)) + now - last
	last = Time.get_ticks_usec()

func _live(people: int, steps: int) -> Dictionary:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), 1)
	_town(sim, int(asked["buildings"]), people)
	if asked["raids"] == "1":
		sim.raids.enable()
		sim.raids.band_wait = 40.0
	sim.autostaff.set_enabled(true)
	for i in 60:
		sim.step()
	sim.drain_events()
	var rows: Array = []
	var orders: Array = []
	sim.part_done = _heard
	for i in steps:
		if i % 150 == 0:
			for good in ["wood", "scrap", "planks", "metal"]:
				if sim.inventory.available(good) < 25:
					sim.inventory.receive_worker(good, 25)
			var kind: String = NEW_ONES[(i / 150) % NEW_ONES.size()]
			# Every second one is planned without the goods for it, so the simulation starts it by itself a moment later.
			var held: int = sim.inventory._take("wood", 9999) if i / 150 % 2 == 1 else 0
			var spot: Vector2i = sim.settlement.nearest_valid_cell(kind, Vector3((i / 150 % 5) * 6 - 12, 0, (i / 150 % 3) * 8 - 8))
			var t := Time.get_ticks_usec()
			if spot.x >= 0:
				sim.apply({"cmd": "strategy", "action": "place", "id": kind, "cell": spot})
				orders.append(float(Time.get_ticks_usec() - t) / 1000.0)
			sim.inventory.receive_worker("wood", held)
		parts = {}
		var began := Time.get_ticks_usec()
		last = began
		sim.step()
		var took := Time.get_ticks_usec() - began
		_heard("the rest")
		rows.append([took, parts, i])
		sim.drain_events()
	sim.part_done = Callable()
	return {"rows": rows, "orders": orders, "sim": sim, "digest": sim.state_digest()}

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if "=" in arg:
			asked[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	for people in str(asked["people"]).split(","):
		_measure(int(people))
	quit()

func _measure(people: int) -> void:
	var best: Array = []
	var digest := 0
	var told := {}
	for round in int(asked["rounds"]):
		told = _live(people, int(float(asked["minutes"]) * 600.0))
		if round > 0 and told["digest"] != digest:
			printerr("STEP the same town lived another life: the simulation is not deterministic")
		digest = told["digest"]
		for i in told["rows"].size():
			if best.size() <= i:
				best.append(told["rows"][i])
			elif told["rows"][i][0] < best[i][0]:
				best[i] = told["rows"][i]
	var sim = told["sim"]
	var all: Array = best.map(func(r): return float(r[0]) / 1000.0)
	all.sort()
	var sum := 0.0
	for v in all:
		sum += v
	var at := func(share: float) -> float: return all[mini(all.size() - 1, int(all.size() * share))]
	printerr("STEP %d people, %d buildings, %d machines, %d steps: avg %.2f  p50 %.2f  p95 %.2f  p99 %.2f  max %.2f ms" % [sim.workers.size(), sim.settlement.buildings.size(), sim.stations.size(), all.size(), sum / all.size(), at.call(0.5), at.call(0.95), at.call(0.99), all[-1]])
	told["orders"].sort()
	printerr("STEP   placing a building (a tap, outside the steps): p50 %.2f  max %.2f ms, %d placed; digest %d" % [told["orders"][told["orders"].size() / 2], told["orders"][-1], told["orders"].size(), digest])
	var by := {}
	for r in best:
		for part in r[1]:
			if not by.has(part):
				by[part] = [0, 0]
			by[part][0] += int(r[1][part])
			by[part][1] = maxi(by[part][1], int(r[1][part]))
	var names: Array = by.keys()
	names.sort_custom(func(a, b): return by[a][0] > by[b][0])
	for part in names.slice(0, int(asked["parts"])):
		printerr("STEP   %-28s avg %6.3f  max %6.2f ms" % [part, float(by[part][0]) / 1000.0 / all.size(), float(by[part][1]) / 1000.0])
	best.sort_custom(func(a, b): return a[0] > b[0])
	for r in best.slice(0, int(asked["slow"])):
		var its: Array = r[1].keys()
		its.sort_custom(func(a, b): return r[1][a] > r[1][b])
		printerr("STEP   slow: step %4d %6.2f ms = %s" % [r[2], float(r[0]) / 1000.0, ", ".join(PackedStringArray(its.slice(0, int(asked["parts"]) / 3).map(func(p): return "%s %.2f" % [p, float(r[1][p]) / 1000.0])))])
