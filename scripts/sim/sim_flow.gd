extends RefCounted
## Phase 0 (clarity): live made/used rates per good, per minute, over the last few minutes of play.
## Samples the cumulative totals in SimFacts every EVERY ticks and keeps WINDOW samples. Derived
## data only: not saved (after a load the rates restart and read "measuring" for half a minute).
const EVERY := 300
const WINDOW := 6
## [{ticks, made: {good: n}, used: {good: n}}], oldest first.
var samples: Array = []

func sample(sim) -> void:
	samples.append({"ticks": int(sim.clock.ticks), "made": sim.facts.totals_made(), "used": sim.facts.totals_used()})
	while samples.size() > WINDOW + 1:
		samples.pop_front()

## True once at least one sample interval has been measured.
func ready() -> bool:
	return samples.size() >= 2

## {made, used, net} per in-game minute of play for one good (0 while measuring).
func per_minute(good: String, sim) -> Dictionary:
	if samples.is_empty():
		return {"made": 0.0, "used": 0.0, "net": 0.0}
	var old: Dictionary = samples[0]
	var minutes := float(int(sim.clock.ticks) - int(old["ticks"])) * float(sim.fixed_step) / 60.0
	if minutes <= 0.0:
		return {"made": 0.0, "used": 0.0, "net": 0.0}
	var made: float = float(int(sim.facts.totals_made().get(good, 0)) - int(old["made"].get(good, 0))) / minutes
	var used: float = float(int(sim.facts.totals_used().get(good, 0)) - int(old["used"].get(good, 0))) / minutes
	return {"made": made, "used": used, "net": made - used}

## {good: {made, used, net}} for every ledger good in one pass (what the Chains screen reads).
func rates(sim) -> Dictionary:
	var out := {}
	var made_now: Dictionary = sim.facts.totals_made()
	var used_now: Dictionary = sim.facts.totals_used()
	var minutes := 0.0
	var old: Dictionary = {}
	if not samples.is_empty():
		old = samples[0]
		minutes = float(int(sim.clock.ticks) - int(old["ticks"])) * float(sim.fixed_step) / 60.0
	for good in made_now:
		if minutes <= 0.0:
			out[good] = {"made": 0.0, "used": 0.0, "net": 0.0}
			continue
		var m: float = float(int(made_now[good]) - int(old["made"].get(good, 0))) / minutes
		var u: float = float(int(used_now.get(good, 0)) - int(old["used"].get(good, 0))) / minutes
		out[good] = {"made": m, "used": u, "net": m - u}
	return out
