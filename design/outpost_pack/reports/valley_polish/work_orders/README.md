# Work orders: one card at a time

These cards implement `logs/12_VALLEY_BLUEPRINT.md` and fix the findings in `logs/14_DEEP_DIVE.md`. **Each card is self-contained:** a smaller model needs only this README, the card, `AGENTS.md`, and the files the card names.

## How to work a card
1. Branch from `polish/valley` (see PD-00): `git checkout -b pd-XX polish/valley`.
2. Read the card's "Read first" files. Trace one normal player action through UI → command → sim → view.
3. Write the failing test first (in the suite the card names, or a new `tests/pd_XX_tests.gd` added to `tests/run_gate.sh` and `.github/workflows/p0-smoke.yml`).
4. Make the smallest change that passes it.
5. Run:
   ```sh
   godot --headless --editor --import --path .
   GODOT=godot tests/run_gate.sh
   xvfb-run -a -s "-screen 0 1280x1024x24" godot --path . --rendering-driver opengl3 --script res://tests/visual_smoke.gd
   ```
6. Append `logs/CHANGELOG.md`: what changed, what ran, and what is unverified (device!).
7. Commit as `PD-XX: <title>`. One card per commit. Never force-push.

**If a card says "Owner decision needed: Yes", stop after preparing the proposal and ask the owner.**

## Always-on rules
- The sim owns all mutations (0.1 s steps); the UI reads snapshots and emits existing commands.
- Conservation: goods and coins are never created or lost silently.
- Calm rules C1–C7 (`logs/12_VALLEY_BLUEPRINT.md` §3).
- Never weaken a test. If a test encodes an old rule the owner changed, update it and say so in the commit.
- Save format changes need a schema bump, a migration and a test.

## Order and dependencies

| Card | Title | Size | Depends on | Owner decision |
|---|---|---|---|---|
| [PD-00](PD-00.md) | Make the valley line the main line | S (human) | — | No (already decided) |
| [PD-01](PD-01.md) | Calm Relaxed: nests only block, workers never walk into danger | M | PD-00 | No (decided: nests only block) |
| [PD-02](PD-02.md) | Six tabs on Relaxed | M | PD-00 | No (decided) |
| [PD-03](PD-03.md) | HUD diet: four lines at most | S | PD-00 | No |
| [PD-04](PD-04.md) | Calm first five minutes | S | PD-02, PD-03 | No |
| [PD-05](PD-05.md) | Stall panel: words for prices, no gathering while trading | S | PD-00 | No (decided: price words) |
| [PD-06](PD-06.md) | Caravans become village traders | M | PD-00 | No (decided) |
| [PD-07](PD-07.md) | Make the long chains pay (data tune) | S | PD-00 | Yes: show the owner the table first |
| [PD-08](PD-08.md) | Route card that reads as one sentence, plus a trading bot | M | PD-05, PD-07 | No |
| [PD-09](PD-09.md) | Village friendship (3 levels) | M | PD-06, PD-08 | Yes: thresholds and L2 unlocks |
| [PD-10](PD-10.md) | Ambitions board | M–L | PD-02 | Yes: the first 20 templates |
| [PD-11](PD-11.md) | Finds in the fog | M | PD-00 | No |
| [PD-12](PD-12.md) | Hero becomes explorer and leader | S–M | PD-04, PD-05 | No (decided) |
| [PD-13](PD-13.md) | Pacing after Engineers | S (data) + device test | PD-08, PD-09 | Yes: the cap number |
| [PD-14](PD-14.md) | Nest decision card and the shorter road | M | PD-01, PD-08 | No |
| [PD-15](PD-15.md) | Dawn summary | S | PD-03 | No |
| [PD-16](PD-16.md) | Decorations (coin sink, cosmetic) | S + art | PD-03 | No |
| [PD-17](PD-17.md) | Map and label readability | S | PD-02 | No |
| [PD-18](PD-18.md) | Longer year: ~45 minutes | S (data + tests) | PD-00 | No (decided) |
| [PD-19](PD-19.md) | Shortages stop growth, tier stays | M | PD-00 | No (decided; replaces GDD 5.7 tier pause) |
| [PD-20](PD-20.md) | Night is cosmetic; remove lamp posts | M | PD-00 | No (decided) |
| [PD-21](PD-21.md) | Growth: village migrants and valley rescues | M | PD-09, PD-11, PD-19 | Yes: migrant rate per friendship level |
| [PD-22](PD-22.md) | Fighters as a staffing count; hero-led clearings that play themselves | M–L | PD-01, PD-02 | No (decided) |
| [PD-23](PD-23.md) | Hero explorer gear replaces combat upgrades | S–M | PD-02 | No (decided); item costs are data |

**Suggested batches:**
- **A:** PD-00 → 18 → 19 → 20 → 01 → 02 → 03 → 04 → 05. Calm rules and a readable first hour.
- **B:** PD-06 → 07 → 08 → 23 → 12. Trade as the engine, the hero as explorer.
- **C:** PD-09 → 10 → 11 → 21 → 14 → 22 → 13. The long game: friendship, ambitions, finds, growth, clearings.
- **D:** PD-15, 16, 17. Polish, any time after A.
