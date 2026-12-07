# Project Outpost — Demo v0.11
A low-stress, Android-first 3D strategy and automation sandbox. Godot 4.4.1 standard, portrait touch controls, original refined low-poly assets, field minimap and navigation feedback. P0–P6 implemented; **650/650 automated checks passed**. Playable demo candidate, not a production store release.

## Install
[Android v0.11](https://github.com/LightningEg/V/actions/runs/47768776130/artifacts/16037176991) — ARM64, 28.0 MB ZIP. Sign in to GitHub if required, extract Outpost.apk and install. Signing matches v0.032/v0.04/v0.05; updating these versions should preserve app data. Do not uninstall if you want to retain local progress. Earlier differently signed builds or signing cache eviction may require reinstall; uninstalling erases data. Test signing only.
[Windows preview](https://github.com/LightningEg/V/actions/runs/47768776130/artifacts/16036524399) · [Rendered screenshots](https://github.com/LightningEg/V/actions/runs/47768776130/artifacts/16036663266) · [Test evidence](https://github.com/LightningEg/V/actions/runs/47768776130/artifacts/16037796764) · [Verified CI](https://github.com/LightningEg/V/actions/runs/47768776130).

## First expedition
1. Open the Map / Field Guide. Follow the recommended missing resource or choose Walk to wood, stop beside the nodes, then Return HQ to deposit. Repeat for scrap. The first goal is 12 wood and 8 scrap delivered.
2. Manage HQ → Faction: assign recruits to gather wood, scrap or food; set production targets. Build a depot or guard post from surplus materials.
3. Claim an adjacent territory. New regions offer distinct benefits and finite market batches. Recovery payment can substitute extra surplus wood for missing gold on specific claims or recruits.
4. Gear: invest in personal tools, logistics, equipment and armor. Backpack capacity trades off with speed and ammunition reserve. Workshop unlocks ranged crafting; finite ammunition falls back to melee, and the HQ locker stores existing rounds.
5. Auto: optionally enable policies at safe HQ. Configure buy/sell/off, keep levels, gold floor and a finite purchase allowance. Select 1×/2×/4× worker simulation or advance toward a stock/gold/production/repair objective. The run pauses at success, blockage, 45s stall or 120 simulated seconds.
6. Explore at your own pace. Walk to the safe nest approach, enter manually and opt in to fight. Retreat when desired; choose finite raids at HQ only when ready. Recover by repairing the gate, treating injuries or replacing recruits. No automatic danger or offline resource production.

## Controls and persistence
Floating thumbstick; second finger can hold attack while moving. Desktop WASD/arrows, Space, E engage, F toggle auto, R retreat/return, M map, Esc pause/close map. Map routes use existing navigation and physical walking, not teleportation; gold breadcrumbs mark the route and manual movement cancels. A read-only minimap appears in the peaceful field, while the player locator remains visible through scenery. Map pauses gameplay; cannot open during an accepted fight. HQ has automatic deposit and personal healing; depots deposit only. Menus close while moving away from HQ. Local saves preserve resources, land, buildings, faction, gear, risk and policy budgets; schema 3 supports schema 1/2 migration. Resume paused at 1×; Cache → Restart confirms deletion.

## Safety contract
No automatic raids, passive upkeep, time gates or offline losses. Accepted settlement raids lose at most 25 gate HP, 20% exposed resources and one recruit per encounter; at most two deaths before full replacement and recovery. A minimum of two healthy recruits survives. Protected reserves, HQ, technology, cache, cargo and treasury remain safe. Retreat from the nest or field patrol does not harm settlement resources. Gate and treatment each have two material routes. Combat is optional throughout territory expansion.

## Develop
Open project.godot with Godot 4.4.1 standard and F5. Fresh preview without autosave: `godot --path . -- --no-autosave`.
```sh
godot --headless --path . --editor --import --quit
godot --headless --fixed-fps 60 --path . --script res://tests/p6_demo.gd
```
CI executes all milestone regressions, full-map coherence, live physics, P6 fresh-session journey and actual desktop rendered portrait checks. See [ROADMAP.md](ROADMAP.md), [DESIGN.md](DESIGN.md), [ARCHITECTURE.md](ARCHITECTURE.md), [BALANCE.md](BALANCE.md), [TEST_PLAN.md](TEST_PLAN.md), [ASSET_CREDITS.md](ASSET_CREDITS.md), [DEMO_PLAYTEST.md](DEMO_PLAYTEST.md).

## Demo limitations
Actual Android device installation, frame rate, thermals, physical multitouch/cutout behavior, and subjective pacing/enjoyment remain owner playtest tasks. Visuals are coherent original low-poly demo art, not final commercial content. Windows export validated but not launched on Windows. No production signing, monetization, multiplayer or backend. Prototype branch only; main unchanged.

## Deep polish v0.11
Refined world geometry, terrain patches batched in a MultiMesh, rooftop solar cells, supply crates, clearer silhouettes, camera framing and readable HQ sign. Contextual guide accounts for carried resources and storage blockage. Accurate gather, transfer, damage and healing feedback, activity bar, independent sound voices, muted feedback cancellation, robust multi-finger cancellation. No changes to economy, combat balance, safety rules or save schema. See [POLISH_REVIEW.md](POLISH_REVIEW.md).
