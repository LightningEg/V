extends "res://tests/audit/raid_perf_probe.gd"
## Audit probe: what a big fight costs one step of the simulation. A town of 45 buildings with walls, 30 people and six
## Guards; the hero circles in the middle of the attackers and strikes. Nobody falls while the clock runs. The same
## fight runs several rounds and every step counts with its quickest one. Numbers only compare on the same machine.
## godot --headless --path . --script res://tests/audit/fight_cost_probe.gd -- [--enemies=20] [--steps=400] [--rounds=3]
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const KINDS_IN := ["walker", "runner", "spitter", "walker", "bearer", "runner", "howler", "brute", "crusher", "looter"]
var _parts := {}
var _last := 0

func _heard(part: String) -> void:
	var now := Time.get_ticks_usec()
	_parts[part] = int(_parts.get(part, 0)) + now - _last
	_last = Time.get_ticks_usec()

func _fight(many: int, steps: int) -> Array:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), 1)
	_town(sim, 45, 30)
	_defences(sim, 60)
	for i in 40:
		sim.step()
	sim.raids.enabled = true
	sim.raids.clock = 2160.0
	sim.raids.raid = {"points": many, "time": 0.0, "lost": 0, "scale": 1.0}
	for i in many:
		sim.raids._enter(KINDS_IN[i % KINDS_IN.size()])
	for u in sim.raids.units:
		u.max_hp = 1000000
		u.hp = u.max_hp
		u.damage_out = 1
	sim.hero.max_hp = 1000000
	sim.hero.hp = 1000000
	sim.hero.teleport(sim.settlement.open_point_near(sim.raids.spawn_point() * 0.8) + Vector3(0, 0.8, 0))
	sim.part_done = _heard
	var rows: Array = []
	for i in steps:
		var turn := float(i) * 0.12
		sim.hero.direction = Vector3(cos(turn), 0, sin(turn))
		_parts = {}
		var began := Time.get_ticks_usec()
		_last = began
		sim.step()
		rows.append([Time.get_ticks_usec() - began, int(_parts.get("combat", 0))])
		sim.drain_events()
	return rows

func _run() -> void:
	var many := int(_arg("enemies", "20"))
	var steps := int(_arg("steps", "400"))
	var best: Array = []
	for r in int(_arg("rounds", "3")):
		var rows := _fight(many, steps)
		if best.is_empty():
			best = rows
		for i in rows.size():
			best[i] = [mini(best[i][0], rows[i][0]), mini(best[i][1], rows[i][1])]
	for k in 2:
		var s := _spread(best.map(func(row): return float(row[k]) / 1000.0))
		printerr("FIGHT %d enemies, %-10s avg %6.3f  p50 %6.3f  p95 %6.3f  max %6.3f ms" % [many, ["whole step", "fighting"][k], s[0], s[1], s[2], s[3]])
	quit()
