extends RefCounted
## STONE (owner, 2026-12-29: "like these monsters, you cannot touch them unless you go melee. So we have like multi-combos
## inside one fight, you have to go melee and stuff"). A Stoneback wears a crust. Shots bounce off it, whoever fires them;
## blows from close by hurt it and wear the crust down (`crust` in combat.json). When it breaks, the Stoneback stands
## there open for a moment and everything hits it harder: close in, break it, then let the guns have it.
## Nobody has to press or swap anything: with a gun in hand the hero strikes with its butt when he stands beside one. That
## takes a while; a weapon made for blows is twice as quick, and a strong move twice as quick again. Guards shoot
## the others first and go in when only stone is left. Towers, fire and blasts do little to it but wear the crust down
## too: a town that lives by its towers is not helpless, and attacks are not harder for it.
const BUTT := {"kind": "butt", "look": "slash", "damage": 7, "reach": 1.7, "arc": 110, "windup": 0.16, "recover": 0.55, "ammo": 0, "push": 0.6, "item": 0}
## What a close blow takes off the crust: a fist or the butt of a gun, and a weapon made for it.
const LIGHT := 1
const HARD := 2
const STRONG := 2
## The part that towers, fire and blasts do through it.
const OTHERS := 0.2
## Of its health, what the crust swallows of them until it is one close blow thinner.
const CHIP := 0.12
## Once it is broken: how many seconds it stands there, and how much harder it is hit meanwhile.
const OPEN := 2.6
const SOFT := 1.5
## Who stands beside one with a gun in hand means that one: it counts as this much nearer (metres).
const MEANT := 1.0

## Is this fired or thrown? `weapon` as in sim_gear.weapon_of; a gun without ammo is a club.
static func fires(weapon: Dictionary) -> bool:
	return int(weapon.get("ammo", 0)) > 0 or str(weapon.get("look", "")) == "blast"

## What is used on this one: the weapon in hand, or its butt.
static func hand(weapon: Dictionary, e) -> Dictionary:
	return BUTT if e != null and e.crust > 0 and fires(weapon) else weapon

## How near one in its crust has to be for this weapon to be of use.
static func near(weapon: Dictionary) -> float:
	return float(BUTT["reach"]) if fires(weapon) else INF

## What gets through to it, and what the blow does to the crust. 0: it bounced off.
static func hit(e, amount: int, with: Dictionary) -> int:
	if not with.has("kind"): # a tower, fire, a blast
		var goes := maxi(1, roundi(float(amount) * OTHERS))
		e.worn += float(amount - goes) / maxf(1.0, float(e.max_hp) * CHIP)
		var off := mini(e.crust, floori(e.worn))
		e.crust -= off
		e.worn -= off
		return goes
	if fires(with):
		return 0
	e.crust = maxi(0, e.crust - (HARD if int(with.get("item", 0)) > 0 and with["kind"] != "club" else LIGHT) * (STRONG if with.get("strong", false) else 1))
	return amount
