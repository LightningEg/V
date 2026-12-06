# Project Outpost — v0.02 (P1.1 + P2)
Low-stress 3D strategy and automation. Godot 4.4.1 standard, Windows first. P1.1 and P2 implemented; 151/151 combined headless checks passed and Windows export verified. Owner graphical playtest pending.

## Play
Download [Outpost-v0.02-Windows](https://github.com/LightningEg/V/actions/runs/47718991051/artifacts/16016881349) from the [verified CI run](https://github.com/LightningEg/V/actions/runs/47718991051) (GitHub sign-in may be required), extract and open Outpost.exe. Source fallback: download prototype branch ZIP, open project.godot with Godot 4.4.1 and press F5.

## Controls and loop
- WASD/arrows move. Stop near resource clusters to gather up to three nodes per physical swing. Return to green HQ pad to deposit. Deposit 12 wood and 8 scrap personally.
- At HQ, assign three starting recruits to wood, scrap, food, guard or idle. They travel, gather and carry resources back visibly. Reassigning preserves existing cargo. Full storage blocks workers at HQ, not an endless trip.
- Gold and finite trade offers share HQ ledger. Buy/sell 1 or 5, or complete a one-time supply contract. Recruit with surplus food and gold (max 6). Guard role is positional only; actual defense arrives in P4.
- HQ cache can hold 40 surplus units, recoverable without objective credit. Confirm discard of up to 10 surplus units only when needed. Reserve protected.
- E accepts optional combat inside arena; Space/left click manual melee, F target-aware auto-melee. R ends encounter and guides physical return; movement cancels guidance. Emergency 20 HP retreat still instant.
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
