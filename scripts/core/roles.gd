extends RefCounted
## R1 job ids (M1-01, master 1a / 4.2): Unassigned, Gatherer, Hauler, Maker, Trader and Guard.
## Older ids still arrive from fixtures, the bot and old saves; canonical() maps them at the boundary.
## wood / scrap / food stay as directed gatherer roles until M1-05 replaces them with days of cover.
const JOBS := ["unassigned", "gatherer", "hauler", "maker", "trader", "guard"]
const DIRECTED := ["wood", "scrap", "food"]
const ALL := ["unassigned", "gatherer", "hauler", "maker", "trader", "guard", "wood", "scrap", "food"]
## old id -> job. A transporter that runs a trade route is a Trader (see save migration).
const LEGACY := {"idle": "unassigned", "generalist": "unassigned", "transporter": "hauler", "operator": "maker", "builder": "maker", "fighter": "guard"}

static func canonical(role: String) -> String:
	return str(LEGACY.get(role, role))

## The job a role counts as: directed wood / scrap / food are Gatherers.
static func job_of(role: String) -> String:
	role = canonical(role)
	return "gatherer" if DIRECTED.has(role) else role

## Traits that suit a job (M1-02): the "+" button picks the best fit.
const FIT := {"hauler": ["strong", "quick"], "maker": ["handy", "green_thumb"], "trader": ["trader"], "guard": ["brave"], "gatherer": []}
## Jobs the player can set a count for.
const COUNTED := ["gatherer", "hauler", "maker", "trader"]

static func fits(trait_id: String, job: String) -> bool:
	return FIT.get(job, []).has(trait_id)

static func valid(role: String) -> bool:
	return ALL.has(role)

## Jobs that carry goods (until M4-04 a Trader is a Hauler that runs a route).
static func hauls(role: String) -> bool:
	return role == "hauler" or role == "trader"
