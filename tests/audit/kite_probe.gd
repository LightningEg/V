extends "res://tests/polish_fight_tests.gd"
## Can the hero win by walking in circles? Machete hero against each kind: "circle" never reads a warning, "read" steps out
## of rings and away from blows 0.2 s after they begin, "stand" does not move. A measurement, not a gate suite (logs/18).
## godot --headless --path . --script res://tests/audit/kite_probe.gd -- "walker;crusher;walker,runner,spitter" machete
const SECS := 60.0
## Mode -> what hurt him -> how much.
var by := {}
func _run() -> void:
	var part := OS.get_cmdline_user_args()
	for row in part[0].split(";"):
		var kinds: Array = Array(row.split(","))
		var line := row
		for mode in ["circle", "read", "stand"]:
			var dmg := 0; var hits := 0; var t_kill := 0.0; var cleared := 0; var falls := 0
			var runs := 4
			for r in runs:
				var res := one(kinds, mode, r, part[1])
				dmg += res[0]; hits += res[1]; falls += res[4]
				if res[2]: cleared += 1
				t_kill += res[3]
			line += " | %s: dmg/run %d hits %.1f falls100hp %d/%d cleared %d/%d avg s %.0f" % [mode, dmg / runs, float(hits) / runs, falls, runs, cleared, runs, t_kill / runs]
		print("KITE ", part[1], " ", line, " || ", by)
		by = {}
	quit(0)

func noticed(e, sim) -> bool:
	return float(sim.combat._now(e)["windup"]) - e.remaining >= 0.2

## One step of a hero who circles, or who also reads the warnings.
func steer(sim, live: Array, reach: float, mode: String) -> void:
	var mid := Vector3.ZERO
	for e in live: mid += e.position
	mid /= float(live.size())
	var off := Vector3(sim.hero.position.x - mid.x, 0, sim.hero.position.z - mid.z)
	var d := maxf(off.length(), 0.01)
	var want := reach + 0.2 + (0.4 if live.size() > 3 else 0.0)
	var n0 := off / d
	var tan := Vector3(-n0.z, 0, n0.x)
	sim.hero.direction = (tan + n0 * clampf((want - d) * 1.2, -1.0, 1.0)).normalized()
	if mode == "read":
		# Steps out of every ring (into the hole of one that has one, when that is nearer), out of puddles and away
		# from a blow that is coming; a fifth of a second to notice.
		var away := Vector3.ZERO
		var marks: Array = []
		for e in live:
			var move: Dictionary = sim.combat._now(e)
			if e.state == "rush" or (e.state == "windup" and not e.aims.is_empty()):
				if noticed(e, sim) or e.state == "rush":
					for at in e.aims:
						marks.append([at, float(move.get("blast", 1.0)), float(move.get("hole", 0.0))])
			elif e.state == "windup" and noticed(e, sim):
				var o := Vector3(sim.hero.position.x - e.position.x, 0, sim.hero.position.z - e.position.z)
				if o.length() < e.reach + e.lunge + 1.0:
					away += o.normalized()
		for f in sim.combat.pools + sim.combat.fuses:
			marks.append([f["at"], float(f["blast"]), 0.0])
		for m in marks:
			var o := Vector3(sim.hero.position.x - m[0].x, 0, sim.hero.position.z - m[0].z)
			var far := o.length()
			if far > m[1] + 0.5 or far < m[2] - 0.4:
				continue
			var out := o.normalized() if far > 0.05 else tan
			away += (-out if m[2] > 0.0 and far - m[2] < m[1] - far else out) * 2.0
		if away.length() > 0.05:
			sim.hero.direction = away.normalized()

func one(kinds: Array, mode: String, r: int, weapon: String) -> Array:
	var sim := quiet()
	sim.strategy.add_ammo(500) if sim.strategy.has_method("add_ammo") else null
	sim.gear.worn["weapon"] = sim.gear.add(weapon)
	var c := Vector3(14, 0, 14)
	sim.hero.teleport(Vector3(14, 0.8, 14))
	var units: Array = []
	for i in kinds.size():
		var a := TAU * float(i) / float(kinds.size()) * 0.35 + float(r) * 1.3
		units.append(foe(sim, c + Vector3(cos(a), 0, sin(a)) * (4.0 + 0.4 * float(i % 3)), kinds[i]))
	var reach := float(sim.gear.weapon()["reach"])
	var dmg := 0; var hits := 0; var fell := 0
	for i in int(SECS * 10.0):
		var live: Array = sim.combat._enemies.filter(func(e): return e.is_alive()) if i > 0 else units
		if live.is_empty() and i > 5:
			return [dmg, hits, true, float(i) / 10.0, fell]
		if mode in ["circle", "read"] and not live.is_empty():
			steer(sim, live, reach, mode)
		else:
			sim.hero.direction = Vector3.ZERO
		sim.hero.hp = 100
		sim.step()
		var last := "blow"
		for e in sim.drain_events():
			if e["type"] == "burst":
				last = str(e["look"])
			if e["type"] == "hero_hit":
				by[mode] = by.get(mode, {})
				by[mode][last] = int(by[mode].get(last, 0)) + int(e["damage"])
				dmg += int(e["damage"]); hits += 1
				if dmg >= 100: fell = 1
	return [dmg, hits, false, SECS, fell]
