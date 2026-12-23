extends RefCounted
const Ledger = preload("res://scripts/core/slice_inventory.gd")
var ledger: Ledger
var cfg: Dictionary
## Stage 2: "guard_training" (guard post coverage) is retired with the guard post; old saves drop it (refund).
var unlocked := {"tool":false,"logistics":false,"hauler":false,"ranged":false,"armor":false}
var bag := "standard"
var weapon := "melee"
var armored := false
var magazine := 0
var reserve := 0
var ammo_locker := 0
var last_result := ""

func _init(stock: Ledger, data: Dictionary) -> void:
	ledger=stock
	cfg=data

func cost(id: String) -> Dictionary:
	var result := {}
	for kind in Ledger.KINDS:
		if cfg["strategy"]["upgrades"].get(id,{}).has(kind):
			result[kind]=int(cfg["strategy"]["upgrades"][id][kind])
	return result

func buy(id: String, workshop: bool, _unused: bool = false) -> bool:
	if not unlocked.has(id) or unlocked[id]:
		last_result="Unknown or already purchased upgrade."
		return false
	if id in ["ranged","armor"] and not workshop:
		last_result="Build a workshop first."
		return false
	if not ledger.transact(cost(id),{}):
		last_result="Insufficient surplus resources."
		return false
	unlocked[id]=true
	last_result="Unlocked "+id.replace("_"," ")+"."
	return true

## Crafted backpack items (Phase 2 M5): the workshop makes them, HQ keeps them until assigned.
const Content = preload("res://scripts/core/content.gd")
const HERO_PACK_BONUS := [0, 8, 16, 28]
var gear_store: Dictionary = {}
var hero_pack := 0

## Hero training became skills (owner, 2026-12-22). The save keeps these three keys, always 0 now.
var traits := {"packing": 0, "fieldcraft": 0, "craftsmanship": 0}
## Set by sim_skills: Big bag, Light feet (walking and gathering), Long arms (how many at once, how much further).
var extra_slots := 0
var swift_walk := 0.0
var swift_gather := 0.0
var at_once := 1
var longer := 0.0
## Sharp axe: one swing instead of two.
var sharp := false

func set_skills(slots: int, walk: float, gather: float, targets: int, reach: float, axe: bool) -> void:
	sharp = axe
	extra_slots = slots
	swift_walk = walk
	swift_gather = gather
	at_once = targets
	longer = reach
	ledger.cargo_capacity = bag_capacity(bag)

func gear_count(item: String) -> int:
	return int(gear_store.get(item, 0))

func add_gear(item: String, amount: int) -> void:
	if amount > 0:
		gear_store[item] = gear_count(item) + amount

func take_gear(item: String) -> bool:
	if gear_count(item) < 1:
		return false
	gear_store[item] = gear_count(item) - 1
	return true

## Put on the next hero backpack (I, II, III in order) from a crafted item. Atomic.
func equip_hero_pack() -> bool:
	var next := hero_pack + 1
	if next >= HERO_PACK_BONUS.size():
		last_result = "The hero already wears the best backpack."
		return false
	var item := "hero_pack_%d" % next
	if gear_count(item) < 1:
		last_result = "Craft a %s at the workshop first." % item.replace("_", " ")
		return false
	take_gear(item)
	hero_pack = next
	ledger.cargo_capacity = bag_capacity(bag)
	last_result = "Hero backpack upgraded to level %d (%d slots)." % [next, ledger.cargo_capacity]
	return true

## The next bigger bag: {"level": of the Workshop that sews it, "cost": goods, "slots": more room}; {} = you wear the best.
func next_bag() -> Dictionary:
	var next := hero_pack + 1
	var levels: Array = Content.building(cfg["content"], "workshop")["levels"]
	if next >= HERO_PACK_BONUS.size() or not levels[next - 1].has("bag"):
		return {}
	var cost := {}
	for good in levels[next - 1]["bag"]: # JSON numbers are floats, the ledger takes whole units
		cost[good] = int(levels[next - 1]["bag"][good])
	return {"level": next, "cost": cost, "slots": HERO_PACK_BONUS[next] - HERO_PACK_BONUS[hero_pack]}

