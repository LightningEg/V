extends RefCounted
## Stage 2 (owner Q2/Q3, 2026-12-17): V2 extras keep their code but stay hidden until their tier;
## the V2 army, barracks, expeditions, Chains and the frontier wait for later releases. Pure helpers.
const Content = preload("res://scripts/core/content.gd")
## The release this build is (1 = R1 "The Valley").
const RELEASE := 1
## Features and building kinds that wait for a later release (key -> release).
const LATER := {"army": 2, "barracks": 2, "armoury": 2, "gunsmith": 2, "expeditions": 2, "chains": 2, "patrol": 2, "escort": 2, "visitors": 2, "frontier": 3}
## V2 buildings that appear once their tier is reached (buildings.json "unlock").
const BY_TIER := ["quarry", "flax_field", "loom", "bakery", "brickworks", "tailor"]
## V2 goods -> the building that makes them.
const V2_GOODS := {"stone": "quarry", "flax": "flax_field", "cloth": "loom", "bread": "bakery", "bricks": "brickworks", "clothes": "tailor", "gun_parts": "gunsmith"}

static func open(key: String) -> bool:
	return int(LATER.get(key, 0)) <= RELEASE

static func building_shown(sim, kind: String) -> bool:
	if not open(kind):
		return false
	if kind in BY_TIER:
		return sim.settlement.unlock_rank(kind) <= Content.tier_rank(sim.settlement.tier)
	return true

static func good_shown(sim, good: String) -> bool:
	if not V2_GOODS.has(good):
		return true
	if int(sim.inventory.stock_snapshot().get(good, 0)) > 0 or int(sim.inventory.cargo_snapshot().get(good, 0)) > 0:
		return true
	return building_shown(sim, str(V2_GOODS[good]))
