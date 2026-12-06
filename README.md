# Project Outpost (V) — v0.01
Low-stress 3D strategy/automation survival sandbox. P1 core feel implemented; combined headless test suite passed 81/81; Windows x86-64 export built. Owner desktop playtest pending. Windows first, Android later.

## Windows playtest
Download the [verified Windows build](https://github.com/LightningEg/V/actions/runs/47716205759/artifacts/16015790981) from the [successful CI run](https://github.com/LightningEg/V/actions/runs/47716205759) (GitHub sign-in may be required). Extract the ZIP and open Outpost.exe. Windows export is unsigned; only run it if you trust the source. No Godot editor is required for the exported game. The artifact is retained for 90 days; source launch below is the fallback. Windows executable creation is verified; graphical playtesting is not yet performed.

## Run from source
Install **Godot 4.4.1-stable standard**: https://godotengine.org/download/archive/4.4.1-stable/
Download the prototype branch ZIP or clone. Open project.godot and press F5. No manual scene assembly or third-party assets.
If cloning this SHA-256 repository with Git, use Git 2.29+ and `git clone --branch prototype/v0.1 https://github.com/LightningEg/V.git` (modern Git negotiates the format); if ordinary clone fails, initialize a SHA-256 repository and fetch the branch, or download ZIP.
From project root:
```sh
godot --headless --path . --editor --import --quit
godot --headless --path . --script res://tests/run_tests.gd
godot --path .
```
Windows PowerShell: use the full path to Godot_v4.4.1-stable_win64_console.exe in place of godot.

## P1 playtest
- WASD/arrows: move, movement determines facing. Stop next to highlighted resources: automatically gather up to three per swing.
- Backpack 20 shared wood/scrap/food; HQ green pad deposits into shared 80 stock, preserves overflow and restores HP. Opening objective: actually deposit 12 wood and 8 scrap.
- Walk to orange arena. Nothing attacks until E explicitly engages. Space/left click attacks in facing direction; F toggles automatic melee only in combat.
- Dodge the amber telegraph; leave arena or press R during an encounter to retreat to HQ. At 20 HP an automatic stop-loss retreat returns you safely. No permanent losses or rewards in P1; defeated walkers stay defeated for the session. Relaunch to reset the sandbox.
- Three walkers use one AI archetype so multi-target attacks can be tested. All geometry is generated; audio, final art, recruits, trading, construction, upgrades, saving and gold economy are later milestones.

See DESIGN.md, ROADMAP.md, ARCHITECTURE.md, BALANCE.md, DECISIONS.md, TEST_PLAN.md, ASSET_CREDITS.md. Do not merge main or progress to P2 until P1 runtime validation and owner playtest.
