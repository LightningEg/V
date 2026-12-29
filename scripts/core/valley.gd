extends RefCounted
## Phase A (owner approved 2026-12-08): the valley. Today's 3 x 3 town keeps its coordinates
## (sections 0..2, world -24..24) and the valley grew around it to 6 x 6 sections of 16 m.
## "Bigger and more dangerous" (owner, 2026-12-23): now 8 x 8 (128 m), one ring more all round: sections -2..5.
## Settlement cells are 2 m, navigation points 1 m; both keep their old origin, so
## every save, anchor and test position from before stays valid. Cells below 0 are ordinary land.
const MIN_SECTION := -2
const MAX_SECTION := 5
## "I just want the normal land to have 10% more tiles" (owner, 2026-12-29): a land is 8 x 9 cells (16 x 18 m, 72 tiles;
## 64 before), and none is two squares any more. The ninth row was put in so that HQ and every cell of the first town
## stay where they were: a square's rows begin one cell further north. Work with the helpers below, never with a number.
const SECTION_CELLS := Vector2i(8, 9)
const FIRST_CELL := Vector2i(0, -1) # of section (0, 0)
const SECTION_SIZE := Vector2(16, 18)
const FIRST_POINT := Vector2(-24, -26)
## The whole valley: metres, 2 m cells and 1 m navigation points (the last ones belong to it).
const LOW := Vector2(-56, -62)
const HIGH := Vector2(72, 82)
const CELL_LOW := Vector2i(-16, -19)
const CELL_HIGH := Vector2i(47, 52)
const NAV_LOW := Vector2i(-32, -38)
const NAV_HIGH := Vector2i(95, 105)
const NAV_SIZE := Vector2i(128, 144)
## The 6 x 6 lands the valley had before. What is drawn by lot for them still uses the same numbers in the same
## order, so an older game finds its own lands as they were; the 28 around them are drawn apart from that.
const OLD_MIN := -1
const OLD_MAX := 4
## How many cells the whole valley has: the most a saved list with one entry for each cell can hold.
const CELLS := (CELL_HIGH.x - CELL_LOW.x + 1) * (CELL_HIGH.y - CELL_LOW.y + 1)
## The way out of the valley: nobody owns it, nobody lives there, and the Warden stands in it (sim_warden.gd).
const PASS := Vector2i(1, 5)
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
	Vector2i(4, 4): ["Far corner", "open", "Open land"],
	# The 28 lands of 2026-12-23.
	Vector2i(-2, -2): ["Lone crag", "open", "Bare rock at the end of the valley"],
	Vector2i(-1, -2): ["Black pines", "forest", "Tall pines, hardly any light"],
	Vector2i(0, -2): ["Snowline woods", "forest", "Old trees under the ridge"],
	Vector2i(1, -2): ["Radar hill", "scrap", "Masts and dishes, all down"],
	Vector2i(2, -2): ["North pass", "open", "The old way over the ridge"],
	Vector2i(3, -2): ["Tunnel mouth", "scrap", "Wagons stuck in a tunnel"],
	Vector2i(4, -2): ["Wolf wood", "forest", "Dense forest"],
	Vector2i(5, -2): ["Eagle rocks", "open", "Open rock, far from everything"],
	Vector2i(-2, -1): ["Fallen timber", "forest", "Trees, many already down"],
	Vector2i(5, -1): ["Cable works", "scrap", "Reels and cables in heaps"],
	Vector2i(-2, 0): ["Weir meadow", "farm", "Bushes by an old weir"],
	Vector2i(5, 0): ["Dry docks", "scrap", "Hulls full of scrap"],
	Vector2i(-2, 1): ["Sunken mill", "scrap", "A mill and its machines"],
	Vector2i(5, 1): ["Burnt acres", "farm", "Bushes grow well on the ash"],
	Vector2i(-2, 2): ["Heron pools", "farm", "Wet ground, many bushes"],
	Vector2i(5, 2): ["Thorn forest", "forest", "Dense forest"],
	Vector2i(-2, 3): ["Hermit wood", "forest", "Old forest"],
	Vector2i(5, 3): ["Smelter ruins", "scrap", "Slag and scrap in heaps"],
	Vector2i(-2, 4): ["Slate flats", "open", "Open land on hard ground"],
	Vector2i(5, 4): ["Ash wood", "forest", "Tall ash trees"],
	Vector2i(-2, 5): ["Lost orchard", "farm", "Fruit nobody picked for years"],
	Vector2i(-1, 5): ["Elder wood", "forest", "Old trees, wide apart"],
	Vector2i(0, 5): ["Barge graveyard", "scrap", "Barges on dry land"],
	Vector2i(1, 5): ["South pass", "open", "The road out of the valley"],
	Vector2i(2, 5): ["Hop gardens", "farm", "Rows of wild bushes"],
	Vector2i(3, 5): ["Airfield", "scrap", "Planes that never left"],
	Vector2i(4, 5): ["Gravel pits", "open", "Open land between the pits"],
	Vector2i(5, 5): ["World's end wood", "forest", "The last trees of the valley"],
}
## Resource nodes generated per outer section, by type.
const MIX := {"forest": {"wood": 12, "food": 1}, "scrap": {"scrap": 8}, "farm": {"food": 7, "wood": 2}, "open": {"wood": 2, "scrap": 1}}
## Open land in the outermost ring is not quite as bare.
const MIX_NEW := {"open": {"wood": 3, "scrap": 3}}

