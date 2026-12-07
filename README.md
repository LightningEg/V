# Project Outpost — v0.02m (Android-first)
Low-stress 3D strategy and automation. Godot 4.4.1 standard, Android-first; Windows preview retained. P1.1, P2 and mobile adaptation implemented; 165/165 automated checks passed; signed Android APK exported and validated. Owner device playtest pending.

## Play
Download [Outpost-v0.02m-Android](https://github.com/LightningEg/V/actions/runs/47721242334/artifacts/16017817237) from [verified CI](https://github.com/LightningEg/V/actions/runs/47721242334) (GitHub sign-in may be required); extract the APK and install it on an ARM64 Android phone. Test APK uses an ephemeral debug signing key; a later build may require uninstalling this version. No production signing or Play publishing. Windows artifact remains secondary. Source fallback: Godot 4.4.1, open project.godot, F5.

## Mobile interaction
Portrait view, lower-left floating thumb joystick, automatic gathering and deposit. Enter an arena and tap Engage to explicitly opt in with auto-melee enabled; Auto OFF exposes Hold attack; Retreat is safe physical return. At HQ tap Manage HQ to access faction, market and cache tabs; Close returns to movement. Pause and sound at the top. Desktop still supports WASD and Space/E/F/R.

## Controls and loop
- WASD/arrows move. Stop near resource clusters to gather up to three nodes per physical swing. Return to green HQ pad to deposit. Deposit 12 wood and 8 scrap personally.
- At HQ, assign three starting recruits to wood, scrap, food, guard or idle. They travel, gather and carry resources back visibly. Reassigning preserves existing cargo. Full storage blocks workers at HQ, not an endless trip.
- Gold and finite trade offers share HQ ledger. Buy/sell 1 or 5, or complete a one-time supply contract. Recruit with surplus food and gold (max 6). Guard role is positional only; actual defense arrives in P4.
- HQ cache can hold 40 surplus units, recoverable without objective credit. Confirm discard of up to 10 surplus units only when needed. Reserve protected.
- E accepts optional combat inside arena; Space / Hold attack manual melee, F target-aware auto-melee. R ends encounter and guides physical return; movement cancels guidance. Emergency 20 HP retreat still instant.
- Esc or Pause button pauses, Restart confirms reset, Sound toggles generated feedback tones. Follow terrain trails and HUD HQ direction. No passive consumption, permanent losses, saves or construction yet.

## Verify
```sh
godot --headless --path . --editor --import --quit
godot --headless --path . --script res://tests/run_tests.gd
godot --headless --path . --script res://tests/audit_p1.gd
godot --headless --path . --script res://tests/p2_tests.gd
godot --headless --path . --script res://tests/live_playtest.gd
```
See ROADMAP.md, DESIGN.md, P1_REVIEW.md, TEST_PLAN.md, BALANCE.md, DECISIONS.md and ARCHITECTURE.md. Main untouched. P3 is gated by review.