## Sew it at a Workshop of that level and put it on. All or nothing. One sewn before (an older save) costs nothing.
func sew_bag(workshop_level: int) -> bool:
	var bag_now := next_bag()
	if bag_now.is_empty():
		last_result = "You wear the best bag."
		return false
	if gear_count("hero_pack_%d" % (hero_pack + 1)) > 0:
		return equip_hero_pack()
	if workshop_level < int(bag_now["level"]):
		last_result = "Needs a level %d Workshop." % int(bag_now["level"])
		return false
	if not ledger.transact(bag_now["cost"], {}):
		last_result = "Not enough goods."
		return false
	hero_pack += 1
	ledger.cargo_capacity = bag_capacity(bag)
	last_result = "Your bag holds %d." % ledger.cargo_capacity
	return true

func bag_capacity(profile: String) -> int:
	var base := int(cfg["player"]["backpack_capacity"]) if profile=="standard" else int(cfg["strategy"]["hauler_capacity"])
	return base + int(HERO_PACK_BONUS[hero_pack]) + extra_slots

func reserve_cap(profile: String = "") -> int:
	var selected := bag if profile.is_empty() else profile
	return int(cfg["combat"]["ammo_reserve"]) if selected=="standard" else int(cfg["strategy"]["hauler_ammo"])

func equip_bag(profile: String) -> bool:
	if not profile in ["standard","hauler"] or (profile=="hauler" and not unlocked["hauler"]):
		last_result="Backpack not unlocked."
		return false
	if ledger.cargo_total()>bag_capacity(profile) or reserve>reserve_cap(profile):
		last_result="Unload cargo or store excess ammunition at HQ before switching."
		return false
	bag=profile
	ledger.cargo_capacity=bag_capacity(profile)
	last_result="Equipped "+profile+" backpack."
	return true

func equip_weapon(profile: String) -> bool:
	if not profile in ["melee","ranged"] or (profile=="ranged" and not unlocked["ranged"]):
		last_result="Weapon not unlocked."
		return false
	weapon=profile
	last_result="Equipped "+profile+"."
	return true

func equip_armor(value: bool) -> bool:
	if value and not unlocked["armor"]:
		last_result="Armor not unlocked."
		return false
	armored=value
	last_result="Armor equipped." if value else "Armor removed."
	return true

func reload_magazine() -> int:
	var moved := mini(reserve,int(cfg["combat"]["magazine"])-magazine)
	reserve-=moved
	magazine+=moved
	return moved

func craft_ammo(workshop: bool) -> bool:
	if not workshop or not unlocked["ranged"]:
		last_result="Workshop and ranged weapon required."
		return false
	var recipe: Dictionary=cfg["combat"]["ammo_recipe"]
	# Validate combined free magazine and reserve space; no partial recipes.
	var rounds := int(recipe["rounds"])
	if magazine+reserve+rounds>int(cfg["combat"]["magazine"])+reserve_cap():
		last_result="Ammo capacity reached."
		return false
	var inputs:={}
	for good in recipe:
		if good!="rounds":
			inputs[good]=int(recipe[good])
	if not ledger.transact(inputs,{}):
		last_result="Insufficient surplus "+" and ".join(inputs.keys())+"."
		return false
	# Fill magazine then reserve; crafting never deletes ammunition.
	var loaded := mini(rounds,int(cfg["combat"]["magazine"])-magazine)
	magazine+=loaded
	reserve+=rounds-loaded
	last_result="Crafted %d rounds." % rounds
	return true

## Load collected rounds: magazine first, then reserve, never beyond the carried caps.
## Returns how many rounds were actually taken; the rest stays with the caller.
func add_ammo(rounds: int) -> int:
	var free:=int(cfg["combat"]["magazine"])+reserve_cap()-magazine-reserve
	var moved:=maxi(0,mini(rounds,free))
	var loaded:=mini(moved,int(cfg["combat"]["magazine"])-magazine)
	magazine+=loaded
	reserve+=moved-loaded
	return moved