## THE THREE BELTS (owner: "I want the enemies to be a constant pressure on me not to expand too quickly"): 0 = the
## nine home lands, 1 = the ring round them, 2 and 3 = the rim, rich and full of infected; 3 is the far side of it.
## The skulls on the map are this number.
static func depth(s: Vector2i) -> int:
	return clampi(maxi(absi(s.x - 1), absi(s.y - 1)) - 1, 0, 3)

static func is_rim(s: Vector2i) -> bool:
	return depth(s) >= 2

static func is_old(s: Vector2i) -> bool:
	return s.x >= OLD_MIN and s.y >= OLD_MIN and s.x <= OLD_MAX and s.y <= OLD_MAX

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

## Those of the valley before 2026-12-23, and those that came then, in map order.
static func old_sections() -> Array:
	return all_sections().filter(is_old)

static func new_sections() -> Array:
	return all_sections().filter(func(s): return not is_old(s))

## The section a world point lies in (may be outside the valley; check valid_section).
static func section_at(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x - FIRST_POINT.x) / SECTION_SIZE.x), floori((p.z - FIRST_POINT.y) / SECTION_SIZE.y))

static func section_rect(s: Vector2i) -> Rect2:
	return Rect2(Vector2(s) * SECTION_SIZE + FIRST_POINT, SECTION_SIZE)

static func section_center(s: Vector2i) -> Vector3:
	var middle := section_rect(s).get_center()
	return Vector3(middle.x, 0, middle.y)

## The cells of a section: the first one (north-west), the one in the middle, all of them; and the section of a cell.
static func first_cell(s: Vector2i) -> Vector2i:
	return s * SECTION_CELLS + FIRST_CELL

static func middle_cell(s: Vector2i) -> Vector2i:
	return first_cell(s) + SECTION_CELLS / 2

static func cells_of(s: Vector2i) -> Array:
	var out: Array = []
	var first := first_cell(s)
	for x in SECTION_CELLS.x:
		for y in SECTION_CELLS.y:
			out.append(first + Vector2i(x, y))
	return out

static func section_of_cell(c: Vector2i) -> Vector2i:
	return Vector2i(floori(float(c.x - FIRST_CELL.x) / SECTION_CELLS.x), floori(float(c.y - FIRST_CELL.y) / SECTION_CELLS.y))

static func inside(p: Vector3, margin: float = 0.5) -> bool:
	return p.x > LOW.x + margin and p.z > LOW.y + margin and p.x < HIGH.x - margin and p.z < HIGH.y - margin

static func center() -> Vector3:
	return Vector3((LOW.x + HIGH.x) * 0.5, 0, (LOW.y + HIGH.y) * 0.5)

static func size() -> Vector2:
	return HIGH - LOW
