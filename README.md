# Project Outpost — v0.032 (P3.2)
Low-stress 3D strategy and automation. Godot 4.4.1 standard, Android-first; Windows preview retained. P3.2 implemented; 350/350 automated assertions passed, including rendered portrait UI checks. Android APK signed and validated. Owner device playtest pending.

## Play
Download [Outpost-v0.032-Android](https://github.com/LightningEg/V/actions/runs/47727590093/artifacts/16020730037) from the [verified CI run](https://github.com/LightningEg/V/actions/runs/47727590093) (GitHub sign-in may be required). Extract and install the ARM64 debug APK; a different debug key may require uninstalling the previous build. Source fallback: Godot 4.4.1, open project.godot, F5.

## Mobile interaction
Portrait view, lower-left floating thumb joystick, automatic gathering and deposit. Enter an arena and tap Engage to explicitly opt in with auto-melee enabled; Auto OFF exposes Hold attack; Retreat is safe physical return. At HQ tap Manage HQ to access faction, market and cache tabs; Close returns to movement. Pause and sound at the top. Desktop still supports WASD and Space/E/F/R.

## Controls and loop
- WASD/arrows move. Stop near resource clusters to gather up to three nodes per physical swing. Return to green HQ pad to deposit. Deposit 12 wood and 8 scrap personally.
- At HQ, assign three starting recruits to wood, scrap, food, guard or idle. They travel, gather and carry resources back visibly. Reassigning preserves existing cargo. Full storage blocks workers at HQ, not an endless trip.
- Gold and finite trade offers share HQ ledger. Buy/sell 1 or 5, or complete a one-time supply contract. Recruit with surplus food and gold (max 6). Guard role is positional only; actual defense arrives in P4.
- HQ cache can hold 40 surplus units, recoverable without objective credit. Confirm discard of up to 10 surplus units only when needed. Reserve protected.
- E accepts optional combat inside arena; Space / Hold attack manual melee, F target-aware auto-melee. R ends encounter and guides physical return; movement cancels guidance. Emergency 20 HP retreat still instant.
- Esc or Pause button pauses, Restart confirms reset, Sound toggles generated feedback tones. Follow terrain trails and HUD HQ direction. No passive consumption or permanent settlement losses yet; construction and local autosaves are available.

## Verify
```sh
godot --headless --path . --editor --import --quit
godot --headless --path . --script res://tests/run_tests.gd
godot --headless --path . --script res://tests/audit_p1.gd
godot --headless --path . --script res://tests/p2_tests.gd
godot --headless --path . --script res://tests/live_playtest.gd
godot --headless --path . --script res://tests/mobile_tests.gd
godot --headless --path . --script res://tests/p3_tests.gd
godot --headless --path . --script res://tests/p31_tests.gd
godot --headless --path . --script res://tests/p32_tests.gd
```
See ROADMAP.md, DESIGN.md, P1_REVIEW.md, TEST_PLAN.md, BALANCE.md, DECISIONS.md and ARCHITECTURE.md. Main untouched. P4 is gated by review.

## P3 strategy
At HQ open Manage → Gear or Build. Buy personal tool or faction logistics upgrades, unlock hauler and switch bags without deleting cargo/ammo, build workshop to unlock ranged/armor, craft 3 rounds for 2 scrap. Auto-reload and melee fallback. Build after personal deposit objective and recruit assignment. Select section, building, rotation and anchor cell; validate preview, then commit. Depot adds 40 shared storage and shorter actual transport routes. Guard post marks coverage and stations guards (actual defense P4). Claim cardinal adjacent sections for 30 wood + 20 scrap + 10 gold after depot/guard. No build timers. Local versioned saves now preserve progress; advanced automation and future save migrations remain later work.

## P3.1 review
See [P3_REVIEW.md](P3_REVIEW.md) for the audit, closed gold progression risk and P3.2 implementation record. Gear has a 24-round HQ locker; Build supports confirmed demolition with 50% refund, rejecting overflow. Worker routes avoid the combat zone and replan when a depot is removed. P4 remains gated by owner review.

## P3.2 playtest
- Manage HQ → Faction: choose exact production targets (0 pauses that resource), assign named exclusive guard posts, buy/sell finite offers, recruit or use direct recovery payment if gold is short.
- Build: inspect 3×3 region map, select a section and its advantage, claim cardinal adjacency. Gold recovery substitutes one additional surplus wood per missing gold only for that purchase. Claiming a section adds up to five new units per existing offer, capped at ten. One depot per section, four maximum; one workshop; at most six guard posts. Southern depot +20 storage.
- Cleared arena: tap Practice fight to replay safely; training region unlocks a single claimable 8-gold reward. No automatic respawn or settlement losses.
- Local save on safe transactions, every 10s outside combat, and focus/pause. Restore paused; backup fallback; Cache → Restart explicitly erases saves. Debug signing cache seeded for this build; old v0.031 may require uninstall, and cache eviction can change test signing. Secure owner test signing secret can be configured; no production key committed.
- [Rendered portrait previews](https://github.com/LightningEg/V/actions/runs/47727590093/artifacts/16020505553) and [test logs](https://github.com/LightningEg/V/actions/runs/47727590093/artifacts/16019853880). Real Android hardware performance, touch/cutout behavior and gameplay pacing still require playtesting. P4 not started.