## Every round of the town, wherever it lies.
func ammo_total() -> int:
	return magazine + reserve + ammo_locker

## Guns and guard towers shoot from the town's rounds: what is carried first, then the locker. Returns the rounds taken.
func take_ammo(rounds: int) -> int:
	var left := rounds
	for pile in ["magazine", "reserve", "ammo_locker"]:
		var n: int = mini(left, get(pile))
		set(pile, int(get(pile)) - n)
		left -= n
	return rounds - left

func effective_weapon() -> String:
	return "ranged" if weapon=="ranged" and magazine+reserve>0 else "melee"

func consume_attack() -> bool:
	if effective_weapon()!="ranged":
		return false
	if magazine==0:
		reload_magazine()
	magazine-=1
	if magazine==0:
		reload_magazine()
	return true

func profile() -> Dictionary:
	var c: Dictionary=cfg["combat"]
	if effective_weapon()=="ranged":
		return {"kind":"ranged","reach":float(cfg["strategy"]["ranged_range"]),"arc":float(cfg["strategy"]["ranged_arc"]),"damage":int(cfg["strategy"]["ranged_damage"]),"cooldown":float(cfg["strategy"]["ranged_cooldown"])}
	return {"kind":"melee","reach":float(c["melee_range"]),"arc":float(c["melee_arc_degrees"]),"damage":int(c["melee_damage"]),"cooldown":float(c["swing_seconds"])}

## Owner, 2026-12-22: the hero starts slower, so the upgrades matter. The personal tool wins back the old
## gathering speed and Light feet the old walking speed.
func movement_speed() -> float:
	return float(cfg["player"]["move_speed"]) * (1.0 + swift_walk) * (float(cfg["strategy"]["hauler_speed_factor"]) if bag=="hauler" else 1.0)

func gather_interval() -> float:
	return float(cfg["gather"]["swing_seconds"])*(float(cfg["strategy"]["tool_factor"]) if unlocked["tool"] else 1.0) / (1.0 + swift_gather)

## How many trees, piles or bushes the hero takes with one swing, each of them whole (owner, 2026-12-23: "just one
## swing gets the tree or the food or the scrap"), and how much further he reaches.
func swing_targets() -> int:
	return int(cfg["gather"]["targets_per_swing"]) * at_once

## Swings until it falls (owner, 2026-12-23: "make gathering like two hits not one then I can upgrade to one").
func swings() -> int:
	return 1 if sharp else int(cfg["gather"].get("swings", 1))

func swing_reach() -> float:
	return float(cfg["gather"]["radius"]) * (1.0 + longer)

func work_interval() -> float:
	return float(cfg["workers"]["work_seconds"])*(float(cfg["strategy"]["logistics_factor"]) if unlocked["logistics"] else 1.0)

func damage_taken(amount: int) -> int:
	return maxi(1,ceili(amount*float(cfg["strategy"]["armor_factor"]))) if armored else amount

## V2: each Armoury adds room for the fighters' ammo (set by sim_army when buildings change).
var extra_locker := 0

func locker_capacity() -> int:
	return int(cfg["combat"]["magazine"])+int(cfg["combat"]["ammo_reserve"])+extra_locker

func store_ammo() -> bool:
	var moved:=mini(magazine+reserve,locker_capacity()-ammo_locker)
	if moved<=0:
		last_result="No rounds to store or locker full."
		return false
	var from_reserve:=mini(reserve,moved)
	reserve-=from_reserve
	magazine-=moved-from_reserve
	ammo_locker+=moved
	last_result="Stored %d rounds at HQ." % moved
	return true

func retrieve_ammo() -> bool:
	var free:=int(cfg["combat"]["magazine"])+reserve_cap()-magazine-reserve
	var moved:=mini(ammo_locker,free)
	if moved<=0:
		last_result="Locker empty or carried ammo full."
		return false
	var loaded:=mini(moved,int(cfg["combat"]["magazine"])-magazine)
	magazine+=loaded
	reserve+=moved-loaded
	ammo_locker-=moved
	last_result="Retrieved %d rounds." % moved
	return true
