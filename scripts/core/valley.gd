extends RefCounted
## Phase A (owner approved 2026-12-08): the valley. Today's 3 x 3 town keeps its coordinates
## (sections 0..2, world -24..24) and the valley grows around it to 6 x 6 sections of 16 m
## (96 m, 4x the area): one ring to the west/north (section -1), two to the east/south (3, 4).
## Settlement cells are 2 m (index -8..39), navigation points 1 m (index -16..79); both keep
## their old origin, so every save, anchor and test position from before stays valid.
const MIN_SECTION := -1
const MAX_SECTION := 4
const SECTION_SIZE := 16.0
const WORLD_MIN := -40.0
const WORLD_MAX := 56.0
const CELL_MIN := -8
const CELL_MAX := 39
## How many cells the whole valley has: the most a saved list with one entry for each cell can hold.
const CELLS := (CELL_MAX - CELL_MIN + 1) * (CELL_MAX - CELL_MIN + 1)
const NAV_MIN := -16
const NAV_MAX := 79
## The nine sections of the starting town are always revealed.
const HOME_MIN := 0
const HOME_MAX := 2
## Outer sections: [name, type, what you find]. Types steer the resource mix (sim_fields).
const OUTER := {
	Vector2i(-1, -1): ["Old pines", "forest", "Dense old forest"],
	Vector2i(0, -1): ["North woods", "forest", "Trees and a few bushes"],
	Vector2i(1, -1): ["Ridge path", "open", "Open land along the ridge"],
	Vector2i(2, -1): ["Rust gully", "scrap", "Scrap in a dry gully"],
	Vector2i(3, -1): ["Pylon field", "scrap", "Fallen pylons, lots of scrap"],
	Vector2i(4, -1): ["Far ridge", "open", "Open land"],
	Vector2i(-1, 0): ["West grove", "forest", "Trees"],
	Vector2i(-1, 1): ["Creek bend", "farm", "Berry bushes by the creek"],
	Vector2i(-1, 2): ["Reed marsh", "farm", "Bushes and wet ground"],
	Vector2i(-1, 3): ["Stump hills", "forest", "Young forest"],
	Vector2i(-1, 4): ["Southwest wilds", "forest", "Wild forest"],
	Vector2i(3, 0): ["Car graveyard", "scrap", "Wrecks full of scrap"],
	Vector2i(4, 0): ["East pines", "forest", "Trees"],
	Vector2i(3, 1): ["Road junction", "open", "Open land where old roads meet"],
	Vector2i(4, 1): ["Quarry rim", "scrap", "Scrap around an old quarry"],
	Vector2i(3, 2): ["Orchard ruins", "farm", "Overgrown orchard, many bushes"],
	Vector2i(4, 2): ["Birch wood", "forest", "Trees"],
	Vector2i(0, 3): ["South meadow", "farm", "Bushes and open meadow"],
	Vector2i(1, 3): ["Old highway", "open", "Open land on the old highway"],
	Vector2i(2, 3): ["Depot ruins", "scrap", "Scrap from a ruined depot"],
	Vector2i(3, 3): ["Crossing", "open", "Open land"],
	Vector2i(4, 3): ["Deep forest", "forest", "Dense forest"],
	Vector2i(0, 4): ["Fen woods", "forest", "Trees"],
	Vector2i(1, 4): ["Wild fields", "farm", "Bushes"],
	Vector2i(2, 4): ["Train yard", "scrap", "Rail wrecks, lots of scrap"],
	Vector2i(3, 4): ["South pines", "forest", "Trees"],
	Vector2i(4, 4): ["Far corner", "open", "Open land at the edge of the valley"],
}
## Resource nodes generated per outer section, by type.
const MIX := {"forest": {"wood": 12, "food": 1}, "scrap": {"scrap": 8}, "farm": {"food": 7, "wood": 2}, "open": {"wood": 2, "scrap": 1}}

static func valid_section(s: Vector2i) -> bool:
	return s.x >= MIN_SECTION and s.y >= MIN_SECTION and s.x <= MAX_SECTION and s.y <= MAX_SECTION

static func is_home(s: Vector2i) -> bool:
	return s.x >= HOME_MIN and s.y >= HOME_MIN and s.x <= HOME_MAX and s.y <= HOME_MAX

static func all_sections() -> Array:
	var out: Array = []
	for y in range(MIN_SECTION, MAX_SECTION + 1):
		for x in range(MIN_SECTION, MAX_SECTION + 1):
			out.append(Vector2i(x, y))
	return out

## The section a world point lies in (may be outside the valley; check valid_section).
static func section_at(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x + 24.0) / SECTION_SIZE), floori((p.z + 24.0) / SECTION_SIZE))

static func section_rect(s: Vector2i) -> Rect2:
	return Rect2(Vector2(s) * SECTION_SIZE - Vector2(24, 24), Vector2(SECTION_SIZE, SECTION_SIZE))

static func section_center(s: Vector2i) -> Vector3:
	return Vector3((s.x - 1) * SECTION_SIZE, 0, (s.y - 1) * SECTION_SIZE)

static func inside(p: Vector3, margin: float = 0.5) -> bool:
	return p.x > WORLD_MIN + margin and p.z > WORLD_MIN + margin and p.x < WORLD_MAX - margin and p.z < WORLD_MAX - margin

static func center() -> Vector3:
	return Vector3((WORLD_MIN + WORLD_MAX) * 0.5, 0, (WORLD_MIN + WORLD_MAX) * 0.5)

static func size() -> float:
	return WORLD_MAX - WORLD_MIN
