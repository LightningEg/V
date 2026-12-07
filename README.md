# Project Outpost — v0.05 (P5)
Android-first low-stress 3D strategy and automation. Godot 4.4.1 standard, portrait touch controls. P0–P5 implemented; 558/558 automated checks passed. Physical Android playtest and P6 visual polish remain outstanding.

## Play
[Download Android v0.05](https://github.com/LightningEg/V/actions/runs/47733134292/artifacts/16022741386) (ARM64, 27.8 MB ZIP) from [verified CI](https://github.com/LightningEg/V/actions/runs/47733134292). Sign in to GitHub if required; extract Outpost.apk and install. Signing matches v0.032 and v0.04, so updating those builds should preserve app data. Earlier differently signed builds or signing cache eviction may require reinstall; uninstalling erases app data. Test signing only.
[Windows preview](https://github.com/LightningEg/V/actions/runs/47733134292/artifacts/16022393658) · [Rendered screenshots](https://github.com/LightningEg/V/actions/runs/47733134292/artifacts/16023125456) · [Test logs](https://github.com/LightningEg/V/actions/runs/47733134292/artifacts/16022018746).

## Gameplay
- Move with the floating joystick (desktop WASD/arrows). Stop near resources to gather, return to HQ or depot to deposit. Only HQ heals.
- Deposit 12 wood and 8 scrap, assign a recruit, then build a depot or guard post. Claim adjacent sections for regional advantages and new finite offers.
- Manage HQ → Faction: assign workers, stock targets or named guard posts; trade and recruit. Recovery payment substitutes extra surplus wood for missing gold on specific claims/recruits.
- Gear: invest in tools, logistics, equipment and armor. Backpack capacity trades off with speed and reserve ammunition. Workshop enables ranged weapons and crafting. Empty ammunition falls back to melee; HQ locker stores existing rounds.
- Build: select region, footprint and rotation; protected cells and paths validated. Depots expand storage and shorten worker trips. Confirmed removal refunds half when remaining stock fits.
- Risk: explicitly accept nest, patrol or finite raids. Discover seeded caches, survivors and traders. Gate damage max 25 HP; loss max 20% exposed stock; at most one death per encounter and two before full replacement; healthy floor two. Repair with wood or scrap; treat injuries with food or wood; manually release recovery.
- Auto: enable policies at HQ, set buy/sell/off modes, keep levels, gold floor and finite purchase allowance. Auto-repair uses the chosen surplus material; optional raid withdrawal ends accepted challenges with normal loss rules.
- At safe HQ tap speed for 1×/2×/4× worker simulation. Auto → Advance to Objective runs toward stock, gold, production targets or gate repair, pauses at success/blockage/45s stall/120s simulated time. Movement or management cancels. No accelerated combat.
- Local autosaves, schema 3 with schema 1/2 migration. Policies and remaining budget persist; load paused at 1×. No offline accrual. Cache → Restart confirms save deletion.

## Development
Open project.godot with Godot 4.4.1 standard, press F5. Fresh preview without autosave: `godot --path . -- --no-autosave`.
```sh
godot --headless --path . --editor --import --quit
godot --headless --path . --script res://tests/run_tests.gd
godot --headless --path . --script res://tests/p5_tests.gd
```
CI runs all milestone regressions, full-map coherence, live physics, and rendered portrait UI checks. See [ROADMAP.md](ROADMAP.md), [DESIGN.md](DESIGN.md), [ARCHITECTURE.md](ARCHITECTURE.md), [BALANCE.md](BALANCE.md), [TEST_PLAN.md](TEST_PLAN.md).

## Remaining
P6: cohesive visual assets, animation/audio polish, onboarding and actual device playtest/performance. Prototype visuals, provisional pacing, no production release. No main merge.
