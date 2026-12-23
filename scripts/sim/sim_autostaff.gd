extends RefCounted
## Automatic jobs (V2). When on, the town reruns "Balance for me" (jobs/balance, M1-04) at dawn and
## whenever a building, site, station or person is added or removed. Setting jobs by hand (counts,
## assignments, pins, routes) turns it off again.
## Off by default: in the bare sim, and in a new game (owner Q1, 2026-12-17: balance.json
## jobs.auto_staff_new_games is false). The player presses "Balance for me" at the top of the People
## sheet; Auto jobs is alongside it.
## In a run (attacks on) they switch on by themselves once, after jobs.auto_after_seconds: everything by hand first,
## then the town looks after itself (owner, 2026-12-22). Who switches them off again keeps them off.
const CHECK_EVERY := 20
## And once a minute: what the machines need changes while nothing is built.
const AGAIN_EVERY := 600
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var enabled := false
## True while the balance runs (its own assignments must not count as "by hand").
var running := false
var balances := 0
## The one time they switch on by themselves is over (done, or the player chose before).
var offered := false
var _signature := []

func configure(world) -> void:
	_world_ref = weakref(world)

func set_enabled(value: bool) -> void:
	offered = offered or value
	enabled = value
	_signature = []

## Called when the player sets a job by hand: Advanced mode.
func manual_change() -> void:
	if not running and enabled:
		enabled = false
		sim.emit_event({"type": "auto_staff", "enabled": false})

func _current_signature() -> Array:
	var healthy := 0
	for w in sim.workers:
		if w.health_status == "healthy":
			healthy += 1
	return [sim.settlement.buildings.size(), sim.settlement.sites.size(), sim.stations.size(), healthy]

func balance() -> void:
	running = true
	var result: Dictionary = sim.apply({"cmd": "jobs", "action": "balance"})
	running = false
	if bool(result.get("ok", false)):
		balances += 1
	_signature = _current_signature()

func tick() -> void:
	if sim.clock.ticks % CHECK_EVERY != 0:
		return
	if not offered and sim.raids.enabled and sim.clock.ticks * sim.fixed_step >= float(sim.config["jobs"].get("auto_after_seconds", INF)):
		set_enabled(true)
		sim.emit_event({"type": "auto_staff", "enabled": true})
	if not enabled or sim.clock.ticks % sim.clock.ticks_per_day == 0: # at midnight there is enough to do
		return
	if _current_signature() != _signature or sim.clock.ticks % AGAIN_EVERY == 0:
		balance()

## A new day: at the next check.
func on_day() -> void:
	_signature = []

func snapshot() -> Dictionary:
	return {"enabled": enabled, "balances": balances, "offered": offered, "town": _signature.duplicate()}

static func valid_data(record: Variant) -> bool:
	return record is Dictionary and record.get("enabled") is bool and record.get("balances") is int and int(record["balances"]) >= 0 and (not record.has("offered") or record["offered"] is bool) and _town_ok(record.get("town", []))

static func _town_ok(town: Variant) -> bool:
	return town is Array and town.size() in [0, 4] and town.all(func(n): return n is int and n >= 0)

func restore(record: Dictionary) -> bool:
	if not valid_data(record):
		return false
	enabled = bool(record["enabled"])
	offered = bool(record.get("offered", true)) # older games: as they were
	balances = int(record["balances"])
	_signature = record.get("town", []).duplicate()
	return true
