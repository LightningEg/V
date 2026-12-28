extends RefCounted
## The card of a building site: how far it is, what it still gets as pictures, and one line only when it is stuck.
const BuildingInfo = preload("res://scripts/ui/building_info.gd")
const ProductionMap = preload("res://scripts/core/production_map.gd")
const HeroWork = preload("res://scripts/sim/sim_hero_work.gd")
## A builder who fetches the next plank is no news: the line comes after this long (s).
const SETTLE := 3.0
## Somebody without a job is busy elsewhere now: a site is what they come to next (sim_job_board.site_help).
const BUSY := ["outbound", "gathering", "returning", "to_source", "to_dest", "to_site", "building"]
var _for := ""
var _said := ""
var _since := 0.0

## Why nothing happens at a site: {text, good?}; {} while somebody builds, carries for it or is on the way.
static func reason(sim, site) -> Dictionary:
	if str(site.state) == "building" or sim.raids.here():
		return {}
	var id := str(site.id)
	var coming: bool = sim.workers.any(func(w): return w.role == "unassigned" and w.health_status == "healthy" and w.state in BUSY)
	if site.work_done < site.work_total and site.materials_allow_next_unit():
		return {} if coming or sim.job_board.builders_taken(id) > 0 else {"text": "Nobody is free to build it", "why": "builder"}
	for good in site.needs:
		var gap: int = sim.site_gap(id, good)
		if gap > 0:
			return {"text": "%d %s missing" % [gap, ProductionMap.good_name(sim.config["content"], str(good)).to_lower()], "good": str(good), "why": "goods"}
	# The hero may bring them himself.
	if coming or site.missing_total() == 0 or site.needs.keys().any(func(good): return HeroWork.for_site(sim, id, good) > 0):
		return {}
	for w in sim.workers:
		if w.job.get("type") == "transport" and str(w.job["to"].get("id", "")) == id:
			return {}
	return {"text": "Nobody is free to bring the goods", "why": "carrier"}

func model(world, id: String, armed: bool) -> Dictionary:
	var sim = world.sim
	var site = sim.sites.get(id)
	if site == null:
		return {}
	var out := {"title": BuildingInfo.name_of(world.config["content"], str(site.kind)), "about": BuildingInfo.about(world.config["content"], str(site.kind)), "look": "building:" + str(site.kind), "facts": [], "lines": [], "chips": [], "steppers": [], "buttons": [],
		"bars": [{"label": "Built", "value": site.percent(), "max": 100, "text": "%d%%" % site.percent()}]}
	for item in world.settlement.sites:
		if item["id"] == id and item.get("upgrade", false):
			out["badge"] = "L%d" % int(item["level_to"])
	out["ranks"] = load("res://scripts/ui/card_data.gd").ranks(world.sim.job_board.mark_at(site.anchor, true))
	if site.missing_total() > 0:
		for good in site.needs:
			out["facts"].append({"good": str(good), "text": "%d/%d" % [int(site.delivered[good]), int(site.needs[good])]})
	var stuck := str(reason(sim, site).get("text", ""))
	var now: float = sim.clock.seconds()
	if _for != id:
		# A card just opened says at once how it stands.
		_since = now - SETTLE
	elif _said != stuck or now < _since:
		_since = now
	_for = id
	_said = stuck
	if stuck != "" and now - _since >= SETTLE:
		out["lines"].append({"text": stuck, "id": ""})
	var removal: Dictionary = sim.site_removal_preview(id)
	if armed:
		# What comes back, right over the button that is tapped again.
		out["refund"] = []
		for good in removal["refund"]:
			out["refund"].append({"good": str(good), "text": str(int(removal["refund"][good]))})
	if not removal["ok"] and str(removal["reason"]) != "":
		out["lines"].append(str(removal["reason"]))
	# Coins for exactly what neither the site nor the store has (owner, 2026-12-28: buying must be no hassle).
	var lacks: Dictionary = sim.dealer.site_lacks(id)
	if not lacks["goods"].is_empty() and int(sim.neighbors.coins) > 0:
		out["buttons"].append({"id": "site_buy", "caption": "Buy missing for %d coins" % int(lacks["coins"]), "disabled": int(lacks["coins"]) > int(sim.neighbors.coins)})
	out["buttons"].append({"id": "site_remove", "caption": "Undo" if removal["undo"] else ("Tap again to remove" if armed else "Demolish"), "disabled": not removal["ok"]})
	return out
