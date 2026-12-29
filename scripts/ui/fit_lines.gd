extends RefCounted
## Who lives there and what is made for them (sim_fits.gd), as rows for a card: [{kind, name, n, weapons: [icon], more}].
static func rows(sim, enemies: Array, most: int = 3) -> Array:
	var out: Array = []
	if not enemies.any(func(e): return e.is_alive() and sim.fits.counts(e)):
		return out
	var all: Dictionary = sim.config["content"]["combat"]
	for one in sim.fits.special(enemies).slice(0, most):
		out.append({"kind": one[0], "name": str(all["enemies"][one[0]]["name"]), "n": one[1], "weapons": sim.fits.weapons(one[0]).map(func(w): return str(all["weapons"][w]["icon"])), "more": "+%d%%" % roundi((float(sim.fits.cfg["right"]) - 1.0) * 100.0)})
	return out

## What all other weapons do there ("" when nobody cares).
static func others(sim, enemies: Array) -> String:
	if enemies.any(func(e): return e.is_alive() and sim.fits.counts(e) and e.id < sim.fits.CAMPS and not sim.fits.weapons(e.kind).is_empty() and not sim.fits.cfg["everywhere"].has(e.kind)):
		return "Other weapons do a third less"
	return ""
