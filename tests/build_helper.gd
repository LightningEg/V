extends RefCounted
## Test helper: construction is now work. This builds placed sites with a real crew
## (one transporter and one builder borrowed from idle recruits), then hands the
## recruits back. Used by fixtures that need a finished building, not construction itself.

## Direct selected workers to a zero-target good when a fixture needs them to stand by.
static func stand_by(sim, ids: Array) -> void:
	var first_assigned: bool = sim.faction.first_assigned
	sim.faction.set_target("food", 0)
	for id in ids:
		sim.apply({"cmd": "faction", "action": "assign", "id": id, "value": "food"})
	sim.faction.first_assigned = first_assigned

static func finish_sites(world, max_seconds: float = 600.0) -> bool:
	if world.settlement.sites.is_empty():
		return true
	# Borrow two healthy non-guard workers (idle ones first) and give their roles back afterwards.
	var crew: Array = []
	for pass_index in range(2):
		for w in world.sim.workers:
			var idle: bool = w.requested_role == "unassigned"
			if crew.size() < 2 and (idle == (pass_index == 0)) and w.requested_role != "guard" and w.health_status == "healthy" and not crew.has(w):
				crew.append(w)
	if crew.size() < 2:
		return false
	var ids: Array = [crew[0].recruit_id, crew[1].recruit_id]
	var old_roles: Array = [crew[0].requested_role, crew[1].requested_role]
	world.sim.apply({"cmd": "faction", "action": "assign", "id": ids[0], "value": "transporter", "quantity": 1})
	world.sim.apply({"cmd": "faction", "action": "assign", "id": ids[1], "value": "builder", "quantity": 1})
	var elapsed := 0.0
	while not world.settlement.sites.is_empty() and elapsed < max_seconds:
		world._tick_workers(0.5)
		elapsed += 0.5
	for i in range(2):
		world.sim.apply({"cmd": "faction", "action": "assign", "id": ids[i], "value": old_roles[i], "quantity": 1})
	# Let them walk home and settle so later assertions see idle workers.
	for i in range(60):
		world._tick_workers(0.5)
	return world.settlement.sites.is_empty()

## Place through the player command and finish construction with the crew.
static func place(world, kind: String, cell: Vector2i, rotated: bool = false) -> bool:
	if not world.strategy_command("place", kind, cell, rotated):
		return false
	return finish_sites(world)
