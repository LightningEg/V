extends RefCounted
const ReleaseGate = preload("res://scripts/core/release_gate.gd")
## M4-05: the route being edited in the Trade sheet. Pure data: the panel draws it and sends one `route_save` command.
## A draft has 1 or 2 villages. Home loads one good (up to N, leaving at least F at home). Each village unloads
## one good (keeping K) and loads one good (up to N, until home stock reaches U).
var route_id := -1
var trader := -1
var villages: Array = []
var home_good := ""
var home_up_to := FULL_PACK
var home_floor := 0
## One per village: {sell, keep, buy, buy_up_to, until}
var slots: Array = []

static func opened_villages(nb) -> Array:
	return nb.order.filter(func(id): return nb.opened(id))

## A full pack: the Trader takes what fits, whatever pack they carry.
const FULL_PACK := 99
## A new sale leaves this much at home, so a first route never empties the town.
const KEEP_HOME := 10

## Pick what this stop sells ("" = nothing). Home loads the first stop's good.
func pick_sell(index: int, good: String) -> void:
	var before := str(slots[index]["sell"])
	slots[index]["sell"] = "" if before == good else good
	if index == 0 or home_good == "" or home_good == before:
		home_good = str(slots[index]["sell"])
		if home_good == "" and index == 0 and slots.size() > 1:
			home_good = str(slots[1]["sell"])

func pick_buy(index: int, good: String) -> void:
	slots[index]["buy"] = "" if str(slots[index]["buy"]) == good else good

func trades_something() -> bool:
	return slots.any(func(slot): return str(slot["sell"]) != "" or str(slot["buy"]) != "")

## Goods a village will take that the game knows.
static func sells_to(nb, village: String, kinds) -> Array:
	var out: Array = [""]
	for g in nb.def(village).get("wants", {}):
		if kinds.has(g) and ReleaseGate.good_shown(nb.sim, str(g)):
			out.append(g)
	return out

static func buys_from(nb, village: String, kinds) -> Array:
	var out: Array = [""]
	for g in nb.def(village).get("sells", {}):
		if kinds.has(g):
			out.append(g)
	return out

static func cycle(options: Array, current: Variant, step: int = 1) -> Variant:
	if options.is_empty():
		return current
	var i := options.find(current)
	return options[posmod(i + step, options.size())]

static func fresh(nb, kinds) -> RefCounted:
	var d = load("res://scripts/ui/route_draft.gd").new()
	var open := opened_villages(nb)
	if not open.is_empty():
		d.villages = [open[0]]
		d.home_floor = KEEP_HOME
		d.slots = [d._blank()]
		d.normalise(nb, kinds)
	return d

func _blank() -> Dictionary:
	return {"sell": "", "keep": 0, "buy": "", "buy_up_to": FULL_PACK, "until": 20}

static func from_route(route: Dictionary):
	var d = load("res://scripts/ui/route_draft.gd").new()
	d.route_id = int(route["id"])
	d.trader = int(route["trader_id"])
	var stops: Array = route["stops"]
	if not (stops[0]["load"] as Array).is_empty():
		var e: Dictionary = stops[0]["load"][0]
		d.home_good = str(e["good"])
		d.home_up_to = int(e["up_to"])
		d.home_floor = int(e.get("floor", 0))
	for st in stops:
		if str(st["village"]) == "":
			continue
		d.villages.append(str(st["village"]))
		var slot: Dictionary = d._blank()
		if not (st["unload"] as Array).is_empty():
			slot["sell"] = str(st["unload"][0]["good"])
			slot["keep"] = int(st["unload"][0].get("keep", 0))
		if not (st["load"] as Array).is_empty():
			slot["buy"] = str(st["load"][0]["good"])
			slot["buy_up_to"] = int(st["load"][0]["up_to"])
			slot["until"] = int(st["load"][0].get("until", 0))
		d.slots.append(slot)
	return d

## Keep every pick legal for the villages chosen (an invalid good falls back to none).
func normalise(nb, kinds) -> void:
	while slots.size() < villages.size():
		slots.append(_blank())
	while slots.size() > villages.size():
		slots.pop_back()
	for i in range(villages.size()):
		if not sells_to(nb, villages[i], kinds).has(slots[i]["sell"]):
			slots[i]["sell"] = ""
		if not buys_from(nb, villages[i], kinds).has(slots[i]["buy"]):
			slots[i]["buy"] = ""
	if not home_goods(nb, kinds).has(home_good):
		home_good = ""

## What home can load: any good one of the chosen villages takes.
func home_goods(nb, kinds) -> Array:
	var out: Array = [""]
	for v in villages:
		for g in sells_to(nb, v, kinds):
			if g != "" and not out.has(g):
				out.append(g)
	return out

func set_village(index: int, id: String, nb, kinds) -> void:
	if id == "" and index == 1 and villages.size() > 1:
		villages.pop_back()
	elif index < villages.size():
		villages[index] = id
	elif id != "":
		villages.append(id)
	normalise(nb, kinds)

func to_route() -> Dictionary:
	var stops: Array = []
	var home_load: Array = []
	if home_good != "":
		home_load.append({"good": home_good, "up_to": home_up_to, "floor": home_floor})
	stops.append({"village": "", "load": home_load, "unload": []})
	for i in range(villages.size()):
		var s: Dictionary = slots[i]
		var load: Array = []
		var unload: Array = []
		if s["sell"] != "":
			unload.append({"good": s["sell"], "keep": s["keep"]})
		if s["buy"] != "":
			load.append({"good": s["buy"], "up_to": s["buy_up_to"], "until": s["until"]})
		stops.append({"village": villages[i], "load": load, "unload": unload})
	stops.append({"village": "", "load": [], "unload": []})
	return {"stops": stops}

## The command for the world to run.
func command() -> Dictionary:
	var c := {"cmd": "jobs", "action": "route_save", "route": route_id, "stops": to_route()["stops"]}
	if trader >= 0 or route_id >= 0:
		c["trader"] = trader
	return c
