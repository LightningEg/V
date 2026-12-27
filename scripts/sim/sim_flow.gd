extends RefCounted
## Phase 0 (clarity): live made/used rates per good, per minute, over the last few minutes of play.
## Samples the cumulative totals in SimFacts every EVERY ticks and keeps WINDOW samples. Derived
## data only: not saved (after a load the rates restart and read "measuring" for half a minute).
const EVERY := 300
const WINDOW := 6
## [{ticks, made: {good: n}, used: {good: n}, parts: {in, out}}], oldest first.
var samples: Array = []
## Units bought and sold since the game was opened, by good.
var _bought := {}
var _sold := {}

func on_event(event: Dictionary) -> void:
	# A visitor's goods go through the ledger, so they are counted there.
	if event.get("type", "") == "neighbor_trade" and event.has("good") and not event.has("visitor"):
		var to := _bought if int(event["qty"]) > 0 else _sold
		to[event["good"]] = int(to.get(event["good"], 0)) + absi(int(event["qty"]))

## Who made and who used it so far: {"in": {good: {who: units}}, "out": {...}}. `who` is a kind of building, or one of
## those in in_out.gd OTHERS.
func parts(sim) -> Dictionary:
	var out := {"in": {}, "out": {}}
	var add := func(side: String, good: String, who: String, n: int) -> void:
		if n > 0:
			var row: Dictionary = out[side].get_or_add(good, {})
			row[who] = int(row.get(who, 0)) + n
	for id in sim.station_ids():
		var st = sim.stations[id]
		for good in st.produced:
			add.call("in", good, st.kind, int(st.produced[good]))
		for good in st.consumed:
			add.call("out", good, st.kind, int(st.consumed[good]))
	var brought: Dictionary = sim.inventory.deposited_snapshot()
	for row in [["in", "people", sim.facts.gathered], ["in", "you", brought], ["in", "found", sim.facts.found], ["in", "trade_in", _bought], ["in", "back", sim.inventory.given], ["out", "trade_out", _sold], ["out", "building", sim.construction_consumed], ["out", "spent", sim.inventory.spent]]:
		for good in row[2]:
			add.call(row[0], good, row[1], int(row[2][good]))
	for hid in sim.housing.houses:
		var ate: Dictionary = sim.housing.houses[hid]["consumed"]
		for good in ate:
			add.call("out", good, "homes", int(ate[good]))
	for lid in sim.daynight.lamps:
		add.call("out", "fuel", "lamps", int(sim.daynight.lamps[lid]["burned"]))
	return out

## The same a minute, over the last minutes. A machine that was pulled down takes its count along: never below 0.
func parts_per_minute(sim) -> Dictionary:
	var out := {"in": {}, "out": {}}
	if samples.is_empty():
		return out
	var old: Dictionary = samples[0]
	var minutes := float(int(sim.clock.ticks) - int(old["ticks"])) * float(sim.fixed_step) / 60.0
	if minutes <= 0.0:
		return out
	var now := parts(sim)
	for side in now:
		for good in now[side]:
			for who in now[side][good]:
				var n := int(now[side][good][who]) - int(old["parts"][side].get(good, {}).get(who, 0))
				if n > 0:
					out[side].get_or_add(good, {})[who] = float(n) / minutes
	return out

func sample(sim) -> void:
	samples.append({"ticks": int(sim.clock.ticks), "made": sim.facts.totals_made(), "used": sim.facts.totals_used(), "parts": parts(sim)})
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
