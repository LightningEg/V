# design/ — owner design pack (reference material)

Godot skips this folder (`.gdignore`). Nothing in here is loaded by the game.

| Path | What it is |
|---|---|
| `outpost_pack/OUTPOST_MASTER.md` | **The design source of truth.** Part A = current design. Parts B–D = evidence, status of older work orders, code state on 2026-12-08. |
| `outpost_pack/mockups/` | UI mockups. Open `index.html` in a browser; PNGs in `mockups/png/`. |
| `outpost_pack/economy/Outpost_economy_model.xlsx` | Economy model. The **Changes** tab lists each tuned number and its data key (task M0-05). |
| `outpost_pack/reports/` | Game audit (`improvement_pack/01_AUDIT.md`), valley deep dive, evidence screenshots and bot logs. |
| `outpost_pack/patches/repo_commits/` | `0002` PD-18 and `0003` PD-19: code commits for task M0-01. `0001` is a docs commit that `OUTPOST_MASTER.md` supersedes. **Do not apply 0001.** |
| `outpost_pack/patches/PD-20_…UNTESTED.patch` | Night is cosmetic; lamp posts retired. Task M0-02. |
| `outpost_pack/patches/improvement_pack/` | 0011 and 0012. **Already in history**; reference only. |
| `outpost_pack/patches/art_handoff/` | Art patches 0001–0005. **Already in history** (e.g. `6aa3a00`, `60d0b59`, `dab19f9`, `39faea1`, `4c83b26`); reference only. |
| `outpost_pack/art/` | The art batches as delivered. Their models and icons are already under `assets/`; the zips also hold preview sheets and READMEs. |

## Order of authority (highest first)
1. The owner's latest message.
2. `logs/13_R1_EXECUTION_PLAN.md`: the scope decisions made when this pack was turned into tasks (it trims R1; see its §2).
3. `design/outpost_pack/OUTPOST_MASTER.md` Part A.
4. Other `logs/` files and root `*.md` docs (older; where they disagree with 1–3 they are stale).

The task cards that Sonnet sessions work from are in [`../tasks/`](../tasks/README.md).
