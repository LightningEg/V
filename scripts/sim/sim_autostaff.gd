extends RefCounted
## Automatic jobs (V2). When on, the town reruns "Balance for me" (jobs/balance, M1-04) at dawn and
## whenever a building, site, station or person is added or removed. Setting jobs by hand (counts,
## assignments, pins, routes) turns it off again.
## Off by default: in the bare sim, and in a new game (owner Q1, 2026-12-17: balance.json
## jobs.auto_staff_new_games is false). The player presses "Balance for me" at the top of the People
## sheet; the Automatic jobs switch itself lives in that sheet's More section.
const CHECK_EVERY := 20
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var enabled := false
## True while the balance runs (its own assignments must not count as "by hand").
var running := false
var balances := 0
var _signature := []

func configure(world) -> void:
	_world_ref = weakref(world)

func set_enabled(value: bool) -> void:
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
	if not enabled or sim.clock.ticks % CHECK_EVERY != 0:
		return
	if _current_signature() != _signature:
		balance()

func on_day() -> void:
	if enabled:
		balance()

func snapshot() -> Dictionary:
	return {"enabled": enabled, "balances": balances}

static func valid_data(record: Variant) -> bool:
	return record is Dictionary and record.get("enabled") is bool and record.get("balances") is int and int(record["balances"]) >= 0

func restore(record: Dictionary) -> bool:
	if not valid_data(record):
		return false
	enabled = bool(record["enabled"])
	balances = int(record["balances"])
	_signature = []
	return true
