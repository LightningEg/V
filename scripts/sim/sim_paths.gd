extends RefCounted
## Desire paths (Phase 2 M5, GDD 18.3): every time a person steps onto a settlement cell the
## cell's walk count rises. Enough walking wears a dirt path (+10% speed), more a worn road
## (+20%); paving is a construction site that gives +30%. The A* cost of path cells drops with
## the bonus, so routes bend toward roads. Nothing here reads a clock: tiers are a pure
## function of counted steps, so 1x and 16x runs stay identical.
const Valley = preload("res://scripts/core/valley.gd")
const MAX_WALKS := 100000
const MAX_PEOPLE := 100000
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
## settlement cell -> times someone stepped onto it
var walks: Dictionary = {}
var dirt_walks := 40
var worn_walks := 160
var bonus: Array = [0.10, 0.20, 0.30]
## id -> last cell (transient, so a save never needs it)
var _last: Dictionary = {}
## id -> the exact point of the last count: who stands still needs no second look.
var _stood: Dictionary = {}
var _dirty := false

func configure(world) -> void:
	_world_ref = weakref(world)
	var cfg: Dictionary = world.config["paths"]
	dirt_walks = int(cfg["dirt_walks"])
	worn_walks = int(cfg["worn_walks"])
	bonus = cfg["bonus"].duplicate()

## 0 none, 1 dirt path, 2 worn road, 3 paved.
func tier_at(cell: Vector2i) -> int:
	if sim.settlement.paved.has(cell):
		return 3
	var count := int(walks.get(cell, 0))
	if count >= worn_walks:
		return 2
	if count >= dirt_walks:
		return 1
	return 0

## Cells below 0 are the west and north of the valley; (-1, -1) is one of them, and what cell_at says for "nowhere".
static func _outside(cell: Vector2i, point: Vector3) -> bool:
	return cell == Vector2i(-1, -1) and not Valley.inside(point, 0.0)

func speed_factor(point: Vector3) -> float:
	var cell: Vector2i = sim.settlement.cell_at(point)
	if _outside(cell, point):
		return 1.0
	var tier := tier_at(cell)
	return 1.0 + (float(bonus[tier - 1]) if tier > 0 else 0.0)

## Someone (a worker id, -1 for the hero) is standing at a point this step.
func count_step(id: int, point: Vector3) -> void:
	if _stood.get(id) == point and _last.has(id):
		return
	_stood[id] = point
	var cell: Vector2i = sim.settlement.cell_at(point)
	if _outside(cell, point):
		return
	if _last.has(id) and _last[id] == cell:
		return
	var had_tier := tier_at(cell)
	_last[id] = cell
	walks[cell] = mini(int(walks.get(cell, 0)) + 1, MAX_WALKS)
	if tier_at(cell) != had_tier:
		_dirty = true

func tier_cells() -> Dictionary:
	var cells := {}
	for cell in walks:
		if tier_at(cell) > 0:
			cells[cell] = tier_at(cell)
	for cell in sim.settlement.paved:
		cells[cell] = 3
	return cells

## Changed tiers go into the pathfinding weights at the start of the next step. A cell changes
## tier at most three times in its life, so this is cheap, and the weights are always an exact
## function of the counted steps and paved cells (a loaded game continues identically).
func tick() -> void:
	if _dirty:
		apply_now()

func apply_now() -> void:
	_dirty = false
	var bonuses := {}
	var cells := tier_cells()
	for cell in cells:
		bonuses[cell] = float(bonus[int(cells[cell]) - 1])
	sim.settlement.apply_path_weights(bonuses)
	sim.emit_event({"type": "paths_changed"})

## A freshly finished paving site (or a restore) changes the weights too.
func mark_dirty() -> void:
	_dirty = true

# --- save --------------------------------------------------------------------------
func snapshot() -> Dictionary:
	return {"walks": walks.duplicate(), "paved": sim.settlement.paved.keys(), "last": _last.duplicate()}

static func valid_data(data: Variant, town) -> bool:
	if not data is Dictionary or not data.get("walks") is Dictionary or not data.get("paved") is Array:
		return false
	if data["walks"].size() > Valley.CELLS or data["paved"].size() > Valley.CELLS:
		return false
	for cell in data["walks"]:
		# People walk outside owned land too (resource clusters), so walks only need a real cell.
		if not cell is Vector2i or not town.valid_cell(cell) or not data["walks"][cell] is int or int(data["walks"][cell]) < 1 or int(data["walks"][cell]) > MAX_WALKS:
			return false
	# Where each person last stood (so a loaded game does not recount the cell they are on).
	var last: Variant = data.get("last", {})
	if not last is Dictionary or last.size() > MAX_PEOPLE:
		return false
	for who in last:
		if not who is int or int(who) < -1 or int(who) >= MAX_PEOPLE or not last[who] is Vector2i or not town.valid_cell(last[who]):
			return false
	var seen := {}
	for cell in data["paved"]:
		if not cell is Vector2i or not town.valid_cell(cell) or not town.owned.has(town.section_of(cell)) or seen.has(cell):
			return false
		seen[cell] = true
	return true

func restore(data: Dictionary) -> bool:
	walks = data["walks"].duplicate()
	sim.settlement.paved = {}
	for cell in data["paved"]:
		sim.settlement.paved[cell] = true
	_last = data.get("last", {}).duplicate()
	_stood = {}
	_dirty = true
	return true
