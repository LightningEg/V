# Project Outpost (V)
A low-stress, 3D strategy and automation survival sandbox. This branch contains milestone 0 (P0), the design and technical foundation. It is not the playable alpha.

## Run
1. Install **Godot 4.4.1-stable, standard edition**, from https://godotengine.org/download/archive/4.4.1-stable/ (Windows x86_64 for the target desktop).
2. Download or clone this branch: `git clone --branch prototype/v0.1 https://github.com/LightningEg/V.git`.
3. Open project.godot in Godot and press F6 with main.tscn open or F5. No scene assembly, imported art, plug-ins or paid assets are required.
4. WASD / arrow keys move. R resets the test position. The test map is a visual/movement sandbox: zones are markers, not interactive gathering or combat.

CLI (from the repository root, substitute the Godot executable path; use the Windows console executable for logs):
```sh
godot --headless --path . --editor --import --quit
godot --headless --path . --script res://tests/run_tests.gd
godot --path .
```
On Windows PowerShell use e.g. `& 'C:\Godot\Godot_v4.4.1-stable_win64_console.exe' --headless --path . --script res://tests/run_tests.gd`.

## Source of truth
- ROADMAP.md: scope and milestone gates
- DESIGN.md: game rules and player experience
- ARCHITECTURE.md: technical boundaries and future interfaces
- BALANCE.md and data/balance.json: provisional tuning
- DECISIONS.md: approved vs awaiting owner review
- TEST_PLAN.md: acceptance gates, commands and evidence
- ASSET_CREDITS.md: provenance and licensing policy

Windows first; Android after desktop validation. Compatibility renderer, no external dependencies, no network calls. Owner approved P0 design D01–D08 on 2026-12-07. Do not merge into main without approval; P1 is a separate milestone and must first validate the bootstrap. Runtime verification status is recorded in TEST_PLAN.md.
