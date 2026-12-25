extends RefCounted
## What the screen shows has grown with the town (M2-11): each element is revealed the first time it is needed
## and stays revealed. A view model only: it reads the sim and the ledger, never changes the game. The set of
## revealed elements is saved (`ui` in the save). Triggers are state-based, so an old save that already qualifies
## for an element reveals it on the first evaluation.
const Ledger = preload("res://scripts/core/slice_inventory.gd")
## Old saves may still hold "valley" and "bag": they restore harmlessly.
const NAV_KEYS := ["trade", "skills", "facts"]
const NAV_NAMES := {"trade": "Trade", "skills": "Skills", "facts": "Town"}
var revealed: Dictionary = {}

func has(key: String) -> bool:
	return bool(revealed.get(key, false))

func good_key(kind: String) -> String:
	return "goods:" + kind

## Evaluate every trigger against the world; returns the keys revealed by this call, in a fixed order.
func update(world) -> Array:
	var sim = world.sim
	var inv = world.inventory
	var fresh: Array = []
	var stock: Dictionary = inv.stock_snapshot()
	for kind in Ledger.KINDS:
		if int(stock.get(kind, 0)) > 0:
			_reveal(good_key(kind), fresh)
	if inv.stock_total() * 2 > inv.storage_capacity:
		_reveal("storage", fresh)
	# A Trading post finds a village by itself, so the page helps before one is found.
	if sim.clock.seconds() >= 120.0 or sim.neighbors.trade_slots() > 0 or sim.neighbors.order.any(func(id): return sim.neighbors.found(id)):
		_reveal("trade", fresh)
	# Skills an old save brought along, or enough goods for the first one.
	if not revealed.has("skills") and (sim.skills.BRANCHES.any(func(b): return sim.skills.can_learn_any(b)) or not sim.skills.snapshot().get("perks", []).is_empty()):
		_reveal("skills", fresh)
	if something_waits(sim) or inv.stock_total() >= inv.storage_capacity:
		_reveal("facts", fresh)
	# Free play: every bottom tab and the storage chip from the start.
	if world.get("free_play") == true:
		for key in ["storage", "trade", "skills", "facts"]:
			_reveal(key, fresh)
	# Stage 2: the Guards sheet is gone; a saved "guards" key still restores harmlessly.
	return fresh

func _reveal(key: String, fresh: Array) -> void:
	if not has(key):
		revealed[key] = true
		fresh.append(key)

## Something first waits: a person is waiting for a reason, or a station waits for input, room or its stock limit.
static func something_waits(sim) -> bool:
	for w in sim.workers:
		if w.health_status == "healthy" and str(w.wait_reason) != "":
			return true
	for id in sim.machine_ids():
		if str(sim.stations[id].state) in ["waiting_input", "output_full", "stock_reached"]:
			return true
	return false

func snapshot() -> Dictionary:
	var keys: Array = revealed.keys()
	keys.sort()
	return {"revealed": keys}

func restore(data: Variant) -> void:
	revealed = {}
	if data is Dictionary and data.get("revealed") is Array:
		for key in data["revealed"]:
			if key is String:
				revealed[key] = true

static func valid_data(data: Variant) -> bool:
	if not data is Dictionary or not data.get("revealed") is Array or data["revealed"].size() > 64:
		return false
	for key in data["revealed"]:
		if not key is String or str(key).length() > 40:
			return false
	return true
