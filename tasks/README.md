# tasks/ — work cards for implementing sessions (Sonnet-sized)

Each card is one focused change: usually one commit, sometimes two. Cards are grouped by milestone (`M0_…md` to `M6_…md`). Progress lives in [`STATUS.md`](STATUS.md). The plan and scope decisions are in [`logs/13_R1_EXECUTION_PLAN.md`](../logs/13_R1_EXECUTION_PLAN.md); the design itself is `design/outpost_pack/OUTPOST_MASTER.md` Part A.

## 1. Picking a card
1. Open `STATUS.md`. Take the **first `todo` card whose dependencies are `done`**, unless the owner named a card.
2. Set it to `doing` with your branch name, in your first commit.
3. Read the card, then the master sections it cites, then the files it points at. **Card pointers are hints from 2026-12-08:** verify them against the current code before editing.

## 2. Doing a card
1. **Tests first.** Turn the card's *Acceptance* list into checks in the suite it names. If none is named, add them to the newest relevant `tests/*_tests.gd`, or create `tests/r1_<milestone>_tests.gd` and add it to `tests/run_gate.sh` **and** `.github/workflows/p0-smoke.yml`.
2. Make the smallest change that passes. Follow the existing patterns:
   - the sim owns state
   - the UI reads snapshots and sends `{cmd: …}` commands through `sim_commands.gd`
   - data lives in `data/*.json` with defaults in `scripts/core/balance_config.gd`.
3. **Save format:** any new or changed saved field → bump `VERSION` in `scripts/core/session_save.gd`, add the old version to `LEGACY_VERSIONS`, write a migration, and add a test that loads an old-format save.
4. **Never weaken a test.** If a test encodes a rule the owner changed (the card says so), update it, and name the test and the rule in your commit message.
5. Run the **quick gate** (§3) and, for anything visible, the **visual smoke**. Both must be green.
6. Append to `logs/CHANGELOG.md`:
   - card id
   - what changed
   - the real gate counts you saw
   - what is unverified (always: device/phone behaviour).
7. Update the `logs/` files the card names, set the card to `done` in `STATUS.md` with the commit hash, and commit:
   - message `M1-03: <what changed>`
   - the attribution lines your harness asks for
   - push to your branch without force.
8. If you find a new defect, add a regression test for it. If it is out of scope, add a line to `STATUS.md` → *Found while working*.

## 3. Running the gate (cloud session)
```bash
curl -fL --retry 3 -o /tmp/godot.zip https://github.com/godotengine/godot-builds/releases/download/4.4.1-stable/Godot_v4.4.1-stable_linux.x86_64.zip
unzip -q -o /tmp/godot.zip -d /tmp && export GODOT=/tmp/Godot_v4.4.1-stable_linux.x86_64
"$GODOT" --version                                    # must start with 4.4.1.stable
"$GODOT" --headless --path . --editor --import --quit # first time, and after adding assets
GODOT=$GODOT tests/run_gate.sh                         # quick gate (~3 min, parallel); every suite must show rc=0 bad=0
# GODOT=$GODOT tests/run_gate.sh --long                # adds the long bot runs; only when the card touches economy pacing or the owner asks
# visual smoke (rendered); needs xvfb-run (apt-get install -y xvfb if missing)
LIBGL_ALWAYS_SOFTWARE=1 timeout 120s xvfb-run -a -s "-screen 0 1280x1280x24" "$GODOT" --path . \
  --audio-driver Dummy --rendering-method gl_compatibility --script res://tests/visual_smoke.gd -- --no-autosave
```
Reference bot pacing report: `"$GODOT" --headless --path . --script res://tests/m7_report.gd -- --minutes=120 --seed=7` (check the script for its current flags; see `logs/09_BOT_BASELINE.md`). CI runs on pushes to `main`, `claude/**`, `ccr-*` and `phase1/**`.

## 4. Rules that never bend
(AGENTS.md and master §1.1.)
- **Conservation:** no goods or coins created or lost silently; transactions are atomic.
- **Physical logistics:** every unit is carried by a person.
- **Calm rules:**
  - danger never enters owned land
  - nests never act on Relaxed
  - nothing expires
  - nobody dies.
- **No offline simulation;** the app pauses when closed.
- Android-first Godot 4.4.1, GL Compatibility; touch ≥ 48 px, text ≥ 15 px.
- **Stay in scope:** no new game systems beyond the card; if the design seems wrong, write it in `STATUS.md` → *Questions for the owner* and carry on with the card as written.
- `main` is the working line: start from the latest `main` and bring finished work back to it. No force-push.
- **Never claim a test you did not run.** Desktop/headless results are not device results.

## 5. Card format
Every card has these fields:

```
### M#-## · Title
Size S/M/L · Depends · Master refs · Save change yes/no
Goal — one or two sentences.
Where — files to start from (verify).
Do — the change, as bullets.
Acceptance — checks to write first.
Don't — the traps.
```
**Size:** S ≈ under 150 changed lines; M ≈ 150–400; L = consider splitting (the card says how).

## 6. Prompt for starting a Sonnet session
> You are working on Project Outpost (Godot 4.4.1, repo LightningEg/V). Read `AGENTS.md`, `tasks/README.md` and `tasks/STATUS.md`. Do card **<ID>** (or the next ready card if none is given) exactly as `tasks/README.md` describes: tests first, quick gate green, changelog with real counts, status board updated, bring it to `main`. Stop and list questions in `STATUS.md` instead of inventing design.
